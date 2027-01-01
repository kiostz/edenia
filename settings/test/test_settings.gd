extends Node
## Automatic checks of the settings: changing, swapping and resetting keys in the real
## input map, the size and places of the touch controls, and reading good and bad files. A
## wrong result is a push_error(), which `smoke` catches. They use a file of their own,
## never the player's.

const FILE: String = "user://test_settings.cfg"
const START: Array[Key] = [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SPACE, KEY_ENTER, KEY_E, KEY_TAB]
const JUMP_ON_J: Array[Key] = [KEY_W, KEY_A, KEY_S, KEY_D, KEY_J, KEY_ENTER, KEY_E, KEY_TAB]
const ARROWS: Dictionary[StringName, Key] = {
	&"move_up": KEY_UP, &"move_left": KEY_LEFT, &"move_down": KEY_DOWN, &"move_right": KEY_RIGHT,
}
const HEADER: String = "[file]\nversion=1\n[keys]\n"

var _checks: int = 0
var _finished: bool = false
var _changes: int = 0

@onready var _settings: GameSettings = get_node(^"/root/Settings")


func _ready() -> void:
	_delete_file()
	_check_can_use()
	_settings.use_file(FILE)
	_settings.changed.connect(func() -> void: _changes += 1)
	var fixed: Dictionary[StringName, Array] = _fixed_events()
	_check_change()
	_check_swap()
	_check_nothing_changes()
	_check_reset()
	_check_held()
	_check_fixed(fixed)
	_check_files()
	_check_written()
	_check_cannot_write()
	_check_touch_size()
	_check_touch_size_files()
	_check_touch_places()
	_check_touch_place_files()
	_check_player_name()
	_finished = true
	print("settings: %d checks done" % _checks)


func _exit_tree() -> void:
	_delete_file()
	if not _finished:
		push_error("settings: the checks did not finish")


func _expect(passed: bool, what: String) -> void:
	_checks += 1
	if not passed:
		push_error("settings: " + what)


func _delete_file() -> void:
	if FileAccess.file_exists(FILE):
		DirAccess.remove_absolute(FILE)


