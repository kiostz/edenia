extends Node
## Automatic checks of talking together: one host and three visitors, each with a whole level
## of their own, and messages that take their time. A wrong result prints an error.

const PretendReplier: GDScript = preload("res://npc/test/pretend_replier.gd")
const SPEED: int = 8
const SECOND: int = 60
## The most ticks a message takes: 300 ms.
const LATE: int = 18
const NPC: int = 0

var _checks: int = 0
var _finished: bool = false
var _group: MadeUpGroup
var _ann: MadeUpGroup.Copy
var _tom: MadeUpGroup.Copy
var _bea: MadeUpGroup.Copy
var _cleo: MadeUpGroup.Copy


func _ready() -> void:
	_run.call_deferred()


func _exit_tree() -> void:
	if not _finished:
		push_error("shared talk: the checks did not finish")


func _run() -> void:
	await _check_alone()
	await _begin()
	await _check_chat()
	await _check_talk()
	await _check_own_ai()
	await _check_one_at_a_time()
	await _check_silence()
	await _check_end_early()
	await _check_too_late()
	await _check_mute()
	await _check_nonsense()
	await _check_newcomer()
	await _check_leaving()
	await _end()
	_finished = true
	print("shared talk: %d checks done" % _checks)


func _expect(passed: bool, what: String) -> void:
	_checks += 1
	if not passed:
		push_error("shared talk: " + what)


func _begin() -> void:
	_group = MadeUpGroup.new()
	add_child(_group)
	_group.run_fast(SPEED, 17)
	_group.most_late = LATE
	_ann = _group.add("Ann")
	_tom = _group.add("Tom")
	_bea = _group.add("Bea")
	_cleo = _group.add("Cleo")
	await _group.all_loaded()
	await _stand_by_npc()


func _stand_by_npc() -> void:
	for copy: MadeUpGroup.Copy in _group.copies:
		var at: Vector2 = _npc(copy).position + Vector2(-60.0 + 30.0 * _group.copies.find(copy), 50.0)
		if copy == _group.host():
			copy.player.put_at(at, 0.0)
		else:
			_group.host().others.put(copy.id, at)
	await _group.settle()


func _end() -> void:
	# A level finishes putting itself together in its first frame.
	await get_tree().process_frame
	_group.end()
	_group.free()
	await get_tree().physics_frame


func _npc(copy: MadeUpGroup.Copy) -> Npc:
	return copy.hud.npcs[NPC]


func _panel(copy: MadeUpGroup.Copy) -> String:
	return copy.hud._chat_panel._list.get_parsed_text()


func _count(copy: MadeUpGroup.Copy, line: String) -> int:
	return _panel(copy).split("\n").count(line)


func _shown(bubble: SpeechBubble) -> String:
	var found: PackedStringArray = PackedStringArray()
	for message: SpeechBubble.Message in bubble._shown:
		found.append(message.label.text)
	return " | ".join(found)


## What stands over `who` on the screen of `copy`.
func _over(copy: MadeUpGroup.Copy, who: MadeUpGroup.Copy) -> String:
	if copy == who:
		return _shown(copy.player._bubble)
	return _shown(copy.others._others[who.id].figure._bubble)


func _over_npc(copy: MadeUpGroup.Copy) -> String:
	return _shown(_npc(copy)._bubble)


func _say(copy: MadeUpGroup.Copy, text: String) -> void:
	copy.hud._on_chat_message_posted(1, text)


func _press_talk(copy: MadeUpGroup.Copy) -> void:
	copy.hud._talk_button.update()
	copy.hud._talk_button._choose()


func _ask(copy: MadeUpGroup.Copy, text: String) -> void:
	copy.hud._on_talk_message_posted(text)


func _end_talk(copy: MadeUpGroup.Copy) -> void:
	if copy.hud._talking_to != null:
		copy.hud._chat_field.toggle()


func _is_talking(copy: MadeUpGroup.Copy) -> bool:
	return copy.hud._talking_to != null


func _button(copy: MadeUpGroup.Copy) -> String:
	copy.hud._talk_button.update()
	return copy.hud._talk_button._text.text


func _covers(copy: MadeUpGroup.Copy) -> bool:
	var button: Control = copy.hud._talk_button._box
	var box: Control = _npc(copy)._bubble._shown[0].box
	return not button.visible or button.get_global_rect().intersects(box.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, box.size))


