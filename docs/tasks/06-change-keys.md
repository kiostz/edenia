# Task 06: the player changes keys on the Controls page, and the game remembers them

**State:** done
**Date:** 2026-12-29
**Size:** slice 2 of [Menu and controls](../specs/2026-12-29-menu-and-controls.md)
**Read first:** `AGENTS.md`; `.claude/rules/` (`gdscript.md`, `scenes.md`, `performance.md`, `architecture.md`); the spec above (The menu, Changing keys, How the parts connect); [ADR 0004](../adr/0004-movement-and-menu-actions.md), [0005](../adr/0005-settings-file-and-autoload.md), [0006](../adr/0006-gamepad-buttons-in-menus.md); the pages `ui/AGENTS.md`, `chat/AGENTS.md`, `player/AGENTS.md`, `world/AGENTS.md`; `ui/game_menu.gd` and `.tscn`, `ui/test/test_game_menu.gd`, `chat/chat_field.gd`, `world/level_hud.gd`, `world/collision_outline.gd`, `project.godot`

## Behaviour

"Pixels" means game pixels in the 1152 by 648 base window. A "key box" is the button that shows an action's key. The "main key" is the one key per action that can be changed.

The page:

1. On a computer the menu shows **Resume**, **Controls** and **Quit**. On a phone Controls stays hidden until task 07, because it would show nothing yet.
2. Controls replaces the menu's three buttons with the Controls page, in the same window: a title, six rows, a line of text, and **Reset** and **Back** side by side.
3. The rows, in this order: Walk up, Walk left, Walk down, Walk right, Jump, Chat. At the start their keys are W, A, S, D, Space and Enter.
4. Back, Esc, Start, the gamepad's right button (B) and a phone's back notification go back to the menu's first page. From there they close the menu, as before.
5. A press outside the window closes the whole menu. The next time, it opens on the first page.
6. Reached by key or gamepad, the first key box is highlighted, and going back highlights Controls. Reached by mouse or finger nothing is highlighted, also after a key box was clicked; the first Up, Down or Tab then highlights the first key box.

Changing a key:

7. Choosing a key box makes it wait: it turns white and shows `…`, and the line says `Press the new key for Jump.` The next key pressed becomes the main key, at once.
8. The box lights up and the line says `Jump is now J.` The light and the line stay until the next thing the player does on the page.
9. A key that is already used swaps. Both boxes light up, and the line says `Walk up is now Space. Jump is now W.`
10. Choosing the key it already has changes nothing: `Jump stays Space.`
11. These keys are refused. The line says why, nothing changes, and the box keeps waiting:

