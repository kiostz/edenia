extends Node
## Automatic checks of hosting, joining, every way it fails, and leaving, with a made-up
## introducer and made-up links. A wrong result is a push_error(), which `smoke` catches.

const CODE: String = "K7PM2X"

var _net: MadeUpNet
var _now: float = 100.0
var _sessions: Array[GameSession] = []
## What each session reported last.
var _failures: Dictionary[GameSession, GameSession.Reason] = {}
var _entered: Dictionary[GameSession, int] = {}
var _could_not_connect: Array[String] = []
var _branches: int = 0
var _checks: int = 0
var _finished: bool = false


func _ready() -> void:
	_check_hosting()
	_check_together()
	_check_refusals()
	_check_link_fails()
	_check_host_leaves()
	_check_cancel()
	_check_silence()
	_check_introducer_breaks()
	_check_again_and_again()
	_check_sixteen()
	_clear()
	_finished = true
	print("session: %d checks done" % _checks)


func _exit_tree() -> void:
	if not _finished:
		push_error("session: the checks did not finish")


func _expect(passed: bool, what: String) -> void:
	_checks += 1
	if not passed:
		push_error("session: " + what)


## A device of its own, with its own connection.
func _new_session() -> GameSession:
	var branch: Node = Node.new()
	_branches += 1
	branch.name = "Device%d" % _branches
	add_child(branch)
	get_tree().set_multiplayer(SceneMultiplayer.new(), branch.get_path())
	var session: GameSession = GameSession.new()
	session.name = "Session"
	session.introducer = MadeUpNet.MadeUpIntroducer.new(_net)
	session.links = MadeUpNet.MadeUpLinks.new(_net)
	branch.add_child(session)
	session.set_process(false)
	session.step(_now)
	_entered[session] = 0
	session.failed.connect(func(reason: GameSession.Reason) -> void: _failures[session] = reason)
	session.entered.connect(func() -> void: _entered[session] += 1)
	session.someone_failed.connect(func(who: String) -> void: _could_not_connect.append(who))
	_sessions.append(session)
	return session


func _clear() -> void:
	for session: GameSession in _sessions:
		var branch: Node = session.get_parent()
		get_tree().set_multiplayer(null, branch.get_path())
		branch.free()
	_sessions.clear()
	_failures.clear()
	_entered.clear()
	_could_not_connect.clear()


func _start_anew() -> void:
	_clear()
	_net = MadeUpNet.new()


func _pump(seconds: float = 0.0) -> void:
	_now += seconds
	for turn: int in 8:
		for session: GameSession in _sessions:
			session.step(_now)
			if session.multiplayer.has_multiplayer_peer():
				session.multiplayer.poll()


func _new_host(player_name: String = "Host") -> GameSession:
	var host: GameSession = _new_session()
	host.host(player_name)
	_pump()
	return host


func _new_visitor(player_name: String) -> GameSession:
	var visitor: GameSession = _new_session()
	visitor.join(player_name, CODE)
	_pump()
	return visitor


func _names(session: GameSession) -> String:
	return ", ".join(session.players().values())


func _check_hosting() -> void:
	_start_anew()
	var host: GameSession = _new_session()
	_expect(host.state() == GameSession.State.ALONE and host.own_id() == 1, "starts alone")
	host.host(" Tom\n")
	_expect(host.state() == GameSession.State.OPENING, "opening")
	_pump()
	_expect(host.state() == GameSession.State.HOSTING and host.code() == CODE, "hosts with the code")
	_expect(_names(host) == "Tom" and _entered[host] == 1, "the host is here: %s" % _names(host))
	host.leave()
	_expect(host.state() == GameSession.State.ALONE and host.players().is_empty(), "stops")
	_expect(host.take_notice() == GameSession.Reason.NONE, "the host is told why they stopped")
	_net.is_offline = true
	host.host("Tom")
	_pump()
	_expect(_failures.get(host) == GameSession.Reason.NO_SERVICE, "hosting without the introducer")
	_expect(host.state() == GameSession.State.ALONE and _entered[host] == 1, "a failed start changes the map")


