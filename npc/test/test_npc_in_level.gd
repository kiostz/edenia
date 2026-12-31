extends Node2D
## Automatic checks of walking up to an NPC and talking, on the small map with two NPCs,
## with simulated keys and a pretend AI. A wrong result is a push_error(), which `smoke`
## catches. Touch and the look need a real window and are not covered here.

const PretendReplier: GDScript = preload("res://npc/test/pretend_replier.gd")
const FILE: String = "user://test_settings.cfg"
const TICK: float = 1.0 / 60.0
const SETTLE_TICKS: int = 3
const FAR: Vector2 = Vector2(160.0, 352.0)
const BESIDE: Vector2 = Vector2(228.0, 352.0)
const LONG: String = "The cave is east of the water, and it has pits that block the way, so walk around them and look for the mine carts that stand on the rails, then go on a little."

var _checks: int = 0
var _finished: bool = false
var _posted: Array[String] = []
var _ended: Array[int] = [0]
var _ai: PretendReplier = PretendReplier.new()

@onready var _settings: GameSettings = get_node(^"/root/Settings")
@onready var _player: Player = $TestplaySmallMap/Sorted/Player
@onready var _kiostz: Npc = $TestplaySmallMap/Sorted/Kiostz
@onready var _bubble: SpeechBubble = $TestplaySmallMap/Sorted/Kiostz/SpeechBubble
@onready var _label: Label = $TestplaySmallMap/Sorted/Kiostz/NameLabel
@onready var _menu: GameMenu = $TestplaySmallMap/LevelHud/GameMenu
@onready var _chat: ChatField = $TestplaySmallMap/LevelHud/ChatField
@onready var _typing: Control = $TestplaySmallMap/LevelHud/ChatField/Typing
@onready var _name: Label = $TestplaySmallMap/LevelHud/ChatField/Typing/Row/TalkName
@onready var _field: LineEdit = $TestplaySmallMap/LevelHud/ChatField/Typing/Row/Field
@onready var _send_button: Button = $TestplaySmallMap/LevelHud/ChatField/Typing/Row/Send
@onready var _end_button: Button = $TestplaySmallMap/LevelHud/ChatField/Typing/Row/End
@onready var _list: RichTextLabel = $TestplaySmallMap/LevelHud/ChatPanel/Background/List
@onready var _top_bar: TopBar = $TestplaySmallMap/LevelHud/TopBar
@onready var _talk: NpcTalk = $TestplaySmallMap/LevelHud/NpcTalk
@onready var _button: TalkButton = $TestplaySmallMap/LevelHud/TalkButton
@onready var _box: Control = $TestplaySmallMap/LevelHud/TalkButton/Box
@onready var _box_text: Label = $TestplaySmallMap/LevelHud/TalkButton/Box/Text


func _ready() -> void:
	# Headless frames can run faster than physics ticks; keep them one to one.
	Engine.max_fps = Engine.physics_ticks_per_second
	_player.set_physics_process(false)
	_delete_file()
	_settings.use_file(FILE)
	add_child(_ai)
	_talk.use_replier(_ai)
	_chat.message_posted.connect(func(_id: int, text: String) -> void: _posted.append(text))
	_chat.talk_ended.connect(func() -> void: _ended[0] += 1)
	@warning_ignore("missing_await")
	_run()


func _exit_tree() -> void:
	_delete_file()
	if not _finished:
		push_error("npc in level: the checks did not finish")


func _delete_file() -> void:
	if FileAccess.file_exists(FILE):
		DirAccess.remove_absolute(FILE)


func _run() -> void:
	await _check_reach()
	await _check_key()
	await _check_chat_beside()
	await _check_talk()
	await _check_ends()
	_check_label()
	await _check_blocks()
	await _check_bubble()
	await _check_close_level()
	_finished = true
	print("npc in level: %d checks done in %d frames" % [_checks, Engine.get_process_frames()])


func _expect(passed: bool, what: String) -> void:
	_checks += 1
	if not passed:
		push_error("npc in level: " + what)


func _key(code: Key, pressed: bool, echo: bool = false, letter: String = "") -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	event.echo = echo
	if letter != "":
		event.unicode = letter.unicode_at(0)
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap(code: Key, letter: String = "") -> void:
	_key(code, true, false, letter)
	_key(code, false, false, letter)


func _type(text: String) -> void:
	for letter: String in text:
		_tap(KEY_SPACE if letter == " " else KEY_A, letter)


func _put(at: Vector2) -> void:
	_player.position = at
	_player.motion.feet = 0.0
	_player.motion.speed = 0.0
	for i: int in SETTLE_TICKS:
		await get_tree().physics_frame
	await get_tree().process_frame


