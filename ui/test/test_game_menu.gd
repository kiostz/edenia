extends Node2D
## Automatic checks of the menu, and of the menu together with the bar, the chat and the
## player on the real map, with simulated keys, gamepad, mouse and fingers. A wrong result
## is a push_error(), which `smoke` catches. A real quit, a resized window and the hidden
## touch controls need a real window and are not covered here.

const GAME_MENU: PackedScene = preload("res://ui/game_menu.tscn")
## The keys come from here, never from the player's own settings.
const SETTINGS_FILE: String = "user://test_settings.cfg"
const TICK: float = 1.0 / 60.0
## Physics ticks to wait until everything has its place.
const SETTLE_TICKS: int = 2
## Open ground with nothing beside it.
const OPEN_GROUND: Vector2 = Vector2(160.0, 352.0)
## Beside the window, over the game.
const BESIDE: Vector2 = Vector2(100.0, 1000.0)
const PANEL_HEIGHT: float = 300.0

var _checks: int = 0
var _finished: bool = false
var _opened: Array[bool] = []
var _posted: int = 0

@onready var _player: Player = $TestplaySmallMap/Sorted/Player
@onready var _hud: LevelHud = $TestplaySmallMap/LevelHud
@onready var _menu: GameMenu = $TestplaySmallMap/LevelHud/GameMenu
@onready var _window: Control = $TestplaySmallMap/LevelHud/GameMenu/Screen/Window
@onready var _resume: Button = $TestplaySmallMap/LevelHud/GameMenu/Screen/Window/Rows/Resume
@onready var _controls: Button = $TestplaySmallMap/LevelHud/GameMenu/Screen/Window/Rows/Controls
@onready var _quit: Button = $TestplaySmallMap/LevelHud/GameMenu/Screen/Window/Rows/Quit
@onready var _top_bar: TopBar = $TestplaySmallMap/LevelHud/TopBar
@onready var _bar: Control = $TestplaySmallMap/LevelHud/TopBar/Bar
@onready var _menu_button: Control = $TestplaySmallMap/LevelHud/TopBar/Bar/Buttons/MenuButton
@onready var _chat_button: Control = $TestplaySmallMap/LevelHud/TopBar/Bar/Buttons/ChatButton
@onready var _chat: ChatField = $TestplaySmallMap/LevelHud/ChatField
@onready var _typing: Control = $TestplaySmallMap/LevelHud/ChatField/Typing
@onready var _field: LineEdit = $TestplaySmallMap/LevelHud/ChatField/Typing/Row/Field
@onready var _touch_controls: CanvasLayer = $TestplaySmallMap/LevelHud/TouchControls
@onready var _joystick: VirtualJoystick = $TestplaySmallMap/LevelHud/TouchControls/VirtualJoystick


func _ready() -> void:
	# Headless frames can run faster than physics ticks; keep them one to one.
	Engine.max_fps = Engine.physics_ticks_per_second
	_delete_file()
	(get_node(^"/root/Settings") as GameSettings).use_file(SETTINGS_FILE)
	# Off except where a check needs the player's real ticks.
	_player.set_physics_process(false)
	# Without a touch screen the joystick is hidden otherwise, and takes no finger.
	_joystick.visibility_mode = VirtualJoystick.VISIBILITY_ALWAYS
	_menu.opened_changed.connect(func(open: bool) -> void: _opened.append(open))
	_chat.message_posted.connect(func(_sender_id: int, _text: String) -> void: _posted += 1)
	@warning_ignore("missing_await")
	_run()


func _exit_tree() -> void:
	_delete_file()
	if not _finished:
		push_error("game menu: the checks did not finish")


func _delete_file() -> void:
	if FileAccess.file_exists(SETTINGS_FILE):
		DirAccess.remove_absolute(SETTINGS_FILE)


func _run() -> void:
	await _ticks(SETTLE_TICKS)
	await _check_window()
	_check_input_map()
	_check_keys_and_buttons()
	_check_pointers_open()
	_check_outside()
	await _check_quit()
	await _check_highlight()
	_check_menu_button_and_bar()
	_check_typing()
	_check_held_key()
	await _check_controls()
	await _check_walking()
	await _check_joystick()
	await _check_jump_rule()
	await _check_confirm_without_jump()
	await _check_open_in_the_air()
	_finished = true
	print("game menu: %d checks done in %d frames" % [_checks, Engine.get_process_frames()])


