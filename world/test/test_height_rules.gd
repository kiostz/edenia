extends Node2D
## Automatic checks of the height rules, the jump maths, the tile data and the real
## player on the real test map. A wrong result is a push_error(), which `smoke` catches.

const TILE_SET: TileSet = preload("res://world/some_tiles.tres")
const TUNING: PlayerTuning = preload("res://player/player_tuning.tres")
const TICK: float = 1.0 / 60.0
const SQUARE: float = 64.0
const STOOL: float = 12.0
const TABLE: float = 24.0
## Tiles in the tile set, larger objects counted once.
const TILES: int = 293
## Physics ticks to wait until the map's shapes are in the physics world.
const SETTLE_TICKS: int = 2

var _ticks: int = 0
var _checks: int = 0
var _finished: bool = false

@onready var _map: Node2D = $TestplaySmallMap
@onready var _player: Player = $TestplaySmallMap/Sorted/Player


func _ready() -> void:
	# Headless frames can run faster than physics ticks; keep them one to one.
	Engine.max_fps = Engine.physics_ticks_per_second
	_player.set_physics_process(false)
	_check_blocks()
	_check_jump_from_ground()
	_check_landing()
	_check_step_off()
	_check_step_down()
	_check_tile_data()
	_check_player_masks()


func _physics_process(_delta: float) -> void:
	_ticks += 1
	if _ticks <= SETTLE_TICKS:
		return
	set_physics_process(false)
	_check_walk_into_table()
	_check_pass_over_same_tick()
	_check_stand_in_middle()
	_check_tall_blocks_at_any_height()
	_check_land_on_each_low_object()
	_check_drawn_behind()
	_check_feet_and_shadow_on_top()
	_check_step_off_each_side()
	_check_table_to_stool()
	_check_jump_in_place_beside_wall()
	_check_table_beside_wall()
	_check_map_edge()
	_finished = true
	print("height rules: %d checks done" % _checks)


func _exit_tree() -> void:
	if not _finished:
		push_error("height rules: the checks did not finish")


func _expect(passed: bool, what: String) -> void:
	_checks += 1
	if not passed:
		push_error("height rules: " + what)


# Rules and maths


func _check_blocks() -> void:
	_expect(not HeightRules.blocks(0.0, 0.0), "height 0 never blocks")
	for mark: String in ["water", "pit"]:
		for feet: float in [0.0, 32.0, 56.0, 100.0]:
			_expect(HeightRules.blocks(0.0, feet, mark), "%s blocks at %s" % [mark, feet])
	_expect(not HeightRules.blocks(0.0, 0.0, ""), "height 0 with an empty mark never blocks")
	for height: float in [STOOL, 16.0, 20.0, TABLE]:
		_expect(HeightRules.blocks(height, 0.0), "height %s blocks at 0" % height)
		_expect(HeightRules.blocks(height, height - 0.1), "height %s blocks just below" % height)
		_expect(not HeightRules.blocks(height, height), "height %s lets through at its top" % height)
	_expect(not HeightRules.blocks(31.9, 31.9), "just under half a square can be climbed")
	for height: float in [32.0, 48.0, 64.0]:
		for feet: float in [0.0, 32.0, 56.0, 100.0]:
			_expect(HeightRules.blocks(height, feet), "height %s blocks at %s" % [height, feet])
	_expect(TUNING.jump_height == 32.0, "a jump is half a square high")
	for layer: int in HeightRules.CLIMBABLE:
		var height: float = HeightRules.CLIMBABLE[layer]
		_expect(height < HeightRules.CLIMB_LIMIT, "climbable %s is under the limit" % height)
		_expect(height < TUNING.jump_height - 1.5, "a jump reaches %s" % height)


func _new_motion() -> JumpMotion:
	return JumpMotion.new(TUNING.jump_height, TUNING.jump_time)


func _check_jump_from_ground() -> void:
	for rate: int in [60, 30]:
		var delta: float = 1.0 / rate
		var motion: JumpMotion = _new_motion()
		var peak: float = 0.0
		var ticks: int = 0
		motion.step(delta, true, 0.0)
		ticks += 1
		while motion.state == JumpMotion.State.AIR and ticks < 200:
			peak = maxf(peak, motion.feet)
			# Pressing again in the air must change nothing.
			motion.step(delta, true, 0.0)
			ticks += 1
		_expect(peak <= TUNING.jump_height + 0.001, "peak %s at %d ticks is too high" % [peak, rate])
		_expect(peak >= TUNING.jump_height - 1.5, "peak %s at %d ticks is too low" % [peak, rate])
		_expect(
			absf(ticks * delta - TUNING.jump_time) <= delta + 0.001,
			"air time %s at %d ticks" % [ticks * delta, rate]
		)
		_expect(
			motion.state == JumpMotion.State.GROUND and motion.feet == 0.0,
			"a jump ends on the ground at 0"
		)


