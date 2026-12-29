class_name CollisionOutline
extends Node2D
## Test help: the ` key shows and hides an outline of each object's base (red), its height
## above that base (yellow) and the player's body on the ground (white). Only in debug
## builds. It reads the key directly, so it takes no place in the game's input map.

const BASE_COLOR: Color = Color.RED
const HEIGHT_COLOR: Color = Color.YELLOW
const FEET_COLOR: Color = Color.WHITE
const LINE_WIDTH: float = 2.0
const CIRCLE_POINTS: int = 32

@export var objects: TileMapLayer
@export var feet: CollisionShape2D


func _ready() -> void:
	hide()
	set_process(false)
	set_process_unhandled_key_input(OS.is_debug_build())


func _process(_delta: float) -> void:
	queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key.pressed and not key.echo and key.physical_keycode == KEY_QUOTELEFT:
		visible = not visible
		set_process(visible)


func _draw() -> void:
	var tile_set: TileSet = objects.tile_set
	var to_here: Transform2D = global_transform.affine_inverse() * objects.global_transform
	for cell: Vector2i in objects.get_used_cells():
		var data: TileData = objects.get_cell_tile_data(cell)
		var middle: Transform2D = to_here.translated_local(objects.map_to_local(cell))
		for layer: int in tile_set.get_physics_layers_count():
			for index: int in data.get_collision_polygons_count(layer):
				var base: PackedVector2Array = middle * data.get_collision_polygon_points(layer, index)
				_draw_box(base, data.get_custom_data("height"))
	var circle: CircleShape2D = feet.shape as CircleShape2D
	draw_arc(
		to_local(feet.global_position), circle.radius, 0.0, TAU, CIRCLE_POINTS, FEET_COLOR, LINE_WIDTH
	)


## The base in red and, `height` above it, the top joined to it in yellow.
func _draw_box(base: PackedVector2Array, height: float) -> void:
	var up: Vector2 = Vector2.UP * height
	for index: int in base.size():
		var next: Vector2 = base[(index + 1) % base.size()]
		draw_line(base[index] + up, next + up, HEIGHT_COLOR, LINE_WIDTH)
		draw_line(base[index], base[index] + up, HEIGHT_COLOR, LINE_WIDTH)
	for index: int in base.size():
		draw_line(base[index], base[(index + 1) % base.size()], BASE_COLOR, LINE_WIDTH)
