class_name InventoryTuning
extends Resource
## Numbers of the bag, the hotbar and the piles. Sizes in game pixels, times in seconds.

@export var bag_slots: int = 16
@export_group("Slots")
@export var slot_size: float = 72.0
@export var icon_size: float = 48.0
@export var slot_gap: float = 8.0
@export var amount_text_size: int = 18
## The strip above the hotbar's slots, and how far beside and above the handle's mark a
## press still counts.
@export var handle_height: float = 24.0
@export var handle_reach: Vector2 = Vector2(160.0, 16.0)
@export_group("Sliding")
## How long the bag slides from closed to open.
@export var slide_time: float = 0.15
## Let go after this part of the way, a dragged bag goes on; before, it goes back.
@export var slide_part: float = 0.25
@export_group("Pressing")
## How long a hotbar slot is held to lock it.
@export var hold_time: float = 0.5
## From this movement on a press is a drag.
@export var drag_start: float = 12.0
@export_group("Telling")
@export var message_time: float = 2.0
@export var shake_time: float = 0.3
@export var shake_width: float = 8.0
@export_group("Piles")
@export var pile_size: float = 32.0
## How many stacks can be dropped on one square, all kinds together.
@export var square_stacks: int = 10
## Between the player's feet circle and an item just dropped.
@export var drop_gap: float = 4.0
## How much further on an item lies that is dropped on others.
@export var drop_shift: float = 6.0
## How long a dropped item flies from the player to its place, and how small it starts.
@export var drop_time: float = 0.25
@export var drop_scale: float = 0.2
