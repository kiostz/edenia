extends Node2D
## Automatic checks of dragging the touch controls: limits, overlap, the joystick's area
## beside the jump button, and what the chat covers, with simulated fingers on the real map.
## A wrong result is a push_error(), which `smoke` catches. A real notch and thumbs are not
## covered here.

const TUNING: TouchTuning = preload("res://world/touch_tuning.tres")
## The places come from here, never from the player's own settings.
const SETTINGS_FILE: String = "user://test_settings.cfg"
const TICK: float = 1.0 / 60.0
## Physics ticks to wait until everything has its place.
const SETTLE_TICKS: int = 2
const OPEN_GROUND: Vector2 = Vector2(160.0, 352.0)
const DIRECTIONS: Array[Vector2] = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]
const NO_NOTCH: Vector4 = Vector4.ZERO
const NOTCH: Vector4 = Vector4(98.0, 0.0, 98.0, 35.0)
## On the ground, away from both controls.
const BESIDE: Vector2 = Vector2(700.0, 300.0)

var _checks: int = 0
var _finished: bool = false
var _changes: int = 0

@onready var _settings: GameSettings = get_node(^"/root/Settings")
@onready var _player: Player = $TestplaySmallMap/Sorted/Player
@onready var _touch_controls: TouchControls = $TestplaySmallMap/LevelHud/TouchControls
@onready var _joystick: TouchJoystick = $TestplaySmallMap/LevelHud/TouchControls/VirtualJoystick
@onready var _jump_button: TouchScreenButton = $TestplaySmallMap/LevelHud/TouchControls/JumpCorner/JumpButton
@onready var _shade: Control = $TestplaySmallMap/LevelHud/TouchControls/Shade
@onready var _bag: BagPanel = $TestplaySmallMap/LevelHud/BagPanel
@onready var _top_bar: TopBar = $TestplaySmallMap/LevelHud/TopBar


func _enter_tree() -> void:
	# Before the jump button looks for a touch screen.
	Input.emulate_touch_from_mouse = true


func _ready() -> void:
	# Headless frames can run faster than physics ticks; keep them one to one.
	Engine.max_fps = Engine.physics_ticks_per_second
	_delete_file()
	_settings.use_file(SETTINGS_FILE)
	_settings.changed.connect(func() -> void: _changes += 1)
	_player.set_physics_process(false)
	# Without a touch screen the joystick is hidden otherwise, and takes no finger.
	_joystick.visibility_mode = VirtualJoystick.VISIBILITY_ALWAYS
	_check_places()
	_check_known_places()
	_check_all_places()
	@warning_ignore("missing_await")
	_run()


func _exit_tree() -> void:
	_delete_file()
	if not _finished:
		push_error("touch dragging: the checks did not finish")


func _delete_file() -> void:
	if FileAccess.file_exists(SETTINGS_FILE):
		DirAccess.remove_absolute(SETTINGS_FILE)


func _run() -> void:
	await _ticks(SETTLE_TICKS)
	_touch_controls.set_editing(true)
	_check_follow()
	_check_no_drag()
	_check_limits()
	_check_overlap()
	_check_hotbar_place()
	_check_grab()
	_check_fingers()
	_check_interrupted()
	_check_size_while_dragging()
	_check_touching()
	_touch_controls.set_editing(false)
	await _check_nothing_left()
	await _check_walk_in_new_area()
	await _check_covered()
	await _check_under_bag()
	_finished = true
	print("touch dragging: %d checks done in %d frames" % [_checks, Engine.get_process_frames()])


func _expect(passed: bool, what: String) -> void:
	_checks += 1
	if not passed:
		push_error("touch dragging: " + what)


func _ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


## Until the bag stands still: how many frames that takes depends on the computer.
func _slide_bag(open: bool) -> void:
	_bag.set_open(open)
	await _ticks(1)
	while _bag._is_sliding():
		await _ticks(1)


# The places, without nodes


