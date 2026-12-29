class_name KeyNames
extends RefCounted
## The player's own keys by the names that sheets and written replies use: `{jump}`.


static func of(settings: GameSettings) -> Dictionary[String, String]:
	var names: Dictionary[String, String] = {}
	for action: StringName in GameSettings.ACTIONS:
		names[String(action)] = ControlsPage.key_name(settings.key_of(action))
	return names
