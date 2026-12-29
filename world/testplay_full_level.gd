extends Node2D
## The full test level: every tile, water, pits and a camera on the player. Sets where the
## camera stops: at the map's edges, and at the top higher by what the closed bar covers.

@onready var _ground: TileMapLayer = $Ground
@onready var _camera: Camera2D = $Sorted/Player/Camera2D
@onready var _hud: LevelHud = $LevelHud


func _ready() -> void:
	var square: Vector2 = Vector2(_ground.tile_set.tile_size) * _ground.scale
	var map: Rect2i = _ground.get_used_rect()
	_camera.limit_left = roundi(map.position.x * square.x)
	_camera.limit_right = roundi(map.end.x * square.x)
	_camera.limit_bottom = roundi(map.end.y * square.y)
	_hud.covered_top_changed.connect(_on_covered_top_changed)
	_on_covered_top_changed(_hud.covered_top())


func _on_covered_top_changed(height: float) -> void:
	_camera.limit_top = -ceili(height)
