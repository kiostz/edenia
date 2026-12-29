class_name BlockedWords
extends Resource
## Words that are neither given to the AI nor shown from it. Only whole words count, so a
## harmless word that contains one passes. A first net for the test version: before a
## release the game needs a stronger check.

## Letters that are often written as something else.
const DISGUISES: Dictionary[String, String] = {
	"0": "o", "1": "i", "!": "i", "3": "e", "4": "a", "@": "a", "5": "s", "$": "s", "7": "t",
}

## In small letters.
@export var words: PackedStringArray = PackedStringArray():
	set(value):
		words = value
		_lookup.clear()
		for word: String in value:
			_lookup[word] = true

var _lookup: Dictionary[String, bool] = {}


## The words of `text`: its runs of letters, digits and apostrophes.
static func split(text: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	var word: String = ""
	for letter: String in text:
		if is_part_of_word(letter):
			word += letter
		elif not word.is_empty():
			found.append(word)
			word = ""
	if not word.is_empty():
		found.append(word)
	return found


static func is_part_of_word(letter: String) -> bool:
	return letter == "'" or letter.to_lower() != letter.to_upper() or letter.is_valid_int()


func holds(text: String) -> bool:
	var plain: String = text.to_lower()
	if _holds_word(plain):
		return true
	var uncovered: String = ""
	for i: int in plain.length():
		# At the end of a word, "!" is only an exclamation mark.
		var is_mark: bool = plain[i] == "!" and (i + 1 == plain.length() or not is_part_of_word(plain[i + 1]))
		uncovered += plain[i] if is_mark else DISGUISES.get(plain[i], plain[i])
	return uncovered != plain and _holds_word(uncovered)


func _holds_word(text: String) -> bool:
	for word: String in split(text):
		if _lookup.has(word):
			return true
	return false
