extends Node2D
## Automatic checks of the touch controls: where the joystick and the jump button go for
## each view, notch and size, and walking with simulated fingers on the real map. A wrong
## result is a push_error(), which `smoke` catches. A real notch and thumbs are not
## covered here.

const TUNING: TouchTuning = preload("res://world/touch_tuning.tres")
## The size comes from here, never from the player's own settings.
const SETTINGS_FILE: String = "user://test_settings.cfg"
const TICK: float = 1.0 / 60.0
## Physics ticks to wait until everything has its place.
const SETTLE_TICKS: int = 2
## Open ground with nothing beside it.
const OPEN_GROUND: Vector2 = Vector2(160.0, 352.0)
## In percent: the ends of the slider, today's size, and one in between.
const SIZES: Array[int] = [75, 100, 115, 150]
const DIRECTIONS: Array[Vector2] = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]

var _checks: int = 0
var _finished: bool = false

@onready var _settings: GameSettings = get_node(^"/root/Settings")
@onready var _player: Player = $TestplaySmallMap/Sorted/Player
@onready var _touch_controls: TouchControls = $TestplaySmallMap/LevelHud/TouchControls
@onready var _joystick: TouchJoystick = $TestplaySmallMap/LevelHud/TouchControls/VirtualJoystick
@onready var _jump_button: TouchScreenButton = $TestplaySmallMap/LevelHud/TouchControls/JumpCorner/JumpButton


func _ready() -> void:
	# Headless frames can run faster than physics ticks; keep them one to one.
	Engine.max_fps = Engine.physics_ticks_per_second
	_delete_file()
	_settings.use_file(SETTINGS_FILE)
	_player.set_physics_process(false)
	# Without a touch screen the joystick is hidden otherwise, and takes no finger.
	_joystick.visibility_mode = VirtualJoystick.VISIBILITY_ALWAYS
	_check_known_places()
	_check_all_places()
	_run()


func _exit_tree() -> void:
	_delete_file()
	if not _finished:
		push_error("touch controls: the checks did not finish")


func _delete_file() -> void:
	if FileAccess.file_exists(SETTINGS_FILE):
		DirAccess.remove_absolute(SETTINGS_FILE)


func _run() -> void:
	await _ticks(SETTLE_TICKS)
	for size: int in [75, 100, 150]:
		_settings.set_touch_size(size)
		await _ticks(1)
		_check_nodes(size)
		await _check_fingers(size)
	await _check_held()
	_check_editing()
	_finished = true
	print("touch controls: %d checks done in %d frames" % [_checks, Engine.get_process_frames()])


func _expect(passed: bool, what: String) -> void:
	_checks += 1
	if not passed:
		push_error("touch controls: " + what)


func _ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


# The places, without nodes


func _expect_places(
	view: Vector2, insets: Vector4, size: int, area: Rect2, middle: Vector2, jump: Rect2
) -> void:
	var what: String = "%s, %s, %s" % [view, insets, size]
	var factor: float = size / 100.0
	var got_area: Rect2 = TouchControls.joystick_area(TUNING, view, insets)
	_expect(got_area.is_equal_approx(area), "%s: the joystick's area is %s" % [what, got_area])
	var limits: Rect2 = TouchControls.ring_limits(got_area, view, insets, TUNING.joystick_size * factor)
	var corner: Vector2 = Vector2(0.0, got_area.size.y)
	var got_middle: Vector2 = got_area.position + corner.clamp(limits.position, limits.end)
	_expect(got_middle.is_equal_approx(middle), "%s: the ring's middle is %s" % [what, got_middle])
	var got_jump: Rect2 = TouchControls.jump_rect(TUNING, view, insets, factor)
	_expect(got_jump.is_equal_approx(jump), "%s: the jump button is %s" % [what, got_jump])


