class_name NpcTalk
extends Node
## A talk with one NPC at a time: gives messages to a replier, checks what comes back, and
## remembers earlier talks until the level closes. It knows nothing of buttons, fields or
## bubbles; the scene that holds it shows what it reports.
##
## The AI replier may still be busy with something from before: loading, a reply that was
## broken off, a summary. So what it should do is written down first, and `_go_on()` hands
## it over one step at a time, each time the replier is ready.

## The reply so far, in whole words and checked.
signal reply_changed(text: String)
## The whole reply. The next message can be sent.
signal reply_finished(text: String)
signal summary_written(npc: Npc, text: String)
## An AI model answers from now on, or no longer.
signal ai_changed(on: bool)

enum State { IDLE, LISTENING, WAITING, ANSWERING }

## What is kept of earlier talks with one NPC.
class Memory:
	var summary: String = ""
	## The last talk, while no summary covers it.
	var messages: Array[Dictionary] = []


@export var tuning: NpcTuning
@export var ai_tuning: AiTuning
@export var blocked: BlockedWords

var state: State = State.IDLE

var _ai: Replier
## Whether the AI answers. Once off, it stays off.
var _uses_ai: bool = false
var _ai_started: bool = false
var _written: WrittenReplier = WrittenReplier.new()
var _key_names: Dictionary[String, String] = {}
var _npc: Npc
var _memories: Dictionary[Npc, Memory] = {}

var _question: String = ""
## The question of now was handed over, so words that come are its reply.
var _asked: bool = false
var _raw: String = ""
var _shown: String = ""
## Seconds waited for the first word.
var _waited: float = 0.0

## The talk of now still has to be opened in the AI replier.
var _to_open: bool = false
## An ended talk whose messages are still in the AI replier.
var _to_keep: Npc
## Whose talks are being summed up.
var _summing: Npc


## `line` without a last word that may still grow. `raw` tells whether a space follows it.
static func _whole_words(line: String, raw: String) -> String:
	if raw.is_empty() or raw[-1] == " " or raw[-1] == "\n":
		return line
	var length: int = line.length()
	while length > 0 and line[length - 1] != " ":
		length -= 1
	return line.left(length).strip_edges()


func _ready() -> void:
	set_process(false)
	add_child(_written)
	_written.pause = tuning.written_pause
	_connect(_written)
	_uses_ai = _ai != null or AiReplier.can_run(ai_tuning)


func _process(delta: float) -> void:
	advance(delta)


## For checks: a replier instead of the AI model, already started. Call it before a talk.
func use_replier(replier: Replier) -> void:
	_ai = replier
	_ai_started = true
	_uses_ai = true
	_connect_ai()
	ai_changed.emit(true)


func uses_ai() -> bool:
	return _uses_ai


## The player's keys, as `KeyNames` gives them. They count from the next talk on.
func set_key_names(names: Dictionary[String, String]) -> void:
	_key_names = names
	_written.key_names = names


## Loads the model in the background, the first time a player comes near an NPC.
func prepare(npc: Npc) -> void:
	if _ai_started or not _uses_ai:
		return
	_ai_started = true
	var replier: AiReplier = AiReplier.new()
	_ai = replier
	add_child(replier)
	_connect_ai()
	replier.start(npc.sheet, ai_tuning, ai_tuning.small_model, -1, _key_names)


func begin(npc: Npc) -> void:
	end()
	prepare(npc)
	_npc = npc
	state = State.LISTENING
	_written.replies = npc.replies
	_to_open = true
	if _summing != null:
		# The real messages are still kept, and used instead.
		_summing = null
		_ai.cancel()
	_go_on()


## False if nothing can be sent now, or `text` is empty or too long.
func send(text: String) -> bool:
	var question: String = ChatMessage.clean(text, text.length())
	if state != State.LISTENING or question.is_empty() or question.length() > ai_tuning.message_length:
		return false
	_question = question
	_asked = false
	_raw = ""
	_shown = ""
	_waited = 0.0
	state = State.WAITING
	if blocked.holds(question):
		_finish(_npc.replies.blocked)
		return true
	set_process(true)
	_go_on()
	return true


