class_name MadeUpSession
extends GameSession
## Says who is here, without a connection, and counts what would be sent. For checks of a
## level while together.

var _own_id: int = HOST
var _counted: CountedMoves = CountedMoves.new()


func _init(as_state: State, count: int) -> void:
	_state = as_state
	_own_id = 2 if as_state == State.VISITING else HOST
	_code = "K7PM2X"
	_counted.visitors = count - 1
	moves = _counted
	changes = CountedChanges.new()
	talks = CountedTalks.new()
	for id: int in range(HOST, count + 1):
		_players[id] = "Player %d" % id


func _ready() -> void:
	add_child(moves)
	add_child(changes)
	add_child(talks)


func _process(_delta: float) -> void:
	pass


func _exit_tree() -> void:
	pass


## Takes the place of the real one. Not while the tree sets up its nodes, and before the level
## is there: a level asks for the session when it is ready.
func stand_in(tree: SceneTree) -> void:
	var old: Node = tree.root.get_node(^"Session")
	tree.root.remove_child(old)
	old.queue_free()
	name = "Session"
	tree.root.add_child(self)


func own_id() -> int:
	return _own_id


func sent_bytes() -> int:
	return _counted.bytes_sent


func put_backs() -> int:
	return _counted.put_backs


class CountedMoves extends Moves:
	var visitors: int = 0
	var bytes_sent: int = 0
	var put_backs: int = 0

	func send_place(bytes: PackedByteArray) -> void:
		bytes_sent += bytes.size()

	func send_all(bytes: PackedByteArray) -> void:
		bytes_sent += bytes.size() * visitors

	func send_put_back(_id: int, _bytes: PackedByteArray) -> void:
		put_backs += 1


## Nobody answers.
class CountedChanges extends Changes:
	var asks: int = 0
	var bytes_sent: int = 0

	func _ready() -> void:
		pass

	func send_ready() -> void:
		pass

	func send_asks(_bytes: PackedByteArray) -> void:
		asks += 1

	func send_piece(_id: int, bytes: PackedByteArray) -> void:
		bytes_sent += bytes.size()

	func send_changes(_id: int, bytes: PackedByteArray) -> void:
		bytes_sent += bytes.size()

	func send_own(_id: int, bytes: PackedByteArray) -> void:
		bytes_sent += bytes.size()


class CountedTalks extends Talks:
	var to_host: Array[PackedByteArray] = []
	var bytes_sent: int = 0

	func send_to_host(bytes: PackedByteArray) -> void:
		to_host.append(bytes)
		bytes_sent += bytes.size()

	func send_to_visitor(_id: int, bytes: PackedByteArray) -> void:
		bytes_sent += bytes.size()
