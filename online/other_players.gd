class_name OtherPlayers
extends Node
## The other players in a level: draws them, and sends where this device's player is. On the
## host it also checks every step of the visitors. Stand it in the level below its player.

## On a visitor's device: the own place went out.
signal place_sent(bytes: PackedByteArray)
## On the host: someone is about to be put back.
signal putting_back

const OTHER_PLAYER: PackedScene = preload("res://online/other_player.tscn")
const TUNING: OnlineTuning = preload("res://online/online_tuning.tres")
const ROUNDS: int = 256
## Places of one visitor that may wait for the next physics tick.
const MOST_WAITING: int = 40

@export var player: Player
## Sorts the players with the objects.
@export var sorted: Node2D

## This device's time in seconds. Checks that run faster than it set their own.
var clock: Callable = func() -> float: return Time.get_ticks_usec() / 1000000.0

var _others: Dictionary[int, Other] = {}
## The pose of this device's player, as it is sent.
var _own: MovePose = MovePose.new()
var _pose: MovePose = MovePose.new()
var _number: int = 0
var _round: int = 0
var _ticks: int = 0
## Physics ticks between two places.
@warning_ignore("integer_division")
var _ticks_apart: int = Engine.physics_ticks_per_second / TUNING.places_per_second
var _start: MovePose = MovePose.new()
var _top_margin: float = 0.0

@onready var _session: GameSession = get_node(^"/root/Session")


func _ready() -> void:
	set_process(_session.is_together())
	set_physics_process(_session.is_together())
	if not _session.is_together():
		return
	_start.place = player.position
	_session.players_changed.connect(_update_players)
	_session.moves.place_came.connect(_on_place_came)
	_session.moves.all_came.connect(_on_all_came)
	_session.moves.put_back_came.connect(_on_put_back_came)
	_update_players()


func _process(_delta: float) -> void:
	var now: float = clock.call()
	for id: int in _others:
		var other: Other = _others[id]
		if other.late.read(now, _pose):
			other.figure.show_pose(_pose)
			other.figure.show()


func _physics_process(_delta: float) -> void:
	if not _session.is_together():
		return
	if _session.is_host():
		for id: int in _others:
			_judge_waiting(id, _others[id])
	_ticks += 1
	if _ticks < _ticks_apart:
		return
	_ticks = 0
	_number = (_number + 1) % MovePacket.NUMBERS
	_read_own()
	if _session.is_host():
		_send_all()
	else:
		var bytes: PackedByteArray = MovePacket.visitor(_round, _number, _own)
		_session.moves.send_place(bytes)
		place_sent.emit(bytes)


## Where everyone starts.
func start_place() -> Vector2:
	return _start.place


func say(id: int, text: String) -> void:
	if _others.has(id) and _others[id].figure.is_node_ready():
		_others[id].figure.say(text)


func hush(id: int) -> void:
	if _others.has(id) and _others[id].figure.is_node_ready():
		_others[id].figure.hush()


## Keeps everyone's bubble below a strip of `margin` pixels at the top of the view.
func set_bubble_top_margin(margin: float) -> void:
	_top_margin = margin
	for id: int in _others:
		if _others[id].figure.is_node_ready():
			_others[id].figure.set_bubble_top_margin(margin)


## On the host: the last good place of a visitor. Null if they aren't here.
func pose_of(id: int) -> MovePose:
	return _others[id].check.last if _others.has(id) else null


## On the host: a place that came with something else. It counts at once.
func take_place(id: int, bytes: PackedByteArray) -> void:
	if _others.has(id):
		_on_place_came(id, bytes)
		_judge_waiting(id, _others[id])


## On the host: puts a visitor somewhere else.
func put(id: int, place: Vector2) -> void:
	if not _others.has(id):
		return
	_pose.copy(_start)
	_pose.place = place
	_others[id].check.start(_pose)
	_put_back(id, _others[id])


## On the host: a block was broken.
func block_gone() -> void:
	for id: int in _others:
		_others[id].check.block_gone()


## On the host: a block was placed, standing on `base`.
func block_came(base: Rect2, height: float) -> void:
	for id: int in _others:
		_others[id].check.block_came(base, height)


