extends Node2D
## Automatic checks of the bag, hotbar and drop dialog on the full test level, with
## simulated keys, mouse and fingers. A wrong result prints an error. A phone's own keyboard,
## the look and real thumbs are not covered here.

const LIST: ItemCatalog = preload("res://items/item_catalog.tres")
const FILE: String = "user://test_settings.cfg"
const SETTLE_TICKS: int = 3
const MOUSE: int = -1
## On open ground, with a free square to the right.
const OPEN: Vector2 = Vector2(224.0, 680.0)
const BESIDE_KIOSTZ: Vector2 = Vector2(450.0, 672.0)

var _checks: int = 0
var _finished: bool = false
var _kinds: Array[ItemKind] = LIST.kinds

@onready var _settings: GameSettings = get_node(^"/root/Settings")
@onready var _player: Player = $TestplayFullLevel/Sorted/Player
@onready var _piles: Piles = $TestplayFullLevel/Piles
@onready var _map: SharedMap = $TestplayFullLevel/SharedMap
@onready var _hud: LevelHud = $TestplayFullLevel/LevelHud
@onready var _panel: BagPanel = $TestplayFullLevel/LevelHud/BagPanel
@onready var _dialog: DropDialog = $TestplayFullLevel/LevelHud/DropDialog
@onready var _menu: GameMenu = $TestplayFullLevel/LevelHud/GameMenu
@onready var _menu_controls: Button = $TestplayFullLevel/LevelHud/GameMenu/Screen/Window/Rows/Controls
@onready var _typing: Control = $TestplayFullLevel/LevelHud/ChatField/Typing
@onready var _text: LineEdit = $TestplayFullLevel/LevelHud/ChatField/Typing/Row/Field
@onready var _joystick: TouchJoystick = $TestplayFullLevel/LevelHud/TouchControls/VirtualJoystick
@onready var _dock: Control = $TestplayFullLevel/LevelHud/BagPanel/Dock
@onready var _handle: Control = $TestplayFullLevel/LevelHud/BagPanel/Dock/Handle
@onready var _drop: Control = $TestplayFullLevel/LevelHud/BagPanel/Bag/Drop
@onready var _bag: Control = $TestplayFullLevel/LevelHud/BagPanel/Bag
@onready var _message: Label = $TestplayFullLevel/LevelHud/BagPanel/Message
@onready var _window: Control = $TestplayFullLevel/LevelHud/DropDialog/Window
@onready var _slider: TouchSlider = $TestplayFullLevel/LevelHud/DropDialog/Window/Rows/Amount/Slider
@onready var _field: LineEdit = $TestplayFullLevel/LevelHud/DropDialog/Window/Rows/Amount/Field
@onready var _cancel: Button = $TestplayFullLevel/LevelHud/DropDialog/Window/Rows/Buttons/Cancel
@onready var _confirm: Button = $TestplayFullLevel/LevelHud/DropDialog/Window/Rows/Buttons/Drop
@onready var _inventory: Inventory = _hud._inventory
@onready var _hotbar: Hotbar = _hud._hotbar


func _ready() -> void:
	# Headless frames can run faster than physics ticks; keep them one to one.
	Engine.max_fps = Engine.physics_ticks_per_second
	_delete_file()
	_settings.use_file(FILE)
	# At once where it goes; `_check_sliding` turns the sliding on.
	_panel.tuning.slide_time = 0.0
	_player.set_physics_process(false)
	_map.set_physics_process(false)
	# Without a touch screen the joystick is hidden otherwise, and takes no finger.
	_joystick.visibility_mode = VirtualJoystick.VISIBILITY_ALWAYS
	@warning_ignore("missing_await")
	_run()


func _exit_tree() -> void:
	_delete_file()
	if not _finished:
		push_error("bag panel: the checks did not finish")


func _delete_file() -> void:
	if FileAccess.file_exists(FILE):
		DirAccess.remove_absolute(FILE)


