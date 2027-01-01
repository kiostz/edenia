extends Node2D
## Automatic checks of the full test level: its tiles and piles, what stops the real player, the
## drawing order, the camera and the bubble. A wrong result is a push_error(), which
## `smoke` catches.

const TICK: float = 1.0 / 60.0
const SQUARE: float = 64.0
## Game pixels per sheet pixel.
const DRAWN_SCALE: float = 4.0
## Radius of the player's feet circle; its centre is 8 above the player's position.
const RADIUS: float = 12.0
const FEET_OFFSET: Vector2 = Vector2(0.0, 8.0)
## Physics ticks to wait until the map's shapes are in the physics world.
const SETTLE_TICKS: int = 2
const LEVEL_SIZE: Vector2 = Vector2(4608.0, 1280.0)
const BAR: float = 40.0
const HELD_FEET: Array[float] = [0.0, 32.0, 56.0]
const SIDES: Array[Vector2] = [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]
## Rails with a cart on them: nobody can walk there.
const UNDER_A_CART: int = 2

var _checks: int = 0
var _finished: bool = false
var _covered_sent: int = 0
var _circle_query: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()

@onready var _ground: TileMapLayer = $TestplayFullLevel/Ground
@onready var _decoration: TileMapLayer = $TestplayFullLevel/Decoration
@onready var _objects: TileMapLayer = $TestplayFullLevel/Sorted/Objects
@onready var _player: Player = $TestplayFullLevel/Sorted/Player
@onready var _piles: Piles = $TestplayFullLevel/Piles
@onready var _camera: Camera2D = $TestplayFullLevel/Sorted/Player/Camera2D
@onready var _bubble: SpeechBubble = $TestplayFullLevel/Sorted/Player/SpeechBubble
@onready var _hud: LevelHud = $TestplayFullLevel/LevelHud
@onready var _bar: Control = $TestplayFullLevel/LevelHud/TopBar/Bar
@onready var _source: TileSetAtlasSource = _objects.tile_set.get_source(0) as TileSetAtlasSource


func _ready() -> void:
	# Headless frames can run faster than physics ticks; keep them one to one.
	Engine.max_fps = Engine.physics_ticks_per_second
	_player.set_physics_process(false)
	# The checks walk all over the map.
	($TestplayFullLevel/SharedMap as SharedMap).set_physics_process(false)
	_hud.covered_top_changed.connect(func(_covered: float) -> void: _covered_sent += 1)
	var circle: CircleShape2D = CircleShape2D.new()
	circle.radius = RADIUS
	_circle_query.shape = circle
	_circle_query.collision_mask = 31
	_circle_query.exclude = [_player.get_rid()]
	@warning_ignore("missing_await")
	_run()


func _exit_tree() -> void:
	if not _finished:
		push_error("level: the checks did not finish")


func _run() -> void:
	for i: int in SETTLE_TICKS:
		await get_tree().physics_frame
	_check_whole_sheet()
	_check_piles()
	_check_layers()
	_check_start()
	_check_low_objects()
	await get_tree().physics_frame
	_check_blocking()
	await get_tree().physics_frame
	_check_fence_ring()
	_check_drawing_order()
	await get_tree().physics_frame
	_check_trees()
	_check_decorations()
	_check_table_to_stool()
	_check_table_beside_wall()
	_check_map_edges()
	await _check_camera()
	await _check_covered_top()
	await _check_bubble_in_corner()
	_finished = true
	print("level: %d checks done" % _checks)


func _expect(passed: bool, what: String) -> void:
	_checks += 1
	if not passed:
		push_error("level: " + what)


# Helpers


## Puts the centre of the player's feet circle at `at`, in game pixels.
func _place(at: Vector2, feet: float = 0.0) -> void:
	_player.global_position = at + FEET_OFFSET
	_hold(feet)


func _hold(feet: float) -> void:
	_player.motion.feet = feet
	_player.motion.speed = 0.0
	_player.motion.state = JumpMotion.State.AIR if feet > 0.0 else JumpMotion.State.GROUND


