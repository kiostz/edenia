extends Node
## Automatic checks of the rules for talking together: lines as bytes, their pace, and whose
## turn it is with an NPC. A wrong result prints an error.

const TUNING: OnlineTuning = preload("res://online/online_tuning.tres")
const MESSAGE: int = 80
const ANSWER: int = 160
const SILENCE: float = 60.0
const TOM: int = 2
const MIA: int = 3

var _checks: int = 0
var _finished: bool = false
var _packet: TalkPacket = TalkPacket.new(MESSAGE, ANSWER)


func _ready() -> void:
	_check_packets()
	_check_lengths()
	_check_wrong()
	_check_pace()
	_check_order()
	_check_growing()
	_check_wishes()
	_check_turns()
	_check_silence()
	_finished = true
	print("talk rules: %d checks done" % _checks)


func _exit_tree() -> void:
	if not _finished:
		push_error("talk rules: the checks did not finish")


func _expect(passed: bool, what: String) -> void:
	_checks += 1
	if not passed:
		push_error("talk rules: " + what)


func _line(kind: TalkLine.Kind, text: String = "") -> TalkLine:
	return TalkLine.in_talk(kind, 0, text)


func _check_packets() -> void:
	for kind: TalkLine.Kind in TalkLine.Kind.values():
		for words: String in ["hi", "[b]é漢😀[/b]"]:
			var line: TalkLine = TalkLine.in_talk(kind, 7)
			line.sender = 2000000001
			if line.has_text():
				line.text = words
			line.is_by_ai = line.is_answer()
			var who: String = str(TalkLine.Kind.keys()[kind])
			var visitor: TalkLine = _packet.read_visitor(_packet.to_host(line), TOM)
			var host: TalkLine = _packet.read_host(_packet.from_host(line))
			_expect((visitor == null) == (kind == TalkLine.Kind.TURN_OF), who + " from a visitor")
			_expect((host == null) == (kind == TalkLine.Kind.WANTS_TURN), who + " from the host")
			if visitor != null:
				_expect(visitor.sender == TOM, who + ": a visitor names someone else")
			if host != null:
				_expect(host.sender == line.sender, who + ": the sender")
			for came: TalkLine in [visitor, host]:
				if came != null:
					_expect(
						came.kind == kind and came.npc == 7 and came.text == line.text
						and came.is_by_ai == line.is_by_ai, who + " there and back"
					)


func _length(kind: TalkLine.Kind, text: String) -> int:
	var came: TalkLine = _packet.read_visitor(_packet.to_host(_line(kind, text)), TOM)
	return -1 if came == null else came.text.length()


func _check_lengths() -> void:
	for letter: String in ["a", "😀"]:
		for kind: TalkLine.Kind in [TalkLine.Kind.SAID, TalkLine.Kind.ASKED]:
			_expect(_length(kind, letter.repeat(80)) == 80, "80 characters")
			_expect(_length(kind, letter.repeat(81)) == 80, "81 characters")
		for kind: TalkLine.Kind in [TalkLine.Kind.GROWING, TalkLine.Kind.ANSWERED]:
			_expect(_length(kind, letter.repeat(160)) == 160, "an answer of 160")
	_expect(_length(TalkLine.Kind.ANSWERED, "a".repeat(161)) == 160, "an answer of 161")
	_expect(_length(TalkLine.Kind.SAID, "") == -1, "no text")
	_expect(_length(TalkLine.Kind.SAID, " \n ") == -1, "spaces only")
	var came: TalkLine = _packet.read_visitor(_packet.to_host(TalkLine.said("a\nb")), TOM)
	_expect(came.text == "a b", "a line break")


func _check_wrong() -> void:
	var good: PackedByteArray = _packet.from_host(TalkLine.said("hi"))
	_expect(_packet.read_host(good) == null, "from nobody")
	_expect(_packet.read_visitor(PackedByteArray(), TOM) == null, "nothing")
	_expect(_packet.read_visitor(PackedByteArray([0, 0]), TOM) == null, "one byte short")
	_expect(_packet.read_host(PackedByteArray([0, 0, 0, 1, 0, 0])) == null, "one byte short, host")
	_expect(_packet.read_visitor(PackedByteArray([7, 0, 0, 65]), TOM) == null, "an unknown kind")
	var long: PackedByteArray = PackedByteArray([0, 0, 0])
	for index: int in 640:
		long.append(65)
	_expect(_packet.read_visitor(long, TOM) != null, "640 bytes")
	long.append(65)
	_expect(_packet.read_visitor(long, TOM) == null, "641 bytes")
	var broken: Array[PackedByteArray] = [
		[0x80], [0xC3], [0xC0, 0x80], [0xE2, 0x82], [0xE0, 0x80, 0x80], [0xED, 0xA0, 0x80],
		[0xF0, 0x80, 0x80, 0x80], [0xF4, 0x90, 0x80, 0x80], [0xFF], [65, 0, 66],
	]
	for words: PackedByteArray in broken:
		_expect(_packet.read_visitor(PackedByteArray([0, 0, 0]) + words, TOM) == null, "broken text %s" % words)
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 17
	for index: int in 1000:
		var bytes: PackedByteArray = PackedByteArray()
		for place: int in random.randi_range(0, 40):
			bytes.append(random.randi_range(0, 8 if place < 3 else 255))
		for line: TalkLine in [_packet.read_visitor(bytes, TOM), _packet.read_host(bytes)]:
			if line != null and line.has_text():
				_expect(not line.text.is_empty() and line.text.length() <= ANSWER, "a random message")


func _all(queue: TalkQueue, now: float) -> String:
	var found: PackedStringArray = PackedStringArray()
	var line: TalkLine = queue.next(now)
	while line != null:
		found.append(line.text if line.has_text() else str(TalkLine.Kind.keys()[line.kind]))
		line = queue.next(now)
	return ",".join(found)