func _check_places() -> void:
	var view: Vector2 = Vector2(1152.0, 648.0)
	var places: Dictionary[Vector2, Vector2i] = {
		Vector2(210.0, 348.0): Vector2i(210, 300),
		Vector2(576.0, 348.0): Vector2i(576, 300),
		Vector2(577.0, 348.0): Vector2i(-575, 300),
		Vector2(1056.0, 552.0): Vector2i(-96, 96),
	}
	for middle: Vector2 in places:
		var place: Vector2i = TouchControls.place_of(middle, view)
		_expect(place == places[middle], "%s is kept as %s" % [middle, place])
		_expect(TouchControls.middle_of(place, view) == middle, "%s comes back as %s" % [place, TouchControls.middle_of(place, view)])


func _expect_known(
	view: Vector2, insets: Vector4, factor: float, places: Array[Vector2i],
	ring_middle: Vector2, jump_middle: Vector2, area: Rect2
) -> void:
	var what: String = "%s, %s, %s times, %s" % [view, insets, factor, places]
	var ring: float = TUNING.joystick_size * factor
	var side: float = TUNING.jump_size * factor
	var got_ring: Vector2 = TouchControls.keep_in(TUNING, TouchControls.middle_of(places[0], view), ring, view, insets)
	var got_jump: Vector2 = TouchControls.keep_in(TUNING, TouchControls.middle_of(places[1], view), side, view, insets)
	_expect(got_ring.is_equal_approx(ring_middle), "%s: the ring is at %s" % [what, got_ring])
	_expect(got_jump.is_equal_approx(jump_middle), "%s: the jump button is at %s" % [what, got_jump])
	var got_area: Rect2 = _area(view, insets, got_ring, TouchControls.square(got_jump, side))
	_expect(got_area.is_equal_approx(area), "%s: the area is %s" % [what, got_area])


func _area(view: Vector2, insets: Vector4, middle: Vector2, button: Rect2) -> Rect2:
	var size: Vector2 = TouchControls.joystick_area(TUNING, view, insets).size
	var whole: Rect2 = TouchControls.area_around(middle, size, insets.y + TUNING.top_gap, view)
	return TouchControls.area_beside(whole, button, middle)


func _check_known_places() -> void:
	var small: Vector2 = Vector2(1152.0, 648.0)
	var wide: Vector2 = Vector2(1404.0, 648.0)
	_expect_known(
		small, NO_NOTCH, 1.0, [Vector2i(210, 300), Vector2i(-150, 300)],
		Vector2(210.0, 348.0), Vector2(1002.0, 348.0), Rect2(0.0, 247.5, 421.0, 201.0)
	)
	_expect_known(
		small, NO_NOTCH, 1.0, [Vector2i(10, 10), Vector2i(-10, 10)],
		Vector2(50.5, 597.5), Vector2(1088.0, 584.0), Rect2(0.0, 447.0, 421.0, 201.0)
	)
	_expect_known(
		small, NO_NOTCH, 1.0, [Vector2i(-300, 300), Vector2i(-420, 300)],
		Vector2(852.0, 348.0), Vector2(732.0, 348.0), Rect2(780.0, 247.5, 282.5, 201.0)
	)
	_expect_known(
		small, NO_NOTCH, 1.0, [Vector2i(300, 9000), Vector2i(-9000, 300)],
		Vector2(300.0, 138.5), Vector2(64.0, 348.0), Rect2(89.5, 104.0, 421.0, 196.0)
	)
	_expect_known(
		wide, NO_NOTCH, 1.0, [Vector2i(-300, 300), Vector2i(-420, 300)],
		Vector2(1104.0, 348.0), Vector2(984.0, 348.0), Rect2(1032.0, 247.5, 372.0, 201.0)
	)
	_expect_known(
		wide, NOTCH, 1.5, [Vector2i(10, 10), Vector2i(-10, 10)],
		Vector2(165.75, 545.25), Vector2(1218.0, 525.0), Rect2(0.0, 412.0, 771.0, 236.0)
	)
	_expect_known(
		wide, NOTCH, 1.5, [Vector2i(-300, 300), Vector2i(-420, 300)],
		Vector2(1104.0, 348.0), Vector2(984.0, 348.0), Rect2(1056.0, 230.0, 348.0, 236.0)
	)


