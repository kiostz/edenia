---
paths:
  - "**/*.gd"
---

# Performance rules

From Godot 4.8's optimization and idle/physics processing pages. Performance is the first cost (`AGENTS.md`).

## Budgets

Set by the first architecture decision; until then each row says NOT SET. A budget nobody measured says NOT MEASURED, never "pass".

| Budget | Desktop | Mobile | Measured how |
|---|---|---|---|
| Frame time | NOT SET | NOT SET | NOT SET |
| Memory while playing | NOT SET | NOT SET | NOT SET |
| Build size | NOT SET | NOT SET | NOT SET |

## Rules

- Measure before optimizing: the Godot profiler, or `Time.get_ticks_usec()` around the code, run many times. State a change's frame-time cost.
- No allocation every frame: in `_process` and `_physics_process`, no new arrays, dictionaries, strings, nodes, or `load()`. Use `preload`, and keep node references in `@onready` variables.
- Movement and timers multiply by `delta` (seconds since the last call). Physics work goes in `_physics_process` (60 ticks per second by default).
- Reuse objects that spawn often (projectiles, hit effects, audio players): a pool instead of `instantiate()` and `queue_free()` each time. Nodes not in use come out of the tree rather than being hidden.
- Turn off `_process` while a node has nothing to do (`set_process(false)`); use a signal instead of polling.
- No leaks: every `instantiate()` has an owner that frees it; connections to longer-lived objects are disconnected when the node leaves the tree.

## Always Critical in review

- Memory allocated every frame.
- Timing that ignores `delta`.
- Leaked nodes or signal connections.
- Tuning values hard-coded instead of in a `Resource`.
