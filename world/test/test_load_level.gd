extends Node2D
## Load test of the full test level: standing, walking, and 1, 64 or all objects changed in
## each frame. Prints the time per frame for each phase. `--count` is the number of
## squares: 1440 is the level once, 5760 four times (2 by 2). Run it in a real window with
## `--disable-vsync --fixed-fps 60`.

const WARMUP_FRAMES: int = 60
const MEASURED_FRAMES: int = 300
const PHASES: Array[String] = ["standing", "walking", "change_1", "change_64", "change_all"]
const WALL: Vector2i = Vector2i(23, 4)
const SIGN: Vector2i = Vector2i(9, 2)
## A row without anything in the way for the whole walk, as the player's position.
const WALK_START: Vector2 = Vector2(100.0, 552.0)

var _count: int = 0
var _phase: int = 0
## Frames since this phase began. The first phase starts with the warm-up.
var _frame: int = -WARMUP_FRAMES
var _last_usec: int = 0
var _frame_ms: PackedFloat64Array = PackedFloat64Array()
var _cells: Array[Vector2i] = []
var _next_cell: int = 0
var _swapped: bool = false

@onready var _objects: TileMapLayer = $TestplayFullLevel/Sorted/Objects
@onready var _player: Player = $TestplayFullLevel/Sorted/Player
@onready var _camera: Camera2D = $TestplayFullLevel/Sorted/Player/Camera2D


func _ready() -> void:
	var ground: TileMapLayer = $TestplayFullLevel/Ground
	var map: Vector2i = ground.get_used_rect().size
	_count = map.x * map.y
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--count="):
			_count = argument.trim_prefix("--count=").to_int()
	if _count == map.x * map.y * 4:
		for layer: TileMapLayer in [ground, $TestplayFullLevel/Decoration, _objects]:
			_copy_two_by_two(layer, map)
		_camera.limit_right *= 2
		_camera.limit_bottom *= 2
		($TestplayFullLevel/Edges/Right as Node2D).position.x *= 2.0
		($TestplayFullLevel/Edges/Bottom as Node2D).position.y *= 2.0
	elif _count != map.x * map.y:
		push_error("load: --count must be %d or %d" % [map.x * map.y, map.x * map.y * 4])
	_cells = _objects.get_used_cells()
	_player.set_physics_process(false)
	_player.position = WALK_START


func _physics_process(delta: float) -> void:
	var walking: bool = PHASES[_phase] == "walking" and _frame > 0
	_player.tick(delta, Vector2.RIGHT if walking else Vector2.ZERO, false)


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	if _frame > 0:
		_frame_ms.append((now - _last_usec) / 1000.0)
	_last_usec = now
	if _frame_ms.size() == MEASURED_FRAMES:
		_report()
		_phase += 1
		_frame = 0
		_frame_ms.clear()
		if _phase == PHASES.size():
			set_process(false)
			set_physics_process(false)
			get_tree().quit()
			return
	if _frame >= 0:
		match PHASES[_phase]:
			"change_1":
				_change(1)
			"change_64":
				_change(64)
			"change_all":
				_change(_cells.size())
	_frame += 1


func _copy_two_by_two(layer: TileMapLayer, map: Vector2i) -> void:
	for cell: Vector2i in layer.get_used_cells():
		for shift: Vector2i in [Vector2i(map.x, 0), Vector2i(0, map.y), map]:
			layer.set_cell(
				cell + shift, layer.get_cell_source_id(cell), layer.get_cell_atlas_coords(cell),
				layer.get_cell_alternative_tile(cell)
			)


## Swaps the next `count` objects for a wall; the round after that for a sign.
func _change(count: int) -> void:
	for i: int in count:
		_objects.set_cell(_cells[_next_cell], 0, SIGN if _swapped else WALL)
		_next_cell += 1
		if _next_cell == _cells.size():
			_next_cell = 0
			_swapped = not _swapped


func _report() -> void:
	if PHASES[_phase] == "walking" and _player.position.x < WALK_START.x + 500.0:
		push_error("load: the player was stopped at %s" % _player.position)
	_frame_ms.sort()
	print("load: count=%d phase=%s frame_ms median=%.2f p95=%.2f memory_mb=%.1f" % [
		_count, PHASES[_phase],
		_frame_ms[floori(MEASURED_FRAMES * 0.5)], _frame_ms[floori(MEASURED_FRAMES * 0.95)],
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
	])
