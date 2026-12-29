# 0002: Store map objects as tiles with a height

**Status:** Accepted (2026-12-29)
**Date:** 2026-12-29
**Engine version:** 4.8.stable.official.6b1d9928d

## APIs checked

- `TileSet` custom data and physics layers — https://docs.godotengine.org/en/4.8/classes/class_tileset.html — tiles can carry named values and collision shapes; several physics layers can exist, each with its own collision layer.
- `TileMapLayer.set_cell`, `erase_cell`, `get_cell_tile_data`, `tile_map_data` — https://docs.godotengine.org/en/4.8/classes/class_tilemaplayer.html — one tile per cell per layer; changes are grouped at the end of the frame; large updates are expensive; the whole layer can be read as bytes. Nothing on the page syncs it between players.
- `TileSetAtlasSource.create_tile(atlas_coords, size)` — https://docs.godotengine.org/en/4.8/classes/class_tilesetatlassource.html — one tile can cover several cells of the picture, which trees and tables need.
- Scene tiles — https://docs.godotengine.org/en/4.8/tutorials/2d/using_tilesets.html — cost more than plain tiles; use only when needed.
- `MultiplayerSpawner` — https://docs.godotengine.org/en/4.8/classes/class_multiplayerspawner.html — copies new scenes from the server to other players.

## Context

Scene structure is on the hard-to-undo list in `AGENTS.md`. Height rules, placing and breaking, saving and multiplayer will all read this data. With no decision, each feature would invent its own.

## Decision

Ground and objects are separate `TileMapLayer`s. Each object tile carries its drawn height in game pixels and a mark for water or pit. An object is identified by its square and a level number, which is 0 until stacking exists. The user picked this on 2026-12-29, with placing, breaking and multiplayer in mind. After the first play on the same day, the height changed from half squares to drawn pixels: a fixed half square left the player floating above lower props. Accepted with the [spec](../specs/2026-12-29-block-heights-and-jump.md) on the same day.

## Options considered

### A. Tiles with a height (picked)

- Pros: placing or breaking changes one square; one small message per change; a new player can be sent the map as data; painted in the editor.
- Cons: a tile can't hold details of one object, such as a chest's contents; the network message is ours to write.
- Each climbable height uses one of Godot's 32 collision layers.
- Breaks first as load grows: many squares changing in one frame, then sending a large map to a new player.
- Standard way? Yes. Godot's tile guide (above) reserves scenes for tiles that need behaviour. Minecraft stores ordinary blocks as [grid data](https://minecraft.wiki/w/Chunk_format), adds [an extra record](https://minecraft.wiki/w/Block_entity) only where needed, and sends [one update per changed block](https://minecraft.wiki/w/Java_Edition_protocol/Packets) (community wiki).
- Why it wins: it is the cheaper route in Godot's docs and matches a game built around placing and breaking.
- Risk if ignored: moving from scenes to tiles later rewrites the map, saves and networking together.

### B. One scene per object

- Pros: each object can have its own script; Godot can copy new scenes to other players.
- Cons: every stool is something to create, track and sync.
- Breaks first as load grows: thousands of placed objects, on phones first.
- Standard way? Only for objects with behaviour (Godot's tile guide).
- Why it loses: most objects here have no behaviour.

## Cost

| Cost | Number | Measured or estimated | How |
|---|---|---|---|
| Frame time | NOT MEASURED (budget NOT SET) | none | load test in the spec's second slice |
| Memory | NOT MEASURED (budget NOT SET) | none | same load test |
| Build size | NOT MEASURED (budget NOT SET) | none | one 448 by 304 pixel picture |

## Rules it adds

- Map objects are tiles in a `TileMapLayer`; an object gets its own scene only when it has behaviour or its own data (0002).
- Gameplay code identifies an object by square and level, never by node (0002).
- Height rules read map data and player state only, never sprites or animations (0002).

## Validation

Boundary checks of the height rules in the first slice. The load test in the second slice, at the level's size and four times it.

## Depends on / Supersedes

none
