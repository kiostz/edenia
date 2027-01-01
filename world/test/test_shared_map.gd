extends Node
## Automatic checks of building together: one host and its visitors, each with a whole level
## of their own, and messages that take their time. A wrong result prints an error.

const LIST: ItemCatalog = preload("res://items/item_catalog.tres")
const FOLDER: String = "user://test_shared_map"
const PATH: String = FOLDER + "/main.save"
const SPEED: int = 8
## Open ground around it, for 3 squares.
const FREE: Vector2i = Vector2i(40, 12)

var _checks: int = 0
var _finished: bool = false
var _group: MadeUpGroup
var _potion: ItemKind = LIST.find(&"potion")
var _sword: ItemKind = LIST.find(&"sword")
var _crate: BlockKind = LIST.find(&"crate") as BlockKind
var _table: BlockKind = LIST.find(&"table") as BlockKind


func _ready() -> void:
	_run.call_deferred()


func _exit_tree() -> void:
	if not _finished:
		push_error("shared map: the checks did not finish")


func _run() -> void:
	await _check_join()
	await _check_see_through()
	await _check_two_crates()
	await _check_hits()
	await _check_moving_slots()
	await _check_pick_up_and_drop()
	await _check_broken_below()
	await _check_block_in_the_way()
	await _check_nonsense()
	await _check_coming_back()
	await _check_dropping_out()
	await _check_change_while_loading()
	_clear()
	_finished = true
	print("shared map: %d checks done" % _checks)


func _expect(passed: bool, what: String) -> void:
	_checks += 1
	if not passed:
		push_error("shared map: " + what)


func _clear() -> void:
	if not DirAccess.dir_exists_absolute(FOLDER):
		return
	for file: String in DirAccess.get_files_at(FOLDER):
		DirAccess.remove_absolute(FOLDER.path_join(file))
	DirAccess.remove_absolute(FOLDER)


## A host and `count` visitors on FREE, each message `late` ticks on its way.
func _begin(count: int, late: int = 0, path: String = "") -> void:
	_group = MadeUpGroup.new()
	add_child(_group)
	_group.run_fast(SPEED, 16)
	_group.always_late = late
	_group.add("Ann", path)
	for index: int in count:
		_group.add(["Tom", "Bea", "Cleo"][index])
	await _group.all_loaded()
	for copy: MadeUpGroup.Copy in _group.copies:
		_group.stand(copy, FREE)
	await _group.settle()


func _end() -> void:
	# A level finishes putting itself together in its first frame.
	await get_tree().process_frame
	_group.end()
	_group.free()
	await get_tree().physics_frame


func _visitor() -> MadeUpGroup.Copy:
	return _group.copies[1]


## The visitor's bag as the host has it.
func _guest() -> Carrier:
	return _group.host().map._host._guests[_visitor().id].carrier


func _give(item: ItemKind, amount: int) -> void:
	_guest().inventory.add(item, amount)
	await _group.settle()


func _expect_same(what: String) -> void:
	var wanted: Dictionary = _group.host().state()
	for copy: MadeUpGroup.Copy in _group.copies.slice(1):
		var now: Dictionary = copy.state()
		for key: String in wanted:
			_expect(now[key] == wanted[key], "%s: %s of %s differ" % [what, key, copy.session.own_name()])
			if now[key] != wanted[key]:
				var one: Dictionary = wanted[key]
				var two: Dictionary = now[key]
				for each: Variant in one:
					if not two.has(each) or two[each] != one[each]:
						print("  host ", each, " ", one[each], ", visitor ", two.get(each))
				for each: Variant in two:
					if not one.has(each):
						print("  only visitor ", each, " ", two[each])
		var carrier: Carrier = _group.host().map._host._guests[copy.id].carrier
		_expect(
			SavedLevel.bag_of(copy.map.own).to_plain() == SavedLevel.bag_of(carrier).to_plain(),
			"%s: the bag of %s" % [what, copy.session.own_name()]
		)


## All of each kind: on the map, in piles, in bags, and in bags that wait.
func _count() -> Dictionary[ItemKind, int]:
	var map: SharedMap = _group.host().map
	var count: Dictionary[ItemKind, int] = {}
	for kind: ItemKind in LIST.kinds:
		count[kind] = map.own.inventory.total(kind)
	for pile: Pile in map.piles.all():
		count[pile.item] += pile.amount
	for cell: Vector2i in map.block_work.objects.get_used_cells():
		if map.block_rules.block_at(cell) != null:
			count[map.block_rules.block_at(cell)] += 1
	var bags: Dictionary[String, SavedBag] = map.bags_now()
	for owner_name: String in bags:
		for slot: int in bags[owner_name].items.size():
			if bags[owner_name].items[slot] != null:
				count[bags[owner_name].items[slot]] += bags[owner_name].amounts[slot]
	return count


