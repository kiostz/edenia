class_name HostShare
extends RefCounted
## The host's side of a shared map: does what visitors ask for by the same rules as for the
## host, tells everyone what changed, and brings newcomers up to date. `SharedMap` makes one
## while this device hosts.

## Visitors' bags that wait to be saved changed.
signal changed
## Someone left. Their bag is with the others that wait.
signal guest_left

## Messages of one visitor that may wait for the next tick, and that are looked at in one.
const MOST_WAITING: int = 200
const MOST_IN_TICK: int = 8

var _map: SharedMap
var _session: GameSession
var _others: OtherPlayers
var _packet: ChangePacket
var _guests: Dictionary[int, Guest] = {}
## The squares that NPCs stand on.
var _taken: Array[Vector2i] = []
## What changed since the last tick.
var _hits: Array[ChangePacket.Hit] = []
var _squares: Dictionary[Vector2i, bool] = {}
var _damage: Dictionary[Vector2i, bool] = {}
var _piles: Dictionary[int, bool] = {}
var _flights: Dictionary[int, Vector2] = {}
var _ticks: int = 0
## Physics ticks between two pieces of a map.
@warning_ignore("integer_division")
var _ticks_apart: int = Engine.physics_ticks_per_second / GameSession.TUNING.places_per_second


func _init(map: SharedMap, session: GameSession, others: OtherPlayers) -> void:
	_map = map
	_session = session
	_others = others
	_packet = ChangePacket.new(map.catalog.kinds, session.TUNING.most_asks)
	map.block_rules.square_changed.connect(_on_square_changed)
	map.block_rules.block_hit.connect(_on_block_hit)
	map.block_rules.damage_changed.connect(func(square: Vector2i) -> void: _damage[square] = true)
	map.piles.changed.connect(func(number: int) -> void: _piles[number] = true)
	map.piles.flew.connect(func(number: int, from: Vector2) -> void: _flights[number] = from)
	others.putting_back.connect(_tell_changes)
	session.players_changed.connect(_on_players_changed)
	session.changes.asks_came.connect(_on_asks_came)


## Nobody starts on one of these.
func set_taken(squares: Array[Vector2i]) -> void:
	_taken = squares


## Call it when the level closes.
func end() -> void:
	_others.putting_back.disconnect(_tell_changes)
	_session.players_changed.disconnect(_on_players_changed)
	_session.changes.asks_came.disconnect(_on_asks_came)


## Keeps the bags of everyone here with the others.
func keep_bags() -> void:
	for id: int in _guests:
		_keep_bag(_guests[id])


## Before the rules go on: what visitors asked for, and what they pick up.
func take_in() -> void:
	for id: int in _guests:
		var guest: Guest = _guests[id]
		if not guest.is_ready:
			continue
		for index: int in mini(guest.asked.size(), MOST_IN_TICK):
			_take_asks(guest, guest.asked.pop_front())
		_follow(guest)
		_map.pile_rules.pick_up(guest.carrier)


## After the rules: what changed goes out.
func send_out() -> void:
	_tell_changes()
	_ticks += 1
	if _ticks >= _ticks_apart:
		_ticks = 0
		for id: int in _session.changes.ready_ids():
			if not _guests.has(id) and _session.players().has(id):
				_begin(id)
				# One at a time: each needs the whole map written out.
				break
		for id: int in _guests:
			if not _guests[id].is_ready:
				_send_piece(_guests[id])
	for id: int in _guests:
		if _guests[id].is_ready and _guests[id].has_news:
			_tell_own(_guests[id])


func _take_asks(guest: Guest, bytes: PackedByteArray) -> void:
	var asks: ChangePacket.Asks = _packet.read_asks(bytes)
	if asks == null:
		return
	_others.take_place(guest.carrier.number, asks.place)
	_follow(guest)
	for index: int in asks.list.size():
		var number: int = (asks.first + index) % ChangePacket.NUMBERS
		if wrapi(number - guest.done, -(ChangePacket.NUMBERS >> 1), ChangePacket.NUMBERS >> 1) <= 0:
			continue
		guest.done = number
		guest.has_news = true
		var wanted: PlayerAsk = asks.list[index]
		if wanted.kind == PlayerAsk.Kind.HIT:
			_map.block_rules.hit_when_due(guest.carrier, wanted.square)
		else:
			_map.do_for(guest.carrier, wanted)


## The rules know a visitor where the last good step brought them.
func _follow(guest: Guest) -> void:
	var pose: MovePose = _others.pose_of(guest.carrier.number)
	if pose != null:
		guest.carrier.stance.put(
			pose.place + StepCheck.BODY_AT, pose.feet, pose.state == JumpMotion.State.AIR, pose.direction
		)


func _tell_changes() -> void:
	if _hits.is_empty() and _squares.is_empty() and _piles.is_empty() and _damage.is_empty():
		return
	if not _guests.is_empty():
		var bytes: PackedByteArray = _packet.changes(_what_changed())
		for id: int in _guests:
			if _guests[id].is_ready:
				_session.changes.send_changes(id, bytes)
			else:
				_guests[id].later.append(bytes)
	_hits.clear()
	_squares.clear()
	_damage.clear()
	_piles.clear()
	_flights.clear()


