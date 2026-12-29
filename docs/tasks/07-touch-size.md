# Task 07: the player sets the size of the touch controls, seeing the real ones

**State:** done
**Date:** 2026-12-29
**Size:** slice 3 of [Menu and controls](../specs/2026-12-29-menu-and-controls.md). Slice 4, dragging the controls, is task 08
**Read first:** `AGENTS.md`; `.claude/rules/` (`gdscript.md`, `scenes.md`, `performance.md`, `architecture.md`); the spec above (The menu, Touch controls, How the parts connect); [ADR 0004](../adr/0004-movement-and-menu-actions.md), [0005](../adr/0005-settings-file-and-autoload.md), [0006](../adr/0006-gamepad-buttons-in-menus.md); the pages `settings/AGENTS.md`, `ui/AGENTS.md`, `world/AGENTS.md`; `settings/settings.gd`, `ui/game_menu.gd` and `.tscn`, `ui/controls_page.gd`, `ui/safe_area.gd`, `world/level_hud.gd` and `.tscn`, `ui/test/test_game_menu.gd`, `settings/test/test_settings.gd`

## Behaviour

"Pixels" means game pixels in the 1152 by 648 base window. A phone's view is as high and often wider, for example 1404 by 648. The "ring" is the joystick's outer circle.

The touch page, on phones:

1. The menu shows **Resume** and **Controls**. Quit stays hidden, as today. On a computer nothing changes: Resume, Controls with the keys, Quit.
2. Controls opens the touch page. The menu's window and the dimming go away. A dark bar lies across the top of the screen, and the real joystick and jump button stand in their real place and size, over the running game.
3. The bar holds, from left to right: the word `Size`, a slider, the size in percent, and at the right end **Reset** and **Back**.
4. The slider goes from 75% to 150% of today's size in steps of 5%. The real controls change while it moves, the joystick and the jump button together. The size is remembered when the finger is let go; there is no Save button.
5. **Reset** puts back everything the settings hold, keys included, at once and without asking.
6. Back, Esc, Start, gamepad B and the phone's back button go to the menu's first page. From there they close the menu.
7. On this page a press on the game or on the controls does nothing: nothing closes, and the player doesn't walk or jump.
8. The top bar and an open chat panel are hidden while the page is open, and come back as they were.
9. Reached by key or gamepad, the slider is highlighted, and going back highlights Controls. Reached by finger nothing is highlighted; the first Up, Down or Tab then highlights the slider.

In the game:

10. The joystick still appears where the thumb lands, only while touched.
11. Its whole ring is always on the screen. If the thumb lands closer to an edge than half a ring (26 pixels at 75%, 35 at 100%, 52 at 150%), the ring moves in just enough to fit, and the thumb starts off its middle. A still thumb doesn't walk; its first small move does, in the direction of the thumb from the ring's middle.
12. Every direction works from every such press.
13. The jump button keeps its distance of 48 pixels to the right and bottom edge at every size.
14. A camera notch, rounded corners and the phone's home line stay free of both controls.
15. The size is still there after a restart. With a missing, damaged or impossible value the size is 100%; the keys in the same file still count.

Edges:

- A finger is on the joystick while another opens the menu and the page and drags the slider: the size changes and the player stands still. After the finger is let go, nothing keeps walking, and the next press works.
- The page closes while a finger still drags the slider: the size reached is kept, and that finger changes nothing more.
- The menu is closed by code while the page is open: the page closes too, and the menu opens on its first page the next time.
- The view changes size, or the phone is turned over so the notch changes side: the controls are placed again, also with the page open.
- The settings can't be written: the size works until the game closes, and a warning is printed, as for keys.
- Scene change: none yet; the size belongs to the whole game. Pause: none, on purpose (spec).

## Controls

| | Touch | Gamepad or keyboard on a phone |
|---|---|---|
| Open the page | tap Controls | Controls, A or Enter |
| Change the size | drag the slider, or tap a place on it | Left and Right, 5% each |
| From the slider to Reset | | Up, Down or Tab; Left goes back |
| Reset, Back | tap | the same |
| Go back | the phone's back button | B, Start, Esc |

On a computer the page doesn't exist, except in the map for trying it (see Trying it on a computer). No new input action.

