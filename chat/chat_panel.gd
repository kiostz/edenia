class_name ChatPanel
extends CanvasLayer
## The list of earlier messages, newest at the bottom. The scene that holds it says where
## it goes and what is added.

## Name of the local player until names exist.
const LOCAL_NAME: String = "You"
## Space between the text and the edges.
const MARGIN: float = 12.0

@export var tuning: ChatTuning

## Messages in the list. Godot counts an empty text as one paragraph, so its own count
## can't tell 0 from 1.
var _count: int = 0

@onready var _background: Panel = $Background
@onready var _list: RichTextLabel = $Background/List
@onready var _scroll_bar: VScrollBar = _list.get_v_scroll_bar()


func _ready() -> void:
	_list.add_theme_font_size_override(&"normal_font_size", tuning.panel_text_size)
	hide()


## Fills the width of the screen from `top` down, `height` pixels high. 0 hides it.
func place(top: float, height: float) -> void:
	var insets: Vector4 = SafeArea.current(get_viewport())
	var is_reading: bool = _is_scrolled_up()
	var reading_at: float = _scroll_bar.value
	if not is_reading:
		_follow_newest()
	_list.offset_left = insets.x + MARGIN
	_list.offset_right = -insets.z - MARGIN
	_background.position.y = top
	_background.offset_bottom = top + height
	visible = height > 0.0
	if is_reading:
		# Godot scrolls up a line at each change of height. Put it back after the layout,
		# which asking for the content's height does now.
		_list.get_content_height()
		_scroll_bar.value = reading_at


## Adds a line at the bottom, exactly as typed. Over the limit the oldest one goes.
func add_message(sender_name: String, text: String) -> void:
	var is_full: bool = _count >= maxi(1, tuning.panel_messages)
	# At the bottom, `scroll_following` keeps it there. Scrolled up, the lines being read
	# would jump by the height of the message that goes, so take that off the scrolling.
	var removed: float = 0.0
	if not _is_scrolled_up():
		_follow_newest()
	elif is_full:
		removed = _list.get_paragraph_offset(1)
	if _count > 0:
		_list.newline()
	_list.add_text("%s: %s" % [sender_name, text])
	_count += 1
	if is_full:
		# `true`: don't lay out all the other lines again. Safe, as no line has open tags.
		_list.remove_paragraph(0, true)
		_count -= 1
		if removed > 0.0:
			_scroll_bar.value -= removed


## Setting this again makes Godot notice that the list is at its end, also when it got
## there by growing instead of scrolling.
func _follow_newest() -> void:
	_list.scroll_following = true


func _is_scrolled_up() -> bool:
	return _scroll_bar.value < _scroll_bar.max_value - _scroll_bar.page - 1.0
