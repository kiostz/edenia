extends Node2D
## Automatic checks of the top bar: its functions, dragging and tapping with simulated
## mouse events, and the bar together with the chat and the touch controls on the real
## map. A wrong result is a push_error(), which `smoke` catches. Fingers need a real
## window and are not covered here.

const TUNING: TopBarTuning = preload("res://ui/top_bar_tuning.tres")
## The keys come from here, never from the player's own settings.
const SETTINGS_FILE: String = "user://test_settings.cfg"
## Height of the bar, as ruled.
const BAR: float = 40.0
## Physics ticks to wait until everything has its place.
const SETTLE_TICKS: int = 2
## An empty spot on the bar, from its top left.
const EMPTY_SPOT: Vector2 = Vector2(200.0, 20.0)

var _checks: int = 0
var _finished: bool = false
var _moved: int = 0
var _chat_pressed: int = 0
var _posted: int = 0
## Where the simulated mouse is, in game pixels.
var _mouse: Vector2 = Vector2.ZERO

@onready var _top_bar: TopBar = $TestplaySmallMap/LevelHud/TopBar
@onready var _bar: Control = $TestplaySmallMap/LevelHud/TopBar/Bar
@onready var _chat_button: Control = $TestplaySmallMap/LevelHud/TopBar/Bar/Buttons/ChatButton
@onready var _chat: ChatField = $TestplaySmallMap/LevelHud/ChatField
@onready var _typing: Control = $TestplaySmallMap/LevelHud/ChatField/Typing
@onready var _row: Control = $TestplaySmallMap/LevelHud/ChatField/Typing/Row
@onready var _field: LineEdit = $TestplaySmallMap/LevelHud/ChatField/Typing/Row/Field
@onready var _panel: ChatPanel = $TestplaySmallMap/LevelHud/ChatPanel
@onready var _background: Control = $TestplaySmallMap/LevelHud/ChatPanel/Background
@onready var _touch_controls: CanvasLayer = $TestplaySmallMap/LevelHud/TouchControls
@onready var _jump_button: Node2D = $TestplaySmallMap/LevelHud/TouchControls/JumpCorner/JumpButton
@onready var _view_height: float = get_viewport_rect().size.y


func _ready() -> void:
	_delete_file()
	(get_node(^"/root/Settings") as GameSettings).use_file(SETTINGS_FILE)
	_top_bar.moved.connect(func() -> void: _moved += 1)
	_top_bar.chat_pressed.connect(func() -> void: _chat_pressed += 1)
	_chat.message_posted.connect(func(_sender_id: int, _text: String) -> void: _posted += 1)
	_check_is_drag()
	_check_shown_height()
	_check_insets()
	@warning_ignore("missing_await")
	_run()


func _exit_tree() -> void:
	_delete_file()
	if not _finished:
		push_error("top bar: the checks did not finish")


func _delete_file() -> void:
	if FileAccess.file_exists(SETTINGS_FILE):
		DirAccess.remove_absolute(SETTINGS_FILE)


func _run() -> void:
	for i: int in SETTLE_TICKS:
		await get_tree().physics_frame
	_check_start()
	_check_tap_and_drag()
	_check_limits()
	_check_chat_button()
	_check_note()
	_check_ignored_events()
	_check_lost_focus()
	_check_lowest()
	_check_moved()
	_check_typing_room()
	_check_typing_kept()
	await _check_touch_controls()
	_finished = true
	print("top bar: %d checks done" % _checks)


func _expect(passed: bool, what: String) -> void:
	_checks += 1
	if not passed:
		push_error("top bar: " + what)


func _expect_height(height: float, what: String) -> void:
	_expect(
		is_equal_approx(_top_bar.panel_height(), height),
		"%s: height %s instead of %s" % [what, _top_bar.panel_height(), height]
	)
	_expect(is_equal_approx(_bar.position.y, height), "%s: the bar is at %s" % [what, _bar.position.y])
	_expect(_panel.visible == (height > 0.0), "%s: panel shown is %s" % [what, _panel.visible])
	if height > 0.0:
		_expect(
			is_equal_approx(_background.get_global_rect().end.y, _bar.position.y),
			"%s: a gap between panel and bar" % what
		)


# Functions


