class_name CollisionOutline
extends Node2D
## Test help: the ` key goes through four views. First the collision boxes, what blocks
## walking: each object's base (red), its height above that base (yellow) and the player's
## body on the ground (white). Then the hitboxes, what touches what: the player's feet as
## high as they are (white) and the items lying around (blue). Then the squares of the map,
## with each item's box on the ground, a dot in its middle, which decides its square, and how
## many of the stacks that fit there are taken. Then nothing. Only in debug builds. It reads
## the key directly, so it takes no place in the game's input map.

enum View { NOTHING, COLLISION, HIT, SQUARES }

const BASE_COLOR: Color = Color.RED
const HEIGHT_COLOR: Color = Color.YELLOW
const FEET_COLOR: Color = Color.WHITE
const PILE_COLOR: Color = Color.BLUE
const GRID_COLOR: Color = Color(1.0, 1.0, 1.0, 0.5)
const LINE_WIDTH: float = 2.0
const DOT_RADIUS: float = 3.0
const TEXT_SIZE: int = 14
const CIRCLE_POINTS: int = 32

## The layers with tiles that can block.
@export var layers: Array[TileMapLayer] = []
@export var player: Player
## May be empty.
@export var piles: Piles

var _view: View = View.NOTHING


func _ready() -> void:
	hide()
	set_process(false)
	set_process_unhandled_key_input(OS.is_debug_build())


func _process(_delta: float) -> void:
	queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key.pressed and not key.echo and key.physical_keycode == KEY_QUOTELEFT:
		_view = (_view + 1) % View.size() as View
		visible = _view != View.NOTHING
		set_process(visible)


func _draw() -> void:
	if _view == View.COLLISION:
		for layer: TileMapLayer in layers:
			_draw_bases(layer)
		_draw_feet(0.0)
	elif _view == View.HIT:
		if piles != null:
			_draw_piles(true)
		_draw_feet(player.feet_height())
	elif _view == View.SQUARES:
		_draw_squares()
		if piles != null:
			_draw_piles(false)
			_draw_stacks()
		_draw_feet(0.0)


## Lines between the squares on the screen.
func _draw_squares() -> void:
	var side: float = _side()
	var seen: Rect2 = get_canvas_transform().affine_inverse() * get_viewport_rect()
	var from: Vector2 = (seen.position / side).floor() * side
	for index: int in ceili(seen.size.x / side) + 1:
		var x: float = from.x + index * side
		draw_line(to_local(Vector2(x, seen.position.y)), to_local(Vector2(x, seen.end.y)), GRID_COLOR)
	for index: int in ceili(seen.size.y / side) + 1:
		var y: float = from.y + index * side
		draw_line(to_local(Vector2(seen.position.x, y)), to_local(Vector2(seen.end.x, y)), GRID_COLOR)


## Dots, and the number of stacks in the corner of each square that has some.
func _draw_stacks() -> void:
	for square: Vector2i in piles.squares():
		for pile: Pile in piles.on_square(square):
			draw_circle(to_local(pile.box.get_center()), DOT_RADIUS, PILE_COLOR)
		var text: String = "%d/%d" % [piles.stacks_on(square), piles.tuning.square_stacks]
		var at: Vector2 = to_local(Vector2(square) * _side()) + Vector2(3.0, TEXT_SIZE)
		draw_string_outline(
			ThemeDB.fallback_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, TEXT_SIZE, 4, Color.BLACK
		)
		draw_string(ThemeDB.fallback_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, TEXT_SIZE)


## Of a square, in game pixels.
func _side() -> float:
	return layers[0].tile_set.tile_size.x * layers[0].global_scale.x


func _draw_feet(height: float) -> void:
	var middle: Vector2 = to_local(player.feet() + Vector2.UP * height)
	draw_arc(middle, player.feet_radius(), 0.0, TAU, CIRCLE_POINTS, FEET_COLOR, LINE_WIDTH)


func _draw_piles(is_raised: bool) -> void:
	for square: Vector2i in piles.squares():
		for pile: Pile in piles.on_square(square):
			var up: Vector2 = Vector2.UP * pile.height if is_raised else Vector2.ZERO
			var corner: Vector2 = to_local(pile.box.position + up)
			draw_rect(Rect2(corner, pile.box.size), PILE_COLOR, false, LINE_WIDTH)


func _draw_bases(layer: TileMapLayer) -> void:
	var to_here: Transform2D = global_transform.affine_inverse() * layer.global_transform
	for cell: Vector2i in layer.get_used_cells():
		var data: TileData = layer.get_cell_tile_data(cell)
		var middle: Transform2D = to_here.translated_local(layer.map_to_local(cell))
		for number: int in layer.tile_set.get_physics_layers_count():
			for index: int in data.get_collision_polygons_count(number):
				var base: PackedVector2Array = middle * data.get_collision_polygon_points(number, index)
				_draw_box(base, data.get_custom_data("height"))


## The base in red and, `height` above it, the top joined to it in yellow.
func _draw_box(base: PackedVector2Array, height: float) -> void:
	var up: Vector2 = Vector2.UP * height
	for index: int in base.size():
		var next: Vector2 = base[(index + 1) % base.size()]
		draw_line(base[index] + up, next + up, HEIGHT_COLOR, LINE_WIDTH)
		draw_line(base[index], base[index] + up, HEIGHT_COLOR, LINE_WIDTH)
	for index: int in base.size():
		draw_line(base[index], base[(index + 1) % base.size()], BASE_COLOR, LINE_WIDTH)
