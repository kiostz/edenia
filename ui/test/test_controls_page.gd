extends Node2D
## Automatic checks of the menu's Controls page on the real map, with simulated keys,
## gamepad, mouse and fingers: highlight, waiting, swapping, refused keys, Reset, and the
## changed keys in the game. A wrong result is a push_error(), which `smoke` catches. The
## look, resizing and other keyboard layouts need a real window and are not covered here.

## Never the player's own settings.
const FILE: String = "user://test_settings.cfg"
const TICK: float = 1.0 / 60.0
const SETTLE_TICKS: int = 2
## Open ground with nothing beside it.
const OPEN_GROUND: Vector2 = Vector2(160.0, 352.0)
## Beside the window, over the game.
const BESIDE: Vector2 = Vector2(100.0, 1000.0)
const START: Array[Key] = [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SPACE, KEY_ENTER, KEY_E, KEY_TAB]
const JUMP_ROW: int = 4
const NOTHING: String = "Nothing changed."

var _checks: int = 0
var _finished: bool = false
var _posted: Array[String] = []
var _boxes: Array[Button] = []

@onready var _settings: GameSettings = get_node(^"/root/Settings")
@onready var _player: Player = $TestplaySmallMap/Sorted/Player
@onready var _menu: GameMenu = $TestplaySmallMap/LevelHud/GameMenu
@onready var _window: Control = $TestplaySmallMap/LevelHud/GameMenu/Screen/Window
@onready var _first_page: Control = $TestplaySmallMap/LevelHud/GameMenu/Screen/Window/Rows
@onready var _controls: Button = $TestplaySmallMap/LevelHud/GameMenu/Screen/Window/Rows/Controls
@onready var _page: ControlsPage = $TestplaySmallMap/LevelHud/GameMenu/Screen/Window/ControlsPage
@onready var _message: Label = $TestplaySmallMap/LevelHud/GameMenu/Screen/Window/ControlsPage/Message
@onready var _reset: Button = $TestplaySmallMap/LevelHud/GameMenu/Screen/Window/ControlsPage/Buttons/Reset
@onready var _back: Button = $TestplaySmallMap/LevelHud/GameMenu/Screen/Window/ControlsPage/Buttons/Back
@onready var _catcher: Control = $TestplaySmallMap/LevelHud/GameMenu/Screen/Window/ControlsPage/Catcher
@onready var _chat: ChatField = $TestplaySmallMap/LevelHud/ChatField
@onready var _typing: Control = $TestplaySmallMap/LevelHud/ChatField/Typing
@onready var _field: LineEdit = $TestplaySmallMap/LevelHud/ChatField/Typing/Row/Field


func _ready() -> void:
	# Headless frames can run faster than physics ticks; keep them one to one.
	Engine.max_fps = Engine.physics_ticks_per_second
	_player.set_physics_process(false)
	_delete_file()
	_settings.use_file(FILE)
	for row: Node in _page.get_node(^"Scroll/Rows").get_children():
		_boxes.append(row.get_child(1) as Button)
	_chat.message_posted.connect(func(_id: int, text: String) -> void: _posted.append(text))
	@warning_ignore("missing_await")
	_run()


func _exit_tree() -> void:
	_delete_file()
	if not _finished:
		push_error("controls page: the checks did not finish")


func _delete_file() -> void:
	if FileAccess.file_exists(FILE):
		DirAccess.remove_absolute(FILE)


func _run() -> void:
	for i: int in SETTLE_TICKS:
		await get_tree().physics_frame
	await _check_layout()
	_check_names()
	await _check_open()
	await _check_go_back()
	await _check_highlight()
	await _check_take()
	await _check_refused()
	await _check_stop()
	await _check_pointer_stop()
	await _check_ignored()
	await _check_held()
	await _check_closed()
	await _check_reset()
	await _check_chat_key()
	await _check_walking()
	await _check_menu_keys()
	_finished = true
	print("controls page: %d checks done in %d frames" % [_checks, Engine.get_process_frames()])


