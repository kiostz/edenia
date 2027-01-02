class_name ChatTuning
extends Resource
## Values for chat messages and the bubble over a player's head.

## Most characters in one message.
@export var max_length: int = 80
## Most messages over one head at once. One more pushes out the oldest.
@export var bubble_count: int = 3
## Seconds a bubble shows at full strength.
@export var bubble_time: float = 5.0
## Seconds it then takes to fade out.
@export var bubble_fade: float = 0.5
## Widest bubble in pixels, margins included. Longer text wraps.
@export var bubble_max_width: float = 240.0
@export var bubble_text_size: int = 20
## How far outside the screen a head can be, in pixels, for its bubble to stay at the edge.
## Further away it doesn't show.
@export var edge_reach: float = 128.0
## Most messages kept in the panel. One more removes the oldest.
@export var panel_messages: int = 100
@export var panel_text_size: int = 20
