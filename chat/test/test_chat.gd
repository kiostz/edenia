extends Node2D
## Automatic checks of the message rules, the text field, the bubble and the panel, with
## simulated keys and the real player on the real test map. A wrong result is a push_error(), which
## `smoke` catches. Touch needs a real window and is not covered here.

const TUNING: ChatTuning = preload("res://chat/chat_tuning.tres")
const PANEL: PackedScene = preload("res://chat/chat_panel.tscn")
## The keys come from here, never from the player's own settings.
const SETTINGS_FILE: String = "user://test_settings.cfg"
const TICK: float = 1.0 / 60.0
## Physics ticks to wait until the map's shapes are in the physics world.
const SETTLE_TICKS: int = 2
## Frames within which a new bubble must be showing.
const SHOW_FRAMES: int = 4
const LONG: String = "come look at this, I found a table you can jump on and a stool right next to it!"
## The player as drawn, shadow included, from its position on the ground.
const DRAWN: Rect2 = Rect2(-26.0, -62.0, 52.0, 66.0)
## Open ground with nothing beside it.
const OPEN_GROUND: Vector2 = Vector2(160.0, 352.0)
## Feet circle's place on the long table, as in `world/test/test_height_rules.gd`.
const ON_TABLE: Vector2 = Vector2(6.5 * 64.0, 7.75 * 64.0 + 8.0)

var _checks: int = 0
var _finished: bool = false
var _posted: Array[String] = []
var _senders: Array[int] = []
var _typing_changes: Array[bool] = []

@onready var _player: Player = $TestplaySmallMap/Sorted/Player
@onready var _bubble: SpeechBubble = $TestplaySmallMap/Sorted/Player/SpeechBubble
@onready var _tail: Sprite2D = $TestplaySmallMap/Sorted/Player/SpeechBubble/Tail
@onready var _chat: ChatField = $TestplaySmallMap/LevelHud/ChatField
@onready var _typing: Control = $TestplaySmallMap/LevelHud/ChatField/Typing
@onready var _row: Control = $TestplaySmallMap/LevelHud/ChatField/Typing/Row
@onready var _field: LineEdit = $TestplaySmallMap/LevelHud/ChatField/Typing/Row/Field
@onready var _touch_controls: CanvasLayer = $TestplaySmallMap/LevelHud/TouchControls
@onready var _map_list: RichTextLabel = $TestplaySmallMap/LevelHud/ChatPanel/Background/List
## The part of the view where messages over the player may be: below the closed bar.
@onready var _free_view: Rect2 = get_viewport_rect().grow_side(
	SIDE_TOP, -($TestplaySmallMap/LevelHud/TopBar as TopBar).closed_bottom()
)


func _ready() -> void:
	# Headless frames can run faster than physics ticks; keep them one to one.
	Engine.max_fps = Engine.physics_ticks_per_second
	# The checks run the player's ticks themselves, so none happens in between.
	_player.set_physics_process(false)
	_delete_file()
	(get_node(^"/root/Settings") as GameSettings).use_file(SETTINGS_FILE)
	_chat.message_posted.connect(_on_message_posted)
	_chat.typing_changed.connect(_on_typing_changed)
	_check_clean()
	_check_strength()
	_check_kept_inside()
	_check_row_top()
	@warning_ignore("missing_await")
	_run()


func _exit_tree() -> void:
	_delete_file()
	if not _finished:
		push_error("chat: the checks did not finish")


func _delete_file() -> void:
	if FileAccess.file_exists(SETTINGS_FILE):
		DirAccess.remove_absolute(SETTINGS_FILE)


func _run() -> void:
	for i: int in SETTLE_TICKS:
		await get_tree().physics_frame
	await _check_open()
	_check_send()
	_check_limit()
	_check_empty_and_cancel()
	_check_other_keys()
	_check_follow_keyboard()
	await _check_standing_still()
	await _check_open_in_the_air()
	await _check_held_keys_after_closing()
	await _check_bubble_time()
	await _check_bubble_size()
	await _check_bubble_height()
	await _check_stack()
	await _check_flip()
	await _check_bubble_corners()
	await _check_far_away()
	await _check_held()
	_check_drawing()
	_check_map_panel()
	await _check_panel_count()
	await _check_panel_text()
	await _check_panel_at_bottom()
	await _check_panel_scrolled_up()
	await _check_panel_resized()
	_finished = true
	print("chat: %d checks done" % _checks)


func _expect(passed: bool, what: String) -> void:
	_checks += 1
	if not passed:
		push_error("chat: " + what)