func _check_landing() -> void:
	for top: float in [STOOL, TABLE]:
		var motion: JumpMotion = _new_motion()
		motion.step(TICK, true, 0.0)
		var rose_past: bool = false
		while motion.state == JumpMotion.State.AIR and motion.speed > 0.0:
			motion.step(TICK, false, top if motion.feet >= top else 0.0)
			rose_past = rose_past or motion.feet > top
		_expect(rose_past and motion.state == JumpMotion.State.AIR, "rising past %s stays in the air" % top)
		_run_until_down(motion, top)
		_expect(motion.state == JumpMotion.State.STANDING, "falling onto %s stands" % top)
		_expect(motion.feet == top, "stands at exactly %s" % top)

		motion.step(TICK, true, top)
		var peak: float = 0.0
		while motion.state == JumpMotion.State.AIR:
			peak = maxf(peak, motion.feet)
			motion.step(TICK, false, 0.0)
		var highest: float = top + TUNING.jump_height
		_expect(
			peak <= highest + 0.001 and peak >= highest - 1.5,
			"a jump from %s peaks at %s, got %s" % [top, highest, peak]
		)
		_expect(motion.feet == 0.0, "with nothing under the feet it falls to 0")

	# `next` exactly at the top: one tick of falling brings 32 to 24.
	var exact: JumpMotion = _new_motion()
	exact.state = JumpMotion.State.AIR
	exact.feet = 32.0
	exact.gravity = 16.0
	exact.step(1.0, false, TABLE)
	_expect(exact.feet == TABLE and exact.state == JumpMotion.State.STANDING, "next exactly 24 stands")


func _check_step_off() -> void:
	for top: float in [STOOL, TABLE]:
		var motion: JumpMotion = _standing_motion(top)
		motion.step(TICK, false, top)
		_expect(motion.state == JumpMotion.State.STANDING, "stays standing on %s" % top)
		motion.step(TICK, false, 0.0)
		_expect(motion.state == JumpMotion.State.AIR, "stepping off %s goes to the air" % top)
		_expect(motion.speed <= 0.0 and motion.feet < top, "stepping off has no upward speed")
		var ticks: int = 1 + _run_until_down(motion, 0.0)
		_expect(motion.state == JumpMotion.State.GROUND, "stepping off ends on the ground")
		var expected: float = sqrt(2.0 * top / motion.gravity)
		_expect(absf(ticks * TICK - expected) <= TICK + 0.001, "falling from %s took %d ticks" % [top, ticks])


## From a table straight onto a lower object beside it.
func _check_step_down() -> void:
	var motion: JumpMotion = _standing_motion(TABLE)
	motion.step(TICK, false, STOOL)
	_expect(motion.state == JumpMotion.State.AIR, "a lower object under the feet: falls")
	_run_until_down(motion, STOOL)
	_expect(
		motion.state == JumpMotion.State.STANDING and motion.feet == STOOL, "steps down onto the lower object"
	)


func _standing_motion(top: float) -> JumpMotion:
	var motion: JumpMotion = _new_motion()
	motion.state = JumpMotion.State.STANDING
	motion.feet = top
	return motion


func _run_until_down(motion: JumpMotion, surface: float) -> int:
	var ticks: int = 0
	while motion.state == JumpMotion.State.AIR and ticks < 200:
		motion.step(TICK, false, surface)
		ticks += 1
	return ticks


# Tile data


## Every tile and alternative has one shape, on the physics layer that matches its height
## or mark; ground and decorations have none.
func _check_tile_data() -> void:
	var source: TileSetAtlasSource = TILE_SET.get_source(0) as TileSetAtlasSource
	_expect(source.get_tiles_count() == TILES, "expected %d tiles, got %d" % [TILES, source.get_tiles_count()])
	_expect(
		TILE_SET.get_physics_layers_count() == 1 + HeightRules.CLIMBABLE.size(),
		"one physics layer for tall objects and one for each climbable height"
	)
	for layer: int in TILE_SET.get_physics_layers_count():
		_expect(
			TILE_SET.get_physics_layer_collision_layer(layer) == 1 << layer, "layer %d number" % (layer + 1)
		)
	for index: int in source.get_tiles_count():
		var tile: Vector2i = source.get_tile_id(index)
		for alternative: int in source.get_alternative_tiles_count(tile):
			_check_tile(tile, source.get_tile_data(tile, source.get_alternative_tile_id(tile, alternative)))


