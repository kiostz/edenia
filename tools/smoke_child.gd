extends SceneTree
## Runs one check for smoke.gd, which reads the result from this process's log: `load` loads
## every script, scene and resource; a scene's path runs that test.

const Smoke: GDScript = preload("res://tools/smoke.gd")
## A load test only has to start: its full run needs a window.
const LOAD_TEST_FRAMES: int = 120
## Seconds past the limit after which a check ends itself: smoke.gd was stopped and can't.
const BACKSTOP: float = 5.0
const LOADED: Array[String] = ["gd", "tscn", "tres"]

var _check: String = ""
var _is_load_test: bool = false
var _frames: int = 0
var _ended: bool = false
var _script_errors: ScriptErrors = ScriptErrors.new()
var _backstop: Thread = Thread.new()
var _stop_backstop: Semaphore = Semaphore.new()


func _initialize() -> void:
	OS.add_logger(_script_errors)
	_backstop.start(_end_when_abandoned)
	_check = OS.get_cmdline_user_args()[0]
	_is_load_test = _check.get_file().begins_with("test_load_")


## Starts at the first frame, when the autoloads are in the tree.
func _process(_delta: float) -> bool:
	_frames += 1
	if _ended:
		return false
	if _check == "load":
		_load_everything()
		_end()
	elif _frames == 1:
		if change_scene_to_file(_check) != OK:
			push_error("smoke: %s can't be opened" % _check)
			_end()
	elif _script_errors.seen() or _is_done():
		_end()
	return false


func _finalize() -> void:
	if not _ended and not _is_load_test:
		push_error("smoke: %s quit before _finished was true" % _check)
	OS.remove_logger(_script_errors)
	_stop_backstop.post()
	_backstop.wait_to_finish()


## Runs in its own thread, so it works while a test hangs.
func _end_when_abandoned() -> void:
	var last: int = Time.get_ticks_msec() + int((Smoke.CHECK_LIMIT + BACKSTOP) * 1000.0)
	while not _stop_backstop.try_wait():
		if Time.get_ticks_msec() > last:
			OS.kill(OS.get_process_id())
		OS.delay_msec(20)


func _load_everything() -> void:
	for path: String in Smoke.find_files("res://", LOADED):
		if load(path) == null:
			push_error("smoke: %s can't be loaded" % path)


func _is_done() -> bool:
	if _is_load_test:
		return _frames > LOAD_TEST_FRAMES
	return current_scene != null and current_scene.get(&"_finished") == true


## Frees the scene first, so that its _exit_tree() runs and can still report an error.
func _end() -> void:
	_ended = true
	if current_scene != null:
		current_scene.free()
	quit()


## Notices a script error: it ends the test's function, so `_finished` would never be set.
class ScriptErrors extends Logger:
	var _mutex: Mutex = Mutex.new()
	var _seen: bool = false

	func seen() -> bool:
		_mutex.lock()
		var result: bool = _seen
		_mutex.unlock()
		return result

	## Called from any thread; printing in here would call it again.
	func _log_error(_function: String, _file: String, _line: int, _code: String,
			_rationale: String, _editor_notify: bool, error_type: int,
			_script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_SCRIPT:
			_mutex.lock()
			_seen = true
			_mutex.unlock()
