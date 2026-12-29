extends Node2D
## Automatic checks of a talk: what is sent, what is shown, the wait, blocked words, written
## replies, and what is remembered. A pretend replier answers when a check tells it to, so
## the result is always the same. A wrong result is a push_error(), which `smoke` catches.

const PretendReplier: GDScript = preload("res://npc/test/pretend_replier.gd")
const NPC: PackedScene = preload("res://npc/npc.tscn")
const TUNING: NpcTuning = preload("res://npc/npc_tuning.tres")
const REPLIES: WrittenReplies = preload("res://npc/kiostz_replies.tres")

var _checks: int = 0
var _finished: bool = false
var _talk: NpcTalk
var _ai: PretendReplier
var _kiostz: Npc
var _other: Npc
var _shown: Array[String] = []
var _done: Array[String] = []
var _sums: Array[String] = []
var _bad: String = ""


func _ready() -> void:
	_kiostz = _new_npc()
	_other = _new_npc()
	_bad = (load("res://npc/blocked_words.tres") as BlockedWords).words[0]
	_check_nearest()
	_check_blocked_words()
	_check_written_lines()
	_check_messages()
	_check_shown_text()
	_check_wait()
	_check_loading()
	_check_failures()
	_check_blocked()
	_check_ending()
	_check_memory()
	_check_other_npc()
	_check_without_ai()
	_finished = true
	print("npc talk: %d checks done" % _checks)


func _exit_tree() -> void:
	if not _finished:
		push_error("npc talk: the checks did not finish")


func _expect(passed: bool, what: String) -> void:
	_checks += 1
	if not passed:
		push_error("npc talk: " + what)


func _new_npc() -> Npc:
	var npc: Npc = NPC.instantiate() as Npc
	npc.sheet = load("res://npc/kiostz.tres") as NpcSheet
	npc.replies = REPLIES
	add_child(npc)
	return npc


## A new talk node with a pretend AI, or without any.
func _start(with_ai: bool = true) -> void:
	if _talk != null:
		_talk.free()
	_talk = NpcTalk.new()
	_talk.tuning = TUNING
	_talk.ai_tuning = (load("res://npc/ai_tuning.tres") as AiTuning).duplicate() as AiTuning
	_talk.ai_tuning.small_model = "missing.gguf"
	_talk.blocked = load("res://npc/blocked_words.tres") as BlockedWords
	add_child(_talk)
	_talk.set_key_names(KeyNames.of(get_node(^"/root/Settings") as GameSettings))
	_talk.reply_changed.connect(func(text: String) -> void: _shown.append(text))
	_talk.reply_finished.connect(func(text: String) -> void: _done.append(text))
	_talk.summary_written.connect(func(_npc: Npc, text: String) -> void: _sums.append(text))
	_shown.clear()
	_done.clear()
	_sums.clear()
	if with_ai:
		_ai = PretendReplier.new()
		_talk.add_child(_ai)
		_talk.use_replier(_ai)


func _expect_done(wanted: Array[String], what: String) -> void:
	_expect(_done == wanted, "%s: finished %s, not %s" % [what, _done, wanted])


func _check_nearest() -> void:
	var both: Array[Npc] = [_kiostz, _other]
	_kiostz.position = Vector2(60.0, 0.0)
	_other.position = Vector2(-50.0, 0.0)
	_expect(TalkButton.nearest(Vector2.ZERO, both, 96.0) == _other, "nearest of 50 and 60")
	_kiostz.position = Vector2(96.0, 0.0)
	_expect(TalkButton.nearest(Vector2.ZERO, [_kiostz] as Array[Npc], 96.0) == _kiostz, "96 is out of reach")
	_kiostz.position = Vector2(97.0, 0.0)
	_expect(TalkButton.nearest(Vector2.ZERO, [_kiostz] as Array[Npc], 96.0) == null, "97 is in reach")
	_expect(TalkButton.nearest(Vector2.ZERO, [] as Array[Npc], 96.0) == null, "nobody near")


func _check_blocked_words() -> void:
	var list: BlockedWords = BlockedWords.new()
	list.words = PackedStringArray(["bosse"])
	for text: String in ["bosse", "BOSSE", "you Bosse.", "(bosse)", "b0sse", "bo$$e", "bos5e", "Boss3!", "boss\u200bbosse bosse"]:
		_expect(list.holds(text), "%s isn't blocked" % text)
	for text: String in ["", "boss", "embosse", "bossed", "bosses are big", "it's 5 o'clock"]:
		_expect(not list.holds(text), "%s is blocked" % text)