func _run() -> void:
	await _wait(SETTLE_TICKS)
	_check_columns()
	_check_numbers()
	_check_window_top()
	_check_places()
	for index: int in 3:
		_inventory.add(_kinds[index], 60)
	await _check_open_and_close()
	await _check_follow()
	await _check_sliding()
	await _check_select()
	await _check_tool()
	await _check_lock()
	await _check_drag()
	await _check_keys_elsewhere()
	await _check_changed_key()
	await _check_dialog()
	await _check_dialog_ends()
	await _check_drop()
	await _check_layers()
	await _check_interrupted()
	await _check_two_fingers()
	await _check_full()
	await _check_all_locked()
	_finished = true
	print("bag panel: %d checks done in %d frames" % [_checks, Engine.get_process_frames()])


func _expect(passed: bool, what: String) -> void:
	_checks += 1
	if not passed:
		push_error("bag panel: " + what)


# Input


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await get_tree().physics_frame
	await get_tree().process_frame


## Presses or lets go with the mouse or a finger. Positions are in game pixels.
func _point(at: Vector2, pressed: bool, pointer: int = MOUSE, canceled: bool = false) -> void:
	var place: Vector2 = get_viewport().get_final_transform() * at
	if pointer == MOUSE:
		var button: InputEventMouseButton = InputEventMouseButton.new()
		button.button_index = MOUSE_BUTTON_LEFT
		button.position = place
		button.pressed = pressed
		button.canceled = canceled
		Input.parse_input_event(button)
	else:
		var touch: InputEventScreenTouch = InputEventScreenTouch.new()
		touch.index = pointer
		touch.position = place
		touch.pressed = pressed
		touch.canceled = canceled
		Input.parse_input_event(touch)
	Input.flush_buffered_events()


func _move(to: Vector2, pointer: int = MOUSE) -> void:
	var place: Vector2 = get_viewport().get_final_transform() * to
	if pointer == MOUSE:
		var motion: InputEventMouseMotion = InputEventMouseMotion.new()
		motion.position = place
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		Input.parse_input_event(motion)
	else:
		var drag: InputEventScreenDrag = InputEventScreenDrag.new()
		drag.index = pointer
		drag.position = place
		drag.relative = Vector2.ONE
		Input.parse_input_event(drag)
	Input.flush_buffered_events()


func _tap(at: Vector2, pointer: int = MOUSE) -> void:
	_point(at, true, pointer)
	_point(at, false, pointer)


func _drag(from: Vector2, to: Vector2, pointer: int = MOUSE) -> void:
	_point(from, true, pointer)
	_move(from + (to - from) / 2.0, pointer)
	_move(to, pointer)
	_point(to, false, pointer)


func _key(code: Key, letter: String = "") -> void:
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		if letter != "":
			event.unicode = letter.unicode_at(0)
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func _type(text: String) -> void:
	for letter: String in text:
		_key(KEY_0 + letter.to_int() as Key if letter.is_valid_int() else KEY_A, letter)


func _middle(control: Control) -> Vector2:
	return control.get_global_rect().get_center()


func _slot(index: int) -> Vector2:
	return _middle(_panel._slots[index])


func _place(index: int) -> Vector2:
	return _middle(_panel._places[index])


## Each kind's amount in the hotbar, or `-`.
func _bar() -> String:
	var parts: Array[String] = []
	for place: int in Hotbar.PLACES:
		var item: ItemKind = _hotbar.item_at(place)
		parts.append("-" if item == null else String(item.id))
	return " ".join(parts)


func _slots() -> String:
	var parts: Array[String] = []
	for index: int in 4:
		var item: ItemKind = _inventory.item_at(index)
		parts.append("-" if item == null else "%s %d" % [item.id, _inventory.amount_at(index)])
	return ", ".join(parts)


# Without input