func _expect(passed: bool, what: String) -> void:
	_checks += 1
	if not passed:
		push_error("controls page: " + what)


## `highlighted` is the control that shows it is chosen, or null.
func _expect_focus(highlighted: Control, what: String) -> void:
	var focused: Control = get_viewport().gui_get_focus_owner()
	_expect(focused == highlighted, "%s: %s has the focus" % [what, focused])
	if focused != null:
		_expect(focused.has_focus(true), what + ": the focus isn't shown")


func _expect_page(open: bool, what: String) -> void:
	_expect(_menu.is_open(), what + ": the menu is closed")
	_expect(_page.is_visible_in_tree() == open, what + ": the page")
	_expect(_first_page.is_visible_in_tree() != open, what + ": the first page")


func _expect_waiting(row: int, what: String) -> void:
	_expect(_page.is_waiting() == (row >= 0), "%s: waiting is %s" % [what, _page.is_waiting()])
	_expect(_catcher.is_visible_in_tree() == (row >= 0), what + ": the catcher")
	for index: int in _boxes.size():
		var is_white: bool = _boxes[index].theme_type_variation == &"WaitingKey"
		_expect(is_white == (index == row), "%s: the look of box %d" % [what, index])
		_expect((_boxes[index].text == "…") == (index == row), "%s: the text of box %d" % [what, index])


func _expect_line(line: String, what: String) -> void:
	_expect(_message.text == line, "%s: the line says '%s'" % [what, _message.text])


func _expect_keys(keys: Array[Key], what: String) -> void:
	for index: int in keys.size():
		var got: Key = _settings.key_of(GameSettings.ACTIONS[index])
		_expect(got == keys[index], "%s: row %d has key %d" % [what, index, got])


func _expect_lit(rows: Array[int], what: String) -> void:
	for index: int in _boxes.size():
		var is_lit: bool = _boxes[index].theme_type_variation == &"ChangedKey"
		_expect(is_lit == (index in rows), "%s: the light of box %d" % [what, index])


# Simulated input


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


func _tap_pad(button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventJoypadButton = InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		event.pressure = 1.0 if pressed else 0.0
		_send(event)


func _stick(value: float) -> void:
	var event: InputEventJoypadMotion = InputEventJoypadMotion.new()
	event.axis = JOY_AXIS_LEFT_Y
	event.axis_value = value
	_send(event)


## `pointer` is -1 for the mouse, else a finger. Positions are in game pixels; real
## events carry window pixels.
func _press(pointer: int, at: Vector2, pressed: bool, canceled: bool = false) -> void:
	var place: Vector2 = get_viewport().get_final_transform() * at
	if pointer < 0:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0 as MouseButtonMask
		event.pressed = pressed
		event.position = place
		event.global_position = place
		_send(event)
	else:
		var event: InputEventScreenTouch = InputEventScreenTouch.new()
		event.index = pointer
		event.position = place
		event.pressed = pressed
		event.canceled = canceled
		_send(event)


func _tap_at(pointer: int, at: Vector2) -> void:
	_press(pointer, at, true)
	_press(pointer, at, false)


func _middle(control: Control) -> Vector2:
	return control.get_global_rect().get_center()


func _go_back() -> void:
	get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)


## Opens the page with the start keys. Containers need a frame to give places.
func _open_page(highlight: bool) -> void:
	_menu.close()
	_settings.reset()
	_menu.open(highlight)
	if highlight:
		_tap_key(KEY_DOWN)
		_tap_key(KEY_DOWN)
		_tap_key(KEY_ENTER)
	else:
		_tap_at(-1, _middle(_controls))
	await get_tree().process_frame


func _wait_on(row: int) -> void:
	_tap_at(-1, _middle(_boxes[row]))


# The page