## Ring and button on a coarse grid, on each screen. Counted by hand: one string per
## combination would take longer than the maths.
func _check_all_places() -> void:
	for view: Vector2 in [Vector2(1152.0, 648.0), Vector2(1404.0, 648.0), Vector2(1152.0, 1152.0)]:
		for insets: Vector4 in [NO_NOTCH, NOTCH, Vector4(98.0, 0.0, 0.0, 0.0), Vector4(0.0, 0.0, 98.0, 0.0), Vector4(0.0, 40.0, 0.0, 0.0)]:
			for factor: float in [0.75, 1.0, 1.5]:
				var wrong: String = _first_wrong(view, insets, factor)
				_expect(wrong == "", "%s, %s, %s times: %s" % [view, insets, factor, wrong])


func _first_wrong(view: Vector2, insets: Vector4, factor: float) -> String:
	var ring: float = TUNING.joystick_size * factor
	var side: float = TUNING.jump_size * factor
	var free: Rect2 = Rect2(
		insets.x + 15.9, insets.y + 103.9,
		view.x - insets.x - insets.z - 31.8, view.y - insets.y - insets.w - 119.8
	)
	var screen: Rect2 = Rect2(Vector2.ZERO, view).grow(0.01)
	for a: int in 63:
		@warning_ignore("integer_division")
		var middle: Vector2 = view * Vector2(a % 9, a / 9) / Vector2(8.0, 6.0)
		middle = TouchControls.keep_in(TUNING, middle, ring, view, insets)
		if not free.encloses(TouchControls.square(middle, ring)):
			return "the ring at %s is out of its limits" % middle
		var again: Vector2 = TouchControls.middle_of(TouchControls.place_of(middle, view), view)
		if again.distance_to(middle) > 0.75:
			return "the ring at %s comes back at %s" % [middle, again]
		for b: int in 63:
			@warning_ignore("integer_division")
			var at: Vector2 = view * Vector2(b % 9, b / 9) / Vector2(8.0, 6.0) + Vector2(31.0, 17.0)
			var button: Rect2 = TouchControls.square(TouchControls.keep_in(TUNING, at, side, view, insets), side)
			var area: Rect2 = _area(view, insets, middle, button)
			var limits: Rect2 = TouchControls.ring_limits(area, view, insets, ring)
			var touching: bool = TouchControls.square(middle, ring).intersects(button)
			if (
				not free.encloses(button)
				or area.grow(-0.01).intersects(button)
				or not screen.encloses(area)
				or limits.size.x < 0.0 or limits.size.y < 0.0
				or (not touching and not area.grow(0.01).has_point(middle))
			):
				return "ring at %s, button %s, area %s, limits %s" % [middle, button, area, limits]
	return ""


# Dragging the real nodes


## Positions are in game pixels; real events carry window pixels.
func _in_window(at: Vector2) -> Vector2:
	return get_viewport().get_final_transform() * at


func _finger(at: Vector2, pressed: bool, index: int = 0, canceled: bool = false) -> void:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = index
	event.position = _in_window(at)
	event.pressed = pressed
	event.canceled = canceled
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _finger_move(to: Vector2, index: int = 0) -> void:
	var event: InputEventScreenDrag = InputEventScreenDrag.new()
	event.index = index
	event.position = _in_window(to)
	event.relative = Vector2.ONE
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _drag(from: Vector2, to: Vector2) -> void:
	_finger(from, true)
	_finger_move(to)
	_finger(to, false)


func _ring_middle() -> Vector2:
	return _joystick.global_position + _joystick.size * _joystick.initial_offset_ratio


func _jump_rect() -> Rect2:
	return Rect2(_jump_button.global_position, _jump_button.texture_normal.get_size() * _jump_button.scale)


func _middle(control: String) -> Vector2:
	return _ring_middle() if control == "joystick" else _jump_rect().get_center()


