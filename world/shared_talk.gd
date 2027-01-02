class_name SharedTalk
extends Node
## What players say, shared with everyone on the map. It sends this player's lines, and reports
## the lines of others. On the host it also decides who talks with which NPC, and passes the
## lines of visitors on. Alone it sends nothing, and the player always gets the turn.
##
## The own lines aren't reported back: whoever sends one shows it at once. NPCs are numbers
## in the level's list.

## Someone else said something, or the host ended a talk. Never from a muted player.
signal heard(line: TalkLine)
## This player may talk with the NPC now.
signal turn_given(npc: int)
## The host ended this player's talk: they were silent for too long.
signal turn_lost(npc: int)
## Who talks with the NPC changed, this player included.
signal turn_changed(npc: int)

const TUNING: OnlineTuning = preload("res://online/online_tuning.tres")
const NO_NPC: int = -1

@export var chat_tuning: ChatTuning
@export var ai_tuning: AiTuning
@export var npc_tuning: NpcTuning

## This device's time in seconds. Checks that run faster than it set their own.
var clock: Callable = func() -> float: return Time.get_ticks_usec() / 1000000.0

var _npc_count: int = 0
var _is_together: bool = false
var _packet: TalkPacket
## Who talks with which NPC, as this device knows it.
var _talkers: Dictionary[int, int] = {}
## The NPC this player waits for.
var _wanted: int = NO_NPC
## The NPC this player talks with.
var _own_npc: int = NO_NPC
var _muted: Dictionary[String, bool] = {}
## The own one; on the host also one for each visitor.
var _queues: Dictionary[int, TalkQueue] = {}
## Only the host uses it.
var _turns: TalkTurns

@onready var _session: GameSession = get_node(^"/root/Session")


func _ready() -> void:
	_is_together = _session.is_together()
	set_physics_process(_is_together)
	if not _is_together:
		return
	_packet = TalkPacket.new(chat_tuning.max_length, ai_tuning.reply_length)
	_turns = TalkTurns.new(npc_tuning.silence_limit)
	_queues[_session.own_id()] = TalkQueue.new(TUNING)
	if _session.is_host():
		_session.talks.visitor_line_came.connect(_on_visitor_line_came)
		_session.changes.ready_came.connect(_on_visitor_ready)
		_session.players_changed.connect(_on_players_changed)
	else:
		_session.talks.host_line_came.connect(_on_host_line_came)


func _exit_tree() -> void:
	if not _is_together:
		return
	# Which of them are connected depends on what this device was, not on what it is now.
	for each: Array in [
		[_session.talks.visitor_line_came, _on_visitor_line_came],
		[_session.changes.ready_came, _on_visitor_ready],
		[_session.players_changed, _on_players_changed],
		[_session.talks.host_line_came, _on_host_line_came],
	]:
		var from: Signal = each[0]
		var to: Callable = each[1]
		if from.is_connected(to):
			from.disconnect(to)


func _physics_process(_delta: float) -> void:
	# It ended, and the level is about to be loaded anew.
	if not _session.is_together():
		return
	var now: float = clock.call()
	for id: int in _queues:
		_let_out(id, now)
	if _session.is_host():
		var npc: int = _turns.silent(now)
		if npc != NO_NPC:
			_end_turn(npc, _turns.player_of(npc))


func setup(npc_count: int) -> void:
	_npc_count = npc_count


## What the panel calls this player.
func own_name() -> String:
	return name_of(_session.own_id()) if _is_together else ChatPanel.LOCAL_NAME


## Empty for someone who isn't here.
func name_of(id: int) -> String:
	return _session.players().get(id, "")


## Name of the other player who talks with `npc`, or nothing.
func other_talker(npc: int) -> String:
	var id: int = _talkers.get(npc, TalkLine.NOBODY)
	return "" if id == _session.own_id() else name_of(id)


func say(text: String) -> void:
	_send(TalkLine.said(text))


## `turn_given` comes when this player may talk, or nothing if someone else was first.
func want_turn(npc: int) -> void:
	if not _is_together:
		_own_npc = npc
		turn_given.emit(npc)
	elif _wanted != npc:
		_wanted = npc
		_send(TalkLine.in_talk(TalkLine.Kind.WANTS_TURN, npc))


## Gives the turn back: the talk is over, or never began.
func end_talk() -> void:
	if _own_npc != NO_NPC:
		_send(TalkLine.in_talk(TalkLine.Kind.ENDED, _own_npc))
		_own_npc = NO_NPC


func ask(text: String) -> void:
	_send(TalkLine.in_talk(TalkLine.Kind.ASKED, _own_npc, text))


## The NPC's answer to this player, so far or whole.
func answer(text: String, is_finished: bool, is_by_ai: bool) -> void:
	var kind: TalkLine.Kind = TalkLine.Kind.ANSWERED if is_finished else TalkLine.Kind.GROWING
	_send(TalkLine.in_talk(kind, _own_npc, text, is_by_ai))


