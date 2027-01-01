extends Node2D
## Automatic checks of the menu's touch page, together with the bar, the chat, the touch
## controls and the player on the real map, as on a phone, with simulated keys, gamepad,
## mouse and fingers. A wrong result is a push_error(), which `smoke` catches. The look
## and a real phone are not covered here.

## The size comes from here, never from the player's own settings.
const SETTINGS_FILE: String = "user://test_settings.cfg"
## Physics ticks to wait until everything has its place.
const SETTLE_TICKS: int = 2
## Over the game, away from everything.
const BESIDE: Vector2 = Vector2(576.0, 600.0)
const PANEL_HEIGHT: float = 300.0
const MOUSE: int = -1

var _checks: int = 0
var _finished: bool = false
## What the menu reported, in order.
var _reported: Array[String] = []

@onready var _settings: GameSettings = get_node(^"/root/Settings")
@onready var _player: Player = $TestplaySmallMap/Sorted/Player
@onready var _menu: GameMenu = $TestplaySmallMap/LevelHud/GameMenu
@onready var _window: Control = $TestplaySmallMap/LevelHud/GameMenu/Screen/Window
@onready var _dim: Control = $TestplaySmallMap/LevelHud/GameMenu/Screen/Dim
@onready var _controls: Button = $TestplaySmallMap/LevelHud/GameMenu/Screen/Window/Rows/Controls
@onready var _quit: Button = $TestplaySmallMap/LevelHud/GameMenu/Screen/Window/Rows/Quit
@onready var _keys_page: ControlsPage = $TestplaySmallMap/LevelHud/GameMenu/Screen/Window/ControlsPage
@onready var _page: TouchPage = $TestplaySmallMap/LevelHud/GameMenu/Screen/TouchPage
@onready var _slider: TouchSlider = $TestplaySmallMap/LevelHud/GameMenu/Screen/TouchPage/Row/Slider
@onready var _percent: Label = $TestplaySmallMap/LevelHud/GameMenu/Screen/TouchPage/Row/Percent
@onready var _space: Control = $TestplaySmallMap/LevelHud/GameMenu/Screen/TouchPage/Row/Space
@onready var _hint: Label = $TestplaySmallMap/LevelHud/GameMenu/Screen/TouchPage/Row/Space/Hint
@onready var _reset: Button = $TestplaySmallMap/LevelHud/GameMenu/Screen/TouchPage/Row/Reset
@onready var _back_button: Button = $TestplaySmallMap/LevelHud/GameMenu/Screen/TouchPage/Row/Back
@onready var _top_bar: TopBar = $TestplaySmallMap/LevelHud/TopBar
@onready var _bar: Control = $TestplaySmallMap/LevelHud/TopBar/Bar
@onready var _panel: ChatPanel = $TestplaySmallMap/LevelHud/ChatPanel
@onready var _panel_box: Control = $TestplaySmallMap/LevelHud/ChatPanel/Background
@onready var _list: RichTextLabel = $TestplaySmallMap/LevelHud/ChatPanel/Background/List
@onready var _touch_controls: TouchControls = $TestplaySmallMap/LevelHud/TouchControls
@onready var _joystick: TouchJoystick = $TestplaySmallMap/LevelHud/TouchControls/VirtualJoystick
@onready var _jump_button: TouchScreenButton = $TestplaySmallMap/LevelHud/TouchControls/JumpCorner/JumpButton


func _enter_tree() -> void:
	# Before the jump button looks for a touch screen.
	Input.emulate_touch_from_mouse = true


func _ready() -> void:
	# Headless frames can run faster than physics ticks; keep them one to one.
	Engine.max_fps = Engine.physics_ticks_per_second
	_delete_file()
	_settings.use_file(SETTINGS_FILE)
	_player.set_physics_process(false)
	# Without a touch screen the joystick is hidden otherwise, and takes no finger.
	_joystick.visibility_mode = VirtualJoystick.VISIBILITY_ALWAYS
	_menu.set_phone(true)
	_menu.opened_changed.connect(func(open: bool) -> void: _reported.append("menu %s" % open))
	_menu.touch_page_changed.connect(func(open: bool) -> void: _reported.append("page %s" % open))
	@warning_ignore("missing_await")
	_run()


