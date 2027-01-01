extends Node2D
## Automatic checks of the full test level with a save: what is there again after it was
## closed and opened, what a strange file can't do, and that checks never touch the player's
## own save. They use a folder of their own. A wrong result prints an error.

const LEVEL: PackedScene = preload("res://world/testplay_full_level.tscn")
const LIST: ItemCatalog = preload("res://items/item_catalog.tres")
const FOLDER: String = "user://test_saved_level"
const PATH: String = FOLDER + "/main.save"
const SQUARE: float = 64.0
const FEET: Vector2 = Vector2(0.0, 8.0)
## Open ground around it, for 3 squares.
const FREE: Vector2i = Vector2i(40, 12)
const TABLE: Vector2i = Vector2i(4, 9)
const START: Vector2i = Vector2i(2, 10)

var _checks: int = 0
var _finished: bool = false
var _level: Node2D
var _player: Player
var _piles: Piles
var _map: SharedMap
var _rules: BlockRules
var _hud: LevelHud
var _saved: SavedLevel
var _inventory: Inventory
var _hotbar: Hotbar
var _potion: ItemKind = LIST.find(&"potion")
var _sword: ItemKind = LIST.find(&"sword")
var _crate: BlockKind = LIST.find(&"crate") as BlockKind
var _table: BlockKind = LIST.find(&"table") as BlockKind
var _bench: BlockKind = LIST.find(&"bench") as BlockKind


func _ready() -> void:
	Engine.max_fps = Engine.physics_ticks_per_second
	_run.call_deferred()


func _exit_tree() -> void:
	if not _finished:
		push_error("saved level: the checks did not finish")


func _run() -> void:
	await _check_new_game()
	await _check_as_left()
	await _check_back_as_made()
	await _check_moved_bench()
	await _check_start_place()
	await _check_pile_at_start()
	await _check_strange_map()
	await _check_bag_rules()
	await _check_loading()
	await _check_left_while_loading()
	await _check_together()
	await _check_lines()
	await _check_nothing_lost()
	await _check_player_save()
	_clear()
	_finished = true
	print("saved level: %d checks done" % _checks)


func _expect(passed: bool, what: String) -> void:
	_checks += 1
	if not passed:
		push_error("saved level: " + what)


func _clear() -> void:
	if not DirAccess.dir_exists_absolute(FOLDER):
		return
	for file: String in DirAccess.get_files_at(FOLDER):
		DirAccess.remove_absolute(FOLDER.path_join(file))
	DirAccess.remove_absolute(FOLDER)


func _open(path: String = PATH) -> void:
	_level = LEVEL.instantiate()
	_saved = _level.get_node(^"SavedLevel")
	_saved.path = path
	_player = _level.get_node(^"Sorted/Player")
	_piles = _level.get_node(^"Piles")
	_hud = _level.get_node(^"LevelHud")
	add_child(_level)
	_map = _level.get_node(^"SharedMap")
	_rules = _map.block_rules
	_inventory = _hud._inventory
	_hotbar = _hud._hotbar


func _open_still(path: String = PATH) -> void:
	_open(path)
	while _saved.is_loading():
		await get_tree().process_frame
	_player.set_physics_process(false)
	_map.set_physics_process(false)


func _close() -> void:
	# The level finishes putting itself together in the first frame.
	await get_tree().process_frame
	_level.free()
	# The physics forgets the bodies.
	await get_tree().physics_frame


func _wait(ticks: int = 3) -> void:
	for tick: int in ticks:
		await get_tree().physics_frame


func _middle(square: Vector2i) -> Vector2:
	return (Vector2(square) + Vector2(0.5, 0.5)) * SQUARE


func _stand(square: Vector2i, height: float = 0.0) -> void:
	_player.global_position = _middle(square) - FEET
	_player.motion.feet = height
	_player.motion.state = JumpMotion.State.STANDING if height > 0.0 else JumpMotion.State.GROUND


