extends Node2D
## Automatic checks of sending places, of the host's check of each step on the real map with
## the real player, and of drawing others late. A wrong result is a push_error(), which
## `smoke` catches.

const TUNING: OnlineTuning = preload("res://online/online_tuning.tres")
const PLAYER_TUNING: PlayerTuning = preload("res://player/player_tuning.tres")
const TICK: float = 1.0 / 60.0
const TICKS_PER_PACKET: int = 3
const PACKET: float = 0.05
const SETTLE_TICKS: int = 2
const SQUARE: float = 64.0
## Seconds of made-up walking for each start.
const WALK_TIME: int = 40
const AIR: JumpMotion.State = JumpMotion.State.AIR
const GROUND: JumpMotion.State = JumpMotion.State.GROUND
const STANDING: JumpMotion.State = JumpMotion.State.STANDING

var _ticks: int = 0
var _checks: int = 0
var _finished: bool = false
var _squares: MapSquares
var _open: Vector2

@onready var _level: Node2D = $TestplayFullLevel
@onready var _ground: TileMapLayer = $TestplayFullLevel/Ground
@onready var _objects: TileMapLayer = $TestplayFullLevel/Sorted/Objects
@onready var _player: Player = $TestplayFullLevel/Sorted/Player


func _ready() -> void:
	Engine.max_fps = Engine.physics_ticks_per_second
	_player.set_physics_process(false)
	_squares = MapSquares.new(_ground, _objects)
	_check_packets()
	_check_drawing_late()


func _physics_process(_delta: float) -> void:
	_ticks += 1
	if _ticks <= SETTLE_TICKS:
		return
	set_physics_process(false)
	_open = _find_open()
	_check_shapes()
	_check_speed()
	_check_solid()
	_check_height()
	_check_real_player()
	_finished = true
	print("moving: %d checks done" % _checks)


func _exit_tree() -> void:
	if not _finished:
		push_error("moving: the checks did not finish")


func _expect(passed: bool, what: String) -> void:
	_checks += 1
	if not passed:
		push_error("moving: " + what)


func _pose(place: Vector2, feet: float = 0.0, state: JumpMotion.State = GROUND) -> MovePose:
	var pose: MovePose = MovePose.new()
	pose.place = place
	pose.feet = feet
	pose.surface = feet if state == STANDING else 0.0
	pose.state = state
	return pose


# Packets


func _check_packets() -> void:
	var sent: MovePose = _pose(Vector2(4607.8, 0.1), 20.0, STANDING)
	sent.direction = 7
	sent.is_moving = true
	var got: MovePose = MovePose.new()
	var bytes: PackedByteArray = MovePacket.visitor(255, 65535, sent)
	_expect(bytes.size() == 10 and MovePacket.is_visitor(bytes), "a visitor's place has 10 bytes")
	_expect(MovePacket.read_visitor(bytes, got), "a good place is dropped")
	_expect(MovePacket.round_of(bytes) == 255, "the round is lost")
	_expect(MovePacket.number_of_visitor(bytes) == 65535, "the number is lost")
	_expect_same(sent, got)
	for size: int in [0, 9, 11]:
		bytes.resize(size)
		_expect(not MovePacket.is_visitor(bytes), "%d bytes pass as a visitor's place" % size)

	bytes = MovePacket.all(7, 2)
	MovePacket.put_player(bytes, 0, 1, _pose(Vector2.ZERO))
	MovePacket.put_player(bytes, 1, 2147483647, sent)
	_expect(bytes.size() == 2 + 12 * 2 and MovePacket.count_in(bytes) == 2, "the size of two places")
	_expect(MovePacket.number_of_all(bytes) == 7, "the number of all places is lost")
	_expect(MovePacket.id_at(bytes, 1) == 2147483647, "who it is, is lost")
	_expect(MovePacket.read_player(bytes, 1, got), "the second place is dropped")
	_expect_same(sent, got)
	_expect(MovePacket.count_in(MovePacket.all(0, 0)) == 0, "nobody is a good packet")
	for size: int in [0, 1, 3, 13, 15]:
		bytes.resize(size)
		_expect(MovePacket.count_in(bytes) == -1, "%d bytes pass as places" % size)

	bytes = MovePacket.put_back(3, sent)
	_expect(MovePacket.round_of(bytes) == 3 and MovePacket.read_put_back(bytes, got), "put back is dropped")
	_expect(got.place.distance_to(sent.place) < 0.2 and got.feet == 20.0, "put back to another place")
	bytes.append(0)
	_expect(not MovePacket.read_put_back(bytes, got), "a longer put back passes")

	_check_impossible()
	_expect(MovePacket.steps_after(0, 65535) == 1, "0 follows 65535")
	_expect(MovePacket.steps_after(65535, 0) == -1, "65535 is before 0")
	_expect(MovePacket.steps_after(5, 5) == 0, "a number follows itself")


