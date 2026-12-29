# Task 05: the player opens and closes a menu, and walks with WASD

**State:** done
**Date:** 2026-12-29
**Size:** slice 1 of [Menu and controls](../specs/2026-12-29-menu-and-controls.md)
**Read first:** `AGENTS.md`; `.claude/rules/` (`gdscript.md`, `scenes.md`, `performance.md`, `architecture.md`); the spec above (The menu, How the parts connect); [ADR 0001](../adr/0001-jump-input-action.md), [0003](../adr/0003-chat-input-action.md), [0004](../adr/0004-movement-and-menu-actions.md), [0006](../adr/0006-gamepad-buttons-in-menus.md); the pages `ui/AGENTS.md`, `chat/AGENTS.md`, `player/AGENTS.md`, `world/AGENTS.md`; `ui/top_bar.gd` and `.tscn`, `chat/chat_field.gd`, `player/player.gd`, `world/level_hud.gd` and `.tscn`, `player/testplay_walk.tscn`, `project.godot`

## Behaviour

"Pixels" means game pixels in the 1152 by 648 base window. "☰" is the new menu button.

Opening:

1. The menu opens with ☰ at the left end of the top bar, with Esc, or with Start on a gamepad.
2. It is a window in the middle of the screen with **Resume** and **Quit**, one above the other. Everything behind it is dimmed, the top bar and an open chat panel included.
3. Opened by key or gamepad, Resume is highlighted with a white outline. Opened by mouse or finger, nothing is highlighted; the first Up, Down or Tab, on keyboard or gamepad, then highlights Resume.
4. Quit closes the game at once, without asking. It shows on Windows, macOS and Linux only. On a phone the window holds Resume alone and is lower.

Inside:

5. Arrow keys, the gamepad's stick and direction pad, and Tab move the highlight. WASD doesn't. Up on the first button and Down on the last do nothing.
6. Enter, keypad Enter, Space and the gamepad's bottom button (A) press the highlighted button. With nothing highlighted they do nothing.

Closing:

7. It closes with Resume, Esc, Start, the gamepad's right button (B), or a press anywhere outside the window, ☰ included. A press outside closes when it is let go. Pressing the window's own background does nothing.
8. The press that closes the menu does nothing else: it doesn't reopen the menu, open chat, move the bar or make the player jump.
9. On Android the phone's back button works like Esc: it closes the text field if that is open, else it closes or opens the menu. It no longer quits the game.

While the menu is open:

10. The game keeps running. The player stands still; a jump already in the air finishes.
11. The touch controls are hidden. No key, button or touch opens chat.
12. An open chat panel keeps its height, behind the menu.

With typing:

13. While typing, the first Esc only closes the text field. The next one opens the menu.
14. ☰ and Start, while typing, close the field and open the menu. The text is thrown away.
15. The player can move again only when both the menu and the text field are closed. A direction still held then walks on.

Walking:

16. WASD, the arrow keys, the gamepad's left stick and its direction pad walk. On touch, the joystick does. Speed, the 8 directions and how far a stick must be pushed stay as they are.
17. A key held for walking doesn't end up in the text field when chat is opened with the mouse.

Edges:

- Two keys for the same direction (D and Right): same speed; letting one go keeps walking. Opposite keys cancel out.
- A drag of the bar can start on ☰, with mouse or finger. Under 12 pixels of movement it is a press; from 12 on it is a drag, and ☰ doesn't fire.
- Finger held on the joystick while another finger opens the menu: the player stops. Lifting it doesn't close the menu. If it is still held when the menu closes, the player walks on.
- Stick held down while Start is pressed: Resume is highlighted, and the highlight doesn't jump to Quit.
- The phone cancels a touch outside the window: the menu stays open.
- A mouse button or finger pressed before the menu opened and let go afterwards doesn't close it.
- Window size changes: the menu stays in the middle.
- Scene change: the game has none yet. Pause: none, on purpose (spec).

## Controls

| | Keyboard and mouse | Gamepad | Touch |
|---|---|---|---|
| Open the menu | Esc, click ☰ | Start | tap ☰, Android back button |
| Close the menu | Esc, Resume, click outside | Start, B, Resume | Resume, tap outside, Android back button |
| Move the highlight | arrow keys, Tab | stick, direction pad | not needed |
| Press a button | Enter, keypad Enter, Space, click | A | tap |
| Walk | WASD, arrow keys | stick, direction pad | joystick |

