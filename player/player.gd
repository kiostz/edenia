class_name Player
extends CharacterBody2D
## Walks in 8 directions and jumps. The body stays at its ground position: a jump only
## raises the drawing and changes what blocks.

const DIRECTION_STEP: float = TAU / 8.0
## The neighbouring square in each of those directions.
const FRONTS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1),
	Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1),
]
const SOUTH: int = 2
## Ticks after the controls come back in which a jump press doesn't count, besides the
## one they come back in: the key that pressed a menu button is also the jump key.
const JUMP_WAIT: int = 1

@export var tuning: PlayerTuning

var motion: JumpMotion

var _direction: int = SOUTH
## The feet slipped off the front of a low object and the body is not clear of it yet.
var _sliding_off: bool = false
var _is_moving: bool = false
## Height of what is below the feet, where the shadow lies.
var _surface: float = 0.0
var _controls_enabled: bool = true
## Physics tick in which the controls last came back.
var _controls_back_at: int = -JUMP_WAIT - 1

@onready var _look: PlayerLook = $Look
@onready var _surface_check: ShapeCast2D = $SurfaceCheck
@onready var _body_check: ShapeCast2D = $BodyCheck
@onready var _bubble: SpeechBubble = $SpeechBubble
@onready var _feet: CollisionShape2D = $CollisionShape2D
@onready var _feet_radius: float = (_feet.shape as CircleShape2D).radius
@onready var _bubble_ground_y: float = _bubble.position.y


## Index of the direction nearest to `input`: 0 is east, 2 south, 4 west, 6 north.
static func direction_index(input: Vector2) -> int:
	return wrapi(roundi(input.angle() / DIRECTION_STEP), 0, 8)


func _ready() -> void:
	motion = JumpMotion.new(tuning.jump_height, tuning.jump_time)
	_look.set_jump_time(tuning.jump_time)


func _physics_process(delta: float) -> void:
	if not _controls_enabled:
		tick(delta, Vector2.ZERO, false)
		return
	var may_jump: bool = Engine.get_physics_frames() - _controls_back_at > JUMP_WAIT
	tick(
		delta,
		Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down"),
		may_jump and Input.is_action_just_pressed(&"jump")
	)


## One physics tick with the given input. The order matters: a low object blocks again
## only once the body is clear of it, so the player can't end up inside one. Until then
## the player slides off its front.
func tick(delta: float, input: Vector2, jump_pressed: bool) -> void:
	var state_before: JumpMotion.State = motion.state
	var surface: float = 0.0
	var touched: int = 0
	var check: bool = state_before != JumpMotion.State.GROUND or jump_pressed or _sliding_off
	if check:
		surface = _surface_below()
		touched = _layers_touched(_body_check)
	motion.step(delta, jump_pressed, surface)
	_sliding_off = false
	for layer: int in HeightRules.CLIMBABLE:
		var blocking: bool = HeightRules.blocks(HeightRules.CLIMBABLE[layer], motion.feet)
		if blocking and touched & (1 << (layer - 1)):
			blocking = false
			_sliding_off = true
		set_collision_mask_value(layer, blocking)

	_is_moving = not input.is_zero_approx()
	if _is_moving:
		_direction = direction_index(input)
		velocity = Vector2.from_angle(_direction * DIRECTION_STEP) * tuning.walk_speed
	else:
		velocity = Vector2.ZERO
	if _sliding_off:
		velocity.y = tuning.walk_speed
	move_and_slide()

	_bubble.position.y = _bubble_ground_y - motion.feet
	# Looked up again after the move, or the shadow is one tick behind the player.
	_surface = _surface_below() if check else 0.0
	_look.show_pose(
		_direction, _is_moving, motion.state, motion.feet, _surface,
		jump_pressed and state_before != JumpMotion.State.AIR
	)


## The middle of the feet circle on the ground, in the level.
func feet() -> Vector2:
	return _feet.global_position


func feet_radius() -> float:
	return _feet_radius


## How high the feet are above the ground: 0, or the height of what the player stands on.
func feet_height() -> float:
	return motion.feet


## Height of what is below the feet, never above them.
func surface_height() -> float:
	return _surface


func is_moving() -> bool:
	return _is_moving


## One of eight, as `direction_index()` counts them.
func direction() -> int:
	return _direction


func is_in_air() -> bool:
	return motion.state == JumpMotion.State.AIR


## The step to the square the player faces, one of eight.
func front() -> Vector2i:
	return FRONTS[_direction]


## Puts the player somewhere else at once. With the feet above the ground they fall from there.
func put_at(place: Vector2, height: float) -> void:
	position = place
	motion.feet = height
	motion.speed = 0.0
	motion.state = JumpMotion.State.AIR if height > 0.0 else JumpMotion.State.GROUND
	# The next tick looks whether the body is inside a low object.
	_sliding_off = true


## Shows `player_name` over the head. Empty hides it.
func show_name(player_name: String) -> void:
	_look.show_name(player_name)


## Shows `text` in a bubble over the head.
func say(text: String) -> void:
	_bubble.show_message(text)


## Keeps the messages over the head below a strip of `margin` pixels at the top of the
## view.
func set_bubble_top_margin(margin: float) -> void:
	_bubble.top_margin = margin


## Switches the player's own input on or off. While off the player stands still, but a
## jump in the air finishes. Right after they come back, a jump press is still ignored.
func set_controls_enabled(enabled: bool) -> void:
	if enabled and not _controls_enabled:
		_controls_back_at = Engine.get_physics_frames()
	_controls_enabled = enabled


## Height of the highest object under the drawn feet that isn't above them, or 0 for the
## ground.
func _surface_below() -> float:
	var touched: int = _layers_touched(_surface_check)
	var highest: float = 0.0
	for layer: int in HeightRules.CLIMBABLE:
		var height: float = HeightRules.CLIMBABLE[layer]
		if touched & (1 << (layer - 1)) and height <= motion.feet:
			highest = maxf(highest, height)
	return highest


## The physics layers of every object `check` overlaps right now, as a bit mask.
func _layers_touched(check: ShapeCast2D) -> int:
	var layers: int = 0
	check.force_shapecast_update()
	for index: int in check.get_collision_count():
		layers |= PhysicsServer2D.body_get_collision_layer(check.get_collider_rid(index))
	return layers
