class_name BlockHits
extends RefCounted
## How damaged each block is, and when it heals. Only rules, no nodes, so a server can run it.

## Adding up many small steps ends a hair beside the exact time.
const CLOSE: float = 0.0001

var _tuning: BuildingTuning
var _damage: Dictionary[Vector2i, int] = {}
## Seconds until the block on that square is whole again.
var _healing: Dictionary[Vector2i, float] = {}
var _healed: Array[Vector2i] = []


func _init(tuning: BuildingTuning) -> void:
	_tuning = tuning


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


## Every damaged square. Don't change it.
func all() -> Dictionary[Vector2i, int]:
	return _damage


## As the one who decides says. It doesn't heal by itself then.
func set_damage(square: Vector2i, now: int) -> void:
	forget(square)
	if now > 0:
		_damage[square] = now


func forget(square: Vector2i) -> void:
	_damage.erase(square)
	_healing.erase(square)


## Lets time pass. Returns the squares whose block is whole again; the list is used again
## the next time.
func advance(delta: float) -> Array[Vector2i]:
	_healed.clear()
	for square: Vector2i in _healing:
		_healing[square] -= delta
		if _healing[square] <= CLOSE:
			_healed.append(square)
	for square: Vector2i in _healed:
		forget(square)
	return _healed
