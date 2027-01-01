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
	await get_tree().process_frame
	await _check_form()
	await _check_views()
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
	_page.show_together("K7PM2X", ["Tom", "Mia"] as Array[String], true)
	await get_tree().process_frame
	_expect((_node("Together/Players") as Label).text == "Here: Tom, Mia", "who is here")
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


func _check_missing() -> void:
	_page.show_form()
	_page.set_can_play(false)
	_menu.open_together()
	await get_tree().process_frame
	_expect(_host.disabled and _join.disabled, "playing together without the add-on")
	_expect(_node("Form/Missing").visible, "nothing says that it isn't in this version")