## Whether a place is close enough: the kept one is in whole pixels.
func _expect_at(control: String, at: Vector2, what: String) -> void:
	_expect(_middle(control).distance_to(at) < 0.75, "%s: %s is at %s, not %s" % [what, control, _middle(control), at])


func _expect_area(what: String) -> void:
	var area: Rect2 = _joystick.get_global_rect()
	_expect(not area.grow(-0.01).intersects(_jump_rect()), "%s: the area %s is under the button" % [what, area])
	_expect(_shade.get_global_rect().is_equal_approx(area), "%s: the pale area is %s" % [what, _shade.get_global_rect()])


func _written() -> String:
	return FileAccess.get_file_as_string(SETTINGS_FILE) if FileAccess.file_exists(SETTINGS_FILE) else ""


func _check_follow() -> void:
	_expect(_shade.is_visible_in_tree(), "the pale area doesn't show")
	for control: String in GameSettings.TOUCH_CONTROLS:
		_settings.reset()
		var before: String = _written()
		_changes = 0
		var middle: Vector2 = _middle(control)
		var from: Vector2 = middle + Vector2(20.0, 0.0)
		_finger(from, true)
		_expect_at(control, middle, "pressed")
		_finger_move(from + Vector2(10.0, -20.0))
		_finger_move(from + Vector2(30.0, -40.0))
		_expect_at(control, middle + Vector2(30.0, -40.0), "dragged")
		_expect(_changes == 0 and _written() == before, control + ": kept before the finger is let go")
		_finger(from + Vector2(30.0, -40.0), false)
		_expect_at(control, middle + Vector2(30.0, -40.0), "let go")
		_expect(_changes == 1 and _written() != before, "%s: reported %d times" % [control, _changes])
		_settings.use_file(SETTINGS_FILE)
		_expect_at(control, middle + Vector2(30.0, -40.0), "read again")


func _check_no_drag() -> void:
	_settings.reset()
	_changes = 0
	var before: String = _written()
	for control: String in GameSettings.TOUCH_CONTROLS:
		_drag(_middle(control), _middle(control))
	_drag(BESIDE, _middle("jump"))
	_drag(BESIDE, BESIDE + Vector2(50.0, 50.0))
	_expect(_changes == 0 and _written() == before, "a press without a drag was kept")


func _check_limits() -> void:
	var view: Vector2 = get_viewport_rect().size
	for size: int in [75, 100, 150]:
		for control: String in GameSettings.TOUCH_CONTROLS:
			_settings.reset()
			_settings.set_touch_size(size)
			var half: float = (69.0 if control == "joystick" else 96.0) * size / 200.0
			for corner: Vector2 in [Vector2.ZERO, Vector2(1.0, 0.0), Vector2.ONE, Vector2(0.0, 1.0)]:
				# The other control stands in the way in its own corner.
				var other: String = "jump" if control == "joystick" else "joystick"
				_settings.set_touch_place(other, Vector2i(576, 600))
				_drag(_middle(control), view * corner + (corner * 2.0 - Vector2.ONE) * 500.0)
				var least: Vector2 = Vector2(16.0 + half, 104.0 + half)
				var most: Vector2 = view - Vector2(16.0 + half, 16.0 + half)
				_expect_at(control, least + (most - least) * corner, "%d, corner %s" % [size, corner])
				_expect_area("%d, %s in corner %s" % [size, control, corner])


