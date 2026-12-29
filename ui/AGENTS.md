# ui

The dark bar across the top of the screen. Dragging it down makes room for a panel above it (today the chat list); it also holds the on-screen buttons.

## Files

- `top_bar.tscn`, `top_bar.gd`: `TopBar`, the bar with its chat button, tap and drag, and the height of the panel above it. Place it in a level.
- `top_bar_tuning.gd` / `top_bar_tuning.tres`: bar height, when a press becomes a drag, first height, and the lowest height that is remembered. Change numbers here, never in code.
- `safe_area.gd`: `SafeArea`, the space to keep free at each screen edge for a phone's notch. No nodes.
- `test/test_top_bar.tscn`, `test/test_top_bar.gd`: automatic checks with a simulated mouse, on the real map with chat and touch controls. A wrong result prints an error. Fingers aren't covered: they need a real window.

## How it works

- `TopBar` knows nothing about chat. It reports `chat_pressed` and `moved`; the scene that holds it places the panel and opens the field (`world/level_hud.gd`).
- Two heights are kept apart: the one the player chose, and the one that fits now. `set_lowest()` limits only the second, so the panel returns by itself after typing.
- `moved` comes once per change of the bar, the view or the safe area. `TopBar` is ready before its parent, so the parent calls its own handler once at the start.
- Under 12 pixels a press is a tap. From 12 on it is a drag until release, and the bar sends `NOTIFICATION_SCROLL_BEGIN`, as Godot's `ScrollContainer` does, so a button under the pointer doesn't fire.
- Pointer positions are measured from the bar, which moves along. Past a limit, the bar waits until the pointer is back where it grabbed it.
- One pointer at a time; others are ignored. Mouse events that Godot makes from the first finger are ignored too, or each move would count twice.
- A new button goes in `Bar/Buttons`, with mouse filter Pass and no focus. Pass lets a drag start on it; a focused button would react to Enter and Space.
- The bar and panel are on canvas layer 3, above the game, the touch controls (1) and the text field (2).

## Used by other features

- `world/level_hud.tscn` holds the `TopBar` and connects it ([its page](../world/AGENTS.md)).
- `ChatPanel` of [chat](../chat/AGENTS.md) uses `SafeArea`; the bar uses chat's button picture.

## Decisions

- The bar moves with the chat, stays where it is let go, and is as wide as the screen ([mockup](../docs/mockups/2026-12-29-top-bar.html)). Cost if wrong: the panel gets its own handle, or snapping. (2026-12-29)
- Only the chat button for now; the left end is kept for the menu, and the space beside the button for coins. Cost if wrong: none. (2026-12-29)
- 40 pixels high, with a chat button of 80 by 30 ([mockup](../docs/mockups/2026-12-29-bar-height.html), B), after the user played it at 64. The button takes a press over the bar's full height. That is about 24 points on a phone, below the 44 to 48 phone makers advise. Cost if wrong, seen as missed presses on a phone: one number and the button's picture. (2026-12-29)
- A tap is under 12 pixels of movement. Cost if wrong: one number. (2026-12-29)
- A tall panel shrinks while typing and then returns to its height ([mockup](../docs/mockups/2026-12-29-bar-messages-and-typing.html), question 2). The player can read while answering. Cost if wrong: remove the limit. (2026-12-29)
- Default: dragging or tapping the bar while typing keeps the text; the chat button cancels. Cost if wrong: one connection. (2026-12-29)
- Default: heights below 40 are not remembered for the next tap. Cost if wrong: one number. (2026-12-29)

## Scaling

One bar, without `_process`: it costs nothing while nothing moves. Moving it costs what the panel above needs ([chat](../chat/AGENTS.md)). Frame time on phones, the notch, and the phone's own swipe from the top: NOT MEASURED.

## More

- [Spec](../docs/specs/2026-12-29-chat-and-top-bar.md), [task 04](../docs/tasks/04-top-bar-and-chat-panel.md)
