class_name DirectLinks
extends RefCounted
## The direct links between a host and its visitors. The only script that knows they are
## WebRTC. What the two sides have to tell each other first goes through `wants_to_send`.

signal wants_to_send(type: String, id: int, data: String)

const HOST: int = MultiplayerPeer.TARGET_PEER_SERVER
## The class that only the add-on brings.
const ADD_ON_CLASS: StringName = &"WebRTCLibPeerConnection"
## Tells a device its address as others see it. Free, and no account is needed.
const FIND_ADDRESS: String = "stun:stun.cloudflare.com:3478"
## The most milliseconds a host waits for the visitors to hang up.
const LAST_WAIT: int = 300
const WAIT_STEP: int = 5
## One more channel, for `Talks`. What is sent on it is lost unless both sides ask for it.
const CHANNELS: Array = [MultiplayerPeer.TRANSFER_MODE_RELIABLE]

## For trying out what happens when a router is in the way.
var is_blocked: bool = false

var _peer: WebRTCMultiplayerPeer
var _links: Dictionary[int, Link] = {}


func is_available() -> bool:
	return ClassDB.class_exists(ADD_ON_CLASS)


## The host's side. Null if it can't be made.
func start_host() -> MultiplayerPeer:
	close()
	_peer = WebRTCMultiplayerPeer.new()
	return _peer if _peer.create_server(CHANNELS) == OK else null


## The side of the visitor with this number, who starts the link. Null if it can't be made.
func start_visitor(id: int) -> MultiplayerPeer:
	close()
	_peer = WebRTCMultiplayerPeer.new()
	if _peer.create_client(id, CHANNELS) != OK or not add(HOST):
		return null
	return _peer if _links[HOST].connection.create_offer() == OK else null


## Gets ready for a link with `id`.
func add(id: int) -> bool:
	if _peer == null or _links.has(id):
		return false
	var link: Link = Link.new()
	if link.connection.initialize({"iceServers": [{"urls": [FIND_ADDRESS]}]}) != OK:
		return false
	link.on_description = _on_description.bind(id)
	link.on_address = _on_address.bind(id)
	link.connection.session_description_created.connect(link.on_description)
	link.connection.ice_candidate_created.connect(link.on_address)
	if _peer.add_peer(link.connection, id) != OK:
		link.end()
		return false
	_links[id] = link
	return true


## What the other side told through the introducer.
func take(type: String, id: int, data: String) -> void:
	if not _links.has(id):
		return
	var connection: WebRTCPeerConnection = _links[id].connection
	if type == "offer" or type == "answer":
		connection.set_remote_description(type, data)
		return
	var json: JSON = JSON.new()
	if is_blocked or json.parse(data) != OK or not json.data is Array:
		return
	var parts: Array = json.data
	if parts.size() == 3 and parts[0] is String and parts[1] is float and parts[2] is String:
		connection.add_ice_candidate(str(parts[0]), str(parts[1]).to_int(), str(parts[2]))


func has_failed(id: int) -> bool:
	if not _links.has(id):
		return true
	var state: WebRTCPeerConnection.ConnectionState = _links[id].connection.get_connection_state()
	return state == WebRTCPeerConnection.STATE_FAILED or state == WebRTCPeerConnection.STATE_CLOSED


func drop(id: int) -> void:
	if not _links.has(id):
		return
	if _peer.has_peer(id):
		_peer.remove_peer(id)
	_links[id].end()
	_links.erase(id)


## Ends every link. The add-on keeps Godot from closing if a link isn't let go of. A host who
## just said goodbye lets the others hang up first: a link that ends takes along what is
## still on its way.
func close() -> void:
	if _peer == null:
		return
	var until: int = Time.get_ticks_msec() + LAST_WAIT
	while _peer.get_unique_id() == HOST and _is_linked() and Time.get_ticks_msec() < until:
		_peer.poll()
		OS.delay_msec(WAIT_STEP)
	for id: int in _links:
		_links[id].end()
	_links.clear()
	_peer.close()
	_peer = null


func _is_linked() -> bool:
	for id: int in _links:
		if _peer.has_peer(id) and _peer.get_peer(id)["connected"]:
			return true
	return false


func _on_description(type: String, text: String, id: int) -> void:
	_links[id].connection.set_local_description(type, text)
	wants_to_send.emit(type, id, text)


func _on_address(media: String, index: int, address: String, id: int) -> void:
	if not is_blocked:
		wants_to_send.emit("ice", id, JSON.stringify([media, index, address]))


class Link extends RefCounted:
	var connection: WebRTCPeerConnection = WebRTCPeerConnection.new()
	var on_description: Callable
	var on_address: Callable

	func end() -> void:
		connection.session_description_created.disconnect(on_description)
		connection.ice_candidate_created.disconnect(on_address)
		connection.close()
