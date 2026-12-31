class_name TouchControls
extends CanvasLayer
## The joystick and the jump button: gives them the size and places the player chose, clear
## of the screen's edges and of a phone's notch, and lets the player drag them.
##
## In the static functions `insets` is the space to keep free at the left, top, right and
## bottom (`SafeArea`), `ring` is the distance across the joystick's ring, and `factor` is
## how many times larger than at 100% the controls are. `side` is the width of a control at
## that size: the joystick's ring or the jump button.

const JOYSTICK: String = "joystick"
const JUMP: String = "jump"
const NOTHING: String = ""

@export var tuning: TouchTuning

var _is_editing: bool = false
var _view: Vector2
var _insets: Vector4
## Width and middle of each control now, in the view.
var _sides: Dictionary[String, float] = {}
var _middles: Dictionary[String, Vector2] = {}
## The control that follows a finger, where it was, and from the finger to its middle.
var _dragged: String = NOTHING
var _dragged_from: Vector2
var _grip: Vector2
## Bottom edge of what lies over the top of the view.
var _covered: float = 0.0
## What else takes presses in front of the jump button.
var _taken: Array[Rect2] = []
## Where neither control may be dragged to, besides onto the other one.
var _kept_free: Rect2 = Rect2()
## The part of the jump button that takes presses.
var _jump_shape: ConvexPolygonShape2D = ConvexPolygonShape2D.new()
## The joystick's mode from before editing.
var _own_mode: VirtualJoystick.VisibilityMode

@onready var _settings: GameSettings = get_node(^"/root/Settings")
@onready var _joystick: TouchJoystick = $VirtualJoystick
@onready var _jump_button: TouchScreenButton = $JumpCorner/JumpButton
@onready var _shade: ColorRect = $Shade
@onready var _mover: TouchMover = $Mover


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


static func square(middle: Vector2, side: float) -> Rect2:
	return Rect2(middle - Vector2(side, side) / 2.0, Vector2(side, side))


## The point in the view that a place from the settings means.
static func middle_of(saved: Vector2i, view: Vector2) -> Vector2:
	var from_left: float = float(saved.x) if saved.x > 0 else view.x + saved.x
	return Vector2(from_left, view.y - saved.y)


## The other way round, in whole pixels, from the nearest side edge and the bottom.
static func place_of(middle: Vector2, view: Vector2) -> Vector2i:
	var x: float = middle.x if middle.x <= view.x / 2.0 else middle.x - view.x
	return Vector2i(roundi(x), roundi(view.y - middle.y))


## `middle`, moved in just enough that the control keeps its gap to every edge.
static func keep_in(
	numbers: TouchTuning, middle: Vector2, side: float, view: Vector2, insets: Vector4
) -> Vector2:
	var gap: float = numbers.screen_gap + side / 2.0
	return middle.clamp(
		Vector2(insets.x + gap, insets.y + numbers.top_gap + side / 2.0),
		Vector2(view.x - insets.z - gap, view.y - insets.w - gap)
	)


## The joystick's area around the ring. It stops at the view's edges and at `top`, and the
## ring goes on alone.
static func area_around(middle: Vector2, size: Vector2, top: float, view: Vector2) -> Rect2:
	return Rect2((middle - size / 2.0).clamp(Vector2(0.0, top), view - size), size)


## What is left of `area` when it gives way to the jump button: the largest part beside the
## button that holds the ring's middle.
static func area_beside(area: Rect2, button: Rect2, middle: Vector2) -> Rect2:
	if not area.intersects(button):
		return area
	var parts: Array[Rect2] = [
		Rect2(area.position, Vector2(button.position.x - area.position.x, area.size.y)),
		Rect2(button.end.x, area.position.y, area.end.x - button.end.x, area.size.y),
		Rect2(area.position, Vector2(area.size.x, button.position.y - area.position.y)),
		Rect2(area.position.x, button.end.y, area.size.x, area.end.y - button.end.y),
	]
	var best: Rect2 = Rect2()
	var best_holds: bool = false
	for part: Rect2 in parts:
		if part.size.x <= 0.0 or part.size.y <= 0.0:
			continue
		var holds: bool = part.has_point(middle)
		if (holds and not best_holds) or (holds == best_holds and part.get_area() > best.get_area()):
			best = part
			best_holds = holds
	return best


func _ready() -> void:
	_jump_button.shape = _jump_shape
	_jump_button.shape_centered = false
	_mover.pressed.connect(_on_mover_pressed)
	_mover.dragged.connect(_on_mover_dragged)
	_mover.released.connect(_on_mover_released)
	_settings.changed.connect(place)
	get_viewport().size_changed.connect(place)
	place()


func _exit_tree() -> void:
	_settings.changed.disconnect(place)
	get_viewport().size_changed.disconnect(place)


## Sizes and places both controls again, from the settings, the view and its safe area. A
## control that is being dragged stays with its finger.
func place() -> void:
	_view = get_viewport().get_visible_rect().size
	_insets = SafeArea.current(get_viewport())
	var factor: float = _settings.touch_size() / 100.0
	_sides[JOYSTICK] = tuning.joystick_size * factor
	_sides[JUMP] = tuning.jump_size * factor
	_joystick.joystick_size = _sides[JOYSTICK]
	_joystick.tip_size = tuning.tip_size * factor
	_jump_button.scale = Vector2(factor, factor)
	for control: String in GameSettings.TOUCH_CONTROLS:
		var saved: Vector2i = _settings.touch_place(control)
		if control == _dragged:
			_middles[control] = _keep_in(control, _middles[control])
		elif saved != Vector2i.ZERO:
			_middles[control] = _keep_in(control, middle_of(saved, _view))
		elif control == JOYSTICK:
			_middles[control] = joystick_area(tuning, _view, _insets).get_center()
		else:
			_middles[control] = jump_rect(tuning, _view, _insets, factor).get_center()
	_show_places()


