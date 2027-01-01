class_name StepCheck
extends RefCounted
## The host's check of one visitor's steps: no faster than walking and jumping allow, and
## not into anything solid. A step that fails changes nothing, so the visitor can be put back
## to `last`. Call `judge()` in the physics step only.

## The player's body and drawn feet, as in the player's scene.
const BODY_RADIUS: float = 12.0
const BODY_AT: Vector2 = Vector2(0.0, -8.0)
const FEET_SIZE: Vector2 = Vector2(24.0, 4.0)
const FEET_AT: Vector2 = Vector2(0.0, 2.0)
## Rounding, and the gap that Godot's own movement keeps or overlaps.
const LOOSE: float = 1.5
## Of the feet. The player notices only in the next tick that they are off an object.
const FEET_LOOSE: float = 4.0
## Of a height, for rounding.
const HEIGHT_LOOSE: float = 0.5
const TALL: int = 1
const MOST_FOUND: int = 8
## Physics frames until a tile that was set blocks.
const PHYSICS_LATE: int = 3

## The last place that was good.
var last: MovePose = MovePose.new()

var _tuning: OnlineTuning
var _player: PlayerTuning
var _space: PhysicsDirectSpaceState2D
var _body: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
var _feet: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
## The body, also where it only touches.
var _touch: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
## Pixels that the next step may have.
var _allowance: float
var _air_time: float = 0.0
var _longest_air: float
## Pixels a second, up or down, at the end of the deepest fall.
var _fastest_fall: float
## Height the last jump or fall started from.
var _stood_at: float = 0.0
## Seconds left in which they may stand on a block that is gone.
var _gone_block: float = 0.0
## The base and the height of a block that the physics may not know yet, and until which physics
## frame that can be.
var _new_base: Array[Rect2] = []
var _new_height: PackedFloat32Array = PackedFloat32Array()
var _new_until: int = 0
## The low objects the visitor is sliding off, by physics layer.
var _sliding_off: int = 0
var _low: int = 0


## `ignored` are bodies that don't stop a visitor, such as the host's own player.
func _init(
	tuning: OnlineTuning, player: PlayerTuning, space: PhysicsDirectSpaceState2D,
	ignored: Array[RID]
) -> void:
	_tuning = tuning
	_player = player
	_space = space
	_allowance = tuning.longest_step
	var highest: float = 0.0
	for layer: int in HeightRules.CLIMBABLE:
		_low |= 1 << (layer - 1)
		highest = maxf(highest, HeightRules.CLIMBABLE[layer])
	# Up, and down again past the height it started from to the ground.
	var fall: float = sqrt((player.jump_height + highest) / player.jump_height)
	_longest_air = player.jump_time / 2.0 * (1.0 + fall) + tuning.air_slack
	_fastest_fall = 4.0 * player.jump_height / player.jump_time * fall
	var circle: CircleShape2D = CircleShape2D.new()
	circle.radius = BODY_RADIUS - LOOSE
	_body.shape = circle
	_body.exclude = ignored
	var larger: CircleShape2D = CircleShape2D.new()
	larger.radius = BODY_RADIUS + LOOSE
	_touch.shape = larger
	_touch.exclude = ignored
	var line: RectangleShape2D = RectangleShape2D.new()
	line.size = FEET_SIZE + Vector2.ONE * FEET_LOOSE * 2.0
	_feet.shape = line
	_feet.exclude = ignored


## The visitor stands at `pose` now, whatever was before.
func start(pose: MovePose) -> void:
	last.copy(pose)
	_allowance = _tuning.longest_step
	_air_time = 0.0
	_stood_at = pose.feet
	_sliding_off = _blocking(pose.feet) & _layers_in(_body, pose.place + BODY_AT, _low)


## A block was taken off the map. They may have stood on it.
func block_gone() -> void:
	if last.state == JumpMotion.State.STANDING:
		_gone_block = _tuning.gone_block_time


## A block was put on the map.
func block_came(base: Rect2, height: float) -> void:
	_forget_new()
	_new_base.append(base)
	_new_height.append(height)
	_new_until = Engine.get_physics_frames() + PHYSICS_LATE