func _exit_tree() -> void:
	_delete_file()
	if not _finished:
		push_error("touch page: the checks did not finish")


func _delete_file() -> void:
	if FileAccess.file_exists(SETTINGS_FILE):
		DirAccess.remove_absolute(SETTINGS_FILE)


func _run() -> void:
	await _ticks(SETTLE_TICKS)
	await _check_menu()
	await _check_opened_by_key()
	await _check_opened_by_finger()
	await _check_what_shows()
	_check_drag()
	_check_two_fingers()
	_check_move()
	_check_hint()
	await _check_closed_while_dragging()
	_check_choose_by_key()
	_check_reset()
	await _check_presses_beside()
	await _check_going_back()
	_check_closed_by_code()
	await _check_chat_panel()
	await _check_dragged_bar()
	_check_computer()
	_finished = true
	print("touch page: %d checks done in %d frames" % [_checks, Engine.get_process_frames()])


func _expect(passed: bool, what: String) -> void:
	_checks += 1
	if not passed:
		push_error("touch page: " + what)


## `page` is "" for closed, "first" or "touch".
func _expect_page(page: String, highlighted: String, what: String) -> void:
	_expect(_menu.is_open() == (page != ""), "%s: open is %s" % [what, _menu.is_open()])
	_expect(_window.is_visible_in_tree() == (page == "first"), what + ": the window")
	_expect(_dim.is_visible_in_tree() == (page == "first"), what + ": the dimming")
	_expect(_page.is_visible_in_tree() == (page == "touch"), what + ": the page")
	_expect(_top_bar.visible == (page != "touch"), what + ": the top bar")
	var focused: Control = get_viewport().gui_get_focus_owner()
	var found: String = String(focused.name) if focused != null else ""
	_expect(found == highlighted, "%s: '%s' is highlighted, not '%s'" % [what, found, highlighted])


func _expect_size(percent: int, what: String) -> void:
	_expect(_settings.touch_size() == percent, "%s: the size is %d, not %d" % [what, _settings.touch_size(), percent])
	_expect(is_equal_approx(_slider.value, percent), "%s: the slider is at %s" % [what, _slider.value])
	_expect(_percent.text == "%d%%" % percent, "%s: it says %s" % [what, _percent.text])
	_expect(is_equal_approx(_joystick.joystick_size, 0.69 * percent), "%s: the ring is %s" % [what, _joystick.joystick_size])
	_expect(is_equal_approx(_jump_button.scale.x, percent / 100.0), "%s: the jump button is %s times" % [what, _jump_button.scale])


## The size in the file, or 0 without a file.
func _written() -> int:
	var file: ConfigFile = ConfigFile.new()
	if not FileAccess.file_exists(SETTINGS_FILE) or file.load(SETTINGS_FILE) != OK:
		return 0
	return file.get_value("touch", "size", 0)


# Simulated input


func _ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap_key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		_send(event)


func _tap_pad(button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventJoypadButton = InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		event.pressure = 1.0 if pressed else 0.0
		_send(event)


## Positions are in game pixels; real events carry window pixels.
func _in_window(at: Vector2) -> Vector2:
	return get_viewport().get_final_transform() * at


## `pointer` is -1 for the mouse, else a finger.
func _press(pointer: int, at: Vector2, pressed: bool) -> void:
	if pointer == MOUSE:
		var button: InputEventMouseButton = InputEventMouseButton.new()
		button.button_index = MOUSE_BUTTON_LEFT
		button.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0 as MouseButtonMask
		button.pressed = pressed
		button.position = _in_window(at)
		button.global_position = button.position
		_send(button)
	else:
		var touch: InputEventScreenTouch = InputEventScreenTouch.new()
		touch.index = pointer
		touch.position = _in_window(at)
		touch.pressed = pressed
		_send(touch)


func _finger_move(from: Vector2, to: Vector2, index: int = 0) -> void:
	var event: InputEventScreenDrag = InputEventScreenDrag.new()
	event.index = index
	event.position = _in_window(to)
	event.relative = event.position - _in_window(from)
	_send(event)


func _tap(pointer: int, at: Vector2) -> void:
	_press(pointer, at, true)
	_press(pointer, at, false)


func _middle(control: Control) -> Vector2:
	return control.get_global_rect().get_center()


func _back() -> void:
	get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)


