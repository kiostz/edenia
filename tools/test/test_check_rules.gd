extends Node
## Automatic checks of the rules in check_rules.gd, on small pieces of code. A wrong result is
## a push_error(), which `smoke` catches.

const CheckRules := preload("res://tools/check_rules.gd")
const PLACE: String = "res://player/sample.gd"

var _checks: int = 0
var _finished: bool = false


func _ready() -> void:
	_check_names()
	_check_order()
	_check_comments()
	_check_autoloads()
	_check_ai_add_on()
	_check_network()
	_check_save()
	_check_strings()
	_finished = true
	print("check rules: %d checks done" % _checks)


func _exit_tree() -> void:
	if not _finished:
		push_error("check rules: the checks did not finish")


## `wanted` lists the hits as "<line> <rule>".
func _expect(lines: Array[String], wanted: Array[String], what: String, path: String = PLACE) -> void:
	_checks += 1
	var got: Array[String] = []
	for hit: CheckRules.Hit in CheckRules.find_hits(path, "\n".join(lines), ["Settings"]):
		got.append("%d %s" % [hit.line, hit.rule])
	if got != wanted:
		push_error("check rules: %s: got %s, not %s" % [what, got, wanted])


func _check_names() -> void:
	_expect(["var speed: float = 1.0", "var _speed: float = 1.0"], [], "good variables")
	_expect(["var maxSpeed: float = 1.0"], ["1 name"], "a variable")
	_expect(["func f() -> void:", "\tvar Local: int = 1"], ["2 name"], "a local variable")
	_expect(["func hit_twice() -> void:", "\tpass"], [], "a good function")
	_expect(["func hitTwice() -> void:", "\tpass"], ["1 name"], "a function")
	_expect(["func hit(theAmount: int) -> void:", "\tpass"], ["1 name"], "a parameter")
	_expect(["func hit(", "\tat: Vector2 = Vector2(1, 2), howMuch: int = 1", ") -> void:", "\tpass"], [], "past a nested bracket nothing is guessed")
	_expect(["func hit(", "\tat: Vector2,", "\thowMuch: int", ") -> void:", "\tpass"], ["3 name"], "a parameter on its own line")
	_expect(["func hit(keys: Dictionary[StringName, Key], other: int) -> void:", "\tpass"], [], "a type with a comma")
	_expect(["func f() -> void:", "\tfor Each: int in 3:", "\t\tpass"], ["2 name"], "a loop variable")
	_expect(["signal door_opened(by: Node)"], [], "a good signal")
	_expect(["signal doorOpened"], ["1 name"], "a signal")
	_expect(["const MAX_SPEED: float = 2.0", "const _LEAST: int = 1"], [], "good constants")
	_expect(["const maxSpeed: float = 2.0"], ["1 name"], "a constant")
	_expect(["const Smoke := preload(\"res://tools/smoke.gd\")"], [], "a preloaded script")
	_expect(["const Smoke: int = 1"], ["1 name"], "a number named like a class")
	_expect(["class_name PlayerTuning", "enum State { IDLE, ON_AIR = 4 }", "class Pair:", "\tpass"], [], "good types")
	_expect(["class_name player_tuning"], ["1 name"], "a class name")
	_expect(["enum state { IDLE }"], ["1 name"], "an enum")
	_expect(["enum State { Idle, AIR }"], ["1 name"], "an enum member")
	_expect(["enum State {", "\tIDLE,", "\tInAir,", "}"], ["3 name"], "an enum over several lines")
	_expect(["extends Node"], ["1 name"], "a file name", "res://player/MyPlayer.gd")


