class_name GameSave
extends Node
## Decides when a level's save is written, and writes it on another thread. The level gives
## it `collect` and says when something changed. The only script that makes a `SaveFile`.

signal trouble_changed(trouble: Trouble)

enum Trouble { NONE, OLDER, DAMAGED, NEWER, CANT_WRITE }

const TUNING: SaveTuning = preload("res://save/save_tuning.tres")

## What couldn't be written when its level closed, by path. The next level tries again.
static var _left_over: Dictionary[String, Dictionary] = {}

## Gives all there is to save now, as a Dictionary of plain values that nobody changes later.
var collect: Callable

var _file: SaveFile
var _path: String = ""
## Changes count. Not before everything is put back, or half a map would be written.
var _is_on: bool = false
var _is_changed: bool = false
## Seconds until the next write.
var _wait: float = INF
var _task: int = -1
var _writing: Dictionary = {}
var _is_written: bool = false
var _trouble: Trouble = Trouble.NONE


static func text_of(trouble: Trouble) -> String:
	match trouble:
		Trouble.OLDER:
			return "The last save was damaged. This is the one before it."
		Trouble.DAMAGED:
			return "Your map was damaged, so this is a new one. The old file is kept."
		Trouble.NEWER:
			return "This map is from a newer version of the game. Nothing is saved now."
		Trouble.CANT_WRITE:
			return "Can't save. Is the disk full?"
	return ""


func _init() -> void:
	set_process(false)


func _process(delta: float) -> void:
	if _task != -1:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		_finish()
	_wait -= delta
	if _wait <= 0.0:
		_begin()
	set_process(_task != -1 or _wait != INF)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		write_now()


func _exit_tree() -> void:
	write_now()
	if _is_on and _is_changed:
		_left_over[_path] = _writing


func current_trouble() -> Trouble:
	return _trouble


## Reads the save at `path`. Empty for a new game.
func open(path: String) -> Dictionary:
	_path = path
	_file = SaveFile.new(path)
	match _file.read():
		SaveFile.Found.OLDER:
			_set_trouble(Trouble.OLDER)
		SaveFile.Found.DAMAGED:
			_set_trouble(Trouble.DAMAGED)
		SaveFile.Found.NEWER:
			_set_trouble(Trouble.NEWER)
	return _left_over.get(path, _file.content)


## From now on changes are written.
func start() -> void:
	_is_on = _trouble != Trouble.NEWER
	if _left_over.has(_path):
		touch()


## For a level that isn't saved: only what an earlier one couldn't write is tried again.
func finish_earlier(path: String) -> void:
	if _left_over.has(path):
		var rest: Dictionary = open(path)
		collect = func() -> Dictionary: return rest
		start()


## Something changed.
func touch() -> void:
	if not _is_on:
		return
	_is_changed = true
	if _wait == INF:
		_wait = TUNING.write_after
		set_process(true)


## Writes what changed before it returns.
func write_now() -> void:
	if _task != -1:
		_finish()
	if _is_on and _is_changed:
		_prepare()
		_write()
		_end_write()


func _begin() -> void:
	_prepare()
	_task = WorkerThreadPool.add_task(_write, false, "save")


func _prepare() -> void:
	_writing = collect.call()
	_is_changed = false
	_wait = INF


## On another thread, except when the game can't wait.
func _write() -> void:
	_is_written = _file.write(_writing)


func _finish() -> void:
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	_end_write()


func _end_write() -> void:
	if _is_written:
		_left_over.erase(_path)
		if _trouble == Trouble.CANT_WRITE:
			_set_trouble(Trouble.NONE)
	else:
		_is_changed = true
		_wait = TUNING.retry_after
		set_process(true)
		_set_trouble(Trouble.CANT_WRITE)


func _set_trouble(now: Trouble) -> void:
	if now != _trouble:
		_trouble = now
		trouble_changed.emit(now)
