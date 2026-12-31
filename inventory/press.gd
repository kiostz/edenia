class_name Press
extends RefCounted
## Tells a tap, a hold and a drag of one pointer apart. No nodes; whoever uses it says where
## the pointer is and how much time passes.

enum State { IDLE, PRESSED, HELD, DRAGGING }

var state: State = State.IDLE
## Where the pointer went down.
var start: Vector2 = Vector2.ZERO

var _hold_time: float
var _drag_start: float
var _can_hold: bool = false
var _time: float = 0.0


func _init(hold_time: float, drag_start: float) -> void:
	_hold_time = hold_time
	_drag_start = drag_start


## Without `can_hold` a long press is still a tap.
func press(at: Vector2, can_hold: bool) -> void:
	state = State.PRESSED
	start = at
	_can_hold = can_hold
	_time = 0.0


## True while dragging.
func move(to: Vector2) -> bool:
	if state == State.PRESSED and to.distance_to(start) >= _drag_start:
		state = State.DRAGGING
	return state == State.DRAGGING


## True once, when the press becomes a hold.
func advance(delta: float) -> bool:
	if state != State.PRESSED or not _can_hold:
		return false
	_time += delta
	if _time < _hold_time:
		return false
	state = State.HELD
	return true


## True for a tap.
func release() -> bool:
	var was_tap: bool = state == State.PRESSED
	state = State.IDLE
	return was_tap


func cancel() -> void:
	state = State.IDLE