func _check_join() -> void:
	_group = MadeUpGroup.new()
	add_child(_group)
	_group.run_fast(SPEED, 1)
	var host: MadeUpGroup.Copy = _group.add("Ann")
	await _group.pass_ticks(5)
	_group.stand(host, FREE)
	host.map.block_rules.put(_table, FREE + Vector2i(2, 0))
	host.map.piles.lay(_potion, 5, MadeUpGroup.middle(FREE + Vector2i(2, 0)))
	host.map.piles.lay(_sword, 5, MadeUpGroup.middle(FREE + Vector2i(-2, 0)))
	host.map.block_rules.put(_crate, FREE + Vector2i(-2, 0))
	host.map.block_rules.hit(1, FREE + Vector2i(2, 0))
	host.map.block_rules.break_block(Vector2i(4, 9))
	var visitor: MadeUpGroup.Copy = _group.add("Tom")
	_expect(visitor.hud._cover.visible and not visitor.is_loaded(), "a newcomer sees no cover")
	await _group.all_loaded()
	_expect(not visitor.hud._cover.visible, "the cover stays")
	_expect(visitor.map.own.inventory.item_at(0) == null, "a newcomer has a full bag")
	_expect(visitor.map.block_work._cracks.size() == 1, "no cracks on a damaged block")
	_expect_same("joined")
	_expect(visitor.player.position.distance_to(host.others.start_place()) < 1.0, "starts at %s" % visitor.player.position)
	await _end()


func _check_see_through() -> void:
	await _begin(1, 9)
	var visitor: MadeUpGroup.Copy = _visitor()
	var work: BlockWork = visitor.map.block_work
	await _give(_crate, 5)
	visitor.map.ask(PlayerAsk.choose(_crate))
	_expect(visitor.map.own.hotbar.selected() == _crate, "selecting waits for the host")
	var square: Vector2i = FREE + Vector2i(2, 0)
	visitor.press(square)
	visitor.release()
	_expect(work._promised.has(square) and not visitor.has(square), "no see-through block at once")
	_expect(visitor.total(_crate) == 5, "the bag changed before the answer")
	visitor.press(square)
	visitor.release()
	_expect(work._promised.size() == 1, "two on one square")
	await _group.pass_ticks(15)
	_expect(work._promised.has(square), "the answer came early")
	await _group.settle()
	_expect(visitor.has(square) and work._promised.is_empty(), "not solid after the answer")
	_expect(visitor.total(_crate) == 4, "%d crates left" % visitor.total(_crate))
	# The host is faster on the same square.
	square = FREE + Vector2i(-2, 0)
	visitor.press(square)
	visitor.release()
	_group.host().map.block_rules.put(_table, square)
	await _group.settle()
	_expect(work._promised.is_empty() and visitor.total(_crate) == 4, "refused, but it costs something")
	_expect(visitor.map.block_rules.block_at(square) == _table, "the first one isn't there")
	_expect(visitor.hud._bag._message.text == "No room here", "it says: " + visitor.hud._bag._message.text)
	_expect_same("placed and refused")
	await _end()


func _check_two_crates() -> void:
	await _begin(1, 9)
	var visitor: MadeUpGroup.Copy = _visitor()
	await _give(_crate, 2)
	visitor.map.ask(PlayerAsk.choose(_crate))
	visitor.press(FREE + Vector2i(-2, 1))
	visitor.aim(FREE + Vector2i(2, 1))
	visitor.release()
	_expect(visitor.map.block_work._promised.size() == 2, "%d see-through" % visitor.map.block_work._promised.size())
	await _group.settle()
	_expect(visitor.has(FREE + Vector2i(-2, 1)) and visitor.has(FREE + Vector2i(-1, 1)), "not both are placed")
	_expect(not visitor.has(FREE + Vector2i(0, 1)) and visitor.total(_crate) == 0, "more than two")
	_expect(visitor.map.own.hotbar.selected() == null, "a used up crate is selected")
	_expect_same("two crates")
	await _end()