## All that has to be the same after closing and opening.
func _all() -> Dictionary:
	var tiles: Dictionary = {}
	var objects: TileMapLayer = _map.block_work.objects
	for cell: Vector2i in objects.get_used_cells():
		tiles[cell] = objects.get_cell_atlas_coords(cell)
	var piles: Array = []
	for pile: Pile in _piles.all():
		piles.append([
			pile.item.id, pile.amount, pile.box, pile.position, pile.height, pile.height_over,
			pile.is_covered, pile.square,
		])
	var bag: SavedBag = SavedLevel.bag_of(_map.own)
	return {"tiles": tiles, "piles": piles, "bag": bag.to_plain(), "total": _inventory.total(_potion)}


func _expect_same(before: Dictionary, what: String) -> void:
	var now: Dictionary = _all()
	for key: String in before:
		_expect(now[key] == before[key], "%s: %s differ" % [what, key])
		if now[key] != before[key] and key != "tiles":
			print("before: ", before[key], "\nnow: ", now[key])


func _check_new_game() -> void:
	_clear()
	_open()
	_expect(not _saved.is_loading() and not _hud._cover.visible, "a new game shows the cover")
	_expect(_piles.all().size() == 17, "a new game has %d piles" % _piles.all().size())
	await _close()
	_expect(not DirAccess.dir_exists_absolute(FOLDER), "looking at a level writes a save")


func _check_as_left() -> void:
	_clear()
	await _open_still()
	await _wait()
	_stand(TABLE + Vector2i(1, 1))
	_rules.break_block(TABLE)
	_stand(FREE)
	var spot: int = 0
	for kind: ItemKind in LIST.kinds:
		_inventory.add(kind, 30)
		if kind is BlockKind:
			@warning_ignore("integer_division")
			var square: Vector2i = FREE + Vector2i(spot % 3 * 2 - 3, spot / 3 - 3)
			_expect(_rules.place(_map.own, kind as BlockKind, square), "placing " + kind.name)
			spot += 1
	_inventory.add(_potion, 175)
	_inventory.move(0, 15)
	_hotbar.choose(_crate)
	_hotbar.choose(_sword)
	_hotbar.choose(_potion)
	_hotbar.choose(_table)
	_hotbar.toggle_lock(1)
	_hotbar.toggle_lock(3)
	_hotbar.hold(_hotbar.next_tool())
	_hotbar.hold(_hotbar.next_tool())
	_hotbar.choose(_sword)
	# On the ground, three kinds in one spot.
	_stand(FREE)
	for kind: ItemKind in [_potion, _sword, _crate]:
		_expect(_map.pile_rules.drop(_map.own, kind, 7), "dropping " + kind.name)
	# On a table, and under a crate and a table that come later.
	var table: Vector2i = FREE + Vector2i(2, 2)
	_expect(_rules.place(_map.own, _table, table), "a second table doesn't fit")
	var on_table: Pile = _piles.lay(_potion, 5, _middle(table) + Vector2(0.0, 8.0))
	_expect(on_table.height > 0.0, "a pile on a table is on the ground")
	_piles.lay(_sword, 3, _middle(FREE + Vector2i(-2, 2)) + Vector2(3.25, 2.5))
	_rules.place(_map.own, _crate, FREE + Vector2i(-2, 2))
	_piles.lay(_sword, 4, _middle(FREE + Vector2i(-1, 2)))
	_rules.place(_map.own, _table, FREE + Vector2i(-1, 2))
	var lies: Array[Piles.Lies] = []
	for pile: Pile in _piles.all():
		lies.append(_piles.lies_of(pile))
	for each: Piles.Lies in Piles.Lies.values():
		_expect(each in lies, "no pile lies " + str(Piles.Lies.keys()[each]))
	var before: Dictionary = _all()
	await _close()
	await _open_still()
	_expect_same(before, "opened again")
	_expect(_rules.block_at(TABLE) == null, "the broken table is back")
	_expect(_hotbar.selected() == _sword and _hotbar.is_locked(1), "the hotbar isn't as it was")
	# What lies there can be picked up.
	_inventory.take(_sword, 1000)
	var covering: Vector2i = FREE + Vector2i(-1, 2)
	_stand(covering, _rules.squares.height_of(covering))
	_map.pile_rules.pick_up(_map.own)
	_expect(_inventory.total(_sword) == 4, "a pile under a table can't be picked up from on top of it")
	_rules.break_block(FREE + Vector2i(-2, 2))
	_stand(FREE + Vector2i(-2, 2))
	_map.pile_rules.pick_up(_map.own)
	_expect(_inventory.total(_sword) == 7, "a pile under a crate is gone")
	before = _all()
	await _close()
	await _open_still()
	_expect_same(before, "opened a third time")
	await _close()


