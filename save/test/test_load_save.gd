extends Node2D
## Load test: a save of `--count` squares is loaded on the full test level, then played on and
## saved every second. 1440 is every square of the level with 100 piles and 16 visitors, 5760
## a map of four times that with 400 and 64. Run it in a real window with `--disable-vsync
## --fixed-fps 60` and `-- --count=<n>`.

const LEVEL: PackedScene = preload("res://world/testplay_full_level.tscn")
const LIST: ItemCatalog = preload("res://items/item_catalog.tres")
const FOLDER: String = "user://test_load_save"
const PATH: String = FOLDER + "/main.save"
const START: Vector2i = Vector2i(10, 12)
const PHASES: Array[String] = ["loading", "playing", "saving every second"]
const WARMUP_FRAMES: int = 60
const MEASURED_MS: float = 5000.0
const SECOND: float = 1000.0

## Used when no --count is given.
@export var expected_count: int = 1440

var _count: int = 0
var _phase: int = 0
var _frame: int = 0
var _last_usec: int = 0
var _measured_ms: float = 0.0
var _times: PackedFloat64Array = PackedFloat64Array()
var _since_save: float = 0.0
## Of the frames that began a write, and of the writes themselves.
var _begins: PackedFloat64Array = PackedFloat64Array()
var _writes: PackedFloat64Array = PackedFloat64Array()
var _is_beginning: bool = false
var _saved: SavedLevel
var _save: GameSave


func _ready() -> void:
	_count = expected_count
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--count="):
			_count = argument.trim_prefix("--count=").to_int()
	var level: Node2D = LEVEL.instantiate()
	DirAccess.make_dir_recursive_absolute(FOLDER)
	SaveFile.new(PATH).write(_full(level).to_plain())
	_saved = level.get_node(^"SavedLevel")
	_saved.path = PATH
	var before: int = Time.get_ticks_usec()
	add_child(level)
	print("load: level ready in %.1f ms, loading %s" % [(Time.get_ticks_usec() - before) / 1000.0, _saved.is_loading()])
	_save = _saved._save
	_last_usec = Time.get_ticks_usec()


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	var took: float = (now - _last_usec) / 1000.0
	_last_usec = now
	_frame += 1
	if PHASES[_phase] == "loading":
		_keep(took)
		if not _saved.is_loading():
			_next_phase()
		return
	if _frame <= WARMUP_FRAMES:
		return
	_keep(took)
	if _is_beginning:
		_begins.append(took)
		_is_beginning = false
	if PHASES[_phase] == "saving every second":
		_since_save += took
		if _since_save >= SECOND and _save._task == -1:
			_since_save = 0.0
			_save_once()
	if _measured_ms >= MEASURED_MS:
		_next_phase()


func _exit_tree() -> void:
	# The level writes once more while it closes.
	_remove_files.call_deferred()


func _keep(took: float) -> void:
	_times.append(took)
	_measured_ms += took


## As `GameSave` does it, but every second, and timed.
func _save_once() -> void:
	_is_beginning = true
	_save._prepare()
	_save._task = WorkerThreadPool.add_task(_write_timed)
	_save.set_process(true)


func _write_timed() -> void:
	var before: int = Time.get_ticks_usec()
	_save._write()
	_writes.append((Time.get_ticks_usec() - before) / 1000.0)


func _next_phase() -> void:
	_report()
	_times.clear()
	_measured_ms = 0.0
	_frame = 0
	_phase += 1
	if _phase == PHASES.size():
		set_process(false)
		_save.write_now()
		_remove_files()
		get_tree().quit()


func _remove_files() -> void:
	if not DirAccess.dir_exists_absolute(FOLDER):
		return
	for file: String in DirAccess.get_files_at(FOLDER):
		DirAccess.remove_absolute(FOLDER.path_join(file))
	DirAccess.remove_absolute(FOLDER)


## A block on every square but the player's, on bare ground, with piles on and under them.
func _full(level: Node2D) -> SaveData:
	var ground: TileMapLayer = level.get_node(^"Ground")
	var objects: TileMapLayer = level.get_node(^"Sorted/Objects")
	var data: SaveData = SaveData.new()
	# One tile wide, so each square has its own block.
	var blocks: Array[ItemKind] = []
	for id: StringName in [&"stool", &"table", &"crate", &"pot", &"chest", &"lamp_post", &"mailpost"]:
		blocks.append(LIST.find(id))
	var map: Vector2i = ground.get_used_rect().size
	var wide: int = map.x * (2 if _count > map.x * map.y else 1)
	@warning_ignore("integer_division")
	var every: int = maxi(1, _count / (_count * 100 / 1440))
	for index: int in _count:
		@warning_ignore("integer_division")
		var square: Vector2i = Vector2i(index % wide, index / wide)
		ground.set_cell(square, 0, ground.get_cell_atlas_coords(START))
		objects.erase_cell(square)
		if square != START:
			data.add_square(square, blocks[index % blocks.size()])
		if index % every == 0:
			data.add_pile(
				LIST.kinds[index % LIST.kinds.size()], 50, (Vector2(square) + Vector2(0.5, 0.6)) * 64.0,
				SaveData.Lies.UNDER_BLOCK
			)
	data.owner = _bag()
	@warning_ignore("integer_division")
	for visitor: int in _count / 90:
		data.visitors["visitor %d" % visitor] = _bag()
	(level.get_node(^"Sorted/Player") as Player).position = (Vector2(START) + Vector2(0.5, 0.5)) * 64.0
	return data


func _bag() -> SavedBag:
	var bag: SavedBag = SavedBag.new()
	for slot: int in 16:
		bag.items.append(LIST.kinds[slot % LIST.kinds.size()])
		bag.amounts.append(100)
	for place: int in Hotbar.PLACES:
		bag.hotbar.append(LIST.kinds[place])
		bag.locked.append(1)
		bag.order.append(place)
	return bag


func _report() -> void:
	var slowest: int = 0
	for index: int in _times.size():
		if _times[index] > _times[slowest]:
			slowest = index
	print("load: the slowest frame is number %d" % (slowest + 1))
	_times.sort()
	print("load: count=%d phase=%s frames=%d seconds=%.2f frame_ms median=%.2f p95=%.2f p99=%.2f most=%.2f memory_mb=%.1f" % [
		_count, PHASES[_phase], _times.size(), _measured_ms / 1000.0, _times[floori(_times.size() * 0.5)],
		_times[floori(_times.size() * 0.95)], _times[floori(_times.size() * 0.99)], _times[-1],
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
	])
	if PHASES[_phase] == "loading":
		print("load: squares=%d piles=%d" % [_saved.shared_map.block_rules.changed_squares().size(), _saved.piles.all().size()])
	if not _begins.is_empty():
		_begins.sort()
		_writes.sort()
		print("load: collecting frame_ms median=%.2f most=%.2f, writing ms median=%.2f most=%.2f, file %d bytes" % [
			_begins[floori(_begins.size() * 0.5)], _begins[-1], _writes[floori(_writes.size() * 0.5)],
			_writes[-1], FileAccess.get_file_as_bytes(PATH).size(),
		])
