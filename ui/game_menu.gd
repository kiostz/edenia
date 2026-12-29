class_name GameMenu
extends CanvasLayer
## The menu in the middle of the screen, over everything else. It opens, closes and says
## what was chosen; the scene that holds it decides what that does to the game, which
## keeps running.

## The menu opened (true) or closed (false).
signal opened_changed(open: bool)
signal quit_chosen

## `_outside` while nothing is pressed outside the window, and for the mouse. Fingers
## count from 0.
const NOBODY: int = -2
const MOUSE: int = -1

## The one thing that decides whether the menu is open. Set before anything is shown,
## hidden or sent.
var _open: bool = false
## The pointer that went down outside the window. The menu closes when it is let go:
## closed on the way down, the same press would reach the menu button and open it again.
var _outside: int = NOBODY

@onready var _screen: Control = $Screen
@onready var _rows: Control = $Screen/Window/Rows
@onready var _resume: Button = $Screen/Window/Rows/Resume
@onready var _controls: Button = $Screen/Window/Rows/Controls
@onready var _quit: Button = $Screen/Window/Rows/Quit
@onready var _page: ControlsPage = $Screen/Window/ControlsPage


func _ready() -> void:
	_screen.hide()
	# Phones close apps themselves, and the page has only keys so far.
	_quit.visible = OS.has_feature("pc")
	_controls.visible = OS.has_feature("pc")
	_screen.gui_input.connect(_on_screen_gui_input)
	_resume.pressed.connect(close)
	_controls.pressed.connect(_open_page)
	_quit.pressed.connect(quit_chosen.emit)
	_page.back_chosen.connect(go_back)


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
		(_page.first() if _page.visible else _resume).grab_focus()


func is_open() -> bool:
	return _open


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
	if _page.is_waiting():
		_page.stop_waiting()
	elif _page.visible:
		var highlight: bool = _shows_focus()
		_show_first_page()
		if highlight:
			_controls.grab_focus()
	elif _open:
		close()
	else:
		open(true)


func _open_page() -> void:
	# Asked first, because hiding the buttons takes the focus away.
	var highlight: bool = _shows_focus()
	_rows.hide()
	_page.open_page(highlight)


func _show_first_page() -> void:
	_page.close_page()
	_rows.show()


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
