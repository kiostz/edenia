# Block heights and jumping

**Status:** approved 2026-12-29; heights and jump changed the same day after the first play
**Date:** 2026-12-29
**Decision records:** [0001 jump input action](../adr/0001-jump-input-action.md), [0002 map objects as tiles](../adr/0002-map-objects-as-tiles.md) (both Accepted)
**Mockups:** [block height rules](../mockups/2026-12-29-block-height-rules.html), [stacking](../mockups/2026-12-29-stacking.html), [jump, water and fence](../mockups/2026-12-29-jump-water-fence.html), [prop heights](../mockups/2026-12-29-prop-heights.html)

## Goal

A test level that proves how collision and jumping work together before anything is built on them. The player can jump onto low objects and stand on them, and tall objects always stop them. The level shows every tile of the sample sheet. It is for testing only.

## Words used

- **Square**: one map cell. 16 pixels in the art, drawn at 4x, so 64 pixels in the game.
- **Object** (also called a prop): anything placed on the ground, such as a table or tree.
- **Feet height**: how far the player's feet are above the ground. 0 on the ground, the object's height when standing on it.
- **Height**: how tall an object is drawn, in game pixels.
- **Base**: the strip of ground an object stands on: as wide as its whole drawing, and as deep as the part that touches the ground. It stops the player, and on a low object it is also where the player can stand.

## The rules

| Group | On foot | Jumping | Height stored |
|---|---|---|---|
| Ground | walk on it | land on it | 0 |
| Flat decoration | walk through it | pass through it | 0 |
| Low (under 32 pixels) | the base blocks | land and stand on it | its drawn height: stool 12, bench 16, table and long table 24 |
| Tall (32 pixels or more) | the base blocks | always blocks, from any feet height | its drawn height: sign 48, mailpost 80 |
| Water, pit | the whole square blocks | always blocks | 0, marked `water` or `pit` |

1. **Base, not whole square.** An object blocks across its whole drawn width (a tree only at its trunk), but only as deep as the part that meets the ground, so the player can walk behind it.
2. **Real heights.** The player stands at the height the object is drawn, so the feet are on its top.
3. **Tall means blocked.** Feet height never matters for a tall object. Standing on a table does not help the player over a wall or a sign.
4. **A low object stops blocking** once the feet are at its height or more, and blocks again when they are lower.
5. **Landing.** While falling, if the feet reach a low object's height and the drawn feet are over its base, the player stands there. It blocks again only once the body is clear of it, so the player can never end up inside an object. Someone who comes down just short of it slides off its front.
6. **Stepping off.** When the drawn feet are no longer over the object, the player falls to what is below: the ground or a lower object.
7. **Jumping from a low object** works like jumping from the ground and can reach another low object.
8. **Fences are tall** and always block.
9. **One object per square.** A second object is refused. Every stored object also has a level number (0 for now), so stacking can be added without changing the data.

## Jump

| Value | Start | Unit |
|---|---|---|
| Jump height | 32 | pixels (half a square) |
| Time in the air, from the ground | 0.55 | seconds |

At the current walking speed (120 pixels per second) a jump covers 66 pixels, about one square. Both values live in the player's tuning resource and are adjusted by playing.

- The player can steer in the air at walking speed.
- No double jump. Holding the button does not jump again.
- A jump pressed in the air is ignored.
- Beside a tall object, the player still jumps straight up and stays outside it.
- The ground position stays where it is during a jump. Only the drawing rises. A shadow stays on the surface below: the ground, or the top of a low object.
- The jump uses the frames in the sample `jump.png`: side, front and back views, with left being the side view mirrored.

## Controls

| Action | Desktop | Gamepad | Touch |
|---|---|---|---|
| Move | arrow keys (unchanged) | unchanged | joystick (unchanged) |
| Jump | Space | bottom face button | round button, bottom right |

The joystick and the jump button must work at the same time. Godot's docs don't say whether its joystick does this next to another button, so it is tested on a real touch screen.

