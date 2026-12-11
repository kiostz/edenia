# 0010: Performance budgets

**Status:** Accepted (2026-12-11)
**Date:** 2026-12-11
**Engine version:** 4.8.beta3.official.c51ff06e8

## APIs checked

Checked in the Godot 4.8 docs on 2026-12-11; these are what the "Measured how" column relies on.

- `Performance.TIME_PROCESS`, `TIME_PHYSICS_PROCESS` — https://docs.godotengine.org/en/4.8/classes/class_performance.html#enum-performance-monitor — time for one frame / one physics frame, in seconds.
- `Performance.MEMORY_STATIC` — https://docs.godotengine.org/en/4.8/classes/class_performance.html#enum-performance-monitor — static memory in bytes; not available in release builds (returns 0), so measured in debug runs.
- `Performance.OBJECT_ORPHAN_NODE_COUNT` — https://docs.godotengine.org/en/4.8/classes/class_performance.html#enum-performance-monitor — debug only; for `perf-check`'s leak check, not a budget.
- No GPU-time monitor in `Performance` (same page).
- `RenderingServer.viewport_set_measure_render_time()` — https://docs.godotengine.org/en/4.8/classes/class_renderingserver.html#class-renderingserver-method-viewport-set-measure-render-time — turns on render timing for one viewport; the getters return 0.0 until it is on.
- `RenderingServer.viewport_get_measured_render_time_gpu()`, `viewport_get_measured_render_time_cpu()` — https://docs.godotengine.org/en/4.8/classes/class_renderingserver.html#class-renderingserver-method-viewport-get-measured-render-time-gpu — last frame's render time in milliseconds, per viewport (sum over the viewports drawn). The CPU figure leaves out `_process` and other subsystems. No renderer limit is stated on these entries; whether they report under GL Compatibility on macOS is for `perf-check` to confirm.
- Command-line flags `--rendering-method`, `--frame-delay`, `--resolution`, `--max-fps`, `--disable-vsync`, `--single-threaded-scene` — https://docs.godotengine.org/en/4.8/tutorials/editor/command_line_tutorial.html — all present; `--single-threaded-scene` works in editor builds only (fine: the Mac low-end run uses the editor binary). Unknown flags are silently ignored, so a misspelled flag changes nothing.

## Context

`AGENTS.md` ranks performance first and size second, and `perf-check` (Task 5) and the reviewer (Task 6) need numbers to measure against; until now the table in `.claude/rules/performance.md` said NOT SET. The game targets desktop and mobile, but no mobile builds or phone runs happen in this phase: code stays mobile-ready (GL Compatibility, touch controls per feature, the Mac low-end run every slice). No game design exists yet, so these are whole-game budgets, not a split per system (no game source was found for splitting a frame between systems).

Measured on 4.8 beta 3 (scratch project, 2026-12-11): headless runs report `TIME_FPS = 1`, `TIME_PROCESS = 0` and no video memory, so **headless gives no frame time**. A windowed V-Sync run gives `TIME_PROCESS ≈ 0.0165` s at 59 fps. With `--disable-vsync` a 120-frame run ends before the FPS monitor's first update (about once a second), so sampling must run for seconds. `MEMORY_STATIC` for an empty scene: ≈ 45 MB headless, 53–58 MB windowed.

## Decision

Ruled by the user, 2026-12-11 (`docs/tasks/02-godot-architecture.md` in the workspace, questions 2–4):

