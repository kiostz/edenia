# 0006: Add gamepad buttons to Godot's menu actions

**Status:** Accepted (2026-12-29)
**Date:** 2026-12-29
**Engine version:** 4.8.stable.official.6b1d9928d

## APIs checked

- `ui_*` actions — https://docs.godotengine.org/en/4.8/tutorials/ui/gui_navigation.html — Godot's menus react to them; they are in the project's input map and can be modified; not for gameplay.
- Input map of the installed engine, printed with `InputMap.action_get_events()` (https://docs.godotengine.org/en/4.8/classes/class_inputmap.html): `ui_accept` holds Enter, keypad Enter and Space; `ui_cancel` holds Esc. Neither has a gamepad button. The four directions do have the direction pad and left stick.
- `BaseButton.action_mode` — https://docs.godotengine.org/en/4.8/classes/class_basebutton.html — by default a button counts as clicked when the press is released.

## Context

The input map is on the hard-to-undo list in `AGENTS.md`. The menu spec asks for a menu that works with a gamepad. Tested in Godot 4.8: a gamepad moves the highlight, but no button presses the highlighted item. [0004](0004-movement-and-menu-actions.md) says the built-in `ui_*` actions are never changed. Its reason was that players changing their keys must not break the menus.

## Decision

`ui_accept` also gets the gamepad's bottom button (Xbox A), and `ui_cancel` its right button (Xbox B), for all gamepads. Their keyboard keys stay. Players can't change either action. This replaces only the line in 0004 that says the `ui_*` actions are never changed; the rest of 0004 stands. The user picked this on 2026-12-29.

## Options considered

### A. Add the buttons to Godot's actions (picked)

- Pros: no code; works in every later menu.
- Cons: the project keeps its own copy of these two actions.
- Breaks first as load grows: a Godot update that changes the defaults has to be compared by hand.
- Standard way? Yes: Godot's docs (above) say these actions can be modified. [Microsoft](https://learn.microsoft.com/en-us/windows/apps/develop/input/gamepad-and-remote-interactions) maps Enter and Space to A, and Esc to B. [Unity](https://docs.unity3d.com/Packages/com.unity.inputsystem@1.9/manual/UISupport.html) has separate submit and cancel actions for menus. No studio source found.
- Why it wins: it worked in a throwaway copy of the menu, without extra code.
- Risk if ignored: a gamepad opens a menu in which nothing can be chosen.

### B. An own confirm action

- Pros: 0004 stays whole.
- Cons: code that presses the highlighted control, which Godot already has.
- Breaks first as load grows: every new kind of control, such as sliders and lists.
- Standard way? No game source found.
- Why it loses: more code for the same result.

### C. No gamepad confirm for now

- Pros: nothing to do.
- Cons: Quit can't be reached; it breaks the spec.
- Breaks first as load grows: the Controls page of task 06.
- Standard way? No game source found.
- Why it loses: the spec asks for a menu that works with a gamepad.

## Cost

| Cost | Number | Measured or estimated | How |
|---|---|---|---|
| Frame time | NOT MEASURED (budget NOT SET) | none | runs only when a button is pressed |
| Memory | NOT MEASURED (budget NOT SET) | none | two more events |
| Build size | NOT MEASURED (budget NOT SET) | none | no new files |

## Rules it adds

- Menus confirm with `ui_accept` and go back with `ui_cancel`, gamepad A and B included; keep Enter, keypad Enter, Space and Esc in them, and never offer either to players for changing (0006).

## Validation

Task 05 checks that A presses the highlighted button, B closes the menu, the keyboard keys still work, and that confirming doesn't make the player jump, since A and Space are also `jump`.

## Depends on / Supersedes

Builds on [0001](0001-jump-input-action.md). Supersedes one line of [0004](0004-movement-and-menu-actions.md): "never changed".
