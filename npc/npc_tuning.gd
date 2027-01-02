class_name NpcTuning
extends Resource
## Values for walking up to an NPC and talking with them.

## How far the player can be from an NPC to talk, in pixels.
@export var reach: float = 96.0
## Seconds without a word after which the NPC gives up on a question.
@export var first_word_wait: float = 10.0
## Seconds of "…" before a written reply.
@export var written_pause: float = 0.5
## Seconds without a question or an answer after which a talk ends while playing together, so
## that nobody keeps the NPC from the others.
@export var silence_limit: float = 60.0
@export var button_size: Vector2 = Vector2(112.0, 48.0)
@export var button_text_size: int = 20
## From the NPC's feet up to the bottom of the Talk button, in pixels.
@export var button_height: float = 92.0
## From the NPC's feet down to the button while the NPC says something, in pixels.
@export var button_gap: float = 12.0
@export var label_text_size: int = 16
