# 0004: Give walking its own input actions, and add `menu`

**Status:** Accepted (2026-12-29); "never changed" for the `ui_*` actions superseded by [0006](0006-gamepad-buttons-in-menus.md)
**Date:** 2026-12-29
**Engine version:** 4.8.stable.official.6b1d9928d

## APIs checked

- `InputMap.action_add_event`, `action_erase_event` — https://docs.godotengine.org/en/4.8/classes/class_inputmap.html — change an action's inputs while the game runs.
- `InputEventKey.physical_keycode` — https://docs.godotengine.org/en/4.8/classes/class_inputeventkey.html — the key's place on the keyboard; meant for game input such as WASD.
- `VirtualJoystick.action_left` and the other three — https://docs.godotengine.org/en/4.8/classes/class_virtualjoystick.html — the actions the joystick triggers; `ui_*` by default.
- Menu navigation — https://docs.godotengine.org/en/4.8/tutorials/ui/gui_navigation.html — Godot's menus react to the built-in `ui_*` actions.

## Context

The input map is on the hard-to-undo list in `AGENTS.md`. Walking uses `ui_left`, `ui_right`, `ui_up` and `ui_down`, which also move the highlight in menus. The menu will let players change their keys. With no decision, changing "walk left" would change how menus are operated, and a menu could become impossible to use.

## Decision

- Four new actions: `move_left`, `move_right`, `move_up`, `move_down`. Each has a WASD key the player can change, plus the arrow key, the gamepad's left stick and its direction pad, which are fixed. The on-screen joystick triggers these actions too.
- One new action, `menu`: Esc and the gamepad's Start button, both fixed.
- The built-in `ui_*` actions are left to menus and never changed.

The user confirmed the keys on 2026-12-29. Accepted with the [spec](../specs/2026-12-29-menu-and-controls.md) on the same day.

## Options considered

### A. Own actions for walking (picked)

- Pros: keys can be changed without touching menus; WASD and arrows both work.
- Cons: the player, the joystick and the checks have to change once.
- Breaks first as load grows: free keys, as more actions need them.
- Standard way? Godot's docs keep menu navigation on `ui_*`. Rule 0001 already does this for gameplay actions.
- Why it wins: changing keys is the point of the menu's Controls page.
- Risk if ignored: a player changes a walking key and can no longer operate the menu.

### B. Keep walking on `ui_*`

- Pros: nothing to change.
- Cons: walking and menus can't be told apart.
- Breaks first as load grows: the first menu used with keys or a gamepad.
- Standard way? No game source found.
- Why it loses: it makes changeable keys unsafe.

## Cost

| Cost | Number | Measured or estimated | How |
|---|---|---|---|
| Frame time | NOT MEASURED (budget NOT SET) | none | the same one input read per physics tick |
| Memory | NOT MEASURED (budget NOT SET) | none | five actions |
| Build size | NOT MEASURED (budget NOT SET) | none | no new files |

## Rules it adds

- Walking reads `move_left`, `move_right`, `move_up` and `move_down`; `ui_*` actions are for menus only (0004).
- Esc, gamepad Start and the arrow keys are fixed: never offer them as a choice for another action (0004).

## Validation

The first menu slice checks that keyboard, gamepad and joystick still walk, and that the arrow keys move the highlight in the menu without walking.

## Depends on / Supersedes

Builds on [0001](0001-jump-input-action.md) and [0003](0003-chat-input-action.md).
