---
paths:
  - "**/*.gd"
---

# Performance rules

From Godot 4.8's optimization and idle/physics processing pages. Performance is the first cost (`AGENTS.md`).

## Budgets

Set by [ADR 0010](../../docs/adr/0010-performance-budgets.md), which holds the why; this table is the numbers' only home, changed only by an ADR that supersedes it. Reference device: Google Play's 4 GB RAM tier. No mobile builds yet: mobile is checked by the Mac low-end run (`AGENTS.md`) until phone builds exist.

Every row is NOT MEASURED until `perf-check` exists (and, for build size, a mobile export). A budget nobody measured says NOT MEASURED, never "pass".

| Budget | Desktop | Mobile | Measured how |
|---|---|---|---|
| Frame time | 16.6 ms (60 fps) | 33.3 ms (30 fps) | A windowed run, never headless: CPU from the `Performance` time monitors, GPU from `RenderingServer` render time, sampled for ≥ 10 s after load; desktop, and the Mac low-end flags for mobile |
| Memory while playing | ≤ 1.5 GB | ≤ 1.5 GB | `MEMORY_STATIC` peak in a debug run; the OS figure (RSS) on the phone run |
| Build size | none (no mobile build yet) | none (no mobile build yet) | Size of the exported package |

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