func _check_overlap() -> void:
	_settings.reset()
	_settings.set_touch_place("joystick", Vector2i(500, 500))
	var ring: Vector2 = _middle("joystick")
	var reach: float = (69.0 + 96.0) / 2.0
	for side: Vector2 in DIRECTIONS:
		_settings.set_touch_place("jump", TouchControls.place_of(ring + side * 200.0, get_viewport_rect().size))
		var from: Vector2 = _middle("jump")
		var beside: Vector2 = ring + side * (reach + 1.0)
		_finger(from, true)
		_finger_move(beside)
		_finger_move(ring + side * (reach - 2.0))
		_finger_move(ring)
		_expect_at("jump", beside, "dragged onto the ring from %s" % side)
		_expect_area("beside the ring at %s" % side)
		_finger_move(ring - side * 200.0)
		_expect_at("jump", ring - side * 200.0, "dragged past the ring from %s" % side)
		_expect_area("past the ring from %s" % side)
		_finger(ring - side * 200.0, false)
	_drag(ring, _middle("jump"))
	_expect_at("joystick", ring, "the ring dragged onto the button")
	# The area is whole again once the button is away.
	_settings.set_touch_place("jump", Vector2i(-100, 100))
	var whole: Vector2 = TouchControls.joystick_area(TUNING, get_viewport_rect().size, NO_NOTCH).size
	_expect(_joystick.size.is_equal_approx(whole), "the area stays %s" % _joystick.size)


## Neither control can be left on the hotbar, but one that is there may leave.
func _check_hotbar_place() -> void:
	var bar: Rect2 = _bag.closed_bar()
	# As on the menu's touch page.
	_bag.set_mode(BagPanel.Mode.LOOK)
	for control: String in ["joystick", "jump"]:
		_settings.reset()
		var from: Vector2 = _middle(control)
		_finger(from, true)
		_finger_move(from + Vector2(0.0, -100.0))
		_finger_move(bar.get_center())
		_expect_at(control, from + Vector2(0.0, -100.0), "dragged onto the hotbar")
		_finger(bar.get_center(), false)
		_settings.set_touch_place(control, TouchControls.place_of(bar.get_center(), get_viewport_rect().size))
		var out: Vector2 = Vector2(bar.get_center().x, bar.position.y - 150.0)
		_drag(_middle(control), out)
		_expect_at(control, out, "dragged off the hotbar")
	_bag.set_mode(BagPanel.Mode.PLAY)
	_settings.reset()


## A small control is grabbed in a square of 96 around its middle.
func _check_grab() -> void:
	for case: Vector2 in [Vector2(47.0, 1.0), Vector2(49.0, 0.0)]:
		_settings.reset()
		_settings.set_touch_size(75)
		var ring: Vector2 = _middle("joystick")
		var from: Vector2 = ring + Vector2(case.x, 0.0)
		_drag(from, from + Vector2(0.0, -60.0))
		_expect_at("joystick", ring + Vector2(0.0, -60.0) * case.y, "grabbed %s from the middle" % case.x)


func _check_fingers() -> void:
	_settings.reset()
	var ring: Vector2 = _middle("joystick")
	var jump: Vector2 = _middle("jump")
	_finger(ring, true)
	_finger(jump, true, 1)
	_finger_move(jump - Vector2(100.0, 100.0), 1)
	_expect_at("jump", jump, "a second finger")
	_finger(jump - Vector2(100.0, 100.0), false, 1)
	_finger_move(ring + Vector2(80.0, -50.0))
	_finger(ring + Vector2(80.0, -50.0), false)
	_expect_at("joystick", ring + Vector2(80.0, -50.0), "the first finger after the second one")


func _check_interrupted() -> void:
	for way: String in ["canceled", "closed"]:
		_settings.reset()
		_changes = 0
		var from: Vector2 = _middle("jump")
		var to: Vector2 = from - Vector2(120.0, 90.0)
		_finger(from, true)
		_finger_move(to)
		if way == "canceled":
			_finger(to, false, 0, true)
		else:
			_touch_controls.set_editing(false)
		_expect_at("jump", to, way)
		_expect(_changes == 1, "%s: reported %d times" % [way, _changes])
		_finger_move(from)
		_finger(from, false)
		_touch_controls.set_editing(true)
		_finger_move(from)
		_expect_at("jump", to, way + ", then the same finger")
		_expect(_changes == 1, "%s: reported again" % way)
		_drag(to, from)
		_expect_at("jump", from, way + ", then a new drag")