## Opens the page by finger, so nothing is highlighted.
func _open_page() -> void:
	_menu.open(false)
	_tap(0, _middle(_controls))


# The page


func _check_menu() -> void:
	_menu.open(true)
	await get_tree().process_frame
	_expect_page("first", "Resume", "opened")
	_expect(_controls.is_visible_in_tree() and not _quit.is_visible_in_tree(), "a phone shows Controls and no Quit")
	_expect(_window.size == Vector2(400.0, 336.0), "the window is %s" % _window.size)
	_menu.close()


func _check_opened_by_key() -> void:
	var ways: Dictionary[String, Callable] = {
		"Enter": _tap_key.bind(KEY_ENTER), "A": _tap_pad.bind(JOY_BUTTON_A),
	}
	for percent: int in [75, 100, 150]:
		_settings.set_touch_size(percent)
		for way: String in ways:
			_menu.open(true)
			_tap_key(KEY_DOWN)
			_tap_key(KEY_DOWN)
			_reported.clear()
			ways[way].call()
			_expect_page("touch", "Slider", "%d by %s" % [percent, way])
			_expect_size(percent, "opened by " + way)
			_expect(_reported == (["page true"] as Array[String]), "opening reported %s" % [_reported])
			_tap_key(KEY_ESCAPE)
			_expect_page("first", "Controls", "Esc after " + way)
			_menu.close()
	_settings.reset()
	await get_tree().process_frame


func _check_opened_by_finger() -> void:
	for pointer: int in [MOUSE, 0, 1]:
		_menu.open(false)
		_tap(pointer, _middle(_controls))
		_expect_page("touch", "", "tapped by %d" % pointer)
		await get_tree().process_frame
		_tap_key(KEY_ENTER)
		_tap_pad(JOY_BUTTON_A)
		_expect_page("touch", "", "Enter with nothing highlighted")
		_expect_size(100, "Enter with nothing highlighted")
		_tap_key(KEY_ESCAPE)
		_expect_page("first", "", "Esc after pointer %d" % pointer)
		_menu.close()
	_settings.set_touch_size(150)
	for code: Key in [KEY_UP, KEY_DOWN, KEY_TAB]:
		_open_page()
		_tap_key(code)
		_expect_page("touch", "Slider", "first step with key %d" % code)
		_menu.close()
	_settings.reset()


func _check_what_shows() -> void:
	# The joystick's own mode in the game.
	_joystick.visibility_mode = VirtualJoystick.VISIBILITY_WHEN_TOUCHED
	_open_page()
	await get_tree().process_frame
	_expect(_touch_controls.visible, "the touch controls are hidden on the page")
	_expect(_joystick.visibility_mode == VirtualJoystick.VISIBILITY_ALWAYS, "the ring doesn't show without a touch")
	_expect(_jump_button.is_visible_in_tree(), "the jump button is hidden on the page")
	var view: Vector2 = get_viewport_rect().size
	_expect(_page.get_global_rect() == Rect2(0.0, 0.0, view.x, 96.0), "the bar is at %s" % _page.get_global_rect())
	_expect(_slider.size == Vector2(440.0, 64.0), "the slider is %s" % _slider.size)
	_expect(_reset.size == Vector2(136.0, 64.0), "a button is %s" % _reset.size)
	_expect(_back_button.get_global_rect().end == Vector2(view.x - 16.0, 80.0), "Back ends at %s" % _back_button.get_global_rect().end)
	_tap_key(KEY_ESCAPE)
	await get_tree().process_frame
	_expect(not _touch_controls.visible, "the touch controls show on the first page")
	_expect(_joystick.visibility_mode == VirtualJoystick.VISIBILITY_WHEN_TOUCHED, "the ring's own mode didn't come back")
	_menu.close()
	await get_tree().process_frame
	_expect(_touch_controls.visible, "the touch controls didn't come back")
	_joystick.visibility_mode = VirtualJoystick.VISIBILITY_ALWAYS


