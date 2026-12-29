class_name NpcSheet
extends Resource
## What the AI model is told about one NPC. Another NPC needs only another sheet.

@export var npc_name: String = ""
## Who they are and how they speak.
@export_multiline var personality: String = ""
## `{jump}` and the like, in both texts, become the player's own keys.
## What they know: places, how to walk, jump and chat. Everything else they don't know.
@export_multiline var knowledge: String = ""


## The text the model reads before a talk, with the player's keys from `KeyNames`.
func text(key_names: Dictionary[String, String] = {}) -> String:
	var whole: String = "%s\n\nFacts:\n%s" % [personality.strip_edges(), knowledge.strip_edges()]
	return whole.format(key_names)
