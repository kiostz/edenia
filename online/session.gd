class_name GameSession
extends Node
## Whether this device plays alone, hosts or visits, who is here, and the connection. It
## reports what happened and knows no map, player or screen. The autoload is called `Session`;
## reach it through a typed reference to `/root/Session`.

signal state_changed
## Someone came or left, or the code changed.
signal players_changed
## Hosting or joining didn't work out. Nothing else changed.
signal failed(reason: Reason)
## On the host: a visitor got no direct link.
signal someone_failed(player_name: String)
## Hosting or visiting began. The level has to be loaded anew.
signal entered
## It ended; `take_notice()` says why. The level has to be loaded anew.
signal left

enum State { ALONE, OPENING, HOSTING, JOINING, VISITING }
enum Reason {
	NONE, NO_MAP, FULL, NAME_TAKEN, OTHER_VERSION, NO_SERVICE, NO_LINK, HOST_CLOSED, LOST,
}

const HOST: int = MultiplayerPeer.TARGET_PEER_SERVER
const TUNING: OnlineTuning = preload("res://online/online_tuning.tres")
## What a visitor says first: the version in this many bytes, then the name.
const VERSION_SIZE: int = 2
const MOST_HELLO: int = 256
## The host's answer is one of `JoinCheck.Answer`, or this.
const CLOSING: int = 255
## Seconds in which a refused visitor can read why.
const REFUSED_TIME: float = 1.0

## Made-up ones can take their place before this node is ready.
var introducer: Introducer = Introducer.new(TUNING.introducer_limit)
var links: DirectLinks = DirectLinks.new()
var moves: Moves
var changes: Changes
var talks: Talks

var _line: LateLine
var _state: State = State.ALONE
var _code: String = ""
var _name: String = ""
var _now: float = 0.0
## Everyone here by number, the host first.
var _players: Dictionary[int, String] = {}
## When something last came from them: each visitor on the host, the host on a visitor's device.
var _heard: Dictionary[int, float] = {}
## Visitors on their way in, on the host. On a visitor's device that is the host alone.
var _newcomers: Dictionary[int, Newcomer] = {}
## Links that ended. They are dropped outside of the callbacks that say so.
var _ended_links: Array[int] = []
var _end_reason: Reason = Reason.NONE
var _notice: Reason = Reason.NONE
var _retry_at: float = INF
var _address: String = TUNING.introducer

@onready var _api: SceneMultiplayer = multiplayer as SceneMultiplayer


static func text_of(reason: Reason, player_name: String) -> String:
	match reason:
		Reason.NO_MAP:
			return "No map has this code."
		Reason.FULL:
			return "This map is full (%d players)." % TUNING.most_players
		Reason.NAME_TAKEN:
			return "Someone named %s is already here." % player_name
		Reason.OTHER_VERSION:
			return "You and the host have different versions of the game."
		Reason.NO_SERVICE:
			return "Couldn't reach the code service. Check your internet."
		Reason.NO_LINK:
			return (
				"Couldn't connect directly. A router is blocking the link between you and the host."
				+ " Try the same Wi-Fi, or another network such as mobile data."
			)
		Reason.HOST_CLOSED:
			return "The host closed the map."
		Reason.LOST:
			return "Lost the connection to the host."
	return ""


func _ready() -> void:
	if OS.is_debug_build():
		for argument: String in OS.get_cmdline_user_args():
			if argument.begins_with("--introducer="):
				_address = argument.trim_prefix("--introducer=")
			elif argument == "--no-direct-link":
				links.is_blocked = true
	_line = LateLine.new()
	add_child(_line)
	moves = Moves.new()
	moves.line = _line
	moves.name = "Moves"
	add_child(moves)
	changes = Changes.new()
	changes.line = _line
	changes.name = "Changes"
	add_child(changes)
	talks = Talks.new()
	talks.line = _line
	talks.name = "Talks"
	add_child(talks)
	moves.place_came.connect(func(id: int, _bytes: PackedByteArray) -> void: _hear(id))
	moves.all_came.connect(func(_bytes: PackedByteArray) -> void: _hear(HOST))
	introducer.told.connect(_on_told)
	introducer.ended.connect(_on_introducer_ended)
	links.wants_to_send.connect(introducer.send)
	_api.server_relay = false
	_api.auth_timeout = TUNING.hello_limit
	_api.auth_callback = _on_auth
	_api.peer_authenticating.connect(_on_peer_authenticating)
	_api.peer_authentication_failed.connect(_on_peer_gone)
	_api.peer_connected.connect(_on_peer_connected)
	_api.peer_disconnected.connect(_on_peer_gone)
	_api.server_disconnected.connect(_end_soon.bind(Reason.LOST))


func _process(_delta: float) -> void:
	step(Time.get_ticks_msec() / 1000.0)


func _exit_tree() -> void:
	# The others are told, and the links let go of, before the game closes.
	if _state != State.ALONE:
		_let_go()


func state() -> State:
	return _state


func is_together() -> bool:
	return _state == State.HOSTING or _state == State.VISITING


func is_host() -> bool:
	return _state == State.HOSTING