## The left end, the middle or the right end of the slider, as 0, 0.5 and 1.
func _on_slider(part: float) -> Vector2:
	var box: Rect2 = _slider.get_global_rect()
	return Vector2(lerpf(box.position.x + 1.0, box.end.x - 1.0, part), box.get_center().y)


func _move(pointer: int, from: Vector2, to: Vector2) -> void:
	if pointer != MOUSE:
		_finger_move(from, to, pointer)
		return
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	event.position = _in_window(to)
	event.global_position = event.position
	event.relative = event.position - _in_window(from)
	_send(event)


func _check_drag() -> void:
	_expect(_slider.min_value == 75.0 and _slider.max_value == 150.0 and _slider.step == 5.0, "the slider's range")
	for pointer: int in [MOUSE, 0, 1]:
		var what: String = "dragged by pointer %d" % pointer
		_settings.reset()
		_open_page()
		_expect_size(100, what + ", at the start")
		_press(pointer, _on_slider(1.0 / 3.0), true)
		_expect_size(100, what + ", pressed at 100%")
		_move(pointer, _on_slider(1.0 / 3.0), _on_slider(1.0))
		_expect_size(150, what + " to the right end")
		_expect(_written() == 100, what + ": written while dragging, as %d" % _written())
		_move(pointer, _on_slider(1.0), _on_slider(0.0))
		_expect_size(75, what + " to the left end")
		_move(pointer, _on_slider(0.0), _on_slider(0.6))
		_expect_size(120, what + " to the middle")
		# Off the bar, over the game: still the same drag.
		_move(pointer, _on_slider(0.6), _on_slider(1.0) + Vector2(300.0, 500.0))
		_expect_size(150, what + " past the end")
		_press(pointer, _on_slider(1.0) + Vector2(300.0, 500.0), false)
		_expect_size(150, what + ", let go")
		_expect(_written() == 150, what + ": let go, written as %d" % _written())
		_expect_page("touch", "", what)
		_tap_key(KEY_LEFT)
		_expect_size(150, what + ", then Left with nothing highlighted")
		# A tap on the bar goes there.
		_press(pointer, _on_slider(0.0), true)
		_press(pointer, _on_slider(0.0), false)
		_expect_size(75, "tapped by pointer %d" % pointer)
		_expect(_written() == 75, "tapped by pointer %d: written as %d" % [pointer, _written()])
		_settings.use_file(SETTINGS_FILE)
		_expect_size(75, "read again")
		_menu.close()
	_settings.reset()


## One finger rests on the joystick while another drags, and a third one interferes.
func _check_two_fingers() -> void:
	var ring: Vector2 = _middle(_joystick)
	_press(0, ring, true)
	_menu.open(false)
	_tap(1, _middle(_controls))
	_press(1, _on_slider(0.0), true)
	_expect_size(75, "a second finger pressed")
	_move(1, _on_slider(0.0), _on_slider(1.0))
	_expect_size(150, "a second finger dragged")
	_press(2, _on_slider(0.0), true)
	_move(2, _on_slider(0.0), _on_slider(0.1))
	_press(2, _on_slider(0.1), false)
	_expect_size(150, "a third finger")
	_expect(_written() == 100, "a third finger ended the drag")
	_move(1, _on_slider(1.0), _on_slider(0.6))
	_expect_size(120, "still dragged by the second finger")
	_press(1, _on_slider(0.6), false)
	_expect(_written() == 120, "let go by the second finger: written as %d" % _written())
	_press(0, ring, false)
	_expect_page("touch", "", "two fingers")
	_menu.close()
	_settings.reset()


