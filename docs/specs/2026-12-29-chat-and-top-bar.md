# Chat and top bar

**Status:** approved 2026-12-29
**Date:** 2026-12-29
**Decision records:** [0003 chat input action](../adr/0003-chat-input-action.md) (Accepted)
**Mockups:** [opening chat and typing](../mockups/2026-12-29-chat-open-and-type.html), [chat panel and bubble](../mockups/2026-12-29-chat-panel-drag.html), [top bar](../mockups/2026-12-29-top-bar.html)

## Goal

The player types a message and it pops up over their head, then fades. A bar across the top of the screen can be dragged down to read earlier messages. The bar later also holds the menu and coins.

The game is single-player today, so the player sees only their own messages. The parts are built so that messages from other players can arrive later without redoing them.

## Words used

- **Bubble**: the text over a player's head.
- **Top bar**: the strip across the top of the screen.
- **Chat panel**: the list of messages that appears when the top bar is dragged down.
- **Text field**: where the player types.

All sizes are game pixels in the 1152 by 648 base window.

## Typing

1. Enter, or the chat button on touch, opens the text field.
2. Enter, or the Send button on touch, sends the message and closes the field.
3. Esc closes the field and throws the text away. On touch, tapping the game outside the field or closing the phone keyboard does the same.
4. A message is at most 80 characters. Extra characters are not accepted.
5. Spaces at both ends are removed. An empty message is not sent; the field just closes.
6. While the field is open, the player stands still and ignores every movement and jump input: keys, gamepad, joystick and jump button. A jump already in the air finishes. The game keeps running.
7. Keys still held when the field closes move the player again, but a jump needs a new press.
8. Text is shown exactly as typed. It is never read as formatting codes.

The field sits at the bottom of the screen on desktop. On a phone it sits just above the keyboard, and the joystick and jump button are hidden while typing.

## Bubble

| Value | Start | Unit |
|---|---|---|
| Time shown | 5 | seconds |
| Fade | 0.5 | seconds, after the time shown |
| Widest | 240 | pixels, then the text wraps |

- Up to 3 messages per player, stacked with the newest at the bottom. Each has its own time. A fourth pushes out the oldest.
- It is centred above the head, grows upward, and rises with the player during a jump.
- It is drawn in front of the map and all players, and behind the top bar.
- It stays fully on screen: near the sides it moves inward. Without room above the head, the messages go below the player with the tail on top.
- A long word without spaces is broken, never cut off.

The three values live in a tuning `Resource`.

## Top bar and chat panel

- The bar is 40 pixels high, as wide as the screen and always visible.
- Its first version holds only the chat button, on the right. The left end is kept for the menu and the space beside the chat button for coins. No empty buttons are shown.
- **The bar moves with the chat.** Dragging it down opens the panel above it, and the bar rides on the panel's bottom edge. Letting go leaves it there. Dragging it back up closes the panel.
- The panel can be any height from closed to the screen height minus the bar, so the bar can always be reached.
- The drag works with a finger or a mouse and can start anywhere on the bar, including on a button. Under 12 pixels of movement is a tap; from 12 pixels on it is a drag and the button does not fire.
- Tapping an empty part of the bar opens the panel to its last height (180 pixels the first time), or closes it. This is the way in on phones where a swipe from the top opens the phone's own notifications.
- The panel is see-through and covers the game, which keeps running. The player can still walk.
- Messages read `name: text`, newest at the bottom. The local player's name is `You` until names exist.
- A new message scrolls the list to the bottom, unless the player has scrolled up to read.
- The panel keeps the last 100 messages. They are cleared when the game closes; nothing is saved.
- On phones with a camera notch, buttons stay inside the area Godot reports as safe. The bar's background still reaches the screen edges.

## Controls

| Action | Desktop | Gamepad | Touch |
|---|---|---|---|
| Open chat | Enter | none for now | chat button in the top bar |
| Send | Enter | none | Send button, or the keyboard's Enter |
| Cancel | Esc | none | tap outside the field |
| Open or resize the panel | drag or click the bar | none | drag or tap the bar |

## How the parts connect

- `chat/` holds the text field, the bubble and the panel. `ui/` holds the top bar, because the menu and coins will use it too. The player scene gets the bubble.
- A sent message is one signal carrying who sent it and the text. The bubble and the panel both listen to it. Neither knows whether it came from the keyboard or, later, the network.
- The player gets one method to switch its controls on and off. The chat field says when typing starts and ends; the scene that holds both connects them.
- No autoload is added. The bar and field are scenes placed in a level, like the touch controls today.

## Multiplayer

Sending to other players is not part of this spec. When multiplayer is designed:

