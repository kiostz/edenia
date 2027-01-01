# inventory

What the player carries: the bag, the hotbar, and the piles of items lying on the map.

## Files

- `inventory.gd`: `Inventory`, the slots of the bag and what fits in them. `hotbar.gd`: `Hotbar`, the tool, the 6 places, their locks, and which item is selected. `press.gd`: `Press`, tells a tap, a hold and a drag apart. No nodes, input or drawing in these three, so a server can run them.
- `carrier.gd`: `Carrier`, one player for the rules: number, where they stand, bag, hotbar, and the piles they have to step off first. `player_ask.gd`: `PlayerAsk`, one thing a player wants, the same alone, on the host and in a message. `pile_rules.gd`: `PileRules`, picking up and dropping for any carrier.
- `tool_picture.gd`: `ToolPicture`, the icons of the tools.
- `bag_panel.tscn`, `bag_panel.gd`: `BagPanel`, the hotbar, the bag with its Drop button, and the short message.
- `drop_dialog.tscn`, `drop_dialog.gd`: `DropDialog`, asks how many to drop.
- `item_slot.gd`: `ItemSlot`, draws one slot. `item_picture.gd`: `ItemPicture`, draws an icon and an amount, for slots and piles.
- `piles.gd`: `Piles`, the items lying in a level: each pile has a number, lies somewhere and is drawn. It decides nothing. `pile.gd`: `Pile`, draws one. `pile_start.gd`: `PileStart`, a pile a level begins with.
- `inventory_tuning.gd` / `inventory_tuning.tres`: number of slots, sizes and times. Change numbers here, never in code.
- `test/test_inventory.tscn`: checks of the rules without nodes. `test/test_bag_panel.tscn`: bag, hotbar and dialog on the full level, with simulated keys, mouse and fingers. `test/test_piles.tscn`: touching, landing, flying, and that nothing is lost. A wrong result prints an error. A phone's own keyboard and the look aren't covered.
- `test/test_load_bag.tscn`, `test/test_load_piles.tscn`: load tests; `--count` is the number of slots or piles. Run from the folder that holds `edenia/`: `"$GODOT" --path edenia --position -6000,-6000 --disable-vsync --fixed-fps 60 res://inventory/test/test_load_bag.tscn -- --count=16`.

## How it works

- `Inventory.add()` returns what didn't fit, `take()` what was taken. Whoever moves items uses these numbers, so nothing is lost or copied. `add()` fills slots of the same kind first; `take()` starts at the last slot.
- A place of the `Hotbar` stands for a kind of item, not for a slot, and shows how many the player has in all slots.
- A new kind goes in the first free place. When there is none, the unlocked item that entered first leaves, the other unlocked ones move left, and the new one is last. Locked ones never move.
- An unlocked item that is used up leaves its place free. A locked one stays, grey, with 0.
- The first place holds the tool, Punch or Wrench; it is selected when no item is. A tap on the selected tool changes it. The keys 2 to 7 are the places beside it, and 1 is the tool.
- With all 6 locked, a tapped item is selected without entering, so it can still be dropped. Closing the bag unselects it.
- `BagPanel` follows one pointer at a time, any finger or the mouse. Godot's own buttons follow only the first finger, which may be on the joystick. Events that Godot makes from another pointer are ignored.
- `BagPanel` takes no focus, or it would use up Tab ([0011](../docs/adr/0011-bag-and-hotbar-keys.md)). It reads its keys in `_unhandled_key_input()`: after text fields and menus, and before `GameMenu` sees Esc.
- The bag's slots stand in the same columns as the hotbar's, so their number in a row is odd: 11 at 1152 wide, 15 at 1404. The column right of them holds the buttons, for now Drop.
- Dragged by its handle, the bag stays under the pointer. Let go, it slides on to open or closed; `slide_part` says from where it goes on. Tab and a tap slide it all the way. It counts as open or closed from the start of the slide.
- Its `Mode`: PLAY takes presses; LOOK only shows, on the touch page and behind the dialog; HIDDEN also closes the bag.
- `BagPanel` and `DropDialog` only report. `SharedMap` makes the `Carrier` with bag and hotbar and takes what they report to the rules; `world/level_hud.gd` connects them ([world](../world/AGENTS.md)).
- `DropDialog` does take focus, as a menu does. It takes Esc in `_input()`, or its text field would use it up. A press outside closes it when let go, so the same press doesn't reach the bag behind it.
- The text field reports a change only at the end of the frame, so Drop and Enter read the number from the field itself.
- A pile is picked up when the player's feet circle meets the box of 32 pixels its icon lies in, at the same height, and not in the air. The first one to touch it gets it. `PileRules` looks only at the squares under the feet, so the number of piles doesn't matter.
- A pile that was dropped onto one under the feet, or fitted only in part, waits until the player has stopped touching it.
- A dropped pile lands in front of the player's feet circle, `drop_gap` away from it, and nowhere else. If that place isn't free, or its square is full, nothing leaves the bag and `No room here` shows. On a table that means on the table: at its edge there is no room.
- A square is full at `square_stacks` stacks, all kinds together. Only dropping looks at this; `add()`, `lay()` and `put_broken()` don't, so a block that breaks there adds one more.
- Other kinds already there: the new pile lies on them, `drop_shift` further on so theirs can still be seen, at most 3 times. Only the one drawn on top shows its number.
- Free: ground without water, pit or an object, with nothing in between.
- A dropped pile is at its place at once for picking up; only its picture flies there, growing from `drop_scale`.
- Piles of one kind that would lie on each other become one, however many stacks that is. A pile never moves once it lies.
- A block may be placed on piles, or broken under them: `settle()` keeps them in their place, in front of the block, or puts those that lay on top on the ground. Items under a low block can be picked up from on top of it too.
- A `Pile` is sorted at its upper edge, so a player who touches it is drawn in front of it. On an object it is sorted just in front of that object, and drawn higher.
- For a saved map, `Inventory`, `Hotbar` and `Piles` each have `put_back()`. The bag comes before the hotbar, which leaves out an unlocked item the bag doesn't hold. A pile is put back as it lay (`Lies`): on the ground, on a block, or under one; otherwise one under a table would end up on it.
- `take_over()` of `Inventory` and `Hotbar` becomes like another one and reports only what differs, so the screen redraws little when a bag comes from the host.
- A level gets a `Piles` node with its `ground`, `objects`, `sorted` node and first piles, and gives it to its `SharedMap`. Without that, nothing can be dropped or picked up.

