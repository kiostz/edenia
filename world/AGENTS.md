# world

The map: ground and objects as tiles, and the rules for which objects stop the player.

## Files

- `height_rules.gd`: `HeightRules.blocks()` says whether an object stops the player at a feet height; a mark always does. `CLIMBABLE` lists the heights that can be climbed and their physics layers; `CLIMB_LIMIT` (32) is where objects become tall.
- `some_tiles.tres`, `sprites/some_tiles.png`: the tile set, with every drawing of the sheet, and the sheet.
- `map_squares.gd`: `MapSquares`, what is on a square of the map, from the tiles and their bases.
- `level_hud.tscn`, `level_hud.gd`: `LevelHud`, the on-screen controls every level shares: touch controls, the [top bar and menu](../ui/AGENTS.md), the [bag and hotbar](../inventory/AGENTS.md), [chat](../chat/AGENTS.md), [talking with NPCs](../npc/AGENTS.md) and [presses on the map](../building/AGENTS.md). It also connects [playing together](../online/AGENTS.md) with the menu and the bar. It connects them to each other and to the `player`, `npcs`, `shared_map` and `block_work` the level gives it.
- `shared_map.gd`: `SharedMap`, a node in the level, below its `BlockWork` and above its `SavedLevel`: the one way to change the map and the bags. `host_share.gd`: `HostShare`, its part while hosting. `visitor_share.gd`: `VisitorShare`, its part while visiting.
- `saved_level.gd`: `SavedLevel`, a node in the level: hands its map, piles and bag to the [save](../save/AGENTS.md) and puts them back. `loading_cover.gd`: `LoadingCover`, hides the level meanwhile.
- `touch_controls.gd`: `TouchControls`, on that node of `level_hud.tscn`: sizes and places the joystick and jump button, and lets the player drag them.
- `touch_mover.gd`: `TouchMover`, follows one finger over the whole screen and reports it.
- `touch_joystick.gd`: `TouchJoystick`, Godot's joystick with its ring kept on the screen.
- `touch_tuning.gd` / `touch_tuning.tres`: the sizes at 100%, and the places. Change numbers here, never in code.
- `testplay_full_level.tscn`, `testplay_full_level.gd`: the full test level, and the one to open for trying the game: one map of 72 by 20 squares with a grass, water, cave and brick area, piles to pick up, Kiostz to talk to, and the `OtherPlayers` for playing together. It is the main scene until the game has a real one. The script sets where the camera stops.
- `testplay_phone.tscn`, `testplay_phone.gd`: the full test level as on a phone, for trying the touch controls on a computer: the mouse is one finger, the menu shows the touch page, and the window has a phone's shape. It uses the player's real settings.
- `testplay_small_map.tscn`: the small map of the first jump checks, without a camera. The checks of the bar, menu, chat and touch controls run on it too.
- `collision_outline.gd`: in both maps, the ` key (left of 1) goes through four views. First the collision boxes, what blocks walking: each base in its `layers` (red), its height above that base (yellow) and the player's body on the ground (white). Then the hitboxes, what touches what: the player's feet, drawn as high as they are, so they follow a jump (white), and the items lying around (blue). Then the squares of the map: each item's box on the ground, a dot in its middle, which decides its square, and how many of the stacks that fit there are taken. Then nothing. Debug builds only, and not an input action. Players can't choose this key for anything ([settings](../settings/AGENTS.md)).
- `test/test_height_rules.tscn`, `test/test_height_rules.gd`: automatic checks of the rules, the jump maths, the tile data and the real player on `testplay_small_map.tscn`. A wrong result prints an error.
- `test/test_collision_outline.tscn`: the ` key goes through its views on both maps without an error; not the look.
- `test/test_level_rules.tscn`, `test/test_level_rules.gd`: the same for the full level: every drawing is on the map or in a pile, the piles lie on free squares, what blocks, landing on each low object, drawing order, camera and bubble.
- `shared_talk.gd`: `SharedTalk`, in `level_hud.tscn`: shares what players say; on the host it decides who talks with which NPC and passes the lines of visitors on. It keeps the muted names.
- `test/test_level_together.tscn`, `test/test_level_together.gd`: the same for what works while playing together: breaking, picking up, the bag, chat and talking. Each is tried alone first.
- `test/test_shared_talk.tscn`: a host and three visitors talk, with late messages: chat, turns, answers that grow, silence, mute, nonsense, coming and leaving.
- `test/test_load_talk.tscn`: load test of talking together as the host; `--count` is everybody on the map. Run as the one below.
- `test/test_shared_map.tscn`: a host and up to 2 visitors, each a whole level in the same game, with messages that take their time: joining, placing, hitting, picking up, leaving at any moment, and a change while someone is still receiving the map. `test/test_random_play.tscn`: 1,000 random actions by 4 players, and nothing is lost or copied; `-- --seed=<n>` makes another run. `test/made_up_group.gd` holds the levels and the links between them; the real link isn't covered.
- `test/test_load_together.tscn`: load test of building together; `--count` is everybody on the map, `--squares` 1440 or 5760, `--side` host or visitor: `"$GODOT" --path edenia --position -6000,-6000 --disable-vsync --fixed-fps 60 res://world/test/test_load_together.tscn -- --count=16 --squares=1440 --side=host`.
- `test/test_saved_level.tscn`, `test/test_saved_level.gd`: the same for saving: all is there again after closing and opening, and nothing is lost or copied. They use files of their own.
- `test/test_touch_controls.tscn`, `test/test_touch_controls.gd`: the same for the touch controls: places for each view, notch and size, and walking with simulated fingers.
- `test/test_touch_dragging.tscn`, `test/test_touch_dragging.gd`: the same for moved controls: limits, overlap, the joystick's area, dragging, and what the chat, the hotbar and the bag cover.
- `test/test_load_level.tscn`, `test/test_load_level.gd`: load test; `--count` is the number of squares, 1440 or 5760. Run from the folder that holds `edenia/`: `"$GODOT" --path edenia --position -6000,-6000 --disable-vsync --fixed-fps 60 res://world/test/test_load_level.tscn -- --count=1440`.

