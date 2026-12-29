class_name TouchTuning
extends Resource
## Sizes and places of the touch controls, in game pixels at the size 100%.

## Across the joystick's ring, and across the tip inside it.
@export var joystick_size: float = 69.0
@export var tip_size: float = 50.0
## Across the jump button, as its picture.
@export var jump_size: float = 96.0
## From the jump button to the right and bottom edge of the screen.
@export var edge_gap: float = 48.0
## At least this much between the jump button and a notch or the phone's home line.
@export var notch_gap: float = 16.0
## Top of the area where a thumb starts the joystick, from the top of the view.
@export var area_top: float = 447.0
## What stays free to the right of that area.
@export var area_free_right: float = 731.0