func _check_together() -> void:
	_start_anew()
	var host: GameSession = _new_host()
	var tom: GameSession = _new_visitor("Tom")
	_expect(tom.state() == GameSession.State.VISITING and _entered[tom] == 1, "Tom visits")
	_expect(tom.own_id() > 1 and host.players().has(tom.own_id()), "Tom has a number")
	_expect(_names(host) == "Host, Tom" and _names(tom) == "Host, Tom", "two names: " + _names(tom))
	_expect(not tom.introducer.is_open(), "Tom keeps the introducer")
	var mia: GameSession = _new_visitor("Mia")
	for session: GameSession in _sessions:
		_expect(_names(session) == "Host, Tom, Mia", "three names: " + _names(session))

	var got: Array[String] = []
	host.moves.place_came.connect(
		func(id: int, bytes: PackedByteArray) -> void: got.append("%s %s" % [host.players()[id], bytes])
	)
	for session: GameSession in [tom, mia] as Array[GameSession]:
		session.moves.all_came.connect(func(bytes: PackedByteArray) -> void: got.append("all %s" % bytes))
		session.moves.put_back_came.connect(
			func(bytes: PackedByteArray) -> void:
				got.append("back %s %s" % [session.players()[session.own_id()], bytes])
		)
	tom.moves.send_place(PackedByteArray([1]))
	_pump()
	host.moves.send_all(PackedByteArray([2]))
	host.moves.send_put_back(mia.own_id(), PackedByteArray([3]))
	_pump()
	got.sort()
	_expect("; ".join(got) == "Tom [1]; all [2]; all [2]; back Mia [3]", "moves: %s" % [got])

	tom.leave()
	_pump()
	_expect(tom.state() == GameSession.State.ALONE and tom.take_notice() == GameSession.Reason.NONE, "Tom left")
	_expect(_names(host) == "Host, Mia" and _names(mia) == "Host, Mia", "Tom is still here")
	_expect(_new_visitor("tom").state() == GameSession.State.VISITING, "the name of who left is still taken")


func _check_refusals() -> void:
	_start_anew()
	var host: GameSession = _new_host()
	_new_visitor("Tom")
	for player_name: String in ["tom", "HOST"]:
		var second: GameSession = _new_visitor(player_name)
		_expect(_failures.get(second) == GameSession.Reason.NAME_TAKEN, "a second %s: %s" % [player_name, _failures.get(second)])
		_expect(second.state() == GameSession.State.ALONE and _entered[second] == 0, "a refused visitor enters")
		second.join("Mia", CODE)
		_pump(2.0)
		_expect(second.state() == GameSession.State.VISITING, "no second try")
		second.leave()
		_pump()
	_expect(_names(host) == "Host, Tom", "refused ones stay: " + _names(host))
	_expect(_could_not_connect.is_empty(), "the host reads about a refused one")
	var lost: GameSession = _new_session()
	lost.join("Mia", "AAAAAA")
	_pump()
	_expect(_failures.get(lost) == GameSession.Reason.NO_MAP, "an unknown code")
	_net.is_offline = true
	_expect(_failures.get(_new_visitor("Mia")) == GameSession.Reason.NO_SERVICE, "joining without the introducer")
	_check_version(host)


## A visitor whose game is newer: their first message, by hand.
func _check_version(host: GameSession) -> void:
	_net.is_offline = false
	var other: GameSession = _new_session()
	var api: SceneMultiplayer = other.multiplayer as SceneMultiplayer
	api.peer_authenticating.disconnect(other._on_peer_authenticating)
	api.peer_authenticating.connect(
		func(_id: int) -> void:
			(other.multiplayer as SceneMultiplayer).send_auth(1, PackedByteArray([99, 0, 77]))
	)
	other.join("Tom", CODE)
	_pump()
	_expect(_failures.get(other) == GameSession.Reason.OTHER_VERSION, "another version: %s" % _failures.get(other))
	_pump(2.0)
	_expect(_names(host) == "Host, Tom", "another version stays")


func _check_link_fails() -> void:
	_start_anew()
	var host: GameSession = _new_host()
	_net.is_blocked = true
	var tom: GameSession = _new_visitor("Tom")
	_pump(14.9)
	_expect(tom.state() == GameSession.State.JOINING, "gives up before 15 seconds")
	_pump(0.2)
	_expect(_failures.get(tom) == GameSession.Reason.NO_LINK, "no direct link: %s" % _failures.get(tom))
	_expect(", ".join(_could_not_connect) == "Tom", "the host reads: %s" % [_could_not_connect])
	_expect(host.state() == GameSession.State.HOSTING and _names(host) == "Host", "the host goes on")
	_net.is_blocked = false
	tom.join("Tom", CODE)
	_pump()
	_expect(tom.state() == GameSession.State.VISITING, "trying again after a blocked link")


func _check_host_leaves() -> void:
	_start_anew()
	var host: GameSession = _new_host()
	var tom: GameSession = _new_visitor("Tom")
	_net.is_blocked = true
	var mia: GameSession = _new_visitor("Mia")
	host.leave()
	_pump()
	_expect(tom.state() == GameSession.State.ALONE and tom.take_notice() == GameSession.Reason.HOST_CLOSED, "Tom reads why")
	_expect(tom.take_notice() == GameSession.Reason.NONE, "Tom reads it twice")
	_expect(_failures.get(mia) == GameSession.Reason.HOST_CLOSED, "Mia, connecting: %s" % _failures.get(mia))
	_net.is_blocked = false
	host.host("Host")
	_pump()
	tom.join("Tom", CODE)
	_pump()
	var branch: Node = host.get_parent()
	_sessions.erase(host)
	branch.free()
	_pump()
	_expect(tom.take_notice() == GameSession.Reason.HOST_CLOSED, "the host quits the game")


