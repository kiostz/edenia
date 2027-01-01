class_name VisitorShare
extends RefCounted
## The visitor's side of a shared map: sends what this device's player asks for, shows at once
## what can be shown, and takes over what the host says. `SharedMap` makes one while this
## device visits.

## The host's map is here, to be put back. Call `go_on()` once that is done.
signal map_came(data: SaveData)

var _map: SharedMap
var _session: GameSession
var _others: OtherPlayers
var _parcel: MapParcel = MapParcel.new()
## Null until the host's list of items came with the map.
var _packet: ChangePacket
var _pile_numbers: PackedInt32Array = PackedInt32Array()
var _is_loaded: bool = false
## What came while the map was being put back, in order.
var _later: Array[Callable] = []
## Asks that wait for the next place to go out with, and the number of the first.
var _asks: Array[PlayerAsk] = []
var _last_number: int = 0
## Asks by number that the host hasn't answered yet and that show on this device.
var _unanswered: Dictionary[int, PlayerAsk] = {}
var _done: int = 0
## The bag as the host has it, and the same with the unanswered asks done.
var _known: Carrier
var _shown: Carrier


func _init(map: SharedMap, session: GameSession, others: OtherPlayers) -> void:
	_map = map
	_session = session
	_others = others
	_known = Carrier.new(map.own.number, map.own.inventory.size())
	_shown = Carrier.new(map.own.number, map.own.inventory.size())
	session.changes.piece_came.connect(_on_piece_came)
	session.changes.changes_came.connect(_on_changes_came)
	session.changes.own_came.connect(_on_own_came)
	others.place_sent.connect(_on_place_sent)
	session.changes.send_ready()


## Call it when the level closes.
func end() -> void:
	_session.changes.piece_came.disconnect(_on_piece_came)
	_session.changes.changes_came.disconnect(_on_changes_came)
	_session.changes.own_came.disconnect(_on_own_came)
	_others.place_sent.disconnect(_on_place_sent)


func ask(wanted: PlayerAsk) -> void:
	_last_number += 1
	_asks.append(wanted)
	if wanted.is_for_bag():
		_map.own.do(wanted)
	if wanted.is_for_bag() or wanted.kind == PlayerAsk.Kind.PLACE:
		_unanswered[_last_number] = wanted


## The map is put back: takes over what changed since.
func go_on() -> void:
	_map.piles.number_anew(_pile_numbers)
	_is_loaded = true
	for message: Callable in _later:
		message.call()
	_later.clear()


func _on_place_sent(place: PackedByteArray) -> void:
	if _asks.is_empty() or _packet == null:
		return
	var now: Array[PlayerAsk] = _asks.slice(0, GameSession.TUNING.most_asks)
	_session.changes.send_asks(_packet.asks(place, _last_number - _asks.size() + 1, now))
	_asks = _asks.slice(now.size())


func _on_piece_came(piece: PackedByteArray) -> void:
	if not _parcel.take(piece):
		_session.give_up()
		return
	if not _parcel.is_complete():
		return
	var content: Dictionary = _parcel.content()
	var items: Variant = content.get("items")
	_packet = ChangePacket.new(SavedBag.kinds_in(items, _map.catalog), GameSession.TUNING.most_asks)
	_pile_numbers = SavedBag.numbers_in(content.get("piles"))
	var data: SaveData = SaveData.from_plain(content.get("map"), _map.catalog)
	if data.pile_count() == _pile_numbers.size():
		map_came.emit(data)
	else:
		_session.give_up()


func _on_changes_came(bytes: PackedByteArray) -> void:
	if not _is_loaded:
		_later.append(_on_changes_came.bind(bytes))
		return
	var what: ChangePacket.Changed = _packet.read_changes(bytes)
	if what == null:
		return
	for hit: ChangePacket.Hit in what.hits:
		_map.block_rules.take_over_hit(hit.square, hit.number, hit.is_last)
	for square: Vector2i in what.squares:
		_map.block_rules.take_over(square, what.squares[square])
	for pile: ChangePacket.LyingPile in what.piles:
		if pile.item == null:
			_map.piles.forget(pile.number)
			continue
		_map.piles.take_over(pile.number, pile.item, pile.amount, pile.at, pile.lies)
		if pile.from.is_finite() and _map.piles.numbered(pile.number) != null:
			_map.piles.fly(_map.piles.numbered(pile.number), pile.from)
	for square: Vector2i in what.damage:
		_map.block_rules.take_over_damage(square, what.damage[square])


func _on_own_came(bytes: PackedByteArray) -> void:
	if not _is_loaded:
		_later.append(_on_own_came.bind(bytes))
		return
	var own: ChangePacket.Own = _packet.read_own(bytes, _known)
	if own == null:
		return
	_done += wrapi(own.done - _done, -(ChangePacket.NUMBERS >> 1), ChangePacket.NUMBERS >> 1)
	_shown.take_over(_known)
	for number: int in _unanswered.keys():
		var wanted: PlayerAsk = _unanswered[number]
		if number <= _done:
			_unanswered.erase(number)
			if wanted.kind == PlayerAsk.Kind.PLACE:
				_map.block_work.end_promise(wanted.square)
		elif wanted.is_for_bag():
			_shown.do(wanted)
	_map.own.take_over(_shown)
	for line: Carrier.Line in own.lines:
		_map.own.tell(line)
