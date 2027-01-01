extends Node2D
## Automatic checks of breaking and placing on the full test level: reach, what refuses a
## block, the items around it, and that nothing is lost. A wrong result prints an error.

const LIST: ItemCatalog = preload("res://items/item_catalog.tres")
const SQUARE: float = 64.0
const FEET: Vector2 = Vector2(0.0, 8.0)
const RADIUS: float = 12.0
const TICK: float = 1.0 / 60.0
## Open ground around it, for 3 squares.
const FREE: Vector2i = Vector2i(21, 9)
const TABLE: Vector2i = Vector2i(4, 9)

var _checks: int = 0
var _finished: bool = false
var _refused: Array[int] = [0]
var _potion: ItemKind = LIST.find(&"potion")
var _crate: BlockKind = LIST.find(&"crate") as BlockKind
var _table: BlockKind = LIST.find(&"table") as BlockKind
var _bench: BlockKind = LIST.find(&"bench") as BlockKind
var _chest: BlockKind = LIST.find(&"chest") as BlockKind

@onready var _player: Player = $TestplayFullLevel/Sorted/Player
@onready var _npc: Npc = $TestplayFullLevel/Sorted/Kiostz
@onready var _objects: TileMapLayer = $TestplayFullLevel/Sorted/Objects
@onready var _ground: TileMapLayer = $TestplayFullLevel/Ground
@onready var _decoration: TileMapLayer = $TestplayFullLevel/Decoration
@onready var _piles: Piles = $TestplayFullLevel/Piles
@onready var _work: BlockWork = $TestplayFullLevel/BlockWork
@onready var _map: SharedMap = $TestplayFullLevel/SharedMap
@onready var _rules: BlockRules = _map.block_rules
@onready var _hud: LevelHud = $TestplayFullLevel/LevelHud
@onready var _inventory: Inventory = _hud._inventory
@onready var _hotbar: Hotbar = _hud._hotbar


func _ready() -> void:
	Engine.max_fps = Engine.physics_ticks_per_second
	_player.set_physics_process(false)
	_map.set_physics_process(false)
	_work.refused.connect(func() -> void: _refused[0] += 1)
	@warning_ignore("missing_await")
	_run()


func _exit_tree() -> void:
	if not _finished:
		push_error("building: the checks did not finish")


func _run() -> void:
	for i: int in 3:
		await get_tree().physics_frame
	_check_reach()
	_check_all_blocks()
	_check_open_chest()
	_check_bench()
	_check_lamp_post()
	_check_held()
	_check_one_press()
	_check_held_placing()
	_check_refused()
	_check_allowed()
	_check_not_selected()
	_check_tools()
	_check_sounds()
	_check_switched_off()
	_check_full_square()
	_check_items_under()
	_check_cracks()
	_check_two_players()
	_check_far_sound()
	_check_preview()
	await _check_smoke()
	await _check_standing_on_it()
	_check_nothing_lost()
	await _check_sounds_end()
	_finished = true
	print("building: %d checks done" % _checks)


func _expect(passed: bool, what: String) -> void:
	_checks += 1
	if not passed:
		push_error("building: " + what)


func _middle(square: Vector2i) -> Vector2:
	return (Vector2(square) + Vector2(0.5, 0.5)) * SQUARE


func _stand(at: Vector2, height: float = 0.0) -> void:
	_player.global_position = at + FEET
	_player.motion.feet = height
	_player.motion.speed = 0.0
	_player.motion.state = JumpMotion.State.STANDING if height > 0.0 else JumpMotion.State.GROUND


## Lets the work go on without a frame, so nothing else happens meanwhile.
func _pass(seconds: float) -> void:
	for tick: int in roundi(seconds / TICK):
		_rules.advance(TICK)
		_work._physics_process(TICK)


## Until the next press hits at once.
func _rest() -> void:
	_work.release()
	_work._clock.cancel()
	_pass(0.35)


## Holds the press long enough to break any block.
func _break(square: Vector2i) -> void:
	_rest()
	_work.press(_middle(square))
	_pass(1.5)
	_work.release()


func _has(square: Vector2i) -> bool:
	return _objects.get_cell_source_id(square) != -1


func _put(block: BlockKind, square: Vector2i) -> void:
	_rules.put(block, square)


func _erase(square: Vector2i) -> void:
	_rules._erase(square)


func _clear_piles() -> void:
	for square: Vector2i in _piles.squares().duplicate():
		for pile: Pile in _piles.on_square(square).duplicate():
			_piles._remove(pile)


func _empty_bag() -> void:
	for kind: ItemKind in LIST.kinds:
		_inventory.take(kind, _inventory.total(kind))


func _select(item: ItemKind, amount: int = 10) -> void:
	_empty_bag()
	_inventory.add(item, amount)
	_hotbar.choose(item)