func _check_back_as_made() -> void:
	_clear()
	await _open_still()
	await _wait()
	_stand(FREE)
	_rules.break_block(TABLE)
	_piles.clear()
	_inventory.add(_table, 1)
	_expect(_rules.changed_squares().size() == 1, "one change is %d" % _rules.changed_squares().size())
	_expect(_rules.put_back(_table, TABLE), "the table can't go back")
	_expect(_rules.changed_squares().is_empty(), "the map as it was made counts as changed")
	await _close()
	await _open_still()
	_expect(_piles.all().is_empty(), "picked up piles are back")
	_expect(_rules.block_at(TABLE) == _table, "the table isn't there")
	await _close()


func _check_moved_bench() -> void:
	_clear()
	await _open_still()
	await _wait()
	_stand(FREE + Vector2i(0, 3))
	_inventory.add(_bench, 2)
	var bench: Vector2i = MapSquares.NOWHERE
	for cell: Vector2i in _map.block_work.objects.get_used_cells():
		if _rules.block_at(cell) == _bench and _rules.squares.is_ground(cell + Vector2i.LEFT):
			if _rules.squares.object_on(cell + Vector2i.LEFT) == MapSquares.NOWHERE:
				bench = cell
	_expect(bench != MapSquares.NOWHERE, "no bench with room left of it")
	_rules.break_block(bench)
	_expect(_rules.put_back(_bench, bench + Vector2i.LEFT), "the bench can't stand one further left")
	var before: Dictionary = _all()
	await _close()
	await _open_still()
	_expect_same(before, "a bench moved by one")
	await _close()


func _check_start_place() -> void:
	_clear()
	await _open_still()
	await _wait()
	var start: Vector2 = _player.position
	_stand(FREE)
	_inventory.add(_crate, 100)
	for x: int in range(-1, 2):
		for y: int in range(-1, 2):
			_rules.put(_crate, START + Vector2i(x, y))
	await _close()
	_open()
	var feet: Vector2 = _player.feet()
	_expect(_rules.squares.is_free(Rect2(feet, Vector2.ZERO).grow(_player.feet_radius())), "the player starts inside something")
	_expect(feet.distance_to(start + FEET) < SQUARE * 3.0, "the player starts far away, at %s" % feet)
	await _wait(10)
	_expect(_player.feet().distance_to(feet) < 1.0 and not _player.is_in_air(), "the player is pushed away")
	# Only the square beside Kiostz is left.
	var npc: Npc = _hud.npcs[0]
	var near: Vector2i = _rules.squares.free_square_near(
		_rules.squares.square_at(npc.global_position), 12.0, [_rules.squares.square_at(npc.global_position)]
	)
	_expect(maxi(absi(near.x - 8), absi(near.y - 10)) > 1, "a free square beside Kiostz: %s" % near)
	await _close()


func _check_pile_at_start() -> void:
	_clear()
	await _open_still()
	await _wait()
	_inventory.add(_potion, 3)
	_piles.lay(_potion, 9, _player.feet())
	await _close()
	_open()
	await _wait(10)
	_expect(_inventory.total(_potion) == 3, "a pile at the start place is picked up at once")
	var start: Vector2 = _player.position
	_player.put_at(_middle(FREE), 0.0)
	await _wait()
	_player.put_at(start, 0.0)
	await _wait()
	_expect(_inventory.total(_potion) == 12, "the pile isn't picked up after coming back")
	await _close()