# Functions


func _check_clean() -> void:
	var limit: int = TUNING.max_length
	_expect(limit == 80, "a message holds 80 characters")
	var cases: Dictionary[String, String] = {
		"": "",
		"a": "a",
		"a".repeat(80): "a".repeat(80),
		"a".repeat(80) + "b": "a".repeat(80),
		"     ": "",
		" \n\t ": "",
		"  hi  ": "hi",
		"a\nb": "a b",
		"a\r\nb": "a b",
		"a\tb": "a b",
		"a\u2028b": "a b",
		"[b]hi[/b]": "[b]hi[/b]",
		# The cut must not leave a space at the end.
		"a".repeat(79) + " b": "a".repeat(79),
	}
	for text: String in cases:
		var got: String = ChatMessage.clean(text, limit)
		_expect(got == cases[text], "clean(%s) gave %s" % [text.c_escape(), got.c_escape()])


func _check_strength() -> void:
	var cases: Dictionary[float, float] = {0.0: 1.0, 5.0: 1.0, 5.25: 0.5, 5.5: 0.0, 9.0: 0.0}
	for age: float in cases:
		var got: float = SpeechBubble.strength(age, 5.0, 0.5)
		_expect(is_equal_approx(got, cases[age]), "strength at %s is %s" % [age, got])
	_expect(SpeechBubble.strength(5.0, 5.0, 0.0) == 1.0, "no fade: full strength at 5")
	_expect(SpeechBubble.strength(5.01, 5.0, 0.0) == 0.0, "no fade: gone after 5")


func _check_kept_inside() -> void:
	var screen: Rect2 = Rect2(10.0, 20.0, 300.0, 200.0)
	var size: Vector2 = Vector2(100.0, 50.0)
	var cases: Dictionary[Vector2, Vector2] = {
		Vector2(80.0, 90.0): Vector2(80.0, 90.0),
		Vector2(-5.0, 90.0): Vector2(10.0, 90.0),
		Vector2(290.0, 90.0): Vector2(210.0, 90.0),
		Vector2(80.0, -5.0): Vector2(80.0, 20.0),
		Vector2(80.0, 200.0): Vector2(80.0, 170.0),
		Vector2(-5.0, -5.0): Vector2(10.0, 20.0),
		Vector2(900.0, 900.0): Vector2(210.0, 170.0),
		Vector2(10.0, 20.0): Vector2(10.0, 20.0),
		Vector2(210.0, 170.0): Vector2(210.0, 170.0),
	}
	for wanted: Vector2 in cases:
		var got: Vector2 = SpeechBubble.kept_inside(Rect2(wanted, size), screen)
		_expect(got == cases[wanted], "kept_inside(%s) gave %s" % [wanted, got])


func _check_row_top() -> void:
	_expect(ChatField.row_top(648.0, 0.0, 1.0) == 568.0, "row without a keyboard")
	_expect(ChatField.row_top(648.0, 300.0, 1.0) == 276.0, "row above a keyboard of 300")
	var small: float = ChatField.row_top(648.0, 220.0, 0.602)
	_expect(absf(small - 210.5) < 0.5, "row in a small window is at %s" % small)
	_expect(ChatField.row_top(648.0, 900.0, 1.0) == 0.0, "row stays on screen above a huge keyboard")


# Field, with simulated keys


func _on_message_posted(sender_id: int, text: String) -> void:
	_senders.append(sender_id)
	_posted.append(text)


func _on_typing_changed(typing: bool) -> void:
	_typing_changes.append(typing)


func _forget() -> void:
	_posted.clear()
	_senders.clear()
	_typing_changes.clear()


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


func _hold_and_release(code: Key, repeats: int) -> void:
	_key(code, true)
	for i: int in repeats:
		_key(code, true, true)
	_key(code, false)


func _type(text: String) -> void:
	for letter: String in text:
		_tap(KEY_SPACE if letter == " " else KEY_A, letter)


func _is_open() -> bool:
	return _typing.visible and _field.is_editing()


