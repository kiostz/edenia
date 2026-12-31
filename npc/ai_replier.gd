class_name AiReplier
extends Replier
## Answers a player as one NPC, with an AI model on this device. The only script that names
## the add-on `LocalAi` (decision record 0009). What it reports is text to show, nothing else.

## The model is loaded and has read the sheet.
signal ready_to_talk(load_seconds: float, read_seconds: float)

enum State { OFF, LOADING, READY, WRITING, SUMMING }

const ENGINE_CLASS: StringName = &"LocalAi"

## Shorter sentences, like "Yes.", may come again.
const SHORTEST_REPEAT: int = 12

var state: State = State.OFF

var _engine: Node
var _tuning: AiTuning
var _sheet_text: String = ""
## What is remembered of earlier talks.
var _summary: String = ""
## The talk so far: a player's message and its reply, in turns.
var _talk: Array[Dictionary] = []
var _question: String = ""
var _written: String = ""
## The reply or summary being written is thrown away.
var _is_canceled: bool = false
## What the NPC already said in this talk. Empty in a second try.
var _said: Dictionary[String, bool] = {}
## The end of `_written` that was reported already.
var _reported: int = 0
## The reply starts with something already said: it is broken off and asked once more.
var _is_repeat: bool = false
var _is_ended: bool = false
var _is_second_try: bool = false
## The last reply went into the talk.
var _was_kept: bool = false
var _load_seconds: float = 0.0
var _asked_usec: int = 0
var _first_usec: int = 0


static func is_installed() -> bool:
	return ClassDB.class_exists(ENGINE_CLASS)


## Whether this device has the add-on, the model and enough memory for it.
static func can_run(tuning: AiTuning) -> bool:
	return (
		is_installed()
		and not find_model(tuning, tuning.small_model).is_empty()
		and is_enough(OS.get_memory_info().get("available", -1), tuning.least_memory_mb)
	)


## Whether `available` bytes are enough. Below 0 means unknown, and counts as enough.
static func is_enough(available: int, least_mb: int) -> bool:
	return available < 0 or available >= least_mb * 1048576


## Where `model_file` is, or nothing: beside the game's program, where players get it, or in
## the folder that `setup.sh` fills.
static func find_model(tuning: AiTuning, model_file: String) -> String:
	var beside: String = OS.get_executable_path().get_base_dir().path_join(tuning.folder_beside_program)
	for folder: String in [beside, tuning.model_folder]:
		if FileAccess.file_exists(folder.path_join(model_file)):
			return folder.path_join(model_file)
	return ""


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
## `key_names` are the player's keys, as `KeyNames` gives them.
func start(
	sheet: NpcSheet, tuning: AiTuning, model_file: String, random_seed: int = -1,
	key_names: Dictionary[String, String] = {}
) -> void:
	close()
	_sheet_text = sheet.text(key_names)
	_tuning = tuning
	if _engine == null:
		if not is_installed():
			failed.emit("The AI add-on is not installed")
			return
		var engine: Node = ClassDB.instantiate(ENGINE_CLASS)
		use_engine(engine)
	var path: String = find_model(tuning, model_file)
	if path.is_empty():
		failed.emit("The model file is missing: %s" % ProjectSettings.globalize_path(tuning.model_folder.path_join(model_file)))
		return
	state = State.LOADING
	_engine.call(&"load_model", ProjectSettings.globalize_path(path), tuning.model_options(random_seed))


func is_ready() -> bool:
	return state == State.READY


## False if the message is empty or too long, or no question can be asked now.
func ask(message: String) -> bool:
	var question: String = ChatMessage.clean(message, message.length())
	if state != State.READY or question.is_empty() or question.length() > _tuning.message_length:
		return false
	_question = question
	_is_ended = false
	_is_second_try = false
	_remember_said()
	_asked_usec = Time.get_ticks_usec()
	return _give(_talk, question, State.WRITING)


## Ends the reply. What is written so far is reported by `replied`.
func stop() -> void:
	if state == State.WRITING:
		_is_ended = true
		_engine.call(&"stop")


func cancel() -> void:
	if state == State.WRITING or state == State.SUMMING:
		_is_canceled = true
		_engine.call(&"stop")


## Forgets the talk. Only between replies.
func new_talk() -> void:
	if state != State.WRITING and state != State.SUMMING:
		_talk.clear()
		_summary = ""


func open_talk(sheet_text: String, summary: String, talk: Array[Dictionary]) -> void:
	if state != State.READY:
		return
	_talk = talk.duplicate()
	_summary = summary
	if sheet_text != _sheet_text:
		_sheet_text = sheet_text
		state = State.LOADING
		_engine.call(&"prepare", _sheet_text)


func messages() -> Array[Dictionary]:
	return _talk.duplicate()


func forget_last() -> void:
	if _was_kept:
		_was_kept = false
		_talk.resize(maxi(0, _talk.size() - 2))