func _items_on(square: Vector2i, item: ItemKind) -> int:
	var amount: int = 0
	for pile: Pile in _piles.on_square(square):
		if pile.item == item:
			amount += pile.amount
	return amount


func _check_reach() -> void:
	for corner: Vector2 in [Vector2(0.5, 0.5), Vector2(0.01, 0.01), Vector2(0.99, 0.99)]:
		_stand((Vector2(FREE) + corner) * SQUARE)
		for step: Vector2i in Player.FRONTS:
			_expect(_rules.is_in_reach(_map.own, FREE + step * 3), "3 squares to %s from %s are too far" % [step, corner])
			_expect(not _rules.is_in_reach(_map.own, FREE + step * 4), "4 squares to %s from %s are in reach" % [step, corner])
	_stand(_middle(FREE))
	_select(_crate)
	_refused[0] = 0
	_work.press(_middle(FREE + Vector2i(-4, 0)))
	_expect(not _has(FREE + Vector2i(-4, 0)) and _refused[0] == 0, "a press 4 squares away does something")
	_work.press(_middle(FREE + Vector2i(-3, 0)))
	_expect(_has(FREE + Vector2i(-3, 0)), "nothing placed 3 squares away")
	_clear_piles()
	_stand(_middle(FREE + Vector2i(1, 0)))
	_break(FREE + Vector2i(-3, 0))
	_expect(_has(FREE + Vector2i(-3, 0)) and _work._cracks.is_empty(), "hit from 4 squares away")
	_stand(_middle(FREE))
	_break(FREE + Vector2i(-3, 0))
	_expect(not _has(FREE + Vector2i(-3, 0)), "not broken 3 squares away")
	_clear_piles()


func _check_all_blocks() -> void:
	_stand(_middle(FREE))
	var square: Vector2i = FREE + Vector2i(-2, 0)
	var number: int = 0
	for kind: ItemKind in LIST.kinds:
		var block: BlockKind = kind as BlockKind
		if block == null:
			continue
		number += 1
		_select(block, 1)
		_work.press(_middle(square))
		_work.release()
		_expect(_objects.get_cell_atlas_coords(square) == block.tile, "%s isn't placed" % block.id)
		_expect(_inventory.total(block) == 0, "%s is still in the bag" % block.id)
		_rest()
		_work.press(_middle(square))
		_pass(0.73)
		_expect(_has(square), "%s breaks before the 4th hit" % block.id)
		_pass(0.04)
		_work.release()
		_expect(not _has(square), "%s doesn't break with the 4th hit" % block.id)
		_expect(_items_on(square, block) == 1 and _piles.on_square(square).size() == 1, "%s: not 1 of it on its square" % block.id)
		var pile: Pile = _piles.on_square(square)[0]
		_expect(pile.box.get_center() == _middle(square) and pile.height == 0.0, "%s lies at %s" % [block.id, pile.box])
		_clear_piles()
	_expect(number == 8, "%d blocks" % number)


func _check_open_chest() -> void:
	_stand(_middle(Vector2i(12, 13)))
	_empty_bag()
	_expect(_objects.get_cell_atlas_coords(Vector2i(12, 12)) == Vector2i(5, 3), "no open chest at 12,12")
	_break(Vector2i(12, 12))
	_expect(_items_on(Vector2i(12, 12), _chest) == 1, "the open chest gives no chest")
	_clear_piles()
	_select(_chest, 1)
	_work.press(_middle(Vector2i(12, 12)))
	_expect(_objects.get_cell_atlas_coords(Vector2i(12, 12)) == Vector2i(5, 2), "the chest isn't placed closed")


func _check_bench() -> void:
	_stand(_middle(FREE))
	var left: Vector2i = FREE + Vector2i(-3, -1)
	var right: Vector2i = left + Vector2i.RIGHT
	for pressed: Vector2i in [left, right]:
		_put(_bench, left)
		_break(pressed)
		_expect(not _has(left), "a press at %s doesn't break the bench" % pressed)
		_expect(_items_on(left, _bench) == 1, "the bench isn't on its left square")
		_clear_piles()
	_select(_bench, 1)
	for taken: Vector2i in [left, right]:
		_put(_crate, taken)
		_expect(not _rules.can_place(_bench, left), "a bench on the crate at %s" % taken)
		_erase(taken)
	_put(_bench, left)
	_expect(not _rules.can_place(_crate, right), "a crate on the bench's right half")
	_erase(left)
	_expect(_rules.can_place(_bench, left), "no bench on two free squares")


func _check_lamp_post() -> void:
	_stand(_middle(FREE))
	var lamp: BlockKind = LIST.find(&"lamp_post") as BlockKind
	var square: Vector2i = FREE + Vector2i(-2, 1)
	_put(lamp, square)
	_select(_crate, 1)
	_work.press(_middle(square + Vector2i.UP))
	_expect(_has(square + Vector2i.UP), "nothing can be placed behind a lamp post")
	_erase(square)
	_erase(square + Vector2i.UP)


