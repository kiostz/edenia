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


## The block that `tile` of the map's sheet shows, or null.
func block_of(tile: Vector2i) -> BlockKind:
	for kind: ItemKind in kinds:
		var block: BlockKind = kind as BlockKind
		if block != null and (block.tile == tile or tile in block.also_tiles):
			return block
	return null
