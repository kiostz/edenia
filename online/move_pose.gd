class_name MovePose
extends RefCounted
## Where a player is and how they stand at one moment: all that others need to draw them.

## The player's place on the ground, in the level.
var place: Vector2 = Vector2.ZERO
## Height of the feet above the ground, in pixels.
var feet: float = 0.0
## Height of what is below the feet, where the shadow lies.
var surface: float = 0.0
## One of eight, as `Player.direction_index()` counts them.
var direction: int = 2
var is_moving: bool = false
var state: JumpMotion.State = JumpMotion.State.GROUND


func copy(other: MovePose) -> void:
	place = other.place
	feet = other.feet
	surface = other.surface
	direction = other.direction
	is_moving = other.is_moving
	state = other.state
