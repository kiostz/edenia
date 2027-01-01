extends Node2D
## Automatic checks of picking up and dropping on the full test level: what touches a pile,
## where one lands, and that nothing is lost. A wrong result prints an error.

const LIST: ItemCatalog = preload("res://items/item_catalog.tres")
const SQUARE: float = 64.0
const FEET: Vector2 = Vector2(0.0, 8.0)
const RADIUS: float = 12.0
const HALF: float = 16.0
const SETTLE_TICKS: int = 3
## With nothing on it or around it.
const FREE: Vector2i = Vector2i(21, 9)
const TABLE: Vector2i = Vector2i(4, 9)

var _checks: int = 0
var _finished: bool = false
var _full: Array[int] = [0]
var _potion: ItemKind = LIST.find(&"potion")
var _sword: ItemKind = LIST.find(&"sword")

@onready var _player: Player = $TestplayFullLevel/Sorted/Player
@onready var _piles: Piles = $TestplayFullLevel/Piles
@onready var _map: SharedMap = $TestplayFullLevel/SharedMap
@onready var _rules: PileRules = _map.pile_rules
@onready var _inventory: Inventory = _map.own.inventory


func _ready() -> void:
	# Headless frames can run faster than physics ticks; keep them one to one.
	Engine.max_fps = Engine.physics_ticks_per_second
	_player.set_physics_process(false)
	_map.set_physics_process(false)
	_map.told.connect(func(_line: Carrier.Line) -> void: _full[0] += 1)
	@warning_ignore("missing_await")
	_run()


func _exit_tree() -> void:
	if not _finished:
		push_error("piles: the checks did not finish")


func _run() -> void:
	for i: int in SETTLE_TICKS:
		await get_tree().physics_frame
	_check_touching()
	_check_in_air()
	_check_directions()
	_check_blocked()
	_check_other_kinds()
	_check_full_square()
	_check_flying()
	_check_on_table()
	_check_waiting()
	_check_beside_each_other()
	_check_sorting()
	await _check_walls()
	_check_nothing_lost()
	await _check_real_walk()
	_finished = true
	print("piles: %d checks done" % _checks)


func _expect(passed: bool, what: String) -> void:
	_checks += 1
	if not passed:
		push_error("piles: " + what)


func _middle(square: Vector2i) -> Vector2:
	return (Vector2(square) + Vector2(0.5, 0.5)) * SQUARE


## Puts the middle of the feet circle at `at`.
func _stand(at: Vector2, height: float = 0.0) -> void:
	_player.global_position = at + FEET
	_player.motion.feet = height
	_player.motion.speed = 0.0
	_player.motion.state = JumpMotion.State.STANDING if height > 0.0 else JumpMotion.State.GROUND


func _face(step: Vector2i) -> void:
	_player._direction = Player.FRONTS.find(step)


## Takes everything out of the bag and off `square`.
func _clear(square: Vector2i) -> void:
	for kind: ItemKind in LIST.kinds:
		_inventory.take(kind, _inventory.total(kind))
	for pile: Pile in _piles.on_square(square).duplicate():
		_piles._remove(pile)


## Where a dropped potion lies, from the middle of the feet, or INF. It is taken away again.
func _lands() -> Vector2:
	_inventory.add(_potion, 1)
	var dropped: bool = _rules.drop(_map.own, _potion, 1)
	_expect(_inventory.total(_potion) == (0 if dropped else 1), "dropped %s, but %d in the bag" % [dropped, _inventory.total(_potion)])
	for square: Vector2i in _piles.squares():
		for pile: Pile in _piles.on_square(square):
			if pile.item == _potion and pile.amount == 1 and pile.box.get_center().distance_to(_player.feet()) < 40.0:
				var from: Vector2 = pile.box.get_center() - _player.feet()
				_expect(_gap(pile) >= 3.99 or from == Vector2.ZERO, "it lies %s from the feet" % _gap(pile))
				_piles._remove(pile)
				return from
	_inventory.take(_potion, 1)
	return Vector2.INF


## Between the feet circle and the pile's box.
func _gap(pile: Pile) -> float:
	var feet: Vector2 = _player.feet()
	return feet.distance_to(feet.clamp(pile.box.position, pile.box.end)) - RADIUS