func _check_layout() -> void:
	_menu.open(false)
	await get_tree().process_frame
	_expect(_window.size == Vector2(400.0, 432.0), "the menu is %s" % _window.size)
	_tap_at(-1, _middle(_controls))
	await get_tree().process_frame
	_expect(_window.size == Vector2(624.0, 626.0), "the window is %s" % _window.size)
	_expect(_middle(_window) == get_viewport_rect().get_center(), "the window's middle is %s" % _middle(_window))
	_expect(_boxes.size() == START.size(), "there are %d rows" % _boxes.size())
	for box: Button in _boxes:
		_expect(box.size == Vector2(200.0, 48.0), "a key box is %s" % box.size)
	for button: Button in [_reset, _back]:
		_expect(button.size == Vector2(272.0, 64.0), "%s is %s" % [button.name, button.size])
	var names: Array[String] = ["Walk up", "Walk left", "Walk down", "Walk right", "Jump", "Chat", "Talk", "Bag"]
	var keys: Array[String] = ["W", "A", "S", "D", "Space", "Enter", "E", "Tab"]
	for index: int in _boxes.size():
		_expect((_boxes[index].get_parent().get_child(0) as Label).text == names[index], "the name of row %d" % index)
		_expect(_boxes[index].text == keys[index], "row %d shows %s" % [index, _boxes[index].text])
	_wait_on(0)
	_expect(_catcher.get_global_rect() == get_viewport_rect(), "the catcher covers %s" % _catcher.get_global_rect())
	# The longest line must fit in two lines, or the window grows.
	_message.text = "Walk right is now Keypad Multiply. Walk left is now Backspace."
	await get_tree().process_frame
	_expect(_window.size == Vector2(624.0, 626.0), "with a long line the window is %s" % _window.size)
	_menu.close()


func _check_names() -> void:
	var names: Dictionary[Key, String] = {
		KEY_W: "W", KEY_SPACE: "Space", KEY_ENTER: "Enter", KEY_SEMICOLON: ";",
		KEY_KP_8: "Keypad 8", KEY_KP_MULTIPLY: "Keypad Multiply", KEY_F5: "F5",
	}
	for key: Key in names:
		_expect(ControlsPage.key_name(key) == names[key], "key %d is called %s" % [key, ControlsPage.key_name(key)])


func _check_open() -> void:
	for confirm: Callable in [_tap_key.bind(KEY_ENTER), _tap_key.bind(KEY_SPACE), _tap_pad.bind(JOY_BUTTON_A)]:
		_menu.open(true)
		_tap_key(KEY_DOWN)
		_tap_key(KEY_DOWN)
		_expect_focus(_controls, "Down twice from Resume")
		confirm.call()
		_expect_page(true, "opened by key")
		_expect_focus(_boxes[0], "opened by key")
		_expect_waiting(-1, "opened by key")
		_menu.close()
	for pointer: int in [-1, 0, 1]:
		_menu.open(false)
		await get_tree().process_frame
		_tap_at(pointer, _middle(_controls))
		var what: String = "opened by pointer %d" % pointer
		_expect_page(true, what)
		_expect_focus(null, what)
		_tap_key(KEY_ENTER)
		_expect_waiting(-1, what + ", Enter")
		for code: Key in [KEY_DOWN, KEY_UP, KEY_TAB]:
			_tap_key(code)
			_expect_focus(_boxes[0], "%s, first step %d" % [what, code])
			_boxes[0].release_focus()
		_menu.close()


func _check_go_back() -> void:
	var ways: Dictionary[String, Callable] = {
		"Esc": _tap_key.bind(KEY_ESCAPE),
		"Start": _tap_pad.bind(JOY_BUTTON_START),
		"B": _tap_pad.bind(JOY_BUTTON_B),
		"back": _go_back,
	}
	for way: String in ways:
		await _open_page(true)
		ways[way].call()
		_expect_page(false, way)
		_expect_focus(_controls, way + " after keys")
		ways[way].call()
		_expect(not _menu.is_open(), way + " twice leaves the menu open")
	await _open_page(true)
	_back.grab_focus()
	_tap_key(KEY_ENTER)
	_expect_page(false, "Back by key")
	_expect_focus(_controls, "Back by key")
	await _open_page(false)
	_tap_at(-1, _middle(_back))
	_expect_page(false, "Back by mouse")
	_expect_focus(null, "Back by mouse")
	for pointer: int in [-1, 0, 1]:
		await _open_page(false)
		_tap_at(pointer, BESIDE)
		_expect(not _menu.is_open(), "pointer %d outside leaves the menu open" % pointer)
		_menu.open(true)
		_expect_page(false, "opened again")