func _circle() -> Vector2:
	return _player.global_position - FEET_OFFSET


func _walk(direction: Vector2, ticks: int) -> void:
	for i: int in ticks:
		_player.tick(TICK, direction, false)


## Walks with the feet held at one height.
func _walk_held(direction: Vector2, ticks: int, feet: float) -> void:
	for i: int in ticks:
		_hold(feet)
		_player.tick(TICK, direction, false)


## Whether the feet circle fits at `at`, on the map and touching nothing.
func _is_free(at: Vector2) -> bool:
	if not Rect2(Vector2.ZERO, LEVEL_SIZE).grow(-RADIUS).has_point(at):
		return false
	_circle_query.transform = Transform2D(0.0, at)
	return get_world_2d().direct_space_state.intersect_shape(_circle_query, 1).is_empty()


func _is_standing(height: float) -> bool:
	return _player.motion.state == JumpMotion.State.STANDING and _player.motion.feet == height


func _height(data: TileData) -> float:
	return data.get_custom_data("height")


func _middle(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * SQUARE


## The outline of a tile's base on the map, or nothing for a tile without one.
func _base(layer: TileMapLayer, cell: Vector2i) -> PackedVector2Array:
	var data: TileData = layer.get_cell_tile_data(cell)
	for number: int in layer.tile_set.get_physics_layers_count():
		if data.get_collision_polygons_count(number) > 0:
			var to_map: Transform2D = Transform2D(
				0.0, Vector2.ONE * DRAWN_SCALE, 0.0, _middle(cell)
			)
			return to_map * data.get_collision_polygon_points(number, 0)
	return PackedVector2Array()


func _box(points: PackedVector2Array) -> Rect2:
	var box: Rect2 = Rect2(points[0], Vector2.ZERO)
	for point: Vector2 in points:
		box = box.expand(point)
	return box


## Where the feet circle is right beside `box`, `gap` away from its `side`.
func _beside(box: Rect2, side: Vector2, gap: float) -> Vector2:
	return box.get_center() + side * (box.size * 0.5 + Vector2.ONE * (RADIUS + gap))


## From the centre of the feet circle to the nearest edge of `base`; 0 inside it.
func _gap(base: PackedVector2Array) -> float:
	if Geometry2D.is_point_in_polygon(_circle(), base):
		return 0.0
	var nearest: float = INF
	for index: int in base.size():
		var edge: Vector2 = Geometry2D.get_closest_point_to_segment(
			_circle(), base[index], base[(index + 1) % base.size()]
		)
		nearest = minf(nearest, _circle().distance_to(edge))
	return nearest


func _sort_line(cell: Vector2i) -> float:
	return _middle(cell).y + _objects.get_cell_tile_data(cell).y_sort_origin * DRAWN_SCALE


# Tiles


func _check_whole_sheet() -> void:
	var on_map: Dictionary[Vector2i, bool] = {}
	for layer: TileMapLayer in [_ground, _decoration, _objects]:
		for cell: Vector2i in layer.get_used_cells():
			var tile: Vector2i = layer.get_cell_atlas_coords(cell)
			_expect(_source.has_tile(tile), "%s: %s holds a tile that isn't there" % [layer.name, cell])
			var size: Vector2i = _source.get_tile_size_in_atlas(tile)
			for x: int in size.x:
				for y: int in size.y:
					on_map[tile + Vector2i(x, y)] = true
	for each: PileStart in _piles.start:
		var icon: Rect2i = Rect2i((each.item.icon as AtlasTexture).region)
		@warning_ignore("integer_division")
		for x: int in range(icon.position.x / 16, icon.end.x / 16):
			@warning_ignore("integer_division")
			for y: int in range(icon.position.y / 16, icon.end.y / 16):
				on_map[Vector2i(x, y)] = true
	var sheet: Image = _source.texture.get_image()
	@warning_ignore("integer_division")
	var squares: Vector2i = sheet.get_size() / 16
	var visible_cells: int = 0
	for x: int in squares.x:
		for y: int in squares.y:
			if not sheet.get_region(Rect2i(x * 16, y * 16, 16, 16)).is_invisible():
				visible_cells += 1
				_expect(on_map.has(Vector2i(x, y)), "sheet tile %d,%d is not on the map" % [x, y])
	_expect(visible_cells > 300, "only %d cells of the sheet are visible" % visible_cells)
	_expect(_ground.get_used_rect() == Rect2i(0, 0, 72, 20), "the ground is %s" % _ground.get_used_rect())
	_expect(_ground.get_used_cells().size() == 1440, "the ground has holes")


## The piles lie where the player can walk, one kind on a square, and fill more than the bag.
func _check_piles() -> void:
	var slots: int = 0
	for each: PileStart in _piles.start:
		slots += ceili(float(each.amount) / each.item.stack_limit)
		_expect(_is_free(_middle(each.square)), "the pile at %s lies in something" % each.square)
		_expect(_piles.on_square(each.square).size() == 1, "not one pile at %s" % each.square)
		var pile: Pile = _piles.on_square(each.square)[0]
		_expect(pile.item == each.item and pile.amount == each.amount, "the pile at %s" % each.square)
		_expect(pile.height == 0.0 and pile.box.get_center() == _middle(each.square), "%s: its place" % each.square)
	_expect(_piles.start.size() == 17, "%d piles" % _piles.start.size())
	_expect(slots > ($TestplayFullLevel/LevelHud/BagPanel as BagPanel).tuning.bag_slots, "all of it fits in the bag")


func _check_layers() -> void:
	for cell: Vector2i in _objects.get_used_cells():
		_expect(not _base(_objects, cell).is_empty(), "object without a base at %s" % cell)
	for cell: Vector2i in _decoration.get_used_cells():
		_expect(_base(_decoration, cell).is_empty(), "decoration with a base at %s" % cell)
	for cell: Vector2i in _ground.get_used_cells():
		var mark: String = _ground.get_cell_tile_data(cell).get_custom_data("mark")
		_expect(_base(_ground, cell).is_empty() == mark.is_empty(), "ground at %s has the mark '%s'" % [cell, mark])


func _check_start() -> void:
	_expect(_player.position == Vector2(160.0, 672.0), "the player starts at %s" % _player.position)
	_expect(_is_free(_circle()), "something is in the way at the start")


# What stops the player


## From in front and from behind, one of the hold times must end on top.
func _check_low_objects() -> void:
	var found: int = 0
	for cell: Vector2i in _objects.get_used_cells():
		var height: float = _height(_objects.get_cell_tile_data(cell))
		if height >= HeightRules.CLIMB_LIMIT:
			continue
		found += 1
		var box: Rect2 = _box(_base(_objects, cell))
		for side: Vector2 in [Vector2.UP, Vector2.DOWN]:
			var start: Vector2 = _beside(box, side, 1.0)
			_expect(_is_free(start), "%s: no room at its side %s" % [cell, side])
			_place(start)
			_walk(-side, 20)
			_expect(
				_player.motion.feet == 0.0 and _circle().distance_to(start) < 2.0,
				"%s: does not block on foot from %s" % [cell, side]
			)
			_expect(_lands(start, -side, height), "%s: no jump from %s lands at %s" % [cell, side, height])
	_expect(found >= 16, "only %d low objects" % found)


func _lands(start: Vector2, direction: Vector2, height: float) -> bool:
	for held: int in range(1, 35):
		_place(start)
		for i: int in 45:
			_player.tick(TICK, direction if i < held else Vector2.ZERO, i == 0)
		if _is_standing(height):
			return true
	return false


## Walks against every free side of everything that always blocks.
func _check_blocking() -> void:
	for layer: TileMapLayer in [_ground, _objects]:
		for cell: Vector2i in layer.get_used_cells():
			if layer.get_cell_tile_data(cell).get_collision_polygons_count(0) == 0:
				continue
			var base: PackedVector2Array = _base(layer, cell)
			var box: Rect2 = _box(base)
			var free_sides: int = 0
			for side: Vector2 in SIDES:
				var start: Vector2 = _beside(box, side, 1.0)
				if not _is_free(start):
					continue
				free_sides += 1
				for feet: float in HELD_FEET:
					_place(start)
					_walk_held(-side, 40, feet)
					_expect(
						_gap(base) > RADIUS - 0.2 and _circle().distance_to(start) < 30.0,
						"%s %s let the player in from %s with the feet at %s" % [layer.name, cell, side, feet]
					)
			_expect(free_sides > 0 or _is_enclosed(cell), "%s %s can't be walked up to" % [layer.name, cell])


## An inner piece of a wall, fence, pond or pit: all its neighbours always block too.
func _is_enclosed(cell: Vector2i) -> bool:
	for side: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		var next: Vector2i = cell + side
		if not Rect2i(0, 0, 72, 20).has_point(next):
			continue
		var blocked: bool = _ground.get_cell_tile_data(next).get_collision_polygons_count(0) > 0
		var object: TileData = _objects.get_cell_tile_data(next)
		if not blocked and (object == null or object.get_collision_polygons_count(0) == 0):
			return false
	return true


## The ring of fences on squares 1,14 to 3,16. A gap at a lower corner would let the
## player out.
func _check_fence_ring() -> void:
	var left: float = SQUARE + 11.0 * DRAWN_SCALE
	var right: float = 3.0 * SQUARE + 5.0 * DRAWN_SCALE
	var top: float = 14.0 * SQUARE + 16.0 * DRAWN_SCALE
	var bottom: float = 16.0 * SQUARE + 11.0 * DRAWN_SCALE
	var inside: Rect2 = Rect2(left, top, right - left, bottom - top).grow(-RADIUS + 0.1)
	for x: float in [left + RADIUS + 1.0, right - RADIUS - 1.0]:
		for feet: float in HELD_FEET:
			for direction: int in 8:
				_place(Vector2(x, bottom - RADIUS - 1.0))
				_walk_held(Vector2.from_angle(direction * TAU / 8.0), 90, feet)
				_expect(
					inside.has_point(_circle()),
					"out of the fence ring at %s, direction %d, feet %s" % [_circle(), direction, feet]
				)
		# Pressed against the lower fence from inside, the player is behind it.
		_place(Vector2(x, bottom - RADIUS - 1.0))
		_walk(Vector2.DOWN, 10)
		for column: int in [1, 2, 3]:
			_expect(
				_player.position.y < _sort_line(Vector2i(column, 16)) - 0.5,
				"drawn in front of the lower fence %d from inside" % column
			)


# Drawing


## Right behind an object the player is above its sort line, in front of it below.
func _check_drawing_order() -> void:
	var tested: int = 0
	for cell: Vector2i in _objects.get_used_cells():
		var box: Rect2 = _box(_base(_objects, cell))
		var line: float = _sort_line(cell)
		var behind: Vector2 = _beside(box, Vector2.UP, 1.0)
		if _is_free(behind):
			tested += 1
			_place(behind)
			# Tapping creeps closer than holding, and a near tie is drawn in front: keep a gap.
			for tap: int in 20:
				_walk(Vector2.DOWN, 1)
				_walk(Vector2.ZERO, 1)
			_expect(_player.position.y < line - 0.5, "drawn in front while behind %s" % cell)
		var front: Vector2 = _beside(box, Vector2.DOWN, 1.0)
		if _is_free(front):
			tested += 1
			_place(front)
			_walk(Vector2.UP, 10)
			_expect(_player.position.y > line + 0.5, "drawn behind while in front of %s" % cell)
	_expect(tested > 100, "only %d places beside objects tested" % tested)


func _check_trees() -> void:
	var found: int = 0
	for tile: Vector2i in [Vector2i(10, 0), Vector2i(12, 0)]:
		for cell: Vector2i in _objects.get_used_cells_by_id(-1, tile):
			found += 1
			var trunk: Rect2 = _box(_base(_objects, cell))
			var width: float = _source.get_tile_size_in_atlas(tile).x * SQUARE
			var left: float = cell.x * SQUARE
			for side: Vector2 in [Vector2.LEFT, Vector2.RIGHT]:
				var start: Vector2 = _beside(trunk, side, 3.0)
				_expect(start.x > left and start.x < left + width, "%s: not under the leaves" % cell)
				_expect(_is_free(start), "%s: blocked beside the trunk" % cell)
				_place(start)
				_walk(Vector2.UP, 8)
				_expect(absf(start.y - _circle().y - 16.0) < 0.01, "%s: the leaves block" % cell)
				_place(start)
				_walk(-side, 40)
				var gap: float = (_circle() - trunk.get_center()).abs().x - trunk.size.x * 0.5
				_expect(absf(gap - RADIUS) < 0.2, "%s: stopped %s from the trunk" % [cell, gap])
	_expect(found == 4, "%d trees" % found)


## Across a whole square of each kind, at full speed.
func _check_decorations() -> void:
	var crossed: Dictionary[Vector2i, bool] = {}
	var full: int = roundi(SQUARE / (_player.tuning.walk_speed * TICK))
	for cell: Vector2i in _decoration.get_used_cells():
		var tile: Vector2i = _decoration.get_cell_atlas_coords(cell)
		if not crossed.has(tile):
			crossed[tile] = false
		for direction: Vector2 in SIDES:
			var start: Vector2 = _middle(cell) - direction * SQUARE * 0.5
			if crossed[tile] or not _is_free(start):
				continue
			_place(start)
			_walk(direction, full)
			crossed[tile] = _circle().distance_to(start + direction * SQUARE) < 0.01
	var stopped: Array[Vector2i] = []
	for tile: Vector2i in crossed:
		if not crossed[tile]:
			stopped.append(tile)
	_expect(stopped.size() == UNDER_A_CART, "decorations that stop the player: %s" % [stopped])


# Places on the map


func _check_table_to_stool() -> void:
	var table: Rect2 = _box(_base(_objects, Vector2i(4, 9)))
	_place(table.get_center(), 30.0)
	_walk(Vector2.ZERO, 15)
	_expect(_is_standing(24.0), "not standing on the table at 4,9")
	# Walk to the left edge and jump while still standing.
	while _circle().x > table.position.x - 8.0 and _is_standing(24.0):
		_walk(Vector2.LEFT, 1)
	_player.tick(TICK, Vector2.LEFT, true)
	for i: int in 60:
		if _player.motion.state != JumpMotion.State.AIR:
			break
		_player.tick(TICK, Vector2.LEFT, false)
	_expect(_is_standing(12.0), "the jump from the table misses the stool")
	_expect(_circle().x < 3.2 * SQUARE, "the jump ended at %s" % _circle())


func _check_table_beside_wall() -> void:
	_place(_box(_base(_objects, Vector2i(12, 6))).get_center(), 30.0)
	_walk(Vector2.ZERO, 15)
	_expect(_is_standing(24.0), "not standing on the table at 12,6")
	for jump: int in 2:
		for i: int in 45:
			_player.tick(TICK, Vector2.RIGHT, i == 0)
	_expect(_circle().x <= 13.0 * SQUARE - RADIUS + 0.1, "the wall let the player in at %s" % _circle())
	_expect(_is_standing(24.0), "the player fell off beside the wall")


func _check_map_edges() -> void:
	var starts: Dictionary[Vector2, Vector2] = {
		Vector2(20.0, 8.5 * SQUARE): Vector2.LEFT,
		Vector2(LEVEL_SIZE.x - 20.0, 8.5 * SQUARE): Vector2.RIGHT,
		Vector2(25.5 * SQUARE, 20.0): Vector2.UP,
		Vector2(25.5 * SQUARE, LEVEL_SIZE.y - 20.0): Vector2.DOWN,
	}
	for start: Vector2 in starts:
		for feet: float in [0.0, 56.0]:
			_expect(_is_free(start), "something is at the map edge %s" % start)
			_place(start)
			_walk_held(starts[start], 40, feet)
			_expect(_circle().distance_to(start) < 9.0, "over the map edge at %s, feet %s" % [_circle(), feet])


# Camera and screen


## What the screen shows of the map.
func _view() -> Rect2:
	return get_canvas_transform().affine_inverse() * get_viewport_rect()


func _check_camera() -> void:
	var middle: Vector2 = Vector2(LEVEL_SIZE.x * 0.5, LEVEL_SIZE.y * 0.5)
	for at: Vector2 in [middle, middle + Vector2(300.0, -40.0)]:
		_player.position = at
		await get_tree().physics_frame
		await get_tree().process_frame
		var off: float = _view().get_center().distance_to(at)
		_expect(off <= 1.0, "the player is %s from the middle of the view" % off)
	# In a jump the ground position stays, and so does the view.
	var before: Rect2 = _view()
	_hold(30.0)
	_player.tick(TICK, Vector2.ZERO, false)
	await get_tree().physics_frame
	await get_tree().process_frame
	_expect(_view().is_equal_approx(before), "the view moves with a jump")
	_hold(0.0)
	var whole: Rect2 = Rect2(0.0, -BAR, LEVEL_SIZE.x, LEVEL_SIZE.y + BAR)
	for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE]:
		_player.position = LEVEL_SIZE * corner
		await get_tree().physics_frame
		await get_tree().process_frame
		var view: Rect2 = _view()
		var off: Vector2 = (view.position + view.size * corner) - (whole.position + whole.size * corner)
		_expect(off.length() < 0.01, "in corner %s the view is off by %s" % [corner, off])
		_expect(whole.grow(0.01).encloses(view), "in corner %s the view shows %s" % [corner, view])