## Whether the visitor can be at `pose`, `elapsed` seconds after the last call by the host's
## clock and `sent` seconds by the numbers of the packets. If so, it becomes `last`.
func judge(pose: MovePose, elapsed: float, sent: float) -> bool:
	_gone_block = maxf(0.0, _gone_block - elapsed)
	if _is_in_new_block(pose):
		return false
	var inside: int = _layers_in(_body, pose.place + BODY_AT, _low)
	var sliding_off: int = _sliding_off
	if pose.state == JumpMotion.State.AIR or last.state == JumpMotion.State.AIR:
		# In the air the player slides off every low object that the body touches.
		sliding_off |= _layers_in(_touch, last.place + BODY_AT, _low)
	# A slide goes downwards on top of walking.
	var speed: float = _player.walk_speed * (sqrt(2.0) if inside | sliding_off else 1.0)
	_allowance = minf(
		_allowance + speed * (1.0 + _tuning.speed_slack) * elapsed, _tuning.longest_step
	)
	var length: float = last.place.distance_to(pose.place)
	if length > _allowance:
		return false
	var climb: float = _fastest_fall * sent + HEIGHT_LOOSE
	if absf(pose.feet - last.feet) > climb:
		return false
	var stood_at: float = _stood_at
	var air_time: float = 0.0
	if pose.state == JumpMotion.State.AIR:
		air_time = _air_time + sent
		var landed_at: float = _landing_between(pose, climb)
		if landed_at >= 0.0:
			stood_at = landed_at
			air_time = sent
	else:
		stood_at = pose.feet
	if not _is_height_possible(pose, stood_at, air_time):
		return false
	if not _is_way_free(pose, _blocking(maxf(pose.feet, last.feet)) & ~sliding_off):
		return false
	_allowance -= length
	_air_time = air_time
	_stood_at = stood_at
	_sliding_off = _blocking(pose.feet) & inside
	last.copy(pose)
	return true


func _is_in_new_block(pose: MovePose) -> bool:
	_forget_new()
	var feet: Vector2 = pose.place + BODY_AT
	for index: int in _new_base.size():
		var base: Rect2 = _new_base[index]
		var is_over: bool = _new_height[index] < HeightRules.CLIMB_LIMIT and pose.feet >= _new_height[index]
		if not is_over and feet.distance_to(feet.clamp(base.position, base.end)) < BODY_RADIUS - LOOSE:
			return true
	return false


func _forget_new() -> void:
	if Engine.get_physics_frames() > _new_until:
		_new_base.clear()
		_new_height.clear()


## Where the visitor may have landed and jumped again since `last`, or -1. Both can happen
## between two packets, and then no packet shows the landing. `climb` is how far the feet can
## have gone up and down.
func _landing_between(pose: MovePose, climb: float) -> float:
	var way: float = last.feet + pose.feet
	var under: int = _layers_in(_feet, pose.place + FEET_AT, _low)
	for layer: int in HeightRules.CLIMBABLE:
		var height: float = HeightRules.CLIMBABLE[layer]
		if under & (1 << (layer - 1)) and height <= last.feet + HEIGHT_LOOSE:
			if way - 2.0 * height <= climb:
				return height
	return 0.0 if way <= climb else -1.0


func _is_height_possible(pose: MovePose, stood_at: float, air_time: float) -> bool:
	match pose.state:
		JumpMotion.State.GROUND:
			return pose.feet == 0.0
		JumpMotion.State.STANDING:
			var under: int = _layers_in(_feet, pose.place + FEET_AT, _low)
			for layer: int in HeightRules.CLIMBABLE:
				if HeightRules.CLIMBABLE[layer] == pose.feet and under & (1 << (layer - 1)):
					return true
			return _gone_block > 0.0 and pose.feet == last.feet
	return (
		pose.feet <= stood_at + _player.jump_height + HEIGHT_LOOSE and air_time <= _longest_air
	)


## The layers of low objects that stop a player whose feet are at `feet`.
func _blocking(feet: float) -> int:
	var layers: int = 0
	for layer: int in HeightRules.CLIMBABLE:
		if HeightRules.blocks(HeightRules.CLIMBABLE[layer], feet):
			layers |= 1 << (layer - 1)
	return layers


## The way isn't always straight: after a lost packet it may go around a corner.
func _is_way_free(pose: MovePose, low: int) -> bool:
	var mask: int = TALL | low
	var step: Vector2 = pose.place - last.place
	return (
		_is_free(last.place, step, mask)
		or _is_free(last.place, Vector2(step.x, 0.0), mask)
		and _is_free(last.place + Vector2(step.x, 0.0), Vector2(0.0, step.y), mask)
		or _is_free(last.place, Vector2(0.0, step.y), mask)
		and _is_free(last.place + Vector2(0.0, step.y), Vector2(step.x, 0.0), mask)
	)


func _is_free(from: Vector2, step: Vector2, mask: int) -> bool:
	_body.collision_mask = mask
	_body.transform = Transform2D(0.0, from + step + BODY_AT)
	_body.motion = Vector2.ZERO
	if not _space.intersect_shape(_body, 1).is_empty():
		return false
	_body.transform = Transform2D(0.0, from + BODY_AT)
	_body.motion = step
	return _space.cast_motion(_body)[1] >= 1.0


## The physics layers among `mask` that the shape overlaps at `at`.
func _layers_in(query: PhysicsShapeQueryParameters2D, at: Vector2, mask: int) -> int:
	query.collision_mask = mask
	query.transform = Transform2D(0.0, at)
	query.motion = Vector2.ZERO
	var layers: int = 0
	for found: Dictionary in _space.intersect_shape(query, MOST_FOUND):
		var body: RID = found["rid"]
		layers |= PhysicsServer2D.body_get_collision_layer(body)
	return layers & mask