func _read_own() -> void:
	_own.place = player.position
	_own.feet = player.feet_height()
	_own.surface = player.surface_height()
	_own.direction = player.direction()
	_own.is_moving = player.is_moving()
	_own.state = player.motion.state


func _update_players() -> void:
	var players: Dictionary[int, String] = _session.players()
	var own_id: int = _session.own_id()
	player.show_name(players.get(own_id, ""))
	for id: int in _others.keys():
		if not players.has(id):
			_others[id].figure.queue_free()
			_others.erase(id)
	for id: int in players:
		if id != own_id and not _others.has(id):
			_add(id, players[id])


func _add(id: int, player_name: String) -> void:
	var other: Other = Other.new()
	other.late = LatePlaces.new(TUNING)
	other.figure = OTHER_PLAYER.instantiate()
	other.figure.hide()
	sorted.add_child.call_deferred(other.figure)
	other.figure.ready.connect(_on_figure_ready.bind(other.figure, player_name))
	if _session.is_host():
		other.check = StepCheck.new(
			TUNING, player.tuning, player.get_world_2d().direct_space_state, [player.get_rid()]
		)
		other.check.start(_start)
	_others[id] = other


func _on_figure_ready(figure: OtherPlayer, player_name: String) -> void:
	figure.show_name(player_name)
	figure.set_bubble_top_margin(_top_margin)


# On the host


func _on_place_came(id: int, bytes: PackedByteArray) -> void:
	if _others.has(id) and MovePacket.is_visitor(bytes):
		if _others[id].waiting.size() < MOST_WAITING:
			_others[id].waiting.append(bytes)


func _judge_waiting(id: int, other: Other) -> void:
	var now: float = clock.call()
	for bytes: PackedByteArray in other.waiting:
		if MovePacket.round_of(bytes) != other.round_number or not MovePacket.read_visitor(bytes, _pose):
			continue
		var number: int = MovePacket.number_of_visitor(bytes)
		var steps: int = 1 if not other.is_known else MovePacket.steps_after(number, other.number)
		if steps <= 0:
			continue
		var elapsed: float = now - other.judged_at if other.is_known else 0.0
		other.is_known = true
		other.number = number
		other.judged_at = now
		if other.check.judge(_pose, elapsed, steps / float(TUNING.places_per_second)):
			other.late.add(number, _pose, now)
		else:
			other.check.start(other.check.last)
			_put_back(id, other)
	other.waiting.clear()


func _put_back(id: int, other: Other) -> void:
	putting_back.emit()
	other.round_number = (other.round_number + 1) % ROUNDS
	_session.moves.send_put_back(id, MovePacket.put_back(other.round_number, other.check.last))


func _send_all() -> void:
	var bytes: PackedByteArray = MovePacket.all(_number, _others.size() + 1)
	MovePacket.put_player(bytes, 0, _session.own_id(), _own)
	var index: int = 1
	for id: int in _others:
		MovePacket.put_player(bytes, index, id, _others[id].check.last)
		index += 1
	_session.moves.send_all(bytes)


# On a visitor's device


func _on_all_came(bytes: PackedByteArray) -> void:
	var count: int = MovePacket.count_in(bytes)
	if count > TUNING.most_players:
		return
	var now: float = clock.call()
	for index: int in count:
		var id: int = MovePacket.id_at(bytes, index)
		if _others.has(id) and MovePacket.read_player(bytes, index, _pose):
			_others[id].late.add(MovePacket.number_of_all(bytes), _pose, now)


func _on_put_back_came(bytes: PackedByteArray) -> void:
	if MovePacket.read_put_back(bytes, _pose):
		_round = MovePacket.round_of(bytes)
		player.put_at(_pose.place, _pose.feet)


class Other extends RefCounted:
	var figure: OtherPlayer
	var late: LatePlaces
	# The rest is for the host.
	var check: StepCheck
	var waiting: Array[PackedByteArray] = []
	var round_number: int = 0
	var number: int = 0
	var judged_at: float = 0.0
	var is_known: bool = false