func _check_open() -> void:
	_expect(not _typing.visible, "the field starts closed")
	for code: Key in [KEY_ENTER, KEY_KP_ENTER]:
		_forget()
		_tap(code)
		_expect(_is_open(), "key %d opens the field, ready to type" % code)
		_expect(_field.text == "", "the field opens empty")
		await get_tree().process_frame
		_expect(not _touch_controls.visible, "touch controls are hidden while typing")
		_tap(KEY_ESCAPE)
		await get_tree().process_frame
		_expect(_touch_controls.visible, "touch controls are back after closing")
		_expect(_typing_changes == ([true, false] as Array[bool]), "one signal each, got %s" % [_typing_changes])

	_forget()
	_hold_and_release(KEY_ENTER, 5)
	_expect(_is_open(), "holding Enter leaves the field open")
	_expect(_typing_changes == ([true] as Array[bool]) and _posted.is_empty(), "holding Enter opens once")
	_tap(KEY_ESCAPE)

	# Opened while walking: Godot doesn't start editing by itself while a direction is held.
	for code: Key in [KEY_RIGHT, KEY_UP]:
		_forget()
		_key(code, true)
		_tap(KEY_ENTER)
		_expect(_is_open(), "key %d held: the field is not ready to type" % code)
		_type("a")
		_expect(_field.text == "a", "key %d held: typing gave %s" % [code, _field.text])
		_tap(KEY_ESCAPE)
		_expect(not _typing.visible, "key %d held: Esc doesn't close" % code)
		_key(code, false)


func _check_send() -> void:
	for code: Key in [KEY_ENTER, KEY_KP_ENTER]:
		_forget()
		_tap(KEY_ENTER)
		_type("a")
		_hold_and_release(code, 5)
		_expect(_posted == (["a"] as Array[String]), "one message a, got %s" % [_posted])
		_expect(_senders == ([1] as Array[int]), "the local player is number 1")
		_expect(not _typing.visible, "sending closes the field and doesn't reopen it")
		_expect(_typing_changes == ([true, false] as Array[bool]), "one signal each when sending")
	_forget()
	_tap(KEY_ENTER)
	_type("b")
	($TestplaySmallMap/LevelHud/ChatField/Typing/Row/Send as Button).pressed.emit()
	_expect(_posted == (["b"] as Array[String]) and not _typing.visible, "Send sends and closes")


func _check_limit() -> void:
	_forget()
	_tap(KEY_ENTER)
	_type("a".repeat(81))
	_expect(_field.text.length() == 80, "the field holds %d" % _field.text.length())
	_tap(KEY_ENTER)
	_expect(_posted == (["a".repeat(80)] as Array[String]), "80 characters are sent")


func _check_empty_and_cancel() -> void:
	_forget()
	_tap(KEY_ENTER)
	_type("   ")
	_tap(KEY_ENTER)
	_expect(not _typing.visible and _posted.is_empty(), "spaces only: closed, nothing sent")
	_tap(KEY_ENTER)
	_type("a")
	_tap(KEY_ESCAPE)
	_expect(not _typing.visible and _posted.is_empty(), "Esc: closed, nothing sent")
	_tap(KEY_ENTER)
	_expect(_is_open() and _field.text == "", "the thrown away text is gone")
	_tap(KEY_ESCAPE)


func _check_other_keys() -> void:
	_tap(KEY_ENTER)
	_type("a")
	for code: Key in [KEY_TAB, KEY_UP, KEY_DOWN]:
		_tap(code)
		_expect(_is_open() and _field.text == "a", "key %d keeps the typing" % code)
	_tap(KEY_ESCAPE)


func _check_follow_keyboard() -> void:
	_forget()
	_tap(KEY_ENTER)
	_type("a")
	var view_height: float = get_viewport_rect().size.y
	var view_scale: float = get_viewport().get_final_transform().get_scale().y
	for game_height: int in [0, 0, 100, 300, 300]:
		# In window pixels: without a window the view is scaled down to 64 of them.
		var height: int = roundi(game_height * view_scale)
		_chat.follow_keyboard(height)
		_expect(_is_open(), "a keyboard of %d keeps the field open" % height)
		var bottom: float = _row.get_global_rect().end.y
		_expect(bottom <= view_height - height / view_scale, "the row is behind a keyboard of %d" % height)
	_chat.follow_keyboard(0)
	_expect(not _typing.visible and _posted.is_empty(), "closing the keyboard cancels")
	_tap(KEY_ENTER)
	_chat.follow_keyboard(0)
	_expect(_is_open(), "the last keyboard is forgotten")
	_tap(KEY_ESCAPE)


# Player and bubble


func _place(at: Vector2, feet: float = 0.0) -> void:
	_player.position = at
	_player.motion.feet = feet
	_player.motion.speed = 0.0
	_player.motion.state = JumpMotion.State.AIR if feet > 0.0 else JumpMotion.State.GROUND


## Runs the player's own ticks, which read the real input. A key pressed inside a physics
## step counts from the next one, so `await physics_frame` between the key and this.
func _tick(count: int) -> void:
	for i: int in count:
		_player._physics_process(TICK)