func _check_tile(tile: Vector2i, data: TileData) -> void:
	var height: float = data.get_custom_data("height")
	var mark: String = data.get_custom_data("mark")
	# The physics layer the shape belongs on; 0 for none.
	var belongs: int = 0
	if mark != "":
		_expect(mark in ["water", "pit"] and height == 0.0, "tile %s: mark %s, height %s" % [tile, mark, height])
		belongs = 1
	elif height >= HeightRules.CLIMB_LIMIT:
		belongs = 1
	elif height != 0.0:
		for number: int in HeightRules.CLIMBABLE:
			if HeightRules.CLIMBABLE[number] == height:
				belongs = number
		_expect(belongs > 0, "tile %s: no layer for height %s" % [tile, height])
	for layer: int in TILE_SET.get_physics_layers_count():
		_expect(
			data.get_collision_polygons_count(layer) == (1 if belongs == layer + 1 else 0),
			"tile %s, height %s: wrong shapes on layer %d" % [tile, height, layer + 1]
		)


func _check_player_masks() -> void:
	var surface: ShapeCast2D = _player.get_node("SurfaceCheck")
	var body: ShapeCast2D = _player.get_node("BodyCheck")
	for number: int in HeightRules.CLIMBABLE:
		var bit: int = 1 << (number - 1)
		_expect(
			_player.collision_mask & bit and surface.collision_mask & bit and body.collision_mask & bit,
			"the player misses layer %d" % number
		)


# The real player on the real map. Positions are where the feet circle's centre goes,
# in squares; the circle has radius 12 and sits 8 above the player's origin.


func _place(square: Vector2, feet: float = 0.0) -> void:
	_player.global_position = _map.global_position + square * SQUARE + Vector2(0.0, 8.0)
	_player.motion.feet = feet
	_player.motion.speed = 0.0
	_player.motion.state = JumpMotion.State.AIR if feet > 0.0 else JumpMotion.State.GROUND


func _circle() -> Vector2:
	return (_player.global_position - _map.global_position - Vector2(0.0, 8.0)) / SQUARE


func _walk(direction: Vector2, ticks: int) -> void:
	for i: int in ticks:
		_player.tick(TICK, direction, false)


func _jump(direction: Vector2) -> void:
	_player.tick(TICK, direction, true)
	var ticks: int = 0
	while _player.motion.state == JumpMotion.State.AIR and ticks < 100:
		_player.tick(TICK, direction, false)
		ticks += 1


## Jumps towards `direction` and lets go above the row `middle`: holding on would carry
## the player right over a stool.
func _jump_onto(direction: Vector2, middle: float) -> void:
	_player.tick(TICK, direction, true)
	while _player.motion.state == JumpMotion.State.AIR:
		var there: bool = (middle - _circle().y) * direction.y <= 0.0
		_player.tick(TICK, Vector2.ZERO if there else direction, false)


## Drops the player onto the low object at `square`.
func _stand_on(square: Vector2) -> void:
	_place(square, 30.0)
	_walk(Vector2.ZERO, 15)


func _check_walk_into_table() -> void:
	_place(Vector2(9.5, 4.6))
	_walk(Vector2.UP, 60)
	# Table base bottom is 16 of 16 sheet pixels down; the circle is 12 of 64 pixels.
	var expected: float = 4.0 + 12.0 / 64.0
	_expect(absf(_circle().y - expected) < 0.02, "walking into a table stopped at %s" % _circle())


func _check_pass_over_same_tick() -> void:
	_place(Vector2(9.5, 4.6))
	_walk(Vector2.UP, 60)
	var before: float = _player.global_position.y
	_player.motion.state = JumpMotion.State.AIR
	_player.motion.feet = 30.0
	_player.tick(TICK, Vector2.UP, false)
	var moved: float = before - _player.global_position.y
	_expect(
		absf(moved - TUNING.walk_speed * TICK) < 0.01,
		"the base still blocked in the tick it was turned off, moved %s" % moved
	)
	_place(Vector2(9.5, 4.6), 0.0)
	_walk(Vector2.UP, 60)
	_expect(_circle().y > 4.0, "the base blocks again once the feet are low")


func _check_stand_in_middle() -> void:
	for square: Vector2 in [Vector2(6.5, 7.75), Vector2(5.5, 7.75), Vector2(7.5, 7.75)]:
		_stand_on(square)
		_expect(
			_player.motion.state == JumpMotion.State.STANDING and _player.motion.feet == TABLE,
			"not standing on the long table at %s" % square
		)


