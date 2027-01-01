extends Node
## Automatic checks of what a save holds: there and back, unknown items, and values that are
## impossible. A wrong result prints an error.

const LIST: ItemCatalog = preload("res://items/item_catalog.tres")

var _checks: int = 0
var _finished: bool = false
var _potion: ItemKind = LIST.find(&"potion")
var _sword: ItemKind = LIST.find(&"sword")
var _crate: ItemKind = LIST.find(&"crate")
var _bench: ItemKind = LIST.find(&"bench")


func _ready() -> void:
	_check_there_and_back()
	_check_empty()
	_check_unknown()
	_check_squares()
	_check_piles()
	_check_bags()
	_check_rubbish()
	_finished = true
	print("save data: %d checks done" % _checks)


func _exit_tree() -> void:
	if not _finished:
		push_error("save data: the checks did not finish")


func _expect(passed: bool, what: String) -> void:
	_checks += 1
	if not passed:
		push_error("save data: " + what)


func _bag(items: Array[ItemKind], amounts: Array[int]) -> SavedBag:
	var bag: SavedBag = SavedBag.new()
	bag.items = items
	bag.amounts = PackedInt32Array(amounts)
	return bag


func _sample() -> SaveData:
	var data: SaveData = SaveData.new()
	data.add_square(Vector2i(3, 4), _crate)
	data.add_square(Vector2i(-5, 60000), null)
	data.add_square(Vector2i(7, 7), _bench)
	data.add_pile(_potion, 12, Vector2(100.25, 33.5), SaveData.Lies.ON_GROUND)
	data.add_pile(_crate, 1000, Vector2(1.0, 2.0), SaveData.Lies.UNDER_BLOCK)
	data.owner = _bag([_potion, null, _sword], [100, 0, 1])
	data.owner.hotbar = [_sword, null, _potion]
	data.owner.locked = PackedInt32Array([1, 0, 0])
	data.owner.order = PackedInt32Array([2, 0, 1])
	data.owner.selected = 3
	data.owner.tool = 1
	data.visitors["tom"] = _bag([_crate], [5])
	data.visitors["zoë"] = _bag([null, _bench], [0, 6])
	return data


## As the file gives it back: nothing in it is shared with what was written.
func _plain() -> Dictionary:
	return bytes_to_var(var_to_bytes(_sample().to_plain()))


func _read(plain: Variant) -> SaveData:
	return SaveData.from_plain(plain, LIST)


func _check_there_and_back() -> void:
	var data: SaveData = _read(_plain())
	_expect(data.to_plain() == _sample().to_plain(), "not the same after writing and reading")
	_expect(data.square_count() == 3, "%d squares, not 3" % data.square_count())
	_expect(data.square_at(1) == Vector2i(-5, 60000) and data.block_at(1) == null, "an empty square")
	_expect(data.square_at(2) == Vector2i(7, 7) and data.block_at(2) == _bench, "a bench")
	_expect(data.pile_count() == 2, "%d piles, not 2" % data.pile_count())
	_expect(data.pile_item(0) == _potion and data.pile_amount(0) == 12, "a pile")
	_expect(data.pile_place(0) == Vector2(100.25, 33.5), "the place of a pile")
	_expect(data.pile_lies(1) == SaveData.Lies.UNDER_BLOCK, "how a pile lies")
	_expect(data.owner.items == [_potion, null, _sword], "the slots")
	_expect(data.owner.amounts == PackedInt32Array([100, 0, 1]), "the amounts")
	_expect(data.owner.hotbar == [_sword, null, _potion], "the hotbar")
	_expect(data.owner.selected == 3 and data.owner.tool == 1, "what is selected")
	_expect(data.visitors["tom"].items[0] == _crate, "a visitor's bag")
	_expect(data.visitors["zoë"].amounts[1] == 6, "another visitor's bag")


func _check_empty() -> void:
	var data: SaveData = _read(SaveData.new().to_plain())
	_expect(data.square_count() == 0 and data.pile_count() == 0, "an empty game has things in it")
	_expect(data.owner.items.is_empty() and data.visitors.is_empty(), "an empty game has bags")
	var visited: SaveData = SaveData.new()
	visited.visitors["tom"] = _bag([null, null], [0, 0])
	_expect(_read(visited.to_plain()).visitors.is_empty(), "a visitor with nothing takes room")


