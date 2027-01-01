extends Node
## Automatic checks of names, codes and who may join. A wrong result is a push_error(),
## which `smoke` catches.

const TUNING: OnlineTuning = preload("res://online/online_tuning.tres")

var _checks: int = 0
var _finished: bool = false


func _ready() -> void:
	_check_names()
	_check_codes()
	_check_joining()
	_finished = true
	print("join rules: %d checks done" % _checks)


func _exit_tree() -> void:
	if not _finished:
		push_error("join rules: the checks did not finish")


func _expect(passed: bool, what: String) -> void:
	_checks += 1
	if not passed:
		push_error("join rules: " + what)


func _check_names() -> void:
	var names: Dictionary[String, String] = {
		"": "", " ": "", "\u200b\u2060": "", "a": "a", "  Tom ": "Tom", "Tom B": "Tom B",
		"abcdefghijklmnop": "abcdefghijklmnop", "abcdefghijklmnopq": "abcdefghijklmnop",
		"abcdefghijklmno pq": "abcdefghijklmno", "To\nm": "Tom", "T\u202eom\t": "Tom",
		"Zoë": "Zoë", "トム": "トム",
	}
	for typed: String in names:
		var typed_name: String = JoinCheck.clean_name(typed)
		_expect(typed_name == names[typed], "the name %s became %s" % [typed.c_escape(), typed_name.c_escape()])
	for other: String in ["tom", "TOM", " Tom ", "T\u200bom"]:
		_expect(JoinCheck.is_same_name("Tom", other), "%s is not Tom" % other.c_escape())
	_expect(not JoinCheck.is_same_name("Tom", "Tomm"), "Tomm is Tom")


func _check_codes() -> void:
	var codes: Dictionary[String, String] = {
		"": "", "k7p-m2x": "K7PM2X", " K7P M2X\n": "K7PM2X", "K7PM2": "K7PM2",
		"K7PM2XA": "K7PM2X", "OIL01": "", "oil01A": "A", "?!é": "",
	}
	for typed: String in codes:
		_expect(
			JoinCode.clean(typed) == codes[typed],
			"the code %s became %s" % [typed.c_escape(), JoinCode.clean(typed)]
		)
	_expect(JoinCode.is_complete("K7PM2X"), "6 signs are not a code")
	for code: String in ["", "K7PM2", "K7PM2XA", "k7pm2x", "K7PM20"]:
		_expect(not JoinCode.is_complete(code), "%s is a code" % code)
	_expect(JoinCode.SIGNS.length() == 31, "a code has 31 signs to pick from")


func _check_joining() -> void:
	var present: Array[String] = ["Host"]
	_expect(_answer("Tom", present) == JoinCheck.Answer.WELCOME, "the second player is refused")
	for typed_name: String in ["host", "HOST "]:
		_expect(_answer(typed_name, present) == JoinCheck.Answer.NAME_TAKEN, "%s joins the host" % typed_name)
	_expect(_answer(" ", present) == JoinCheck.Answer.NO_NAME, "joins without a name")
	while present.size() < 15:
		present.append("Player %d" % present.size())
	_expect(_answer("Tom", present) == JoinCheck.Answer.WELCOME, "the 16th player is refused")
	present.append("Tom")
	_expect(_answer("Mia", present) == JoinCheck.Answer.FULL, "a 17th player joins")
	_expect(_answer("tom", present) == JoinCheck.Answer.FULL, "full comes before the name")
	present.erase("Player 3")
	_expect(_answer("Mia", present) == JoinCheck.Answer.WELCOME, "no room after one left")
	_expect(_answer("player 3", present) == JoinCheck.Answer.WELCOME, "the name of who left is kept")
	_expect(_answer("tom", present) == JoinCheck.Answer.NAME_TAKEN, "a second Tom joins")
	present.append("Mia")
	for version: int in [TUNING.version - 1, TUNING.version + 1]:
		_expect(
			JoinCheck.answer(TUNING, version, "tom", present) == JoinCheck.Answer.OTHER_VERSION,
			"version %d joins" % version
		)


func _answer(typed_name: String, present: Array[String]) -> JoinCheck.Answer:
	return JoinCheck.answer(TUNING, TUNING.version, typed_name, present)