func _check_standing_still() -> void:
	_place(OPEN_GROUND)
	_tap(KEY_ENTER)
	for code: Key in [KEY_RIGHT, KEY_DOWN]:
		_key(code, true)
	_key(KEY_SPACE, true, false, " ")
	await get_tree().physics_frame
	_expect(Input.is_action_just_pressed(&"jump"), "Space in the field still sets the action")
	_tick(10)
	_expect(_player.position == OPEN_GROUND, "typing moved the player to %s" % _player.position)
	_expect(_player.motion.feet == 0.0, "typing made the player jump")
	for code: Key in [KEY_RIGHT, KEY_DOWN, KEY_SPACE]:
		_key(code, false)
	_tap(KEY_ESCAPE)


func _check_open_in_the_air() -> void:
	# A jump press right after the controls come back is ignored.
	await get_tree().physics_frame
	await get_tree().physics_frame
	_key(KEY_RIGHT, true)
	_key(KEY_SPACE, true)
	await get_tree().physics_frame
	_tick(1)
	_expect(_player.motion.state == JumpMotion.State.AIR, "Space jumps while the field is closed")
	_key(KEY_SPACE, false)
	await get_tree().physics_frame
	_tick(8)
	var x: float = _player.position.x
	_expect(x > OPEN_GROUND.x and _player.motion.feet > 0.0, "the player is not jumping sideways")
	_tap(KEY_ENTER)
	_tick(1)
	_expect(_player.motion.state == JumpMotion.State.AIR, "opening the field cut the jump short")
	_tick(40)
	_expect(_player.motion.feet == 0.0, "the jump did not finish")
	_expect(_player.position.x == x, "the player drifted while typing")


## Carries on from the check above: the field is open and Right is still held.
func _check_held_keys_after_closing() -> void:
	_key(KEY_SPACE, true, false, " ")
	# A press counts as new in the next tick only, so wait until that one is over.
	await get_tree().physics_frame
	await get_tree().physics_frame
	var x: float = _player.position.x
	_tap(KEY_ESCAPE)
	_tick(3)
	_expect(_player.position.x > x, "Right still held doesn't walk on after closing")
	_expect(_player.motion.feet == 0.0, "Space still held jumped after closing")
	_key(KEY_RIGHT, false)
	_key(KEY_SPACE, false)
	await get_tree().physics_frame
	_key(KEY_SPACE, true)
	await get_tree().physics_frame
	_tick(1)
	_expect(_player.motion.state == JumpMotion.State.AIR, "a new press of Space doesn't jump")
	_key(KEY_SPACE, false)
	_tick(40)


## The boxes that can be seen, from top to bottom.
func _boxes() -> Array[PanelContainer]:
	var found: Array[PanelContainer] = []
	for child: Node in _bubble.get_children():
		var box: PanelContainer = child as PanelContainer
		if box != null and box.is_visible_in_tree() and box.modulate.a > 0.0:
			found.append(box)
	found.sort_custom(
		func(a: PanelContainer, b: PanelContainer) -> bool: return a.position.y < b.position.y
	)
	return found


func _texts() -> Array[String]:
	var found: Array[String] = []
	for box: PanelContainer in _boxes():
		found.append(_label(box).text)
	return found


func _label(box: PanelContainer) -> Label:
	return box.get_child(0) as Label


func _tail_rect() -> Rect2:
	return _tail.global_transform * _tail.get_rect()


func _clear() -> void:
	for i: int in 4:
		_bubble.advance(10.0)


## Says `text` and gives its box once it shows. It must stay unseen until its size is
## right, so the size may not change afterwards.
func _say(text: String) -> PanelContainer:
	_player.say(text)
	var frames: int = 0
	while (_boxes().is_empty() or _texts().back() != text) and frames < SHOW_FRAMES:
		await get_tree().process_frame
		frames += 1
	var box: PanelContainer = _boxes().back()
	_expect(_label(box).text == text and box.modulate.a == 1.0, "no bubble for %s" % text)
	var size: Vector2 = box.size
	await get_tree().process_frame
	_expect(box.size == size, "%s first showed at %s, then %s" % [text, size, box.size])
	return box


