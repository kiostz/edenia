# chat

The player types a message and sees it in a bubble over their head. Messages stay on this device; there is no network code yet.

## Files

- `chat_field.tscn`, `chat_field.gd`: `ChatField`, the text field with its Send button, and the temporary chat button for touch screens. Place it in a level.
- `speech_bubble.tscn`, `speech_bubble.gd`: `SpeechBubble`, shows the last few messages for a time and keeps them on the screen. The player scene has one.
- `chat_message.gd`: `ChatMessage.clean()`, the rules for a message's text. No nodes, so a server can run it.
- `chat_tuning.gd` / `chat_tuning.tres`: message length, number of messages, bubble times, width and text size. Change numbers here, never in code.
- `sprites/`: `bubble.png` and `bubble_tail.png` are the drawn bubble, enlarged 4 times without smoothing. Another drawing of the same sizes can replace them; its left and right side must mirror each other, or a check fails. `chat_button.png` is a placeholder.
- `test_chat.tscn`, `test_chat.gd`: automatic checks with simulated keys and the real player. A wrong result prints an error. Touch isn't covered: it needs a real window.

## How it works

- Open: the `chat` action (Enter, keypad Enter) from unhandled key input, or the chat button. Send: Enter or Send. Cancel: Esc, a touch outside the row, or closing the phone's keyboard. A mouse click outside does nothing.
- `ChatField` reports `typing_changed` and `message_posted(sender_id, text)`. It never refers to the player: the scene that holds both connects them (`world/test_heights.gd`).
- `_open` decides everything and is set before the field is touched, because hiding the field also reports the end of editing.
- The field starts editing explicitly. With a direction held, Godot focuses a `LineEdit` without starting to edit, so a walking player could not type.
- The chat button opens the field deferred. Opened at once, the same touch would land outside the field and close it.
- While open, the row follows the height of the phone's keyboard every frame. That height is in window pixels, so it is divided by the view's scale.
- Up to 3 messages show at once, newest at the bottom, each with its own time. One more pushes out the oldest. The boxes are made once and reused.
- A new message stays unseen until a later frame, because Godot works out the height of wrapped text at the end of the frame.
- The bubble's position is where the tail ends. Without room above and with more below, the messages go below the player, with the tail on top. They return only with 40 pixels to spare, so a jump can't flip them back and forth.
- Near the sides each box moves inward, and the tail stays with the player as far as the box's corners allow.
- The bubble is on the game's own canvas with `z_index` 100: in front of the map and players, behind on-screen controls, which are on higher layers.

## Used by other features

- `player/` holds the bubble and shows a text with `say()` ([its page](../player/AGENTS.md)).
- `world/test_heights.tscn` holds the `ChatField` ([its page](../world/AGENTS.md)).

## Decisions

- Enter opens and sends, as its own input action ([0003](../docs/adr/0003-chat-input-action.md)). Cost if wrong: players relearn a key. (2026-12-29)
- The player stands still while typing; 80 characters; 5 seconds and a 0.5 second fade; 240 pixels wide. Cost if wrong: a changed number. (2026-12-29)
- Up to 3 messages stack, newest at the bottom, after the user played it with one. Cost if wrong: one number. (2026-12-29)
- Near the top of the screen the messages go below the player with the tail on top, so they don't cover the head. Cost if wrong: remove the choice of side. (2026-12-29)
- Bubble text size 20 ([mockup](../docs/mockups/2026-12-29-bubble-text-size.html)). Readable on a phone and still compact. Cost if wrong: one number. (2026-12-29)
- The bubble is a drawing that stretches to fit the text. Cost if wrong: replace two pictures. (2026-12-29)
- Not checked on a phone yet; the user tests that later. Cost if wrong: rework of the field if a phone's keyboard covers it. (2026-12-29)
- Default: a finger that stays on the joystick while typing walks on after closing, like a held arrow key. Cost if wrong: code that tracks that finger. (2026-12-29)

## Scaling

Each player has 3 reused boxes, idle while hidden, and messages are not kept, so nothing grows. Script cost per frame on the desktop PC: about 2.5 microseconds with 1 message showing, 4.5 with 3. Frame time on phones: NOT MEASURED. Three long messages with the player halfway up the screen fit on neither side and cover part of the player. Many players talking at once get a load test with multiplayer.

## More

- [Spec](../docs/specs/2026-12-29-chat-and-top-bar.md), [task 03](../docs/tasks/03-type-and-see-a-bubble.md)
