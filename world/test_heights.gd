extends Node2D
## Connects the chat to the player and the touch controls on this map.

@onready var _player: Player = $Sorted/Player
@onready var _touch_controls: CanvasLayer = $TouchControls
@onready var _chat_field: ChatField = $ChatField


func _ready() -> void:
	_chat_field.typing_changed.connect(_on_chat_typing_changed)
	_chat_field.message_posted.connect(_on_chat_message_posted)


func _on_chat_typing_changed(typing: bool) -> void:
	_player.set_controls_enabled(not typing)
	_touch_controls.visible = not typing


func _on_chat_message_posted(_sender_id: int, text: String) -> void:
	_player.say(text)