## How it works

- A square is 16 sheet pixels, drawn at 4x: 64 game pixels. Shapes and sort lines in the tile set are in sheet pixels, measured from the middle of the square; the layer's scale enlarges them.
- Each tile stores `height`: how tall the object is drawn, in game pixels (0 for ground). The player stands at that height, so the feet are on the drawn top.
- Water and pits store height 0 and the mark `water` or `pit`, and block their whole square. They are tiles of the ground.
- A map has three tile layers. `Ground` is under everything. `Decoration` holds what never blocks: flat drawings, always behind the player. Items lying around are piles, not tiles ([inventory](../inventory/AGENTS.md)). `Objects` holds everything else with a base, one per square, sorted with the player. A tile with a shape never goes in `Decoration`, one without never in `Objects`; the checks fail otherwise.
- Each object has one shape, its base. On a low object it is also where the player can stand.

| Physics layer | Holds | Stops the player |
|---|---|---|
| 1 | tall objects (32 and up), water, pits, map edge | always |
| 2 | low objects 12 high | while the feet are below 12 |
| 3 | low objects 24 high | while the feet are below 24 |
| 4 | low objects 16 high | while the feet are below 16 |
| 5 | low objects 20 high | while the feet are below 20 |

- New low object: base = its drawn top moved down by its height, back edge 0.75 sheet pixels further in. A new height also needs the next physics layer and a line in `CLIMBABLE`, and the player's three collision masks; the checks fail if they don't match.
- New tall object: base as wide as the drawing, and as deep as the part that meets the ground. Trees are the exception: only the trunk.
- Fence corners at the bottom are alternative tile 1 of 0,18 and 2,18. With the plain tile a gap stays open that the player fits through.
- Sort line (`y_sort_origin`): low, 0.75 sheet pixels above the top of the base; tall, the middle of the base; a fence with a post, the middle of its rail. The checks fail if the player would be drawn on the wrong side. Someone pressed against a low object from behind stops 1 game pixel short of the line: Godot treats a gap under about 0.001 as a tie and drew the player in front.
- A tile larger than one square is placed on the square that touches the ground (the long table: its left one). `texture_origin` moves the drawing there; positive moves it up and left.
- `LevelHud` is the only one that switches the player's controls: on when neither the cover, the chat field, the menu nor the drop dialog is there; a talk with an NPC counts as typing. The Talk button and the hotbar go with them. It also turns the chat field off behind the menu and the dialog, quits the game, and makes Android's back button work like Esc, one step back at a time: the dialog, the bag, the menu's pages (Quit On Go Back is off in `project.godot`).
- For a talk, `LevelHud` carries messages from the chat field to `NpcTalk` and its replies to the NPC's bubble and the chat panel. It shows the player's keys anew when the player comes near an NPC, because `testplay_phone.gd` says "phone" only after it is ready.
- `LevelHud` looks once, when the level loads, whether the player is together with others, and loads the level anew when that changes (`entered`, `left`).
- Everything a player wants is a `PlayerAsk` given to `SharedMap.ask()`. Alone and on the host the rules (`BlockRules`, `PileRules`, `Carrier`) decide at once; on a visitor's device the ask goes to the host. There is no second set of rules.
- `HostShare` has a `Carrier` for each visitor, standing where the last good step brought them. Each tick it does what they asked for, lets them pick up, and sends what changed. Picking up is never asked for.
- `VisitorShare` shows at once what can be shown: a see-through block, and changes of the own bag. Each answer brings the bag as the host has it, and what isn't answered yet is done again on top, so a wrong one corrects itself.
- The bags of visitors are in `SharedMap.bags` by name in small letters, and go into the host's save.
- One newcomer is let in at a time, because each needs the whole map written out.
- `SavedLevel` puts back 64 squares or piles in a frame. Up to 64 are done before the first picture; with more, the cover is there, takes every press, and the player stands still, or a block put back would push them away. Blocks that are gone are taken away first, because one that was moved by a square needs the room.
- The player always starts at the level's start place, or at the nearest free square if that is built over. A pile there is left alone until they step off it.
- A host reads and writes the own map as alone. On a visitor's device `SavedLevel` puts back the host's map under the cover in the same way, and writes nothing; the own map was written when its level closed, and comes back after leaving.
- The host picks where a newcomer starts, and sends it before the map.
- A level below a scene in a `test/` folder has no save unless the check sets `path`, so no check touches the player's.
- `SharedTalk` reports only what others say; the own lines show at once. Alone it sends nothing and gives every turn. `LevelHud` shows both the same way.
- For a talk, `LevelHud` asks `SharedTalk` for the turn, and opens the field when it comes. By then the player may have walked away or opened the menu; then the turn goes back.
- The chat field is also closed under the cover.
- Mute hides a player's messages, questions and answers on this device only. It goes by name, and ends with the level.
- While the menu's touch page is open, `LevelHud` shows the joystick, the jump button and the hotbar, which takes no presses there, and hides the top bar and the chat panel. The bar keeps the panel's height meanwhile. The player ignores the jump button there, because the menu keeps the controls off.
- Otherwise the joystick and jump button hide while typing, and behind the menu and the drop dialog. They hide at the end of the frame, because a joystick hidden in the middle of a touch lets go of the finger holding it.
- The bar and the chat panel only cover them. A `TouchScreenButton` also reacts to a press on something above it, so `set_covered()` cuts the covered part out of the jump button's shape. `set_taken()` does the same for the hotbar and the open bag. Its action stays: taken away under a finger, the jump would stay pressed.
- `TouchControls.place()` runs at the start, when [settings](../settings/AGENTS.md) report a change, and when the view changes size. Its maths are static functions, so the checks can give them any view and notch.
- The joystick's rectangle is where a thumb can start it, up to the screen's edges, and stays the same at every size. It moves along with the ring, stops at the edges, and gives way to the jump button (`area_beside()`), so it is smaller beside it. `limits` is where the ring's middle may be: `TouchJoystick` moves a press to there before Godot's own code sees it. The docs don't promise that order; the checks fail if it changes.
- On the touch page `Mover` lies over both controls and takes the presses. A dragged control is shown in whole pixels, as it will be kept, and the settings get its place when the finger is let go or the page closes. It can't be dragged onto the other one, nor onto the closed hotbar (`keep_free()`). If a larger size makes them meet, either can be dragged away.
- `TouchMover` listens to touches made from the mouse too, unlike `TouchSlider`: with the mouse as a finger there are no others.
- The joystick's area and the jump button let presses go on to the map. `takes()` says whether a finger's press is theirs; a mouse may click there.
- The joystick grows right and down only (`grow_*` End). With Both, setting its size also moves it.
- The camera is a child of the player in `testplay_full_level.tscn`, not in the player scene, so with several players only the local one gets one. It runs in the physics step like the player; otherwise bubbles trail by a frame.
- The camera stops at the map's edges, and at the top higher by what the closed bar covers. `LevelHud` reports a change of that, such as a notch, with `covered_top_changed`.
- `LevelHud` stands below the player in a level's scene, so the player is ready first.
- `testplay_small_map.tscn` has no camera, so the top bar covers its top row.

