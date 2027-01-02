class_name SpeechBubble
extends Node2D
## Shows the last few messages over a head, each in its own drawn box for its own time,
## with the newest at the bottom. This node's position is the point the tail ends at.
## Without room above it, the messages go below the player with the tail on top.

## One drawn box and the message in it.
class Message:
	var box: PanelContainer
	var label: Label
	## Seconds since the text was first seen.
	var age: float = 0.0
	## The text is set, but the box doesn't have its size yet.
	var waiting: bool = false
	var asked_in_frame: int = 0
	## A held text changed, and the box may have to shrink.
	var changed: bool = false


## How far the tail reaches into the box, covering its outline.
const TAIL_OVERLAP: float = 4.0
## Width of the box's drawn corners, where the tail may not go.
const CORNER: float = 20.0
## Space between two boxes.
const GAP: float = 4.0
## Extra room needed above before the messages go back up. More than a jump is high, or a
## jump could flip them there and back.
const RETURN_ROOM: float = 40.0

@export var tuning: ChatTuning
## How far under this node the tail ends when the messages are below the player.
@export var below: float = 0.0

## Height of the strip at the top of the view that something covers, in view pixels. The
## messages stay below it.
var top_margin: float = 0.0

## Oldest first. All boxes are made once and reused.
var _shown: Array[Message] = []
var _free: Array[Message] = []
var _is_below: bool = false
## The message without an end time, or null.
var _held: Message

@onready var _box: PanelContainer = $Box
@onready var _tail: Sprite2D = $Tail
@onready var _tail_size: Vector2 = _tail.get_rect().size


## 1 up to and including `time`, then evenly down to 0 at `time + fade`.
static func strength(age: float, time: float, fade: float) -> float:
	if age <= time:
		return 1.0
	if age >= time + fade:
		return 0.0
	return 1.0 - (age - time) / fade


## The position nearest to `wanted` where all of it is on the `screen`.
static func kept_inside(wanted: Rect2, screen: Rect2) -> Vector2:
	return wanted.position.min(screen.end - wanted.size).max(screen.position)


func _ready() -> void:
	_box.hide()
	($Box/Text as Label).add_theme_font_size_override(&"font_size", tuning.bubble_text_size)
	for index: int in maxi(1, tuning.bubble_count):
		var message: Message = Message.new()
		message.box = _box
		if index > 0:
			message.box = _box.duplicate() as PanelContainer
			add_child(message.box)
		message.label = message.box.get_child(0) as Label
		_free.append(message)
	# Drawn last, so it covers the outline of the box it hangs from.
	move_child(_tail, -1)
	hide()
	set_process(false)


func _process(delta: float) -> void:
	advance(delta)
	var revealed: bool = false
	for message: Message in _shown:
		if message.waiting and Engine.get_process_frames() > message.asked_in_frame:
			message.waiting = false
			message.box.reset_size()
			revealed = true
		elif message.changed and Engine.get_process_frames() > message.asked_in_frame:
			message.changed = false
			message.box.reset_size()
			revealed = true
	if revealed:
		advance(0.0)


## Adds `text` below the messages already showing. With all boxes in use, the oldest
## message makes room. An empty text changes nothing.
func show_message(text: String) -> void:
	if text.is_empty():
		return
	if _free.is_empty():
		_take_away(0)
	var message: Message = _free.pop_back()
	_write(message, text)
	message.changed = false
	message.age = 0.0
	# Godot works out the height of wrapped text at the end of the frame. Until then the
	# box has a wrong size, so it stays unseen.
	message.waiting = true
	message.asked_in_frame = Engine.get_process_frames()
	message.box.modulate.a = 0.0
	message.box.show()
	_shown.append(message)
	show()
	set_process(true)


## Shows `text` without an end time. Called again, the same box gets the new text.
func hold(text: String) -> void:
	if _held == null:
		show_message(text)
		_held = _shown.back()
		return
	if text == _held.label.text:
		return
	_write(_held, text)
	if not _held.waiting:
		# It stays in sight. A wrong size for one frame is hardly seen, and vanishing for one
		# at every word would be.
		_held.changed = true
		_held.asked_in_frame = Engine.get_process_frames()


## The held text, or nothing.
func held_text() -> String:
	return _held.label.text if _held != null else ""


## Takes the held message away.
func let_go() -> void:
	if _held != null:
		_take_away(_shown.find(_held))
		advance(0.0)


