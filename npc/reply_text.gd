class_name ReplyText
extends RefCounted
## Rules for the text of a reply an AI model wrote. Holds no nodes.

const ENDS: String = ".!?"


## `text` on one line, without double spaces or spaces at the ends.
static func clean(text: String) -> String:
	var line: String = ChatMessage.clean(text, text.length())
	while line.contains("  "):
		line = line.replace("  ", " ")
	return line


## True once `text`, still being written, holds all that will be shown.
static func is_full(text: String, tuning: AiTuning) -> bool:
	var line: String = clean(text)
	if line.length() > tuning.reply_length:
		return true
	var ends: PackedInt32Array = _sentence_ends(line)
	if ends.size() < tuning.reply_sentences:
		return false
	# "3." may still become "3.5".
	var end: int = ends[tuning.reply_sentences - 1]
	return end < line.length() or not (line[end - 1] == "." and end > 1 and line[end - 2].is_valid_int())


## `text` as it is shown: whole sentences if any fit, else whole words and "…".
static func cut(text: String, tuning: AiTuning) -> String:
	var line: String = clean(text)
	var ends: PackedInt32Array = _sentence_ends(line)
	if ends.size() >= tuning.reply_sentences:
		line = line.left(ends[tuning.reply_sentences - 1])
	if line.length() <= tuning.reply_length:
		return line
	for i: int in range(ends.size() - 1, -1, -1):
		if ends[i] <= tuning.reply_length:
			return line.left(ends[i])
	var room: int = tuning.reply_length - 1
	var space: int = line.rfind(" ", room)
	return line.left(space if space > 0 else room) + "…"


## Where each sentence stops: just after a mark that a space or the end follows.
static func _sentence_ends(line: String) -> PackedInt32Array:
	var ends: PackedInt32Array = PackedInt32Array()
	for i: int in line.length():
		if ENDS.contains(line[i]) and (i + 1 == line.length() or line[i + 1] == " "):
			ends.append(i + 1)
	return ends