func _what_changed() -> ChangePacket.Changed:
	var what: ChangePacket.Changed = ChangePacket.Changed.new()
	what.hits = _hits
	for square: Vector2i in _squares:
		what.squares[square] = _map.block_rules.block_at(square)
	for number: int in _piles:
		var lying: ChangePacket.LyingPile = ChangePacket.LyingPile.new()
		var pile: Pile = _map.piles.numbered(number)
		lying.number = number
		if pile != null:
			lying.item = pile.item
			lying.amount = pile.amount
			lying.at = pile.box.get_center()
			lying.lies = _map.piles.lies_of(pile)
			lying.from = _flights.get(number, Vector2.INF)
		what.piles.append(lying)
	for square: Vector2i in _damage:
		what.damage[square] = _map.block_rules.damage(square)
	return what


func _tell_own(guest: Guest) -> void:
	_session.changes.send_own(
		guest.carrier.number, _packet.own(guest.done, guest.lines, guest.carrier if guest.is_bag_new else null)
	)
	guest.lines.clear()
	guest.is_bag_new = false
	guest.has_news = false


# Coming and going


## The map as it is now goes to them in pieces; what changes meanwhile waits behind it.
func _begin(id: int) -> void:
	var guest: Guest = Guest.new()
	guest.bag_name = _session.players()[id].to_lower()
	guest.carrier = Carrier.new(id, _map.own.inventory.size())
	if _map.bags.has(guest.bag_name):
		SavedLevel.fill(guest.carrier, _map.bags[guest.bag_name])
	var start: Vector2 = _others.start_place() + StepCheck.BODY_AT
	_others.put(id, _map.block_rules.free_place_near(start, PlayerStance.RADIUS, _taken) - StepCheck.BODY_AT)
	_follow(guest)
	_map.pile_rules.wait_under(guest.carrier)
	_map.block_rules.carriers.append(guest.carrier)
	guest.carrier.told.connect(guest.on_told)
	guest.carrier.inventory.slot_changed.connect(_on_bag_changed.bind(id).unbind(1))
	guest.carrier.hotbar.changed.connect(_on_bag_changed.bind(id))
	guest.carrier.hotbar.selected_changed.connect(_on_bag_changed.bind(id))
	var numbers: PackedInt32Array = PackedInt32Array()
	for pile: Pile in _map.piles.all():
		numbers.append(pile.number)
	var ids: PackedStringArray = PackedStringArray()
	for kind: ItemKind in _map.catalog.kinds:
		ids.append(String(kind.id))
	guest.pieces = MapParcel.cut(
		{"items": ids, "piles": numbers, "map": SavedLevel.map_now(_map).to_plain()},
		GameSession.TUNING.map_piece
	)
	var what: ChangePacket.Changed = ChangePacket.Changed.new()
	what.damage = _map.block_rules.all_damage()
	guest.later.append(_packet.changes(what))
	_guests[id] = guest


func _send_piece(guest: Guest) -> void:
	_session.changes.send_piece(guest.carrier.number, guest.pieces.pop_front())
	if not guest.pieces.is_empty():
		return
	for bytes: PackedByteArray in guest.later:
		_session.changes.send_changes(guest.carrier.number, bytes)
	guest.later.clear()
	# What was dropped on them meanwhile.
	_map.pile_rules.wait_under(guest.carrier)
	_tell_own(guest)
	guest.is_ready = true


func _keep_bag(guest: Guest) -> void:
	_map.bags[guest.bag_name] = SavedLevel.bag_of(guest.carrier)


func _on_players_changed() -> void:
	for id: int in _guests.keys():
		if not _session.players().has(id):
			var guest: Guest = _guests[id]
			_keep_bag(guest)
			_map.block_rules.carriers.erase(guest.carrier)
			_map.block_rules.forget_player(id)
			_guests.erase(id)
			guest_left.emit()


func _on_asks_came(id: int, bytes: PackedByteArray) -> void:
	if _guests.has(id) and _guests[id].is_ready and _guests[id].asked.size() < MOST_WAITING:
		_guests[id].asked.append(bytes)


func _on_bag_changed(id: int) -> void:
	_guests[id].is_bag_new = true
	_guests[id].has_news = true
	changed.emit()


func _on_square_changed(square: Vector2i) -> void:
	_squares[square] = true
	var block: BlockKind = _map.block_rules.block_at(square)
	if block == null:
		_others.block_gone()
	else:
		_others.block_came(
			_map.block_rules.squares.base_at(square, block.tile), _map.block_rules.squares.height_of(square)
		)


func _on_block_hit(square: Vector2i, number: int, is_last: bool) -> void:
	_hits.append(ChangePacket.Hit.new(square, number, is_last))


class Guest extends RefCounted:
	var carrier: Carrier
	## Their name in the save.
	var bag_name: String = ""
	## The whole map went out. Before that they can't do anything.
	var is_ready: bool = false
	var pieces: Array[PackedByteArray] = []
	var later: Array[PackedByteArray] = []
	var asked: Array[PackedByteArray] = []
	## Number of the last ask that is done.
	var done: int = 0
	var lines: Array[Carrier.Line] = []
	var is_bag_new: bool = true
	var has_news: bool = true

	func on_told(line: Carrier.Line) -> void:
		lines.append(line)
		has_news = true
