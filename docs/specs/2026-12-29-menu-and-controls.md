# Menu and controls

**Status:** approved 2026-12-29
**Date:** 2026-12-29
**Decision records:** [0004 walking and menu actions](../adr/0004-movement-and-menu-actions.md), [0005 settings file and autoload](../adr/0005-settings-file-and-autoload.md) (both Accepted)
**Mockups:** [menu shape and controls page](../mockups/2026-12-29-menu-shape-and-controls.html), [a key that is already used](../mockups/2026-12-29-menu-key-already-used.html)

## Goal

A ☰ button in the top bar opens a small menu. In it, players change their keys on a computer, and the size and side of the touch controls on a phone. The game remembers their choices.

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
10. The touch controls are hidden, and the chat key does nothing.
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

- **Size:** Small (0.75), Normal (1) or Large (1.5 times today's size). It applies to the joystick and the jump button together.
- **Side:** joystick left and jump right, or swapped.
- The page shows a small picture of the screen that changes with the choice, because the real controls are hidden while the menu is open.
- The top bar's buttons don't change side or size.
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
| Touch buttons | 2 | fixed layouts get crowded | size and side now. Consider letting players place buttons freely at around 4 |
| Menu buttons | 3 | the window's height | one column |

Nothing here runs every frame, so there is no load test. Frame time on phones is NOT MEASURED and the budgets are NOT SET.

## Slices

1. **The menu opens and closes.** The ☰ button, the window with Resume and Quit, Esc, Start and the Android back button, and the new walking and `menu` actions with WASD. Riskiest first: Esc and Enter shared between menu, chat and game.
2. **Change keys.** The Controls page, swapping, Reset, and the settings file.
3. **Touch size and side.** The touch settings with their picture.

Slice 1 starts after task 02 is committed, because it builds on `world/level_hud.tscn`.

## Done when

- Automatic checks pass for: opening and closing in every way listed; Esc while typing, on the Controls page and while waiting for a key; no walking, jumping or chat behind the menu; swapping; every refused key; Reset; a missing, damaged or impossible settings file; a changed key after a restart; touch controls on the screen at each size and side.
- On a real phone: the back button, the ☰ button and each touch size have been tried.
- The user has played it and approved the feel.

## Known risks

- **Small touch targets.** Microsoft's guidelines suggest [15 mm on a phone](https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/107). We estimate the jump button at about 10 mm at Normal and 15 mm at Large. The ☰ button is as high as the bar, 40 pixels, so about 4 mm. The phone run decides whether they grow.
- **The first autoload.** It must stay limited to settings, or everything ends up depending on it.
- **Standing still in danger.** Nothing can hurt the player today. When something can, an open menu becomes a risk.

## Not included

- Sound, language, graphics and account settings: there is nothing to set yet.
- A title screen, and leaving to it.
- Changing gamepad buttons, and placing touch buttons freely.
- Coins in the top bar.

## Decisions (2026-12-29)

Ruled by the user:

- A window in the middle. Room for settings while the game stays visible. Cost if wrong: a new layout with the same buttons. ([mockup](../mockups/2026-12-29-menu-shape-and-controls.html), question 1)
- Players change their keys, and the size and side of the touch controls. Cost if wrong: add free placement. ([mockup](../mockups/2026-12-29-menu-shape-and-controls.html), question 2)
- The game keeps running. A pause can't work with other players. Cost if wrong: one switch, for single-player only.
- A used key swaps. No action is ever without a key. Cost if wrong: one rule. ([mockup](../mockups/2026-12-29-menu-key-already-used.html))
- Settings have their own file and one autoload. See [0005](../adr/0005-settings-file-and-autoload.md).
- Esc, ☰ and Start open it; Resume, Controls and Quit; WASD can be changed and the arrow keys always work; Esc and gamepad buttons are fixed; Reset; built as menu, then keys, then touch. Cost if wrong: small changes. See [0004](../adr/0004-movement-and-menu-actions.md).

Defaults the user confirmed: the Android back button works like Esc; ☰ while typing throws the text away; Quit doesn't ask first; Large is 1.5 times; Enter always sends; the refused keys; computers show keys and phones show touch settings.

## How others do it

- [Microsoft's Xbox guidelines](https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/107): let players change all controls, and the size, spacing and position of touch targets; offer ready-made layouts. They also ask for a changeable Esc key. We keep Esc fixed, so there is always a way out.
- Call of Duty: Mobile, as shown in the same guidelines, lets players place and size every touch button. We offer sizes and sides, because there are two.
- [Game Accessibility Guidelines](https://gameaccessibilityguidelines.com/allow-controls-to-be-remapped-reconfigured/): changeable controls are on the basic level, best offered as ready-made sets together with full freedom.
- [Godot's docs](https://docs.godotengine.org/en/4.8/tutorials/scripting/pausing_games.html) show a menu that pauses the game. We don't pause, because multiplayer is planned.
- Not found: a game source on the menu's shape or on keys that are already used. Minecraft's and Growtopia's menu pages could not be read.