func _write(data: SaveData) -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	SaveFile.new(PATH).write(data.to_plain())


func _check_strange_map() -> void:
	_clear()
	await _open_still()
	var made: Dictionary = _all()
	var water: Vector2i = MapSquares.NOWHERE
	for cell: Vector2i in _map.block_work.ground.get_used_cells():
		if not _rules.squares.is_ground(cell):
			water = cell
	var tree: Vector2i = MapSquares.NOWHERE
	for cell: Vector2i in _map.block_work.objects.get_used_cells():
		if _rules.block_at(cell) == null:
			tree = cell
	await _close()
	var data: SaveData = SaveData.new()
	for square: Vector2i in [water, Vector2i(-3, 4), Vector2i(1_000_000, 2)]:
		data.add_square(square, _crate)
		data.add_pile(_potion, 1, _middle(square), SaveData.Lies.ON_GROUND)
	data.add_square(tree, null)
	data.add_square(tree + Vector2i(0, 0), _crate)
	data.add_square(FREE, _crate)
	data.add_square(FREE + Vector2i.LEFT, _bench)
	_write(data)
	await _open_still()
	var now: Dictionary = _all()
	_expect(_rules.block_at(FREE) == _crate, "a good square beside bad ones isn't there")
	var tiles: Dictionary = now["tiles"]
	tiles.erase(FREE)
	_expect(tiles == made["tiles"], "a strange save changed the made map")
	_expect(_piles.all().is_empty(), "piles lie outside the map or in water")
	await _close()
	# A pile that is said to lie on or under a block that isn't there.
	data = SaveData.new()
	data.add_pile(_potion, 1, _middle(FREE), SaveData.Lies.ON_BLOCK)
	data.add_pile(_sword, 1, _middle(FREE), SaveData.Lies.UNDER_BLOCK)
	_write(data)
	await _open_still()
	for pile: Pile in _piles.all():
		_expect(_piles.lies_of(pile) == Piles.Lies.ON_GROUND, "a pile hangs in the air")
	await _close()


func _check_bag_rules() -> void:
	_clear()
	var data: SaveData = SaveData.new()
	data.owner.items = [_potion, null, _sword]
	data.owner.amounts = PackedInt32Array([5, 0, 1])
	for extra: int in 14:
		data.owner.items.append(_crate if extra == 13 else null)
		data.owner.amounts.append(8 if extra == 13 else 0)
	data.owner.hotbar = [_potion, _potion, _table, _bench, _sword, null, _crate]
	data.owner.locked = PackedInt32Array([0, 1, 0, 1, 7])
	data.owner.order = PackedInt32Array([3, 0, 0, 1, 2])
	data.owner.selected = 7
	data.owner.tool = 9
	data.visitors["tom"] = SavedBag.new()
	data.visitors["tom"].items = [_sword]
	data.visitors["tom"].amounts = PackedInt32Array([2])
	_write(data)
	await _open_still()
	_expect(_inventory.size() == 16 and _inventory.item_at(2) == _sword, "the slots moved")
	_expect(_inventory.total(_crate) == 8, "what was in slot 17 is gone")
	var places: Array[ItemKind] = []
	for place: int in Hotbar.PLACES:
		places.append(_hotbar.item_at(place))
	_expect(places == [_potion, null, null, _bench, _sword, null], "the hotbar: %s" % [places])
	_expect(_hotbar.is_locked(3) and not _hotbar.is_locked(4) and not _hotbar.is_locked(1), "the locks")
	_expect(_hotbar.has_tool(Hotbar.Tool.PUNCH), "an impossible choice isn't the punch")
	_inventory.add(_potion, 1)
	await _close()
	await _open_still()
	_expect(_map.bags["tom"].amounts[0] == 2, "a visitor's bag is lost by a write")
	await _close()


