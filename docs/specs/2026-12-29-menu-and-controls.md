# Menu and controls

**Status:** approved 2026-12-29
**Date:** 2026-12-29
**Decision records:** [0004 walking and menu actions](../adr/0004-movement-and-menu-actions.md), [0005 settings file and autoload](../adr/0005-settings-file-and-autoload.md) (both Accepted)
**Mockups:** [menu shape and controls page](../mockups/2026-12-29-menu-shape-and-controls.html), [a key that is already used](../mockups/2026-12-29-menu-key-already-used.html), [touch bar and dragging](../mockups/2026-12-29-touch-bar-and-dragging.html), [joystick near the edge](../mockups/2026-12-29-joystick-near-the-edge.html)

## Goal

A ☰ button in the top bar opens a small menu. In it, players change their keys on a computer, and the size and place of the touch controls on a phone. The game remembers their choices.

## Words used

- **Menu**: the window that opens in the middle of the screen.
- **Controls page**: the part of the menu where controls are changed.
- **Main key**: the key a player can change for an action.
- **Touch controls**: the on-screen joystick and jump button.

All sizes are game pixels in the 1152 by 648 base window.

## The menu

1. It opens with the ☰ button at the left end of the top bar, with Esc, or with Start on a gamepad.
2. It is a window in the middle of the screen. The game behind it is dimmed but visible.
3. It holds **Resume**, **Controls** and **Quit**. A button appears only once it does something, so Controls arrives with the second slice.
4. Quit closes the game at once. It is shown only on computers; phones close apps themselves, and Godot can't do it on iPhone.
5. It closes with Resume, Esc, Start, or a press anywhere outside the window, the ☰ button included.
6. On the Controls page, Esc and Start go back to the menu's first page. A Back button does the same.
7. On Android, the phone's back button works like Esc. Today it would quit the game.
8. The menu works with mouse, finger, keyboard and gamepad. Opened by key or gamepad, Resume is highlighted.

While the menu is open:

9. The game keeps running, and the player stands still, as when typing. A jump already in the air finishes.
10. The touch controls are hidden, except on their own page, and the chat key does nothing.
11. An open chat panel stays as it is, behind the menu.
12. Opening the menu while typing: the first Esc only closes the text field. The ☰ button closes the field and opens the menu. The text is thrown away in both cases.
13. The player can move again only when both the menu and the text field are closed.
14. The ☰ button can start a drag of the bar, like the chat button.

## Changing keys

| Action | Main key at the start | Always works too |
|---|---|---|
| Walk up, left, down, right | W, A, S, D | arrow keys, gamepad stick and direction pad, touch joystick |
| Jump | Space | gamepad bottom button, touch button |
| Chat | Enter | keypad Enter, touch button |

1. Choosing an action's key box makes it wait for a new key. The next key pressed becomes the main key.
2. Esc, Start or a press elsewhere stops the waiting and changes nothing.
3. **A key that is already used swaps.** The other action gets the old key. Both boxes light up, and a line says what changed.
4. Not accepted, with a line saying why: Esc, the arrow keys, keypad Enter, the Windows or Command key, and the key that shows collision outlines while testing.
5. Keys are stored by their place on the keyboard and shown with the letter printed there. On a French keyboard, W is shown as Z.
6. If Chat gets a letter key, that letter doesn't end up in the text field. Enter always sends, whatever the chat key is.
7. **Reset** puts all keys and touch settings back at once.
8. A change works immediately and is remembered.

## Touch controls

- **Size:** a slider from 75% to 150% of today's size, in steps of 5%. It applies to the joystick and the jump button together.
- **Place:** the player drags the joystick and the jump button to where they want them. The joystick takes along the area where the thumb can land, shown pale on this page. The place is remembered when the finger is let go, as a distance to the nearest side edge and to the bottom.
- The ring and the jump button never lie on each other. The area ends at the jump button.
- The chat panel and the bar cover the controls and don't hide them. The covered part of the jump button doesn't react.
- The page is a bar across the top of the screen. Below it stand the real controls, over the running game, and change while the slider moves. The menu's window, the top bar and the chat panel are hidden meanwhile.
- The joystick appears where the thumb lands. Close to the edge its ring moves in, so all of it stays on the screen.
- The top bar's buttons don't change place or size.
- Both stay clear of a camera notch and fully on the screen at every size.

Computers show the keys, phones show the touch settings.

## How the parts connect

- `ui/` gets the menu and the ☰ button. The top bar reports that ☰ was pressed; the scene that holds bar, chat and touch controls (`world/level_hud.tscn`, made in task 02) opens the menu.
- `settings/` holds the `Settings` autoload: the values, reading and writing the file, and applying the keys. It reports a change with a signal and never refers to the menu, the player or a level.
- The scene that holds the touch controls listens to that signal and places them.
- Switching the player's controls off has two reasons now, typing and the menu. They come back only when neither holds.

## Multiplayer

The menu doesn't pause, so it works the same with other players. Settings belong to the device and are never sent.

## Scaling

| What grows | Expected now | Breaks first at 4 times | Built how |
|---|---|---|---|
| Actions with a key | 6 | the page's height: 24 rows don't fit | rows made from one list of actions; the page scrolls once they don't fit |
| Touch buttons | 2 | the room for thumbs gets crowded | players change size and place |
| Menu buttons | 3 | the window's height | one column |

