# Task 04: the player drags a top bar down to read earlier messages

**State:** done
**Date:** 2026-12-29
**Size:** slice 2 of [Chat and top bar](../specs/2026-12-29-chat-and-top-bar.md)
**Read first:** `AGENTS.md`; `.claude/rules/` (`gdscript.md`, `scenes.md`, `performance.md`, `architecture.md`); the spec above; [ADR 0001](../adr/0001-jump-input-action.md); [ADR 0003](../adr/0003-chat-input-action.md); `chat/AGENTS.md` and all of `chat/`; `player/AGENTS.md`, `player/player.gd`; `world/AGENTS.md`, `world/test_heights.gd`, `world/testplay_small_map.tscn`

## Behaviour

"Pixels" means game pixels in the 1152 by 648 base window, unless it says window pixels. "Panel height" is the height of the message list above the bar; 0 is closed.

Bar and panel:

1. A dark bar, 40 pixels high and as wide as the screen, is always visible. It starts at the top with the panel closed. It holds the chat button on the right and a small grip mark in the middle. The left end and the space beside the chat button stay empty.
2. Dragging the bar down opens the panel above it, and the bar rides on the panel's bottom edge. It stays where it is let go. Dragging it back up closes the panel.
3. The panel height goes from 0 to the screen height minus the bar, so the bar can always be reached.
4. A drag can start anywhere on the bar, also on the chat button, with a finger or the left mouse button. Less than 12 pixels of movement, in any direction, is a tap. From 12 pixels on it is a drag until release, even if it comes back, and the button does not fire.
5. Tapping an empty part of the bar closes an open panel, or opens a closed one to its last height: 180 the first time, after that the last height it was let go at. Heights below 40, less than one line, are not remembered.
6. The panel is see-through and covers the game, which keeps running. The player can still walk.
7. Every sent message is added to the panel as `You: text`, newest at the bottom, also while the panel is closed. A few messages sit at the bottom, next to the bar. Long lines wrap. Text is shown exactly as typed: `[b]hi[/b]` shows its brackets.
8. A new message scrolls to the bottom, unless the player has scrolled up. Then the lines being read stay where they are, also when the oldest message is removed.
9. The panel keeps the last 100 messages. The 101st removes the oldest. Nothing is saved.
10. The list scrolls with the mouse wheel, its scroll bar, or a finger dragged over it.

With typing:

11. The chat button opens the text field, on desktop too. While the field is open, the same button cancels it, like tapping outside.
12. Dragging or tapping the bar, or touching the list, while typing keeps the field open with its text.
13. While typing, the bar's bottom edge stays at least 8 pixels above the text field. A taller panel shrinks to fit, follows the phone keyboard, and returns to its height when the field closes. Dragging while typing sets a new height within that limit, and that one stays.

With the game:

14. Messages over the player stay below the *closed* bar: they treat its bottom edge as the top of the screen. An open panel covers them, like the rest of the game.
15. On touch, the joystick and jump button hide while the bar's bottom edge is below the top of the jump button, and while typing. They come back when neither is true.
16. On phones, the chat button and the list stay inside the area the phone reports as safe. The bar's and panel's backgrounds still reach the left and right screen edges. A cutout at the top gets a strip in the bar's colour, and the closed bar sits below it.

Edges:

- Joystick held with one finger, bar dragged or tapped with another: both work. A second finger or button on the bar during a drag is ignored.
- A finger already on the joystick when it hides (15): the player walks on until the finger lifts.
- A press on the bar or panel never reaches the game below: no walking, no jump.
- The pointer leaves the bar or the window during a drag: the drag goes on until release.
- The phone cancels the touch, or the window loses focus: the drag ends where it is. No tap, no button.
- Window or screen size changes: the panel is limited to the new size, and its chosen height is kept.
- The panel is so limited by the keyboard that nothing fits: it closes until there is room, and the bar stays at the top.
- Pause, being interrupted, scene change: the game has none yet. The list is lost with the scene, as it is when the game closes.

## Controls

