class_name WrittenReplier
extends Replier
## Answers with the lines written by us, after a short pause so it feels like the AI.

## Seconds from the question to the reply.
var pause: float = 0.0
var replies: WrittenReplies
## What stands for `{jump}` and the like.
var key_names: Dictionary[String, String] = {}

var _line: String = ""
var _left: float = 0.0


func _ready() -> void:
	set_process(false)


func _process(delta: float) -> void:
	advance(delta)


## Moves the pause on by `delta` seconds.
func advance(delta: float) -> void:
	if _line.is_empty():
		return
	_left -= delta
	if _left <= 0.0:
		var line: String = _line
		cancel()
		words_written.emit(line)
		replied.emit(line, {})


func is_ready() -> bool:
	return _line.is_empty()


func ask(message: String) -> bool:
	if not is_ready():
		return false
	_line = replies.line_for(message).format(key_names)
	_left = pause
	set_process(true)
	return true


func stop() -> void:
	cancel()


func cancel() -> void:
	_line = ""
	set_process(false)
