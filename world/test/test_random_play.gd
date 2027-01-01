extends Node
## An automatic check that nothing is lost or copied: a host and three visitors do random
## things at once, with messages that take their time, and someone leaves and comes back. A
## wrong result prints an error. `-- --seed=<n>` makes another run.

const LIST: ItemCatalog = preload("res://items/item_catalog.tres")
const SPEED: int = 8
const FREE: Vector2i = Vector2i(40, 12)
const ACTIONS: int = 1000
const NAMES: Array[String] = ["Ann", "Tom", "Bea", "Cleo"]
## After so many actions everything is counted.
const COUNT_EVERY: int = 50

var _checks: int = 0
var _finished: bool = false
var _group: MadeUpGroup
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
## What was asked for, to see that it was a real mix.
var _asked: PackedInt32Array = PackedInt32Array()


func _ready() -> void:
	_run.call_deferred()


func _exit_tree() -> void:
	if not _finished:
		push_error("random play: the check did not finish")


func _run() -> void:
	var run_seed: int = 27
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--seed="):
			run_seed = argument.trim_prefix("--seed=").to_int()
	_random.seed = run_seed
	_asked.resize(PlayerAsk.Kind.size())
	_group = MadeUpGroup.new()
	add_child(_group)
	_group.run_fast(SPEED, run_seed)
	_group.always_late = 3
	_group.most_late = 9
	for player_name: String in NAMES:
		_group.add(player_name)
	await _group.all_loaded()
	var map: SharedMap = _group.host().map
	for copy: MadeUpGroup.Copy in _group.copies:
		_group.stand(copy, FREE)
		for kind: ItemKind in LIST.kinds:
			_carrier(copy).inventory.add(kind, 40)
	for x: int in 5:
		map.block_rules.put(LIST.find(&"crate") as BlockKind, FREE + Vector2i(x - 2, -2))
	await _group.settle()
	var before: Dictionary[ItemKind, int] = _count()
	for action: int in ACTIONS:
		_act(_group.copies[_random.randi() % _group.copies.size()])
		await _group.pass_ticks(1 + _random.randi() % 3)
		if action % COUNT_EVERY == 0:
			_expect(_count() == before, "lost or copied after %d actions" % action)
		if action % 300 == 299:
			_group.cut_off(_group.copies[1 + _random.randi() % (_group.copies.size() - 1)])
			_expect(_count() == before, "lost or copied when someone left")
		if action % 300 == 50 and _group.copies.size() < NAMES.size():
			_group.add(_missing())
	for copy: MadeUpGroup.Copy in _group.copies:
		copy.release()
		copy.walks = Vector2.ZERO
	await _group.all_loaded()
	await _group.settle()
	_expect(_count() == before, "lost or copied at the end")
	# Until all damage has healed, a message about it can be on its way at any moment.
	await _group.pass_ticks(8 * 60)
	await _group.settle()
	_expect_same("at the end")
	for kind: int in _asked.size():
		_expect(_asked[kind] >= 10, "only %d asks of kind %d" % [_asked[kind], kind])
	_expect(map.block_rules.changed_squares().size() > 5, "hardly anything was built")
	print("random play: %d actions, %s, put back %d times" % [ACTIONS, _asked, _group.put_backs])
	# A level finishes putting itself together in its first frame.
	await get_tree().process_frame
	_group.end()
	_group.free()
	await get_tree().physics_frame
	_finished = true
	print("random play: %d checks done" % _checks)


func _act(copy: MadeUpGroup.Copy) -> void:
	if not copy.is_loaded():
		return
	var item: ItemKind = LIST.kinds[_random.randi() % LIST.kinds.size()]
	var square: Vector2i = FREE + Vector2i(_random.randi_range(-3, 3), _random.randi_range(-3, 3))
	var bag: Carrier = copy.map.own
	var wanted: PlayerAsk = null
	match _random.randi() % 14:
		0, 1:
			copy.walks = Vector2.from_angle(_random.randf() * TAU).round()
			if copy.player.position.distance_to(MadeUpGroup.middle(FREE)) > 250.0:
				copy.walks = copy.player.position.direction_to(MadeUpGroup.middle(FREE)).round()
		2:
			copy.walks = Vector2.ZERO
			copy.jumps = true
		3, 4, 5:
			wanted = PlayerAsk.hit(square)
		6, 7:
			while not item is BlockKind:
				item = LIST.kinds[_random.randi() % LIST.kinds.size()]
			wanted = PlayerAsk.place(item as BlockKind, square)
		8:
			wanted = PlayerAsk.drop(item, _random.randi_range(1, 30))
		9:
			wanted = PlayerAsk.move(item, _random.randi() % 16, _random.randi() % 16)
		10:
			wanted = PlayerAsk.choose(item)
		11:
			wanted = PlayerAsk.select(item)
		12:
			wanted = PlayerAsk.tidy() if _random.randi() % 2 == 0 else PlayerAsk.hold(Hotbar.Tool.WRENCH)
		13:
			var place: int = _random.randi() % Hotbar.PLACES
			if bag.hotbar.item_at(place) != null:
				wanted = PlayerAsk.lock(bag.hotbar.item_at(place), place, _random.randi() % 2 == 0)
	if wanted != null:
		_asked[wanted.kind] += 1
		copy.map.ask(wanted)


func _missing() -> String:
	for player_name: String in NAMES:
		if not _group.copies.any(
			func(copy: MadeUpGroup.Copy) -> bool: return copy.session.own_name() == player_name
		):
			return player_name
	return ""


func _carrier(copy: MadeUpGroup.Copy) -> Carrier:
	if copy == _group.host():
		return copy.map.own
	return _group.host().map._host._guests[copy.id].carrier


func _expect(passed: bool, what: String) -> void:
	_checks += 1
	if not passed:
		push_error("random play: " + what)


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