func _check_is_drag() -> void:
	_expect(TUNING.drag_start == 12.0, "a drag starts at 12 pixels")
	var cases: Dictionary[Vector2, bool] = {
		Vector2.ZERO: false,
		Vector2(0.0, 11.0): false,
		Vector2(0.0, 11.9): false,
		Vector2(0.0, 12.0): true,
		Vector2(0.0, -12.0): true,
		Vector2(12.0, 0.0): true,
		Vector2(9.0, 9.0): true,
		Vector2(8.0, 8.0): false,
	}
	for moved: Vector2 in cases:
		_expect(TopBar.is_drag(moved, 12.0) == cases[moved], "is_drag(%s) is wrong" % moved)


func _check_shown_height() -> void:
	# wanted, lowest, top inset, expected
	var cases: Array[Vector4] = [
		Vector4(-5.0, 648.0, 0.0, 0.0),
		Vector4(0.0, 648.0, 0.0, 0.0),
		Vector4(180.0, 648.0, 0.0, 180.0),
		Vector4(584.0, 648.0, 0.0, 584.0),
		Vector4(585.0, 648.0, 0.0, 584.0),
		Vector4(584.0, 560.0, 0.0, 496.0),
		Vector4(180.0, 202.5, 0.0, 138.5),
		Vector4(180.0, 50.0, 0.0, 0.0),
		Vector4(584.0, 648.0, 30.0, 554.0),
	]
	for case: Vector4 in cases:
		var got: float = TopBar.shown_height(case.x, case.y, case.z, 64.0)
		_expect(is_equal_approx(got, case.w), "shown_height%s gave %s" % [case, got])


func _check_insets() -> void:
	var window: Vector2 = Vector2(844.0, 390.0)
	var scale_down: Vector2 = Vector2(0.6, 0.6)
	var whole: Vector4 = SafeArea.insets(Rect2(Vector2.ZERO, window), window, scale_down)
	_expect(whole == Vector4.ZERO, "no insets when all is safe, got %s" % whole)
	var notch: Vector4 = SafeArea.insets(Rect2(47.0, 0.0, 750.0, 369.0), window, scale_down)
	var off: Vector4 = (notch - Vector4(78.3, 0.0, 78.3, 35.0)).abs()
	_expect(maxf(maxf(off.x, off.y), maxf(off.z, off.w)) < 0.1, "insets of a notch: %s" % notch)
	var larger: Vector4 = SafeArea.insets(Rect2(-10.0, -10.0, 900.0, 500.0), window, scale_down)
	_expect(larger == Vector4.ZERO, "insets are never below 0, got %s" % larger)
	_expect(SafeArea.current(get_viewport()) == Vector4.ZERO, "no insets on a computer")


# The bar, with a simulated mouse


func _button(pressed: bool, device: int = 0) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	if pressed:
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
	event.pressed = pressed
	event.position = _mouse
	event.global_position = _mouse
	event.device = device
	get_viewport().push_input(event, true)


## Presses on `spot`, measured from the top left of the bar.
func _press(spot: Vector2 = EMPTY_SPOT) -> void:
	_mouse = _bar.position + spot
	_button(true)


func _move(by: Vector2, device: int = 0) -> void:
	_mouse += by
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	event.position = _mouse
	event.global_position = _mouse
	event.relative = by
	event.device = device
	get_viewport().push_input(event, true)


func _release() -> void:
	_button(false)


func _tap() -> void:
	_press()
	_release()


## Drags the bar until the panel is `height` high.
func _drag_to(height: float) -> void:
	_press()
	_move(Vector2(20.0, 0.0))
	_move(Vector2(0.0, height - _top_bar.panel_height()))
	_release()


func _button_spot() -> Vector2:
	return _chat_button.get_global_rect().get_center() - _bar.position


func _check_start() -> void:
	_expect(_view_height > 900.0, "the view is lower than these checks need")
	_expect_height(0.0, "at the start")
	_expect(_bar.size == Vector2(get_viewport_rect().size.x, BAR), "the bar's size is %s" % _bar.size)
	_expect(_top_bar.bottom() == BAR and _top_bar.closed_bottom() == BAR, "the closed bar ends at %s" % _top_bar.bottom())
	_expect(_chat_button.size == Vector2(80.0, BAR), "the chat button is %s" % _chat_button.size)


