class_name LateLine
extends Node
## Holds messages back for some time, both ways, to try the game as on a slow connection.
## Without a delay everything goes on at once.

const ARGUMENT: String = "--delay="

## Seconds that each message waits.
var wait: float = 0.0

var _waiting: Array[Late] = []


func _ready() -> void:
	set_process(false)
	if OS.is_debug_build():
		for argument: String in OS.get_cmdline_user_args():
			if argument.begins_with(ARGUMENT):
				# Half on the way there, half on the way back.
				wait = maxf(0.0, argument.trim_prefix(ARGUMENT).to_float()) / 2000.0


func _process(_delta: float) -> void:
	var now: float = _clock()
	while not _waiting.is_empty() and _waiting[0].due <= now:
		var late: Late = _waiting.pop_front()
		late.what.call()
	set_process(not _waiting.is_empty())


func pass_on(what: Callable) -> void:
	if wait <= 0.0:
		what.call()
		return
	_waiting.append(Late.new(what, _clock() + wait))
	set_process(true)


## What is still waiting never comes: the connection ended.
func clear() -> void:
	_waiting.clear()


func _clock() -> float:
	return Time.get_ticks_usec() / 1000000.0


class Late extends RefCounted:
	var what: Callable
	var due: float

	func _init(held: Callable, at: float) -> void:
		what = held
		due = at