func _check_hits() -> void:
	await _begin(2, 6)
	_group.most_late = 6
	var square: Vector2i = FREE + Vector2i(1, 0)
	_group.host().map.block_rules.put(_crate, square)
	await _group.settle()
	# Held for a second, uneven delay or not: 4 hits break it.
	_visitor().press(square)
	_expect(_visitor().map.block_work._spare_smoke.is_empty(), "no smoke at once")
	_expect(_visitor().map.block_work._hit_sound.playing, "no sound at once")
	await _group.pass_ticks(50)
	_visitor().release()
	await _group.settle()
	_expect(not _visitor().has(square), "4 hits don't break it")
	_expect(_group.host().map.piles.on_square(square).size() == 1, "no item")
	var far: FarPunches = _group.copies[2].map.block_work._far_punches
	_expect(far._next == 4, "another visitor hears %d punches" % far._next)
	_expect(_visitor().map.block_work._far_punches._next == 0, "their own from afar")
	# Two on one block.
	_group.host().map.block_rules.put(_table, square)
	await _group.settle()
	var before: Dictionary[ItemKind, int] = _count()
	for copy: MadeUpGroup.Copy in _group.copies:
		copy.press(square)
	await _group.pass_ticks(60)
	for copy: MadeUpGroup.Copy in _group.copies:
		copy.release()
	await _group.settle()
	_expect(not _group.host().has(square) and _count() == before, "three on one block: lost or copied")
	_expect_same("hits")
	# Healing.
	_group.host().map.block_rules.put(_table, square)
	await _group.settle()
	_visitor().press(square)
	_visitor().release()
	await _group.settle()
	_expect(_group.copies[2].map.block_work._cracks.size() == 1, "others see no cracks")
	await _group.pass_ticks(8 * 60)
	await _group.settle()
	_expect(_group.copies[2].map.block_work._cracks.is_empty(), "it doesn't heal for others")
	_expect_same("healed")
	await _end()


func _check_moving_slots() -> void:
	await _begin(1, 12)
	var visitor: MadeUpGroup.Copy = _visitor()
	await _give(_potion, 7)
	await _give(_sword, 3)
	var slots: Inventory = visitor.map.own.inventory
	for step: int in 20:
		visitor.map.ask(PlayerAsk.move(_potion, slots._items.find(_potion), (step * 5 + 3) % 16))
		var at: int = slots._items.find(_potion)
		for tick: int in 4:
			await _group.pass_ticks(1)
			_expect(slots._items.find(_potion) == at, "the potion jumps back in step %d" % step)
	await _group.settle()
	_expect_same("20 moves")
	# The host took it away meanwhile: what was asked is undone.
	visitor.map.ask(PlayerAsk.move(_sword, slots._items.find(_sword), 9))
	_guest().inventory.take(_sword, 3)
	await _group.settle()
	_expect(visitor.total(_sword) == 0, "a sword that is gone")
	visitor.map.ask(PlayerAsk.choose(_potion))
	visitor.map.ask(PlayerAsk.lock(_potion, visitor.map.own.hotbar._items.find(_potion), true))
	visitor.map.ask(PlayerAsk.hold(Hotbar.Tool.WRENCH))
	visitor.map.ask(PlayerAsk.hold(Hotbar.Tool.WRENCH))
	await _group.settle()
	_expect(visitor.map.own.hotbar.has_tool(Hotbar.Tool.WRENCH), "the tool")
	_expect_same("hotbar")
	await _end()


func _check_pick_up_and_drop() -> void:
	await _begin(2, 6)
	var visitor: MadeUpGroup.Copy = _visitor()
	_group.stand(_group.copies[2], FREE + Vector2i(3, 3))
	_group.stand(_group.host(), FREE + Vector2i(-3, 3))
	await _give(_potion, 9)
	visitor.map.ask(PlayerAsk.drop(_potion, 4))
	_expect(visitor.total(_potion) == 9, "dropped before the answer")
	await _group.settle()
	_expect(visitor.total(_potion) == 5, "%d left" % visitor.total(_potion))
	_expect_same("dropped")
	# Two touch one pile.
	_group.host().map.piles.lay(_sword, 5, MadeUpGroup.middle(FREE + Vector2i(0, -2)))
	_group.stand(visitor, FREE + Vector2i(0, -2))
	_group.stand(_group.copies[2], FREE + Vector2i(0, -2))
	await _group.settle()
	_expect(visitor.total(_sword) + _group.copies[2].total(_sword) == 5, "one pile for two")
	_expect(visitor.total(_sword) * _group.copies[2].total(_sword) == 0, "both have some")
	_expect_same("picked up")
	# A full bag says so, and only to its owner.
	_guest().inventory.add(_sword, 2000)
	_group.host().map.piles.lay(_crate, 5, MadeUpGroup.middle(FREE + Vector2i(2, -2)))
	_group.stand(visitor, FREE + Vector2i(2, -2))
	await _group.settle()
	_expect(visitor.hud._bag._message.text == "Bag is full", "a full bag says nothing")
	_expect(_group.copies[2].hud._bag._message.text != "Bag is full", "it tells someone else")
	_expect_same("full")
	await _end()


