extends Node
## Automatic checks of when a save is written: after a change, when the game closes or goes
## to the background, and again after it didn't work. Time is made up. They use a folder of
## their own. A wrong result prints an error.

const FOLDER: String = "user://test_game_save"
const PATH: String = FOLDER + "/main.save"
const STEP: float = 0.1

var _checks: int = 0
var _finished: bool = false
var _now: int = 0
var _save: GameSave


func _ready() -> void:
	_check_no_change()
	_check_one_change()
	_check_many_changes()
	_check_change_while_writing()
	_check_closing()
	_check_background()
	_check_before_start()
	_check_trouble()
	_check_cannot_write()
	_check_left_over()
	_clear()
	_finished = true
	print("game save: %d checks done" % _checks)


func _exit_tree() -> void:
	if not _finished:
		push_error("game save: the checks did not finish")


func _expect(passed: bool, what: String) -> void:
	_checks += 1
	if not passed:
		push_error("game save: " + what)


func _clear() -> void:
	if not DirAccess.dir_exists_absolute(FOLDER):
		return
	for file: String in DirAccess.get_files_at(FOLDER):
		DirAccess.remove_absolute(FOLDER.path_join(file))
	for folder: String in DirAccess.get_directories_at(FOLDER):
		DirAccess.remove_absolute(FOLDER.path_join(folder))
	DirAccess.remove_absolute(FOLDER)


func _make() -> void:
	_save = GameSave.new()
	add_child(_save)


## As a level does it.
func _open() -> Dictionary:
	_make()
	_save.collect = func() -> Dictionary: return {"now": _now}
	return _save.open(PATH)


func _begin() -> void:
	_clear()
	_now = 0
	_open()
	_save.start()


func _close() -> void:
	_save.free()


func _change(to: int) -> void:
	_now = to
	_save.touch()


## Lets made-up seconds pass. A write has real time to end in each step.
func _pass(seconds: float) -> void:
	for step: int in roundi(seconds / STEP):
		if _save.is_processing():
			_save._process(STEP)
		while _save._task != -1 and not WorkerThreadPool.is_task_completed(_save._task):
			OS.delay_msec(1)


func _written() -> int:
	var file: SaveFile = SaveFile.new(PATH)
	file.read()
	return file.content.get("now", -1)


func _check_no_change() -> void:
	_begin()
	_pass(10.0)
	_close()
	_expect(not DirAccess.dir_exists_absolute(FOLDER), "written without a change")


func _check_one_change() -> void:
	_begin()
	_change(1)
	_pass(1.0)
	_expect(_written() == -1, "written at once")
	_pass(3.9)
	_expect(_written() == 1, "not written within 5 seconds")
	DirAccess.remove_absolute(PATH)
	_pass(10.0)
	_close()
	_expect(not FileAccess.file_exists(PATH), "written again without a change")


func _check_many_changes() -> void:
	_begin()
	for step: int in 200:
		_change(step)
		_pass(STEP)
		_expect(step - _written() <= 50, "%.1f seconds are missing" % ((step - _written()) * STEP))
	_close()


func _check_change_while_writing() -> void:
	_begin()
	_change(1)
	_save._begin()
	_change(2)
	_pass(5.0)
	_expect(_written() == 2, "a change during a write is lost")
	_close()


func _check_closing() -> void:
	_begin()
	_change(1)
	_close()
	_expect(_written() == 1, "closing doesn't write")
	_begin()
	_change(1)
	_save._begin()
	_change(2)
	_close()
	_expect(_written() == 2, "closing during a write loses the newest")


func _check_background() -> void:
	_begin()
	_change(1)
	_save.notification(NOTIFICATION_APPLICATION_PAUSED)
	_expect(_written() == 1, "the background doesn't write at once")
	_now = 2
	_save.notification(NOTIFICATION_APPLICATION_PAUSED)
	_expect(_written() == 1, "the background writes without a change")
	_close()


func _check_before_start() -> void:
	_begin()
	_change(7)
	_close()
	_expect(_open().get("now", -1) == 7, "the save isn't given back")
	_change(8)
	_pass(10.0)
	_close()
	_expect(_written() == 7, "written while the map was still loading")


func _check_trouble() -> void:
	_begin()
	_change(1)
	_save.write_now()
	_change(2)
	_close()
	_put("no save".to_utf8_buffer())
	_expect(_open().get("now", -1) == 1, "the one before isn't used")
	_expect(_save.current_trouble() == GameSave.Trouble.OLDER, "nobody is told of the older one")
	_close()
	_clear()
	DirAccess.make_dir_absolute(FOLDER)
	_put("no save".to_utf8_buffer())
	_expect(_open().is_empty(), "a damaged save gives something")
	_expect(_save.current_trouble() == GameSave.Trouble.DAMAGED, "nobody is told of the damage")
	_save.start()
	_change(3)
	_close()
	_expect(_written() == 3, "a new game after damage isn't saved")

	var newer: PackedByteArray = SaveFile.encode({"now": 9})
	newer.encode_u32(4, SaveFile.VERSION + 1)
	_put(newer)
	_expect(_open().is_empty(), "a newer save is opened")
	_expect(_save.current_trouble() == GameSave.Trouble.NEWER, "nobody is told of the newer one")
	_save.start()
	_change(4)
	_pass(10.0)
	_expect(_save.current_trouble() == GameSave.Trouble.NEWER, "the line about the newer one goes away")
	_close()
	_expect(FileAccess.get_file_as_bytes(PATH) == newer, "a newer save is replaced")


func _put(bytes: PackedByteArray) -> void:
	var file: FileAccess = FileAccess.open(PATH, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()


func _check_cannot_write() -> void:
	_begin()
	var told: Array[GameSave.Trouble] = []
	_save.trouble_changed.connect(func(trouble: GameSave.Trouble) -> void: told.append(trouble))
	_block()
	_change(1)
	_pass(20.0)
	_expect(told == [GameSave.Trouble.CANT_WRITE], "a full disk: told %s" % [told])
	_change(2)
	_unblock()
	_pass(5.2)
	_expect(_written() == 2, "not written once there is room")
	_expect(told[-1] == GameSave.Trouble.NONE, "the line stays after it worked")
	_close()


## A folder where the temporary file goes: then nothing can be written.
func _block() -> void:
	DirAccess.make_dir_recursive_absolute(PATH + SaveFile.WRITING)


func _unblock() -> void:
	DirAccess.remove_absolute(PATH + SaveFile.WRITING)


func _check_left_over() -> void:
	_begin()
	_block()
	_change(5)
	_close()
	_expect(_open().get("now", -1) == 5, "the next level doesn't get what couldn't be written")
	# Left again before everything was put back.
	_close()
	_expect(_open().get("now", -1) == 5, "the second level doesn't get it")
	_close()
	# A level that isn't saved, as while playing together.
	_now = 99
	_make()
	_save.finish_earlier(PATH)
	_pass(6.0)
	_expect(_written() == -1, "written although it can't be")
	_close()
	_expect(_open().get("now", -1) == 5, "it is gone after a level that isn't saved")
	_close()
	_unblock()
	_make()
	_save.finish_earlier(PATH)
	_pass(6.0)
	_expect(_written() == 5, "a level that isn't saved doesn't finish it")
	_close()
	_expect(_open().get("now", -1) == 5, "lost after it was written")
	_close()
	_expect(GameSave._left_over.is_empty(), "something is still left over")