func _check_columns() -> void:
	var halves: Dictionary[float, int] = {576.0: 11, 702.0: 15, 604.0: 13, 603.0: 11, 124.0: 1, 5.0: 1}
	for half: float in halves:
		var got: int = BagPanel.columns_in(half, 72.0, 8.0)
		_expect(got == halves[half], "%d slots fit beside %s" % [got, half])


func _check_numbers() -> void:
	var numbers: Dictionary[String, int] = {
		"": 0, "0": 0, "7": 7, "007": 7, "60": 60, "61": 60, "999999": 60, "-5": 5, "1.5": 15,
		"abc": 0, "9999999999999999999999": 60,
	}
	for text: String in numbers:
		var got: int = DropDialog.number_in(text, 60)
		_expect(got == numbers[text], "'%s' is read as %d" % [text, got])


func _check_window_top() -> void:
	_expect(DropDialog.window_top(648.0, 200.0, 0.0) == 224.0, "not in the middle")
	_expect(DropDialog.window_top(648.0, 200.0, 100.0) == 224.0, "a low keyboard moves the window")
	_expect(DropDialog.window_top(648.0, 200.0, 348.0) == 92.0, "the window isn't above the keyboard")
	_expect(DropDialog.window_top(648.0, 200.0, 600.0) == 0.0, "a high keyboard pushes the window out")


func _check_places() -> void:
	var view: Vector2 = get_viewport_rect().size
	_expect(_dock.size == Vector2(568.0, 104.0), "the hotbar is %s" % _dock.size)
	_expect(_dock.get_rect().end.y == view.y, "the hotbar ends at %s" % _dock.get_rect().end.y)
	_expect(_middle(_dock).x == view.x / 2.0, "the hotbar's middle is %s" % _middle(_dock).x)
	_expect(_panel.closed_bar() == _dock.get_rect(), "the closed bar is %s" % _panel.closed_bar())
	_panel.set_open(true)
	for place: int in Hotbar.PLACES:
		@warning_ignore("integer_division")
		var column: int = (_panel._columns - Hotbar.PLACES - 1) / 2 + 1 + place
		_expect(_place(place).x == _slot(column).x, "place %d isn't above slot %d" % [place, column])
	@warning_ignore("integer_division")
	_expect(_middle(_panel._tool).x == _slot((_panel._columns - Hotbar.PLACES - 1) / 2).x, "the tool isn't above a slot")
	_expect(is_equal_approx(_middle(_drop).x - _slot(_panel._columns - 1).x, 80.0), "Drop isn't in the next column")
	_expect(_middle(_drop).y == _slot(0).y, "Drop isn't in the first row")
	_expect(_drop.get_global_rect().end.x <= view.x, "Drop is cut off")
	_panel.set_open(false)


# With input


func _expect_open(open: bool, what: String) -> void:
	_expect(_panel.is_open() == open, "%s: the bag is %s" % [what, "open" if not open else "closed"])


func _check_open_and_close() -> void:
	for pointer: int in [MOUSE, 0, 1]:
		var what: String = "pointer %d" % pointer
		_tap(_middle(_handle), pointer)
		_expect_open(true, what + ", tapped")
		_expect(_panel.closed_bar().end.y > _dock.get_rect().end.y, what + ": the hotbar stays")
		_tap(_middle(_handle), pointer)
		_expect_open(false, what + ", tapped again")
		var from: Vector2 = _middle(_handle)
		_drag(from, from + Vector2(0.0, -60.0), pointer)
		_expect_open(true, what + ", dragged up")
		from = _middle(_handle)
		_drag(from, from + Vector2(0.0, -60.0), pointer)
		_expect_open(true, what + ", dragged up again")
		_drag(from, from + Vector2(0.0, 60.0), pointer)
		_expect_open(false, what + ", dragged down")
	# Just above the strip counts, a little higher doesn't.
	_tap(_dock.position + Vector2(284.0, -14.0))
	_expect_open(true, "14 above the strip")
	_panel.set_open(false)
	_tap(_dock.position + Vector2(284.0, -18.0))
	_expect_open(false, "18 above the strip")
	_key(KEY_TAB)
	_expect_open(true, "Tab")
	_tap(_slot(0))
	_expect(get_viewport().gui_get_focus_owner() == null, "a slot takes the focus")
	_key(KEY_TAB)
	_expect_open(false, "Tab after a click")
	await _wait(1)


