class_name MapSquares
extends RefCounted
## What is on a square of the map, from the tiles and their bases. A square is one tile of
## the ground.

const NOWHERE: Vector2i = Vector2i(-99999, -99999)
## How many squares away the tile of a large object can be.
const FARTHEST: int = 3
## The sheet that all tiles of a map are from.
const SOURCE: int = 0
## A base that reaches this little into a square doesn't stand on it.
const SLIVER: float = 2.0

var _ground: TileMapLayer
var _objects: TileMapLayer
## The box around each tile's base, from the middle of its square, in game pixels. By tile
## and alternative: reading the shape again makes a new array each time.
var _bases: Dictionary[Vector3i, Rect2] = {}


func _init(ground: TileMapLayer, objects: TileMapLayer) -> void:
	_ground = ground
	_objects = objects


## Side of a square, in game pixels.
func side() -> float:
	return _ground.tile_set.tile_size.x * _ground.scale.x


func square_at(point: Vector2) -> Vector2i:
	return Vector2i((point / side()).floor())


func middle_of(square: Vector2i) -> Vector2:
	return (Vector2(square) + Vector2(0.5, 0.5)) * side()


## False outside the map, and on water and pits.
func is_ground(square: Vector2i) -> bool:
	var data: TileData = _ground.get_cell_tile_data(square)
	return data != null and String(data.get_custom_data("mark")).is_empty()


## Whether `box` lies on open ground, touching no object.
func is_free(box: Rect2) -> bool:
	var from: Vector2i = square_at(box.position)
	var to: Vector2i = square_at(box.end)
	for x: int in range(from.x, to.x + 1):
		for y: int in range(from.y, to.y + 1):
			if not is_ground(Vector2i(x, y)):
				return false
	return object_in(box) == NOWHERE


## The square nearest to `from` where a circle of `radius` in its middle stands on open
## ground. None of `taken`, or beside them. `from` itself if the whole map is built over.
func free_square_near(from: Vector2i, radius: float, taken: Array[Vector2i]) -> Vector2i:
	var size: Vector2i = _ground.get_used_rect().size
	for ring: int in maxi(size.x, size.y):
		var found: Vector2i = NOWHERE
		for x: int in range(-ring, ring + 1):
			# Only the edge: what is inside was looked at before.
			for y: int in range(-ring, ring + 1, 1 if absi(x) == ring else maxi(1, ring * 2)):
				var square: Vector2i = from + Vector2i(x, y)
				if (
					(found == NOWHERE or (square - from).length_squared() < (found - from).length_squared())
					and is_free(Rect2(middle_of(square), Vector2.ZERO).grow(radius))
					and not taken.any(_is_beside.bind(square))
				):
					found = square
		if found != NOWHERE:
			return found
	return from


## The square of the tile whose base meets `box`, the highest one of several, or NOWHERE. A
## large object covers squares besides its own.
func object_in(box: Rect2) -> Vector2i:
	var square: Vector2i = square_at(box.get_center())
	var found: Vector2i = NOWHERE
	for x: int in range(-FARTHEST, FARTHEST + 1):
		for y: int in range(-FARTHEST, FARTHEST + 1):
			var cell: Vector2i = square + Vector2i(x, y)
			if _base_of(cell).intersects(box):
				if found == NOWHERE or height_of(cell) > height_of(found):
					found = cell
	return found


## The square of the tile of the object that stands on `square`, or NOWHERE. For a large
## object that can be another square.
func object_on(square: Vector2i) -> Vector2i:
	if _objects.get_cell_source_id(square) != -1:
		return square
	return object_in(Rect2(Vector2(square) * side(), Vector2.ONE * side()).grow(-SLIVER))


## The base that `tile` would have with its square at `square`.
func base_at(square: Vector2i, tile: Vector2i) -> Rect2:
	var base: Rect2 = _base(tile, 0)
	return Rect2(middle_of(square) + base.position, base.size)


## The squares that `base` stands on.
func squares_under(base: Rect2) -> Rect2i:
	var inner: Rect2 = base.grow(-SLIVER)
	var from: Vector2i = square_at(inner.position)
	return Rect2i(from, square_at(inner.end) - from + Vector2i.ONE)


## Where `tile` is drawn with its square at `square`.
func drawn_box(square: Vector2i, tile: Vector2i) -> Rect2:
	var source: TileSetAtlasSource = _objects.tile_set.get_source(SOURCE) as TileSetAtlasSource
	var size: Vector2 = Vector2(source.get_tile_texture_region(tile).size) * _objects.scale
	var moved: Vector2 = Vector2(source.get_tile_data(tile, 0).texture_origin) * _objects.scale
	return Rect2(middle_of(square) - moved - size / 2.0, size)


## How tall the object is whose tile is at `cell`, in game pixels.
func height_of(cell: Vector2i) -> float:
	return _objects.get_cell_tile_data(cell).get_custom_data("height")


## The line below which the player is drawn in front of that object.
func sort_line_of(cell: Vector2i) -> float:
	return middle_of(cell).y + _objects.get_cell_tile_data(cell).y_sort_origin * _objects.scale.y


func _is_beside(square: Vector2i, other: Vector2i) -> bool:
	return maxi(absi(square.x - other.x), absi(square.y - other.y)) <= 1


## The base of the tile at `cell` in the level. Without a tile or a shape it is empty and far
## away.
func _base_of(cell: Vector2i) -> Rect2:
	var tile: Vector2i = _objects.get_cell_atlas_coords(cell)
	if tile.x < 0:
		return Rect2(Vector2.INF, Vector2.ZERO)
	var base: Rect2 = _base(tile, _objects.get_cell_alternative_tile(cell))
	return Rect2(middle_of(cell) + base.position, base.size)


## The box around a tile's base, from the middle of its square, in game pixels.
func _base(tile: Vector2i, alternative: int) -> Rect2:
	var key: Vector3i = Vector3i(tile.x, tile.y, alternative)
	if not _bases.has(key):
		var source: TileSetAtlasSource = _objects.tile_set.get_source(SOURCE) as TileSetAtlasSource
		_bases[key] = _box_around(source.get_tile_data(tile, alternative))
	return _bases[key]


func _box_around(data: TileData) -> Rect2:
	for layer: int in _objects.tile_set.get_physics_layers_count():
		if data.get_collision_polygons_count(layer) == 0:
			continue
		var points: PackedVector2Array = data.get_collision_polygon_points(layer, 0)
		var box: Rect2 = Rect2(points[0], Vector2.ZERO)
		for point: Vector2 in points:
			box = box.expand(point)
		return Rect2(box.position * _objects.scale, box.size * _objects.scale)
	return Rect2(Vector2.INF, Vector2.ZERO)
