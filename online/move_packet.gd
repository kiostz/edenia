class_name MovePacket
extends RefCounted
## Places of players as bytes. What comes from another device is checked here for its form;
## whether the place is possible is for `StepCheck`.
##
## A visitor's place: round, number (2), pose (7). All places: number (2), then for each
## player who (4), pose (7) and an empty byte. Put back: round, and a pose without its flags.

const VISITOR_SIZE: int = 10
const HEAD_SIZE: int = 2
const PLAYER_SIZE: int = 12
const BACK_SIZE: int = 7
## Numbers start again after this many.
const NUMBERS: int = 65536
## Places and heights are sent in quarter pixels.
const STEPS: float = 4.0
const MOST_PLACE: int = 65535
const MOST_HEIGHT: int = 255
const MOVING_BIT: int = 1 << 3
const STATE_SHIFT: int = 4


## How many packets `number` is after `last`. Below 0 for an older one.
static func steps_after(number: int, last: int) -> int:
	return wrapi(number - last, -(NUMBERS >> 1), NUMBERS >> 1)


static func visitor(round_number: int, number: int, pose: MovePose) -> PackedByteArray:
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(VISITOR_SIZE)
	bytes.encode_u8(0, round_number)
	bytes.encode_u16(1, number)
	_write(bytes, 3, pose)
	bytes.encode_u8(9, _flags(pose))
	return bytes


static func is_visitor(bytes: PackedByteArray) -> bool:
	return bytes.size() == VISITOR_SIZE


static func round_of(bytes: PackedByteArray) -> int:
	return bytes.decode_u8(0)


static func number_of_visitor(bytes: PackedByteArray) -> int:
	return bytes.decode_u16(1)


## False, for a pose that can't be.
static func read_visitor(bytes: PackedByteArray, pose: MovePose) -> bool:
	return _read(bytes, 3, pose) and _read_flags(bytes.decode_u8(9), pose)


## A packet for `count` players; fill it with `put_player()`.
static func all(number: int, count: int) -> PackedByteArray:
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(HEAD_SIZE + count * PLAYER_SIZE)
	bytes.encode_u16(0, number)
	return bytes


static func put_player(bytes: PackedByteArray, index: int, id: int, pose: MovePose) -> void:
	var at: int = HEAD_SIZE + index * PLAYER_SIZE
	bytes.encode_u32(at, id)
	_write(bytes, at + 4, pose)
	bytes.encode_u8(at + 10, _flags(pose))


## How many players are in `bytes`, or -1 if it isn't such a packet.
static func count_in(bytes: PackedByteArray) -> int:
	var rest: int = bytes.size() - HEAD_SIZE
	if rest < 0 or rest % PLAYER_SIZE != 0:
		return -1
	@warning_ignore("integer_division")
	return rest / PLAYER_SIZE


static func number_of_all(bytes: PackedByteArray) -> int:
	return bytes.decode_u16(0)


static func id_at(bytes: PackedByteArray, index: int) -> int:
	return bytes.decode_u32(HEAD_SIZE + index * PLAYER_SIZE)


static func read_player(bytes: PackedByteArray, index: int, pose: MovePose) -> bool:
	var at: int = HEAD_SIZE + index * PLAYER_SIZE
	return _read(bytes, at + 4, pose) and _read_flags(bytes.decode_u8(at + 10), pose)


static func put_back(round_number: int, pose: MovePose) -> PackedByteArray:
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(BACK_SIZE)
	bytes.encode_u8(0, round_number)
	_write(bytes, 1, pose)
	return bytes


static func read_put_back(bytes: PackedByteArray, pose: MovePose) -> bool:
	return bytes.size() == BACK_SIZE and _read(bytes, 1, pose)


static func _write(bytes: PackedByteArray, at: int, pose: MovePose) -> void:
	bytes.encode_u16(at, clampi(roundi(pose.place.x * STEPS), 0, MOST_PLACE))
	bytes.encode_u16(at + 2, clampi(roundi(pose.place.y * STEPS), 0, MOST_PLACE))
	bytes.encode_u8(at + 4, clampi(roundi(pose.feet * STEPS), 0, MOST_HEIGHT))
	bytes.encode_u8(at + 5, clampi(roundi(pose.surface * STEPS), 0, MOST_HEIGHT))


static func _read(bytes: PackedByteArray, at: int, pose: MovePose) -> bool:
	pose.place = Vector2(bytes.decode_u16(at), bytes.decode_u16(at + 2)) / STEPS
	pose.feet = bytes.decode_u8(at + 4) / STEPS
	pose.surface = bytes.decode_u8(at + 5) / STEPS
	return pose.surface <= pose.feet


static func _flags(pose: MovePose) -> int:
	return pose.direction | (MOVING_BIT if pose.is_moving else 0) | (pose.state << STATE_SHIFT)


static func _read_flags(flags: int, pose: MovePose) -> bool:
	pose.direction = flags & (MOVING_BIT - 1)
	pose.is_moving = flags & MOVING_BIT != 0
	match flags >> STATE_SHIFT:
		JumpMotion.State.GROUND:
			pose.state = JumpMotion.State.GROUND
			return pose.feet == 0.0
		JumpMotion.State.STANDING:
			pose.state = JumpMotion.State.STANDING
			return pose.feet > 0.0
		JumpMotion.State.AIR:
			pose.state = JumpMotion.State.AIR
			return true
	return false
