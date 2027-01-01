# save

The save of a map: what is in it, its file, and when it is written. The level hands over what it holds and takes it back; nothing here knows nodes of other features.

## Files

- `save_data.gd`: `SaveData`, the changed squares, the piles, the owner's bag and one for each visitor's name. `saved_bag.gd`: `SavedBag`, one bag with its hotbar. Both turn into plain values and back, and leave out what is unknown or impossible. No nodes.
- `save_file.gd`: `SaveFile`, the file: reading it, telling damage and newer versions, and replacing it safely. Runs on any thread.
- `game_save.gd`: `GameSave`, a node that decides when to write, and does it on another thread. The only script that makes a `SaveFile`; `tools/check_rules.gd` checks it.
- `save_tuning.gd` / `save_tuning.tres`: times, and how much is put back in a frame. Change numbers here, never in code.
- `test/test_save_data.tscn`, `test/test_save_file.tscn`, `test/test_game_save.tscn`: checks of each. A wrong result prints an error. What the level puts back is checked in [world](../world/AGENTS.md).
- `test/test_load_save.tscn`: load test; `--count` is the number of changed squares, 1440 or 5760. Run from the folder that holds `edenia/`: `"$GODOT" --path edenia --position -6000,-6000 --disable-vsync --fixed-fps 60 res://save/test/test_load_save.tscn -- --count=1440`.

## How it works

- The file is `user://maps/main.save`. To start over, close the game and delete or rename the folder `maps` (in the editor: Project, Open User Data Folder). A debug build started with `-- --map=second` uses `second.save` instead.
- A file is the letters `EDEN`, the version, the length and the SHA-256 of the rest (44 bytes), and then a Dictionary in Godot's encoding, without objects. The letters and the version never move, so an older game can tell a newer file.
- In the Dictionary, `ids` lists the items once. `squares` has four numbers each: x, y, floor (always 0), and the place in `ids`, or -1 for an empty square. `piles` has four as well: place in `ids`, amount, floor, and how it lies; `pile_places` holds their middles. `owner` and `visitors` are bags.
- Writing: a temporary file, read back and compared; then the newest becomes `.bak`; then the temporary one takes its name. Stopped anywhere in between, one complete file is left, and reading finds it.
- A damaged file is renamed to `.damaged-<time>` and kept, and the one before is used. A file of a newer version is neither opened nor replaced, and nothing is saved then.
- The check number is compared before the content is decoded: Godot prints errors for broken data.
- A change is written `write_after` seconds later, also when more keep coming. Closing the window, leaving the level and a phone's background write at once, before the game goes on.
- Nothing is written before everything is put back, or half a map would replace a whole one.
- What couldn't be written when a level closed stays in memory, and the next level starts from it and tries again. It is gone when the game closes.
- An unknown item leaves its slot, place or pile out. A square with an unknown block is empty.
- A new version of the format raises `SaveFile.VERSION` and needs a step that reads the older one.

- A host's save goes on as alone, with the bags of visitors: of those who are here as they are now, and of the others as they left. When one leaves it is written at once. A visitor's device writes nothing.
- A newcomer gets the same squares and piles as the file holds (`SaveData.to_plain()`), without the bags ([online](../online/AGENTS.md)).

## Used by other features

- `SavedLevel` of [world](../world/AGENTS.md) collects everything and puts it back.
- Uses the kinds of [items](../items/AGENTS.md).

## Decisions

- Map, piles and bags are in one file ([0012](../docs/adr/0012-game-save.md)). Cost if wrong: a new format version. (2027-01-01)
- Default: a check number in the file, because a damaged one can look whole. Cost if wrong: a new format version. (2027-01-02)
- Default: the written file is read back before it replaces the old one, because a full disk isn't always reported. Cost if wrong: one condition. (2027-01-02)

## Scaling

Load test on the full level, with 100 piles and 16 visitors' bags at 1,440 squares, 400 and 64 at 5,760. Desktop: a Mac with Apple M5. Low-end run: the Mac flags in `AGENTS.md`, with the added delay of 20 ms taken off.

| What | Desktop, 1,440 | Desktop, 5,760 | Low-end, 1,440 | Low-end, 5,760 |
|---|---|---|---|---|
| Loading, all of it | 0.14 to 0.17 s | 0.39 to 0.56 s | 0.64 s | 2.39 s |
| Loading, slowest frame | 11.6 to 21.1 ms | 18.6 to 29.2 ms | 18.0 ms | 20.1 ms |
| The frame that collects, slowest | 4.3 ms | 5.6 ms | 3.6 ms | 6.9 ms |
| Writing, on another thread, slowest | 1.0 ms | 1.3 ms | 0.9 ms | 1.3 ms |
| File | 35.5 KB | 139.3 KB | the same | the same |

Memory: 98 to 111 MB. Seven desktop runs at each size, on a Mac kept busy by other programs. Putting things back takes about 1.2 ms of a frame; the rest is the engine's. At 1,440 the slowest frame is the second after the start; one run of seven was over 16.6 ms. At 5,760 one frame about halfway is over it every time. Both are under the cover, where nothing moves. So the engine taking in new tiles breaks first. Past about 50,000 changed squares, split the file by parts of the map ([0012](../docs/adr/0012-game-save.md)). Phones, Windows, and the time the graphics card takes: NOT MEASURED.

## More

- [0012](../docs/adr/0012-game-save.md)