func _write_file(text: String) -> void:
	var file: FileAccess = FileAccess.open(FILE, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _key_event(code: Key, pressed: bool) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	return event


func _send(code: Key, pressed: bool) -> void:
	Input.parse_input_event(_key_event(code, pressed))
	Input.flush_buffered_events()


func _does(code: Key, action: StringName) -> bool:
	return InputMap.event_is_action(_key_event(code, true), action)


## The keys in the settings and in the input map, against `keys` in the order of the rows.
func _expect_keys(keys: Array[Key], what: String) -> void:
	for index: int in GameSettings.ACTIONS.size():
		var action: StringName = GameSettings.ACTIONS[index]
		var got: Key = _settings.key_of(action)
		_expect(got == keys[index], "%s: %s has key %d, not %d" % [what, action, got, keys[index]])
		for key: Key in keys + START:
			_expect(
				_does(key, action) == (key == keys[index]),
				"%s: key %d and %s in the input map" % [what, key, action]
			)


func _check_can_use() -> void:
	_expect(GameSettings.ACTIONS.size() == START.size(), "there are %d actions" % GameSettings.ACTIONS.size())
	var good: Array[int] = [
		32, 65, 126, 165, 167, KEY_SHIFT, KEY_F5, KEY_TAB, KEY_BACKSPACE, KEY_KP_8, KEY_ENTER,
		KEY_0, KEY_8, KEY_9, KEY_KP_1,
	]
	for key: int in good:
		_expect(GameSettings.can_use(key as Key), "key %d is refused" % key)
	var bad: Array[int] = [
		0, 5, 97, 127, 200, -3, 4194304, 4194500, 8388607, 8388608, 99999999, KEY_MASK_SHIFT | KEY_W,
		KEY_ESCAPE, KEY_UP, KEY_LEFT, KEY_DOWN, KEY_RIGHT, KEY_KP_ENTER, KEY_META, KEY_QUOTELEFT,
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7,
	]
	for key: int in bad:
		_expect(not GameSettings.can_use(key as Key), "key %d is accepted" % key)


func _check_change() -> void:
	_expect_keys(START, "at the start")
	_expect(not FileAccess.file_exists(FILE), "starting wrote a file")
	_changes = 0
	_expect(_settings.set_key(&"jump", KEY_J) == &"", "J swapped with something")
	_expect(_changes == 1, "one change was reported %d times" % _changes)
	_expect_keys(JUMP_ON_J, "jump on J")
	_settings.reset()


func _check_swap() -> void:
	_changes = 0
	_expect(_settings.set_key(&"move_up", KEY_SPACE) == &"jump", "the swap names the wrong action")
	_expect(_changes == 1, "a swap was reported %d times" % _changes)
	_expect_keys([KEY_SPACE, KEY_A, KEY_S, KEY_D, KEY_W, KEY_ENTER, KEY_E, KEY_TAB], "walk up on Space")
	_settings.reset()


func _check_nothing_changes() -> void:
	_delete_file()
	_changes = 0
	for key: Key in [KEY_SPACE, KEY_ESCAPE, KEY_UP, KEY_NONE]:
		_expect(_settings.set_key(&"jump", key) == &"", "key %d swapped" % key)
	_expect_keys(START, "nothing changed")
	_expect(_changes == 0 and not FileAccess.file_exists(FILE), "no change was reported or written")


func _check_reset() -> void:
	_settings.set_key(&"jump", KEY_J)
	_settings.set_key(&"move_up", KEY_A)
	_settings.set_key(&"chat", KEY_J)
	_expect_keys([KEY_A, KEY_W, KEY_S, KEY_D, KEY_ENTER, KEY_J, KEY_E, KEY_TAB], "three changes")
	_changes = 0
	_settings.reset()
	_expect_keys(START, "after Reset")
	_expect(_changes == 1, "Reset was reported %d times" % _changes)


func _check_held() -> void:
	_send(KEY_W, true)
	_expect(Input.is_action_pressed(&"move_up"), "W doesn't walk up")
	_settings.set_key(&"move_up", KEY_E)
	_expect(not Input.is_action_pressed(&"move_up"), "a replaced key is still held")
	_send(KEY_W, false)
	_send(KEY_W, true)
	_expect(not Input.is_action_pressed(&"move_up"), "the old key still walks")
	_send(KEY_W, false)
	_send(KEY_E, true)
	_expect(Input.is_action_pressed(&"move_up"), "the new key doesn't walk")
	_send(KEY_E, false)
	_settings.reset()


## Every event that no change may touch, as text. The order in an action doesn't matter.
func _fixed_events() -> Dictionary[StringName, Array]:
	var result: Dictionary[StringName, Array] = {}
	for action: StringName in InputMap.get_actions():
		var texts: Array[String] = []
		for event: InputEvent in InputMap.action_get_events(action):
			var key: InputEventKey = event as InputEventKey
			if key != null and action in GameSettings.ACTIONS:
				_expect(key.device == -1, "%s has a key for device %d" % [action, key.device])
				if key.physical_keycode == _settings.key_of(action):
					continue
			texts.append("%s, device %d" % [event, event.device])
		texts.sort()
		result[action] = texts
	return result


func _check_fixed(before: Dictionary[StringName, Array]) -> void:
	_settings.set_key(&"jump", KEY_ENTER)
	_settings.set_key(&"move_left", KEY_TAB)
	_settings.set_key(&"move_up", KEY_KP_8)
	_expect(_fixed_events() == before, "a change touched a fixed key, a gamepad button or a menu action")
	for action: StringName in ARROWS:
		_expect(_does(ARROWS[action], action), "%s lost its arrow key" % action)
	_expect(_does(KEY_KP_ENTER, &"chat"), "chat lost keypad Enter")
	var button: InputEventJoypadButton = InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_A
	_expect(InputMap.event_is_action(button, &"jump"), "jump lost the gamepad's bottom button")
	_settings.reset()


func _check_files() -> void:
	var broken: Dictionary[String, String] = {
		"empty": "",
		"not a settings file": "x = [[",
		"cut off": HEADER + "move_up=69\njump=",
		"version 2": "[file]\nversion=2\n[keys]\njump=74\n",
		"version as a word": "[file]\nversion=\"1\"\n[keys]\njump=74\n",
		"version with a point": "[file]\nversion=1.0\n[keys]\njump=74\n",
		"no version": "[keys]\njump=74\n",
		"an object": HEADER + "jump=74\nchat=Object(Node)\n",
		"no whole numbers": HEADER + "jump=\"J\"\nchat=84.0\nmove_up=nan\n",
		"an arrow key": HEADER + "jump=4194320\n",
	}
	for what: String in broken:
		_expect_file(broken[what], START, what)
	_expect_file(HEADER + "jump=74\n", JUMP_ON_J, "only jump")
	_expect_file(HEADER + "jump=74\nchat=74\n", JUMP_ON_J, "J twice")
	_expect_file(HEADER + "jump=74\nfly=70\n", JUMP_ON_J, "an unknown action")
	_expect_file(HEADER + "jump=87\n", [KEY_SPACE, KEY_A, KEY_S, KEY_D, KEY_W, KEY_ENTER, KEY_E, KEY_TAB], "jump on W")
	_expect_file(
		HEADER + "jump=87\nmove_up=65\n",
		[KEY_A, KEY_SPACE, KEY_S, KEY_D, KEY_W, KEY_ENTER, KEY_E, KEY_TAB],
		"a chain of taken keys"
	)
	# A file from before `interact`, when E was free to choose.
	_expect_file(HEADER + "jump=69\n", [KEY_W, KEY_A, KEY_S, KEY_D, KEY_E, KEY_ENTER, KEY_SPACE, KEY_TAB], "jump on E, no interact")
	# Files from before `bag`, when Tab and the numbers were free to choose.
	_expect_file(
		HEADER + "jump=4194306\n",
		[KEY_W, KEY_A, KEY_S, KEY_D, KEY_TAB, KEY_ENTER, KEY_E, KEY_SPACE],
		"jump on Tab, no bag"
	)
	_expect_file(HEADER + "jump=74\ninteract=49\n", JUMP_ON_J, "a number")
	_settings.set_key(&"jump", KEY_K)
	_delete_file()
	_changes = 0
	_settings.use_file(FILE)
	_expect_keys(START, "no file")
	_expect(_changes == 1, "reading a file was reported %d times" % _changes)


func _expect_file(text: String, keys: Array[Key], what: String) -> void:
	_write_file(text)
	var nodes: float = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	# A damaged file prints an engine error, which `smoke` would count.
	Engine.print_error_messages = false
	_settings.use_file(FILE)
	Engine.print_error_messages = true
	_expect_keys(keys, "file, " + what)
	_expect(Performance.get_monitor(Performance.OBJECT_NODE_COUNT) == nodes, what + ": the file made a node")
	_expect(FileAccess.get_file_as_string(FILE) == text, what + ": reading changed the file")


func _check_written() -> void:
	var swapped: Array[Key] = [KEY_SPACE, KEY_A, KEY_S, KEY_D, KEY_W, KEY_ENTER, KEY_E, KEY_TAB]
	_settings.set_key(&"move_up", KEY_SPACE)
	_expect_written(swapped, "a swap")
	_settings.use_file(FILE)
	_expect_keys(swapped, "read again")
	_settings.reset()
	_expect_written(START, "Reset")


func _expect_written(keys: Array[Key], what: String) -> void:
	var file: ConfigFile = ConfigFile.new()
	_expect(file.load(FILE) == OK, what + ": the file can't be read")
	var version: Variant = file.get_value("file", "version", 0)
	_expect(version is int and version == 1, "%s: the version is %s" % [what, version])
	_expect(file.get_section_keys("keys").size() == keys.size(), what + ": the number of keys")
	for index: int in keys.size():
		var action: StringName = GameSettings.ACTIONS[index]
		var value: Variant = file.get_value("keys", action, 0)
		_expect(value is int and value == keys[index], "%s: %s is written as %s" % [what, action, value])


## The keys work all the same. The warning is expected, so it isn't printed.
func _check_cannot_write() -> void:
	Engine.print_error_messages = false
	_settings.use_file("user://missing_folder/x.cfg")
	_settings.set_key(&"jump", KEY_J)
	Engine.print_error_messages = true
	_expect_keys(JUMP_ON_J, "a file that can't be written")
	_settings.use_file(FILE)
	_expect_keys(START, "back to the file")


# The size of the touch controls


func _expect_size(percent: int, what: String) -> void:
	_expect(_settings.touch_size() == percent, "%s: the size is %d, not %d" % [what, _settings.touch_size(), percent])


func _expect_size_written(percent: int, what: String) -> void:
	var file: ConfigFile = ConfigFile.new()
	_expect(file.load(FILE) == OK, what + ": the file can't be read")
	var value: Variant = file.get_value("touch", "size", 0)
	_expect(value is int and value == percent, "%s: the size is written as %s" % [what, value])


func _check_touch_size() -> void:
	_delete_file()
	_settings.use_file(FILE)
	_expect_size(100, "no file")
	_expect(not FileAccess.file_exists(FILE), "reading no file wrote one")
	_changes = 0
	for percent: int in [100, 74, 151, 0, -100]:
		_settings.set_touch_size(percent)
		_expect_size(100, "the same size, or %d" % percent)
	_expect(_changes == 0 and not FileAccess.file_exists(FILE), "no new size was reported or written")

	for percent: int in [75, 105, 150]:
		_changes = 0
		_settings.set_touch_size(percent)
		_expect_size(percent, "chosen")
		_expect(_changes == 1, "%d was reported %d times" % [percent, _changes])
		_expect_size_written(percent, "chosen")
		_settings.use_file(FILE)
		_expect_size(percent, "read again")

	# As while dragging: nothing is written until the end.
	_changes = 0
	_settings.set_touch_size(120, false)
	_expect_size(120, "dragged")
	_expect(_changes == 1, "a dragged size was reported %d times" % _changes)
	_expect_size_written(150, "dragged")
	_settings.save()
	_expect_size_written(120, "saved")
	_expect(_changes == 1, "saving was reported")

	# Both kinds of settings stay when the other one changes.
	_settings.set_key(&"jump", KEY_J)
	_expect_size(120, "after a changed key")
	_expect_size_written(120, "after a changed key")
	_settings.set_touch_size(80)
	_expect_keys(JUMP_ON_J, "after a changed size")
	_expect_written(JUMP_ON_J, "after a changed size")
	_changes = 0
	_settings.reset()
	_expect_size(100, "Reset")
	_expect_keys(START, "Reset with a size")
	_expect(_changes == 1, "Reset with a size was reported %d times" % _changes)
	_expect_size_written(100, "Reset")

	Engine.print_error_messages = false
	_settings.use_file("user://missing_folder/x.cfg")
	_settings.set_touch_size(150)
	Engine.print_error_messages = true
	_expect_size(150, "a file that can't be written")
	_settings.use_file(FILE)
	_expect_size(100, "back to the file")


func _check_touch_size_files() -> void:
	var with_key: String = HEADER + "jump=74\n"
	_expect_file(with_key, JUMP_ON_J, "keys only")
	_expect_size(100, "keys only")
	var values: Dictionary[String, int] = {
		"75": 75, "100": 100, "112": 112, "150": 150,
		"74": 100, "151": 100, "0": 100, "-90": 100, "99999999999": 100,
		"120.0": 100, "nan": 100, "\"120\"": 100, "\"large\"": 100, "[120]": 100, "true": 100,
	}
	for value: String in values:
		# From another size, so that a file that isn't read shows.
		_settings.set_touch_size(90)
		_changes = 0
		_expect_file(with_key + "[touch]\nsize=%s\n" % value, JUMP_ON_J, "size " + value)
		_expect_size(values[value], "size " + value)
		_expect(_changes == 1, "a file with size %s was reported %d times" % [value, _changes])
	var touch: String = "[touch]\nsize=150\n"
	var broken: Dictionary[String, String] = {
		"version 2": "[file]\nversion=2\n" + touch,
		"damaged": HEADER + touch + "x = [[",
		"a bracket": HEADER + touch + "x=Object(Node)\n",
	}
	for what: String in broken:
		_settings.set_touch_size(90)
		_expect_file(broken[what], START, what + " with a size")
		_expect_size(100, what)


# The places of the touch controls


func _expect_places(joystick: Vector2i, jump: Vector2i, what: String) -> void:
	_expect(_settings.touch_place("joystick") == joystick, "%s: the joystick is at %s" % [what, _settings.touch_place("joystick")])
	_expect(_settings.touch_place("jump") == jump, "%s: the jump button is at %s" % [what, _settings.touch_place("jump")])


## `Vector2i.ZERO` means that the file must not name the control.
func _expect_places_written(joystick: Vector2i, jump: Vector2i, what: String) -> void:
	var file: ConfigFile = ConfigFile.new()
	_expect(file.load(FILE) == OK, what + ": the file can't be read")
	var places: Dictionary[String, Vector2i] = {"joystick": joystick, "jump": jump}
	for control: String in places:
		if places[control] == Vector2i.ZERO:
			_expect(not file.has_section_key("touch", control + "_x"), "%s: %s is written" % [what, control])
			_expect(not file.has_section_key("touch", control + "_y"), "%s: %s is written" % [what, control])
			continue
		var x: Variant = file.get_value("touch", control + "_x", 0)
		var y: Variant = file.get_value("touch", control + "_y", 0)
		_expect(x is int and x == places[control].x, "%s: %s has x %s" % [what, control, x])
		_expect(y is int and y == places[control].y, "%s: %s has y %s" % [what, control, y])


func _check_player_name() -> void:
	_delete_file()
	_settings.use_file(FILE)
	_expect(_settings.player_name() == "", "there is a name before one was chosen")
	for chosen: String in ["Tom", "Zo\u00eb (2)", "a\"b=c]%28", "Object(Node)", "\u5c0f\u660e"]:
		_changes = 0
		_settings.set_player_name(chosen)
		_expect(_changes == 1, "the name %s was reported %d times" % [chosen, _changes])
		_settings.use_file(FILE)
		_expect(_settings.player_name() == chosen, "the name %s came back as %s" % [chosen, _settings.player_name()])
	_settings.set_key(&"jump", KEY_J)
	_settings.use_file(FILE)
	_expect(_settings.key_of(&"jump") == KEY_J, "a name with brackets spoiled the keys")
	_settings.reset()
	_expect(_settings.player_name() == "\u5c0f\u660e", "Reset took the name")
	_delete_file()
	_settings.set_player_name("\u5c0f\u660e")
	_expect(not FileAccess.file_exists(FILE), "the same name was written")
	_expect_file(HEADER + "jump=74\n[player]\nname=5\n", JUMP_ON_J, "a name that is a number")
	_expect(_settings.player_name() == "", "a number was taken as a name")


func _check_touch_places() -> void:
	var none: Vector2i = Vector2i.ZERO
	var stick: Vector2i = Vector2i(210, 300)
	var button: Vector2i = Vector2i(-96, 96)
	_delete_file()
	_settings.use_file(FILE)
	_expect_places(none, none, "no file")
	_changes = 0
	for place: Vector2i in [
		none, Vector2i(0, 5), Vector2i(5, 0), Vector2i(5, -5), Vector2i(10001, 5),
		Vector2i(-10001, 5), Vector2i(5, 10001),
	]:
		_settings.set_touch_place("jump", place)
		_expect_places(none, none, "the impossible place %s" % place)
	_settings.set_touch_place("fly", Vector2i(5, 5))
	_expect(_changes == 0 and not FileAccess.file_exists(FILE), "no new place was reported or written")

	_settings.set_touch_place("jump", button)
	_expect_places(none, button, "one moved")
	_expect(_changes == 1, "a place was reported %d times" % _changes)
	_expect_places_written(none, button, "one moved")
	_delete_file()
	_settings.set_touch_place("jump", button)
	_expect(_changes == 1 and not FileAccess.file_exists(FILE), "the same place was reported or written")
	_settings.set_touch_place("joystick", stick)
	_expect_places_written(stick, button, "both moved")
	_settings.use_file(FILE)
	_expect_places(stick, button, "read again")

	_settings.set_key(&"jump", KEY_J)
	_settings.set_touch_size(120)
	_expect_places(stick, button, "after a changed key and size")
	_expect_places_written(stick, button, "after a changed key and size")
	_changes = 0
	_settings.reset()
	_expect_places(none, none, "Reset")
	_expect_places_written(none, none, "Reset")
	_expect_size(100, "Reset with places")
	_expect_keys(START, "Reset with places")
	_expect(_changes == 1, "Reset with places was reported %d times" % _changes)


func _check_touch_place_files() -> void:
	var stick: Vector2i = Vector2i(210, 300)
	var before: String = HEADER + "jump=74\n[touch]\nsize=120\njoystick_x=210\njoystick_y=300\n"
	_expect_file(before, JUMP_ON_J, "one place")
	_expect_places(stick, Vector2i.ZERO, "one place")
	# x, y and the place expected.
	var cases: Array[Array] = [
		["-96", "96", Vector2i(-96, 96)], ["1", "1", Vector2i(1, 1)], ["-1", "1", Vector2i(-1, 1)],
		["10000", "10000", Vector2i(10000, 10000)], ["-10000", "1", Vector2i(-10000, 1)],
	]
	for bad: String in [
		"0", "10001", "-10001", "4294967392", "-4294967200", "96.0", "nan", "\"96\"", "[96]", "true",
	]:
		cases.append([bad, "96", Vector2i.ZERO])
		cases.append(["96", bad, Vector2i.ZERO])
	cases.append(["96", "-5", Vector2i.ZERO])
	for case: Array in cases:
		var what: String = "jump at %s, %s" % [case[0], case[1]]
		_settings.set_touch_place("jump", Vector2i(7, 7))
		_expect_file(before + "jump_x=%s\njump_y=%s\n" % [case[0], case[1]], JUMP_ON_J, what)
		_expect_places(stick, case[2], what)
		_expect_size(120, what)
	for half: String in ["jump_x=96\n", "jump_y=96\n"]:
		_settings.set_touch_place("jump", Vector2i(7, 7))
		_expect_file(before + half, JUMP_ON_J, "only " + half)
		_expect_places(stick, Vector2i.ZERO, "only " + half)
	var broken: Dictionary[String, String] = {
		"version 2": before.replace("version=1", "version=2"),
		"damaged": before + "x = [[",
		"a bracket": before + "x=Object(Node)\n",
	}
	for what: String in broken:
		_settings.set_touch_place("jump", Vector2i(7, 7))
		_expect_file(broken[what], START, what + " with a place")
		_expect_places(Vector2i.ZERO, Vector2i.ZERO, what)
