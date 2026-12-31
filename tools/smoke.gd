extends SceneTree
## smoke: imports the project, loads every file, checks our GDScript rules, then runs every
## test_*.tscn, without a window.
## Each check is a Godot process of its own with a time limit, so a crash or a hang takes down
## one check, not the run. The command is in AGENTS.md. Checked on macOS and Windows.
##
## Name no project class here: on a fresh clone they are unknown until the import has run.

const CHILD: String = "res://tools/smoke_child.gd"
const RULES: String = "res://tools/check_rules.gd"
const SKIPPED_FOLDERS: Array[String] = ["res://addons", "res://docs"]
const IMPORT_LIMIT: float = 120.0
const CHECK_LIMIT: float = 30.0
## Bytes of RAM left for everything else, and bytes counted for one check.
const RAM_LEFT_FREE: int = 2_000_000_000
const RAM_PER_CHECK: int = 300_000_000
## Past half the threads, more checks at once gain almost nothing.
const MOST_THREADS: float = 0.5
const POLLS_PER_SECOND: int = 60

var _started: int = 0
var _at_once: int = 1
var _run_folder: String = ""
var _waiting: Array[Check] = []
var _running: Array[Check] = []
var _failed: Array[String] = []
var _count: int = 0
## Warnings count too: Godot reports leaked objects and broken animation tracks as warnings.
var _problem_line: RegEx = RegEx.create_from_string("(?m)^([A-Z ]*ERROR|WARNING): ")


## How many checks to run at once: what the idle processor and the free RAM allow, never below 1.
static func at_once(threads: int, idle: float, available_ram: int) -> int:
	var by_processor: int = floori(threads * minf(idle, MOST_THREADS))
	var by_ram: int = floori(float(available_ram - RAM_LEFT_FREE) / RAM_PER_CHECK)
	return maxi(1, mini(by_processor, by_ram))


## The idle share of the processor (0 to 1) in what `top -l 2` printed. The first of its two
## lines is not current. 1.0 when it can't be read.
static func idle_share(top_text: String) -> float:
	var pattern: RegEx = RegEx.create_from_string("CPU usage:.*?([0-9.]+)% idle")
	var found: Array[RegExMatch] = pattern.search_all(top_text)
	if found.size() < 2:
		return 1.0
	return found[1].get_string(1).to_float() / 100.0


## Every file under `folder` with one of these extensions, without add-ons, docs and dot-folders.
static func find_files(folder: String, extensions: Array[String]) -> Array[String]:
	var files: Array[String] = []
	for file: String in DirAccess.get_files_at(folder):
		if file.get_extension() in extensions:
			files.append(folder.path_join(file))
	for sub: String in DirAccess.get_directories_at(folder):
		var path: String = folder.path_join(sub)
		if not sub.begins_with(".") and path not in SKIPPED_FOLDERS:
			files.append_array(find_files(path, extensions))
	return files


func _initialize() -> void:
	_started = Time.get_ticks_msec()
	Engine.max_fps = POLLS_PER_SECOND
	_run_folder = OS.get_temp_dir().path_join("edenia-smoke-%d" % OS.get_process_id())
	_at_once = at_once(
			OS.get_processor_count(), _read_idle_share(), OS.get_memory_info()["available"])
	_add_check("import", "import", ["--import"], IMPORT_LIMIT)
	_add_check("load", "load", ["--script", CHILD, "--", "load"], CHECK_LIMIT)
	_add_check("rules", "rules", ["--script", RULES, "--", "all"], CHECK_LIMIT)
	for path: String in find_files("res://", ["tscn"]):
		if path.get_file().begins_with("test_"):
			var folder: String = path.trim_prefix("res://").get_basename().replace("/", "-")
			_add_check(path.get_file().get_basename(), folder,
					["--script", CHILD, "--", path], CHECK_LIMIT)
	_count = _waiting.size()


func _process(_delta: float) -> bool:
	for check: Check in _running.duplicate():
		check.drain()
		if not OS.is_process_running(check.pid):
			var code: int = OS.get_process_exit_code(check.pid)
			_end(check, "" if code == 0 else "exit code %d" % code)
		elif check.seconds() > check.limit:
			OS.kill(check.pid)
			_end(check, "over the time limit")
	while not _waiting.is_empty() and _has_room():
		_start(_waiting.pop_front())
	if _running.is_empty() and _waiting.is_empty():
		_finish()
	return false


