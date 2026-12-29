extends PanelContainer
## The AI trial: talk to an NPC that an AI model answers for, compare two models, and
## measure them. Not part of the game. From the command line:
## `-- --model=small|large --run=questions|minutes [--minutes=<n>]` runs by itself and quits.

enum Run { NONE, QUESTIONS, MINUTES }

const RESULTS: String = "user://ai_trial"
const FRAMES_KEPT: int = 4096
const NUMBERS_EVERY: float = 0.5
## The spec's limits for one reply, in milliseconds.
const FIRST_WORD_LIMIT: float = 2000.0
const REPLY_LIMIT: float = 4000.0

@export var sheet: NpcSheet
@export var tuning: AiTuning
@export var questions: TrialQuestions
## The runs always use this seed, so that they can be repeated.
@export var run_seed: int = 7

var _run: Run = Run.NONE
var _run_minutes: float = 10.0
var _run_start: int = 0
var _asked: int = 0
var _question: String = ""
var _results: Array[Dictionary] = []
var _load_seconds: float = 0.0
var _read_seconds: float = 0.0
var _model: String = ""
var _quit_after: bool = false
var _wanted_run: Run = Run.NONE
var _peak_memory: float = 0.0
var _minute_memory: PackedFloat64Array = PackedFloat64Array()
## The newest frame times in milliseconds, in a ring that is never enlarged.
var _frames: PackedFloat32Array = PackedFloat32Array()
var _frame_count: int = 0
var _last_usec: int = 0
var _until_numbers: float = 0.0

@onready var _replier: AiReplier = AiReplier.new()
@onready var _small: Button = $Margin/Rows/Buttons/Small
@onready var _large: Button = $Margin/Rows/Buttons/Large
@onready var _new_talk: Button = $Margin/Rows/Buttons/NewTalk
@onready var _stop: Button = $Margin/Rows/Buttons/Stop
@onready var _run_questions: Button = $Margin/Rows/Buttons/RunQuestions
@onready var _run_minutes_button: Button = $Margin/Rows/Buttons/RunMinutes
@onready var _field: LineEdit = $Margin/Rows/Input/Field
@onready var _send: Button = $Margin/Rows/Input/Send
@onready var _status: Label = $Margin/Rows/Status
@onready var _talk: RichTextLabel = $Margin/Rows/Talk
@onready var _numbers: Label = $Margin/Rows/Numbers


func _ready() -> void:
	_frames.resize(FRAMES_KEPT)
	add_child(_replier)
	_replier.ready_to_talk.connect(_on_ready_to_talk)
	_replier.words_written.connect(_on_words_written)
	_replier.replied.connect(_on_replied)
	_replier.failed.connect(_on_failed)
	_small.pressed.connect(_load.bind("small"))
	_large.pressed.connect(_load.bind("large"))
	_new_talk.pressed.connect(_on_new_talk_pressed)
	_stop.pressed.connect(_on_stop_pressed)
	_run_questions.pressed.connect(_start_run.bind(Run.QUESTIONS))
	_run_minutes_button.pressed.connect(_start_run.bind(Run.MINUTES))
	_field.max_length = tuning.message_length
	_field.text_submitted.connect(func(_text: String) -> void: _send_field())
	_send.pressed.connect(_send_field)
	_field.text_changed.connect(func(_text: String) -> void: _update_buttons())
	if not AiReplier.is_installed():
		_status.text = "The AI add-on is not installed. Run addons/local_ai/setup.sh"
	_update_buttons()
	_read_command_line()


