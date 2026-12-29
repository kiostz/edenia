# Task 03: the player types a message and sees it in a bubble over their head

**State:** done
**Date:** 2026-12-29
**Size:** slice 1 of [Chat and top bar](../specs/2026-12-29-chat-and-top-bar.md)
**Read first:** `AGENTS.md`; `.claude/rules/` (`gdscript.md`, `scenes.md`, `performance.md`, `architecture.md`); the spec above; [ADR 0003](../adr/0003-chat-input-action.md); [ADR 0001](../adr/0001-jump-input-action.md); `player/AGENTS.md`, `player/player.gd`, `player/player.tscn`; `world/AGENTS.md`, `world/testplay_small_map.tscn`; `project.godot`

## Behaviour

"Pixels" means game pixels in the 1152 by 648 base window, unless it says window pixels.

Typing:

1. Enter or keypad Enter opens an empty text field at the bottom of the screen, ready to type in. On touch, the chat button does.
2. Enter in the field, or its Send button, sends the message and closes the field.
3. Esc closes the field and throws the text away. On touch, tapping outside the field or closing the phone keyboard does the same.
4. The field takes at most 80 characters. More are not accepted, typed or pasted.
5. A line break or tab, which only a paste can bring, never reaches the bubble: `clean()` turns it into a space, unless the field already dropped it. Spaces at both ends are removed. If nothing is left, nothing is sent and the field closes.
6. While the field is open the player stands still and ignores keys, gamepad, joystick and jump button. A jump already in the air finishes. The game keeps running.
7. When the field closes, keys still held move the player again. Jumping needs a new press.
8. On touch, the joystick and jump button are hidden while the field is open.
9. The field sits just above the phone keyboard and follows it while the keyboard moves.

Bubble:

10. A sent message shows in a drawn bubble centred above the player's head, with a small tail. It is as wide as its text, up to 240 pixels; longer text wraps and the bubble grows upward. A long word without spaces is broken.
11. It stays for 5 seconds, then fades out over 0.5 seconds. Up to 3 messages stack, newest at the bottom, each with its own time. A fourth pushes out the oldest.
12. It rises with the drawing during a jump and when standing on an object.
13. It is drawn in front of the map and all players, and behind on-screen controls.
14. It stays fully on screen: near the sides it moves inward. Without room above the head, the messages go below the player with the tail on top.
15. Text is shown exactly as typed: `[b]hi[/b]` shows its brackets.

Edges:

- Holding Enter: opens the field once. It doesn't send, close or flicker. Holding the Enter that sends doesn't reopen it.
- Enter and a movement key together: the field opens and the player stops on the next physics tick.
- Keys pressed or released while typing: after closing, only keys really held count.
- A finger still on the joystick when the field opens: the walk stops. After closing, a finger that never left the joystick walks on, like a held key. Send and tapping outside work while that finger is still down.
- Mouse click outside the field on desktop: nothing happens, the text stays.
- Tab, Up and Down in the field: the field keeps the typing.
- Player beside a wall, on an object or in the air: typing and the bubble work the same.
- Interrupted, pause, scene change: the game has no damage, pause menu or scene change yet. Nothing to handle.
- Phone app sent to the background while typing: the keyboard closes, so the text is thrown away.

## Controls

| | Desktop | Touch |
|---|---|---|
| Open chat | Enter, keypad Enter | chat button, top right corner, shown only on touch screens |
| Send | Enter, keypad Enter, or click Send | Send button, or the keyboard's Enter |
| Cancel | Esc | tap outside the field, or close the keyboard |

No gamepad button (ADR 0003).

## Art, sound and saving

- Chat button: placeholder, `chat/sprites/chat_button.png`, a plain white rounded square of 64 by 64 with a dark speech bubble on it.
- Bubble: a drawing stretched to fit the text: cream inside, brown outline, pink corner accents. Two pictures, already in the `Samples/chat/` folder (outside the repo, beside the `edenia/` project folder), drawn at the character's pixel size, where 1 drawn pixel is 4 game pixels:
  - `bubble.png`, 16 by 16: the body without a tail. The outer 5 pixels on each side are the border: corners are never stretched, sides stretch along their length, and the 6 by 6 middle stretches both ways. So decoration belongs in the corners.
  - `bubble_tail.png`, 5 by 3: the tail, pointing down. Its top row covers the body's bottom outline, so the two look joined.
