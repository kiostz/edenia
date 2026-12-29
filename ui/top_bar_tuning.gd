class_name TopBarTuning
extends Resource
## Values for the bar across the top of the screen.

@export var bar_height: float = 40.0
## Pixels of movement from which a press is a drag instead of a tap.
@export var drag_start: float = 12.0
## Panel height at the first tap, before the player has chosen one.
@export var first_height: float = 180.0
## Lower heights (less than a line of text) are not remembered for the next tap.
@export var least_remembered: float = 40.0