func _expect_lands(facing: Vector2i, what: String) -> void:
	_face(facing)
	var got: Vector2 = _lands()
	_expect(got != Vector2.INF and Vector2i(got.sign()) == facing, "%s: facing %s it lies at %s" % [what, facing, got])


func _expect_no_room(facing: Vector2i, what: String) -> void:
	_face(facing)
	var got: Vector2 = _lands()
	_expect(got == Vector2.INF, "%s: facing %s it lies at %s" % [what, facing, got])


func _potions(square: Vector2i) -> int:
	for pile: Pile in _piles.on_square(square):
		if pile.item == _potion:
			return pile.amount
	return 0


## Whether standing at `at` picks up a pile on FREE.
func _picks_up(at: Vector2) -> bool:
	_clear(FREE)
	_piles.add(_potion, 3, FREE)
	_stand(at)
	_rules.pick_up(_map.own)
	var picked: bool = _inventory.total(_potion) == 3
	_expect(picked == _piles.on_square(FREE).is_empty(), "%s: picked up and left" % at)
	return picked


func _check_touching() -> void:
	var middle: Vector2 = _middle(FREE)
	for side: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		_expect(_picks_up(middle + side * (HALF + RADIUS - 0.1)), "touching from %s picks up nothing" % side)
		_expect(not _picks_up(middle + side * (HALF + RADIUS + 0.1)), "picked up 0.1 away from %s" % side)
	for corner: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var out: Vector2 = middle + corner * HALF
		_expect(_picks_up(out + corner.normalized() * (RADIUS - 0.1)), "touching the corner %s" % corner)
		_expect(not _picks_up(out + corner.normalized() * (RADIUS + 0.1)), "picked up beside the corner %s" % corner)
	_clear(FREE)


func _check_in_air() -> void:
	_piles.add(_potion, 3, FREE)
	_stand(_middle(FREE))
	_player.motion.state = JumpMotion.State.AIR
	_player.motion.feet = 5.0
	_rules.pick_up(_map.own)
	_expect(_inventory.total(_potion) == 0, "picked up while jumping over it")
	_stand(_middle(FREE))
	_rules.pick_up(_map.own)
	_expect(_inventory.total(_potion) == 3, "not picked up after landing on it")
	_clear(FREE)


func _check_directions() -> void:
	_expect(Player.FRONTS.size() == 8, "%d directions" % Player.FRONTS.size())
	for step: Vector2i in Player.FRONTS:
		_stand(_middle(FREE) + Vector2(7.0, 3.0))
		_expect_lands(step, "open ground")
		_inventory.add(_potion, 1)
		_rules.drop(_map.own, _potion, 1)
		var pile: Pile = _piles.same_kind(_potion, _player.feet() + _rules._beside(step))
		_expect(absf(_gap(pile) - 4.0) < 0.01, "%s: %s pixels beside the feet" % [step, _gap(pile)])
		_rules.pick_up(_map.own)
		_expect(_inventory.total(_potion) == 0, "%s: picked up without a step" % step)
		_piles._remove(pile)
	for direction: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT, Vector2(1.0, 1.0)]:
		_stand(_middle(FREE))
		_player.tick(1.0 / 60.0, direction.normalized(), false)
		_expect(_player.front() == Vector2i(direction), "walking %s faces %s" % [direction, _player.front()])


## Something in front: nothing is dropped, though the other sides are free.
func _check_blocked() -> void:
	var cases: Dictionary[String, Array] = {
		"water": [Vector2i(19, 4), Vector2i.RIGHT],
		"a pit": [Vector2i(46, 8), Vector2i.RIGHT],
		"a wall": [Vector2i(5, 6), Vector2i.LEFT],
		"a stool": [Vector2i(1, 9), Vector2i.RIGHT],
		"the left edge": [Vector2i(0, 3), Vector2i.LEFT],
		"the upper edge": [Vector2i(30, 0), Vector2i.UP],
		"the lower edge": [Vector2i(30, 19), Vector2i.DOWN],
		"the right edge": [Vector2i(71, 10), Vector2i.RIGHT],
	}
	for what: String in cases:
		var facing: Vector2i = cases[what][1]
		# Pressed against it.
		_stand(_middle(cases[what][0]))
		for tick: int in 30:
			_player.tick(1.0 / 60.0, Vector2(facing), false)
		_stand(_player.feet())
		_expect_no_room(facing, what)
		_expect_lands(-facing, "away from " + what)
	# Beside Kiostz, who stands to the right.
	_stand(Vector2(484.0, 664.0))
	_expect_no_room(Vector2i.RIGHT, "Kiostz")