func _check_chat() -> void:
	_say(_ann, "hello")
	_say(_tom, "[b]hi[/b]")
	_expect(_over(_tom, _tom) == "[b]hi[/b]" and _count(_tom, "Tom: [b]hi[/b]") == 1, "the own line waits")
	await _group.settle()
	for copy: MadeUpGroup.Copy in _group.copies:
		_expect(_over(copy, _ann) == "hello", "%s: over the host" % copy.session.own_name())
		_expect(_over(copy, _tom) == "[b]hi[/b]", "%s: over a visitor" % copy.session.own_name())
		_expect(_over(copy, _bea) == "", "%s: over someone silent" % copy.session.own_name())
		_expect(
			_count(copy, "Ann: hello") == 1 and _count(copy, "Tom: [b]hi[/b]") == 1,
			"%s: the panel says %s" % [copy.session.own_name(), _panel(copy)]
		)
	_say(_tom, "one")
	_say(_tom, "two")
	await _group.pass_ticks(LATE * 2 + 4)
	_expect(_count(_bea, "Tom: two") == 0, "two in a second")
	await _group.pass_ticks(SECOND + LATE)
	_expect(_count(_bea, "Tom: one") == 1 and _count(_bea, "Tom: two") == 1, "the second is lost")
	_expect(_panel(_bea).find("one") < _panel(_bea).find("two"), "the second came first")


func _check_talk() -> void:
	for copy: MadeUpGroup.Copy in [_tom, _ann]:
		var who: String = copy.session.own_name()
		_press_talk(copy)
		_expect(_is_talking(copy) == (copy == _ann), who + ": the field before the turn")
		await _group.settle()
		_expect(_is_talking(copy), who + ": no turn")
		_ask(copy, "where is the cave?")
		await _group.pass_ticks(LATE * 2 + 4)
		var answer: String = ""
		for each: MadeUpGroup.Copy in _group.copies:
			_expect(_over(each, copy).ends_with("where is the cave?"), who + ": the question")
			_expect(_count(each, who + ": where is the cave?") == 1, who + ": the question in the panel")
		await _group.pass_ticks(SECOND + LATE * 2)
		answer = _over_npc(copy)
		_expect(answer.length() > 1, who + ": no answer")
		for each: MadeUpGroup.Copy in _group.copies:
			_expect(_over_npc(each) == answer, "%s: %s sees %s" % [who, each.session.own_name(), _over_npc(each)])
			_expect(_count(each, "Kiostz: " + answer) >= 1, who + ": the answer in the panel")
			if each != copy:
				_button(each)
				_expect(not each.hud._talk_button._box.visible, who + ": the grey button covers the answer")
		_end_talk(copy)
		_expect(_over_npc(copy) == "", who + ": the own answer stays")
		await _group.settle()
		_expect(_over_npc(_bea) == answer, who + ": the answer goes at once for others")
		_expect(_button(_bea).ends_with("Talk") and not _covers(_bea), who + ": Talk covers the answer")
		await _group.pass_ticks(SECOND * 6)
		_expect(_over_npc(_bea) == "", who + ": the answer stays for others")


## Tom's device runs an AI, whose words come one by one.
func _check_own_ai() -> void:
	var ai: PretendReplier = PretendReplier.new()
	_tom.level.add_child(ai)
	_tom.hud._talk.use_replier(ai)
	_expect(not _npc(_bea)._label.text.contains("AI"), "an AI before its first answer")
	_press_talk(_tom)
	await _group.settle()
	_ask(_tom, "hi")
	await _group.settle()
	for copy: MadeUpGroup.Copy in _group.copies:
		_expect(_over_npc(copy) == "…", "before the first word: " + _over_npc(copy))
	ai.words_written.emit("The cave ")
	await _group.settle()
	_expect(_over_npc(_bea) == "The cave" and _over_npc(_ann) == "The cave", "the first words")
	_expect(_npc(_bea)._label.text == "Kiostz (AI)", "nothing says that an AI answers")
	for word: String in ["is ", "far ", "in ", "the "]:
		ai.words_written.emit(word)
	ai.finish("The cave is far in the east.")
	await _group.settle()
	for copy: MadeUpGroup.Copy in _group.copies:
		_expect(_over_npc(copy) == "The cave is far in the east.", "the answer: " + _over_npc(copy))
		_expect(_count(copy, "Kiostz: The cave is far in the east.") == 1, "the answer in the panel")
	_ask(_tom, "and then?")
	await _group.pass_ticks(SECOND)
	ai.words_written.emit("Then you ")
	await _group.settle()
	_end_talk(_tom)
	await _group.settle()
	_expect(_over_npc(_bea) == "Then you" and _count(_bea, "Kiostz: Then you") == 1, "broken off: " + _over_npc(_bea))
	ai.be_ready()