func code() -> String:
	return _code


## The name this device's player joined or hosted with last.
func own_name() -> String:
	return _name


## This device's player. 1 for the host, and alone.
func own_id() -> int:
	return _api.get_unique_id()


## Everyone here by number, the host first. Don't change it.
func players() -> Dictionary[int, String]:
	return _players


## False in a build without the add-on.
func can_play() -> bool:
	return links.is_available()


## Why it ended, once: for the level that is loaded after `left`.
func take_notice() -> Reason:
	var notice: Reason = _notice
	_notice = Reason.NONE
	return notice


func host(player_name: String) -> void:
	if _state == State.ALONE and can_play():
		_begin(State.OPENING, player_name, "")
		introducer.open(_address + "/host", _now)


func join(player_name: String, typed_code: String) -> void:
	if _state == State.ALONE and can_play():
		_begin(State.JOINING, player_name, JoinCode.clean(typed_code))
		introducer.open(_address + "/join/" + _code, _now)


## Stops whatever goes on: opening, joining, hosting or visiting.
func leave() -> void:
	_end(Reason.NONE)


## What the host sent can't be used.
func give_up() -> void:
	_end_soon(Reason.LOST)


## Everything that depends on the time. `now` is in seconds.
func step(now: float) -> void:
	_now = now
	if _state == State.ALONE:
		return
	introducer.step(now)
	if _state == State.HOSTING:
		_step_host()
	elif _state == State.JOINING or _state == State.VISITING:
		_step_visitor()
	for id: int in _ended_links:
		links.drop(id)
	_ended_links.clear()
	if _end_reason != Reason.NONE:
		_end(_end_reason)


func _begin(next: State, player_name: String, typed_code: String) -> void:
	_state = next
	_name = JoinCheck.clean_name(player_name)
	_code = typed_code
	_end_reason = Reason.NONE
	_notice = Reason.NONE
	state_changed.emit()


func _step_host() -> void:
	if _now >= _retry_at:
		_retry_at = INF
		introducer.open(_address + "/host?again=" + _code, _now)
	for id: int in _newcomers.keys():
		var newcomer: Newcomer = _newcomers[id]
		if _now >= newcomer.drop_at:
			_forget(id)
		elif not newcomer.is_linked and _has_no_link(id):
			_fail_newcomer(id)
	for id: int in _heard.keys():
		if _now - _heard[id] > TUNING.silence_limit:
			_forget(id)


func _step_visitor() -> void:
	if _newcomers.has(HOST) and not _newcomers[HOST].is_linked and _has_no_link(HOST):
		introducer.send("failed", HOST, "")
		_end_soon(Reason.NO_LINK)
	elif _heard.has(HOST) and _now - _heard[HOST] > TUNING.silence_limit:
		_end_soon(Reason.LOST)


func _has_no_link(id: int) -> bool:
	return _now - _newcomers[id].since > TUNING.link_limit or links.has_failed(id)


func _hear(id: int) -> void:
	if _heard.has(id):
		_heard[id] = _now


## Ends it at the next step: not in the middle of a callback from the connection itself. The
## first reason counts.
func _end_soon(reason: Reason) -> void:
	if _end_reason == Reason.NONE and _state != State.ALONE:
		_end_reason = reason


func _end(reason: Reason) -> void:
	if _state == State.ALONE:
		return
	var was_together: bool = is_together()
	_let_go()
	state_changed.emit()
	if was_together:
		_notice = reason
		left.emit()
	elif reason != Reason.NONE:
		failed.emit(reason)


## Tells the others, ends every connection and is alone again.
func _let_go() -> void:
	if _state == State.HOSTING:
		for id: int in _newcomers:
			if _newcomers[id].is_linked:
				_api.send_auth(id, PackedByteArray([CLOSING]))
		if not _heard.is_empty():
			_take_goodbye.rpc()
	_state = State.ALONE
	_line.clear()
	changes.forget_all()
	introducer.close()
	links.close()
	_api.multiplayer_peer = OfflineMultiplayerPeer.new()
	_players.clear()
	_heard.clear()
	_newcomers.clear()
	_ended_links.clear()
	_retry_at = INF
	_end_reason = Reason.NONE


# The introducer


func _on_told(type: String, id: int, data: String) -> void:
	if type == "code" and JoinCode.is_complete(data):
		_code = data
		if _state == State.OPENING:
			_start_hosting()
		else:
			players_changed.emit()
	elif _state == State.HOSTING and id > HOST:
		_on_told_host(type, id, data)
	elif _state == State.JOINING:
		if type == "id" and id > HOST and _newcomers.is_empty():
			_start_link(id)
		else:
			links.take(type, HOST, data)


func _on_told_host(type: String, id: int, data: String) -> void:
	if type == "join":
		if not _newcomers.has(id) and not _players.has(id) and links.add(id):
			_newcomers[id] = Newcomer.new(_now)
	elif not _newcomers.has(id) or _newcomers[id].is_linked:
		return
	elif type == "name":
		_newcomers[id].player_name = JoinCheck.clean_name(data)
	elif type == "failed":
		_fail_newcomer(id)
	elif type == "gone":
		_forget(id)
	else:
		links.take(type, id, data)