func _check_held() -> void:
	_stand(_middle(FREE))
	_empty_bag()
	var first: Vector2i = FREE + Vector2i(-3, 0)
	_put(_crate, first)
	_put(_crate, first + Vector2i.RIGHT)
	_rest()
	_work.press(_middle(first))
	_pass(0.1)
	_stand(_middle(FREE + Vector2i.RIGHT))
	_pass(3.0)
	_expect(_rules.damage(first) == 1, "hit while out of reach")
	_stand(_middle(FREE))
	_pass(0.34)
	_expect(_rules.damage(first) == 2, "back in reach the hits don't go on")
	_pass(3.0)
	_expect(not _has(first), "the held press doesn't break it")
	_expect(_rules.damage(first + Vector2i.RIGHT) == 0, "the held press hits a block it isn't on")
	_select(_crate, 5)
	_work.aim(_middle(first))
	_pass(1.0)
	_expect(not _has(first) and _inventory.total(_crate) == 5, "a held press places after breaking")
	_work.aim(_middle(first + Vector2i.RIGHT))
	_pass(0.24)
	_expect(_rules.damage(first + Vector2i.RIGHT) == 1, "moved onto the next block, it isn't hit")
	_pass(1.0)
	_expect(not _has(first + Vector2i.RIGHT), "the next block doesn't break")
	# To and fro between two blocks: no faster, and each keeps its damage.
	_put(_crate, first)
	_put(_crate, first + Vector2i.RIGHT)
	_rest()
	_work.press(_middle(first))
	for tick: int in 31:
		_work.aim(_middle(first + Vector2i(tick % 2, 0)))
		_pass(TICK)
	var both: int = _rules.damage(first) + _rules.damage(first + Vector2i.RIGHT)
	_expect(both == 3, "%d hits on two blocks in 0.52 s" % both)
	_work.release()
	_work.aim(_middle(FREE + Vector2i(2, 0)))
	_expect(_work._target != FREE + Vector2i(2, 0), "a press let go still moves")
	_erase(first)
	_erase(first + Vector2i.RIGHT)
	_clear_piles()


func _check_one_press() -> void:
	_stand(_middle(FREE))
	_select(_crate, 5)
	var square: Vector2i = FREE + Vector2i(-2, 0)
	_work.press(_middle(square))
	_pass(2.0)
	_work.release()
	_expect(_inventory.total(_crate) == 4 and _rules.damage(square) == 0, "a held press that stays places more or hits")
	_put(_table, square + Vector2i.UP)
	_work.press(_middle(square + Vector2i.DOWN))
	_work.aim(_middle(square + Vector2i.UP))
	_pass(2.0)
	_work.release()
	_expect(_rules.damage(square + Vector2i.UP) == 0, "a press that placed hits the next block")
	_erase(square + Vector2i.UP)
	_erase(square + Vector2i.DOWN)
	_erase(square)
	_select(_crate, 1)
	_work.press(_middle(square))
	_work.press(_middle(square + Vector2i.UP))
	_expect(not _has(square + Vector2i.UP), "a second one placed from a single crate")
	_erase(square)


## Holding and moving on places a row.
func _check_held_placing() -> void:
	_stand(_middle(FREE))
	_select(_crate, 20)
	var row: Vector2i = FREE + Vector2i(-3, 1)
	_refused[0] = 0
	_work.press(_middle(row))
	# As a fast pointer does, over two squares at once.
	_work.aim(_middle(row + Vector2i(3, 0)))
	_work.aim(_middle(row + Vector2i(4, 0)))
	for x: int in 5:
		_expect(_has(row + Vector2i(x, 0)), "square %d of the row is free" % x)
	_work.aim(_middle(row))
	_pass(2.0)
	_expect(_inventory.total(_crate) == 15 and _work._cracks.is_empty(), "back over the row it places or hits")
	# Across the player, and out of reach and back.
	_work.aim(_middle(FREE + Vector2i(-1, 0)))
	_work.aim(_middle(FREE + Vector2i(4, 0)))
	_expect(not _has(FREE) and _has(FREE + Vector2i(3, 0)), "it doesn't pass the player")
	_expect(not _has(FREE + Vector2i(4, 0)) and _refused[0] == 0, "placed out of reach, or it complains")
	_stand(_middle(FREE + Vector2i(1, -1)))
	_work.aim(_middle(FREE + Vector2i(4, 0)))
	_expect(_has(FREE + Vector2i(4, 0)), "the square that came in reach stays free")
	_work.release()
	_work.aim(_middle(FREE + Vector2i(2, -1)))
	_expect(not _has(FREE + Vector2i(2, -1)), "it places after it was let go")
	_clear_blocks()
	_stand(_middle(FREE))
	_select(_crate, 2)
	_work.press(_middle(row))
	_work.aim(_middle(row + Vector2i(4, 0)))
	_expect(_has(row + Vector2i(1, 0)) and not _has(row + Vector2i(2, 0)), "2 crates don't fill 2 squares")
	_work.release()
	_clear_blocks()
	_select(_bench, 5)
	_work.press(_middle(row))
	for x: int in range(1, 5):
		_work.aim(_middle(row + Vector2i(x, 0)))
	_expect(_inventory.total(_bench) == 2, "%d benches left" % _inventory.total(_bench))
	_work.release()
	_clear_blocks()
	_select(_crate, 5)
	_work.press(_middle(row))
	_work.set_enabled(false)
	_work.aim(_middle(row + Vector2i(1, 0)))
	_work.set_enabled(true)
	_work.aim(_middle(row + Vector2i(2, 0)))
	_expect(_inventory.total(_crate) == 4, "it places after it was switched off")
	_clear_blocks()


