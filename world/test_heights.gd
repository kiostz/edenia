extends Node2D
## Connects the top bar, the chat, the player and the touch controls on this map.

var _is_typing: bool = false

@onready var _player: Player = $Sorted/Player
@onready var _touch_controls: CanvasLayer = $TouchControls
@onready var _jump_button: TouchScreenButton = $TouchControls/JumpCorner/JumpButton
@onready var _chat_field: ChatField = $ChatField
@onready var _chat_panel: ChatPanel = $ChatPanel
@onready var _top_bar: TopBar = $TopBar


func _ready() -> void:
	_chat_field.typing_changed.connect(_on_chat_typing_changed)
	_chat_field.message_posted.connect(_on_chat_message_posted)
	_chat_field.space_changed.connect(_top_bar.set_lowest)
	_top_bar.chat_pressed.connect(_chat_field.toggle)
	_top_bar.moved.connect(_on_top_bar_moved)
	# The bar found its place before anything was connected.
	_on_top_bar_moved()


func _on_top_bar_moved() -> void:
	_chat_panel.place(_top_bar.top_inset(), _top_bar.panel_height())
	_player.set_bubble_top_margin(_top_bar.closed_bottom())
	_update_touch_controls.call_deferred()


func _on_chat_typing_changed(typing: bool) -> void:
	_is_typing = typing
	_player.set_controls_enabled(not typing)
	_update_touch_controls.call_deferred()


func _on_chat_message_posted(_sender_id: int, text: String) -> void:
	_player.say(text)
	_chat_panel.add_message(ChatPanel.LOCAL_NAME, text)


## Hidden while typing, and while the bar covers part of the jump button: a
## `TouchScreenButton` also reacts to a press on something above it. Called deferred:
## hidden in the middle of a touch, the joystick would let go of the finger holding it.
func _update_touch_controls() -> void:
	_touch_controls.visible = (
		not _is_typing and _top_bar.bottom() <= _jump_button.global_position.y
	)
