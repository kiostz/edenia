class_name Piles
extends Node
## The items lying in a level. The player picks a pile up by touching its icon with the
## feet, and drops one in front of them. Stand it in the level below the map and its player.

## The player touched a pile, and not all of it fitted in the bag.
signal did_not_fit
## A pile came, went or has another amount.
signal changed

enum Lies { ON_GROUND, ON_BLOCK, UNDER_BLOCK }

## Everything that blocks: tall and low objects, water, the map's edge and NPCs.
const BLOCKING: int = 31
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

var _player: Player
var _inventory: Inventory
var _squares: MapSquares
var _is_enabled: bool = true
var _by_square: Dictionary[Vector2i, Array] = {}
var _waiting: Array[Pile] = []
## Piles that were picked up, out of the tree, for the next drop.
var _spare: Array[Pile] = []
var _ray: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.new()


func _ready() -> void:
	_squares = MapSquares.new(ground, objects)
	_ray.collision_mask = BLOCKING
	set_physics_process(false)
	for each: PileStart in start:
		add(each.item, each.amount, each.square)


func _exit_tree() -> void:
	for pile: Pile in _spare:
		pile.free()
	_spare.clear()


func _physics_process(_delta: float) -> void:
	pick_up()


## Who picks up, and where it goes.
func watch(player: Player, inventory: Inventory) -> void:
	_player = player
	_inventory = inventory
	_ray.exclude = [player.get_rid()]
	set_physics_process(_is_enabled)


## Off, nothing is picked up or dropped. What lies there stays.
func set_enabled(enabled: bool) -> void:
	_is_enabled = enabled
	set_physics_process(enabled and _player != null)


## The piles on `square`. Don't change the list.
func on_square(square: Vector2i) -> Array:
	return _by_square.get(square, [])


func squares() -> Array[Vector2i]:
	return _by_square.keys()


## Puts items on a square: on the pile of their kind, or else in the middle or, when
## something lies there, beside it.
func add(item: ItemKind, amount: int, square: Vector2i) -> Pile:
	var middle: Vector2 = _squares.middle_of(square)
	var place: Vector2 = middle
	if _is_taken(_box_at(middle), item):
		for step: Vector2i in Player.FRONTS:
			var beside: Vector2 = middle + Vector2(step) * tuning.pile_size
			if _squares.is_free(_box_at(beside)) and not _is_taken(_box_at(beside), item):
				place = beside
				break
	return lay(item, amount, place)


## Puts items at `at` in the level, on the pile of their kind that lies there.
func lay(item: ItemKind, amount: int, at: Vector2) -> Pile:
	var pile: Pile = _same_kind(item, at)
	if pile != null:
		pile.set_amount(pile.amount + amount)
		changed.emit()
		return pile
	return _lay_new(item, amount, at)


## Lays a block that broke as an item on its square, whatever lies there already.
func put_broken(item: ItemKind, square: Vector2i) -> void:
	var middle: Vector2 = _squares.middle_of(square)
	var pile: Pile = _same_kind(item, middle)
	if pile != null:
		pile.set_amount(pile.amount + 1)
		changed.emit()
		pile.fly_from(pile.resting_middle())
		return
	var place: Vector2 = middle
	for shift: int in SHIFTS + 1:
		var further: Vector2 = middle + Vector2.DOWN * tuning.drop_shift * shift
		if not _is_covering(further):
			place = further
			break
	pile = _lay_new(item, 1, place)
	pile.fly_from(pile.resting_middle())


## An object was put on `square` or taken away. The piles there don't move: they are drawn
## in front of what stands there now, and those that lay on top are on the ground.
func settle(square: Vector2i) -> void:
	var object: Vector2i = _squares.object_on(square)
	for pile: Pile in on_square(square):
		_settle_pile(pile, object)
	for pile: Pile in on_square(square):
		_show_top_amount(pile.box.get_center())


## Puts items from the bag right in front of the player's feet. False, with nothing
## dropped, if something blocks that place or its square is full.
func drop(item: ItemKind, amount: int) -> bool:
	if not _is_enabled:
		return false
	var place: Vector2 = _landing(item)
	var wanted: int = mini(amount, _inventory.total(item))
	if place == Vector2.INF or not _has_room(item, wanted, place):
		return false
	var taken: int = _inventory.take(item, wanted)
	if taken > 0:
		var pile: Pile = lay(item, taken, place)
		var is_new: bool = pile.amount == taken
		pile.fly_from(
			_player.feet() + Vector2.UP * _player.feet_height() if is_new else pile.resting_middle()
		)
		if _touches(pile):
			_let_wait(pile)
	return true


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
	var pile: Pile = _lay_new(item, amount, at)
	if lies == Lies.UNDER_BLOCK or (lies == Lies.ON_GROUND and pile.height > 0.0):
		pile.height = 0.0
		_settle_pile(pile, _squares.object_on(square))
		_show_top_amount(at)
	return true


## Leaves what lies under the player alone until they stepped off it.
func wait_under_player() -> void:
	for pile: Pile in all():
		if _touches(pile):
			_let_wait(pile)


## How many stacks lie on `square`, of all kinds together.
func stacks_on(square: Vector2i) -> int:
	var stacks: int = 0
	for pile: Pile in on_square(square):
		stacks += _stacks(pile.item, pile.amount)
	return stacks