func _check_one_at_a_time() -> void:
	_press_talk(_tom)
	_press_talk(_bea)
	await _group.settle()
	_expect(_is_talking(_tom) != _is_talking(_bea), "two at once, or nobody")
	var first: MadeUpGroup.Copy = _tom if _is_talking(_tom) else _bea
	var second: MadeUpGroup.Copy = _bea if first == _tom else _tom
	var busy: String = "Talking with " + first.session.own_name()
	for copy: MadeUpGroup.Copy in [_ann, second, _cleo]:
		_expect(_button(copy) == busy, "the button says " + _button(copy))
		_press_talk(copy)
		copy.hud._on_npc_tapped(_npc(copy))
		_expect(copy.hud._shared_talk._wanted == SharedTalk.NO_NPC, "the grey button asks")
	_end_talk(first)
	await _group.settle()
	_expect(_button(_cleo).ends_with("Talk"), "still busy: " + _button(_cleo))
	_press_talk(second)
	await _group.settle()
	_expect(_is_talking(second), "the next one can't talk")
	_end_talk(second)
	await _group.settle()


func _check_silence() -> void:
	for copy: MadeUpGroup.Copy in [_cleo, _ann]:
		var who: String = copy.session.own_name()
		_press_talk(copy)
		await _group.settle()
		_group.skipped += 57.0
		await _group.settle()
		_expect(_is_talking(copy), who + ": ended too early")
		await _group.pass_ticks(SECOND * 4 + LATE)
		_expect(not _is_talking(copy) and not copy.hud._is_typing, who + ": talks on in silence")
		_expect(copy.hud._top_bar._note.text == "Kiostz stopped waiting.", who + ": nothing says why")
		_expect(_button(_bea).ends_with("Talk"), who + ": the turn isn't free")


func _check_end_early() -> void:
	var before: String = _panel(_bea)
	_press_talk(_cleo)
	await _group.settle()
	_ask(_cleo, "hm")
	_end_talk(_cleo)
	await _group.settle()
	_expect(_over_npc(_bea) == "", "something is left: " + _over_npc(_bea))
	_expect(_panel(_bea).trim_prefix(before).strip_edges() == "Cleo: hm", "an answer that never came")


## The turn comes when the menu is open.
func _check_too_late() -> void:
	_press_talk(_cleo)
	_cleo.hud._menu.open(false)
	await _group.settle()
	_cleo.hud._menu.close()
	_expect(not _is_talking(_cleo) and _button(_bea).ends_with("Talk"), "the turn isn't given back")


func _check_mute() -> void:
	for copy: MadeUpGroup.Copy in [_bea, _ann]:
		var who: String = copy.session.own_name()
		await _group.pass_ticks(SECOND)
		_say(_cleo, "first")
		await _group.settle()
		copy.hud._on_mute_chosen(_cleo.id, true)
		_expect(_over(copy, _cleo) == "", who + ": muted, and it stays")
		var before: String = _panel(copy)
		await _group.pass_ticks(SECOND)
		_say(_cleo, "second")
		_press_talk(_cleo)
		await _group.settle()
		await _group.pass_ticks(SECOND)
		_ask(_cleo, "third")
		await _group.pass_ticks(SECOND * 2 + LATE * 2)
		_expect(_panel(copy) == before and _over_npc(copy) == "", who + ": hears someone muted")
		_expect(_button(copy) == "Talking with Cleo", who + ": a muted player's turn")
		_expect(_count(_tom, "Cleo: third") >= 1 and _over_npc(_tom) != "", who + ": muted for others too")
		_end_talk(_cleo)
		await _group.settle()
		copy.hud._on_mute_chosen(_cleo.id, false)
		_expect(_panel(copy) == before, who + ": what was missed comes back")
		_say(_cleo, "again " + who)
		await _group.settle()
		_expect(_count(copy, "Cleo: again " + who) == 1, who + ": still muted")
	# The answer goes with its question.
	_press_talk(_cleo)
	await _group.settle()
	await _group.pass_ticks(SECOND)
	_ask(_cleo, "fourth")
	await _group.pass_ticks(SECOND * 2)
	_expect(_over_npc(_bea) != "", "no answer to mute")
	_bea.hud._on_mute_chosen(_cleo.id, true)
	_expect(_over_npc(_bea) == "", "the answer to someone muted stays")
	_end_talk(_cleo)
	await _group.settle()


