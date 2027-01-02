# ui

The dark bar across the top of the screen, and the menu in the middle. Dragging the bar down makes room for a panel above it (today the chat list); it also holds the on-screen buttons.

## Files

- `top_bar.tscn`, `top_bar.gd`: `TopBar`, the bar with its menu and chat buttons, tap and drag, and the height of the panel above it. Place it in a level.
- `game_menu.tscn`, `game_menu.gd`: `GameMenu`, the window with Resume, Play together, Controls and Quit. Place it in a level.
- `controls_page.tscn`, `controls_page.gd`: `ControlsPage`, the menu's second page on a computer, where the player changes keys. `GameMenu` holds it.
- `play_together_page.tscn`, `play_together_page.gd`: `PlayTogetherPage`, the page for the name, hosting, joining, who is here, and what went wrong. `GameMenu` holds it.
- `touch_page.tscn`, `touch_page.gd`: `TouchPage`, the second page on a phone: a bar across the top with a slider for the size of the touch controls, a hint that they can be dragged, Reset and Back. `GameMenu` holds it.
- `touch_slider.gd`: `TouchSlider`, a slider that any finger can drag. Use it for every slider on a phone.
- `top_bar_tuning.gd` / `top_bar_tuning.tres`: bar height, when a press becomes a drag, first height, and the lowest height that is remembered. Change numbers here, never in code.
- `safe_area.gd`: `SafeArea`, the space to keep free at each screen edge for a phone's notch. No nodes.
- `test/test_top_bar.tscn`, `test/test_top_bar.gd`: automatic checks with a simulated mouse, on the real map with chat and touch controls. A wrong result prints an error. Fingers aren't covered here.
- `test/test_game_menu.tscn`, `test/test_game_menu.gd`: the same for the menu, with simulated keys, gamepad, mouse and fingers, and for walking and jumping around it. A real quit, resizing and the look need a real window.
- `test/test_controls_page.tscn`, `test/test_controls_page.gd`: the same for the Controls page, and for changed keys in the game.
- `test/test_touch_page.tscn`, `test/test_touch_page.gd`: the same for the touch page as on a phone, with the bar, the chat panel and the touch controls. The look needs a real window.
- `test/test_play_together_page.tscn`, `test/test_play_together_page.gd`: the same for the Play together page: what each state shows, and typing name and code. The look and a phone's own keyboard aren't covered.

## How it works

- `TopBar` knows nothing about chat. It reports `menu_pressed`, `chat_pressed` and `moved`; the scene that holds it places the panel and opens the menu and the field (`world/level_hud.gd`).
- Two heights are kept apart: the one the player chose, and the one that fits now. `set_lowest()` limits only the second, so the panel returns by itself after typing.
- `moved` comes once per change of the bar, the view or the safe area. `TopBar` is ready before its parent, so the parent calls its own handler once at the start.
- Under 12 pixels a press is a tap. From 12 on it is a drag until release, and the bar sends `NOTIFICATION_SCROLL_BEGIN`, as Godot's `ScrollContainer` does, so a button under the pointer doesn't fire.
- Pointer positions are measured from the bar, which moves along. Past a limit, the bar waits until the pointer is back where it grabbed it.
- One pointer at a time; others are ignored. Mouse events that Godot makes from the first finger are ignored too, or each move would count twice.
- A new button goes in `Bar/Buttons`, with mouse filter Pass and no focus. Pass lets a drag start on it; a focused button would react to Enter and Space.
- The bar and panel are on canvas layer 3, above the game, the touch controls (1), the text field and the bag (2). The menu is on layer 4, as the drop dialog is, so it takes every press while open, except on the touch page.
- `GameMenu` knows nothing about the game either. It reports `opened_changed`, `touch_page_changed` and `quit_chosen`; the game keeps running behind it. `open_together()` opens it on the Play together page.
- `PlayTogetherPage` only shows what it is told and reports what was pressed; `world/level_hud.gd` connects it with [online](../online/AGENTS.md). Changed text in a `LineEdit` is reported at the end of the frame.
- `GameMenu` lifts its window while a phone's keyboard is open, so the field being typed in stays visible.
- While playing together the top bar's text is the code and the number of players; trouble with the save replaces it until it is solved, and the code is still on the Play together page.
- `set_note()` shows a text in the top bar, and hides the grip when the text reaches it.
- The Play together page lists the players in one column that scrolls, with Mute beside each but the own one. A row stays while its player is here, so highlight and scrolling do too. Its buttons have mouse filter Pass, so a finger that starts on one can scroll. With a mouse as the finger the first drag from a button doesn't: the press highlights it, and Godot then ends the drag.
- Esc and Start (`menu`) open and close it, from unhandled input: a text field being typed in uses up Esc itself, so the first Esc only closes the field. Esc is also in `ui_cancel`, so `menu` is tested first.
- A press outside the window closes it when let go, by the same finger. Closed on the way down, the same press reached the menu button and opened it again.
- Opened by key or gamepad, Resume has the focus. Opened by mouse or finger nothing has, so Enter presses nothing until Up, Down or Tab. Godot moves the highlight and presses the button with the `ui_*` actions.
- A focused button doesn't use up Enter, so `world/level_hud.gd` also keeps the chat field closed while the menu is open.
- `set_phone()` decides what differs on a phone: no Quit, no "Host this map", and Controls opens `TouchPage` instead of `ControlsPage`. `GameMenu` calls it at the start; `world/testplay_phone.tscn` and the checks call it again. `is_phone()` tells others.
- `_page` in `GameMenu` is the one thing that says which page is shown: the buttons, `PlayTogetherPage`, `ControlsPage` or `TouchPage`. `go_back()` takes one step: stop waiting, first page, closed. Closing always goes back to the first page.
- `TouchPage` has no window and no dimming: `world/level_hud.gd` shows the real touch controls below it. `Screen` lets presses beside the bar through meanwhile, so the player can drag them, and a press there closes nothing.
- `TouchPage` only changes the setting. The slider, the percentage and the controls follow when [settings](../settings/AGENTS.md) reports `changed`. The file is written when a drag ends or the page closes, not at each step.
- The hint lies in `Space`, which is no container, so it can't make the bar higher. Under 200 pixels of room it is left out.
- Godot's own slider follows only the mouse and the first finger, so with a thumb on the joystick a second finger couldn't move it. `TouchSlider` handles touches itself and ignores the events Godot makes from them.
- `_waiting` in `ControlsPage` is the one thing that says which key box waits. The keys themselves are in [settings](../settings/AGENTS.md).
- While a box waits, `_input()` takes every key, gamepad and stick event before the buttons see it. It also takes the repeats and the release of the key just chosen, or Enter would press the box again.
- While a box waits, `Catcher` covers the screen, so a press and its release both land there and nothing below reacts. It is `top_level`, and its size is set in code: the editor doesn't save anchors inside a container.
- A click leaves a button with focus that isn't shown, and Enter would press it. Key boxes, the slider and Reset drop that focus when let go.
- Key names are looked up each time the page opens, from the letter printed on the key. Headless there is no keyboard to ask, so the checks see US names.

