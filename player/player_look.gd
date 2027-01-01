class_name PlayerLook
extends Node2D
## How a player looks: the figure, its shadow and the name over its head. Shows the pose it is
## told, for this device's player and for others. The art has side, front and back views:
## diagonals use the side view, and left is the side view mirrored.

## One entry per 45 degrees, clockwise from east: matches Vector2.angle() with y down.
const WALK_ANIMATIONS: Array[StringName] = [
	&"walk_side", &"walk_side", &"walk_down", &"walk_side",
	&"walk_side", &"walk_side", &"walk_up", &"walk_side",
]
const IDLE_ANIMATIONS: Array[StringName] = [
	&"idle_side", &"idle_side", &"idle_down", &"idle_side",
	&"idle_side", &"idle_side", &"idle_up", &"idle_side",
]
const JUMP_ANIMATIONS: Array[StringName] = [
	&"jump_side", &"jump_side", &"jump_down", &"jump_side",
	&"jump_side", &"jump_side", &"jump_up", &"jump_side",
]
## Frame of the jump animation held while falling off an object.
const FALL_FRAME: int = 4

var _state: JumpMotion.State = JumpMotion.State.GROUND
var _jump_animation_speed: float = 1.0

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var _shadow: Sprite2D = $Shadow
@onready var _name: Label = $NameLabel
@onready var _sprite_ground_y: float = _sprite.position.y
@onready var _shadow_ground_y: float = _shadow.position.y
@onready var _name_ground_y: float = _name.position.y


## Stretches the jump animation to this many seconds.
func set_jump_time(seconds: float) -> void:
	var frames: SpriteFrames = _sprite.sprite_frames
	var length: float = (
		frames.get_frame_count(&"jump_side") / frames.get_animation_speed(&"jump_side")
	)
	_jump_animation_speed = length / seconds


## Empty hides it.
func show_name(player_name: String) -> void:
	_name.text = player_name
	_name.visible = not player_name.is_empty()


## `direction` is one of eight, 0 for east and 2 for south. `feet` and `surface` are heights
## of the feet and of what is below them. `jumped` starts the jump's animation; in the air
## without it, the figure falls.
func show_pose(
	direction: int, is_moving: bool, state: JumpMotion.State, feet: float, surface: float,
	jumped: bool
) -> void:
	_sprite.flip_h = direction >= 3 and direction <= 5
	_sprite.position.y = _sprite_ground_y - feet
	_name.position.y = _name_ground_y - feet
	_shadow.position.y = _shadow_ground_y - surface
	if state != JumpMotion.State.AIR:
		_sprite.play(WALK_ANIMATIONS[direction] if is_moving else IDLE_ANIMATIONS[direction])
	else:
		_animate_air(JUMP_ANIMATIONS[direction], jumped, _state != JumpMotion.State.AIR)
	_state = state


func _animate_air(animation: StringName, jumped: bool, left_surface: bool) -> void:
	if jumped:
		_sprite.play(animation, _jump_animation_speed)
		_sprite.set_frame_and_progress(0, 0.0)
	elif left_surface:
		_sprite.play(animation)
		_sprite.set_frame_and_progress(FALL_FRAME, 0.0)
		_sprite.pause()
	elif _sprite.animation != animation:
		# Turned in the air: carry on from the same moment in the other view.
		var frame: int = _sprite.frame
		var progress: float = _sprite.frame_progress
		var playing: bool = _sprite.is_playing()
		_sprite.play(animation, _jump_animation_speed)
		_sprite.set_frame_and_progress(frame, progress)
		if not playing:
			_sprite.pause()