func _check_nonsense() -> void:
	var packet: TalkPacket = TalkPacket.new(80, 160)
	var talks: Talks = _ann.session.talks
	# The last answer is still over the NPC.
	await _group.pass_ticks(SECOND * 6)
	var before: String = _panel(_tom)
	for line: TalkLine in [
		TalkLine.in_talk(TalkLine.Kind.ASKED, NPC, "no turn"), TalkLine.in_talk(TalkLine.Kind.ANSWERED, NPC, "no turn"),
		TalkLine.in_talk(TalkLine.Kind.WANTS_TURN, 9), TalkLine.in_talk(TalkLine.Kind.ASKED, 200, "no one"),
	]:
		talks.visitor_line_came.emit(_bea.id, packet.to_host(line))
	talks.visitor_line_came.emit(99, packet.to_host(TalkLine.said("nobody")))
	talks.visitor_line_came.emit(_bea.id, PackedByteArray([1, 2]))
	_tom.session.talks.host_line_came.emit(PackedByteArray([4, 77, 0, 2, 0, 0, 0, 65]))
	await _group.pass_ticks(SECOND * 2)
	_expect(_panel(_tom) == before and _over_npc(_tom) == "", "nonsense gets through: " + _panel(_tom).trim_prefix(before))
	for index: int in 20:
		talks.visitor_line_came.emit(_bea.id, packet.to_host(TalkLine.said("flood %d" % index)))
	await _group.pass_ticks(SECOND * 8)
	_expect(_panel(_tom).count("flood") == 6, "%d of 20 at once" % _panel(_tom).count("flood"))


func _check_newcomer() -> void:
	_press_talk(_tom)
	await _group.settle()
	var dan: MadeUpGroup.Copy = _group.add("Dan")
	await _group.all_loaded()
	await _stand_by_npc()
	_expect(_panel(dan) == "", "a newcomer reads what was said before")
	_expect(_button(dan) == "Talking with Tom", "a newcomer sees " + _button(dan))
	_expect(_is_talking(_tom), "someone came, and the talk ended")
	_say(dan, "hey")
	await _group.settle()
	_expect(_over(_bea, dan) == "hey", "nobody hears the newcomer")
	_group.cut_off(dan)
	await _group.settle()


## Tom is gone in the middle of his talk, and Cleo, muted by Bea, comes back.
func _check_leaving() -> void:
	_expect(_is_talking(_tom), "Tom doesn't talk any more")
	_group.cut_off(_tom)
	await _group.settle()
	_expect(_button(_bea).ends_with("Talk") and _button(_ann).ends_with("Talk"), "gone, and it is still their turn")
	_press_talk(_bea)
	await _group.settle()
	_expect(_is_talking(_bea), "nobody can talk any more")
	_end_talk(_bea)
	_say(_cleo, "bye")
	_group.cut_off(_cleo)
	_cleo = _group.add("CLEO")
	await _group.all_loaded()
	await _group.settle()
	_say(_cleo, "me again")
	await _group.settle()
	_expect(_count(_bea, "CLEO: me again") == 0, "muted, and heard after coming back")
	_expect(_count(_ann, "CLEO: me again") == 1, "not heard after coming back")


func _check_alone() -> void:
	var session: MadeUpSession = MadeUpSession.new(GameSession.State.ALONE, 1)
	session.stand_in(get_tree())
	var level: Node2D = MadeUpGroup.LEVEL.instantiate()
	add_child(level)
	var hud: LevelHud = level.get_node(^"LevelHud")
	(level.get_node(^"Sorted/Player") as Player).put_at(hud.npcs[NPC].position + Vector2(0.0, 50.0), 0.0)
	for tick: int in 5:
		await get_tree().physics_frame
	hud._on_chat_message_posted(1, "hello")
	hud._talk_button.update()
	hud._talk_button._choose()
	_expect(hud._talking_to != null, "alone: no talk")
	_expect(not hud._shared_talk.is_physics_processing(), "alone: it keeps time")
	hud._on_talk_message_posted("hi")
	hud._chat_field.toggle()
	_expect(hud._chat_panel._list.get_parsed_text() == "You: hello\nYou: hi", "alone: the panel")
	_expect((session.talks as MadeUpSession.CountedTalks).bytes_sent == 0, "alone: something is sent")
	level.free()
	for frame: int in 30:
		await get_tree().process_frame
