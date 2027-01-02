# Architecture: edenia

**Date:** 2027-01-02 (updated with each new ADR or feature)
**Engine version:** 4.8.stable.official.6b1d9928d
**Spec:** Playing together, and saving the map (2027-01-01)

How the whole game fits together. How one feature works is on its own page, `<feature>/AGENTS.md`. Parts marked *planned* don't exist yet.

## Layers

| Layer | Folders | Holds | May call |
|---|---|---|---|
| Engine | (Godot), `addons/` | nodes, servers, resources; the AI model add-on, the WebRTC add-on | none |
| Shared | `settings/`, `items/` | the player's choices; what items and blocks exist | engine |
| Shared | `save/` | the map's save file; the level hands it what it needs | `items/`, engine |
| Features | `player/`, `inventory/`, `building/`, `npc/`, `chat/`, `ui/` | one feature's scenes, scripts, `Resource` files and tests | shared, engine, and the features its page names |
| Level | `world/` | the map and its rules (`HeightRules`, `MapSquares`), the test levels, and `LevelHud`, which connects the features on screen | all above |
| Features | `online/` | the connection, the messages, other players, and the Worker | shared, engine, `player/`, `inventory/` and `HeightRules` |

`MapSquares` and `HeightRules` are in `world/` and used by `building/`, `inventory/` and `player/`. They hold rules without nodes of their own, so this makes no circle between scenes.

## Data ownership

Each piece of game state has one owner; others read it through the owner's signals or methods. While playing together, every owner marked "host" is the one on the host's PC; that includes the map, the piles and every bag. The other devices hold a copy to show ([0013](adr/0013-player-hosted-multiplayer.md)).

| Data | Owner (feature / node) | Decided by | Saved? | Read by |
|---|---|---|---|---|
| Ground and objects | `world/`, the level's `Ground` and `Objects` layers, changed by `BlockRules` | host | differences only | player, building, inventory |
| Damage to blocks | `building/`, `BlockHits` | host | no | building |
| Items on the ground | `inventory/`, `Piles` | host | yes | building, level |
| Bag, hotbar and locks | `inventory/`, `Inventory` and `Hotbar` in a `Carrier`, one per player | host | yes | bag panel, building |
| Place and height of a player | `player/`, `Player` with `JumpMotion` | that player's device, checked by the host | no | camera, piles, building, NPCs |
| Which items exist | `items/`, `ItemCatalog` | the game's files | no | inventory, building, save |
| Chat messages | `chat/`, `ChatPanel` | host passes them on | no | none |
| A talk with an NPC | `npc/`, `NpcTalk` | that player's device | no | level, chat |
| Who talks with which NPC | `online/`, `TalkTurns` | host | no | level |
| Who is muted | `world/`, `SharedTalk` | each device | no | level, ui |
| Keys, touch controls, the player's name | `settings/`, `Settings` | each device | yes, own file ([0005](adr/0005-settings-file-and-autoload.md)) | ui, player, world |
| Who is here, host or visitor | `online/`, `Session` | host | no | ui, level |
| The save file | `save/`, `GameSave` | host | is the file ([0012](adr/0012-game-save.md)) | level |

## How systems talk

Signals up, calls down (`.claude/rules/gdscript.md`). `LevelHud` connects the features on screen; features don't look each other up. Autoloads, each with why it must be global:

- `Settings`: keys and touch controls apply in every level from the start ([0005](adr/0005-settings-file-and-autoload.md)).
- `Session` ([0014](adr/0014-session-autoload.md)): the connection has to live on while the level changes.

Cross-feature signals:

- `Settings.changed`: settings → `ui/`, `world/`
- `ChatField.message_posted`, `talk_message_posted`: chat → `LevelHud`, then player, panel, `NpcTalk`
- `NpcTalk.reply_changed`, `reply_finished`: npc → `LevelHud`, then bubble and panel
- `Npc.player_came`, `player_left`, `tapped`: npc → `LevelHud`, `TalkButton`
- `Inventory.slot_changed`, `total_changed`: inventory → `BagPanel`, `Hotbar`
- `BagPanel.drop_pressed`, `DropDialog.chosen`: inventory → `LevelHud`, then `SharedMap`
- `MapPress.pressed`, `held`, `released`: building → `LevelHud`, `BlockWork`
- `BlockWork.asked`, `BagPanel.asked`: building and inventory → `SharedMap`
- `BlockRules.square_changed`, `block_hit`, `damage_changed`: building → `BlockWork`, `SharedMap`
- `Piles.changed`, `Inventory.slot_changed`, `Hotbar.changed`: inventory → `SharedMap`
- `SharedMap.changed`, `guest_left`, `map_came`: world → `SavedLevel`; `told` → `LevelHud`
- `SavedLevel.loaded`, `trouble_changed`: world → `LevelHud`
- `SharedTalk.heard`, `turn_given`, `turn_lost`, `turn_changed`: what others say and whose turn it is → `LevelHud`, then bubbles, panel, `TalkButton`
- `TopBar.menu_pressed`, `chat_pressed`, `moved`: ui → `LevelHud`
- `PlayTogetherPage.host_chosen`, `join_chosen`, `leave_chosen`, `mute_chosen`: ui → `LevelHud`, then `Session`, `SharedTalk`
- `Session.entered`, `left`, `failed`, `players_changed`: online → `LevelHud`, `OtherPlayers`

A change to the map or a bag, alone or together:

```
press -> PlayerAsk -> SharedMap -> host's rules -> owner changes -> screen, save, visitors
```

Alone, this device is the host, and the ask is a plain call. From a visitor it goes through `Changes` of `online/`, and the answer comes back the same way.

## Required ADRs

Every item of `AGENTS.md`'s hard-to-undo list, plus what multiplayer adds.

| Choice | ADR | Needed before |
|---|---|---|
| Save format, settings | [0005](adr/0005-settings-file-and-autoload.md) | done |
| Save format, map and bags | [0012](adr/0012-game-save.md) | done |
| Scene structure: map objects | [0002](adr/0002-map-objects-as-tiles.md) | done |
| Autoload structure | [0005](adr/0005-settings-file-and-autoload.md), [0014](adr/0014-session-autoload.md) | playing together |
| Who hosts, and how devices connect | [0013](adr/0013-player-hosted-multiplayer.md) | playing together |
| Renderer | missing; GL Compatibility is set in `AGENTS.md` and `project.godot` | a change of renderer |
| Physics engine | missing; Jolt is set for 3D, and the game uses 2D physics only | the first 3D physics |
| Input map | [0001](adr/0001-jump-input-action.md), [0003](adr/0003-chat-input-action.md), [0004](adr/0004-movement-and-menu-actions.md), [0006](adr/0006-gamepad-buttons-in-menus.md), [0007](adr/0007-interact-input-action.md), [0011](adr/0011-bag-and-hotbar-keys.md) | done |
| AI model on the device, and its add-on | [0008](adr/0008-npc-ai-on-the-device.md), [0009](adr/0009-own-ai-add-on.md) | done |

## Budgets

Linked, not copied: the table in `.claude/rules/performance.md`. Systems expected to cost the most frame time or memory:

- The AI model: about 1 GB, the largest part of the memory budget. Measured on the PC only.
- Many map squares changed in one frame. Measured in `building/test/test_load_blocks.tscn`; a loaded or received map is spread over frames.
- 16 players on one map: little frame time; the host's upload grows with the square of the players. Measured in `online/test/test_load_players.tscn` and, with building, `world/test/test_load_together.tscn`, with talking, `world/test/test_load_talk.tscn`, at 16 and 64.

## Open questions

none
