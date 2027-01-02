class_name Npc
extends StaticBody2D
## A character who stands still and can be talked to. It reports when the player comes near
## or taps it, and shows what it is told to say. What it says comes from elsewhere.

signal player_came(npc: Npc)
signal player_left(npc: Npc)
## Clicked or tapped, however far away the player is.
signal tapped(npc: Npc)

@export var tuning: NpcTuning
@export var sheet: NpcSheet
@export var replies: WrittenReplies

@onready var _label: Label = $NameLabel
@onready var _bubble: SpeechBubble = $SpeechBubble
@onready var _near: Area2D = $Near
@onready var _near_shape: CollisionShape2D = $Near/CollisionShape2D
@onready var _tap: Area2D = $Tap
@onready var _tap_shape: CollisionShape2D = $Tap/CollisionShape2D


func _ready() -> void:
	# The area meets the edge of the player's body a little before the player is in reach.
	# `TalkButton` measures exactly.
	(_near_shape.shape as CircleShape2D).radius = tuning.reach
	_label.add_theme_font_size_override(&"font_size", tuning.label_text_size)
	show_ai(false)
	_near.body_entered.connect(_on_near_body_entered)
	_near.body_exited.connect(_on_near_body_exited)
	_tap.input_event.connect(_on_tap_input_event)


## Shows `text` until something else is said or `stop_saying()`.
func say(text: String) -> void:
	_bubble.hold(text)


func is_speaking() -> bool:
	return _bubble.visible


func is_saying(text: String) -> bool:
	return _bubble.held_text() == text


func stop_saying() -> void:
	_bubble.let_go()


## What is said stays for its time, or until something else is said.
func finish_saying() -> void:
	_bubble.release()


## Takes everything away at once.
func hush() -> void:
	_bubble.hush()


## Whether a press at `point` in the level is for this NPC.
func is_at(point: Vector2) -> bool:
	return _tap_shape.shape.get_rect().has_point(_tap_shape.to_local(point))


## The label tells players that an AI writes the replies.
func show_ai(on: bool) -> void:
	_label.text = sheet.npc_name + (" (AI)" if on else "")


## Keeps the bubble below a strip of `margin` pixels at the top of the view.
func set_bubble_top_margin(margin: float) -> void:
	_bubble.top_margin = margin


func _on_near_body_entered(body: Node2D) -> void:
	# Walls are on the same physics layer.
	if body is Player:
		player_came.emit(self)


func _on_near_body_exited(body: Node2D) -> void:
	if body is Player:
		player_left.emit(self)


func _on_tap_input_event(viewport: Node, event: InputEvent, _shape: int) -> void:
	# Godot also makes mouse events from the first finger; the real touch follows them.
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	var button: InputEventMouseButton = event as InputEventMouseButton
	var is_press: bool = touch != null and touch.pressed
	if button != null:
		is_press = button.pressed and button.button_index == MOUSE_BUTTON_LEFT
	if is_press:
		(viewport as Viewport).set_input_as_handled()
		tapped.emit(self)