func _is_talking() -> bool:
	return _typing.visible and _name.visible


func _check_reach() -> void:
	await _put(FAR)
	_expect(not _box.visible, "the button shows from far away")
	_tap(KEY_E)
	_expect(not _typing.visible, "E talks from far away")
	for gap: float in [96.0, 97.0]:
		await _put(_kiostz.position - Vector2(gap, 0.0))
		_expect(_box.visible == (gap <= 96.0), "the button at %d pixels" % gap)
	await _put(BESIDE)
	_expect(_box.visible and _box_text.text == "[E] Talk", "the button says " + _box_text.text)
	_expect(get_viewport_rect().encloses(_box.get_global_rect()), "the button is at %s" % _box.get_global_rect())
	_expect(_button.can_reach(_kiostz), "a tap beside Kiostz is out of reach")
	_menu.open(false)
	_expect(not _box.visible and not _button.can_reach(_kiostz), "the button in the menu")
	_tap(KEY_E)
	_expect(not _typing.visible, "E talks in the menu")
	_menu.close()
	_expect(_box.visible, "the button isn't back after the menu")


func _check_key() -> void:
	_key(KEY_E, true, false, "e")
	for i: int in 3:
		_key(KEY_E, true, true, "e")
	_key(KEY_E, false, false, "e")
	_expect(_is_talking() and _field.is_editing(), "E doesn't start a talk")
	_expect(_field.text == "", "E lands in the field as '%s'" % _field.text)
	_expect(not _box.visible and _name.text == "To Kiostz", "the button or the name in a talk")
	_tap(KEY_E, "e")
	_expect(_field.text == "e" and _is_talking(), "E can't be typed")
	_tap(KEY_ESCAPE)
	_settings.set_key(&"interact", KEY_K)
	await get_tree().process_frame
	_expect(_box_text.text == "[K] Talk", "after a change the button says " + _box_text.text)
	_tap(KEY_E)
	_expect(not _typing.visible, "the old key talks")
	_tap(KEY_K)
	_expect(_is_talking(), "the new key doesn't talk")
	_tap(KEY_ESCAPE)
	_settings.reset()
	await get_tree().process_frame


func _check_chat_beside() -> void:
	_posted.clear()
	_tap(KEY_ENTER)
	_expect(_typing.visible and not _name.visible and not _end_button.visible, "Enter beside Kiostz isn't normal chat")
	_expect(not _chat.open_talk("Kiostz"), "a talk opens during chat")
	_type("hi")
	_tap(KEY_ENTER)
	_expect(_posted == (["hi"] as Array[String]) and not _typing.visible, "normal chat beside Kiostz")
	_expect(_ai.asked.is_empty(), "Kiostz answers normal chat")
	await get_tree().process_frame


func _check_talk() -> void:
	_posted.clear()
	_tap(KEY_E)
	_tap(KEY_ENTER)
	_type("   ")
	_tap(KEY_ENTER)
	_expect(_is_talking() and _ai.asked.is_empty(), "an empty message is sent or ends the talk")
	_field.clear()
	_type("hi")
	_tap(KEY_ENTER)
	_expect(_ai.asked == (["hi"] as Array[String]) and _posted.is_empty(), "asked %s" % [_ai.asked])
	_expect(_is_talking() and _field.text == "" and _field.is_editing(), "the field after sending")
	_expect(_bubble_text() == "…" and _send_button.disabled, "while waiting: %s" % _bubble_text())
	_type("more")
	_tap(KEY_ENTER)
	_expect(_field.text == "more" and _ai.asked.size() == 1, "Enter during a reply")
	_ai.words_written.emit("Hello you ")
	_expect(_bubble_text() == "Hello you", "the bubble says " + _bubble_text())
	_ai.finish("Hello you there.")
	_expect(_bubble_text() == "Hello you there." and not _send_button.disabled, "after the reply")
	var panel: String = _list.get_parsed_text()
	_expect(panel.contains("Kiostz: Hello you there.") and panel.contains("You: hi"), "the panel says " + panel)
	_tap(KEY_ENTER)
	_expect(_ai.asked.size() == 2 and _ai.asked[1] == "more", "the kept text isn't sent")
	_ai.answer("Good.")
	# A closed keyboard, a click elsewhere: the talk goes on, and Enter types again.
	_chat.follow_keyboard(20)
	_chat.follow_keyboard(0)
	_field.unedit()
	_expect(_is_talking(), "a closed keyboard ends the talk")
	_tap(KEY_ENTER)
	_expect(_field.is_editing(), "Enter doesn't go on typing")
	_player.set_physics_process(true)
	_key(KEY_D, true)
	for i: int in 3:
		await get_tree().physics_frame
	_expect(_player.position == BESIDE, "the player walks during a talk")
	_key(KEY_D, false)
	_tap(KEY_ESCAPE)
	_expect(_bubble_text() == "", "the bubble stays after the talk")
	_key(KEY_A, true)
	for i: int in 3:
		await get_tree().physics_frame
	_expect(_player.position.x < BESIDE.x, "the player can't walk after a talk")
	_key(KEY_A, false)
	_player.set_physics_process(false)
	_ai.sum_up("Said hi.")
	_expect(_list.get_parsed_text().contains("Kiostz remembers: Said hi."), "the summary isn't in the panel")
	await _put(BESIDE)


