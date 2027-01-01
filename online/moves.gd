class_name Moves
extends Node
## Sends where players are, and gives on what comes. A child of the session, so that its path
## is the same on every device. What the bytes mean is for `MovePacket`.

## On the host: a visitor says where they are.
signal place_came(id: int, bytes: PackedByteArray)
## On a visitor's device: the host says where everybody is.
signal all_came(bytes: PackedByteArray)
## On a visitor's device: the host didn't accept a step.
signal put_back_came(bytes: PackedByteArray)

var line: LateLine


func send_place(bytes: PackedByteArray) -> void:
	line.pass_on(_send.bind(MultiplayerPeer.TARGET_PEER_SERVER, _take_place, bytes))


func send_all(bytes: PackedByteArray) -> void:
	line.pass_on(_take_all.rpc.bind(bytes))


func send_put_back(id: int, bytes: PackedByteArray) -> void:
	line.pass_on(_send.bind(id, _take_put_back, bytes))


## They may have gone while the message waited.
func _send(id: int, message: Callable, bytes: PackedByteArray) -> void:
	if id in multiplayer.get_peers():
		message.rpc_id(id, bytes)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _take_place(bytes: PackedByteArray) -> void:
	line.pass_on(place_came.emit.bind(multiplayer.get_remote_sender_id(), bytes))


@rpc("authority", "call_remote", "unreliable_ordered")
func _take_all(bytes: PackedByteArray) -> void:
	line.pass_on(all_came.emit.bind(bytes))


@rpc("authority", "call_remote", "reliable")
func _take_put_back(bytes: PackedByteArray) -> void:
	line.pass_on(put_back_came.emit.bind(bytes))