func _check_tall_blocks_at_any_height() -> void:
	for feet: float in [0.0, 32.0, 56.0]:
		# Wall from the right side and from below, fence from below, above and its ends.
		_expect(_blocked(Vector2(11.4, 3.5), Vector2.LEFT, feet), "wall side at %s" % feet)
		_expect(_blocked(Vector2(10.5, 4.4), Vector2.UP, feet), "wall below at %s" % feet)
		_expect(_blocked(Vector2(11.5, 8.3), Vector2.UP, feet), "fence below at %s" % feet)
		_expect(_blocked(Vector2(11.5, 6.9), Vector2.DOWN, feet), "fence above at %s" % feet)
		_expect(_blocked(Vector2(9.9, 7.8), Vector2.RIGHT, feet), "fence left end at %s" % feet)
		_expect(_blocked(Vector2(13.1, 7.8), Vector2.LEFT, feet), "fence right end at %s" % feet)
		_expect(_blocked(Vector2(3.5, 4.4), Vector2.UP, feet), "sign at %s" % feet)
		_expect(_blocked(Vector2(5.5, 4.3), Vector2.UP, feet), "mailpost at %s" % feet)
		# The joint between two fence tiles.
		_expect(_blocked(Vector2(11.0, 8.3), Vector2.UP, feet), "fence joint at %s" % feet)


## Walks for a second with the feet held at `feet`; free walking would cover 120 pixels.
func _blocked(square: Vector2, direction: Vector2, feet: float) -> bool:
	_place(square, feet)
	for i: int in 60:
		_player.motion.feet = feet
		_player.motion.speed = 0.0
		_player.motion.state = JumpMotion.State.AIR if feet > 0.0 else JumpMotion.State.GROUND
		_player.tick(TICK, direction, false)
	return _circle().distance_to(square) * SQUARE < 40.0


func _check_land_on_each_low_object() -> void:
	var fronts: Dictionary[Vector2, float] = {
		Vector2(7.5, 3.0): STOOL,
		Vector2(9.5, 3.0): TABLE,
		Vector2(13.5, 3.0): TABLE,
		Vector2(15.5, 3.0): STOOL,
		Vector2(6.5, 7.0): TABLE,
	}
	for object: Vector2 in fronts:
		# From in front and from behind, walking into the object first, as a player would.
		for side: Vector2 in [Vector2.UP, Vector2.DOWN]:
			_place(object + Vector2(0.0, 1.5 if side == Vector2.UP else -0.5))
			_walk(side, 60)
			_expect(_player.motion.feet == 0.0, "%s: on foot the player stays down" % object)
			_jump_onto(side, object.y + 0.7)
			_expect(
				_player.motion.state == JumpMotion.State.STANDING and _player.motion.feet == fronts[object],
				"%s: a jump %s does not land on it" % [object, side]
			)
	for tall: Vector2 in [Vector2(3.5, 3.0), Vector2(5.5, 3.0)]:
		_place(tall + Vector2(0.0, 1.5))
		_walk(Vector2.UP, 60)
		_jump(Vector2.UP)
		_expect(_player.motion.state == JumpMotion.State.GROUND, "%s: too tall to stand on" % tall)


## Right behind an object on the ground, the player is above its sort line; standing on
## the back edge of a low one, below it.
func _check_drawn_behind() -> void:
	var objects: TileMapLayer = $TestplaySmallMap/Sorted/Objects
	for cell: Vector2i in objects.get_used_cells():
		if cell == Vector2i(10, 3):
			continue  # the lower wall tile: nobody fits behind it
		var data: TileData = objects.get_cell_tile_data(cell)
		var line: float = (cell.y + 0.5) * SQUARE + data.y_sort_origin * 4.0
		_place(Vector2(cell.x + 0.5, cell.y - 0.9))
		_walk(Vector2.DOWN, 60)
		# Tapping creeps closer than holding, and a near tie is drawn in front: keep a gap.
		for tap: int in 60:
			_walk(Vector2.DOWN, 1)
			_walk(Vector2.ZERO, 1)
		_expect(
			_player.position.y < line - 0.5,
			"drawn in front while behind %s, %s past the line" % [cell, _player.position.y - line]
		)
		if data.get_custom_data("height") < HeightRules.CLIMB_LIMIT:
			_player.tick(TICK, Vector2.DOWN, true)
			while _player.motion.state == JumpMotion.State.AIR:
				_player.tick(TICK, Vector2.DOWN if _player.position.y <= line else Vector2.ZERO, false)
			_expect(_player.motion.state == JumpMotion.State.STANDING, "no landing at the back of %s" % cell)
			_expect(_player.position.y > line, "drawn behind while standing on %s" % cell)