func _check_unknown() -> void:
	# The ids of the sample are crate, bench and potion.
	var plain: Dictionary = _plain()
	plain["ids"] = PackedStringArray(["crate", "gone_one", "potion"])
	var data: SaveData = _read(plain)
	_expect(data.square_count() == 3 and data.block_at(2) == null, "an unknown block isn't an empty square")
	_expect(data.block_at(0) == _crate, "the block beside an unknown one")
	plain = _plain()
	plain["ids"] = PackedStringArray(["crate", "bench", "gone_one"])
	data = _read(plain)
	_expect(data.pile_count() == 1 and data.pile_item(0) == _crate, "an unknown pile")
	plain = _plain()
	plain["owner"]["items"] = PackedStringArray(["gone_one", "", "sword"])
	plain["owner"]["hotbar"] = PackedStringArray(["sword", "", "gone_one"])
	plain["visitors"]["zoë"]["items"] = PackedStringArray(["crate", "gone_one"])
	plain["visitors"]["zoë"]["amounts"] = PackedInt32Array([1, 6])
	data = _read(plain)
	_expect(data.owner.items == [null, null, _sword], "an unknown item in the bag")
	_expect(data.owner.amounts[0] == 0, "an unknown item leaves its amount")
	_expect(data.owner.hotbar == [_sword, null, null], "an unknown item in the hotbar")
	_expect(data.visitors["zoë"].items == [_crate, null], "an unknown item of a visitor")


func _with(key: String, value: Variant) -> SaveData:
	var plain: Dictionary = _plain()
	plain[key] = value
	return _read(plain)


func _check_squares() -> void:
	_expect(_with("squares", PackedInt32Array([1, 2, 0, 0, 5, 5, 0])).square_count() == 1, "a list cut off")
	_expect(_with("squares", PackedInt32Array([1, 2, 1, 0])).square_count() == 0, "another level")
	_expect(_with("squares", PackedInt32Array([1, 2, 0, 9])).block_at(0) == null, "an id past the end")
	_expect(_with("squares", PackedInt32Array([1, 2, 0, -7])).block_at(0) == null, "an id below -1")
	var data: SaveData = _with("squares", PackedInt32Array([1, 2, 0, 0, 1, 2, 0, -1]))
	_expect(data.square_count() == 1 and data.block_at(0) == _crate, "the same square twice")
	data = _with("squares", PackedInt32Array([1, 2, 0, 2]))
	_expect(data.square_count() == 1 and data.block_at(0) == null, "a potion standing on the map")
	_expect(data.owner.items[2] == _sword, "bad squares took the bag with them")


func _check_piles() -> void:
	for amount: int in [0, -1, SaveData.MOST_IN_PILE + 1]:
		_expect(_with("piles", PackedInt32Array([0, amount, 0, 0])).pile_count() == 0, "a pile of %d" % amount)
	_expect(_with("piles", PackedInt32Array([0, SaveData.MOST_IN_PILE, 0, 0])).pile_count() == 1, "a huge pile")
	for lies: int in [-1, 3]:
		_expect(_with("piles", PackedInt32Array([0, 1, 0, lies])).pile_count() == 0, "a pile that lies %d" % lies)
	_expect(_with("piles", PackedInt32Array([0, 1, 2, 0])).pile_count() == 0, "a pile on another level")
	_expect(_with("piles", PackedInt32Array([-1, 1, 0, 0])).pile_count() == 0, "a pile of nothing")
	_expect(_with("pile_places", PackedVector2Array([Vector2.ONE])).pile_count() == 1, "fewer places than piles")
	for bad: Vector2 in [Vector2(NAN, 1.0), Vector2(1.0, INF)]:
		_expect(_with("pile_places", PackedVector2Array([bad, bad])).pile_count() == 0, "a pile at %s" % bad)


func _check_bags() -> void:
	var plain: Dictionary = _plain()
	plain["owner"]["items"] = PackedStringArray(["potion", "potion", "potion", "potion"])
	plain["owner"]["amounts"] = PackedInt32Array([0, -1, 101])
	var bag: SavedBag = _read(plain).owner
	_expect(bag.items == [null, null, _potion, null], "impossible amounts: " + str(bag.amounts))
	_expect(bag.amounts == PackedInt32Array([0, 0, 100, 0]), "an amount over the limit isn't cut: " + str(bag.amounts))
	plain = _plain()
	plain["owner"]["selected"] = "sword"
	plain["owner"]["tool"] = 1.0
	plain["owner"]["locked"] = [true]
	bag = _read(plain).owner
	_expect(bag.selected == 0 and bag.tool == 0 and bag.locked.is_empty(), "words where numbers belong")
	plain = _plain()
	var good: Dictionary = plain["owner"]
	plain["visitors"] = {"": good, 5: good, "x".repeat(65): good, "tom": 3, "ann": good}
	var visitors: Dictionary[String, SavedBag] = _read(plain).visitors
	_expect(visitors.size() == 1 and visitors.has("ann"), "impossible visitors: " + str(visitors.keys()))


func _check_rubbish() -> void:
	for value: Variant in [null, 5, "text", [], {}, {"squares": 1, "piles": "x", "owner": [], "visitors": 2}]:
		var data: SaveData = _read(value)
		_expect(data.square_count() == 0 and data.owner.items.is_empty(), "rubbish: %s" % [value])