func _check_order() -> void:
	var good: Array[String] = [
		"@tool", "class_name Sample", "extends Node", "signal hit", "enum State { IDLE }",
		"class Pair:", "\tvar other: int = 0", "const A: int = 1", "const _B: int = 1",
		"static var count: int = 0", "@export_group(\"Speed\")", "@export var speed: float = 1.0",
		"@export_range(0, 1)", "var part: float = 1.0", "var open: bool = false", "var _shut: bool = true",
		"@onready var box: Node = $Box", "@onready var _text: Node = $Text",
		"static func _static_init() -> void:", "\tpass", "static func near() -> void:", "\tpass",
		"func _init() -> void:", "\tpass", "func _ready() -> void:", "\tpass",
		"func open_it() -> void:", "\tpass", "func _shut_it() -> void:", "\tpass",
	]
	_expect(good, [], "the right order")
	_expect(["func _ready() -> void:", "\tpass", "static func near() -> void:", "\tpass"], ["3 order"], "a static function too low")
	_expect(["var a: int = 1", "signal hit"], ["2 order"], "a signal too low")
	_expect(["@onready var a: Node = $A", "@export var b: int = 1"], ["2 order"], "an exported variable too low")
	_expect(["var a: int = 1", "@warning_ignore(\"unused_signal\")", "signal hit"], ["3 order"], "an annotation on its own line")
	_expect(["func _shut() -> void:", "\tpass", "func open() -> void:", "\tpass"], ["3 order"], "public after private")
	_expect(["extends Node", "func open() -> void:", "\tpass", "func _physics_process(_d: float) -> void:", "\tpass"], ["4 order"], "a virtual function too low")
	_expect(["extends Node", "func open() -> void:", "\tpass", "func _run() -> void:", "\tpass"], [], "a name that only another engine class calls")
	_expect(["extends EditorScript", "func open() -> void:", "\tpass", "func _run() -> void:", "\tpass"], ["4 order"], "the engine class that calls it")
	_expect(["extends Replier", "func open() -> void:", "\tpass", "func _process(_d: float) -> void:", "\tpass"], ["4 order"], "an engine function of our class's engine class")
	_expect(["static func size_of(", "\ta: int, b: int", ") -> int:", "\treturn a + b", "func _ready() -> void:", "\tpass"], [], "a signature over several lines")


func _check_comments() -> void:
	_expect(["# Task 12: jump"], ["1 comment"], "a task number")
	_expect(["## See docs/specs/jump.md"], ["1 comment"], "a spec file")
	_expect(["var a: int = 1  # from slice 3"], ["1 comment"], "a comment after code")
	_expect(["# decision record 0009", "# the task is done", "# 3 tasks"], [], "allowed comments")


func _check_autoloads() -> void:
	_expect(["func f() -> void:", "\tSettings.reset()"], ["2 autoload"], "an autoload's bare name")
	_expect(["func f() -> void:", "\t_settings.reset()", "\tGameSettings.new()", "\tget_node(^\"/root/Settings\").free()", "\t$Settings.hide()"], [], "other names")


func _check_ai_add_on() -> void:
	_expect(["const ENGINE: StringName = &\"LocalAi\""], ["1 ai-add-on"], "the add-on's name")
	_expect(["func f() -> void:", "\tLocalAi.new()"], ["2 ai-add-on"], "the add-on itself")
	_expect(["# LocalAi writes", "var a: String = \"no LocalAi here\""], [], "only talking about it")
	_expect(["const ENGINE: StringName = &\"LocalAi\""], [], "the replier", "res://npc/ai_replier.gd")
	_expect(["const ENGINE: StringName = &\"LocalAi\""], [], "a test", "res://npc/test/test_a.gd")


func _check_network() -> void:
	var link: String = "var a: WebRTCPeerConnection"
	var socket: String = "var a: WebSocketPeer"
	_expect([link], ["1 network"], "a direct link's class")
	_expect(["const A: StringName = &\"WebRTCLibPeerConnection\""], ["1 network"], "the add-on's class as text")
	_expect([socket], ["1 network"], "a WebSocket")
	_expect(["# WebRTC and WebSocket", "var a: String = \"no WebRTC here\""], [], "only talking about them")
	_expect([link], [], "the script for links", "res://online/direct_links.gd")
	_expect([socket], ["1 network"], "a WebSocket among the links", "res://online/direct_links.gd")
	_expect([socket], [], "the introducer", "res://online/introducer.gd")
	_expect([link], [], "a test of the network", "res://online/test/test_a.gd")


func _check_save() -> void:
	var made: String = "var a: SaveFile = SaveFile.new(\"a\")"
	_expect([made], ["1 save"], "a file of its own")
	_expect([made], [], "the save", "res://save/game_save.gd")
	_expect([made], [], "a test of the save", "res://save/test/test_a.gd")
	_expect(["var a: Variant = bytes_to_var_with_objects(b)"], ["1 save"], "reading objects", "res://save/game_save.gd")
	_expect(["var a: Variant = bytes_to_var(b)"], [], "reading without objects")


func _check_strings() -> void:
	_expect(["var a: String = \"# Task 12\"", "var b: String = 'Settings.reset()'"], [], "one line")
	_expect(["var a: String = \"\"\"", "func Bad() -> void:", "signal Worse", "\"\"\"", "var Bad: int = 1"], ["5 name"], "several lines")
	_expect(["var a: String = \"\\\"\" # Task 1"], ["1 comment"], "an escaped quote")
