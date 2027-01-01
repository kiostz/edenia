class_name ChangePacket
extends RefCounted
## What players ask for and what changed on the map, as bytes and back. What comes from
## another device is checked here for its form, and a wrong message is refused whole; whether
## something is allowed is for the rules. Items go as their number in the host's list.

const PLACE_SIZE: int = MovePacket.VISITOR_SIZE
## Instead of an item: nothing.
const NO_ITEM: int = 65535
## Numbers of asks start again after this many.
const NUMBERS: int = 65536
const MOST_ITEMS: int = NO_ITEM
const FARTHEST: int = 32767

var _most_asks: int
var _kinds: Array[ItemKind] = []
var _index_of: Dictionary[ItemKind, int] = {}


static func _write_square(to: StreamPeerBuffer, square: Vector2i) -> void:
	to.put_16(clampi(square.x, -FARTHEST, FARTHEST))
	to.put_16(clampi(square.y, -FARTHEST, FARTHEST))


static func _write_point(to: StreamPeerBuffer, point: Vector2) -> void:
	to.put_float(point.x)
	to.put_float(point.y)


## `kinds` is the host's list. Null for one that this device doesn't know.
func _init(kinds: Array[ItemKind], most_asks: int) -> void:
	_most_asks = most_asks
	_kinds = kinds
	for index: int in kinds.size():
		if kinds[index] != null:
			_index_of[kinds[index]] = index


## `place` is where the player is now, as `MovePacket` writes it. The asks count on from
## `first`.
func asks(place: PackedByteArray, first: int, list: Array[PlayerAsk]) -> PackedByteArray:
	var to: StreamPeerBuffer = StreamPeerBuffer.new()
	to.put_data(place)
	to.put_u16(posmod(first, NUMBERS))
	to.put_u8(list.size())
	for ask: PlayerAsk in list:
		to.put_u8(ask.kind)
		_write_item(to, ask.item)
		match ask.kind:
			PlayerAsk.Kind.HIT, PlayerAsk.Kind.PLACE:
				_write_square(to, ask.square)
			PlayerAsk.Kind.DROP:
				to.put_32(ask.number)
			PlayerAsk.Kind.MOVE, PlayerAsk.Kind.LOCK, PlayerAsk.Kind.TOOL:
				to.put_u8(ask.from)
				to.put_u8(ask.to)
				to.put_u8(ask.number)
	return to.data_array


## Null if it isn't such a message.
func read_asks(bytes: PackedByteArray) -> Asks:
	var from: Reader = Reader.new(bytes)
	var found: Asks = Asks.new()
	found.place = from.bytes(PLACE_SIZE)
	found.first = from.u16()
	var count: int = from.u8()
	if count > _most_asks:
		return null
	for index: int in count:
		var kind: int = from.u8()
		if kind > PlayerAsk.Kind.TIDY:
			return null
		var ask: PlayerAsk = PlayerAsk.new(kind as PlayerAsk.Kind, _read_item(from))
		match ask.kind:
			PlayerAsk.Kind.HIT, PlayerAsk.Kind.PLACE:
				ask.square = from.square()
			PlayerAsk.Kind.DROP:
				ask.number = from.i32()
			PlayerAsk.Kind.MOVE, PlayerAsk.Kind.LOCK, PlayerAsk.Kind.TOOL:
				ask.from = from.u8()
				ask.to = from.u8()
				ask.number = from.u8()
		var needs_item: bool = not ask.kind in [
			PlayerAsk.Kind.HIT, PlayerAsk.Kind.TOOL, PlayerAsk.Kind.TIDY,
		]
		if from.is_wrong or needs_item != (ask.item != null):
			return null
		if ask.kind == PlayerAsk.Kind.PLACE and not ask.item is BlockKind:
			return null
		found.list.append(ask)
	return found if from.is_at_end() else null


