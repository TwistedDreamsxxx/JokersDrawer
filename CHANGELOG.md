# Changelog

## 0.4.0 alpha - 2026-12-26

### Added
- Organize: sort by scoring effect, similarity, utility or rarity, with Undo Sort.
- Hide and Protect for each card, saved with the run, and a Show Hidden button.
- Move to a typed position.

### Changed
- Sell, Use, Move, Protect and Hide now sit beside the selected card instead of at the bottom.
- The drawer stays open after selling or using, and refreshes in place.
- Tooltips no longer react to the cursor, so clicks and drags go straight through them.

## 0.3.0 alpha - 2026-12-26

### Added
- Drag-and-drop reordering, including to the neighbouring page.
- Use button for consumables, through the game's own use function.
- Room for JokerDisplay readouts under the cards.

### Fixed (found by in-game tests)
- Extra tooltip boxes could cover the hovered card and swallow the click.
- The in-run button overlapped the consumable area and could not be clicked.
- Position numbers overlapped JokerDisplay readouts; they are now above the cards.

## 0.2.0 alpha - 2026-12-26 (development step, not released)

### Changed
- Rewritten as a real-card grid: artwork, editions, stickers and tooltips are the game's own.
- Three card sizes, with the choice saved.
- The button is available throughout a run, not only while holding a hand.
- The drawer also opens in booster packs.
- Steamodded and Lovely requirements declared in the metadata.

### Fixed (present in 0.1.0)
- Selling skipped the game's sell button function, so "when a card is sold" effects such as Campfire's did not trigger.
- Reordering ignored All in Jest's pins and Cryptid's order locks.
- Face-down cards could not be moved or sold, although the game allows it.
- Shared Joker/consumable area (possible with Cryptid) was not handled. Not yet tested in game.

## 0.1.0 alpha

- Original prototype. A copy is in `backups\prototype-0.1.0`.
