class_name Player
extends CharacterBody2D
## Walks in 8 directions. The art has side, front and back views: diagonals use
## the side view, and left is the side view mirrored.

## One entry per 45 degrees, clockwise from east: matches Vector2.angle() with y down.
const WALK_ANIMATIONS: Array[StringName] = [
	&"walk_side", &"walk_side", &"walk_down", &"walk_side",
	&"walk_side", &"walk_side", &"walk_up", &"walk_side",
]
const IDLE_ANIMATIONS: Array[StringName] = [
	&"idle_side", &"idle_side", &"idle_down", &"idle_side",
	&"idle_side", &"idle_side", &"idle_up", &"idle_side",
]
const DIRECTION_STEP: float = TAU / 8.0
const SOUTH: int = 2

@export var tuning: PlayerTuning

var _direction: int = SOUTH

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D


func _physics_process(_delta: float) -> void:
	var input: Vector2 = Input.get_vector(&"ui_left", &"ui_right", &"ui_up", &"ui_down")
	if input.is_zero_approx():
		velocity = Vector2.ZERO
		_sprite.play(IDLE_ANIMATIONS[_direction])
		return

	_direction = direction_index(input)
	velocity = Vector2.from_angle(_direction * DIRECTION_STEP) * tuning.walk_speed
	_sprite.flip_h = _direction >= 3 and _direction <= 5
	_sprite.play(WALK_ANIMATIONS[_direction])
	move_and_slide()


## Index of the direction nearest to `input`: 0 is east, 2 south, 4 west, 6 north.
static func direction_index(input: Vector2) -> int:
	return wrapi(roundi(input.angle() / DIRECTION_STEP), 0, 8)
