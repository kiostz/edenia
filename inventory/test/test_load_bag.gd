extends Node
## Load test: time per frame on the full test level with a bag of `--count` slots, all full:
## closed, open, one slot changing each frame, all changing, and opening and closing. Run it
## in a real window with `--disable-vsync --fixed-fps 60` and `-- --count=<n>`.

const LEVEL: PackedScene = preload("res://world/testplay_full_level.tscn")
const LIST: ItemCatalog = preload("res://items/item_catalog.tres")
const WARMUP_FRAMES: int = 60
## Of each phase, so that a run samples more than 10 seconds.
const MEASURED_MS: float = 3000.0
const PHASES: Array[String] = ["closed", "open", "one changing", "all changing", "open and close"]

## Used when no --count is given.
@export var expected_count: int = 16

var _count: int = 0
var _phase: int = 0
var _frame: int = -WARMUP_FRAMES
var _last_usec: int = 0
var _measured_ms: float = 0.0
var _times: PackedFloat64Array = PackedFloat64Array()
## Sums over the measured frames: drawing on the processor, and on the graphics card. macOS
## gives no time for the card, so it says 0 there.
var _cpu: float = 0.0
var _gpu: float = 0.0
var _bag: BagPanel
var _inventory: Inventory


func _ready() -> void:
	_count = expected_count
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--count="):
			_count = argument.trim_prefix("--count=").to_int()
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var level: Node = LEVEL.instantiate()
	_bag = level.get_node(^"LevelHud/BagPanel") as BagPanel
	_bag.tuning = _bag.tuning.duplicate() as InventoryTuning
	_bag.tuning.bag_slots = _count
	# Every frame a whole way, not a part of the slide.
	_bag.tuning.slide_time = 0.0
	add_child(level)
	var hud: LevelHud = level.get_node(^"LevelHud") as LevelHud
	_inventory = hud._inventory
	for index: int in _count:
		_inventory.add(LIST.kinds[index % LIST.kinds.size()], 99)
	for index: int in Hotbar.PLACES:
		hud._hotbar.choose(LIST.kinds[index])


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	if _frame > 0:
		_times.append((now - _last_usec) / 1000.0)
		_measured_ms += _times[-1]
		_cpu += RenderingServer.viewport_get_measured_render_time_cpu(get_viewport().get_viewport_rid()) + RenderingServer.get_frame_setup_time_cpu()
		_gpu += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	_last_usec = now
	_frame += 1
	_work()
	if _measured_ms >= MEASURED_MS:
		_report()
		_times.clear()
		_measured_ms = 0.0
		_cpu = 0.0
		_gpu = 0.0
		_frame = -WARMUP_FRAMES
		_phase += 1
		if _phase == PHASES.size():
			set_process(false)
			get_tree().quit()
			return
		_start_phase()


func _start_phase() -> void:
	_bag.set_open(PHASES[_phase] != "closed")


## Adds one of a kind in one frame and takes it in the next.
func _work() -> void:
	match PHASES[_phase]:
		"one changing":
			_change(0)
		"all changing":
			for index: int in mini(_count, LIST.kinds.size()):
				_change(index)
			for index: int in _count:
				_bag._slots[index].queue_redraw()
		"open and close":
			_bag.set_open(not _bag.is_open())


func _change(index: int) -> void:
	if _frame % 2 == 0:
		_inventory.add(LIST.kinds[index], 1)
	else:
		_inventory.take(LIST.kinds[index], 1)


func _report() -> void:
	var frames: int = _times.size()
	_times.sort()
	print("load: count=%d phase=%s frame_ms median=%.2f p95=%.2f p99=%.2f cpu_ms=%.2f gpu_ms=%.2f memory_mb=%.1f" % [
		_count, PHASES[_phase], _times[floori(frames * 0.5)],
		_times[floori(frames * 0.95)], _times[floori(frames * 0.99)],
		_cpu / frames, _gpu / frames,
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
	])
