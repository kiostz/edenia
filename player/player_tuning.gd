class_name PlayerTuning
extends Resource
## Movement values for the player.

## Walking speed in pixels per second.
@export var walk_speed: float = 120.0
## Highest point of a jump in pixels. Must stay above the tallest climbable object
## (`HeightRules.CLIMBABLE`), or it can't be jumped onto.
@export var jump_height: float = 32.0
## Seconds from take-off until the feet are back at the same height.
@export var jump_time: float = 0.55
