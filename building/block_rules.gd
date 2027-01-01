class_name BlockRules
extends RefCounted
## What can be placed and broken on a map, by anyone on it. On the device of a visitor it
## only answers questions and takes over what the host says. Nothing here is drawn. Call what
## asks for room in the physics step.

## Another block, or none, stands on the square.
signal square_changed(square: Vector2i)
## `number` hit the block there; it still stands.
signal block_hit(square: Vector2i, number: int, is_last: bool)
signal damage_changed(square: Vector2i)

const NOWHERE: Vector2i = MapSquares.NOWHERE
## NPCs stand on this physics layer, with tiles and the map's edges.
const STANDING: int = 1
## Bodies that only touch the new block's edge don't count.
const EDGE: float = 2.0

var squares: MapSquares
## Everyone whose feet keep a square free.
var carriers: Array[Carrier] = []

var _tuning: BuildingTuning
var _ground: TileMapLayer
var _objects: TileMapLayer
var _piles: Piles
## The block that each tile shows: asking the catalog each time takes too long for a whole map.
var _blocks: Dictionary[Vector2i, BlockKind] = {}
## The tile that each square had before it was changed for the first time.
var _made: Dictionary[Vector2i, Vector2i] = {}
var _hits: BlockHits
## Of those whose hits come from another device.
var _clocks: Dictionary[int, HitClock] = {}
var _base_shape: RectangleShape2D = RectangleShape2D.new()
var _query: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()


## `ignored` are bodies that aren't in the way of a block, such as this device's own player:
## for players their feet count.
func _init(
	tuning: BuildingTuning, catalog: ItemCatalog, ground: TileMapLayer, objects: TileMapLayer,
	piles: Piles, ignored: Array[RID]
) -> void:
	_tuning = tuning
	_ground = ground
	_objects = objects
	_piles = piles
	squares = MapSquares.new(ground, objects)
	_hits = BlockHits.new(tuning)
	for kind: ItemKind in catalog.kinds:
		var block: BlockKind = kind as BlockKind
		if block != null:
			for tile: Vector2i in [block.tile] + block.also_tiles:
				_blocks[tile] = block
	_query.shape = _base_shape
	_query.collision_mask = STANDING
	_query.exclude = ignored


func is_in_reach(who: Carrier, square: Vector2i) -> bool:
	var away: Vector2i = (square - squares.square_at(who.stance.feet())).abs()
	return maxi(away.x, away.y) <= _tuning.reach


## The block whose tile is at `cell`, or null for anything that can't be broken.
func block_at(cell: Vector2i) -> BlockKind:
	return _blocks.get(_objects.get_cell_atlas_coords(cell))


## The block that stands on `square`, or null.
func block_on(square: Vector2i) -> BlockKind:
	var cell: Vector2i = squares.object_on(square)
	return null if cell == NOWHERE else block_at(cell)


## Whether `block` can stand with its tile on `square`.
func can_place(block: BlockKind, square: Vector2i) -> bool:
	return not is_on_feet(block, square) and is_open(block, square)


## Whether `block` would stand on someone's feet, also while they are in the air.
func is_on_feet(block: BlockKind, square: Vector2i) -> bool:
	var base: Rect2 = squares.base_at(square, block.tile)
	for carrier: Carrier in carriers:
		if carrier.stance.is_on(base):
			return true
	return false


## Whether the squares `block` would stand on are ground, without an object or an NPC.
func is_open(block: BlockKind, square: Vector2i) -> bool:
	if not _is_bare(block, square):
		return false
	var base: Rect2 = squares.base_at(square, block.tile)
	_base_shape.size = base.size - Vector2.ONE * EDGE * 2.0
	_query.transform = Transform2D(0.0, base.get_center())
	for found: Dictionary in _ground.get_world_2d().direct_space_state.intersect_shape(_query):
		if not found["collider"] is TileMapLayer:
			return false
	return true


## Puts `block` from the bag on the map. False, with nothing changed, if it is too far away,
## doesn't fit or there is none.
func place(who: Carrier, block: BlockKind, square: Vector2i) -> bool:
	if not is_in_reach(who, square) or not can_place(block, square):
		return false
	if who.inventory.take(block, 1) == 0:
		return false
	put(block, square)
	return true


## One hit on the block whose tile is at `cell`. Nothing if there is none.
func hit(number: int, cell: Vector2i) -> void:
	var block: BlockKind = block_at(cell)
	if block == null:
		return
	var is_last: bool = _hits.hit(cell, block.hardness)
	block_hit.emit(cell, number, is_last)
	if is_last:
		break_block(cell)
	else:
		damage_changed.emit(cell)


