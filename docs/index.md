# docs

How a feature works now is on its own page, `<feature>/AGENTS.md`, not here. This folder holds only what every teammate needs to know about the code. Plans, specs, task files and mockups stay out of the repo: each developer keeps their own. One line per file or folder here.

- `architecture.md` — the whole game on one page: layers, who owns which data, how features talk, and which decisions are still missing.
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
- `adr/0011-bag-and-hotbar-keys.md` — Tab opens the bag, 1 to 7 pick a hotbar slot.
- `adr/0012-game-save.md` — map and all bags are saved together in one binary file.
- `adr/0013-player-hosted-multiplayer.md` — a player's PC hosts, over direct WebRTC links.
- `adr/0014-session-autoload.md` — one autoload holds the connection.
- `.gdignore` — keeps Godot from scanning this folder.