## Other kinds in front: the same spot, a little further on each time, up to three times.
func _check_other_kinds() -> void:
	_stand(_middle(FREE))
	_face(Vector2i.RIGHT)
	var laid: Array[Pile] = []
	for index: int in range(1, 7):
		_inventory.add(LIST.kinds[index], 1)
		_expect(_rules.drop(_map.own, LIST.kinds[index], 1), "kind %d isn't dropped" % index)
		var pile: Pile = _piles.same_kind(LIST.kinds[index], _middle(FREE) + Vector2(32.0, 0.0))
		var at: Vector2 = pile.box.get_center() - _player.feet()
		var right: float = 32.0 + (6.0 * (index - 1) if index <= 4 else 0.0)
		_expect(at.is_equal_approx(Vector2(right, 0.0)), "kind %d lies at %s" % [index, at])
		laid.append(pile)
	_expect(_shown(laid) == [6], "of six in one spot these show a number: %s" % [_shown(laid)])
	_piles._remove(laid[5])
	_expect(_shown(laid.slice(0, 5)).size() == 1, "with the top one gone, %s show a number" % [_shown(laid.slice(0, 5))])
	laid.pop_back()
	# The same kind again joins its pile, from a little further too.
	_stand(_middle(FREE) + Vector2(3.0, 2.0))
	_inventory.add(LIST.kinds[1], 4)
	_rules.drop(_map.own, LIST.kinds[1], 4)
	_expect(laid[0].amount == 5, "the same kind makes a second pile")
	_stand(_middle(FREE))
	_inventory.add(LIST.kinds[1], 1)
	_face(Vector2i.LEFT)
	_rules.drop(_map.own, LIST.kinds[1], 1)
	var behind: Pile = _piles.same_kind(LIST.kinds[1], _middle(FREE) + Vector2(-32.0, 0.0))
	_expect(behind != null and behind != laid[0] and laid[0].amount == 5, "it joins a pile behind the player")
	laid.append(behind)
	for pile: Pile in laid:
		_piles._remove(pile)


## Which of `laid` show their amount, counted from 1.
func _shown(laid: Array[Pile]) -> Array[int]:
	var shown: Array[int] = []
	for index: int in laid.size():
		if not laid[index].is_covered:
			shown.append(index + 1)
	return shown


## 10 stacks to a square, all kinds together. What doesn't fit whole stays in the bag.
func _check_full_square() -> void:
	_stand(_middle(FREE) + Vector2(-32.0, 0.0))
	_face(Vector2i.RIGHT)
	_inventory.add(_potion, 1000)
	_expect(_rules.drop(_map.own, _potion, 850), "850 don't fit")
	_expect(_piles.stacks_on(FREE) == 9, "850 are %d stacks" % _piles.stacks_on(FREE))
	_inventory.add(_sword, 101)
	_expect(not _rules.drop(_map.own, _sword, 101) and _inventory.total(_sword) == 101, "11 stacks fit")
	_expect(_rules.drop(_map.own, _sword, 1), "a 10th stack doesn't fit")
	_expect(not _rules.drop(_map.own, _potion, 51) and _inventory.total(_potion) == 150, "an 11th stack fits")
	_expect(_rules.drop(_map.own, _potion, 50), "a stack that has begun can't be filled")
	_expect(not _rules.drop(_map.own, _potion, 1), "one too many fits")
	_expect(_rules.drop(_map.own, _sword, 99) and _piles.stacks_on(FREE) == 10, "the other stack can't be filled")
	_face(Vector2i.LEFT)
	_expect(_rules.drop(_map.own, _potion, 1), "a full square blocks the next one")
	_clear(FREE)
	_clear(FREE + Vector2i.LEFT)


