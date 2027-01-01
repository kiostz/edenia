extends SceneTree
## Checks our GDScript rules (.claude/rules/gdscript.md), as text: names, code order, comments,
## autoloads, and who may name the add-ons and the network. The command is in AGENTS.md.
##
## all: every file, for `smoke`, which finds Godot's own warnings when it loads each script.
## edited: the file named in a Claude Code hook's input, with Godot's warnings.
## file <path>: that file, with Godot's warnings.

const Smoke := preload("res://tools/smoke.gd")
const SELF: String = "res://tools/check_rules.gd"
## What check_edited.sh looks for. Without one of them the check itself broke.
const CLEAN: String = "check_rules: clean"
const FOUND: String = "check_rules: found"
## Bytes read at once from a hook's input.
const READ_SIZE: int = 1_000_000

## What only one script may name, or none: the name, the script, the rule, and what to use
## instead (decision records 0008, 0009, 0012 and 0013).
const KEPT_CLASSES: Array[Array] = [
	["LocalAi", "res://npc/ai_replier.gd", "ai-add-on", "a Replier"],
	["WebRTC\\w+", "res://online/direct_links.gd", "network", "DirectLinks"],
	["WebSocket\\w*", "res://online/introducer.gd", "network", "Introducer"],
	["SaveFile\\.new", "res://save/game_save.gd", "save", "GameSave"],
	["(?:bytes_to_var|var_to_bytes)_with_objects", "", "save", "it without objects"],
]

const SNAKE: String = "^(_*[a-z][a-z0-9_]*|_+)$"
const PASCAL: String = "^[A-Z][A-Za-z0-9]*$"
const CONSTANT: String = "^_?[A-Z][A-Z0-9_]*$"
## What is named, how its name is found, and the style it needs.
const NAMES: Array[Array] = [
	["variable", "\\bvar\\s+(\\w+)", SNAKE],
	["variable", "\\bfor\\s+(\\w+)", SNAKE],
	["function", "\\bfunc\\s+(\\w+)", SNAKE],
	["signal", "\\bsignal\\s+(\\w+)", SNAKE],
	["constant", "\\bconst\\s+(\\w+)(?![^\\n]*\\bpreload\\()", CONSTANT],
	["class", "\\b(?:class_name|class|enum)\\s+(\\w+)", PASCAL],
]
const STYLES: Dictionary[String, String] = {
	SNAKE: "snake_case", PASCAL: "PascalCase", CONSTANT: "CONSTANT_CASE",
}
## The groups of a script, top to bottom. An inner class may stand anywhere.
const ORDER: Array[String] = [
	"signal", "enum", "constant", "static variable", "@export variable", "variable",
	"@onready variable", "_static_init()", "static function", "engine function", "function",
]

## For each engine class, the functions Godot calls on it, as `_ready()`.
static var _engine_functions: Dictionary[String, Dictionary] = {}

var _errors: ScriptErrors = ScriptErrors.new()


## Every broken rule in one file's text, by line.
static func find_hits(path: String, text: String, autoloads: Array[String]) -> Array[Hit]:
	var hits: Array[Hit] = []
	if not _matches(path.trim_prefix("res://"), "^[a-z0-9_./]+$"):
		hits.append(Hit.new(1, "name", "file and folder names are snake_case"))
	var kept: Array[Array] = []
	if "/test/" not in path and not path.begins_with("res://tools/"):
		kept = KEPT_CLASSES.filter(func(rule: Array) -> bool: return rule[1] != path)
	var code: String = _without_text(text, hits, kept)
	_check_names(code, hits)
	_check_order(code, hits)
	for autoload: String in autoloads:
		for found: RegExMatch in _all(code, "(?<![\\w.$%%])%s\\s*\\." % autoload):
			hits.append(Hit.new(_line_of(code, found.get_start()), "autoload",
					"reach %s through a typed variable: get_node(^\"/root/%s\")" % [autoload, autoload]))
	for rule: Array in kept:
		for found: RegExMatch in _all(code, "\\b%s\\b" % rule[0]):
			hits.append(_kept_hit(_line_of(code, found.get_start()), rule, found.get_string()))
	hits.sort_custom(func(a: Hit, b: Hit) -> bool: return a.line < b.line)
	return hits


