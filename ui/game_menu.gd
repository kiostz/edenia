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
@onready var _resume: Button = $Screen/Window/Rows/Resume
@onready var _quit: Button = $Screen/Window/Rows/Quit


func _ready() -> void:
	_screen.hide()
	# Phones close apps themselves.
	_quit.visible = OS.has_feature("pc")
	_screen.gui_input.connect(_on_screen_gui_input)
	_resume.pressed.connect(close)
	_quit.pressed.connect(quit_chosen.emit)


func _unhandled_input(event: InputEvent) -> void:
	# Esc is in both actions, so only one of them may run.
	if event.is_action_pressed(&"menu"):
		get_viewport().set_input_as_handled()
		go_back()
	elif _open and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
	elif _open and get_viewport().gui_get_focus_owner() == null and _is_first_step(event):
		get_viewport().set_input_as_handled()
		_resume.grab_focus()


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
	opened_changed.emit(false)


## What Esc, Start and a phone's back button do.
func go_back() -> void:
	if _open:
		close()
	else:
		open(true)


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
