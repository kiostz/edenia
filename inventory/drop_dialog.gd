class_name DropDialog
extends CanvasLayer
## Asks how many of an item to drop, in the middle of the screen with everything behind it
## dimmed. It says what was chosen; the scene that holds it drops the items.

signal chosen(item: ItemKind, amount: int)
signal opened_changed(open: bool)

## Space between the window and a phone's keyboard.
const KEYBOARD_GAP: float = 8.0
## `_outside` while nothing is pressed outside the window, and for the mouse.
const NOBODY: int = -2
const MOUSE: int = -1

var _item: ItemKind
var _most: int = 1
## The pointer that went down outside the window. The dialog closes when it is let go, so
## the same press can't reach what lies behind.
var _outside: int = NOBODY

@onready var _dim: Control = $Dim
@onready var _window: Control = $Window
@onready var _icon: TextureRect = $Window/Rows/Title/Icon
@onready var _name: Label = $Window/Rows/Title/Name
@onready var _slider: TouchSlider = $Window/Rows/Amount/Slider
@onready var _field: LineEdit = $Window/Rows/Amount/Field
@onready var _cancel: Button = $Window/Rows/Buttons/Cancel
@onready var _drop: Button = $Window/Rows/Buttons/Drop
@onready var _has_keyboard: bool = DisplayServer.has_feature(
	DisplayServer.FEATURE_VIRTUAL_KEYBOARD
)


## The number in what was typed: digits only, at most `most`, 0 for none.
static func number_in(text: String, most: int) -> int:
	var number: int = 0
	for letter: String in text:
		if letter >= "0" and letter <= "9":
			number = mini(number * 10 + letter.to_int(), most)
	return number


## Top of a window `height` pixels high in the middle of the view, or above a keyboard.
static func window_top(view: float, height: float, keyboard: float) -> float:
	var middle: float = (view - height) / 2.0
	if keyboard <= 0.0:
		return middle
	return maxf(0.0, minf(middle, view - keyboard - KEYBOARD_GAP - height))


func _ready() -> void:
	hide()
	set_process(false)
	set_process_input(false)
	_dim.gui_input.connect(_on_dim_gui_input)
	_slider.value_changed.connect(_on_slider_value_changed)
	_field.text_changed.connect(_on_field_text_changed)
	_field.text_submitted.connect(func(_text: String) -> void: _choose())
	_cancel.pressed.connect(close)
	_drop.pressed.connect(_choose)


func _process(_delta: float) -> void:
	follow_keyboard(DisplayServer.virtual_keyboard_get_height() if _has_keyboard else 0)


## A field being typed in would use up Esc itself.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


## `most` is how many there are. With `type_now` the number is ready to be typed over; on a
## phone that would open the keyboard unasked.
func open(item: ItemKind, most: int, type_now: bool) -> void:
	if visible or most < 1:
		return
	_item = item
	_most = most
	_outside = NOBODY
	_icon.texture = item.icon
	_name.text = "Drop %s" % item.name
	_slider.max_value = most
	_slider.editable = most > 1
	_set_amount(most)
	show()
	set_process(true)
	set_process_input(true)
	follow_keyboard(0)
	if type_now:
		_field.grab_focus()
		_field.edit()
		_field.select_all()
	opened_changed.emit(true)


func close() -> void:
	if not visible:
		return
	hide()
	set_process(false)
	set_process_input(false)
	if _has_keyboard:
		DisplayServer.virtual_keyboard_hide()
	opened_changed.emit(false)


## Keeps the window above a phone's keyboard, `height` window pixels high.
func follow_keyboard(height: int) -> void:
	var scale_now: float = get_viewport().get_final_transform().get_scale().y
	var view: Vector2 = get_viewport().get_visible_rect().size
	_window.position = Vector2(
		(view.x - _window.size.x) / 2.0, window_top(view.y, _window.size.y, height / scale_now)
	)


func _choose() -> void:
	# The field reports a change at the end of the frame, which Enter can come before.
	var amount: int = number_in(_field.text, _most)
	if not visible or amount < 1:
		return
	close()
	chosen.emit(_item, amount)


func _set_amount(amount: int) -> void:
	_drop.disabled = amount < 1
	_slider.set_value_no_signal(maxi(amount, 1))
	_field.text = str(amount)


func _on_slider_value_changed(value: float) -> void:
	_set_amount(roundi(value))


func _on_field_text_changed(text: String) -> void:
	var number: int = number_in(text, _most)
	var caret: int = _field.caret_column
	_set_amount(number)
	if number == 0 and not "0" in text:
		_field.text = ""
	_field.caret_column = _field.text.length() if _field.text != text else caret


func _on_dim_gui_input(event: InputEvent) -> void:
	# Godot also makes mouse events from the first finger; the real touch follows them.
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseButton:
		var button: InputEventMouseButton = event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT:
			_pointer_changed(MOUSE, button.pressed, button.canceled)
	elif event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		_pointer_changed(touch.index, touch.pressed, touch.canceled)


func _pointer_changed(pointer: int, pressed: bool, canceled: bool) -> void:
	if pressed:
		_outside = pointer
	elif pointer == _outside:
		_outside = NOBODY
		if not canceled:
			close()
