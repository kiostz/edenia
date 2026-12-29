# 0001: Add a `jump` input action

**Status:** Accepted (2026-12-29)
**Date:** 2026-12-29
**Engine version:** 4.8.stable.official.6b1d9928d

## APIs checked

- `InputMap` actions — https://docs.godotengine.org/en/4.8/tutorials/inputs/inputevent.html — an action groups several inputs under one name, can be rebound while the game runs, and can be triggered from code.
- `Input.is_action_just_pressed` — https://docs.godotengine.org/en/4.8/classes/class_input.html — true only on the frame or tick the action was pressed.
- `TouchScreenButton` — https://docs.godotengine.org/en/4.8/classes/class_touchscreenbutton.html — has an `action` property, supports multitouch, and can show on touch screens only. The page does not spell out that `action` presses the named input action; the first task checks it.
- `VirtualJoystick` — https://docs.godotengine.org/en/4.8/classes/class_virtualjoystick.html — drives the four `ui_*` directions. Use next to another button is not described.

## Context

The input map is on the hard-to-undo list in `AGENTS.md`. The game uses only Godot's built-in `ui_*` actions so far. Jumping needs an input on desktop, gamepad and touch. With no decision, jump would borrow a menu action and clash with menus later.

## Decision

Add one action, `jump`: Space, the gamepad's bottom face button, and an on-screen button at the bottom right on touch. The user picked a jump button on 2026-12-29. Accepted with the [spec](../specs/2026-12-29-block-heights-and-jump.md) on the same day.

## Options considered

### A. A `jump` action (picked)

- Pros: the player chooses when; can be rebound without touching menus.
- Cons: one more button on phones.
- Breaks first as load grows: phone screen space, as more actions need buttons.
- Standard way? Named actions are Godot's own way (input docs above). For top-down games, the one studio source found prefers automatic jumping (option C).
- Why it wins: the user asked for a player who can jump, and the test level exists to test jumping at will.
- Risk if ignored: jumping can't be tested on its own.

### B. Reuse the built-in `ui_accept`

- Pros: no new action.
- Cons: the same press would confirm a menu and jump.
- Breaks first as load grows: the first menu or dialogue shown during play.
- Standard way? No game source found.
- Why it loses: separating the two later changes every player's controls.

### C. Jump automatically at an edge

- Pros: no button.
- Cons: accidental hops when walking along low objects.
- Breaks first as load grows: crowded rooms.
- Standard way? Yes for top-down: [CrossCode's developers](https://www.radicalfishgames.com/?p=1168) chose it and point to Zelda.
- Why it loses: it would test when the hop triggers rather than the height rules. It can be added later as a setting.

## Cost

| Cost | Number | Measured or estimated | How |
|---|---|---|---|
| Frame time | NOT MEASURED (budget NOT SET) | none | one input check per physics tick |
| Memory | NOT MEASURED (budget NOT SET) | none | one action and one on-screen button |
| Build size | NOT MEASURED (budget NOT SET) | none | one small button picture |

## Rules it adds

- Gameplay actions get their own named input action; don't use `ui_accept` for gameplay (0001).

## Validation

The first task checks Space, a gamepad, and the touch button while the joystick is held. The touch check needs a real phone.

## Depends on / Supersedes

none
