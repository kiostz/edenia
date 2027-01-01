class_name PlayerStance
extends RefCounted
## Where someone stands, as the rules of building and picking up need it. It follows this
## device's own player, or holds what was last set for somebody else.

## Radius of the circle that the feet take on the ground, as in the player's scene.
const RADIUS: float = 12.0

var _player: Player
var _feet: Vector2 = Vector2.ZERO
var _height: float = 0.0
var _is_in_air: bool = false
var _direction: int = Player.SOUTH


## From now on it is where `player` is.
func follow(player: Player) -> void:
	_player = player


## `feet_at` is the middle of the feet circle on the ground, in the level.
func put(feet_at: Vector2, feet_height: float, in_air: bool, facing: int) -> void:
	_feet = feet_at
	_height = feet_height
	_is_in_air = in_air
	_direction = facing


func feet() -> Vector2:
	return _feet if _player == null else _player.feet()


## How high the feet are above the ground.
func height() -> float:
	return _height if _player == null else _player.feet_height()


func is_in_air() -> bool:
	return _is_in_air if _player == null else _player.is_in_air()


## The step to the square they face, one of eight.
func front() -> Vector2i:
	return Player.FRONTS[_direction] if _player == null else _player.front()


## Whether the feet reach into `box` on the ground.
func is_on(box: Rect2) -> bool:
	var at: Vector2 = feet()
	return at.distance_to(at.clamp(box.position, box.end)) < RADIUS