## Used by other features

- `world/level_hud.tscn` holds the `BagPanel` and the `DropDialog`; `world/testplay_full_level.tscn` has the `Piles`.
- `TouchControls` of [world](../world/AGENTS.md) keeps the jump button from reacting under the hotbar and the bag.
- [building](../building/AGENTS.md) places blocks from the bag, and lays broken ones as piles.
- Uses the kinds of [items](../items/AGENTS.md), `MapSquares` of [world](../world/AGENTS.md), the feet and facing of [player](../player/AGENTS.md), and `SafeArea` and `TouchSlider` of [ui](../ui/AGENTS.md).

## Decisions

- 16 slots of 100, and a hotbar of 7 with the tool in the first. Cost if wrong: one number each; the hotbar's keys too. (2026-12-31)
- Punch and Wrench share one place, as in Growtopia, so 6 stay for items. The other tool is out of sight until the tap. Cost if wrong: the hotbar's layout and one function. (2026-12-31)
- A full hotbar moves left and the oldest unlocked item leaves; holding a place locks it. Cost if wrong: one function. (2026-12-31)
- Tab and the numbers 1 to 7 ([0011](../docs/adr/0011-bag-and-hotbar-keys.md)). Cost if wrong: eight input actions. (2026-12-31)
- A pile is picked up by touching the item itself, not its square, as in Growtopia. Cost if wrong: one function. (2026-12-31)
- The amount to drop is chosen in a dialog in the middle, with everything behind it dimmed, by a slider or by typing the exact number. Exact and hard to miss; it covers the player meanwhile. Cost if wrong: a new layout with the same parts. (2026-12-31)
- `Bag is full` shows just above the hotbar; over the player's head it looks like chat. Cost if wrong: one position. (2026-12-31)
- A dropped item lands 4 pixels in front of the feet, all kinds in one spot, and flies there while it grows. Blocked, it isn't dropped: no other place is looked for, so it never lands where the player didn't aim. Cost if wrong: one function. (2026-12-31)
- At most 10 stacks can be dropped on a square, all kinds together. Without a limit one square could hold items without end. Cost if wrong: one number. (2026-12-31)
- The bag follows the pointer that drags it, as the top bar does, and Drop stands in a column of its own right of the slots. Fewer slots in a row for it. Cost if wrong: a new layout with the same parts. (2026-12-31)
- The backgrounds of bag and hotbar let 20% of the map through. Cost if wrong: one color. (2026-12-31)
- Default: let go halfway, the bag slides on instead of staying there. Cost if wrong: one function. (2026-12-31)
- Default: the dialog starts at all the player has. Cost if wrong: one number. (2026-12-31)
- Default: the full test level has 10 piles of blocks, so that the hotbar and the bag can fill up. Cost if wrong: remove them. (2026-12-31)

## Scaling

Load tests on the full level, time per frame, median (95% of frames are faster than the number in brackets). Desktop: a Mac with Apple M5. Low-end run: the Mac flags in `AGENTS.md`, with the added delay of 20 ms taken off.

| Phase | Desktop | Low-end run |
|---|---|---|
| Bag of 16, closed | 1.3 ms (3.1) | 2.6 ms (3.8) |
| Bag of 16, open | 1.6 ms (3.3) | 3.1 ms (5.0) |
| Bag of 16, all slots drawn again each frame | 3.6 ms (6.3) | 5.8 ms (7.7) |
| Bag of 64, open | 2.1 ms (3.5) | 4.1 ms (6.4) |
| Bag of 64, all slots drawn again each frame | 5.1 ms (7.1) | 6.8 ms (10.8) |
| 100 piles, walking among them | 1.9 ms (3.5) | 3.6 ms (5.5) |
| 100 piles, all amounts changing each frame | 2.1 ms (3.5) | 4.8 ms (6.8) |
| 400 piles, walking among them | 6.4 ms (9.6) | 7.5 ms (9.0) |
| 400 piles, all amounts changing each frame | 8.9 ms (14.0) | 13.2 ms (15.4) |

Memory: 92 to 95 MB. Drawing the piles breaks first.

Past 66 slots the rows of the bag reach the top bar on the smallest screen: let it scroll then. Each pile is a node, kept and used again after it is picked up; past a few thousand, keep only those near the view. Phones, the time the graphics card takes, and a phone's own keyboard: NOT MEASURED.

## More

- [0011](../docs/adr/0011-bag-and-hotbar-keys.md)