func _check_cancel() -> void:
	_start_anew()
	var opening: GameSession = _new_session()
	opening.host("Host")
	opening.leave()
	_pump()
	_expect(opening.state() == GameSession.State.ALONE and _entered[opening] == 0, "cancel while opening")
	var host: GameSession = _new_host()
	var tom: GameSession = _new_session()
	tom.join("Tom", CODE)
	tom.leave()
	_pump()
	_expect(tom.state() == GameSession.State.ALONE and _names(host) == "Host", "cancel at once")
	_net.is_blocked = true
	tom.join("Tom", CODE)
	_pump(5.0)
	tom.leave()
	_pump(20.0)
	_expect(_could_not_connect.is_empty(), "the host reads about a visitor who canceled")
	_expect(_failures.is_empty() and _entered[tom] == 0, "cancel counts as a failure")


func _check_silence() -> void:
	_start_anew()
	var host: GameSession = _new_host()
	var tom: GameSession = _new_visitor("Tom")
	_net.is_silent = true
	_pump(9.9)
	_expect(tom.state() == GameSession.State.VISITING and host.players().size() == 2, "gone after 9.9 seconds")
	tom.step(_now + 0.2)
	_expect(tom.state() == GameSession.State.ALONE and tom.take_notice() == GameSession.Reason.LOST, "Tom hears nothing")
	_start_anew()
	host = _new_host()
	tom = _new_visitor("Tom")
	for turn: int in 3:
		_now += 9.0
		tom.moves.send_place(PackedByteArray([1]))
		host.moves.send_all(PackedByteArray([1]))
		for session: GameSession in _sessions:
			session.multiplayer.poll()
		_pump()
	_expect(tom.state() == GameSession.State.VISITING and _names(host) == "Host, Tom", "sending counts as silence")
	_net.is_silent = true
	host.step(_now + 10.1)
	_expect(_names(host) == "Host", "a silent visitor stays")


func _check_introducer_breaks() -> void:
	_start_anew()
	var host: GameSession = _new_host()
	var tom: GameSession = _new_visitor("Tom")
	var introducer: MadeUpNet.MadeUpIntroducer = host.introducer as MadeUpNet.MadeUpIntroducer
	introducer.cut()
	_net.next_code = "AAAAAA"
	_pump()
	_expect(host.state() == GameSession.State.HOSTING and tom.state() == GameSession.State.VISITING, "both play on")
	_pump(4.0)
	_expect(introducer.opened == 1, "tries again before 5 seconds")
	tom.moves.send_place(PackedByteArray([1]))
	host.moves.send_all(PackedByteArray([1]))
	_pump(1.1)
	_expect(introducer.opened == 2 and host.code() == CODE, "the same code: " + host.code())
	_expect(_new_visitor("Mia").state() == GameSession.State.VISITING, "nobody can join after a break")


func _check_again_and_again() -> void:
	_start_anew()
	var host: GameSession = _new_host()
	var tom: GameSession = _new_session()
	var nodes: int = Performance.get_monitor(Performance.OBJECT_NODE_COUNT) as int
	for turn: int in 10:
		tom.join("Tom", CODE)
		_pump()
		_expect(_names(host) == "Host, Tom" and _names(tom) == "Host, Tom", "join number %d" % turn)
		tom.leave()
		_pump()
	_expect(_entered[tom] == 10 and _names(host) == "Host", "ten times in and out")
	_expect(Performance.get_monitor(Performance.OBJECT_NODE_COUNT) as int == nodes, "nodes left over")
	_expect(_net.peers.size() == 1, "%d links left over" % (_net.peers.size() - 1))


func _check_sixteen() -> void:
	_start_anew()
	var host: GameSession = _new_host()
	for index: int in 14:
		_new_visitor("Player %d" % index)
	var one: GameSession = _new_session()
	var two: GameSession = _new_session()
	one.join("Tom", CODE)
	two.join("Mia", CODE)
	_pump()
	_expect(host.players().size() == 16, "%d players" % host.players().size())
	_expect(one.state() == GameSession.State.VISITING, "the 16th player")
	_expect(_failures.get(two) == GameSession.Reason.FULL, "the 17th player: %s" % _failures.get(two))
	one.leave()
	_pump()
	two.join("Mia", CODE)
	_pump()
	_expect(two.state() == GameSession.State.VISITING, "no room after one left")