## Used by other features

- [inventory](../inventory/AGENTS.md) asks `MapSquares` where a pile can lie, and [building](../building/AGENTS.md) where a block can stand.
- `player/` calls `HeightRules` and uses layers 1 to 5 ([its page](../player/AGENTS.md)).

## Decisions

- Trees block only at the trunk. Leaves are overhead, and trees can stand close together. Cost if wrong: redraw two shapes. (2026-12-29)
- The test level is one map of 72 by 20 squares; the camera is locked on the player and stops at the map's edges. Simple, with the same view in every direction. Cost if wrong: camera settings. (2026-12-29)
- At the top edge of the map the closed bar covers the player's head. Kept over stopping the player 42 pixels lower. Cost if wrong: move the top map edge down 42 pixels. (2026-12-29)
- Water and pits block for now, also in a jump. Cost if wrong: small gaps can't be jumped until falling in has rules. (2026-12-29)
- Default: chests, mine carts, the spiky ore rock and the rock pile are tall. Cost if wrong: their height and shape. (2026-12-29)
- Default: a layer of its own for what never blocks, since a rail needs a cart on the same square. Cost if wrong: one layer. (2026-12-29)
- An object blocks across its whole drawn width, but only as deep as its base, so the player can still walk behind it. A sign on a thin post stops the player like the board looks. Cost if wrong: redraw every shape. (2026-12-29)
- Objects have their real drawn height, and only those under 32 pixels can be climbed. Feet land on the drawn top, and it is easy to see what can be climbed. Cost if wrong: set every height and shape again. (2026-12-29)
- Tall objects are never climbable, even from on top of another. Walls always hold. Cost if wrong: standing and drawing rules for roofs. (2026-12-29)
- Fences are tall. They protect an area. Cost if wrong: one stored number and its shape. (2026-12-29)
- The chat covers the touch controls and hides nothing, so the player can walk while reading. Cost if wrong: one condition. (2026-12-29)
- Close to an edge the joystick's ring moves in, so all of it shows and every direction works. A still thumb there doesn't walk; its first small move does. Cost if wrong: one function. (2026-12-29)
- Players change the size of the touch controls and drag each one to its place, instead of choosing a side. Cost if wrong: saved places, limits and overlap to look after. (2026-12-29)
- Dragging the joystick moves the whole area where the thumb can land. No press is lost. Cost if wrong: a fixed joystick mode. (2026-12-29)
- Ring and jump button never lie on each other, and the area ends at the button instead of stopping the drag. Every layout stays possible; with the button close beside the ring in a corner, little area is left. Cost if wrong: one condition each. (2026-12-29)
- Default: a moved control keeps 16 pixels to the edges and a notch, and 8 to the touch page's bar; a small one is grabbed in a square of 96. Cost if wrong: one number each. (2026-12-29)
- Default: the joystick stays hidden until touched; only the touch page shows it at rest. Cost if wrong: one setting. (2026-12-29)
- Default: the jump button keeps 48 pixels to the edges at every size, and 16 to a notch if that is more. The area that starts the joystick shows only on the touch page. Cost if wrong: one number each. (2026-12-29)
- Objects are tiles with a height ([0002](../docs/adr/0002-map-objects-as-tiles.md)). Cost if wrong: rebuild the map data. (2026-12-29)
- Default: the hotbar shows on the touch page, so the player sees which place is taken. Cost if wrong: one condition. (2026-12-31)
- Default: trouble with the save replaces the code in the top bar; the code is still in the menu. Cost if wrong: one condition. (2027-01-02)
- Android's back button closes the text field, else closes the drop dialog, the bag or the menu, else opens the menu, and never quits. Cost if wrong: one setting. (2026-12-29)

