class_name SavedBag
extends RefCounted
## One player's bag and hotbar as a save holds them. No nodes.

## By slot. Null and 0 for an empty one.
var items: Array[ItemKind] = []
var amounts: PackedInt32Array = PackedInt32Array()
## By place of the hotbar: the item or null, 1 for a locked one, and who entered first.
var hotbar: Array[ItemKind] = []
var locked: PackedInt32Array = PackedInt32Array()
var order: PackedInt32Array = PackedInt32Array()
## 0 for the tool, or a place of the hotbar counted from 1.
var selected: int = 0
var tool: int = 0


## Leaves out every item that isn't in `catalog`, and every impossible value.
static func from_plain(value: Variant, catalog: ItemCatalog) -> SavedBag:
	var bag: SavedBag = SavedBag.new()
	if not value is Dictionary:
		return bag
	var plain: Dictionary = value
	bag.items = kinds_in(plain.get("items"), catalog)
	bag.amounts = numbers_in(plain.get("amounts"))
	bag.amounts.resize(bag.items.size())
	for slot: int in bag.items.size():
		if bag.items[slot] == null or bag.amounts[slot] < 1:
			bag.items[slot] = null
			bag.amounts[slot] = 0
		else:
			bag.amounts[slot] = mini(bag.amounts[slot], bag.items[slot].stack_limit)
	bag.hotbar = kinds_in(plain.get("hotbar"), catalog)
	bag.locked = numbers_in(plain.get("locked"))
	bag.order = numbers_in(plain.get("order"))
	bag.selected = _number_in(plain.get("selected"))
	bag.tool = _number_in(plain.get("tool"))
	return bag


## `value` if it is a list of whole numbers, or else an empty one.
static func numbers_in(value: Variant) -> PackedInt32Array:
	return value if value is PackedInt32Array else PackedInt32Array()


## The kinds that a list of ids names, null for an unknown one.
static func kinds_in(value: Variant, catalog: ItemCatalog) -> Array[ItemKind]:
	var kinds: Array[ItemKind] = []
	if value is PackedStringArray:
		var ids: PackedStringArray = value
		for id: String in ids:
			kinds.append(catalog.find(StringName(id)))
	return kinds


static func _number_in(value: Variant) -> int:
	return value if value is int else 0


static func _ids_of(kinds: Array[ItemKind]) -> PackedStringArray:
	var ids: PackedStringArray = PackedStringArray()
	for kind: ItemKind in kinds:
		ids.append("" if kind == null else String(kind.id))
	return ids


func has_items() -> bool:
	for item: ItemKind in items:
		if item != null:
			return true
	return false


func to_plain() -> Dictionary:
	return {
		"items": _ids_of(items), "amounts": amounts, "hotbar": _ids_of(hotbar),
		"locked": locked, "order": order, "selected": selected, "tool": tool,
	}