func _check_impossible() -> void:
	var got: MovePose = MovePose.new()
	var wrong: Array[MovePose] = [
		_pose(Vector2.ONE, 5.0, GROUND), _pose(Vector2.ONE, 0.0, STANDING),
		_pose(Vector2.ONE, 5.0, AIR),
	]
	wrong[2].surface = 6.0
	for pose: MovePose in wrong:
		_expect(
			not MovePacket.read_visitor(MovePacket.visitor(0, 0, pose), got),
			"state %d at height %s passes" % [pose.state, pose.feet]
		)
	var bytes: PackedByteArray = MovePacket.visitor(0, 0, _pose(Vector2.ONE))
	for flags: int in [3 << 4, 4 << 4, 255]:
		bytes.encode_u8(9, flags)
		_expect(not MovePacket.read_visitor(bytes, got), "the flags %d pass" % flags)


func _expect_same(sent: MovePose, got: MovePose) -> void:
	_expect(
		got.place.distance_to(sent.place) < 0.2 and got.feet == sent.feet
		and got.surface == sent.surface and got.direction == sent.direction
		and got.is_moving == sent.is_moving and got.state == sent.state,
		"a place changed on its way"
	)


# The host's check


func _new_check(pose: MovePose) -> StepCheck:
	var check: StepCheck = StepCheck.new(
		TUNING, PLAYER_TUNING, get_world_2d().direct_space_state, [_player.get_rid()]
	)
	check.start(pose)
	return check


## The left end of 5 by 3 squares with nothing on them.
func _find_open() -> Vector2:
	for cell: Vector2i in _ground.get_used_cells():
		if _squares.is_free(Rect2(Vector2(cell) * SQUARE, Vector2(5.0, 3.0) * SQUARE).grow(-1.0)):
			var npc: Node2D = _level.get_node("Sorted/Kiostz")
			var place: Vector2 = Vector2(cell) * SQUARE + Vector2(SQUARE, SQUARE) * 0.75
			if npc.position.distance_to(place) > SQUARE * 6.0:
				return place
	push_error("moving: no open ground")
	return Vector2.ZERO


## The check has its own copy of the player's shapes.
func _check_shapes() -> void:
	var body: CollisionShape2D = _player.get_node("CollisionShape2D")
	var surface: ShapeCast2D = _player.get_node("SurfaceCheck")
	_expect((body.shape as CircleShape2D).radius == StepCheck.BODY_RADIUS, "another body radius")
	_expect(body.position == StepCheck.BODY_AT, "the body is elsewhere")
	_expect((surface.shape as RectangleShape2D).size == StepCheck.FEET_SIZE, "other feet")
	_expect(surface.position == StepCheck.FEET_AT, "the feet are elsewhere")


func _check_speed() -> void:
	for along: Vector2 in [Vector2.RIGHT, Vector2(1.0, 1.0).normalized()]:
		for speed: float in [120.0, 126.0]:
			_expect(_walk_at(speed, along) < 0.0, "%s pixels a second along %s is refused" % [speed, along])
		_expect(_walk_at(130.0, along) > 0.0, "130 pixels a second along %s passes" % along)
	var check: StepCheck = _new_check(_pose(_open))
	var passed: bool = check.judge(_pose(_open + Vector2(6.0, 0.0)), 0.5, PACKET)
	for index: int in range(2, 11):
		passed = passed and check.judge(_pose(_open + Vector2(6.0 * index, 0.0)), 0.0, PACKET)
	_expect(passed, "half a second of packets at once is refused")
	check = _new_check(_pose(_open))
	_expect(check.judge(_pose(_open + Vector2(72.0, 0.0)), 0.0, PACKET), "a step of 72 is refused")
	check = _new_check(_pose(_open))
	_expect(not check.judge(_pose(_open + Vector2(73.0, 0.0)), 9.0, PACKET), "a step of 73 passes")
	_expect(check.last.place == _open, "a wrong step counts as the last good place")
	_expect(check.judge(_pose(_open), PACKET, PACKET), "standing is refused after a wrong step")


## Seconds until walking to and fro at `speed` is refused, or -1 if it isn't.
func _walk_at(speed: float, along: Vector2) -> float:
	var check: StepCheck = _new_check(_pose(_open))
	for index: int in 1200:
		# Nine steps there and nine back, each one whole.
		var place: Vector2 = _open + along * speed * PACKET * pingpong(index, 9.0)
		if not check.judge(_pose(place), PACKET, PACKET):
			return index * PACKET
	return -1.0


