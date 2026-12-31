extends Node
## Automatic checks of what an AI model's reply may look like and of the talk around it. A
## pretend add-on answers, so no model is needed and the result is always the same. A wrong
## result is a push_error(), which `smoke` catches.

## Has the add-on's methods and signals and does what a check tells it to.
class PretendEngine:
	extends Node
	signal loaded(seconds: float)
	signal load_failed(reason: String)
	signal prepared(milliseconds: float)
	signal words_written(words: String)
	signal reply_finished(numbers: Dictionary)
	signal reply_failed(reason: String)
	var messages: Array[Dictionary] = []
	var sheet: String = ""
	var stops: int = 0
	var unloads: int = 0

	func load_model(_path: String, _options: Dictionary) -> bool:
		return true

	func prepare(text: String) -> bool:
		sheet = text
		return true

	func ask(list: Array[Dictionary]) -> bool:
		messages = list
		return true

	func stop() -> void:
		stops += 1

	func unload() -> void:
		unloads += 1

	func answer(text: String) -> void:
		words_written.emit(text)
		reply_finished.emit({})

const FOLDER: String = "user://test_ai_models"
const FILE: String = "pretend.gguf"

var _checks: int = 0
var _finished: bool = false
var _tuning: AiTuning = AiTuning.new()
var _engine: PretendEngine = PretendEngine.new()
var _replier: AiReplier = AiReplier.new()
var _reply: String = ""
var _failures: PackedStringArray = PackedStringArray()


func _ready() -> void:
	_check_clean()
	_check_cut()
	_check_is_full()
	_make_file()
	_tuning.model_folder = FOLDER
	add_child(_replier)
	_replier.use_engine(_engine)
	_replier.replied.connect(func(text: String, _numbers: Dictionary) -> void: _reply = text)
	_replier.failed.connect(func(reason: String) -> void: _failures.append(reason))
	_check_start()
	_check_messages()
	_check_stop()
	_check_exchanges()
	_check_repeats()
	_check_failures()
	_check_summary()
	_check_open_talk()
	_check_device()
	_check_kiostz()
	_finished = true
	print("ai replier: %d checks done" % _checks)


func _exit_tree() -> void:
	DirAccess.remove_absolute(FOLDER.path_join(FILE))
	DirAccess.remove_absolute(FOLDER)
	if not _finished:
		push_error("ai replier: the checks did not finish")


func _expect(passed: bool, what: String) -> void:
	_checks += 1
	if not passed:
		push_error("ai replier: " + what)


func _expect_text(got: String, wanted: String, what: String) -> void:
	_expect(got == wanted, "%s: got \"%s\" (%d), not \"%s\" (%d)" % [what, got, got.length(), wanted, wanted.length()])


func _make_file() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var file: FileAccess = FileAccess.open(FOLDER.path_join(FILE), FileAccess.WRITE)
	file.store_string("pretend")
	file.close()


## A sentence of exactly `length` characters, in words of four letters.
func _sentence(length: int) -> String:
	return "word ".repeat(length).left(length - 2) + "d."


func _check_clean() -> void:
	_expect_text(ReplyText.clean(" a\nb\tc   d \r\n"), "a b c d", "clean")
	_expect_text(ReplyText.clean(" \n "), "", "clean, nothing left")
	_expect_text(ReplyText.clean("\"Hi there!"), "Hi there!", "clean, a quote mark in front")
	_expect_text(ReplyText.clean("\"Hi.\" Bye."), "Hi. Bye.", "clean, a quoted start")
	_expect_text(ReplyText.clean("A \"big\" cave."), "A \"big\" cave.", "clean, a quoted word")


func _check_cut() -> void:
	_expect_text(ReplyText.cut("", _tuning), "", "cut, empty")
	_expect_text(ReplyText.cut(_sentence(160), _tuning), _sentence(160), "cut, 160 characters")
	var cut: String = ReplyText.cut("word ".repeat(32) + "a", _tuning)
	_expect_text(cut, "word ".repeat(31) + "word…", "cut, 161 characters in one sentence")
	_expect(cut.length() == 160, "cut, a whole word that just fits is kept")
	_expect_text(ReplyText.cut(_sentence(90) + " " + _sentence(70), _tuning), _sentence(90), "cut, 161 with an end at 90")
	_expect_text(ReplyText.cut(_sentence(90) + " " + _sentence(69), _tuning), _sentence(90) + " " + _sentence(69), "cut, 160 in two sentences")
	_expect_text(ReplyText.cut("One. Two! Three?", _tuning), "One. Two!", "cut, 3 sentences")
	_expect_text(ReplyText.cut("a".repeat(200), _tuning), "a".repeat(159) + "…", "cut, one long word")
	_expect_text(ReplyText.cut("It is 3.5 squares.", _tuning), "It is 3.5 squares.", "cut, a number with a point")


