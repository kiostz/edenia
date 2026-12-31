class_name Hotbar
extends RefCounted
## The quick slots. Each place stands for a kind of item, however many slots of the bag
## hold it. Also knows which item is selected. Only rules, no nodes.

## A place, a lock or an amount shown in the bar changed.
signal changed
signal selected_changed

const PLACES: int = 7
const NOWHERE: int = -1

var _inventory: Inventory
## Null in a free place.
var _items: Array[ItemKind] = []
var _locked: Array[bool] = []
## When each item entered: the lowest number is the oldest.
var _entered: PackedInt64Array = PackedInt64Array()
var _entries: int = 0
var _selected: ItemKind


func _init(inventory: Inventory) -> void:
	_inventory = inventory
	_items.resize(PLACES)
	_locked.resize(PLACES)
	_entered.resize(PLACES)
	_inventory.total_changed.connect(_on_total_changed)


func item_at(place: int) -> ItemKind:
	return _items[place]


func is_locked(place: int) -> bool:
	return _locked[place]


## Null when nothing is selected. It may be an item that isn't in the bar.
func selected() -> ItemKind:
	return _selected


## Selects `item` and puts it in the bar, unless it is there. When the bar is full, the
## oldest unlocked item leaves. False if every place is locked.
func choose(item: ItemKind) -> bool:
	var has_room: bool = item in _items or _enter(item)
	_select(item)
	return has_room


## Selects the item in `place`, or nothing if it was selected.
func toggle(place: int) -> void:
	if _items[place] != null:
		_select(null if _selected == _items[place] else _items[place])


## False for a free place, which can't be locked.
func toggle_lock(place: int) -> bool:
	if _items[place] == null:
		return false
	_locked[place] = not _locked[place]
	if not _locked[place] and _inventory.total(_items[place]) == 0:
		_leave(place)
	changed.emit()
	return true


## Selects nothing if the selected item isn't in the bar.
func forget_missing() -> void:
	if not _selected in _items:
		_select(null)


func _enter(item: ItemKind) -> bool:
	var place: int = _items.find(null)
	if place == NOWHERE:
		place = _oldest()
		if place == NOWHERE:
			return false
		for next: int in range(place + 1, PLACES):
			if not _locked[next]:
				_items[place] = _items[next]
				_entered[place] = _entered[next]
				place = next
	_entries += 1
	_items[place] = item
	_entered[place] = _entries
	changed.emit()
	return true


## The unlocked place whose item entered first.
func _oldest() -> int:
	var found: int = NOWHERE
	for place: int in PLACES:
		if not _locked[place] and (found == NOWHERE or _entered[place] < _entered[found]):
			found = place
	return found


func _leave(place: int) -> void:
	if _selected == _items[place]:
		_select(null)
	_items[place] = null


func _select(item: ItemKind) -> void:
	if item != _selected:
		_selected = item
		selected_changed.emit()


func _on_total_changed(item: ItemKind) -> void:
	var place: int = _items.find(item)
	if _inventory.total(item) == 0:
		if place == NOWHERE:
			if _selected == item:
				_select(null)
		elif not _locked[place]:
			_leave(place)
	if place != NOWHERE:
		changed.emit()
