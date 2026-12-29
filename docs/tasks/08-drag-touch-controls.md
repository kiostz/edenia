# Task 08: the player drags the touch controls to another place

**State:** done
**Date:** 2026-12-29
**Size:** slice 4, the last one, of [Menu and controls](../specs/2026-12-29-menu-and-controls.md). It builds on [task 07](07-touch-size.md)
**Read first:** `AGENTS.md`; `.claude/rules/` (`gdscript.md`, `scenes.md`, `performance.md`, `architecture.md`); the spec above (Touch controls, How the parts connect); [ADR 0005](../adr/0005-settings-file-and-autoload.md); the pages `settings/AGENTS.md`, `ui/AGENTS.md`, `world/AGENTS.md`; `settings/settings.gd`, `world/touch_controls.gd`, `world/touch_joystick.gd`, `world/touch_tuning.gd`, `world/level_hud.gd` and `.tscn`, `ui/touch_page.gd` and `.tscn`, `ui/game_menu.gd`, `world/test/test_touch_controls.gd`, `ui/test/test_touch_page.gd`, `ui/test/test_top_bar.gd`

## Behaviour

"Pixels" means game pixels in the 1152 by 648 base window. A phone's view is as high and often wider, for example 1404 by 648. The "ring" is the joystick's outer circle. The "area" is where a thumb can land to start the joystick.

On the touch page, the bar with the size slider that task 07 made:

1. The bar also says `Drag the controls to move them`, in the free space between the percentage and Reset. It is left out where that space is narrower than 200 pixels.
2. The area shows as a pale rectangle around the ring.
3. The player drags the ring or the jump button with a finger. The control follows the finger and keeps its distance to it, so it doesn't jump at the start.
4. Dragging the ring moves the whole area. The area keeps its size. Close to an edge of the screen it stops there, and the ring goes on alone.
5. Each control stays 16 pixels from the screen's edges, from a camera notch and from the phone's home line, and 8 pixels below the bar.
6. The ring and the jump button never lie on each other. A dragged control waits beside the other one until the finger is past it.
7. The area never lies under the jump button. It ends at the button's edge and gets smaller there, and has its full size again once the button is away.
8. The place is remembered when the finger is let go. There is no Save button. A press without moving changes nothing.
9. Reset puts both controls back to their first place, with the size and the keys, as it does today.
10. Changing the size keeps each control's middle where it is. A control that would leave its limits moves in just enough. Back at the smaller size, it stands where the player put it.

In the game:

11. The joystick works as in task 07, in its new area: it appears where the thumb lands and all of its ring stays on the screen.
12. Nothing hides because of the chat any more. The chat panel and the bar simply cover the controls. The covered part of the jump button doesn't react; the rest does. The player can walk with the uncovered part of the area while reading.
13. While typing and behind the menu, both controls stay hidden, as today.
14. The places are still there after a restart. A place that is missing, damaged or impossible is the first place, for that control alone; the other settings in the file still count.
15. On a screen of another shape, a control keeps its distance to the nearest side edge and to the bottom.

Edges:

- A second finger while one drags: it can move the slider or press a button, but not drag the other control. If the size changes meanwhile, the dragged control stays with its finger.
- Reset by a second finger during a drag: everything goes back except the dragged control, which stays with its finger and is remembered when let go.
- The page closes during a drag, or the phone interrupts the touch: the place reached is remembered, and that finger changes nothing more.
- The size grows until ring and jump button touch: both stay, and each can be dragged away. The area still ends at the button, so the button takes its own presses.
- The view changes size, or the phone is turned over so that the notch changes side: both are placed again, also during a drag. What is remembered doesn't change.
- A finger holds the jump button while the bar is dragged over it: the jump ends when the finger is let go, as always.
- The settings can't be written: the places work until the game closes, and a warning is printed, as for keys.
- Scene change: none yet; the places belong to the whole game. Pause: none, on purpose (spec).