func _check_solid() -> void:
	# A tall object, water and a low one: the way straight through, and into its middle.
	var found: Dictionary[String, Vector2i] = _find_things()
	for what: String in ["tall", "water", "low"]:
		_expect(found.has(what), "nothing %s with free squares on both sides" % what)
		if not found.has(what):
			continue
		var middle: Vector2 = _squares.middle_of(found[what]) - StepCheck.BODY_AT
		var left: MovePose = _pose(middle - Vector2(44.0, 0.0))
		_expect(
			not _new_check(left).judge(_pose(middle), 1.0, PACKET), "walks into something %s" % what
		)
		if what != "low":
			var high: MovePose = _pose(left.place, 30.0, AIR)
			_expect(
				not _new_check(high).judge(_pose(middle, 30.0, AIR), 1.0, PACKET),
				"jumps into something %s" % what
			)
	var edge: MovePose = _pose(Vector2(20.0, _open.y))
	_expect(not _new_check(edge).judge(_pose(Vector2(0.0, _open.y)), 1.0, PACKET), "walks over the edge")
	if found.has("low"):
		_check_low(found["low"])


func _check_low(cell: Vector2i) -> void:
	var height: float = _squares.height_of(cell)
	var base: Rect2 = _squares.base_at(cell, _objects.get_cell_atlas_coords(cell))
	var on: Vector2 = Vector2(base.get_center().x, base.end.y - 3.0)
	var above: MovePose = _pose(on, height + 4.0, AIR)
	var check: StepCheck = _new_check(above)
	_expect(check.judge(_pose(on, height, STANDING), PACKET, PACKET), "landing on %s is refused" % height)
	_expect(not check.judge(_pose(on, 0.0), PACKET, PACKET), "on the ground inside %s" % height)
	# Off its front: the body is still over the object when the feet are below its top.
	var off: Vector2 = on + Vector2(0.0, 6.0)
	_expect(check.judge(_pose(off, height, AIR), PACKET, PACKET), "stepping off %s is refused" % height)
	check = _new_check(_pose(_open))
	_expect(not check.judge(_pose(_open, height, STANDING), PACKET, PACKET), "stands on nothing")


## A square with a tall object, one with water and one with a low object, each with open
## squares left and right of it.
func _find_things() -> Dictionary[String, Vector2i]:
	var found: Dictionary[String, Vector2i] = {}
	for cell: Vector2i in _ground.get_used_cells():
		var what: String = ""
		if not _squares.is_ground(cell):
			what = "water"
		elif _objects.get_cell_source_id(cell) != -1:
			var base: Rect2 = _squares.base_at(cell, _objects.get_cell_atlas_coords(cell))
			if not base.grow(-4.0).has_point(_squares.middle_of(cell)):
				continue
			what = "tall" if _squares.height_of(cell) >= HeightRules.CLIMB_LIMIT else "low"
			if base.size.x > SQUARE:
				continue
		if what.is_empty() or found.has(what):
			continue
		var beside: Rect2 = Rect2(Vector2(cell) * SQUARE, Vector2.ONE * SQUARE).grow(-1.0)
		beside.position.x -= SQUARE
		if _squares.is_free(beside):
			found[what] = cell
	return found


func _check_height() -> void:
	for top: float in [32.0, 33.0]:
		var check: StepCheck = _new_check(_pose(_open))
		var passed: bool = true
		for feet: float in [11.0, 20.0, 27.0, 31.0, top]:
			passed = passed and check.judge(_pose(_open, feet, AIR), PACKET, PACKET)
		_expect(passed == (top == 32.0), "a jump of %s: %s" % [top, passed])
	_expect(
		not _new_check(_pose(_open)).judge(_pose(_open, 30.0, AIR), PACKET, PACKET),
		"30 pixels up in one packet"
	)
	# In the air for as long as a jump takes, and for longer. Staying near the ground would
	# look like new jumps.
	for packets: int in [13, 30]:
		var check: StepCheck = _new_check(_pose(_open))
		var passed: bool = check.judge(_pose(_open, 11.0, AIR), PACKET, PACKET)
		for index: int in packets - 1:
			passed = passed and check.judge(_pose(_open, 20.0, AIR), PACKET, PACKET)
		_expect(passed == (packets == 13), "%s seconds in the air: %s" % [packets * PACKET, passed])


