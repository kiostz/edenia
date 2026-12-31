# 0011: Open the bag with Tab, and pick hotbar slots with 1 to 7

**Status:** Accepted (2026-12-31)
**Date:** 2026-12-31
**Engine version:** 4.8.stable.official.6b1d9928d

## APIs checked

- Order of input — https://docs.godotengine.org/en/4.8/tutorials/inputs/inputevent.html — a key goes to the interface first, and reaches `_unhandled_key_input` only if no control used it.
- Menu navigation — https://docs.godotengine.org/en/4.8/tutorials/ui/gui_navigation.html — Tab is the usual key for moving the highlight on a computer; without a highlighted control, keys and gamepad buttons do nothing in a menu.
- `InputEventKey.physical_keycode` — https://docs.godotengine.org/en/4.8/classes/class_inputeventkey.html — the key's place on the keyboard, so 1 to 7 are the same row on every layout.

## Context

The input map is on the hard-to-undo list in `AGENTS.md`. The bag needs a key, and the hotbar has 7 slots. E is taken (0007), and rule 0001 gives each gameplay action its own named action. Tab also moves the highlight in menus.

## Decision

- One action, `bag`, on Tab. Players can change it on the Controls page.
- Seven actions, `hotbar_1` to `hotbar_7`, on the keys 1 to 7. They are fixed and can't be given to other actions.
- The highlight in menus stays. While a menu is open or text is being typed, Tab does what Godot does with it and never opens the bag.
- No gamepad buttons yet, as in 0007. Touch uses the handle and the slots themselves.

Ruled by the user on 2026-12-31.

## Options considered

### A. Tab, and keep the highlight (picked)

- Pros: next to WASD; menus still work with keyboard and gamepad.
- Cons: Tab has two meanings, separated by what is open.
- Breaks first as load grows: a new panel with controls that can be highlighted, open during play. It would take Tab for itself.
- Standard way? The highlight is Godot's documented way to use menus without a pointer, and [Terraria](https://terraria.wiki.gg/wiki/Game_controls) (community wiki) picks hotbar slots with number keys. No game source found for Tab itself.
- Why it wins: the highlight shows only after a key or gamepad press, so removing it gains nothing for mouse and touch.
- Risk if ignored: gamepad players can't see which button they press.

### B. Tab, and remove the highlight

- Pros: Tab has one meaning.
- Cons: undoes 0006.
- Breaks first as load grows: every new menu page needs a pointer.
- Standard way? No, see A.
- Why it loses: menus stop working with a gamepad.

### C. I or B

- Pros: free today, no second meaning.
- Cons: I is far from WASD; B is easy to press while walking.
- Breaks first as load grows: free keys near WASD.
- Standard way? Minecraft uses [E](https://minecraft.wiki/w/Inventory) (community wiki), which is taken here.
- Why it loses: the user prefers Tab, and its second meaning causes no conflict.

## Cost

| Cost | Number | Measured or estimated | How |
|---|---|---|---|
| Frame time | NOT MEASURED (budget 16.6 ms desktop, 33.3 ms mobile) | none | runs only when a key is pressed |
| Memory | NOT MEASURED (budget 1.5 GB) | none | eight actions |
| Build size | none (no budget) | none | no new files |

## Rules it adds

- Read `bag` and `hotbar_1` to `hotbar_7` from unhandled key input, so menus and text fields get Tab and the numbers first (0011).
- Controls that show during play take no focus, or they would use up Tab (0011).
- The keys 1 to 7 are fixed: never offer them for another action (0011).

## Validation

The first inventory slice checks: Tab opens and closes the bag, also after a click on a slot; in the menu it moves the highlight and leaves the bag closed; Tab and numbers in the text field don't reach the bag; a changed key works; 1 to 7 are refused on the Controls page; and a settings file from before still loads, also when it gave Tab or a number to another action. The project's `auto_focus_strategy` setting isn't explained on the pages read, so the first of these runs on the real level.

## Depends on / Supersedes

Builds on [0001](0001-jump-input-action.md), [0003](0003-chat-input-action.md), [0004](0004-movement-and-menu-actions.md), [0005](0005-settings-file-and-autoload.md), [0006](0006-gamepad-buttons-in-menus.md) and [0007](0007-interact-input-action.md).