func _check_size_while_dragging() -> void:
	_settings.reset()
	var from: Vector2 = _middle("jump")
	var to: Vector2 = Vector2(500.0, 400.0)
	_finger(from, true)
	_finger_move(to)
	_settings.set_touch_size(150)
	_expect_at("jump", to, "a new size during a drag")
	_expect(is_equal_approx(_jump_rect().size.x, 144.0), "the dragged button is %s" % _jump_rect().size)
	_settings.reset()
	_expect_at("jump", to, "Reset during a drag")
	_finger_move(to + Vector2(50.0, 0.0))
	_finger(to + Vector2(50.0, 0.0), false)
	_expect_at("jump", to + Vector2(50.0, 0.0), "let go after Reset")
	# At the edge: moved in at 150%, back at 100%.
	_settings.set_touch_place("jump", Vector2i(-64, 64))
	var small: Vector2 = _middle("jump")
	_settings.set_touch_size(150)
	_expect_at("jump", get_viewport_rect().size - Vector2(88.0, 88.0), "at the edge at 150%")
	_settings.set_touch_size(100)
	_expect_at("jump", small, "at the edge, back at 100%")
	_expect(_settings.touch_place("jump") == Vector2i(-64, 64), "a new size changed the place")


func _check_touching() -> void:
	for control: String in GameSettings.TOUCH_CONTROLS:
		_settings.reset()
		_settings.set_touch_place("joystick", Vector2i(500, 500))
		_settings.set_touch_place("jump", Vector2i(590, 500))
		_settings.set_touch_size(150)
		_expect_area("touching at 150%")
		var step: Vector2 = Vector2(-10.0, 0.0) if control == "joystick" else Vector2(10.0, 0.0)
		var middle: Vector2 = _middle(control)
		# Where only this control is.
		var from: Vector2 = middle + step * 3.0
		_finger(from, true)
		_finger_move(from + step)
		_expect_at(control, middle + step, "a step away while they touch")
		_finger_move(from + step * 20.0)
		_finger(from + step * 20.0, false)
		_expect_at(control, middle + step * 20.0, "away from the other one")
	_settings.reset()


func _check_nothing_left() -> void:
	_expect(not _shade.visible, "the pale area shows in the game")
	for i: int in 5:
		await _ticks(1)
		_expect(not Input.is_action_pressed(&"jump"), "dragging left jump pressed")
		_expect_walk(Vector2.ZERO, "after dragging")


# In the game


## Runs one of the player's own ticks from open ground and compares its direction.
func _expect_walk(direction: Vector2, what: String) -> void:
	_player.position = OPEN_GROUND
	_player._physics_process(TICK)
	var wanted: Vector2 = direction * _player.tuning.walk_speed
	_expect(_player.velocity.distance_to(wanted) < 0.01, "%s: walks %s, not %s" % [what, _player.velocity, wanted])


func _check_walk_in_new_area() -> void:
	_settings.set_touch_place("joystick", Vector2i(-100, 100))
	_settings.set_touch_place("jump", Vector2i(100, 100))
	var area: Rect2 = _joystick.get_global_rect()
	var half: float = _joystick.joystick_size / 2.0
	for press: Vector2 in [area.get_center(), area.end - Vector2.ONE]:
		var middle: Vector2 = press.min(area.end - Vector2(half, half))
		_finger(press, true)
		await _ticks(1)
		_expect_walk(Vector2.ZERO, "a press at %s" % press)
		for direction: Vector2 in DIRECTIONS:
			_finger_move(middle + direction * 0.9 * half)
			await _ticks(1)
			_expect_walk(direction, "from %s to %s" % [press, direction])
		_finger(middle, false)
		await _ticks(1)
		_expect_walk(Vector2.ZERO, "let go")
	var old: Vector2 = Vector2(300.0, area.end.y - 60.0)
	_finger(old, true)
	_finger_move(old + Vector2(60.0, 0.0))
	await _ticks(1)
	_expect_walk(Vector2.ZERO, "a press in the old area")
	_finger(old, false)
	var jump: Vector2 = _middle("jump")
	_finger(jump, true)
	_expect(Input.is_action_pressed(&"jump"), "the moved jump button doesn't jump")
	_finger(jump, false)


