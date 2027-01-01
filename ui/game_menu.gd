class_name GameMenu
extends CanvasLayer
## The menu in the middle of the screen, over everything else. It opens, closes and says
## what was chosen; the scene that holds it decides what that does to the game, which
## keeps running.

## The menu opened (true) or closed (false).
signal opened_changed(open: bool)
signal quit_chosen
## The page for touch controls opened (true) or closed (false). It has no window and no
## dimming, so the scene that holds the menu can show the real controls below it. When the
## whole menu closes, this comes before `opened_changed`.
signal touch_page_changed(open: bool)

enum Page { FIRST, KEYS, TOUCH, TOGETHER }

## `_outside` while nothing is pressed outside the window, and for the mouse. Fingers
## count from 0.
const NOBODY: int = -2
const MOUSE: int = -1

## The one thing that decides whether the menu is open. Set before anything is shown,
## hidden or sent.
var _open: bool = false
## The one thing that says which page is shown. Only an open menu has another than the
## first.
var _page: Page = Page.FIRST
## Phones show the touch controls' page instead of the keys.
var _is_phone: bool = false
## The pointer that went down outside the window. The menu closes when it is let go:
## closed on the way down, the same press would reach the menu button and open it again.
var _outside: int = NOBODY

@onready var _screen: Control = $Screen
@onready var _dim: Control = $Screen/Dim
@onready var _window: Control = $Screen/Window
@onready var _rows: Control = $Screen/Window/Rows
@onready var _resume: Button = $Screen/Window/Rows/Resume
@onready var _play_together: Button = $Screen/Window/Rows/PlayTogether
@onready var _controls: Button = $Screen/Window/Rows/Controls
@onready var _quit: Button = $Screen/Window/Rows/Quit
@onready var _keys_page: ControlsPage = $Screen/Window/ControlsPage
@onready var _touch_page: TouchPage = $Screen/TouchPage
@onready var _together_page: PlayTogetherPage = $Screen/Window/PlayTogetherPage


func _ready() -> void:
	_screen.hide()
	set_phone(not OS.has_feature("pc"))
	_screen.gui_input.connect(_on_screen_gui_input)
	_resume.pressed.connect(close)
	_play_together.pressed.connect(open_together)
	_controls.pressed.connect(_open_page)
	_quit.pressed.connect(quit_chosen.emit)
	_keys_page.back_chosen.connect(go_back)
	_touch_page.back_chosen.connect(go_back)
	_together_page.back_chosen.connect(go_back)
	_together_page.lift_changed.connect(_lift_window)


func _unhandled_input(event: InputEvent) -> void:
	# Esc is in both actions, so only one of them may run.
	if event.is_action_pressed(&"menu"):
		get_viewport().set_input_as_handled()
		go_back()
	elif _open and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		go_back()
	elif _open and get_viewport().gui_get_focus_owner() == null and _is_first_step(event):
		get_viewport().set_input_as_handled()
		_first_button().grab_focus()


func is_open() -> bool:
	return _open


## On a phone Controls opens the page for touch controls, and there is no Quit: phones
## close apps themselves. Called again, it replaces what the device says, for trying it.
func set_phone(phone: bool) -> void:
	_is_phone = phone
	_quit.visible = not phone
	_together_page.set_phone(phone)


func is_phone() -> bool:
	return _is_phone


## `highlight` marks the first button, for keys and gamepads. Without it nothing is
## marked, so Enter can't press something that isn't shown as chosen.
func open(highlight: bool) -> void:
	if _open:
		return
	_open = true
	_outside = NOBODY
	_screen.show()
	if highlight:
		_resume.grab_focus()
	opened_changed.emit(true)


## The page for playing together. Whoever holds the menu fills it.
func together_page() -> PlayTogetherPage:
	return _together_page


## Opens the page for playing together, also from a closed menu.
func open_together() -> void:
	# Asked first, because hiding the buttons takes the focus away.
	var highlight: bool = _shows_focus()
	open(false)
	if _page == Page.TOGETHER:
		return
	_show_first_page()
	_page = Page.TOGETHER
	_rows.hide()
	_together_page.open_page(highlight)


func close() -> void:
	if not _open:
		return
	_open = false
	# Hiding also takes the focus away.
	_screen.hide()
	# The next time, it opens on the first page.
	_show_first_page()
	opened_changed.emit(false)


## What Esc, Start, B, Back and a phone's back button do: one step back, or open.
func go_back() -> void:
	if _keys_page.is_waiting():
		_keys_page.stop_waiting()
	elif _page == Page.TOGETHER and _together_page.go_back():
		pass
	elif _page != Page.FIRST:
		var highlight: bool = _shows_focus()
		var opener: Button = _play_together if _page == Page.TOGETHER else _controls
		_show_first_page()
		if highlight:
			opener.grab_focus()
	elif _open:
		close()
	else:
		open(true)


func _open_page() -> void:
	# Asked first, because hiding the buttons takes the focus away.
	var highlight: bool = _shows_focus()
	if _is_phone:
		_page = Page.TOUCH
		# A press outside the window from before must not close the menu now.
		_outside = NOBODY
		_window.hide()
		_dim.hide()
		# Presses beside the bar go to the real controls below.
		_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_touch_page.open_page(highlight)
		touch_page_changed.emit(true)
	else:
		_page = Page.KEYS
		_rows.hide()
		_keys_page.open_page(highlight)


func _show_first_page() -> void:
	var left: Page = _page
	_page = Page.FIRST
	if left == Page.KEYS:
		_keys_page.close_page()
		_rows.show()
	elif left == Page.TOGETHER:
		_together_page.close_page()
		_rows.show()
	elif left == Page.TOUCH:
		_touch_page.close_page()
		_screen.mouse_filter = Control.MOUSE_FILTER_STOP
		_window.show()
		_dim.show()
		touch_page_changed.emit(false)


## Above a phone's keyboard.
func _lift_window(pixels: float) -> void:
	_window.offset_top = -pixels
	_window.offset_bottom = -pixels


## What the first step with a key or gamepad highlights.
func _first_button() -> Control:
	match _page:
		Page.KEYS:
			return _keys_page.first()
		Page.TOUCH:
			return _touch_page.first()
		Page.TOGETHER:
			return _together_page.first()
	return _resume


## Whether something is highlighted. After a click a button has focus without showing it.
func _shows_focus() -> bool:
	var focused: Control = get_viewport().gui_get_focus_owner()
	return focused != null and focused.has_focus(true)


func _is_first_step(event: InputEvent) -> bool:
	return (
		event.is_action_pressed(&"ui_up")
		or event.is_action_pressed(&"ui_down")
		or event.is_action_pressed(&"ui_focus_next")
	)


## The window lies on top, so these presses are outside it.
func _on_screen_gui_input(event: InputEvent) -> void:
	# Godot also makes mouse events from the first finger; the real touch follows them.
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseButton:
		var button: InputEventMouseButton = event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT:
			_pointer_changed(MOUSE, button.pressed, button.canceled)
	elif event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		_pointer_changed(touch.index, touch.pressed, touch.canceled)


func _pointer_changed(pointer: int, pressed: bool, canceled: bool) -> void:
	if pressed:
		_outside = pointer
	elif pointer == _outside:
		_outside = NOBODY
		if not canceled:
			close()
