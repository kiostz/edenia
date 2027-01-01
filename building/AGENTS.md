# building

Breaking and placing the 8 blocks on the map, by pressing a square with the mouse or a finger.

## Files

- `block_rules.gd`: `BlockRules`, the one who changes the map: reach, what can be placed, hits, breaking. The same alone, on the host and for every visitor. `block_hits.gd`: `BlockHits`, how damaged each block is and when it heals. `hit_clock.gd`: `HitClock`, when one player's next hit may come. No input or drawing in these three.
- `block_work.gd`: `BlockWork`, a node in the level: what a press asks for, and what is seen and heard of blocks. It decides nothing.
- `far_punches.gd`: `FarPunches`, the punches of other players, quieter with distance.
- `map_press.gd`: `MapPress`, on `level_hud.tscn`: follows one pointer on the map.
- `block_cracks.gd`: `BlockCracks`, draws the cracks of one block. `block_preview.gd`: `BlockPreview`, the see-through block under the mouse. `block_smoke.gd`: `BlockSmoke`, the puffs of one hit.
- `punch_sound.gd`: `PunchSound`, with `punch_hit.wav` and `punch_nothing.wav`, recorded by the team.
- `building_tuning.gd` / `building_tuning.tres`: reach, hits per second, strength, healing time, smoke, sound. Change numbers here, never in code. How hard a block is stands in its [item](../items/AGENTS.md) file.
- `test/test_block_hits.tscn`: checks of the rules without nodes. `test/test_building.tscn`: breaking and placing on the full level, and that nothing is lost. `test/test_map_press.tscn`: who gets a press, with simulated mouse and fingers. A wrong result prints an error. The look isn't covered.
- `test/test_load_blocks.tscn`: load test; `--count` is the number of changed squares, 1440 or 5760. Run from the folder that holds `edenia/`: `"$GODOT" --path edenia --position -6000,-6000 --disable-vsync --fixed-fps 60 res://building/test/test_load_blocks.tscn -- --count=1440`.

## How it works

- Reach is counted in squares from the one under the player's feet, 3 in each direction, walls or not.
- A square belongs to the object whose base stands on it (`MapSquares.object_on()`): the bench has two. The upper half of a lamp post is drawn over the square behind, and pressing there means that square.
- A press on a free square with a block selected places, and any other press hits, until it is let go. Both go on with the squares the pointer is moved over, or that move under it: one only fills free squares, the other only hits.
- A fast pointer jumps over squares; `aim()` fills those between. A square kept free by the player's feet or the reach is filled as soon as it can be.
- With the wrench selected, a press on the map does nothing.
- A punch may meet nothing: it then takes its time and makes its sound all the same. Anything in reach sounds like a hit, also what can't be broken; only a block gets damage and smoke.
- Hits come 4 times a second, however fast the player taps. A tap that comes too early is remembered once.
- Damage is kept per square and is gone 8 seconds after the last hit, whoever hit.
- `BlockWork` reports `asked`, and [`SharedMap`](../world/AGENTS.md) takes it to the rules, here or on the host. Punch, sound and smoke come at once; cracks and the broken block come from the signals of `BlockRules`.
- A hit that reaches the host too early waits, at most `kept_hits`, so uneven delay swallows none and nobody hits faster.
- On a visitor's device a placed block shows see-through until `end_promise()`, and counts as used meanwhile. It can be walked through.
- The smoke of others shows on every screen; their sound is silent from `far_punch_reach` pixels from the middle of the screen.
- `place()` takes the block from the bag before it changes the map, and `break_block()` clears the square before it lays the item. So nothing is lost or copied.
- A block stands only on ground without an object, anyone's feet circle or an NPC. Flat drawings count as ground. Items may lie there: `Piles.settle()` keeps them in front of the block.
- An open chest is another tile of the same block (`BlockKind.also_tiles`). It is placed closed.
- `LevelHud` connects `MapPress` to `BlockWork` and says which presses are for the map. Controls come first by themselves. The joystick and the jump button let a finger's press through, so `TouchControls.takes()` is asked; an NPC would get its press only after the map, so `Npc.is_at()` is asked.
- The joystick's `mouse_filter` is Pass: with Stop its invisible area also takes the clicks of a mouse.
- The preview shows only once a real mouse moved, never for a finger. What it finds is kept until the square, the block or the map changes.
- The cracks are pixels of the block's own picture, made once per tile and amount of damage.
- Smoke comes with every hit, more when the block breaks. Used `BlockSmoke` nodes wait out of the tree for the next hit.
- `BlockRules` remembers the tile each square had before its first change, so `changed_squares()` gives only what differs from the map as it was made. `take_away()` and `put_back()` are for a saved map: they ask no reach, bag or NPC, and make no item.
- A changed tile is in the map data at once; what blocks the player follows at the end of the frame.
- A level gets a `BlockWork` node with its layers, its `sorted` node and its `Piles`, and gives it to its `SharedMap` and its `LevelHud`. Without one, a press on the map does nothing.

