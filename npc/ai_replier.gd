class_name AiReplier
extends Node
## Answers a player as one NPC, with an AI model on this device. The only script that names
## the add-on `LocalAi` (decision record 0009). What it reports is text to show, nothing else.

## The model is loaded and has read the sheet.
signal ready_to_talk(load_seconds: float, read_seconds: float)
## More of the reply. Only for showing it early: `replied` brings the final text.
signal words_written(words: String)
signal replied(text: String, numbers: Dictionary)
## After a failed reply the next question can be asked. After a failed start nothing can.
signal failed(reason: String)

enum State { OFF, LOADING, READY, WRITING }

const ENGINE_CLASS: StringName = &"LocalAi"

var state: State = State.OFF

var _engine: Node
var _tuning: AiTuning
var _sheet_text: String = ""
## The talk so far: a player's message and its reply, in turns.
var _talk: Array[Dictionary] = []
var _question: String = ""
var _written: String = ""
var _load_seconds: float = 0.0
var _asked_usec: int = 0
var _first_usec: int = 0


static func is_installed() -> bool:
	return ClassDB.class_exists(ENGINE_CLASS)


## For checks: a node with the add-on's methods and signals, instead of the add-on.
func use_engine(engine: Node) -> void:
	_engine = engine
	add_child(engine)
	engine.connect(&"loaded", _on_loaded)
	engine.connect(&"load_failed", _on_load_failed)
	engine.connect(&"prepared", _on_prepared)
	engine.connect(&"words_written", _on_words_written)
	engine.connect(&"reply_finished", _on_reply_finished)
	engine.connect(&"reply_failed", _on_reply_failed)


## Loads `model_file` in the background and forgets the model and talk before it.
func start(sheet: NpcSheet, tuning: AiTuning, model_file: String, random_seed: int = -1) -> void:
	close()
	_sheet_text = sheet.text()
	_tuning = tuning
	if _engine == null:
		if not is_installed():
			failed.emit("The AI add-on is not installed")
			return
		use_engine(ClassDB.instantiate(ENGINE_CLASS) as Node)
	var path: String = tuning.model_folder.path_join(model_file)
	if not FileAccess.file_exists(path):
		failed.emit("The model file is missing: %s" % ProjectSettings.globalize_path(path))
		return
	state = State.LOADING
	_engine.call(&"load_model", ProjectSettings.globalize_path(path), tuning.model_options(random_seed))


## False if the message is empty or too long, or no question can be asked now.
func ask(message: String) -> bool:
	var question: String = ChatMessage.clean(message, message.length())
	if state != State.READY or question.is_empty() or question.length() > _tuning.message_length:
		return false
	var messages: Array[Dictionary] = [{"role": "system", "text": _sheet_text}]
	messages.append_array(_talk)
	messages.append({"role": "user", "text": question})
	_question = question
	_written = ""
	_first_usec = 0
	_asked_usec = Time.get_ticks_usec()
	state = State.WRITING
	if not _engine.call(&"ask", messages):
		state = State.READY
		return false
	return true


## Ends the reply. What is written so far is reported by `replied`.
func stop() -> void:
	if state == State.WRITING:
		_engine.call(&"stop")


## Forgets the talk. Only between replies.
func new_talk() -> void:
	if state != State.WRITING:
		_talk.clear()


## Frees the model.
func close() -> void:
	if state != State.OFF:
		_engine.call(&"unload")
	state = State.OFF
	_talk.clear()


## Memory of the whole program in MB, 0 if unknown.
func memory_mb() -> float:
	return _engine.call(&"memory_mb") if _engine != null else 0.0


func _on_loaded(seconds: float) -> void:
	_load_seconds = seconds
	_engine.call(&"prepare", _sheet_text)


func _on_prepared(milliseconds: float) -> void:
	state = State.READY
	ready_to_talk.emit(_load_seconds, milliseconds / 1000.0)


func _on_load_failed(reason: String) -> void:
	state = State.OFF
	failed.emit(reason)


func _on_words_written(words: String) -> void:
	if _first_usec == 0:
		_first_usec = Time.get_ticks_usec()
	_written += words
	words_written.emit(words)
	if ReplyText.is_full(_written, _tuning):
		stop()


func _on_reply_finished(numbers: Dictionary) -> void:
	var text: String = ReplyText.cut(_written, _tuning)
	if not text.is_empty():
		_talk.append({"role": "user", "text": _question})
		_talk.append({"role": "assistant", "text": text})
		if _talk.size() > _tuning.exchanges_kept * 2:
			_talk = _talk.slice(_tuning.exchanges_dropped * 2)
	# The times a player sees, a frame's delay included.
	numbers["first_ms"] = (_first_usec - _asked_usec) / 1000.0 if _first_usec > 0 else 0.0
	numbers["total_ms"] = (Time.get_ticks_usec() - _asked_usec) / 1000.0
	state = State.READY
	replied.emit(text, numbers)


func _on_reply_failed(reason: String) -> void:
	state = State.READY
	failed.emit(reason)