## Around FREE.
func _clear_blocks() -> void:
	for x: int in range(-4, 6):
		for y: int in range(-3, 4):
			var square: Vector2i = FREE + Vector2i(x, y)
			if _rules.block_at(square) != null:
				_erase(square)


func _check_smoke() -> void:
	_stand(_middle(FREE))
	_empty_bag()
	var square: Vector2i = FREE + Vector2i(-2, 0)
	await get_tree().create_timer(0.8).timeout
	var made: int = _work._spare_smoke.size()
	_expect(made >= 1 and _smokes() == 0, "smoke stays after it ended")
	_put(_crate, square)
	_break(square)
	_expect(_smokes() == 4, "%d puffs of smoke for 4 hits" % _smokes())
	await get_tree().create_timer(0.8).timeout
	_expect(_smokes() == 0 and _work._spare_smoke.size() == made, "smoke isn't used again")
	_clear_piles()


func _smokes() -> int:
	var count: int = 0
	for node: Node in _player.get_parent().get_children():
		count += 1 if node is BlockSmoke else 0
	return count


func _first_ground(mark: String) -> Vector2i:
	for cell: Vector2i in _ground.get_used_cells():
		if _ground.get_cell_tile_data(cell).get_custom_data("mark") == mark and not _has(cell):
			return cell
	return Vector2i(-1, -1)


func _expect_refused(block: BlockKind, square: Vector2i, what: String) -> void:
	_select(block, 3)
	_refused[0] = 0
	var before: Vector2i = _objects.get_cell_atlas_coords(square)
	_work.press(_middle(square))
	_work.release()
	_expect(_refused[0] == 1, "%s: refused %d times" % [what, _refused[0]])
	_expect(_inventory.total(block) == 3, "%s: taken from the bag" % what)
	_expect(_objects.get_cell_atlas_coords(square) == before, "%s: placed" % what)


func _check_refused() -> void:
	for mark: String in ["water", "pit"]:
		var square: Vector2i = _first_ground(mark)
		_stand(_middle(square))
		_expect_refused(_crate, square, mark)
	_stand(_middle(Vector2i(0, 9)))
	_expect_refused(_crate, Vector2i(-1, 9), "outside the map")
	# Every kind of object that can't be broken.
	var seen: Array[Vector2i] = []
	for cell: Vector2i in _objects.get_used_cells():
		var tile: Vector2i = _objects.get_cell_atlas_coords(cell)
		if tile in seen or LIST.block_of(tile) != null:
			continue
		seen.append(tile)
		_stand(_middle(cell + Vector2i(2, 0)))
		_expect_refused(_crate, cell, "the object %s at %s" % [tile, cell])
	_expect(seen.size() > 20, "only %d kinds of objects" % seen.size())
	for kind: ItemKind in LIST.kinds:
		if kind is BlockKind:
			_put(kind as BlockKind, FREE)
			_expect(not _rules.can_place(_crate, FREE), "a crate on a %s" % kind.id)
			_erase(FREE)
	_stand(_middle(FREE))
	_expect_refused(_crate, FREE, "the player")
	_player.motion.state = JumpMotion.State.AIR
	_player.motion.feet = 30.0
	_expect_refused(_crate, FREE, "the player in the air")
	var kiostz: Vector2i = Vector2i((_npc.global_position + Vector2(0.0, -8.0)) / SQUARE)
	_stand(_middle(kiostz + Vector2i(2, 0)))
	_expect_refused(_crate, kiostz, "Kiostz")


func _check_allowed() -> void:
	var square: Vector2i = FREE + Vector2i.RIGHT
	# The crate's base is as wide as its square.
	_stand(Vector2(square.x * SQUARE - RADIUS - 1.0, _middle(square).y + 16.0))
	_expect(_rules.can_place(_crate, square), "no crate 1 pixel beside the player")
	_stand(Vector2(square.x * SQUARE - RADIUS + 1.0, _middle(square).y + 16.0))
	_expect(not _rules.can_place(_crate, square), "a crate 1 pixel inside the player")
	_stand(_middle(FREE))
	_piles.add(_potion, 5, FREE + Vector2i(-2, 0))
	_expect(_rules.can_place(_crate, FREE + Vector2i(-2, 0)), "no crate where items lie")
	_clear_piles()
	var flat: int = 0
	for cell: Vector2i in _decoration.get_used_cells():
		var mark: String = _ground.get_cell_tile_data(cell).get_custom_data("mark")
		if mark.is_empty() and _rules.squares.object_on(cell) == MapSquares.NOWHERE:
			_expect(_rules.can_place(_crate, cell), "no crate on the flat drawing at %s" % cell)
			flat += 1
	_expect(flat > 5, "only %d flat drawings" % flat)