## 1,440 squares.
func _full_map() -> SaveData:
	var data: SaveData = SaveData.new()
	for x: int in 72:
		for y: int in 20:
			data.add_square(Vector2i(x, y), _crate)
	return data


func _check_loading() -> void:
	_clear()
	_write(_full_map())
	var told: Array[int] = [0]
	_open()
	_saved.loaded.connect(func() -> void: told[0] += 1)
	var start: Vector2 = _player.position
	_expect(_saved.is_loading() and _hud._cover.visible, "no cover while loading")
	var last: int = _rules.changed_squares().size()
	var frames: int = 0
	while _saved.is_loading() and frames < 200:
		for event: InputEvent in _presses():
			get_viewport().push_input(event)
		Input.action_press(&"move_right")
		await get_tree().process_frame
		frames += 1
		var now: int = _rules.changed_squares().size()
		_expect(now - last <= 64, "%d squares in one frame" % (now - last))
		last = now
		if _saved.is_loading():
			_expect(_player.position == start, "the player walks while loading")
			_expect(not _hud._menu.is_open() and not _hud._bag.is_open(), "the menu or the bag opens while loading")
			_expect(not _hud._touch_controls.visible or frames < 2, "the touch controls show while loading")
	Input.action_release(&"move_right")
	_expect(told[0] == 1 and not _hud._cover.visible, "loading doesn't end: told %d times" % told[0])
	_expect(frames >= 15, "loading took only %d frames" % frames)
	_expect(not _saved.is_loading(), "still loading after %d frames" % frames)
	await get_tree().process_frame
	_expect(_hud._touch_controls.visible and _hud._is_free(), "the controls don't come back")
	await _close()


func _presses() -> Array[InputEvent]:
	var events: Array[InputEvent] = []
	for action: StringName in [&"ui_cancel", &"bag", &"chat"]:
		for event: InputEvent in InputMap.action_get_events(action):
			if event is InputEventKey:
				var key: InputEventKey = event.duplicate()
				key.keycode = key.physical_keycode if key.keycode == KEY_NONE else key.keycode
				key.pressed = true
				events.append(key)
				break
	return events


func _check_left_while_loading() -> void:
	_clear()
	_write(_full_map())
	var before: PackedByteArray = FileAccess.get_file_as_bytes(PATH)
	_open()
	await get_tree().process_frame
	_expect(_saved.is_loading(), "loaded already")
	_rules.take_away(Vector2i(0, 0))
	await _close()
	_expect(FileAccess.get_file_as_bytes(PATH) == before, "half a map was saved")


func _check_together() -> void:
	_clear()
	await _open_still()
	await _wait()
	_stand(FREE)
	_inventory.add(_crate, 5)
	_rules.place(_map.own, _crate, FREE + Vector2i(2, 0))
	var own: Dictionary = _all()
	await _close()
	MadeUpSession.new(GameSession.State.HOSTING, 2).stand_in(get_tree())
	await _open_still()
	_hud._menu.close()
	await _wait()
	_expect_same(own, "hosting opens another map")
	_inventory.add(_sword, 3)
	own = _all()
	await _close()
	var saved: PackedByteArray = FileAccess.get_file_as_bytes(PATH)
	MadeUpSession.new(GameSession.State.VISITING, 2).stand_in(get_tree())
	_open(PATH)
	_hud._menu.close()
	await _wait()
	_expect(_saved.is_loading() and _hud._cover.visible, "a visitor doesn't wait for the host's map")
	_expect(_rules.changed_squares().is_empty() and _inventory.total(_crate) == 0, "a visitor sees the own map")
	_rules.break_block(TABLE)
	_inventory.add(_sword, 3)
	await _close()
	_expect(FileAccess.get_file_as_bytes(PATH) == saved, "a visit was saved")
	MadeUpSession.new(GameSession.State.ALONE, 1).stand_in(get_tree())
	await _open_still()
	_expect_same(own, "back alone")
	await _close()


