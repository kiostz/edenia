extends Node2D
## Load test of building together on the full test level. Made-up players walk, hit four times a
## second, place and drop, through the real packets and rules; only the network between is left
## out. `--count` is everybody on the map, `--squares` how many squares differ from the map as
## it was made, `--side` is host or visitor. Prints the time per frame, the longest frame while
## someone joins, and the bytes sent for the map and the bags. Run it in a real window with
## `--disable-vsync --fixed-fps 60`.

enum Phase { JOINING, WARMING_UP, MEASURING }

const LEVEL: PackedScene = preload("res://world/testplay_full_level.tscn")
const LIST: ItemCatalog = preload("res://items/item_catalog.tres")
const WARMUP_FRAMES: int = 300
const MEASURED_FRAMES: int = 900
## Everyone is let in, one after the other, and has the whole map.
const JOIN_FRAMES: int = 300
const WIDTH: int = 72
## Everyone walks in the middle one of these rows; no blocks are put there.
const FREE_ROWS: Array[int] = [7, 8, 9]
const WALK_START: Vector2 = Vector2(700.0, 552.0)
const WALK_LENGTH: float = 500.0
const BLOCK_ROW: int = 10
const SECOND: int = 60

var _count: int = 16
var _squares: int = 1440
var _is_host: bool = true
var _phase: Phase = Phase.JOINING
var _session: MadeUpSession
var _changes: MadeUpSession.CountedChanges
var _map: SharedMap
var _saved: SavedLevel
var _packet: ChangePacket
var _walkers: Array[Walker] = []
var _pieces: Array[PackedByteArray] = []
var _crate: BlockKind = LIST.find(&"crate") as BlockKind
var _potion: ItemKind = LIST.find(&"potion")
var _ticks: int = 0
var _number: int = 0
var _asked: int = 0
var _frame: int = 0
var _last_usec: int = 0
var _frame_ms: PackedFloat64Array = PackedFloat64Array()
var _join_ms: PackedFloat64Array = PackedFloat64Array()
var _join_ticks: int = 0
var _map_bytes: int = 0
var _bytes_before: int = 0


func _ready() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--count="):
			_count = argument.trim_prefix("--count=").to_int()
		elif argument.begins_with("--squares="):
			_squares = argument.trim_prefix("--squares=").to_int()
		elif argument.begins_with("--side="):
			_is_host = argument == "--side=host"
	_packet = ChangePacket.new(LIST.kinds, GameSession.TUNING.most_asks)
	set_process(false)
	set_physics_process(false)
	_start.call_deferred()


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	var took: float = (now - _last_usec) / 1000.0
	_last_usec = now
	_frame += 1
	match _phase:
		Phase.JOINING:
			if _frame > 1:
				_join_ms.append(took)
			if (_frame >= JOIN_FRAMES and _is_host) or (_frame > 1 and not _is_host and not _saved.is_loading()):
				_join_ticks = _ticks
				_map_bytes = _changes.bytes_sent
				_next(Phase.WARMING_UP)
		Phase.WARMING_UP:
			if _frame == WARMUP_FRAMES:
				_bytes_before = _changes.bytes_sent
				_next(Phase.MEASURING)
		Phase.MEASURING:
			_frame_ms.append(took)
			if _frame_ms.size() == MEASURED_FRAMES:
				_report()
				set_process(false)
				set_physics_process(false)
				_close.call_deferred()


func _physics_process(delta: float) -> void:
	_ticks += 1
	for walker: Walker in _walkers:
		walker.tick(delta)
	if _ticks % 3 == 0:
		_number = (_number + 1) % MovePacket.NUMBERS
		if _is_host:
			_send_places()
		else:
			_send_all_places()
			if not _pieces.is_empty():
				_changes.piece_came.emit(_pieces.pop_front())
	if not _is_host and _pieces.is_empty():
		_changes_from_host()