func _check_highlight() -> void:
	await _open_page(true)
	for index: int in range(1, _boxes.size()):
		_tap_key(KEY_DOWN)
		_expect_focus(_boxes[index], "Down to row %d" % index)
	_tap_key(KEY_DOWN)
	var focused: Control = get_viewport().gui_get_focus_owner()
	_expect(focused == _back or focused == _reset, "Down from the last row goes to %s" % focused)
	# The list scrolls to the last row at the next frame.
	await get_tree().process_frame
	_tap_key(KEY_UP)
	_expect_focus(_boxes[-1], "Up to the last row")
	_back.grab_focus()
	_tap_key(KEY_TAB)
	_expect_focus(_boxes[0], "Tab from Back")


func _check_take() -> void:
	await _open_page(true)
	_expect_line("Choose a key box to change its key.", "just opened")
	_key(KEY_ENTER, true)
	_expect_waiting(-1, "Enter down")
	_key(KEY_ENTER, false)
	_expect_waiting(0, "Enter let go")
	_expect_line("Press the new key for Walk up.", "waiting")
	_tap_key(KEY_SPACE)
	_expect_waiting(-1, "Space taken")
	_expect_keys([KEY_SPACE, KEY_A, KEY_S, KEY_D, KEY_W, KEY_ENTER], "swapped")
	_expect_line("Walk up is now Space. Jump is now W.", "swapped")
	_expect_lit([0, JUMP_ROW], "swapped")
	_expect(_boxes[0].text == "Space" and _boxes[JUMP_ROW].text == "W", "the boxes after a swap")
	_expect_focus(_boxes[0], "swapped")
	_wait_on(JUMP_ROW)
	_expect_lit([], "waiting again")
	_tap_key(KEY_J)
	_expect_line("Jump is now J.", "a new key")
	_expect_lit([JUMP_ROW], "a new key")
	_wait_on(JUMP_ROW)
	_tap_key(KEY_J)
	_expect_line("Jump stays J.", "its own key")
	_expect_lit([], "its own key")
	_expect_waiting(-1, "its own key")
	_expect_keys([KEY_SPACE, KEY_A, KEY_S, KEY_D, KEY_J, KEY_ENTER], "its own key")


func _check_refused() -> void:
	await _open_page(false)
	_wait_on(JUMP_ROW)
	var arrows: String = "The arrow keys always walk. Press another key."
	var lines: Dictionary[Key, String] = {
		KEY_UP: arrows, KEY_LEFT: arrows, KEY_DOWN: arrows, KEY_RIGHT: arrows,
		KEY_KP_ENTER: "Keypad Enter always opens chat. Press another key.",
		KEY_META: "That key belongs to the computer. Press another key.",
		KEY_QUOTELEFT: "That key is used for testing. Press another key.",
		KEY_NONE: "The game doesn't know that key. Press another key.",
		KEY_UNKNOWN: "The game doesn't know that key. Press another key.",
	}
	for key: Key in [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7]:
		lines[key] = "1 to 7 pick a hotbar slot. Press another key."
	for key: Key in lines:
		_tap_key(key)
		_expect_waiting(JUMP_ROW, "refused key %d" % key)
		_expect_line(lines[key], "refused key %d" % key)
	_expect_keys(START, "refused keys")
	_tap_key(KEY_J)
	_expect_line("Jump is now J.", "a good key after refused ones")


