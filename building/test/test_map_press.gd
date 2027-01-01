extends Node2D
## Automatic checks of who gets a press, on the full test level with simulated mouse and
## fingers: controls, joystick, jump button, NPC or map. A wrong result prints an error.

const LIST: ItemCatalog = preload("res://items/item_catalog.tres")
const SQUARE: float = 64.0
const FEET: Vector2 = Vector2(0.0, 8.0)
## Open ground around it.
const FREE: Vector2i = Vector2i(21, 9)
const MOUSE: int = -1

var _checks: int = 0
var _finished: bool = false
var _tapped: Array[int] = [0]
var _presses: Array[int] = [0]
var _crate: BlockKind = LIST.find(&"crate") as BlockKind

@onready var _player: Player = $TestplayFullLevel/Sorted/Player
@onready var _npc: Npc = $TestplayFullLevel/Sorted/Kiostz
@onready var _objects: TileMapLayer = $TestplayFullLevel/Sorted/Objects
@onready var _work: BlockWork = $TestplayFullLevel/BlockWork
@onready var _rules: BlockRules = ($TestplayFullLevel/SharedMap as SharedMap).block_rules
@onready var _hud: LevelHud = $TestplayFullLevel/LevelHud
@onready var _map_press: MapPress = $TestplayFullLevel/LevelHud/MapPress
@onready var _bag: BagPanel = $TestplayFullLevel/LevelHud/BagPanel
@onready var _joystick: TouchJoystick = $TestplayFullLevel/LevelHud/TouchControls/VirtualJoystick


func _ready() -> void:
	Engine.max_fps = Engine.physics_ticks_per_second
	_npc.tapped.connect(func(_who: Npc) -> void: _tapped[0] += 1)
	_map_press.pressed.connect(func(_at: Vector2, _finger: bool) -> void: _presses[0] += 1)
	@warning_ignore("missing_await")
	_run()


func _exit_tree() -> void:
	Input.emulate_touch_from_mouse = false
	if not _finished:
		push_error("map press: the checks did not finish")


func _run() -> void:
	await _stand(FREE)
	_hud._inventory.add(_crate, 50)
	_hud._hotbar.choose(_crate)
	await _check_map(MOUSE)
	await _check_map(0)
	await _check_joystick()
	await _check_jump_button()
	await _check_controls()
	await _check_two_fingers()
	await _check_dragging()
	await _check_interrupted()
	await _check_mouse_as_finger()
	await _check_preview()
	await _check_npc()
	_finished = true
	print("map press: %d checks done" % _checks)


func _expect(passed: bool, what: String) -> void:
	_checks += 1
	if not passed:
		push_error("map press: " + what)


func _ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func _stand(square: Vector2i) -> void:
	_player.global_position = _middle(square) + FEET
	await _ticks(4)


func _middle(square: Vector2i) -> Vector2:
	return (Vector2(square) + Vector2(0.5, 0.5)) * SQUARE


## The middle of a square in the view.
func _seen(square: Vector2i) -> Vector2:
	return get_canvas_transform() * _middle(square)


func _has(square: Vector2i) -> bool:
	return _objects.get_cell_source_id(square) != -1


func _put(square: Vector2i) -> void:
	_rules.put(_crate, square)


func _erase(square: Vector2i) -> void:
	_objects.erase_cell(square)
	_rules.take_over_damage(square, 0)
	_work._clock._wait = 0.0
	await _ticks(2)


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()


## A finger, or the mouse.
func _point(pointer: int, at: Vector2, pressed: bool, canceled: bool = false) -> void:
	var there: Vector2 = get_viewport().get_final_transform() * at
	if pointer == MOUSE:
		var button: InputEventMouseButton = InputEventMouseButton.new()
		button.button_index = MOUSE_BUTTON_LEFT
		button.position = there
		button.global_position = there
		button.pressed = pressed
		button.canceled = canceled
		_send(button)
	else:
		var touch: InputEventScreenTouch = InputEventScreenTouch.new()
		touch.index = pointer
		touch.position = there
		touch.pressed = pressed
		touch.canceled = canceled
		_send(touch)


func _tap(pointer: int, at: Vector2) -> void:
	_point(pointer, at, true)
	await _ticks(2)
	_point(pointer, at, false)
	await _ticks(2)