func _check_broken_below() -> void:
	await _begin(1, 9)
	var visitor: MadeUpGroup.Copy = _visitor()
	var square: Vector2i = FREE + Vector2i(0, -2)
	_group.host().map.block_rules.put(_table, square)
	await _group.settle()
	# Up onto the table from below.
	_group.stand(visitor, FREE + Vector2i(0, -1))
	await _group.settle()
	visitor.walks = Vector2.UP
	visitor.jumps = true
	await _group.pass_ticks(34)
	visitor.walks = Vector2.ZERO
	await _group.pass_ticks(30)
	await _group.settle()
	_expect(visitor.player.feet_height() > 0.0, "not on the table, at %s" % visitor.player.position)
	_expect(_guest().stance.height() > 0.0, "not on it for the host")
	var before: int = _group.put_backs
	_group.host().map.block_rules.break_block(square)
	await _group.settle()
	_expect(visitor.player.feet_height() == 0.0 and _guest().stance.height() == 0.0, "they don't fall")
	_expect(_group.put_backs == before, "put back %d times" % (_group.put_backs - before))
	await _end()


func _check_block_in_the_way() -> void:
	for late: int in [3, 9, 15]:
		await _begin(1, late)
		var visitor: MadeUpGroup.Copy = _visitor()
		_group.stand(_group.host(), FREE + Vector2i(0, 2))
		await _group.settle()
		visitor.walks = Vector2.LEFT
		var before: int = _group.put_backs
		for tick: int in 120:
			# As soon as it is free for the host, which is late.
			var square: Vector2i = FREE + Vector2i(-1, 0)
			if not _group.host().has(square) and tick == 4:
				var is_free: bool = _group.host().map.block_rules.can_place(_crate, square)
				_expect(is_free, "not free for the host")
				_group.host().map.block_rules.put(_crate, square)
			await _group.pass_ticks(1)
		_expect(_group.put_backs - before <= 1, "%d late: put back %d times" % [late, _group.put_backs - before])
		_expect(visitor.player.feet().x > (FREE.x * 64.0) - 1.0, "%d late: walked through the crate, to %s" % [late, visitor.player.feet()])
		visitor.walks = Vector2.DOWN
		var from: float = visitor.player.feet().y
		await _group.pass_ticks(20)
		_expect(visitor.player.feet().y > from + 20.0, "%d late: stuck" % late)
		visitor.walks = Vector2.ZERO
		await _group.settle()
		_expect(visitor.player.feet().distance_to(_guest().stance.feet()) < 1.0, "%d late: the host sees them elsewhere" % late)
		await _end()


func _check_nonsense() -> void:
	await _begin(1)
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 5
	await _give(_crate, 5)
	var changes: Changes = _group.host().session.changes
	var id: int = _visitor().id
	var before: Dictionary = _group.host().state()
	for step: int in 1000:
		var bytes: PackedByteArray = PackedByteArray()
		bytes.resize(random.randi_range(0, 80))
		for at: int in bytes.size():
			bytes[at] = random.randi() % 256
		changes.asks_came.emit(id, bytes)
		if step % 50 == 0:
			await _group.pass_ticks(2)
	await _group.pass_ticks(40)
	_expect(_group.host().state() == before, "nonsense changed the map")
	# A well-formed message about what isn't possible.
	var packet: ChangePacket = _group.host().map._host._packet
	var number: int = 1
	for ask: PlayerAsk in [
		PlayerAsk.place(_crate, Vector2i(-5, -5)), PlayerAsk.place(_crate, FREE + Vector2i(9, 0)),
		PlayerAsk.place(_table, FREE + Vector2i(1, 0)), PlayerAsk.hit(Vector2i(4, 9)),
		PlayerAsk.hit(Vector2i(30_000, 2)), PlayerAsk.drop(_crate, -5), PlayerAsk.drop(_potion, 5),
		PlayerAsk.move(_crate, 200, 3),
	]:
		changes.asks_came.emit(id, packet.asks(MovePacket.visitor(99, 1, MovePose.new()), number, [ask]))
		number += 1
	await _group.pass_ticks(10)
	_expect(_group.host().state() == before, "something impossible changed the map")
	_expect(_guest().inventory.total(_crate) == 5, "or the bag")
	await _end()


