class_name BlockWork
extends Node
## Breaking and placing blocks on the map of a level. Whoever reads the mouse or a finger
## says which point is pressed; this decides what happens there. Stand it in the level
## beside its `Piles`.

## The selected block can't stand where the player pressed.
signal refused
## A block was placed or taken away.
signal map_changed

const NOWHERE: Vector2i = MapSquares.NOWHERE
const HIT_SOUND: AudioStream = preload("res://building/punch_hit.wav")
const NOTHING_SOUND: AudioStream = preload("res://building/punch_nothing.wav")
## In front of the block, and behind the piles that lie in front of it.
const IN_FRONT: float = 0.25
## NPCs stand on this physics layer, with tiles and the map's edges.
const STANDING: int = 1
## Bodies that only touch the new block's edge don't count.
const EDGE: float = 2.0

@export var tuning: BuildingTuning
@export var catalog: ItemCatalog
@export var ground: TileMapLayer
@export var objects: TileMapLayer
## Sorts the cracks with the player and the objects.
@export var sorted: Node2D
@export var piles: Piles

var _player: Player
var _inventory: Inventory
var _hotbar: Hotbar
var _squares: MapSquares
var _source: TileSetAtlasSource
## The block that each tile shows: asking the catalog each time takes too long for a whole map.
var _blocks: Dictionary[Vector2i, BlockKind] = {}
## The tile that each square had before it was changed for the first time.
var _made: Dictionary[Vector2i, Vector2i] = {}
var _hits: BlockHits
var _is_enabled: bool = true
## The square under a press that hits. NOWHERE for one that places.
var _target: Vector2i = NOWHERE
## What the held press places. Null for one that hits.
var _placing: BlockKind
## The square that press was on last.
var _last: Vector2i = NOWHERE
## The player's feet or the reach kept that square free, which may change.
var _is_waiting: bool = false
var _cracks: Dictionary[Vector2i, BlockCracks] = {}
## Cracks not in use, out of the tree.
var _spare: Array[BlockCracks] = []
## Smoke not in use, out of the tree.
var _spare_smoke: Array[BlockSmoke] = []
var _hit_sound: PunchSound
var _nothing_sound: PunchSound
var _preview: BlockPreview
## The mouse moved last, not a finger.
var _has_mouse: bool = false
## What the preview was last worked out for, and whether the block fits there, feet aside.
var _seen_square: Vector2i = NOWHERE
var _seen_block: BlockKind
var _seen_fits: bool = false
var _base_shape: RectangleShape2D = RectangleShape2D.new()
var _query: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()


func _ready() -> void:
	_squares = MapSquares.new(ground, objects)
	_source = objects.tile_set.get_source(MapSquares.SOURCE) as TileSetAtlasSource
	_hits = BlockHits.new(tuning)
	for kind: ItemKind in catalog.kinds:
		var block: BlockKind = kind as BlockKind
		if block != null:
			for tile: Vector2i in [block.tile] + block.also_tiles:
				_blocks[tile] = block
	_query.shape = _base_shape
	_query.collision_mask = STANDING
	_hit_sound = PunchSound.new(HIT_SOUND, tuning.punch_volume)
	_nothing_sound = PunchSound.new(NOTHING_SOUND, tuning.punch_volume)
	add_child(_hit_sound)
	add_child(_nothing_sound)
	_preview = BlockPreview.new(tuning.preview_alpha)
	# The level is still putting its nodes into the tree.
	sorted.add_child.call_deferred(_preview)
	set_process(false)
	set_physics_process(false)


func _exit_tree() -> void:
	for cracks: BlockCracks in _spare:
		cracks.free()
	_spare.clear()
	for smoke: BlockSmoke in _spare_smoke:
		smoke.free()
	_spare_smoke.clear()


## Only while the mouse is used and a block is selected.
func _process(_delta: float) -> void:
	var over: Control = get_viewport().gui_get_hovered_control()
	if over != null and over.mouse_filter == Control.MOUSE_FILTER_STOP:
		_preview.hide()
	else:
		preview(_squares.square_at(ground.get_global_mouse_position()))


## Only while something is pressed or damaged.
func _physics_process(delta: float) -> void:
	for square: Vector2i in _hits.advance(delta):
		_remove_cracks(square)
	_work()
	set_physics_process(_hits.is_busy())


## Who breaks and places, out of which bag.
func watch(player: Player, inventory: Inventory, hotbar: Hotbar) -> void:
	_player = player
	_inventory = inventory
	_hotbar = hotbar
	_query.exclude = [player.get_rid()]
	_hotbar.selected_changed.connect(_on_selected_changed)


## Off ends the press. Damage goes on healing.
func set_enabled(enabled: bool) -> void:
	_is_enabled = enabled
	if not enabled:
		release()
		_hits.cancel()
	_update_preview()


## Says whether the mouse or a finger was used last: the preview is only for the mouse.
func use_mouse(is_mouse: bool) -> void:
	if is_mouse != _has_mouse:
		_has_mouse = is_mouse
		_update_preview()