## Scaling

Load test on the desktop PC, time per frame, median of two runs each:

| Phase | 1,440 squares, 131 objects | 5,760 squares, 524 objects |
|---|---|---|
| Standing still | 0.49 to 0.54 ms | 0.48 to 0.52 ms |
| Walking | 0.51 to 0.61 ms | 0.48 to 0.55 ms |
| 1 object changed per frame | 0.64 to 0.97 ms | 0.66 to 0.79 ms |
| 64 changed per frame | 0.96 to 1.01 ms | 1.42 to 1.65 ms |
| All changed per frame | 1.05 to 1.09 ms | 2.17 to 2.58 ms |
| Memory | 88.5 MB | 91.2 MB |

Map size costs nothing measurable here. Many objects changing in one frame break first, as when a map arrives: spread them over frames once a batch takes too much of the frame-time budget (`.claude/rules/performance.md`). Split the map into pieces before a few hundred thousand squares. Each climbable height uses one of Godot's 32 collision layers, and at most 7 heights fit below 32. Phones: NOT MEASURED.

Building together, load test on a Mac with Apple M5, without the network. Everybody but the own player walks, hits twice a second on average, places and drops. Low-end run: the Mac flags in `AGENTS.md`, with the added delay of 20 ms taken off.

| | 16 players, 1,440 squares | 64 players, 5,760 squares |
|---|---|---|
| Host, median and 95% of frames | 1.1 to 1.7 ms, 3.5 ms | 2.2 to 4.0 ms, 5.9 ms |
| Visitor, the same | 1.1 to 1.7 ms, 3.5 ms | 1.9 to 4.0 ms, 6.7 ms |
| Host, slowest frame while all join | 17.5 to 18.6 ms | 17.8 to 23.1 ms |
| Visitor, receiving the map | 0.5 s, slowest frame 17.2 ms | 1.8 s, slowest frame 21.3 ms |
| Map for one newcomer | 24 KB | 93 KB |
| Host sends for map and bags | 16 KB a second | 190 KB a second |
| Low-end, host | 6.1 ms, 9.8 ms | 6.6 ms, 14.1 ms |
| Low-end, visitor | 5.5 ms, 8.9 ms | 7.4 ms, 14.7 ms |
| Low-end, slowest frame while joining, host and visitor | 11.7 and 27.3 ms | 17.1 and 56.8 ms |

