extends Node
## Automatic checks of the rules of hitting: the last hit, healing, and how fast hits come.
## A wrong result prints an error.

const TUNING: BuildingTuning = preload("res://building/building_tuning.tres")
const HERE: Vector2i = Vector2i(3, 4)
const THERE: Vector2i = Vector2i(4, 4)
const TICK: float = 1.0 / 60.0

var _checks: int = 0
var _finished: bool = false


func _ready() -> void:
	_check_last_hit()
	_check_healing()
	_check_speed()
	_check_press()
	_check_kept()
	_finished = true
	print("block hits: %d checks done" % _checks)


func _exit_tree() -> void:
	if not _finished:
		push_error("block hits: the checks did not finish")


func _expect(passed: bool, what: String) -> void:
	_checks += 1
	if not passed:
		push_error("block hits: " + what)


## The number of the hit that breaks a block.
func _breaks_at(hardness: int, strength: int) -> int:
	var tuning: BuildingTuning = TUNING.duplicate()
	tuning.strength = strength
	var hits: BlockHits = BlockHits.new(tuning)
	for number: int in range(1, 100):
		if hits.hit(HERE, hardness):
			_expect(hits.damage(HERE) == 0, "damage is left after breaking")
			return number
		_expect(hits.damage(HERE) == number * strength, "damage after hit %d" % number)
	return 0


func _check_last_hit() -> void:
	_expect(_breaks_at(1, 1) == 1, "hardness 1")
	_expect(_breaks_at(4, 1) == 4, "hardness 4")
	_expect(_breaks_at(6, 1) == 6, "hardness 6")
	_expect(_breaks_at(4, 2) == 2, "hardness 4, strength 2")
	_expect(_breaks_at(5, 2) == 3, "hardness 5, strength 2")
	_expect(BlockKind.new().hardness == 4, "the hardness a new block starts with")


func _check_healing() -> void:
	var hits: BlockHits = BlockHits.new(TUNING)
	hits.hit(HERE, 4)
	_expect(hits.advance(7.99).is_empty() and hits.damage(HERE) == 1, "healed before 8 seconds")
	_expect(hits.advance(0.01) == [HERE] and hits.damage(HERE) == 0, "not healed at 8 seconds")
	_expect(hits.all().is_empty(), "damage is left after healing")
	for i: int in 3:
		_expect(not hits.hit(HERE, 4), "hit %d after healing breaks it" % i)
	_expect(hits.hit(HERE, 4), "the 4th hit after healing doesn't break it")
	hits.hit(HERE, 4)
	hits.advance(7.9)
	hits.hit(HERE, 4)
	hits.hit(THERE, 4)
	_expect(hits.advance(7.99).is_empty() and hits.damage(HERE) == 2, "a new hit doesn't start the time again")
	_expect(hits.advance(0.01).size() == 2, "two blocks don't heal together")
	hits.hit(HERE, 4)
	for tick: int in 479:
		hits.advance(TICK)
	_expect(hits.damage(HERE) == 1, "healed one tick early")
	hits.advance(TICK)
	_expect(hits.damage(HERE) == 0, "not healed after 480 ticks")


## Hits in `seconds` with the press held from the start.
func _held(seconds: float) -> int:
	var clock: HitClock = HitClock.new(TUNING)
	clock.press()
	var count: int = 1 if clock.wants_hit() else 0
	for tick: int in floori(seconds / TICK + 0.001):
		clock.advance(TICK)
		count += 1 if clock.wants_hit() else 0
	return count


func _check_speed() -> void:
	_expect(_held(0.0) == 1, "the press itself doesn't hit")
	_expect(_held(0.23) == 1 and _held(0.25) == 2, "the 2nd hit: %d, %d" % [_held(0.23), _held(0.25)])
	_expect(_held(0.48) == 2 and _held(0.5) == 3, "the 3rd hit: %d, %d" % [_held(0.48), _held(0.5)])
	_expect(_held(0.73) == 3 and _held(0.75) == 4, "the 4th hit: %d, %d" % [_held(0.73), _held(0.75)])
	_expect(_held(10.0) == 41, "%d hits in 10 seconds" % _held(10.0))


func _check_press() -> void:
	var clock: HitClock = HitClock.new(TUNING)
	var count: int = 0
	# Ten quick taps in half a second.
	for tick: int in 30:
		if tick % 3 == 0:
			clock.press()
		if tick % 3 == 1:
			clock.release()
		count += 1 if clock.wants_hit() else 0
		clock.advance(TICK)
	_expect(count == 2, "%d hits from 10 quick taps" % count)
	clock = HitClock.new(TUNING)
	clock.press()
	clock.wants_hit()
	clock.release()
	_expect(not clock.is_pressed(), "pressed after letting go")
	for tap: int in 2:
		clock.advance(TICK)
		clock.press()
		clock.release()
	count = 0
	for tick: int in 120:
		clock.advance(TICK)
		if clock.wants_hit():
			count += 1
			_expect(tick == 12, "the early tap's hit comes at tick %d" % tick)
	_expect(count == 1, "%d hits from two early taps" % count)
	clock.press()
	clock.cancel()
	_expect(not clock.wants_hit(), "a canceled press hits")


## Hits from another device that come `at` these seconds: when each is done.
func _done(at: Array[float]) -> Array[float]:
	var clock: HitClock = HitClock.new(TUNING)
	var done: Array[float] = []
	var next: int = 0
	for tick: int in 180:
		var now: float = tick * TICK
		if tick > 0:
			clock.advance(TICK)
		while next < at.size() and at[next] <= now + 0.001:
			clock.keep(Vector2i(next, 0))
			next += 1
			if clock.next_kept() != MapSquares.NOWHERE:
				done.append(snappedf(now, 0.01))
		if clock.next_kept() != MapSquares.NOWHERE:
			done.append(snappedf(now, 0.01))
	_expect(not clock.is_busy(), "a clock without hits goes on")
	return done


func _check_kept() -> void:
	_expect(_done([0.0, 0.25, 0.5, 0.75]) == [0.0, 0.25, 0.5, 0.75], "hits in time")
	_expect(_done([0.0, 0.25, 0.5, 0.75, 0.9]) == [0.0, 0.25, 0.5, 0.75, 1.0], "a 5th hit too early")
	_expect(_done([0.0, 0.3, 0.5, 0.8, 1.0]).size() == 5, "uneven delay swallows a hit")
	var many: Array[float] = []
	many.resize(10)
	_expect(_done(many) == [0.0, 0.25, 0.5], "ten at once: %s" % [_done(many)])