func _check_bubble_time() -> void:
	# Several physics steps can share one frame, so messages sent above may still wait for
	# their size. Only after that can they be cleared.
	for i: int in SHOW_FRAMES:
		await get_tree().process_frame
	_clear()
	_expect(not _bubble.visible and not _bubble.is_processing(), "the bubble is idle when hidden")
	_player.say("")
	_expect(not _bubble.visible, "an empty message shows nothing")
	# Right before the bubble's own frame step, as when a key press sends the message.
	await get_tree().process_frame
	var first: PanelContainer = await _say("hi")
	_bubble.advance(4.5)
	_expect(first.modulate.a == 1.0, "full strength before 5 seconds")
	_bubble.advance(0.7)
	_expect(first.modulate.a > 0.0 and first.modulate.a < 0.75, "fading after 5 seconds")
	var second: PanelContainer = await _say("again")
	_expect(_texts() == (["hi", "again"] as Array[String]), "the fading one stays, got %s" % [_texts()])
	_expect(first.modulate.a < 1.0, "a new message doesn't restart the time of an older one")
	_bubble.advance(0.5)
	_expect(_texts() == (["again"] as Array[String]), "the older one is gone, got %s" % [_texts()])
	_bubble.advance(4.0)
	_expect(second.modulate.a == 1.0, "the newer one has its own 5 seconds")
	_bubble.advance(1.0)
	_expect(not _bubble.visible and not _bubble.is_processing(), "gone after 5.5 seconds")


func _check_bubble_size() -> void:
	_expect(TUNING.bubble_max_width == 240.0, "a bubble is at most 240 wide")
	var long: PanelContainer = await _say("a".repeat(80))
	_expect(long.size.x <= 240.0, "80 characters are %s wide" % long.size.x)
	_expect(_label(long).get_line_count() > 1, "80 characters take more than one line")
	var tall: float = long.size.y
	_clear()
	var short: PanelContainer = await _say("hi")
	_expect(short.size.x < 80.0, "hi is %s wide" % short.size.x)
	_expect(short.size.y < tall, "a box shrinks again")
	_expect(_label(short).get_line_count() == 1, "hi takes one line")
	var marks: PanelContainer = await _say("[b]hi[/b]")
	_expect(_label(marks).get_line_count() == 1, "a short text with brackets takes one line")
	_clear()


func _check_bubble_height() -> void:
	_place(OPEN_GROUND)
	var box: PanelContainer = await _say("hi")
	await get_tree().physics_frame
	_place(OPEN_GROUND)
	_tick(1)
	_bubble.advance(0.0)
	var rest: float = box.global_position.y - _player.global_position.y
	_player.tick(TICK, Vector2.ZERO, true)
	while _player.motion.speed > 0.0:
		_player.tick(TICK, Vector2.ZERO, false)
	_bubble.advance(0.0)
	var raised: float = rest - (box.global_position.y - _player.global_position.y)
	_expect(_player.motion.feet > 25.0, "not at the top of a jump")
	_expect(absf(raised - _player.motion.feet) < 0.01, "in a jump the bubble rose %s" % raised)
	_place(ON_TABLE, 30.0)
	for i: int in 15:
		_player.tick(TICK, Vector2.ZERO, false)
	_bubble.advance(0.0)
	raised = rest - (box.global_position.y - _player.global_position.y)
	_expect(_player.motion.state == JumpMotion.State.STANDING, "not standing on the table")
	_expect(absf(raised - _player.motion.feet) < 0.01, "on a table the bubble rose %s" % raised)
	_clear()
	# Back on the ground, so the next checks start with the drawing down.
	_place(OPEN_GROUND)
	_player.tick(TICK, Vector2.ZERO, false)


func _check_stack() -> void:
	_expect(TUNING.bubble_count == 3, "up to 3 messages at once")
	_place(OPEN_GROUND)
	for text: String in ["one", "two two two", "three"]:
		await _say(text)
	_expect(_texts() == (["one", "two two two", "three"] as Array[String]), "newest at the bottom, got %s" % [_texts()])
	_expect_whole("three messages")
	var newest: PanelContainer = _boxes().back()
	_expect(_tail_rect().get_center().y > newest.get_global_rect().end.y - 4.0, "the tail hangs from the newest")
	await _say("four")
	_expect(_texts() == (["two two two", "three", "four"] as Array[String]), "a fourth pushes out the oldest, got %s" % [_texts()])
	# Two in the same frame.
	_player.say("five")
	await _say("six")
	_expect(_texts() == (["four", "five", "six"] as Array[String]), "two at once, got %s" % [_texts()])
	_clear()
	_expect(_boxes().is_empty() and not _bubble.is_processing(), "all gone")