## Ends the talk. A reply being written is cut off, and what is shown of it is final.
func end() -> void:
	if state == State.IDLE:
		return
	var is_cut_off: bool = _asked
	var shown: String = _shown
	_forget_question()
	state = State.IDLE
	if is_cut_off:
		if _uses_ai and not shown.is_empty():
			_ai.stop()
		else:
			_replier().cancel()
	if _uses_ai and not _to_open:
		_to_keep = _npc
	_to_open = false
	if is_cut_off and not shown.is_empty():
		reply_finished.emit(shown)
	_go_on()


## Moves the wait for the first word on by `delta` seconds.
func advance(delta: float) -> void:
	if state != State.WAITING:
		return
	_waited += delta
	if _waited > tuning.first_word_wait:
		_drop_reply(_npc.replies.lost_thought)


func _connect(replier: Replier) -> void:
	replier.words_written.connect(_on_words_written)
	replier.replied.connect(_on_replied)


func _connect_ai() -> void:
	_connect(_ai)
	_ai.became_ready.connect(_go_on)
	_ai.failed.connect(_on_failed)
	_ai.summarized.connect(_on_summarized)


func _replier() -> Replier:
	return _ai if _uses_ai else _written


func _memory_of(npc: Npc) -> Memory:
	if not _memories.has(npc):
		_memories[npc] = Memory.new()
	return _memories[npc]


## The next step for the replier, if it is ready for one.
func _go_on() -> void:
	if not _uses_ai:
		_ask()
		return
	if not _ai.is_ready():
		return
	if _to_keep != null:
		var npc: Npc = _to_keep
		_to_keep = null
		_memory_of(npc).messages = _ai.messages()
		if state == State.IDLE and _ai.summarize():
			_summing = npc
			return
	if _to_open:
		_to_open = false
		var memory: Memory = _memory_of(_npc)
		_ai.open_talk(_npc.sheet.text(_key_names), memory.summary, memory.messages)
		# If it is ready at once, nothing tells so.
		if not _ai.is_ready():
			return
	_ask()


func _ask() -> void:
	if state == State.WAITING and not _asked:
		# Set first: a replier may answer at once.
		_asked = true
		_asked = _replier().ask(_question)


func _on_words_written(words: String) -> void:
	if not _asked:
		return
	_raw += words
	state = State.ANSWERING
	set_process(false)
	var text: String = _whole_words(ReplyText.clean(_raw), _raw)
	if text == _shown or text.length() > ai_tuning.reply_length:
		return
	if blocked.holds(text):
		_drop_reply(_npc.replies.blocked)
		return
	_shown = text
	reply_changed.emit(text)


func _on_replied(text: String, _numbers: Dictionary) -> void:
	if not _asked:
		return
	if text.is_empty():
		_finish(_npc.replies.lost_thought)
	elif blocked.holds(text):
		_replier().forget_last()
		_finish(_npc.replies.blocked)
	else:
		_finish(text)


## The model can't go on: written replies from here on, for this question too.
func _on_failed(reason: String) -> void:
	print("npc: written replies from now on: ", reason)
	_uses_ai = false
	_to_keep = null
	_summing = null
	_to_open = false
	_ai.close()
	ai_changed.emit(false)
	if state == State.WAITING or state == State.ANSWERING:
		state = State.WAITING
		_asked = false
		_raw = ""
		_shown = ""
		_waited = 0.0
		set_process(true)
		_go_on()


func _on_summarized(text: String) -> void:
	var npc: Npc = _summing
	_summing = null
	if npc == null or text.is_empty() or blocked.holds(text):
		return
	var memory: Memory = _memory_of(npc)
	memory.summary = text
	memory.messages = []
	summary_written.emit(npc, text)


## Breaks the reply off, shows `line` instead, and keeps nothing of it.
func _drop_reply(line: String) -> void:
	var was_asked: bool = _asked
	_asked = false
	if was_asked:
		_replier().cancel()
	_finish(line)


func _finish(text: String) -> void:
	_forget_question()
	state = State.LISTENING
	reply_finished.emit(text)


func _forget_question() -> void:
	_question = ""
	_asked = false
	_raw = ""
	_shown = ""
	set_process(false)
