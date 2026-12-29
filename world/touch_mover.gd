class_name TouchMover
extends Control
## Follows one finger over the whole screen and reports where it is. What is dragged is up
## to the scene that holds it. Other fingers are ignored meanwhile.

signal pressed(at: Vector2)
signal dragged(to: Vector2)
## The finger was let go, the phone took the touch away, or this node was hidden.
signal released

const NOBODY: int = -1

var _finger: int = NOBODY


func _notification(what: int) -> void:
	# Hidden under a finger, it may not hear that the finger is let go.
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		_let_go()


## Mouse events are left out: a finger's own events come too. Touches made from the mouse
## count, so a computer can try this with the mouse as the finger.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		if touch.pressed and _finger == NOBODY:
			_finger = touch.index
			pressed.emit(touch.position)
		elif not touch.pressed and touch.index == _finger:
			_let_go()
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event as InputEventScreenDrag
		if drag.index == _finger:
			dragged.emit(drag.position)


func _let_go() -> void:
	if _finger != NOBODY:
		_finger = NOBODY
		released.emit()