func _expect(passed: bool, what: String) -> void:
	_checks += 1
	if not passed:
		push_error("game menu: " + what)


func _expect_menu(open: bool, highlighted: String, what: String) -> void:
	_expect(_menu.is_open() == open, "%s: open is %s" % [what, _menu.is_open()])
	_expect(_window.is_visible_in_tree() == open, "%s: shown is %s" % [what, not open])
	var focused: Control = get_viewport().gui_get_focus_owner()
	var found: String = String(focused.name) if focused != null else ""
	_expect(found == highlighted, "%s: '%s' is highlighted, not '%s'" % [what, found, highlighted])


# Simulated input


func _ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _key(code: Key, pressed: bool, echo: bool = false, letter: String = "") -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	event.echo = echo
	if letter != "":
		event.unicode = letter.unicode_at(0)
	_send(event)


func _tap_key(code: Key) -> void:
	_key(code, true)
	_key(code, false)


func _pad(button: JoyButton, pressed: bool) -> void:
	var event: InputEventJoypadButton = InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = pressed
	event.pressure = 1.0 if pressed else 0.0
	_send(event)


func _tap_pad(button: JoyButton) -> void:
	_pad(button, true)
	_pad(button, false)


func _stick(axis: JoyAxis, value: float) -> void:
	var event: InputEventJoypadMotion = InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	_send(event)


## Positions are in game pixels; real events carry window pixels.
func _in_window(at: Vector2) -> Vector2:
	return get_viewport().get_final_transform() * at


func _mouse(at: Vector2, pressed: bool) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0 as MouseButtonMask
	event.pressed = pressed
	event.position = _in_window(at)
	event.global_position = event.position
	_send(event)


func _mouse_move(from: Vector2, to: Vector2) -> void:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	event.position = _in_window(to)
	event.global_position = event.position
	event.relative = event.position - _in_window(from)
	_send(event)


func _finger(at: Vector2, pressed: bool, index: int = 0, canceled: bool = false) -> void:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = index
	event.position = _in_window(at)
	event.pressed = pressed
	event.canceled = canceled
	_send(event)


func _finger_move(from: Vector2, to: Vector2, index: int = 0) -> void:
	var event: InputEventScreenDrag = InputEventScreenDrag.new()
	event.index = index
	event.position = _in_window(to)
	event.relative = event.position - _in_window(from)
	_send(event)


## `pointer` is -1 for the mouse, else a finger.
func _press(pointer: int, at: Vector2, pressed: bool) -> void:
	if pointer < 0:
		_mouse(at, pressed)
	else:
		_finger(at, pressed, pointer)


func _tap_at(pointer: int, at: Vector2) -> void:
	_press(pointer, at, true)
	_press(pointer, at, false)


func _back() -> void:
	get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)


func _middle(control: Control) -> Vector2:
	return control.get_global_rect().get_center()


# The menu


func _check_window() -> void:
	var view: Rect2 = get_viewport_rect()
	_expect(view.size.y > 900.0, "the view is lower than these checks need")
	_expect(_menu_button.get_global_rect() == Rect2(16.0, 0.0, 80.0, 40.0), "the menu button is at %s" % _menu_button.get_global_rect())
	_expect_menu(false, "", "at the start")
	_menu.open(true)
	await get_tree().process_frame
	_expect(_window.size == Vector2(400.0, 432.0), "the window is %s" % _window.size)
	_expect(_middle(_window) == view.get_center(), "the window's middle is %s" % _middle(_window))
	_expect(_resume.size == Vector2(336.0, 80.0) and _quit.size == Vector2(336.0, 80.0), "the buttons' size")
	_expect(_controls.size == Vector2(336.0, 80.0), "the Controls button's size")
	_expect(_quit.visible and _controls.visible, "Controls and Quit show on a computer")
	_menu.set_phone(true)
	await get_tree().process_frame
	_expect(_controls.visible and not _quit.visible, "a phone shows Controls and no Quit")
	_expect(_window.size == Vector2(400.0, 336.0), "on a phone the window is %s" % _window.size)
	_expect(_middle(_window) == view.get_center(), "on a phone its middle is %s" % _middle(_window))
	_menu.set_phone(false)
	_expect(_quit.visible, "Quit didn't come back")
	_menu.close()
	_opened.clear()
	_menu.close()
	_expect(_opened.is_empty(), "closing a closed menu reports something")
	_menu.open(false)
	_menu.open(true)
	_expect(_opened == ([true] as Array[bool]), "opening an open menu reports something")
	_expect_menu(true, "", "opened twice")
	_menu.close()
	# With a tall panel from here on: its height must never change.
	var spot: Vector2 = Vector2(300.0, 20.0)
	_mouse(spot, true)
	_mouse_move(spot, spot + Vector2(0.0, PANEL_HEIGHT))
	_mouse(spot + Vector2(0.0, PANEL_HEIGHT), false)
	_expect(_top_bar.panel_height() == PANEL_HEIGHT, "the panel is %s high" % _top_bar.panel_height())