## The hotbar stays under the pointer, and goes on or back when it is let go.
func _check_follow() -> void:
	var full: float = _panel._height
	for pointer: int in [MOUSE, 0, 1]:
		var closed: float = _dock.position.y
		var from: Vector2 = _middle(_handle)
		_point(from, true, pointer)
		for up: float in [20.0, 90.0, 50.0]:
			_move(from + Vector2(0.0, -up), pointer)
			_expect(absf(closed - up - _dock.position.y) < 0.01, "pointer %d, %s up: the hotbar moved %s" % [pointer, up, closed - _dock.position.y])
			_expect(_bag.visible and is_equal_approx(_bag.position.y, _dock.position.y + _dock.size.y), "the bag isn't right below")
		_move(from + Vector2(0.0, -full - 100.0), pointer)
		_expect(absf(closed - full - _dock.position.y) < 0.01, "dragged too far, it is at %s" % _dock.position.y)
		_move(from + Vector2(0.0, 50.0), pointer)
		_expect(is_equal_approx(_dock.position.y, closed) and not _bag.visible, "dragged below its place")
		_move(from + Vector2(0.0, -full * 0.24), pointer)
		_point(from + Vector2(0.0, -full * 0.24), false, pointer)
		_panel._process(0.01)
		_expect(not _panel.is_open() and _dock.position.y == closed, "a short drag opens it")
		_drag(from, from + Vector2(0.0, -full * 0.26), pointer)
		_expect(_panel.is_open() and absf(closed - full - _dock.position.y) < 0.01, "a longer drag doesn't open it")
		from = _middle(_handle)
		_drag(from, from + Vector2(0.0, full * 0.24), pointer)
		_panel._process(0.01)
		_expect_open(true, "a short drag down")
		_drag(from, from + Vector2(0.0, full * 0.26), pointer)
		_expect_open(false, "a longer drag down")
	await _wait(1)


func _check_sliding() -> void:
	_panel.tuning.slide_time = 0.15
	var closed: float = _dock.position.y
	_key(KEY_TAB)
	_expect(_dock.position.y == closed, "Tab jumps")
	_panel._process(0.05)
	_expect(is_equal_approx(closed - _dock.position.y, _panel._height / 3.0), "a third of the time: %s" % (closed - _dock.position.y))
	_key(KEY_TAB)
	_panel._process(0.025)
	_expect(is_equal_approx(closed - _dock.position.y, _panel._height / 6.0), "turned round: %s" % (closed - _dock.position.y))
	_panel._process(1.0)
	_expect(is_equal_approx(_dock.position.y, closed) and not _bag.visible, "it doesn't end closed")
	_expect(not _panel.is_processing(), "it goes on working")
	# A drag that is cut off slides back.
	var from: Vector2 = _middle(_handle)
	_point(from, true, 0)
	_move(from + Vector2(0.0, -100.0), 0)
	_point(from, false, 0, true)
	_panel._process(1.0)
	_expect(_dock.position.y == closed, "a canceled drag leaves it halfway")
	# The menu doesn't wait for it.
	_key(KEY_TAB)
	_panel._process(0.05)
	_menu.open(false)
	_menu.close()
	_expect(is_equal_approx(_dock.position.y, closed) and not _bag.visible, "after the menu it is halfway")
	_panel.tuning.slide_time = 0.0
	await _wait(1)


