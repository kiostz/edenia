extends Node
## Automatic checks of the messages about the map and the bags: each there and back, and that
## wrong ones are refused without an error. A wrong result prints an error.

const LIST: ItemCatalog = preload("res://items/item_catalog.tres")
const MOST: int = 32
const SQUARES: Array[Vector2i] = [Vector2i.ZERO, Vector2i(71, 19), Vector2i(-5, 3000)]

var _checks: int = 0
var _finished: bool = false
var _packet: ChangePacket = ChangePacket.new(LIST.kinds, MOST)
var _potion: ItemKind = LIST.find(&"potion")
var _crate: BlockKind = LIST.find(&"crate") as BlockKind


func _ready() -> void:
	_check_asks()
	_check_changes()
	_check_own()
	_check_cut_short()
	_check_nonsense()
	_check_pieces()
	_check_unknown_items()
	_finished = true
	print("changes: %d checks done" % _checks)


func _exit_tree() -> void:
	if not _finished:
		push_error("changes: the checks did not finish")


func _expect(passed: bool, what: String) -> void:
	_checks += 1
	if not passed:
		push_error("changes: " + what)


func _place() -> PackedByteArray:
	return MovePacket.visitor(3, 77, MovePose.new())


func _every_ask() -> Array[PlayerAsk]:
	return [
		PlayerAsk.hit(Vector2i(70, 3)), PlayerAsk.place(_crate, Vector2i(-1, 19)),
		PlayerAsk.drop(_potion, 1600), PlayerAsk.move(_crate, 15, 2), PlayerAsk.choose(_potion),
		PlayerAsk.select(_potion), PlayerAsk.hold(Hotbar.Tool.WRENCH),
		PlayerAsk.lock(_crate, 5, true), PlayerAsk.tidy(),
	]


func _check_asks() -> void:
	var sent: Array[PlayerAsk] = _every_ask()
	_expect(sent.size() == PlayerAsk.Kind.size(), "a kind of ask isn't checked")
	var bytes: PackedByteArray = _packet.asks(_place(), 65535, sent)
	var came: ChangePacket.Asks = _packet.read_asks(bytes)
	_expect(came.place == _place() and came.first == 65535, "the place or the number")
	for index: int in sent.size():
		var one: PlayerAsk = sent[index]
		var two: PlayerAsk = came.list[index]
		_expect(
			[one.kind, one.item, one.square, one.from, one.to, one.number]
			== [two.kind, two.item, two.square, two.from, two.to, two.number], "ask %d" % index
		)
	var single: int = _packet.asks(_place(), 1, [PlayerAsk.place(_crate, Vector2i(3, 3))]).size()
	_expect(single <= 20, "one ask takes %d bytes" % single)
	var many: Array[PlayerAsk] = []
	for count: int in MOST + 1:
		many.append(PlayerAsk.tidy())
	_expect(_packet.read_asks(_packet.asks(_place(), 1, many)) == null, "33 asks are taken")
	many.pop_back()
	_expect(_packet.read_asks(_packet.asks(_place(), 1, many)).list.size() == MOST, "32 aren't")
	_expect(_packet.read_asks(_packet.asks(_place(), 1, [PlayerAsk.new(PlayerAsk.Kind.PLACE, _potion)])) == null, "a potion to place")
	_expect(_packet.read_asks(_packet.asks(_place(), 1, [PlayerAsk.new(PlayerAsk.Kind.DROP, null)])) == null, "dropping nothing")
	bytes = _packet.asks(_place(), 1, [PlayerAsk.place(_crate, Vector2i(1_000_000, 0))])
	_expect(_packet.read_asks(bytes).list[0].square.x == ChangePacket.FARTHEST, "a square far away")