func changes(what: Changed) -> PackedByteArray:
	var to: StreamPeerBuffer = StreamPeerBuffer.new()
	to.put_u16(what.hits.size())
	for hit: Hit in what.hits:
		_write_square(to, hit.square)
		to.put_u32(hit.number)
		to.put_u8(1 if hit.is_last else 0)
	to.put_u16(what.squares.size())
	for square: Vector2i in what.squares:
		_write_square(to, square)
		_write_item(to, what.squares[square])
	to.put_u16(what.piles.size())
	for pile: LyingPile in what.piles:
		to.put_u32(pile.number)
		_write_item(to, pile.item)
		if pile.item == null:
			continue
		to.put_u32(pile.amount)
		_write_point(to, pile.at)
		to.put_u8(pile.lies)
		to.put_u8(1 if pile.from.is_finite() else 0)
		if pile.from.is_finite():
			_write_point(to, pile.from)
	to.put_u16(what.damage.size())
	for square: Vector2i in what.damage:
		_write_square(to, square)
		to.put_u8(mini(what.damage[square], 255))
	return to.data_array


## Null if it isn't such a message.
func read_changes(bytes: PackedByteArray) -> Changed:
	var from: Reader = Reader.new(bytes)
	var found: Changed = Changed.new()
	for index: int in from.u16():
		var hit: Hit = Hit.new(from.square(), from.u32(), from.u8() == 1)
		if from.is_wrong:
			return null
		found.hits.append(hit)
	for index: int in from.u16():
		var square: Vector2i = from.square()
		var block: ItemKind = _read_item(from)
		if from.is_wrong or (block != null and not block is BlockKind):
			return null
		found.squares[square] = block as BlockKind
	for index: int in from.u16():
		var pile: LyingPile = _read_pile(from)
		if from.is_wrong:
			return null
		found.piles.append(pile)
	for index: int in from.u16():
		var square: Vector2i = from.square()
		found.damage[square] = from.u8()
		if from.is_wrong:
			return null
	return found if from.is_at_end() else null


## For one player: the last ask that is done, what they should read, and, unless `who` is
## null, their whole bag.
func own(done: int, lines: Array[Carrier.Line], who: Carrier) -> PackedByteArray:
	var to: StreamPeerBuffer = StreamPeerBuffer.new()
	to.put_u16(posmod(done, NUMBERS))
	to.put_u8(mini(lines.size(), 255))
	for index: int in mini(lines.size(), 255):
		to.put_u8(lines[index])
	to.put_u8(0 if who == null else who.inventory.size())
	if who == null:
		return to.data_array
	for slot: int in who.inventory.size():
		_write_item(to, who.inventory.item_at(slot))
		if who.inventory.item_at(slot) != null:
			to.put_u16(who.inventory.amount_at(slot))
	var order: PackedInt32Array = who.hotbar.order()
	for place: int in Hotbar.PLACES:
		_write_item(to, who.hotbar.item_at(place))
		to.put_u8(1 if who.hotbar.is_locked(place) else 0)
		to.put_u8(order[place])
	to.put_u8(who.hotbar.tool())
	_write_item(to, who.hotbar.selected())
	return to.data_array


## Null if it isn't such a message. The bag in it, if any, goes into `who`.
func read_own(bytes: PackedByteArray, who: Carrier) -> Own:
	var from: Reader = Reader.new(bytes)
	var found: Own = Own.new()
	found.done = from.u16()
	for index: int in from.u8():
		var line: int = from.u8()
		if line > Carrier.Line.NO_ROOM:
			return null
		found.lines.append(line as Carrier.Line)
	var slots: int = from.u8()
	if slots == 0:
		return found if from.is_at_end() else null
	if slots != who.inventory.size():
		return null
	var items: Array[ItemKind] = []
	var amounts: PackedInt32Array = PackedInt32Array()
	for slot: int in slots:
		items.append(_read_item(from))
		amounts.append(0 if items[slot] == null else from.u16())
		if items[slot] != null and (amounts[slot] < 1 or amounts[slot] > items[slot].stack_limit):
			return null
	var places: Array[ItemKind] = []
	var locked: PackedInt32Array = PackedInt32Array()
	var order: PackedInt32Array = PackedInt32Array()
	for place: int in Hotbar.PLACES:
		places.append(_read_item(from))
		locked.append(from.u8())
		order.append(from.u8())
	var tool: int = from.u8()
	var selected: ItemKind = _read_item(from)
	if not from.is_at_end():
		return null
	who.inventory.put_back(items, amounts)
	who.hotbar.put_back(places, locked, order, Hotbar.NOWHERE, tool)
	who.hotbar.select(selected)
	return found


