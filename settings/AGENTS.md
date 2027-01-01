# settings

What the player can change in the menu, for the whole game, and the file that remembers it. Today: the main key of eight actions, the size and places of the touch controls, and the player's name.

## Files

- `settings.gd`: `GameSettings`, the game's only autoload, named `Settings`. The keys, the touch size and places, the file, and the signal `changed`.
- `test/test_settings.tscn`, `test/test_settings.gd`: automatic checks of changing, swapping, Reset, the input map, the touch size and places, the name, and good and bad files, without a menu. A wrong result prints an error.

## How it works

- Reach it with `@onready var _settings: GameSettings = get_node(^"/root/Settings")`. The bare name `Settings` runs, but the code rules refuse it (`tools/check_rules.gd`). Constants and `can_use()` go through the class.
- `ACTIONS` is the one list of actions that the page, the file and Reset use. `REFUSED` holds the keys with a fixed job.
- At the start it remembers each action's first key in `project.godot` as its main key and start key. So the first key of an action there must be the changeable one.
- `set_key()` changes the input map at once, swaps with an action that had the key, and writes the file. Ask `can_use()` first; any other key changes nothing.
- A changed key goes to the end of its action's list in the input map. Ask `key_of()`; never take "the first key" from the input map.
- A changed key is a copy of the old event. A copy counts for all devices; an event made with `new()` doesn't.
- Keys are stored by their place on the keyboard (Godot's physical key codes). The name to show belongs to the page.
- `set_touch_size()` takes whole percent, from `LEAST_TOUCH_SIZE` to `MOST_TOUCH_SIZE`, and ignores any other. It writes the file at once, or, while a slider is being dragged, only when `save()` is called.
- `touch_place()` is the middle of a control: whole pixels from the left edge, or from the right edge if `x` is below 0, and from the bottom. `Vector2i.ZERO` means not moved. `set_touch_place()` writes at once and ignores an unknown control or an impossible place. What a control is belongs to `TouchControls`.
- `player_name()` is what others see when playing together, empty until chosen. Whoever uses it cleans it. It is written with `uri_encode()`, because the file can't hold a `(`. Reset keeps it.
- `changed` comes once for a change, a Reset or a file that was read. `TouchPage` and `TouchControls` listen to it.
- The file is `user://settings.cfg`: a version, one whole number per action, one for the touch size, two for each touch control that was moved, and the name. It is written whole, never at the start.
- A file that is missing, damaged, of another version, or holds a `(` gives every start key, the size 100 and no moved control. A size that is missing or out of range is 100 too, and a place with a wrong or missing number counts as not moved; everything beside it still counts. Godot's file format can make objects from text such as `Object(...)`.
- If it can't be written, the choices work until the game closes, and a warning is printed.
- A check that presses game keys calls `use_file("user://test_settings.cfg")` first and deletes that file, before and after. Otherwise it depends on the keys of whoever runs it, or overwrites them.

## Used by other features

- `ControlsPage` of [ui](../ui/AGENTS.md) shows and changes the keys, and `TouchPage` the size.
- `TouchControls` of [world](../world/AGENTS.md) sizes and places the joystick and jump button with it, and keeps the places the player drags them to.
- [npc](../npc/AGENTS.md) puts the player's keys in what NPCs know and on the Talk button.
- `world/level_hud.gd` puts the name on the menu's Play together page and keeps a new one.
- [player](../player/AGENTS.md), [chat](../chat/AGENTS.md) and [inventory](../inventory/AGENTS.md) read the same input actions as before and don't know about it.

## Decisions

- Own file and one autoload, apart from any game save ([0005](../docs/adr/0005-settings-file-and-autoload.md)). Cost if wrong: move thirteen numbers. (2026-12-29)
- A key that is already used swaps, so no action is ever without a key. Cost if wrong: one rule. (2026-12-29)
- Refused: Esc, the arrow keys, keypad Enter, the Windows or Command key, the key that shows collision outlines, and 1 to 7, which pick a hotbar slot ([0011](../docs/adr/0011-bag-and-hotbar-keys.md)). Cost if wrong: one list. (2026-12-29)
- Keys are kept by their place, so WASD stays in one spot on every keyboard. Cost if wrong: a new file version. (2026-12-29)
- Default: Reset puts back everything held here, the touch size and places too, from either page. Cost if wrong: a second function. (2026-12-29)
- Default: the size is kept as a whole percentage, so other steps or limits later don't change what an old file means. Changes are remembered without a Save button. Cost if wrong: a new file version. (2026-12-29)
- A touch control's place is its distance to the nearest side edge and to the bottom. The thumb's reach stays the same on another screen. Cost if wrong: a new meaning for four saved numbers. (2026-12-29)
- Default: a value in the file that can't be used gets its start key, or, if that one is taken, the start key of the action that took it. A later action then doesn't wipe the player's keys. Cost if wrong: one function. (2026-12-29)
- Default: the name is a new value in the same file version, and Reset keeps it. Cost if wrong: one line. (2027-01-02)
- Default: a file with another version, or with a `(`, counts as damaged, and stays as it is until the player changes something. Cost if wrong: players choose their keys again. (2026-12-29)

## Scaling

Up to thirteen numbers and a name in one small file, written only when the player changes something. Nothing runs per frame. The page is what runs out of room first ([ui](../ui/AGENTS.md)).

## More

- [0004](../docs/adr/0004-movement-and-menu-actions.md)
- [0005](../docs/adr/0005-settings-file-and-autoload.md)
- [0011](../docs/adr/0011-bag-and-hotbar-keys.md)