## The level asks for the session when it is ready, so the made-up one comes first.
func _start() -> void:
	var state: GameSession.State = GameSession.State.HOSTING if _is_host else GameSession.State.VISITING
	_session = MadeUpSession.new(state, _count)
	_session.stand_in(get_tree())
	_changes = _session.changes as MadeUpSession.CountedChanges
	var level: Node2D = LEVEL.instantiate()
	var player: Player = level.get_node(^"Sorted/Player")
	player.position = WALK_START
	_map = level.get_node(^"SharedMap")
	_saved = level.get_node(^"SavedLevel")
	# The game's time: with `--fixed-fps` it runs faster than the clock.
	(level.get_node(^"OtherPlayers") as OtherPlayers).clock = func() -> float:
		return Engine.get_physics_frames() / float(Engine.physics_ticks_per_second)
	add_child(level)
	(level.get_node(^"LevelHud/GameMenu") as GameMenu).close()
	for id: int in _session.players():
		if id != _session.own_id():
			_walkers.append(Walker.new(id, _walkers.size()))
	if _is_host:
		for square: Vector2i in _changed():
			if _map.block_rules.block_at(square) == null:
				_map.block_rules.put(_crate, square)
		# Building this map isn't what is measured.
		for frame: int in SECOND:
			await get_tree().physics_frame
		for walker: Walker in _walkers:
			_changes._add_ready(walker.id)
	else:
		_cut_map()
	set_process(true)
	set_physics_process(true)


func _changed() -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	var index: int = 0
	while found.size() < _squares:
		@warning_ignore("integer_division")
		var square: Vector2i = Vector2i(index % WIDTH, index / WIDTH)
		if not square.y in FREE_ROWS:
			found.append(square)
		index += 1
	return found


func _cut_map() -> void:
	var data: SaveData = SaveData.new()
	for square: Vector2i in _changed():
		data.add_square(square, _crate)
	var ids: PackedStringArray = PackedStringArray()
	for kind: ItemKind in LIST.kinds:
		ids.append(String(kind.id))
	_pieces = MapParcel.cut(
		{"items": ids, "piles": PackedInt32Array(), "map": data.to_plain()}, GameSession.TUNING.map_piece
	)
	for piece: PackedByteArray in _pieces:
		_changes.bytes_sent += piece.size()


func _next(phase: Phase) -> void:
	_phase = phase
	_frame = 0
	if _is_host and phase == Phase.WARMING_UP:
		for walker: Walker in _walkers:
			var bag: Inventory = _map._host._guests[walker.id].carrier.inventory
			bag.add(_crate, 100)
			bag.add(_potion, 100)
			(_map.other_players as OtherPlayers).put(walker.id, walker.pose.place)
			walker.round_number = _map.other_players._others[walker.id].round_number


func _send_places() -> void:
	for walker: Walker in _walkers:
		var place: PackedByteArray = MovePacket.visitor(walker.round_number, _number, walker.pose)
		_session.moves.place_came.emit(walker.id, place)
		var ask: PlayerAsk = _next_ask(walker) if _phase != Phase.JOINING else null
		if ask != null:
			walker.asked += 1
			_asked += 1
			_changes.asks_came.emit(walker.id, _packet.asks(place, walker.asked, [ask]))


## In the first second four hits, in the next a block on the same square, and a potion dropped.
func _next_ask(walker: Walker) -> PlayerAsk:
	var step: int = (_ticks + walker.index * 7) % (SECOND * 2)
	step -= step % 3
	if step == 0:
		walker.square = Vector2i(floori(walker.pose.place.x / 64.0), BLOCK_ROW)
	match step:
		0, 15, 30, 45:
			return PlayerAsk.hit(walker.square)
		60:
			return PlayerAsk.place(_crate, walker.square)
		90:
			return PlayerAsk.drop(_potion, 1)
	return null


