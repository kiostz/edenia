extends Node
## Load test: time per frame on the full test level with `--count` NPCs: out of reach, all
## in reach, and all of them saying a reply that grows word by word. Run it in a real window
## with `--disable-vsync --fixed-fps 60` and `-- --count=<n>`.

const LEVEL: PackedScene = preload("res://world/testplay_full_level.tscn")
const NPC: PackedScene = preload("res://npc/npc.tscn")
const WARMUP_FRAMES: int = 60
const MEASURED_FRAMES: int = 600
## Frames between two words, about as fast as the model writes.
const FRAMES_PER_WORD: int = 6
const PHASES: Array[String] = ["out of reach", "in reach", "reply"]
const FAR: Vector2 = Vector2(160.0, 672.0)
const NEAR: Vector2 = Vector2(480.0, 712.0)
const REPLY: String = "The cave is east of the water. It has pits that block the way, so walk around them and look for the mine carts on the rails. I like the skeletons there best."

## Used when no --count is given.
@export var expected_count: int = 1

var _phase: int = 0
var _frame: int = -WARMUP_FRAMES
var _last_usec: int = 0
var _times: PackedFloat64Array = PackedFloat64Array()
var _npcs: Array[Npc] = []
var _words: PackedStringArray = REPLY.split(" ")
var _player: Player


func _ready() -> void:
	var count: int = expected_count
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--count="):
			count = argument.trim_prefix("--count=").to_int()
	var level: Node = LEVEL.instantiate()
	var sorted: Node = level.get_node(^"Sorted")
	var kiostz: Npc = sorted.get_node(^"Kiostz") as Npc
	_npcs.append(kiostz)
	for i: int in range(1, count):
		var npc: Npc = NPC.instantiate() as Npc
		npc.sheet = kiostz.sheet
		npc.replies = kiostz.replies
		# In a row to the left, all within reach of NEAR for up to four.
		npc.position = kiostz.position - Vector2(26.0 * i, 0.0)
		sorted.add_child(npc)
		_npcs.append(npc)
	(level.get_node(^"LevelHud") as LevelHud).npcs = _npcs
	add_child(level)
	# No model: its cost is measured by `test_load_ai`.
	var idle: Replier = Replier.new()
	add_child(idle)
	(level.get_node(^"LevelHud/NpcTalk") as NpcTalk).use_replier(idle)
	_player = sorted.get_node(^"Player") as Player
	_player.position = FAR


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	if _frame > 0:
		_times.append((now - _last_usec) / 1000.0)
	_last_usec = now
	_frame += 1
	if PHASES[_phase] == "reply" and _frame % FRAMES_PER_WORD == 0:
		var shown: int = floori(_frame / float(FRAMES_PER_WORD)) % _words.size() + 1
		var text: String = " ".join(_words.slice(0, shown))
		for npc: Npc in _npcs:
			npc.say(text)
	if _times.size() == MEASURED_FRAMES:
		_report()
		_times.clear()
		_frame = -WARMUP_FRAMES
		_phase += 1
		if _phase == PHASES.size():
			set_process(false)
			get_tree().quit()
			return
		_player.position = NEAR


func _report() -> void:
	_times.sort()
	print("load: count=%d phase=%s frame_ms median=%.2f p95=%.2f p99=%.2f memory_mb=%.1f" % [
		_npcs.size(), PHASES[_phase], _times[floori(MEASURED_FRAMES * 0.5)],
		_times[floori(MEASURED_FRAMES * 0.95)], _times[floori(MEASURED_FRAMES * 0.99)],
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
	])