func _check_ends() -> void:
	var ways: Dictionary[String, Callable] = {
		"Esc": _tap.bind(KEY_ESCAPE),
		"End": func() -> void: _end_button.pressed.emit(),
		"back": func() -> void: get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST),
		"the chat button": func() -> void: _top_bar.chat_pressed.emit(),
		"the menu": func() -> void: _top_bar.menu_pressed.emit(),
	}
	for way: String in ways:
		_ended[0] = 0
		_tap(KEY_E)
		_type("hi")
		_expect(_is_talking(), way + ": no talk to end")
		ways[way].call()
		_expect(not _typing.visible and _ended[0] == 1, "%s ends the talk %d times" % [way, _ended[0]])
		_expect(_talk.state == NpcTalk.State.IDLE and _posted.is_empty(), way + ": the state after it")
		_expect(_menu.is_open() == (way == "the menu"), way + ": the menu")
		_menu.close()
		await get_tree().process_frame
	# Ended while a reply comes: what was shown stays in the panel.
	_tap(KEY_E)
	_type("go")
	_tap(KEY_ENTER)
	_ai.words_written.emit("Cut off here ")
	_tap(KEY_ESCAPE)
	_expect(_list.get_parsed_text().contains("Kiostz: Cut off here"), "a cut off reply isn't in the panel")
	_expect(_bubble_text() == "", "a cut off reply stays in the bubble")
	_ai.finish("Cut off here")
	_ai.sum_up("")
	await get_tree().process_frame


func _check_label() -> void:
	_expect(_label.text == "Kiostz (AI)", "the label with AI is " + _label.text)
	_ai.failed.emit("a check")
	_expect(_label.text == "Kiostz", "the label without AI is " + _label.text)


## Kiostz is a wall, also for someone who jumps.
func _check_blocks() -> void:
	for jumps: bool in [false, true]:
		await _put(BESIDE)
		for i: int in 60:
			_player.tick(TICK, Vector2.RIGHT, jumps and i == 0)
		_expect(_player.position.x < _kiostz.position.x, "walked through Kiostz, jump %s" % jumps)
		_expect(_player.position.x > BESIDE.x, "didn't walk at all, jump %s" % jumps)


func _check_bubble() -> void:
	var free: Rect2 = get_viewport_rect().grow_side(SIDE_TOP, -_top_bar.closed_bottom())
	for at: Vector2 in [Vector2(288.0, 352.0), Vector2(20.0, 60.0), Vector2(1130.0, 60.0), Vector2(20.0, 630.0), Vector2(1130.0, 630.0)]:
		_kiostz.position = at
		_kiostz.say("…")
		_kiostz.say(LONG)
		for i: int in 4:
			await get_tree().process_frame
		var box: Control = _bubble_box()
		_expect(box != null and box.is_visible_in_tree() and free.encloses(box.get_global_rect()), "a long reply at %s is at %s" % [at, box.get_global_rect() if box != null else Rect2()])
		_kiostz.stop_saying()
		_expect(_bubble_text() == "", "the bubble stays at %s" % at)


## Closing a level beside several NPCs. Godot's own errors would show here.
func _check_close_level() -> void:
	_kiostz.position = Vector2(288.0, 352.0)
	($TestplaySmallMap/Sorted/Other as Npc).position = Vector2(228.0, 400.0)
	await _put(BESIDE)
	_expect(_box.visible, "no button beside two NPCs")
	$TestplaySmallMap.free()


func _bubble_box() -> Control:
	for child: Node in _bubble.find_children("*", "PanelContainer", true, false):
		if not (child.find_children("*", "Label", true, false)[0] as Label).text.is_empty() and not child.is_queued_for_deletion():
			return child as Control
	return null


## What the bubble holds, shown yet or not.
func _bubble_text() -> String:
	return _bubble.held_text()