func _check_coming_back() -> void:
	_clear()
	await _begin(1, 3, PATH)
	await _give(_potion, 7)
	await _give(_sword, 3)
	_visitor().map.ask(PlayerAsk.move(_potion, 0, 11))
	_visitor().map.ask(PlayerAsk.choose(_sword))
	_visitor().map.ask(PlayerAsk.lock(_sword, _visitor().map.own.hotbar._items.find(_sword), true))
	await _group.settle()
	var bag: Dictionary = SavedLevel.bag_of(_guest()).to_plain()
	_group.cut_off(_visitor())
	var on_disk: SaveFile = SaveFile.new(PATH)
	on_disk.read()
	_expect(SaveData.from_plain(on_disk.content, LIST).visitors.has("tom"), "the bag isn't saved when they leave")
	var other: MadeUpGroup.Copy = _group.add("Bea")
	await _group.all_loaded()
	_expect(other.total(_potion) == 0, "someone else has the bag")
	_group.add("TOM")
	await _group.all_loaded()
	_expect(SavedLevel.bag_of(_group.copies[2].map.own).to_plain() == bag, "another bag after coming back")
	_expect_same("came back")
	var map: SharedMap = _group.host().map
	var guests: int = map._host._guests.size()
	var carriers: int = map.block_rules.carriers.size()
	for time: int in 10:
		var guest: MadeUpGroup.Copy = _group.add("Cleo")
		# Some before the map came, some after.
		await _group.pass_ticks(2 + time * 3)
		await get_tree().process_frame
		_group.cut_off(guest)
	_expect(map._host._guests.size() == guests, "guests are left behind")
	_expect(map.block_rules.carriers.size() == carriers, "carriers are left behind")
	_expect(map._host._session.changes.ready_ids().size() == guests, "numbers are left behind")
	# The host closes the map with both in it, and hosts again.
	await _end()
	await _begin(0, 0, PATH)
	_group.add("tom")
	await _group.all_loaded()
	_expect(SavedLevel.bag_of(_visitor().map.own).to_plain() == bag, "another bag after the host came back")
	await _end()


## Cut off around the tick in which the host gives them a pile.
func _check_dropping_out() -> void:
	for cut: int in range(0, 9):
		await _begin(1, 2)
		var before: Dictionary[ItemKind, int] = _count()
		before[_sword] += 5
		_group.host().map.piles.lay(_sword, 5, MadeUpGroup.middle(FREE + Vector2i(1, 0)))
		_group.stand(_group.host(), FREE + Vector2i(0, 3))
		_visitor().walks = Vector2.RIGHT
		await _group.pass_ticks(4 + cut * 2)
		_group.cut_off(_visitor())
		await _group.pass_ticks(3)
		_expect(_count() == before, "cut off after %d ticks: lost or copied" % (4 + cut * 2))
		var saved: Dictionary[String, SavedBag] = _group.host().map.bags
		var in_bag: bool = saved.has("tom") and saved["tom"].has_items()
		_expect(in_bag == _group.host().map.piles.on_square(FREE + Vector2i(1, 0)).is_empty(), "in both places or none")
		await _end()


## 1,440 squares, and something else happens in each tick until the newcomer is done.
func _check_change_while_loading() -> void:
	_clear()
	var data: SaveData = SaveData.new()
	for x: int in 72:
		for y: int in 20:
			if absi(x - FREE.x) > 4 or absi(y - FREE.y) > 4:
				data.add_square(Vector2i(x, y), _crate)
	DirAccess.make_dir_recursive_absolute(FOLDER)
	SaveFile.new(PATH).write(data.to_plain())
	await _begin(0, 2, PATH)
	var host: MadeUpGroup.Copy = _group.host()
	for kind: ItemKind in LIST.kinds:
		host.map.own.inventory.add(kind, 50)
	var before: Dictionary[ItemKind, int] = _count()
	var visitor: MadeUpGroup.Copy = _group.add("Tom")
	var step: int = 0
	var while_coming: int = 0
	while not visitor.is_loaded() and step < 1000:
		var square: Vector2i = FREE + Vector2i(step % 5 - 2, (step * 3) % 5 - 2)
		if host.map.block_rules.block_at(square) != null:
			host.map.block_rules.break_block(square)
		elif step % 4 == 3:
			host.player._direction = step % 8
			host.map.ask(PlayerAsk.drop(_potion, 2))
		else:
			host.map.ask(PlayerAsk.place(_table if step % 2 == 0 else _crate, square))
		while_coming += 1 if visitor.saved._part == SavedLevel.Part.COMING else 0
		step += 1
		await _group.pass_ticks(1)
	_expect(while_coming >= 3 and step > while_coming + 10, "only %d and %d steps" % [while_coming, step])
	await _group.settle()
	_expect(_count() == before, "lost or copied")
	_expect_same("changed while loading")
	await _end()