func _check_not_selected() -> void:
	_stand(_middle(FREE))
	_empty_bag()
	_refused[0] = 0
	_work.press(_middle(FREE + Vector2i(-2, 0)))
	_select(_potion)
	_work.press(_middle(FREE + Vector2i(-2, 0)))
	_expect(_refused[0] == 0 and not _has(FREE + Vector2i(-2, 0)), "a press without a block does something")
	_expect(_inventory.total(_potion) == 10, "a potion was placed")


func _check_tools() -> void:
	_stand(_middle(FREE))
	_empty_bag()
	var square: Vector2i = FREE + Vector2i(-2, 0)
	_put(_crate, square)
	_rest()
	_work.press(_middle(square))
	_expect(_rules.damage(square) == 1, "the punch doesn't hit")
	_hotbar.hold(_hotbar.next_tool())
	_pass(2.0)
	_expect(_rules.damage(square) == 1, "the press goes on hitting with the wrench")
	_work.press(_middle(square))
	_pass(2.0)
	_work.release()
	_expect(_rules.damage(square) == 1, "the wrench hits")
	_select(_crate, 1)
	_work.press(_middle(square + Vector2i.UP))
	_expect(_has(square + Vector2i.UP), "a block isn't placed when the tool beside it is the wrench")
	_expect(_hotbar.has_tool(Hotbar.Tool.WRENCH), "the last block placed doesn't give the tool")
	_hotbar.hold(_hotbar.next_tool())
	_erase(square)
	_erase(square + Vector2i.UP)


## Punches at their real speed, longer than one sound lasts, leave nothing behind.
func _check_sounds_end() -> void:
	_silence()
	# The sound system lets go of ended sounds in its own time.
	await get_tree().create_timer(0.5).timeout
	var before: int = _work._hit_sound.stream.get_reference_count()
	for i: int in 6:
		_work._hit_sound.punch(0.0)
		await get_tree().create_timer(0.1).timeout
	await get_tree().create_timer(1.2).timeout
	var after: int = _work._hit_sound.stream.get_reference_count()
	_expect(after <= before, "%d uses of the sound, %d before" % [after, before])


## Which sound a punch makes.
func _check_sounds() -> void:
	_stand(_middle(FREE))
	_empty_bag()
	var square: Vector2i = FREE + Vector2i(-2, 0)
	_put(_crate, square)
	_expect_sound(square, true, "a crate")
	_erase(square)
	_expect_sound(square, false, "nothing")
	_put(_crate, FREE + Vector2i(-4, 0))
	_expect_sound(FREE + Vector2i(-4, 0), false, "a crate out of reach")
	_erase(FREE + Vector2i(-4, 0))
	for cell: Vector2i in _objects.get_used_cells():
		if _rules.block_at(cell) == null:
			_stand(_middle(cell + Vector2i(2, 0)))
			_expect_sound(cell, true, "an object that can't be broken")
			break
	_stand(_middle(FREE))
	_hotbar.hold(_hotbar.next_tool())
	_silence()
	_work.press(_middle(square))
	_pass(1.0)
	_expect(not _work._hit_sound.playing and not _work._nothing_sound.playing, "the wrench makes a sound")
	_hotbar.hold(_hotbar.next_tool())
	_select(_crate, 1)
	_work.press(_middle(square))
	_pass(1.0)
	_work.release()
	_expect(not _work._hit_sound.playing and not _work._nothing_sound.playing, "placing sounds like a punch")
	_erase(square)


func _silence() -> void:
	_rest()
	_work._hit_sound.stop()
	_work._nothing_sound.stop()


func _expect_sound(square: Vector2i, hits: bool, what: String) -> void:
	_silence()
	_work.press(_middle(square))
	_work.release()
	_expect(_work._hit_sound.playing == hits and _work._nothing_sound.playing != hits, "the wrong sound for " + what)
	_silence()


func _check_switched_off() -> void:
	_stand(_middle(FREE))
	_select(_crate)
	var square: Vector2i = FREE + Vector2i(-2, 0)
	_work.set_enabled(false)
	_work.press(_middle(square))
	_expect(not _has(square), "placed while switched off")
	_work.set_enabled(true)
	_put(_crate, square)
	_rest()
	_work.press(_middle(square))
	_work.set_enabled(false)
	_pass(3.0)
	_expect(_rules.damage(square) == 1, "hits go on while switched off")
	_pass(5.1)
	_expect(_rules.damage(square) == 0 and _work._cracks.is_empty(), "no healing while switched off")
	_work.set_enabled(true)
	_pass(1.0)
	_expect(_rules.damage(square) == 0, "an old press goes on")
	_erase(square)


