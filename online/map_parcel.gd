class_name MapParcel
extends RefCounted
## A whole map on its way to a newcomer, cut into pieces, so that it doesn't hold up where
## everybody is. Each piece says which one it is, how many there are, and the fingerprint of
## the whole. They come in order, or they are refused.

const HEAD_SIZE: int = 8
const MOST_PIECES: int = 4096

var _bytes: PackedByteArray = PackedByteArray()
var _next: int = 0
var _count: int = 1
var _mark: int = 0


## `whole_map` holds numbers and words only.
static func cut(whole_map: Dictionary, piece_size: int) -> Array[PackedByteArray]:
	var whole: PackedByteArray = var_to_bytes(whole_map)
	var mark: int = _mark_of(whole)
	var count: int = ceili(float(whole.size()) / piece_size)
	var pieces: Array[PackedByteArray] = []
	for index: int in count:
		var piece: PackedByteArray = PackedByteArray()
		piece.resize(HEAD_SIZE)
		piece.encode_u16(0, index)
		piece.encode_u16(2, count)
		piece.encode_u32(4, mark)
		piece.append_array(whole.slice(index * piece_size, (index + 1) * piece_size))
		pieces.append(piece)
	return pieces


static func _mark_of(whole: PackedByteArray) -> int:
	return hash(whole) & 0xffffffff


## False if it isn't the next piece.
func take(piece: PackedByteArray) -> bool:
	if piece.size() <= HEAD_SIZE or is_complete():
		return false
	var count: int = piece.decode_u16(2)
	if _next == 0:
		_count = count
		_mark = piece.decode_u32(4)
	if count < 1 or count > MOST_PIECES or count != _count:
		return false
	if piece.decode_u16(0) != _next or piece.decode_u32(4) != _mark:
		return false
	_bytes.append_array(piece.slice(HEAD_SIZE))
	_next += 1
	return true


func is_complete() -> bool:
	return _next == _count


## Empty if it arrived damaged.
func content() -> Dictionary:
	if not is_complete() or _mark_of(_bytes) != _mark:
		return {}
	var value: Variant = bytes_to_var(_bytes)
	return value if value is Dictionary else {}