func _changed() -> ChangePacket.Changed:
	var what: ChangePacket.Changed = ChangePacket.Changed.new()
	what.hits.append(ChangePacket.Hit.new(Vector2i(4, 5), 2_000_000_000, true))
	what.hits.append(ChangePacket.Hit.new(Vector2i(4, 6), 1, false))
	for square: Vector2i in SQUARES:
		what.squares[square] = _crate if square.x > 0 else null
		what.damage[square] = square.x & 3
	for index: int in 3:
		var pile: ChangePacket.LyingPile = ChangePacket.LyingPile.new()
		pile.number = index + 1
		if index > 0:
			pile.item = _potion
			pile.amount = 1_000_000
			pile.at = Vector2(1234.56789, 0.1)
			pile.lies = Piles.Lies.UNDER_BLOCK
			pile.from = Vector2(3.25, -7.0) if index == 1 else Vector2.INF
		what.piles.append(pile)
	return what


func _check_changes() -> void:
	var what: ChangePacket.Changed = _changed()
	var came: ChangePacket.Changed = _packet.read_changes(_packet.changes(what))
	_expect(came.squares == what.squares and came.damage == what.damage, "squares or damage")
	for index: int in 2:
		var hit: ChangePacket.Hit = came.hits[index]
		_expect(hit.square == what.hits[index].square and hit.number == what.hits[index].number, "hit %d" % index)
		_expect(hit.is_last == what.hits[index].is_last, "the last hit")
	for index: int in 3:
		var one: ChangePacket.LyingPile = what.piles[index]
		var two: ChangePacket.LyingPile = came.piles[index]
		_expect(
			[one.number, one.item, one.amount, one.at, one.lies, one.from]
			== [two.number, two.item, two.amount, two.at, two.lies, two.from], "pile %d" % index
		)
	_expect(_packet.read_changes(_packet.changes(ChangePacket.Changed.new())).is_empty(), "nothing")


func _carrier() -> Carrier:
	var who: Carrier = Carrier.new(2, 16)
	for kind: ItemKind in LIST.kinds.slice(0, 8):
		who.inventory.add(kind, 30)
		who.hotbar.choose(kind)
	who.inventory.move(2, 15)
	who.hotbar.toggle_lock(1)
	who.hotbar.hold(Hotbar.Tool.WRENCH)
	who.hotbar.select(LIST.kinds[0])
	return who


func _check_own() -> void:
	var who: Carrier = _carrier()
	var into: Carrier = Carrier.new(2, 16)
	into.inventory.add(_crate, 5)
	var bytes: PackedByteArray = _packet.own(70_000, [Carrier.Line.NO_ROOM], who)
	_expect(bytes.size() <= 110, "a bag takes %d bytes" % bytes.size())
	var came: ChangePacket.Own = _packet.read_own(bytes, into)
	_expect(came.done == 70_000 - 65_536 and came.lines == [Carrier.Line.NO_ROOM], "number or line")
	for slot: int in 16:
		_expect(into.inventory.item_at(slot) == who.inventory.item_at(slot), "slot %d" % slot)
		_expect(into.inventory.amount_at(slot) == who.inventory.amount_at(slot), "amount %d" % slot)
	for place: int in Hotbar.PLACES:
		_expect(into.hotbar.item_at(place) == who.hotbar.item_at(place), "place %d" % place)
		_expect(into.hotbar.is_locked(place) == who.hotbar.is_locked(place), "lock %d" % place)
	_expect(into.hotbar.order() == who.hotbar.order(), "the order")
	_expect(into.hotbar.selected() == LIST.kinds[0] and into.hotbar.tool() == Hotbar.Tool.WRENCH, "an item that is selected but not in the bar")
	came = _packet.read_own(_packet.own(5, [], null), into)
	_expect(came.done == 5 and into.inventory.total(_potion) == 30, "without a bag")
	_expect(_packet.read_own(_packet.own(5, [], Carrier.new(2, 15)), into) == null, "another number of slots")


