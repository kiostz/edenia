# Task 01: the player can jump onto low objects and is stopped by tall ones

**State:** done
**Date:** 2026-12-29
**Size:** slice 1 of [Block heights and jumping](../specs/2026-12-29-block-heights-and-jump.md)
**Read first:** `AGENTS.md`; `.claude/rules/` (`gdscript.md`, `scenes.md`, `performance.md`, `architecture.md`); the spec above; [ADR 0001](../adr/0001-jump-input-action.md); [ADR 0002](../adr/0002-map-objects-as-tiles.md); `player/AGENTS.md`, `player/player.gd`, `player/player.tscn`, `player/player_tuning.gd`, `player/player_frames.tres`

## Behaviour

Sizes: one square is 16 sheet pixels, drawn at 4x, so 64 game pixels. "Pixels" below means game pixels unless it says sheet pixels. Feet height is how far the player is above the ground.

1. Pressing jump on the ground lifts the drawing 32 pixels at the highest point and brings it back down 0.55 seconds after take-off. The body stays at its ground position. A shadow stays on the surface below.
2. Every object has its drawn height: stool 12, table and bench 24, sign and fence 48, wall 64, mailpost 80. On foot, an object's base blocks the player.
3. Under 32 pixels an object is low: it stops blocking while the feet are at its height or more.
4. While falling, if the feet reach a low object's height and the drawn feet are over its base, the player stands at that height. Otherwise the player falls to 0, sliding off the front if the body is still over the base.
5. When standing and the drawn feet are no longer over the object, the player falls with no upward speed, to the ground or a lower object.
6. Jumping from a low object works the same way and peaks 32 above it. From a table it can reach a stool one empty square away.
7. At 32 pixels or more an object is tall: it blocks at every feet height.
8. The player steers in the air at walking speed, facing the way they move.

Edges:

- No input: a jump goes straight up and down.
- Jump pressed in the air: ignored, not remembered. Holding jump: one jump only.
- Move and jump in the same tick: both happen.
- Jumping beside a tall object: the player rises and falls in place, never inside it.
- Holding a direction from right beside the stool carries the player over it: it is thinner than a jump is long. Letting go above it lands on it.
- Map edge: blocks like a tall object.
- Interrupted, pause, scene change: the game has no damage, pause menu or scene change yet. Nothing to handle.

## Controls

| | Desktop | Touch |
|---|---|---|
| Move | arrow keys, gamepad (unchanged) | joystick (unchanged) |
| Jump | Space; gamepad bottom face button | round button, bottom right, shown only on touch screens |

## Art, sound and saving

- Player jump: `Samples/Base-Character/Basic/jump.png` (outside the repo, beside the `edenia/` project folder) is copied to `player/sprites/base_jump.png`. It has 6 frames of 79 by 79 per row. Match its rows to side, front and back by comparing with the `walk_*` regions in `player_frames.tres`. The frames move by 1 sheet pixel at most, so the code does all the lifting.
- Tiles: `Samples/tiles/Some_tiles.png` is copied to `world/sprites/some_tiles.png`. Pixel art filter: nearest.
- Shadow: placeholder, a flat dark see-through ellipse about 40 by 16 pixels.
- Jump button: placeholder, a plain round picture about 96 pixels wide.
- Sound: none exists, none added.
- Saved: nothing.

## Not in this task

- The full map, every other tile, water, pits and the load test: task 02 in `docs/plan.md`.
- Placing, breaking, stacking, entering buildings and network code: outside the spec.

## How others do it