## Controls

| | Touch | Gamepad or keyboard on a phone |
|---|---|---|
| Move a control | drag it | none: someone who plays with a gamepad or keyboard doesn't use the touch controls |
| Everything else on the page | as in task 07 | as in task 07 |

On a computer the page doesn't exist, except in `world/testplay_phone.tscn` (open it, press F6), where the mouse is one finger. No new input action.

## Art, sound and saving

- Area: white at 18%, no border. Hint: text size 20, white, centred, at most two lines.
- Seen in the game: [the page](../mockups/2026-12-29-drag-in-game.png), with the jump button inside the area, and [the chat over the jump button](../mockups/2026-12-29-drag-under-chat.png). Both come from a try-out.
- Joystick and jump button as today. Sound: none.
- Saved: four whole numbers in the section `[touch]` of `user://settings.cfg` ([ADR 0005](../adr/0005-settings-file-and-autoload.md) allows numbers). The file's version stays 1; a file from task 07 is good.

## Not in this task

- A size for each control, see-through controls, ready-made layouts, and a Save button.
- Moving controls with a gamepad or keyboard.
- Moving the top bar's buttons (spec).
- `player/testplay_walk.tscn`, which has its own joystick and no menu.
- An export for Android or iPhone.

## How others do it

- [Red Dead Redemption on phones](https://support.rockstargames.com/articles/CwtYAazPxaxyxtxy868jO/changing-touch-controls-layout-for-red-dead-redemption-on-android-ios) (studio): drag to move; buttons can't overlap or leave the layout area; Save and Reset. We do the same, without Save.
- [Alien: Isolation on phones](https://www.feralinteractive.com/en/support/ios/alienisolation/#faqs/ios_custom_layout) (studio): every on-screen control is moved by dragging.
- [Apple, game controls](https://developer.apple.com/design/human-interface-guidelines/game-controls) (platform maker): show the stick where the thumb lands, with as large an area as possible; keep buttons out of that area and inside the safe area. So the area moves along, keeps its size where it can, and gives way to the button.
- [Subnautica](https://playdigious.helpshift.com/hc/en/32-subnautica/faq/527-how-can-i-customise-the-touch-controls) (studio): only the joystick moves, and it can be fixed or floating. We keep floating.
- [Microsoft's Xbox guidelines](https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/107) (platform maker): let players move all touch targets, with enough space between them.
- [Godot, multiple resolutions](https://docs.godotengine.org/en/4.8/tutorials/rendering/multiple_resolutions.html) (docs): on phones, attach on-screen controls to the corners. So a place is measured from the edges.
- Not found: a game source on how a player's layout is saved, or on an area that meets a button.

## Decisions

- Ruled: dragging the joystick moves the whole area in which the thumb can land — no press is lost, as Apple advises — pinning it to one spot needs a fixed mode. ([mockup](../mockups/2026-12-29-drag-joystick-area.html), A) (2026-12-29)
- Ruled: ring and jump button never lie on each other, and the area never lies under the button — wrong presses, hidden controls — one condition. ([mockup](../mockups/2026-12-29-drag-no-overlap.html), A) (2026-12-29)
- Ruled: the area gives way to the jump button instead of stopping the drag — every layout stays possible — with the button close beside the ring in a corner, little area is left. ([mockup](../mockups/2026-12-29-drag-area-gives-way.html), A) (2026-12-29)
- Ruled: the chat simply covers the controls, nothing hides — the player can walk while reading — replaces task 04's default that both hide once the bar reaches the jump button; one condition. ([mockup](../mockups/2026-12-29-drag-chat-covers-button.html)) (2026-12-29)
- Ruled: a place is a distance to the nearest side edge and to the bottom — the same reach for the thumb on another screen — a new meaning for four saved numbers. ([mockup](../mockups/2026-12-29-drag-other-screen.html), A) (2026-12-29)
- Default: 16 pixels from the edges and 8 below the bar. Without a saved place, the jump button keeps task 07's 48.
- Default: a small control can be grabbed in a square of 96 pixels around its middle.
- Default: a drag that ends in any way keeps the place reached, as the slider does.
- Default: places are whole pixels, so the file holds whole numbers only. A dragged control already moves in whole pixels: rounded only at the end, one waiting beside the other could end up half a pixel on it.

## Build

### Files

| File | Job |
|---|---|
| `settings/settings.gd` | the places: get, set, file, Reset |
| `world/touch_tuning.gd`, `.tres` | three more numbers, below |
| `world/touch_mover.gd` | new `TouchMover`, a `Control`: follows one finger |
| `world/touch_controls.gd` | the places, the area that gives way, dragging, the covered part of the button |
| `world/test/test_touch_dragging.tscn`, `.gd` | new checks of moved controls, in a second scene |
| `world/level_hud.tscn` | nodes `Shade` and `Mover` |
| `world/level_hud.gd` | reports the bar's bottom edge; no hiding because of the bar |
| `ui/game_menu.gd` | lets presses through to the controls while the touch page is open |
| `ui/touch_page.tscn`, `.gd` | the hint |
| `settings/test/test_settings.gd`, `world/test/test_touch_controls.gd`, `ui/test/test_touch_page.gd`, `ui/test/test_top_bar.gd` | checks, below |
| `settings/AGENTS.md`, `ui/AGENTS.md`, `world/AGENTS.md` | updated to match |
| `docs/specs/2026-12-29-menu-and-controls.md` | Touch controls and Decisions: this task's rulings |

Change scenes in the editor, or with a temporary editor plugin in a copy of the project (`--headless --editor`), and copy the files back. A `--headless --script` run that saves a resource drops its `uid`. After adding the `class_name`, run the import command before running a scene.

### GameSettings

- `TOUCH_CONTROLS: Array[String] = ["joystick", "jump"]`, `FARTHEST_TOUCH_PLACE: int = 10000`.
- A place is a `Vector2i` to the control's middle: `x` from the left edge if above 0, from the right edge if below 0; `y` from the bottom edge, above 0. `Vector2i.ZERO` means "not moved".
- `touch_place(control: String) -> Vector2i`. `set_touch_place(control: String, place: Vector2i)`: an unknown control, an impossible place (`x` is 0, `y` below 1, or either further than `FARTHEST_TOUCH_PLACE`) or the same place changes nothing and writes nothing; else keep it, send `changed` once, write the file.
- `reset()` also forgets both places, still with one `changed` and one write.
- File: `joystick_x`, `joystick_y`, `jump_x`, `jump_y` in `[touch]`, written only for a moved control. Both numbers must be `int` and possible, or that control counts as not moved. Test the range before making a `Vector2i`, which holds 32 bits.
- It knows names and numbers only. What a control is belongs to `TouchControls`.

### TouchMover

`class_name TouchMover extends Control`, full screen, mouse filter Stop, visible only on the touch page. It knows nothing about the controls.

- Signals `pressed(at: Vector2)`, `dragged(to: Vector2)`, `released`.
- In `_gui_input()` it follows the first finger that goes down and ignores others until that one is let go or canceled. It handles `InputEventScreenTouch` and `InputEventScreenDrag` only, and ignores mouse events. **Trap:** don't filter `DEVICE_ID_EMULATION` as `TouchSlider` does: with the mouse as a finger, the touches are the made-up events, and nothing would move.
- Hidden during a drag, it sends `released` itself (`NOTIFICATION_VISIBILITY_CHANGED` and not `is_visible_in_tree()`).

### TouchControls

```
TouchControls (CanvasLayer 1)
  Shade (ColorRect, mouse filter Ignore, hidden at the start)
  VirtualJoystick, JumpCorner / JumpButton (as today)
  Mover (TouchMover, full screen, hidden at the start)
```

More static functions without nodes, beside those of task 07. `view` and `insets` as there; `side` is a control's width, the ring's or the button's, at the chosen size.

- `middle_of(place, view) -> Vector2` and `place_of(middle, view) -> Vector2i`: between a saved place and a point in the view. A middle at or left of the view's middle is measured from the left edge.
- `keep_in(numbers, middle, side, view, insets) -> Vector2`: moves the middle in, so that the control's square is at least `screen_gap` inside the view without the insets, and its top at least `top_gap` below the top inset.
- `area_around(middle, size, top, view) -> Rect2`: a rectangle of `size` with `middle` in its middle, pushed in so it lies between `top` and the view's edges.
- `area_beside(area, button, middle) -> Rect2`: the area itself if it doesn't meet the button. Else one of the four parts of the area left of, right of, above and below the button: of the parts that hold `middle` the largest, or, if none does, the largest of all.

Placing, in `place()`:

- A moved control: `keep_in(middle_of(saved place))`. One that isn't moved: task 07's place, that is the middle of `joystick_area()` or `jump_rect()`. The one being dragged: `keep_in()` of where it is now.
- Area: task 07's `joystick_area()` if the joystick isn't moved; else `area_around()` with the size of `joystick_area()` and `insets.y + top_gap` as its top. Then `area_beside()` with the jump button's square, in both cases.
- The area becomes the joystick's and `Shade`'s rectangle. The ring rests at the joystick's middle, clamped to the area: set `initial_offset_ratio` to its share of the area. `limits` still comes from `ring_limits()`, with the new area.
- One function puts both on the screen from their two middles, so that `place()` and dragging share it.

Dragging:

- `set_editing()` also shows and hides `Shade` and `Mover`.
- `pressed`: take the control whose square, at least `least_grab` wide, holds the finger; of two, the one whose middle is nearer. Remember the distance between finger and middle.
- `dragged`: the new middle is `keep_in(finger + distance)`. If the control's square would meet the other one's, and doesn't meet it now, leave it where it is. If they already meet, let it move, or it could never get away.
- `released`: if the middle changed since the press, call `set_touch_place()`. One write per drag.
- When `Mover` is hidden, `released` arrives while the page closes. That is wanted.

The covered part of the jump button:

- `set_covered(bottom: float)`: the bottom edge of what covers the top of the view. It replaces `jump_top()`, which goes.
- `JumpButton.shape` is a `ConvexPolygonShape2D` of its own, made in code, with `shape_centered` off: the rectangle of its picture below `bottom`, in the button's own coordinates, so divide by its scale. Set it again whenever the button or `bottom` changes.
- Fully covered: a tiny triangle far off the screen. **Traps, both tried:** an empty shape prints an error at each press; and taking the button's `action` away while a finger holds it leaves `jump` pressed for good.

### LevelHud and GameMenu

- `LevelHud._on_top_bar_moved()` calls `_touch_controls.set_covered(_top_bar.bottom())`. `_update_touch_controls()` loses its condition about the bar; typing, menu and touch page stay as they are.
- `GameMenu`: while the touch page is open, `Screen` has mouse filter Ignore, and Stop again afterwards, so presses reach `Mover`. The bar still takes its own presses. The early return for the touch page in `_on_screen_gui_input()` goes.

### TouchPage

`Space` in `Row` stays a plain `Control` that fills. The hint is a `Label` inside it, over all of it, with word wrap and mouse filter Ignore. Because `Space` is no container, the hint can't make the bar higher. It is shown while `Space` is at least 200 pixels wide (a constant beside `SPACE`), set on `Space`'s `resized`.

Tuning values (in `world/touch_tuning.tres`; the others stay):

| Value | Start | Unit |
|---|---|---|
| `screen_gap` | 16 | pixels between a moved control and the screen's edge or a notch |
| `top_gap` | 104 | pixels from the top inset: the bar's 96 and 8 more |
| `least_grab` | 96 | pixels, the smallest square that grabs a control |

Standard way: signals up and calls down, numbers in a `Resource` (`.claude/rules/gdscript.md`); places measured from the edges ([Godot, multiple resolutions](https://docs.godotengine.org/en/4.8/tutorials/rendering/multiple_resolutions.html)).

### Engine APIs used

- `VirtualJoystick.initial_offset_ratio` — https://docs.godotengine.org/en/4.8/classes/class_virtualjoystick.html — where the ring rests, as a share of its rectangle
- `TouchScreenButton` (`shape`, `shape_centered`) — https://docs.godotengine.org/en/4.8/classes/class_touchscreenbutton.html — the shape that takes presses; centred on the picture unless turned off
- `ConvexPolygonShape2D.points` — https://docs.godotengine.org/en/4.8/classes/class_convexpolygonshape2d.html
- `Control` (`_gui_input`, `mouse_filter`, `resized`) — https://docs.godotengine.org/en/4.8/classes/class_control.html
- `InputEventScreenTouch` (`index`, `canceled`), `InputEventScreenDrag` — https://docs.godotengine.org/en/4.8/classes/class_inputeventscreentouch.html, https://docs.godotengine.org/en/4.8/classes/class_inputeventscreendrag.html
- `ConfigFile` — https://docs.godotengine.org/en/4.8/classes/class_configfile.html

Tried in Godot 4.8 stable on Windows, in a throwaway copy of the project with task 07's code and simulated fingers, in a window at 1404 by 648 and 1152 by 648 and headless:

- Dragging both controls, their limits, the refused overlap, a canceled touch, and a size change during a drag. No jump was left pressed.
- The area giving way on each side, and with ring and button touching after the size grew.
- 1.7 million combinations of ring, button, size, view and notch, through the static functions: the area never met the button, both controls stayed inside their limits, and `ring_limits()` never had a size below 0. The smallest area was 77 pixels wide in one case and 58 high in another.
- The chat over the jump button: presses on the covered part didn't jump, on the rest they did; fully covered none did. Walking worked below a bar at 440.
- The places read back from the file, and Reset.
- Not tried: a real phone, a real notch.

## Scaling

| What can grow | Expected | 4 times | Breaks first | Built how, and when to switch |
|---|---|---|---|---|
| Touch controls | 2 | 8 | the area: `area_beside()` gives way to one button only | one list of names in the settings, two middles in `TouchControls`. With a third control, let the area give way to each button in turn, and compare a dragged one with all others |
| Settings in the file | 11 | about 40 | nothing: one small file, written only at a change | the whole file at once |

No load test: none of these numbers grows while playing. Nothing has a `_process`. During a drag the controls are placed once per finger event, on this page only.

## Tests first

Each check calls `push_error()` on a wrong result and finishes within 120 frames; put new ones in a second scene if they don't fit. Read "Traps in check scripts" at the end of "Tests first" in [task 06](06-change-keys.md) and in [task 07](07-touch-size.md).

`settings/test/test_settings.tscn`, places:

| Input | Expected |
|---|---|
| no file; a file with keys and size only | both `Vector2i.ZERO` |
| `jump_x=-96`, `jump_y=96` | jump at (-96, 96), the joystick not moved |
| only `jump_x=-96` | not moved |
| with a good `jump_y`: `jump_x=0`, `10001`, `-10001`, `4294967392`, `-96.0`, `nan`, `"-96"`, `[1]` | not moved; joystick, size and keys in the same file still count |
| with a good `jump_x`: `jump_y=0`, `-5`, `10001` | the same |
| `x` 1, -1, 10000 and -10000 with `y` 1 and 10000 | that place |
| version 2, damaged, or with `(` | both not moved |
| `set_touch_place("jump", (-96, 96))` | `changed` once; written; still there after `use_file()` |
| the same again; `("jump", (0, 5))`; `("jump", (5, 0))`; `("fly", (5, 5))` | nothing changes, nothing sent or written |
| `reset()` with a key, the size and both places changed | all back; `changed` once; no place in the file |
| `set_key()`, `set_touch_size()` with both places set | the places stay, in the file too |

`world/test/test_touch_controls.tscn`, places through the static functions. Known values; the area comes from `area_beside(area_around(...))`:

| View, insets, size | Saved: joystick; jump | Ring's middle | Jump's middle | Area: left, top, width, height |
|---|---|---|---|---|
| 1152x648, 0, 100% | 210, 300; -150, 300 | 210, 348 | 1002, 348 | 0, 247.5, 421, 201 |
| 1152x648, 0, 100% | 10, 10; -10, 10 | 50.5, 597.5 | 1088, 584 | 0, 447, 421, 201 |
| 1152x648, 0, 100% | -300, 300; -420, 300 | 852, 348 | 732, 348 | 780, 247.5, 282.5, 201 |
| 1152x648, 0, 100% | 300, 9000; -9000, 300 | 300, 138.5 | 64, 348 | 89.5, 104, 421, 196 |
| 1404x648, 0, 100% | -300, 300; -420, 300 | 1104, 348 | 984, 348 | 1032, 247.5, 372, 201 |
| 1404x648, 98 left and right, 35 bottom, 150% | 10, 10; -10, 10 | 165.75, 545.25 | 1218, 525 | 0, 412, 771, 236 |
| 1404x648, 98 left and right, 35 bottom, 150% | -300, 300; -420, 300 | 1104, 348 | 984, 348 | 1056, 230, 348, 236 |

- `place_of()` then `middle_of()` gives the same middle to within 0.75 pixels, left, right and exactly in the middle of the view.
- A sweep over task 07's views, notches and sizes, with ring and button on a coarse grid: both inside their limits; area and button don't meet; the area is inside the view and, unless ring and button meet, holds the ring's middle; `ring_limits()` has no size below 0. The full sweep takes several seconds; keep the grid coarse enough for the frame limit.
- Without saved places, task 07's known values still hold.

With simulated fingers on the real nodes, with `set_editing(true)`:

| Input | Expected |
|---|---|
| press 20 pixels off a control's middle, move by (30, -40), let go | the middle moved by exactly that; `changed` once and one write, at the end |
| press and let go; a press on the ground, then a drag | nothing changes, nothing written |
| drag far past each edge and corner | at its limits |
| drag the button onto the ring, and past it | waits beside it; then on the other side |
| 75%: press 40 pixels from the ring's middle | the ring is grabbed |
| a second finger drags the other control | nothing |
| a canceled touch; `set_editing(false)` during a drag | the place reached is saved once; later drags of that finger change nothing |
| the size changes during a drag | the control stays with the finger |
| 150%, ring and button touching | each can be dragged away |
| after each drag, editing off, five ticks | `jump` isn't pressed; the player stands still |
| editing off, the area moved to the right half | task 07's finger checks pass in the new area; a press in the old one does nothing |
| `set_covered()` above, through and below the button, at 75% and 150% | a press 2 pixels above the edge doesn't jump, 2 pixels below it does; fully covered never |
| `set_covered()` over a held button, then let go | `jump` is let go |

`ui/test/test_touch_page.tscn`: the hint shows at 1152 wide and the bar stays 96 high; with `Space` below 200 the hint is hidden; a drag on the open page moves the control and doesn't close the page; Reset puts size, places and keys back; the slider still works with a second finger during a drag; after the page closes, a press outside the menu's window closes the menu again.

`ui/test/test_top_bar.tscn`, `_check_touch_controls()`: with the bar one pixel lower than the jump button's top, and over all of it, the touch controls still show; they hide while typing and come back.

Traps:

- Opened by code in the same frame as the menu, the touch page shows no ring. Wait one frame between the two. No player can be that fast.
- Headless, the view is 1152 by 1152 and the area 705 high.

## Check table

| Check | How to run it | Passes when | Result |
|---|---|---|---|
| Smoke | `smoke` (project.md) | last line `smoke: pass` | pass, 2026-12-29 |
| Saved places (8, 9, 14) | part of smoke: `settings/test/test_settings.tscn` | no error printed | pass: 6,610 checks, the keys and size included |
| Places, limits, overlap, area, dragging (2 to 8, 10, 11, 15, the edges) | part of smoke: `world/test/test_touch_controls.tscn`, `world/test/test_touch_dragging.tscn` | no error printed | pass: 299 checks in `test_touch_dragging.tscn`, 513 in `test_touch_controls.tscn` |
| The page and the hint (1, 9) | part of smoke: `ui/test/test_touch_page.tscn` | no error printed | pass: 766 checks |
| Chat covers the controls (12, 13) | part of smoke: `world/test/test_touch_dragging.tscn`, `ui/test/test_top_bar.tscn`, `chat/test/test_chat.tscn` | no error printed | pass |
| Menu and keys page still work | part of smoke: `ui/test/test_game_menu.tscn`, `ui/test/test_controls_page.tscn` | no error printed | pass |
| Checks leave the player's settings alone | note date and content of `user://settings.cfg` (Windows: `%APPDATA%\Godot\app_userdata\edenia\`), run smoke, compare | unchanged, or still missing | pass: same date and content |
| Look | real window, `world/testplay_phone.tscn`: pictures of the page at the start, with the button in the area, and at 150%, at 1404x648, 1152x648 and `--resolution 844x390`; and of the chat over half the button | as the pictures under Art; nothing cut off; the hint in one or two lines | pass |
| Not moved is as before | real window: a picture of the level with a thumb on the joystick before and after this task, chat closed | the same pixels | pass: the same pixels, at 1404x648 |
| Touch controls | real window with simulated fingers, `world/testplay_phone.tscn`: swap the two controls' sides, close the menu, walk and jump at once at 75% and 150%; open the chat over the button and walk | as 11 and 12 | pass in a scratch copy with the same files; walking with the chat open is checked by smoke |
| Restart (14) | real window, `world/testplay_phone.tscn`: move both, close, run again; then Reset | both in their new places after the restart, then in the first ones | pass, in a scratch copy with the same files, simulated input |
| Computer unchanged | real window, `world/testplay_full_level.tscn` | no joystick, jump button or area without a touch screen; the bar drags as before | pass: the same picture as before this task; dragging the bar is part of smoke |
| Idle cost | read the code | no `_process`; controls are placed only on a change or during a drag | pass. Frame time NOT MEASURED (budget NOT SET) |
| Load | none: nothing can grow while playing (Scaling) | none | none |
| Feature pages and spec | read `settings/AGENTS.md`, `ui/AGENTS.md`, `world/AGENTS.md` and the spec against the diff | every line is true after this task; `world/AGENTS.md` no longer says that the controls hide under the bar, nor holds that default; Decisions hold this task's rulings and defaults | pass |
| Mac low-end run | on the Mac: `"$GODOT" --path edenia --rendering-method mobile --single-threaded-scene --frame-delay 20 --resolution 844x390 --max-fps 60 res://world/testplay_phone.tscn`, dragging both controls and walking | numbers recorded (budget NOT SET), or NOT MEASURED | NOT MEASURED: not possible on this PC |
| Real phone | needs a phone build, which isn't set up: drag both with a thumb, swap their sides, the notch on both sides, the phone's swipes from its edges, frame time | tried and approved; until then NOT MEASURED | NOT MEASURED: no phone build |
| Feel | the user plays `world/testplay_phone.tscn`: drags both, swaps their sides, opens the chat over the button, Reset, restart | the user says yes. This covers the desktop try-out only, not thumbs on a phone | yes, 2026-12-29 |
