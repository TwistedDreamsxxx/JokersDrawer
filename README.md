# Joker's Drawer

A Balatro quality-of-life mod: an expandable inventory for runs with far more Jokers and consumables than the normal rows can show. Version 0.4.0 alpha.

## Requirements

- Balatro (tested with 1.0.1o-FULL on Windows)
- Steamodded 1.0.0~BETA-0827c or newer (tested only with 26.1002.0)
- Lovely 0.8 or newer (tested only with 0.10.0)

## Install

With a mod manager such as r2modman: install the Thunderstore package, which brings Lovely and Steamodded with it.

By hand:

1. Close Balatro and back up `%APPDATA%\Balatro`.
2. Copy the inner `JokersDrawer` folder to `%APPDATA%\Balatro\Mods\JokersDrawer`, so that `Mods\JokersDrawer\JokersDrawer.json` exists.
3. Do not copy `tests` or `backups`.

To uninstall, delete that folder. Your runs keep working without it.

## Use

Press **J** or click **Drawer [J]** under the consumables during blind select, a hand, the shop or a booster pack. It stays closed while a hand is scoring.

Hover a card to read it. Click it to open its controls, which appear right beside it:

| Control | What it does |
| --- | --- |
| **Use** | Uses a consumable. Select any target hand cards before opening the drawer. |
| **Sell** | Sells after a second click on **Confirm**. |
| **Move...** | Type a position and press Enter, or use First / Last / Left / Right. |
| **Protect** | Blocks selling through the drawer. The game's own Sell button still works. |
| **Hide** | Leaves the card out of the grid. It keeps working and keeps its place. |

You can also drag cards. Drop one to the right or left of the grid to send it to the next or previous page.

The drawer stays open after selling or using, on the same tab, page and size. It changes page only when the page is empty. It closes if a card needs you in the main game.

**Show Hidden** shows hidden cards darkened, marked **H**. Protected cards are marked **P**. Both choices are saved with the run whenever the game saves, like the card order.

**Size** switches between 14x4, 10x3 and 7x2 cards per page and is remembered between sessions.

To change the shortcut, edit `key` in `config.lua` before first launch. After that, the saved setting in `%APPDATA%\Balatro\config\JokersDrawer.jkr` takes priority.

## Organize

Sorting happens only when you press a button. **Undo Sort** goes back one sort at a time, until you leave the run.

| Button | Order |
| --- | --- |
| **Scoring** | Chips, +Mult, XChips, XMult, exponents, copy effects, then everything else |
| **Similar** | Duplicates together, next to cards with the same kind of effect |
| **Utility** | Money, card creation, hands and discards, retriggers, other, then scoring Jokers |
| **Rarity** | Rarest first |

**Scoring is a starting point, not the best possible order.** It sorts by type of effect and does not calculate scores.

- **Several effects:** a Joker that both adds and multiplies goes between the two groups. Editions count too.
- **Positional Jokers:** Blueprint, Ceremonial Dagger and similar cards keep their current neighbour, and Brainstorm keeps the same leftmost Joker. This can keep a card out of its usual group.
- **Pinned cards** stay put, and sorting is off while Cryptid locks or rotates the order.
- **Hidden cards** keep their exact place, unless Show Hidden is on; then they are sorted too.

Modded Jokers are recognised from the colour codes in their descriptions, which works in any language. A Joker with an unusual description can land in the wrong group. Position-dependent modded Jokers that are not on the built-in list are recognised only from English text.

## How it treats your cards

- The grid draws the game's real card objects. Nothing is copied or moved out of its area.
- Reordering changes the real Joker order, so it changes scoring order.
- Selling and using go through the game's own button functions, so effects such as Campfire's still trigger.
- Moving a visible card past a hidden one shifts the hidden one by a place, as in the normal row.
- Hide and Protect add a small note to those cards in the run's save. The game ignores it if you remove the mod.

## Test status

Tests run inside real copies of Balatro with simulated mouse and keyboard input.

Mods loaded during the tests: Amulet 3.6.1 (Talisman replacement), Cryptid 0.5.17c, JokerDisplay 2.0.5, HandyBalatro 1.5.1i, StackingJokers 0.3.0, Showman and All in Jest 0.7.3.

The same tests also pass with only Steamodded and Lovely installed, apart from the Cryptid and StackingJokers checks, which need those mods. The author has also played 0.4.0 by hand.

Passed in game:

- Everything from 0.3.0: paging, sizes, tooltips, dragging, moving, selling, using, scoring order, save and reload, shop and booster packs
- Card controls on screen, beside the card and clickable at nine grid positions, including over the bottom text
- Cursor and drags pass through tooltips
- Hide and Protect, including after save and reload; a hidden Campfire still grows
- Drawer stays open after sales and consumable use, with settings kept
- All four sorts and Undo; 400 random rows keep pins, hidden cards and neighbours in place
- Selling a StackingJokers stack

Not tested:

- Controller and touch input
- Hundreds of Jokers, very large numbers, long sessions
- Original Talisman (only Amulet)
- Cryptid's shared Joker/consumable area, its rotating-order modifier and multi-use consumables
- A consumable that really opens something in the main game (only simulated)
- Face-down cards, other languages, other resolutions, macOS and Linux
- Multiplayer
## Credits and license

Made by TwistedDreamsxxx. Most of the code, and the icon, were made with an AI assistant (Claude). The mod was tested in game. MIT license.

Not affiliated with LocalThunk or Playstack.

## Running the tests

`tests\run-sandbox.ps1` runs six groups at once in isolated copies and never touches the real install:

```powershell
powershell -ExecutionPolicy Bypass -File tests\run-sandbox.ps1 -Sandbox <folder>
```

`<folder>\game` must hold a copy of the Balatro folder without `luasteam.dll`, `steam_api64.dll` and `steam_appid.txt`. `<folder>\AppData\Balatro` must hold a copy of the save folder including `Mods`.
