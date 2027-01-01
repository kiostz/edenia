class_name Piles
extends Node
## The items lying in a level: where each lies, and how it is drawn. Who picks one up or drops
## one is for `PileRules`. Stand it in the level below the map.

## The pile with this number came, went, or lies there in another way.
signal changed(number: int)
## It flies to its place from `from`.
signal flew(number: int, from: Vector2)

enum Lies { ON_GROUND, ON_BLOCK, UNDER_BLOCK }

## On an object, this much below its sort line, so the pile is drawn in front of it.
const IN_FRONT: float = 0.5
## On the ground, this much above its box, so the player is drawn in front of any pile that
## the feet can touch.
const BEHIND: float = 5.0
## How often an item dropped on others is moved on, so theirs can be seen.
const SHIFTS: int = 3
## Side of the box that tells what is right under a point.
const POINT: float = 2.0

@export var tuning: InventoryTuning
@export var ground: TileMapLayer
@export var objects: TileMapLayer
## Sorts the piles with the player and the objects.
@export var sorted: Node2D
@export var start: Array[PileStart] = []

var _squares: MapSquares
var _by_square: Dictionary[Vector2i, Array] = {}
var _by_number: Dictionary[int, Pile] = {}
var _last_number: int = 0
## Piles that were picked up, out of the tree, for the next drop.
var _spare: Array[Pile] = []


static func stacks_of(item: ItemKind, amount: int) -> int:
	return ceili(float(amount) / item.stack_limit)


func _ready() -> void:
	_squares = MapSquares.new(ground, objects)
	for each: PileStart in start:
		add(each.item, each.amount, each.square)


func _exit_tree() -> void:
	for pile: Pile in _spare:
		pile.free()
	_spare.clear()


## The piles on `square`. Don't change the list.
func on_square(square: Vector2i) -> Array:
	return _by_square.get(square, [])


func has_any(square: Vector2i) -> bool:
	return _by_square.has(square)


## Null if it is gone.
func numbered(number: int) -> Pile:
	return _by_number.get(number)


func squares() -> Array[Vector2i]:
	return _by_square.keys()


## Puts items on a square: on the pile of their kind, or else in the middle or, when
## something lies there, beside it.
func add(item: ItemKind, amount: int, square: Vector2i) -> Pile:
	var middle: Vector2 = _squares.middle_of(square)
	var place: Vector2 = middle
	if _is_taken(box_at(middle), item):
		for step: Vector2i in Player.FRONTS:
			var beside: Vector2 = middle + Vector2(step) * tuning.pile_size
			if _squares.is_free(box_at(beside)) and not _is_taken(box_at(beside), item):
				place = beside
				break
	return lay(item, amount, place)


## Puts items at `at` in the level, on the pile of their kind that lies there.
func lay(item: ItemKind, amount: int, at: Vector2) -> Pile:
	var pile: Pile = same_kind(item, at)
	if pile != null:
		leave(pile, pile.amount + amount)
		return pile
	return _lay_new(item, amount, at)


## Lays a block that broke as an item on its square, whatever lies there already.
func put_broken(item: ItemKind, square: Vector2i) -> void:
	var middle: Vector2 = _squares.middle_of(square)
	var pile: Pile = same_kind(item, middle)
	if pile != null:
		leave(pile, pile.amount + 1)
		fly(pile, pile.resting_middle())
		return
	var place: Vector2 = middle
	for shift: int in SHIFTS + 1:
		var further: Vector2 = middle + Vector2.DOWN * tuning.drop_shift * shift
		if not is_covering(further):
			place = further
			break
	pile = _lay_new(item, 1, place)
	fly(pile, pile.resting_middle())


## Leaves `amount` of the pile lying there. With 0 it is gone.
func leave(pile: Pile, amount: int) -> void:
	if amount == 0:
		_remove(pile)
	elif amount != pile.amount:
		pile.set_amount(amount)
		changed.emit(pile.number)


## Shows it flying to its place.
func fly(pile: Pile, from: Vector2) -> void:
	pile.fly_from(from)
	flew.emit(pile.number, from)


