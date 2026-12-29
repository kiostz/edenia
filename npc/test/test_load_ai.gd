extends Node
## Load test: time per frame on the full test level, at rest and while an AI model writes,
## with `--count` exchanges the model has to know. Run it in a real window with
## `--disable-vsync` and `-- --count=<n> [--model=large]`. Without the add-on or the model it
## says so and ends.

const LEVEL: String = "res://world/testplay_full_level.tscn"
const WARMUP_FRAMES: int = 60
const REST_FRAMES: int = 600
const QUESTIONS_AFTER: int = 8

## The most exchanges the model sees in the game; used when no --count is given.
@export var expected_count: int = 6

var _count: int = 0
var _asked: int = 0
var _frame: int = 0
var _last_usec: int = 0
var _rest: PackedFloat64Array = PackedFloat64Array()
var _writing: PackedFloat64Array = PackedFloat64Array()
var _first: PackedFloat64Array = PackedFloat64Array()
var _tuning: AiTuning = (load("res://npc/ai_tuning.tres") as AiTuning).duplicate()
var _questions: TrialQuestions = load("res://npc/trial_questions.tres")

@onready var _replier: AiReplier = AiReplier.new()


func _ready() -> void:
	_count = expected_count
	var model: String = _tuning.small_model
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--count="):
			_count = argument.trim_prefix("--count=").to_int()
		elif argument == "--model=large":
			model = _tuning.large_model
	_tuning.exchanges_kept = _count
	_tuning.exchanges_dropped = ceili(_count * 0.5)
	add_child((load(LEVEL) as PackedScene).instantiate())
	add_child(_replier)
	_replier.failed.connect(_on_failed)
	_replier.ready_to_talk.connect(func(_load: float, _read: float) -> void: _frame = 0)
	_replier.replied.connect(_on_replied)
	_replier.start(load("res://npc/kiostz.tres") as NpcSheet, _tuning, model, 7)


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	var time: float = (now - _last_usec) / 1000.0
	_last_usec = now
	_frame += 1
	if _frame <= WARMUP_FRAMES or _replier.state == AiReplier.State.LOADING:
		return
	if _replier.state == AiReplier.State.WRITING:
		if _asked > _count:
			_writing.append(time)
	elif _asked == 0 and _rest.size() < REST_FRAMES:
		_rest.append(time)
		if _rest.size() == REST_FRAMES:
			_ask()


func _ask() -> void:
	var list: PackedStringArray = _questions.all()
	_replier.ask(list[_asked % list.size()])
	_asked += 1


## The first `_count` questions fill the talk; the ones after them are measured.
func _on_replied(_text: String, numbers: Dictionary) -> void:
	if numbers["reused"] == 0:
		push_error("load: question %d read the sheet again" % _asked)
	if _asked > _count:
		_first.append(numbers["first_ms"])
	if _asked == _count + QUESTIONS_AFTER:
		_first.sort()
		print("load: count=%d first word median=%.0f longest=%.0f ms memory_mb=%.0f" % [_count, _first[floori(_first.size() * 0.5)], _first[-1], _replier.memory_mb()])
		_report("at rest", _rest)
		_report("writing", _writing)
		get_tree().quit()
		return
	_ask.call_deferred()


func _report(phase: String, times: PackedFloat64Array) -> void:
	times.sort()
	print("load: %s frames=%d frame_ms median=%.2f p95=%.2f p99=%.2f longest=%.2f" % [
		phase, times.size(), times[floori(times.size() * 0.5)], times[floori(times.size() * 0.95)], times[floori(times.size() * 0.99)], times[-1],
	])


func _on_failed(reason: String) -> void:
	print("load: not measured: ", reason)
	get_tree().quit()
