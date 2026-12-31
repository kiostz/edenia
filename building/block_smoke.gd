class_name BlockSmoke
extends CPUParticles2D
## The puffs of smoke of one hit. Drawn in code until there is art.

## The puff in sheet pixels: `#` is white, `+` its shade.
const PUFF: Array[String] = [
	" ### ",
	"#####",
	"#####",
	"+###+",
	" +++ ",
]
const WHITE: Color = Color(1.0, 1.0, 1.0)
const SHADE: Color = Color(0.8, 0.84, 0.9)
## Of a puff, in sheet pixels a second.
const SLOWEST: float = 6.0
const FASTEST: float = 16.0
## How many places puffs come from.
const PLACES: int = 16

static var _puff: ImageTexture

var _points: PackedVector2Array = PackedVector2Array()


static func _puff_texture() -> ImageTexture:
	if _puff == null:
		var drawn: Image = Image.create_empty(PUFF[0].length(), PUFF.size(), false, Image.FORMAT_RGBA8)
		for y: int in PUFF.size():
			for x: int in PUFF[y].length():
				if PUFF[y][x] != " ":
					drawn.set_pixel(x, y, WHITE if PUFF[y][x] == "#" else SHADE)
		_puff = ImageTexture.create_from_image(drawn)
	return _puff


func _init() -> void:
	texture = _puff_texture()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	emitting = false
	one_shot = true
	explosiveness = 0.85
	direction = Vector2.UP
	spread = 180.0
	gravity = Vector2.ZERO
	emission_shape = CPUParticles2D.EMISSION_SHAPE_POINTS
	_points.resize(PLACES)
	var shrink: Curve = Curve.new()
	shrink.add_point(Vector2(0.0, 0.7))
	shrink.add_point(Vector2(0.25, 1.0))
	shrink.add_point(Vector2(1.0, 0.0))
	scale_amount_curve = shrink


## Lets `puffs` out over `box`, sorted at `line`. `pixel` is the size of a sheet pixel.
func puff(box: Rect2, line: float, puffs: int, seconds: float, pixel: float) -> void:
	position = Vector2(box.get_center().x, line)
	# The node stands at its sort line, the puffs over the block.
	var middle: Vector2 = Vector2(0.0, box.get_center().y - line)
	for index: int in PLACES:
		_points[index] = middle + Vector2(randf_range(-0.4, 0.4), randf_range(-0.4, 0.4)) * box.size
	emission_points = _points
	amount = puffs
	lifetime = seconds
	initial_velocity_min = SLOWEST * pixel
	initial_velocity_max = FASTEST * pixel
	scale_amount_min = pixel * 0.6
	scale_amount_max = pixel * 1.1
	restart()