func _jump_middle() -> Vector2:
	return _jump_button.global_position + _jump_button.texture_normal.get_size() * _jump_button.scale / 2.0


## A control follows a finger on the open page, also while another one uses the bar.
func _check_move() -> void:
	for pointer: int in [MOUSE, 1]:
		_open_page()
		var from: Vector2 = _jump_middle()
		var to: Vector2 = from - Vector2(200.0, 150.0)
		_press(pointer, from, true)
		_move(pointer, from, to)
		_expect(_jump_middle().distance_to(to) < 0.01, "pointer %d: the jump button is at %s" % [pointer, _jump_middle()])
		_press(2, _on_slider(0.0), true)
		_move(2, _on_slider(0.0), _on_slider(1.0))
		_press(2, _on_slider(1.0), false)
		_expect_size(150, "the slider during a drag")
		_expect(_jump_middle().distance_to(to) < 0.01, "pointer %d: the slider moved the jump button to %s" % [pointer, _jump_middle()])
		_press(pointer, to, false)
		_expect_page("touch", "", "a drag by pointer %d" % pointer)
		_expect(_settings.touch_place("jump") != Vector2i.ZERO, "pointer %d: the place isn't kept" % pointer)
		_tap(0, _middle(_reset))
		_expect(_settings.touch_place("jump") == Vector2i.ZERO, "Reset left a place")
		_expect(_jump_middle().distance_to(from) < 0.01, "Reset puts the jump button at %s" % _jump_middle())
		_menu.close()
	# The screen beside the menu's window closes the menu again.
	_menu.open(false)
	_tap(0, BESIDE + Vector2(400.0, 0.0))
	_expect_page("", "", "a press beside the window after the touch page")


func _check_hint() -> void:
	_open_page()
	_expect(_hint.is_visible_in_tree() and _hint.text == "Drag the controls to move them", "the hint")
	_expect(_hint.get_line_count() <= 2, "the hint has %d lines" % _hint.get_line_count())
	_expect(_page.size.y == 96.0, "the hint makes the bar %s high" % _page.size.y)
	_menu.close()
	var width: float = _space.size.x
	for case: Vector2 in [Vector2(199.0, 0.0), Vector2(200.0, 1.0), Vector2(30.0, 0.0), Vector2(width, 1.0)]:
		_space.size.x = case.x
		_expect(_hint.visible == (case.y > 0.0), "the hint with %s pixels: %s" % [case.x, _hint.visible])


## The page closes under a finger that still drags the slider.
func _check_closed_while_dragging() -> void:
	_open_page()
	_press(0, _on_slider(1.0 / 3.0), true)
	_move(0, _on_slider(1.0 / 3.0), _on_slider(1.0))
	_tap_key(KEY_ESCAPE)
	_expect_page("first", "", "Esc while dragging")
	_expect(_written() == 150, "Esc while dragging: written as %d" % _written())
	_move(0, _on_slider(1.0), _on_slider(0.0))
	_press(0, _on_slider(0.0), false)
	_expect(_settings.touch_size() == 150, "the slider moved after the page closed")
	_menu.close()
	await get_tree().process_frame
	_open_page()
	_move(0, _on_slider(1.0), _on_slider(0.0))
	_expect_size(150, "moved without a press, opened again")
	_press(0, _on_slider(0.0), true)
	_press(0, _on_slider(0.0), false)
	_expect_size(75, "tapped, opened again")
	_menu.close()
	_settings.reset()


