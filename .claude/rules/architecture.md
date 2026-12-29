---
paths:
  - "**/*.{gd,tscn,tres}"
  - "/project.godot"
---

# Architecture rules

One line per rule, each from an Accepted decision record in `docs/adr/`. The record holds the why.

- Gameplay actions get their own named input action; don't use `ui_accept` for gameplay (0001).
- Map objects are tiles in a `TileMapLayer`; an object gets its own scene only when it has behaviour or its own data (0002).
- Gameplay code identifies an object by square and level, never by node (0002).
- Height rules read map data and player state only, never sprites or animations (0002).
- Open chat from unhandled key input, never by polling `Input`, so a menu or text field that uses Enter wins (0003).
- While a text field is being typed in, gameplay ignores all movement and action input (0003).
- Walking reads `move_left`, `move_right`, `move_up` and `move_down`; `ui_*` actions are for menus only (0004).
- Esc, gamepad Start and the arrow keys are fixed: never offer them as a choice for another action (0004).
- Menus confirm with `ui_accept` and go back with `ui_cancel`, gamepad A and B included; keep Enter, keypad Enter, Space and Esc in them, and never offer either to players for changing (0006).
- `Settings` holds only what a player can change in the menu, and never refers to levels, the player or the interface (0005).
- Save numbers and words in the settings file, never Godot objects; check every value read from it (0005).