## While on, the joystick and its area show at rest, and a finger drags both controls.
func set_editing(on: bool) -> void:
	if on == _is_editing:
		return
	_is_editing = on
	_shade.visible = on
	# Hidden during a drag, it reports the end of it.
	_mover.visible = on
	if on:
		_own_mode = _joystick.visibility_mode
		_joystick.visibility_mode = VirtualJoystick.VISIBILITY_ALWAYS
	else:
		_joystick.visibility_mode = _own_mode


## `bottom` is the bottom edge of what lies over the top of the view. The jump button takes
## no press above it: a `TouchScreenButton` also reacts to a press on something over it.
func set_covered(bottom: float) -> void:
	_covered = bottom
	_shape_jump_button()


## `parts` of the view lie over the jump button and take its presses.
func set_taken(parts: Array[Rect2]) -> void:
	_taken = parts
	_shape_jump_button()


## Whether a finger at `at` in the view is for the joystick or the jump button.
func takes(at: Vector2) -> bool:
	return visible and (
		_joystick.get_global_rect().has_point(at) or square(_middles[JUMP], _sides[JUMP]).has_point(at)
	)


## Neither control can be dragged onto `part` of the view.
func keep_free(part: Rect2) -> void:
	_kept_free = part


## Puts both controls on the screen, from their middles.
func _show_places() -> void:
	var ring: Vector2 = _middles[JOYSTICK]
	var button: Rect2 = square(_middles[JUMP], _sides[JUMP])
	var whole: Vector2 = joystick_area(tuning, _view, _insets).size
	var area: Rect2 = area_around(ring, whole, _insets.y + tuning.top_gap, _view)
	area = area_beside(area, button, ring)
	_joystick.position = area.position
	_joystick.size = area.size
	# Where the ring shows at rest.
	_joystick.initial_offset_ratio = (ring.clamp(area.position, area.end) - area.position) / area.size
	_joystick.limits = ring_limits(area, _view, _insets, _sides[JOYSTICK])
	_shade.position = area.position
	_shade.size = area.size
	# `JumpCorner` is the view's bottom right corner.
	_jump_button.position = button.position - _view
	_shape_jump_button()


## Leaves the covered part of the jump button out of the shape that takes presses. The
## button keeps its action: taken away under a finger, the jump would stay pressed.
func _shape_jump_button() -> void:
	var whole: Rect2 = square(_middles[JUMP], _sides[JUMP])
	var free: Rect2 = area_beside(whole, Rect2(0.0, 0.0, _view.x, _covered), whole.get_center())
	for part: Rect2 in _taken:
		free = area_beside(free, part, whole.get_center())
	if free.has_area():
		var from: Vector2 = (free.position - whole.position) / _jump_button.scale
		var to: Vector2 = (free.end - whole.position) / _jump_button.scale
		_jump_shape.points = PackedVector2Array([
			from, Vector2(to.x, from.y), to, Vector2(from.x, to.y),
		])
	else:
		# Far off the screen. An empty shape would print an error at each press.
		_jump_shape.points = PackedVector2Array([
			Vector2(-99999.0, -99999.0), Vector2(-99998.0, -99999.0), Vector2(-99999.0, -99998.0),
		])


func _keep_in(control: String, middle: Vector2) -> Vector2:
	return keep_in(tuning, middle, _sides[control], _view, _insets)


## Where `control` will stand once `middle` is kept in the settings, in whole pixels. Used
## during the drag too, so letting go never moves it onto the other control.
func _as_kept(control: String, middle: Vector2) -> Vector2:
	return _keep_in(control, middle_of(place_of(_keep_in(control, middle), _view), _view))


func _other(control: String) -> String:
	return JUMP if control == JOYSTICK else JOYSTICK


## The control under a finger, the nearer one of two, or `NOTHING`.
func _control_at(at: Vector2) -> String:
	var found: String = NOTHING
	for control: String in GameSettings.TOUCH_CONTROLS:
		var side: float = maxf(_sides[control], tuning.least_grab)
		if not square(_middles[control], side).has_point(at):
			continue
		if found == NOTHING or at.distance_to(_middles[control]) < at.distance_to(_middles[found]):
			found = control
	return found


func _on_mover_pressed(at: Vector2) -> void:
	_dragged = _control_at(at)
	if _dragged != NOTHING:
		_dragged_from = _as_kept(_dragged, _middles[_dragged])
		_grip = _middles[_dragged] - at


## Beside the other control and the hotbar it waits until the finger is past them. If they
## already meet, as after a larger size, it may move, or it could never get away.
func _on_mover_dragged(to: Vector2) -> void:
	if _dragged == NOTHING:
		return
	var middle: Vector2 = _as_kept(_dragged, to + _grip)
	var side: float = _sides[_dragged]
	var other: Rect2 = square(_middles[_other(_dragged)], _sides[_other(_dragged)])
	for part: Rect2 in [other, _kept_free] as Array[Rect2]:
		if (
			square(middle, side).intersects(part)
			and not square(_middles[_dragged], side).intersects(part)
		):
			return
	_middles[_dragged] = middle
	_show_places()


func _on_mover_released() -> void:
	if _dragged == NOTHING:
		return
	var control: String = _dragged
	_dragged = NOTHING
	if _as_kept(control, _middles[control]) != _dragged_from:
		_settings.set_touch_place(control, place_of(_middles[control], _view))
	# Also for a press without a drag, and after a Reset during one.
	place()
