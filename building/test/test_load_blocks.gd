extends Node2D
## Load test: time per frame on the full test level after `--count` squares were changed by
## placing and breaking: 1440 is every square of the level once, 5760 a map of four times
## that. Run it in a real window with `--disable-vsync --fixed-fps 60` and `-- --count=<n>`.

const LIST: ItemCatalog = preload("res://items/item_catalog.tres")
const WARMUP_FRAMES: int = 60
## Of each phase, so that a run samples more than 10 seconds.
const MEASURED_MS: float = 2000.0
const PHASES: Array[String] = [
	"still", "walking", "smoke", "preview moving", "32 damaged", "1 changing", "64 changing", "all at once",
]
## "all at once" changes every square this often, so the frames after it show too.
const ALL_EVERY: int = 30
const TURN_FRAMES: int = 60
const START: Vector2i = Vector2i(10, 12)

## Used when no --count is given.
@export var expected_count: int = 1440

var _count: int = 0
var _phase: int = 0
var _frame: int = -WARMUP_FRAMES
var _last_usec: int = 0
var _measured_ms: float = 0.0
var _times: PackedFloat64Array = PackedFloat64Array()
var _cells: Array[Vector2i] = []
var _next: int = 0
var _slowest: Vector2 = Vector2.ZERO
var _blocks: Array[BlockKind] = []

@onready var _ground: TileMapLayer = $TestplayFullLevel/Ground
@onready var _objects: TileMapLayer = $TestplayFullLevel/Sorted/Objects
@onready var _player: Player = $TestplayFullLevel/Sorted/Player
@onready var _work: BlockWork = $TestplayFullLevel/BlockWork
@onready var _rules: BlockRules = ($TestplayFullLevel/SharedMap as SharedMap).block_rules
@onready var _hud: LevelHud = $TestplayFullLevel/LevelHud


func _ready() -> void:
	_count = expected_count
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--count="):
			_count = argument.trim_prefix("--count=").to_int()
	# One tile wide, so each square has its own block.
	for id: StringName in [&"stool", &"table", &"crate", &"pot", &"chest", &"lamp_post", &"mailpost"]:
		_blocks.append(LIST.find(id) as BlockKind)
	var map: Vector2i = _ground.get_used_rect().size
	var wide: int = map.x * (2 if _count > map.x * map.y else 1)
	for index: int in _count:
		@warning_ignore("integer_division")
		var cell: Vector2i = Vector2i(index % wide, index / wide)
		_cells.append(cell)
		_ground.set_cell(cell, 0, _ground.get_cell_atlas_coords(START))
		_objects.erase_cell(cell)
	for cell: Vector2i in _cells:
		_change(cell)
	# Room for the player to walk to and fro.
	for x: int in range(-3, 4):
		for y: int in range(-1, 2):
			_objects.erase_cell(START + Vector2i(x, y))
	_player.global_position = (Vector2(START) + Vector2(0.5, 0.5)) * 64.0
	_hud._inventory.add(_blocks[2], 100)
	_hud._hotbar.choose(_blocks[2])


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	if _frame > 0:
		_times.append((now - _last_usec) / 1000.0)
		_measured_ms += _times[-1]
		if _times[-1] > _slowest.y:
			_slowest = Vector2(_frame, _times[-1])
	_last_usec = now
	_frame += 1
	_change_things()
	if _measured_ms >= MEASURED_MS:
		_report()
		_times.clear()
		_measured_ms = 0.0
		_frame = -WARMUP_FRAMES
		_phase += 1
		_player.global_position = (Vector2(START) + Vector2(0.5, 0.5)) * 64.0
		Input.action_release(&"move_right")
		Input.action_release(&"move_left")
		if _phase == PHASES.size():
			set_process(false)
			get_tree().quit()


func _change_things() -> void:
	match PHASES[_phase]:
		"walking":
			_walk()
		"smoke":
			# A hundred times what one player makes.
			if posmod(_frame, 20) == 0:
				for index: int in 100:
					_work._show_smoke(_cells[index], 14)
		"preview moving":
			_walk()
			@warning_ignore("integer_division")
			var step: int = _frame / 4
			@warning_ignore("integer_division")
			_work.preview(START + Vector2i(posmod(step, 7) - 3, posmod(step / 7, 3) - 1))
		"32 damaged":
			for index: int in 32:
				@warning_ignore("integer_division")
				var cell: Vector2i = START + Vector2i(index % 8 - 4, 2 + index / 8)
				_rules._hits.forget(cell)
				_rules._hits.hit(cell, 4)
				if posmod(_frame + index, 20) == 0 or not _work._cracks.has(cell):
					_rules.damage_changed.emit(cell)
		"1 changing":
			_change_next(1)
		"64 changing":
			_change_next(64)
		"all at once":
			if posmod(_frame, ALL_EVERY) == 0:
				_change_next(_cells.size())


func _walk() -> void:
	var goes_right: bool = posmod(_frame, TURN_FRAMES * 2) < TURN_FRAMES
	Input.action_press(&"move_right" if goes_right else &"move_left")
	Input.action_release(&"move_left" if goes_right else &"move_right")


func _change_next(count: int) -> void:
	for index: int in count:
		var cell: Vector2i = _cells[_next]
		_next = (_next + 1) % _cells.size()
		if absi(cell.x - START.x) > 3 or absi(cell.y - START.y) > 1:
			_change(cell)


## Puts the next kind of block there, as placing does.
func _change(cell: Vector2i) -> void:
	var now: BlockKind = _rules.block_at(cell)
	var next: int = (_blocks.find(now) + 1) % _blocks.size() if now != null else cell.x % _blocks.size()
	_rules.put(_blocks[next], cell)


func _report() -> void:
	print("slowest: frame %d" % _slowest.x)
	_slowest = Vector2.ZERO
	_times.sort()
	print("load: count=%d phase=%s frame_ms median=%.2f p95=%.2f p99=%.2f most=%.2f memory_mb=%.1f" % [
		_count, PHASES[_phase], _times[floori(_times.size() * 0.5)],
		_times[floori(_times.size() * 0.95)], _times[floori(_times.size() * 0.99)], _times[-1],
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
	])