func _write_item(to: StreamPeerBuffer, item: ItemKind) -> void:
	to.put_u16(NO_ITEM if item == null else _index_of[item])


## Null for nothing. An item that isn't known makes the message wrong.
func _read_item(from: Reader) -> ItemKind:
	var index: int = from.u16()
	if index == NO_ITEM:
		return null
	if index >= _kinds.size() or _kinds[index] == null:
		from.is_wrong = true
		return null
	return _kinds[index]


func _read_pile(from: Reader) -> LyingPile:
	var pile: LyingPile = LyingPile.new()
	pile.number = from.u32()
	pile.item = _read_item(from)
	if pile.item == null:
		return pile
	pile.amount = from.u32()
	pile.at = from.point()
	var lies: int = from.u8()
	if pile.amount < 1 or pile.amount > SaveData.MOST_IN_PILE or lies > Piles.Lies.UNDER_BLOCK:
		from.is_wrong = true
		return pile
	pile.lies = lies as Piles.Lies
	if from.u8() == 1:
		pile.from = from.point()
	return pile


class Asks extends RefCounted:
	var place: PackedByteArray
	var first: int = 0
	var list: Array[PlayerAsk] = []


class Own extends RefCounted:
	var done: int = 0
	var lines: Array[Carrier.Line] = []


## How things are now wherever something changed.
class Changed extends RefCounted:
	var hits: Array[Hit] = []
	## Null where nothing stands any more.
	var squares: Dictionary[Vector2i, BlockKind] = {}
	var piles: Array[LyingPile] = []
	var damage: Dictionary[Vector2i, int] = {}

	func is_empty() -> bool:
		return hits.is_empty() and squares.is_empty() and piles.is_empty() and damage.is_empty()


class Hit extends RefCounted:
	var square: Vector2i
	## Who it was.
	var number: int
	var is_last: bool

	func _init(at: Vector2i, who: int, last: bool) -> void:
		square = at
		number = who
		is_last = last


class LyingPile extends RefCounted:
	var number: int = 0
	## Null when it is gone. The rest counts only if it isn't.
	var item: ItemKind
	var amount: int = 0
	var at: Vector2 = Vector2.ZERO
	var lies: Piles.Lies = Piles.Lies.ON_GROUND
	## It flies to its place from there. INF if it doesn't.
	var from: Vector2 = Vector2.INF


## Reads numbers as long as there are any. Afterwards `is_wrong` says whether that was so.
class Reader extends RefCounted:
	var is_wrong: bool = false
	var _from: StreamPeerBuffer = StreamPeerBuffer.new()

	func _init(data: PackedByteArray) -> void:
		_from.data_array = data

	func is_at_end() -> bool:
		return not is_wrong and _from.get_available_bytes() == 0

	func bytes(count: int) -> PackedByteArray:
		return _from.get_data(count)[1] if _has(count) else PackedByteArray()

	func u8() -> int:
		return _from.get_u8() if _has(1) else 0

	func u16() -> int:
		return _from.get_u16() if _has(2) else 0

	func u32() -> int:
		return _from.get_u32() if _has(4) else 0

	func i32() -> int:
		return _from.get_32() if _has(4) else 0

	func square() -> Vector2i:
		return Vector2i(_from.get_16(), _from.get_16()) if _has(4) else Vector2i.ZERO

	func point() -> Vector2:
		var found: Vector2 = Vector2(_from.get_float(), _from.get_float()) if _has(8) else Vector2.ZERO
		is_wrong = is_wrong or not found.is_finite()
		return found

	func _has(count: int) -> bool:
		is_wrong = is_wrong or _from.get_available_bytes() < count
		return not is_wrong