func _check_input_map() -> void:
	for code: Key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = code
		_expect(InputMap.event_is_action(event, &"ui_accept"), "ui_accept lost key %d" % code)
	_expect(not ProjectSettings.get_setting("application/config/quit_on_go_back"), "the back button quits")


func _check_keys_and_buttons() -> void:
	var ways: Dictionary[String, Callable] = {
		"Esc": _tap_key.bind(KEY_ESCAPE),
		"Start": _tap_pad.bind(JOY_BUTTON_START),
		"back": _back,
		"B": _tap_pad.bind(JOY_BUTTON_B),
	}
	for way: String in ways:
		_opened.clear()
		ways[way].call()
		if way == "B":
			_expect_menu(false, "", "B while closed")
		else:
			_expect_menu(true, "Resume", "opened by " + way)
			_expect(_opened == ([true] as Array[bool]), "%s: reported %s" % [way, _opened])
			_menu.close()
	for way: String in ways:
		_menu.open(true)
		_opened.clear()
		ways[way].call()
		_expect_menu(false, "", "closed by " + way)
		_expect(_opened == ([false] as Array[bool]), "closed by %s: reported %s" % [way, _opened])
	# Holding Esc must not flicker.
	_key(KEY_ESCAPE, true)
	for i: int in 3:
		_key(KEY_ESCAPE, true, true)
	_key(KEY_ESCAPE, false)
	_expect_menu(true, "Resume", "Esc held")
	_menu.close()


func _check_pointers_open() -> void:
	for pointer: int in [-1, 0, 1]:
		_tap_at(pointer, _middle(_menu_button))
		_expect_menu(true, "", "opened by pointer %d" % pointer)
		for code: Key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			_tap_key(code)
			_expect_menu(true, "", "key %d with nothing highlighted" % code)
		_tap_pad(JOY_BUTTON_A)
		_expect_menu(true, "", "A with nothing highlighted")
		_expect(not _typing.visible, "Enter opened chat behind the menu")
		_tap_at(pointer, _middle(_resume))
		_expect_menu(false, "", "Resume by pointer %d" % pointer)


func _check_outside() -> void:
	var spots: Dictionary[String, Vector2] = {
		"beside the window": BESIDE,
		"on the menu button": _middle(_menu_button),
		"on the chat button": _middle(_chat_button),
		"on the empty bar": _bar.global_position + Vector2(300.0, 20.0),
	}
	for pointer: int in [-1, 0, 1]:
		for spot: String in spots:
			var what: String = "pointer %d %s" % [pointer, spot]
			_menu.open(true)
			_opened.clear()
			_press(pointer, spots[spot], true)
			_expect(_menu.is_open(), what + ": closed before letting go")
			_press(pointer, spots[spot], false)
			_expect_menu(false, "", what)
			_expect(_opened == ([false] as Array[bool]), "%s: reported %s" % [what, _opened])
			_expect(_top_bar.panel_height() == PANEL_HEIGHT, what + ": the bar moved")
			_expect(not _typing.visible, what + ": chat opened")
		_menu.open(false)
		_tap_at(pointer, _window.global_position + Vector2(10.0, 10.0))
		_expect(_menu.is_open(), "pointer %d: the window's background closed it" % pointer)
		_menu.close()

	_menu.open(false)
	for index: int in 2:
		_finger(BESIDE, true, index)
		_finger(BESIDE, false, index, true)
		_expect(_menu.is_open(), "a cancelled touch closed it")
	# Finger 0 is down on the window and finger 1 outside: only letting go of 1 closes.
	_finger(_window.global_position + Vector2(10.0, 10.0), true, 0)
	_finger(BESIDE, true, 1)
	_finger(_window.global_position + Vector2(10.0, 10.0), false, 0)
	_expect(_menu.is_open(), "another finger's release closed it")
	_finger(BESIDE, false, 1)
	_expect(not _menu.is_open(), "letting go outside doesn't close it")

	for pointer: int in [-1, 0, 1]:
		_press(pointer, BESIDE + Vector2(700.0, 0.0), true)
		_tap_key(KEY_ESCAPE)
		_press(pointer, BESIDE + Vector2(700.0, 0.0), false)
		_expect(_menu.is_open(), "pointer %d pressed before opening closed it" % pointer)
		_menu.close()
	# Pressed outside, closed by key and opened again: the old press is forgotten.
	_menu.open(true)
	_mouse(BESIDE, true)
	_tap_key(KEY_ESCAPE)
	_tap_key(KEY_ESCAPE)
	_mouse(BESIDE, false)
	_expect(_menu.is_open(), "a press from the last time closed it")
	_menu.close()