func _check_full_square() -> void:
	_clear_piles()
	_put(_table, FREE + Vector2i(-2, 0))
	var square: Vector2i = FREE + Vector2i(-2, 0)
	_piles.lay(_potion, 1000, _middle(square) + Vector2(0.0, 16.0))
	var pile: Pile = _piles.on_square(square)[0]
	_expect(pile.height == 24.0 and _piles.stacks_on(square) == 10, "10 stacks don't lie on the table")
	_stand(_middle(FREE))
	_empty_bag()
	_break(square)
	_expect(not _has(square), "a block under 10 stacks doesn't break")
	_expect(_piles.stacks_on(square) == 11, "%d stacks after breaking" % _piles.stacks_on(square))
	for each: Pile in _piles.on_square(square):
		_expect(each.height == 0.0 and each.height_over == 0.0, "%s floats" % each.item.id)
	# More kinds than fit beside each other, and the same kind again.
	for kind: ItemKind in LIST.kinds.slice(0, 7):
		_piles.lay(kind, 1, _middle(square))
	for round_number: int in 2:
		for kind: ItemKind in LIST.kinds:
			if kind is BlockKind:
				_put(kind as BlockKind, square)
				_break(square)
	for kind: ItemKind in LIST.kinds:
		if kind is BlockKind:
			var wanted: int = 3 if kind == _table else 2
			_expect(_items_on(square, kind) == wanted, "%d %s on the full square" % [_items_on(square, kind), kind.id])
	_clear_piles()


func _touch(at: Vector2, height: float) -> int:
	_empty_bag()
	_stand(at, height)
	_map.pile_rules.pick_up(_map.own)
	return _inventory.total(_potion)


func _check_items_under() -> void:
	var square: Vector2i = FREE + Vector2i(-2, 0)
	var middle: Vector2 = _middle(square)
	for block: BlockKind in [_table, _chest]:
		var pile: Pile = _piles.add(_potion, 5, square)
		var ground_line: float = pile.position.y
		_put(block, square)
		var line: float = _rules.squares.sort_line_of(square)
		_expect(pile.box.get_center() == middle and pile.drawn_middle() == middle, "%s moves the items" % block.id)
		_expect(pile.position.y > line and pile.position.y < line + 1.0, "%s hides the items" % block.id)
		var in_front: Vector2 = Vector2(middle.x, (square.y + 1) * SQUARE + RADIUS)
		_expect(in_front.y + FEET.y > pile.position.y, "the items are drawn over a player in front")
		_expect(_touch(in_front, 0.0) == 0, "picked up through the %s" % block.id)
		if block == _table:
			_expect(_touch(middle + Vector2(0.0, 16.0), 24.0) == 5, "not picked up from on top of the table")
			pile = _piles.add(_potion, 5, square)
		_erase(square)
		pile = _piles.on_square(square)[0]
		_expect(pile.position.y == ground_line, "%s gone: sorted at %s, not %s" % [block.id, pile.position.y, ground_line])
		_put(block, square)
		# From behind, where the items stick out of the base.
		var back: float = _rules.squares.base_at(square, block.tile).position.y
		_expect(_touch(Vector2(middle.x, back - RADIUS), 0.0) == 5, "not picked up from behind the %s" % block.id)
		_erase(square)
		_clear_piles()


func _check_cracks() -> void:
	_stand(_middle(FREE))
	_empty_bag()
	var square: Vector2i = FREE + Vector2i(-2, 0)
	var source: TileSetAtlasSource = _objects.tile_set.get_source(0) as TileSetAtlasSource
	var sheet: Image = source.texture.get_image()
	if sheet.is_compressed():
		sheet.decompress()
	for kind: ItemKind in LIST.kinds:
		var block: BlockKind = kind as BlockKind
		if block == null:
			continue
		var drawn: Image = sheet.get_region(source.get_tile_texture_region(block.tile))
		var before: int = 0
		for steps: int in [25, 50, 75]:
			var cracks: Image = BlockCracks.picture_of(drawn, steps)
			var pixels: int = 0
			for x: int in cracks.get_width():
				for y: int in cracks.get_height():
					if cracks.get_pixel(x, y).a > 0.0:
						pixels += 1
						_expect(drawn.get_pixel(x, y).a > 0.0, "%s: a crack beside the drawing" % block.id)
			_expect(pixels >= before + 3, "%s: %d crack pixels at %d%% after %d" % [block.id, pixels, steps, before])
			before = pixels
	_put(_crate, square)
	_rest()
	_work.press(_middle(square))
	_work.release()
	_expect(_work._cracks.size() == 1, "no cracks after a hit")
	var line: float = _rules.squares.sort_line_of(square)
	var at: float = _work._cracks[square].position.y
	_expect(at > line and at < line + Piles.IN_FRONT, "the cracks are sorted at %s" % (at - line))
	_pass(7.9)
	_expect(_work._cracks.size() == 1, "the cracks are gone early")
	_pass(0.2)
	_expect(_work._cracks.is_empty() and _work._spare.size() >= 1, "the cracks stay")
	_expect(not _work.is_physics_processing() or not _work._clock.is_busy(), "still busy")
	_erase(square)


