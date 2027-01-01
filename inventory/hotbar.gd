class_name Hotbar
extends RefCounted
## The player's tool and the quick slots beside it. Each place stands for a kind of item, however many slots of the bag
## hold it. Also knows which item is selected. Only rules, no nodes.

## A place, a lock or an amount shown in the bar changed.
signal changed
## Another item is selected, or another tool.
signal selected_changed

enum Tool { PUNCH, WRENCH }

const PLACES: int = 6
const NOWHERE: int = -1

var _inventory: Inventory
## Null in a free place.
var _items: Array[ItemKind] = []
var _locked: Array[bool] = []
## When each item entered: the lowest number is the oldest.
var _entered: PackedInt64Array = PackedInt64Array()
var _entries: int = 0
var _selected: ItemKind
var _tool: Tool = Tool.PUNCH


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


## Null when the tool is selected instead. It may be an item that isn't in the bar.
func selected() -> ItemKind:
	return _selected


## The one shown, also while an item is selected.
func tool() -> Tool:
	return _tool


## Whether the player holds `which` now.
func has_tool(which: Tool) -> bool:
	return _selected == null and _tool == which


## The tool that a press on its place asks for: the one shown, or the other one if it is
## selected already.
func next_tool() -> Tool:
	if _selected != null:
		return _tool
	return Tool.WRENCH if _tool == Tool.PUNCH else Tool.PUNCH


## Selects the tool `which`.
func hold(which: Tool) -> void:
	if _selected != null or _tool != which:
		_selected = null
		_tool = which
		selected_changed.emit()


func has(item: ItemKind) -> bool:
	return item != null and item in _items


## False if every place is locked and `item` isn't in one.
func can_enter(item: ItemKind) -> bool:
	return item in _items or null in _items or _oldest() != NOWHERE


## Selects `item` and puts it in the bar, unless it is there. When the bar is full, the
## oldest unlocked item leaves. False if every place is locked.
func choose(item: ItemKind) -> bool:
	var has_room: bool = item in _items or _enter(item)
	select(item)
	return has_room


## Selects `item` without putting it in the bar. Null for the tool.
func select(item: ItemKind) -> void:
	if item != _selected:
		_selected = item
		selected_changed.emit()


## False for a free place, which can't be locked.
func toggle_lock(place: int) -> bool:
	if _items[place] == null:
		return false
	_locked[place] = not _locked[place]
	if not _locked[place] and _inventory.total(_items[place]) == 0:
		_leave(place)
	changed.emit()
	return true


## Selects the tool if the selected item isn't in the bar.
func forget_missing() -> void:
	if not _selected in _items:
		select(null)


## The places in the order their items entered: 0 for the oldest, and for a free place.
func order() -> PackedInt32Array:
	var order_now: PackedInt32Array = PackedInt32Array()
	for place: int in PLACES:
		var older: int = 0
		for other: int in PLACES:
			if _items[place] != null and _items[other] != null and _entered[other] < _entered[place]:
				older += 1
		order_now.append(older)
	return order_now


## The selected place, or NOWHERE for the tool and for an item that isn't in the bar.
func selected_place() -> int:
	return NOWHERE if _selected == null else _items.find(_selected)


## Fills the places as they were saved, once the bag is filled. Leaves out what the rules
## don't allow: an item twice, and one the player doesn't have in an unlocked place.
func put_back(
	items: Array[ItemKind], locked: PackedInt32Array, entered: PackedInt32Array, place: int, held: int
) -> void:
	_items.fill(null)
	_locked.fill(false)
	_entered.fill(0)
	for index: int in mini(PLACES, items.size()):
		var is_locked_now: bool = index < locked.size() and locked[index] == 1
		var item: ItemKind = items[index]
		if item != null and not item in _items and (is_locked_now or _inventory.total(item) > 0):
			_items[index] = item
			_locked[index] = is_locked_now
			_entered[index] = entered[index] if index < entered.size() else 0
			_entries = maxi(_entries, _entered[index])
	_tool = Tool.WRENCH if held == Tool.WRENCH else Tool.PUNCH
	_selected = _items[place] if place >= 0 and place < PLACES else null
	changed.emit()
	selected_changed.emit()


## Becomes like `other`, once the bag is. Reports only what differs.
func take_over(other: Hotbar) -> void:
	_entries = other._entries
	if _items != other._items or _locked != other._locked or _entered != other._entered:
		_items.assign(other._items)
		_locked.assign(other._locked)
		_entered = other._entered.duplicate()
		changed.emit()
	if _selected != other._selected or _tool != other._tool:
		_selected = other._selected
		_tool = other._tool
		selected_changed.emit()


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
		select(null)
	_items[place] = null


func _on_total_changed(item: ItemKind) -> void:
	var place: int = _items.find(item)
	if _inventory.total(item) == 0:
		if place == NOWHERE:
			if _selected == item:
				select(null)
		elif not _locked[place]:
			_leave(place)
	if place != NOWHERE:
		changed.emit()
