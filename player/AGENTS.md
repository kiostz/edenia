# player

The character the player controls: walks in 8 directions and idles facing the last one.

## Files

- `player.tscn`: the player scene (`CharacterBody2D`, sprite, circle collision shape). Other scenes instance this.
- `player.gd`: reads input, moves, picks the animation. `direction_index()` turns an input vector into one of 8 directions.
- `player_tuning.gd` / `player_tuning.tres`: movement values. Change numbers here, never in code.
- `player_frames.tres`, `sprites/`: walk and idle animations.
- `test_walk.tscn`: walled ground with an on-screen joystick. The main scene until the game has a real one.

## How it works

- Input: the built-in `ui_left`, `ui_right`, `ui_up`, `ui_down` actions (arrow keys, gamepad); on touch, the joystick in the scene drives the same actions.
- Speed is always full: the direction snaps to 8 ways and joystick tilt is ignored.
- The art has side, front and back views. Diagonals use the side view; left is the side view mirrored.

## Used by other features

No signals or public methods for others yet.

## Decisions

None ruled yet.

## Scaling

One player, so nothing grows. Frame time on phones: NOT MEASURED.

## More

None yet: no spec, ADR or task file.