## `text` with comments and the insides of strings blanked, so that only code is left, every
## character still on its line. Checks the comments and strings on the way.
static func _without_text(text: String, hits: Array[Hit], kept: Array[Array]) -> String:
	var tokens: String = (
			"\"\"\"[\\s\\S]*?\"\"\"|'''[\\s\\S]*?'''"
			+ "|\"(?:\\\\[\\s\\S]|[^\"\\\\])*\"|'(?:\\\\[\\s\\S]|[^'\\\\])*'|#[^\\n]*")
	var parts: Array[String] = []
	var at: int = 0
	for found: RegExMatch in _all(text, tokens):
		var token: String = found.get_string()
		parts.append(text.substr(at, found.get_start() - at))
		at = found.get_end()
		if token.begins_with("#"):
			if _matches(token, "\\b([Tt]ask|[Ss]pec|[Ss]lice) ?#?\\d|docs/(tasks|specs|plan)"):
				hits.append(Hit.new(_line_of(text, found.get_start()), "comment",
						"a comment gives the reason itself, not a task, spec or slice"))
		else:
			var inside: String = token.substr(1, token.length() - 2)
			for rule: Array in kept:
				if _matches(inside, "^%s$" % rule[0]):
					hits.append(_kept_hit(_line_of(text, found.get_start()), rule, inside))
			parts.append("\"" + "\n".repeat(token.count("\n")) + "\"")
	parts.append(text.substr(at))
	return "".join(parts)


static func _check_names(code: String, hits: Array[Hit]) -> void:
	for rule: Array in NAMES:
		var style: String = rule[2]
		for found: RegExMatch in _all(code, str(rule[1])):
			_check_name(code, found.get_start(1), str(rule[0]), found.get_string(1), style, hits)
	for found: RegExMatch in _all(code, "\\bfunc\\b\\s*\\w*\\s*\\(([^()]*)\\)"):
		for name: RegExMatch in _all(found.get_string(1), "(?:^|,)\\s*([A-Za-z_]\\w*)\\s*:"):
			_check_name(code, found.get_start(1) + name.get_start(1), "parameter",
					name.get_string(1), SNAKE, hits)
	for found: RegExMatch in _all(code, "\\benum\\b[^{\\n]*\\{([^}]*)\\}"):
		for name: RegExMatch in _all(found.get_string(1), "(?:^|,)\\s*([A-Za-z_]\\w*)"):
			_check_name(code, found.get_start(1) + name.get_start(1), "enum member",
					name.get_string(1), CONSTANT, hits)


static func _check_name(code: String, at: int, kind: String, name: String, style: String,
		hits: Array[Hit]) -> void:
	if not _matches(name, style):
		hits.append(Hit.new(_line_of(code, at), "name",
				"%s \"%s\" should be %s" % [kind, name, STYLES[style]]))


static func _check_order(code: String, hits: Array[Hit]) -> void:
	var engine: Dictionary = _engine_functions_of(code)
	var last: int = -1
	var last_is_private: bool = false
	var seen: Array[int] = []
	var annotations: String = ""
	var line_number: int = 0
	for line: String in code.split("\n"):
		line_number += 1
		var annotation: RegExMatch = _first(line, "^(@\\w+(\\([^)]*\\))?\\s*)+")
		if annotation != null:
			annotations += annotation.get_string()
			line = line.substr(annotation.get_end())
			if _matches(annotations, "@export_(group|subgroup|category)\\b"):
				annotations = ""
		var found: RegExMatch = _first(line, "^(signal|enum|const|static var|var|static func|func)\\b\\s*(\\w*)")
		if found != null:
			var name: String = found.get_string(2)
			var group: int = ORDER.find(_group_of(found.get_string(1), name, annotations, engine))
			var is_private: bool = name.begins_with("_")
			if group < last:
				hits.append(Hit.new(line_number, "order",
						"%s \"%s\" is too low: it goes above the first %s" % [ORDER[group], name, ORDER[_next_seen(seen, group)]]))
			else:
				if group == last and last_is_private and not is_private and ORDER[group] != "engine function":
					hits.append(Hit.new(line_number, "order",
							"%s \"%s\" is too low: public goes above private" % [ORDER[group], name]))
				else:
					last_is_private = is_private
				last = group
				seen.append(group)
		if not line.strip_edges().is_empty():
			annotations = ""