func _check_stop() -> void:
	var ways: Dictionary[String, Callable] = {
		"Esc": _tap_key.bind(KEY_ESCAPE),
		"Start": _tap_pad.bind(JOY_BUTTON_START),
		"B": _tap_pad.bind(JOY_BUTTON_B),
		"back": _go_back,
	}
	await _open_page(true)
	for way: String in ways:
		_tap_key(KEY_ENTER)
		_expect_waiting(0, "before " + way)
		ways[way].call()
		_expect_waiting(-1, way)
		_expect_page(true, way + " while waiting")
		_expect_line(NOTHING + (" Esc always opens the menu." if way == "Esc" else ""), way)
		_expect_keys(START, way)
		_expect_focus(_boxes[0], way)


func _check_pointer_stop() -> void:
	await _open_page(false)
	var spots: Dictionary[String, Vector2] = {
		"outside": BESIDE,
		"on Back": _middle(_back),
		"on Reset": _middle(_reset),
		"on the same box": _middle(_boxes[JUMP_ROW]),
	}
	# So that a Reset would show.
	_settings.set_key(&"chat", KEY_T)
	for pointer: int in [-1, 0, 1]:
		for spot: String in spots:
			var what: String = "pointer %d %s" % [pointer, spot]
			_tap_at(pointer, _middle(_boxes[JUMP_ROW]))
			_expect_waiting(JUMP_ROW, what + ", before")
			_expect_focus(null, what + ", before")
			_press(pointer, spots[spot], true)
			_expect_waiting(JUMP_ROW, what + ", not let go")
			_press(pointer, spots[spot], false)
			_expect_waiting(-1, what)
			_expect_page(true, what)
			_expect_line(NOTHING, what)
			_expect_focus(null, what)
			_expect(_settings.key_of(&"chat") == KEY_T, what + ": reset the keys")
		_wait_on(JUMP_ROW)
		_tap_at(pointer, _middle(_boxes[1]))
		_expect_waiting(1, "pointer %d on another box" % pointer)
		_expect_line("Press the new key for Walk left.", "another box")
		_tap_key(KEY_ESCAPE)
	_wait_on(JUMP_ROW)
	_press(0, BESIDE, true)
	_press(0, BESIDE, false, true)
	_expect_waiting(JUMP_ROW, "a cancelled touch")
	_tap_key(KEY_ESCAPE)
	# Pressed on a box, let go beside it: nothing is chosen, so Enter must do nothing.
	_press(-1, _middle(_boxes[1]), true)
	_press(-1, _window.global_position + Vector2(10.0, 10.0), false)
	_tap_key(KEY_ENTER)
	_expect_waiting(-1, "let go beside the box")


func _check_ignored() -> void:
	await _open_page(true)
	_tap_key(KEY_DOWN)
	_tap_key(KEY_ENTER)
	for button: JoyButton in [JOY_BUTTON_A, JOY_BUTTON_X, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_UP]:
		_tap_pad(button)
		_expect_waiting(1, "gamepad button %d" % button)
		_expect_focus(_boxes[1], "gamepad button %d" % button)
	await get_tree().process_frame
	_stick(1.0)
	_expect_waiting(1, "stick")
	_expect_focus(_boxes[1], "stick")
	_stick(0.0)
	_key(KEY_J, true, true)
	_expect_waiting(1, "a repeated key")
	_expect_keys(START, "nothing but a new key press counts")


## The key just taken must do nothing else, however long it is held.
func _check_held() -> void:
	for code: Key in [KEY_ENTER, KEY_SPACE, KEY_TAB]:
		await _open_page(true)
		_tap_key(KEY_ENTER)
		_key(code, true)
		_expect(_settings.key_of(&"move_up") == code, "key %d is not taken" % code)
		for i: int in 3:
			_key(code, true, true)
		_key(code, false)
		_expect_waiting(-1, "key %d held" % code)
		_expect_focus(_boxes[0], "key %d held" % code)
		_expect(not _page.is_processing_input(), "key %d: still listening" % code)
		# From now on it works in the menu again.
		_tap_key(code)
		if code == KEY_TAB:
			_expect_focus(_boxes[1], "Tab pressed again")
		else:
			_expect_waiting(0, "key %d pressed again" % code)
	await _open_page(false)
	_wait_on(JUMP_ROW)
	_key(KEY_TAB, true)
	# The release never came. The next press is a new one.
	_tap_key(KEY_TAB)
	_expect_focus(_boxes[0], "Tab after a missed release")
	_expect(not _page.is_processing_input(), "still listening after a missed release")
	await _open_page(false)
	_wait_on(JUMP_ROW)
	_tap_key(KEY_J)
	_tap_key(KEY_ENTER)
	_expect_waiting(-1, "Enter after a click and a new key")


