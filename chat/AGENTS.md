# chat

The player types a message and sees it in a bubble over their head. Earlier messages are in a panel under the top of the screen. While playing together everyone on the map gets them; that part is in [world](../world/AGENTS.md) and [online](../online/AGENTS.md).

## Files

- `chat_field.tscn`, `chat_field.gd`: `ChatField`, the text field with its Send button. Place it in a level.
- `chat_panel.tscn`, `chat_panel.gd`: `ChatPanel`, the list of the last 100 messages. Place it in a level.
- `speech_bubble.tscn`, `speech_bubble.gd`: `SpeechBubble`, shows the last few messages for a time and keeps them on the screen. The player, each other player and each NPC have one.
- `chat_message.gd`: `ChatMessage.clean()`, the rules for a message's text. No nodes, so a server can run it.
- `chat_tuning.gd` / `chat_tuning.tres`: message length, number of messages over a head and in the panel, bubble times and width, how far outside the screen a bubble still shows, and text sizes. Change numbers here, never in code.
- `sprites/`: `bubble.png` and `bubble_tail.png` are the drawn bubble, enlarged 4 times without smoothing. Another drawing of the same sizes can replace them; its left and right side must mirror each other, or a check fails. `chat_button.png`, shown in the [top bar](../ui/AGENTS.md), is a placeholder.
- `test/test_chat.tscn`, `test/test_chat.gd`: automatic checks with simulated keys and the real player. A wrong result prints an error. Touch isn't covered: it needs a real window.
- `test/test_load_panel.tscn`, `test/test_load_panel.gd`: load test of the panel; `--count` is the number of messages kept. Run from the folder that holds `edenia/`: `"$GODOT" --path edenia --position -6000,-6000 --disable-vsync --fixed-fps 60 res://chat/test/test_load_panel.tscn -- --count=100`.

## How it works

- Open: the `chat` action (keypad Enter, and a key the player can change, Enter at the start: [settings](../settings/AGENTS.md)) from unhandled key input, or `toggle()`, which the chat button in the top bar calls. Send: Enter or Send. Cancel: Esc, a touch outside the row, or closing the phone's keyboard, or `toggle()` again. A mouse click outside does nothing.
- A talk with an NPC: `open_talk(name)` opens the same field with the name and an End button. Sending reports `talk_message_posted` and keeps it open; only End, Esc, `toggle()` or `set_enabled(false)` close it, and `talk_ended` follows. `set_can_send(false)` keeps the text while a reply is awaited.
- `set_enabled(false)` throws the text away and keeps the field closed, whatever is pressed. The menu needs it.
- If the chat key is a letter, that press doesn't end up in the text, because the field opens from it. Enter always sends, whatever the chat key is.
- A key held since before the field opened keeps repeating. Those repeats are dropped until the next new key press, or its letter would end up in the text.
- `ChatField` reports `typing_changed`, `message_posted(sender_id, text)` and `space_changed(bottom)`: how far down other controls may reach. It never refers to the player, the panel or the top bar: the scene that holds them connects them (`world/level_hud.gd`).
- `_open` decides everything and is set before the field is touched, because hiding the field also reports the end of editing.
- The field starts editing explicitly. With a direction held, Godot focuses a `LineEdit` without starting to edit, so a walking player could not type.
- While open, the row follows the height of the phone's keyboard every frame. That height is in window pixels, so it is divided by the view's scale.
- Up to 3 messages show at once, newest at the bottom, each with its own time. One more pushes out the oldest. The boxes are made once and reused.
- A new message stays unseen until a later frame, because Godot works out the height of wrapped text at the end of the frame.
- The bubble's position is where the tail ends. Without room above and with more below, the messages go below the player, with the tail on top. They return only with 40 pixels to spare, so a jump can't flip them back and forth.
- Near the sides each box moves inward, and the tail stays with the player as far as the box's corners allow.
- The bubble is on the game's own canvas with `z_index` 100: in front of the map and players, behind on-screen controls, which are on higher layers.
- `hold(text)` shows a text without an end time, and called again changes it in place; `let_go()` takes it away, `release()` lets it go after its time, and `hush()` takes everything away. A changed text may have a wrong size for one frame, because hiding it at every word would flicker.
- A head outside the screen keeps its bubble at the edge up to `edge_reach`, 2 squares. Further away the bubble is made see-through, not hidden, so its time goes on and it comes back when the head does.
- `top_margin` is the height of the closed top bar. The messages treat its bottom edge as the top of the screen.
- The panel goes where `place()` puts it; a height of 0 hides it. Text is added with `add_text()`, never `append_text()` or `text`, which can read formatting codes.
- At the limit, `remove_paragraph(0, true)` takes out the oldest message. Without `true`, Godot lays out the whole list again.
- While the player has scrolled up, the lines being read stay in place. Godot moves them when the oldest message goes and at each change of height, so the panel puts the scrolling back.