## In a menu of its own, so nothing really quits.
func _check_quit() -> void:
	var menu: GameMenu = GAME_MENU.instantiate() as GameMenu
	var quits: Array[bool] = []
	menu.quit_chosen.connect(func() -> void: quits.append(true))
	add_child(menu)
	# This menu isn't connected to the chat, and a button doesn't use up Enter.
	_chat.set_enabled(false)
	# The highlight can only move once the buttons have their places.
	menu.open(true)
	await get_tree().process_frame
	menu.close()
	for confirm: Callable in [_tap_key.bind(KEY_ENTER), _tap_pad.bind(JOY_BUTTON_A)]:
		quits.clear()
		menu.open(true)
		_tap_key(KEY_DOWN)
		_tap_key(KEY_DOWN)
		_tap_key(KEY_DOWN)
		confirm.call()
		_expect(quits.size() == 1, "Quit reported %d times" % quits.size())
		menu.close()
	menu.free()
	_chat.set_enabled(true)
	_expect(_hud != null and not _menu.is_open(), "the level's own menu opened")


func _check_highlight() -> void:
	_menu.open(true)
	_tap_key(KEY_UP)
	_expect_menu(true, "Resume", "Up on the first button")
	for highlighted: String in ["PlayTogether", "Controls", "Quit", "Quit"]:
		_tap_key(KEY_DOWN)
		_expect_menu(true, highlighted, "Down to " + highlighted)
	for code: Key in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_LEFT, KEY_RIGHT]:
		_tap_key(code)
		_expect_menu(true, "Quit", "key %d" % code)
	_tap_key(KEY_UP)
	_expect_menu(true, "Controls", "Up from Quit")
	_tap_key(KEY_UP)
	_expect_menu(true, "PlayTogether", "Up again")
	_tap_key(KEY_UP)
	_expect_menu(true, "Resume", "Up a third time")
	_tap_key(KEY_S)
	_expect_menu(true, "Resume", "S")
	_tap_key(KEY_TAB)
	_expect_menu(true, "PlayTogether", "Tab")
	_tap_pad(JOY_BUTTON_DPAD_UP)
	_expect_menu(true, "Resume", "direction pad up")
	_menu.close()

	var first_presses: Dictionary[String, Callable] = {
		"Down": _tap_key.bind(KEY_DOWN),
		"Up": _tap_key.bind(KEY_UP),
		"Tab": _tap_key.bind(KEY_TAB),
		"direction pad down": _tap_pad.bind(JOY_BUTTON_DPAD_DOWN),
		"direction pad up": _tap_pad.bind(JOY_BUTTON_DPAD_UP),
	}
	for way: String in first_presses:
		_menu.open(false)
		first_presses[way].call()
		await get_tree().process_frame
		_expect_menu(true, "Resume", way + " with nothing highlighted")
		_menu.close()

	# A pushed stick sends several events in one frame. Godot moves the highlight only for
	# a stick event between physics ticks, where real ones arrive too.
	_menu.open(false)
	await get_tree().process_frame
	for value: float in [0.55, 0.8, 1.0]:
		_stick(JOY_AXIS_LEFT_Y, value)
	await get_tree().process_frame
	_expect_menu(true, "Resume", "stick with nothing highlighted")
	_menu.close()
	# Still held: it must not move the highlight of a menu that opens now.
	await get_tree().process_frame
	_tap_pad(JOY_BUTTON_START)
	for value: float in [0.97, 1.0]:
		_stick(JOY_AXIS_LEFT_Y, value)
	await get_tree().process_frame
	_stick(JOY_AXIS_LEFT_Y, 0.98)
	_expect_menu(true, "Resume", "opened with the stick held down")
	_stick(JOY_AXIS_LEFT_Y, 0.0)
	await get_tree().process_frame
	_stick(JOY_AXIS_LEFT_Y, 1.0)
	_expect_menu(true, "PlayTogether", "stick pushed again")
	_stick(JOY_AXIS_LEFT_Y, 0.0)
	_menu.close()


