# 0005: Keep settings in their own file, read by one autoload

**Status:** Accepted (2026-12-29)
**Date:** 2026-12-29
**Engine version:** 4.8.stable.official.6b1d9928d

## APIs checked

- Autoloads versus regular nodes — https://docs.godotengine.org/en/4.8/tutorials/best_practices/autoloads_versus_regular_nodes.html — an autoload suits a system with a wide scope that manages its own data and doesn't change that of others.
- `ConfigFile` — https://docs.godotengine.org/en/4.8/classes/class_configfile.html — reads and writes a small text file; `get_value` returns a given default when a value is missing.
- `user://` — https://docs.godotengine.org/en/4.8/tutorials/io/data_paths.html — a folder for the player's data on each device.

## Context

The menu lets players change keys and touch controls, and the choices must still be there next time. The save format and the autoload structure are both on the hard-to-undo list in `AGENTS.md`. The game has no save file and no autoload yet.

## Decision

Settings live in `user://settings.cfg`, separate from any future game save. One autoload, `Settings`, reads the file when the game starts, applies the keys, and writes the file at each change. The user picked this on 2026-12-29. Accepted with the [spec](../specs/2026-12-29-menu-and-controls.md) on the same day.

The file holds a version number and plain numbers and words only, never Godot objects. A missing, damaged or impossible value falls back to its default, and the game starts normally.

## Options considered

### A. Own file, one autoload (picked)

- Pros: works in every level from the start; survives deleting a game save.
- Cons: the game's first autoload.
- Breaks first as load grows: it becomes a dumping ground for unrelated things.
- Standard way? Yes: Godot's autoload guide (above) allows one that manages only its own data. `.claude/rules/gdscript.md` says the same.
- Why it wins: keys belong to the whole game, and there are already three levels.
- Risk if ignored: settings that work in one level and not in another.

### B. Own file, read by each level

- Pros: no autoload.
- Cons: a level that forgets to read it has the wrong keys.
- Breaks first as load grows: the number of levels.
- Standard way? No game source found.
- Why it loses: easy to forget, and the mistake is easy to miss.

### C. Inside the future game save

- Pros: one file.
- Cons: waits for a save system; deleting a save loses the keys.
- Breaks first as load grows: several saves or players on one device.
- Standard way? No game source found.
- Why it loses: settings belong to the device, not to one playthrough.

## Cost

| Cost | Number | Measured or estimated | How |
|---|---|---|---|
| Frame time | NOT MEASURED (budget NOT SET) | none | no work per frame; one small file written at a change |
| Memory | NOT MEASURED (budget NOT SET) | none | about ten values |
| Build size | NOT MEASURED (budget NOT SET) | none | one script |

## Rules it adds

- `Settings` holds only what a player can change in the menu, and never refers to levels, the player or the interface (0005).
- Save numbers and words in the settings file, never Godot objects; check every value read from it (0005).

## Validation

The second menu slice checks a missing file, a damaged file, an unknown version, impossible values, and that a changed key still works after a restart.

## Depends on / Supersedes

none
