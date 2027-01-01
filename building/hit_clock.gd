class_name HitClock
extends RefCounted
## When one player's next hit may come. Only rules, no nodes, so a server can run it.

## Adding up many small steps ends a hair beside the exact time.
const CLOSE: float = 0.0001

var _tuning: BuildingTuning
## Seconds until the next hit may come.
var _wait: float = 0.0
var _is_held: bool = false
## A press whose hit hasn't come yet. It counts also after it was let go.
var _is_owed: bool = false
## Squares of hits that came too early from another device.
var _kept: Array[Vector2i] = []


func _init(tuning: BuildingTuning) -> void:
	_tuning = tuning


func press() -> void:
	_is_held = true
	_is_owed = true


func release() -> void:
	_is_held = false


## Ends the press, with the hit it may still have had.
func cancel() -> void:
	_is_held = false
	_is_owed = false


func is_held() -> bool:
	return _is_held


func is_pressed() -> bool:
	return _is_held or _is_owed


## True when a hit of the press comes now. Ask once per step.
func wants_hit() -> bool:
	if not is_pressed() or not _start_wait():
		return false
	_is_owed = false
	return true


## Keeps a hit on `square` until it is due. Too many are dropped.
func keep(square: Vector2i) -> void:
	# The first one doesn't wait if it is due.
	if _kept.size() < _tuning.kept_hits + (1 if _wait <= CLOSE else 0):
		_kept.append(square)


## The square of a kept hit that is due now, or NOWHERE.
func next_kept() -> Vector2i:
	if _kept.is_empty() or not _start_wait():
		return MapSquares.NOWHERE
	return _kept.pop_front()


## Whether `advance()` still has something to do.
func is_busy() -> bool:
	return is_pressed() or _wait > CLOSE or not _kept.is_empty()


func advance(delta: float) -> void:
	# Up to one step late, so that held hits don't come slower than they should.
	var is_wanted: bool = is_pressed() or not _kept.is_empty()
	_wait = maxf(_wait - delta, -delta if is_wanted else 0.0)


func _start_wait() -> bool:
	if _wait > CLOSE:
		return false
	_wait += 1.0 / _tuning.hits_per_second
	return true
