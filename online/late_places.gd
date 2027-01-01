class_name LatePlaces
extends RefCounted
## The last places of one other player, to draw them a little late: between two places that
## are known, never ahead of the last one.

const KEPT: int = 16
## How fast the clock follows packets that take longer than the quickest one, as a part.
const FOLLOW: float = 0.02
## Seconds that a packet may be later than usual before the clock starts anew.
const MOST_LATE: float = 0.5

var _gap: float
var _delay: float
var _poses: Array[MovePose] = []
var _numbers: PackedInt64Array = PackedInt64Array()
var _count: int = 0
## The newest number, counted on past `MovePacket.NUMBERS`.
var _newest: int = 0
## This device's clock when number 0 would have come.
var _zero: float = 0.0


func _init(tuning: OnlineTuning) -> void:
	_gap = 1.0 / tuning.places_per_second
	_delay = tuning.draw_delay
	_numbers.resize(KEPT)
	for index: int in KEPT:
		_poses.append(MovePose.new())


## A packet with `number` came at `now`, in seconds. False for one that is too old to use.
func add(number: int, pose: MovePose, now: float) -> bool:
	var steps: int = 1
	if _count > 0:
		steps = MovePacket.steps_after(number, posmod(_newest, MovePacket.NUMBERS))
		if steps <= 0:
			return false
		_newest += steps
	else:
		_newest = number
	var zero: float = now - _newest * _gap
	if _count == 0 or zero - _zero > MOST_LATE:
		_count = 0
		_zero = zero
	elif zero < _zero:
		_zero = zero
	else:
		_zero += (zero - _zero) * FOLLOW
	var slot: int = posmod(_newest, KEPT)
	# Numbers that were lost leave old places in between; `_find()` skips them by number.
	_poses[slot].copy(pose)
	_numbers[slot] = _newest
	_count = mini(_count + steps, KEPT)
	return true


## Puts what is to be drawn at `now` into `pose`. False while nothing is known.
func read(now: float, pose: MovePose) -> bool:
	if _count == 0:
		return false
	var wanted: float = (now - _delay - _zero) / _gap
	var before: int = _find(floori(wanted), -1)
	var after: int = _find(floori(wanted) + 1, 1)
	if before < 0:
		pose.copy(_poses[after])
		return true
	if after < 0:
		pose.copy(_poses[before])
		return true
	var from: MovePose = _poses[before]
	var to: MovePose = _poses[after]
	var part: float = (wanted - _numbers[before]) / (_numbers[after] - _numbers[before])
	pose.copy(from if part < 0.5 else to)
	pose.place = from.place.lerp(to.place, part)
	pose.feet = lerpf(from.feet, to.feet, part)
	return true


## The slot of the nearest known number from `number` on in `direction`, or -1.
func _find(number: int, direction: int) -> int:
	var oldest: int = _newest - _count + 1
	number = mini(number, _newest) if direction < 0 else maxi(number, oldest)
	while number >= oldest and number <= _newest:
		var slot: int = posmod(number, KEPT)
		if _numbers[slot] == number:
			return slot
		number += direction
	return -1