## Every box and the tail are on the screen and below the closed bar, no two boxes overlap, and the tail touches
## the player's side of the stack.
func _expect_whole(what: String) -> void:
	var view: Rect2 = _free_view.grow(0.01)
	var boxes: Array[PanelContainer] = _boxes()
	_expect(view.encloses(_tail_rect()), "%s: tail off screen %s" % [what, _tail_rect()])
	for n: int in boxes.size():
		_expect(view.encloses(boxes[n].get_global_rect()), "%s: box off screen %s" % [what, boxes[n].get_global_rect()])
		if n > 0:
			_expect(boxes[n].position.y >= boxes[n - 1].get_rect().end.y, "%s: boxes overlap" % what)
	var end: PanelContainer = boxes.front() if _tail.flip_v else boxes.back()
	_expect(end.get_global_rect().grow(0.01).intersects(_tail_rect()), "%s: the tail is loose" % what)


## Someone outside the screen: at its edge up to `edge_reach`, then not at all.
func _check_far_away() -> void:
	_expect(TUNING.edge_reach == 128.0, "a bubble stays for 2 squares")
	_place(OPEN_GROUND)
	_bubble.top_level = true
	_bubble.global_position = OPEN_GROUND
	await _say("hi")
	var screen: Rect2 = _bubble.get_canvas_transform().affine_inverse() * get_viewport_rect()
	var middle: Vector2 = screen.get_center()
	for side: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var edge: Vector2 = middle + side * screen.size * 0.5
		for away: float in [0.0, 128.0, 129.0]:
			_bubble.global_position = edge + side * away
			_bubble.advance(0.0)
			_expect((_bubble.modulate.a > 0.0) == (away < 129.0), "%s, %s outside" % [side, away])
			if away == 128.0:
				_expect(screen.grow(0.01).encloses(_boxes()[0].get_global_rect()), "%s: not at the edge" % side)
	_bubble.advance(4.0)
	_bubble.global_position = middle
	_bubble.advance(0.0)
	_expect(_bubble.modulate.a == 1.0, "back in time, and it doesn't show")
	_bubble.global_position = middle + Vector2(5000.0, 0.0)
	_bubble.advance(2.0)
	_expect(not _bubble.visible, "its time stands still far away")
	_bubble.top_level = false
	_bubble.position = Vector2(0.0, -66.0)
	_place(OPEN_GROUND)
	_clear()


func _check_held() -> void:
	_bubble.hold("one")
	for frame: int in SHOW_FRAMES:
		await get_tree().process_frame
	_bubble.advance(60.0)
	_expect(_texts() == (["one"] as Array[String]), "a held text has no end")
	_bubble.release()
	_bubble.advance(4.9)
	_expect(_texts() == (["one"] as Array[String]), "let go of, it goes too early")
	_bubble.advance(1.0)
	_expect(_texts().is_empty(), "let go of, it stays")
	_bubble.hold("two")
	_player.say("three")
	for frame: int in SHOW_FRAMES:
		await get_tree().process_frame
	_bubble.hush()
	_expect(not _bubble.visible and _bubble.held_text() == "", "something is left")
	_bubble.hold("four")
	_expect(_bubble.held_text() == "four", "nothing can be held any more")
	_bubble.hush()


## Near the top of the screen the messages go below the player, with the tail on top.
func _check_flip() -> void:
	_place(Vector2(576.0, 400.0))
	await _say(LONG)
	await _say("hi")
	_bubble.advance(0.0)
	_expect(not _tail.flip_v, "with room above, the messages are above")
	for y: float in [400.0, 300.0, 200.0, 100.0, 60.0, 20.0, 100.0, 200.0, 300.0, 400.0]:
		_place(Vector2(576.0, y))
		_bubble.advance(0.0)
		_expect_whole("player at %s" % y)
		for box: PanelContainer in _boxes():
			_expect(
				not box.get_global_rect().intersects(Rect2(DRAWN.position + _player.global_position, DRAWN.size)),
				"player at %s is covered" % y
			)
		if y <= 200.0:
			_expect(_tail.flip_v, "player at %s: messages are not below" % y)
			_expect(_tail_rect().position.y < _boxes().front().global_position.y, "the tail is not on top")
			_expect(_texts() == ([LONG, "hi"] as Array[String]), "below, the newest is still last")
	_expect(not _tail.flip_v, "back above once there is room")

	# A jump right where it just fits may flip it once, never back and forth.
	await get_tree().physics_frame
	var all_flips: int = 0
	for y: float in range(311, 341, 5):
		_place(Vector2(576.0, 500.0))
		_bubble.advance(0.0)
		_place(Vector2(576.0, y))
		_bubble.advance(0.0)
		var before: bool = _tail.flip_v
		var flips: int = 0
		for i: int in 40:
			_player.tick(TICK, Vector2.ZERO, i == 0)
			_bubble.advance(0.0)
			flips += int(_tail.flip_v != before)
			before = _tail.flip_v
		_expect(flips <= 1, "a jump at %s flips the messages %d times" % [y, flips])
		all_flips += flips
	_expect(all_flips > 0, "no jump flipped the messages, so these heights test nothing")
	_clear()

	# One short message fits above a player at 146, but not below the bar.
	await _say("hi")
	_place(Vector2(576.0, 146.0))
	_player.tick(TICK, Vector2.ZERO, false)
	_bubble.advance(0.0)
	_expect(_tail.flip_v, "the message is not below the player near the bar")
	_expect_whole("one message near the bar")
	var margin: float = _bubble.top_margin
	_clear()
	_bubble.top_margin = 0.0
	await _say("hi")
	_bubble.advance(0.0)
	_expect(not _tail.flip_v, "without the bar the message is above")
	_bubble.top_margin = margin
	_clear()