## An object was put on `square` or taken away. The piles there don't move: they are drawn
## in front of what stands there now, and those that lay on top are on the ground.
func settle(square: Vector2i) -> void:
	var object: Vector2i = _squares.object_on(square)
	for pile: Pile in on_square(square):
		_settle_pile(pile, object)
		changed.emit(pile.number)
	for pile: Pile in on_square(square):
		_show_top_amount(pile.box.get_center())


## Every pile, in the order they are drawn where their sort lines are the same.
func all() -> Array[Pile]:
	var found: Array[Pile] = []
	for child: Node in sorted.get_children():
		var pile: Pile = child as Pile
		if pile != null:
			found.append(pile)
	return found


func lies_of(pile: Pile) -> Lies:
	if pile.height > 0.0:
		return Lies.ON_BLOCK
	if is_equal_approx(pile.position.y, _ground_line(pile.box.get_center())):
		return Lies.ON_GROUND
	return Lies.UNDER_BLOCK


func clear() -> void:
	for pile: Pile in all():
		_remove(pile)


## Lays a pile of a saved map with its middle at `at`, whatever lies there already. False
## outside the map, on water and on pits.
func put_back(item: ItemKind, amount: int, at: Vector2, lies: Lies) -> bool:
	var square: Vector2i = _squares.square_at(at)
	if not _squares.is_ground(square):
		return false
	_lie(_lay_new(item, amount, at), lies)
	return true


## As the host says: the pile with this number is like this now.
func take_over(number: int, item: ItemKind, amount: int, at: Vector2, lies: Lies) -> void:
	if not _squares.is_ground(_squares.square_at(at)):
		return
	var pile: Pile = numbered(number)
	if pile != null and (pile.item != item or pile.box.get_center() != at):
		_remove(pile)
		pile = null
	if pile == null:
		pile = _lay_new(item, amount, at, number)
	pile.set_amount(amount)
	if lies_of(pile) != lies:
		_lie(pile, lies)


## The same for a pile that is gone.
func forget(number: int) -> void:
	if _by_number.has(number):
		_remove(_by_number[number])


## Gives the piles that were put back the numbers the host has for them, in the same order.
func number_anew(numbers: PackedInt32Array) -> void:
	var lying: Array[Pile] = all()
	_by_number.clear()
	for index: int in mini(lying.size(), numbers.size()):
		lying[index].number = numbers[index]
		_by_number[numbers[index]] = lying[index]


## How many stacks lie on `square`, of all kinds together.
func stacks_on(square: Vector2i) -> int:
	var stacks: int = 0
	for pile: Pile in on_square(square):
		stacks += stacks_of(pile.item, pile.amount)
	return stacks


func box_at(middle: Vector2) -> Rect2:
	var size: Vector2 = Vector2.ONE * tuning.pile_size
	return Rect2(middle - size / 2.0, size)


func point_at(middle: Vector2) -> Rect2:
	return Rect2(middle, Vector2.ZERO).grow(POINT / 2.0)


## The pile of this kind that a new one at `at` would lie on, or null.
func same_kind(item: ItemKind, at: Vector2) -> Pile:
	return _pile_over(box_at(at), item, true)


## Whether an item at `place` would hide another one.
func is_covering(place: Vector2) -> bool:
	var near: Vector2 = Vector2.ONE * tuning.drop_shift
	var from: Vector2i = _squares.square_at(place - near)
	var to: Vector2i = _squares.square_at(place + near)
	for x: int in range(from.x, to.x + 1):
		for y: int in range(from.y, to.y + 1):
			for pile: Pile in on_square(Vector2i(x, y)):
				if pile.box.get_center().distance_to(place) < tuning.drop_shift - 0.5:
					return true
	return false


## Without `number` it gets the next one.
func _lay_new(item: ItemKind, amount: int, at: Vector2, number: int = 0) -> Pile:
	var pile: Pile = Pile.new(tuning) if _spare.is_empty() else _spare.pop_back()
	pile.item = item
	pile.amount = amount
	pile.square = _squares.square_at(at)
	if number == 0:
		_last_number += 1
		number = _last_number
	pile.number = number
	_by_number[number] = pile
	var under: Vector2i = _squares.object_in(point_at(at))
	var line: float = _ground_line(at)
	pile.height = 0.0
	pile.height_over = 0.0
	if under != MapSquares.NOWHERE:
		line = _squares.sort_line_of(under) + IN_FRONT
		pile.height = _squares.height_of(under)
	pile.put(box_at(at), line)
	var here: Array = _by_square.get_or_add(pile.square, [])
	here.append(pile)
	sorted.add_child(pile)
	_show_top_amount(at)
	changed.emit(pile.number)
	return pile