## The player presses at `point` in the level.
func press(point: Vector2) -> void:
	_hits.cancel()
	_target = NOWHERE
	_placing = null
	if not _is_enabled or _hotbar.has_tool(Hotbar.Tool.WRENCH):
		return
	var square: Vector2i = _squares.square_at(point)
	var block: BlockKind = _hotbar.selected() as BlockKind
	if block != null and _block_on(square) == null:
		_placing = block
		_last = square
		if not _place_held(square) and is_in_reach(square) and _inventory.total(block) > 0:
			refused.emit()
		return
	_target = square
	_hits.press()
	_work()
	set_physics_process(true)


## The held press is at `point` in the level now. One that hits goes on with what is there,
## one that places fills the squares on its way.
func aim(point: Vector2) -> void:
	if _placing != null:
		_place_along(_squares.square_at(point))
	elif _target != NOWHERE and _hits.is_held():
		_target = _squares.square_at(point)


func release() -> void:
	_placing = null
	_hits.release()


func is_in_reach(square: Vector2i) -> bool:
	var away: Vector2i = (square - _squares.square_at(_player.feet())).abs()
	return maxi(away.x, away.y) <= tuning.reach


func square_at(point: Vector2) -> Vector2i:
	return _squares.square_at(point)


## `point` if a circle of `radius` fits there, or else the middle of the nearest square where
## it does, not on or beside one of `taken`.
func free_place_near(point: Vector2, radius: float, taken: Array[Vector2i]) -> Vector2:
	if _squares.is_free(Rect2(point, Vector2.ZERO).grow(radius)):
		return point
	return _squares.middle_of(_squares.free_square_near(_squares.square_at(point), radius, taken))


## The block whose tile is at `cell`, or null for anything that can't be broken.
func block_at(cell: Vector2i) -> BlockKind:
	return _blocks.get(objects.get_cell_atlas_coords(cell))


## Whether `block` can stand with its tile on `square`.
func can_place(block: BlockKind, square: Vector2i) -> bool:
	return not _is_on_feet(block, square) and _is_open(block, square)


## Puts `block` from the bag on the map. False, with nothing changed, if it doesn't fit or
## there is none.
func place(block: BlockKind, square: Vector2i) -> bool:
	if not can_place(block, square) or _inventory.take(block, 1) == 0:
		return false
	_put(block.tile, square)
	return true


## Takes the block whose tile is at `cell` off the map and lays it there as an item.
func break_block(cell: Vector2i) -> void:
	var block: BlockKind = block_at(cell)
	var covered: Rect2i = _squares.squares_under(_squares.base_at(cell, objects.get_cell_atlas_coords(cell)))
	_hits.forget(cell)
	_remove_cracks(cell)
	_remember(cell)
	objects.erase_cell(cell)
	_settle(covered)
	piles.put_broken(block, cell)
	map_changed.emit()


## What differs from the map as it was made: the block whose tile is on each square now, or
## null where one is gone.
func changed_squares() -> Dictionary[Vector2i, BlockKind]:
	var changed: Dictionary[Vector2i, BlockKind] = {}
	for square: Vector2i in _made:
		if objects.get_cell_atlas_coords(square) != _made[square]:
			changed[square] = block_at(square)
	return changed


## Takes a block off the map without leaving an item, for a saved map. False if there is none.
func take_away(square: Vector2i) -> bool:
	if block_at(square) == null:
		return false
	_remember(square)
	objects.erase_cell(square)
	_seen_square = NOWHERE
	return true


## Puts a block of a saved map back. False if it can't stand there.
func put_back(block: BlockKind, square: Vector2i) -> bool:
	if not _is_bare(block, square):
		return false
	_put(block.tile, square)
	return true


## Shows the selected block on `square` if it can be placed there now.
func preview(square: Vector2i) -> void:
	var block: BlockKind = _hotbar.selected() as BlockKind
	if square != _seen_square or block != _seen_block:
		_seen_square = square
		_seen_block = block
		_seen_fits = block != null and _is_open(block, square)
	if not _seen_fits or not is_in_reach(square) or _is_on_feet(block, square):
		_preview.hide()
		return
	var covered: Rect2i = _squares.squares_under(_squares.base_at(square, block.tile))
	var side: float = _squares.side()
	_preview.show_block(
		_source, block.tile, _squares.drawn_box(square, block.tile),
		Rect2(Vector2(covered.position) * side, Vector2(covered.size) * side)
	)


## From the last square to `square`: a fast pointer jumps over some.
func _place_along(square: Vector2i) -> void:
	if square == _last and not _is_waiting:
		return
	var from: Vector2i = _last
	var way: Vector2i = square - from
	var steps: int = maxi(1, maxi(absi(way.x), absi(way.y)))
	_last = square
	for step: int in range(1, steps + 1):
		# The last block of its kind is used up, or another one was selected.
		if _hotbar.selected() != _placing:
			_placing = null
			return
		_place_held(from + Vector2i((Vector2(way) * step / steps).round()))


func _place_held(square: Vector2i) -> bool:
	_is_waiting = not is_in_reach(square) or _is_on_feet(_placing, square)
	return not _is_waiting and place(_placing, square)