func _tap_bar() -> void:
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = _bar.global_position + Vector2(200.0, 20.0)
		event.global_position = event.position
		get_viewport().push_input(event, true)


func _check_covered_top() -> void:
	_expect(_hud.covered_top() == BAR, "the closed bar covers %s" % _hud.covered_top())
	_expect(_camera.limit_top == -int(BAR), "the top limit is %d" % _camera.limit_top)
	_covered_sent = 0
	_tap_bar()
	_expect(_bar.global_position.y > 0.0, "a tap does not open the panel")
	_tap_bar()
	var base_size: Vector2i = get_tree().root.content_scale_size
	var view: Vector2 = get_viewport_rect().size
	get_tree().root.content_scale_size = Vector2i(1000, 648)
	await get_tree().process_frame
	_expect(get_viewport_rect().size != view, "the view did not change, so this tests nothing")
	get_tree().root.content_scale_size = base_size
	await get_tree().process_frame
	_expect(_covered_sent == 0, "covered_top_changed was sent %d times without a change" % _covered_sent)
	_hud.covered_top_changed.emit(70.0)
	_expect(_camera.limit_top == -70, "with 70 covered the top limit is %d" % _camera.limit_top)
	_hud.covered_top_changed.emit(_hud.covered_top())


func _check_bubble_in_corner() -> void:
	_place(Vector2.ONE * RADIUS)
	_player.tick(TICK, Vector2.ZERO, false)
	_player.say("come look at this, I found a table")
	for i: int in 4:
		await get_tree().physics_frame
		await get_tree().process_frame
	_bubble.advance(0.0)
	var free: Rect2 = _view().grow_side(SIDE_TOP, -BAR).grow(0.01)
	var shown: int = 0
	for child: Node in _bubble.get_children():
		var box: PanelContainer = child as PanelContainer
		if box != null and box.visible and box.modulate.a > 0.0:
			shown += 1
			_expect(free.encloses(box.get_global_rect()), "in the corner the message is at %s" % box.get_global_rect())
	_expect(shown == 1, "%d messages show in the corner" % shown)