## Short and long hops at a low object from in front and behind. In every tick the shadow
## is on the object's top exactly when the drawn feet are over its base, and nobody ends
## up standing on, or stuck inside, its front.
func _check_feet_and_shadow_on_top() -> void:
	var shadow: Node2D = _player.get_node("Look/Shadow")
	var rest: float = shadow.position.y
	# Column, height, and the base's back and front edge in pixels from the map's top.
	var objects: Array[Array] = [
		[6.5, TABLE, 7.0 * SQUARE + 31.0, 8.0 * SQUARE],
		[7.5, STOOL, 3.0 * SQUARE + 39.0, 3.0 * SQUARE + 60.0],
	]
	for object: Array in objects:
		var back: float = object[2]
		var front: float = object[3]
		for side: Vector2 in [Vector2.UP, Vector2.DOWN]:
			for held: int in range(0, 34, 3):
				_place(Vector2(object[0], (front / SQUARE + 0.6) if side == Vector2.UP else (back / SQUARE - 0.6)))
				_walk(side, 40)
				for i: int in 60:
					_player.tick(TICK, side if i < held else Vector2.ZERO, i == 0)
					var y: float = _player.position.y
					var over: bool = y + 4.0 > back + 0.1 and y < front - 0.1
					var clear: bool = y + 4.0 < back - 0.1 or y > front + 0.1
					var raised: bool = shadow.position.y < rest - 1.0
					var hop: String = "%s high, %s held %d, tick %d" % [object[1], side, held, i]
					if _player.motion.feet >= object[1] and over:
						_expect(raised, "shadow under the object: " + hop)
					elif clear:
						_expect(not raised, "shadow in front of the object: " + hop)
				var end: float = _player.position.y
				if _player.motion.state == JumpMotion.State.STANDING:
					_expect(end <= front + 0.1, "stands on the front of %s, held %d" % [object[1], held])
				else:
					_expect(
						end >= front + 19.9 or end <= back - 3.9,
						"stuck inside %s, held %d" % [object[1], held]
					)


func _check_step_off_each_side() -> void:
	for direction: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		_stand_on(Vector2(13.5, 3.75))
		_expect(_player.motion.state == JumpMotion.State.STANDING, "not standing on the table")
		_walk(direction, 40)
		_expect(_player.motion.state == JumpMotion.State.GROUND, "no drop walking %s" % direction)
		var before: Vector2 = _player.global_position
		_walk(direction, 5)
		_expect(_player.global_position.distance_to(before) > 9.0, "stuck walking %s" % direction)


func _check_table_to_stool() -> void:
	_stand_on(Vector2(13.5, 3.75))
	# Walk to the right edge and jump while still standing.
	while _circle().x < 13.0 + 15.0 / 16.0 + 8.0 / 64.0:
		_walk(Vector2.RIGHT, 1)
	_expect(_player.motion.state == JumpMotion.State.STANDING, "left the table before the jump")
	_jump(Vector2.RIGHT)
	_expect(_player.motion.state == JumpMotion.State.STANDING, "the jump misses the stool")
	_expect(_circle().x > 14.9, "the jump came down on the table, not the stool")


func _check_jump_in_place_beside_wall() -> void:
	_place(Vector2(11.4, 3.5))
	_walk(Vector2.LEFT, 60)
	var before: Vector2 = _player.global_position
	_jump(Vector2.LEFT)
	_expect(_player.global_position.distance_to(before) < 0.2, "a jump moved the player into the wall")
	_expect(_player.motion.state == JumpMotion.State.GROUND, "a jump beside the wall ends on the ground")


func _check_table_beside_wall() -> void:
	_stand_on(Vector2(9.5, 3.75))
	_jump(Vector2.RIGHT)
	_jump(Vector2.RIGHT)
	_expect(_circle().x <= 10.0 - 12.0 / 64.0 + 0.01, "the wall let the player in at %s" % _circle())
	_expect(_player.motion.state == JumpMotion.State.STANDING, "the player fell off beside the wall")


func _check_map_edge() -> void:
	for feet: float in [0.0, 56.0]:
		_expect(_blocked(Vector2(0.4, 5.5), Vector2.LEFT, feet), "left edge at %s" % feet)
		_expect(_blocked(Vector2(17.6, 5.5), Vector2.RIGHT, feet), "right edge at %s" % feet)
		_expect(_blocked(Vector2(1.5, 0.4), Vector2.UP, feet), "top edge at %s" % feet)
		_expect(_blocked(Vector2(1.5, 9.6), Vector2.DOWN, feet), "bottom edge at %s" % feet)