| | Desktop | Touch |
|---|---|---|
| Open or resize the panel | drag or click the bar | drag or tap the bar |
| Open chat | Enter, keypad Enter, or click the chat button | chat button |
| Cancel | Esc, or click the chat button | chat button, tap outside the field, or close the keyboard |
| Scroll the list | mouse wheel or scroll bar | drag the list |

No gamepad control (spec) and no new input action, so no ADR.

## Art, sound and saving

- Bar: solid `#2C2C2C`, a Godot style box. Grip: a light rounded line, 48 by 4, in the middle.
- Panel: `#2C2C2C` at 85% strength. Text: white, size 20, 12 pixels from the edges, Godot's built-in font.
- Chat button: the placeholder `chat/sprites/chat_button.png`, a wide rectangle drawn 80 by 30 inside an 80 by 40 press area.
- Sound: none.
- Saved: nothing.

## Not in this task

- The menu and coins, and buttons for them. Only their places are kept.
- Sending to other players, names, muting, word filters: with multiplayer. No network code.
- Saved history, snapping, sounds, and a "new messages" marker.
- A phone build. None is set up, so the phone rows in the check table stay NOT MEASURED. Android's full-screen export setting is switched on when exports are set up.
- A camera. The bar covers the top row of the test level (known risk in the spec).
- Bar and chat in `player/testplay_walk.tscn`.

## How others do it

