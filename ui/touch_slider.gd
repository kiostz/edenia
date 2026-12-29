class_name TouchSlider
extends HSlider
## A slider that any finger can drag. Godot's own follows only the mouse and the mouse
## events made from the first finger, so it does nothing while another finger is down, for
## example on the joystick.

const NOBODY: int = -1

## The finger that drags. Others are ignored meanwhile.
var _finger: int = NOBODY


func _notification(what: int) -> void:
	# Hidden under a finger, it may not hear that the finger is let go.
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		_finger = NOBODY


## Runs before the slider's own code, which still handles the mouse, keys and gamepads.
func _gui_input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		# A mouse event made from a finger, or the other way round: the real one comes too.
		accept_event()
	elif event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		if touch.pressed and _finger == NOBODY:
			_finger = touch.index
			drag_started.emit()
			_go_to(touch.position.x)
		elif not touch.pressed and touch.index == _finger:
			_finger = NOBODY
			drag_ended.emit(true)
		accept_event()
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event as InputEventScreenDrag
		if drag.index == _finger:
			_go_to(drag.position.x)
		accept_event()


## Puts the middle of the knob at `x`, as far as the ends and steps allow.
func _go_to(x: float) -> void:
	var knob: float = get_theme_icon(&"grabber").get_width()
	ratio = clampf((x - knob / 2.0) / (size.x - knob), 0.0, 1.0)