func _check_closed() -> void:
	await _open_page(false)
	_wait_on(JUMP_ROW)
	_menu.close()
	_expect(not _page.is_waiting() and not _page.is_processing_input(), "closing leaves a box waiting")
	_tap_key(KEY_J)
	_expect_keys(START, "a key after closing")
	_menu.open(true)
	_expect_page(false, "opened after closing while waiting")
	_tap_key(KEY_DOWN)
	_tap_key(KEY_DOWN)
	_tap_key(KEY_ENTER)
	_expect_waiting(-1, "the page after closing while waiting")
	_expect_line("Choose a key box to change its key.", "the page opened again")


func _check_reset() -> void:
	await _open_page(true)
	_settings.set_key(&"jump", KEY_J)
	_reset.grab_focus()
	_tap_key(KEY_ENTER)
	_expect_keys(START, "Reset by key")
	_expect_line("All keys are back to the start.", "Reset by key")
	_expect(_boxes[JUMP_ROW].text == "Space", "Reset leaves the old name")
	_expect_focus(_reset, "Reset by key")
	await _open_page(false)
	_settings.set_key(&"jump", KEY_J)
	_tap_at(-1, _middle(_reset))
	_expect_keys(START, "Reset by mouse")
	_expect_focus(null, "Reset by mouse")


# With the game


func _check_chat_key() -> void:
	await _open_page(false)
	_wait_on(5)
	_tap_key(KEY_T)
	for code: Key in [KEY_T, KEY_ENTER, KEY_KP_ENTER]:
		_tap_key(code)
		_expect(not _typing.visible, "key %d opens chat behind the page" % code)
	_menu.close()
	_tap_key(KEY_ENTER)
	_expect(not _typing.visible, "Enter still opens chat")
	_key(KEY_T, true, false, "t")
	_key(KEY_T, true, true, "t")
	_key(KEY_T, false)
	_expect(_typing.visible and _field.text == "", "T opens the field with '%s'" % _field.text)
	_key(KEY_T, true, false, "t")
	_key(KEY_T, false)
	_expect(_field.text == "t", "T typed '%s'" % _field.text)
	_tap_key(KEY_ENTER)
	_expect(not _typing.visible and _posted == (["t"] as Array[String]), "Enter sent %s" % [_posted])
	_tap_key(KEY_KP_ENTER)
	_expect(_typing.visible, "keypad Enter doesn't open chat")
	_tap_key(KEY_ESCAPE)


func _walks(code: Key) -> bool:
	_player.position = OPEN_GROUND
	_key(code, true)
	_player._physics_process(TICK)
	_key(code, false)
	return _player.velocity.is_equal_approx(Vector2.UP * _player.tuning.walk_speed)


func _check_walking() -> void:
	await _open_page(false)
	_wait_on(0)
	_tap_key(KEY_E)
	await get_tree().physics_frame
	_expect(not _walks(KEY_E), "E walks behind the menu")
	_menu.close()
	await get_tree().physics_frame
	_expect(_walks(KEY_E), "E doesn't walk up")
	_expect(not _walks(KEY_W), "W still walks up")
	_expect(_walks(KEY_UP), "Up doesn't walk up")


func _check_menu_keys() -> void:
	await _open_page(false)
	_wait_on(0)
	_tap_key(KEY_SPACE)
	_menu.close()
	_menu.open(true)
	_tap_key(KEY_DOWN)
	_tap_key(KEY_DOWN)
	_tap_key(KEY_SPACE)
	_expect_page(true, "Space as a walking key")
	_menu.close()
	_settings.reset()