func _check_select() -> void:
	_panel.set_open(true)
	_hotbar.select(null)
	for pointer: int in [MOUSE, 0, 1]:
		_tap(_slot(1), pointer)
		_expect(_hotbar.selected() == _kinds[1], "pointer %d: a tapped slot isn't selected" % pointer)
		_tap(_slot(2), pointer)
		_expect(_hotbar.selected() == _kinds[2], "pointer %d: the next isn't selected" % pointer)
	_expect(_bar() == "potion shield sword - - -", "the bar is " + _bar())
	_tap(_slot(9))
	_expect(_hotbar.selected() == _kinds[2], "an empty slot changes the selection")
	_tap(_place(2))
	_expect(_hotbar.selected() == null, "tapped in the bar, it stays selected")
	_panel.set_open(false)
	for place: int in 3:
		_key(KEY_2 + place as Key)
		_expect(_hotbar.selected() == _kinds[place], "key %d" % (place + 2))
	_key(KEY_4)
	_expect(_hotbar.selected() == null, "the same key again")
	_key(KEY_7)
	_expect(_hotbar.selected() == null, "the key of a free place")
	await _wait(1)


func _check_tool() -> void:
	var tool: Vector2 = _middle(_panel._tool)
	for pointer: int in [MOUSE, 0, 1]:
		_tap(tool, pointer)
		_expect(_hotbar.has_tool(Hotbar.Tool.WRENCH), "pointer %d: a tap doesn't change the tool" % pointer)
		_expect(_panel._tool._icon == ToolPicture.icon_of(Hotbar.Tool.WRENCH), "the wrench isn't shown")
		_hotbar.choose(_kinds[0])
		_expect(not _panel._tool._is_selected, "the tool looks selected beside an item")
		_tap(tool, pointer)
		_expect(_hotbar.has_tool(Hotbar.Tool.WRENCH) and _panel._tool._is_selected, "from an item the tool changes")
		_tap(tool, pointer)
		_expect(_hotbar.has_tool(Hotbar.Tool.PUNCH), "a second tap doesn't change it back")
	_key(KEY_1)
	_expect(_hotbar.has_tool(Hotbar.Tool.WRENCH), "key 1 doesn't change the tool")
	_key(KEY_1)
	await _wait(1)


func _check_lock() -> void:
	for pointer: int in [MOUSE, 1]:
		_point(_place(1), true, pointer)
		await get_tree().create_timer(0.35).timeout
		_expect(not _hotbar.is_locked(1), "pointer %d: locked too early" % pointer)
		await get_tree().create_timer(0.3).timeout
		_expect(_hotbar.is_locked(1), "pointer %d: a hold doesn't lock" % pointer)
		_point(_place(1), false, pointer)
		_expect(_hotbar.selected() == null, "pointer %d: a hold selects" % pointer)
		_hotbar.toggle_lock(1)
	await _wait(2)
	_expect(not _panel.is_processing(), "the panel works without a press")


func _check_drag() -> void:
	_panel.set_open(true)
	_expect(_slots() == "potion 60, shield 60, sword 60, -", "at the start: " + _slots())
	for pointer: int in [MOUSE, 1]:
		_drag(_slot(0), _slot(3), pointer)
		_expect(_slots() == "-, shield 60, sword 60, potion 60", "dragged: " + _slots())
		_drag(_slot(3), _slot(0), pointer)
	_drag(_slot(0), _slot(1))
	_expect(_slots() == "shield 60, potion 60, sword 60, -", "swapped: " + _slots())
	_drag(_slot(1), _slot(0))
	for out: Vector2 in [Vector2(300.0, 300.0), _place(4), _middle(_drop)]:
		_drag(_slot(0), out)
		_expect(_slots() == "potion 60, shield 60, sword 60, -", "let go at %s: %s" % [out, _slots()])
	_expect(_bar() == "potion shield sword - - -", "a drag changed the bar: " + _bar())
	_expect(_hotbar.selected() == null, "a drag selects")
	_panel.set_open(false)
	await _wait(1)