func _check_menu_button_and_bar() -> void:
	var from: Vector2 = _middle(_menu_button)
	for pointer: int in [-1, 0, 1]:
		for distance: float in [11.0, 12.0]:
			var what: String = "pointer %d moved %s from the menu button" % [pointer, distance]
			var start: Vector2 = Vector2(from.x, _middle(_menu_button).y)
			var end: Vector2 = start + Vector2(0.0, distance)
			_press(pointer, start, true)
			if pointer < 0:
				_mouse_move(start, end)
			else:
				_finger_move(start, end, pointer)
			_press(pointer, end, false)
			var is_drag: bool = distance >= 12.0
			_expect(_menu.is_open() != is_drag, what + ": the menu")
			var height: float = PANEL_HEIGHT + (distance if is_drag else 0.0)
			_expect(absf(_top_bar.panel_height() - height) < 0.01, "%s: panel at %s" % [what, _top_bar.panel_height()])
			_menu.close()
			_drag_bar(PANEL_HEIGHT)
	# The empty bar right beside the button is still the bar.
	var beside: Vector2 = _bar.global_position + Vector2(110.0, 20.0)
	_tap_at(-1, beside)
	_expect(_top_bar.panel_height() == 0.0 and not _menu.is_open(), "a tap beside the button doesn't close the panel")
	_tap_at(0, Vector2(110.0, 20.0))
	_expect(is_equal_approx(_top_bar.panel_height(), PANEL_HEIGHT), "a tap beside the button doesn't open the panel")


func _drag_bar(height: float) -> void:
	var start: Vector2 = _bar.global_position + Vector2(300.0, 20.0)
	var end: Vector2 = Vector2(start.x + 20.0, height + 20.0)
	_mouse(start, true)
	_mouse_move(start, end)
	_mouse(end, false)


# With typing


func _check_typing() -> void:
	_posted = 0
	_tap_key(KEY_ENTER)
	_expect(_typing.visible, "Enter opens the field")
	_tap_key(KEY_ESCAPE)
	_expect(not _typing.visible and not _menu.is_open(), "the first Esc only closes the field")
	_tap_key(KEY_ESCAPE)
	_expect_menu(true, "Resume", "the second Esc")
	_menu.close()

	var ways: Dictionary[String, Callable] = {
		"Start": _tap_pad.bind(JOY_BUTTON_START),
		"the mouse": _tap_at.bind(-1, _middle(_menu_button)),
		"finger 0": _tap_at.bind(0, _middle(_menu_button)),
		"finger 1": _tap_at.bind(1, _middle(_menu_button)),
	}
	for way: String in ways:
		_chat.toggle()
		_key(KEY_A, true, false, "a")
		_key(KEY_A, false)
		_expect(_field.text == "a", way + ": not typing")
		ways[way].call()
		_expect(not _typing.visible, way + " while typing leaves the field open")
		_expect_menu(true, "Resume" if way == "Start" else "", way + " while typing")
		_expect(not _player._controls_enabled, way + " while typing: the player can walk")
		_menu.close()
		_expect(_player._controls_enabled, way + ": closing doesn't bring the controls back")
	_chat.toggle()
	_back()
	_expect(not _typing.visible and not _menu.is_open(), "back while typing only closes the field")

	_menu.open(false)
	_tap_key(KEY_ENTER)
	_tap_key(KEY_KP_ENTER)
	_chat.toggle()
	_expect(not _typing.visible, "chat opened behind the menu")
	_menu.close()
	_expect(not _typing.visible, "chat opened by itself after the menu")
	_tap_key(KEY_ENTER)
	_expect(_typing.visible and _field.text == "", "chat doesn't open after the menu")
	_tap_key(KEY_ESCAPE)
	_expect(_posted == 0, "something was posted")
	_expect(is_equal_approx(_top_bar.panel_height(), PANEL_HEIGHT), "the panel changed its height")


