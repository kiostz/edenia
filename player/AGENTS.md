# player

The character the player controls: walks in 8 directions, jumps, stands on low objects, and shows chat messages in a bubble.

## Files

- `player.tscn`: the player scene (`CharacterBody2D`, its look, circle collision shape, surface and body checks, speech bubble). Other scenes instance this.
- `player_look.tscn`, `player_look.gd`: `PlayerLook`, shadow, sprite and name: raises the drawing and picks the animation. Other players use it too.
- `player.gd`: reads input, moves, switches what blocks, and tells its look. `direction_index()` turns an input vector into one of 8 directions.
- `jump_motion.gd`: `JumpMotion`, the feet height and the states GROUND, STANDING (on an object) and AIR. No nodes, input or drawing, so a server can run it.
- `player_stance.gd`: `PlayerStance`, where a player stands, how high and facing where, for the rules: taken from this device's `Player`, or from the last good step of a visitor.
- `player_tuning.gd` / `player_tuning.tres`: movement and jump values. Change numbers here, never in code.
- `player_frames.tres`, `sprites/`: walk, idle and jump animations. `shadow.png` and `jump_button.png` are placeholders.
- `testplay_walk.tscn`: walled ground with an on-screen joystick.

## How it works

- Move: the `move_left`, `move_right`, `move_up`, `move_down` actions (arrow keys, four keys the player can change, WASD at the start, gamepad stick and direction pad); on touch, the joystick in the scene drives the same actions.
- Jump: the `jump` action (a key the player can change, Space at the start; bottom face button; on touch, a button in `world/level_hud.tscn`). A press in the air is ignored, and holding gives one jump.
- Changed keys come from [settings](../settings/AGENTS.md), which changes the input map. The player only reads the actions.
- Speed is always full, in the air too: the direction snaps to 8 ways and joystick tilt is ignored.
- The body stays at its ground position. A jump only raises the drawing and stops low objects from blocking once the feet are above them. The shadow stays on the surface below.
- `set_controls_enabled(false)` makes the player ignore all input while the chat field (also in a talk with an NPC), the menu or the drop dialog is open. `tick()` keeps running, so a jump in the air finishes. A jump press read in the tick the controls come back, or the next one, is ignored: Space and gamepad A also press the menu's buttons.
- `say()` shows a text in the bubble over the head. The bubble rises with the drawing, not with the body. `set_bubble_top_margin()` keeps it below the closed top bar.
- `show_name()` shows a name over the head, only while playing together. `put_at()` puts the player somewhere else at once.
- `tick()` runs one physics step with the input given to it. Keep its order: surface and body checks, jump maths, blocking, move, drawing. It is what keeps the player from ending up inside an object.
- Standing needs the drawn feet over the object, not just the body circle, which reaches 20 pixels further up the screen. In that gap the player slides off the front, and the object blocks again once the body is clear.
- `jump_height` must stay above the tallest height in `HeightRules.CLIMBABLE`, or that object can't be jumped onto. A check covers it.
- The art has side, front and back views. Diagonals use the side view; left is the side view mirrored. The jump animation stretches to `jump_time`; falling off an object holds its fifth frame.
- The scene has no camera; the level adds one ([world](../world/AGENTS.md)).

## Used by other features

- `world/test/test_height_rules.gd` and `world/test/test_level_rules.gd` drive the player through `tick()` and `motion`.
- `world/level_hud.gd` calls `say()`, `set_controls_enabled()` and `set_bubble_top_margin()`; `chat/test/test_chat.gd` checks them.
- [npc](../npc/AGENTS.md) uses the player's pictures, and notices bodies that are a `Player`.
- [inventory](../inventory/AGENTS.md) asks where the feet are, how high, and which square the player faces (`feet()`, `feet_radius()`, `feet_height()`, `is_in_air()`, `front()`).
- [online](../online/AGENTS.md) draws other players with `PlayerLook`, sends `feet_height()`, `surface_height()`, `direction()` and `is_moving()`, and puts the player back with `put_at()`. Its `StepCheck` follows the rules of `tick()`.
- The player holds the `SpeechBubble` of [chat](../chat/AGENTS.md).
- The player uses `HeightRules` and the physics layers of [world](../world/AGENTS.md).

## Decisions

- Jump is a button, with its own input action ([0001](../docs/adr/0001-jump-input-action.md)). Cost if wrong: an unused action. (2026-12-29)
- A jump is half a square high. Stool, table and bench can be climbed; signs can't. Cost if wrong: one number, and which props can be climbed. (2026-12-29)
- Walking has its own input actions, apart from the menu's ([0004](../docs/adr/0004-movement-and-menu-actions.md)), so changing keys can't break menus. Cost if wrong: five unused actions. (2026-12-29)
- Default: a jump press doesn't count for two ticks (1/30 second) after the controls come back. Cost if wrong: one number. (2026-12-29)

## Scaling

One player; others are only drawn ([online](../online/AGENTS.md)), so nothing grows here. The checks run only off the ground, on a jump press or while sliding off, and reuse their nodes. One tick on the desktop PC: about 3 microseconds on the ground, 7 in the air (script and physics, no drawing). Frame time on phones: NOT MEASURED.
