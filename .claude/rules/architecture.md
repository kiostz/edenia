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