| Key | Line |
|---|---|
| arrow keys | `The arrow keys always walk. Press another key.` |
| keypad Enter | `Keypad Enter always opens chat. Press another key.` |
| Windows or Command key | `That key belongs to the computer. Press another key.` |
| the key left of 1, which shows collision outlines | `That key is used for testing. Press another key.` |
| a key Godot doesn't know | `The game doesn't know that key. Press another key.` |

12. Esc stops the waiting and changes nothing: `Nothing changed. Esc always opens the menu.` Start and B stop it too: `Nothing changed.`
13. A press elsewhere also stops the waiting, when it is let go, and does nothing else: outside the window, on Back, on Reset, or on the waiting box itself. One exception: on another key box, that one waits instead.
14. While a box waits, other gamepad buttons, the stick and key repeats do nothing.
15. **Reset** puts every setting back at once, without asking. Today that is the six keys; task 07 adds the touch settings to the same call. The line says `All keys are back to the start.`

What always works, whatever the main keys are:

16. The arrow keys, the gamepad and the touch controls walk; the gamepad's bottom button and the touch button jump; keypad Enter and the chat button open chat. In the menu the arrow keys, Tab, Enter, keypad Enter, Space and Esc keep their jobs, also when one of them is a main key.
17. If chat has a letter key, that letter doesn't end up in the text field when it opens the field. Typed later, it does. Enter always sends.

Names and memory:

18. Keys are kept by their place on the keyboard and shown with the letter printed there: on a French keyboard, W shows as Z. Signs show as signs (`;`, not "Semicolon"), keypad keys as `Keypad 8`. The names are looked up each time the page opens.
19. A change works at once, also in the running game behind the menu, and is still there after a restart.
20. With a missing, damaged or impossible settings file the game starts normally. See Settings file.

Edges:

- A captured key that is still held: its repeats and its release do nothing on the page. Tab doesn't move the highlight.
- A walking key held while it is changed: the player stands still behind the menu anyway. The old key does nothing when let go.
- A new key still held when the menu closes: a walking key walks. A jump key jumps once, but only if the menu closes before the key repeats, within about half a second. Accepted: rare and harmless.
- Left and right Shift, Ctrl and Alt count as one key each.
- The menu closes while a box waits: the waiting stops, nothing changes.
- The settings can't be written (full or read-only disk): the keys work until the game closes, and a warning is printed.
- Window size changes: the page stays in the middle. Scene change: the game has none yet; the keys belong to the whole game. Pause: none, on purpose (spec).

## Controls

| | Keyboard and mouse | Gamepad | Touch |
|---|---|---|---|
| Open the page | Controls, by click or Enter | Controls, A | none: phones don't show it until task 07 |
| Choose a key box | click, or arrow keys and Enter | stick or direction pad, A | tap, on a computer with a touch screen |
| Give the new key | any key that isn't refused | needs a keyboard | needs a keyboard |
| Stop waiting | Esc, click elsewhere | Start, B | tap elsewhere |
| Go back | Esc, Back | Start, B, Back | Back |

No new input action. The main keys of `move_up`, `move_left`, `move_down`, `move_right`, `jump` and `chat` change while the game runs, as ADR 0004 and 0005 decided. `project.godot` keeps the start keys.

## Art, sound and saving

- Window, buttons and highlight as in the menu. The page is 560 pixels wide. Key boxes 200 by 48, Reset and Back 272 by 64. Title size 24, row names and line size 20, key names 24, in Godot's built-in font.
- A waiting box: white, text `#2C2C2C`. A changed box: `#EAF3DE`, text `#173404`.
- Sound: none.
- Saved: the six keys, in `user://settings.cfg` ([ADR 0005](../adr/0005-settings-file-and-autoload.md)).

## Not in this task

- Touch size and side, the Controls button on phones, and touch values in Reset: task 07.
- Changing gamepad buttons, the Esc key or the menu's own keys (spec, ADR 0006).
- Resetting one key, and undoing a Reset.
- A menu in `player/testplay_walk.tscn`. It has none; changed keys do work there, because the autoload runs in every scene.
- A scrolling page: from 7 actions on, see Scaling.

## How others do it

