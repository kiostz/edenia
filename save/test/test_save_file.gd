extends Node
## Automatic checks of the save's file: which one is used after damage, a stop halfway or a
## newer version, and that a failed write leaves the old ones alone. They use a folder of
## their own, never the player's. A wrong result prints an error.

const FOLDER: String = "user://test_save_file"
const PATH: String = FOLDER + "/main.save"
const OLD: Dictionary = {"what": "old"}
const NEW: Dictionary = {"what": "new", "more": [1, 2, 3]}
const LATER: Dictionary = {"what": "later"}

var _checks: int = 0
var _finished: bool = false


func _ready() -> void:
	_check_missing()
	_check_there_and_back()
	_check_damaged()
	_check_half_written()
	_check_both_damaged()
	_check_newer()
	_check_stopped()
	_check_cannot_write()
	_check_objects()
	_clear()
	_finished = true
	print("save file: %d checks done" % _checks)


func _exit_tree() -> void:
	if not _finished:
		push_error("save file: the checks did not finish")


func _expect(passed: bool, what: String) -> void:
	_checks += 1
	if not passed:
		push_error("save file: " + what)


func _clear() -> void:
	if not DirAccess.dir_exists_absolute(FOLDER):
		return
	for folder: String in DirAccess.get_directories_at(FOLDER):
		DirAccess.remove_absolute(FOLDER.path_join(folder))
	for file: String in DirAccess.get_files_at(FOLDER):
		DirAccess.remove_absolute(FOLDER.path_join(file))
	DirAccess.remove_absolute(FOLDER)


func _put(path: String, bytes: PackedByteArray) -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()


