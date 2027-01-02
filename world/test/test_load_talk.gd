extends Node2D
## Load test of talking together on the full test level, as the host. Made-up players walk, each
## says 80 characters every second, and one talks with the NPC, whose answers grow; all
## through the real packets and rules. Only the network between is left out. `--count` is
## everybody on the map. Prints the time per frame and the bytes sent for talking. Run it in a
## real window with `--disable-vsync --fixed-fps 60`.

const LEVEL: PackedScene = preload("res://world/testplay_full_level.tscn")
const WARMUP_FRAMES: int = 300
const MEASURED_FRAMES: int = 900
const SECOND: int = 60
const WALK_START: Vector2 = Vector2(700.0, 552.0)
const WALK_LENGTH: float = 500.0
const WALK_SPEED: float = 120.0
const ANSWER: String = "The cave is east of the water. Watch out for the pits, they block the way. Walk around them and look for the mine carts that stand on the rails, then go on up."

var _count: int = 16
var _session: MadeUpSession
var _talks: MadeUpSession.CountedTalks
var _hud: LevelHud
var _others: OtherPlayers
var _packet: TalkPacket = TalkPacket.new(80, 160)
var _poses: Dictionary[int, MovePose] = {}
var _ticks: int = 0
var _number: int = 0
var _frame: int = 0
var _last_usec: int = 0
var _bytes_before: int = 0
var _frame_ms: PackedFloat64Array = PackedFloat64Array()


func _ready() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--count="):
			_count = argument.trim_prefix("--count=").to_int()
	set_process(false)
	set_physics_process(false)
	_start.call_deferred()


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	var took: float = (now - _last_usec) / 1000.0
	_last_usec = now
	_frame += 1
	if _frame == WARMUP_FRAMES:
		_bytes_before = _talks.bytes_sent
	elif _frame > WARMUP_FRAMES:
		_frame_ms.append(took)
		if _frame_ms.size() == MEASURED_FRAMES:
			_report()
			set_process(false)
			set_physics_process(false)
			_close.call_deferred()


func _physics_process(delta: float) -> void:
	_ticks += 1
	var is_place_due: bool = _ticks % 3 == 0
	if is_place_due:
		_number = (_number + 1) % MovePacket.NUMBERS
	for id: int in _poses:
		var pose: MovePose = _poses[id]
		if pose.place.x >= WALK_START.x + WALK_LENGTH:
			pose.direction = 4
		elif pose.place.x <= WALK_START.x:
			pose.direction = 0
		pose.place.x += WALK_SPEED * delta * (1.0 if pose.direction == 0 else -1.0)
		if is_place_due:
			_session.moves.place_came.emit(id, MovePacket.visitor(_others._others[id].round_number, _number, pose))
		# The first visitor asks the NPC instead.
		if id != 2 and (_ticks + id * 7) % SECOND == 0:
			_tell(id, TalkLine.said(("%d says this and that at %d " % [id, _ticks]).rpad(80, "word ")))
	_talk()


## A question every three seconds; its answer grows for two of them.
func _talk() -> void:
	var step: int = _ticks % (SECOND * 3)
	if _ticks == 1:
		_tell(2, TalkLine.in_talk(TalkLine.Kind.WANTS_TURN, 0))
	elif step == 30:
		_tell(2, TalkLine.in_talk(TalkLine.Kind.ASKED, 0, "where is the cave, and is it far from here?"))
	elif step > 30 and step < 150 and step % 6 == 0:
		_tell(2, TalkLine.in_talk(TalkLine.Kind.GROWING, 0, ANSWER.left(step), true))
	elif step == 150:
		_tell(2, TalkLine.in_talk(TalkLine.Kind.ANSWERED, 0, ANSWER, true))


func _tell(id: int, line: TalkLine) -> void:
	_talks.visitor_line_came.emit(id, _packet.to_host(line))


## The level asks for the session when it is ready, so the made-up one comes first.
func _start() -> void:
	_session = MadeUpSession.new(GameSession.State.HOSTING, _count)
	_session.stand_in(get_tree())
	_talks = _session.talks as MadeUpSession.CountedTalks
	var level: Node2D = LEVEL.instantiate()
	(level.get_node(^"Sorted/Player") as Player).position = WALK_START
	_hud = level.get_node(^"LevelHud")
	_others = level.get_node(^"OtherPlayers")
	# The game's time: with `--fixed-fps` it runs faster than the clock.
	var clock: Callable = func() -> float:
		return Engine.get_physics_frames() / float(Engine.physics_ticks_per_second)
	_others.clock = clock
	(_hud.get_node(^"SharedTalk") as SharedTalk).clock = clock
	add_child(level)
	_hud._menu.close()
	# The open panel is what costs most.
	_hud._top_bar._wanted = 200.0
	_hud._top_bar._layout()
	for id: int in _session.players():
		if id != _session.own_id():
			var pose: MovePose = MovePose.new()
			pose.is_moving = true
			pose.place = WALK_START + Vector2((id * 37) % int(WALK_LENGTH), 0.0)
			_poses[id] = pose
			_others.put(id, pose.place)
	set_process(true)
	set_physics_process(true)


## Sounds that still play when the game quits are reported as left over.
func _close() -> void:
	_hud.owner.free()
	for frame: int in SECOND:
		await get_tree().process_frame
	get_tree().quit()


func _report() -> void:
	_frame_ms.sort()
	var lines: int = _hud._chat_panel._count
	if lines < mini(100, _count * 5):
		push_error("load: only %d lines in the panel" % lines)
	if not _hud.npcs[0].is_speaking() or _session.put_backs() > _count * 3:
		push_error("load: no talk, or %d steps put back" % _session.put_backs())
	print("load: count=%d frame_ms median=%.2f p95=%.2f longest=%.2f sent_bytes_per_second=%d lines=%d panel=%.0f memory_mb=%.1f" % [
		_count, _frame_ms[floori(MEASURED_FRAMES * 0.5)], _frame_ms[floori(MEASURED_FRAMES * 0.95)], _frame_ms[-1],
		roundi((_talks.bytes_sent - _bytes_before) / (MEASURED_FRAMES / 60.0)), lines,
		_hud._top_bar.panel_height(), Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
	])
