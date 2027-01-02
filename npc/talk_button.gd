class_name TalkButton
extends CanvasLayer
## The Talk button over the nearest NPC in reach, and the key that does the same. On a layer
## above the touch controls, so the joystick's area can't take a tap on it.

signal chosen(npc: Npc)

## Of the text while someone else talks with the NPC.
const BUSY_COLOR: Color = Color(0.45, 0.45, 0.45)

@export var tuning: NpcTuning

## Height of the strip at the top of the view that something covers, in view pixels.
var top_margin: float = 0.0

var _player: Node2D
## The NPCs whose area the player is in. Some may still be out of reach.
var _near: Array[Npc] = []
var _enabled: bool = true
var _target: Npc
## NPCs who talk with another player, and that player's name.
var _busy: Dictionary[Npc, String] = {}
var _key: String = ""

@onready var _box: PanelContainer = $Box
@onready var _text: Label = $Box/Text
@onready var _text_color: Color = _text.get_theme_color(&"font_color")


## The one nearest to `at`, at most `reach` away, or null.
static func nearest(at: Vector2, npcs: Array[Npc], reach: float) -> Npc:
	var found: Npc = null
	var least: float = reach
	for npc: Npc in npcs:
		var distance: float = at.distance_to(npc.global_position)
		if distance < least or (found == null and distance <= reach):
			found = npc
			least = distance
	return found


func _ready() -> void:
	_box.hide()
	_box.custom_minimum_size = tuning.button_size
	_text.add_theme_font_size_override(&"font_size", tuning.button_text_size)
	_box.gui_input.connect(_on_box_gui_input)
	set_process(false)


func _process(_delta: float) -> void:
	update()


func _unhandled_key_input(event: InputEvent) -> void:
	# False for the repeats of a held key.
	if _near.is_empty() or not event.is_action_pressed(&"interact"):
		return
	update()
	if _target != null:
		get_viewport().set_input_as_handled()
		_choose()


## `player` is who has to be near `npcs`.
func watch(player: Node2D, npcs: Array[Npc]) -> void:
	_player = player
	for npc: Npc in npcs:
		npc.player_came.connect(_on_player_came)
		npc.player_left.connect(_on_player_left)


## What stands on the button. An empty `key` leaves the key out, as on a phone.
func show_key(key: String) -> void:
	_key = key
	_show_text()


## While `player_name` talks with `npc`, the button only says so. An empty name ends that.
func show_busy(npc: Npc, player_name: String) -> void:
	if player_name.is_empty():
		_busy.erase(npc)
	else:
		_busy[npc] = player_name
	update()


## Off hides the button and makes the key do nothing.
func set_enabled(enabled: bool) -> void:
	_enabled = enabled
	update()


func can_reach(npc: Npc) -> bool:
	return _enabled and not _busy.has(npc) and _player.global_position.distance_to(npc.global_position) <= tuning.reach


## Finds the nearest NPC again and moves the button there.
func update() -> void:
	# Closing the level also makes the player leave each NPC.
	if not is_inside_tree():
		return
	set_process(_enabled and not _near.is_empty())
	_target = nearest(_player.global_position, _near, tuning.reach) if _enabled and not _near.is_empty() else null
	_box.visible = _target != null and not (_busy.has(_target) and _target.is_speaking())
	if _target == null:
		return
	_show_text()
	var feet: Vector2 = _target.get_global_transform_with_canvas().origin
	var wanted: Vector2 = feet - Vector2(_box.size.x * 0.5, tuning.button_height + _box.size.y)
	if _target.is_speaking():
		# Over the head it would cover what the NPC says, which others hear too.
		wanted.y = feet.y + tuning.button_gap
	var view: Rect2 = _box.get_viewport_rect().grow_side(SIDE_TOP, -top_margin)
	_box.position = SpeechBubble.kept_inside(Rect2(wanted, _box.size), view)


func _show_text() -> void:
	var text: String = "Talk" if _key.is_empty() else "[%s] Talk" % _key
	var is_busy: bool = _target != null and _busy.has(_target)
	if is_busy:
		text = "Talking with %s" % _busy[_target]
	if text != _text.text:
		_text.text = text
		_text.add_theme_color_override(&"font_color", BUSY_COLOR if is_busy else _text_color)
		_box.reset_size()


func _choose() -> void:
	if not _busy.has(_target):
		chosen.emit(_target)


func _on_player_came(npc: Npc) -> void:
	if not npc in _near:
		_near.append(npc)
	update()


func _on_player_left(npc: Npc) -> void:
	_near.erase(npc)
	update()


func _on_box_gui_input(event: InputEvent) -> void:
	# Touches are handled here, because Godot's own buttons react only to the first finger.
	# It also makes mouse events from that one; the real touch follows them.
	if event.device == InputEvent.DEVICE_ID_EMULATION or _target == null:
		return
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	var button: InputEventMouseButton = event as InputEventMouseButton
	var is_press: bool = touch != null and touch.pressed
	if button != null:
		is_press = button.pressed and button.button_index == MOUSE_BUTTON_LEFT
	if is_press:
		_box.accept_event()
		_choose()
