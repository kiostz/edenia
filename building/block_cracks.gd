class_name BlockCracks
extends Node2D
## The cracks on one damaged block. They cover only what is drawn of the block, in its own
## pixels, and grow with the damage.

const COLOR: Color = Color(0.08, 0.06, 0.06, 0.9)
## Where the cracks go from the middle, as angles, and how many pixels long each gets.
const BRANCHES: Array[float] = [-1.9, 0.5, 2.5, -0.5, 1.5, -2.8]
const LENGTH: int = 14
const SEED: int = 7

## The pictures made so far, by tile and how far the damage is.
static var _pictures: Dictionary[Vector3i, Texture2D] = {}

var _picture: Texture2D
var _box: Rect2 = Rect2()


## The cracks for a part of the hardness gone, in `steps` of a hundred. `drawn` is the
## block's own picture.
static func picture_of(drawn: Image, steps: int) -> Image:
	var size: Vector2i = drawn.get_size()
	var cracks: Image = Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = SEED
	var ends: Array[Vector2] = []
	for branch: int in BRANCHES.size():
		ends.append(Vector2(size) / 2.0)
	# All branches grow together. Only what lies on the drawing counts, so that thin blocks
	# show each hit too.
	var pixels: Array[Vector2i] = []
	for step: int in LENGTH:
		for branch: int in BRANCHES.size():
			ends[branch] += Vector2.from_angle(BRANCHES[branch] + random.randf_range(-0.9, 0.9))
			var pixel: Vector2i = Vector2i(ends[branch])
			if not Rect2i(Vector2i.ZERO, size).has_point(pixel) or pixel in pixels:
				continue
			if drawn.get_pixelv(pixel).a > 0.5:
				pixels.append(pixel)
	for index: int in ceili(pixels.size() * steps / 100.0):
		cracks.set_pixelv(pixels[index], COLOR)
	return cracks


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _draw() -> void:
	draw_texture_rect(_picture, Rect2(_box.position - position, _box.size), false)


## Shows `part` of the block's hardness as gone. `box` is where the tile is drawn, and
## `sort_line` puts the cracks in front of it.
func show_damage(source: TileSetAtlasSource, tile: Vector2i, part: float, box: Rect2, sort_line: float) -> void:
	var steps: int = roundi(part * 100.0)
	var key: Vector3i = Vector3i(tile.x, tile.y, steps)
	if not _pictures.has(key):
		var sheet: Image = source.texture.get_image()
		if sheet.is_compressed():
			sheet.decompress()
		var drawn: Image = sheet.get_region(source.get_tile_texture_region(tile))
		_pictures[key] = ImageTexture.create_from_image(picture_of(drawn, steps))
	_picture = _pictures[key]
	_box = box
	position = Vector2(box.get_center().x, sort_line)
	queue_redraw()