func _check_choose_by_key() -> void:
	_menu.open(true)
	_tap_key(KEY_DOWN)
	_tap_key(KEY_DOWN)
	_tap_key(KEY_ENTER)
	_tap_key(KEY_RIGHT)
	_expect_page("touch", "Slider", "Right")
	_expect_size(105, "Right")
	_expect(_written() == 105, "Right: written as %d" % _written())
	for i: int in 3:
		_tap_pad(JOY_BUTTON_DPAD_LEFT)
	_expect_size(90, "direction pad left")
	_tap_key(KEY_ENTER)
	_expect_page("touch", "Slider", "Enter on the slider")
	for i: int in 20:
		_tap_key(KEY_LEFT)
	_expect_size(75, "Left past the end")
	_expect_page("touch", "Slider", "Left past the end")
	for code: Key in [KEY_DOWN, KEY_UP, KEY_TAB]:
		_slider.grab_focus()
		_tap_key(code)
		_expect_page("touch", "Reset", "from the slider with key %d" % code)
	_tap_key(KEY_LEFT)
	_expect_page("touch", "Slider", "Left from Reset")
	_expect_size(75, "Left from Reset")
	_tap_key(KEY_DOWN)
	_tap_key(KEY_ENTER)
	_expect_page("touch", "Reset", "Reset by key")
	_expect_size(100, "Reset by key")
	_tap_key(KEY_RIGHT)
	_tap_key(KEY_ENTER)
	_expect_page("first", "Controls", "Back by key")
	_menu.close()


func _check_reset() -> void:
	_settings.set_key(&"jump", KEY_J)
	_open_page()
	_tap(0, _on_slider(1.0))
	_expect_size(150, "before Reset")
	_tap(0, _middle(_reset))
	_expect_page("touch", "", "Reset by finger")
	_expect_size(100, "Reset by finger")
	_expect(_settings.key_of(&"jump") == KEY_SPACE, "Reset left a key")
	_menu.close()


func _check_presses_beside() -> void:
	_player.set_physics_process(true)
	_open_page()
	await _ticks(2)
	var ring: Vector2 = _middle(_joystick)
	var jump: Vector2 = _jump_button.global_position + Vector2(48.0, 48.0)
	var start: Vector2 = _player.position
	for pointer: int in [MOUSE, 0, 1]:
		_tap(pointer, BESIDE)
		_expect_page("touch", "", "pointer %d on the game" % pointer)
		_press(pointer, ring, true)
		if pointer != MOUSE:
			_finger_move(ring, ring + Vector2(60.0, 0.0), pointer)
		await _ticks(2)
		_press(pointer, ring + Vector2(60.0, 0.0), false)
		_expect_page("touch", "", "pointer %d on the joystick" % pointer)
		_press(pointer, jump, true)
		_expect(Input.is_action_pressed(&"jump"), "the jump button takes no press, so this checks nothing")
		await _ticks(2)
		_expect(_player.motion.state == JumpMotion.State.GROUND, "the player jumped on the page")
		_press(pointer, jump, false)
		_expect_page("touch", "", "pointer %d on the jump button" % pointer)
	_tap(0, jump)
	_menu.close()
	for i: int in 5:
		await _ticks(1)
		_expect(_player.motion.state == JumpMotion.State.GROUND, "the player jumped after closing")
	_expect(_player.position == start, "the player walked")
	_player.set_physics_process(false)
	_settings.reset()
	# Pressed outside the window, and let go once the page is open or gone again.
	_menu.open(true)
	_press(0, BESIDE + Vector2(400.0, 0.0), true)
	_tap_key(KEY_DOWN)
	_tap_key(KEY_DOWN)
	_tap_key(KEY_ENTER)
	_press(0, BESIDE + Vector2(400.0, 0.0), false)
	_expect_page("touch", "Slider", "a press from the first page")
	_press(0, BESIDE, true)
	_tap_key(KEY_ESCAPE)
	_press(0, BESIDE, false)
	_expect_page("first", "Controls", "a press from the page")
	_menu.close()


func _check_going_back() -> void:
	var ways: Dictionary[String, Callable] = {
		"Esc": _tap_key.bind(KEY_ESCAPE),
		"Start": _tap_pad.bind(JOY_BUTTON_START),
		"B": _tap_pad.bind(JOY_BUTTON_B),
		"back": _back,
	}
	for way: String in ways:
		_open_page()
		_reported.clear()
		ways[way].call()
		_expect_page("first", "", way)
		_expect(_reported == (["page false"] as Array[String]), "%s reported %s" % [way, _reported])
		ways[way].call()
		_expect_page("", "", way + " again")
	_open_page()
	await get_tree().process_frame
	_tap(1, _middle(_back_button))
	_expect_page("first", "", "Back")
	_menu.close()


