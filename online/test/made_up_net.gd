class_name MadeUpNet
extends RefCounted
## An introducer and direct links without a network, for the checks of the session. It hands
## everything over at once, and can be told what goes wrong.

## Nobody can reach the introducer.
var is_offline: bool = false
## No direct link comes about.
var is_blocked: bool = false
## Links come about, but nothing passes any more.
var is_silent: bool = false
## The code the next host gets.
var next_code: String = "K7PM2X"
var hosts: Dictionary[String, MadeUpIntroducer] = {}
var peers: Array[MadeUpPeer] = []

var _next_id: int = 2


func new_id() -> int:
	_next_id += 1
	return _next_id


class MadeUpIntroducer extends Introducer:
	var net: MadeUpNet
	var code: String = ""
	var is_host: bool = false
	var id: int = 0
	var visitors: Dictionary[int, MadeUpIntroducer] = {}
	var host: MadeUpIntroducer
	var inbox: Array[Array] = []
	var opened: int = 0
	var _is_up: bool = false
	var _reason: String = ""

	func _init(made_up_net: MadeUpNet) -> void:
		super(10.0)
		net = made_up_net

	func open(url: String, _now: float) -> void:
		close()
		opened += 1
		inbox.clear()
		_is_up = true
		_reason = ""
		if net.is_offline:
			inbox.append(["end", 0, ""])
		elif "/host" in url:
			is_host = true
			code = url.get_slice("again=", 1) if "again=" in url else net.next_code
			if net.hosts.has(code):
				code = net.next_code
			net.hosts[code] = self
			inbox.append(["code", 0, code])
		elif net.hosts.has(url.get_file()):
			is_host = false
			host = net.hosts[url.get_file()]
			id = net.new_id()
			host.visitors[id] = self
			inbox.append(["id", id, ""])
			host.inbox.append(["join", id, ""])
		else:
			inbox.append(["end", 0, "no_map"])

	func is_open() -> bool:
		return _is_up

	func send(type: String, to: int, data: String) -> void:
		if not _is_up:
			return
		if not is_host:
			if host != null:
				host.inbox.append([type, id, data])
		elif visitors.has(to):
			visitors[to].inbox.append([type, to, data])

	func close() -> void:
		if not _is_up:
			return
		_is_up = false
		if is_host:
			net.hosts.erase(code)
			for visitor: int in visitors:
				visitors[visitor].host = null
				visitors[visitor].inbox.append(["end", 0, "host_left"])
			visitors.clear()
		elif host != null:
			host.inbox.append(["gone", id, ""])
			host.visitors.erase(id)
			host = null

	## As if the line to the introducer were cut.
	func cut() -> void:
		close()
		_is_up = true
		inbox.append(["end", 0, ""])

	func step(_now: float) -> void:
		while _is_up and not inbox.is_empty():
			var message: Array = inbox.pop_front()
			var type: String = message[0]
			if type == "end":
				_is_up = false
				host = null
				visitors.clear()
				ended.emit(str(message[2]))
			else:
				var about: int = message[1]
				told.emit(type, about, str(message[2]))


class MadeUpLinks extends DirectLinks:
	var net: MadeUpNet
	var peer: MadeUpPeer
	var known: Array[int] = []

	func _init(made_up_net: MadeUpNet) -> void:
		net = made_up_net

	func is_available() -> bool:
		return true

	func start_host() -> MultiplayerPeer:
		peer = MadeUpPeer.new(net, HOST)
		return peer

	func start_visitor(id: int) -> MultiplayerPeer:
		peer = MadeUpPeer.new(net, id)
		known.append(HOST)
		wants_to_send.emit("offer", HOST, "")
		return peer

	func add(id: int) -> bool:
		known.append(id)
		return true

	func take(type: String, id: int, _data: String) -> void:
		if type == "offer" and id in known and not net.is_blocked:
			for other: MadeUpPeer in net.peers:
				if other.id == id:
					peer.link(other)

	func has_failed(_id: int) -> bool:
		return false

	func drop(id: int) -> void:
		known.erase(id)
		peer.unlink(id)

	func close() -> void:
		known.clear()
		if peer != null:
			peer._close()
			peer = null


class MadeUpPeer extends MultiplayerPeerExtension:
	var net: MadeUpNet
	var id: int
	var linked: Dictionary[int, MadeUpPeer] = {}
	var packets: Array[Array] = []
	var news: Array[Array] = []
	var _target: int = 0
	var _mode: MultiplayerPeer.TransferMode = MultiplayerPeer.TRANSFER_MODE_RELIABLE
	var _is_closed: bool = false

	func _init(made_up_net: MadeUpNet, own_id: int) -> void:
		net = made_up_net
		id = own_id
		net.peers.append(self)

	func link(other: MadeUpPeer) -> void:
		for pair: Array in [[self, other], [other, self]]:
			var one: MadeUpPeer = pair[0]
			var two: MadeUpPeer = pair[1]
			one.linked[two.id] = two
			one.news.append([true, two.id])

	func unlink(other: int) -> void:
		if linked.has(other):
			var far: MadeUpPeer = linked[other]
			linked.erase(other)
			news.append([false, other])
			far.linked.erase(id)
			far.news.append([false, id])

	func _put_packet_script(bytes: PackedByteArray) -> Error:
		if net.is_silent:
			return OK
		for other: int in linked:
			if _target == 0 or _target == other or (_target < 0 and other != -_target):
				linked[other].packets.append([id, bytes, _mode])
		return OK

	func _poll() -> void:
		# What was sent before a link ended still comes, as on a real one.
		while not news.is_empty() and (news[0][0] or packets.is_empty()):
			var each: Array = news.pop_front()
			var other: int = each[1]
			if each[0]:
				peer_connected.emit(other)
			else:
				peer_disconnected.emit(other)

	func _close() -> void:
		for other: int in linked.keys():
			unlink(other)
		news.clear()
		packets.clear()
		_is_closed = true
		net.peers.erase(self)

	func _get_packet_script() -> PackedByteArray:
		return packets.pop_front()[1]

	func _get_available_packet_count() -> int:
		return packets.size()

	func _get_packet_peer() -> int:
		return packets[0][0]

	func _get_packet_mode() -> MultiplayerPeer.TransferMode:
		return packets[0][2]

	func _get_packet_channel() -> int:
		return 0

	func _get_max_packet_size() -> int:
		return 65536

	func _get_unique_id() -> int:
		return id

	func _is_server() -> bool:
		return id == MultiplayerPeer.TARGET_PEER_SERVER

	func _is_server_relay_supported() -> bool:
		return false

	func _get_connection_status() -> MultiplayerPeer.ConnectionStatus:
		if _is_closed:
			return MultiplayerPeer.CONNECTION_DISCONNECTED
		return MultiplayerPeer.CONNECTION_CONNECTED

	func _set_target_peer(target: int) -> void:
		_target = target

	func _set_transfer_mode(mode: MultiplayerPeer.TransferMode) -> void:
		_mode = mode

	func _get_transfer_mode() -> MultiplayerPeer.TransferMode:
		return _mode

	func _set_transfer_channel(_channel: int) -> void:
		pass

	func _get_transfer_channel() -> int:
		return 0

	func _set_refuse_new_connections(_enable: bool) -> void:
		pass

	func _is_refusing_new_connections() -> bool:
		return false

	func _disconnect_peer(other: int, _force: bool) -> void:
		unlink(other)