## The held message gets an end time, as if it was said now.
func release() -> void:
	if _held != null:
		_held.age = 0.0
		_held = null


## Takes every message away.
func hush() -> void:
	while not _shown.is_empty():
		_take_away(0)
	advance(0.0)


## Moves the time on by `delta` seconds: fades and removes messages, and places the rest.
func advance(delta: float) -> void:
	for index: int in range(_shown.size() - 1, -1, -1):
		var message: Message = _shown[index]
		if message.waiting:
			continue
		if message != _held:
			message.age += delta
		var alpha: float = strength(message.age, tuning.bubble_time, tuning.bubble_fade)
		message.box.modulate.a = alpha
		if alpha <= 0.0:
			_take_away(index)
	if _shown.is_empty():
		_is_below = false
		hide()
		set_process(false)
		return
	_place()


func _take_away(index: int) -> void:
	var message: Message = _shown[index]
	message.box.hide()
	if message == _held:
		_held = null
	_shown.remove_at(index)
	_free.append(message)


func _write(message: Message, text: String) -> void:
	message.label.text = text
	var one_line: float = message.label.get_theme_font(&"font").get_string_size(
		text, HORIZONTAL_ALIGNMENT_LEFT, -1, tuning.bubble_text_size
	).x
	var margins: float = message.box.get_theme_stylebox(&"panel").get_minimum_size().x
	message.label.custom_minimum_size.x = minf(
		ceilf(one_line), tuning.bubble_max_width - margins
	)


func _place() -> void:
	# The box nearest to the player holds the tail: the newest above, the oldest below.
	var oldest: Message = null
	var newest: Message = null
	var height: float = -GAP
	for message: Message in _shown:
		if message.waiting:
			continue
		if oldest == null:
			oldest = message
		newest = message
		height += message.box.size.y + GAP
	_tail.visible = newest != null
	if newest == null:
		return

	var view: Rect2 = get_viewport_rect().grow_side(SIDE_TOP, -top_margin)
	var screen: Rect2 = get_canvas_transform().affine_inverse() * view
	var tip: Vector2 = global_position
	# Made unseen this way, so that the time of the messages goes on.
	modulate.a = 1.0 if _is_near(get_canvas_transform().affine_inverse() * get_viewport_rect()) else 0.0
	if modulate.a == 0.0:
		return
	var out: float = _tail_size.y - TAIL_OVERLAP
	_choose_side(tip.y - screen.position.y, screen.end.y - tip.y - below, height + out)

	# The whole stack with its tail, kept on the screen from top to bottom.
	var top: float = tip.y + below if _is_below else tip.y - height - out
	top = clampf(top, screen.position.y, maxf(screen.position.y, screen.end.y - height - out))
	if _is_below:
		top += out
	for message: Message in _shown:
		if message.waiting:
			continue
		var box: Vector2 = message.box.size
		var wanted: Rect2 = Rect2(Vector2(tip.x - box.x * 0.5, top), box)
		message.box.position = Vector2(kept_inside(wanted, screen).x, top) - tip
		top += box.y + GAP
	_place_tail(oldest.box if _is_below else newest.box)


func _is_near(screen: Rect2) -> bool:
	var nearest: Vector2 = global_position.clamp(screen.position, screen.end)
	var away: Vector2 = (global_position - nearest).abs()
	return maxf(away.x, away.y) <= tuning.edge_reach


## Above the head unless there is no room and more of it below.
func _choose_side(room_above: float, room_below: float, needed: float) -> void:
	if not _is_below:
		_is_below = room_above < needed and room_below > room_above
	elif room_above >= needed + RETURN_ROOM or (room_below < needed and room_above > room_below):
		_is_below = false


## The tail stays under (or over) the player as far as the corners of `box` allow. A box
## too narrow for that has it in the middle.
func _place_tail(box: PanelContainer) -> void:
	var middle: float = box.position.x + box.size.x * 0.5
	var reach: float = maxf(0.0, (box.size.x - _tail_size.x) * 0.5 - CORNER)
	var inward: float = _tail_size.y * 0.5 - TAIL_OVERLAP
	_tail.position = Vector2(
		clampf(0.0, middle - reach, middle + reach),
		box.position.y - inward if _is_below else box.position.y + box.size.y + inward
	)
	_tail.flip_v = _is_below
	_tail.modulate.a = box.modulate.a
