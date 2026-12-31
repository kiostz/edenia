class_name BlockHits
extends RefCounted
## How damaged each block is, when it heals, and when the next hit may come. Only rules, no
## nodes, so a server can run it.

## Adding up many small steps ends a hair beside the exact time.
const CLOSE: float = 0.0001

var _tuning: BuildingTuning
var _damage: Dictionary[Vector2i, int] = {}
## Seconds until the block on that square is whole again.
var _healing: Dictionary[Vector2i, float] = {}
var _healed: Array[Vector2i] = []
## Seconds until the next hit may come.
var _wait: float = 0.0
var _is_held: bool = false
## A press whose hit hasn't come yet. It counts also after it was let go.
var _is_owed: bool = false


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


## True when a hit comes now. Ask once per step.
func wants_hit() -> bool:
	if not is_pressed() or _wait > CLOSE:
		return false
	_is_owed = false
	_wait += 1.0 / _tuning.hits_per_second
	return true


## True when this hit breaks the block. Its damage is forgotten then.
func hit(square: Vector2i, hardness: int) -> bool:
	var now: int = damage(square) + _tuning.strength
	if now >= hardness:
		forget(square)
		return true
	_damage[square] = now
	_healing[square] = _tuning.heal_time
	return false


func damage(square: Vector2i) -> int:
	return _damage.get(square, 0)


func forget(square: Vector2i) -> void:
	_damage.erase(square)
	_healing.erase(square)


## Whether `advance()` still has something to do.
func is_busy() -> bool:
	return is_pressed() or _wait > CLOSE or not _damage.is_empty()


## Lets time pass. Returns the squares whose block is whole again; the list is used again
## the next time.
func advance(delta: float) -> Array[Vector2i]:
	# Up to one step late, so that held hits don't come slower than they should.
	_wait = maxf(_wait - delta, -delta) if is_pressed() else maxf(_wait - delta, 0.0)
	_healed.clear()
	for square: Vector2i in _healing:
		_healing[square] -= delta
		if _healing[square] <= CLOSE:
			_healed.append(square)
	for square: Vector2i in _healed:
		forget(square)
	return _healed
