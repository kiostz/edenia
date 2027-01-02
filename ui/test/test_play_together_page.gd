extends Node
## Automatic checks of the page for playing together, in the menu as on a computer and as on
## a phone: what can be pressed, what is reported, and the steps back. A wrong result is a
## push_error(), which `smoke` catches. The look needs a real window.

const GAME_MENU: PackedScene = preload("res://ui/game_menu.tscn")

var _checks: int = 0
var _finished: bool = false
var _menu: GameMenu
var _page: PlayTogetherPage
var _name: LineEdit
var _code: LineEdit
var _host: Button
var _join: Button
var _reported: Array[String] = []
var _muted: Array[String] = []


func _ready() -> void:
	_menu = GAME_MENU.instantiate()
	add_child(_menu)
	_page = _menu.together_page()
	_name = _page.get_node("Form/NameRow/Name")
	_code = _page.get_node("Form/CodeRow/Code")
	_host = _page.get_node("Form/Host")
	_join = _page.get_node("Form/CodeRow/Join")
	_page.host_chosen.connect(func(who: String) -> void: _reported.append("host " + who))
	_page.join_chosen.connect(
		func(who: String, code: String) -> void: _reported.append("join %s %s" % [who, code])
	)
	_page.cancel_chosen.connect(func() -> void: _reported.append("cancel"))
	_page.leave_chosen.connect(func() -> void: _reported.append("leave"))
	_page.mute_chosen.connect(func(id: int, on: bool) -> void: _muted.append("%d %s" % [id, on]))
	await get_tree().process_frame
	await _check_form()
	await _check_views()
	await _check_mute()
	await _check_missing()
	_finished = true
	print("play together page: %d checks done" % _checks)


func _exit_tree() -> void:
	if not _finished:
		push_error("play together page: the checks did not finish")


func _expect(passed: bool, what: String) -> void:
	_checks += 1
	if not passed:
		push_error("play together page: " + what)


func _expect_reported(what: String) -> void:
	_expect("; ".join(_reported) == what, "reported %s, not %s" % ["; ".join(_reported), what])
	_reported.clear()


func _type(field: LineEdit, text: String) -> void:
	field.grab_focus()
	field.edit()
	field.clear()
	field.text_changed.emit("")
	for letter: String in text:
		var event: InputEventKey = InputEventKey.new()
		event.unicode = letter.unicode_at(0)
		event.pressed = true
		get_viewport().push_input(event)
	# A field reports its changes later in the frame.
	await get_tree().process_frame


func _press(button: Button) -> void:
	_expect(button.is_visible_in_tree(), "%s is hidden" % button.name)
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = button.get_global_rect().get_center()
		event.pressed = pressed
		get_viewport().push_input(event, true)


func _node(path: String) -> Control:
	return _page.get_node(path)


func _check_form() -> void:
	_menu.open(true)
	_menu.open_together()
	await get_tree().process_frame
	_expect(_page.is_visible_in_tree() and _name.has_focus(), "the page opens on the empty name")
	_expect(_host.disabled and _join.disabled, "without a name")
	_press(_host)
	_expect_reported("")
	await _type(_name, "   ")
	_expect(_host.disabled, "a name of spaces")
	await _type(_name, " Tom with a very long name")
	_expect(_name.text.length() == 16, "the name has %d characters" % _name.text.length())
	await _type(_name, " Tom ")
	_expect(not _host.disabled and _join.disabled, "with a name, without a code")
	_press(_host)
	_expect_reported("host Tom")
	await _type(_code, "k7p-m2")
	_expect(_code.text == "K7PM2" and _join.disabled, "five signs: " + _code.text)
	_press(_join)
	_expect_reported("")
	await _type(_code, "k7p-m2xyz0")
	_expect(_code.text == "K7PM2X" and not _join.disabled, "six signs: " + _code.text)
	_press(_join)
	_expect_reported("join Tom K7PM2X")
	_menu.set_phone(true)
	_expect(not _host.visible and not _join.disabled, "a phone can host, or can't join")
	_menu.set_phone(false)


