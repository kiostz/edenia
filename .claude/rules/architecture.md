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
- Everything a player uses by standing near it shares `interact`; don't add an action per object type (0007).
- `interact` acts on the nearest thing in range, and the screen shows what that is before it is pressed (0007).
- Only the AI replier may name `LocalAi` (checked by `tools/check_rules.gd`); everything else talks to the replier, and the game must start and play without the add-on or the model (0008, 0009).
- C++ only in `addons/local_ai/`, and only what GDScript can't do: running the model. Cutting, checking and showing text stays in GDScript (0009).
- Never read the player's text or the model's reply as the model's own marks (0009).
- AI text is only ever shown: never run it, never read it as a command or formatting, and never let it change game state (0008).
- One loaded model per level, shared by all its NPCs (0008).
- Never put an API key in the game (0008).
- Keep built libraries, llama.cpp and model files out of git; `addons/local_ai/setup.sh` names their exact versions and fingerprints (0008, 0009).
- Read `bag` and `hotbar_1` to `hotbar_7` from unhandled key input, so menus and text fields get Tab and the numbers first (0011).
- Controls that show during play take no focus, or they would use up Tab (0011).
- The keys 1 to 7 are fixed: never offer them for another action (0011).