func _check_is_full() -> void:
	_expect(not ReplyText.is_full("One.", _tuning), "full after 1 sentence")
	_expect(ReplyText.is_full("One. Two.", _tuning), "not full after 2 sentences")
	_expect(not ReplyText.is_full("One. It is 3.", _tuning), "full in the middle of a number")
	_expect(ReplyText.is_full("One. It is 3. Go", _tuning), "not full after a number that ends a sentence")
	_expect(not ReplyText.is_full("a".repeat(160), _tuning), "full at 160 characters")
	_expect(ReplyText.is_full("a".repeat(161), _tuning), "not full at 161 characters")


func _check_start() -> void:
	var sheet: NpcSheet = NpcSheet.new()
	sheet.personality = "You are a check."
	_expect(not _replier.ask("hi"), "a question is taken before a model is loaded")
	_replier.start(sheet, _tuning, "missing.gguf")
	_expect(_failures.size() == 1 and _failures[0].contains("missing.gguf"), "a missing model isn't named")
	_expect(_replier.state == AiReplier.State.OFF, "it loads a missing model")
	_replier.start(sheet, _tuning, FILE)
	_expect(not _replier.ask("hi"), "a question is taken while the model loads")
	_engine.loaded.emit(1.0)
	_expect(_engine.sheet == sheet.text(), "the sheet isn't read ahead")
	_expect(not _replier.ask("hi"), "a question is taken while the sheet is read")
	_engine.prepared.emit(1.0)
	_expect(_replier.state == AiReplier.State.READY, "not ready after the sheet is read")


func _check_messages() -> void:
	_expect(not _replier.ask(""), "an empty message is sent")
	_expect(not _replier.ask(" \n "), "a message of spaces is sent")
	_expect(not _replier.ask("a".repeat(81)), "81 characters are sent")
	_expect(_replier.ask("a"), "1 character isn't sent")
	_expect(not _replier.ask("b"), "a question is taken during a reply")
	_engine.answer("Yes.")
	_expect_text(_reply, "Yes.", "the reply")
	_expect(_replier.ask("a".repeat(80)), "80 characters aren't sent")
	_engine.answer("Yes.")


func _check_stop() -> void:
	_replier.new_talk()
	_engine.stops = 0
	_replier.ask("hi")
	_engine.words_written.emit("One. Two.")
	_expect(_engine.stops == 1, "a full reply isn't stopped")
	_engine.reply_finished.emit({})
	_replier.ask("hi")
	_engine.words_written.emit("I was say")
	_replier.stop()
	_expect(_engine.stops == 2, "stop() doesn't reach the add-on")
	_engine.reply_finished.emit({})
	_expect_text(_reply, "I was say", "a stopped reply")
	_replier.stop()
	_expect(_engine.stops == 2, "stop() between replies reaches the add-on")