## The block that stands on `square`, or null.
func _block_on(square: Vector2i) -> BlockKind:
	var cell: Vector2i = _squares.object_on(square)
	return null if cell == NOWHERE else block_at(cell)


## Whether `block` would stand on the player's feet, also while they are in the air.
func _is_on_feet(block: BlockKind, square: Vector2i) -> bool:
	var base: Rect2 = _squares.base_at(square, block.tile)
	var feet: Vector2 = _player.feet()
	return feet.distance_to(feet.clamp(base.position, base.end)) < _player.feet_radius()


## Whether the squares `block` would stand on are ground, without an object.
func _is_bare(block: BlockKind, square: Vector2i) -> bool:
	var covered: Rect2i = _squares.squares_under(_squares.base_at(square, block.tile))
	for x: int in range(covered.position.x, covered.end.x):
		for y: int in range(covered.position.y, covered.end.y):
			var under: Vector2i = Vector2i(x, y)
			if not _squares.is_ground(under) or _squares.object_on(under) != NOWHERE:
				return false
	return true


## The same, and without an NPC.
func _is_open(block: BlockKind, square: Vector2i) -> bool:
	if not _is_bare(block, square):
		return false
	var base: Rect2 = _squares.base_at(square, block.tile)
	_base_shape.size = base.size - Vector2.ONE * EDGE * 2.0
	_query.transform = Transform2D(0.0, base.get_center())
	for found: Dictionary in ground.get_world_2d().direct_space_state.intersect_shape(_query):
		if not found["collider"] is TileMapLayer:
			return false
	return true


## One punch, if it is time for one. It may meet nothing, or something that can't be broken.
func _work() -> void:
	if _target == NOWHERE or not _hits.is_pressed():
		return
	if not _hits.wants_hit():
		return
	var cell: Vector2i = _squares.object_on(_target) if is_in_reach(_target) else NOWHERE
	(_nothing_sound if cell == NOWHERE else _hit_sound).punch(tuning.punch_pitch)
	var block: BlockKind = null if cell == NOWHERE else block_at(cell)
	if block == null:
		return
	var is_last: bool = _hits.hit(cell, block.hardness)
	_show_smoke(cell, tuning.break_puffs if is_last else tuning.hit_puffs)
	if is_last:
		break_block(cell)
	else:
		_show_cracks(cell, block)


func _put(tile: Vector2i, square: Vector2i) -> void:
	_remember(square)
	objects.set_cell(square, MapSquares.SOURCE, tile)
	_settle(_squares.squares_under(_squares.base_at(square, tile)))
	map_changed.emit()


func _remember(square: Vector2i) -> void:
	if not _made.has(square):
		_made[square] = objects.get_cell_atlas_coords(square)


## The piles on these squares lie in front of what stands there now.
func _settle(covered: Rect2i) -> void:
	_seen_square = NOWHERE
	for x: int in range(covered.position.x, covered.end.x):
		for y: int in range(covered.position.y, covered.end.y):
			piles.settle(Vector2i(x, y))


func _show_cracks(cell: Vector2i, block: BlockKind) -> void:
	if not _cracks.has(cell):
		var fresh: BlockCracks = BlockCracks.new() if _spare.is_empty() else _spare.pop_back()
		_cracks[cell] = fresh
		sorted.add_child(fresh)
	var tile: Vector2i = objects.get_cell_atlas_coords(cell)
	_cracks[cell].show_damage(
		_source, tile, float(_hits.damage(cell)) / block.hardness,
		_squares.drawn_box(cell, tile), _squares.sort_line_of(cell) + IN_FRONT
	)


func _remove_cracks(cell: Vector2i) -> void:
	if not _cracks.has(cell):
		return
	sorted.remove_child(_cracks[cell])
	_spare.append(_cracks[cell])
	_cracks.erase(cell)


func _show_smoke(cell: Vector2i, puffs: int) -> void:
	var smoke: BlockSmoke
	if _spare_smoke.is_empty():
		smoke = BlockSmoke.new()
		smoke.finished.connect(_keep_smoke.bind(smoke), CONNECT_DEFERRED)
	else:
		smoke = _spare_smoke.pop_back()
	sorted.add_child(smoke)
	var tile: Vector2i = objects.get_cell_atlas_coords(cell)
	smoke.puff(
		_squares.drawn_box(cell, tile), _squares.sort_line_of(cell) + IN_FRONT * 2.0,
		puffs, tuning.puff_time, objects.scale.x
	)


func _keep_smoke(smoke: BlockSmoke) -> void:
	sorted.remove_child(smoke)
	_spare_smoke.append(smoke)


func _update_preview() -> void:
	var is_on: bool = _is_enabled and _has_mouse and _hotbar.selected() is BlockKind
	set_process(is_on)
	if not is_on:
		_preview.hide()


## The wrench doesn't hit, also when it is taken up while a press is held.
func _on_selected_changed() -> void:
	if _hotbar.has_tool(Hotbar.Tool.WRENCH):
		_hits.cancel()
	_update_preview()