- Both are enlarged 4 times without smoothing (64 by 64, and 20 by 12) and saved in `chat/sprites/`. Another drawing of the same sizes can replace them later with no code change.
- Bubble text: dark (`#2C2C2C`), centred, 12 from the bubble's edges.
- Text field and Send: drawn with Godot style boxes, no pictures.
- Font: Godot's built-in one. It draws Vietnamese letters; Chinese and emoji came from the PC's own fonts, so phones may differ.
- Sound: none.
- Saved: nothing.

## Not in this task

- The top bar, the chat panel and its load test: task 04 in `docs/plan.md`. The chat button moves into the bar there.
- Sending to other players, names, muting and word filters: with multiplayer. No network code here.
- A phone build. The user will test on a phone later, when they choose to.
- Chat in `player/testplay_walk.tscn`.

## How others do it

- [Godot forum, covered text field](https://forum.godotengine.org/t/virtual-keyboard-covering-lineedit/66623) (forum, 4.2 and later): one user divides the keyboard height by the screen scale and moves the field up, and says it works for them. We take it. No fix there is confirmed by others.
- [Godot forum, keyboard height on iPhone](https://forum.godotengine.org/t/the-correct-keyboard-height-cannot-be-obtained-while-the-keyboard-is-rising-on-ios/129057) (forum, 4.5.1): Android reports heights in between while the keyboard opens; iPhone reports 0 and then the final height. We read the height every frame while the field is open.
- [Godot forum, wrong height](https://forum.godotengine.org/t/displayserver-virtual-keyboard-get-height-returns-incorrect-value/698) (forum, 2023): two devices report it 54 and 63 too low. Not solved there; the phone check looks for it.
- [Godot forum, walking on after chat](https://forum.godotengine.org/t/keyboard-input-while-using-chiense-input-method-seems-remaining-in-the-input-poll-after-submission/76739) (forum, macOS, 4.2 and 4.3): after typing Chinese, a key counts as held and the character keeps walking. No confirmed fix. A Mac check looks for it.
- [Roblox bubble chat](https://create.roblox.com/docs/chat/bubble-chat.md) (platform docs): text size 16, up to 3 bubbles, 30 seconds. We take up to 3 light bubbles with dark text, and a shorter time because the panel will keep the text.
- [Xbox text guideline](https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/101) (platform docs): 18 pixels at 1080p on PC, and more on phones as the screen gets sharper. Size 20 meets the PC number. By our estimate it is below the phone number.
- [Minecraft chat](https://minecraft.wiki/w/Chat) (community wiki): opens with T, Enter or a touch button. We take Enter and a touch button.

## Decisions

Ruled in the spec, with their costs there: Enter opens and sends (ADR 0003); the player stands still; 80 characters; 5 seconds and a 0.5 second fade; 240 pixels wide; Esc and tapping outside cancel; touch controls hidden while typing.

- Ruled: bubble text size 20 ([mockup](../mockups/2026-12-29-bubble-text-size.html)) — readable on a phone and still compact — one number (2026-12-29)
- Ruled: no phone check in this task; the user tests on a phone later, when they choose to — not now — the field may need rework if a phone keyboard covers it (2026-12-29)
- Ruled: the bubble is a drawing that stretches to fit the text, and the one in `Samples/chat/` is used — the user picked it from a picture made in Godot — replace two pictures (2026-12-29)
- Ruled after the first play test: up to 3 messages stack with the newest at the bottom — one number (2026-12-29)
- Ruled after the first play test: near the top of the screen the messages go below the player with the tail on top — remove the choice of side (2026-12-29)
- Ruled after the first play test: the right corners of the bubble mirror the left ones. Fixed in `chat/sprites/bubble.png` only; the picture in `Samples/chat/` still has the fault (2026-12-29)
- Default: below the player the newest message is still the last one, so the tail touches the oldest.
- Default: a finger that stays on the joystick while typing walks on after closing, like a held arrow key.
- Default: the temporary chat button shows on touch screens only, like the jump button.
- Default: the Send button is part of the field on desktop too.
- Default: a mouse click outside keeps the field open; only a touch outside cancels.
- Default: chat is added to `world/testplay_small_map.tscn` only, because it has jumping, objects and both touch controls.
- Default: the text field uses text size 24 and is 64 pixels high, for fingers.
- Default: the field's right-click menu is off. Ctrl+V still pastes.
- Default: the bubble's tail stays under the head when the bubble moves inward, as far as the bubble's corners allow.

## Build

### Files

| File | Job |
|---|---|
| `project.godot` | adds the `chat` action: Enter and keypad Enter, as physical keys. Add it in the editor or with a one-off script that saves the project settings, not by typing the events by hand |
| `chat/chat_tuning.gd`, `.tres` | new `ChatTuning` (`Resource`) with the values below |
| `chat/chat_message.gd` | new `ChatMessage`: `static func clean(text: String, max_length: int) -> String`. No nodes, so a server can use it later |
| `chat/chat_field.tscn`, `.gd` | new `ChatField`: the field, Send, the temporary chat button, opening and closing, following the keyboard |
| `chat/speech_bubble.tscn`, `.gd` | new `SpeechBubble`: shows a text for a time, stays on screen |
| `chat/sprites/chat_button.png` | placeholder picture |
| `chat/sprites/bubble.png`, `bubble_tail.png` | the two pictures from `Samples/chat/`, enlarged 4 times |
| `chat/test/test_chat.tscn`, `.gd` | automatic checks |
| `chat/AGENTS.md`, `chat/CLAUDE.md` | the new feature's page; `CLAUDE.md` holds only `@AGENTS.md` |
| `player/player.gd`, `player.tscn` | gets the bubble, `say()` and `set_controls_enabled()` |
| `player/AGENTS.md` | updated for the bubble and the controls switch, linked to `chat/AGENTS.md` |
| `world/testplay_small_map.tscn`, `world/test_heights.gd` | gets the `ChatField`; the new script on the root connects it to the player and the touch controls |
| `world/AGENTS.md` | its line on `testplay_small_map.tscn` names the chat and the new script |

### How the parts connect

Signals go up, calls go down. `chat/` never refers to the player.

`ChatField` signals:

- `typing_changed(typing: bool)`: sent when the field opens and when it closes.
- `message_posted(sender_id: int, text: String)`: the one signal the spec asks for. The text is already cleaned. `sender_id` comes from a variable on `ChatField` that is 1, the number for the local player until multiplayer sets real ones.

`world/test_heights.gd`, on the root `TestHeights`:

- `typing_changed` → `player.set_controls_enabled(not typing)` and `touch_controls.visible = not typing`
- `message_posted` → `player.say(text)`. There is one player, so it doesn't look at `sender_id`.

`Player`:

- `say(text: String) -> void` → `SpeechBubble.show_message(text)`. Neither knows where the text came from.
- `set_controls_enabled(enabled: bool) -> void`. While off, `_physics_process` calls `tick(delta, Vector2.ZERO, false)` instead of reading `Input`. `tick()` still runs, so a jump finishes and the standing animation plays.
- `tick()` also moves the bubble up by `motion.feet`, beside the line that raises the sprite.

### ChatField scene

```
ChatField (CanvasLayer, layer 2, chat_field.gd)
  ChatCorner (Control anchored top right, ignores the mouse)
    ChatButton (TouchScreenButton, touch screens only, no action, 16 from both edges)
  Typing (Control, full screen, stops the mouse, no focus, hidden while closed)
    Row (HBoxContainer, 720 wide, 64 high, centred, 16 above the bottom)
      Field (LineEdit, fills the row)
      Send (Button, 112 wide, no focus)
```

`Typing` is the area outside the field: the row lies on top of it, so only presses outside reach it. The row is 720 wide so its ends stay clear of a phone's camera notch.

`LineEdit` settings: `max_length` from the tuning, `context_menu_enabled` off, `keep_editing_on_text_submit` off, `virtual_keyboard_enabled` and `virtual_keyboard_show_on_focus` on (both default).

### Opening and closing

One variable, `_open`, decides everything. Set it before touching the field, because hiding the field sends `editing_toggled(false)`.

| Event | While closed | While open |
|---|---|---|
| `chat` action in `_unhandled_key_input`, not a repeat | open, mark the event as handled | ignore |
| chat button pressed | open | ignore |
| `text_submitted`, or Send pressed | ignore | send, close |
| `editing_toggled(false)` (Esc) | ignore | cancel |
| touch pressed on `Typing` | can't happen | cancel |
| keyboard height was above 0 and is now 0 | can't happen | cancel |

- Open: `_open = true`, clear the text, hide the chat button, show `Typing`, `grab_focus()` on the field, start `_process`, send `typing_changed(true)`.
- Close: `_open = false`, hide `Typing`, show the chat button, stop `_process`, hide the phone keyboard, send `typing_changed(false)`.
- Send: clean the text; close; if the text isn't empty, send `message_posted`.
- Use `event.is_action_pressed(&"chat")`: it is false for repeats. Never poll `Input` for it (ADR 0003).
- **The chat button opens the field with `call_deferred()`.** Opened at once, the same touch also lands on `Typing` and closes the field again.
- For the touch outside, react only to a pressed `InputEventScreenTouch` in `Typing`'s `gui_input`. The mouse event Godot makes from a touch is ignored.

### Following the phone keyboard

While open, `_process` calls `follow_keyboard(DisplayServer.virtual_keyboard_get_height())`. The checks call `follow_keyboard()` with made-up heights.

The height is in window pixels, so it is divided by the vertical scale of `get_viewport().get_final_transform()`:

`row_top(view_height, keyboard, scale) = max(0, view_height - row_height - gap)` where, with no keyboard, `gap` is 16; with one, `gap = keyboard / scale + 8`.

Make it a static function without nodes. Example: a window of 844 by 390 has scale 0.602 and a view height of 648. A keyboard of 220 gives a row top of about 210.5.

### SpeechBubble scene

```
SpeechBubble (Node2D, z_index 100, speech_bubble.gd, hidden)
  Box (PanelContainer, ignores the mouse)
    Text (Label, wrap mode WORD_SMART, ignores the mouse)
  Tail (Sprite2D)
```

`Box` uses a `StyleBoxTexture`: `texture_margin` 20 on all sides, `content_margin` 12, stretch mode on both axes (the default). `Box` and `Tail` use the nearest texture filter, `Text` the linear one. The tail starts 4 pixels above the box's bottom edge, is drawn after the box, and keeps 20 pixels from the box's left and right edge.

It is a child of `Player` at (0, -66): the drawn head reaches 58 above the player's origin when standing and 62 in the jump pictures. That point is where the tail ends. `z_index` 100 puts it above the sorted map and players. It stays on the game's own canvas, so on-screen controls, which are on higher layers, are in front.

- Three boxes are made in `_ready()` from `Box` and reused; the oldest makes room for a fourth message. The tail hangs from the newest message above the player and from the oldest below. `below` (74, set in `player.tscn`) is how far under the bubble's position the tail ends when the messages are below. They go back up only with 40 pixels to spare, more than a jump, so a jump can't flip them back and forth.
- `show_message(text)`: an empty text does nothing. Otherwise take a box, set its text, set the label's minimum width to the smaller of the text's width in one line and 240 minus the margins, start its time, start `_process`.
- **Size comes one frame late.** Godot works out a wrapped label's height at the end of the frame; asked at once, it gave 1966 instead of the right height, 137. So keep that box unseen (`modulate.a = 0`) until the next `_process`, call `reset_size()` on `Box` there, and then show it. Do this for a replaced message too.
- `_process(delta)` calls `advance(delta)`, which adds to the age, sets the strength, and places the box. At strength 0 it hides the bubble and stops `_process`. The age starts to count when the bubble is first shown.
- `static func strength(age, time, fade) -> float`: 1 up to and including `time`, then falls evenly to 0 at `time + fade`. With `fade` 0 it goes straight to 0 after `time`.
- `static func kept_inside(wanted: Rect2, screen: Rect2) -> Vector2`: the nearest position where the whole bubble, tail included, is on the screen.
- The screen in game coordinates is `get_canvas_transform().affine_inverse() * get_viewport_rect()`, so a camera added later keeps working.

Standard way: signals up and calls down, and tuning values in a `Resource` ([gdscript.md](../../.claude/rules/gdscript.md), from Godot's own guides); opening from unhandled input ([Godot input docs](https://docs.godotengine.org/en/4.8/tutorials/inputs/inputevent.html)).

### Engine APIs used

- `Node._unhandled_key_input` and the input order — https://docs.godotengine.org/en/4.8/tutorials/inputs/inputevent.html — called only for keys no control used
- `InputEvent.is_action_pressed` — https://docs.godotengine.org/en/4.8/classes/class_inputevent.html — repeats don't count unless asked for
- `LineEdit` (`max_length`, `text_submitted`, `editing_toggled`, `context_menu_enabled`, `virtual_keyboard_show_on_focus`) — https://docs.godotengine.org/en/4.8/classes/class_lineedit.html — text over the limit is cut off, pasted text too; Enter and Esc end editing; `grab_focus()` starts it
- `DisplayServer.virtual_keyboard_get_height`, `virtual_keyboard_hide` — https://docs.godotengine.org/en/4.8/classes/class_displayserver.html — pixels, 0 when hidden; on Android 7 and 8 it can be 0 the first time the keyboard opens
- `Viewport.get_final_transform` — https://docs.godotengine.org/en/4.8/classes/class_viewport.html — holds the window's scale
- `Label.autowrap_mode` — https://docs.godotengine.org/en/4.8/classes/class_label.html — the height grows with the wrapped text
- `TextServer.AUTOWRAP_WORD_SMART` — https://docs.godotengine.org/en/4.8/classes/class_textserver.html — wraps between words and breaks a word that doesn't fit
- `StyleBoxTexture` (`texture_margin_*`, `content_margin_*`) — https://docs.godotengine.org/en/4.8/classes/class_styleboxtexture.html — cuts the picture into 3 by 3 parts and fully stretches only the middle one
- `Font.get_string_size` — https://docs.godotengine.org/en/4.8/classes/class_font.html — the text's width in one line; pass the font size
- `Control.reset_size`, `mouse_filter`, `focus_mode` — https://docs.godotengine.org/en/4.8/classes/class_control.html — shrinks to the smallest size that fits; a control that ignores the mouse ignores touch too
- `CanvasItem.z_index`, `get_canvas_transform` — https://docs.godotengine.org/en/4.8/classes/class_canvasitem.html — higher is drawn in front
- `CanvasLayer.layer` — https://docs.godotengine.org/en/4.8/classes/class_canvaslayer.html — the game itself is layer 0; two layers with the same number have no fixed order
- `TouchScreenButton` — https://docs.godotengine.org/en/4.8/classes/class_touchscreenbutton.html — works while another finger is down

Checked in Godot 4.8 stable with a throwaway copy, where the docs don't say:

- A 16 by 16 stand-in drawing enlarged 4 times, with these margins and size 20 text, gave 43 by 52 for `hi` and 240 by 145 for 80 characters (4 lines). Corners stayed sharp.
- `text_submitted` arrives before `editing_toggled(false)`, so a sent message is not mistaken for a cancelled one.
- Repeats of a held Enter don't submit the field and don't reopen it.
- Keys typed in the field still set `Input` actions: Space presses `jump`. That is why the player's controls are switched off.
- Hiding the layer releases the jump button, but not the joystick: its actions end when the finger lifts, also while hidden.
- A `LineEdit` that gets focus while a direction is held doesn't start editing. Call `edit()`.
- With another finger down, a `Button` works, and a touch outside arrives as `InputEventScreenTouch` without a mouse event.
- The touch that presses a `TouchScreenButton` also reaches a control shown in that same moment. Opened deferred, it does not.
- Clicking a control without focus doesn't end the typing.
- Without a window (`--headless`), key checks work, touch checks don't, and the view is 1152 by 1152. Read the view size in checks; don't assume 648.

### Tuning values (in `chat/chat_tuning.tres`)

| Value | Start | Unit |
|---|---|---|
| `max_length` | 80 | characters |
| `bubble_count` | 3 | messages over one head at once |
| `bubble_time` | 5 | seconds at full strength |
| `bubble_fade` | 0.5 | seconds |
| `bubble_max_width` | 240 | pixels, margins included |
| `bubble_text_size` | 20 | font size |

## Scaling

| What can grow | Expected | 4 times | Breaks first | Built how, and when to switch |
|---|---|---|---|---|
| Bubbles on screen | 1 | 4 | overlap in a crowd, then text layout | three reused boxes per player, not processing while hidden. The load test comes with multiplayer, when the number of players is known (spec) |
| Characters in a message | up to 80 | none, the limit stops it | the bubble's height | fixed limit in the tuning |

No load test here: one player has three boxes, and new messages reuse them. Messages are not kept, so nothing piles up. The panel in task 04 keeps 100 messages and has the load test.

## Tests first

`chat/test/test_chat.tscn` calls `push_error()` on a wrong result and finishes within 120 frames. It calls `advance()` and `tick()` with chosen times instead of waiting. Call the player's `tick()` right after `await physics_frame`, or it moves by the wrong distance.

Functions, no scene needed:

- `clean`: empty → empty; 1 character → same; 80 → same; 81 → the first 80; only spaces → empty; `"  hi  "` → `hi`; a line break or tab in the middle → a space; `[b]hi[/b]` → same.
- `strength` with 5 and 0.5: age 0 → 1; 5 → 1; 5.25 → 0.5; 5.5 → 0; 9 → 0. With fade 0: age 5 → 1; 5.01 → 0.
- `kept_inside`: in the middle → unchanged; past the left, right, top and bottom edge → touching that edge; past a corner → touching both; exactly on an edge → unchanged.
- `row_top`: view 648, scale 1: keyboard 0 → 568; 300 → 276. Scale 0.602, keyboard 220 → 210.5 within 0.5. A keyboard taller than the view → 0.

Field, with simulated keys:

- Enter → open, empty and editing. Keypad Enter → the same.
- Enter with 5 repeats, then release → open once, nothing sent, still open.
- Type `a`, Enter with 5 repeats → one message `a`, closed, not reopened.
- 81 typed characters → the field holds 80, and 80 are sent.
- Spaces only, Enter → closed, nothing sent.
- Type, Esc → closed, nothing sent. Open again → empty.
- Each opening and closing sends `typing_changed` exactly once.
- `follow_keyboard`: 0, 100, 300, 300 → still open and the row above it each time; then 0 → closed, nothing sent. Only zeros → stays open.

Player and bubble, with the real player:

- While typing, hold the arrow keys and press Space → the position and feet stay the same for 10 ticks.
- Open the field in the middle of a jump → the player lands at 0 and doesn't move sideways.
- Close with Right still held → the player moves right. Close with Space still held → no jump. Press Space again → jump.
- `say("hi")` → the bubble is visible with that text. After 5.5 seconds → hidden and not processing.
- `say()` again while the first message fades → both show, the newer at full strength below; each is gone 5.5 seconds after it appeared.
- Four messages → the last three, newest at the bottom. Two in the same frame → both show.
- Player near the top → messages below, tail on top, player not covered; back above once there is room. A jump flips them at most once.
- The bubble picture equals its mirror image.
- 80 times `a` → no wider than 240 and more than one line. `hi` → narrower than 80 pixels.
- At the top of a jump and standing on an object → the bubble is higher by the feet height.
- Player in each corner of the view → the whole bubble is inside it.

If these need more than 120 frames together, split them into a second `test_` scene.

## Check table

| Check | How to run it | Passes when | Result |
|---|---|---|---|
| Smoke | `smoke` (project.md) | last line `smoke: pass` | pass (2026-12-29) |
| Functions, field, player and bubble | part of smoke: `chat/test/test_chat.tscn` | no error printed | pass, 365 checks. They found that opening the field while walking left it not ready to type; fixed in `chat_field.gd` |
| Send and cancel | play `world/testplay_small_map.tscn`: Enter, type, Enter; then Enter, type, Esc; then click Send | the first and last show a bubble, the second shows none | pass with simulated keys and mouse; the user plays it under Feel |
| Holding Enter | real window: hold Enter for 2 seconds with the field closed, then with text in it | it opens once and stays; then it sends once and stays closed | pass (simulated repeats for 2 seconds each) |
| Paste | copy 100 characters over two lines, Ctrl+V in the field, Enter | at most 80 characters show, with no line break kept from the paste | pass for two lines inserted into the field: 80 characters, the break became a space. Ctrl+V itself: not run, it would overwrite the user's clipboard |
| Standing still | hold an arrow, press Enter, type words with spaces, use the arrows in the text | the player doesn't move or jump until the field closes | pass |
| Mouse, Tab, Up and Down | with text in the field, click the map and press each key | the field stays open with its text | pass |
| Bubble look | real window, pictures of 2, 20 and 80 characters, a long word, `[b]hi[/b]` and `Tiếng Việt` | text is size 20 as in the picked mockup; the corners look the same at every size and the tail looks joined; no text cut off; brackets show; no wrong-size flash in the first frame | pass, also stacked and below the player |
| Jump with a bubble | send, then jump, then stand on a table | the bubble rises and lands with the drawing | pass in `chat/test/test_chat.tscn` (at the top of a jump and on the long table) |
| Screen edges | send, then walk to all four edges and corners | the whole bubble stays visible | pass |
| Drawing order | send behind the wall, the sign and the mailpost, and under the jump button | in front of every object, behind the button | pass |
| Touch controls | real window, not headless, at `--position -6000,-6000`, with the chat button set to always visible for the check: simulated touches | one tap on the chat button opens the field and it stays open, also while the joystick is held; the walk stops, joystick and jump button hide; Send works; a touch outside cancels; after closing nothing stays held | pass; nothing stays held once the finger lifts |
| Field above a made-up keyboard | real window, `--resolution 844x390`: call `follow_keyboard()` with 0, 110, 220 and 260 window pixels, one picture each | the row is fully visible and ends above that height each time | pass: the row ends at least 5 window pixels above each height |
| Real phone keyboard | needs a phone build, which isn't set up. When there is one: open the field on Android and iPhone, watch it while the keyboard opens, switch keyboards, close it with the phone's back button, send with the keyboard's Enter | the field is never covered, closing cancels, Enter sends, the text field's row is clear of the notch; until then NOT MEASURED | NOT MEASURED |
| Typing with an input method on the Mac | on the Mac: type Vietnamese and Chinese with the system's own input method, then send while the player was walking | Enter that only confirms a word doesn't send; the player doesn't walk on after closing; NOT MEASURED on this PC | NOT MEASURED |
| Script cost of a visible bubble | time `advance()` over 10,000 calls with `Time.get_ticks_usec()` | microseconds per call recorded; budget NOT SET | desktop PC: 2.5 microseconds per call with 1 message, 4.5 with 3; budget NOT SET |
| Load | none | nothing grows here; see Scaling | none needed |
| Existing scenes | play `player/testplay_walk.tscn`; `world/test/test_height_rules.tscn` runs in smoke | walking is unchanged, Enter does nothing there, no error | pass |
| Feature page | read `chat/AGENTS.md`, `player/AGENTS.md` and `world/AGENTS.md` against the diff | every line is true after this task, and their Decisions hold this task's rulings | pass |
| Mac low-end run | on the Mac: `"$GODOT" --path edenia --rendering-method mobile --single-threaded-scene --frame-delay 20 --resolution 844x390 --max-fps 60 res://world/testplay_small_map.tscn`, with a bubble showing | numbers recorded (budget NOT SET), or NOT MEASURED | NOT MEASURED |
| Feel | the user plays `world/testplay_small_map.tscn` | the user says yes | pass: approved by the user on desktop (2026-12-29) |
