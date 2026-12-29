extends Node2D
## Load test of the chat panel, filled to its limit with long messages. Prints the time
## per frame and per step for each phase. Run it in a real window with
## `--disable-vsync --fixed-fps 60` and `-- --count=<messages kept>`.

const PANEL: PackedScene = preload("res://chat/chat_panel.tscn")
const WARMUP_FRAMES: int = 60
const MEASURED_FRAMES: int = 200
const PHASES: Array[String] = ["idle", "add", "resize", "add_scrolled_up"]
const PANEL_HEIGHT: float = 400.0
## 80 characters, the longest message.
const TEXT: String = "come look at this, I found a table you can jump on and a stool right next to it!"

var _count: int = 100
var _phase: int = 0
## Frames since this phase began. The first phase starts with the warm-up.
var _frame: int = -WARMUP_FRAMES
var _last_usec: int = 0
var _frame_ms: PackedFloat64Array = PackedFloat64Array()
var _step_ms: PackedFloat64Array = PackedFloat64Array()
var _panel: ChatPanel
var _list: RichTextLabel


func _ready() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--count="):
			_count = argument.trim_prefix("--count=").to_int()
	_panel = PANEL.instantiate() as ChatPanel
	_panel.tuning = _panel.tuning.duplicate() as ChatTuning
	_panel.tuning.panel_messages = _count
	add_child(_panel)
	_list = _panel.get_node("Background/List") as RichTextLabel
	_panel.place(0.0, PANEL_HEIGHT)
	for i: int in _count:
		_panel.add_message(ChatPanel.LOCAL_NAME, TEXT)


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	if _frame > 0:
		_frame_ms.append((now - _last_usec) / 1000.0)
	_last_usec = now
	if _frame_ms.size() == MEASURED_FRAMES:
		_report()
		_next_phase()
		if _phase == PHASES.size():
			set_process(false)
			get_tree().quit()
			return
	if _frame >= 0:
		_step()
	_frame += 1


## One step of this phase, timed with the layout it causes.
func _step() -> void:
	var start: int = Time.get_ticks_usec()
	match PHASES[_phase]:
		"add", "add_scrolled_up":
			_panel.add_message(ChatPanel.LOCAL_NAME, TEXT)
			_list.get_content_height()
		"resize":
			_panel.place(0.0, PANEL_HEIGHT - 1.0 - _frame % 100)
			_list.get_content_height()
	_step_ms.append((Time.get_ticks_usec() - start) / 1000.0)


func _next_phase() -> void:
	_phase += 1
	_frame = 0
	_frame_ms.clear()
	_step_ms.clear()
	_panel.place(0.0, PANEL_HEIGHT)
	if _phase < PHASES.size() and PHASES[_phase] == "add_scrolled_up":
		_list.get_v_scroll_bar().value *= 0.5


func _report() -> void:
	_frame_ms.sort()
	_step_ms.sort()
	print("load: count=%d phase=%s frame_ms median=%.2f p95=%.2f step_ms median=%.3f p95=%.3f memory_mb=%.1f" % [
		_count, PHASES[_phase],
		_frame_ms[floori(MEASURED_FRAMES * 0.5)], _frame_ms[floori(MEASURED_FRAMES * 0.95)],
		_step_ms[floori(_step_ms.size() * 0.5)], _step_ms[floori(_step_ms.size() * 0.95)],
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
	])