## Small at the player, then growing on its way; the box is where it will lie from the start.
func _check_flying() -> void:
	_stand(_middle(FREE))
	_face(Vector2i.RIGHT)
	_inventory.add(_potion, 2)
	_rules.drop(_map.own, _potion, 1)
	var pile: Pile = _piles.same_kind(_potion, _middle(FREE) + Vector2(32.0, 0.0))
	_expect(pile.drawn_middle() == _player.feet() and pile._way() == 0.0, "it starts at %s" % pile.drawn_middle())
	pile._process(0.1)
	_expect(pile.drawn_middle().x > _player.feet().x and pile.drawn_middle().x < pile.box.get_center().x, "after 0.1 s it is at %s" % pile.drawn_middle())
	pile._process(0.2)
	_expect(pile.drawn_middle() == pile.box.get_center() and not pile.is_processing(), "it doesn't come to rest")
	_rules.drop(_map.own, _potion, 1)
	_expect(pile.amount == 2 and pile.drawn_middle() == pile.box.get_center() and pile._way() == 0.0, "a second one doesn't pop up in place")
	_piles._remove(pile)
	_expect(_piles.add(_potion, 1, FREE)._way() == 1.0, "a pile used again still flies")
	_clear(FREE)


func _check_on_table() -> void:
	_stand(_middle(TABLE), 24.0)
	_expect_no_room(Vector2i.RIGHT, "over the table's edge")
	_stand(_middle(TABLE) + Vector2(-20.0, 0.0), 24.0)
	_expect_lands(Vector2i.RIGHT, "on the table")
	_piles.add(_potion, 3, TABLE)
	var pile: Pile = _piles.on_square(TABLE)[0]
	_expect(pile.height == 24.0, "a pile on the table is %s high" % pile.height)
	_stand(_middle(TABLE))
	_rules.pick_up(_map.own)
	_expect(_inventory.total(_potion) == 0, "picked up from below the table")
	_expect_no_room(Vector2i.RIGHT, "from below into the table")
	_stand(_middle(TABLE), 24.0)
	_rules.pick_up(_map.own)
	_expect(_inventory.total(_potion) == 3, "not picked up on the table")
	_clear(TABLE)


## Joined to a pile under the feet, or picked up in part: only after stepping off.
func _check_waiting() -> void:
	_stand(_middle(FREE))
	_face(Vector2i.RIGHT)
	_piles.lay(_potion, 2, _middle(FREE) + Vector2(20.0, 0.0))
	_inventory.add(_potion, 3)
	_rules.drop(_map.own, _potion, 3)
	for i: int in 3:
		_rules.pick_up(_map.own)
	_expect(_inventory.total(_potion) == 0 and _potions(FREE) == 5, "picked up again right after dropping")
	_stand(_middle(FREE + Vector2i.LEFT))
	_rules.pick_up(_map.own)
	_stand(_middle(FREE))
	_rules.pick_up(_map.own)
	_expect(_inventory.total(_potion) == 5, "not picked up after stepping off and back")
	_clear(FREE)

	_inventory.add(_sword, 1500)
	_inventory.add(_potion, 98)
	_piles.add(_potion, 5, FREE)
	_full[0] = 0
	_stand(_middle(FREE))
	for i: int in 3:
		_rules.pick_up(_map.own)
	_expect(_inventory.total(_potion) == 100 and _potions(FREE) == 3, "%d picked up in part, %d left" % [_inventory.total(_potion), _potions(FREE)])
	_expect(_full[0] == 1, "a full bag was reported %d times" % _full[0])
	_inventory.take(_potion, 50)
	_rules.pick_up(_map.own)
	_expect(_potions(FREE) == 3, "the rest was picked up without stepping off")
	_stand(_middle(FREE + Vector2i.LEFT))
	_rules.pick_up(_map.own)
	_stand(_middle(FREE))
	_rules.pick_up(_map.own)
	_expect(_inventory.total(_potion) == 53 and _potions(FREE) == 0, "the rest isn't picked up")
	_clear(FREE)