## Everything the real player can do passes, also with lost and late packets.
func _check_real_player() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 15
	var starts: Array[Vector2] = [_player.position]
	for cell: Vector2i in _ground.get_used_cells():
		if _is_beside_low(cell) and cell.x % 3 == 0 and _squares.is_free(_body_box(cell)):
			starts.append(_squares.middle_of(cell) - StepCheck.BODY_AT)
	var refused: int = 0
	var jumps: int = 0
	var stood: int = 0
	for start: Vector2 in starts:
		_player.position = start
		_player.motion = JumpMotion.new(PLAYER_TUNING.jump_height, PLAYER_TUNING.jump_time)
		_player.reset_physics_interpolation()
		_player.tick(TICK, Vector2.ZERO, false)
		var check: StepCheck = _new_check(_sent())
		var input: Vector2 = Vector2.ZERO
		var lost: int = 0
		for index: int in WALK_TIME * 60:
			if random.randf() < 0.04:
				input = Vector2.from_angle(random.randi_range(0, 7) * TAU / 8.0)
			var jump: bool = random.randf() < 0.04
			jumps += int(jump and not _player.is_in_air())
			_player.tick(TICK, input, jump)
			if index % TICKS_PER_PACKET != 0:
				continue
			lost += 1
			if random.randf() < 0.1:
				continue
			var pose: MovePose = _sent()
			stood += int(pose.state == STANDING)
			if not check.judge(pose, lost * PACKET, lost * PACKET):
				refused += 1
				if refused <= 5:
					push_error("moving: refused at %s, feet %s, state %d, from %s, feet %s, state %d" % [
						pose.place, pose.feet, pose.state,
						check.last.place, check.last.feet, check.last.state,
					])
				check.start(pose)
			lost = 0
	_expect(starts.size() > 5 and jumps > 100 and stood > 100, "the walk met too little: %d starts, %d jumps, %d stood" % [starts.size(), jumps, stood])
	_expect(refused == 0, "%d good steps refused" % refused)


func _is_beside_low(cell: Vector2i) -> bool:
	for step: Vector2i in Player.FRONTS:
		if _objects.get_cell_source_id(cell + step) != -1:
			if _squares.height_of(cell + step) < HeightRules.CLIMB_LIMIT:
				return true
	return false


func _body_box(cell: Vector2i) -> Rect2:
	return Rect2(_squares.middle_of(cell) - Vector2.ONE * 12.0, Vector2.ONE * 24.0)


## The player's pose, as it arrives: rounded.
func _sent() -> MovePose:
	var pose: MovePose = _pose(_player.position, _player.feet_height(), _player.motion.state)
	_expect(
		MovePacket.read_visitor(MovePacket.visitor(0, 0, pose), pose),
		"the player's own place is dropped: feet %s, state %d" % [pose.feet, pose.state]
	)
	return pose


# Drawing late


func _check_drawing_late() -> void:
	var late: LatePlaces = LatePlaces.new(TUNING)
	var drawn: MovePose = MovePose.new()
	_expect(not late.read(0.0, drawn), "draws without a place")
	for number: int in [65534, 65535, 0, 1]:
		var steps: int = MovePacket.steps_after(number, 65534)
		_expect(late.add(number, _pose(Vector2(steps * 6.0, 0.0)), 10.0 + steps * PACKET), "place refused")
	# Number 65534 came at 10.0 and is drawn at 10.1.
	_expect_drawn(late, 10.1, 0.0)
	_expect_drawn(late, 10.125, 3.0)
	_expect_drawn(late, 10.25, 18.0)
	_expect_drawn(late, 10.9, 18.0)
	_expect(not late.add(1, _pose(Vector2.ZERO), 10.2), "the same number counts twice")
	_expect(not late.add(65535, _pose(Vector2.ZERO), 10.2), "an older number counts")

	# Number 2 is lost: number 3 comes before number 1 is through.
	late = _walked(5)
	late.add(6, _pose(Vector2(36.0, 0.0)), 20.0 + 6 * PACKET)
	_expect_drawn(late, 20.0 + 5 * PACKET + 0.1, 30.0)
	late = _walked(5)
	_expect_drawn(late, 20.0 + 6 * PACKET + 0.1, 24.0)

	# After a pause, at the new place at once.
	late = _walked(5)
	late.add(5, _pose(Vector2(900.0, 0.0)), 25.0)
	_expect_drawn(late, 25.0, 900.0)

	# A packet that comes late doesn't stop the next ones from being drawn evenly.
	late = _walked(40)
	late.add(40, _pose(Vector2(240.0, 0.0)), 20.0 + 40 * PACKET + 0.04)
	late.add(41, _pose(Vector2(246.0, 0.0)), 20.0 + 41 * PACKET)
	late.read(20.0 + 41 * PACKET + 0.05, drawn)
	_expect(absf(drawn.place.x - 240.0) < 0.5, "a late packet moves the clock: %s" % drawn.place.x)


## Numbers 0 to `count` - 1, 6 pixels apart, from 20.0 on.
func _walked(count: int) -> LatePlaces:
	var late: LatePlaces = LatePlaces.new(TUNING)
	for number: int in count:
		late.add(number, _pose(Vector2(number * 6.0, 0.0)), 20.0 + number * PACKET)
	return late


func _expect_drawn(late: LatePlaces, now: float, x: float) -> void:
	var drawn: MovePose = MovePose.new()
	late.read(now, drawn)
	_expect(absf(drawn.place.x - x) < 0.05, "at %s drawn at %s, not %s" % [now, drawn.place.x, x])