func _check_cut_short() -> void:
	var into: Carrier = Carrier.new(2, 16)
	var asks: PackedByteArray = _packet.asks(_place(), 1, _every_ask())
	var changes: PackedByteArray = _packet.changes(_changed())
	var own: PackedByteArray = _packet.own(1, [Carrier.Line.NO_ROOM], _carrier())
	for size: int in asks.size():
		_expect(_packet.read_asks(asks.slice(0, size)) == null, "%d bytes of asks" % size)
	for size: int in changes.size():
		_expect(_packet.read_changes(changes.slice(0, size)) == null, "%d bytes of changes" % size)
	for size: int in own.size():
		_expect(_packet.read_own(own.slice(0, size), into) == null, "%d bytes of a bag" % size)
	for bytes: PackedByteArray in [asks, changes, own]:
		bytes.append(0)
	_expect(_packet.read_asks(asks) == null, "one byte too many asks")
	_expect(_packet.read_changes(changes) == null, "one byte too many changes")
	_expect(_packet.read_own(own, into) == null, "one byte too many of a bag")
	for kind: ItemKind in LIST.kinds:
		_expect(into.inventory.total(kind) == 0, "a wrong message filled the bag")


## Random bytes, and good messages with some bytes changed: nothing stops or prints an error.
func _check_nonsense() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 16
	var into: Carrier = Carrier.new(2, 16)
	var good: Array[PackedByteArray] = [
		_packet.asks(_place(), 1, _every_ask()), _packet.changes(_changed()),
		_packet.own(1, [], _carrier()),
	]
	for step: int in 3000:
		var bytes: PackedByteArray = good[step % 3].duplicate()
		if step % 2 == 0:
			bytes.resize(random.randi_range(0, 200))
			for at: int in bytes.size():
				bytes[at] = random.randi() % 256
		else:
			for change: int in 3:
				bytes[random.randi() % bytes.size()] = random.randi() % 256
		_packet.read_asks(bytes)
		_packet.read_changes(bytes)
		_packet.read_own(bytes, into)
		for slot: int in 16:
			var item: ItemKind = into.inventory.item_at(slot)
			if item != null and into.inventory.amount_at(slot) > item.stack_limit:
				_expect(false, "an impossible stack")


func _check_pieces() -> void:
	# What the list around the bytes takes.
	var around: int = var_to_bytes({"a": PackedByteArray()}).size()
	for size: int in [0, 1, 16_384 - around, 16_385 - around, 50_000]:
		var content: PackedByteArray = PackedByteArray()
		content.resize(size)
		for at: int in size:
			content[at] = at * 7 & 255
		var parts: Array[PackedByteArray] = MapParcel.cut({"a": content}, 16_384)
		var whole: MapParcel = MapParcel.new()
		for piece: PackedByteArray in parts:
			_expect(not whole.is_complete() and whole.content().is_empty(), "complete early")
			_expect(whole.take(piece) and piece.size() <= 16_384 + MapParcel.HEAD_SIZE, "a good piece")
		_expect(whole.is_complete() and whole.content() == {"a": content}, "%d bytes" % size)
		_expect(not whole.take(parts[0]), "one piece too many")
	var pieces: Array[PackedByteArray] = MapParcel.cut({"a": "x".repeat(50)}, 20)
	_expect(pieces.size() > 2, "only %d pieces" % pieces.size())
	_expect(not MapParcel.new().take(pieces[1]), "starts with the second")
	var parcel: MapParcel = MapParcel.new()
	parcel.take(pieces[0])
	_expect(not parcel.take(pieces[0]), "the same twice")
	_expect(not parcel.take(pieces[2]), "one left out")
	_expect(not parcel.take(MapParcel.cut({"a": "y".repeat(50)}, 20)[1]), "of another map")
	_expect(not parcel.take(PackedByteArray()) and not parcel.take(pieces[1].slice(0, 8)), "an empty one")
	pieces[1][12] += 1
	for piece: PackedByteArray in pieces.slice(1):
		parcel.take(piece)
	_expect(parcel.is_complete() and parcel.content().is_empty(), "a damaged map")


## An item of the host's that this device doesn't have.
func _check_unknown_items() -> void:
	var kinds: Array[ItemKind] = LIST.kinds.duplicate()
	kinds[kinds.find(_potion)] = null
	var other: ChangePacket = ChangePacket.new(kinds, MOST)
	_expect(other.read_asks(_packet.asks(_place(), 1, [PlayerAsk.choose(_potion)])) == null, "unknown")
	_expect(other.read_asks(_packet.asks(_place(), 1, [PlayerAsk.choose(_crate)])) != null, "known")