func _check_beside_each_other() -> void:
	_piles.add(_potion, 5, FREE)
	_piles.add(_potion, 200, FREE)
	_expect(_piles.on_square(FREE).size() == 1 and _potions(FREE) == 205, "the same kind makes two piles")
	var laid: Array[Pile] = []
	for index: int in 5:
		laid.append(_piles.add(LIST.kinds[index], 1, FREE))
	for index: int in 5:
		for other: int in range(index + 1, 5):
			_expect(not laid[index].box.intersects(laid[other].box), "piles %d and %d lie on each other" % [index, other])
	for pile: Pile in laid:
		_piles._remove(pile)
	_clear(FREE)


## The player is drawn in front of a pile it touches, a pile in front of what it lies on.
func _check_sorting() -> void:
	var on_ground: Pile = _piles.add(_potion, 1, FREE)
	_expect(_middle(FREE).y - HALF - RADIUS + FEET.y > on_ground.position.y, "a pile is drawn over the player")
	_clear(FREE)
	var on_table: Pile = _piles.add(_potion, 1, TABLE)
	var line: float = _piles._squares.sort_line_of(TABLE)
	_expect(on_table.position.y > line and on_table.position.y < line + 1.0, "on the table: %s, table %s" % [on_table.position.y, line])
	_clear(TABLE)


## A thin wall in between.
func _check_walls() -> void:
	var middle: Vector2 = _middle(FREE)
	var wall: StaticBody2D = _wall([middle + Vector2(13.0, -60.0), middle + Vector2(13.0, 60.0)])
	await _settle()
	_stand(middle)
	_expect_no_room(Vector2i.RIGHT, "a thin wall in between")
	_expect_lands(Vector2i.LEFT, "away from the wall")
	wall.free()
	await _settle()


func _wall(points: PackedVector2Array) -> StaticBody2D:
	var body: StaticBody2D = StaticBody2D.new()
	for index: int in points.size() - 1:
		var line: SegmentShape2D = SegmentShape2D.new()
		line.a = points[index]
		line.b = points[index + 1]
		var shape: CollisionShape2D = CollisionShape2D.new()
		shape.shape = line
		body.add_child(shape)
	add_child(body)
	return body


func _settle() -> void:
	for i: int in 2:
		await get_tree().physics_frame


## Bag and piles always hold the same together.
func _check_nothing_lost() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 12
	var before: Dictionary[ItemKind, int] = _all()
	var wrong: int = 0
	var dropped: int = 0
	for step: int in 3000:
		var kind: ItemKind = LIST.kinds[random.randi() % LIST.kinds.size()]
		match random.randi() % 4:
			0:
				if _inventory.total(kind) > 0 and _rules.drop(_map.own, kind, random.randi_range(1, _inventory.total(kind))):
					dropped += 1
			1:
				_inventory.move(random.randi() % 16, random.randi() % 16)
			_:
				_stand(Vector2(random.randf_range(960.0, 1270.0), random.randf_range(650.0, 750.0)))
				_face(Player.FRONTS[random.randi() % 8])
				_rules.pick_up(_map.own)
		if _all() != before:
			wrong += 1
	_expect(wrong == 0, "%d wrong counts in 3000 steps" % wrong)
	_expect(dropped > 50, "only %d drops, so this checks little" % dropped)


func _all() -> Dictionary[ItemKind, int]:
	var sums: Dictionary[ItemKind, int] = {}
	for kind: ItemKind in LIST.kinds:
		sums[kind] = _inventory.total(kind)
	for square: Vector2i in _piles.squares():
		for pile: Pile in _piles.on_square(square):
			sums[pile.item] += pile.amount
	return sums


## The player's own walking and the piles' own tick, without help.
func _check_real_walk() -> void:
	_clear(FREE)
	_piles.add(_potion, 3, FREE)
	var before: int = _inventory.total(_potion)
	_stand(_middle(FREE + Vector2i.LEFT))
	_map.set_physics_process(true)
	_player.set_physics_process(true)
	Input.action_press(&"move_right")
	for i: int in 30:
		await get_tree().physics_frame
	Input.action_release(&"move_right")
	_expect(_inventory.total(_potion) == before + 3, "walking over a pile leaves it")