## Used by other features

- `world/level_hud.tscn` holds the `MapPress`; `world/testplay_full_level.tscn` has the `BlockWork`. `SharedMap` there makes the `BlockRules`, and `SavedLevel` saves what they changed.
- Uses the blocks of [items](../items/AGENTS.md), the bag, hotbar and piles of [inventory](../inventory/AGENTS.md), `MapSquares` of [world](../world/AGENTS.md), and the feet of [player](../player/AGENTS.md).

## Decisions

- Each block has its own hardness, 4 hits by default. Cost if wrong: one number per block. (2026-12-31)
- Holding goes on with the block the pointer is moved onto. Clearing a row takes one press; a finger that slips can hit the wrong block. Cost if wrong: one function. (2026-12-31)
- Holding a press that places fills the squares it is moved over, and never hits. A row takes one press; a slipping finger places one too many. Cost if wrong: one function. (2026-12-31)
- The wrench does nothing on the map until a block has something to set. Cost if wrong: one function. (2026-12-31)
- One sound for punching nothing and one for punching anything. Cost if wrong: one more sound for each material, in the item files. (2026-12-31)
- Every hit makes smoke, as in Growtopia. Cost if wrong: one class. (2026-12-31)
- A block also breaks on a square that holds 10 stacks, and its item is one more there. Nothing is lost. Cost if wrong: one function. (2026-12-31)
- A block can be placed where items lie; they stay in front of it, unmoved. So the player can always build. Where the block keeps the feet away, it must be broken first. Cost if wrong: one function. (2026-12-31)
- Default: the upper half of a lamp post or mailpost means the square behind it, or nothing could be placed there. Cost if wrong: one function. (2026-12-31)
- Default: quick taps hit no faster than holding. Cost if wrong: one function. (2026-12-31)
- Default: flat drawings count as ground, or paths and flower fields could never be built on. Cost if wrong: one condition. (2026-12-31)
- Default: a see-through block shows under the mouse, not under a finger, which covers its square. Cost if wrong: one class. (2026-12-31)
- Default: cracks and preview are drawn in code until there is art. Cost if wrong: two classes. (2026-12-31)
- Others' punches get quieter with distance until they are silent, as in Terraria, so you hear that someone builds nearby, and not the whole map. Cost if wrong: one number. (2027-01-02)
- Default: silent at 1,500 pixels, 1.3 screen widths, the same on every screen size; at most 8 at once. Cost if wrong: one number each. (2027-01-02)

## Scaling

Load test on the full level, time per frame, median (99% of frames are faster than the number in brackets). Desktop: a Mac with Apple M5. Low-end run: the Mac flags in `AGENTS.md`, with the added delay of 20 ms taken off.

| Phase | Desktop, 1,440 | Desktop, 5,760 | Low-end, 1,440 | Low-end, 5,760 |
|---|---|---|---|---|
| Standing still, nothing changing | 2.1 ms (10.0) | 2.1 ms (7.6) | 3.6 ms (12.9) | 3.7 ms (14.0) |
| Walking | 2.0 ms (10.8) | 2.0 ms (7.7) | 3.2 ms (10.7) | 3.6 ms (7.7) |
| 100 clouds of smoke, 3 times a second | 2.9 ms (10.5) | 2.9 ms (8.5) | 3.8 ms (15.3) | 4.1 ms (14.5) |
| Preview moving | 2.1 ms (7.6) | 2.1 ms (7.3) | 3.4 ms (14.4) | 4.0 ms (11.5) |
| 32 blocks damaged | 2.9 ms (9.3) | 2.8 ms (8.4) | 3.7 ms (6.5) | 4.5 ms (16.0) |
| 1 changing each frame | 4.0 ms (10.5) | 4.2 ms (13.5) | 5.0 ms (18.4) | 5.9 ms (48.8) |
| 64 changing each frame | 8.4 ms (15.9) | 9.5 ms (19.1) | 9.3 ms (15.1) | 11.0 ms (14.5) |
| All in one frame, that frame | 24.1 ms | 86.7 ms | 23.0 ms | 93.0 ms |

Other programs kept the Mac busy during these runs, so the numbers in brackets are higher than the game's own; on a quieter Mac the desktop runs took half as long. Memory: 96 to 108 MB. Many squares changing in one frame break first. Playing never does that; loading a map would, so it has to spread them over frames, a few hundred in each. One player can have at most 32 damaged blocks. Phones, and the time the graphics card takes: NOT MEASURED.

## More

- [0002](../docs/adr/0002-map-objects-as-tiles.md)
