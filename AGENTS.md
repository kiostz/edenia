# edenia: team rules

For everyone working on edenia, people and AI tools alike. Keep this file short; detailed rules live in the files named under "Rule files".

## The game

- Engine: Godot 4.8 stable, GDScript only, except the C++ add-on that runs the AI model ([0009](docs/adr/0009-own-ai-add-on.md)) and, for playing together, Godot's WebRTC add-on and a small JavaScript Worker in `online/worker/` ([0013](docs/adr/0013-player-hosted-multiplayer.md)). Check an API against the 4.8 docs (docs.godotengine.org/en/4.8) before using it.
- Renderer: GL Compatibility on desktop and mobile (`renderer/rendering_method` and its `.mobile` override). 3D physics: Jolt.
- Platforms: desktop and mobile. Every feature settles both desktop and touch controls.

## How we decide

- Costs, in order: 1. performance (frame time on the target devices), 2. size (build size and memory while playing; the project folder doesn't count), 3. maintainability.
- Budgets (frame time, memory, build size): the table in `.claude/rules/performance.md`.
- The whole game on one page (layers, who owns which data, missing decisions): `docs/architecture.md`; a new feature or ADR updates it in the same change.
- Hard to undo, so decided in an ADR (`docs/adr/`) before building: save format, scene and autoload structure, renderer, physics engine, input map.
- Gameplay formulas and state machines get boundary tests.
- Low-end run on a Mac for every slice: `--rendering-method gl_compatibility` (what phones run), `--frame-delay <ms>`, `--single-threaded-scene`, a phone-sized `--resolution`, `--max-fps`; without `--fixed-fps`, which cancels the delay. A run on a real phone (heat included) closes each milestone.

## Folder layout

- Grouped by feature: `<feature>/` holds that feature's scenes, scripts, `Resource` files and tests (for example `player/`, `combat/`, `ui/`). Code moves to a shared folder only once two features need it.
- `<feature>/test/`: that feature's automatic checks and load tests, named `test_<what>.tscn` (`test_load_<what>.tscn` for load tests). People don't open these. Smoke finds them by name and fails one that prints an error or a warning. A check calls `push_error()` for a wrong result and sets `_finished = true` on its root node at the end; smoke stops a load test after 120 frames.
- `testplay_<what>.tscn`, in a feature's folder: a map a person opens to try the game by hand.
- Third-party code and our C++ add-on in `addons/`.
- `tools/`: scripts that check the project (`smoke.gd`, `check_rules.gd`); nothing in the game uses them.
- snake_case for folder and file names; PascalCase for node names and `class_name`.
- `docs/`: only what every teammate needs to know about the code, such as ADRs (`docs/index.md`). No plans, specs, task files or mockups: each developer keeps their own outside the repo. Godot skips it (`.gdignore`).
- `<feature>/AGENTS.md`: the feature's page; read it before changing the feature. It has these headings: Files, How it works, Used by other features, Decisions, Scaling, More (links to its ADRs and related pages; left out when there are none); `player/AGENTS.md` is the example. A change to the feature updates its page in the same commit. `<feature>/CLAUDE.md` holds only `@AGENTS.md`, so Claude Code loads the page when it opens a file there.
- A feature with files in two folders keeps its page in its main one; the other folder's page links to it.
- Version control: commit `.import` and `.uid` files; never commit `.godot/`.

## Commands

`GODOT` = the Godot 4.8 binary (macOS: `/Applications/Godot.app/Contents/MacOS/Godot`; Windows: wherever you unpacked it). Run from the folder that holds `edenia/`, or use `--path .` inside it.

- Check one script (syntax, types, warnings, code rules): `"$GODOT" --headless --path edenia --script res://tools/check_rules.gd -- file res://<path>.gd`. Clean: `check_rules: clean`, exit code 0. Bad: `check_rules: found` and the lines to fix, exit code 1. After making a new `class_name`, import first.
- Import everything (after any hand edit of `.tscn`, `.tres`, `.uid` or `project.godot`): `"$GODOT" --headless --path edenia --import`, then read the output for `ERROR`. The very first import of a fresh clone prints errors about `online/session.gd`, because Godot loads the autoload before it has listed our classes; the second is clean.
- GDScript warnings are errors (`debug/gdscript/warnings/` in `project.godot`; `addons/` excluded): a script with an unused variable doesn't run, in the editor either. Put `_` before a name that is unused on purpose.
- Code rules, every file: `"$GODOT" --headless --path edenia --script res://tools/check_rules.gd -- all`. Clean: `check_rules: clean`, exit code 0. Smoke runs it too.
- Code rules after each edit in Claude Code: the hook in `.claude/settings.json` runs `tools/check_edited.sh`. It uses the `GODOT` environment variable, or the macOS path above when that isn't set; on Windows set it, and have Git Bash. Checked on macOS only so far.
- Smoke (import, load every file, check the code rules, run every `test_*.tscn`, no window): `"$GODOT" --headless --path edenia --script res://tools/smoke.gd`. Clean: the last line starts with `smoke: pass` and the exit code is 0. Bad: `smoke: FAIL`, exit code 1, with everything each test printed above it; no last line is a FAIL too. Checked on macOS and Windows; not on Linux.
- Playing together: `addons/webrtc_native/setup.sh` once; without it the game plays alone. The Worker's own tests: `npm test` in `online/worker/`.
- Exports: not set up yet.

## Rule files

Each loads by file type in Claude Code; other tools and people read them directly.

- `.claude/rules/gdscript.md` (`.gd`): static typing, naming and code order, signals up and calls down, few autoloads, tuning values in `Resource` files, how to search code.
- `.claude/rules/scenes.md` (`.tscn`, `.tres`, `.uid`, `project.godot`): hand-edit rules, UIDs, project settings, re-import afterwards.
- `.claude/rules/architecture.md` (`.gd`, `.tscn`, `.tres`, `project.godot`): one-line rules from the Accepted decision records.
- `.claude/rules/performance.md` (`.gd`): no allocation every frame, `delta`, pooling, the budgets, what review always treats as Critical.

## Working rules

- Open scenes and project settings in the Godot editor when you can; hand-edit only small, exact changes, then run the import command.
- One commit per finished, checked slice.
