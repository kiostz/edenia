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


func send_place(bytes: PackedByteArray) -> void:
	_take_place.rpc_id(MultiplayerPeer.TARGET_PEER_SERVER, bytes)


func send_all(bytes: PackedByteArray) -> void:
	_take_all.rpc(bytes)


func send_put_back(id: int, bytes: PackedByteArray) -> void:
	_take_put_back.rpc_id(id, bytes)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _take_place(bytes: PackedByteArray) -> void:
	place_came.emit(multiplayer.get_remote_sender_id(), bytes)


@rpc("authority", "call_remote", "unreliable_ordered")
func _take_all(bytes: PackedByteArray) -> void:
	all_came.emit(bytes)


@rpc("authority", "call_remote", "reliable")
func _take_put_back(bytes: PackedByteArray) -> void:
	put_back_came.emit(bytes)
