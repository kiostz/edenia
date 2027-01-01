class_name SaveData
extends RefCounted
## What one save holds: the squares that differ from the map as it was made, the piles, the
## owner's bag and a bag for each visitor. `to_plain()` gives numbers and words only, for the
## file. No nodes.

enum Lies { ON_GROUND, ON_BLOCK, UNDER_BLOCK }

const MOST_IN_PILE: int = 1_000_000_000
const LONGEST_NAME: int = 64
## How many numbers a square and a pile take in their lists.
const PARTS: int = 4
## The level of the map's only floor.
const FLOOR: int = 0
const NOTHING: int = -1

var owner: SavedBag = SavedBag.new()
## By name, in small letters.
var visitors: Dictionary[String, SavedBag] = {}

var _ids: PackedStringArray = PackedStringArray()
## The kinds that `_ids` names, and where each is in it.
var _kinds: Array[ItemKind] = []
var _index_of: Dictionary[ItemKind, int] = {}
## x, y, floor and id.
var _squares: PackedInt32Array = PackedInt32Array()
## Id, amount, floor and one of `Lies`.
var _piles: PackedInt32Array = PackedInt32Array()
var _places: PackedVector2Array = PackedVector2Array()


## Leaves out everything that is unknown or impossible. A square whose block is unknown is
## empty: with the made map's block back on it, that block would exist twice.
static func from_plain(value: Variant, catalog: ItemCatalog) -> SaveData:
	var data: SaveData = SaveData.new()
	if not value is Dictionary:
		return data
	var plain: Dictionary = value
	var kinds: Array[ItemKind] = SavedBag.kinds_in(plain.get("ids"), catalog)
	data._take_squares(SavedBag.numbers_in(plain.get("squares")), kinds)
	var places: Variant = plain.get("pile_places")
	if places is PackedVector2Array:
		data._take_piles(SavedBag.numbers_in(plain.get("piles")), places, kinds)
	data.owner = SavedBag.from_plain(plain.get("owner"), catalog)
	var others: Variant = plain.get("visitors")
	if others is Dictionary:
		data._take_visitors(others, catalog)
	return data


static func _kind_at(index: int, kinds: Array[ItemKind]) -> ItemKind:
	return kinds[index] if index >= 0 and index < kinds.size() else null


func to_plain() -> Dictionary:
	var bags: Dictionary = {}
	for visitor: String in visitors:
		if visitors[visitor].has_items():
			bags[visitor] = visitors[visitor].to_plain()
	return {
		"ids": _ids, "squares": _squares, "piles": _piles, "pile_places": _places,
		"owner": owner.to_plain(), "visitors": bags,
	}


## `block` stands on `square`, or nothing if it is null.
func add_square(square: Vector2i, block: ItemKind) -> void:
	_squares.append(square.x)
	_squares.append(square.y)
	_squares.append(FLOOR)
	_squares.append(NOTHING if block == null else _index(block))


func add_pile(item: ItemKind, amount: int, place: Vector2, lies: Lies) -> void:
	_piles.append(_index(item))
	_piles.append(amount)
	_piles.append(FLOOR)
	_piles.append(lies)
	_places.append(place)


func square_count() -> int:
	@warning_ignore("integer_division")
	return _squares.size() / PARTS


func square_at(index: int) -> Vector2i:
	return Vector2i(_squares[index * PARTS], _squares[index * PARTS + 1])


## Null if nothing stands there.
func block_at(index: int) -> ItemKind:
	return _kind_at(_squares[index * PARTS + 3], _kinds)


func pile_count() -> int:
	return _places.size()


func pile_item(index: int) -> ItemKind:
	return _kinds[_piles[index * PARTS]]


func pile_amount(index: int) -> int:
	return _piles[index * PARTS + 1]


func pile_place(index: int) -> Vector2:
	return _places[index]


func pile_lies(index: int) -> Lies:
	return _piles[index * PARTS + 3] as Lies


func _index(kind: ItemKind) -> int:
	if not _index_of.has(kind):
		_index_of[kind] = _kinds.size()
		_kinds.append(kind)
		_ids.append(String(kind.id))
	return _index_of[kind]


func _take_squares(numbers: PackedInt32Array, kinds: Array[ItemKind]) -> void:
	var seen: Dictionary[Vector2i, bool] = {}
	for at: int in range(0, numbers.size() - PARTS + 1, PARTS):
		var square: Vector2i = Vector2i(numbers[at], numbers[at + 1])
		if numbers[at + 2] == FLOOR and not seen.has(square):
			seen[square] = true
			add_square(square, _kind_at(numbers[at + 3], kinds) as BlockKind)


func _take_piles(numbers: PackedInt32Array, places: PackedVector2Array, kinds: Array[ItemKind]) -> void:
	@warning_ignore("integer_division")
	for index: int in mini(numbers.size() / PARTS, places.size()):
		var at: int = index * PARTS
		var item: ItemKind = _kind_at(numbers[at], kinds)
		var amount: int = numbers[at + 1]
		var lies: int = numbers[at + 3]
		if item == null or amount < 1 or amount > MOST_IN_PILE or numbers[at + 2] != FLOOR:
			continue
		if lies >= Lies.ON_GROUND and lies <= Lies.UNDER_BLOCK and places[index].is_finite():
			add_pile(item, amount, places[index], lies as Lies)


func _take_visitors(bags: Dictionary, catalog: ItemCatalog) -> void:
	for key: Variant in bags:
		var visitor: String = str(key)
		if key is String and not visitor.is_empty() and visitor.length() <= LONGEST_NAME:
			var bag: SavedBag = SavedBag.from_plain(bags[key], catalog)
			if bag.has_items():
				visitors[visitor] = bag