func _check_keys_elsewhere() -> void:
	_key(KEY_ENTER)
	await _wait(1)
	_expect(_typing.visible and not _panel.visible, "the hotbar shows while typing")
	_key(KEY_TAB)
	_type("12")
	_expect_open(false, "Tab while typing")
	_expect(_hotbar.selected() == null, "a typed number selects")
	_expect(_text.text.contains("12"), "the text is '%s'" % _text.text)
	_text.text = ""
	_key(KEY_ESCAPE)
	await _wait(1)
	_expect(_panel.visible and not _menu.is_open(), "the hotbar isn't back after typing")
	_menu.open(true)
	var first: Control = get_viewport().gui_get_focus_owner()
	_key(KEY_TAB)
	_key(KEY_2)
	_expect(get_viewport().gui_get_focus_owner() != first, "Tab doesn't move the menu's highlight")
	_expect(not _panel.is_open() and _hotbar.selected() == null, "keys reach the bag through the menu")
	_menu.close()
	await _wait(1)


func _check_changed_key() -> void:
	_settings.set_key(&"bag", KEY_I)
	_key(KEY_TAB)
	_expect_open(false, "the old key")
	_key(KEY_I)
	_expect_open(true, "the new key")
	_settings.reset()
	_panel.set_open(false)
	await _wait(1)


## Opens the dialog for all 60 of the first kind.
func _open_dialog(pointer: int = MOUSE) -> void:
	_panel.set_open(true)
	if _hotbar.selected() != _kinds[0]:
		_tap(_slot(0))
	_tap(_middle(_drop), pointer)
	await _wait(1)
	_expect(_dialog.visible, "Drop opens no dialog")


func _check_dialog() -> void:
	_panel.set_open(true)
	_tap(_middle(_drop))
	_expect(not _dialog.visible, "Drop with nothing selected")
	await _open_dialog(1)
	_expect(_slider.value == 60.0 and _field.text == "60", "it starts at %s and %s" % [_slider.value, _field.text])
	_expect(_field.has_focus(), "the number isn't ready to type")
	_expect(get_viewport_rect().get_center().distance_to(_middle(_window)) < 1.0, "the window is at %s" % _middle(_window))
	_player.velocity = Vector2.ZERO
	Input.action_press(&"move_right")
	_player._physics_process(1.0 / 60.0)
	Input.action_release(&"move_right")
	_expect(_player.velocity == Vector2.ZERO, "the player walks behind the dialog")
	_type("25")
	await _wait(1)
	_expect(_field.text == "25" and _slider.value == 25.0, "25 typed: %s, %s" % [_field.text, _slider.value])
	_type("9")
	await _wait(1)
	_expect(_field.text == "60" and _slider.value == 60.0, "259 typed: %s" % _field.text)
	_type("x")
	await _wait(1)
	_expect(_field.text == "60", "a letter typed: " + _field.text)
	for i: int in 2:
		_key(KEY_BACKSPACE)
	await _wait(1)
	_expect(_field.text == "" and _confirm.disabled, "nothing typed: '%s'" % _field.text)
	_key(KEY_ENTER)
	_expect(_dialog.visible, "Enter drops nothing and closes")
	_type("0")
	await _wait(1)
	_expect(_field.text == "0" and _confirm.disabled, "0 typed: '%s'" % _field.text)
	_type("5")
	await _wait(1)
	_expect(_field.text == "5" and not _confirm.disabled, "5 after 0: '%s'" % _field.text)
	_slider.value = 33.0
	_expect(_field.text == "33", "the slider at 33 shows " + _field.text)
	var full: Rect2 = _slider.get_global_rect()
	_tap(Vector2(full.end.x - 2.0, full.get_center().y), 1)
	_expect(_field.text == "60", "a second finger on the slider: " + _field.text)
	_key(KEY_TAB)
	_key(KEY_1)
	_expect(_panel.is_open() and _hotbar.selected() == _kinds[0], "keys reach the bag through the dialog")
	_key(KEY_ESCAPE)
	await _wait(1)


