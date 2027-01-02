class_name Talks
extends Node
## Sends what players say, and gives on what comes: bytes only. A child of the session, so
## that its path is the same on every device. What they mean is for `TalkPacket`. It has a
## channel of its own, so a long talk never holds up the map.

## On the host: from the visitor with this number.
signal visitor_line_came(id: int, bytes: PackedByteArray)
## On a visitor's device.
signal host_line_came(bytes: PackedByteArray)

## The first channel that `DirectLinks` adds.
const CHANNEL: int = 1

var line: LateLine


func send_to_host(bytes: PackedByteArray) -> void:
	line.pass_on(_send.bind(MultiplayerPeer.TARGET_PEER_SERVER, _take_visitor_line, bytes))


func send_to_visitor(id: int, bytes: PackedByteArray) -> void:
	line.pass_on(_send.bind(id, _take_host_line, bytes))


## They may have gone while the message waited.
func _send(id: int, message: Callable, bytes: PackedByteArray) -> void:
	if id in multiplayer.get_peers():
		message.rpc_id(id, bytes)


@rpc("any_peer", "call_remote", "reliable", CHANNEL)
func _take_visitor_line(bytes: PackedByteArray) -> void:
	line.pass_on(visitor_line_came.emit.bind(multiplayer.get_remote_sender_id(), bytes))


@rpc("authority", "call_remote", "reliable", CHANNEL)
func _take_host_line(bytes: PackedByteArray) -> void:
	line.pass_on(host_line_came.emit.bind(bytes))
