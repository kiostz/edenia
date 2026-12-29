extends Node2D
## The full test level as on a phone, for trying the touch controls on a computer: the
## mouse counts as one finger, the menu shows the touch page, and the window has a phone's
## shape. It uses the player's real settings.

const PHONE_WINDOW: Vector2i = Vector2i(1404, 648)

@onready var _menu: GameMenu = $TestplayFullLevel/LevelHud/GameMenu


func _enter_tree() -> void:
	# Before the level's jump button looks for a touch screen.
	Input.emulate_touch_from_mouse = true
	get_window().size = PHONE_WINDOW


func _ready() -> void:
	_menu.set_phone(true)
