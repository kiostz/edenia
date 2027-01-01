extends Node2D
## Load test of playing together on the full test level. Made-up players walk and jump on it;
## their places go through the real packets, step checks and drawing. Only the network between
## is left out. Prints the time per frame and the bytes sent per second. `--count` is everybody
## on the map, `--side` is host or visitor. Run it in a real window with
## `--disable-vsync --fixed-fps 60`.

const LEVEL: PackedScene = preload("res://world/testplay_full_level.tscn")
## Long enough for everyone to have set off.
const WARMUP_FRAMES: int = 300
const MEASURED_FRAMES: int = 600
## A row without anything in the way.
const WALK_START: Vector2 = Vector2(100.0, 552.0)
const WALK_LENGTH: float = 500.0
const TICKS_BETWEEN_JUMPS: int = 120

var _count: int = 16
var _is_host: bool = true
var _session: MadeUpSession
var _player: Player
var _walkers: Array[Walker] = []
var _ticks: int = 0
var _number: int = 0
var _frame: int = 0
var _last_usec: int = 0
var _frame_ms: PackedFloat64Array = PackedFloat64Array()
var _bytes_before: int = 0


func _ready() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--count="):
			_count = argument.trim_prefix("--count=").to_int()
		elif argument.begins_with("--side="):
			_is_host = argument == "--side=host"
	set_process(false)
	set_physics_process(false)
	_start.call_deferred()


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	_frame += 1
	if _frame == WARMUP_FRAMES:
		_bytes_before = _session.sent_bytes()
	elif _frame > WARMUP_FRAMES:
		_frame_ms.append((now - _last_usec) / 1000.0)
	_last_usec = now
	if _frame_ms.size() == MEASURED_FRAMES:
		_report()
		set_process(false)
		set_physics_process(false)
		get_tree().quit()


func _physics_process(delta: float) -> void:
	for walker: Walker in _walkers:
		walker.tick(delta, _ticks, _player.tuning.walk_speed)
	_ticks += 1
	@warning_ignore("integer_division")
	if _ticks % (Engine.physics_ticks_per_second / OtherPlayers.TUNING.places_per_second) != 0:
		return
	_number = (_number + 1) % MovePacket.NUMBERS
	if _is_host:
		for walker: Walker in _walkers:
			_session.moves.place_came.emit(walker.id, MovePacket.visitor(0, _number, walker.pose))
		return
	# A visitor drops packets with more players than a map can have, so more come in parts.
	var most: int = OtherPlayers.TUNING.most_players
	for first: int in range(0, _walkers.size(), most):
		var part: Array[Walker] = _walkers.slice(first, first + most)
		var bytes: PackedByteArray = MovePacket.all(_number, part.size())
		for index: int in part.size():
			MovePacket.put_player(bytes, index, part[index].id, part[index].pose)
		_session.moves.all_came.emit(bytes)


## The level asks for the session when it is ready, so the made-up one comes first.
func _start() -> void:
	var state: GameSession.State = GameSession.State.HOSTING if _is_host else GameSession.State.VISITING
	_session = MadeUpSession.new(state, _count)
	_session.stand_in(get_tree())

	var level: Node2D = LEVEL.instantiate()
	_player = level.get_node(^"Sorted/Player")
	_player.position = WALK_START
	var old: OtherPlayers = level.get_node(^"OtherPlayers")
	var others: TimedOtherPlayers = TimedOtherPlayers.new()
	others.player = _player
	others.sorted = old.sorted
	old.replace_by(others)
	old.free()
	add_child(level)
	(level.get_node(^"LevelHud/GameMenu") as GameMenu).close()
	for id: int in _session.players():
		if id != _session.own_id():
			_walkers.append(Walker.new(id, _walkers.size() * 2))
	set_process(true)
	set_physics_process(true)


func _report() -> void:
	var shown: int = 0
	for other: Node in _player.get_parent().get_children():
		if other is OtherPlayer and (other as OtherPlayer).visible:
			shown += 1
	if shown != _count - 1:
		push_error("load: %d of %d others are shown" % [shown, _count - 1])
	if _session.put_backs() > 0:
		push_error("load: %d steps were put back" % _session.put_backs())
	_frame_ms.sort()
	var seconds: float = MEASURED_FRAMES / 60.0
	print("load: count=%d side=%s frame_ms median=%.2f p95=%.2f memory_mb=%.1f sent_bytes_per_second=%d" % [
		_count, "host" if _is_host else "visitor",
		_frame_ms[floori(MEASURED_FRAMES * 0.5)], _frame_ms[floori(MEASURED_FRAMES * 0.95)],
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		roundi((_session.sent_bytes() - _bytes_before) / seconds),
	])


## Walks to and fro along the free row, and jumps now and then.
class Walker extends RefCounted:
	var id: int
	var pose: MovePose = MovePose.new()
	var _wait: int
	var _motion: JumpMotion = JumpMotion.new(32.0, 0.55)

	func _init(own_id: int, wait: int) -> void:
		id = own_id
		_wait = wait
		pose.place = WALK_START

	func tick(delta: float, ticks: int, speed: float) -> void:
		if ticks < _wait:
			return
		if pose.place.x >= WALK_START.x + WALK_LENGTH:
			pose.direction = 4
		elif pose.place.x <= WALK_START.x:
			pose.direction = 0
		pose.is_moving = true
		pose.place.x += speed * delta * (1.0 if pose.direction == 0 else -1.0)
		_motion.step(delta, (ticks - _wait) % TICKS_BETWEEN_JUMPS == 0, 0.0)
		pose.feet = _motion.feet
		pose.state = _motion.state


## Goes by the game's time: with `--fixed-fps` that runs faster than the clock.
class TimedOtherPlayers extends OtherPlayers:
	func _clock() -> float:
		return Engine.get_physics_frames() / float(Engine.physics_ticks_per_second)