func _send_all_places() -> void:
	# A visitor drops packets with more players than a map can have, so more come in parts.
	var most: int = GameSession.TUNING.most_players
	for first: int in range(0, _walkers.size(), most):
		var part: Array[Walker] = _walkers.slice(first, first + most)
		var bytes: PackedByteArray = MovePacket.all(_number, part.size())
		for index: int in part.size():
			MovePacket.put_player(bytes, index, part[index].id, part[index].pose)
		_session.moves.all_came.emit(bytes)


## What a host would say about the same players.
func _changes_from_host() -> void:
	var what: ChangePacket.Changed = ChangePacket.Changed.new()
	for walker: Walker in _walkers:
		var ask: PlayerAsk = _next_ask(walker) if _ticks % 3 == 0 else null
		if ask == null:
			continue
		_asked += 1
		match ask.kind:
			PlayerAsk.Kind.HIT:
				walker.hits = (walker.hits + 1) % 4
				what.hits.append(ChangePacket.Hit.new(ask.square, walker.id, walker.hits == 0))
				what.damage[ask.square] = walker.hits
				if walker.hits == 0:
					what.squares[ask.square] = null
					what.piles.append(_pile(walker, _crate))
			PlayerAsk.Kind.PLACE:
				what.squares[ask.square] = _crate
			PlayerAsk.Kind.DROP:
				what.piles.append(_pile(walker, _potion))
	if not what.is_empty():
		_changes.changes_came.emit(_packet.changes(what))


func _pile(walker: Walker, item: ItemKind) -> ChangePacket.LyingPile:
	var pile: ChangePacket.LyingPile = ChangePacket.LyingPile.new()
	pile.number = walker.id * 2 + (1 if item == _potion else 0)
	pile.item = item
	pile.amount = 1 + _ticks % 90
	pile.at = (Vector2(walker.square) + Vector2(0.5, 0.5 if item == _crate else -1.0)) * 64.0
	return pile


## Sounds that still play when the game quits are reported as left over.
func _close() -> void:
	_map.owner.free()
	for frame: int in SECOND:
		await get_tree().process_frame
	get_tree().quit()


func _report() -> void:
	_frame_ms.sort()
	_join_ms.sort()
	var seconds: float = MEASURED_FRAMES / 60.0
	if _is_host and _map.piles.all().size() < 5:
		push_error("load: only %d piles, so hardly anything was done" % _map.piles.all().size())
	if _session.put_backs() > _count * 3:
		push_error("load: %d steps were put back" % _session.put_backs())
	print("load: count=%d squares=%d side=%s frame_ms median=%.2f p95=%.2f longest=%.2f joining_longest_ms=%.1f joining_seconds=%.2f map_bytes=%d sent_bytes_per_second=%d asks=%d memory_mb=%.1f" % [
		_count, _squares, "host" if _is_host else "visitor",
		_frame_ms[floori(MEASURED_FRAMES * 0.5)], _frame_ms[floori(MEASURED_FRAMES * 0.95)], _frame_ms[-1],
		_join_ms[-1], _join_ticks / 60.0, _map_bytes,
		roundi((_changes.bytes_sent - _bytes_before) / seconds), _asked,
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
	])


## Walks to and fro along the free row.
class Walker extends RefCounted:
	var id: int
	var index: int
	var pose: MovePose = MovePose.new()
	var round_number: int = 0
	var square: Vector2i = Vector2i.ZERO
	var asked: int = 0
	var hits: int = 0

	func _init(own_id: int, at: int) -> void:
		id = own_id
		index = at
		pose.place = WALK_START + Vector2((at * 37) % int(WALK_LENGTH), 0.0)

	func tick(delta: float) -> void:
		if pose.place.x >= WALK_START.x + WALK_LENGTH:
			pose.direction = 4
		elif pose.place.x <= WALK_START.x:
			pose.direction = 0
		pose.is_moving = true
		pose.place.x += 120.0 * delta * (1.0 if pose.direction == 0 else -1.0)