func _check_lines() -> void:
	_clear()
	await _open_still()
	_expect(_note().is_empty(), "a new game says: " + _note())
	_inventory.add(_potion, 1)
	_saved._save.write_now()
	_inventory.add(_potion, 1)
	await _close()
	var file: FileAccess = FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string("damaged")
	file.close()
	await _open_still()
	_expect("one before it" in _note(), "an older save says: " + _note())
	_hud._end_save_line(_hud._save_line)
	_expect(_note().is_empty(), "the line doesn't end")
	DirAccess.make_dir_absolute(PATH + SaveFile.WRITING)
	_inventory.add(_potion, 1)
	_saved._save.write_now()
	_expect("Can't save" in _note(), "a full disk says: " + _note())
	DirAccess.remove_absolute(PATH + SaveFile.WRITING)
	_saved._save.write_now()
	_expect(_note().is_empty(), "after it worked the bar says: " + _note())
	await _close()


func _note() -> String:
	return _hud._top_bar._note.text


func _count() -> Dictionary[ItemKind, int]:
	var count: Dictionary[ItemKind, int] = {}
	for kind: ItemKind in LIST.kinds:
		count[kind] = _inventory.total(kind)
	for pile: Pile in _piles.all():
		count[pile.item] += pile.amount
	for cell: Vector2i in _map.block_work.objects.get_used_cells():
		var block: BlockKind = _rules.block_at(cell)
		if block != null:
			count[block] += 1
	return count


func _check_nothing_lost() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 14
	_clear()
	await _open_still()
	await _wait()
	for kind: ItemKind in LIST.kinds:
		_inventory.add(kind, 40)
	var before: Dictionary[ItemKind, int] = _count()
	var places: int = 0
	for step: int in 1000:
		var square: Vector2i = FREE + Vector2i(random.randi_range(-3, 3), random.randi_range(-3, 3))
		var kind: ItemKind = LIST.kinds[random.randi_range(0, LIST.kinds.size() - 1)]
		match random.randi_range(0, 5):
			0:
				var block: BlockKind = LIST.kinds[random.randi_range(7, LIST.kinds.size() - 1)]
				if _rules.place(_map.own, block, square):
					places += 1
			1:
				if _rules.block_at(square) != null:
					_rules.break_block(square)
			2:
				_player._direction = random.randi_range(0, 7)
				_map.pile_rules.drop(_map.own, kind, random.randi_range(1, 30))
			_:
				if _rules.squares.is_free(Rect2(_middle(square), Vector2.ZERO).grow(12.0)):
					_stand(square)
				_map.pile_rules.pick_up(_map.own)
		if step % 100 == 99:
			var all: Dictionary = _all()
			await _close()
			await _open_still()
			_expect_same(all, "step %d" % step)
			_stand(FREE)
			await _wait()
	_expect(_count() == before, "items were lost or copied: %s, not %s" % [_count().values(), before.values()])
	_expect(places > 20, "only %d placed" % places)
	await _close()


## The usual place, from below a check: neither read nor written.
func _check_player_save() -> void:
	var usual: String = SavedLevel.FOLDER + "/main" + SavedLevel.EXTENSION
	var is_own: bool = not FileAccess.file_exists(usual)
	if is_own:
		DirAccess.make_dir_recursive_absolute(SavedLevel.FOLDER)
		SaveFile.new(usual).write(_full_map().to_plain())
	var before: PackedByteArray = FileAccess.get_file_as_bytes(usual)
	await _open_still("")
	_expect(_saved.path.is_empty() and not _saved.is_loading(), "a check reads the player's save")
	_rules.break_block(TABLE)
	_inventory.add(_potion, 1)
	await _close()
	_expect(FileAccess.get_file_as_bytes(usual) == before, "a check writes the player's save")
	if is_own:
		DirAccess.remove_absolute(usual)
