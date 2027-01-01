class_name BlockPreview
extends Node2D
## The see-through picture of a block that isn't on the map: the selected one under the mouse,
## or one that the host hasn't confirmed yet. It only draws; `BlockWork` decides when and where.

const DASH: float = 8.0
const LINE_WIDTH: float = 3.0

var _source: TileSetAtlasSource
var _tile: Vector2i
var _box: Rect2 = Rect2()
var _squares: Rect2 = Rect2()


func _init(alpha: float) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	modulate.a = alpha
	hide()


func _draw() -> void:
	if _source == null:
		return
	draw_texture_rect_region(_source.texture, _box, _source.get_tile_texture_region(_tile))
	if not _squares.has_area():
		return
	var inner: Rect2 = _squares.grow(-LINE_WIDTH / 2.0)
	var corners: Array[Vector2] = [
		inner.position, Vector2(inner.end.x, inner.position.y),
		inner.end, Vector2(inner.position.x, inner.end.y),
	]
	for index: int in corners.size():
		draw_dashed_line(corners[index], corners[(index + 1) % corners.size()], Color.WHITE, LINE_WIDTH, DASH)


## Shows `tile` drawn in `box`, and an outline around `squares` unless that is
## empty, all in the level.
func show_block(source: TileSetAtlasSource, tile: Vector2i, box: Rect2, squares: Rect2) -> void:
	if not visible or tile != _tile or box != _box:
		_source = source
		_tile = tile
		_box = box
		_squares = squares
		queue_redraw()
	show()