## Used by other features

- [inventory](../inventory/AGENTS.md) uses `SafeArea`, and `TouchSlider` in its drop dialog.
- [npc](../npc/AGENTS.md) names keys with `ControlsPage.key_name()`.
- `world/level_hud.tscn` holds the `TopBar` and the `GameMenu`, and connects them ([its page](../world/AGENTS.md)).
- `ControlsPage` changes the keys in [settings](../settings/AGENTS.md), and `TouchPage` the size of the touch controls.
- `ChatPanel` of [chat](../chat/AGENTS.md) and `TouchControls` of [world](../world/AGENTS.md) use `SafeArea`; the bar uses chat's button picture.

## Decisions

- The bar moves with the chat, stays where it is let go, and is as wide as the screen. Cost if wrong: the panel gets its own handle, or snapping. (2026-12-29)
- The menu button is at the left end, the chat button at the right; the space beside the chat button is kept for coins. Cost if wrong: none. (2026-12-29)
- 40 pixels high, with a chat button of 80 by 30, after the user played it at 64. The button takes a press over the bar's full height. That is about 24 points on a phone, below the 44 to 48 phone makers advise. Cost if wrong, seen as missed presses on a phone: one number and the button's picture. (2026-12-29)
- A tap is under 12 pixels of movement. Cost if wrong: one number. (2026-12-29)
- A tall panel shrinks while typing and then returns to its height. The player can read while answering. Cost if wrong: remove the limit. (2026-12-29)
- The players with Mute are one scrolling column. Cost if wrong: one layout. (2027-01-02)
- Default: dragging or tapping the bar while typing keeps the text; the chat button cancels. Cost if wrong: one connection. (2026-12-29)
- Default: heights below 40 are not remembered for the next tap. Cost if wrong: one number. (2026-12-29)
- The menu is a window in the middle, with Resume, Play together, Controls and Quit; Esc, the menu button and Start open it; the game keeps running; Quit doesn't ask. Cost if wrong: small changes; a pause only works for a single player. (2026-12-29)
- Everything behind the menu is dimmed, the top bar included. Cost if wrong: one number. (2026-12-29)
- Gamepad A confirms and B goes back, in Godot's own menu actions ([0006](../docs/adr/0006-gamepad-buttons-in-menus.md)). Cost if wrong: two lines in the input map. (2026-12-29)
- Default: a press outside closes the menu when let go; no highlight when opened by mouse or finger; the menu button is 80 wide and as high as the bar; the window is 400 wide. Cost if wrong: one condition or number each. (2026-12-29)
- The Controls page is in the same window, 560 wide, with Reset and Back side by side under the rows. Cost if wrong: a new layout with the same buttons. (2026-12-29)
- Computers show the keys, phones the touch settings. Cost if wrong: one condition. (2026-12-29)
- The touch page is a bar on top with the real controls below, instead of a small picture, so the player sees the true size on the true screen. Cost if wrong: a new layout with the same buttons. (2026-12-29)
- Default: a refused key keeps the box waiting; a press elsewhere only stops the waiting, and on another key box moves it there. Cost if wrong: one condition each. (2026-12-29)
- Default: B goes back one page, like Esc. Cost if wrong: one line. (2026-12-29)
- One slider sets the size of both touch controls, instead of Small, Normal and Large, after the user played those. Any size between is possible, as in Call of Duty: Mobile. Cost if wrong: buttons again, on the same setting. (2026-12-29)
- Default: 75% to 150% in steps of 5%. Cost if wrong: three numbers. (2026-12-29)
- Default: the top bar's grip hides while a note reaches it; the bar can still be dragged. Cost if wrong: one function. (2027-01-02)

## Scaling

One bar, without `_process`: it costs nothing while nothing moves. Moving it costs what the panel above needs ([chat](../chat/AGENTS.md)). Frame time on phones, the notch, and the phone's own swipe from the top: NOT MEASURED.

One menu, without `_process`. Its column holds 6 buttons in the lowest view (648 pixels); from 7 on, put them in a `ScrollContainer`.

The touch page holds one slider and a hint: beside a notch on both sides, 30 of the 1152 pixels are left, and the hint is left out. A second slider needs a second row. It has no `_process`.

The Controls page takes 626 of those 648 pixels. Its 8 rows scroll in 360 of them, so half of the 7th shows that there is more; further actions only make the list longer. It has no `_process`, and listens to input only while a box waits or the chosen key is down.
