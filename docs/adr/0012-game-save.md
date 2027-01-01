# 0012: Save the map and all bags together in one binary file

**Status:** Accepted (2027-01-01)
**Date:** 2027-01-01
**Engine version:** 4.8.stable.official.6b1d9928d

## APIs checked

- `FileAccess.store_var`, `get_var`: https://docs.godotengine.org/en/4.8/classes/class_fileaccess.html. They write and read any plain value; objects are left out unless asked for, and reading objects can run code hidden in the file.
- `FileAccess.get_error`, `store_buffer`, `flush`: same page. A failed write is reported; closing the file writes everything out.
- `DirAccess.rename_absolute`: https://docs.godotengine.org/en/4.8/classes/class_diraccess.html. It replaces a file that already has the new name.
- `WorkerThreadPool.add_task`, `wait_for_task_completion`: https://docs.godotengine.org/en/4.8/classes/class_workerthreadpool.html. They run work on another thread; every task has to be waited for once.
- `NOTIFICATION_APPLICATION_PAUSED`, `NOTIFICATION_WM_CLOSE_REQUEST`: https://docs.godotengine.org/en/4.8/classes/class_node.html. Sent when a phone puts the game in the background (iPhone then gives about 5 seconds), and when a window is closed.
- Saving games: https://docs.godotengine.org/en/4.8/tutorials/io/saving_games.html. It suggests JSON for simple state and binary for larger or more complex state.

## Context

The save format is on the hard-to-undo list in `AGENTS.md`. The game saves settings only ([0005](0005-settings-file-and-autoload.md)). Bags and map must be saved at the same moment, or a crash copies or loses items. Visitors on a hosted map ([0013](0013-player-hosted-multiplayer.md)) have a bag there too.

## Decision

One file per map, `user://maps/main.save`, holding a version number, the squares that differ from the map as we made it, the piles, the owner's bag, and one bag for each visitor's name. A bag includes its hotbar and locks. It is plain data written with `store_var`, never Godot objects. Items are ids; squares carry a level number ([0002](0002-map-objects-as-tiles.md)).

It is written within 5 seconds of a change, and at once when a player leaves, the game closes or a phone puts it in the background. The data is copied on the main thread and written on another: first to a temporary file, then the current file is renamed to `main.save.bak`, then the temporary one takes its place.

The user ruled that visitors' bags are in the host's save, that map and bags are saved together, and the 5 seconds (2026-12-31), and confirmed one compact file with a version number (2027-01-01).

## Options considered

### A. One binary file with only the differences (picked)

- Pros: small and quick; bags and map can't disagree; Godot does the packing.
- Cons: can't be read in a text editor; the whole file is written each time.
- Breaks first as load grows: copying the data between two frames, at about 57,600 changed squares (8.6 ms).
- Standard way? Yes: Godot's saving guide (above) recommends binary for larger state. Minecraft keeps [each player's bag](https://minecraft.wiki/w/Player.dat_format) in the world's folder (community wiki).
- Why it wins: at the expected size, 1,440 squares and 16 bags, it took 0.24 ms to copy and 0.77 ms to write.
- Risk if ignored: a format we outgrow, with players' maps in it.

### B. One JSON file

- Pros: readable, easy to debug.
- Cons: larger; whole numbers come back as decimals; squares have to be turned into text.
- Breaks first as load grows: file size and time to read it on phones.
- Standard way? Yes for simple state (same guide).
- Why it loses: thousands of squares aren't simple state. A debug build can print the save as text instead.

### C. A database, or a file per part of the map

- Pros: writes only what changed.
- Cons: another add-on, or bags and map in different files that can disagree after a crash.
- Breaks first as load grows: last of the three.
- Standard way? For endless worlds: Minecraft stores its map [in parts](https://minecraft.wiki/w/Chunk_format) (community wiki).
- Why it loses: our map has 1,440 squares. Look again past about 50,000 changed squares.

## Cost

| Cost | Number | Measured or estimated | How |
|---|---|---|---|
| Frame time | 0.24 ms at 1,440 squares and 16 bags, 0.87 ms at 5,760, once per write (budget 16.6 ms desktop). Mobile (33.3 ms): NOT MEASURED | measured | a throwaway script without a window on a Mac, middle of 50 runs. In the game the whole frame that collects took at most 4.3 and 5.6 ms: [the page of `save/`](../../save/AGENTS.md) |
| Memory | about the size of the file while writing, 43 to 194 KB (budget 1.5 GB) | estimated | from the file sizes |
| Build size | a few scripts (budget: none) | estimated | none |

## Rules it adds

- Save map, piles and all bags in one file at one moment; never write one without the others (0012).
- Only `GameSave` reads or writes the map's save. It holds plain values, item ids and squares, never Godot objects (0012).
- Don't call `get_var(true)` or `store_var(value, true)`: a file could then run code ([docs](https://docs.godotengine.org/en/4.8/classes/class_fileaccess.html)) (0012).
- Check every value read from a save, and drop what is impossible. A bad save never stops the game (0012).
- A change to the format raises its version and brings a step that reads the older one (0012).
- Never write over the only good save: temporary file, then rename, and keep the one before (0012).

## Validation

Checks with missing, damaged, half-written, newer and impossible files, an unknown item, and a stop between the two renames. A load test at 1,440 and 5,760 squares. Both are in `save/test/` and `world/test/test_saved_level.tscn` (2027-01-02). The layout of the file is on [the page of `save/`](../../save/AGENTS.md).

## Depends on / Supersedes

Builds on [0002](0002-map-objects-as-tiles.md). Settings stay in their own file ([0005](0005-settings-file-and-autoload.md)).