- [CrossCode's developers](https://www.radicalfishgames.com/?p=1168) (studio): low jump, few heights, automatic jumping. We take the low jump and few heights. We use a button because the user chose it.
- [Minecraft jumping](https://minecraft.wiki/w/Jumping) and [fences](https://minecraft.wiki/w/Fence) (community wiki): a jump clears a full block, a fence can't be jumped. We take the fence rule; full blocks here are never climbable.
- [Godot forum](https://forum.godotengine.org/t/2d-top-down-how-to-handle-jumping/70704) (forum): body stays on the ground, only the drawing moves, separate collision layers. We take all three. Its author reports getting stuck where walls overlap counters. Here a low object blocks again only once the feet are clear of it, which prevents that.
- [Defold forum](https://forum.defold.com/t/top-down-game-with-3d-jump/76245) (forum): shadow at the true position, drawing offset from it. We take it. It warns that blocks of different heights are hard, so this slice tests them first.

## Decisions

- Ruled: an object blocks across its whole drawn width, but only as deep as its base — a sign stops the player like its board looks — redraw every shape (2026-12-29)
- Ruled: objects have their real drawn height and a jump is half a square ([mockup](../mockups/2026-12-29-prop-heights.html)) — feet land on the drawn top, and what can be climbed is easy to see — set every height and shape again (2026-12-29)
- Ruled: tall objects are never climbable — walls always hold — add standing and drawing rules for roofs (2026-12-29)
- Ruled: jump is a button — see ADR 0001 — an unused action (2026-12-29)
- Ruled: fences are tall — they protect an area — change one stored number and its shape (2026-12-29)
- Ruled: objects are tiles with a height — see ADR 0002 — rebuild the map data (2026-12-29)
- Default: the jump animation plays once over the jump. A fall from an object holds the fifth frame.
- Default: the test scene is opened on its own; the main scene stays `player/testplay_walk.tscn`.
- Default: the map fits one screen, so there is no camera.

## Build

### Files

| File | Job |
|---|---|
| `project.godot` | adds the `jump` action: Space and joypad button 0. Add it in the editor or with a one-off script that saves the project settings, not by typing the event by hand |
| `player/jump_motion.gd` | new `JumpMotion` (`RefCounted`): feet height, vertical speed and state. No nodes, input or drawing, so a server can run it |
| `player/player_tuning.gd`, `.tres` | adds `jump_height` and `jump_time` |
| `player/player.gd`, `player.tscn` | uses `JumpMotion`, switches what blocks, moves the drawing and shadow |
| `player/player_frames.tres`, `player/sprites/base_jump.png` | adds `jump_side`, `jump_down`, `jump_up`, not looping, 6 frames over 0.55 seconds |
| `world/height_rules.gd` | new `HeightRules`: `blocks()`, the 32 pixel limit, and which physics layer holds which climbable height |
| `world/some_tiles.tres`, `world/sprites/some_tiles.png` | the tile set for the objects listed below |
| `world/testplay_small_map.tscn` | the small test map to play |
| `world/collision_outline.gd` | the ` key outlines each base (red), its height (yellow) and the player's body (white) on the test map, in debug builds |
| `world/test/test_height_rules.tscn`, `.gd` | automatic checks |
| `world/AGENTS.md`, `world/CLAUDE.md` | the new feature's page; `CLAUDE.md` holds only `@AGENTS.md` |
| `player/AGENTS.md` | updated for jumping, linked to `world/AGENTS.md` |

### Jump maths

Take-off speed is `4 * jump_height / jump_time` (232.7 pixels per second). Gravity is `8 * jump_height / jump_time²` (846.3 pixels per second squared). Each tick uses the exact step, so the peak doesn't depend on the tick rate:

`next = feet + speed * delta - 0.5 * gravity * delta²`, then `speed -= gravity * delta`

`JumpMotion` has the states GROUND, STANDING (on an object) and AIR. One call per tick, `step(delta, jump_pressed, surface)`, where `surface` is the height of what is under the feet and never above them, in this order:

1. Not in AIR and jump pressed: speed = take-off speed, go to AIR.
2. STANDING and `surface` is lower than the feet: speed = 0, go to AIR.
3. In AIR: work out `next`. If the speed is now 0 or less and `next` is at or below `surface`: feet = `surface`, speed = 0, go to STANDING, or GROUND when `surface` is 0. Else feet = `next`.

`HeightRules.blocks(height, feet) -> bool`: 0 never blocks, 32 or more always blocks, anything between blocks while the feet are lower than it.

### Order inside the player's physics tick

1. Read direction and jump.
2. If the player isn't on the ground, or jump was pressed, ask the surface check for the highest low object under the drawn feet that isn't above them, and the body check for the low objects the body circle overlaps.
3. Call `step`.
4. Turn blocking on or off for each climbable height with `HeightRules.blocks`. One the body still overlaps stays off, and the player is moved down the screen at walking speed until clear of it.
5. Set the velocity and call `move_and_slide()`.
6. Update the drawing, shadow and animation. The surface is looked up again after the move, or the shadow is one tick behind.

This order matters. An object blocks again only once the body is clear of it, so the player can't end up inside one.

### Collision layers

| Layer | Holds | Player collides |
|---|---|---|
| 1 | tall objects and the map edge | always |
| 2 | low objects 12 high | while the feet are below 12 |
| 3 | low objects 24 high | while the feet are below 24 |

The tile set has the same three physics layers and a custom data layer `height` (whole game pixels). A new climbable height gets the next layer and a line in `HeightRules.CLIMBABLE`.

### Player scene

```
Player (CharacterBody2D)
  Shadow            on the ground, or raised to the top of the low object under the feet
  AnimatedSprite2D  raised by the feet height, from its current offset of -2
  CollisionShape2D  unchanged: circle, radius 12, centre 8 above the origin
  SurfaceCheck      ShapeCast2D under the drawn feet: rectangle 24 by 4, centre 2 below the origin, target (0, 0), layers 2 and 3, disabled, updated by hand
  BodyCheck         the same with the body's circle and position
```

### Test map scene

```
TestplaySmallMap (Node2D)
  Ground (TileMapLayer, scale 4)
  Sorted (Node2D, y-sort on)
    Objects (TileMapLayer, scale 4, y-sort on)
    Player
  Edges (StaticBody2D, as in player/testplay_walk.tscn)
  CollisionOutline (Node2D)
  TouchControls (CanvasLayer)
    VirtualJoystick  as in player/testplay_walk.tscn
    JumpCorner (Control anchored bottom right, ignores the mouse)
      JumpButton (TouchScreenButton, action jump, touch screens only)
```

The button sits under an anchored `Control` because the window can grow (`stretch/aspect` is `expand`).

The map is 18 by 10 squares of grass (sheet tile 1,1). Squares are column,row from 0. The player starts in the middle of square 2,5.

| Object | Sheet tile | Map square | Height in pixels |
|---|---|---|---|
| Sign | 9,2 | 3,3 | 48 |
| Mailpost | 8,2 to 8,3 | 5,2 to 5,3 | 80 |
| Stool | 10,3 | 7,3 | 12 |
| Table against a wall | 6,4 | 9,3 | 24 |
| Brick wall | 23,4 | 10,2 and 10,3 | 64 |
| Table and stool, one empty square apart | 6,4 and 10,3 | 13,3 and 15,3 | 24 and 12 |
| Long table | 5,5 to 7,5 | 5,7 to 7,7 | 24 |
| Fence | 0,18 then 1,18 then 2,18 | 10,7 to 12,7 | 48 |

### Shapes, in sheet pixels

Measured from the top left of the square that touches the ground (for the long table, its left square). Written as left to right, top to bottom.

| Object | Base |
|---|---|
| Sign | 1–15, 12–15 |
| Mailpost | 3–13, 9–12 |
| Stool | 3–13, 9.75–15 |
| Table | 1–15, 7.75–16 |
| Long table | 1–47, 7.75–16 |
| Brick wall | 0–16, 0–16 |
| Fence | 5–16, then 0–16, then 0–11; all 11–15 |

A low object's base is its drawn top moved down by its height, with the back edge 0.75 sheet pixels further in. Then someone standing on the back edge has their feet on the drawing. A tall object's base is as wide as the drawing and as deep as the part that meets the ground.

### Drawing order

Use each tile's sort line, not a changing `z_index`: a raised `z_index` would draw a jumping player in front of a wall they are behind.

- Low: the sort line is 0.75 sheet pixels above the top of the base. The feet circle reaches 4 game pixels below the player's origin, so anyone on the ground behind the object stops 1 game pixel before the line, and anyone standing more than 1 pixel onto it is past the line.
- Tall: the sort line is the middle of the base.

### Engine APIs used

- `ShapeCast2D.force_shapecast_update` — https://docs.godotengine.org/en/4.8/classes/class_shapecast2d.html — with a target of (0, 0) it gives an immediate overlap check in the same physics tick, and doesn't need to be enabled
- `CollisionObject2D.set_collision_mask_value` — https://docs.godotengine.org/en/4.8/classes/class_collisionobject2d.html — layers count from 1; the page doesn't say a change applies in the same tick, so a check covers it
- `CharacterBody2D.move_and_slide` — https://docs.godotengine.org/en/4.8/classes/class_characterbody2d.html — uses the physics step by itself; don't multiply velocity by `delta`
- `TileSet` physics and custom data layers — https://docs.godotengine.org/en/4.8/classes/class_tileset.html — several of each are allowed
- `TileSetAtlasSource.create_tile` with a size — https://docs.godotengine.org/en/4.8/classes/class_tilesetatlassource.html — one tile for the long table and one for the mailpost
- `TileData.y_sort_origin`, `texture_origin`, `get_custom_data` — https://docs.godotengine.org/en/4.8/classes/class_tiledata.html — units aren't stated; check in the running scene
- `CanvasItem.y_sort_enabled` — https://docs.godotengine.org/en/4.8/classes/class_canvasitem.html — higher Y is drawn in front, among items with the same `z_index`
- `TouchScreenButton.action`, `visibility_mode` — https://docs.godotengine.org/en/4.8/classes/class_touchscreenbutton.html — supports multitouch; the page doesn't spell out that `action` presses the input action, so a check covers it
- `Input.is_action_just_pressed` — https://docs.godotengine.org/en/4.8/classes/class_input.html — true only in the tick of the press

Tuning values (in `player/player_tuning.tres`):

| Value | Start | Unit |
|---|---|---|
| `walk_speed` | 120 (unchanged) | pixels per second |
| `jump_height` | 32 | pixels; must stay above the tallest climbable height |
| `jump_time` | 0.55 | seconds |

## Scaling

| What can grow | Expected | 4 times | Breaks first | Built how, and when to switch |
|---|---|---|---|---|
| none in this task | | | | One player and a fixed map of 180 squares. Task 02 runs the load test on the full map. |

The two checks run only while the player is off the ground, jumping or sliding off, and reuse their nodes.

## Tests first

`world/test/test_height_rules.tscn` calls `push_error()` on a wrong result and finishes within 120 frames.

Rules and maths, no scene needed:

- `blocks`: 0 never; 12 and 24 just below and at their own height; 32 and more at every feet height.
- Peak from the ground at 60 and 30 ticks per second: never above 32, and within 1.5 pixels of it.
- Back on the ground within one tick of 0.55 seconds.
- Falling onto 12 and 24 → STANDING at exactly that height. With nothing below → falls to 0.
- Rising past an object's height → stays in AIR.
- `next` exactly at the object's height → STANDING.
- STANDING, object gone → AIR with no upward speed, then GROUND. Onto a lower object → STANDING there.
- Jump pressed in AIR → no change. Jump from STANDING → peaks within 1.5 pixels of 32 above the object.

Tile data: every tile has one shape, on the physics layer that matches its height; height 0 has none.

In the physics world, with the real player and tile set:

- Walking into a table on foot stops at its base.
- Feet above the table pass over its base in the same tick the blocking is turned off.
- The surface check finds an object in the middle of the long table, not only at its edges.
- Hops of every length at the bench and stool, from in front and behind: in every tick the shadow is on top exactly when the drawn feet are, and nobody ends standing on the front or stuck inside.
- Feet at 56 (the peak from a table) beside the wall, fence, sign and mailpost → still blocked.
- Right behind every object the player is above its sort line; standing on the back edge of a low one, below it.

If these need more than 120 frames together, split them into a second `test_` scene.

## Check table

| Check | How to run it | Passes when | Result |
|---|---|---|---|
| Smoke | `smoke` (project.md) | last line `smoke: pass` | pass: `smoke: pass` (2026-12-29) |
| Rules, maths, tile data, physics | part of smoke: `world/test/test_height_rules.tscn` | no error printed | pass: 2728 checks, no error |
| Jump onto each low object | play `world/testplay_small_map.tscn` | the player stands on the stools, tables and long table, and never on the sign or mailpost | pass by script from in front and behind; the user's play is under Feel |
| Step off | walk off each side of the table | the player drops and is never stuck | pass by script, all four sides |
| Object to object | jump from the table at 13,3 to the stool at 15,3 | the player lands on the stool | pass by script |
| Table beside wall | jump on the table at 9,3 towards the wall | the player never gets onto or through the wall | pass by script |
| Fence | jump at it from both sides and from its ends | the player never crosses it | pass by script: feet held at 0, 32 and 56 against both sides, both ends and a joint |
| Hold and repeat | hold Space; press Space in the air | one jump only | pass: real window, simulated Space, one jump each |
| Drawing order | walk behind and in front of each object; stand on each; jump behind the wall | behind when above it on the screen, in front when below or on top | pass by script for every object, and from pictures |
| Gamepad | bottom face button | the player jumps; without a gamepad, NOT MEASURED | NOT MEASURED: no gamepad here. A simulated bottom-button press jumps |
| Touch controls | real window, not headless, at `--position -6000,-6000`: send one touch that holds the joystick and a second on the jump button | the player moves and jumps at once | pass: simulated touches moved and jumped at once |
| Touch on a real phone | needs a phone export, which isn't set up | both thumbs work together, or NOT MEASURED | NOT MEASURED: no phone export |
| Load | none | nothing grows here; task 02 has it | none: nothing grows here |
| Existing walk scene | play `player/testplay_walk.tscn` | walking is unchanged | pass: same positions and animations as before in 8 directions and against a wall; the player now has a shadow |
| Feature page | read `world/AGENTS.md` and `player/AGENTS.md` against the diff | every line is true after this task, and their Decisions hold this task's rulings | pass |
| Mac low-end run | on the Mac: `"$GODOT" --path edenia --rendering-method mobile --single-threaded-scene --frame-delay 20 --resolution 844x390 --max-fps 60 res://world/testplay_small_map.tscn` | numbers recorded (budget NOT SET), or NOT MEASURED | NOT MEASURED: this PC can't do it (budget NOT SET) |
| Feel | the user plays `world/testplay_small_map.tscn` | the user says yes | first play: heights, sign drawing order and jump height changed as asked; second play: stool drawing order fixed and sign width changed as asked; third play: shadow and front edge fixed, outline shows heights; fourth play: yes (2026-12-29) |

## Found while building

Checked in Godot 4.8 stable, where the docs don't say:

- A collision mask change applies to a `move_and_slide()` in the same tick.
- A zero-length `ShapeCast2D` with `force_shapecast_update()` also finds an overlap in the middle of a shape, not only at its edge.
- `TouchScreenButton.action` presses the named input action, and works while the joystick is held (simulated touches).
- `y_sort_origin` and `texture_origin` are in the tile's own pixels, so the layer's scale of 4 enlarges them. A positive `texture_origin` moves the drawing up and left.
- The fence drawing starts at 5 in its left tile and ends at 11 in its right tile, so the end bases run 5–16 and 0–11 instead of 0–16.
- Things less than about 0.001 pixels apart in the drawing order count as a tie, and the later one in the scene is drawn in front. Tapping down behind the stool got that close (6 of 25 tries), so low bases now start 1 game pixel further back (0 of 25).
- A resource saved by a one-off `--script` run loses its `uid`; saved from inside the editor (headless works) it keeps it.
