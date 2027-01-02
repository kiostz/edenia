class_name TalkPacket
extends RefCounted
## A `TalkLine` as bytes and back. What comes from another device is checked here for its
## form: a wrong message is refused whole, a text too long is cut.

## Kind, NPC, and whether an AI wrote it. From the host the sender's number follows.
const HEAD: int = 3
const SENDER: int = 4
## The most bytes of one character.
const WIDEST: int = 4

var _longest_message: int
var _longest_answer: int


## Godot prints an error for text that isn't UTF-8, so it is looked at first.
static func is_text(bytes: PackedByteArray) -> bool:
	var index: int = 0
	while index < bytes.size():
		var first: int = bytes[index]
		var more: int = 0
		var least: int = 1
		var code: int = first
		if first >= 0xF0 and first <= 0xF4:
			more = 3
			least = 0x10000
			code = first & 0x07
		elif first >= 0xE0 and first < 0xF0:
			more = 2
			least = 0x800
			code = first & 0x0F
		elif first >= 0xC2 and first < 0xE0:
			more = 1
			least = 0x80
			code = first & 0x1F
		elif first >= 0x80:
			return false
		if index + more >= bytes.size():
			return false
		for step: int in range(1, more + 1):
			if bytes[index + step] & 0xC0 != 0x80:
				return false
			code = (code << 6) | (bytes[index + step] & 0x3F)
		if code < least or code > 0x10FFFF or (code >= 0xD800 and code <= 0xDFFF):
			return false
		index += more + 1
	return true


func _init(longest_message: int, longest_answer: int) -> void:
	_longest_message = longest_message
	_longest_answer = longest_answer


func to_host(line: TalkLine) -> PackedByteArray:
	var bytes: PackedByteArray = _head(line, HEAD)
	bytes.append_array(line.text.to_utf8_buffer())
	return bytes


func from_host(line: TalkLine) -> PackedByteArray:
	var bytes: PackedByteArray = _head(line, HEAD + SENDER)
	bytes.encode_u32(HEAD, line.sender)
	bytes.append_array(line.text.to_utf8_buffer())
	return bytes


## Null if it isn't a message of the visitor with this number.
func read_visitor(bytes: PackedByteArray, sender: int) -> TalkLine:
	var line: TalkLine = _read(bytes, HEAD)
	if line == null or line.kind == TalkLine.Kind.TURN_OF:
		return null
	line.sender = sender
	return line


## Null if it isn't a message of the host.
func read_host(bytes: PackedByteArray) -> TalkLine:
	var line: TalkLine = _read(bytes, HEAD + SENDER)
	if line == null or line.kind == TalkLine.Kind.WANTS_TURN:
		return null
	line.sender = bytes.decode_u32(HEAD)
	return line if line.sender != TalkLine.NOBODY else null


func _head(line: TalkLine, size: int) -> PackedByteArray:
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(size)
	bytes[0] = line.kind
	bytes[1] = line.npc
	bytes[2] = 1 if line.is_by_ai else 0
	return bytes


func _read(bytes: PackedByteArray, head: int) -> TalkLine:
	if bytes.size() < head or bytes.size() > head + maxi(_longest_message, _longest_answer) * WIDEST:
		return null
	if bytes[0] > TalkLine.Kind.ENDED or bytes[2] > 1:
		return null
	var line: TalkLine = TalkLine.new(bytes[0] as TalkLine.Kind)
	line.npc = bytes[1]
	if not line.has_text():
		return line if bytes.size() == head else null
	line.is_by_ai = line.is_answer() and bytes[2] == 1
	var words: PackedByteArray = bytes.slice(head)
	if words.has(0) or not is_text(words):
		return null
	line.text = ChatMessage.clean(
		words.get_string_from_utf8(), _longest_answer if line.is_answer() else _longest_message
	)
	return line if not line.text.is_empty() else null
