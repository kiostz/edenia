class_name Inventory
extends RefCounted
## What the player carries: slots that each hold one kind of item. Only rules, no nodes, so
## a server can run it.

signal slot_changed(index: int)
## The player has more or less of `item` in all slots together.
signal total_changed(item: ItemKind)

## Null in an empty slot.
var _items: Array[ItemKind] = []
var _amounts: PackedInt32Array = PackedInt32Array()
var _totals: Dictionary[ItemKind, int] = {}


func _init(slots: int) -> void:
	_items.resize(slots)
	_amounts.resize(slots)


func size() -> int:
	return _items.size()


## Null for an empty slot.
func item_at(index: int) -> ItemKind:
	return _items[index]


func amount_at(index: int) -> int:
	return _amounts[index]


func total(item: ItemKind) -> int:
	return _totals.get(item, 0)


## Fills slots that hold `item` first, then empty ones. Returns what didn't fit.
func add(item: ItemKind, amount: int) -> int:
	var left: int = maxi(amount, 0)
	for holder: ItemKind in [item, null]:
		for index: int in _items.size():
			if left == 0:
				break
			if _items[index] == holder:
				var fits: int = mini(left, item.stack_limit - _amounts[index])
				if fits > 0:
					_set_slot(index, item, _amounts[index] + fits)
					left -= fits
	_change_total(item, maxi(amount, 0) - left)
	return left


## Takes from the last slot first. Returns what was taken: `amount`, or all there is.
func take(item: ItemKind, amount: int) -> int:
	var left: int = maxi(amount, 0)
	for index: int in range(_items.size() - 1, -1, -1):
		if left == 0:
			break
		if _items[index] == item:
			var taken: int = mini(left, _amounts[index])
			_set_slot(index, item, _amounts[index] - taken)
			left -= taken
	var gone: int = maxi(amount, 0) - left
	_change_total(item, -gone)
	return gone


## Moves a slot onto another: the same kind joins as far as it fits, another kind changes
## places.
func move(from: int, to: int) -> void:
	var item: ItemKind = _items[from]
	if from == to or item == null:
		return
	var amount: int = _amounts[from]
	if _items[to] == item:
		var fits: int = mini(amount, item.stack_limit - _amounts[to])
		if fits > 0:
			_set_slot(to, item, _amounts[to] + fits)
			_set_slot(from, item, amount - fits)
		return
	_set_slot(from, _items[to], _amounts[to])
	_set_slot(to, item, amount)


## Fills the slots as they were saved. What is in more slots than there are now goes where
## there is room.
func put_back(items: Array[ItemKind], amounts: PackedInt32Array) -> void:
	for kind: ItemKind in _totals.keys():
		take(kind, total(kind))
	for index: int in items.size():
		if items[index] != null and index < size():
			_set_slot(index, items[index], amounts[index])
			_change_total(items[index], amounts[index])
	for index: int in range(size(), items.size()):
		if items[index] != null:
			add(items[index], amounts[index])


## Becomes like `other`, which has as many slots. Reports only what differs.
func take_over(other: Inventory) -> void:
	for index: int in size():
		if _items[index] != other._items[index] or _amounts[index] != other._amounts[index]:
			_set_slot(index, other._items[index], other._amounts[index])
	for item: ItemKind in _totals.keys():
		_change_total(item, other.total(item) - total(item))
	for item: ItemKind in other._totals:
		_change_total(item, other.total(item) - total(item))


func _set_slot(index: int, item: ItemKind, amount: int) -> void:
	_items[index] = item if amount > 0 else null
	_amounts[index] = amount
	slot_changed.emit(index)


func _change_total(item: ItemKind, by: int) -> void:
	if by == 0:
		return
	var now: int = total(item) + by
	if now > 0:
		_totals[item] = now
	else:
		_totals.erase(item)
	total_changed.emit(item)