func _bytes(path: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()


## Two good files: the newest and the one before.
func _begin() -> void:
	_clear()
	_put(PATH, SaveFile.encode(NEW))
	_put(PATH + SaveFile.BEFORE, SaveFile.encode(OLD))


func _expect_found(found: SaveFile.Found, content: Dictionary, what: String) -> SaveFile:
	var file: SaveFile = SaveFile.new(PATH)
	var got: SaveFile.Found = file.read()
	_expect(got == found, "%s: found %s, not %s" % [what, SaveFile.Found.keys()[got], SaveFile.Found.keys()[found]])
	_expect(file.content == content, "%s: holds %s" % [what, file.content])
	return file


## The next write works, and what was good before it isn't lost.
func _expect_writes(file: SaveFile, before: Dictionary, what: String) -> void:
	_expect(file.write(LATER), what + ": the next write fails")
	_expect_found(SaveFile.Found.NEWEST, LATER, what + ", written again")
	if not before.is_empty():
		_expect(_bytes(PATH + SaveFile.BEFORE) == SaveFile.encode(before), what + ": the one before is lost")
	_expect(not FileAccess.file_exists(PATH + SaveFile.WRITING), what + ": a temporary file is left")


func _damaged() -> Array[String]:
	var found: Array[String] = []
	for file: String in DirAccess.get_files_at(FOLDER):
		if SaveFile.DAMAGED in file:
			found.append(file)
	return found


func _check_missing() -> void:
	_clear()
	var file: SaveFile = _expect_found(SaveFile.Found.NOTHING, {}, "no file")
	_expect(not DirAccess.dir_exists_absolute(FOLDER), "reading made a folder")
	_expect_writes(file, {}, "no file")


func _check_there_and_back() -> void:
	_begin()
	_expect_writes(_expect_found(SaveFile.Found.NEWEST, NEW, "two good files"), NEW, "two good files")


func _check_damaged() -> void:
	var good: PackedByteArray = SaveFile.encode(NEW)
	var cases: Dictionary[String, PackedByteArray] = {
		"empty": PackedByteArray(),
		"7 bytes": good.slice(0, 7),
		"text": "not a save at all, but long enough to hold a header".to_utf8_buffer(),
		"one byte more": good + PackedByteArray([0]),
		"not a dictionary": SaveFile.pack(var_to_bytes([1, 2])),
		"nonsense with a good check number": SaveFile.pack(PackedByteArray([1, 2, 3])),
	}
	for at: int in [0, 8, 12, 43, SaveFile.HEADER, good.size() - 1]:
		var changed: PackedByteArray = good.duplicate()
		changed[at] = changed[at] ^ 0x10
		cases["byte %d changed" % at] = changed
	var long: PackedByteArray = good.duplicate()
	long.encode_u32(8, 4_000_000_000)
	cases["a length of 4 billion"] = long
	var none: PackedByteArray = good.duplicate()
	none.encode_u32(4, 0)
	cases["version 0"] = none
	for what: String in cases:
		_begin()
		_put(PATH, cases[what])
		# Godot prints an error for nonsense, which `smoke` would count.
		Engine.print_error_messages = false
		var file: SaveFile = _expect_found(SaveFile.Found.OLDER, OLD, what)
		Engine.print_error_messages = true
		var kept: Array[String] = _damaged()
		_expect(kept.size() == 1 and _bytes(FOLDER.path_join(kept[0])) == cases[what], what + ": the damaged one isn't kept")
		_expect(_bytes(PATH + SaveFile.BEFORE) == SaveFile.encode(OLD), what + ": the good one is gone")
		_expect_writes(file, OLD, what)


func _check_half_written() -> void:
	var good: PackedByteArray = SaveFile.encode(NEW)
	for part: float in [0.25, 0.5, 0.99]:
		_begin()
		_put(PATH, good.slice(0, int(good.size() * part)))
		_expect_found(SaveFile.Found.OLDER, OLD, "cut at %d%%" % roundi(part * 100.0))


func _check_both_damaged() -> void:
	_begin()
	_put(PATH, PackedByteArray([1]))
	_put(PATH + SaveFile.BEFORE, PackedByteArray([2]))
	var file: SaveFile = _expect_found(SaveFile.Found.DAMAGED, {}, "both damaged")
	_expect(_damaged().size() == 2, "both damaged: %d are kept" % _damaged().size())
	_expect_writes(file, {}, "both damaged")
	_expect(_damaged().size() == 2, "both damaged: a write removed them")
	# In the same second, so the names would be the same.
	_put(PATH, PackedByteArray([1]))
	SaveFile.new(PATH).read()
	_expect(_damaged().size() == 3, "damaged again: one replaced another")


func _check_newer() -> void:
	var newer: PackedByteArray = SaveFile.encode(NEW)
	newer.encode_u32(4, SaveFile.VERSION + 1)
	var unknown: PackedByteArray = newer.slice(0, 8) + "something else".to_utf8_buffer()
	for bytes: PackedByteArray in [newer, unknown, newer.slice(0, 8)]:
		for place: String in [PATH, PATH + SaveFile.BEFORE, PATH + SaveFile.WRITING]:
			_begin()
			if place != PATH:
				DirAccess.remove_absolute(PATH)
			_put(place, bytes)
			var before: Array[PackedByteArray] = _all_bytes()
			var file: SaveFile = _expect_found(SaveFile.Found.NEWER, {}, "newer, " + place)
			_expect(not file.write(LATER), "newer: it can be written")
			_expect(_all_bytes() == before, "newer, %s: the files changed" % place)


func _all_bytes() -> Array[PackedByteArray]:
	return [_bytes(PATH), _bytes(PATH + SaveFile.BEFORE), _bytes(PATH + SaveFile.WRITING)]


## The game was stopped after each step of a write.
func _check_stopped() -> void:
	var half: PackedByteArray = SaveFile.encode(LATER).slice(0, 50)
	_begin()
	_put(PATH + SaveFile.WRITING, half)
	_expect_writes(_expect_found(SaveFile.Found.NEWEST, NEW, "half a temporary file"), NEW, "half a temporary file")
	_begin()
	_put(PATH + SaveFile.WRITING, SaveFile.encode(LATER))
	_expect_writes(_expect_found(SaveFile.Found.NEWEST, NEW, "before the renames"), NEW, "before the renames")
	_begin()
	DirAccess.rename_absolute(PATH, PATH + SaveFile.BEFORE)
	_put(PATH + SaveFile.WRITING, SaveFile.encode(LATER))
	_expect_writes(_expect_found(SaveFile.Found.NEWEST, LATER, "between the renames"), NEW, "between the renames")
	_begin()
	DirAccess.rename_absolute(PATH, PATH + SaveFile.BEFORE)
	_put(PATH + SaveFile.WRITING, half)
	_expect_writes(_expect_found(SaveFile.Found.NEWEST, NEW, "only the one before"), NEW, "only the one before")


func _check_cannot_write() -> void:
	for step: BrokenFile.Fails in [
		BrokenFile.Fails.STORE, BrokenFile.Fails.HALF, BrokenFile.Fails.FIRST_RENAME, BrokenFile.Fails.SECOND_RENAME,
	]:
		var what: String = "failing at " + str(BrokenFile.Fails.keys()[step])
		_begin()
		var file: BrokenFile = BrokenFile.new(PATH)
		file.read()
		file.fails = step
		_expect(not file.write(LATER), what + ": it says it worked")
		if step != BrokenFile.Fails.SECOND_RENAME:
			_expect(_bytes(PATH) == SaveFile.encode(NEW), what + ": the newest changed")
			_expect(_bytes(PATH + SaveFile.BEFORE) == SaveFile.encode(OLD), what + ": the one before changed")
		else:
			_expect_found(SaveFile.Found.NEWEST, LATER, what)
		file.fails = BrokenFile.Fails.NOTHING
		_expect_writes(file, NEW, what)
	_begin()
	DirAccess.make_dir_absolute(PATH + SaveFile.WRITING)
	var blocked: SaveFile = SaveFile.new(PATH)
	blocked.read()
	_expect(not blocked.write(LATER), "a folder in the way: it says it worked")
	_expect(_bytes(PATH) == SaveFile.encode(NEW), "a folder in the way: the newest changed")
	DirAccess.remove_absolute(PATH + SaveFile.WRITING)
	_expect_writes(blocked, NEW, "a folder in the way")


func _check_objects() -> void:
	_begin()
	var node: Node2D = Node2D.new()
	_put(PATH, SaveFile.pack(var_to_bytes_with_objects({"node": node})))
	node.free()
	var nodes: float = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var file: SaveFile = SaveFile.new(PATH)
	Engine.print_error_messages = false
	file.read()
	Engine.print_error_messages = true
	_expect(Performance.get_monitor(Performance.OBJECT_NODE_COUNT) == nodes, "a file made a node")
	_expect(not file.content.get("node") is Node, "a file holds a node")


## Can't do one step of writing, as on a full disk.
class BrokenFile extends SaveFile:
	enum Fails { NOTHING, STORE, HALF, FIRST_RENAME, SECOND_RENAME }

	var fails: Fails = Fails.NOTHING

	func _store(path: String, bytes: PackedByteArray) -> bool:
		if fails == Fails.STORE:
			return false
		# Nobody noticed that only half of it was written.
		return super(path, bytes.slice(0, 50) if fails == Fails.HALF else bytes)

	func _rename(from: String, to: String) -> bool:
		if fails == Fails.FIRST_RENAME and to.ends_with(BEFORE):
			return false
		if fails == Fails.SECOND_RENAME and from.ends_with(WRITING):
			return false
		return super(from, to)
