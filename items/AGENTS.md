# items

Every kind of item in the game: what it is called, how it looks, and which ones can stand on the map.

## Files

- `item_kind.gd`: `ItemKind`, one kind of item: id, name, icon, and how many one slot holds.
- `block_kind.gd`: `BlockKind`, an item that can also stand on the map, with its tile in the sheet, other tiles that show it, and its hardness: how many hits break it.
- `item_catalog.gd` / `item_catalog.tres`: `ItemCatalog`, the list of every kind. `find()` gets one by its id, `block_of()` a block by its tile.
- `loose/<id>/<id>.tres`: the 7 items that are only carried. `blocks/<id>/<id>.tres`: the 8 that are blocks.
- `test/test_items.tscn`, `test/test_items.gd`: automatic checks of the list. A wrong result prints an error.

## How it works

- New item: a folder with its `.tres` file, and a line in `item_catalog.tres`. The checks fail if a file isn't in the list, an id is used twice, an icon or tile is missing, or two blocks share a tile.
- Items are compared as objects: Godot loads each file once, so the same kind is the same object everywhere.
- An id never changes once saves exist, because they hold it. The name may.
- Icons are parts of `world/sprites/some_tiles.png` (`AtlasTexture`), so they add no picture files. An icon may be larger than one tile; it is drawn to fit.
- A block's height, shape and drawing order are in the tile set, not here ([world](../world/AGENTS.md)).
- Godot has a class `ItemList`, so the list is called `ItemCatalog`.

## Used by other features

- [inventory](../inventory/AGENTS.md) carries, shows and drops them.
- [building](../building/AGENTS.md) breaks and places the blocks.

## Decisions

- One file per item, in a folder of its own, and one list. Cost if wrong: move the files. (2026-12-31)
- 100 of a kind fit in one slot. Cost if wrong: one number per item. (2026-12-31)

## Scaling

15 kinds. Nothing runs per kind while playing, so there is no load test. `find()` and `block_of()` walk the list; from a few hundred kinds on, or if something calls it every frame, look the ids up in a dictionary.