## Used by other features

- `player/` holds the bubble and shows a text with `say()` ([its page](../player/AGENTS.md)).
- `world/level_hud.tscn` holds the `ChatField` and the `ChatPanel`, and connects them ([its page](../world/AGENTS.md)).
- [npc](../npc/AGENTS.md) has a bubble of its own width per NPC, and talks through the `ChatField`.
- The panel uses `SafeArea` of [ui](../ui/AGENTS.md).

## Decisions

- Enter opens at the start and always sends; opening is its own input action ([0003](../docs/adr/0003-chat-input-action.md)). Cost if wrong: players relearn a key. (2026-12-29)
- The player stands still while typing; 80 characters; 5 seconds and a 0.5 second fade; 240 pixels wide. Cost if wrong: a changed number. (2026-12-29)
- Up to 3 messages stack, newest at the bottom, after the user played it with one. Cost if wrong: one number. (2026-12-29)
- Near the top of the screen the messages go below the player with the tail on top, so they don't cover the head. Cost if wrong: remove the choice of side. (2026-12-29)
- Bubble text size 20. Readable on a phone and still compact. Cost if wrong: one number. (2026-12-29)
- The bubble is a drawing that stretches to fit the text. Cost if wrong: replace two pictures. (2026-12-29)
- The panel keeps 100 messages, shown as `You: text` alone and with the player's name while together, and saves nothing. Kept over 300, which makes each step of a drag about 3 times slower. Cost if wrong: one number. (2026-12-29)
- The open panel covers messages over the player; they only stay clear of the closed bar. A player just below an open panel can have a hidden message. Cost if wrong: send the bar's position to the bubble. (2026-12-29)
- Default: a new message, also the player's own, doesn't interrupt reading further up. Cost if wrong: one condition. (2026-12-29)
- Default: panel text size 20 on a background of 85% strength. Cost if wrong: one number each. (2026-12-29)
- Not checked on a phone yet; the user tests that later. Cost if wrong: rework of the field if a phone's keyboard covers it. (2026-12-29)
- Default: a finger that stays on the joystick while typing walks on after closing, like a held arrow key. Cost if wrong: code that tracks that finger. (2026-12-29)
- Esc while typing only closes the field; the menu button and Start close it and open the menu. The text is thrown away each time. Cost if wrong: keep the text for the next time. (2026-12-29)
- In a talk the same field stays open, with the name on the left and End on the right. Cost if wrong: a field of its own for talks. (2026-12-30)
- A bubble stays at the edge for speakers up to 2 squares outside the screen; further away only the panel has the message. Cost if wrong: one number. (2027-01-02)

## Scaling

Each player has 3 reused boxes, idle while hidden, so bubbles do not grow. Script cost per frame on the desktop PC: about 2.5 microseconds with 1 message showing, 4.5 with 3. Frame time on phones: NOT MEASURED. Three long messages with the player halfway up the screen fit on neither side and cover part of the player. Many players talking at once: measured in [world](../world/AGENTS.md).

The panel grows to its limit of 100 messages. Time for one step on the desktop PC, median, with messages of 80 characters:

| Step | 100 messages | 400 messages |
|---|---|---|
| Add one, remove the oldest | 0.13 ms | 0.25 ms |
| Change the height, as in a drag | 0.76 ms | 2.95 ms |

Changing the height breaks first, because Godot lays out all the text again. Before raising the limit past 400, draw only the visible lines or set `threaded`. Phones: NOT MEASURED.
