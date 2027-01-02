class_name MadeUpGroup
extends Node
## Several copies of the full test level in one game, one of them the host, with links between
## them that hold messages back. For checks of playing together. It runs faster than the clock.

const LEVEL: PackedScene = preload("res://world/testplay_full_level.tscn")
const TICK: float = 1.0 / 60.0
const HOST: int = MultiplayerPeer.TARGET_PEER_SERVER
const SQUARE: float = 64.0
const FEET: Vector2 = Vector2(0.0, -8.0)

var copies: Array[Copy] = []
## The most ticks a message takes. Each takes another time, in order on each link.
var most_late: int = 0
## The same for every message, on top of it.
var always_late: int = 0
var put_backs: int = 0
var ticks: int = 0
## Seconds that talking is ahead of the rest, so a check needn't wait out a silence.
var skipped: float = 0.0

var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _messages: Array[Message] = []
var _last_id: int = 1


static func middle(square: Vector2i) -> Vector2:
	return (Vector2(square) + Vector2(0.5, 0.5)) * SQUARE


func _physics_process(_delta: float) -> void:
	ticks += 1
	var index: int = 0
	while index < _messages.size():
		if _messages[index].due <= ticks:
			var message: Message = _messages[index]
			_messages.remove_at(index)
			message.what.call()
		else:
			index += 1
	for copy: Copy in copies:
		if copy.is_loaded():
			copy.player.set_physics_process(false)
			copy.player.tick(TICK, copy.walks, copy.jumps)
			copy.jumps = false


## `speed` times as fast as the clock. Call it before the first copy is made.
func run_fast(speed: int, seed_number: int) -> void:
	_random.seed = seed_number
	process_physics_priority = -100
	# The copies work out how many ticks are between two places from this.
	Engine.physics_ticks_per_second = 60
	set_meta(&"speed", speed)


func host() -> Copy:
	return copies[0]


## The first one hosts.
func add(player_name: String, save_path: String = "") -> Copy:
	var copy: Copy = Copy.new()
	copy.id = HOST if copies.is_empty() else _last_id + 1
	_last_id = copy.id
	copy.session = MadeUpLink.new(self, copy.id, player_name, copies)
	copy.view = SubViewport.new()
	copy.view.world_2d = World2D.new()
	copy.view.size = Vector2i(1152, 648)
	copies.append(copy)
	_swap_session(copy.session)
	# The speed counts only once the level is there.
	_set_speed(1)
	copy.level = LEVEL.instantiate()
	copy.map = copy.level.get_node(^"SharedMap")
	copy.player = copy.level.get_node(^"Sorted/Player")
	copy.hud = copy.level.get_node(^"LevelHud")
	copy.saved = copy.level.get_node(^"SavedLevel")
	copy.others = copy.level.get_node(^"OtherPlayers")
	copy.others.clock = func() -> float: return ticks * TICK
	(copy.hud.get_node(^"SharedTalk") as SharedTalk).clock = func() -> float:
		return ticks * TICK + skipped
	copy.saved.path = save_path
	copy.view.add_child(copy.level)
	add_child(copy.view)
	copy.hud._menu.close()
	_set_speed(get_meta(&"speed", 1))
	_tell_players()
	return copy


## They are gone at once, with everything they sent that hasn't arrived.
func cut_off(copy: Copy) -> void:
	copies.erase(copy)
	for index: int in range(_messages.size() - 1, -1, -1):
		if _messages[index].from == copy.id or _messages[index].to == copy.id:
			_messages.remove_at(index)
	host().session.changes._ready_ids.erase(copy.id)
	_tell_players()
	_close(copy)


func end() -> void:
	while not copies.is_empty():
		_close(copies.pop_back())
	_messages.clear()
	_set_speed(1)


func send(from: int, to: int, what: Callable) -> void:
	var message: Message = Message.new()
	message.from = from
	message.to = to
	message.what = what
	message.due = ticks + always_late + (_random.randi_range(0, most_late) if most_late > 0 else 0)
	for other: Message in _messages:
		if other.from == from and other.to == to:
			message.due = maxi(message.due, other.due)
	_messages.append(message)


func link(id: int) -> MadeUpLink:
	for copy: Copy in copies:
		if copy.id == id:
			return copy.session
	return null


func pass_ticks(count: int) -> void:
	for tick: int in count:
		await get_tree().physics_frame


func all_loaded() -> void:
	for tick: int in 2000:
		if copies.all(func(copy: Copy) -> bool: return copy.is_loaded()):
			# The first places go out, and the last messages arrive.
			await pass_ticks(8 + (most_late + always_late) * 2)
			return
		await get_tree().physics_frame
	push_error("made-up group: a copy never loads")


## Lets everything that is on its way arrive.
func settle() -> void:
	await pass_ticks(20 + (most_late + always_late) * 3)


## Puts someone on `square`, as the host may.
func stand(copy: Copy, square: Vector2i) -> void:
	var place: Vector2 = middle(square) - FEET
	if copy == host():
		copy.player.put_at(place, 0.0)
	else:
		host().others.put(copy.id, place)


func _tell_players() -> void:
	var players: Dictionary[int, String] = {}
	for copy: Copy in copies:
		players[copy.id] = copy.session.own_name()
	for copy: Copy in copies:
		copy.session.take_players(players)


func _close(copy: Copy) -> void:
	copy.view.free()
	copy.session.free()


