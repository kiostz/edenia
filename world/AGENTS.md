# world

The map: ground and objects as tiles, and the rules for which objects stop the player.

## Files

- `height_rules.gd`: `HeightRules.blocks()` says whether an object stops the player at a feet height; a mark always does. `CLIMBABLE` lists the heights that can be climbed and their physics layers; `CLIMB_LIMIT` (32) is where objects become tall.
- `some_tiles.tres`, `sprites/some_tiles.png`: the tile set, with every drawing of the sheet, and the sheet.
- `level_hud.tscn`, `level_hud.gd`: `LevelHud`, the on-screen controls every level shares: touch controls, the [top bar and menu](../ui/AGENTS.md) and [chat](../chat/AGENTS.md). It connects them to each other and to the `player` the level gives it.
- `touch_controls.gd`: `TouchControls`, on that node of `level_hud.tscn`: sizes and places the joystick and jump button.
- `touch_joystick.gd`: `TouchJoystick`, Godot's joystick with its ring kept on the screen.
- `touch_tuning.gd` / `touch_tuning.tres`: the sizes at 100%, and the places. Change numbers here, never in code.
- `testplay_full_level.tscn`, `testplay_full_level.gd`: the full test level, and the one to open for trying the game: one map of 72 by 20 squares with a grass, water, cave and brick area. Open it on its own; it is for testing and isn't the main scene. The script sets where the camera stops.
- `testplay_phone.tscn`, `testplay_phone.gd`: the full test level as on a phone, for trying the touch controls on a computer: the mouse is one finger, the menu shows the touch page, and the window has a phone's shape. It uses the player's real settings.
- `testplay_small_map.tscn`: the small map of the first jump checks, without a camera. The checks of the bar, menu, chat and touch controls run on it too.
- `collision_outline.gd`: in both maps, the ` key (left of 1) outlines each base in its `layers` (red), its height above that base (yellow) and the player's body on the ground (white). Debug builds only, and not an input action. Players can't choose this key for anything ([settings](../settings/AGENTS.md)).
- `test/test_height_rules.tscn`, `test/test_height_rules.gd`: automatic checks of the rules, the jump maths, the tile data and the real player on `testplay_small_map.tscn`. A wrong result prints an error.
- `test/test_level_rules.tscn`, `test/test_level_rules.gd`: the same for the full level: every tile is there, what blocks, landing on each low object, drawing order, camera and bubble.
- `test/test_touch_controls.tscn`, `test/test_touch_controls.gd`: the same for the touch controls: places for each view, notch and size, and walking with simulated fingers.
- `test/test_load_level.tscn`, `test/test_load_level.gd`: load test; `--count` is the number of squares, 1440 or 5760. The command is in task 02.

## How it works

- A square is 16 sheet pixels, drawn at 4x: 64 game pixels. Shapes and sort lines in the tile set are in sheet pixels, measured from the middle of the square; the layer's scale enlarges them.
- Each tile stores `height`: how tall the object is drawn, in game pixels (0 for ground). The player stands at that height, so the feet are on the drawn top.
- Water and pits store height 0 and the mark `water` or `pit`, and block their whole square. They are tiles of the ground.
- A map has three tile layers. `Ground` is under everything. `Decoration` holds what never blocks: flat drawings and dropped items, always behind the player. `Objects` holds everything else with a base, one per square, sorted with the player. A tile with a shape never goes in `Decoration`, one without never in `Objects`; the checks fail otherwise.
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
- `LevelHud` is the only one that switches the player's controls: on when neither the chat field nor the menu is open. It also turns the chat field off behind the menu, quits the game, and makes Android's back button work like Esc, one step back at a time on the menu's pages (Quit On Go Back is off in `project.godot`).
- While the menu's touch page is open, `LevelHud` shows the joystick and jump button and hides the top bar and the chat panel. The bar keeps the panel's height meanwhile. The player ignores the jump button there, because the menu keeps the controls off.
- Otherwise the joystick and jump button hide while typing, behind the menu, and while the top bar is lower than the top of the jump button: a `TouchScreenButton` also reacts to a press on something above it. They hide at the end of the frame, because a joystick hidden in the middle of a touch lets go of the finger holding it.
- `TouchControls.place()` runs at the start, when [settings](../settings/AGENTS.md) report a change, and when the view changes size. Its maths are static functions, so the checks can give them any view and notch.
- The joystick's rectangle is where a thumb can start it, up to the screen's edges, and stays the same at every size. `limits` is where the ring's middle may be: `TouchJoystick` moves a press to there before Godot's own code sees it. The docs don't promise that order; the checks fail if it changes.
- The joystick grows right and down only (`grow_*` End). With Both, setting its size also moves it.
- The camera is a child of the player in `testplay_full_level.tscn`, not in the player scene, so with several players only the local one gets one. It runs in the physics step like the player; otherwise bubbles trail by a frame.
- The camera stops at the map's edges, and at the top higher by what the closed bar covers. `LevelHud` reports a change of that, such as a notch, with `covered_top_changed`.
- `LevelHud` stands below the player in a level's scene, so the player is ready first.
- `testplay_small_map.tscn` has no camera, so the top bar covers its top row.

## Used by other features

- `player/` calls `HeightRules` and uses layers 1 to 5 ([its page](../player/AGENTS.md)).

## Decisions

- Trees block only at the trunk ([mockup](../docs/mockups/2026-12-29-tree-trunk-or-leaves.html), A). Leaves are overhead, and trees can stand close together. Cost if wrong: redraw two shapes. (2026-12-29)
- The test level is one map of 72 by 20 squares; the camera is locked on the player and stops at the map's edges ([mockup](../docs/mockups/2026-12-29-level-size-and-camera.html), A). Simple, with the same view in every direction. Cost if wrong: camera settings. (2026-12-29)
- At the top edge of the map the closed bar covers the player's head. Kept over stopping the player 42 pixels lower. Cost if wrong: move the top map edge down 42 pixels. (2026-12-29)
- Water and pits block for now, also in a jump. Cost if wrong: small gaps can't be jumped until falling in has rules. (2026-12-29)
- Default: chests, mine carts, the spiky ore rock and the rock pile are tall. Cost if wrong: their height and shape. (2026-12-29)
- Default: a layer of its own for what never blocks, since a rail needs a cart on the same square. Cost if wrong: one layer. (2026-12-29)
- An object blocks across its whole drawn width, but only as deep as its base, so the player can still walk behind it. A sign on a thin post stops the player like the board looks. Cost if wrong: redraw every shape. (2026-12-29)
- Objects have their real drawn height, and only those under 32 pixels can be climbed ([mockup](../docs/mockups/2026-12-29-prop-heights.html)). Feet land on the drawn top, and it is easy to see what can be climbed. Cost if wrong: set every height and shape again. (2026-12-29)
- Tall objects are never climbable, even from on top of another. Walls always hold. Cost if wrong: standing and drawing rules for roofs. (2026-12-29)
- Fences are tall. They protect an area. Cost if wrong: one stored number and its shape. (2026-12-29)
- Default: the touch controls hide once the top bar reaches the jump button, and come back when it is higher. Cost if wrong: one condition. (2026-12-29)
- Close to an edge the joystick's ring moves in, so all of it shows and every direction works ([mockup](../docs/mockups/2026-12-29-joystick-near-the-edge.html), A). A still thumb there doesn't walk; its first small move does. Cost if wrong: one function. (2026-12-29)
- Players change the size of the touch controls and will drag each one to its place, instead of choosing a side ([mockup](../docs/mockups/2026-12-29-touch-bar-and-dragging.html), B). Dragging is task 08. Cost if wrong: saved places, limits and overlap to look after. (2026-12-29)
- Default: the joystick stays hidden until touched; only the touch page shows it at rest. Cost if wrong: one setting. (2026-12-29)
- Default: the jump button keeps 48 pixels to the edges at every size, and 16 to a notch if that is more. The area that starts the joystick isn't shown. Cost if wrong: one number each. (2026-12-29)
- Objects are tiles with a height ([0002](../docs/adr/0002-map-objects-as-tiles.md)). Cost if wrong: rebuild the map data. (2026-12-29)
- Android's back button closes the text field, else closes or opens the menu, and never quits. Cost if wrong: one setting. (2026-12-29)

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

Map size costs nothing measurable here. Many objects changing in one frame break first, as when a map arrives: spread them over frames once a batch takes too much of the frame-time budget (NOT SET). Split the map into pieces before a few hundred thousand squares. Each climbable height uses one of Godot's 32 collision layers, and at most 7 heights fit below 32. Phones: NOT MEASURED.

Two touch controls, without `_process`. The right thumb's reach runs out first: at 150% a button is 144 pixels wide, so only one fits in the corner. With a third, give each its own entry in one list.

## More

- [Spec](../docs/specs/2026-12-29-block-heights-and-jump.md), [task 01](../docs/tasks/01-jump-and-height-rules.md), [task 02](../docs/tasks/02-full-test-level.md)
- Top bar and chat: [task 04](../docs/tasks/04-top-bar-and-chat-panel.md); menu: [task 05](../docs/tasks/05-menu-and-wasd.md); touch controls: [task 07](../docs/tasks/07-touch-size.md)