func _check_pace() -> void:
	var queue: TalkQueue = TalkQueue.new(TUNING)
	queue.add(TalkLine.said("a"), 0.0)
	_expect(_all(queue, 0.0) == "a", "the first waits")
	queue.add(TalkLine.said("b"), 0.99)
	_expect(_all(queue, 0.99) == "", "0.99 s later")
	_expect(_all(queue, 1.0) == "b", "after its second")
	queue.add(_line(TalkLine.Kind.ASKED, "c"), 2.0)
	_expect(_all(queue, 2.0) == "c", "a question a second later")
	queue = TalkQueue.new(TUNING)
	var taken: int = 0
	var out: int = 0
	for index: int in 7:
		taken += int(queue.add(TalkLine.said(str(index)), 0.0))
		out += int(_all(queue, 0.0) != "")
	_expect(taken == 6 and out == 1, "7 at once: %d taken, %d out" % [taken, out])
	var text: String = ""
	for second: int in range(1, 9):
		text += _all(queue, second)
	_expect(text == "12345", "the waiting ones: " + text)
	var other: TalkQueue = TalkQueue.new(TUNING)
	other.add(TalkLine.said("mine"), 0.0)
	_expect(_all(other, 0.0) == "mine", "each player has their own second")


func _check_order() -> void:
	var queue: TalkQueue = TalkQueue.new(TUNING)
	queue.add(TalkLine.said("hi"), 0.0)
	_all(queue, 0.0)
	queue.add(_line(TalkLine.Kind.ASKED, "q"), 0.1)
	queue.add(_line(TalkLine.Kind.GROWING, "an"), 0.2)
	queue.add(_line(TalkLine.Kind.ANSWERED, "answer"), 0.3)
	queue.add(_line(TalkLine.Kind.ENDED), 0.4)
	_expect(_all(queue, 0.9) == "", "something overtakes a question")
	_expect(_all(queue, 1.0) == "q,answer,ENDED", "a question, its answer and the end")
	queue.add(_line(TalkLine.Kind.ASKED, "q2"), 2.0)
	_all(queue, 2.0)
	queue.add(_line(TalkLine.Kind.ANSWERED, "a2"), 2.5)
	_expect(_all(queue, 2.5) == "a2", "an answer waits for a second of its own")


func _check_growing() -> void:
	var queue: TalkQueue = TalkQueue.new(TUNING)
	var out: PackedStringArray = PackedStringArray()
	for index: int in 20:
		queue.add(_line(TalkLine.Kind.GROWING, str(index)), index * 0.05)
		var now: String = _all(queue, index * 0.05)
		if now != "":
			out.append(now)
	var last: String = _all(queue, 1.0)
	if last != "":
		out.append(last)
	_expect(out.size() >= 9 and out.size() <= 11, "20 growing texts in a second: %d" % out.size())
	_expect(out[-1] == "19", "the last growing text is lost")


func _check_wishes() -> void:
	var queue: TalkQueue = TalkQueue.new(TUNING)
	for index: int in 100:
		queue.add(_line(TalkLine.Kind.WANTS_TURN), 0.0)
		queue.add(_line(TalkLine.Kind.ENDED), 0.0)
	_expect(_all(queue, 0.0) == "WANTS_TURN,ENDED", "a flood of wishes")
	var count: int = 0
	for second: int in range(1, 30):
		count += int(_all(queue, second) != "")
	_expect(count == 7, "%d wishes waited" % count)


func _check_turns() -> void:
	var turns: TalkTurns = TalkTurns.new(SILENCE)
	_expect(turns.player_of(0) == TalkLine.NOBODY, "someone at the start")
	_expect(not turns.ask(0, TOM, 0.0) and not turns.end(0, TOM), "without the turn")
	_expect(turns.take(0, TOM, 0.0) and not turns.take(0, MIA, 0.0), "the first gets it")
	_expect(turns.take(0, TOM, 0.0) and turns.player_of(0) == TOM, "asked for twice")
	_expect(turns.take(1, MIA, 0.0), "two NPCs, a turn each")
	_expect(not turns.take(2, MIA, 0.0), "one player with two NPCs")
	_expect(not turns.ask(0, MIA, 1.0) and turns.ask(0, TOM, 1.0), "only the one in turn asks")
	_expect(not turns.ask(0, TOM, 1.0), "a second question before the answer")
	_expect(not turns.answer(0, MIA, false, 1.0), "someone else's answer")
	_expect(turns.answer(0, TOM, false, 1.0) and turns.answer(0, TOM, true, 1.0), "the answer")
	_expect(not turns.answer(0, TOM, true, 1.0), "a second answer")
	_expect(not turns.end(0, MIA) and turns.end(0, TOM), "only the one in turn ends it")
	_expect(turns.taken() == ([1] as Array[int]), "who is left")
	turns.end(1, MIA)
	_expect(turns.take(0, MIA, 2.0), "free again")


func _check_silence() -> void:
	var turns: TalkTurns = TalkTurns.new(SILENCE)
	turns.take(0, TOM, 0.0)
	_expect(turns.silent(59.9) == -1 and turns.silent(60.0) == 0, "silence from the start")
	turns.ask(0, TOM, 59.0)
	_expect(turns.silent(118.9) == -1, "a question begins the time anew")
	turns.answer(0, TOM, false, 100.0)
	_expect(turns.silent(159.9) == -1 and turns.silent(160.0) == 0, "an answer that stops growing")
	turns.answer(0, TOM, true, 120.0)
	_expect(turns.silent(179.9) == -1 and turns.silent(180.0) == 0, "after an answer")
