extends Node
## Load test: time per frame on the full test level with `--count` piles, packed around the
## player so that as many as possible are drawn: still, walking among them, the amount of one
## changing each frame, and of all. Run it in a real window with
## `--disable-vsync --fixed-fps 60` and `-- --count=<n>`.

const LEVEL: PackedScene = preload("res://world/testplay_full_level.tscn")
const LIST: ItemCatalog = preload("res://items/item_catalog.tres")
const WARMUP_FRAMES: int = 60
## Of each phase, so that a run samples more than 10 seconds.
const MEASURED_MS: float = 3000.0
const PHASES: Array[String] = ["still", "walking", "one changing", "all changing"]
## Frames walked to one side before turning.
const TURN_FRAMES: int = 60
const START: Vector2 = Vector2(576.0, 688.0)

## Used when no --count is given.
@export var expected_count: int = 100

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
var _all: Array[Pile] = []


func _ready() -> void:
	_count = expected_count
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--count="):
			_count = argument.trim_prefix("--count=").to_int()
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var level: Node = LEVEL.instantiate()
	var piles: Piles = level.get_node(^"Piles") as Piles
	piles.start.clear()
	add_child(level)
	(level.get_node(^"Sorted/Player") as Player).position = START
	# A full bag, so walking picks nothing up but asks each time.
	var inventory: Inventory = (level.get_node(^"LevelHud") as LevelHud)._inventory
	var filler: ItemKind = ItemKind.new()
	filler.icon = LIST.kinds[0].icon
	inventory.add(filler, inventory.size() * filler.stack_limit)
	# Up to four kinds on each square around the player, row by row.
	var index: int = 0
	while _all.size() < _count:
		@warning_ignore("integer_division")
		var place: int = index / 4
		@warning_ignore("integer_division")
		var square: Vector2i = Vector2i(place % 18, 6 + place / 18)
		var corner: Vector2 = Vector2(0.25 + 0.5 * (index % 2), 0.25 if index % 4 < 2 else 0.75)
		_all.append(piles.lay(LIST.kinds[index % LIST.kinds.size()], 99, (Vector2(square) + corner) * 64.0))
		index += 1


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
	Input.action_release(&"move_right")
	Input.action_release(&"move_left")


func _work() -> void:
	match PHASES[_phase]:
		"walking":
			var goes_right: bool = posmod(_frame, TURN_FRAMES * 2) < TURN_FRAMES
			Input.action_press(&"move_right" if goes_right else &"move_left")
			Input.action_release(&"move_left" if goes_right else &"move_right")
		"one changing":
			_all[0].set_amount(100 + posmod(_frame, 900))
		"all changing":
			for pile: Pile in _all:
				pile.set_amount(100 + posmod(_frame, 900))


func _report() -> void:
	var frames: int = _times.size()
	_times.sort()
	print("load: count=%d phase=%s frame_ms median=%.2f p95=%.2f p99=%.2f cpu_ms=%.2f gpu_ms=%.2f memory_mb=%.1f" % [
		_count, PHASES[_phase], _times[floori(frames * 0.5)],
		_times[floori(frames * 0.95)], _times[floori(frames * 0.99)],
		_cpu / frames, _gpu / frames,
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
	])
