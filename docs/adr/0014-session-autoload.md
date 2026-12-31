# 0014: One autoload holds the connection

**Status:** Accepted (2027-01-01)
**Date:** 2027-01-01
**Engine version:** 4.8.stable.official.6b1d9928d

## APIs checked

- Autoloads: https://docs.godotengine.org/en/4.8/tutorials/scripting/singletons_autoload.html. A node that is loaded before any scene and stays when the scene changes.
- Autoloads versus regular nodes: https://docs.godotengine.org/en/4.8/tutorials/best_practices/autoloads_versus_regular_nodes.html. Suits a system with a wide scope that manages its own data and doesn't change that of others.
- Example lobby: https://docs.godotengine.org/en/4.8/tutorials/networking/high_level_multiplayer.html. Godot's example keeps the connection and the list of players in an autoload.
- `SceneTree.change_scene_to_file`: https://docs.godotengine.org/en/4.8/classes/class_scenetree.html. Removes the current scene and loads another.

## Context

A visitor leaves their own map and enters the host's, and goes back later. The connection has to live through that. The autoload structure is on the hard-to-undo list in `AGENTS.md`; the only one so far is `Settings` ([0005](0005-settings-file-and-autoload.md)).

## Decision

A second autoload, `Session`, picked by the user on 2027-01-01. It holds the connection, whether this device hosts, visits or plays alone, and who is here. It reports with signals and never touches map, bags or screen. Entering and leaving a map loads the level scene anew.

## Options considered

### A. A `Session` autoload; the level is loaded anew (picked)

- Pros: nothing of the old map can be left over; menu and level reach it the same way; its path is the same on every device, as Godot's network calls need.
- Cons: a second global part of the game.
- Breaks first as load grows: it becomes a dumping ground as online features are added.
- Standard way? Yes: Godot's network guide does exactly this.
- Why it wins: leftovers from the old map would show up as copied items, the most expensive mistake here.
- Risk if ignored: the connection drops when the map changes, or every level needs its own copy.

### B. The level holds the connection and cleans itself

- Pros: no new autoload.
- Cons: every feature has to be able to reset itself: piles, cracks, bags, talks.
- Breaks first as load grows: each new feature that forgets to clean up.
- Standard way? No game source found.
- Why it loses: easy to forget, and the mistake shows late.

### C. A main scene that holds the connection and swaps levels below it

- Pros: no autoload; a natural place for a start screen later.
- Cons: a level can no longer be opened on its own, which every play test and check does today.
- Breaks first as load grows: nothing soon.
- Standard way? Yes, [Godot's docs](https://docs.godotengine.org/en/4.8/tutorials/scripting/change_scenes_manually.html) describe swapping scenes by hand.
- Why it loses: it changes how every level and test starts, for no gain today. A start screen can bring it later, with the autoload unchanged.

## Cost

| Cost | Number | Measured or estimated | How |
|---|---|---|---|
| Frame time | none when alone, as it then does nothing per frame (budgets 16.6 ms desktop, 33.3 ms mobile). Together: NOT MEASURED | estimated | load test with 16 and 64 players |
| Memory | a list of at most 16 names (budget 1.5 GB) | estimated | none |
| Build size | one script (budget: none) | estimated | none |

## Rules it adds

- `Session` holds only the connection and who is here. It never refers to map, bags, player or interface (0014).
- Enter and leave a map by loading the level anew, never by cleaning the old one (0014).
- A level opened on its own still works: `Session` then says "alone" (0014).

## Validation

A check joins, leaves and joins again ten times, and finds no node, pile or bag of the map before.

## Depends on / Supersedes

Builds on [0013](0013-player-hosted-multiplayer.md). A second autoload beside [0005](0005-settings-file-and-autoload.md).
