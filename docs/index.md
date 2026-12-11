# docs

How a feature works now is on its own page, `<feature>/AGENTS.md`, not here. Game docs for edenia: one line per file or folder here. Each folder is made with its first file.

- `specs/` — approved game designs, one file each.
- `adr/` — decision records for hard-to-undo choices (`AGENTS.md` lists them); a feature's ADRs are linked from its page, `<feature>/AGENTS.md`.
- `adr/0001-jump-input-action.md` — jump gets its own input action.
- `adr/0002-map-objects-as-tiles.md` — map objects are tiles with a height.
- `adr/0003-chat-input-action.md` — Enter opens and sends chat, as its own input action.
- `adr/0004-movement-and-menu-actions.md` — walking gets its own input actions; Esc and Start open the menu.
- `adr/0005-settings-file-and-autoload.md` — settings have their own file and one autoload.
- `adr/0006-gamepad-buttons-in-menus.md` — gamepad A confirms and B goes back in menus.
- `adr/0007-interact-input-action.md` — E uses the nearest thing, as its own input action.
- `adr/0008-npc-ai-on-the-device.md` — the NPC's AI model runs on the player's device.
- `adr/0009-own-ai-add-on.md` — our own C++ add-on runs that model, instead of a ready-made plugin.
- `adr/0010-performance-budgets.md` — frame time and memory limits for desktop and mobile.
- `plan.md` — the game's slices in build order.
- `tasks/` — one build task per slice.
- `mockups/` — pictures the user picked from, linked from the ruling they belong to.
- `backlog.md` — wanted game work not in the plan yet, and performance debt.
- `.gdignore` — keeps Godot from scanning this folder.