func _check_map(pointer: int) -> void:
	var what: String = "the mouse" if pointer == MOUSE else "a finger"
	var square: Vector2i = FREE + Vector2i(2, -1)
	await _tap(pointer, _seen(square))
	_expect(_has(square), "%s doesn't place" % what)
	_point(pointer, _seen(square), true)
	await _ticks(65)
	_point(pointer, _seen(square), false)
	_expect(not _has(square), "%s doesn't break in 65 ticks" % what)
	await _ticks(22)
	_expect(_hud._map_press._pointer == MapPress.NONE, "%s is still followed" % what)


func _check_joystick() -> void:
	var square: Vector2i = FREE + Vector2i(-3, 3)
	var at: Vector2 = _seen(square)
	if not _joystick.get_global_rect().has_point(at):
		_expect(false, "%s isn't in the joystick's area" % at)
		return
	await _tap(0, at)
	_expect(not _has(square), "a finger in the joystick's area places")
	await _tap(MOUSE, at)
	_expect(_has(square), "the mouse in the joystick's area doesn't place")
	await _erase(square)


func _check_jump_button() -> void:
	var button: TouchScreenButton = _hud.get_node(^"TouchControls/JumpCorner/JumpButton")
	var at: Vector2 = button.get_global_transform_with_canvas() * Vector2(48.0, 48.0)
	_presses[0] = 0
	await _tap(0, at)
	_expect(_presses[0] == 0, "a finger on the jump button goes to the map")
	await _tap(MOUSE, at)
	_expect(_presses[0] == 1, "the mouse where a phone has its jump button doesn't")


func _check_controls() -> void:
	_presses[0] = 0
	var places: Array[Vector2] = [_bag._dock.get_global_rect().get_center()]
	_bag.set_open(true)
	await _ticks(15)
	places.append(_bag._bag.get_global_rect().get_center())
	places.append((_hud.get_node(^"TopBar") as TopBar)._bar.get_global_rect().get_center())
	for at: Vector2 in places:
		for pointer: int in [MOUSE, 0]:
			_expect(_hud._bag._press.state == Press.State.IDLE, "the bag is still pressed")
			_point(pointer, at, true)
			_expect(_presses[0] == 0, "a press at %s goes to the map" % at)
			_point(pointer, at, false, true)
			await _ticks(2)
	_hud._chat_field.set_enabled(true)
	var square: Vector2i = FREE + Vector2i(2, -1)
	_hud._hotbar.select(_crate)
	await _tap(0, _seen(square))
	_expect(_has(square), "above the open bag nothing is placed")
	_bag.set_open(false)
	await _erase(square)
	await _ticks(15)


func _check_two_fingers() -> void:
	var start: Vector2 = _joystick.get_global_rect().get_center()
	var square: Vector2i = FREE + Vector2i(2, -1)
	var before: Vector2 = _player.global_position
	_point(0, start, true)
	var drag: InputEventScreenDrag = InputEventScreenDrag.new()
	drag.index = 0
	drag.position = get_viewport().get_final_transform() * (start + Vector2(60.0, 0.0))
	drag.relative = Vector2(60.0, 0.0)
	_send(drag)
	await _ticks(5)
	var walked: float = _player.global_position.x - before.x
	_expect(walked > 5.0, "the joystick doesn't walk: %s" % walked)
	_point(1, _seen(square), true)
	await _ticks(2)
	_expect(_has(square), "the second finger doesn't place")
	var other: Vector2i = FREE + Vector2i(2, 1)
	_point(2, _seen(other), true)
	await _ticks(2)
	_expect(not _has(other), "a third finger places")
	_point(2, _seen(other), false)
	_point(1, _seen(square), false)
	_point(1, _seen(square), true)
	await _ticks(2)
	_expect(_rules.damage(square) == 1, "the second finger doesn't hit")
	_point(1, _seen(square), false)
	_expect(_player.velocity.x > 0.0, "the player stopped walking")
	_point(0, start, false)
	await _stand(FREE)
	await _erase(square)


func _drag(pointer: int, to: Vector2) -> void:
	if pointer == MOUSE:
		_move_mouse(to)
		return
	var drag: InputEventScreenDrag = InputEventScreenDrag.new()
	drag.index = pointer
	drag.position = get_viewport().get_final_transform() * to
	drag.relative = Vector2.ONE
	_send(drag)