func _check_known_places() -> void:
	var view: Vector2 = Vector2(1152.0, 648.0)
	var area: Rect2 = Rect2(0.0, 447.0, 421.0, 201.0)
	_expect_places(view, Vector4.ZERO, 75, area, Vector2(25.875, 622.125), Rect2(1032.0, 528.0, 72.0, 72.0))
	_expect_places(view, Vector4.ZERO, 100, area, Vector2(34.5, 613.5), Rect2(1008.0, 504.0, 96.0, 96.0))
	_expect_places(view, Vector4.ZERO, 150, area, Vector2(51.75, 596.25), Rect2(960.0, 456.0, 144.0, 144.0))
	_expect_places(
		Vector2(1404.0, 648.0), Vector4.ZERO, 150,
		Rect2(0.0, 447.0, 673.0, 201.0), Vector2(51.75, 596.25), Rect2(1212.0, 456.0, 144.0, 144.0)
	)
	_expect_places(
		view, Vector4(98.0, 0.0, 98.0, 35.0), 150,
		Rect2(0.0, 412.0, 519.0, 236.0), Vector2(149.75, 561.25), Rect2(894.0, 453.0, 144.0, 144.0)
	)


func _check_all_places() -> void:
	var notches: Array[Vector4] = [
		Vector4.ZERO, Vector4(98.0, 0.0, 98.0, 35.0),
		Vector4(98.0, 0.0, 0.0, 0.0), Vector4(0.0, 0.0, 98.0, 0.0),
	]
	for view: Vector2 in [Vector2(1152.0, 648.0), Vector2(1404.0, 648.0), Vector2(1152.0, 1152.0)]:
		for insets: Vector4 in notches:
			for size: int in SIZES:
				_check_place(view, insets, size)


func _check_place(view: Vector2, insets: Vector4, size: int) -> void:
	var what: String = "%s, %s, %s" % [view, insets, size]
	var factor: float = size / 100.0
	var ring: float = TUNING.joystick_size * factor
	var free: Rect2 = Rect2(insets.x, insets.y, view.x - insets.x - insets.z, view.y - insets.y - insets.w)
	var area: Rect2 = TouchControls.joystick_area(TUNING, view, insets)
	var limits: Rect2 = TouchControls.ring_limits(area, view, insets, ring)
	_expect(limits.size.x > 0.0 and limits.size.y > 0.0, "%s: the limits are %s" % [what, limits])
	for corner: Vector2 in [Vector2.ZERO, Vector2(1.0, 0.0), Vector2(0.0, 1.0), Vector2.ONE]:
		var middle: Vector2 = area.position + (area.size * corner).clamp(limits.position, limits.end)
		var circle: Rect2 = Rect2(middle, Vector2.ZERO).grow(ring / 2.0)
		_expect(free.grow(0.01).encloses(circle), "%s: the ring from corner %s is at %s" % [what, corner, circle])
	var inside: Vector2 = limits.get_center()
	_expect(inside.clamp(limits.position, limits.end) == inside, what + ": a press inside the limits moves")
	var jump: Rect2 = TouchControls.jump_rect(TUNING, view, insets, factor)
	_expect(free.encloses(jump), "%s: the jump button is at %s" % [what, jump])
	_expect(not area.intersects(jump), what + ": the joystick's area and the jump button overlap")


# The real nodes


func _check_nodes(size: int) -> void:
	var view: Vector2 = get_viewport_rect().size
	var factor: float = size / 100.0
	var area: Rect2 = TouchControls.joystick_area(TUNING, view, Vector4.ZERO)
	_expect(_joystick.get_global_rect().is_equal_approx(area), "%s: the joystick is at %s" % [size, _joystick.get_global_rect()])
	_expect(is_equal_approx(_joystick.joystick_size, 69.0 * factor), "%s: the ring is %s" % [size, _joystick.joystick_size])
	_expect(is_equal_approx(_joystick.tip_size, 50.0 * factor), "%s: the tip is %s" % [size, _joystick.tip_size])
	_expect(_jump_button.scale.is_equal_approx(Vector2.ONE * factor), "%s: the jump button is %s times" % [size, _jump_button.scale])
	var jump: Rect2 = TouchControls.jump_rect(TUNING, view, Vector4.ZERO, factor)
	_expect(_jump_button.global_position.is_equal_approx(jump.position), "%s: the jump button is at %s" % [size, _jump_button.global_position])
	var picture: Vector2 = _jump_button.texture_normal.get_size() * _jump_button.scale
	_expect(picture.is_equal_approx(jump.size), "%s: the jump button's picture is %s" % [size, picture])
	_expect(is_equal_approx(_touch_controls.jump_top(), jump.position.y), "%s: jump_top() is %s" % [size, _touch_controls.jump_top()])