## Drawing order

- The player is drawn behind an object when standing above it on the screen, and in front when standing below it.
- While standing on an object, or in the air above it, the player is drawn in front of that object.

## The test level

One outdoor map, opened on its own (it does not replace the main scene). It has four areas side by side: grass and village, water, cave, brick. All use `Samples/tiles/Some_tiles.png`, copied into the game. The item icon sheets in `Samples/Items/` are not tiles and are left out.

- The player starts next to one row of low objects and one row of tall ones.
- Two low objects stand one square apart, for jumping between them.
- A table stands against a wall, to prove rule 3.
- A sign stands alone, to prove that a tall object on a thin post blocks and hides the player behind it.
- The house is one solid object. Its door does not open.
- The edge of the map stops the player.

### Every tile and its group

Positions are column,row in 16-pixel steps from the top left, starting at 0.

| Group | Tiles |
|---|---|
| Ground | grass 0–4,0–2; bordered grass 0–4,6–8; clay floor 0–4,13–15; paving 5–6,6 and steps 7,6; grass and dirt details 11–12,2–3; dark grass 13–17,0–2 and 18,0–1; cave dirt 13–17,3–5, 18,3–4 and 14,7; cave steps 18,5; brick floor 25–27,5–7 and 25–26,8; brick steps 27,8; floor plates 27,3–4 |
| Flat decoration | torch 5,0–1; lantern 6,0; ladder 9,0–1; flowers 6,1; mushrooms 8,6; plant 5,7; rails 19–21,0–2 and 21,3; roots 19,8–9; bones 20,8 |
| Dropped items (also walk-through) | potion 6,2; shield 7,2; sword 6,3; book 7,4; padlock 24,9; pickaxe 22,10; shovel 23,10; key 24,10; gems and ore 19–20,11 and 19,12 |
| Low, with its height | stool 10,3 (12); bench 8–9,4, small brown rock 8,1 and cave rocks 18,9 (16); double brown rock 8,0 and round ore rock 19,10 (20); table 6,4, long table 5–7,5, crate 9,7, pot 9,3, bucket 5,4 and coffin 24,7–8 (24) |
| Tall | sign 9,2; mailpost 8,2–3; chest 5,2 (closed) and 5,3 (open); bush 10,2; gravestone 7,3; grave cross 8,5; mine carts 19,3–4 and 20,3–4; rock pile 18,10; spiky ore rock 20,10; small shrine 24,11–12; trees 10–11,0–1 and 12,0–1; lamp post 7,0–1; statue 9,5–6; market stall 10–12,4–8; house 5–9,8–14; wooden wall 0–3,9; stone wall 0–4,10–12; fence 0–4,16–18; cave wall 13–17,9–13; tall rocks 18,11–12; cave entrance 19–21,5–7; brick wall 22–24,0–6; brick pillar 25–26,0–1; brick wall pieces 25,3 and 25–26,9; brick entrance 25–27,10–12; standing torch 21,8–10; braziers 22,8 and 23,8–9; skeleton statue 22,11–12; orb pedestal 23,11–12 |
| Water | 0–4,3–5; details 6–8,7; cave water 13–18,6–8 without 14,7; green water 22–23,7 |
| Pit | 18,2; dark insides of the cave and brick wall frames, 14,10 and 23,1 |

Wall torch 14,4 is part of the wall it is drawn on. The table was checked against the sheet on 2026-12-29; every base and tall height is in [task 02](../tasks/02-full-test-level.md).

## Multiplayer

Multiplayer is planned. This level is single-player and adds no network code, but it keeps the door open:

- The height rules (blocked, land, fall) depend only on the map, the player's position, feet height, vertical speed and input. They don't read the screen, sprites or animations, so a server can run the same rules.
- An object is identified by square and level, so a change is one small message.
- When placing is built, the server decides. If two players pick the same square, the first is accepted and the second refused.

How many players, who hosts and how movement is sent are decided in their own record before any network code.