func summarize() -> bool:
	if state != State.READY or _talk.is_empty():
		return false
	return _give(_talk, _tuning.summary_request, State.SUMMING)


## Frees the model.
func close() -> void:
	if state != State.OFF:
		_engine.call(&"unload")
	state = State.OFF
	_talk.clear()


## Memory of the whole program in MB, 0 if unknown.
func memory_mb() -> float:
	return _engine.call(&"memory_mb") if _engine != null else 0.0


## Lets the model write what follows the sheet, `talk` and `last`.
func _give(talk: Array[Dictionary], last: String, next: State) -> bool:
	var list: Array[Dictionary] = [{"role": "system", "text": _sheet_text}]
	list.append_array(talk)
	list.append({"role": "user", "text": last})
	if not _summary.is_empty():
		# Not in the sheet: the model would have to read all of that again.
		list[1] = {"role": "user", "text": _tuning.memory_line % _summary + "\n" + list[1]["text"]}
	_written = ""
	_reported = 0
	_first_usec = 0
	_is_canceled = false
	_is_repeat = false
	state = next
	if not _engine.call(&"ask", list):
		state = State.READY
		return false
	return true


func _on_loaded(seconds: float) -> void:
	_load_seconds = seconds
	_engine.call(&"prepare", _sheet_text)


func _on_prepared(milliseconds: float) -> void:
	state = State.READY
	ready_to_talk.emit(_load_seconds, milliseconds / 1000.0)
	_report_ready()


func _on_load_failed(reason: String) -> void:
	state = State.OFF
	failed.emit(reason)


## Whoever got the signal before this one may have asked the next question already.
func _report_ready() -> void:
	if state == State.READY:
		became_ready.emit()


func _on_words_written(words: String) -> void:
	if _is_canceled or _is_repeat:
		return
	if state == State.SUMMING:
		_written += words
		if _written.length() > _tuning.summary_length:
			_engine.call(&"stop")
		return
	_written += words
	if not _may_repeat():
		if _first_usec == 0:
			_first_usec = Time.get_ticks_usec()
		var fresh: String = _written.substr(_reported)
		_reported = _written.length()
		words_written.emit(fresh)
	if _is_repeat or ReplyText.is_full(_written, _tuning):
		_engine.call(&"stop")


## Whether the sentence being written is, or may become, one that was said before. A whole
## one ends the reply.
func _may_repeat() -> bool:
	if _said.is_empty():
		return false
	var line: String = ReplyText.clean(_written)
	if ReplyText.before_repeat(line, _said) != line:
		_is_repeat = true
		return true
	var parts: PackedStringArray = ReplyText.sentences(line)
	if parts.is_empty():
		return true
	for sentence: String in _said:
		if sentence.begins_with(parts[-1]):
			return true
	return false


func _remember_said() -> void:
	_said.clear()
	for message: Dictionary in _talk:
		if message["role"] == "assistant":
			for sentence: String in ReplyText.sentences(message["text"]):
				if sentence.length() >= SHORTEST_REPEAT:
					_said[sentence] = true


func _on_reply_finished(numbers: Dictionary) -> void:
	var was_summing: bool = state == State.SUMMING
	if _is_canceled or was_summing:
		var is_wanted: bool = not _is_canceled
		_is_canceled = false
		state = State.READY
		if is_wanted:
			summarized.emit(ReplyText.shorten(ReplyText.clean(_written), _tuning.summary_length))
		_report_ready()
		return
	var whole: String = ReplyText.cut(_written, _tuning)
	var text: String = ReplyText.before_repeat(whole, _said)
	if text.is_empty() and not whole.is_empty() and not _is_ended and _ask_again():
		return
	if _is_second_try:
		_remember_said()
	# A repeated reply isn't kept: the model copies what it reads there, more each time.
	_was_kept = not text.is_empty() and ReplyText.before_repeat(text, _said) == text
	if _was_kept:
		_talk.append({"role": "user", "text": _question})
		_talk.append({"role": "assistant", "text": text})
		if _talk.size() > _tuning.exchanges_kept * 2:
			_talk = _talk.slice(_tuning.exchanges_dropped * 2)
	# The times a player sees, a frame's delay included.
	numbers["first_ms"] = (_first_usec - _asked_usec) / 1000.0 if _first_usec > 0 else 0.0
	numbers["total_ms"] = (Time.get_ticks_usec() - _asked_usec) / 1000.0
	state = State.READY
	replied.emit(text, numbers)
	_report_ready()


## Without the talk, so there is nothing to copy. The same question may rightly get the same
## reply, so this one counts, whatever it is.
func _ask_again() -> bool:
	_is_second_try = true
	_said.clear()
	return _give([] as Array[Dictionary], _question, State.WRITING)


func _on_reply_failed(reason: String) -> void:
	_is_canceled = false
	state = State.READY
	failed.emit(reason)