## Positions are in game pixels; real events carry window pixels.
func _in_window(at: Vector2) -> Vector2:
	return get_viewport().get_final_transform() * at


func _finger(at: Vector2, pressed: bool) -> void:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.position = _in_window(at)
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _finger_move(from: Vector2, to: Vector2) -> void:
	var event: InputEventScreenDrag = InputEventScreenDrag.new()
	event.position = _in_window(to)
	event.relative = event.position - _in_window(from)
	Input.parse_input_event(event)
	Input.flush_buffered_events()


## Runs one of the player's own ticks from open ground and compares its direction.
func _expect_walk(direction: Vector2, what: String) -> void:
	_player.position = OPEN_GROUND
	_player._physics_process(TICK)
	var wanted: Vector2 = direction * _player.tuning.walk_speed
	_expect(_player.velocity.distance_to(wanted) < 0.01, "%s: walks %s, not %s" % [what, _player.velocity, wanted])


func _check_fingers(size: int) -> void:
	var area: Rect2 = _joystick.get_global_rect()
	var half: float = _joystick.joystick_size / 2.0
	var presses: Dictionary[String, Vector2] = {
		"the left edge": Vector2(area.position.x + 1.0, area.get_center().y),
		"the bottom": Vector2(area.get_center().x, area.end.y - 1.0),
		"the corner": Vector2(area.position.x + 1.0, area.end.y - 1.0),
		"the middle": area.get_center(),
	}
	for where: String in presses:
		var press: Vector2 = presses[where]
		var middle: Vector2 = Vector2(maxf(press.x, half), minf(press.y, area.end.y - half))
		var what: String = "%d, a press at %s" % [size, where]
		_finger(press, true)
		await _ticks(1)
		_expect_walk(Vector2.ZERO, what)
		var at: Vector2 = press
		for direction: Vector2 in DIRECTIONS:
			var to: Vector2 = middle + direction * 0.9 * half
			_finger_move(at, to)
			at = to
			await _ticks(1)
			_expect_walk(direction, "%s, then %s" % [what, direction])
		_finger_move(at, middle)
		await _ticks(1)
		_expect_walk(Vector2.ZERO, what + ", then the ring's middle")
		_finger(middle, false)
		await _ticks(1)
		_expect_walk(Vector2.ZERO, what + ", let go")


func _check_held() -> void:
	var from: Vector2 = _joystick.get_global_rect().get_center()
	var to: Vector2 = from + Vector2(100.0, 0.0)
	_finger(from, true)
	_finger_move(from, to)
	await _ticks(1)
	_expect_walk(Vector2.RIGHT, "held before the size changes")
	_settings.set_touch_size(75)
	await _ticks(1)
	_finger(to, false)
	await _ticks(1)
	_expect_walk(Vector2.ZERO, "let go after the size changed")
	_finger(from, true)
	_finger_move(from, to)
	await _ticks(1)
	_expect_walk(Vector2.RIGHT, "the next press")
	_finger(to, false)
	await _ticks(1)
	_expect_walk(Vector2.ZERO, "the next press let go")


func _check_editing() -> void:
	for mode: VirtualJoystick.VisibilityMode in [
		VirtualJoystick.VISIBILITY_WHEN_TOUCHED, VirtualJoystick.VISIBILITY_ALWAYS
	]:
		_joystick.visibility_mode = mode
		for i: int in 2:
			_touch_controls.set_editing(true)
			_expect(_joystick.visibility_mode == VirtualJoystick.VISIBILITY_ALWAYS, "at rest the ring doesn't show")
		for i: int in 2:
			_touch_controls.set_editing(false)
			_expect(_joystick.visibility_mode == mode, "the joystick's own mode didn't come back")
