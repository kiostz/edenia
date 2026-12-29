# 0003: Add a `chat` input action on Enter

**Status:** Accepted (2026-12-29)
**Date:** 2026-12-29
**Engine version:** 4.8.stable.official.6b1d9928d

## APIs checked

- `InputMap` actions — https://docs.godotengine.org/en/4.8/tutorials/inputs/inputevent.html — an action groups inputs under one name; unhandled input is meant for full-screen gameplay events, so they are not received while a GUI is active.
- `Node._unhandled_key_input` — https://docs.godotengine.org/en/4.8/classes/class_node.html — called only when no GUI control used the key.
- `InputEvent.is_echo` — https://docs.godotengine.org/en/4.8/classes/class_inputevent.html — true for the repeats sent while a key is held.
- `LineEdit.text_submitted`, `keep_editing_on_text_submit` — https://docs.godotengine.org/en/4.8/classes/class_lineedit.html — Enter submits the text and, by default, leaves edit mode.

## Context

The input map is on the hard-to-undo list in `AGENTS.md`. Chat needs a key on desktop and a button on touch. Rule 0001 gives each gameplay action its own named action. Enter is also in Godot's built-in `ui_accept`, which menus use.

## Decision

Add one action, `chat`: Enter and keypad Enter. Touch uses a chat button in the top bar. The same key opens the text field and sends the message. No gamepad button for now, because typing needs a keyboard. The user confirmed Enter on 2026-12-29. Accepted with the [spec](../specs/2026-12-29-chat-and-top-bar.md) on the same day.

## Options considered

### A. Enter (picked)

- Pros: one key opens and sends.
- Cons: Enter also confirms menus.
- Breaks first as load grows: menus and dialogue that use Enter too.
- Standard way? No studio source found. [Minecraft Bedrock](https://minecraft.wiki/w/Chat) (community wiki) and [Growtopia](https://www.growtopiagame.com/forums/forum/other/everything-else/62833-newbie-guide) (player guide, search excerpt only) use it.
- Why it wins: one key to remember, and it matches Growtopia, the user's reference. The game has no menus yet.
- Risk if ignored: changing the key later makes players relearn it.

### B. T

- Pros: never clashes with menu keys.
- Cons: the letter can end up in the message; sending needs a second key.
- Breaks first as load grows: free letter keys, as more actions need them.
- Standard way? No studio source found. Minecraft uses it on keyboards (community wiki above).
- Why it loses: two keys for one job.

## Cost

| Cost | Number | Measured or estimated | How |
|---|---|---|---|
| Frame time | NOT MEASURED (budget NOT SET) | none | runs only when a key is pressed |
| Memory | NOT MEASURED (budget NOT SET) | none | one action |
| Build size | NOT MEASURED (budget NOT SET) | none | no new files |

## Rules it adds

- Open chat from unhandled key input, never by polling `Input`, so a menu or text field that uses Enter wins (0003).
- While a text field is being typed in, gameplay ignores all movement and action input (0003).

## Validation

The first chat slice checks that sending does not reopen the field, that holding Enter does not flicker it, and that Space and the arrow keys do not move the player while typing.

## Depends on / Supersedes

Builds on [0001](0001-jump-input-action.md).