## The level takes the one that stands there when it is made, and keeps it.
func _swap_session(session: GameSession) -> void:
	var old: Node = get_tree().root.get_node_or_null(^"Session")
	if old != null:
		get_tree().root.remove_child(old)
		if not old is MadeUpLink:
			old.queue_free()
	session.name = "Session"
	get_tree().root.add_child(session)


func _set_speed(speed: int) -> void:
	Engine.physics_ticks_per_second = 60 * speed
	Engine.time_scale = speed


class Message extends RefCounted:
	var from: int
	var to: int
	var due: int
	var what: Callable


class Copy extends RefCounted:
	var id: int
	var session: MadeUpLink
	var view: SubViewport
	var level: Node2D
	var map: SharedMap
	var player: Player
	var hud: LevelHud
	var saved: SavedLevel
	var others: OtherPlayers
	var walks: Vector2 = Vector2.ZERO
	var jumps: bool = false

	func is_loaded() -> bool:
		return not saved.is_loading()

	func press(square: Vector2i) -> void:
		map.block_work.press(MadeUpGroup.middle(square))

	func aim(square: Vector2i) -> void:
		map.block_work.aim(MadeUpGroup.middle(square))

	func release() -> void:
		map.block_work.release()

	func has(square: Vector2i) -> bool:
		return map.block_work.objects.get_cell_source_id(square) != -1

	func total(item: ItemKind) -> int:
		return map.own.inventory.total(item)

	## The blocks, piles and damage, in a form that can be compared.
	func state() -> Dictionary:
		var tiles: Dictionary = {}
		var objects: TileMapLayer = map.block_work.objects
		for cell: Vector2i in objects.get_used_cells():
			tiles[cell] = objects.get_cell_atlas_coords(cell)
		var piles: Dictionary = {}
		for pile: Pile in map.piles.all():
			piles[pile.number] = [
				pile.item.id, pile.amount, pile.box, pile.position, pile.height, pile.height_over,
			]
		return {"tiles": tiles, "piles": piles, "damage": map.block_rules.all_damage().duplicate()}


class MadeUpLink extends GameSession:
	var _own_id: int

	func _init(group: MadeUpGroup, as_id: int, player_name: String, others: Array[Copy]) -> void:
		_own_id = as_id
		_name = player_name
		_code = "K7PM2X"
		_state = State.HOSTING if as_id == HOST else State.VISITING
		for copy: Copy in others:
			_players[copy.id] = copy.session.own_name()
		_players[as_id] = player_name
		moves = LinkedMoves.new(group, as_id)
		changes = LinkedChanges.new(group, as_id)
		talks = LinkedTalks.new(group, as_id)

	func _ready() -> void:
		add_child(moves)
		add_child(changes)
		add_child(talks)

	func _process(_delta: float) -> void:
		pass

	func _exit_tree() -> void:
		pass

	func own_id() -> int:
		return _own_id

	func take_players(now: Dictionary[int, String]) -> void:
		_players = now.duplicate()
		players_changed.emit()

	func give_up() -> void:
		push_error("made-up group: a visitor gives up")


class LinkedMoves extends Moves:
	var _group: MadeUpGroup
	var _id: int

	func _init(group: MadeUpGroup, id: int) -> void:
		_group = group
		_id = id

	func send_place(bytes: PackedByteArray) -> void:
		_group.send(_id, HOST, func() -> void: _group.link(HOST).moves.place_came.emit(_id, bytes))

	func send_all(bytes: PackedByteArray) -> void:
		for copy: Copy in _group.copies:
			if copy.id != HOST:
				_group.send(HOST, copy.id, copy.session.moves.all_came.emit.bind(bytes))

	func send_put_back(id: int, bytes: PackedByteArray) -> void:
		_group.put_backs += 1
		_group.send(HOST, id, _group.link(id).moves.put_back_came.emit.bind(bytes))


class LinkedChanges extends Changes:
	## Bytes sent, by kind.
	var sent: int = 0
	var _group: MadeUpGroup
	var _id: int

	func _init(group: MadeUpGroup, id: int) -> void:
		_group = group
		_id = id

	func _ready() -> void:
		pass

	func send_ready() -> void:
		_group.send(_id, HOST, func() -> void: _group.link(HOST).changes._add_ready(_id))

	func send_asks(bytes: PackedByteArray) -> void:
		sent += bytes.size()
		_group.send(_id, HOST, func() -> void: _group.link(HOST).changes.asks_came.emit(_id, bytes))

	func send_piece(id: int, bytes: PackedByteArray) -> void:
		sent += bytes.size()
		_group.send(HOST, id, _group.link(id).changes.piece_came.emit.bind(bytes))

	func send_changes(id: int, bytes: PackedByteArray) -> void:
		sent += bytes.size()
		_group.send(HOST, id, _group.link(id).changes.changes_came.emit.bind(bytes))

	func send_own(id: int, bytes: PackedByteArray) -> void:
		sent += bytes.size()
		_group.send(HOST, id, _group.link(id).changes.own_came.emit.bind(bytes))


class LinkedTalks extends Talks:
	var sent: int = 0
	var _group: MadeUpGroup
	var _id: int

	func _init(group: MadeUpGroup, id: int) -> void:
		_group = group
		_id = id

	func send_to_host(bytes: PackedByteArray) -> void:
		sent += bytes.size()
		_group.send(_id, HOST, func() -> void: _group.link(HOST).talks.visitor_line_came.emit(_id, bytes))

	func send_to_visitor(id: int, bytes: PackedByteArray) -> void:
		sent += bytes.size()
		if _group.link(id) != null:
			_group.send(HOST, id, _group.link(id).talks.host_line_came.emit.bind(bytes))
