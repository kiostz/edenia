extends Node2D
## Automatic checks of what works in the full test level while playing together: breaking,
## picking up, the bag, chat and talking. Each is tried alone first. A wrong result prints an error.

const LEVEL: PackedScene = preload("res://world/testplay_full_level.tscn")
const SQUARE: float = 64.0
const FEET: Vector2 = Vector2(0.0, 8.0)
const TABLE: Vector2i = Vector2i(4, 9)
const PILE: Vector2i = Vector2i(2, 13)
const TICKS: int = 6

var _checks: int = 0
var _finished: bool = false
var _level: Node2D
var _player: Player
var _hud: LevelHud


func _ready() -> void:
	Engine.max_fps = Engine.physics_ticks_per_second
	_run.call_deferred()


func _exit_tree() -> void:
	if not _finished:
		push_error("level together: the checks did not finish")


func _run() -> void:
	for state: GameSession.State in [
		GameSession.State.ALONE, GameSession.State.HOSTING, GameSession.State.VISITING,
	]:
		await _check(state)
	# A sound that still plays when the game quits is reported as left over.
	for frame: int in 30:
		await get_tree().process_frame
	_finished = true
	print("level together: %d checks done" % _checks)


func _check(state: GameSession.State) -> void:
	var session: MadeUpSession = MadeUpSession.new(state, 1 if state == GameSession.State.ALONE else 2)
	session.stand_in(get_tree())
	_level = LEVEL.instantiate()
	add_child(_level)
	_player = _level.get_node(^"Sorted/Player")
	_hud = _level.get_node(^"LevelHud")
	_hud._menu.close()
	await _wait()
	var map: SharedMap = _level.get_node(^"SharedMap")
	if state == GameSession.State.VISITING:
		_expect(_hud._cover.visible, "no cover before the map is here")
		_press(&"chat")
		_expect(not _hud._is_typing, "chat opens under the cover")
		_send_map(session, map)
		for count: int in 5:
			await _wait()
		_expect(not _hud._cover.visible, "the map never arrives")
	var decides: bool = state != GameSession.State.VISITING
	var who: String = str(GameSession.State.keys()[state])

	await _stand(TABLE + Vector2i(0, 1))
	await _hold_mouse(_middle(TABLE))
	# A visitor only asks.
	_expect((map.block_rules.damage(TABLE) > 0) == decides, "%s: hitting a table" % who)
	_expect(((session.changes as MadeUpSession.CountedChanges).asks > 0) != decides, "%s: asking" % who)

	await _stand(PILE)
	_expect((_hud._inventory.item_at(0) != null) == decides, "%s: picking up" % who)

	_press(&"bag")
	await _wait()
	_expect(_hud._bag.is_open(), "%s: the bag" % who)
	_hud._bag.set_open(false)

	var npc: Npc = _level.get_node(^"Sorted/Kiostz")
	_player.put_at(npc.position + Vector2(0.0, 50.0), 0.0)
	await _wait()
	_press(&"interact")
	await _wait()
	if state == GameSession.State.VISITING:
		_expect(_hud._talking_to == null, "a visitor talks without asking")
		var turn: TalkLine = TalkLine.in_talk(TalkLine.Kind.TURN_OF, 0)
		turn.sender = session.own_id()
		session.talks.host_line_came.emit(TalkPacket.new(80, 160).from_host(turn))
	_expect(_hud._talking_to == npc, "%s: talking" % who)
	_press(&"ui_cancel")
	await _wait()
	_expect(_hud._talking_to == null, "%s: the talk doesn't end" % who)

	_press(&"chat")
	await _wait()
	_expect(_hud._is_typing, "%s: chat" % who)
	_expect(_hud._top_bar._chat_button.visible, "%s: the chat button" % who)

	var start: Vector2 = _player.position
	_press(&"ui_cancel")
	await _wait()
	Input.action_press(&"move_down")
	await _wait()
	Input.action_release(&"move_down")
	_expect(_player.position != start, "%s: walking" % who)
	_level.free()


## The level's own map, as if a host had sent it.
func _send_map(session: MadeUpSession, map: SharedMap) -> void:
	var numbers: PackedInt32Array = PackedInt32Array()
	for pile: Pile in map.piles.all():
		numbers.append(pile.number)
	var ids: PackedStringArray = PackedStringArray()
	for kind: ItemKind in map.catalog.kinds:
		ids.append(String(kind.id))
	var whole: Dictionary = {
		"items": ids, "piles": numbers, "map": SavedLevel.map_now(map).to_plain(),
	}
	for piece: PackedByteArray in MapParcel.cut(whole, GameSession.TUNING.map_piece):
		session.changes.piece_came.emit(piece)


func _expect(passed: bool, what: String) -> void:
	_checks += 1
	if not passed:
		push_error("level together: " + what)


func _wait() -> void:
	for tick: int in TICKS:
		await get_tree().physics_frame
	await get_tree().process_frame


func _middle(square: Vector2i) -> Vector2:
	return (Vector2(square) + Vector2(0.5, 0.5)) * SQUARE


func _stand(square: Vector2i) -> void:
	_player.put_at(_middle(square) - FEET, 0.0)
	await _wait()


func _hold_mouse(point: Vector2) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = _player.get_canvas_transform() * point
	event.pressed = true
	get_viewport().push_input(event, true)
	for round_number: int in 5:
		await _wait()
	event = event.duplicate()
	event.pressed = false
	get_viewport().push_input(event, true)


## The action's first key, pressed and let go.
func _press(action: StringName) -> void:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey:
			var key: InputEventKey = event.duplicate()
			key.keycode = key.physical_keycode if key.keycode == KEY_NONE else key.keycode
			key.pressed = true
			get_viewport().push_input(key)
			key = key.duplicate()
			key.pressed = false
			get_viewport().push_input(key)
			return