## Somebody else with `amount` crates, standing in the middle of `square`.
func _other(number: int, square: Vector2i, amount: int) -> Carrier:
	var who: Carrier = Carrier.new(number, 16)
	who.stance.put(_middle(square), 0.0, false, 0)
	who.inventory.add(_crate, amount)
	_rules.carriers.append(who)
	return who


func _check_two_players() -> void:
	_clear_piles()
	_empty_bag()
	_stand(_middle(FREE + Vector2i(0, 3)))
	var square: Vector2i = FREE + Vector2i(-1, 0)
	var one: Carrier = _other(2, FREE + Vector2i(-3, 0), 3)
	var two: Carrier = _other(3, FREE, 3)
	_expect(_rules.place(one, _crate, square), "the first isn't placed")
	_expect(not _rules.place(two, _crate, square) and two.inventory.total(_crate) == 3, "two on one square")
	_expect(one.inventory.total(_crate) == 2, "the first costs %d" % (3 - one.inventory.total(_crate)))
	for i: int in 2:
		_rules.hit(2, square)
		_expect(_has(square), "broken after %d hits" % (i * 2 + 1))
		_rules.hit(3, square)
	_expect(not _has(square) and _items_on(square, _crate) == 1, "%d crates from one" % _items_on(square, _crate))
	_rules.hit(2, square)
	_expect(_items_on(square, _crate) == 1, "a hit on nothing leaves an item")
	# Both touch the pile in the same tick.
	_clear_piles()
	_piles.add(_potion, 5, square)
	one.stance.put(_middle(square) + Vector2(-10.0, 0.0), 0.0, false, 0)
	two.stance.put(_middle(square) + Vector2(10.0, 0.0), 0.0, false, 0)
	_map.pile_rules.pick_up(one)
	_map.pile_rules.pick_up(two)
	_expect(one.inventory.total(_potion) == 5 and two.inventory.total(_potion) == 0, "both have the pile")
	for amount: int in [0, -1]:
		_map.pile_rules.drop(one, _potion, amount)
	_map.pile_rules.drop(two, _potion, 5)
	_expect(one.inventory.total(_potion) == 5 and _piles.all().size() == _piles_elsewhere(square), "dropped what isn't there")
	# What refuses, with nothing changed.
	two.stance.put(_middle(FREE), 0.0, false, 0)
	one.stance.put(_middle(FREE + Vector2i(-4, 0)), 0.0, false, 0)
	_expect(not _rules.place(two, _crate, FREE + Vector2i(-4, 0)), "placed 4 squares away")
	var base: Rect2 = _rules.squares.base_at(square, _crate.tile)
	one.stance.put(Vector2(base.position.x - RADIUS + 1.0, base.get_center().y), 0.0, false, 0)
	_expect(not _rules.place(two, _crate, square), "placed on someone's foot")
	one.inventory.take(_crate, 9)
	one.stance.put(Vector2(base.position.x - RADIUS - 1.0, base.get_center().y), 0.0, false, 0)
	_expect(not _rules.place(one, _crate, square) and not _has(square), "placed without having one")
	_expect(two.inventory.total(_crate) == 3, "refused, but taken from the bag")
	_expect(_rules.place(two, _crate, square), "not placed 1 pixel beside someone")
	# From another device, all at once.
	for i: int in 10:
		_rules.hit_when_due(two, square)
	_expect(_rules.damage(square) == 1, "%d hits at once" % _rules.damage(square))
	_pass(2.0)
	_expect(_rules.damage(square) == 3, "%d hits of ten at once" % _rules.damage(square))
	_rules.forget_player(3)
	_erase(square)
	_rules.carriers.resize(1)
	_clear_piles()


func _piles_elsewhere(square: Vector2i) -> int:
	return _piles.all().size() - _piles.on_square(square).size()