func _check_dialog_ends() -> void:
	var beside: Vector2 = Vector2(100.0, 300.0)
	var ways: Dictionary[String, Callable] = {
		"Esc": _key.bind(KEY_ESCAPE),
		"back": func() -> void: _hud.notification(NOTIFICATION_WM_GO_BACK_REQUEST),
		"mouse beside": _tap.bind(beside),
		"finger beside": _tap.bind(beside, 1),
		"on a slot behind": _tap.bind(_slot(2)),
	}
	for way: String in ways:
		await _open_dialog()
		ways[way].call()
		await _wait(1)
		_expect(not _dialog.visible, way + " doesn't close the dialog")
		_expect_open(true, way)
		_expect(not _menu.is_open(), way + " opens the menu")
		_expect(_hotbar.selected() == _kinds[0], way + " reaches what lies behind")
	await _open_dialog()
	_tap(_middle(_cancel))
	_expect(not _dialog.visible and _inventory.total(_kinds[0]) == 60, "Cancel")
	# One step at a time: bag, then menu.
	_key(KEY_ESCAPE)
	_expect(not _panel.is_open() and not _menu.is_open(), "Esc with the bag open")
	_key(KEY_ESCAPE)
	_expect(_menu.is_open(), "Esc with the bag closed")
	_menu.close()
	_panel.set_open(true)
	_hud.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	_expect(not _panel.is_open() and not _menu.is_open(), "back with the bag open")
	await _open_dialog()
	_menu.open(false)
	await _wait(1)
	_expect(not _dialog.visible and not _panel.visible and not _panel.is_open(), "the menu leaves them open")
	_menu.close()
	_expect(_panel.visible, "the hotbar isn't back after the menu")
	await _wait(1)


func _check_drop() -> void:
	_player.position = OPEN
	await _open_dialog()
	_type("25")
	_key(KEY_ENTER)
	_expect(not _dialog.visible and _inventory.total(_kinds[0]) == 35, "Enter drops: %d left" % _inventory.total(_kinds[0]))
	_expect(_piles_hold(_kinds[0]) == 25 + 1, "the piles hold %d" % _piles_hold(_kinds[0]))
	_expect(not _typing.visible, "Enter also opens the chat")
	await _open_dialog()
	_tap(_middle(_confirm))
	_expect(_inventory.total(_kinds[0]) == 0 and _piles_hold(_kinds[0]) == 61, "Drop drops all")
	_expect(_hotbar.selected() == null and _bar() == "- shield sword - - -", "all gone: " + _bar())
	_expect_open(true, "after dropping")
	_inventory.add(_kinds[0], 60)
	_panel.set_open(false)
	await _wait(1)


func _piles_hold(item: ItemKind) -> int:
	var sum: int = 0
	for square: Vector2i in _piles.squares():
		for pile: Pile in _piles.on_square(square):
			if pile.item == item:
				sum += pile.amount
	return sum


## Typing, a talk and the menu's pages.
func _check_layers() -> void:
	_panel.set_open(true)
	_key(KEY_ENTER)
	await _wait(1)
	_expect(_typing.visible and not _panel.is_open(), "Enter leaves the bag open")
	_key(KEY_ESCAPE)
	_player.position = BESIDE_KIOSTZ
	await _wait(SETTLE_TICKS)
	_panel.set_open(true)
	_key(KEY_E)
	await _wait(1)
	_expect(_typing.visible and not _panel.visible, "the hotbar shows in a talk")
	_key(KEY_ESCAPE)
	await _wait(1)
	_player.position = OPEN
	_menu.set_phone(true)
	_menu.open(false)
	await _wait(1)
	_tap(_middle(_menu_controls))
	await _wait(1)
	_expect(_panel.visible, "the hotbar is hidden on the touch page")
	_tap(_place(1))
	_tap(_middle(_handle))
	_expect(not _panel.is_open() and _hotbar.selected() == null, "it takes presses on the touch page")
	_menu.close()
	_menu.set_phone(false)
	await _wait(1)