## The model likes to copy a sentence it reads in the talk, and then does so for good.
func _check_repeats() -> void:
	const OLD: String = "I am Kiostz, a friendly guide."
	var shown: Array[String] = [""]
	var on_words: Callable = func(words: String) -> void: shown[0] += words
	_replier.words_written.connect(on_words)
	_replier.new_talk()
	_replier.ask("you are a fool")
	_engine.answer("I am not a fool. " + OLD)
	_reply = ""
	shown[0] = ""
	_engine.stops = 0
	_replier.ask("say something else")
	for words: String in ["I am ", "Kiostz, ", "a friendly guide."]:
		_engine.words_written.emit(words)
	_expect(shown[0] == "" and _engine.stops == 1, "a repeated sentence is shown: " + shown[0])
	_engine.reply_finished.emit({})
	_expect(_reply == "" and _engine.messages.size() == 2, "it isn't asked again without the talk")
	_expect_text(_engine.messages[-1]["text"], "say something else", "asked again")
	_engine.answer("I am Kiostz and I like the red roof.")
	_expect_text(_reply, "I am Kiostz and I like the red roof.", "the second try")
	_expect_text(shown[0], _reply, "the second try as shown")
	_expect(_replier.messages().size() == 4, "the talk after a second try")
	# A second sentence that repeats is left out.
	shown[0] = ""
	_replier.ask("are you stupid?")
	_engine.answer("Not at all, my friend. " + OLD)
	_expect_text(_reply, "Not at all, my friend.", "a repeated second sentence")
	_expect(not shown[0].contains("Kiostz"), "a repeated second sentence is shown")
	# The same start, but going on differently, is shown whole.
	shown[0] = ""
	_replier.ask("who?")
	_engine.words_written.emit("I am Kiostz, a ")
	_expect_text(shown[0], "", "the start of an old sentence")
	_engine.words_written.emit("fan of caves.")
	_engine.reply_finished.emit({})
	_expect_text(shown[0], "I am Kiostz, a fan of caves.", "a new end")
	# The same question may get the same reply, but the talk doesn't fill up with it.
	var size: int = _replier.messages().size()
	_replier.ask("who?")
	_engine.answer("I am Kiostz, a fan of caves.")
	_engine.answer("I am Kiostz, a fan of caves.")
	_expect_text(_reply, "I am Kiostz, a fan of caves.", "the same reply twice")
	_expect(_replier.is_ready() and _replier.messages().size() == size, "a repeated reply is kept in the talk")
	_replier.forget_last()
	_expect(_replier.messages().size() == size, "forget_last takes an older exchange")
	# Ended by the player: no second try.
	_replier.ask("who?")
	_engine.words_written.emit("I am Kiostz, a fan of caves.")
	_replier.stop()
	_engine.reply_finished.emit({})
	_expect(_replier.is_ready(), "asked again after the player ended the talk")
	_replier.words_written.disconnect(on_words)


## What the model gets to read after `count` finished exchanges.
func _check_exchanges() -> void:
	for wanted: Vector2i in [Vector2i(0, 0), Vector2i(5, 5), Vector2i(6, 6), Vector2i(7, 4), Vector2i(9, 6), Vector2i(10, 4)]:
		_replier.new_talk()
		for i: int in wanted.x:
			_replier.ask("question %d" % i)
			_engine.answer("Reply.")
		_replier.ask("last")
		var got: Array[Dictionary] = _engine.messages
		_expect(got.size() == wanted.y * 2 + 2, "after %d exchanges the model reads %d messages, not %d" % [wanted.x, got.size(), wanted.y * 2 + 2])
		_expect(got[0]["role"] == "system" and got[1]["role"] == "user" and got[-1]["text"] == "last", "wrong order after %d exchanges" % wanted.x)
		if wanted.y > 0:
			_expect(got[-3]["text"] == "question %d" % (wanted.x - 1), "the newest exchange is missing after %d" % wanted.x)
		_engine.answer("Reply.")


func _check_failures() -> void:
	_failures.clear()
	_replier.ask("hi")
	_engine.reply_failed.emit("broken")
	_expect(_failures == PackedStringArray(["broken"]), "a failed reply isn't reported")
	_expect(_replier.ask("hi"), "no question can be asked after a failed reply")
	_engine.answer("")
	_expect_text(_reply, "", "an empty reply")
	var unloads: int = _engine.unloads
	_replier.close()
	_expect(_engine.unloads == unloads + 1, "the model isn't freed")
	_replier.start(NpcSheet.new(), _tuning, FILE)
	_engine.load_failed.emit("too little memory")
	_expect(_failures[-1] == "too little memory" and _replier.state == AiReplier.State.OFF, "a failed start isn't reported")


func _start_again() -> void:
	_replier.start(NpcSheet.new(), _tuning, FILE)
	_engine.loaded.emit(1.0)
	_engine.prepared.emit(1.0)


func _check_summary() -> void:
	var sums: Array[String] = []
	_replier.summarized.connect(func(text: String) -> void: sums.append(text))
	_start_again()
	_expect(not _replier.summarize(), "an empty talk is summed up")
	_replier.ask("hi")
	_engine.answer("Hello.")
	_reply = ""
	_expect(_replier.summarize() and not _replier.is_ready(), "a talk isn't summed up")
	_expect(_engine.messages.size() == 4 and _engine.messages[-1]["text"] == _tuning.summary_request, "what is asked for a summary")
	_engine.answer(_sentence(200))
	_expect(sums == ([_sentence(200)] as Array[String]) and _reply == "", "a summary of 200 characters")
	_expect(_replier.messages().size() == 2, "the summary became part of the talk")
	_replier.summarize()
	_engine.stops = 0
	_engine.answer("word ".repeat(40) + "a")
	_expect(sums[-1].length() <= 200 and sums[-1].ends_with("…"), "a summary of 201 characters is cut")
	_expect(_engine.stops == 1, "a summary over 200 isn't stopped")
	_replier.summarize()
	_replier.cancel()
	_engine.answer("late")
	_expect(sums.size() == 2 and _replier.is_ready(), "a canceled summary is reported")