## Picks up every pile the player's feet touch now.
func pick_up() -> void:
	for index: int in range(_waiting.size() - 1, -1, -1):
		if not _touches(_waiting[index]):
			_waiting[index].is_waiting = false
			_waiting.remove_at(index)
	if _player.is_in_air():
		return
	var feet: Vector2 = _player.feet()
	# A pile may stick out of its square.
	var reach: Vector2 = Vector2.ONE * (_player.feet_radius() + tuning.pile_size / 2.0)
	var from: Vector2i = _squares.square_at(feet - reach)
	var to: Vector2i = _squares.square_at(feet + reach)
	var is_full: bool = false
	for x: int in range(from.x, to.x + 1):
		for y: int in range(from.y, to.y + 1):
			var square: Vector2i = Vector2i(x, y)
			if not _by_square.has(square):
				continue
			var here: Array = _by_square[square]
			for index: int in range(here.size() - 1, -1, -1):
				var pile: Pile = here[index]
				if not pile.is_waiting and _touches(pile) and pile.is_level_with(_player.feet_height()):
					is_full = not _collect(pile) or is_full
	if is_full:
		did_not_fit.emit()


func _lay_new(item: ItemKind, amount: int, at: Vector2) -> Pile:
	var pile: Pile = Pile.new(tuning) if _spare.is_empty() else _spare.pop_back()
	pile.item = item
	pile.amount = amount
	pile.square = _squares.square_at(at)
	pile.is_waiting = false
	var under: Vector2i = _squares.object_in(_point_at(at))
	var line: float = _ground_line(at)
	pile.height = 0.0
	pile.height_over = 0.0
	if under != MapSquares.NOWHERE:
		line = _squares.sort_line_of(under) + IN_FRONT
		pile.height = _squares.height_of(under)
	pile.put(_box_at(at), line)
	var here: Array = _by_square.get_or_add(pile.square, [])
	here.append(pile)
	sorted.add_child(pile)
	_show_top_amount(at)
	changed.emit()
	return pile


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


## True if all of it fitted.
func _collect(pile: Pile) -> bool:
	var left: int = _inventory.add(pile.item, pile.amount)
	if left > 0:
		if left != pile.amount:
			pile.set_amount(left)
			changed.emit()
		_let_wait(pile)
		return false
	_remove(pile)
	return true


func _remove(pile: Pile) -> void:
	var here: Array = _by_square[pile.square]
	here.erase(pile)
	if here.is_empty():
		_by_square.erase(pile.square)
	sorted.remove_child(pile)
	_spare.append(pile)
	_show_top_amount(pile.box.get_center())
	changed.emit()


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


func _let_wait(pile: Pile) -> void:
	if not pile.is_waiting:
		pile.is_waiting = true
		_waiting.append(pile)


func _touches(pile: Pile) -> bool:
	return pile.meets(_player.feet(), _player.feet_radius())


func _box_at(middle: Vector2) -> Rect2:
	var size: Vector2 = Vector2.ONE * tuning.pile_size
	return Rect2(middle - size / 2.0, size)


func _point_at(middle: Vector2) -> Rect2:
	return Rect2(middle, Vector2.ZERO).grow(POINT / 2.0)


## The pile of this kind that a new one at `at` would lie on, or null.
func _same_kind(item: ItemKind, at: Vector2) -> Pile:
	return _pile_over(_box_at(at), item, true)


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


## Where a dropped item goes, or INF if something blocks it: in front of the feet. On other
## kinds a little further on, if it can.
func _landing(item: ItemKind) -> Vector2:
	var step: Vector2i = _player.front()
	var place: Vector2 = _player.feet() + _beside(step)
	if not _is_open(place):
		return Vector2.INF
	if _same_kind(item, place) != null:
		return place
	for shift: int in SHIFTS + 1:
		var further: Vector2 = place + Vector2(step).normalized() * tuning.drop_shift * shift
		if not _is_covering(further) and _is_open(further):
			return further
	return place


## Whether an item at `place` would hide another one.
func _is_covering(place: Vector2) -> bool:
	var near: Vector2 = Vector2.ONE * tuning.drop_shift
	var from: Vector2i = _squares.square_at(place - near)
	var to: Vector2i = _squares.square_at(place + near)
	for x: int in range(from.x, to.x + 1):
		for y: int in range(from.y, to.y + 1):
			for pile: Pile in on_square(Vector2i(x, y)):
				if pile.box.get_center().distance_to(place) < tuning.drop_shift - 0.5:
					return true
	return false


## Whether the square that the items would lie on takes them all.
func _has_room(item: ItemKind, amount: int, place: Vector2) -> bool:
	var square: Vector2i = _squares.square_at(place)
	var there: int = 0
	var pile: Pile = _same_kind(item, place)
	if pile != null:
		square = pile.square
		there = pile.amount
	var others: int = stacks_on(square) - _stacks(item, there)
	return others + _stacks(item, there + amount) <= tuning.square_stacks


func _stacks(item: ItemKind, amount: int) -> int:
	return ceili(float(amount) / item.stack_limit)


## From the middle of the feet to the middle of an item `drop_gap` away from them.
func _beside(step: Vector2i) -> Vector2:
	var far: float = _player.feet_radius() + tuning.drop_gap
	# Aslant, the item's corner is what comes closest.
	if step.x != 0 and step.y != 0:
		far *= sqrt(0.5)
	return Vector2(step) * (tuning.pile_size / 2.0 + far)


## An item fits at `place`, and nothing is between it and the player.
func _is_open(place: Vector2) -> bool:
	# Standing on an object: on that object too, or on one as high beside it.
	var under: Vector2i = _squares.object_in(_point_at(place))
	if under != MapSquares.NOWHERE:
		return not _player.is_in_air() and _squares.height_of(under) == _player.feet_height()
	if not _squares.is_free(_box_at(place)):
		return false
	_ray.from = _player.feet()
	_ray.to = place
	return ground.get_world_2d().direct_space_state.intersect_ray(_ray).is_empty()
