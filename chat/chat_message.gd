class_name ChatMessage
extends RefCounted
## Rules for the text of a chat message. Holds no nodes, so a server can use them too.

## Everything a paste can bring that would start a new line or jump ahead in one.
const BREAKS: Array[String] = ["\r\n", "\n", "\r", "\t", "\v", "\f", "\u0085", "\u2028", "\u2029"]


## `text` as it may be shown: on one line, without spaces at the ends, and at most
## `max_length` characters. Empty means there is nothing to send.
static func clean(text: String, max_length: int) -> String:
	var line: String = text
	for mark: String in BREAKS:
		line = line.replace(mark, " ")
	return line.strip_edges().left(max_length).strip_edges()