## A held press goes on with the block it is moved onto, or that comes under it.
func _check_dragging() -> void:
	var first: Vector2i = FREE + Vector2i(1, -1)
	var next: Vector2i = FREE + Vector2i(2, -1)
	for pointer: int in [MOUSE, 0]:
		_put(first)
		_put(next)
		_point(pointer, _seen(first), true)
		await _ticks(3)
		_drag(pointer, _seen(next))
		await _ticks(80)
		_expect(_rules.damage(first) == 1 and not _has(next), "pointer %d: moved, it doesn't break the next block" % pointer)
		_point(pointer, _seen(next), false)
		await _erase(first)
	_put(first)
	_put(next)
	var still: Vector2 = _seen(first)
	_point(0, still, true)
	await _ticks(3)
	await _stand(FREE + Vector2i.RIGHT)
	await _ticks(25)
	_expect(_rules.damage(next) >= 1, "the block that came under a still finger isn't hit")
	_point(0, still, false)
	await _stand(FREE)
	await _erase(first)
	await _erase(next)


func _check_interrupted() -> void:
	var square: Vector2i = FREE + Vector2i(2, -1)
	var ways: Dictionary[String, Callable] = {
		"canceled": func() -> void: _point(0, _seen(square), false, true),
		"focus lost": func() -> void: get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT),
		"menu": func() -> void: _hud._menu.open(false),
		"typing": func() -> void: _hud._chat_field.toggle(),
	}
	for way: String in ways:
		_put(square)
		_point(0, _seen(square), true)
		await _ticks(2)
		_expect(_rules.damage(square) == 1, "%s: no hit before" % way)
		ways[way].call()
		await _ticks(25)
		_expect(_rules.damage(square) == 1, "%s: %d hits" % [way, _rules.damage(square)])
		_point(0, _seen(square), false)
		if way in ["menu", "typing"]:
			var other: Vector2i = FREE + Vector2i(2, 1)
			_hud._on_map_pressed(_seen(other), true)
			_expect(not _has(other), "%s: placed" % way)
		if way == "menu":
			_hud._menu.go_back()
		if way == "typing":
			_hud._chat_field.toggle()
		await _ticks(5)
		await _erase(square)


## As in `testplay_phone.tscn`.
func _check_mouse_as_finger() -> void:
	Input.emulate_touch_from_mouse = true
	var square: Vector2i = FREE + Vector2i(-3, 3)
	await _tap(MOUSE, _seen(square))
	_expect(not _has(square), "the mouse as a finger places in the joystick's area")
	square = FREE + Vector2i(2, -1)
	await _tap(MOUSE, _seen(square))
	_expect(_has(square), "the mouse as a finger doesn't place")
	_expect(not _work._has_mouse, "a preview for a finger")
	Input.emulate_touch_from_mouse = false
	await _erase(square)


func _move_mouse(at: Vector2) -> void:
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = get_viewport().get_final_transform() * at
	motion.global_position = motion.position
	motion.relative = Vector2.ONE
	_send(motion)


func _check_preview() -> void:
	_hud._hotbar.select(_crate)
	_move_mouse(_seen(FREE + Vector2i(2, -1)))
	_expect(_work._has_mouse and _work.is_processing(), "the mouse shows no preview")
	_hud._chat_field.toggle()
	_expect(not _work.is_processing() and not _work._preview.visible, "a preview while typing")
	_hud._chat_field.toggle()
	_expect(_work.is_processing(), "no preview after typing")
	_hud._hotbar.select(LIST.find(&"potion"))
	_expect(not _work.is_processing(), "a preview of a potion")
	_hud._hotbar.select(_crate)
	await _tap(0, _seen(FREE + Vector2i(2, -1)))
	_expect(not _work.is_processing() and not _work._preview.visible, "a preview after a finger")
	await _erase(FREE + Vector2i(2, -1))


func _check_npc() -> void:
	var kiostz: Vector2i = Vector2i((_npc.global_position + Vector2(0.0, -8.0)) / SQUARE)
	# Too far to talk, near enough to place.
	await _stand(kiostz + Vector2i(3, 0))
	for pointer: int in [MOUSE, 0]:
		_presses[0] = 0
		_tapped[0] = 0
		await _tap(pointer, get_canvas_transform() * (_npc.global_position + Vector2(0.0, -40.0)))
		_expect(_tapped[0] == 1 and _presses[0] == 0, "Kiostz got %d, the map %d" % [_tapped[0], _presses[0]])