- **Frame time:** desktop 16.6 ms (60 fps); mobile 33.3 ms (30 fps). Until phone builds exist, mobile is checked by the Mac low-end run. For the first phone run, target about 22 ms busy at 30 fps (Unity's ~35% idle headroom against heat).
- **Memory while playing:** ≤ 1.5 GB, desktop and mobile alike.
- **Build size:** none (no mobile build yet).
- **Reference:** Google Play's 4 GB RAM tier. The user's iPhone 17 Pro is the real device for later phone runs; it is high end, so it does not stand in for the 4 GB tier.

## Options considered

### Frame time

#### A. Desktop 60 fps, mobile 30 fps (picked)

- Pros: the common pair; 30 fps on phones leaves room for heat and battery.
- Cons: 30 fps feels less smooth for fast action on phones.
- Breaks first as load grows: on phones, heat. Arm's ADPF demo throttled after ~5 minutes, so a frame that fits at minute 1 can miss at minute 10.
- Standard way? Yes. Epic: games "typically target 30, 60, and 120" fps (dev.epicgames.com/documentation/unreal-engine/introduction-to-performance-profiling-and-configuration-in-unreal-engine). Unity: most mobile games target 30 fps because 60 drains the battery about twice as fast (unity.com/blog/games/optimize-your-mobile-game-performance-tips-on-profiling-memory-and-code-architecture-from). Netmarble lowers fps under heat, with a 30 fps floor (developer.android.com/stories/games/netmarble-got-adpf).
- Why it wins: the targets Epic names, and the mobile choice Unity's engineers give for heat and battery; the measured V-Sync run (≈ 16.5 ms at 59 fps) shows 60 fps is what desktop gives by default.
- Risk if ignored: no number for `perf-check` to measure against, so frame-time regressions go unseen until players feel them.

#### B. 60 fps on both

- Pros: one budget, smoother on phones.
- Cons: 16.6 ms on a 4 GB-tier phone with heat headroom leaves ≈ 11 ms busy (Unity's 65% rule).
- Breaks first as load grows: phone heat and battery, then throttling below 60.
- Standard way? For competitive or fast games only (same Unity source).
- Why it loses: halves the mobile budget for a smoothness the game hasn't shown it needs.

#### C. 30 fps on both

- Pros: the most room per frame.
- Cons: below what desktop players expect.
- Breaks first as load grows: nothing technical; players notice first.
- Standard way? Not on desktop (Epic's list above).
- Why it loses: wastes desktop headroom.

### Memory

#### A. ≤ 1.5 GB on both (picked)

- Pros: under Google Play's 4 GB-tier P90 limit of 2.25 GB for games (support.google.com/googleplay/android-developer/answer/18852573) with room for the OS-level gap between Godot's figure and the OS figure; one number for both platforms.
- Cons: `MEMORY_STATIC` is Godot's static memory only; video memory has its own `RENDER_*_MEM_USED` monitors (same `Performance` page), so the desktop figure can read lower than the OS figure.
- Breaks first as load grows: textures and audio, once content arrives.
- Standard way? Yes: studios set the limit from a named device tier (Riot, Legends of Runeterra: Galaxy J5, 2 GB; Epic, Fall Guys Mobile: 4 GB minimum on Android).
- Why it wins: it stays 750 MB under the 4 GB tier's 2.25 GB limit, the reference the user ruled.
- Risk if ignored: from February 2027, Play's limit affects store visibility on 4 GB phones.

#### B. 2.25 GB (the Play limit itself)

- Pros: the most room.
- Cons: no margin. Play measures anonymous RSS + swap at P90 (developer.android.com/games/optimize/memory-overview), and from February 2027 it affects store visibility. iOS publishes no limit; a jetsam report shows 2,098 MB on a 4 GB iPhone 12 (developer.apple.com/forums/thread/688973).
- Breaks first as load grows: the store warning, or the game being killed on iOS.
- Standard way? No: the limit is a ceiling, not a target.
- Why it loses: one content drop crosses it.

### Build size

#### A. None until a mobile build (picked)

- Pros: no number to defend before anything is exported.
- Cons: size can grow unnoticed until the first export.
- Breaks first as load grows: Play's 200 MB mobile-data warning, then the 500 MB base-module limit (support.google.com/googleplay/android-developer/answer/9859372); App Store's 200 MB over-the-air limit (developer.apple.com/help/app-store-connect/manage-builds/view-builds-and-metadata/).
- Standard way? No game source sets a size budget before a build exists.
- Why it wins: nothing exported exists to measure, and the user ruled no build-size budget yet (2026-12-11).
- Risk if ignored: none now; a late first export may then need size work (Godot's "optimizing for size": stripping, `disable_3d`).

#### B. 200 MB now

- Pros: matches both stores' over-the-air or mobile-data limits.
- Cons: nothing to measure yet; Godot's own export size is ≈ 19 MB standard (a maintainer's forum post, not docs).
- Why it loses: the user ruled no build-size budget yet (2026-12-11).

## Cost

Setting a budget costs no frame time, memory or size; measuring it does, and that is `perf-check`'s concern (Task 5).

| Cost | Number | Measured or estimated | How |
|---|---|---|---|
| Frame time | none (the budget itself) | — | NOT MEASURED until `perf-check` |
| Memory | none | — | NOT MEASURED until `perf-check` |
| Build size | none | — | no budget (no mobile build yet) |

## Rules it adds

None for the rules sheet. The numbers and the "Measured how" column go into the budget table in `.claude/rules/performance.md`, the budgets' only home; this ADR holds the why.

- Frame time is measured in a windowed run, never headless: CPU from the `Performance` time monitors, GPU from `RenderingServer` render time, sampled for ≥ 10 s after load, on desktop and with the Mac low-end flags.
- Memory is the `MEMORY_STATIC` peak in a debug run, and the OS figure (RSS) on the phone run.
- Build size is the size of the exported package, once a mobile build exists.

## Validation

`perf-check` (Task 5) measures each row as the table's "Measured how" column says, on desktop and in the Mac low-end run; the reviewer reports each row as within, over, NOT MEASURED or NOT SET. A real phone run (frame time, memory, heat) closes each spec and checks the 22 ms busy target. Revisit with a superseding ADR when the first mobile build exists (build size) or when a phone run misses a budget.

## Depends on / Supersedes

None. Renderer (GL Compatibility) and physics (Jolt) are set in `project.godot` without an ADR yet; the blueprint's required-ADR list will show them as missing.