The input map changes are covered by ADR 0004 (`move_*`, `menu`) and ADR 0006 (gamepad buttons in `ui_accept` and `ui_cancel`).

## Art, sound and saving

- ☰: three white lines, 36 by 4 pixels, 5 apart, made of `ColorRect`s. No picture needed. The chat button stays a white rectangle on the right, so the two look different.
- Window `#2C2C2C`, corners 12. Buttons `#5E5E5E`, corners 8, white text of size 24, Godot's built-in font. Highlight: a white outline of 4 pixels. Dimming: `#2C2C2C` at 45%. A pressed button is a little darker, `#4A4A4A`.
- Sound: none.
- Saved: nothing. The settings file and the `Settings` autoload (ADR 0005) come with task 06.

## Not in this task

- The Controls button and page: task 06. A button appears only once it does something.
- Touch size and side: task 07.
- A menu in `player/testplay_walk.tscn`. It has no `LevelHud`. It is still the project's main scene, so there the Android back button does nothing after this task.
- Changeable keys. All keys here are fixed in `project.godot`.
- A phone build. None is set up, so the phone rows in the check table stay NOT MEASURED.

## How others do it

- [Godot, keyboard and controller navigation](https://docs.godotengine.org/en/4.8/tutorials/ui/gui_navigation.html) (docs): a control must be given focus by code, or keys and buttons do nothing; the `ui_*` actions can be modified and are not for gameplay; a hidden node can lose its focus. We take all of it.
- [Godot, handling quit requests](https://docs.godotengine.org/en/4.8/tutorials/inputs/handling_quit_requests.html) (docs): on Android the back button quits unless Quit On Go Back is off, and sends `NOTIFICATION_WM_GO_BACK_REQUEST`. We switch it off and use the notification.
- [Godot, controllers](https://docs.godotengine.org/en/4.8/tutorials/inputs/controllers_gamepads_joysticks.html) (docs): a stick needs a dead zone; `Input.get_vector()` uses the average of its four actions. We keep 0.5, the value of the `ui_*` actions used so far, so the stick feels the same.
- [Unreal, CommonUI input](https://dev.epicgames.com/documentation/en-us/unreal-engine/input-fundamentals-for-commonui-in-unreal-engine) (engine maker): each open screen can say whether input goes to the menu only, the game only, or both, for example to stop the player walking while a pause menu is open. We do the same with one switch on the player and one on the chat field.
- [Microsoft, gamepad interactions](https://learn.microsoft.com/en-us/windows/apps/develop/input/gamepad-and-remote-interactions) (platform docs): Enter and Space match A, Esc matches B. We take it.
- [Unity, UI support](https://docs.unity3d.com/Packages/com.unity.inputsystem@1.9/manual/UISupport.html) (engine maker): menus have their own submit and cancel actions. Same idea.
- No game source was found for closing a menu by pressing outside it, or for a text field that shares Esc with a menu.

## Decisions

Ruled in the spec, with their costs there: the window in the middle; the game keeps running; Esc, ☰ and Start; Resume and Quit; Quit doesn't ask; the Android back button works like Esc; ☰ while typing throws the text away.

- Ruled: the gamepad's bottom button confirms and its right button goes back, added to Godot's own menu actions ([ADR 0006](../adr/0006-gamepad-buttons-in-menus.md)) — Godot has no gamepad confirm by default, and the spec wants a menu that works with a gamepad — two lines in the input map (2026-12-29)
- Ruled: everything behind the menu is dimmed, the top bar included ([mockup](../mockups/2026-12-29-menu-bar-dimmed.html), A) — only the menu looks usable, also with an open chat panel — one number (2026-12-29)
- Default: a press outside closes the menu when it is let go, not when it goes down. Closing on the way down reopened the menu when a finger pressed ☰.
- Default: Start while typing opens the menu at once, like ☰.
- Default: no highlight when opened by mouse or finger, so Enter can't press something that isn't shown as chosen.
- Default: ☰ is 80 pixels wide and as high as the bar, like the chat button. The 16 pixels left of it belong to the bar, as on the right.
- Default: the window is 400 pixels wide, its buttons 336 by 80 with 16 between them.
- Default: for two physics ticks (1/30 second) after the controls come back, a jump press is ignored. Without it, a quick press of Space or A on Resume also made the player jump.

## Build

### Files

| File | Job |
|---|---|
| `project.godot` | actions `move_left`, `move_right`, `move_up`, `move_down`, `menu`; gamepad buttons in `ui_accept` and `ui_cancel`; `application/config/quit_on_go_back` off |
| `ui/game_menu.tscn`, `.gd` | new `GameMenu`: the window, opening and closing |
| `ui/top_bar.tscn`, `.gd` | gets ☰ and the signal `menu_pressed` |
| `chat/chat_field.gd` | gets `set_enabled()`; ignores the repeats of a key held since before opening |
| `player/player.gd` | walks with `move_*`; ignores a jump press right after the controls come back |
| `world/level_hud.tscn`, `.gd` | holds the menu and connects it; the joystick drives `move_*`; the Android back button |
| `player/testplay_walk.tscn` | its joystick drives `move_*` |
| `ui/test/test_game_menu.tscn`, `.gd` | new automatic checks |
| `chat/test/test_chat.gd` | one wait added, see Tests first |
| `ui/AGENTS.md`, `chat/AGENTS.md`, `player/AGENTS.md`, `world/AGENTS.md` | updated to match |
| `.claude/rules/architecture.md` | take "from task 05 on" out of the 0004 line |

Make scenes and input actions inside the editor, or with a temporary editor plugin in a copy of the project (`--headless --editor`), and copy the files back. A `--headless --script` run that saves a resource drops its `uid`.

### Input map

| Action | Dead zone | Events |
|---|---|---|
| `move_left` | 0.5 | physical A, physical Left, direction pad left, left stick X at -1 |
| `move_right` | 0.5 | physical D, physical Right, direction pad right, left stick X at +1 |
| `move_up` | 0.5 | physical W, physical Up, direction pad up, left stick Y at -1 |
| `move_down` | 0.5 | physical S, physical Down, direction pad down, left stick Y at +1 |
| `menu` | 0.2 | physical Esc, gamepad Start |
| `ui_accept` | 0.5 | as it is (Enter, keypad Enter, Space), plus the gamepad's bottom button |
| `ui_cancel` | 0.5 | as it is (Esc), plus the gamepad's right button |

Every event is for all devices. `ui_accept` and `ui_cancel` show in the editor's Input Map after switching on Show Built-in Actions. Changing one writes the whole action into `project.godot`, so check that its keyboard keys are still there.

### GameMenu

```
GameMenu (CanvasLayer, layer 4, game_menu.gd)
  Screen (Control, full screen, mouse filter STOP, hidden while closed)
    Dim (ColorRect, full screen, ignores the mouse)
    Window (PanelContainer, centred, grows both ways, no fixed size, mouse filter STOP, margins 32)
      Rows (VBoxContainer, 16 between)
        Resume (Button, 336 by 80, focus All)
        Quit (Button, 336 by 80, focus All)
```

Layer 4 is above the bar and panel (3), so `Screen` takes every press on them. Set the filter of `Window` to STOP by hand; a `PanelContainer` lets presses through to `Screen` otherwise. Without a fixed size the window is 240 high with two buttons and 144 with one.

- Signals: `opened_changed(open: bool)`, `quit_chosen`.
- `is_open() -> bool`.
- `open(highlight: bool)`: nothing if open. Sets `_open`, forgets an earlier press, shows `Screen`, gives Resume focus only if `highlight`, sends `opened_changed(true)`.
- `close()`: nothing if closed. Clears `_open`, hides `Screen` (which drops the focus), sends `opened_changed(false)`.
- `go_back()`: closes when open, else `open(true)`. Task 06 adds "one page back" here.
- `_open` is set before anything is shown, hidden or sent.
- `_ready()`: hides `Screen`; `Quit.visible = OS.has_feature("pc")`; Resume calls `close()`; Quit sends `quit_chosen`.
- `_unhandled_input(event)`, marking the event as handled each time it acts:
  - `menu` pressed → `go_back()`.
  - open, and `ui_cancel` pressed → `close()`. Esc is in both actions, so test `menu` first and only one of them runs.
  - open, nothing has focus, and `ui_up`, `ui_down` or `ui_focus_next` pressed → Resume takes focus.
- Presses outside, in `Screen`'s `gui_input`: left mouse button or touch down → remember it; cancelled → forget it; let go after a remembered press → `close()`. Mouse events made from a finger may count too: they come with the real touch, and the second release finds the menu closed.
- No `_process`.

Unhandled input is enough for Esc: a `LineEdit` that is being typed in uses up Esc itself, so the first Esc never reaches the menu (tested). It doesn't use up Start.

### TopBar

- `Buttons` becomes: `MenuButton`, `Space` (a `Control` that fills the row and ignores the mouse), `ChatButton`. `MenuButton` has the same settings as `ChatButton`: 80 wide, no focus, mouse filter PASS, the empty style. Its lines are at its left edge, centred in height, and ignore the mouse.
- New signal `menu_pressed`, from `MenuButton.pressed`. The rest works unchanged: `_is_on_button()` looks at every button in `Buttons`, so tap, drag and the 12-pixel limit cover ☰, and `Space` still counts as the empty bar.

### ChatField

- `set_enabled(enabled: bool)`: off closes an open field, throwing the text away, and keeps it closed: the key and `toggle()` do nothing. On allows opening again; it doesn't open anything.
- Opening sets `_held_before = true`. In `_input()`, while open and `_held_before`: a repeat of a held key is marked as handled; the first new key press clears `_held_before`. The system repeats only the key pressed last, so after a new press no old key repeats.

### Player

- `_physics_process()` reads `Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")`.
- `set_controls_enabled(true)`, when they were off, keeps `Engine.get_physics_frames()`. A jump press counts only when the current number is more than 1 above it. One tick is not enough: a press can count from the next tick.

### LevelHud

`GameMenu` is the last child. The menu and the chat field don't know each other or the player.

| When | It does |
|---|---|
| `TopBar.menu_pressed` | `menu.open(false)` |
| `GameMenu.opened_changed(open)` | `chat_field.set_enabled(not open)`; updates controls and touch controls |
| `ChatField.typing_changed(typing)` | keeps it; updates controls and touch controls |
| `GameMenu.quit_chosen` | `get_tree().quit()` |
| `NOTIFICATION_WM_GO_BACK_REQUEST` | typing → closes the field with `chat_field.toggle()`; else `menu.go_back()` |

- One function decides the player's controls: `player.set_controls_enabled(not _is_typing and not _menu.is_open())`. Nothing else calls it.
- Touch controls also need the menu closed. Keep the deferred call.
- Ignore the back notification until the node is ready.
- `VirtualJoystick`: `action_left`, `action_right`, `action_up`, `action_down` set to the `move_*` actions, here and in `player/testplay_walk.tscn`.

Standard way: signals up and calls down (`.claude/rules/gdscript.md`, from Godot's guides); focus and `ui_*` actions as in Godot's navigation page (above).

### Engine APIs used

- `Control` (`grab_focus`, `gui_input`, `mouse_filter`, `focus_mode`) — https://docs.godotengine.org/en/4.8/classes/class_control.html — `grab_focus()` also has an option to hide the highlight; we don't use it, because Enter would then press a button that isn't shown as chosen
- `BaseButton` (`pressed`, `action_mode`) — https://docs.godotengine.org/en/4.8/classes/class_basebutton.html — fires on release by default, with keys too
- `Viewport` (`gui_get_focus_owner`, `set_input_as_handled`) — https://docs.godotengine.org/en/4.8/classes/class_viewport.html
- `Node` (`_input`, `_unhandled_input`, `NOTIFICATION_WM_GO_BACK_REQUEST`) — https://docs.godotengine.org/en/4.8/classes/class_node.html — the notification is sent on Android only
- `SceneTree.quit` — https://docs.godotengine.org/en/4.8/classes/class_scenetree.html
- `application/config/quit_on_go_back` — https://docs.godotengine.org/en/4.8/classes/class_projectsettings.html — on by default
- `OS.has_feature` — https://docs.godotengine.org/en/4.8/classes/class_os.html — `pc` is Windows, macOS and Linux
- `VirtualJoystick` (`action_left` and the other three) — https://docs.godotengine.org/en/4.8/classes/class_virtualjoystick.html — `ui_*` by default
- `Input` (`get_vector`, `is_action_just_pressed`) — https://docs.godotengine.org/en/4.8/classes/class_input.html
- `Engine.get_physics_frames` — https://docs.godotengine.org/en/4.8/classes/class_engine.html
- `InputEvent.is_echo` — https://docs.godotengine.org/en/4.8/classes/class_inputevent.html — true for the repeats of a held key
- `InputEventMouseButton.canceled` — https://docs.godotengine.org/en/4.8/classes/class_inputeventmousebutton.html
- `InputEventScreenTouch` (`pressed`, `canceled`) — https://docs.godotengine.org/en/4.8/classes/class_inputeventscreentouch.html

Tested in Godot 4.8 stable with a throwaway copy of the project, this design built in, and simulated input:

- Worked as described: opening and closing in every way listed, moving and pressing the highlight, typing with Esc, ☰, Start and the back notification, ☰ as a press and as a drag, walking with each kind of input, and a jump that finishes behind the menu.
- Not tried yet: a real quit, resizing the window, Up, Tab or the direction pad as the first press with nothing highlighted, a mouse button held since before the menu opened, a joystick still held when the menu closes, a real gamepad, and a phone.
- Closing on the way down, with a finger on ☰: the menu closed and opened again. The first finger's press also becomes a mouse press, which reaches ☰ once the menu is gone. Closing on release: closed once, for mouse, first and second finger.
- A tap of Space or A on Resume made the player jump. With the two-tick rule: no unwanted jump in 12 tries each at 30, 60 and 144 frames per second, and normal jumps still work.
- W held, chat opened with the mouse: `ww` in the field. With the rule above: empty, and holding W afterwards types normally.
- The existing checks pass (218 of the bar, 401 of chat, 4223 of the height rules, 5455 of the level), after the one wait in `test_chat.gd`.
- Simulated touches also work headless on the bar and the menu, so they can run in smoke. The joystick needs `visibility_mode` Always for that.

Tuning values: none. Sizes and colours belong to the scene, and no value changes how the game plays.

## Scaling

| What can grow | Expected | 4 times | Breaks first | Built how, and when to switch |
|---|---|---|---|---|
| Buttons in the menu | 3, with Controls from task 06 | 12 | the window's height: 6 buttons fit in 648 pixels, 7 don't | one column. From 7 on, put the rows in a `ScrollContainer` |

No load test: at most one menu exists, it has no `_process`, and nothing in it runs while it is closed. The number of buttons is ours to choose, not something that grows while playing.

## Tests first

`ui/test/test_game_menu.tscn`, with `world/testplay_small_map.tscn` inside, like `test_top_bar.tscn`. It calls `push_error()` on a wrong result and finishes within 120 frames; split it if it doesn't. Read the traps at the end of this section first.

The menu's states, input → expected:

| Start | Input | Expected |
|---|---|---|
| closed | Esc / Start / back notification | open, Resume highlighted |
| closed | ☰ by mouse / first finger / second finger | open, nothing highlighted |
| closed | `ui_cancel` by gamepad B | still closed |
| open | Esc / Start / B / back notification | closed |
| open | press and let go outside: beside the window, on ☰, on the chat button, on the empty bar | closed once; `opened_changed(true)` not sent again; bar not moved; no chat |
| open | press only, not let go | still open |
| open | press and let go on the window's background | still open |
| open | touch outside, cancelled | still open |
| closed | mouse button down over the game, Esc, mouse button up | open |
| open, Resume highlighted | Enter / keypad Enter / Space / A, down then up | open until up, then closed; no chat; feet stay on the ground for 5 ticks |
| open, Resume highlighted | Down | Quit highlighted; Down again: the same |
| open, Quit highlighted | Enter / A | `quit_chosen` once, in a `GameMenu` instanced on its own, so the check doesn't quit |
| open, nothing highlighted | Enter / Space / A | nothing |
| open, nothing highlighted | Down / Up / Tab / direction pad | Resume highlighted |
| open | W, A, S, D | highlight unchanged |

Controls, for each pair of typing and menu: neither → on; typing → off; menu → off; ☰ while typing → off, field closed, nothing posted; then menu closed → on. Touch controls the same, one frame later.

Typing: Esc → field closed, menu closed; Esc again → menu open. Start while typing → field closed, menu open. Back notification while typing → field closed, menu closed. With the menu open: Enter, keypad Enter and `toggle()` open nothing.

Walking, with the player's ticks: each of W, A, S, D, the four arrows, the stick at 0.6 and the direction pad → `walk_speed` in that direction. Stick at 0.45 → stands. D and Right → `walk_speed`, still after letting D go. A and Right → stands. D held, menu opened → stands; closed with D held → walks. Menu opened in a jump → the jump finishes. Joystick held to the right, menu opened by a second finger → stands.

The jump rule: a press in the tick the controls come back or the next → no jump. A press three ticks later → jumps.

Held key: W down, chat opened by `toggle()`, two repeats of W → field empty. W up, W down with a repeat → `ww`.

☰ and the bar: press, move 11, let go → menu open, bar not moved. Move 12 → a drag, menu closed, bar moved; with mouse and finger. Tap on the empty bar beside ☰ → opens the panel.

Window: 400 by 240 in the middle of the view; with Quit hidden 400 by 144.

Existing check: at the start of `_check_open_in_the_air()` in `chat/test/test_chat.gd`, wait two physics frames. It presses Space in the same tick as the Esc before it, which the jump rule now ignores.

Traps in check scripts: headless, the window is 64 by 64 for a view of 1152 by 1152, so multiply positions by `get_viewport().get_final_transform()`. Await `physics_frame` right before calling the player's `tick()`, and between a simulated key and the tick that reads it. Headless, never await `RenderingServer.frame_post_draw`.

## Check table

| Check | How to run it | Passes when | Result |
|---|---|---|---|
| Smoke | `smoke` (project.md) | last line `smoke: pass` | `smoke: pass` |
| Opening, closing, highlight, buttons (1 to 8) | part of smoke: `ui/test/test_game_menu.tscn` | no error printed | pass, no error printed |
| Back notification (9) | the same: sent to the tree by the check | no error printed; `quit_on_go_back=false` is in `project.godot` | pass; the setting is there |
| Behind the menu (10 to 12) | the same, with the panel at 300 | no error printed | pass |
| Typing (13 to 15, 17) | the same, and `chat/test/test_chat.tscn` | no error printed | pass; chat 401 checks |
| Walking (16) | the same | no error printed | pass |
| No `ui_*` left in gameplay | search `*.gd` and `*.tscn` outside `test/` for `ui_left`, `ui_right`, `ui_up`, `ui_down` | only `ui/game_menu.gd` | pass |
| Input map | read `project.godot` | the table under Input map, with the keyboard keys of `ui_accept` and `ui_cancel` still there | pass; those keys are now for all devices too |
| Quit | real window: run `world/testplay_full_level.tscn`, open the menu, press Quit; once by mouse, once by Enter | the game closes with exit code 0 and no error | pass both ways, with simulated input: exit code 0, no error |
| Look | real window, pictures: opened by Esc, opened by ☰, with a tall chat panel, with Quit hidden; at 1152x648 and `--resolution 844x390` | as the picked mockup; everything behind is dimmed; ☰ and the chat button look different | pass, from pictures at both sizes |
| Window size | real window: resize it with the menu open | the menu stays in the middle | pass at 700x600, 1300x500 and 500x800 |
| Touch controls | real window, not headless, at `--position -6000,-6000`, joystick and jump button always visible for the check, simulated touches | ☰ opens and closes once per tap, with the first and the second finger; a drag from ☰ moves the bar; joystick and jump button hide and return; a tap outside over the jump button doesn't jump; the joystick walks in both scenes | pass |
| `testplay_walk.tscn` | play it: WASD, arrows, Esc | walks; Esc does nothing; no error | pass, with simulated keys |
| Real gamepad | with one connected: Start, stick, A, B, walk | as under Controls; no gamepad at hand → NOT MEASURED | NOT MEASURED: none connected |
| Real phone | needs a phone build, which isn't set up. When there is one: ☰ 10 times, tap outside, the Android back button in the game, in the menu, and while typing with the keyboard open | ☰ opens each time; the back button never quits, and one press does one thing; until then NOT MEASURED | NOT MEASURED |
| Idle cost | read the code | the menu has no `_process`; nothing is allocated per frame | pass. Full level on the desktop PC, median per frame: 0.25 to 0.27 ms closed, 0.26 ms open; 88.8 MB both (budget NOT SET) |
| Load | none: nothing can grow while playing (Scaling) | none | none needed |
| Feature pages | read `ui/AGENTS.md`, `chat/AGENTS.md`, `player/AGENTS.md` and `world/AGENTS.md` against the diff | every line is true after this task; no page says walking uses `ui_*`; their Decisions hold this task's rulings | pass |
| Mac low-end run | on the Mac: `"$GODOT" --path edenia --rendering-method mobile --single-threaded-scene --frame-delay 20 --resolution 844x390 --max-fps 60 res://world/testplay_full_level.tscn`, opening and closing the menu while walking | numbers recorded (budget NOT SET), or NOT MEASURED | NOT MEASURED: no Mac here |
| Feel | the user plays `world/testplay_full_level.tscn`: walk with WASD, open and close the menu in each way, type and press Esc twice | the user says yes | yes, 2026-12-29 |
