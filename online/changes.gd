class_name Changes
extends Node
## Sends what players ask for and what changed on the map, and gives on what comes: bytes
## only. A child of the session, so that its path is the same on every device. What they mean
## is for `ChangePacket` and `MapParcel`.

## On the host: a visitor's level is ready for the map.
signal ready_came(id: int)
## On the host.
signal asks_came(id: int, bytes: PackedByteArray)
## On a visitor's device, always in the order they were sent.
signal piece_came(bytes: PackedByteArray)
signal changes_came(bytes: PackedByteArray)
signal own_came(bytes: PackedByteArray)

## Godot sends a message without any bytes as one without an argument, and then refuses it.
const READY: PackedByteArray = [1]

var line: LateLine

## Visitors who are ready for the map. They may say so before the host's own level is loaded.
var _ready_ids: Array[int] = []


func _ready() -> void:
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)


## Who is ready, in the order they said so.
func ready_ids() -> Array[int]:
	return _ready_ids


func forget_all() -> void:
	_ready_ids.clear()


func send_ready() -> void:
	line.pass_on(_send.bind(MultiplayerPeer.TARGET_PEER_SERVER, _take_ready, READY))


func send_asks(bytes: PackedByteArray) -> void:
	line.pass_on(_send.bind(MultiplayerPeer.TARGET_PEER_SERVER, _take_asks, bytes))


func send_piece(id: int, bytes: PackedByteArray) -> void:
	line.pass_on(_send.bind(id, _take_piece, bytes))


func send_changes(id: int, bytes: PackedByteArray) -> void:
	line.pass_on(_send.bind(id, _take_changes, bytes))


func send_own(id: int, bytes: PackedByteArray) -> void:
	line.pass_on(_send.bind(id, _take_own, bytes))


## They may have gone while the message waited.
func _send(id: int, message: Callable, bytes: PackedByteArray) -> void:
	if id in multiplayer.get_peers():
		message.rpc_id(id, bytes)


func _add_ready(id: int) -> void:
	if not id in _ready_ids:
		_ready_ids.append(id)
		ready_came.emit(id)


func _on_peer_disconnected(id: int) -> void:
	_ready_ids.erase(id)


@rpc("any_peer", "call_remote", "reliable")
func _take_ready(_bytes: PackedByteArray) -> void:
	var id: int = multiplayer.get_remote_sender_id()
	line.pass_on(_add_ready.bind(id))


@rpc("any_peer", "call_remote", "reliable")
func _take_asks(bytes: PackedByteArray) -> void:
	line.pass_on(asks_came.emit.bind(multiplayer.get_remote_sender_id(), bytes))


@rpc("authority", "call_remote", "reliable")
func _take_piece(bytes: PackedByteArray) -> void:
	line.pass_on(piece_came.emit.bind(bytes))


@rpc("authority", "call_remote", "reliable")
func _take_changes(bytes: PackedByteArray) -> void:
	line.pass_on(changes_came.emit.bind(bytes))


@rpc("authority", "call_remote", "reliable")
func _take_own(bytes: PackedByteArray) -> void:
	line.pass_on(own_came.emit.bind(bytes))
