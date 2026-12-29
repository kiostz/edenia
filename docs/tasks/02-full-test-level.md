# Task 02: the player can walk a large test level with every tile, water and pits

**State:** done
**Date:** 2026-12-29
**Size:** slice 2 of [Block heights and jumping](../specs/2026-12-29-block-heights-and-jump.md)
**Read first:** `AGENTS.md`; `.claude/rules/` (`gdscript.md`, `scenes.md`, `performance.md`, `architecture.md`); the spec above; [ADR 0002](../adr/0002-map-objects-as-tiles.md); [task 01](01-jump-and-height-rules.md) (shapes, drawing order, found while building); `world/AGENTS.md` and all of `world/`; `player/AGENTS.md`, `player/player.gd`, `player/player.tscn`; `ui/AGENTS.md`, `chat/AGENTS.md`; the node paths at the top of `ui/test/test_top_bar.gd` and `chat/test/test_chat.gd`

## Behaviour

A square is 16 sheet pixels, drawn at 4x: 64 game pixels. "Pixels" means game pixels unless it says sheet pixels. Squares are column,row from 0.

1. `world/testplay_full_level.tscn` is one map of 72 by 20 squares with four areas side by side, each 18 wide: grass and village, water, cave, brick. It holds every drawing of the tile sheet ([picture](../mockups/2026-12-29-full-level-map.png)).
2. The player starts on square 2,10, between a row of low objects (row 9) and a row of tall ones (row 12).
3. The camera keeps the player in the middle of the screen, without delay, and stops at the edges of the map. At the top it stops 40 pixels higher, so the top bar covers empty space and not the first row. On a phone with a notch it stops higher by the notch too.
4. Low objects can be jumped onto, tall ones always block. The heights are in the table under Build.
5. Water and pits block the whole square, on foot and in the air, from any feet height. They store height 0 and the mark `water` or `pit`.
6. Trees block only at the trunk. The leaves cover a player behind the tree, and the player can stand beside the trunk.
7. Flat decorations and dropped items never block. The player is always drawn in front of them.
8. Top bar, chat, message bubbles and touch controls work as in `world/testplay_small_map.tscn`. Bar, panel, text field and touch controls stay fixed on the screen while the map moves. Bubbles move with the player and stay on the screen.
9. The ` key outlines all bases here too, water and pits included.

Edges:

- No input: nothing moves, the camera included.
- Jumping: the camera follows the ground position, so the view does not bob. Only the drawing rises.
- Map edge: stops the player at every feet height.
- Player in a corner of the map: no longer in the middle of the screen, still fully visible, except at the top edge, where the closed bar covers the head (ruled below).
- Window or phone shape changes: the camera adapts by itself. The map is larger than the view down to a shape of 1152 by 1320.
- Typing, open panel: the player stands still or keeps walking as before; the camera has no part in it.
- Interrupted, pause, scene change: the game has no damage, pause menu or scene change yet.

## Controls

| | Desktop | Touch |
|---|---|---|
| Move, jump, chat, top bar | unchanged | unchanged |

No new input action. The camera has no controls.

## Art, sound and saving

- Art: `world/sprites/some_tiles.png` holds everything. No placeholder is needed.
- Sound: none.
- Saved: nothing.

## Not in this task

- Swimming, falling in, walking over water or pits: later (spec).
- Placing, breaking, stacking, picking up items, opening chests, entering the house or the cave, network code: outside the spec.
- Making this level the main scene. `player/testplay_walk.tscn` stays the main scene and gets no camera.
- Camera smoothing, zoom and shake.
- A phone build. None is set up, so the phone and Mac rows stay NOT MEASURED.

## How others do it

- [Scroll Back](https://www.gamedeveloper.com/design/scroll-back-the-theory-and-practice-of-cameras-in-side-scrollers), Itay Keren, studio Untame (developer article from a GDC talk, about side-scrollers): keeping the player in the middle is "position-locking", which it finds fitting for Terraria; stopping at the level's edge is "edge-snapping". We take both.
- [Godot, Camera2D](https://docs.godotengine.org/en/4.8/classes/class_camera2d.html) (docs): limits stop the camera at the map's edge. The page does not say what happens when the limits are smaller than the view, so the map is made larger than any expected view.
- [RPG Maker](https://www.rpgmakerweb.com/blog/exploring-the-tileset-tab-in-the-database) (engine maker's blog): a setting lets the player walk under a tile, "perfect for trees or other tall tiles". [Ulix](https://sipondo.github.io/ulix-docsflow/guide_layers.html) (engine docs): only the base of a tree collides. We take both for trees.
- [Godot, scene organization](https://docs.godotengine.org/en/4.8/tutorials/best_practices/scene_organization.html) (docs): scenes should have no dependencies where possible; what they need is handed in from outside. We take it for the shared controls.
- [Godot, tile map guide](https://docs.godotengine.org/en/4.8/tutorials/2d/using_tilemaps.html) (docs): several layers, one tile per layer and square. We use three.
- Slow tile maps: a [forum report](https://forum.godotengine.org/t/large-2d-tilemap-causes-4-5ms-lag-on-setcell-invocation/126593) (Godot 4.5) has 4 to 5 ms per changed tile on 490,000 squares, and an [older one](https://forum.godotengine.org/t/tilemap-quadrant-zize-vs-chunks-performance/3425) (Godot 4 beta) found drawing order costly on 250,000, solved by splitting the map into pieces. Both are far larger than this level; our numbers are under Scaling.
- Not found: a studio source on tree collision or cameras in top-down games. The Stardew Valley wiki could not be opened.

## Decisions

Ruled in the spec, with their costs there: real drawn heights, under 32 can be climbed; bases as wide as the drawing; tall always blocks; water and pits block; one object per square; fences are tall.

- Ruled: trees block only at the trunk ([mockup](../mockups/2026-12-29-tree-trunk-or-leaves.html), A) — leaves are overhead, and trees can stand close together — redraw the two tree shapes (2026-12-29)
- Ruled: one map of 72 by 20 squares, camera locked on the player and stopped at the map's edges ([mockup](../mockups/2026-12-29-level-size-and-camera.html), A) — simple, with the same view in every direction — camera settings, no code (2026-12-29)
- Ruled: at the top edge of the map the closed bar covers the player's head, as built. The camera stops 40 higher and the player is drawn 62 above the feet — the user kept it over stopping the player 42 pixels lower or an empty strip above the map — move the top map edge down 42 pixels (2026-12-29)
- Default, told to the user: chat, top bar and touch controls are in this level, through one shared scene `world/level_hud.tscn` that both maps use.
- Default: a third tile layer, `Decoration`, for things that never block. They lie on ground that must stay visible, and a rail needs a cart on the same square. ADR 0002's rule of one object per square covers `Objects` only.
- Default, told to the user: chests and mine carts are tall. The closed chest is 32 at its lid's front, and a side-view cart 36. Open or closed, side or front, the same thing behaves the same.
- Default, told to the user: spiky ore rock and rock pile have no flat top, so they count at their full height and are tall.
- Default: the bench's seat is 16 high. Its backrest is not a place to stand.
- Default: no camera tuning file. Nothing about it is a number the user would tune.

## Build

### Files

| File | Job |
|---|---|
| `world/some_tiles.tres` | every tile of the sheet; physics layers 4 and 5; custom data `mark` |
| `world/height_rules.gd` | `CLIMBABLE` gets 16 and 20; `blocks()` gets the mark |
| `world/level_hud.tscn`, `.gd` | new `LevelHud`: touch controls, chat field, chat panel and top bar, with their connecting code |
| `world/testplay_small_map.tscn` | uses `LevelHud`; its root script goes |
| `world/test_heights.gd`, `.uid` | deleted: its code moves to `level_hud.gd` |
| `world/testplay_full_level.tscn`, `.gd` | the level; the script sets the camera's limits |
| `world/collision_outline.gd` | takes a list of layers instead of one |
| `world/test/test_height_rules.gd` | adjusted: number of tiles, mark, new layers |
| `world/test/test_level_rules.tscn`, `.gd` | automatic checks of the level |
| `world/test/test_load_level.tscn`, `.gd` | load test |
| `player/player.tscn` | collision mask 7 → 31; both checks' masks 6 → 30 |
| `ui/test/test_top_bar.gd`, `chat/test/test_chat.gd` | node paths: `$TestHeights/X` → `$TestHeights/LevelHud/X` for `TouchControls`, `ChatField`, `ChatPanel`, `TopBar` |
| `world/AGENTS.md`, `player/AGENTS.md`, `ui/AGENTS.md`, `chat/AGENTS.md` | updated; those that name `test_heights.gd` name `level_hud.gd` |

Create and save scenes and `.tres` files inside the editor. A `--headless --script` run drops their `uid`. What worked before: a temporary editor plugin in a copy of the project, run with `--headless --editor`, and the files copied back. Change `some_tiles.tres` in place, so the ten existing tiles keep their data.

### Level scene

```
TestplayFullLevel (Node2D, testplay_full_level.gd)
  Ground (TileMapLayer, scale 4, nearest filter)
  Decoration (TileMapLayer, the same)
  Sorted (Node2D, y-sort on)
    Objects (TileMapLayer, the same, y-sort on)
    Player (instance, at 160, 672: the middle of square 2,10)
      Camera2D (process_callback Physics, position smoothing off)
  Edges (StaticBody2D, four world boundaries, as in test_heights: x 0 and 4608, y 0 and 1280)
  CollisionOutline (layers Ground and Objects)
  LevelHud (player = ../Sorted/Player)
