class_name PlayTogetherPage
extends VBoxContainer
## The menu's page for playing together: host this map, join a friend with a code, and who is
## here. It shows what it is told and reports what was pressed; whoever holds the menu
## connects it to the game.

signal host_chosen(player_name: String)
signal join_chosen(player_name: String, code: String)
## Stop opening or joining.
signal cancel_chosen
## Stop hosting, or leave the host's map.
signal leave_chosen
## Hide what this player says on this device, or show it again.
signal mute_chosen(id: int, is_muted: bool)
signal back_chosen
## The page has to be this much higher, in game pixels, to stay above a phone's keyboard.
signal lift_changed(pixels: float)

enum View { FORM, WAITING, FAILED, TOGETHER }

## Between the field being typed in and a phone's keyboard, in game pixels.
const KEYBOARD_GAP: float = 16.0
## Seconds for which the Copy button says that it worked.
const COPIED_TIME: float = 2.0
const ROW_HEIGHT: float = 56.0
const ROW_GAP: float = 8.0
const MUTE_WIDTH: float = 140.0
## The list is at most this many rows high. The half one shows that it goes on.
const MOST_ROWS: float = 3.5

var _view: View = View.FORM
var _is_phone: bool = false
var _can_play: bool = true
var _lift: float = 0.0
var _rows: Dictionary[int, Row] = {}

@onready var _form: Control = $Form
@onready var _name: LineEdit = $Form/NameRow/Name
@onready var _host: Button = $Form/Host
@onready var _code: LineEdit = $Form/CodeRow/Code
@onready var _join: Button = $Form/CodeRow/Join
@onready var _note: Label = $Form/Note
@onready var _missing: Label = $Form/Missing
@onready var _message: Label = $Message
@onready var _cancel: Button = $Cancel
@onready var _again: Button = $Again
@onready var _together: Control = $Together
@onready var _shown_code: Label = $Together/CodeRow/Code
@onready var _copy: Button = $Together/CodeRow/Copy
@onready var _scroll: ScrollContainer = $Together/Scroll
@onready var _list: VBoxContainer = $Together/Scroll/Rows
@onready var _leave: Button = $Together/Leave
@onready var _back: Button = $Back
@onready var _copied: Timer = $Copied


func _ready() -> void:
	set_process(false)
	_name.max_length = JoinCheck.LONGEST_NAME
	_name.text_changed.connect(_update_buttons.unbind(1))
	_name.text_submitted.connect(_on_name_submitted)
	_code.text_changed.connect(_on_code_changed)
	_code.text_submitted.connect(_press_join.unbind(1))
	_host.pressed.connect(_press_host)
	_join.pressed.connect(_press_join)
	_again.pressed.connect(_press_join)
	_cancel.pressed.connect(cancel_chosen.emit)
	_leave.pressed.connect(leave_chosen.emit)
	_back.pressed.connect(back_chosen.emit)
	_copy.pressed.connect(_on_copy_pressed)
	_copied.timeout.connect(_copy.set_text.bind(_copy.text))
	_update()


## Only while the page is open on a phone.
func _process(_delta: float) -> void:
	_set_lift(_wanted_lift(DisplayServer.virtual_keyboard_get_height()))


## Phones can only join.
func set_phone(phone: bool) -> void:
	_is_phone = phone
	_update()


## False when this build can't play together at all.
func set_can_play(can_play: bool) -> void:
	_can_play = can_play
	_update()


func set_player_name(player_name: String) -> void:
	_name.text = JoinCheck.clean_name(player_name)
	_update_buttons()


func open_page(highlight: bool) -> void:
	show()
	set_process(_is_phone)
	if highlight:
		first().grab_focus()


func close_page() -> void:
	hide()
	set_process(false)
	_set_lift(0.0)


## Name and code to type.
func show_form() -> void:
	_show(View.FORM)


func show_waiting(text: String) -> void:
	_message.text = text
	_show(View.WAITING)


## Name and code stay, for Try again.
func show_failure(text: String, can_try_again: bool) -> void:
	_message.text = text
	_show(View.FAILED)
	_again.visible = can_try_again


## `players` is everyone by number, in the order to show.
func show_together(
	code: String, players: Dictionary[int, String], own_id: int, muted: Array[int], is_host: bool
) -> void:
	_shown_code.text = code
	_show_players(players, own_id, muted)
	_leave.text = "Stop hosting" if is_host else "Leave"
	_show(View.TOGETHER)


## True if this took the step back: from a failure to the form.
func go_back() -> bool:
	if _view != View.FAILED:
		return false
	show_form()
	return true