## Scaling

| What grows | In this level | Breaks first | Built how |
|---|---|---|---|
| Tiles on the map | a few thousand squares at most | drawing order work for the object layer, then collision updates when many squares change in one frame | ground and objects are separate tile layers; only the object layer is sorted by position |
| Players | 1 | not tested here | rules kept apart from drawing |

The task for the full level runs a load test at the level's own size and at four times that size. Frame time on desktop and phone is NOT MEASURED, and the budgets are NOT SET.

## Slices

1. **Jump and height rules** on a small patch: ground, a table, a sign, a stool, a wall and a fence. Riskiest first: standing on low objects, drawing order while standing on an object, joystick and button together.
2. **The full test level** with every tile, water and pits, and the load test.

## Done when

- Each of the nine rules passes an automatic check at its edges, such as feet just below and at an object's height.
- Every tile in the table is on the map.
- Joystick and jump button work together on a real phone.
- The user has played it and approved the feel.

## Not included

- Placing and breaking blocks, stacking, entering buildings, opening chests, network code.
- Later, wanted by the user: swimming, and walking over water and pits. They already carry their own marks, so the map will not need repainting.

## Decisions (2026-12-29)

Ruled by the user:

- Only the base blocks, and it is as wide as the whole drawing (changed after the second play: a sign blocks across its board, not only its post). Trees are the exception: only the trunk blocks ([mockup](../mockups/2026-12-29-tree-trunk-or-leaves.html)). Cost if wrong: shapes are redrawn for every object. ([mockup](../mockups/2026-12-29-block-height-rules.html))
- Every object has its real drawn height, and a jump is half a square. Feet land on the drawn top, and it is easy to see what can be climbed. The sign and the mailpost are too tall and always block. Cost if wrong: every height and shape is set again. ([mockup](../mockups/2026-12-29-prop-heights.html))
- Tall objects are never climbable. Walls always hold. Cost if wrong: roofs and treetops need standing and drawing rules. ([mockup](../mockups/2026-12-29-block-height-rules.html))
- Objects are tiles with a height. See [0002](../adr/0002-map-objects-as-tiles.md). ([mockup](../mockups/2026-12-29-block-height-rules.html))
- One object per square for now, with a level number stored. Stacks hide the player and make it unclear which one is being broken. Cost if wrong: one more tile layer and a stacking rule. ([mockup](../mockups/2026-12-29-stacking.html))
- Jump is a button. See [0001](../adr/0001-jump-input-action.md). ([mockup](../mockups/2026-12-29-jump-water-fence.html))
- Water and pits block for now. Falling in needs a rule of its own. Cost if wrong: small gaps can't be jumped until then. ([mockup](../mockups/2026-12-29-jump-water-fence.html))
- Fences count as tall, so they protect an area. Cost if wrong: one stored number changes. ([mockup](../mockups/2026-12-29-jump-water-fence.html))
- Multiplayer is planned, and design choices take it into account. Cost if wrong: some separation that single-player would not need.

Defaults the user confirmed: stepping off, time in the air, air control, shadow and jump art, bindings, drawing order, 64-pixel squares and the grouping of objects.

## How others do it

- CrossCode, a top-down game with heights, keeps its jump low and uses few heights to limit complexity. It jumps automatically. [Developer post](https://www.radicalfishgames.com/?p=1168) (studio)
- Minecraft's jump is about 1.25 blocks, so a full block can be climbed; its fences count as 1.5 blocks and can't be. [Jumping](https://minecraft.wiki/w/Jumping), [Fence](https://minecraft.wiki/w/Fence) (community wiki)
- Keeping the body on the ground and moving only the drawing is suggested in a [Godot forum thread](https://forum.godotengine.org/t/2d-top-down-how-to-handle-jumping/70704) and a [Defold thread](https://forum.defold.com/t/top-down-game-with-3d-jump/76245) (forums). Neither has a confirmed answer for landing on objects, which is why slice 1 tests it first.