- [Godot's input mapping demo](https://github.com/godotengine/godot-demo-projects/tree/master/gui/input_mapping) (engine maker): a toggle button waits for the next key; an autoload remembers each action's first event as its start key, reads a file in `user://` when the game starts and ignores actions it doesn't know. We do the same. It doesn't check for a key used twice, has no reset, and its file may hold Godot objects; ours differs in all three.
- [Unity, rebinding while the game runs](https://docs.unity.com/en-us/com.unity.inputsystem/7.1.0/manual/rebind-action-runtime) (engine maker): the captured key must not also trigger other things; Esc cancels by default; stop waiting when the page closes. We take all three.
- [Unity forum](https://discussions.unity.com/t/ui-buttons-are-triggered-multiple-times-when-rebinding-controls/1547237) (forum, no answer given): the button that starts the waiting fired several times when the same gamepad was used. Our checks cover it: A while waiting does nothing.
- [Godot, InputEventKey](https://docs.godotengine.org/en/4.8/classes/class_inputeventkey.html) (docs): `physical_keycode` is for keys chosen by their place, the key label is for what a player reads. We take both.
- [Microsoft's Xbox guidelines](https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/107) and [Game Accessibility Guidelines](https://gameaccessibilityguidelines.com/allow-controls-to-be-remapped-reconfigured/): every control can be changed, and the page itself works with every kind of input.
- Not found: a game source on swapping, on what Reset covers, or on a settings file that lacks a new action.

## Decisions

Ruled in the spec, with their costs there: a used key swaps; Esc, Start or a press elsewhere stops the waiting; the refused keys; keys by place, shown as printed; Enter always sends; Reset puts everything back at once; computers show keys, phones show touch settings; own file and one autoload.

- Ruled: the page as in the [mockup](../mockups/2026-12-29-controls-page.html), with Reset and Back side by side under the rows — approved with this plan, defaults below included — a new layout with the same buttons (2026-12-29)
- Default: Reset resets everything `Settings` holds. Until task 07 that is the keys. No button or text changes when touch settings join.
- Default: a refused key keeps the box waiting, so the player can press another at once.
- Default: a press elsewhere only stops the waiting; on another key box it moves the waiting there.
- Default: B goes back one page, like Esc. In task 05 it closed the menu, which had only one page.
- Default: a value in the file that can't be used gets its start key. If another action already has that key, it gets the start key of that action instead, as if the two had been swapped. So no key is ever on two actions, and an action added by a later update doesn't wipe the player's keys.
- Default: a file with another version number counts as damaged. The file on disk stays as it is until the player changes something.
- Default: a file with a `(` in it counts as damaged. Godot's file format can create objects from text such as `Object(…)`, which ADR 0005 forbids; our own file never holds a bracket of that kind.

## Build

### Files

| File | Job |
|---|---|
| `settings/settings.gd` | new `GameSettings`, the autoload `Settings`: the keys, the file, `changed` |
| `project.godot` | autoload `Settings` = `res://settings/settings.gd`, enabled |
| `ui/controls_page.tscn`, `.gd` | new `ControlsPage`: rows, waiting, texts, Reset, Back |
| `ui/game_menu.tscn`, `.gd` | gets the Controls button and the page |
| `settings/test/test_settings.tscn`, `.gd` | new checks of keys and file, without a menu |
| `ui/test/test_controls_page.tscn`, `.gd` | new checks of the page on `world/testplay_small_map.tscn` |
| `ui/test/test_game_menu.gd`, `ui/test/test_top_bar.gd`, `chat/test/test_chat.gd` | use a test settings file; the menu check also expects the third button |
| `settings/AGENTS.md`, `settings/CLAUDE.md` | new feature page, and its one line `@AGENTS.md` |
| `ui/AGENTS.md`, `chat/AGENTS.md`, `player/AGENTS.md`, `world/AGENTS.md` | updated to match |
| `.claude/rules/gdscript.md` | under Few autoloads, one line: reach an autoload through a typed reference, not its bare name, or the parse check fails (see below) |

Make scenes and the autoload inside the editor, or with a temporary editor plugin in a copy of the project (`--headless --editor`), and copy the files back. A `--headless --script` run that saves a resource drops its `uid`.

### Reaching the autoload

The script has `class_name GameSettings`; the autoload's node is called `Settings`. They can't have the same name: Godot then refuses the script.

Never write the bare name `Settings` in a script. The game runs, but `--check-only`, which `AGENTS.md` and `smoke` use, doesn't know autoloads: it fails with `Identifier not found: Settings`, also for every script that uses that script. Instead, once per node that needs it:

`@onready var _settings: GameSettings = get_node(^"/root/Settings")`

Constants and static functions go through the class: `GameSettings.ACTIONS`. This is the one absolute node path that is fine, because an autoload always sits there.

### GameSettings

`extends Node`. It never refers to the menu, a level or the player, and holds no texts for the screen.

- `signal changed`: sent after every change, also after reading a file.
- `ACTIONS: Array[StringName]`: the six actions, in the order of the rows. The one list that the page, the file and Reset use.
- `REFUSED: Array[Key]`: Esc, the four arrows, `KEY_KP_ENTER`, `KEY_META`, `KEY_QUOTELEFT`. The outline key is refused in every build, so a file means the same everywhere.
- `_ready()`: for each action, remembers the first `InputEventKey` in the input map as its main key and as its start key. In `project.godot` the main key is the first one of all six (checked). Then reads the file.
- `use_file(path: String)`: reads this file instead and applies it; writes go there from then on. The start uses it with `user://settings.cfg`, the checks with their own file.
- `key_of(action) -> Key`: the main key, as a physical key code.
- `static can_use(key) -> bool`: a real key that isn't refused.
- `set_key(action, key) -> StringName`: gives the key, swaps if another action had it, applies, writes the file. Returns that other action, or `&""`. The caller asks `can_use()` first; an unusable key changes nothing.
- `reset()`: every start key, applied and written.

Applying a key: duplicate the action's own event, set `physical_keycode`, take the old event out with `InputMap.action_erase_event()`, add the new one, and remember it. A duplicate keeps device -1, all devices; an event made with `new()` gets device 16. The new event goes to the end of the action's list, so after a change "the first key" is an arrow key: only ever use the remembered event. Skip actions whose key doesn't change.

A real key: above 0, below `KEY_UNKNOWN`, not `KEY_SPECIAL` itself, not between `KEY_ASCIITILDE` and `KEY_SPECIAL` except `KEY_YEN` and `KEY_SECTION`, and `OS.find_keycode_from_string(OS.get_keycode_string(key)) == key`. That last test throws out small letters, key combinations and gaps.

### Settings file

```
[file]
version=1

[keys]
move_up=87
move_left=65
move_down=83
move_right=68
jump=32
chat=4194309
```

Whole numbers: Godot's physical key codes. Written whole at every change, and never at the start.

Reading, in this order:

1. No file, a `(` in the text, a parse error, or a version that isn't the whole number 1 → every start key. After a parse error `ConfigFile` still holds the lines before it, so clear it.
2. For each action in the order of `ACTIONS`: a whole number that `can_use()` accepts and no earlier action has → keep it.
3. For each action still without a key: take its start key; while some action has that key, take that action's start key instead. This always ends, because every action's key and start key differ from the others'.
4. Unknown names in the file are ignored.

Give `get_value()` a default other than `null`, or it prints an error for a missing value.

### ControlsPage

```
ControlsPage (VBoxContainer, 560 wide, 16 between, hidden at the start)
  Title (Label "Controls")
  Rows (VBoxContainer, 8 between; the rows are made once in _ready() from ACTIONS)
    HBoxContainer: Label (fills the row), Button (200 by 48)
  Message (Label, 56 high, two lines, wraps at words)
  Buttons (HBoxContainer, 16 between): Reset, Back (64 high, share the width)
  Catcher (Control, top_level, full screen, mouse filter STOP, hidden)
```

- Signal `back_chosen`. Calls: `open_page(highlight)`, `close_page()`, `is_waiting()`, `stop_waiting()`, `first() -> Control`.
- `_waiting: StringName` is the one thing that says whether a box waits, and which. `set_process_input()` is on only while one waits or a captured key is still down.
- A box starts waiting from `Button.pressed`, which comes on release, for keys and gamepad too.
- `_input()` while waiting: every key, gamepad button and stick event is marked as handled. `menu` or `ui_cancel` pressed → stop. A new key press (not a repeat) → `physical_keycode` is refused or taken. It runs before the interface sees the event, so Enter, Space, Tab and the arrows don't reach the buttons.
- After taking a key, its repeats and its release are still marked as handled, until the release.
- `Catcher` covers the screen while a box waits, so the press and its release both land on it and nothing below reacts. It acts when the left button or a finger is let go; ignore events with device `DEVICE_ID_EMULATION`, as `GameMenu` does. Over another key box, that one waits next.
- Highlight: clicking a button gives it hidden focus, and Enter would then press something that isn't shown as chosen. After a click on a key box or Reset: `if not button.has_focus(true): button.release_focus()`.
- Names: `NAMES` maps each action to its text (`Walk up`, …). `key_name(key)`: keypad keys (`KEY_KP_MULTIPLY` to `KEY_KP_9`) use `OS.get_keycode_string()` with `Kp` written as `Keypad`. Others go through `DisplayServer.keyboard_get_label_from_physical()`; above Space and below `KEY_SPECIAL` it is the sign itself (`String.chr()`), else `OS.get_keycode_string()`.
- Headless that `DisplayServer` call prints an error, which fails `smoke`. Skip it when `DisplayServer.get_name()` is `headless`; the key code is then used as it is.

### GameMenu

- `Rows` gets `Controls` between Resume and Quit, 336 by 80 like them, visible with `OS.has_feature("pc")`. `ControlsPage` is a second child of `Window`; only one of the two is visible.
- `Controls.pressed` → hides `Rows`, `open_page(highlight)`. `back_chosen` → `go_back()`.
- `highlight` = the focused control shows its focus: `focus_owner != null and focus_owner.has_focus(true)`. Read it before hiding anything, because hiding drops the focus.
- `go_back()`: a box waits → `stop_waiting()`; the page is open → the first page, with Controls highlighted if something was; open → `close()`; else `open(true)`.
- `ui_cancel` calls `go_back()` instead of `close()`. `menu` stays tested first.
- The first step with nothing focused goes to `first()` on the page, else to Resume.
- `open()` always shows the first page. `close()` calls `close_page()`, which stops the waiting and forgets a captured key.
- Still no `_process`. Enter on the new buttons doesn't open chat, because `LevelHud` already turns the chat field off behind the menu. `LevelHud` doesn't change.

Standard way: an autoload that owns only its own data ([Godot, autoloads versus regular nodes](https://docs.godotengine.org/en/4.8/tutorials/best_practices/autoloads_versus_regular_nodes.html)); signals up and calls down (`.claude/rules/gdscript.md`).

### Engine APIs used

- `InputMap` (`action_get_events`, `action_erase_event`, `action_add_event`) — https://docs.godotengine.org/en/4.8/classes/class_inputmap.html — changes an action while the game runs
- `InputEventKey` (`physical_keycode`, `echo`) — https://docs.godotengine.org/en/4.8/classes/class_inputeventkey.html — the key's place on a US keyboard
- `InputEvent` (`device`, `DEVICE_ID_EMULATION`) — https://docs.godotengine.org/en/4.8/classes/class_inputevent.html
- `DisplayServer.keyboard_get_label_from_physical` — https://docs.godotengine.org/en/4.8/classes/class_displayserver.html — Linux, macOS and Windows only
- `OS` (`get_keycode_string`, `find_keycode_from_string`, `has_feature`) — https://docs.godotengine.org/en/4.8/classes/class_os.html
- `ConfigFile` (`parse`, `get_value`, `set_value`, `save`, `clear`) — https://docs.godotengine.org/en/4.8/classes/class_configfile.html — an error is raised for a missing value without a default
- `FileAccess` (`file_exists`, `get_file_as_string`) — https://docs.godotengine.org/en/4.8/classes/class_fileaccess.html
- `Control` (`has_focus`, `grab_focus`, `release_focus`) — https://docs.godotengine.org/en/4.8/classes/class_control.html — `has_focus(true)` leaves out focus that isn't shown, as after a click
- `CanvasItem.top_level` — https://docs.godotengine.org/en/4.8/classes/class_canvasitem.html — takes `Catcher` out of the container's layout
- `Node` (`_input`, `set_process_input`) — https://docs.godotengine.org/en/4.8/classes/class_node.html
- `Engine.print_error_messages` — https://docs.godotengine.org/en/4.8/classes/class_engine.html — for the checks with a damaged file
- Autoloads — https://docs.godotengine.org/en/4.8/tutorials/scripting/singletons_autoload.html

Tested in Godot 4.8 stable on Windows, with this design in a throwaway copy of the project and simulated input:

- Worked as described: opening the page by key and mouse, waiting, swapping, refused arrows, keypad Enter and Windows key, stopping by Esc, Start, B, mouse and finger, moving the waiting to another box, Tab with repeats, A and the direction pad while waiting, going back, Reset by mouse, chat on T, Tab, Space, Shift, F5 and Backspace, a changed key after a real restart, and 12 kinds of bad settings file.
- The page's window is 624 by 594, in the middle, with 27 pixels to spare above and below in the lowest view. `Catcher` covers the whole view.
- Highlight: Down from the last key box goes to Back, Up from Back to the last key box, Tab from Back to the first key box.
- A held main key that is replaced is let go by Godot itself.
- With `class_name GameSettings` and the typed reference, the parse check passed on all seven scripts tried that use the menu; with the bare name it failed.
- Not tried: a French or other keyboard layout, macOS, a real gamepad, a settings folder that can't be written, resizing the window with the page open, the exact colours and text sizes above.

Tuning values: none. Sizes and colours belong to the scenes, and no value changes how the game plays.

## Scaling

| What can grow | Expected | 4 times | Breaks first | Built how, and when to switch |
|---|---|---|---|---|
| Actions with a key | 6 | 24 | the page's height: 6 rows take 594 of 648 pixels, a 7th makes 650 | rows made from `ACTIONS`. With the 7th action, put `Rows` in a `ScrollContainer` with `follow_focus` |
| Settings in the file | 6 keys, about 8 values with task 07 | about 32 | nothing: one small file, written only at a change | the whole file at once |

No load test: both numbers are ours to choose and don't grow while playing, nothing here has a `_process`, and the file is written only when the player changes something.

## Tests first

Both new checks call `push_error()` on a wrong result and finish within 120 frames; split one if it doesn't. Read the traps at the end of this section first.

`settings/test/test_settings.tscn`, keys. Start: W, A, S, D, Space, Enter.

| Call | Expected |
|---|---|
| `set_key(jump, J)` | returns `&""`; J jumps, Space doesn't; the gamepad's bottom button still does; `changed` once |
| `set_key(move_up, Space)` from the start | returns `jump`; walk up Space, jump W |
| `set_key(jump, Space)` from the start | returns `&""`; nothing changes |
| `set_key(jump, Esc)` | nothing changes |
| `reset()` after several changes | the six start keys, in the input map too |
| any change | arrows, keypad Enter and gamepad events are still in their actions; every key event has device -1; `ui_accept`, `ui_cancel`, `ui_up` and the other `ui_*` are unchanged |
| W held, walk up changed to E | `move_up` is let go; E presses it, W doesn't |

`can_use()`: true for 32, 65, 126, 165, 167, Shift, F5, Tab, Backspace, keypad 8. False for 0, 5, 97, 127, 200, -3, 4194304, 4194500, 8388607, 8388608, 99999999, Shift+W as one number, and each refused key.

The file, written by the check, then `use_file()`:

| File | Expected keys: up, left, down, right, jump, chat |
|---|---|
| none; empty; `x = [[`; cut off after `jump=`; version 2; version "1"; no version | the start keys |
| `chat=Object(Node)` | the start keys; no node is created |
| `jump="J"`, `chat=84.0`, `move_up=nan` | the start keys |
| `jump=4194320` (an arrow) | the start keys |
| only `jump=74` | W, A, S, D, J, Enter |
| `jump=74`, `chat=74` | W, A, S, D, J, Enter |
| only `jump=87` | Space, A, S, D, W, Enter |
| `jump=87`, `move_up=65` | A, Space, S, D, W, Enter |
| `jump=74`, `fly=70` | W, A, S, D, J, Enter |

After each change the file holds version 1 and six whole numbers. Reading a bad file doesn't change it on disk. A changed key read again with `use_file()` is still changed.

`ui/test/test_controls_page.tscn`, the page. State → input → expected:

| Start | Input | Expected |
|---|---|---|
| menu, Controls highlighted | Enter / Space / A | page, first key box highlighted |
| menu | click or tap Controls | page, nothing highlighted; Enter does nothing; Down, Up or Tab → first key box |
| page | Esc / Start / B / back notification / Back | first page; again → closed (Back only once) |
| page by key, then Esc | | Controls highlighted |
| page | press outside | menu closed; opened again → first page |
| key box highlighted | Enter down | not waiting; up → waiting |
| waiting | J | taken, the texts and lights of 8 |
| waiting | a used key | swapped, the texts and lights of 9 |
| waiting | its own key | the text of 10 |
| waiting | each refused key | still waiting, its text from 11 |
| waiting | Esc / Start / B | stopped, still on the page, keys unchanged, the text of 12 |
| waiting | back notification | stopped, still on the page |
| waiting | A, direction pad, stick, a repeated key | still waiting, highlight unchanged |
| waiting | press and let go outside / on Back / on Reset / on the same box, by mouse, first and second finger | stopped, still on the page, keys unchanged |
| waiting | press only, not let go | still waiting |
| waiting | press and let go on another key box | that one waits |
| waiting | Enter, Space or Tab, then its repeats and release | taken once; not waiting again; highlight unchanged |
| waiting | the menu is closed by `close()` | not waiting, keys unchanged; opened again → normal |
| after a click on a key box and a new key | Enter | nothing |
| page | Reset by key / by mouse | start keys, the text of 15; highlight stays / none |

With the game: chat on T: T opens the field and it is empty, T again types `t`, Enter sends; Enter with the field closed doesn't open it; keypad Enter does. Walk up on E: E walks up behind no menu, W doesn't, Up does. Space as walk up: it still presses the highlighted button. No chat opens while the page is open, whatever is pressed.

Names, headless: `W`, `Space`, `Enter`, `;`, `Keypad 8`, `F5`. The window is 624 by 594, in the middle.

`ui/test/test_game_menu.gd` changes: the window is 400 by 336 with three buttons, 400 by 240 without Quit, 400 by 144 without Quit and Controls; Quit is two steps down from Resume, with Controls in between.

Traps in check scripts:

- Every check that presses game keys first calls `use_file("user://test_settings.cfg")`, after deleting that file, and deletes it at the end. Otherwise it fails on the PC of someone who changed their keys, or overwrites their settings.
- Set `Engine.print_error_messages = false` around reading a damaged file, and back afterwards. `ConfigFile` prints an `ERROR`, which `smoke` counts as a failure.
- Wait one frame after opening the menu for the first time, and after switching to the page, before moving the highlight or clicking.
- Headless, the window is 64 by 64 for a view of 1152 by 1152, so multiply positions by `get_viewport().get_final_transform()`. Await `physics_frame` right before calling the player's `tick()`, and between a simulated key and the tick that reads it. `await process_frame` before a simulated stick event. Headless, never await `RenderingServer.frame_post_draw`.

## Check table

| Check | How to run it | Passes when | Result |
|---|---|---|---|
| Smoke | `smoke` (project.md) | last line `smoke: pass` | pass, 2026-12-29 |
| Page, waiting, highlight (1 to 15) | part of smoke: `ui/test/test_controls_page.tscn` | no error printed | pass: 1,549 checks |
| Fixed keys and chat letter (16, 17) | the same | no error printed | pass, in the same run |
| Swap, Reset, input map, settings file (9, 15, 19, 20) | part of smoke: `settings/test/test_settings.tscn` | no error printed | pass |
| The menu, bar and chat still work | part of smoke: `ui/test/test_game_menu.tscn`, `ui/test/test_top_bar.tscn`, `chat/test/test_chat.tscn` | no error printed | pass |
| Checks leave the player's settings alone | note the date and content of `user://settings.cfg` (Windows: `%APPDATA%\Godot\app_userdata\edenia\`), run smoke, compare | unchanged, or still missing | pass: the file was missing before and after |
| Restart (19) | real window: run `world/testplay_full_level.tscn`, set Jump to J, quit; run it again; then Reset | J jumps after the restart; after Reset, Space does | pass, in a scratch copy with the same files, simulated input, 2026-12-29 |
| Bare autoload name | search `*.gd` for `Settings.` without `GameSettings.`, `ProjectSettings.` or `_settings.` | nothing | pass: nothing found |
| Can't be written | `use_file("user://missing_folder/x.cfg")`, change a key | the key works; one warning, no error | pass: one warning, no error; also a check in `test_settings` |
| Look | real window, pictures: the menu with three buttons, the page opened, waiting, swapped, refused; at 1152x648 and `--resolution 844x390` | as the [mockup](../mockups/2026-12-29-controls-page.html); nothing cut off, also with `Walk right is now Keypad Multiply. Walk left is now Backspace.` | pass. The longest line first made the window 3 pixels higher; the line's spacing is now 0, and a check covers it |
| Window size | real window: resize it with the page open and a box waiting | the page stays in the middle; a press anywhere still stops the waiting | pass at 900x700, 1400x700 and 1152x648, in a scratch copy with the same files, simulated input, 2026-12-29 |
| Other keyboard layout (18) | real window: add French in Windows, switch to it, open the page | walk up shows Z, walk left Q; the same keys still walk. Not added → NOT MEASURED | NOT MEASURED: French isn't added in Windows |
| Touch controls | real window with simulated fingers: choose a box, tap elsewhere, tap another box; then close the menu | as 13; joystick and jump button return and work | pass with two fingers, in a scratch copy with the same files, simulated input, 2026-12-29 |
| Real gamepad | with one connected: open the page, choose a box with A, stop with B and Start | as under Controls; none at hand → NOT MEASURED | NOT MEASURED: none connected |
| Real phone | needs a phone build, which isn't set up | the menu has no Controls button; until then NOT MEASURED | NOT MEASURED |
| Idle cost | read the code | no `_process` in the page or in `GameSettings`; `_input` is off unless a box waits or a captured key is down | pass |
| Load | none: nothing can grow while playing (Scaling) | none | none |
| Feature pages | read `settings/AGENTS.md`, `ui/AGENTS.md`, `chat/AGENTS.md`, `player/AGENTS.md` and `world/AGENTS.md` against the diff | every line is true after this task; none says a changeable key is fixed; the new page has all six headings; Decisions hold this task's defaults | pass |
| Mac low-end run | on the Mac: `"$GODOT" --path edenia --rendering-method mobile --single-threaded-scene --frame-delay 20 --resolution 844x390 --max-fps 60 res://world/testplay_full_level.tscn`, changing a key and walking with it; also that Command is refused | numbers recorded (budget NOT SET), or NOT MEASURED | NOT MEASURED: no Mac here |
| Feel | the user plays `world/testplay_full_level.tscn`: change a key, swap two, try a refused key, Reset, restart | the user says yes | yes, on desktop, 2026-12-29 |