func _jumps(at: Vector2) -> bool:
	_finger(at, true)
	var result: bool = Input.is_action_pressed(&"jump")
	_finger(at, false)
	return result


func _check_covered() -> void:
	for size: int in [75, 100, 150]:
		_settings.reset()
		_settings.set_touch_size(size)
		_settings.set_touch_place("jump", Vector2i(-200, 600))
		var button: Rect2 = _jump_rect()
		var x: float = button.get_center().x
		for part: float in [-0.5, 0.0, 0.25, 0.9]:
			var bottom: float = button.position.y + button.size.y * part
			_touch_controls.set_covered(bottom)
			if part > 0.0:
				_expect(not _jumps(Vector2(x, bottom - 2.0)), "%d: jumps under the bar, %s covered" % [size, part])
			_expect(_jumps(Vector2(x, maxf(bottom, button.position.y) + 2.0)), "%d: no jump below the bar, %s covered" % [size, part])
			_expect(_jumps(Vector2(x, button.end.y - 2.0)), "%d: no jump at the bottom, %s covered" % [size, part])
		for bottom: float in [button.end.y, button.end.y + 100.0]:
			_touch_controls.set_covered(bottom)
			for y: float in [2.0, button.size.y / 2.0, button.size.y - 2.0]:
				_expect(not _jumps(button.position + Vector2(button.size.x / 2.0, y)), "%d: jumps when covered" % size)
		_touch_controls.set_covered(0.0)
		_expect(_jumps(button.get_center()), "%d: no jump when uncovered again" % size)
		# Covered under a finger: the jump ends when it is let go.
		_finger(button.get_center(), true)
		_touch_controls.set_covered(button.end.y + 100.0)
		_finger(button.get_center(), false)
		_expect(not Input.is_action_pressed(&"jump"), "%d: jump stays pressed" % size)
	# The real bar, with the chat open over the button: the player still walks below it.
	var middle: Vector2 = _middle("jump")
	_touch_controls.set_covered(_top_bar.bottom())
	_expect(_jumps(middle), "no jump with the bar closed")
	_top_bar._wanted = _jump_rect().end.y
	_top_bar._layout()
	await _ticks(1)
	_expect(_touch_controls.visible, "the chat hides the touch controls")
	_expect(not _jumps(middle), "jumps through the chat")
	var press: Vector2 = Vector2(_joystick.get_global_rect().get_center().x, get_viewport_rect().size.y - 100.0)
	_expect(press.y > _top_bar.bottom(), "the bar covers the press, so this checks nothing")
	_finger(press, true)
	_finger_move(press + Vector2(60.0, 0.0))
	await _ticks(1)
	_expect_walk(Vector2.RIGHT, "with the chat open")
	_finger(press, false)


## The hotbar and the open bag take the presses of a jump button below them.
func _check_under_bag() -> void:
	_top_bar._wanted = 0.0
	_top_bar._layout()
	var view: Vector2 = get_viewport_rect().size
	for size: int in [75, 100, 150]:
		_settings.reset()
		_settings.set_touch_size(size)
		_settings.set_touch_place("jump", Vector2i(-200, 100))
		await _ticks(1)
		var button: Rect2 = _jump_rect()
		_expect(_jumps(button.get_center()), "%d: no jump beside the hotbar" % size)
		await _slide_bag(true)
		var top: float = _bag.taken()[-1].position.y
		_expect(not _jumps(Vector2(button.get_center().x, maxf(button.position.y, top) + 2.0)), "%d: jumps under the bag" % size)
		await _slide_bag(false)
		_settings.set_touch_place("jump", TouchControls.place_of(Vector2(view.x / 2.0, view.y - 110.0), view))
		await _ticks(1)
		button = _jump_rect()
		var bar: float = _bag.closed_bar().position.y
		_expect(not _jumps(Vector2(button.get_center().x, bar + 40.0)), "%d: jumps under the hotbar" % size)
		_expect(_jumps(Vector2(button.get_center().x, bar - 18.0)) == (button.position.y < bar - 18.0), "%d: above the handle" % size)
	_settings.reset()