## A hit that comes from another device: done as soon as it is due.
func hit_when_due(who: Carrier, cell: Vector2i) -> void:
	if not is_in_reach(who, cell) or block_at(cell) == null:
		return
	if not _clocks.has(who.number):
		_clocks[who.number] = HitClock.new(_tuning)
	_clocks[who.number].keep(cell)
	_do_kept(who.number)


## They are no longer here.
func forget_player(number: int) -> void:
	_clocks.erase(number)


## Lets time pass: blocks heal, and hits that came early are done.
func advance(delta: float) -> void:
	for square: Vector2i in _hits.advance(delta):
		damage_changed.emit(square)
	for number: int in _clocks:
		_clocks[number].advance(delta)
		_do_kept(number)


func damage(cell: Vector2i) -> int:
	return _hits.damage(cell)


## Every damaged square. Don't change it.
func all_damage() -> Dictionary[Vector2i, int]:
	return _hits.all()


## Takes the block whose tile is at `cell` off the map and lays it there as an item.
func break_block(cell: Vector2i) -> void:
	var block: BlockKind = block_at(cell)
	_erase(cell)
	_piles.put_broken(block, cell)


## Puts `block` on the map, whatever the rules say.
func put(block: BlockKind, square: Vector2i) -> void:
	_remember(square)
	_objects.set_cell(square, MapSquares.SOURCE, block.tile)
	_settle(squares.squares_under(squares.base_at(square, block.tile)))
	square_changed.emit(square)


## What differs from the map as it was made: the block whose tile is on each square now, or
## null where one is gone.
func changed_squares() -> Dictionary[Vector2i, BlockKind]:
	var changed: Dictionary[Vector2i, BlockKind] = {}
	for square: Vector2i in _made:
		if _objects.get_cell_atlas_coords(square) != _made[square]:
			changed[square] = block_at(square)
	return changed


## Takes a block off the map without leaving an item, for a map that is put back. False if
## there is none.
func take_away(square: Vector2i) -> bool:
	if block_at(square) == null:
		return false
	_remember(square)
	_objects.erase_cell(square)
	square_changed.emit(square)
	return true


## Puts a block of a saved map back. False if it can't stand there.
func put_back(block: BlockKind, square: Vector2i) -> bool:
	if not _is_bare(block, square):
		return false
	put(block, square)
	return true


## As the host says: `block` stands on `square` now, or nothing if it is null. What was made
## with the map and can't be broken stays.
func take_over(square: Vector2i, block: BlockKind) -> void:
	if not squares.is_ground(square) or block_at(square) == block:
		return
	if block_at(square) != null:
		_erase(square)
	if block != null and _objects.get_cell_source_id(square) == -1:
		put(block, square)


## As the host says: someone hit the block there.
func take_over_hit(square: Vector2i, number: int, is_last: bool) -> void:
	if block_at(square) != null:
		block_hit.emit(square, number, is_last)


## As the host says.
func take_over_damage(square: Vector2i, now: int) -> void:
	_hits.set_damage(square, now if block_at(square) != null else 0)
	damage_changed.emit(square)


## `point` if a circle of `radius` fits there, or else the middle of the nearest square where
## it does, not on or beside one of `taken`.
func free_place_near(point: Vector2, radius: float, taken: Array[Vector2i]) -> Vector2:
	if squares.is_free(Rect2(point, Vector2.ZERO).grow(radius)):
		return point
	return squares.middle_of(squares.free_square_near(squares.square_at(point), radius, taken))


func _do_kept(number: int) -> void:
	var cell: Vector2i = _clocks[number].next_kept()
	if cell != NOWHERE:
		hit(number, cell)


## Whether the squares `block` would stand on are ground, without an object.
func _is_bare(block: BlockKind, square: Vector2i) -> bool:
	var covered: Rect2i = squares.squares_under(squares.base_at(square, block.tile))
	for x: int in range(covered.position.x, covered.end.x):
		for y: int in range(covered.position.y, covered.end.y):
			var under: Vector2i = Vector2i(x, y)
			if not squares.is_ground(under) or squares.object_on(under) != NOWHERE:
				return false
	return true


func _erase(cell: Vector2i) -> void:
	var covered: Rect2i = squares.squares_under(squares.base_at(cell, _objects.get_cell_atlas_coords(cell)))
	_hits.forget(cell)
	damage_changed.emit(cell)
	_remember(cell)
	_objects.erase_cell(cell)
	_settle(covered)
	square_changed.emit(cell)


func _remember(square: Vector2i) -> void:
	if not _made.has(square):
		_made[square] = _objects.get_cell_atlas_coords(square)


## The piles on these squares lie in front of what stands there now.
func _settle(covered: Rect2i) -> void:
	for x: int in range(covered.position.x, covered.end.x):
		for y: int in range(covered.position.y, covered.end.y):
			_piles.settle(Vector2i(x, y))
