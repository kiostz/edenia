class_name TopBar
extends CanvasLayer
## The bar across the top of the screen. Dragging it down makes room for a panel above
## it; tapping it closes or opens that panel. It says what happened; the scene that holds
## it places the panel and decides what the buttons do.

## The bar, the screen or its safe area changed: ask for the new places.
signal moved
signal menu_pressed
signal chat_pressed

enum State { IDLE, PRESSED, DRAGGING }

## `_pointer` for the mouse. Fingers count from 0.
const MOUSE: int = -1
## Space beside the buttons, inside the safe area.
const EDGE_GAP: float = 16.0

@export var tuning: TopBarTuning

## The panel height the player chose. Only a drag or a tap changes it, so the panel
## returns to it after making room for something.
var _wanted: float = 0.0
## The panel height that fits now.
var _shown: float = 0.0
## Where the next tap opens the panel to.
var _remembered: float = 0.0
## The lowest place the bar's bottom edge may reach, besides the edge of the screen.
var _lowest: float = INF
## Space to keep free: left, top, right, bottom.
var _insets: Vector4 = Vector4.ZERO
var _view: Vector2 = Vector2.ZERO

var _state: State = State.IDLE
var _pointer: int = MOUSE
## Where the bar was grabbed, from its own top left.
var _grab: Vector2 = Vector2.ZERO
var _on_button: bool = false

@onready var _cap: ColorRect = $Cap
@onready var _bar: Panel = $Bar
@onready var _grip: Panel = $Bar/Grip
@onready var _buttons: HBoxContainer = $Bar/Buttons
@onready var _menu_button: Button = $Bar/Buttons/MenuButton
@onready var _chat_button: Button = $Bar/Buttons/ChatButton
@onready var _note: Label = $Bar/Buttons/Space/Note


## True once a pointer has moved far enough to be dragging instead of tapping.
static func is_drag(distance: Vector2, limit: float) -> bool:
	return distance.length() >= limit


## The part of the `wanted` panel height that fits between the top inset and `lowest`,
## with the bar below it.
static func shown_height(
	wanted: float, lowest: float, inset_top: float, bar_height: float
) -> float:
	return clampf(wanted, 0.0, maxf(0.0, lowest - inset_top - bar_height))


func _ready() -> void:
	_remembered = tuning.first_height
	_bar.offset_bottom = tuning.bar_height
	_bar.gui_input.connect(_on_bar_gui_input)
	_menu_button.pressed.connect(menu_pressed.emit)
	_chat_button.pressed.connect(chat_pressed.emit)
	_note.resized.connect(_update_grip)
	get_viewport().size_changed.connect(_on_view_size_changed)
	_on_view_size_changed()


func _exit_tree() -> void:
	get_viewport().size_changed.disconnect(_on_view_size_changed)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_cancel()


## Keeps the bar's bottom edge at or above `lowest`. INF means no limit.
func set_lowest(lowest: float) -> void:
	_lowest = lowest
	_layout()


## A line of text beside the menu button.
func set_note(text: String) -> void:
	_note.text = text
	_update_grip()


func show_chat_button(is_shown: bool) -> void:
	_chat_button.visible = is_shown


func panel_height() -> float:
	return _shown


## Height of the strip above the bar and panel that a notch may cover.
func top_inset() -> float:
	return _insets.y


## Bottom edge of the bar now.
func bottom() -> float:
	return closed_bottom() + _shown


## Bottom edge of the bar with the panel closed.
func closed_bottom() -> float:
	return _insets.y + tuning.bar_height


func _on_view_size_changed() -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size
	var insets: Vector4 = SafeArea.current(get_viewport())
	var changed: bool = view != _view or insets != _insets
	_view = view
	_insets = insets
	_cap.offset_bottom = _insets.y
	_cap.visible = _insets.y > 0.0
	_buttons.offset_left = _insets.x + EDGE_GAP
	_buttons.offset_right = -_insets.z - EDGE_GAP
	_layout(changed)


## Places the bar, and reports it when something changed.
func _layout(changed: bool = false) -> void:
	var shown: float = _fitting(_wanted)
	if shown == _shown and not changed:
		return
	_shown = shown
	_bar.position.y = _insets.y + _shown
	moved.emit()


## A note as long as half the bar would run through the grip.
func _update_grip() -> void:
	var font: Font = _note.get_theme_font(&"font")
	var font_size: int = _note.get_theme_font_size(&"font_size")
	var width: float = font.get_string_size(_note.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
	_grip.visible = _note.global_position.x + width < _grip.global_position.x


func _fitting(height: float) -> float:
	return shown_height(height, minf(_view.y, _lowest), _insets.y, tuning.bar_height)


func _on_bar_gui_input(event: InputEvent) -> void:
	# Godot also makes mouse events from the first finger. Counting those would move the
	# bar twice.
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseMotion:
		_pointer_moved(MOUSE, (event as InputEventMouseMotion).position)
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event as InputEventScreenDrag
		_pointer_moved(drag.index, drag.position)
	elif event is InputEventMouseButton:
		var button: InputEventMouseButton = event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT:
			_pointer_changed(MOUSE, button.position, button.pressed, button.canceled)
	elif event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		_pointer_changed(touch.index, touch.position, touch.pressed, touch.canceled)


func _pointer_changed(pointer: int, at: Vector2, pressed: bool, canceled: bool) -> void:
	if _state != State.IDLE and pointer != _pointer:
		return
	if pressed:
		_state = State.PRESSED
		_pointer = pointer
		_grab = at
		_on_button = _is_on_button(at)
	elif canceled:
		_cancel()
	elif _state == State.PRESSED:
		_state = State.IDLE
		if not _on_button:
			_tap()
	elif _state == State.DRAGGING:
		_end_drag()


## `at` is measured from the bar, which moves along. So past a limit the bar waits until
## the pointer is back where it grabbed the bar.
func _pointer_moved(pointer: int, at: Vector2) -> void:
	if _state == State.IDLE or pointer != _pointer:
		return
	if _state == State.PRESSED:
		if not is_drag(at - _grab, tuning.drag_start):
			return
		_state = State.DRAGGING
		_drop_button_press()
	_wanted = _fitting(_shown + at.y - _grab.y)
	_layout()


func _tap() -> void:
	_wanted = 0.0 if _shown > 0.0 else _remembered
	_layout()


func _end_drag() -> void:
	_state = State.IDLE
	if _wanted >= tuning.least_remembered:
		_remembered = _wanted


## Ends a press or drag without a tap.
func _cancel() -> void:
	if _state == State.PRESSED:
		_state = State.IDLE
		_drop_button_press()
	elif _state == State.DRAGGING:
		_end_drag()


## What Godot's own scrolling containers send: a button that gets it doesn't fire.
func _drop_button_press() -> void:
	_bar.propagate_notification(Control.NOTIFICATION_SCROLL_BEGIN)


func _is_on_button(at: Vector2) -> bool:
	var place: Vector2 = _bar.get_global_transform() * at
	for child: Node in _buttons.get_children():
		var button: BaseButton = child as BaseButton
		if button != null and button.visible and button.get_global_rect().has_point(place):
			return true
	return false