Nothing here runs every frame, so there is no load test. Frame time on phones is NOT MEASURED and the budgets are NOT SET.

## Slices

1. **The menu opens and closes.** The ☰ button, the window with Resume and Quit, Esc, Start and the Android back button, and the new walking and `menu` actions with WASD. Riskiest first: Esc and Enter shared between menu, chat and game.
2. **Change keys.** The Controls page, swapping, Reset, and the settings file.
3. **Touch size.** The bar with the real controls, a size slider, and the ring that stays on the screen.
4. **Drag the touch controls.** The player moves each one, and the game remembers where.

Slice 1 starts after task 02 is committed, because it builds on `world/level_hud.tscn`.

## Done when

- Automatic checks pass for: opening and closing in every way listed; Esc while typing, on the Controls page and while waiting for a key; no walking, jumping or chat behind the menu; swapping; every refused key; Reset; a missing, damaged or impossible settings file; a changed key after a restart; touch controls on the screen at each size and place.
- On a real phone: the back button, the ☰ button and the size slider have been tried.
- The user has played it and approved the feel.

## Known risks

- **Small touch targets.** Microsoft's guidelines suggest [15 mm on a phone](https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/107). We estimate the jump button at about 10 mm at 100% and 15 mm at 150%. The ☰ button is as high as the bar, 40 pixels, so about 4 mm. The phone run decides whether they grow.
- **The first autoload.** It must stay limited to settings, or everything ends up depending on it.
- **Standing still in danger.** Nothing can hurt the player today. When something can, an open menu becomes a risk.

## Not included

- Sound, language, graphics and account settings: there is nothing to set yet.
- A title screen, and leaving to it.
- Changing gamepad buttons.
- Coins in the top bar.

## Decisions (2026-12-29)

Ruled by the user:

- A window in the middle. Room for settings while the game stays visible. Cost if wrong: a new layout with the same buttons. ([mockup](../mockups/2026-12-29-menu-shape-and-controls.html), question 1)
- Players change their keys, and the size and place of the touch controls, seeing the real ones under a bar, as in Honor of Kings. This replaced a choice of side with a small picture. Cost if wrong: saved places, limits and overlap to look after. ([mockup](../mockups/2026-12-29-touch-bar-and-dragging.html), B)
- A slider for the size instead of Small, Normal and Large, after playing with those. Cost if wrong: buttons again, on the same setting.
- Close to the edge the joystick's ring moves in, so no press is lost and every direction works. Cost if wrong: one function. ([mockup](../mockups/2026-12-29-joystick-near-the-edge.html), A)
- Dragging the joystick moves its whole area, so no press is lost. Cost if wrong: a fixed joystick mode. ([mockup](../mockups/2026-12-29-drag-joystick-area.html), A)
- Ring and jump button never lie on each other, and the area gives way to the button, so every layout stays possible. Cost if wrong: one condition each. ([no overlap](../mockups/2026-12-29-drag-no-overlap.html), A; [the area gives way](../mockups/2026-12-29-drag-area-gives-way.html), A)
- The chat covers the controls and hides nothing, so the player can walk while reading. This replaces task 04's default. Cost if wrong: one condition. ([mockup](../mockups/2026-12-29-drag-chat-covers-button.html))
- A place is a distance to the nearest side edge and to the bottom, so the thumb's reach stays the same on another screen. Cost if wrong: a new meaning for four saved numbers. ([mockup](../mockups/2026-12-29-drag-other-screen.html), A)
- The game keeps running. A pause can't work with other players. Cost if wrong: one switch, for single-player only.
- A used key swaps. No action is ever without a key. Cost if wrong: one rule. ([mockup](../mockups/2026-12-29-menu-key-already-used.html))
- Settings have their own file and one autoload. See [0005](../adr/0005-settings-file-and-autoload.md).
- Esc, ☰ and Start open it; Resume, Controls and Quit; WASD can be changed and the arrow keys always work; Esc and gamepad buttons are fixed; Reset; built as menu, then keys, then touch size, then dragging. Cost if wrong: small changes. See [0004](../adr/0004-movement-and-menu-actions.md).

Defaults the user confirmed: the Android back button works like Esc; ☰ while typing throws the text away; Quit doesn't ask first; the largest size is 1.5 times; Enter always sends; the refused keys; computers show keys and phones show touch settings.

## How others do it

- [Microsoft's Xbox guidelines](https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/107): let players change all controls, and the size, spacing and position of touch targets; offer ready-made layouts. They also ask for a changeable Esc key. We keep Esc fixed, so there is always a way out.
- Call of Duty: Mobile, as shown in the same guidelines, lets players place and size every touch button. We offer one size slider for both controls, and free places.
- [Game Accessibility Guidelines](https://gameaccessibilityguidelines.com/allow-controls-to-be-remapped-reconfigured/): changeable controls are on the basic level, best offered as ready-made sets together with full freedom.
- [Godot's docs](https://docs.godotengine.org/en/4.8/tutorials/scripting/pausing_games.html) show a menu that pauses the game. We don't pause, because multiplayer is planned.
- Not found: a game source on the menu's shape or on keys that are already used. Minecraft's and Growtopia's menu pages could not be read.