## The highest-standing group in `seen` that belongs below `group`.
static func _next_seen(seen: Array[int], group: int) -> int:
	return seen.filter(func(other: int) -> bool: return other > group).min()


static func _group_of(keyword: String, name: String, annotations: String,
		engine: Dictionary) -> String:
	match keyword:
		"const":
			return "constant"
		"static var":
			return "static variable"
		"var":
			if "@export" in annotations:
				return "@export variable"
			return "@onready variable" if "@onready" in annotations else "variable"
		"static func":
			return "_static_init()" if name == "_static_init" else "static function"
		"func":
			return "engine function" if engine.has(name) else "function"
	return keyword


## The functions Godot itself calls on the engine class that this script extends.
static func _engine_functions_of(code: String) -> Dictionary:
	var extended: RegExMatch = _first(code, "(?m)^(?:class_name\\s+\\w+\\s+)?extends\\s+(\\w+)")
	var type: String = "RefCounted" if extended == null else extended.get_string(1)
	while not ClassDB.class_exists(type):
		type = _base_of(type)
	if not _engine_functions.has(type):
		var names: Dictionary[String, bool] = {"_init": true}
		for method: Dictionary in ClassDB.class_get_method_list(type):
			var flags: int = method["flags"]
			if flags & METHOD_FLAG_VIRTUAL:
				names[str(method["name"])] = true
		_engine_functions[type] = names
	return _engine_functions[type]


## What one of our own classes extends. Unknown ones count as nodes, as most are.
static func _base_of(type: String) -> String:
	for known: Dictionary in ProjectSettings.get_global_class_list():
		if str(known["class"]) == type:
			return str(known["base"])
	return "Node"


static func _kept_hit(line: int, rule: Array, named: String) -> Hit:
	var keeper: String = str(rule[1]).get_file()
	return Hit.new(line, str(rule[2]), "%s names %s; use %s instead" % [
			"nobody" if keeper.is_empty() else "only " + keeper, named, rule[3]])


static func _all(text: String, pattern: String) -> Array[RegExMatch]:
	return RegEx.create_from_string(pattern).search_all(text)


static func _first(text: String, pattern: String) -> RegExMatch:
	return RegEx.create_from_string(pattern).search(text)


static func _matches(text: String, pattern: String) -> bool:
	return _first(text, pattern) != null


static func _line_of(text: String, at: int) -> int:
	return text.count("\n", 0, at) + 1 if at > 0 else 1


## This early, because the autoloads load right after it and can hold the edited script.
func _init() -> void:
	OS.add_logger(_errors)


## Works at the first frame, when scripts can find the autoloads.
func _process(_delta: float) -> bool:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	match args[0] if not args.is_empty() else "":
		"all":
			_check_all()
		"edited":
			_check_edited()
		"file":
			_check_file(args[1], false)
		_:
			printerr("check_rules: say all, edited or file <path>")
			quit(1)
	return true


func _finalize() -> void:
	OS.remove_logger(_errors)


func _check_all() -> void:
	var autoloads: Array[String] = _autoloads()
	var count: int = 0
	for path: String in Smoke.find_files("res://", ["gd"]):
		for hit: Hit in find_hits(path, FileAccess.get_file_as_string(path), autoloads):
			count += 1
			print("ERROR: " + hit.text(path))
	print(CLEAN if count == 0 else "%s %d" % [FOUND, count])
	quit(0 if count == 0 else 1)


