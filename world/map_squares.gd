class_name MapSquares
extends RefCounted
## What is on a square of the map, from the tiles and their bases. A square is one tile of
## the ground.

const NOWHERE: Vector2i = Vector2i(-99999, -99999)
## How many squares away the tile of a large object can be.
const FARTHEST: int = 3

var _ground: TileMapLayer
var _objects: TileMapLayer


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


## The square of the tile whose base meets `box`, the highest one of several, or NOWHERE. A
## large object covers squares besides its own.
func object_in(box: Rect2) -> Vector2i:
	var square: Vector2i = square_at(box.get_center())
	var found: Vector2i = NOWHERE
	for x: int in range(-FARTHEST, FARTHEST + 1):
		for y: int in range(-FARTHEST, FARTHEST + 1):
			var cell: Vector2i = square + Vector2i(x, y)
			var data: TileData = _objects.get_cell_tile_data(cell)
			if data != null and _base(cell, data).intersects(box):
				if found == NOWHERE or height_of(cell) > height_of(found):
					found = cell
	return found


## How tall the object is whose tile is at `cell`, in game pixels.
func height_of(cell: Vector2i) -> float:
	return _objects.get_cell_tile_data(cell).get_custom_data("height")


## The line below which the player is drawn in front of that object.
func sort_line_of(cell: Vector2i) -> float:
	return middle_of(cell).y + _objects.get_cell_tile_data(cell).y_sort_origin * _objects.scale.y


## The box around a tile's base, in game pixels.
func _base(cell: Vector2i, data: TileData) -> Rect2:
	for layer: int in _objects.tile_set.get_physics_layers_count():
		if data.get_collision_polygons_count(layer) == 0:
			continue
		var points: PackedVector2Array = data.get_collision_polygon_points(layer, 0)
		var box: Rect2 = Rect2(points[0], Vector2.ZERO)
		for point: Vector2 in points:
			box = box.expand(point)
		return Rect2(middle_of(cell) + box.position * _objects.scale, box.size * _objects.scale)
	return Rect2()
