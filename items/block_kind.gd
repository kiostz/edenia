class_name BlockKind
extends ItemKind
## An item that can also stand on the map. Its height, shape and drawing order are in the
## tile set.

## Its tile in the sheet of the map's tile set.
@export var tile: Vector2i = Vector2i.ZERO
## Other drawings of it that a map may hold, such as an open chest. Broken, they give the
## same item.
@export var also_tiles: Array[Vector2i] = []
## How many hits break it.
@export var hardness: int = 4