func _check_tap_and_drag() -> void:
	for height: float in [180.0, 0.0]:
		_press()
		_move(Vector2(0.0, 11.0))
		_release()
		_expect_height(height, "moved 11 is a tap")
	_press()
	_move(Vector2(0.0, 12.0))
	_expect_height(12.0, "the bar follows from 12 on")
	_release()
	_expect_height(12.0, "moved 12 is a drag")
	_press()
	_move(Vector2(0.0, 40.0))
	_move(Vector2(0.0, -40.0))
	_release()
	_expect_height(12.0, "a drag that comes back is no tap")
	_press()
	_move(Vector2(12.0, 0.0))
	_release()
	_expect_height(12.0, "a drag to the side is no tap")
	_drag_to(300.0)
	_expect_height(300.0, "dragged to 300")
	_tap()
	_expect_height(0.0, "a tap closes")
	_tap()
	_expect_height(300.0, "a tap opens to the last height")
	_drag_to(10.0)
	_expect_height(10.0, "dragged to 10")
	_tap()
	_expect_height(0.0, "a tap closes a panel of 10")
	_tap()
	_expect_height(300.0, "a height of 10 is not remembered")


func _check_limits() -> void:
	var largest: float = _view_height - BAR
	_press()
	_move(Vector2(0.0, 20.0))
	_move(Vector2(0.0, 5000.0))
	_expect_height(largest, "dragged far past the bottom")
	# Back to 1 pixel short of the point where the bar was grabbed: it still waits.
	_move(Vector2(0.0, largest + EMPTY_SPOT.y + 1.0 - _mouse.y))
	_expect_height(largest, "not yet back at the grab point")
	_move(Vector2(0.0, -11.0))
	_expect_height(largest - 10.0, "followed again from the grab point")
	_move(Vector2(0.0, -5000.0))
	_expect_height(0.0, "dragged far past the top")
	_move(Vector2(0.0, EMPTY_SPOT.y - 1.0 - _mouse.y))
	_expect_height(0.0, "not yet back at the grab point from the top")
	_move(Vector2(0.0, 51.0))
	_expect_height(50.0, "followed again from the top")
	_release()


func _check_chat_button() -> void:
	_chat_pressed = 0
	var before: float = _top_bar.panel_height()
	_press(_button_spot())
	_move(Vector2(0.0, 11.0))
	_release()
	_expect(_chat_pressed == 1, "chat_pressed %d times after a tap on the button" % _chat_pressed)
	_expect_height(before, "a tap on the button moves nothing")
	_expect(_typing.visible, "the chat button opens the field")
	_press(_button_spot())
	_release()
	_expect(_chat_pressed == 2 and not _typing.visible, "the chat button cancels the field")

	_chat_pressed = 0
	_press(_button_spot())
	_move(Vector2(0.0, 12.0))
	_expect_height(before + 12.0, "a drag can start on the button")
	_move(Vector2(0.0, -5.0))
	_release()
	_expect(_chat_pressed == 0, "a drag from the button fired it")
	_expect(not _typing.visible, "a drag from the button opened the field")
	_expect_height(before + 7.0, "dragged from the button")


## A long line in the bar hides the grip it would run through.
func _check_note() -> void:
	var grip: Panel = _bar.get_node(^"Grip")
	_top_bar.set_note("KX4PT, 2 of 16")
	_expect(grip.visible, "a short note hides the grip")
	_top_bar.set_note(GameSave.text_of(GameSave.Trouble.NEWER))
	_expect(not grip.visible, "the grip lies on a long note")
	_top_bar.set_note("")
	_expect(grip.visible, "the grip doesn't come back")


func _check_ignored_events() -> void:
	var before: float = _top_bar.panel_height()
	var emulated: int = InputEvent.DEVICE_ID_EMULATION
	_mouse = _bar.position + EMPTY_SPOT
	_button(true, emulated)
	_move(Vector2(0.0, 50.0), emulated)
	_button(false, emulated)
	_expect_height(before, "a mouse made from a finger is ignored")
	_press()
	_move(Vector2(0.0, 20.0))
	_move(Vector2(0.0, 50.0), emulated)
	_expect_height(before + 20.0, "also in the middle of a drag")
	_release()
	_drag_to(before)


func _check_lost_focus() -> void:
	for lost: int in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_chat_pressed = 0
		var before: float = _top_bar.panel_height()
		_press()
		get_tree().root.propagate_notification(lost)
		_release()
		_expect_height(before, "focus lost during a press is no tap")
		_press(_button_spot())
		get_tree().root.propagate_notification(lost)
		_release()
		_expect(_chat_pressed == 0, "focus lost on the button fired it")
		_press()
		_move(Vector2(0.0, 30.0))
		get_tree().root.propagate_notification(lost)
		_move(Vector2(0.0, 30.0))
		_release()
		_expect_height(before + 30.0, "focus lost ends a drag where it is")
		_drag_to(before)
		_tap()
		_expect_height(0.0, "the next press works")
		_tap()
		_expect_height(before, "and opens again")
	get_tree().root.propagate_notification(NOTIFICATION_WM_WINDOW_FOCUS_IN)
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_IN)


