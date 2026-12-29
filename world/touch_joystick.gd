class_name TouchJoystick
extends VirtualJoystick
## A joystick that appears where the thumb lands, but never so close to an edge that part
## of its ring is off the screen. The thumb then starts off the ring's middle.

## Where the ring's middle may be, from this node's top left. `TouchControls` sets it.
var limits: Rect2


## Godot calls this before the joystick's own code, with the same event, so the joystick
## starts at the changed place. Later drags keep the thumb's true place.
func _gui_input(event: InputEvent) -> void:
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	if touch != null and touch.pressed:
		touch.position = touch.position.clamp(limits.position, limits.end)