func _check_held_key() -> void:
	_key(KEY_W, true, false, "w")
	_chat.toggle()
	for i: int in 2:
		_key(KEY_W, true, true, "w")
	_expect(_field.text == "", "a held walking key typed '%s'" % _field.text)
	_key(KEY_W, false)
	_key(KEY_W, true, false, "w")
	_key(KEY_W, true, true, "w")
	_expect(_field.text == "ww", "a new held key typed '%s'" % _field.text)
	_key(KEY_W, false)
	_chat.toggle()


# With the player


func _check_controls() -> void:
	_drag_bar(0.0)
	var steps: Dictionary[String, Callable] = {
		"nothing open": func() -> void: pass,
		"typing": _chat.toggle,
		"typing, then the menu": _tap_at.bind(-1, _middle(_menu_button)),
		"both closed": _menu.close,
		"menu": _menu.open.bind(true),
		"menu closed": _menu.close,
	}
	var on: Array[String] = ["nothing open", "both closed", "menu closed"]
	for step: String in steps:
		steps[step].call()
		_expect(_player._controls_enabled == (step in on), step + ": the player's controls")
		await get_tree().process_frame
		_expect(_touch_controls.visible == (step in on), step + ": the touch controls")


## Runs one of the player's own ticks from open ground and gives its velocity.
func _walked() -> Vector2:
	_player.position = OPEN_GROUND
	_player._physics_process(TICK)
	return _player.velocity


func _expect_walk(direction: Vector2, what: String) -> void:
	var wanted: Vector2 = direction * _player.tuning.walk_speed
	var got: Vector2 = _walked()
	_expect(got.distance_to(wanted) < 0.01, "%s: walks %s, not %s" % [what, got, wanted])


func _check_walking() -> void:
	await _ticks(1)
	var keys: Dictionary[Key, Vector2] = {
		KEY_W: Vector2.UP, KEY_A: Vector2.LEFT, KEY_S: Vector2.DOWN, KEY_D: Vector2.RIGHT,
		KEY_UP: Vector2.UP, KEY_LEFT: Vector2.LEFT, KEY_DOWN: Vector2.DOWN, KEY_RIGHT: Vector2.RIGHT,
	}
	for code: Key in keys:
		_key(code, true)
		_expect_walk(keys[code], "key %d" % code)
		_key(code, false)
	var pads: Dictionary[JoyButton, Vector2] = {
		JOY_BUTTON_DPAD_UP: Vector2.UP, JOY_BUTTON_DPAD_LEFT: Vector2.LEFT,
		JOY_BUTTON_DPAD_DOWN: Vector2.DOWN, JOY_BUTTON_DPAD_RIGHT: Vector2.RIGHT,
	}
	for button: JoyButton in pads:
		_pad(button, true)
		_expect_walk(pads[button], "direction pad %d" % button)
		_pad(button, false)
	for value: float in [-1.0, 1.0]:
		_stick(JOY_AXIS_LEFT_X, 0.6 * value)
		_expect_walk(Vector2(value, 0.0), "stick to the side")
		_stick(JOY_AXIS_LEFT_X, 0.45 * value)
		_expect_walk(Vector2.ZERO, "stick a little to the side")
		_stick(JOY_AXIS_LEFT_X, 0.0)
		_stick(JOY_AXIS_LEFT_Y, 0.6 * value)
		_expect_walk(Vector2(0.0, value), "stick up or down")
		_stick(JOY_AXIS_LEFT_Y, 0.0)
	_expect_walk(Vector2.ZERO, "nothing pressed")
	_key(KEY_W, true)
	_key(KEY_D, true)
	_expect_walk(Vector2(1.0, -1.0).normalized(), "W and D")
	_key(KEY_W, false)
	_key(KEY_RIGHT, true)
	_expect_walk(Vector2.RIGHT, "D and Right")
	_key(KEY_D, false)
	_expect_walk(Vector2.RIGHT, "D let go, Right still held")
	_key(KEY_A, true)
	_expect_walk(Vector2.ZERO, "A and Right")
	_key(KEY_A, false)
	_key(KEY_RIGHT, false)
	_key(KEY_D, true)
	_menu.open(true)
	_expect_walk(Vector2.ZERO, "D held, menu open")
	_menu.close()
	_expect_walk(Vector2.RIGHT, "D held, menu closed again")
	_key(KEY_D, false)