```

The camera is added in the level, not in `player.tscn`: the other scenes have none, and with multiplayer only the local player gets one. `Physics` matters: the player moves in the physics tick, and with `Idle` the camera moves after the bubble has read the view, so the bubble trails by a frame.

`testplay_full_level.gd`:

- `_ready()`: left, right and bottom limits from `Ground.get_used_rect()` times 64. Connect `LevelHud.covered_top_changed` and call its handler once.
- Handler: `camera.limit_top = -ceili(covered)`.

### Shared controls: LevelHud

```
LevelHud (Node, level_hud.gd, @export var player: Player)
  TouchControls, ChatField, ChatPanel, TopBar   moved from testplay_small_map.tscn, unchanged
```

The code of `test_heights.gd` moves here unchanged, with these differences: `_player` becomes the exported `player`; new `signal covered_top_changed(height: float)` and `func covered_top() -> float`, which returns `_top_bar.closed_bottom()`. The signal is sent from the `moved` handler only when the value differs from the last one sent. `LevelHud` stands below `Sorted` in the scene, so the player is ready first.

### Height rules

- `CLIMBABLE = {2: 12.0, 3: 24.0, 4: 16.0, 5: 20.0}`. The player's code loops over it, so only the masks in `player.tscn` change.
- `static func blocks(height: float, feet: float, mark: String = "") -> bool`: a mark that isn't empty always blocks. The rest is unchanged.

| Layer | Holds |
|---|---|
| 1 | tall objects, water, pits, map edge |
| 2, 3, 4, 5 | low objects 12, 24, 16, 20 high |

### Tiles

**Placement:** [2026-12-29-full-level-layout.json](../mockups/2026-12-29-full-level-layout.json) lists every square: sheet tile → places on the map, for each of the three layers. Paint the map from it with the one-off editor script. It is not shipped. A check script confirmed that it uses every non-empty cell of the sheet and that every object can be walked up to, except the inner pieces of walls.

**Ground and Decoration:** single squares, height 0. No shape, except:

| Mark | Ground tiles (full-square shape on layer 1) |
|---|---|
| `water` | 0–4,3–5; 6–8,7; 13–15,6–8 without 14,7; 16–17,6–8; 18,6–8; 22–23,7 |
| `pit` | 18,2; 14,10; 23,1 |

14,7 is dry cave ground. It is unreachable in this level.

**Walls:** single squares in `Objects`, full-square base, height 64, sort line in the middle: 0–3,9; 0–4,10–12; 13–17,9–13; 14,4; 22–24,0–6; 25–26,0–1; 25,3; 25–26,9. Without 14,10 and 23,1 (pits) and the empty cell 1,11.

**Fence:** height 48, sort line in the middle of the base. Bases in sheet pixels from the square's top left:

| Tiles | Base |
|---|---|
| 0,16 | 5–16, 11–16 |
| 1,16 and 1,18 | 0–16, 11–15 |
| 2,16 | 0–11, 11–16 |
| 0,17 and 2,17 | 5–11, 0–16 |
| 0,18 and 2,18 | unchanged. New alternative tile 1 for a corner: the same plus the post, 5–11 from 0 to 15, as one L-shaped polygon |
| 3–4,16–18 | cross: 0–16, 11–15 plus the post, 5–11 from 0 to 16, as one polygon |

Without the L shape a gap of 11 sheet pixels stays open at the lower corners, and the player fits through it.

**Low objects.** Measured on the sheet: height is from the lower edge of the light top down to the ground. Bases in sheet pixels from the drawing's top left, as left–right, top–bottom:

| Object | Sheet tile | Height | Base |
|---|---|---|---|
| Stool, table, long table | 10,3; 6,4; 5–7,5 | 12, 24, 24 | unchanged |
| Bench | 8–9,4 | 16 | 3–28, 11.75–16 |
| Crate | 9,7 | 24 | 0–16, 7.75–16 |
| Pot | 9,3 | 24 | 2–14, 8.75–16 |
| Bucket | 5,4 | 24 | 1–15, 10.75–16 |
| Double rock | 8,0 | 20 | 0–15, 6.75–15 |
| Small rock | 8,1 | 16 | 4–12, 10.75–15 |
| Coffin | 24,7–8 | 24 | 1–15, 7.75–32 |
| Cave rocks | 18,9 | 16 | 0–15, 5.75–16 |
| Round ore rock | 19,10 | 20 | 1–15, 6.75–16 |

**Tall objects.** Height is the whole drawing:

| Object | Sheet tile | Height | Base |
|---|---|---|---|
| Sign, mailpost | 9,2; 8,2–3 | 48, 80 | unchanged |
| Gravestone | 7,3 | 64 | 1–15, 12–16 |
| Grave cross | 8,5 | 56 | 2–14, 12–16 |
| Bush | 10,2 | 60 | 1–15, 9–15 |
| Chest, closed and open | 5,2; 5,3 | 56, 64 | 1–15, 8–16 |
| Statue | 9,5–6 | 92 | 1–15, 17–24 |
| Lamp post | 7,0–1 | 112 | 3–13, 28–31 |
| Large tree | 10–11,0–1 | 124 | 10–22, 27–31 (trunk) |
| Small tree | 12,0–1 | 116 | 4–12, 26–30 (trunk) |
| Market stall | 10–12,4–8 | 320 | 0–48, 64–80 |
| House | 5–9,8–14 | 388 | 0–80, 60–102 |
| Mine cart, side and front | 19,3–4; 20,3–4 | 76, 72 | 0–16, 19–28; 0–16, 23–31 |
| Rock pile | 18,10 | 64 | 1–15, 8–16 |
| Spiky ore rock | 20,10 | 60 | 1–15, 9–16 |
| Tall rocks | 18,11–12 | 124 | 1–15, 24–32 |
| Cave entrance | 19–21,5–7 | 156 | 2–46, 26–39 |
| Standing torch | 21,8–10 | 152 | 4–12, 34–38 |
| Brazier, unlit and lit | 22,8; 23,8–9 | 64, 76 | 0–16, 11–16; 0–16, 27–32 |
| Skeleton statue | 22,11–12 | 92 | 0–16, 24–32 |
| Orb pedestal | 23,11–12 | 128 | 0–16, 24–32 |
| Small shrine | 24,11–12 | 64 | 1–15, 21–29 |
| Brick entrance | 25–27,10–12 | 124 | 8–40, 24–36 |

**From this table to tile data**, for a tile of `w` by `h` squares placed on its bottom left square:

- `texture_origin = Vector2i(-(w - 1) * 8, (h - 1) * 8)`.
- Shape and sort line count from the middle of that square: x minus 8; y minus `(h - 1) * 16 + 8`.
- Sort line: low, 0.75 above the base's top; tall, the middle of the base; rounded to whole pixels, since `y_sort_origin` is an integer.

### Engine APIs used

- `Camera2D` (`limit_left`, `limit_top`, `limit_right`, `limit_bottom`, `process_callback`, `position_smoothing_enabled`) — https://docs.godotengine.org/en/4.8/classes/class_camera2d.html — the default callback is Idle; smoothing is off by default
- `CanvasLayer` — https://docs.godotengine.org/en/4.8/classes/class_canvaslayer.html — stays fixed on the screen unless `follow_viewport_enabled` is on, so the bar, chat and touch controls need no change
- `TileMapLayer` (`set_cell`, `get_used_rect`, `get_used_cells`, `get_cell_tile_data`, `update_internals`) — https://docs.godotengine.org/en/4.8/classes/class_tilemaplayer.html — changes are grouped at the end of the frame; a sorted layer groups its drawing by row instead of by blocks of 16
- `TileData` (`y_sort_origin`, `texture_origin`, `set_collision_polygon_points`, `set_custom_data`) — https://docs.godotengine.org/en/4.8/classes/class_tiledata.html
- `TileSet` physics and custom data layers — https://docs.godotengine.org/en/4.8/classes/class_tileset.html
- `TileSetAtlasSource` (`create_tile`, `create_alternative_tile`) — https://docs.godotengine.org/en/4.8/classes/class_tilesetatlassource.html

Checked in Godot 4.8 stable with a throwaway copy that held this layout, where the docs don't say:

- With the camera under the player and the callback on Physics, the view and the player never differed while walking (0 pixels), and the bubble sat over the head.
- Every low object in the table can be landed on from in front, from behind and from each free side. Shortest window from in front: 10 of 34 hold times, for the bench and the small rock; the stool has 12.
- Right behind every object the player is above its sort line, and in front of it below, with the numbers above. L and cross shapes were not part of this run.

Tuning values: none new.

## Scaling

| What can grow | Expected | 4 times | Breaks first | Built how, and when to switch |
|---|---|---|---|---|
| Squares of the map | 1,440 | 5,760 | nothing seen at 4 times | plain tile layers; only `Objects` is sorted. Switch to splitting the map into pieces before maps of a few hundred thousand squares (forum reports above), or when standing still costs measurably more than here |
| Objects changed in one frame | 1 (someone places or breaks one) | all of them, as when a map arrives | rebuilding shapes and drawing of the changed squares | `set_cell`, grouped by Godot. Spread changes over frames when one batch takes too much of a set frame-time budget |
| Climbable heights | 4 | 7, the most there can be | the 32 collision layers | one layer per height. The sheet is drawn in steps of 4, so at most 7 heights fit below 32 |

First measurements, from the throwaway copy on the desktop PC. Time per frame, median:

| Phase | 1,440 squares, 133 objects | 5,760 squares, 532 objects |
|---|---|---|
| Standing still | 0.22 ms | 0.22 ms |
| Walking | 0.20 ms | 0.20 ms |
| 1 object changed per frame | 0.32 ms | 0.34 ms |
| 64 changed per frame | 0.65 ms | 1.56 ms |
| All changed per frame | 0.67 ms | 1.84 ms |
| Memory | 87.7 MB | 90.2 MB |

The layout had 133 objects then; two of them became pits, so it now has 131. Phones: NOT MEASURED.

**Load test:** `world/test/test_load_level.tscn` with a changed copy of `load-test-template.gd` (in the workspace: `.claude/skills/game-plan-task/`). `--count` is the number of squares: 1440 is the level once, 5760 four times (2 by 2).

- It instances `testplay_full_level.tscn` and copies its three layers' cells 2 by 2 for 5760, with the camera limits and map edges to match. It moves the player with `tick()`.
- After 60 warm-up frames, 300 frames each of: standing still, walking right, 1, 64 and all objects changed per frame. A change swaps between the brick wall (23,4) and the sign (9,2) at the objects' own squares.
- Print per phase: `load: count=%d phase=%s frame_ms median=%.2f p95=%.2f memory_mb=%.1f`.
- Smoke also runs it, headless and for 120 frames. It must not print an error when stopped early.

## Tests first

Each scene calls `push_error()` on a wrong result and finishes within 120 frames. Await `physics_frame` right before calling `tick()`.

`world/test/test_height_rules.tscn`, changed:

- `blocks` with mark `water` and `pit`: height 0 at feet 0, 32, 56 and 100 → blocks. Empty mark and height 0 → does not.
- 16 and 20: just below → blocks; at the height → does not.
- Tile data, every tile and alternative of the set: a mark → height 0 and one shape on layer 1; height 32 or more → one shape on layer 1; a climbable height → one shape on its own layer; height 0 without a mark → none. No other height exists.
- The player's three masks hold every layer in `CLIMBABLE`.

`world/test/test_level_rules.tscn`, on the real level:

- Every cell of the sheet with a visible pixel is covered by a tile that is on the map.
- No tile without a shape is in `Objects`; no tile with a shape is in `Decoration`.
- Every low object: a jump from in front and from behind, let go at the right moment, ends standing at exactly its height.
- Every tall object, water and pit: walking against it with the feet held at 0, 32 and 56 does not get in.
- The fence ring from inside each lower corner: a player put inside does not get out.
- Behind each object the player is above its sort line; in front, below.
- Trees: a player beside the trunk under the leaves is not blocked, and walking on towards the trunk is.
- Decorations: the player walks across one of each kind without being slowed.
- Two low objects one square apart: a jump from the table at 4,9 reaches the stool at 2,9.
- Table against the wall at 12,6: jumping towards the wall from the table does not pass it.
- Map edges at feet 0 and 56.
- Camera, after one physics frame at each place: in the middle of the map, the view's centre is the player's position within 1 pixel; in each corner of the map, the view ends exactly at the map's edge, and at the top 40 above it.
- `covered_top_changed` is not sent again when the panel opens or the view changes without a new inset. With a covered height of 70, the top limit is -70.
- A message at the map's top left corner is fully inside the view and below the closed bar.

`ui/test/test_top_bar.tscn` and `chat/test/test_chat.tscn`: only their node paths change, and they still pass.

## Check table

| Check | How to run it | Passes when | Result |
|---|---|---|---|
| Smoke | `smoke` (project.md) | last line `smoke: pass` | pass: `smoke: pass` (2026-12-29) |
| Rules, tile data, level, camera | part of smoke: `world/test/test_height_rules.tscn`, `world/test/test_level_rules.tscn` | no error printed | pass: 4223 and 5455 checks, no error. Broken on purpose in 4 ways (fence corner, tree base, camera top, repeated signal), the level checks fail each time |
| Every tile is there | part of smoke; also compare the running level with the [picture](../mockups/2026-12-29-full-level-map.png), area by area | nothing missing, shifted or cut off | pass: no visible cell of the sheet missing; the drawn level and the picture differ in 0 pixels |
| Start | open `world/testplay_full_level.tscn` | the player stands between the low and the tall row | pass, from a picture |
| Low and tall objects | play: jump at each object in rows 7, 9 and 12, the cave row and the brick rows | stands on the low ones with the feet on the drawn top; tall ones stop | pass by script: every low object from in front and behind, every tall one from each free side with the feet at 0, 32 and 56; the user's play is under Feel |
| Water and pits | walk and jump at the pond, the cave water, the pool, the green water and the three pits | never gets onto one | pass by script: from every free side, feet at 0, 32 and 56 |
| Trees | walk behind each tree, and up to the trunk from both sides | leaves cover the player behind; only the trunk stops | pass by script: beside each trunk free, trunk stops from both sides, behind it the leaves are in front |
| Decorations and items | walk over each | no stop; the player is in front | pass by script: one of each kind crossed at full speed. The two rails under a cart are blocked by the cart |
| Drawing order | walk behind and in front of the house, stall, both entrances, statues, carts and walls | behind when above on the screen, in front when below | pass by script for each object with room behind or in front |
| Outline | press ` in each area | outlines match the drawings, water and pits included | pass, from pictures of all four areas |
| Camera | walk along all four edges and through the middle, and jump | the player stays in the middle, the view stops at the edges, no shaking, no bobbing, no empty space except behind the bar | pass by script: 0 pixels off the middle in 150 drawn frames of walking, exact at the edges, still in a jump. At the top edge the bar covers the player's head, as ruled |
| Camera and chat | send a message while walking, in the middle and in each corner; open the panel and walk | the bubble stays over the head without trailing and stays on the screen; bar and panel do not move | pass by script: tail 0 pixels off the player in 150 drawn frames; message whole in the top left corner; the panel opens without moving the camera's limit |
| Window shapes | run at 1152x648, 844x390, 2400x1080 and 1024x768 | no empty space beside the map | pass: no empty space at 15 places in each shape. 2400x1080 doesn't fit this PC's screen, so its shape was run at 1200x540 |
| Touch controls | real window, not headless, at `--position -6000,-6000`, with both controls set to always visible for the check: one simulated finger on the joystick, one on the jump button, then the bar dragged | walks and jumps at once while the map moves; the controls stay in place and hide as before | pass with simulated fingers in a real window, in all four shapes |
| Existing test map | play `world/testplay_small_map.tscn` | jumping, chat, bar and touch controls unchanged; no camera | pass: same picture and same player movement as the committed version; its jump, chat and bar checks pass; no camera |
| Main scene | play `player/testplay_walk.tscn` | unchanged | pass: same picture and same player movement as the committed version |
| Load, 1440 | from the folder that holds `edenia/`, nothing else running: `"$GODOT" --path edenia --position -6000,-6000 --disable-vsync --fixed-fps 60 res://world/test/test_load_level.tscn -- --count=1440` | numbers recorded for all five phases; budget NOT SET | recorded, 2 runs, median ms: standing 0.49 and 0.54, walking 0.61 and 0.51, 1 changed 0.97 and 0.64, 64 changed 1.01 and 0.96, all changed 1.05 and 1.09; highest p95 1.66; 88.5 MB; budget NOT SET |
| Load, 5760 | the same with `--count=5760` | recorded, and what broke first named; budget NOT SET | recorded, 2 runs, median ms: standing 0.48 and 0.52, walking 0.48 and 0.55, 1 changed 0.66 and 0.79, 64 changed 1.42 and 1.65, all changed 2.17 and 2.58; highest p95 3.23; 91.2 MB. Breaks first: many objects changed in one frame; budget NOT SET |
| Idle cost | read the code | `LevelHud` and `testplay_full_level.gd` have no `_process`; the outline works only while it shows | pass: neither has `_process`; the outline's is off while hidden |
| Real phone | needs a phone build, which isn't set up | joystick and jump button together, notch, frame time, memory, heat; until then NOT MEASURED | NOT MEASURED: no phone build |
| Feature pages | read the four `AGENTS.md` pages against the diff | every line is true after this task; nothing still names `test_heights.gd`; `world/AGENTS.md` holds this task's rulings, the new layers, the marks and the load numbers | pass |
| Mac low-end run | on the Mac: `"$GODOT" --path edenia --rendering-method mobile --single-threaded-scene --frame-delay 20 --resolution 844x390 --max-fps 60 res://world/testplay_full_level.tscn` | numbers recorded (budget NOT SET), or NOT MEASURED | NOT MEASURED: this PC can't do it (budget NOT SET) |
| Feel | the user plays `world/testplay_full_level.tscn` | the user says yes | first play: yes (2026-12-29) |
