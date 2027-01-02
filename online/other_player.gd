class_name OtherPlayer
extends Node2D
## Another player in the level: a figure with a name. It has no body, so players walk through
## each other.

## Less than this, in pixels, is no jump.
const LEAST_RISE: float = 0.5

@export var tuning: PlayerTuning

var _feet: float = 0.0
var _is_rising: bool = false

@onready var _look: PlayerLook = $Look
@onready var _bubble: SpeechBubble = $SpeechBubble
@onready var _bubble_ground_y: float = _bubble.position.y


func _ready() -> void:
	_look.set_jump_time(tuning.jump_time)


func show_name(player_name: String) -> void:
	_look.show_name(player_name)


func say(text: String) -> void:
	_bubble.show_message(text)


func hush() -> void:
	_bubble.hush()


## Keeps the bubble below a strip of `margin` pixels at the top of the view.
func set_bubble_top_margin(margin: float) -> void:
	_bubble.top_margin = margin


func show_pose(pose: MovePose) -> void:
	position = pose.place
	_bubble.position.y = _bubble_ground_y - pose.feet
	# Nobody sends that a jump began; it shows in the feet.
	var is_rising: bool = _is_rising
	if absf(pose.feet - _feet) > LEAST_RISE:
		is_rising = pose.feet > _feet
		_feet = pose.feet
	if pose.state != JumpMotion.State.AIR:
		is_rising = false
	_look.show_pose(
		pose.direction, pose.is_moving, pose.state, pose.feet, pose.surface,
		is_rising and not _is_rising
	)
	_is_rising = is_rising
