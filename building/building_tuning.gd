class_name BuildingTuning
extends Resource
## Numbers of breaking and placing. How hard a block is stands in its own item file.

## How many squares away the player can hit and place, in each direction.
@export var reach: int = 3
@export var hits_per_second: float = 4.0
## How much of a block's hardness one hit takes.
@export var strength: int = 1
## Seconds after the last hit until a damaged block is whole again.
@export var heal_time: float = 8.0
## Puffs of smoke from a hit, and from the hit that breaks the block.
@export var hit_puffs: int = 5
@export var break_puffs: int = 14
## Seconds a puff lasts.
@export var puff_time: float = 0.45
## In decibels: 0 is as loud as the file.
@export var punch_volume: float = -6.0
## How much higher or lower a punch may sound, as a part of its pitch.
@export var punch_pitch: float = 0.06
## How solid the picture under the mouse is, from 0 to 1.
@export var preview_alpha: float = 0.5

@export_group("Other players")
## Early hits of one player that the host keeps until they are due.
@export var kept_hits: int = 2
## In game pixels: from there on their punches are silent.
@export var far_punch_reach: float = 1500.0
## How many of their punches can be heard at once.
@export var far_punches: int = 8