func _check_closed_by_code() -> void:
	_open_page()
	_reported.clear()
	_menu.close()
	_expect_page("", "", "closed by code")
	_expect(_reported == (["page false", "menu false"] as Array[String]), "closing reported %s" % [_reported])
	_expect(_player._controls_enabled, "the player can't walk after closing")
	_menu.open(true)
	_expect_page("first", "Resume", "opened again")
	_menu.close()


func _expect_panel(shown: bool, what: String) -> void:
	_expect(_panel.visible == shown, "%s: the chat panel shown is %s" % [what, _panel.visible])
	_expect(is_equal_approx(_top_bar.panel_height(), PANEL_HEIGHT), "%s: the bar's panel height is %s" % [what, _top_bar.panel_height()])
	if shown:
		_expect(is_equal_approx(_panel_box.size.y, PANEL_HEIGHT), "%s: the chat panel is %s high" % [what, _panel_box.size.y])
		_expect(is_equal_approx(_bar.global_position.y, PANEL_HEIGHT), "%s: the bar is at %s" % [what, _bar.global_position.y])


func _check_chat_panel() -> void:
	var spot: Vector2 = Vector2(300.0, 20.0)
	_press(0, spot, true)
	_finger_move(spot, spot + Vector2(0.0, PANEL_HEIGHT))
	_press(0, spot + Vector2(0.0, PANEL_HEIGHT), false)
	for i: int in 40:
		_panel.add_message("You", "Line %d" % i)
	await get_tree().process_frame
	_list.get_v_scroll_bar().value = 200.0
	_expect_panel(true, "before the page")
	for resized: bool in [false, true]:
		_open_page()
		_expect_panel(false, "on the page")
		await get_tree().process_frame
		if resized:
			get_viewport().size_changed.emit()
			await get_tree().process_frame
			_expect_panel(false, "the view changed on the page")
		_expect(_touch_controls.visible, "the panel hides the touch controls on the page")
		_tap_key(KEY_ESCAPE)
		_expect_panel(true, "after the page")
		_menu.close()
		await get_tree().process_frame
		_expect_panel(true, "after the menu")
		_expect(is_equal_approx(_list.get_v_scroll_bar().value, 200.0), "the list scrolled to %s" % _list.get_v_scroll_bar().value)


## A finger still holds the bar while the page hides it.
func _check_dragged_bar() -> void:
	var spot: Vector2 = Vector2(300.0, PANEL_HEIGHT + 20.0)
	_press(1, spot, true)
	_finger_move(spot, spot - Vector2(0.0, 100.0), 1)
	_expect(is_equal_approx(_top_bar.panel_height(), PANEL_HEIGHT - 100.0), "the bar isn't dragged")
	_menu.open(true)
	_tap_key(KEY_DOWN)
	_tap_key(KEY_DOWN)
	_tap_key(KEY_ENTER)
	await get_tree().process_frame
	_press(1, spot - Vector2(0.0, 100.0), false)
	_menu.close()
	await get_tree().process_frame
	_expect(is_equal_approx(_top_bar.panel_height(), PANEL_HEIGHT - 100.0), "the page moved the bar to %s" % _top_bar.panel_height())
	# Any other pointer can use the bar again.
	_tap(0, _bar.global_position + Vector2(300.0, 20.0))
	_expect(_top_bar.panel_height() == 0.0, "the bar is stuck to the finger that held it")


func _check_computer() -> void:
	_menu.set_phone(false)
	_menu.open(false)
	_expect(_quit.is_visible_in_tree(), "a computer shows no Quit")
	_reported.clear()
	_tap(MOUSE, _middle(_controls))
	_expect(_keys_page.is_visible_in_tree() and not _page.visible, "a computer shows no keys")
	_expect(_top_bar.visible and _dim.is_visible_in_tree(), "the keys page hides the bar or the dimming")
	_expect(_reported.is_empty(), "the keys page reported %s" % [_reported])
	_menu.close()