## Trying it on a computer

No phone build is set up. A new map, `world/testplay_phone.tscn`, shows the game as a phone does: open it and press F6. It holds the full test level, tells the menu to act as on a phone, lets the mouse count as a finger, and makes the window 1404 by 648, the shape of a phone.

- One mouse is one finger: hold the joystick with it and jump with Space.
- It uses the real settings file, so a restart can be tried. The chosen size has no effect elsewhere on a computer without a touch screen.
- Godot can't resize a game embedded in the editor. Then the window keeps its shape; the page works all the same.
- It says nothing about thumbs: whether a size is comfortable stays NOT MEASURED until a phone build exists. The same goes for a real notch, the back button and frame time.

## Art, sound and saving

- Bar: `#2C2C2C`, 16 pixels of space around, slider 440 by 64, buttons 136 by 64, 16 between them, text sizes 20 for `Size` and the percentage and 24 for buttons, in Godot's built-in font. Beside a notch the space grows by what the notch takes.
- Slider: a rail of `#5E5E5E` 12 pixels high, `#EAF3DE` up to the knob, and a white knob 40 across. The highlight is a white frame 4 pixels outside the slider or button.
- Seen in the game: [picture](../mockups/2026-12-29-touch-size-slider.png), at 125%. The first version had [three buttons](../mockups/2026-12-29-touch-bar-in-game.png).
- Joystick and `jump_button.png` as today, enlarged by Godot.
- Sound: none.
- Saved: one whole number, the size in percent, in `user://settings.cfg` ([ADR 0005](../adr/0005-settings-file-and-autoload.md) allows numbers and words). The file's version stays 1.

## Not in this task

- Dragging the controls to another place: task 08.
- The side switch the spec first had. Dragging replaces it.
- See-through controls, a Save button, and trying the controls while the page is open.
- `player/testplay_walk.tscn`. It has its own joystick and no menu, and stays as it is.
- An export for Android or iPhone.

## How others do it

