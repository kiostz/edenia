class_name LevelHud
extends Node
## The on-screen controls of a level: top bar, menu, chat and touch controls. Connects
## them to each other and to the player. A level gives it the player and stands it below the
## player in the scene, so the player is ready first.

## The closed bar covers another part of the top of the screen, in view pixels: a notch
## appeared or went away. Not sent for the first value; ask `covered_top()` at the start.
signal covered_top_changed(height: float)

@export var player: Player

var _is_typing: bool = false
## The menu shows the real touch controls below its touch page.
var _is_touch_page_open: bool = false
## The last value the level knows: from `covered_top_changed`, or read at the start.
var _covered: float = 0.0

@onready var _touch_controls: TouchControls = $TouchControls
@onready var _chat_field: ChatField = $ChatField
@onready var _chat_panel: ChatPanel = $ChatPanel
@onready var _top_bar: TopBar = $TopBar
@onready var _menu: GameMenu = $GameMenu


func _ready() -> void:
	_covered = covered_top()
	_chat_field.typing_changed.connect(_on_chat_typing_changed)
	_chat_field.message_posted.connect(_on_chat_message_posted)
	_chat_field.space_changed.connect(_top_bar.set_lowest)
	_top_bar.chat_pressed.connect(_chat_field.toggle)
	_top_bar.menu_pressed.connect(_menu.open.bind(false))
	_menu.opened_changed.connect(_on_menu_opened_changed)
	_menu.touch_page_changed.connect(_on_touch_page_changed)
	_menu.quit_chosen.connect(get_tree().quit)
	_top_bar.moved.connect(_on_top_bar_moved)
	# The bar found its place before anything was connected.
	_on_top_bar_moved()


func _notification(what: int) -> void:
	# Android's back button.
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		if _is_typing:
			_chat_field.toggle()
		else:
			_menu.go_back()


## Height of the strip at the top of the view that the closed bar covers, notch included.
func covered_top() -> float:
	return _top_bar.closed_bottom()


func _on_top_bar_moved() -> void:
	_place_chat_panel()
	player.set_bubble_top_margin(covered_top())
	_update_touch_controls.call_deferred()
	if covered_top() != _covered:
		_covered = covered_top()
		covered_top_changed.emit(_covered)


## Hidden while the touch page is open. The bar keeps the panel's height meanwhile.
func _place_chat_panel() -> void:
	var height: float = 0.0 if _is_touch_page_open else _top_bar.panel_height()
	_chat_panel.place(_top_bar.top_inset(), height)


func _on_chat_typing_changed(typing: bool) -> void:
	_is_typing = typing
	_update_controls()


func _on_menu_opened_changed(open: bool) -> void:
	_chat_field.set_enabled(not open)
	_update_controls()


func _on_touch_page_changed(open: bool) -> void:
	_is_touch_page_open = open
	_touch_controls.set_editing(open)
	_top_bar.visible = not open
	_place_chat_panel()
	_update_touch_controls.call_deferred()


## The one place that switches the controls: typing and the menu each keep them off.
func _update_controls() -> void:
	player.set_controls_enabled(not _is_typing and not _menu.is_open())
	_update_touch_controls.call_deferred()


func _on_chat_message_posted(_sender_id: int, text: String) -> void:
	player.say(text)
	_chat_panel.add_message(ChatPanel.LOCAL_NAME, text)


## Shown on the touch page. Otherwise hidden while typing, behind the menu, and while the
## bar covers part of the jump button: a `TouchScreenButton` also reacts to a press on
## something above it. On the touch page it does too, but there the player ignores it.
## Called deferred: hidden in the middle of a touch, the joystick would let go of the
## finger holding it.
func _update_touch_controls() -> void:
	_touch_controls.visible = _is_touch_page_open or (
		not _is_typing
		and not _menu.is_open()
		and _top_bar.bottom() <= _touch_controls.jump_top()
	)
