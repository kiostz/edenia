# 0007: Add an `interact` input action on E

**Status:** Accepted (2026-12-29)
**Date:** 2026-12-29
**Engine version:** 4.8.stable.official.6b1d9928d

## APIs checked

- `InputMap` actions — https://docs.godotengine.org/en/4.8/classes/class_inputmap.html — events are added to and removed from a named action while the game runs, which the Controls page already uses.
- `Node._unhandled_key_input` — https://docs.godotengine.org/en/4.8/classes/class_node.html — called only for a key that no GUI control used, so a text field gets E first.
- `Area2D.body_entered`, `body_exited` — https://docs.godotengine.org/en/4.8/classes/class_area2d.html — the page recommends these signals over asking for the list of overlapping bodies, which updates once per physics step.

## Context

The input map is on the hard-to-undo list in `AGENTS.md`. Players need a key to start talking to an NPC. Rule 0001 gives each gameplay action its own named action. W, A, S, D, Space and Enter are taken, and rule 0004 keeps Esc and the arrow keys fixed.

## Decision

Add one action, `interact`, on E. It acts on the nearest thing in range, today only an NPC. Players can change it on the Controls page. Touch uses the Talk button or the NPC itself. No gamepad button for now, because typing needs a keyboard (as in 0003). Ruled by the user on 2026-12-29.

## Options considered

### A. E, one action for everything nearby (picked)

- Pros: next to WASD, so the hand stays in place. Doors and signs can use the same key later.
- Cons: one key can mean only one thing at a time, so the button must show what it will do.
- Breaks first as load grows: two different things in range, such as an NPC beside a door. Nearest wins, and tapping picks another.
- Standard way? Yes: Roblox's [proximity prompts](https://create.roblox.com/docs/ui/proximity-prompts.md) use E by default and show the key on screen.
- Why it wins: it is the default of the largest platform of this kind, and it is free in our input map.
- Risk if ignored: each new object type brings its own key, and the Controls page runs out of room.

### B. A `talk` action on T

- Pros: the letter matches the word.
- Cons: a stretch from WASD; every other object needs one more key.
- Breaks first as load grows: free keys, and rows on the Controls page.
- Standard way? No game source found.
- Why it loses: it solves only talking.

### C. Reuse Enter (`chat`)

- Pros: no new key.
- Cons: near an NPC, the player can't open normal chat.
- Breaks first as load grows: with multiplayer, messages meant for friends go to the NPC.
- Standard way? No game source found.
- Why it loses: the user ruled out chat that switches by itself, for this reason.

## Cost

| Cost | Number | Measured or estimated | How |
|---|---|---|---|
| Frame time | NOT MEASURED (budget NOT SET) | none | runs when a key is pressed or an NPC comes in range |
| Memory | NOT MEASURED (budget NOT SET) | none | one action, one area per NPC |
| Build size | NOT MEASURED (budget NOT SET) | none | no new files |

## Rules it adds

- Everything a player uses by standing near it shares `interact`; don't add an action per object type (0007).
- `interact` acts on the nearest thing in range, and the screen shows what that is before it is pressed (0007).

## Validation

The Kiostz slice checks that E typed in a text field is only a letter, that E does nothing out of range or in the menu, that a changed key works and shows on the button, and that a settings file from before this action still loads, also when E was already given to another action.

## Depends on / Supersedes

Builds on [0001](0001-jump-input-action.md), [0003](0003-chat-input-action.md), [0004](0004-movement-and-menu-actions.md) and [0005](0005-settings-file-and-autoload.md).
