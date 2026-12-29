class_name WrittenReplies
extends Resource
## Lines written by us for one NPC, for when no AI model can answer. `{jump}` and the like
## become the player's own keys.

## The words that call for each line, separated by spaces, in the same order as `lines`.
@export var words: PackedStringArray = PackedStringArray()
@export_multiline var lines: PackedStringArray = PackedStringArray()
## For a question that no word fits.
@export_multiline var other: String = ""
## When a reply takes too long.
@export_multiline var lost_thought: String = ""
## When the message or the reply holds a blocked word.
@export_multiline var blocked: String = ""


## The line with the most words in `question`, the first of equals.
func line_for(question: String) -> String:
	var asked: PackedStringArray = BlockedWords.split(question.to_lower())
	var best: String = other
	var most: int = 0
	for index: int in mini(words.size(), lines.size()):
		var hits: int = 0
		for word: String in words[index].split(" ", false):
			hits += int(word in asked)
		if hits > most:
			most = hits
			best = lines[index]
	return best
