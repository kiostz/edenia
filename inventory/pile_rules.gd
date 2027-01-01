class_name PileRules
extends RefCounted
## Who picks up what, and where a dropped item may lie. Nothing is lost or copied: what
## leaves a bag lies on the map, and the other way round. Call it in the physics step.

## Everything that blocks: tall and low objects, water, the map's edge and NPCs.
const BLOCKING: int = 31

var _piles: Piles
var _squares: MapSquares
var _ray: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.new()


## `ignored` are bodies that don't stop an item, such as this device's own player.
func _init(piles: Piles, squares: MapSquares, ignored: Array[RID]) -> void:
	_piles = piles
	_squares = squares
	_ray.collision_mask = BLOCKING
	_ray.exclude = ignored


## Every pile that the feet touch goes into the bag.
func pick_up(who: Carrier) -> void:
	for index: int in range(who.waiting.size() - 1, -1, -1):
		var waited: Pile = _piles.numbered(who.waiting[index])
		if waited == null or not _touches(who, waited):
			who.waiting.remove_at(index)
	if who.stance.is_in_air():
		return
	var feet: Vector2 = who.stance.feet()
	# A pile may stick out of its square.
	var reach: Vector2 = Vector2.ONE * (PlayerStance.RADIUS + _piles.tuning.pile_size / 2.0)
	var from: Vector2i = _squares.square_at(feet - reach)
	var to: Vector2i = _squares.square_at(feet + reach)
	var is_full: bool = false
	for x: int in range(from.x, to.x + 1):
		for y: int in range(from.y, to.y + 1):
			var square: Vector2i = Vector2i(x, y)
			if not _piles.has_any(square):
				continue
			var here: Array = _piles.on_square(square)
			for index: int in range(here.size() - 1, -1, -1):
				var pile: Pile = here[index]
				if (
					pile.is_level_with(who.stance.height()) and _touches(who, pile)
					and not pile.number in who.waiting
				):
					is_full = not _collect(who, pile) or is_full
	if is_full:
		who.tell(Carrier.Line.BAG_FULL)


## Puts items from the bag right in front of the feet. False, with nothing dropped, if
## something blocks that place or its square is full.
func drop(who: Carrier, item: ItemKind, amount: int) -> bool:
	var wanted: int = mini(amount, who.inventory.total(item))
	if wanted <= 0:
		return true
	var place: Vector2 = _landing(who.stance, item)
	if place == Vector2.INF or not _has_room(item, wanted, place):
		return false
	var taken: int = who.inventory.take(item, wanted)
	var pile: Pile = _piles.lay(item, taken, place)
	var is_new: bool = pile.amount == taken
	_piles.fly(
		pile, who.stance.feet() + Vector2.UP * who.stance.height() if is_new else pile.resting_middle()
	)
	if _touches(who, pile):
		_let_wait(who, pile)
	return true


## Leaves what lies under someone alone until they stepped off it.
func wait_under(who: Carrier) -> void:
	for pile: Pile in _piles.all():
		if _touches(who, pile):
			_let_wait(who, pile)


## True if all of it fitted.
func _collect(who: Carrier, pile: Pile) -> bool:
	var left: int = who.inventory.add(pile.item, pile.amount)
	_piles.leave(pile, left)
	if left > 0:
		_let_wait(who, pile)
	return left == 0


func _let_wait(who: Carrier, pile: Pile) -> void:
	if not pile.number in who.waiting:
		who.waiting.append(pile.number)


func _touches(who: Carrier, pile: Pile) -> bool:
	return pile.meets(who.stance.feet(), PlayerStance.RADIUS)


## Where a dropped item goes, or INF if something blocks it: in front of the feet. On other
## kinds a little further on, if it can.
func _landing(stance: PlayerStance, item: ItemKind) -> Vector2:
	var step: Vector2i = stance.front()
	var place: Vector2 = stance.feet() + _beside(step)
	if not _is_open(stance, place):
		return Vector2.INF
	if _piles.same_kind(item, place) != null:
		return place
	for shift: int in Piles.SHIFTS + 1:
		var further: Vector2 = place + Vector2(step).normalized() * _piles.tuning.drop_shift * shift
		if not _piles.is_covering(further) and _is_open(stance, further):
			return further
	return place


## Whether the square that the items would lie on takes them all.
func _has_room(item: ItemKind, amount: int, place: Vector2) -> bool:
	var square: Vector2i = _squares.square_at(place)
	var there: int = 0
	var pile: Pile = _piles.same_kind(item, place)
	if pile != null:
		square = pile.square
		there = pile.amount
	var others: int = _piles.stacks_on(square) - Piles.stacks_of(item, there)
	return others + Piles.stacks_of(item, there + amount) <= _piles.tuning.square_stacks


## From the middle of the feet to the middle of an item `drop_gap` away from them.
func _beside(step: Vector2i) -> Vector2:
	var far: float = PlayerStance.RADIUS + _piles.tuning.drop_gap
	# Aslant, the item's corner is what comes closest.
	if step.x != 0 and step.y != 0:
		far *= sqrt(0.5)
	return Vector2(step) * (_piles.tuning.pile_size / 2.0 + far)


## An item fits at `place`, and nothing is between it and the player.
func _is_open(stance: PlayerStance, place: Vector2) -> bool:
	# Standing on an object: on that object too, or on one as high beside it.
	var under: Vector2i = _squares.object_in(_piles.point_at(place))
	if under != MapSquares.NOWHERE:
		return not stance.is_in_air() and _squares.height_of(under) == stance.height()
	if not _squares.is_free(_piles.box_at(place)):
		return false
	_ray.from = stance.feet()
	_ray.to = place
	return _piles.ground.get_world_2d().direct_space_state.intersect_ray(_ray).is_empty()
