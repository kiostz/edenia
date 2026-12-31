class_name MapPress
extends Node
## Follows one pointer on the map, a finger or the mouse. Everything drawn as a control gets
## a press first. Points are in the view.

signal pressed(at: Vector2, is_finger: bool)
## Every tick while pressed: the level may move under a pointer that stays still.
signal held(at: Vector2)
signal released
signal mouse_moved

## `_pointer` for the mouse, and for none. Fingers count from 0.
const MOUSE: int = -1
const NONE: int = -2

## Called with the point and whether it is a finger. False leaves the press to others.
var is_for_map: Callable

var _pointer: int = NONE
var _at: Vector2 = Vector2.ZERO


func _ready() -> void:
	set_physics_process(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		cancel()


func _physics_process(_delta: float) -> void:
	held.emit(_at)


## Moving and letting go count anywhere, also over a control.
func _input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	var button: InputEventMouseButton = event as InputEventMouseButton
	var drag: InputEventScreenDrag = event as InputEventScreenDrag
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if drag != null and drag.index == _pointer:
		_at = drag.position
	elif motion != null and _pointer == MOUSE:
		_at = motion.position
	elif touch != null and touch.index == _pointer and not touch.pressed:
		cancel()
	elif button != null and _pointer == MOUSE and _is_left(button) and not button.pressed:
		cancel()


func _unhandled_input(event: InputEvent) -> void:
	# Godot also makes mouse events from the first finger; the real touch comes too.
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	var button: InputEventMouseButton = event as InputEventMouseButton
	if touch != null and touch.pressed:
		_press(touch.index, touch.position, true)
	elif button != null and button.pressed and _is_left(button):
		_press(MOUSE, button.position, Input.emulate_touch_from_mouse)
	elif event is InputEventMouseMotion and not Input.emulate_touch_from_mouse:
		mouse_moved.emit()


## Ends the press, if there is one.
func cancel() -> void:
	if _pointer != NONE:
		_pointer = NONE
		set_physics_process(false)
		released.emit()


func _is_left(button: InputEventMouseButton) -> bool:
	return button.button_index == MOUSE_BUTTON_LEFT


func _press(pointer: int, at: Vector2, is_finger: bool) -> void:
	if _pointer != NONE or not is_for_map.call(at, is_finger):
		return
	_pointer = pointer
	_at = at
	set_physics_process(true)
	get_viewport().set_input_as_handled()
	pressed.emit(at, is_finger)