func _check_written_lines() -> void:
	var questions: Array[String] = [
		"how do I walk?", "How can I JUMP", "where is the cave?", "can I swim in the lake", "what is this village",
		"tell me about the statues", "how do I chat with friends", "where is the menu?",
	]
	for index: int in questions.size():
		_expect(REPLIES.line_for(questions[index]) == REPLIES.lines[index], "the line for: " + questions[index])
	_expect(REPLIES.line_for("who won the war?") == REPLIES.other, "a question that fits nothing")
	_expect(REPLIES.line_for("jump over the water pool?") == REPLIES.lines[3], "two words win over one")
	_expect(REPLIES.line_for("jump cave") == REPLIES.lines[1], "the first of equals")


func _check_messages() -> void:
	_start()
	_expect(not _talk.send("hi"), "a message without a talk is sent")
	_talk.begin(_kiostz)
	for text: String in ["", "  \n ", "a".repeat(81)]:
		_expect(not _talk.send(text), "%d characters are sent" % text.length())
	for text: String in ["a", "a".repeat(80)]:
		_expect(_talk.send(text), "%d characters aren't sent" % text.length())
		_expect(not _talk.send("b"), "a second message during a reply")
		_ai.words_written.emit("Hello ")
		_expect(not _talk.send("b"), "a second message while it is written")
		_ai.finish("Hello.")
	_expect(_ai.asked == (["a", "a".repeat(80)] as Array[String]), "asked %s" % [_ai.asked])
	_expect_done(["Hello.", "Hello."], "two replies")


func _check_shown_text() -> void:
	_start()
	_talk.begin(_kiostz)
	_talk.send("hi")
	for words: String in ["Hel", "lo", " wor", "ld", " and", " all."]:
		_ai.words_written.emit(words)
	_expect(_shown == (["Hello", "Hello world", "Hello world and"] as Array[String]), "shown %s" % [_shown])
	_ai.finish("Hello world and all.")
	_expect_done(["Hello world and all."], "the whole reply")


func _check_wait() -> void:
	var lost: String = REPLIES.lost_thought
	_start()
	_talk.begin(_kiostz)
	_talk.send("one")
	_talk.advance(9.99)
	_expect_done([], "after 9.99 seconds")
	_talk.advance(0.02)
	_expect_done([lost], "after 10.01 seconds")
	_expect(_ai.cancels == 1, "the late reply isn't canceled")
	_ai.words_written.emit("Late ")
	_expect(_shown.is_empty(), "late words are shown")
	_expect(_talk.send("two"), "nothing can be sent after a lost thought")
	_expect(_ai.asked.size() == 1, "asked while the replier is busy")
	_ai.words_written.emit("Late ")
	_expect(_shown.is_empty(), "late words became the next reply")
	_ai.be_ready()
	_expect(_ai.asked == (["one", "two"] as Array[String]), "the next question isn't asked")
	_talk.advance(9.99)
	_ai.words_written.emit("So ")
	_talk.advance(60.0)
	_ai.finish("So late.")
	_expect_done([lost, "So late."], "a first word at 9.99")
	_talk.send("three")
	_ai.finish("")
	_expect_done([lost, "So late.", lost], "an empty reply")


func _check_loading() -> void:
	_start()
	_ai.ready_now = false
	_talk.begin(_kiostz)
	_talk.send("hi")
	_expect(_ai.asked.is_empty(), "asked while loading")
	_ai.be_ready()
	_expect(_ai.opened == 1 and _ai.asked == (["hi"] as Array[String]), "not asked after loading")
	_ai.answer("Hello.")
	_expect_done(["Hello."], "a reply after loading")
	# Never ready in time.
	_start()
	_ai.ready_now = false
	_talk.begin(_kiostz)
	_talk.send("hi")
	_talk.advance(10.01)
	_ai.be_ready()
	_expect_done([REPLIES.lost_thought], "loading takes too long")
	_expect(_ai.asked.is_empty(), "a question that was given up is asked")


## Written replies have a pause; the checks jump over it.
func _written_reply() -> void:
	(_talk.get_child(0) as WrittenReplier).advance(TUNING.written_pause + 0.01)


func _check_failures() -> void:
	for when: String in ["loading", "waiting", "writing"]:
		_start()
		var states: Array[bool] = []
		_talk.ai_changed.connect(func(on: bool) -> void: states.append(on))
		_ai.ready_now = when != "loading"
		_talk.begin(_kiostz)
		_talk.send("how do I jump?")
		if when == "writing":
			_ai.words_written.emit("You can ")
		_ai.failed.emit("check: " + when)
		_expect(states == ([false] as Array[bool]) and not _talk.uses_ai(), when + ": still counts as AI")
		_written_reply()
		_expect(_done.size() == 1 and _done[0].contains("to jump"), "%s: a written reply, got %s" % [when, _done])
		_talk.send("where is the cave?")
		_written_reply()
		_expect(_done.size() == 2 and _done[1] == REPLIES.lines[2], when + ": the next reply isn't written")
		var asked: int = _ai.asked.size()
		_talk.end()
		_talk.begin(_kiostz)
		_talk.send("hi")
		_expect(_ai.asked.size() == asked, when + ": the AI is asked in the next talk")


