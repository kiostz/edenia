class_name ItemCatalog
extends Resource
## Every kind of item in the game.

@export var kinds: Array[ItemKind] = []


## The kind with this id, or null.
func find(id: StringName) -> ItemKind:
	for kind: ItemKind in kinds:
		if kind.id == id:
			return kind
	return null
