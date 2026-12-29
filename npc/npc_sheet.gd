class_name NpcSheet
extends Resource
## What the AI model is told about one NPC. Another NPC needs only another sheet.

@export var npc_name: String = ""
## Who they are and how they speak.
@export_multiline var personality: String = ""
## What they know: places, how to walk, jump and chat. Everything else they don't know.
@export_multiline var knowledge: String = ""


## The text the model reads before a talk.
func text() -> String:
	return "%s\n\nFacts:\n%s" % [personality.strip_edges(), knowledge.strip_edges()]
