class_name TouchPage
extends PanelContainer
## The menu's page for touch controls: a bar across the top of the screen with a slider for
## their size, a hint, Reset and Back. The real controls stand below it and change while the
## slider moves; the scene that holds the menu shows them and lets the player drag them.

signal back_chosen

## Space around the buttons, inside the safe area.
const SPACE: float = 16.0
## Percent between two places of the slider.
const STEP: float = 5.0
## The hint is left out where it has less room, in game pixels.
const HINT_ROOM: float = 200.0

## The size is written once a drag ends, not at each step of it.
var _is_dragging: bool = false

@onready var _settings: GameSettings = get_node(^"/root/Settings")
@onready var _slider: TouchSlider = $Row/Slider
@onready var _percent: Label = $Row/Percent
@onready var _space: Control = $Row/Space
@onready var _hint: Label = $Row/Space/Hint
@onready var _reset: Button = $Row/Reset
@onready var _back: Button = $Row/Back


func _ready() -> void:
	_slider.min_value = GameSettings.LEAST_TOUCH_SIZE
	_slider.max_value = GameSettings.MOST_TOUCH_SIZE
	_slider.step = STEP
	_show_size()
	_slider.value_changed.connect(_on_slider_value_changed)
	_slider.drag_started.connect(_on_slider_drag_started)
	_slider.drag_ended.connect(_on_slider_drag_ended)
	_slider.draw.connect(_on_slider_draw)
	_space.resized.connect(_fit_hint)
	_fit_hint()
	_reset.pressed.connect(_settings.reset)
	_reset.button_up.connect(_drop_hidden_focus.bind(_reset))
	_back.pressed.connect(back_chosen.emit)
	_settings.changed.connect(_show_size)
	get_viewport().size_changed.connect(_keep_clear)


func _exit_tree() -> void:
	_settings.changed.disconnect(_show_size)
	get_viewport().size_changed.disconnect(_keep_clear)


## `highlight` marks the slider, for keys and gamepads.
func open_page(highlight: bool) -> void:
	_keep_clear()
	show()
	if highlight:
		first().grab_focus()


func close_page() -> void:
	hide()
	# Hidden under a finger, the slider may not report the end of the drag.
	_end_drag()


## The control to highlight first.
func first() -> Control:
	return _slider


func _show_size() -> void:
	_slider.set_value_no_signal(_settings.touch_size())
	_percent.text = "%d%%" % _settings.touch_size()


## Keeps the buttons clear of a phone's notch and rounded corners.
func _keep_clear() -> void:
	var insets: Vector4 = SafeArea.current(get_viewport())
	# Each page has its own copy of this box (local to scene).
	var box: StyleBox = get_theme_stylebox(&"panel")
	box.content_margin_left = SPACE + insets.x
	box.content_margin_top = SPACE + insets.y
	box.content_margin_right = SPACE + insets.z


func _fit_hint() -> void:
	_hint.visible = _space.size.x >= HINT_ROOM


func _end_drag() -> void:
	if _is_dragging:
		_is_dragging = false
		_settings.save()


## A click gives a control focus without showing it. A key would then change something that
## isn't shown as chosen.
func _drop_hidden_focus(control: Control) -> void:
	if not control.has_focus(true):
		control.release_focus()


func _on_slider_value_changed(value: float) -> void:
	_settings.set_touch_size(roundi(value), not _is_dragging)


func _on_slider_drag_started() -> void:
	_is_dragging = true


func _on_slider_drag_ended(_value_changed: bool) -> void:
	_end_drag()
	_drop_hidden_focus(_slider)


## Godot's slider has no focus frame of its own, so it gets the buttons' one.
func _on_slider_draw() -> void:
	if _slider.has_focus(true):
		var frame: StyleBox = get_theme_stylebox(&"focus", &"Button")
		_slider.draw_style_box(frame, Rect2(Vector2.ZERO, _slider.size))
