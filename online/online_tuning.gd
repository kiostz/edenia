class_name OnlineTuning
extends Resource
## Numbers of playing together.

## Raise it with every change to what is sent: only equal versions can play together.
@export var version: int = 3
## Address of the introducer. Empty until it is online.
@export var introducer: String = ""
## The host included.
@export var most_players: int = 16
@export var places_per_second: int = 20
## Seconds that the other players are drawn late, so that they glide between known places.
@export var draw_delay: float = 0.1
## Seconds until a direct link that doesn't come about counts as failed.
@export var link_limit: float = 15.0
## Seconds until the introducer counts as silent.
@export var introducer_limit: float = 10.0
## Seconds between two tries to reach the introducer again.
@export var introducer_retry: float = 5.0
## Seconds of silence after which a player counts as gone.
@export var silence_limit: float = 10.0
## Seconds a newcomer has to say who they are.
@export var hello_limit: float = 5.0

@export_group("The shared map")
## The most bytes of one piece of the map for a newcomer.
@export var map_piece: int = 16384
## The most asks in one message.
@export var most_asks: int = 32

@export_group("Talking")
## Seconds between two messages or questions of one player.
@export var line_pace: float = 1.0
## The most of them that wait for their time. More are dropped.
@export var most_lines_waiting: int = 5
## How often a growing answer is sent, at most.
@export var answers_per_second: int = 10

@export_group("The host's check of a step")
## How much faster than the rules of walking a visitor may be, as a part: places are rounded.
@export var speed_slack: float = 0.05
## The most pixels one step may have. Late packets arrive together.
@export var longest_step: float = 72.0
## Seconds in the air beyond the longest jump.
@export var air_slack: float = 0.3
## Seconds that someone may go on standing where a block was broken under them: they hear of it
## later.
@export var gone_block_time: float = 1.0