func _check_blocked() -> void:
	var line: String = REPLIES.blocked
	_start()
	_talk.begin(_kiostz)
	_expect(_talk.send("you " + _bad), "a blocked message is refused")
	_expect_done([line], "a blocked message")
	_expect(_ai.asked.is_empty(), "the AI got a blocked message")
	_talk.send("hi")
	for words: String in ["You ", _bad.left(2), _bad.substr(2), " are"]:
		_ai.words_written.emit(words)
	_expect(_shown == (["You"] as Array[String]), "shown before a blocked word: %s" % [_shown])
	_expect_done([line, line], "a blocked word in the reply")
	_expect(_ai.cancels == 1, "a blocked reply goes on")
	_ai.be_ready()
	_talk.send("hi")
	_ai.answer("You " + _bad)
	_expect(_shown == (["You", "You"] as Array[String]), "a blocked last word is shown: %s" % [_shown])
	_expect_done([line, line, line], "a blocked last word")
	_expect(_ai.talk.is_empty(), "a blocked reply is remembered")


func _check_ending() -> void:
	_start()
	_talk.begin(_kiostz)
	_talk.send("one")
	_talk.end()
	_talk.end()
	_expect(_ai.cancels == 1 and _ai.stops == 0, "ended before the first word")
	_expect_done([], "ended before the first word")
	# Again at once, while the replier is still busy.
	_talk.begin(_kiostz)
	_talk.send("two")
	_ai.words_written.emit("Old words ")
	_expect(_shown.is_empty(), "old words are shown in a new talk")
	_ai.be_ready()
	_expect(_ai.asked == (["one", "two"] as Array[String]), "asked %s" % [_ai.asked])
	_ai.words_written.emit("New words here")
	_talk.end()
	_expect(_ai.stops == 1, "ended during a reply")
	_expect_done(["New words"], "what is shown at the end stays")
	_ai.finish("New words here")
	_expect_done(["New words"], "a reply that finishes after the end")


func _exchange(text: String) -> void:
	_talk.send(text)
	_ai.answer("Reply.")


func _check_memory() -> void:
	_start()
	_talk.begin(_kiostz)
	_talk.end()
	_expect(_ai.sums == 0, "a talk without an exchange is summed up")
	_talk.begin(_kiostz)
	_exchange("one")
	_talk.end()
	_expect(_ai.sums == 1, "a talk isn't summed up")
	# Back before it is ready.
	_talk.begin(_kiostz)
	_talk.send("two")
	_expect(_ai.cancels == 1 and _ai.asked.size() == 1, "the summary isn't broken off")
	_ai.be_ready()
	_expect(_ai.talk.size() == 2 and _ai.summaries[-1] == "", "the last messages aren't used")
	_ai.answer("Reply.")
	_talk.end()
	_ai.sum_up("Likes caves.")
	_expect(_sums == (["Likes caves."] as Array[String]), "the summary isn't reported")
	_talk.begin(_kiostz)
	_expect(_ai.talk.is_empty() and _ai.summaries[-1] == "Likes caves.", "the summary isn't used")
	_exchange("three")
	_talk.end()
	for text: String in ["", "Is a " + _bad]:
		_ai.sum_up(text)
		_talk.begin(_kiostz)
		_expect(_ai.talk.size() == 2 and _ai.summaries[-1] == "Likes caves.", "after the summary '%s'" % text)
		_talk.end()
	_ai.sum_up("Likes caves and water.")
	_talk.begin(_kiostz)
	_expect(_ai.talk.is_empty() and _ai.summaries[-1] == "Likes caves and water.", "the second summary isn't used")
	_expect(_sums.size() == 2, "an unusable summary is reported")


func _check_other_npc() -> void:
	_start()
	_talk.begin(_kiostz)
	_exchange("one")
	_talk.end()
	_talk.begin(_other)
	_ai.be_ready()
	_expect(_ai.talk.is_empty(), "another NPC knows the talk")
	_talk.end()
	_talk.begin(_kiostz)
	_expect(_ai.talk.size() == 2, "the talk before another NPC is lost")


func _check_without_ai() -> void:
	_start(false)
	_expect(not _talk.uses_ai(), "a missing model counts as AI")
	_talk.begin(_kiostz)
	_talk.send("how do I jump?")
	_expect_done([], "a written reply comes without a pause")
	_talk.end()
	_written_reply()
	_expect_done([], "a written reply after the end")
	_talk.begin(_kiostz)
	_talk.send("how do I jump?")
	_written_reply()
	_expect(_done.size() == 1 and _done[0].begins_with("Press Space to jump."), "without a model: %s" % [_done])
	_talk.free()
