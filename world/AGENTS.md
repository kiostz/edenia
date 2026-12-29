# world

The map: ground and objects as tiles, and the rules for which object heights stop the player.

## Files

- `height_rules.gd`: `HeightRules.blocks()` says whether a height stops the player at a feet height. `CLIMBABLE` lists the heights that can be climbed and their physics layers; `CLIMB_LIMIT` (32) is where objects become tall.
- `some_tiles.tres`, `sprites/some_tiles.png`: the tile set and its sheet.
- `test_heights.tscn`, `test_heights.gd`: small map to play, with touch controls, the [top bar](../ui/AGENTS.md) and [chat](../chat/AGENTS.md). Open it on its own; it isn't the main scene. The script connects the bar, the chat and the player, and shows or hides the touch controls.
- `collision_outline.gd`: in `test_heights.tscn`, the ` key (left of 1) outlines each base (red), its height above that base (yellow) and the player's body on the ground (white). Debug builds only, and not an input action.
- `test_height_rules.tscn`, `test_height_rules.gd`: automatic checks of the rules, the jump maths, the tile data and the real player on that map. A wrong result prints an error.

## How it works

- A square is 16 sheet pixels, drawn at 4x: 64 game pixels. Shapes and sort lines in the tile set are in sheet pixels, measured from the middle of the square; the layer's scale enlarges them.
- Each tile stores `height`: how tall the object is drawn, in game pixels (0 for ground). The player stands at that height, so the feet are on the drawn top.
- Each object has one shape, its base. On a low object it is also where the player can stand.

| Physics layer | Holds | Stops the player |
|---|---|---|
| 1 | tall objects (32 and up), map edge | always |
| 2 | low objects 12 high | while the feet are below 12 |
| 3 | low objects 24 high | while the feet are below 24 |

- New low object: base = its drawn top moved down by its height, back edge 0.75 sheet pixels further in. A new height also needs the next physics layer and a line in `CLIMBABLE`; the checks fail if layer and height don't match.
- New tall object: base as wide as the drawing, and as deep as the part that meets the ground.
- Sort line (`y_sort_origin`): low, 0.75 sheet pixels above the top of the base; tall, the middle of the base. The checks fail if the player would be drawn on the wrong side. Someone pressed against a low object from behind stops 1 game pixel short of the line: Godot treats a gap under about 0.001 as a tie and drew the player in front.
- A tile larger than one square is placed on the square that touches the ground (the long table: its left one). `texture_origin` moves the drawing there; positive moves it up and left.
- The joystick and jump button hide while typing, and while the top bar is lower than the top of the jump button: a `TouchScreenButton` also reacts to a press on something above it. They hide at the end of the frame, because a joystick hidden in the middle of a touch lets go of the finger holding it.
- The top bar covers the top row of the test map, which has no camera.

## Used by other features

- `player/` calls `HeightRules` and uses layers 1 to 3 ([its page](../player/AGENTS.md)).

## Decisions

- An object blocks across its whole drawn width, but only as deep as its base, so the player can still walk behind it. A sign on a thin post stops the player like the board looks. Cost if wrong: redraw every shape. (2026-12-29)
- Objects have their real drawn height, and only those under 32 pixels can be climbed ([mockup](../docs/mockups/2026-12-29-prop-heights.html)). Feet land on the drawn top, and it is easy to see what can be climbed. Cost if wrong: set every height and shape again. (2026-12-29)
- Tall objects are never climbable, even from on top of another. Walls always hold. Cost if wrong: standing and drawing rules for roofs. (2026-12-29)
- Fences are tall. They protect an area. Cost if wrong: one stored number and its shape. (2026-12-29)
- Default: the touch controls hide once the top bar reaches the jump button, and come back when it is higher. Cost if wrong: one condition. (2026-12-29)
- Objects are tiles with a height ([0002](../docs/adr/0002-map-objects-as-tiles.md)). Cost if wrong: rebuild the map data. (2026-12-29)

## Scaling

A fixed map of 180 squares, so nothing grows yet. Each climbable height uses one of Godot's 32 collision layers. Larger maps: NOT MEASURED; task 02 in [the plan](../docs/plan.md) has the load test.

## More

- [Spec](../docs/specs/2026-12-29-block-heights-and-jump.md), [task 01](../docs/tasks/01-jump-and-height-rules.md)
- Top bar and chat on the test map: [task 04](../docs/tasks/04-top-bar-and-chat-panel.md)