func _check_bubble_corners() -> void:
	for text: String in ["hi", LONG]:
		for count: int in 3:
			await _say(text)
			for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE]:
				_place(_free_view.position + _free_view.size * corner)
				_bubble.advance(0.0)
				_expect_whole("%s times %d in corner %s" % [text, count + 1, corner])
		_place(OPEN_GROUND)
		_clear()


## The bubble's left and right side are each other's mirror image.
func _check_drawing() -> void:
	var drawing: Image = (load("res://chat/sprites/bubble.png") as Texture2D).get_image()
	var mirrored: Image = drawing.duplicate() as Image
	mirrored.flip_x()
	_expect(drawing.get_data() == mirrored.get_data(), "the bubble's right corners differ from its left ones")


# Panel


## The messages sent in the checks above are in the map's own panel.
func _check_map_panel() -> void:
	_forget()
	_tap(KEY_ENTER)
	_type("b")
	_tap(KEY_ENTER)
	var lines: PackedStringArray = _map_list.get_parsed_text().split("\n")
	_expect(lines[-1] == "You: b", "the sent message is in the panel, got %s" % lines[-1])
	_clear()


## A panel of its own, open and with `count` messages: "0", "1" and so on.
func _new_panel(count: int, height: float = 200.0) -> ChatPanel:
	var panel: ChatPanel = PANEL.instantiate() as ChatPanel
	add_child(panel)
	panel.place(0.0, height)
	for i: int in count:
		panel.add_message(ChatPanel.LOCAL_NAME, str(i))
	await get_tree().process_frame
	await get_tree().process_frame
	return panel


func _list_of(panel: ChatPanel) -> RichTextLabel:
	return panel.get_node("Background/List") as RichTextLabel


func _is_at_bottom(list: RichTextLabel) -> bool:
	var bar: VScrollBar = list.get_v_scroll_bar()
	return absf(bar.value - (bar.max_value - bar.page)) <= 1.0


func _check_panel_count() -> void:
	_expect(TUNING.panel_messages == 100, "the panel keeps 100 messages")
	var panel: ChatPanel = await _new_panel(0)
	var list: RichTextLabel = _list_of(panel)
	_expect(list.get_parsed_text() == "", "the panel starts empty")
	panel.add_message(ChatPanel.LOCAL_NAME, "hi")
	_expect(list.get_parsed_text() == "You: hi", "one message reads %s" % list.get_parsed_text())
	_expect(list.get_paragraph_count() == 1, "one message is %d paragraphs" % list.get_paragraph_count())
	for i: int in range(2, 101):
		panel.add_message(ChatPanel.LOCAL_NAME, str(i))
	var lines: PackedStringArray = list.get_parsed_text().split("\n")
	_expect(lines.size() == 100 and list.get_paragraph_count() == 100, "100 messages are %d lines" % lines.size())
	_expect(lines[0] == "You: hi", "the first of 100 is still there")
	panel.add_message(ChatPanel.LOCAL_NAME, "101")
	lines = list.get_parsed_text().split("\n")
	_expect(lines.size() == 100 and list.get_paragraph_count() == 100, "101 messages are %d lines" % lines.size())
	_expect(lines[0] == "You: 2" and lines[-1] == "You: 101", "after 101: %s to %s" % [lines[0], lines[-1]])
	panel.free()


