class_name ItemKind
extends Resource
## A kind of item: what the bag, piles and saves need to know of it.

## A short word such as `potion`. Saves hold it, so it never changes once they exist.
@export var id: StringName = &""
@export var name: String = ""
@export var icon: Texture2D
## The most that one slot of the bag holds.
@export var stack_limit: int = 100