func _check_lowest() -> void:
	_drag_to(300.0)
	_top_bar.set_lowest(200.0 + BAR)
	_expect_height(200.0, "limited to 200")
	_top_bar.set_lowest(300.0 + BAR)
	_expect_height(300.0, "limited to exactly its place")
	_top_bar.set_lowest(500.0)
	_expect_height(300.0, "limited below it")
	_top_bar.set_lowest(20.0)
	_expect_height(0.0, "no room at all")
	_top_bar.set_lowest(INF)
	_expect_height(300.0, "no limit: back to its height")
	_top_bar.set_lowest(200.0 + BAR)
	_press()
	_move(Vector2(0.0, -50.0))
	_release()
	_top_bar.set_lowest(INF)
	_expect_height(150.0, "dragged while limited stays")


func _check_moved() -> void:
	_drag_to(100.0)
	_moved = 0
	_tap()
	_expect(_moved == 1, "moved %d times for one tap" % _moved)
	_top_bar.set_lowest(500.0)
	_top_bar.set_lowest(INF)
	_expect(_moved == 1, "moved without a change")
	_press()
	_move(Vector2(0.0, 20.0))
	_expect(_moved == 2, "moved %d times after one step of a drag" % _moved)
	_move(Vector2(30.0, 0.0))
	_release()
	_expect(_moved == 2, "moved by a step to the side")


# With the chat, the player and the touch controls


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


func _expect_above_row(what: String) -> void:
	var room: float = _row.get_global_rect().position.y - _top_bar.bottom()
	_expect(room >= 7.99, "%s: %s between bar and field" % [what, room])


func _check_typing_room() -> void:
	var largest: float = _view_height - BAR
	# 80 for the row and the space below it, and 8 above it.
	var largest_typing: float = _view_height - 80.0 - 8.0 - BAR
	_drag_to(largest)
	_key(KEY_ENTER)
	_expect(_typing.visible, "Enter opens the field")
	_expect_above_row("open")
	_expect_height(largest_typing, "the panel makes room")
	var view_scale: float = get_viewport().get_final_transform().get_scale().y
	for height: int in [100, 300, 500]:
		_chat.follow_keyboard(roundi(height * view_scale))
		_expect_above_row("keyboard of %d" % height)
		_expect(_top_bar.panel_height() > 100.0, "the panel closed for a keyboard of %d" % height)
	_key(KEY_ESCAPE)
	_expect_height(largest, "back after closing")
	_key(KEY_ENTER)
	_expect_height(largest_typing, "opened again, without the last keyboard")
	_drag_to(400.0)
	_key(KEY_ESCAPE)
	_expect_height(400.0, "dragged while typing stays")


func _check_typing_kept() -> void:
	_posted = 0
	_key(KEY_ENTER)
	_key(KEY_A, "a")
	_drag_to(200.0)
	_tap()
	_expect_height(0.0, "tapped while typing")
	_tap()
	_expect(_typing.visible and _field.is_editing(), "using the bar closed the field")
	_expect(_field.text == "a", "using the bar changed the text to %s" % _field.text)
	_key(KEY_B, "b")
	_expect(_field.text == "ab", "typing on after using the bar gave %s" % _field.text)
	_press(_button_spot())
	_release()
	_expect(not _typing.visible and _posted == 0, "the chat button cancels and sends nothing")


func _check_touch_controls() -> void:
	var edge: float = _jump_button.global_position.y - BAR
	_expect(edge > 100.0, "the jump button is at %s" % _jump_button.global_position.y)
	for height: float in [edge, edge + 1.0, _view_height - BAR]:
		_drag_to(height)
		await get_tree().process_frame
		_expect(_touch_controls.visible, "touch controls hide with the panel %s high" % height)
	_drag_to(0.0)
	_key(KEY_ENTER)
	await get_tree().process_frame
	_expect(not _touch_controls.visible, "touch controls hide while typing")
	_key(KEY_ESCAPE)
	await get_tree().process_frame
	_expect(_touch_controls.visible, "touch controls are back after typing")