func _process(delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	if _last_usec > 0:
		_frames[_frame_count % FRAMES_KEPT] = (now - _last_usec) / 1000.0
		_frame_count += 1
	_last_usec = now
	_until_numbers -= delta
	if _until_numbers <= 0.0:
		_until_numbers = NUMBERS_EVERY
		_show_numbers()


func _read_command_line() -> void:
	var model: String = ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--model="):
			model = argument.trim_prefix("--model=")
		elif argument.begins_with("--minutes="):
			_run_minutes = argument.trim_prefix("--minutes=").to_float()
		elif argument == "--run=questions":
			_wanted_run = Run.QUESTIONS
		elif argument == "--run=minutes":
			_wanted_run = Run.MINUTES
	_quit_after = _wanted_run != Run.NONE
	if model in ["small", "large"]:
		_load(model)


func _load(model: String) -> void:
	_model = model
	_run = Run.NONE
	_talk.clear()
	_status.text = "Loading…"
	_replier.start(sheet, tuning, tuning.small_model if model == "small" else tuning.large_model, run_seed, KeyNames.of(get_node(^"/root/Settings") as GameSettings))
	_update_buttons()


func _update_buttons() -> void:
	var installed: bool = AiReplier.is_installed()
	var idle: bool = _replier.state == AiReplier.State.READY and _run == Run.NONE
	var can_load: bool = installed and _run == Run.NONE and _replier.state in [AiReplier.State.OFF, AiReplier.State.READY]
	_small.disabled = not can_load
	_large.disabled = not can_load
	_new_talk.disabled = not idle
	_run_questions.disabled = not idle
	_run_minutes_button.disabled = not idle
	_send.disabled = not idle or _field.text.strip_edges().is_empty()
	_stop.disabled = _replier.state != AiReplier.State.WRITING


func _send_field() -> void:
	if _run == Run.NONE and _ask(_field.text):
		_field.clear()
	_field.grab_focus()
	_update_buttons()


func _ask(text: String) -> bool:
	if not _replier.ask(text):
		return false
	_question = text
	_frame_count = 0
	_talk.add_text("\nYou: %s\n%s: " % [text, sheet.npc_name])
	_update_buttons()
	return true


func _start_run(run: Run) -> void:
	_run = run
	_run_start = Time.get_ticks_msec()
	_asked = 0
	_results.clear()
	_minute_memory.clear()
	_peak_memory = 0.0
	_replier.new_talk()
	_talk.clear()
	_next_question()


func _next_question() -> void:
	var list: PackedStringArray = questions.all()
	if _run == Run.QUESTIONS:
		if _asked == list.size():
			_finish_run()
			return
		_replier.new_talk()
	var minutes: float = (Time.get_ticks_msec() - _run_start) / 60000.0
	if _run == Run.MINUTES:
		if int(minutes) >= _minute_memory.size():
			_minute_memory.append(_replier.memory_mb())
		if minutes >= _run_minutes:
			_finish_run()
			return
	_ask(list[_asked % list.size()])
	_status.text = "%s: question %d, %.1f minutes" % [_model, _asked + 1, minutes]
	_asked += 1


func _finish_run() -> void:
	var first: PackedFloat64Array = PackedFloat64Array()
	var total: PackedFloat64Array = PackedFloat64Array()
	var frame_median: PackedFloat64Array = PackedFloat64Array()
	var frame_longest: float = 0.0
	var first_ok: int = 0
	var total_ok: int = 0
	for result: Dictionary in _results:
		first.append(result["first_ms"])
		total.append(result["total_ms"])
		frame_median.append(result["frame_median_ms"])
		frame_longest = maxf(frame_longest, result["frame_longest_ms"])
		first_ok += int(result["first_ms"] > 0.0 and result["first_ms"] <= FIRST_WORD_LIMIT)
		total_ok += int(result["total_ms"] <= REPLY_LIMIT)
	first.sort()
	total.sort()
	frame_median.sort()
	var count: int = _results.size()
	var middle: int = floori(count * 0.5)
	var summary: Dictionary = {
		"model": _model, "run": "questions" if _run == Run.QUESTIONS else "minutes",
		"system": OS.get_name(), "device": OS.get_model_name(), "processor": OS.get_processor_name(),
		"device_memory_mb": floori(OS.get_memory_info()["physical"] / 1048576.0),
		"engine": Engine.get_version_info()["string"], "threads": tuning.threads,
		"load_seconds": _load_seconds, "read_sheet_seconds": _read_seconds, "questions": count,
		"first_word_in_time": first_ok, "reply_in_time": total_ok,
		"first_ms_median": first[middle], "first_ms_longest": first[-1],
		"total_ms_median": total[middle], "total_ms_longest": total[-1],
		"frame_ms_median": frame_median[middle], "frame_ms_longest": frame_longest,
		"memory_mb_highest": _peak_memory, "memory_mb_each_minute": _minute_memory,
	}
	DirAccess.make_dir_recursive_absolute(RESULTS)
	var path: String = RESULTS.path_join("%s_%s_%s.json" % [_model, summary["run"], OS.get_name().to_lower()])
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_warning("The results could not be written: %s" % path)
	else:
		file.store_string(JSON.stringify({"summary": summary, "replies": _results}, "\t", false))
		file.close()
	print("trial: ", JSON.stringify(summary, "", false))
	_run = Run.NONE
	_replier.new_talk()
	_status.text = "Done. Results: %s" % ProjectSettings.globalize_path(path)
	_update_buttons()
	if _quit_after:
		get_tree().quit()


## Median and longest of the kept frame times.
func _frame_times() -> Vector2:
	var count: int = mini(_frame_count, FRAMES_KEPT)
	if count == 0:
		return Vector2.ZERO
	var sorted: PackedFloat32Array = _frames.slice(0, count)
	sorted.sort()
	return Vector2(sorted[floori(count * 0.5)], sorted[-1])


func _show_numbers() -> void:
	var memory: float = _replier.memory_mb()
	_peak_memory = maxf(_peak_memory, memory)
	var frame: Vector2 = _frame_times()
	_numbers.text = "Memory %d MB   Frame time: median %.1f ms, longest %.1f ms" % [roundi(memory), frame.x, frame.y]


func _on_ready_to_talk(load_seconds: float, read_seconds: float) -> void:
	_load_seconds = load_seconds
	_read_seconds = read_seconds
	_status.text = "Ready: %s. Loaded in %.1f s, read the sheet in %.1f s" % [_model, load_seconds, read_seconds]
	_field.grab_focus()
	if _wanted_run != Run.NONE:
		_start_run(_wanted_run)
		_wanted_run = Run.NONE
	_update_buttons()


func _on_words_written(words: String) -> void:
	_talk.add_text(words.replace("\n", " "))


func _on_replied(text: String, numbers: Dictionary) -> void:
	# The last paragraph holds the reply as it was written; show it as it was cut.
	_talk.remove_paragraph(_talk.get_paragraph_count() - 1)
	_talk.add_text("\n%s: %s\n   first word %d ms, all %d ms, read %d tokens, wrote %d\n" % [
		sheet.npc_name, text, roundi(numbers["first_ms"]), roundi(numbers["total_ms"]), numbers["read"], numbers["written"],
	])
	_show_numbers()
	if _run != Run.NONE:
		var frame: Vector2 = _frame_times()
		var result: Dictionary = {"question": _question, "reply": text}
		if _run == Run.QUESTIONS:
			result["group"] = questions.group_of(_asked - 1)
		for key: String in ["first_ms", "total_ms", "read", "reused", "written"]:
			result[key] = numbers[key]
		result["frame_median_ms"] = frame.x
		result["frame_longest_ms"] = frame.y
		_results.append(result)
		_next_question.call_deferred()
	_update_buttons()


func _on_failed(reason: String) -> void:
	_status.text = reason
	if _run != Run.NONE or _quit_after:
		print("trial: failed: ", reason)
	_run = Run.NONE
	if _quit_after:
		get_tree().quit(1)
	_update_buttons()


func _on_new_talk_pressed() -> void:
	_replier.new_talk()
	_talk.clear()


func _on_stop_pressed() -> void:
	if _run != Run.NONE:
		_run = Run.NONE
		_status.text = "The run was stopped"
	_replier.stop()