func _check_edited() -> void:
	# Each read stops at the end of a line.
	var text: String = ""
	var part: String = OS.read_string_from_stdin(READ_SIZE)
	while not part.is_empty():
		text += part
		part = OS.read_string_from_stdin(READ_SIZE)
	var input: Variant = JSON.parse_string(text)
	var edited: String = ""
	if input is Dictionary:
		var fields: Dictionary = input
		var tool_input: Dictionary = fields.get("tool_input", {})
		edited = str(tool_input.get("file_path", ""))
	if edited.is_empty():
		printerr("check_rules: the hook's input names no file")
		quit(1)
		return
	_check_file(_our_script(edited), true)


## The res:// path of a file, or "" when it isn't one of our scripts.
func _our_script(file: String) -> String:
	var path: String = ProjectSettings.localize_path(file.replace("\\", "/"))
	if not path.begins_with("res://") or path.get_extension() != "gd":
		return ""
	for folder: String in Smoke.SKIPPED_FOLDERS:
		if path.begins_with(folder + "/"):
			return ""
	return path


func _check_file(path: String, may_import: bool) -> void:
	if not FileAccess.file_exists(path):
		_finish([])
		return
	var loaded: bool = load(path) != null
	var lines: Array[String] = _errors.lines()
	if may_import and _names_unknown_class(lines):
		_import_and_check_again(path)
		return
	if not loaded and lines.is_empty():
		lines.append("%s: can't be loaded" % path.trim_prefix("res://"))
	for hit: Hit in find_hits(path, FileAccess.get_file_as_string(path), _autoloads()):
		lines.append(hit.text(path))
	_finish(lines)


func _finish(lines: Array[String]) -> void:
	print(CLEAN if lines.is_empty() else FOUND + "\n" + "\n".join(lines))
	quit(0 if lines.is_empty() else 1)


## A class made since the last import is unknown until the next one.
func _names_unknown_class(lines: Array[String]) -> bool:
	return _matches("\n".join(lines),
			"Could not find type \"|Identifier \"[A-Z]\\w*\" not declared|Could not find base class \"")


## In processes of their own: the list of classes is read when Godot starts.
func _import_and_check_again(path: String) -> void:
	var project: Array[String] = ["--headless", "--path", ProjectSettings.globalize_path("res://")]
	OS.execute(OS.get_executable_path(), project + (["--import"] as Array[String]))
	var output: Array[String] = []
	var again: Array[String] = ["--script", SELF, "--", "file", path]
	var code: int = OS.execute(OS.get_executable_path(), project + again, output)
	print("".join(output))
	quit(code)


func _autoloads() -> Array[String]:
	var names: Array[String] = []
	for property: Dictionary in ProjectSettings.get_property_list():
		var name: String = property["name"]
		if name.begins_with("autoload/"):
			names.append(name.trim_prefix("autoload/"))
	return names


## One broken rule.
class Hit:
	var line: int = 0
	var rule: String = ""
	var message: String = ""

	func _init(at_line: int, broken_rule: String, what: String) -> void:
		line = at_line
		rule = broken_rule
		message = what

	func text(path: String) -> String:
		return "%s:%d: %s" % [path.trim_prefix("res://"), line, message]


## Collects what Godot says is wrong with the scripts it loads.
class ScriptErrors extends Logger:
	var _mutex: Mutex = Mutex.new()
	var _lines: Array[String] = []

	func lines() -> Array[String]:
		_mutex.lock()
		var result: Array[String] = _lines.duplicate()
		_mutex.unlock()
		return result

	## Called from any thread; printing in here would call it again.
	func _log_error(_function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != ERROR_TYPE_SCRIPT:
			return
		var what: String = code if rationale.is_empty() else rationale
		what = what.trim_prefix("Parse Error: ").trim_suffix(" (Warning treated as error.)")
		var text: String = "%s:%d: %s" % [file.trim_prefix("res://"), line, what]
		_mutex.lock()
		if text not in _lines:
			_lines.append(text)
		_mutex.unlock()
