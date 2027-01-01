class_name Introducer
extends RefCounted
## The connection to the small program at Cloudflare that introduces a visitor to a host. The
## only script that knows it is a WebSocket. online/worker/README.md has the messages.

## `data` of a `code` is the code itself. `id` is 0 where there is none.
signal told(type: String, id: int, data: String)
## The connection is over, and not because of `close()`. Without a reason it broke.
signal ended(reason: String)

const TYPES: Array[String] = [
	"code", "id", "join", "gone", "name", "offer", "answer", "ice", "failed",
]
const LARGEST_ID: int = 2147483647
## Seconds between two signs of life, which cost nothing there.
const PING: float = 30.0

var _socket: WebSocketPeer
var _limit: float
var _opened_at: float = 0.0
var _has_answered: bool = false


func _init(limit: float) -> void:
	_limit = limit


func open(url: String, now: float) -> void:
	close()
	_socket = WebSocketPeer.new()
	_socket.heartbeat_interval = PING
	_opened_at = now
	_has_answered = false
	# A bad address is noticed in `step()`, as a closed connection.
	_socket.connect_to_url(url)


func is_open() -> bool:
	return _socket != null and _has_answered


func send(type: String, id: int, data: String) -> void:
	if is_open():
		_socket.send_text(JSON.stringify({"type": type, "id": id, "data": data}))


func close() -> void:
	if _socket != null:
		_socket.close()
		_socket.poll()
		_socket = null


func step(now: float) -> void:
	if _socket == null:
		return
	_socket.poll()
	# A listener may close it at any message.
	while _socket != null and _socket.get_available_packet_count() > 0:
		_read(_socket.get_packet().get_string_from_utf8())
	if _socket == null:
		return
	if _socket.get_ready_state() == WebSocketPeer.STATE_CLOSED:
		# A message that came together with the close is lost, so the close has it too.
		_end(_socket.get_close_reason())
	elif not _has_answered and now - _opened_at > _limit:
		_end("")


func _read(text: String) -> void:
	var json: JSON = JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return
	var message: Dictionary = json.data
	var type: String = _text_in(message, "type")
	if type == "end":
		_end(_text_in(message, "reason"))
	elif type in TYPES:
		_has_answered = true
		var id: int = 0
		var number: Variant = message.get("id")
		if number is float:
			var real: float = number
			id = int(real) if real >= 1.0 and real <= LARGEST_ID else 0
		told.emit(type, id, _text_in(message, "code" if type == "code" else "data"))


func _text_in(message: Dictionary, key: String) -> String:
	var value: Variant = message.get(key)
	return value if value is String else ""


func _end(reason: String) -> void:
	close()
	ended.emit(reason)