func _check_far_sound() -> void:
	var square: Vector2i = FREE + Vector2i(-2, 0)
	var sounds: Array[AudioStreamPlayer2D] = _work._far_punches._sounds
	for sound: AudioStreamPlayer2D in sounds:
		sound.stop()
	_work._far_punches._next = 0
	_put(_table, square)
	_rules.hit(_map.own.number, square)
	_expect(_playing(sounds) == 0, "an own punch sounds from afar")
	_rules.hit(5, square)
	_expect(_playing(sounds) == 1 and sounds[0].position == _middle(square), "no sound at the block")
	_expect(sounds[0].max_distance == 1500.0, "heard as far as %s" % sounds[0].max_distance)
	for i: int in 9:
		_work._far_punches.punch(_middle(square))
	_expect(_playing(sounds) == 8 and sounds.size() == 8, "%d at once" % _playing(sounds))
	for sound: AudioStreamPlayer2D in sounds:
		sound.stop()
	_erase(square)


func _playing(sounds: Array[AudioStreamPlayer2D]) -> int:
	var count: int = 0
	for sound: AudioStreamPlayer2D in sounds:
		count += 1 if sound.playing else 0
	return count


func _check_preview() -> void:
	_stand(_middle(FREE))
	_select(_crate, 1)
	var square: Vector2i = FREE + Vector2i(-2, 0)
	_work.preview(square)
	_expect(_work._preview.visible, "no preview on a free square")
	_work.preview(FREE)
	_expect(not _work._preview.visible, "a preview on the player")
	_work.preview(FREE + Vector2i(-4, 0))
	_expect(not _work._preview.visible, "a preview out of reach")
	_put(_table, square)
	_work.preview(square)
	_expect(not _work._preview.visible, "a preview on a table")
	_erase(square)
	_work.preview(square)
	_expect(_work._preview.visible, "no preview after the table is gone")
	_hotbar.choose(_crate)
	_hotbar.select(null)
	_work.preview(square)
	_expect(not _work._preview.visible, "a preview of nothing")


func _check_standing_on_it() -> void:
	_put(_crate, TABLE + Vector2i.RIGHT)
	for height: float in [24.0]:
		for square: Vector2i in [TABLE, TABLE + Vector2i.RIGHT]:
			_stand(_middle(square) + Vector2(0.0, 16.0), height)
			# What is under a moved player is known only after a step of the physics.
			for i: int in 2:
				await get_tree().physics_frame
			for i: int in 3:
				await get_tree().physics_frame
				_player.tick(TICK, Vector2.ZERO, false)
			_expect(_player.motion.feet == height, "not standing on the block at %s" % square)
			_break(square)
			for i: int in 60:
				await get_tree().physics_frame
				_player.tick(TICK, Vector2.ZERO, false)
			_expect(_player.motion.state == JumpMotion.State.GROUND and _player.motion.feet == 0.0, "still up after %s broke" % square)
			var there: Vector2 = _player.feet()
			_player.tick(TICK, Vector2.DOWN, false)
			_player.tick(TICK, Vector2.DOWN, false)
			_expect(_player.feet().y > there.y + 1.0, "stuck where %s broke" % square)
			_clear_piles()


func _all() -> Dictionary[ItemKind, int]:
	var all: Dictionary[ItemKind, int] = {}
	for kind: ItemKind in LIST.kinds:
		all[kind] = _inventory.total(kind)
	for square: Vector2i in _piles.squares():
		for pile: Pile in _piles.on_square(square):
			all[pile.item] += pile.amount
	for cell: Vector2i in _objects.get_used_cells():
		var block: BlockKind = _rules.block_at(cell)
		if block != null:
			all[block] += 1
	return all


func _check_nothing_lost() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 13
	_empty_bag()
	_clear_piles()
	for kind: ItemKind in LIST.kinds:
		_inventory.add(kind, 40)
	_stand(_middle(FREE))
	var before: Dictionary[ItemKind, int] = _all()
	var placed: int = 0
	var broken: int = 0
	for step: int in 3000:
		var square: Vector2i = FREE + Vector2i(random.randi_range(-3, 3), random.randi_range(-3, 3))
		match random.randi_range(0, 4):
			0, 1:
				var had: bool = _has(square)
				_hotbar.choose(LIST.kinds[random.randi_range(0, 14)])
				_work.press(_middle(square))
				_pass(random.randf_range(0.0, 1.2))
				_work.release()
				placed += 1 if _has(square) and not had else 0
				broken += 1 if had and not _has(square) else 0
			2:
				_player._direction = random.randi_range(0, 7)
				_map.pile_rules.drop(_map.own, LIST.kinds[random.randi_range(0, 14)], random.randi_range(1, 30))
			3:
				if _rules.squares.is_free(Rect2(_middle(square), Vector2.ZERO).grow(RADIUS)):
					_stand(_middle(square))
				_map.pile_rules.pick_up(_map.own)
				if not _has(FREE):
					_stand(_middle(FREE))
			4:
				_pass(random.randf_range(0.0, 0.5))
		if step % 50 == 0 and _all() != before:
			_expect(false, "step %d: %s, not %s" % [step, _all().values(), before.values()])
			return
	_expect(_all() == before, "at the end: %s, not %s" % [_all().values(), before.values()])
	_expect(placed > 50 and broken > 50, "only %d placed and %d broken" % [placed, broken])
