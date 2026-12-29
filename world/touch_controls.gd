class_name TouchControls
extends CanvasLayer
## The joystick and the jump button: gives them the size the player chose and places them,
## clear of the screen's edges and of a phone's notch.
##
## In the static functions `insets` is the space to keep free at the left, top, right and
## bottom (`SafeArea`), `ring` is the distance across the joystick's ring, and `factor` is
## how many times larger than at 100% the controls are.

@export var tuning: TouchTuning

var _is_editing: bool = false
## The joystick's mode from before editing.
var _own_mode: VirtualJoystick.VisibilityMode

@onready var _settings: GameSettings = get_node(^"/root/Settings")
@onready var _joystick: TouchJoystick = $VirtualJoystick
@onready var _jump_button: TouchScreenButton = $JumpCorner/JumpButton


func _ready() -> void:
	_settings.changed.connect(place)
	get_viewport().size_changed.connect(place)
	place()


func _exit_tree() -> void:
	_settings.changed.disconnect(place)
	get_viewport().size_changed.disconnect(place)


## Where a thumb starts the joystick. It reaches the screen's edges, also beside a notch.
static func joystick_area(numbers: TouchTuning, view: Vector2, insets: Vector4) -> Rect2:
	var top: float = numbers.area_top - insets.w
	return Rect2(0.0, top, insets.x + view.x - numbers.area_free_right, view.y - top)


## Where the ring's middle may be, from the top left of `area`. At the top the ring may
## reach out of the area.
static func ring_limits(area: Rect2, view: Vector2, insets: Vector4, ring: float) -> Rect2:
	var half: float = ring / 2.0
	var from: Vector2 = Vector2(maxf(area.position.x, insets.x + half), area.position.y)
	var to: Vector2 = Vector2(
		minf(area.end.x, view.x - insets.z - half),
		minf(area.end.y, view.y - insets.w - half)
	)
	return Rect2(from - area.position, to - from)


static func jump_rect(
	numbers: TouchTuning, view: Vector2, insets: Vector4, factor: float
) -> Rect2:
	var side: float = numbers.jump_size * factor
	var gap: Vector2 = Vector2(
		maxf(numbers.edge_gap, insets.z + numbers.notch_gap),
		maxf(numbers.edge_gap, insets.w + numbers.notch_gap)
	)
	return Rect2(view - gap - Vector2(side, side), Vector2(side, side))


## Sizes and places both controls again, from the settings, the view and its safe area.
func place() -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size
	var insets: Vector4 = SafeArea.current(get_viewport())
	var factor: float = _settings.touch_size() / 100.0
	var ring: float = tuning.joystick_size * factor
	var area: Rect2 = joystick_area(tuning, view, insets)
	_joystick.joystick_size = ring
	_joystick.tip_size = tuning.tip_size * factor
	_joystick.position = area.position
	_joystick.size = area.size
	_joystick.limits = ring_limits(area, view, insets, ring)
	_jump_button.scale = Vector2(factor, factor)
	# `JumpCorner` is the view's bottom right corner.
	_jump_button.position = jump_rect(tuning, view, insets, factor).position - view


## While on, the joystick shows at rest, so the player can see its size.
func set_editing(on: bool) -> void:
	if on == _is_editing:
		return
	_is_editing = on
	if on:
		_own_mode = _joystick.visibility_mode
		_joystick.visibility_mode = VirtualJoystick.VISIBILITY_ALWAYS
	else:
		_joystick.visibility_mode = _own_mode


## The jump button's top edge, from the top of the view.
func jump_top() -> float:
	return _jump_button.global_position.y