## Only on this device. It goes by the name, so it still holds when they come back.
func set_muted(id: int, is_muted_now: bool) -> void:
	if is_muted_now:
		_muted[name_of(id).to_lower()] = true
	else:
		_muted.erase(name_of(id).to_lower())


func is_muted(id: int) -> bool:
	return _muted.has(name_of(id).to_lower())


func _send(line: TalkLine) -> void:
	if not _is_together or not _session.is_together():
		return
	line.sender = _session.own_id()
	var now: float = clock.call()
	_queues[line.sender].add(line, now)
	_let_out(line.sender, now)


func _let_out(id: int, now: float) -> void:
	var line: TalkLine = _queues[id].next(now)
	while line != null:
		if _session.is_host():
			_judge(line, now)
		else:
			_session.talks.send_to_host(_packet.to_host(line))
		line = _queues[id].next(now)


func _take(line: TalkLine) -> void:
	match line.kind:
		TalkLine.Kind.TURN_OF:
			_talkers[line.npc] = line.sender
			_take_turn(line)
			turn_changed.emit(line.npc)
		TalkLine.Kind.ENDED:
			_talkers.erase(line.npc)
			if line.sender == _session.own_id() and _own_npc == line.npc:
				_own_npc = NO_NPC
				turn_lost.emit(line.npc)
			else:
				heard.emit(line)
			turn_changed.emit(line.npc)
		_:
			if not name_of(line.sender).is_empty() and not is_muted(line.sender):
				heard.emit(line)


func _take_turn(line: TalkLine) -> void:
	var was_wanted: bool = _wanted == line.npc
	if was_wanted:
		_wanted = NO_NPC
	if line.sender != _session.own_id() or _own_npc == line.npc:
		return
	_own_npc = line.npc
	if was_wanted:
		turn_given.emit(line.npc)
	else:
		end_talk()


func _on_host_line_came(bytes: PackedByteArray) -> void:
	var line: TalkLine = _packet.read_host(bytes)
	if line != null and line.npc < maxi(1, _npc_count):
		_take(line)


# On the host


func _on_visitor_line_came(id: int, bytes: PackedByteArray) -> void:
	if not _session.players().has(id):
		return
	var line: TalkLine = _packet.read_visitor(bytes, id)
	if line == null or (line.kind != TalkLine.Kind.SAID and line.npc >= _npc_count):
		return
	if not _queues.has(id):
		_queues[id] = TalkQueue.new(TUNING)
	var now: float = clock.call()
	_queues[id].add(line, now)
	_let_out(id, now)


func _judge(line: TalkLine, now: float) -> void:
	match line.kind:
		TalkLine.Kind.SAID:
			_tell_others(line)
		TalkLine.Kind.WANTS_TURN:
			if _turns.take(line.npc, line.sender, now):
				_tell_all(_turn_of(line.npc))
			elif _turns.player_of(line.npc) != TalkLine.NOBODY:
				_tell(line.sender, _turn_of(line.npc))
		TalkLine.Kind.ASKED:
			if _turns.ask(line.npc, line.sender, now):
				_tell_others(line)
		TalkLine.Kind.GROWING, TalkLine.Kind.ANSWERED:
			if _turns.answer(line.npc, line.sender, line.kind == TalkLine.Kind.ANSWERED, now):
				_tell_others(line)
		TalkLine.Kind.ENDED:
			_end_turn(line.npc, line.sender)


func _end_turn(npc: int, player: int) -> void:
	if _turns.end(npc, player):
		var line: TalkLine = TalkLine.in_talk(TalkLine.Kind.ENDED, npc)
		line.sender = player
		_tell_all(line)


func _turn_of(npc: int) -> TalkLine:
	var line: TalkLine = TalkLine.in_talk(TalkLine.Kind.TURN_OF, npc)
	line.sender = _turns.player_of(npc)
	return line


## Everyone but the one who said it.
func _tell_others(line: TalkLine) -> void:
	var bytes: PackedByteArray = _packet.from_host(line)
	for id: int in _session.players():
		if id != line.sender and id != _session.own_id():
			_session.talks.send_to_visitor(id, bytes)
	if line.sender != _session.own_id():
		_take(line)


func _tell_all(line: TalkLine) -> void:
	for id: int in _session.players():
		_tell(id, line)


func _tell(id: int, line: TalkLine) -> void:
	if id == _session.own_id():
		_take(line)
	else:
		_session.talks.send_to_visitor(id, _packet.from_host(line))


## Their level is there now. What was said before isn't told.
func _on_visitor_ready(id: int) -> void:
	for npc: int in _turns.taken():
		_tell(id, _turn_of(npc))


func _on_players_changed() -> void:
	for npc: int in _turns.taken():
		if not _session.players().has(_turns.player_of(npc)):
			_end_turn(npc, _turns.player_of(npc))
	for id: int in _queues.keys():
		if not _session.players().has(id):
			_queues.erase(id)
