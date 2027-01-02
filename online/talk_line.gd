class_name TalkLine
extends RefCounted
## One thing that goes around when players talk: a chat message, or a part of a talk with an
## NPC.

enum Kind {
	## A chat message.
	SAID,
	## A player would like to talk with the NPC.
	WANTS_TURN,
	## Only from the host: the sender has the turn with the NPC.
	TURN_OF,
	ASKED,
	## The answer so far, whole.
	GROWING,
	ANSWERED,
	## The talk is over.
	ENDED,
}

const NOBODY: int = 0

var kind: Kind
## The player it is about.
var sender: int = NOBODY
## Number of the NPC in the level's list.
var npc: int = 0
## An AI model wrote the answer.
var is_by_ai: bool = false
var text: String = ""


static func said(words: String) -> TalkLine:
	var line: TalkLine = TalkLine.new(Kind.SAID)
	line.text = words
	return line


static func in_talk(as_kind: Kind, with_npc: int, words: String = "", by_ai: bool = false) -> TalkLine:
	var line: TalkLine = TalkLine.new(as_kind)
	line.npc = with_npc
	line.text = words
	line.is_by_ai = by_ai
	return line


func _init(as_kind: Kind) -> void:
	kind = as_kind


func has_text() -> bool:
	return kind in [Kind.SAID, Kind.ASKED, Kind.GROWING, Kind.ANSWERED]


func is_answer() -> bool:
	return kind == Kind.GROWING or kind == Kind.ANSWERED