func _check_open_talk() -> void:
	_start_again()
	var talk: Array[Dictionary] = []
	_replier.open_talk("new sheet", "Likes caves.", talk)
	_expect(not _replier.is_ready() and _engine.sheet == "new sheet", "another sheet isn't read")
	_engine.prepared.emit(1.0)
	_replier.open_talk("new sheet", "Likes caves.", talk)
	_expect(_replier.is_ready(), "the same sheet is read again")
	for i: int in 7:
		_replier.ask("question %d" % i)
		var first: String = _engine.messages[1]["text"]
		_expect(first.contains("Likes caves.") and first.contains("question 0"), "question %d: the summary isn't in front" % i)
		_engine.answer("Reply.")
	_replier.ask("last")
	var front: String = _engine.messages[1]["text"]
	_expect(_engine.messages.size() == 10 and front.contains("Likes caves."), "the summary went with the oldest exchanges")
	var oldest: String = _replier.messages()[0]["text"]
	_expect(not oldest.contains("Likes caves."), "the summary is stored in the talk")
	_reply = ""
	_replier.cancel()
	_engine.answer("late")
	_expect(_reply == "" and _replier.messages().size() == 8 and _replier.is_ready(), "a canceled reply is kept")
	_replier.forget_last()
	_expect(_replier.messages().size() == 6, "forget_last")


func _check_device() -> void:
	_expect(AiReplier.is_enough(1500 * 1048576, 1500), "1500 MB is too little")
	_expect(not AiReplier.is_enough(1499 * 1048576, 1500), "1499 MB is enough")
	_expect(AiReplier.is_enough(-1, 1500), "unknown memory is too little")
	_expect_text(AiReplier.find_model(_tuning, FILE), FOLDER.path_join(FILE), "the model's place")
	_expect_text(AiReplier.find_model(_tuning, "missing.gguf"), "", "the place of a missing model")
	# The folder beside the program can be reached by a path from there.
	var beside: AiTuning = _tuning.duplicate() as AiTuning
	var program: String = OS.get_executable_path().get_base_dir()
	var ups: String = "../".repeat(program.count("/"))
	beside.folder_beside_program = ups + ProjectSettings.globalize_path(FOLDER).get_slice(":/", 1)
	beside.model_folder = "user://none"
	_expect(not AiReplier.find_model(beside, FILE).is_empty(), "a model beside the program isn't found")


## The real sheet and numbers are the ones the plan names.
func _check_kiostz() -> void:
	var sheet: NpcSheet = load("res://npc/kiostz.tres")
	var words: int = sheet.text().split(" ", false).size()
	_expect(sheet.npc_name == "Kiostz" and words > 150 and words < 400, "Kiostz's sheet has %d words" % words)
	var names: Dictionary[String, String] = KeyNames.of(get_node(^"/root/Settings") as GameSettings)
	names["jump"] = "K"
	var text: String = sheet.text(names)
	_expect(text.contains("Jump with K.") and not text.contains("{"), "the sheet's keys")
	var replies: WrittenReplies = load("res://npc/kiostz_replies.tres")
	_expect(replies.words.size() == 8 and replies.lines.size() == 8, "Kiostz has %d written replies" % replies.lines.size())
	for line: String in Array(replies.lines) + [replies.other, replies.lost_thought, replies.blocked]:
		_expect(not line.format(names).contains("{") and line.format(names).length() <= 160, "written reply: " + line)
	_expect(replies.line_for("How do I jump?").format(names).contains("Press K"), "the jump line")
	var tuning: AiTuning = load("res://npc/ai_tuning.tres")
	_expect(tuning.model_options(7)["seed"] == 7 and not tuning.model_options().has("seed"), "the seed")
	_expect(tuning.exchanges_dropped <= tuning.exchanges_kept, "more exchanges are dropped than kept")
