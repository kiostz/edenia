class_name JoinCheck
extends RefCounted
## Who may join. Holds no nodes, so a server can use it too.

enum Answer { WELCOME, OTHER_VERSION, FULL, NAME_TAKEN, NO_NAME }

const LONGEST_NAME: int = 16
## Characters that show nothing, or change how the text around them is shown: from, to.
const INVISIBLE: Array[Vector2i] = [
	Vector2i(0x00, 0x1F), Vector2i(0x7F, 0x9F), Vector2i(0xAD, 0xAD), Vector2i(0x34F, 0x34F),
	Vector2i(0x61C, 0x61C), Vector2i(0x115F, 0x1160), Vector2i(0x17B4, 0x17B5),
	Vector2i(0x180B, 0x180F), Vector2i(0x200B, 0x200F), Vector2i(0x2028, 0x202E),
	Vector2i(0x2060, 0x206F), Vector2i(0x3164, 0x3164), Vector2i(0xFE00, 0xFE0F),
	Vector2i(0xFEFF, 0xFEFF), Vector2i(0xFFA0, 0xFFA0), Vector2i(0xFFF0, 0xFFFB),
	Vector2i(0xE0000, 0xE0FFF),
]


## `typed` as a name that can be shown. Empty means that it is none.
static func clean_name(typed: String) -> String:
	var name: String = ""
	for letter: String in typed:
		if not _is_invisible(letter.unicode_at(0)):
			name += letter
	return name.strip_edges().left(LONGEST_NAME).strip_edges()


## "tom" and "Tom" are the same player.
static func is_same_name(one: String, other: String) -> bool:
	return clean_name(one).to_lower() == clean_name(other).to_lower()


## Whether a visitor may join the players called `present`, the host among them.
static func answer(
	tuning: OnlineTuning, version: int, name: String, present: Array[String]
) -> Answer:
	if version != tuning.version:
		return Answer.OTHER_VERSION
	if clean_name(name).is_empty():
		return Answer.NO_NAME
	if present.size() >= tuning.most_players:
		return Answer.FULL
	for other: String in present:
		if is_same_name(name, other):
			return Answer.NAME_TAKEN
	return Answer.WELCOME


static func _is_invisible(code: int) -> bool:
	for group: Vector2i in INVISIBLE:
		if code >= group.x and code <= group.y:
			return true
	return false
