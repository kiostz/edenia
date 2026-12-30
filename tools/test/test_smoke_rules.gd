extends Node
## Automatic checks of how many tests smoke runs at once, for any computer, and of how it
## reads macOS's `top`. A wrong result is a push_error(), which `smoke` catches.

const Smoke: GDScript = preload("res://tools/smoke.gd")
const GB: int = 1_000_000_000

var _checks: int = 0
var _finished: bool = false


func _ready() -> void:
	_check_at_once()
	_check_idle_share()
	_finished = true
	print("smoke rules: %d checks done" % _checks)


func _exit_tree() -> void:
	if not _finished:
		push_error("smoke rules: the checks did not finish")


func _expect(passed: bool, what: String) -> void:
	_checks += 1
	if not passed:
		push_error("smoke rules: " + what)


func _expect_at_once(threads: int, idle: float, available: int, wanted: int, why: String) -> void:
	var got: int = Smoke.at_once(threads, idle, available)
	_expect(got == wanted, "%s: %d at once, not %d" % [why, got, wanted])


func _expect_idle(text: String, wanted: float, why: String) -> void:
	var got: float = Smoke.idle_share(text)
	_expect(is_equal_approx(got, wanted), "%s: idle %s, not %s" % [why, got, wanted])


func _check_at_once() -> void:
	_expect_at_once(10, 1.0, 16 * GB, 5, "half the threads")
	_expect_at_once(10, 0.5, 16 * GB, 5, "exactly half idle")
	_expect_at_once(10, 0.49, 16 * GB, 4, "idle threads, rounded down")
	_expect_at_once(10, 0.07, 5 * GB, 1, "never below 1")
	_expect_at_once(32, 1.0, 32 * GB, 16, "grows with the computer")
	_expect_at_once(1, 1.0, 16 * GB, 1, "one thread")
	_expect_at_once(10, 1.0, 3 * GB, 3, "RAM decides")
	_expect_at_once(10, 1.0, 2_600_000_000, 2, "RAM for exactly two")
	_expect_at_once(10, 1.0, 2_599_999_999, 1, "RAM for just under two")
	_expect_at_once(10, 1.0, GB, 1, "less RAM than is set aside")
	_expect_at_once(10, 1.0, -1, 1, "unknown RAM")


func _check_idle_share() -> void:
	var first: String = "CPU usage: 60.0% user, 30.0% sys, 10.0% idle\n"
	var second: String = "CPU usage: 40.0% user, 20.0% sys, 40.0% idle\n"
	_expect_idle("Processes: 500\n" + first + "Processes: 501\n" + second, 0.4, "second line")
	_expect_idle(first, 1.0, "one line only")
	_expect_idle("", 1.0, "empty text")
	_expect_idle("top: command not found\n", 1.0, "other text")