func _check_interrupted() -> void:
	_panel.set_open(true)
	_point(_slot(0), true, 0)
	_point(_slot(0), false, 0, true)
	_expect(_hotbar.selected() == null, "a canceled press selects")
	_point(_slot(0), true, 0)
	_move(_slot(3), 0)
	_panel.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_point(_slot(3), false, 0)
	_expect(_inventory.item_at(3) == null, "a drag goes on after the window lost the focus")
	# The dragged item is gone, or the bag closes.
	_point(_slot(1), true)
	_move(_slot(3))
	_inventory.take(_kinds[1], 60)
	_point(_slot(3), false)
	_expect(_inventory.item_at(3) == null, "an item that is gone was moved")
	_inventory.add(_kinds[1], 60)
	_point(_slot(0), true)
	_move(_slot(3))
	_key(KEY_TAB)
	_point(_slot(3), false)
	_expect(_inventory.item_at(3) == null and not _panel.is_open(), "a drag goes on in a closed bag")
	await _wait(1)


## One finger walks, another uses the bag.
func _check_two_fingers() -> void:
	var stick: Vector2 = _joystick.global_position + _joystick.size * _joystick.initial_offset_ratio
	_point(stick, true, 0)
	_move(stick + Vector2(60.0, 0.0), 0)
	await _wait(1)
	_expect(Input.is_action_pressed(&"move_right"), "the joystick doesn't walk")
	_tap(_middle(_handle), 1)
	_expect_open(true, "second finger")
	_tap(_slot(0), 1)
	_expect(_hotbar.selected() == _kinds[0], "the second finger doesn't select")
	_drag(_slot(0), _slot(3), 1)
	_expect(_inventory.item_at(3) == _kinds[0], "the second finger doesn't drag")
	_drag(_slot(3), _slot(0), 1)
	_point(_place(0), true, 1)
	# A third finger changes nothing meanwhile.
	_tap(_slot(1), 2)
	_expect(_hotbar.selected() == _kinds[0], "a third finger selects")
	_point(_place(0), false, 1)
	_expect(_hotbar.selected() == null, "the third finger ended the second's press")
	await _wait(1)
	_expect(Input.is_action_pressed(&"move_right"), "the bag stopped the walking")
	_point(stick, false, 0)
	_panel.set_open(false)
	await _wait(1)


func _check_full() -> void:
	_map.told.emit(Carrier.Line.BAG_FULL)
	_expect(_message.visible and _message.text == "Bag is full", "no message")
	await _wait(1)
	_expect(_message.get_rect().end.y <= _dock.position.y, "the message lies on the hotbar")
	_panel.set_open(true)
	_expect(_message.get_rect().end.y <= _dock.position.y, "the message lies on the open bag")
	_panel.set_open(false)
	# Its time without waiting for it.
	_panel._process(1.9)
	_expect(_message.visible, "the message is gone after 1.9 s")
	_panel._process(0.2)
	_expect(not _message.visible, "the message stays")


func _check_all_locked() -> void:
	for index: int in range(3, 8):
		_inventory.add(_kinds[index], 5)
	for index: int in Hotbar.PLACES:
		_hotbar.choose(_kinds[index])
		_hotbar.toggle_lock(index)
	var before: String = _bar()
	_panel.set_open(true)
	_tap(_slot(7))
	_expect(_bar() == before, "an item enters a locked bar: " + _bar())
	_expect(_hotbar.selected() == _kinds[7], "it isn't selected")
	_expect(_panel._shake_left > 0.0, "the bar doesn't shake")
	_tap(_middle(_drop))
	_expect(_dialog.visible, "it can't be dropped")
	_dialog.close()
	_panel.set_open(false)
	_expect(_hotbar.selected() == null, "closed, it stays selected")
	await _wait(1)