- [Apple, game controls](https://developer.apple.com/design/human-interface-guidelines/game-controls) (platform maker): show the stick where the thumb lands, hide movement controls until the screen is touched, mind the safe areas, at least 44 by 44 points for controls used often. We do the first three; the size in points needs a phone.
- [Microsoft's Xbox guidelines](https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/107) (platform maker): players can change size, spacing and position; 15 mm suggested on a phone. Shown there, Call of Duty: Mobile has a size slider with reset and save. We offer a size slider with Reset now, and position in task 08.
- [Game Accessibility Guidelines](https://gameaccessibilityguidelines.com/allow-interfaces-to-be-rearranged/): controls can be arranged, for left- and right-handed players too.
- [Subnautica](https://playdigious.helpshift.com/hc/en/32-subnautica/faq/527-how-can-i-customise-the-touch-controls) and [Prince of Persia](https://news.ubisoft.com/en-us/article/7HvHq2SIDTcXg6ap0v4QgD/prince-of-persia-the-lost-crown-mobile-accessibility-spotlight) (studios): size can be changed in both; position too in the second.
- Honor of Kings, the user's example: the bar on top comes from the user. No official page was found. A [guide](https://www.9game.cn/wzry/11216517.html) (weak source) says the joystick can be dragged.
- [A Unity tutorial project](https://github.com/llamacademy/mobile-touch-inputs) (tutorial, MIT): keeps the ring on the screen by moving it in from the edge. We do the same.
- Not found: a game source on a thumb landing near the edge.

## Decisions

- Ruled: a bar on top with the real controls below, instead of a small picture — the player sees the true size on the true screen — a new layout with the same buttons. ([mockup](../mockups/2026-12-29-touch-bar-and-dragging.html), B) (2026-12-29)
- Ruled: players change size and drag each control freely, instead of choosing a side — as in Honor of Kings; kept over size and side only — saved places, limits and overlap to look after. Dragging is task 08. ([mockup](../mockups/2026-12-29-touch-bar-and-dragging.html), B) (2026-12-29)
- Ruled: close to the edge the ring moves in, so all of it shows and every direction works — no press is lost — a thumb there walks at its first small move; one function to change. ([mockup](../mockups/2026-12-29-joystick-near-the-edge.html), A) (2026-12-29)
- Ruled: a slider for the size instead of Small, Normal and Large — any size between, as Call of Duty: Mobile does — back to buttons on the same setting. Chosen after playing the three buttons. (2026-12-29)
- Default: one slider for both controls, 75% to 150% in steps of 5%, the range the three buttons had.
- Default: the joystick stays hidden until touched, as today and as Apple advises. Only the touch page shows it at rest.
- Default: a change is remembered without a Save button, as for keys; while dragging, once the finger is let go.
- Default: the area in which a thumb starts the joystick keeps today's place at every size, and now reaches the screen's edges, also beside a notch. Only the ring grows. The area isn't shown.
- Default: beside a notch the jump button keeps 16 pixels from it, if that is more than 48 from the edge.
- Default: the size is kept as a whole percentage, so other steps or limits later don't change what an old file means.

## Build

### Files

| File | Job |
|---|---|
| `settings/settings.gd` | the size: limits, get, set, file, Reset |
| `world/touch_tuning.gd`, `.tres` | new `TouchTuning`: the numbers below |
| `world/touch_controls.gd` | new `TouchControls`, on the `TouchControls` node of the level's controls: places joystick and jump button |
| `world/touch_joystick.gd` | new `TouchJoystick`, extends `VirtualJoystick`: moves the ring in from the edge |
| `world/level_hud.tscn`, `.gd` | gets both scripts; shows controls and hides bar and panel while the page is open |
| `ui/touch_page.tscn`, `.gd` | new `TouchPage`: the bar with slider and buttons |
| `ui/touch_slider.gd` | new `TouchSlider`, extends `HSlider`: any finger can drag it |
| `ui/game_menu.tscn`, `.gd` | holds the page; `set_phone()` |
| `world/testplay_phone.tscn`, `.gd` | new map for trying it on a computer |
| `settings/test/test_settings.gd` | checks of the size |
| `world/test/test_touch_controls.tscn`, `.gd` | new checks of places and joystick |
| `ui/test/test_touch_page.tscn`, `.gd` | new checks of the page on `world/testplay_small_map.tscn` |
| `ui/test/test_game_menu.gd` | on a phone the menu has two buttons: 400 by 240 |
| `settings/AGENTS.md`, `ui/AGENTS.md`, `world/AGENTS.md` | updated to match |

Make scenes in the editor, or with a temporary editor plugin in a copy of the project (`--headless --editor`), and copy the files back. A `--headless --script` run that saves a resource drops its `uid`. After adding a `class_name`, run the import command before running a scene.

### GameSettings

- `LEAST_TOUCH_SIZE`, `MOST_TOUCH_SIZE`, `START_TOUCH_SIZE`: 75, 150 and 100, in percent.
- `touch_size() -> int`. `set_touch_size(percent: int, keep: bool = true)`: a size out of range, or the same one, changes nothing and writes nothing; else keep it, send `changed` once, and write the file if `keep`. `save()` writes the file at the end of a drag.
- `reset()` puts back keys and size with one `changed` and one write. Reading a file also sends `changed` once, as now. Today `_apply()` sends it; move that to the callers.
- File: a new section `[touch]` with `size=100`. Read it after the tests that a file is sound (exists, no `(`, parses, version 1). Not an `int`, or out of range → `START_TOUCH_SIZE`. A file from task 06 has no such section and is good. Give `get_value()` a default other than `null`, or it prints an error.

### TouchControls

`extends CanvasLayer`. It never refers to the menu or the player.

```
TouchControls (CanvasLayer 1, script)
  VirtualJoystick (TouchJoystick, else as today; anchors top left, both grow directions End)
  JumpCorner / JumpButton (as today)
```

- Reaches the settings with `@onready var _settings: GameSettings = get_node(^"/root/Settings")`, never by the bare name.
- `place()`, run in `_ready()`, on `_settings.changed` and on the view's `size_changed`. Disconnect both in `_exit_tree()`. No `_process`.
- `set_editing(on: bool)`: sets the joystick's `visibility_mode` to Always, so it shows at rest; off puts back the mode it had before, not a fixed one, because checks set their own.
- `jump_top() -> float`: `JumpButton.global_position.y`, for `LevelHud`.

The maths are static functions without nodes, so checks can give them any view and notch. `insets` is left, top, right, bottom, from `SafeArea.current()`; `factor` is the size in percent divided by 100, and `ring` is `joystick_size` times the factor.

- `joystick_area(numbers, view, insets)`, with the `TouchTuning` as `numbers`: left 0, right end `insets.x + view.x - area_free_right`, top `area_top - insets.w`, bottom `view.y`. This is today's place, now up to the screen's edges. It becomes the joystick's rectangle, whose middle is where the ring rests.
- `ring_limits(area, view, insets, ring)`: where the ring's middle may be, measured from the area's top left. Left, right and bottom: at least `ring / 2` inside the screen without the insets, and not outside the area. Top: the area's top; there the ring may reach out of the area.
- `jump_rect(numbers, view, insets, factor)`: side `jump_size * factor`; its right edge `max(edge_gap, insets.z + notch_gap)` from the view's right edge, its bottom edge `max(edge_gap, insets.w + notch_gap)` from the bottom.

`TouchControls` gives the limits to the joystick. Set `joystick_size` and `tip_size` to their values times the factor, `JumpButton.scale` to the factor, and its position within `JumpCorner`.

### TouchJoystick

`class_name TouchJoystick extends VirtualJoystick`, with `var limits: Rect2`. In `_gui_input(event)`: for a pressed `InputEventScreenTouch`, `touch.position = touch.position.clamp(limits.position, limits.end)`. Nothing else: Godot calls a script's `_gui_input()` before the joystick's own code, with the same event, so the joystick starts at the changed place. Later drags keep the thumb's true place. The docs don't promise this order; it is tried below, and the checks fail if an update of Godot changes it.

Tuning values (in `world/touch_tuning.tres`):

| Value | Start | Unit |
|---|---|---|
| `joystick_size`, `tip_size` | 69, 50 | pixels across |
| `jump_size` | 96 | pixels across, as the picture |
| `edge_gap` | 48 | pixels |
| `notch_gap` | 16 | pixels |
| `area_top` | 447 | pixels from the top of the view |
| `area_free_right` | 731 | pixels right of the area |

### TouchPage

```
TouchPage (PanelContainer, across the top of Screen, hidden at the start)
  Row (HBoxContainer, 16 between)
    Label "Size", Slider (TouchSlider), Percent (Label), a spacer that fills, Reset, Back
```

- Signal `back_chosen`. Calls: `open_page(highlight: bool)`, `close_page()`, `first() -> Control` (the slider).
- The slider's `value_changed` calls `set_touch_size()`, without keeping it while a drag lasts; `drag_ended`, or closing the page, calls `save()`. On `_settings.changed` the page shows the size with `set_value_no_signal()`.
- Godot's slider has no focus frame, so the page draws one on the slider's `draw` signal. Up and Down on the slider lead to Reset (`focus_neighbor_*`).
- `TouchSlider` handles touches itself in `_gui_input()` and ignores the events Godot makes from them. Godot's own slider follows only the mouse and the first finger, so with a thumb on the joystick a second finger couldn't move it.
- A click gives a control hidden focus, and a key would change it. Drop it when let go, as `ControlsPage._drop_hidden_focus()` does.
- Side and top space: 16 plus `SafeArea.current()`, set when it opens and on the view's `size_changed`.

### GameMenu

- `set_phone(phone: bool)`: Quit shows only without `phone`; Controls always shows; it decides which page Controls opens. `_ready()` calls it with `not OS.has_feature("pc")`. The map for trying it, and the checks, call it afterwards.
- `TouchPage` is a child of `Screen`, beside `Window`. While it is open, `Window` and `Dim` are hidden.
- New signal `touch_page_changed(open: bool)`, sent when the page opens and closes. When the whole menu closes, it comes before `opened_changed(false)`.
- `go_back()`, `close()`, the first step and the highlight treat both pages alike. Keep one variable that says which page is shown.
- `Screen` still takes every press, but with the touch page open, a press on it doesn't close the menu.

### LevelHud

- On `touch_page_changed`: `_touch_controls.set_editing(open)`, `_top_bar.visible = not open`, and the chat panel gets height 0 while open and its own height afterwards. Do that in the same place that already calls `_chat_panel.place()`, or a changed view brings the panel back.
- `_update_touch_controls()`: visible while the touch page is open; otherwise as today. Still deferred.
- A `TouchScreenButton` reacts to a press on something above it, so the jump button still sends `jump` on this page. The player ignores it, because the controls are off behind the menu.

### testplay_phone

- `_enter_tree()`: `Input.emulate_touch_from_mouse = true`, before the level's jump button looks for a touch screen, and `get_window().size = Vector2i(1404, 648)`.
- `_ready()`: `set_phone(true)` on the menu of the level inside it.
- Don't touch `Settings` in `_enter_tree()`: it isn't ready then, and prints errors.

Standard way: signals up and calls down, numbers in a `Resource` (`.claude/rules/gdscript.md`); the settings don't know who listens ([Godot, autoloads versus regular nodes](https://docs.godotengine.org/en/4.8/tutorials/best_practices/autoloads_versus_regular_nodes.html)).

### Engine APIs used

- `VirtualJoystick` — https://docs.godotengine.org/en/4.8/classes/class_virtualjoystick.html — in dynamic mode it moves to where the touch starts and returns afterwards; `visibility_mode` is Always or When touched; `initial_offset_ratio` 0.5 rests it in the middle of its rectangle. The page doesn't say what `joystick_size` measures; tried: it is the distance across
- `TouchScreenButton` — https://docs.godotengine.org/en/4.8/classes/class_touchscreenbutton.html — a `Node2D`, so no anchors; takes several fingers; can show on touch screens only
- `Input.emulate_touch_from_mouse` — https://docs.godotengine.org/en/4.8/classes/class_input.html — a mouse click or drag also sends touch events
- `DisplayServer` (`is_touchscreen_available`, `get_display_safe_area`) — https://docs.godotengine.org/en/4.8/classes/class_displayserver.html
- `Slider` and `Range` (`drag_started`, `drag_ended`, `set_value_no_signal`, `ratio`) — https://docs.godotengine.org/en/4.8/classes/class_slider.html, https://docs.godotengine.org/en/4.8/classes/class_range.html
- `BaseButton` (`button_up`) — https://docs.godotengine.org/en/4.8/classes/class_basebutton.html
- `ConfigFile` — https://docs.godotengine.org/en/4.8/classes/class_configfile.html
- `Control` (`grow_horizontal`, `has_focus`) — https://docs.godotengine.org/en/4.8/classes/class_control.html

Tried in Godot 4.8 stable on Windows, in a throwaway copy of the project with simulated input:

- 75%, 100% and 150%, a made-up notch, and the bar over the full test level, at 1152 by 648 and 1404 by 648, as pictures and numbers.
- The ring moving in, with the script set in `level_hud.tscn`, in a window and headless, at each size, with and without the notch. After a press in the screen's very corner the ring's middle was at its limit, the still thumb didn't walk, all four directions worked, and letting go stopped the walking.
- Without it, a thumb 10 pixels from the edge at 100% couldn't walk towards that edge: it has to move at least 17 pixels for that.
- An enlarged jump button takes presses over its whole enlarged size.
- While the menu's `Screen` lies above, the joystick takes no press; the jump button does, and the player didn't jump.
- With the mouse counting as a finger, `is_touchscreen_available()` turns true, the joystick and jump button work, and a click on the menu button opened the menu once.
- A finger held on the joystick while its size and place changed: no walking afterwards, and the next press worked.
- **Trap:** with grow direction Both, as the joystick has today, setting a new size also moves it. Set both to End.
- Not tried: a real phone, a real notch, the lit button's highlight, hiding the top bar while a finger drags it.

## Scaling

| What can grow | Expected | 4 times | Breaks first | Built how, and when to switch |
|---|---|---|---|---|
| Touch controls | 2 | 8 | the right thumb's reach: at 150% a button is 144 pixels wide, so only one stands in the corner | two fixed places now. Task 08 lets players move them; with a third button give each its own entry in one list |
| Sliders in the bar | 1 | 4 | the bar's width: beside a notch on both sides 30 of 1152 pixels are left | one slider. A second one needs a second row |
| Settings in the file | 7 | about 30 | nothing: one small file, written only at a change | the whole file at once |

No load test: none of these numbers grows while playing, nothing here has a `_process`, and the controls are placed only when a setting or the view changes.

## Tests first

Each check calls `push_error()` on a wrong result and finishes within 120 frames.

`settings/test/test_settings.tscn`, size:

| Input | Expected |
|---|---|
| no file; a file with keys only | 100; the keys as in the file |
| `size=75`, `size=112`, `size=150` | that size |
| `size=74`, `size=151`, `size=0`, `size=-90`, `size=120.0`, `size=nan`, `size="120"`, `size="large"`, `size=[120]` | 100; the keys in the same file still count |
| version 2, damaged, or with `(`, with `size=150` | 100 |
| `set_touch_size(150)` | `changed` once; written; still there after `use_file()` |
| the same size again; `set_touch_size(74)`, `set_touch_size(151)` | nothing changes, nothing sent or written |
| `set_touch_size(120, false)`, then `save()` | `changed` once; written only by `save()` |
| `reset()` with a changed key and another size | both back; `changed` once |
| `set_key()` with another size | the size stays, in the file too |

`world/test/test_touch_controls.tscn`, places, for views 1152x648, 1404x648 and 1152x1152, sizes 75, 100, 115 and 150, and insets 0; 98 left and right with 35 at the bottom; and 98 on one side only:

- Known values, insets 0. The ring's middle is given in the view, for a press in the bottom left corner; the jump button by its top left corner:

| View | Size | Joystick area: left, top, width, height | Ring's middle | Jump button |
|---|---|---|---|---|
| 1152x648 | 75% | 0, 447, 421, 201 | 25.875, 622.125 | 1032, 528, 72 wide |
| 1152x648 | 100% | 0, 447, 421, 201 | 34.5, 613.5 | 1008, 504, 96 wide |
| 1152x648 | 150% | 0, 447, 421, 201 | 51.75, 596.25 | 960, 456, 144 wide |
| 1404x648 | 150% | 0, 447, 673, 201 | 51.75, 596.25 | 1212, 456, 144 wide |

- With 98, 0, 98, 35 at 1152x648, 150%: area 0, 412, 519, 236; ring's middle 149.75, 561.25; jump button at 894, 453.
- Always: a ring started at any corner of the area, and the jump button, lie inside the view and outside the insets; area and jump button don't overlap; the limits have a size above 0; a press inside the limits isn't moved.

Then with simulated fingers on the real node, at 75%, 100% and 150%: a press 1 pixel from the left edge, one 1 pixel from the bottom and one in the corner each start the joystick and don't walk; from there a finger 0.9 of half a ring left, right, above and below the ring's middle walks that way; a press in the middle of the area, then a drag to each side, does the same; a finger held while the size changes leaves nothing walking after it is let go.

`ui/test/test_touch_page.tscn`, after `set_phone(true)`:

| Start | Input | Expected |
|---|---|---|
| menu | | Resume and Controls, no Quit; window 400 by 240 |
| menu, Controls highlighted | Enter / A | page, slider highlighted |
| menu | tap Controls | page, nothing highlighted; Enter does nothing; Down, Up or Tab → slider |
| page | | window, dimming, top bar and chat panel hidden; joystick and jump button visible; the ring is visible without a touch |
| page | drag the slider to both ends, between and past the end, with the mouse and with fingers | the controls, the slider and the percentage follow; written once, when let go |
| page | tap a place on the slider | that size, written |
| page, slider highlighted | Left, Right, also past the end | 5% each, written; Up, Down and Tab → Reset |
| page, a finger on the joystick | a second finger drags the slider, a third one taps it | follows the second one only |
| page, slider held | Esc | first page; the size reached is written; the finger changes nothing more |
| page | Reset | 100%, controls and keys back |
| page | press and let go on the game, on the joystick, on the jump button | page still open; no walking, no jump, also not in the five ticks after closing |
| page | Esc / Start / B / back notification / Back | first page; again → closed (Back only once) |
| page by key, then Esc | | Controls highlighted |
| page | `close()` | closed; everything back; opened again → first page |
| chat panel open at 300, then the page, then closed | | the panel is back at 300, the bar below it |
| the same, with the view's `size_changed` sent while the page is open | | the panel stays hidden until the page closes |
| `set_phone(false)` | Controls | the keys page |

Traps in check scripts:

- Read "Traps in check scripts" at the end of "Tests first" in [task 06](06-change-keys.md): own settings file, damaged files, frames to wait, window pixels.
- Headless, set the joystick's `visibility_mode` to Always at the start, or it takes no finger. After closing the page it must still be Always.
- Headless, the view is 1152 by 1152: check other views through the static functions.

## Check table

| Check | How to run it | Passes when | Result |
|---|---|---|---|
| Smoke | `smoke` (project.md) | last line `smoke: pass` | pass, 2026-12-29 |
| Size and settings file (4, 5, 15) | part of smoke: `settings/test/test_settings.tscn` | no error printed | pass: 3,833 checks, the keys included |
| Places, edge, notch (10 to 14) | part of smoke: `world/test/test_touch_controls.tscn` | no error printed | pass: 516 checks |
| The page (1 to 9) | part of smoke: `ui/test/test_touch_page.tscn` | no error printed | pass: 721 checks, also with a finger that holds the top bar while the page hides it |
| Menu, keys page, bar and chat still work | part of smoke: `ui/test/test_game_menu.tscn`, `ui/test/test_controls_page.tscn`, `ui/test/test_top_bar.tscn`, `chat/test/test_chat.tscn` | no error printed | pass |
| Checks leave the player's settings alone | note date and content of `user://settings.cfg` (Windows: `%APPDATA%\Godot\app_userdata\edenia\`), run smoke, compare | unchanged, or still missing | pass: same date and content |
| Look | real window, `world/testplay_phone.tscn`: pictures of the menu and of the page at 75%, 100%, 125% and 150%, at 1404x648 and 1152x648, and of the page at `--resolution 844x390` | as the [picture](../mockups/2026-12-29-touch-size-slider.png); the highlight is visible on the slider and the buttons; nothing cut off | pass at all three window sizes, in a scratch copy with the same files, simulated input, 2026-12-29 |
| 100% is as before | real window: a picture of the level with a thumb on the joystick before and after this task | jump button on the same pixels; ring of the same size | pass: 0 of 746,496 pixels differ, at 1152x648 with a thumb on the joystick |
| Touch controls | real window with simulated fingers, `world/testplay_phone.tscn`: walk and jump at once at 75%, 100% and 150%; a second finger opens the menu and drags the slider while the first walks | as 10 to 13 and the first edge | pass with two fingers at each size, in a scratch copy with the same files, simulated input, 2026-12-29 |
| Restart (15) | real window, `world/testplay_phone.tscn`: choose 150%, close, run again; then Reset | 150% after the restart, then 100% | pass, in a scratch copy with the same files, simulated input, 2026-12-29 |
| Computer unchanged (1) | real window, `world/testplay_full_level.tscn` | Controls shows the keys; no joystick or jump button without a touch screen | pass, in a scratch copy with the same files, simulated input, 2026-12-29 |
| Idle cost | read the code | no `_process`; controls are placed only on a change | pass. Frame time NOT MEASURED (budget NOT SET) |
| Load | none: nothing can grow while playing (Scaling) | none | none |
| Feature pages | read `settings/AGENTS.md`, `ui/AGENTS.md` and `world/AGENTS.md` against the diff | every line is true after this task; none says that phones hide Controls; Decisions hold this task's rulings and defaults; the new map is listed | pass. The pages of chat and player needed no change |
| Mac low-end run | on the Mac: `"$GODOT" --path edenia --rendering-method mobile --single-threaded-scene --frame-delay 20 --resolution 844x390 --max-fps 60 res://world/testplay_phone.tscn`, walking at each size | numbers recorded (budget NOT SET), or NOT MEASURED | NOT MEASURED: no Mac here |
| Real phone | needs a phone build, which isn't set up: each size with both thumbs, presses close to the edge, the notch on both sides, the back button on the page, frame time | tried and approved; until then NOT MEASURED | NOT MEASURED: no phone build |
| Feel | the user plays `world/testplay_phone.tscn`: several sizes, a press close to the edge, Reset, restart | the user says yes. This covers the desktop try-out only, not thumbs on a phone | yes, 2026-12-29 |