## The import runs alone: the others need the list of classes it writes.
func _has_room() -> bool:
	if _running.is_empty():
		return true
	return _running[0].name != "import" and _running.size() < _at_once


func _read_idle_share() -> float:
	var output: Array[String] = []
	if OS.get_name() == "macOS":
		OS.execute("top", ["-l", "2", "-n", "0", "-s", "1"], output)
	return idle_share("".join(output))


func _add_check(name: String, folder: String, args: Array[String], limit: float) -> void:
	var check: Check = Check.new()
	check.name = name
	check.folder = _run_folder.path_join(folder)
	check.args = ["--headless", "--path", ProjectSettings.globalize_path("res://"),
			"--log-file", check.log_path()]
	check.args.append_array(args)
	check.limit = limit
	_waiting.append(check)


## Each check gets its own save folder, so it meets neither another check's files nor the
## player's real settings.
func _start(check: Check) -> void:
	DirAccess.make_dir_recursive_absolute(check.folder)
	for variable: String in ["HOME", "APPDATA", "XDG_DATA_HOME"]:
		OS.set_environment(variable, check.folder)
	check.started = Time.get_ticks_msec()
	var process: Dictionary = OS.execute_with_pipe(OS.get_executable_path(), check.args, false)
	if process.is_empty():
		_report(check, "did not start")
		return
	check.pid = process["pid"]
	check.pipes = [process["stdio"], process["stderr"]]
	_running.append(check)


func _end(check: Check, reason: String) -> void:
	check.drain()
	_running.erase(check)
	_report(check, reason)


## Prints one check's whole block at once, so checks that run together don't mix.
func _report(check: Check, reason: String) -> void:
	var text: String = FileAccess.get_file_as_string(check.log_path())
	if text.is_empty() and reason.is_empty():
		reason = "no log"
	# Leaked objects are reported after the log is closed.
	for line: String in check.error_text.get_string_from_utf8().split("\n"):
		if line.strip_edges() not in text:
			text += "\n" + line
	var passed: bool = reason.is_empty() and _problem_line.search(text) == null
	var block: Array[String] = [
			"%s  %s  %.1f s" % ["PASS" if passed else "FAIL", check.name, check.seconds()]]
	if not reason.is_empty():
		block[0] += "  " + reason
	var problems_only: bool = check.name in ["import", "load", "rules"]
	for line: String in text.split("\n"):
		if line.strip_edges().is_empty() or line.begins_with("Godot Engine v"):
			continue
		if not problems_only or _problem_line.search(line) != null:
			block.append("    " + line)
	print("\n".join(block))
	if not passed:
		_failed.append(check.name)


func _finish() -> void:
	var seconds: float = (Time.get_ticks_msec() - _started) / 1000.0
	if _failed.is_empty():
		print("smoke: pass (%d checks, %.1f s)" % [_count, seconds])
	else:
		print("failed: " + ", ".join(_failed))
		print("smoke: FAIL, %d failed (%d checks, %.1f s)" % [_failed.size(), _count, seconds])
	quit(0 if _failed.is_empty() else 1)


## One check: its process, its limit and its folder.
class Check:
	var name: String = ""
	var folder: String = ""
	var args: Array[String] = []
	var limit: float = 0.0
	var started: int = 0
	var pid: int = -1
	var pipes: Array[FileAccess] = []
	## What it wrote to its error output.
	var error_text: PackedByteArray = PackedByteArray()

	func log_path() -> String:
		return folder.path_join("log.txt")

	func seconds() -> float:
		return (Time.get_ticks_msec() - started) / 1000.0

	## Empties the pipes: a full one would block the process. Most of the text is in the log.
	func drain() -> void:
		for pipe: FileAccess in pipes:
			var part: PackedByteArray = pipe.get_buffer(65536)
			while not part.is_empty():
				if pipe == pipes[1]:
					error_text.append_array(part)
				part = pipe.get_buffer(65536)