- [Godot, ScrollContainer](https://docs.godotengine.org/en/4.8/classes/class_scrollcontainer.html) and [Control](https://docs.godotengine.org/en/4.8/classes/class_control.html) (docs): a container that scrolls by touch waits for a deadzone and then sends its children `NOTIFICATION_SCROLL_BEGIN`. In Godot 4.8 a button that gets it drops its press. We take the same way, for finger and mouse.
- [Godot, BBCode in RichTextLabel](https://docs.godotengine.org/en/4.8/tutorials/ui/bbcode_in_richtextlabel.html) (docs): text with thousands of lines can stutter when it changes; add to it instead of setting it all again, and use a background thread only when needed. We add and remove single lines, without a thread.
- [Minecraft chat](https://minecraft.wiki/w/Chat) (community wiki): keeps the last 100 messages, scrolls by wheel or swipe, and Bedrock shows a marker for new messages while scrolled up. We take the first two.
- [Roblox chat window](https://create.roblox.com/docs/chat/chat-window.md) (platform docs): white text of size 14 on a dark background that is 30% see-through. We take the look, darker and larger.
- [Android, keyboard and layout](https://developer.android.com/develop/ui/views/touch-and-input/keyboard-input/visibility) (platform docs, not a game source): the layout is resized to fit above the keyboard. We take it for the panel.
- [Godot forum, notch](https://forum.godotengine.org/t/simple-way-to-manage-the-notch-on-ios-and-android-mobile-devices/86971) (forum, 2024): on iOS and Android only, converts the safe area with the inverse of the viewport's final transform and uses it as margins. We take it. No second source confirms it, so the phone check looks at it.
- Growtopia, the user's reference: no page describing its chat bar could be opened.
- No game source was found for messages over a player near a movable bar.

## Decisions

Ruled in the spec, with their costs there: the bar moves with the chat; it stays where it is let go; full width; only the chat button for now; the 12-pixel tap limit; 100 messages; `You`.

- Ruled: the open panel covers messages over the player; they only stay clear of the closed bar ([mockup](../mockups/2026-12-29-bar-messages-and-typing.html), question 1, B) — the user's pick over keeping clear of the moving bar — a player in view just below an open panel can have a hidden message; changing it means sending the bar's position to the bubble (2026-12-29)
- Ruled: the panel makes room while typing and returns afterwards ([mockup](../mockups/2026-12-29-bar-messages-and-typing.html), question 2, A) — reading while answering — remove the limit (2026-12-29)
- Ruled: the bar is 40 pixels high and the chat button is a rectangle of 80 by 30 ([mockup](../mockups/2026-12-29-bar-height.html), B) — the user's pick over 48 and 32, after playing it at 64 — on a phone about 24 points, below the 44 to 48 phone makers advise; changing it is one number and a picture (2026-12-29)
- Ruled: 100 messages stay, over 300 — a drag step took 0.76 ms with 100 and 2.2 ms with 300 on the desktop PC — one number (2026-12-29)
- Default, told to the user: dragging or tapping the bar while typing keeps the text; the chat button cancels.
- Default, told to the user: joystick and jump button hide once the bar reaches the jump button. A `TouchScreenButton` also reacts under the bar, so a press on the bar would jump.
- Default, told to the user: the chat button shows and works on desktop too.
- Default: a drag is measured in any direction, and once it is a drag it stays one.
- Default: heights below 40 are not remembered for the next tap.
- Default: text size 20, as in the bubble; the panel is 85% dark, as in the picked mockup.
- Default: the grip mark, as in the picked mockup. It is not a button.
- Default: reading further up is not interrupted by the player's own message either (spec).

## Build

### Files

| File | Job |
|---|---|
| `ui/top_bar.tscn`, `.gd` | new `TopBar`: the bar, tap and drag, the chosen and the shown panel height |
| `ui/top_bar_tuning.gd`, `.tres` | new `TopBarTuning` (`Resource`) |
| `ui/safe_area.gd` | new `SafeArea`: static functions for the space to keep free at each screen edge. No nodes |
| `ui/test/test_top_bar.tscn`, `.gd` | automatic checks of the functions, the bar, and the bar with chat on the real map |
| `ui/AGENTS.md`, `ui/CLAUDE.md` | the new feature's page with the headings from `AGENTS.md`; `CLAUDE.md` holds only `@AGENTS.md` |
| `chat/chat_panel.tscn`, `.gd` | new `ChatPanel`: the message list |
| `chat/chat_tuning.gd`, `.tres` | gets the two panel values |
| `chat/chat_field.tscn`, `.gd` | loses `ChatCorner` and its button; gets `toggle()` and `space_changed` |
| `chat/speech_bubble.gd` | gets `top_margin` |
| `chat/test/test_chat.gd` | adjusted to the closed bar; checks for the panel added |
| `chat/test/test_load_panel.tscn`, `.gd` | load test |
| `player/player.gd` | gets `set_bubble_top_margin()` |
| `world/testplay_small_map.tscn`, `.gd` | gets `ChatPanel` and `TopBar`; the script connects them |
| `chat/AGENTS.md`, `player/AGENTS.md`, `world/AGENTS.md` | updated to match |

Create and save scenes, `.tres` files and their ids inside the editor. A `--headless --script` run that saves a resource drops its `uid`; what worked was a temporary editor plugin in a copy of the project, run with `--headless --editor`, with the files copied back.

### How the parts connect

Signals go up, calls go down. `ui/` knows nothing about chat; `chat/` knows nothing about the bar or the player. `world/test_heights.gd` holds them all:

| When | It calls |
|---|---|
| `TopBar.chat_pressed` | `chat_field.toggle()` |
| `TopBar.moved` | `chat_panel.place(top_bar.top_inset(), top_bar.panel_height())`; `player.set_bubble_top_margin(top_bar.closed_bottom())`; updates the touch controls |
| `ChatField.space_changed(bottom)` | `top_bar.set_lowest(bottom)` |
| `ChatField.typing_changed(typing)` | `player.set_controls_enabled(not typing)`; updates the touch controls |
| `ChatField.message_posted(sender_id, text)` | `player.say(text)`; `chat_panel.add_message(ChatPanel.LOCAL_NAME, text)` |

Touch controls are visible when not typing and `top_bar.bottom() <= jump_button.global_position.y`. At the end of its `_ready()`, `test_heights.gd` runs the `moved` handler once, because `TopBar`'s own `_ready()` ran before the signals were connected.

Canvas layers: game 0 (messages over the player included), touch controls 1, `ChatField` 2, `ChatPanel` and `TopBar` 3. The bar and panel are above the field's full-screen `Typing` control, so a touch on them does not count as a touch outside. They never overlap each other, or the field's row (behaviour 13).

### TopBar

```
TopBar (CanvasLayer, layer 3, top_bar.gd)
  Cap (ColorRect, full width, height = top inset, ignores the mouse, hidden at 0)
  Bar (Panel, full width, 40 high, mouse filter STOP, no focus)
    Grip (Panel, 48 by 4, centred, ignores the mouse)
    Buttons (HBoxContainer, fills the bar, right-aligned, mouse filter PASS)
      ChatButton (Button, 80 by 40, picture 80 by 30, mouse filter PASS, no focus)
```

`Buttons` has 16 pixels free at each end, plus the safe insets. Nothing here takes focus: a focused control would react to Enter, Space and the arrow keys.

Public: signals `moved` and `chat_pressed`; `set_lowest(bottom: float)` (`INF` means no limit); `panel_height()`, `top_inset()`, `bottom()`, `closed_bottom()` (`top_inset()` plus the bar).

Two heights are kept apart, which makes the panel return after typing by itself:

- `_wanted`: what the player chose. Only a drag or a tap changes it.
- shown: `static func shown_height(wanted, lowest, top_inset, bar_height) -> float` = `clampf(wanted, 0, max(0, lowest - top_inset - bar_height))`, where `lowest` is the smaller of the view height and the limit from `set_lowest()`.

Any change of wanted height, limit, view size or insets runs one layout function: it places `Bar` at `top_inset + shown`, and then sends `moved` once. Sending is skipped when nothing changed. The viewport's `size_changed` calls it too, after reading the insets again.

Pointer states, handled in `Bar`'s `gui_input`:

| State | Event | Result |
|---|---|---|
| idle | touch or left button pressed | keep the pointer (finger number, or mouse), the grab point in the bar, and whether it is on a visible button; → pressed |
| pressed | same pointer moved, `is_drag()` true | send `NOTIFICATION_SCROLL_BEGIN` to the bar with `propagate_notification()`, so the button drops its press; → dragging, and handle this move as one |
| pressed | same pointer released | if the press was not on a button, tap; → idle |
| dragging | same pointer moved | `_wanted = shown + event.position.y - grab.y`, limited to what can be shown now |
| dragging | same pointer released | remember the height if it is 40 or more; → idle |
| pressed, dragging | touch cancelled, or the window loses focus | as released, but never a tap; → idle |
| pressed, dragging | another pointer | ignored |

- `static func is_drag(moved: Vector2, limit: float) -> bool`: `moved.length() >= limit`.
- Positions in `gui_input` are measured inside the bar. The bar moves with the pointer, so the formula corrects itself at the limits: the bar picks up the finger again where it was grabbed.
- Ignore mouse events whose `device` is `InputEvent.DEVICE_ID_EMULATION`. Godot makes them from the first finger, beside the real touch events, so each move would count twice. Fingers after the first send only touch events.
- Tap: shown height above 0 → `_wanted = 0`; else `_wanted =` the remembered height.
- A press while not idle from the same pointer starts again from pressed, in case a release was lost.

### SafeArea

- `static func insets(safe: Rect2, window: Vector2, scale: Vector2) -> Vector4`: left, top, right, bottom in game pixels, never below 0. `safe` and `window` are in window pixels; `scale` is that of `get_viewport().get_final_transform()`.
- `static func current(viewport: Viewport) -> Vector4`: zero unless `OS.has_feature("mobile")`. On other systems Godot returns the desktop without its taskbar, in screen coordinates, which says nothing about our window.

### ChatPanel

```
ChatPanel (CanvasLayer, layer 3, chat_panel.gd, hidden at height 0)
  Background (Panel, full width, clips its contents, stops the mouse, no focus)
    List (RichTextLabel, fills it with 12 pixels margin plus the left and right insets)
```

`List`: `bbcode_enabled` off, `scroll_following` on, `vertical_alignment` bottom, focus mode none, `threaded` off, `context_menu_enabled` off, text size from the tuning.

- `const LOCAL_NAME: String = "You"`.
- `place(top: float, height: float)`: places and sizes `Background`; hidden at height 0. It reads the left and right insets from `SafeArea.current()`.
- `add_message(sender_name: String, text: String)`: `newline()` unless the list is empty, then `add_text("%s: %s" % [sender_name, text])`. Never `append_text()` or `text`, which can read formatting codes.
- **Over the limit, call `remove_paragraph(0, true)`.** Without the second argument Godot lays out the whole text again; see the measurements below. It is safe here because no line has an open tag.
- When the player has scrolled up, read `get_paragraph_offset(1)`, the height of the oldest message, *before* adding, and lower the scroll bar's value by it after removing. Otherwise the text jumps up under the reader. At the bottom, `scroll_following` does the work.
- Scrolled up means the scroll bar's `value` is more than 1 below `max_value - page`.

### Changes in chat and player

- `ChatField.toggle()`: opens the field, or cancels it when open. It may open at once, because a `Button` fires on release and the bar is above `Typing`. Remove the deferred call and everything about `_chat_button`.
- `ChatField.space_changed(bottom: float)`: the lowest place other controls may reach, 8 above the row. Sent on opening, whenever `follow_keyboard()` changes it, and with `INF` on closing. Not every frame.
- `SpeechBubble.top_margin: float = 0.0`, in view pixels. In `_place()`, take it off the top of `get_viewport_rect()` before converting to game coordinates. Nothing else changes: above or below, `RETURN_ROOM` and keeping inside all use that rectangle.
- `Player.set_bubble_top_margin(margin: float)` passes it on.

Standard way: signals up and calls down, tuning in a `Resource` ([gdscript.md](../../.claude/rules/gdscript.md), from Godot's own guides); tap or drag as in Godot's `ScrollContainer` (above).

### Engine APIs used

- `Control` (`gui_input`, `mouse_filter`, `focus_mode`, `NOTIFICATION_SCROLL_BEGIN`) — https://docs.godotengine.org/en/4.8/classes/class_control.html — with `MOUSE_FILTER_PASS` an event goes on to the parent
- `Node.propagate_notification` — https://docs.godotengine.org/en/4.8/classes/class_node.html — tells the node and all its children
- `BaseButton.pressed` — https://docs.godotengine.org/en/4.8/classes/class_basebutton.html — fires on release by default
- `InputEvent.device`, `DEVICE_ID_EMULATION` — https://docs.godotengine.org/en/4.8/classes/class_inputevent.html — marks mouse events made from touch
- `InputEventScreenTouch` (`index`, `pressed`, `canceled`) — https://docs.godotengine.org/en/4.8/classes/class_inputeventscreentouch.html
- `InputEventScreenDrag` (`index`, `position`) — https://docs.godotengine.org/en/4.8/classes/class_inputeventscreendrag.html
- `RichTextLabel` (`add_text`, `newline`, `remove_paragraph`, `get_paragraph_count`, `get_paragraph_offset`, `get_v_scroll_bar`, `scroll_following`, `vertical_alignment`) — https://docs.godotengine.org/en/4.8/classes/class_richtextlabel.html — `no_invalidate` is for removed paragraphs without unclosed tags
- `DisplayServer.get_display_safe_area` — https://docs.godotengine.org/en/4.8/classes/class_displayserver.html — Android, iOS and macOS only; elsewhere the usable part of the desktop
- `Viewport` (`get_final_transform`, `size_changed`) — https://docs.godotengine.org/en/4.8/classes/class_viewport.html
- `CanvasLayer.layer` — https://docs.godotengine.org/en/4.8/classes/class_canvaslayer.html
- `display/window/ios/suppress_ui_gesture`, `display/window/handheld/orientation` — https://docs.godotengine.org/en/4.8/classes/class_projectsettings.html — both defaults fit: two swipes for the iPhone's own menus, and landscape
- `screen/immersive_mode` (Android export) — https://docs.godotengine.org/en/4.8/classes/class_editorexportplatformandroid.html — hides the phone's bars; for when exports are set up

Checked in Godot 4.8 stable with a throwaway copy, where the docs don't say:

- A `Button` with `MOUSE_FILTER_PASS` fires, and the bar gets the same press, moves and release, in the bar's own coordinates. This holds for mouse, first finger and second finger.
- The bar keeps getting moves after the pointer has left it.
- After `NOTIFICATION_SCROLL_BEGIN` the button does not fire, for mouse, first and second finger, also when the pointer comes back onto it. Without it, a 14-pixel drag that ends on the button fires it.
- A cancelled touch does not fire a button.
- A `TouchScreenButton` under a control on a higher layer still gets the press: pressing the bar over the jump button pressed `jump`. A `VirtualJoystick` there does not. A hidden jump button does nothing.
- A joystick hidden while held still follows its finger, and stops when it lifts. Found while building: hidden in the middle of a touch event it lets go at once, so `test_heights.gd` updates the touch controls deferred.
- Touching or clicking the bar, the list or the chat button leaves the text field editing.
- `RichTextLabel` scrolls by a finger dragged on it, after a short distance.
- With `scroll_following`, the list stays at the bottom through new messages and height changes, also from 0 and for messages added while hidden. Scrolled up, it stays put for new messages. Found while building: at each change of height Godot scrolls up one line, so `place()` puts the scrolling back; and a list that reached its end by growing follows again only after `scroll_following` is set once more.
- `remove_paragraph(0, true)` gave the same text, line positions and scroll as without `true`, over 150 replaced messages with wrapped lines. Lowering the scroll value by the removed height left the read line exactly in place.

### Tuning values

In `ui/top_bar_tuning.tres`:

| Value | Start | Unit |
|---|---|---|
| `bar_height` | 40 | pixels |
| `drag_start` | 12 | pixels of movement |
| `first_height` | 180 | pixels, panel height at the first tap |
| `least_remembered` | 40 | pixels |

In `chat/chat_tuning.tres`:

| Value | Start | Unit |
|---|---|---|
| `panel_messages` | 100 | messages kept |
| `panel_text_size` | 20 | font size |

## Scaling

| What can grow | Expected | 4 times | Breaks first | Built how, and when to switch |
|---|---|---|---|---|
| Messages in the panel | 100, the limit | 400 | laying out all the text again: on every height change while dragging, and on adding if `remove_paragraph()` runs without its second argument | one `RichTextLabel`, oldest removed at the limit. Switch before raising the limit past 400, or when a drag at 100 takes too much of a set frame-time budget: draw only the visible lines, or set `threaded` |

First measurements, from the throwaway copy on the desktop PC. Time for one step, median of 200:

| Step | 100 messages | 400 messages |
|---|---|---|
| Add one, remove the oldest, laying out everything | 1.98 ms | 8.19 ms |
| Add one, remove the oldest with `no_invalidate` | 0.12 ms | 0.26 ms |
| Change the panel height | 0.72 ms | 2.74 ms |

Phones: NOT MEASURED. Many messages per second come with multiplayer; the server's limit per player is in the spec.

**Load test:** `chat/test/test_load_panel.tscn` with a changed copy of `load-test-template.gd` (in the workspace: `.claude/skills/game-plan-task/`). There is one panel; `--count` is the number of messages kept, not the number of panels.

- `duplicate()` the tuning before setting `panel_messages` to the count. Fill the panel to the limit with 80-character messages, and open it at 400 pixels.
- After 60 warm-up frames, measure 200 frames each of: doing nothing; one new message per frame, at the limit; a new panel height every frame, as in a drag; one new message per frame while scrolled up.
- Print per phase: `load: count=%d phase=%s frame_ms median=%.2f p95=%.2f step_ms median=%.3f p95=%.3f memory_mb=%.1f`. `step_ms` is the time of the call and the layout it causes: read `get_content_height()` before stopping the clock.
- Smoke also runs it, headless and for 120 frames. It must not print an error when stopped early.

## Tests first

Both scenes call `push_error()` on a wrong result and finish within 120 frames; split into another `test_` scene if they don't. Headless, the window is 64 by 64 for a view of 1152 by 1152, so read the view size and multiply game pixels by `get_viewport().get_final_transform().get_scale()` for simulated events. Await `physics_frame` right before calling the player's `tick()`, and between a simulated key and the tick that reads it.

`ui/test/test_top_bar.tscn`, functions:

- `is_drag` with 12: (0, 0) → no; (0, 11) → no; (0, 11.9) → no; (0, 12) → yes; (0, -12) → yes; (12, 0) → yes; (9, 9) → yes (12.7); (8, 8) → no (11.3).
- `shown_height` with a bar of 64 (the function takes any), view 648, no inset: -5 → 0; 0 → 0; 180 → 180; 584 → 584; 585 → 584. Limit 560: 584 → 496. Limit 202.5: 180 → 138.5. Limit 50: 180 → 0. Inset 30: 584 → 554.
- `insets`: safe area equal to the window → all 0. Window 844 by 390, scale 0.6, safe from (47, 0), size 750 by 369 → left 78.3, top 0, right 78.3, bottom 35, within 0.1. A safe area larger than the window → all 0.

`ui/test/test_top_bar.tscn`, the bar on the real map, with simulated mouse events:

- Start: height 0, the bar at the top.
- Press, move 11, release on an empty part → a tap: height 180. The same again → 0.
- Press, move 12, release → a drag: height 12, no tap.
- Drag to 300, release → 300. Tap → 0. Tap → 300. Drag to 10, tap, tap → 300.
- Drag far past the bottom → view height minus the bar. Far past the top → 0. Coming back from past a limit, the bar follows again only at the grab point.
- Press on the chat button, move 11, release → `chat_pressed` once, height unchanged. Move 12 → a drag, `chat_pressed` not sent, also when released on the button.
- Mouse events marked `DEVICE_ID_EMULATION` change nothing.
- Focus lost during a press → no tap, and the next press works.
- `set_lowest()` below, at and above the shown height, then `INF` → shrinks, unchanged, unchanged, then the old height again. A drag while limited → the new height stays after `INF`.
- `moved` is sent once per change and not when nothing changed.

`ui/test/test_top_bar.tscn`, with chat, player and touch controls:

- Panel at its largest, open the field → the bar's bottom edge is 8 above the row or higher. `follow_keyboard()` with rising heights → still so each time. Close → largest again.
- Type text, drag and tap the bar → still open, same text. Chat button → closed, nothing sent.
- Bar's bottom edge at the jump button's top → touch controls visible; 1 lower → hidden; back → visible. Typing with the bar at the top → hidden; closing with the bar low → still hidden.

`chat/test/test_chat.tscn`, panel:

- 0 messages → empty. 1 → `You: hi` and one paragraph. 100 → 100. 101 → 100, the first is gone, the last is the newest.
- `[b]hi[/b]` keeps its brackets. An 80-character word in a narrow panel wraps.
- At the bottom, a new message → still at the bottom. Added while closed, then opened → at the bottom.
- Scrolled up below the limit → the scroll value stays. Scrolled up at the limit → the same line at the same place, within 1 pixel. Scrolled to the very top at the limit → no error, value 0.

`chat/test/test_chat.tscn`, existing checks that change:

- The view for the messages starts at the closed bar's bottom edge: `_expect_whole()` and the corner checks use it.
- `_check_flip()`: the band where a message just fits moves down by the bar, so the jump loop goes from about 311 to 341 instead of 270 to 300. Confirm that at least one start in it still flips once, or the check tests nothing. New: player at 146 with one short message → below the player; the same with `top_margin` 0 → above.

## Check table

| Check | How to run it | Passes when | Result |
|---|---|---|---|
| Smoke | `smoke` (project.md) | last line `smoke: pass` | pass (2026-12-29) |
| Functions, bar, panel, typing, messages | part of smoke: `ui/test/test_top_bar.tscn`, `chat/test/test_chat.tscn` | no error printed | pass: 218 checks of the bar, 401 of chat (2026-12-29) |
| Drag and tap with the mouse | play `world/testplay_small_map.tscn`: drag down, let go, drag to both ends, click the bar, drag from the chat button | the bar follows without a gap to the panel, stays, stops at both limits; a click opens and closes; a drag from the button does not open the field | pass with a simulated mouse; by hand: played by the user (2026-12-29) |
| Look | real window, pictures: closed, 1 message, 20 messages with a long one, largest | as the picked mockups; the newest line is next to the bar; no text cut off at the bottom; no empty buttons | pass, from pictures (2026-12-29) |
| List | send messages until it scrolls; wheel, scroll bar; scroll up and send another | newest at the bottom; scrolled up, the view does not move | pass (2026-12-29) |
| Text as typed | send `[b]hi[/b]` and `Tiếng Việt` | shown exactly so in the panel | pass (2026-12-29) |
| Typing with a tall panel | open the panel fully, press Enter, type, drag the bar, send | the bar stays above the field, the text is kept, the panel returns to its height; if dragged, it keeps the new one | pass (2026-12-29) |
| Field above a made-up keyboard | real window, `--resolution 844x390`, panel open: call `follow_keyboard()` with 0, 110, 220 and 260 window pixels, one picture each | field and bar are both fully visible and do not overlap | pass at 0, 110, 220 and 260 (2026-12-29) |
| Messages over the player | send, then walk to the top row; open the panel over the player | below the closed bar; covered by the open panel; drawn behind both | pass (2026-12-29) |
| Walking with the panel open | hold an arrow key while dragging the bar, and with the panel open | the player keeps walking | pass (2026-12-29) |
| Touch controls | real window, not headless, at `--position -6000,-6000`, with joystick and jump button set to always visible for the check: simulated touches | the bar drags and taps with the joystick held by another finger; a third finger on the bar changes nothing; a press on bar or panel over the joystick or jump button moves nothing; both hide and return at the jump button's top edge; dragging the list scrolls it; a cancelled touch is no tap; the chat button opens and cancels the field; nothing stays held after lifting | pass: 29 checks with simulated fingers (2026-12-29) |
| Made-up notch | real window: give the bar and panel insets of 80 left, 30 top, 80 right for the check | button and text are inside, backgrounds reach the left and right edges, the strip above the closed bar has the bar's colour | pass (2026-12-29) |
| Window size | resize the window while the panel is at its largest and while typing | the bar stays on screen and the height returns | pass (2026-12-29) |
| Load, 100 | from the folder that holds `edenia/`: `"$GODOT" --path edenia --position -6000,-6000 --disable-vsync --fixed-fps 60 res://chat/test/test_load_panel.tscn -- --count=100` | numbers recorded for all four phases; budget NOT SET | budget NOT SET. Median ms per step (whole frame): idle 0.00 (0.24), add 0.13 (0.75), height 0.76 (1.38), add scrolled up 0.13 (0.75); 87.0 MB (2026-12-29) |
| Load, 400 | the same with `--count=400` | recorded, and what broke first named; budget NOT SET | budget NOT SET. idle 0.00 (0.24), add 0.25 (0.87), height 2.95 (3.69), add scrolled up 0.25 (0.89); 92.2 MB. Breaks first: laying out all text at a height change (2026-12-29) |
| Idle cost | in the load test's first phase, and by reading the code | the bar and panel have no `_process`; nothing is allocated per frame when nothing moves | pass: no `_process` in the bar or panel (2026-12-29) |
| Real phone: swipe and notch | needs a phone build, which isn't set up. When there is one, on Android with its full-screen setting on, and on iPhone: drag the closed bar down 10 times, tap it, look at the notch side in both landscape directions | the bar opens without the phone's own menu, or the tap does; buttons and text are clear of the notch; until then NOT MEASURED | NOT MEASURED (2026-12-29) |
| Real phone: keyboard with the panel | the same build: open the field with a tall panel, switch keyboards, close it | the bar follows, stays above the field and returns; until then NOT MEASURED | NOT MEASURED (2026-12-29) |
| Existing scenes | play `player/testplay_walk.tscn`; `world/test/test_height_rules.tscn` runs in smoke | unchanged, no error | pass in smoke, no error; `testplay_walk.tscn` not played by hand (2026-12-29) |
| Feature pages | read `ui/AGENTS.md` (new, with its one-line `CLAUDE.md`), `chat/AGENTS.md`, `player/AGENTS.md` and `world/AGENTS.md` against the diff | every line is true after this task; nothing still names the temporary chat button; their Decisions hold this task's rulings | pass (2026-12-29) |
| Mac low-end run | on the Mac: `"$GODOT" --path edenia --rendering-method mobile --single-threaded-scene --frame-delay 20 --resolution 844x390 --max-fps 60 res://world/testplay_small_map.tscn`, dragging the panel with 100 messages | numbers recorded (budget NOT SET), or NOT MEASURED | NOT MEASURED (2026-12-29) |
| Feel | the user plays `world/testplay_small_map.tscn` | the user says yes | pass: approved by the user on desktop, with the bar at 40 (2026-12-29) |