Memory: 101 to 108 MB. The host's slowest frame isn't the joining, which stays under 5 ms at 16 players: it came at another moment in each run. A visitor's slowest frame is under the cover. The host's upload breaks first: each change goes to every visitor. Above 32 players, send only what is near. Phones, two networks, and the time the graphics card takes: NOT MEASURED.

Talking together, the same way, as the host with the chat panel open. Everybody but the own player walks and says 80 characters every second, and one talks with the NPC.

| | 16 players | 64 players |
|---|---|---|
| Median and 95% of frames | 3.7 to 4.0 ms, 5.6 ms | 9.3 ms, 12.2 ms |
| Slowest frame | 12.0 to 31.7 ms | 22.3 ms |
| Host sends for talking | 26 KB a second | 375 KB a second |
| Low-end, median and 95% | 4.8 ms, 6.7 ms | 9.7 ms, 11.2 ms |

Memory: 105 to 117 MB. Laying out the texts of the panel and the bubbles takes the time, and the host's upload grows with the square of the players. Above 32, send bubbles only to those near.

Dropping an item asks `MapSquares` only about the squares around the player, whatever the size of the map.

Two touch controls, without `_process`. The right thumb's reach runs out first: at 150% a button is 144 pixels wide, so only one fits in the corner. With a third, let the joystick's area give way to each button in turn, and compare a dragged one with all others.
