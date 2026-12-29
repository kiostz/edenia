class_name ChatField
extends CanvasLayer
## The text field where the player types a message, with its Send button. It says what
## happened; the scene that holds it decides what that does to the player. In a talk with an
## NPC it stays open after sending, until the talk ends.

## The field opened (true) or closed (false).
signal typing_changed(typing: bool)
## A message was sent. `text` is already cleaned and never empty.
signal message_posted(sender_id: int, text: String)
## The same in a talk, after `open_talk()`.
signal talk_message_posted(text: String)
## The field closed and the talk is over. Comes after `typing_changed`.
signal talk_ended
## Other controls may now reach down to `bottom`, in game pixels. INF while closed.
signal space_changed(bottom: float)

const ROW_HEIGHT: float = 64.0
## Space below the row: to the edge of the screen, or to the phone's keyboard.
const EDGE_GAP: float = 16.0
const KEYBOARD_GAP: float = 8.0
## Space kept free above the row.
const TOP_GAP: float = 8.0

@export var tuning: ChatTuning

## Who the messages are from. 1 is the local player until multiplayer sets real numbers.
var sender_id: int = 1

## The one thing that decides whether the player is typing. Set before touching the
## field, because hiding the field reports the end of editing.
var _open: bool = false
## The open field belongs to a talk.
var _is_talk: bool = false
## Off while a reply is awaited: the text stays in the field.
var _can_send: bool = true
## While false the field stays closed, whatever is pressed.
var _enabled: bool = true
## A key held since before the field opened may still repeat. The system repeats only the
## key pressed last, so the first new press ends that.
var _held_before: bool = false
## Last height of the phone's keyboard, in window pixels.
var _keyboard: int = 0
## The last `space_changed`.
var _space: float = INF

@onready var _typing: Control = $Typing
@onready var _row: HBoxContainer = $Typing/Row
@onready var _talk_name: Label = $Typing/Row/TalkName
@onready var _end_button: Button = $Typing/Row/End
@onready var _field: LineEdit = $Typing/Row/Field
@onready var _send_button: Button = $Typing/Row/Send
@onready var _has_keyboard: bool = DisplayServer.has_feature(
	DisplayServer.FEATURE_VIRTUAL_KEYBOARD
)


func _ready() -> void:
	_field.max_length = tuning.max_length
	_typing.hide()
	set_process(false)
	_typing.gui_input.connect(_on_typing_gui_input)
	_field.text_submitted.connect(_on_field_text_submitted)
	_field.editing_toggled.connect(_on_field_editing_toggled)
	_send_button.pressed.connect(_send)
	_end_button.pressed.connect(_close)
	_show_talk(false)


## Top of the row in a view of `view_height` pixels. `keyboard` is in window pixels, and
## `view_scale` is how many of those one game pixel takes.
static func row_top(view_height: float, keyboard: float, view_scale: float) -> float:
	var gap: float = EDGE_GAP
	if keyboard > 0.0:
		gap = keyboard / view_scale + KEYBOARD_GAP
	return maxf(0.0, view_height - ROW_HEIGHT - gap)


func _process(_delta: float) -> void:
	follow_keyboard(DisplayServer.virtual_keyboard_get_height() if _has_keyboard else 0)


func _input(event: InputEvent) -> void:
	if not _open or not (_held_before or _is_talk):
		return
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed:
		return
	if _held_before:
		if key.echo:
			get_viewport().set_input_as_handled()
			return
		_held_before = false
	if not _is_talk:
		return
	if key.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()
	elif not _field.is_editing() and key.is_action_pressed(&"ui_text_submit"):
		# After a phone's keyboard closed, or a click elsewhere.
		get_viewport().set_input_as_handled()
		_edit()


func _unhandled_key_input(event: InputEvent) -> void:
	# False for the repeats of a held key.
	if _enabled and not _open and event.is_action_pressed(&"chat"):
		get_viewport().set_input_as_handled()
		_open_field()


## Opens the field for a talk with `npc_name`. False if it is open already or switched off.
func open_talk(npc_name: String) -> bool:
	if _open or not _enabled:
		return false
	_talk_name.text = "To %s" % npc_name
	_show_talk(true)
	_open_field()
	return true


## While off, a talk's message can be typed but not sent.
func set_can_send(can_send: bool) -> void:
	_can_send = can_send
	_send_button.disabled = not can_send


## Opens the field, or cancels it when it is open. A talk ends.
func toggle() -> void:
	if _open:
		_close()
	else:
		_open_field()


## Off closes an open field, throwing the text away, and keeps it closed. On only allows
## opening it again.
func set_enabled(enabled: bool) -> void:
	_enabled = enabled
	if not enabled:
		_close()


## Keeps the row above a phone keyboard `height` window pixels high. A keyboard that
## closes again throws the text away, but not in a talk.
func follow_keyboard(height: int) -> void:
	if _keyboard > 0 and height <= 0 and not _is_talk:
		_close()
		return
	_keyboard = height
	_row.position.y = row_top(
		_typing.size.y, height, get_viewport().get_final_transform().get_scale().y
	)
	_set_space(_row.position.y - TOP_GAP)


func _open_field() -> void:
	if _open or not _enabled:
		return
	_open = true
	_held_before = true
	_keyboard = 0
	_field.clear()
	_typing.show()
	follow_keyboard(0)
	_edit()
	set_process(true)
	typing_changed.emit(true)


func _edit() -> void:
	_field.grab_focus()
	# With a direction held (walking), Godot gives the field focus but doesn't start editing.
	if not _field.is_editing():
		_field.edit()


func _show_talk(on: bool) -> void:
	_is_talk = on
	_talk_name.visible = on
	_end_button.visible = on
	_field.keep_editing_on_text_submit = on
	set_can_send(true)


func _close() -> void:
	if not _open:
		return
	_open = false
	var was_talk: bool = _is_talk
	_show_talk(false)
	_typing.hide()
	set_process(false)
	_set_space(INF)
	if _has_keyboard:
		DisplayServer.virtual_keyboard_hide()
	typing_changed.emit(false)
	if was_talk:
		talk_ended.emit()


func _set_space(bottom: float) -> void:
	if bottom == _space:
		return
	_space = bottom
	space_changed.emit(bottom)


func _send() -> void:
	if not _open:
		return
	var text: String = ChatMessage.clean(_field.text, tuning.max_length)
	if _is_talk:
		if _can_send and not text.is_empty():
			_field.clear()
			talk_message_posted.emit(text)
		return
	_close()
	if not text.is_empty():
		message_posted.emit(sender_id, text)


func _on_typing_gui_input(event: InputEvent) -> void:
	# Only a finger cancels, and never a talk. The row lies on top, so this touch is outside it.
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	if touch != null and touch.pressed and not _is_talk:
		_close()


func _on_field_text_submitted(_text: String) -> void:
	_send()


func _on_field_editing_toggled(editing: bool) -> void:
	if not editing and not _is_talk:
		_close()
