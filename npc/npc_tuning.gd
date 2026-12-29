class_name NpcTuning
extends Resource
## Values for walking up to an NPC and talking with them.

## How far the player can be from an NPC to talk, in pixels.
@export var reach: float = 96.0
## Seconds without a word after which the NPC gives up on a question.
@export var first_word_wait: float = 10.0
## Seconds of "…" before a written reply.
@export var written_pause: float = 0.5
@export var button_size: Vector2 = Vector2(112.0, 48.0)
@export var button_text_size: int = 20
## From the NPC's feet up to the bottom of the Talk button, in pixels.
@export var button_height: float = 92.0
@export var label_text_size: int = 16
