class_name SaveFile
extends RefCounted
## The file of one save on the disk: which one is read, and how a new one takes its place.
## Knows nothing of what is in it. Nothing here needs the main thread.
##
## A file is `MARK`, the version, the length and the SHA-256 of the rest, and then a
## Dictionary in Godot's encoding, without objects. `MARK` and the version stay where they
## are in every later version, so an older game can tell.

enum Found {
	## No file: a new game.
	NOTHING,
	NEWEST,
	## The newest was damaged, so this is the one before.
	OLDER,
	## All of them are damaged.
	DAMAGED,
	## From a newer version of the game. It is neither opened nor replaced.
	NEWER,
}
enum State { MISSING, GOOD, DAMAGED, NEWER }

const MARK: String = "EDEN"
const VERSION: int = 1
const HEADER: int = 44
## More than any real save. A damaged length must not fill the memory.
const MOST_BYTES: int = 16 * 1024 * 1024
## Added to the path: the save before the last, one being written, and damaged ones.
const BEFORE: String = ".bak"
const WRITING: String = ".tmp"
const DAMAGED: String = ".damaged-"

## What `read()` found. Empty without a file that can be used.
var content: Dictionary = {}

var _path: String
var _is_newer: bool = false
## Still in the place of a save, because they couldn't be renamed yet.
var _damaged: Array[String] = []


static func encode(what: Dictionary) -> PackedByteArray:
	return pack(var_to_bytes(what))


## Puts the header before `body`.
static func pack(body: PackedByteArray) -> PackedByteArray:
	var bytes: PackedByteArray = MARK.to_ascii_buffer()
	bytes.resize(12)
	bytes.encode_u32(4, VERSION)
	bytes.encode_u32(8, body.size())
	bytes.append_array(_check_number(body))
	bytes.append_array(body)
	return bytes


static func _check_number(body: PackedByteArray) -> PackedByteArray:
	var hashing: HashingContext = HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	if not body.is_empty():
		hashing.update(body)
	return hashing.finish()


func _init(path: String) -> void:
	_path = path


func read() -> Found:
	content = {}
	_is_newer = false
	_damaged.clear()
	var newest: State = _look(_path)
	if newest == State.MISSING:
		# Stopped between the two renames: then the temporary one is complete, and the newest.
		var written: State = _look(_path + WRITING)
		if written == State.GOOD or written == State.NEWER:
			newest = written
	if newest == State.GOOD:
		return Found.NEWEST
	var before: State = State.MISSING
	if newest != State.NEWER:
		before = _look(_path + BEFORE)
	if newest == State.NEWER or before == State.NEWER:
		_is_newer = true
		return Found.NEWER
	if newest == State.DAMAGED:
		_damaged.append(_path)
	if before == State.DAMAGED:
		_damaged.append(_path + BEFORE)
	_keep_damaged()
	if before == State.GOOD:
		return Found.OLDER if newest == State.DAMAGED else Found.NEWEST
	return Found.NOTHING if newest == State.MISSING and before == State.MISSING else Found.DAMAGED


## Replaces the newest file, which becomes the one before. False if that didn't work; the
## old ones are still there then.
func write(what: Dictionary) -> bool:
	if _is_newer or not _keep_damaged():
		return false
	if DirAccess.make_dir_recursive_absolute(_path.get_base_dir()) != OK:
		return false
	var bytes: PackedByteArray = encode(what)
	var temporary: String = _path + WRITING
	# A full disk isn't always reported, so the file itself is asked.
	if not _store(temporary, bytes) or FileAccess.get_file_as_bytes(temporary) != bytes:
		return false
	if FileAccess.file_exists(_path) and not _rename(_path, _path + BEFORE):
		return false
	return _rename(temporary, _path)


func _look(path: String) -> State:
	if not FileAccess.file_exists(path):
		return State.MISSING
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return State.DAMAGED
	var start: PackedByteArray = file.get_buffer(8)
	if start.size() < 8 or start.slice(0, 4) != MARK.to_ascii_buffer():
		return State.DAMAGED
	var version: int = start.decode_u32(4)
	if version > VERSION:
		return State.NEWER
	var length: int = file.get_length()
	if version < 1 or length < HEADER or length > MOST_BYTES:
		return State.DAMAGED
	var rest: PackedByteArray = file.get_buffer(length - 8)
	var body: PackedByteArray = rest.slice(HEADER - 8)
	if rest.decode_u32(0) != body.size() or rest.slice(4, HEADER - 8) != _check_number(body):
		return State.DAMAGED
	var value: Variant = bytes_to_var(body)
	if not value is Dictionary:
		return State.DAMAGED
	content = value
	return State.GOOD


## Gives damaged files another name, so that they don't push out a good one.
func _keep_damaged() -> bool:
	while not _damaged.is_empty():
		var path: String = _damaged[-1]
		var wanted: String = path + DAMAGED + str(int(Time.get_unix_time_from_system()))
		var kept: String = wanted
		var number: int = 1
		while FileAccess.file_exists(kept):
			number += 1
			kept = "%s-%d" % [wanted, number]
		if FileAccess.file_exists(path) and not _rename(path, kept):
			return false
		_damaged.pop_back()
	return true


func _store(path: String, bytes: PackedByteArray) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	var is_stored: bool = file.store_buffer(bytes)
	file.flush()
	is_stored = is_stored and file.get_error() == OK
	file.close()
	return is_stored


func _rename(from: String, to: String) -> bool:
	return DirAccess.rename_absolute(from, to) == OK