func _on_introducer_ended(reason: String) -> void:
	if _state == State.HOSTING:
		_retry_at = _now + TUNING.introducer_retry
	elif _state == State.OPENING:
		_end_soon(Reason.NO_SERVICE)
	elif _state == State.JOINING and not (_newcomers.has(HOST) and _newcomers[HOST].is_linked):
		match reason:
			"no_map":
				_end_soon(Reason.NO_MAP)
			"host_left":
				_end_soon(Reason.HOST_CLOSED)
			_:
				_end_soon(Reason.NO_SERVICE)


func _start_hosting() -> void:
	var peer: MultiplayerPeer = links.start_host()
	if peer == null:
		_end_soon(Reason.NO_LINK)
		return
	_api.multiplayer_peer = peer
	_players[HOST] = _name
	_state = State.HOSTING
	state_changed.emit()
	entered.emit()


func _start_link(id: int) -> void:
	_newcomers[HOST] = Newcomer.new(_now)
	introducer.send("name", HOST, _name)
	var peer: MultiplayerPeer = links.start_visitor(id)
	if peer == null:
		_end_soon(Reason.NO_LINK)
	else:
		_api.multiplayer_peer = peer


# The direct link, before a visitor is let in


func _on_peer_authenticating(id: int) -> void:
	if not _newcomers.has(id):
		_ended_links.append(id)
		return
	_newcomers[id].is_linked = true
	if _state == State.JOINING:
		var hello: PackedByteArray = PackedByteArray()
		hello.resize(VERSION_SIZE)
		hello.encode_u16(0, TUNING.version)
		hello.append_array(_name.to_utf8_buffer())
		_api.send_auth(HOST, hello)


func _on_auth(id: int, bytes: PackedByteArray) -> void:
	if _state == State.HOSTING:
		_answer(id, bytes)
	elif _state == State.JOINING and id == HOST and bytes.size() == 1:
		match bytes[0]:
			JoinCheck.Answer.WELCOME:
				_api.complete_auth(HOST)
			JoinCheck.Answer.OTHER_VERSION:
				_end_soon(Reason.OTHER_VERSION)
			JoinCheck.Answer.FULL:
				_end_soon(Reason.FULL)
			JoinCheck.Answer.NAME_TAKEN:
				_end_soon(Reason.NAME_TAKEN)
			CLOSING:
				_end_soon(Reason.HOST_CLOSED)
			_:
				_end_soon(Reason.LOST)


func _answer(id: int, hello: PackedByteArray) -> void:
	if not _newcomers.has(id) or _newcomers[id].is_answered:
		return
	var newcomer: Newcomer = _newcomers[id]
	newcomer.is_answered = true
	if hello.size() < VERSION_SIZE or hello.size() > MOST_HELLO:
		newcomer.drop_at = _now
		return
	var player_name: String = JoinCheck.clean_name(
		hello.slice(VERSION_SIZE).get_string_from_utf8()
	)
	var answer: JoinCheck.Answer = JoinCheck.answer(
		TUNING, hello.decode_u16(0), player_name, _players.values()
	)
	_api.send_auth(id, PackedByteArray([answer]))
	if answer == JoinCheck.Answer.WELCOME:
		# From now on the name and the place are taken.
		_players[id] = player_name
		_api.complete_auth(id)
	else:
		newcomer.drop_at = _now + REFUSED_TIME


func _on_peer_connected(id: int) -> void:
	_newcomers.erase(id)
	_heard[id] = _now
	if _state == State.HOSTING:
		_tell_players()


## A link ended, whether its visitor was let in or not.
func _on_peer_gone(id: int) -> void:
	if _state == State.HOSTING:
		_forget(id)
	else:
		_end_soon(Reason.LOST)


func _fail_newcomer(id: int) -> void:
	var player_name: String = _newcomers[id].player_name
	_forget(id)
	someone_failed.emit("Someone" if player_name.is_empty() else player_name)


func _forget(id: int) -> void:
	_newcomers.erase(id)
	_heard.erase(id)
	if not id in _ended_links:
		_ended_links.append(id)
	if _players.erase(id):
		_tell_players()


func _tell_players() -> void:
	_take_players.rpc(PackedInt32Array(_players.keys()), PackedStringArray(_players.values()))
	players_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _take_players(ids: PackedInt32Array, names: PackedStringArray) -> void:
	if ids.size() != names.size() or ids.size() > TUNING.most_players or not _heard.has(HOST):
		return
	_players.clear()
	for index: int in ids.size():
		_players[ids[index]] = JoinCheck.clean_name(names[index])
	if _state == State.JOINING:
		introducer.close()
		_state = State.VISITING
		state_changed.emit()
		entered.emit()
	players_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _take_goodbye() -> void:
	_end_soon(Reason.HOST_CLOSED)


class Newcomer extends RefCounted:
	var player_name: String = ""
	var since: float
	## The direct link is there.
	var is_linked: bool = false
	var is_answered: bool = false
	var drop_at: float = INF

	func _init(now: float) -> void:
		since = now