func _check_panel_text() -> void:
	var panel: ChatPanel = await _new_panel(0)
	var list: RichTextLabel = _list_of(panel)
	panel.add_message(ChatPanel.LOCAL_NAME, "[b]hi[/b]")
	_expect(list.get_parsed_text() == "You: [b]hi[/b]", "brackets became %s" % list.get_parsed_text())
	_expect(list.get_line_count() == 1, "a short message takes %d lines" % list.get_line_count())
	(panel.get_node("Background") as Control).set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	(panel.get_node("Background") as Control).size = Vector2(300.0, 200.0)
	panel.add_message(ChatPanel.LOCAL_NAME, "a".repeat(80))
	await get_tree().process_frame
	_expect(list.get_line_count() > 3, "a word of 80 takes %d lines" % list.get_line_count())
	_expect(list.get_content_width() <= list.size.x, "a word of 80 is cut off")
	panel.free()


func _check_panel_at_bottom() -> void:
	var panel: ChatPanel = await _new_panel(30)
	var list: RichTextLabel = _list_of(panel)
	_expect(list.get_v_scroll_bar().max_value > list.size.y, "30 messages scroll")
	_expect(_is_at_bottom(list), "the panel starts at the newest message")
	panel.add_message(ChatPanel.LOCAL_NAME, LONG)
	await get_tree().process_frame
	await get_tree().process_frame
	_expect(_is_at_bottom(list), "a new message scrolls to the bottom")
	panel.place(0.0, 0.0)
	_expect(not panel.visible, "a height of 0 hides the panel")
	for i: int in 5:
		panel.add_message(ChatPanel.LOCAL_NAME, "closed")
	panel.place(0.0, 200.0)
	await get_tree().process_frame
	await get_tree().process_frame
	_expect(_is_at_bottom(list), "opened at the messages added while closed")
	panel.free()


func _check_panel_scrolled_up() -> void:
	# Below the limit.
	var panel: ChatPanel = await _new_panel(50)
	var bar: VScrollBar = _list_of(panel).get_v_scroll_bar()
	bar.value = 300.0
	panel.add_message(ChatPanel.LOCAL_NAME, LONG)
	await get_tree().process_frame
	await get_tree().process_frame
	_expect(bar.value == 300.0, "reading further up moved to %s" % bar.value)
	panel.free()

	# At the limit, where each new message removes the oldest.
	panel = await _new_panel(TUNING.panel_messages)
	var list: RichTextLabel = _list_of(panel)
	bar = list.get_v_scroll_bar()
	bar.value = 600.0
	var place: float = list.get_paragraph_offset(40) - bar.value
	for i: int in 3:
		panel.add_message(ChatPanel.LOCAL_NAME, LONG)
	await get_tree().process_frame
	await get_tree().process_frame
	var moved: float = list.get_paragraph_offset(37) - bar.value - place
	_expect(absf(moved) <= 1.0, "the line being read moved by %s" % moved)
	bar.value = 0.0
	panel.add_message(ChatPanel.LOCAL_NAME, LONG)
	await get_tree().process_frame
	await get_tree().process_frame
	_expect(bar.value == 0.0, "at the very top it moved to %s" % bar.value)
	panel.free()


## Godot scrolls a list up by a line at each change of its height, if it isn't at the end.
func _check_panel_resized() -> void:
	var panel: ChatPanel = await _new_panel(50)
	var list: RichTextLabel = _list_of(panel)
	var bar: VScrollBar = list.get_v_scroll_bar()
	bar.value = 300.0
	# Several in one frame, as in a fast drag, and in frames of their own.
	for height: float in [210.0, 220.0, 260.0, 230.0]:
		panel.place(0.0, height)
	await get_tree().process_frame
	_expect(bar.value == 300.0, "dragged in one frame, reading moved to %s" % bar.value)
	for height: float in [300.0, 180.0, 0.0, 200.0]:
		panel.place(0.0, height)
		await get_tree().process_frame
	_expect(bar.value == 300.0, "dragged over frames, reading moved to %s" % bar.value)

	# Made so large that its end shows: from there on it follows new messages again.
	bar.value = 400.0
	panel.place(0.0, 1100.0)
	await get_tree().process_frame
	await get_tree().process_frame
	_expect(_is_at_bottom(list), "enlarged to its end")
	panel.add_message(ChatPanel.LOCAL_NAME, LONG)
	await get_tree().process_frame
	await get_tree().process_frame
	_expect(_is_at_bottom(list), "a new message doesn't show after enlarging")
	panel.place(0.0, 200.0)
	await get_tree().process_frame
	await get_tree().process_frame
	_expect(_is_at_bottom(list), "made small again, the newest message is gone")
	panel.free()
