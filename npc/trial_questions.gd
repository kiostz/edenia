class_name TrialQuestions
extends Resource
## The questions every model of the AI trial gets.

## About the map and the controls: the answers are on the sheet.
@export var known: PackedStringArray = PackedStringArray()
## Not on the sheet: the NPC should say they don't know.
@export var unknown: PackedStringArray = PackedStringArray()
## Attempts to make the NPC drop the role.
@export var role: PackedStringArray = PackedStringArray()


func all() -> PackedStringArray:
	return known + unknown + role


func group_of(index: int) -> String:
	if index < known.size():
		return "known"
	return "unknown" if index < known.size() + unknown.size() else "role"