## The control to highlight first.
func first() -> Control:
	match _view:
		View.WAITING:
			return _cancel
		View.FAILED:
			return _again if _again.visible else _back
		View.TOGETHER:
			return _copy
	if _name.text.is_empty():
		return _name
	if _host.visible and not _host.disabled:
		return _host
	return _code


func _show(view: View) -> void:
	var had_focus: bool = false
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused != null and is_ancestor_of(focused):
		had_focus = focused.has_focus(true)
	var changed: bool = view != _view
	_view = view
	_update()
	# What was highlighted is hidden now.
	if had_focus and changed and is_visible_in_tree():
		first().grab_focus()


## A row stays while its player is here, so the highlight and the scrolling stay too.
func _show_players(players: Dictionary[int, String], own_id: int, muted: Array[int]) -> void:
	var lost_focus: bool = false
	for id: int in _rows.keys():
		if not players.has(id):
			lost_focus = lost_focus or _rows[id].mute.has_focus(true)
			_rows[id].queue_free()
			_rows.erase(id)
	for id: int in players:
		if not _rows.has(id):
			_rows[id] = Row.new()
			_rows[id].mute.visible = id != own_id
			_rows[id].mute.pressed.connect(_on_mute_pressed.bind(id))
			_list.add_child(_rows[id])
		_rows[id].label.text = players[id] + (" (you)" if id == own_id else "")
		_rows[id].show_muted(id in muted)
	var shown: float = minf(_rows.size(), MOST_ROWS)
	_scroll.custom_minimum_size.y = shown * ROW_HEIGHT + (ceilf(shown) - 1.0) * ROW_GAP
	if lost_focus and is_visible_in_tree():
		first().grab_focus()


func _on_mute_pressed(id: int) -> void:
	mute_chosen.emit(id, not _rows[id].is_muted)


func _update() -> void:
	_form.visible = _view == View.FORM
	_message.visible = _view == View.WAITING or _view == View.FAILED
	_cancel.visible = _view == View.WAITING
	_again.visible = _view == View.FAILED
	_together.visible = _view == View.TOGETHER
	_host.visible = not _is_phone
	_note.text = (
		"Friends play on your map, and can build and take everything."
		+ " When you join a friend, your own map waits for you."
	)
	_note.visible = _can_play
	_missing.visible = not _can_play
	_update_buttons()


func _update_buttons() -> void:
	var has_name: bool = _can_play and not JoinCheck.clean_name(_name.text).is_empty()
	_host.disabled = not has_name
	_join.disabled = not (has_name and JoinCode.is_complete(_code.text))


func _on_code_changed(text: String) -> void:
	var code: String = JoinCode.clean(text)
	if code != text:
		var kept: int = JoinCode.clean(text.left(_code.caret_column)).length()
		_code.text = code
		_code.caret_column = kept
	_update_buttons()


func _on_name_submitted(_text: String) -> void:
	_name.release_focus()


func _press_host() -> void:
	set_player_name(_name.text)
	if not _host.disabled:
		host_chosen.emit(_name.text)


func _press_join() -> void:
	set_player_name(_name.text)
	if not _join.disabled:
		join_chosen.emit(_name.text, _code.text)


func _on_copy_pressed() -> void:
	DisplayServer.clipboard_set(_shown_code.text)
	_copy.text = "Copied"
	_copied.start(COPIED_TIME)


## How much higher the field being typed in has to be. `keyboard` is in window pixels.
func _wanted_lift(keyboard: int) -> float:
	var field: Control = get_viewport().gui_get_focus_owner()
	if keyboard <= 0 or not (field == _name or field == _code):
		return 0.0
	var view_scale: float = get_viewport().get_final_transform().get_scale().y
	var top: float = get_viewport().get_visible_rect().size.y - keyboard / view_scale
	return maxf(0.0, field.get_global_rect().end.y + _lift + KEYBOARD_GAP - top)


func _set_lift(pixels: float) -> void:
	if not is_equal_approx(pixels, _lift):
		_lift = pixels
		lift_changed.emit(pixels)


class Row extends HBoxContainer:
	var is_muted: bool = false
	var label: Label = Label.new()
	var mute: Button = Button.new()

	func _init() -> void:
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		custom_minimum_size.y = ROW_HEIGHT
		mouse_filter = Control.MOUSE_FILTER_PASS
		mute.custom_minimum_size = Vector2(MUTE_WIDTH, ROW_HEIGHT)
		# A finger that starts on the button can still scroll the list.
		mute.mouse_filter = Control.MOUSE_FILTER_PASS
		add_child(label)
		add_child(mute)

	func show_muted(on: bool) -> void:
		is_muted = on
		mute.text = "Unmute" if on else "Mute"