func _check_joystick() -> void:
	var from: Vector2 = Vector2(200.0, 900.0)
	var to: Vector2 = from + Vector2(100.0, 0.0)
	_finger(from, true, 0)
	_finger_move(from, to, 0)
	await _ticks(1)
	_expect_walk(Vector2.RIGHT, "joystick to the right")
	_tap_at(1, _middle(_menu_button))
	_expect_menu(true, "", "a second finger on the menu button")
	_expect_walk(Vector2.ZERO, "joystick held, menu open")
	# The joystick hides at the end of the frame and must not let go of the finger.
	await _ticks(2)
	_expect_walk(Vector2.ZERO, "joystick hidden")
	_tap_key(KEY_ESCAPE)
	await _ticks(2)
	_expect_walk(Vector2.RIGHT, "joystick still held, menu closed")
	_tap_at(1, _middle(_menu_button))
	await _ticks(2)
	_finger(to, false, 0)
	_expect(_menu.is_open(), "lifting the joystick's finger closed the menu")
	_menu.close()
	await _ticks(2)
	_expect_walk(Vector2.ZERO, "joystick let go")


## `delay` counts from the tick in which the controls come back to the one that reads the
## press. A simulated press is read in the tick after the one it is sent in.
func _check_jump_rule() -> void:
	_player.set_physics_process(true)
	var jumps: Dictionary[int, bool] = {0: false, 1: false, 2: true, 3: true}
	for delay: int in jumps:
		_player.set_controls_enabled(false)
		if delay == 0:
			_key(KEY_SPACE, true)
		await _ticks(1)
		_player.set_controls_enabled(true)
		if delay > 0:
			await _ticks(delay - 1)
			_key(KEY_SPACE, true)
			await _ticks(1)
		await _ticks(1)
		var jumped: bool = _player.motion.state == JumpMotion.State.AIR
		_expect(jumped == jumps[delay], "a press %d ticks after the controls: jumped is %s" % [delay, jumped])
		_key(KEY_SPACE, false)
		_land()
	_player.set_physics_process(false)


func _land() -> void:
	_player.motion.feet = 0.0
	_player.motion.speed = 0.0
	_player.motion.state = JumpMotion.State.GROUND


func _check_confirm_without_jump() -> void:
	_player.set_physics_process(true)
	for way: String in ["Enter", "keypad Enter", "Space", "A"]:
		_menu.open(true)
		await _ticks(1)
		_confirm(way, true)
		_expect(_menu.is_open(), way + " closes before it is let go")
		_confirm(way, false)
		_expect_menu(false, "", "Resume by " + way)
		_expect(not _typing.visible, way + " on Resume opened chat")
		for i: int in 5:
			await _ticks(1)
			_expect(_player.motion.state == JumpMotion.State.GROUND, way + " on Resume made the player jump")
	_player.set_physics_process(false)


func _confirm(way: String, pressed: bool) -> void:
	match way:
		"Enter":
			_key(KEY_ENTER, pressed)
		"keypad Enter":
			_key(KEY_KP_ENTER, pressed)
		"Space":
			_key(KEY_SPACE, pressed)
		"A":
			_pad(JOY_BUTTON_A, pressed)


func _check_open_in_the_air() -> void:
	await _ticks(1)
	_player.position = OPEN_GROUND
	_key(KEY_D, true)
	_player.tick(TICK, Vector2.ZERO, true)
	for i: int in 5:
		_player._physics_process(TICK)
	var x: float = _player.position.x
	_expect(x > OPEN_GROUND.x and _player.motion.feet > 0.0, "the player is not jumping sideways")
	_menu.open(true)
	_player._physics_process(TICK)
	_expect(_player.motion.state == JumpMotion.State.AIR, "opening the menu cut the jump short")
	for i: int in 40:
		_player._physics_process(TICK)
	_expect(_player.motion.state == JumpMotion.State.GROUND, "the jump did not finish")
	_expect(_player.position.x == x, "the player drifted behind the menu")
	_key(KEY_D, false)
	_menu.close()