## `pile` lies on what stands there if it can, and as `lies` says from now on.
func _lie(pile: Pile, lies: Lies) -> void:
	var object: Vector2i = _squares.object_on(pile.square)
	if lies == Lies.ON_BLOCK:
		var under: Vector2i = _squares.object_in(point_at(pile.box.get_center()))
		if under != MapSquares.NOWHERE:
			pile.height = _squares.height_of(under)
			pile.height_over = 0.0
			pile.sort_at(_squares.sort_line_of(under) + IN_FRONT)
	elif lies == Lies.UNDER_BLOCK or pile.height > 0.0:
		pile.height = 0.0
		_settle_pile(pile, object)
	_show_top_amount(pile.box.get_center())


## `object` is what stands on the pile's square now, or NOWHERE.
func _settle_pile(pile: Pile, object: Vector2i) -> void:
	pile.height = 0.0 if object == MapSquares.NOWHERE else pile.height
	pile.height_over = 0.0
	if object == MapSquares.NOWHERE:
		pile.sort_at(_ground_line(pile.box.get_center()))
		return
	var tall: float = _squares.height_of(object)
	pile.height_over = tall if tall < HeightRules.CLIMB_LIMIT else 0.0
	pile.sort_at(_squares.sort_line_of(object) + IN_FRONT)


## Where a pile on the ground with its middle at `at` is sorted.
func _ground_line(at: Vector2) -> float:
	return at.y - tuning.pile_size / 2.0 - BEHIND


func _remove(pile: Pile) -> void:
	var here: Array = _by_square[pile.square]
	here.erase(pile)
	if here.is_empty():
		_by_square.erase(pile.square)
	_by_number.erase(pile.number)
	sorted.remove_child(pile)
	_spare.append(pile)
	_show_top_amount(pile.box.get_center())
	changed.emit(pile.number)


## Of piles lying on each other around `at`, only the one drawn on top shows its amount.
func _show_top_amount(at: Vector2) -> void:
	var spot: float = tuning.drop_shift * SHIFTS + 1.0
	var near: Array[Pile] = []
	var from: Vector2i = _squares.square_at(at - Vector2.ONE * spot * 2.0)
	var to: Vector2i = _squares.square_at(at + Vector2.ONE * spot * 2.0)
	for x: int in range(from.x, to.x + 1):
		for y: int in range(from.y, to.y + 1):
			near.append_array(on_square(Vector2i(x, y)))
	for pile: Pile in near:
		if pile.box.get_center().distance_to(at) > spot:
			continue
		var is_covered: bool = false
		for other: Pile in near:
			var apart: float = other.box.get_center().distance_to(pile.box.get_center())
			if other != pile and apart <= spot and _is_drawn_over(other, pile):
				is_covered = true
				break
		pile.set_covered(is_covered)


func _is_drawn_over(pile: Pile, other: Pile) -> bool:
	if pile.position.y == other.position.y:
		return pile.get_index() > other.get_index()
	return pile.position.y > other.position.y


## Whether a pile of another kind lies in `box`.
func _is_taken(box: Rect2, item: ItemKind) -> bool:
	return _pile_over(box, item, false) != null


## A pile in `box` that holds `item`, or, without `same`, another kind. Null if there is
## none.
func _pile_over(box: Rect2, item: ItemKind, same: bool) -> Pile:
	var from: Vector2i = _squares.square_at(box.position - box.size / 2.0)
	var to: Vector2i = _squares.square_at(box.end + box.size / 2.0)
	for x: int in range(from.x, to.x + 1):
		for y: int in range(from.y, to.y + 1):
			for pile: Pile in on_square(Vector2i(x, y)):
				if (pile.item == item) == same and pile.box.intersects(box):
					return pile
	return null