func _check_views() -> void:
	_page.show_waiting("Connecting…")
	await get_tree().process_frame
	_expect(not _node("Form").visible, "the form while connecting")
	_press(_node("Cancel") as Button)
	_expect_reported("cancel")
	_page.show_failure("No map has this code.", true)
	await get_tree().process_frame
	_expect((_node("Message") as Label).text == "No map has this code.", "the reason")
	_press(_node("Again") as Button)
	_expect_reported("join Tom K7PM2X")
	_press(_node("Back") as Button)
	_expect(_node("Form").visible and _page.visible, "Back from a reason goes to the form")
	_page.show_failure("The host closed the map.", false)
	_expect(not _node("Again").visible, "Try again without a try")
	_page.show_together("K7PM2X", {1: "Tom", 2: "Mia"}, 1, [], true)
	await get_tree().process_frame
	_expect(_rows() == "Tom (you) | Mia Mute", "who is here: " + _rows())
	_expect((_node("Together/Leave") as Button).text == "Stop hosting", "the host's button")
	_press(_node("Together/Leave") as Button)
	_expect_reported("leave")
	_menu.go_back()
	_expect(_menu.is_open() and not _page.visible, "back to the menu")
	_menu.close()
	_menu.open_together()
	_expect(_menu.is_open() and _page.visible, "straight to the page")
	_menu.close()
	_expect(not _page.visible, "the page stays after closing")


func _rows() -> String:
	var found: PackedStringArray = PackedStringArray()
	for id: int in _page._rows:
		var row: PlayTogetherPage.Row = _page._rows[id]
		found.append(row.label.text + (" " + row.mute.text if row.mute.visible else ""))
	return " | ".join(found)


func _check_mute() -> void:
	_menu.open_together()
	var players: Dictionary[int, String] = {1: "Ann"}
	_page.show_together("K7PM2X", players, 1, [], true)
	_expect(_rows() == "Ann (you)", "alone: " + _rows())
	for id: int in range(2, 17):
		players[id] = "Player %d" % id
	_page.show_together("K7PM2X", players, 5, [3], false)
	for frame: int in 3:
		await get_tree().process_frame
	_expect(_rows().contains("Player 3 Unmute | Player 4 Mute | Player 5 (you) |"), "16 players: " + _rows())
	_expect(_page.get_global_rect().end.y <= get_viewport().get_visible_rect().size.y, "the page is too high")
	_press(_page._rows[2].mute)
	_press(_page._rows[3].mute)
	_expect(_muted == ["2 true", "3 false"], "muting: %s" % [_muted])
	_muted.clear()
	_page._rows[16].mute.grab_focus()
	for frame: int in 2:
		await get_tree().process_frame
	var scroll: ScrollContainer = _node("Together/Scroll")
	_expect(
		scroll.get_global_rect().grow(1.0).encloses(_page._rows[16].mute.get_global_rect()),
		"the highlighted button is out of sight"
	)
	var at: int = scroll.scroll_vertical
	players.erase(2)
	_page.show_together("K7PM2X", players, 5, [3, 16], false)
	for frame: int in 2:
		await get_tree().process_frame
	_expect(_page._rows[16].mute.has_focus() and scroll.scroll_vertical >= at - 64, "the place in the list is lost")
	_press(_page._rows[16].mute)
	_expect(_muted == ["16 false"], "after someone left: %s" % [_muted])
	_page._rows[16].mute.grab_focus()
	players.erase(16)
	_page.show_together("K7PM2X", players, 5, [3], false)
	_expect(_page._copy.has_focus(), "nothing is highlighted any more")
	_menu.close()


func _check_missing() -> void:
	_page.show_form()
	_page.set_can_play(false)
	_menu.open_together()
	await get_tree().process_frame
	_expect(_host.disabled and _join.disabled, "playing together without the add-on")
	_expect(_node("Form/Missing").visible, "nothing says that it isn't in this version")