- The server checks the length, limits how often a player can send, and decides who receives a message. The checks here only help honest players.
- Messages are sent reliably on a channel of their own, so chat never holds up gameplay ([Godot docs](https://docs.godotengine.org/en/4.8/tutorials/networking/high_level_multiplayer.html)).
- Muting, reporting and a word filter are needed before strangers can talk to each other.

## Scaling

| What grows | Expected now | Breaks first at 4 times | Built how |
|---|---|---|---|
| Messages in the panel | 100 | laying out the text again when a line is added | one text control; the oldest line is removed at 100 |
| Bubbles on screen | 1 | overlap in a crowd, then text layout | three reused boxes per player, idle when hidden |

The panel gets a load test at 100 and 400 messages. Bubbles get theirs with multiplayer, when the number of players is known. Frame time is NOT MEASURED and the budgets are NOT SET.

## Slices

1. **Type and see a bubble.** The `chat` action, text field, bubble and a temporary chat button in the top right corner. Riskiest first: the phone keyboard must not cover the field.
2. **Top bar and chat panel.** The bar, dragging, message list and load test. The chat button moves into the bar.

Slice 1 starts after task 01 is committed, because both change `player/` and `project.godot`.

## Done when

- Automatic checks pass for: 0, 1, 80 and 81 characters; spaces only; a second message while a bubble is showing; no movement or jump while typing; panel height at both limits; 11 and 12 pixels of drag; the 101st message.
- On a real phone: the field stays above the keyboard, dragging the bar works without the phone's notifications getting in the way, and buttons avoid the notch.
- The user has played it and approved the feel.

## Known risks

- **Phone keyboard.** Players of other Godot games [report it covering the text field](https://forum.godotengine.org/t/virtual-keyboard-covering-lineedit/66623), with no confirmed fix, and [its reported height climbing over several frames](https://forum.godotengine.org/t/the-correct-keyboard-height-cannot-be-obtained-while-the-keyboard-is-rising-on-ios/129057) while it opens (both forum). The field therefore follows the height while it changes.
- **Swipe from the top.** Godot's default on iPhone [asks for two swipes](https://docs.godotengine.org/en/4.8/classes/class_projectsettings.html) before the phone reacts. Android needs its [full-screen export setting](https://docs.godotengine.org/en/4.8/classes/class_editorexportplatformandroid.html) switched on when exports are set up.
- **The bar covers the top of the map.** The test level fills one screen and has no camera, so its top row is partly hidden.
- **Buttons move with the bar.** With the panel open, they sit over the game. Each button added later makes a wrong tap more likely.

## Not included

- Sending to other players, player names, muting, reporting and word filters.
- The menu and coins themselves.
- Emotes, chat commands, sounds and saved chat history.

## Decisions (2026-12-29)

Ruled by the user:

- A bubble that fades, plus a chat panel dragged down from the top, after Growtopia. Cost if wrong: the panel is removed; the bubble stays. ([mockup](../mockups/2026-12-29-chat-panel-drag.html))
- The panel stays where it is let go. Cost if wrong: add snapping. ([mockup](../mockups/2026-12-29-chat-panel-drag.html))
- The handle is a full-width top bar that later holds the menu and coins. Cost if wrong: a new place for those buttons. ([mockup](../mockups/2026-12-29-top-bar.html))
- The bar moves with the chat. The whole row is one thing to grab. Cost if wrong: the bar is fixed in place and the panel gets its own handle. ([mockup](../mockups/2026-12-29-top-bar.html))
- Only the chat button at first. Every visible button works. Cost if wrong: none, the places are kept. ([mockup](../mockups/2026-12-29-top-bar.html))
- Enter opens and sends. See [0003](../adr/0003-chat-input-action.md). ([mockup](../mockups/2026-12-29-chat-open-and-type.html))
- The bar is 40 pixels high, with a wide chat button of 80 by 30, after playing it at 64. Cost if wrong: one number and a picture. ([mockup](../mockups/2026-12-29-bar-height.html))
- Standing still while typing, 80 characters, 5 seconds, up to 3 stacked messages, messages below the player near the top of the screen, bubble before panel, and sending to others with multiplayer. Cost if wrong: a changed number or build order.

Defaults the user confirmed: Esc and tapping outside cancel; the fade time and widest bubble; the 12-pixel tap limit; tapping the bar opens the panel; 100 messages kept; `You` as the name; controls hidden on touch while typing.

## How others do it

- [Roblox](https://create.roblox.com/docs/chat/bubble-chat.md) shows up to 3 bubbles before older ones disappear, for 30 seconds each, and shrinks far-away ones. Ours are shorter because the panel keeps the text.
- [Final Fantasy XIV](https://consolegameswiki.com/wiki/Chat_Bubbles) (community wiki) cuts long bubbles off with "…" and fits about 50 characters on two lines. Ours wrap instead, so 80 characters is about three lines.
- [Minecraft](https://minecraft.wiki/w/Chat) (community wiki) lists messages on the left and uses a chat button on touch.
- Growtopia is the user's reference. Its [wiki](https://growtopia.fandom.com/wiki/Chat) could not be opened; a search excerpt says chat is at the top of the screen and can be resized.
