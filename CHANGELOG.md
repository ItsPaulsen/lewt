# Changelog

## Unreleased

- In-instance widget: boss portraits, run time, and gold (coin plus items' vendor value; hover for the Gold Summary). Clicking a boss opens the browser on it.
- Rounded panels. The widget is light over the game; the browser is near-opaque.
- Forever's new bosses start as a letter tile, and Lewt learns their portraits the first time you see them.
- One look: near-black panel with 3px corners and a faint white 1px border (as EllesmereUI's frame), round boss portraits, square item icons, a soft bronze accent and the Expressway font (bundled, SIL Open Font License).
- Wings (Dire Maul, Scarlet Monastery, Blackrock Spire, Stratholme) are separate entries; the widget follows the wing you're in and a wing run can complete. Rares get their own row in the widget.
- Data for 29 dungeons and raids, generated from the WoW Forever client's tables and AtlasLoot Forever's loot tables. Raids not yet out on Forever (no Forever loot) are left out until they are.
- The browser list keeps to instances near your level by default; "All levels" shows the rest. Searches cover everything and show only matching bosses.
- A weekly GitHub check opens an issue when Forever's client build changes, as a reminder to rerun the data job.
- Loot browser (`/lewt`), built on first open, with one search across instances, bosses and items.
- While the browser is open, the widget shows (a sample run outside instances) and can be dragged into place. "Show widget" in the browser turns it on or off.
- `/lewt demo` shows the widget anywhere with a made-up run and reports how long it took to draw.
- Licence is now GPL-2.0-or-later, for the AtlasLoot-derived loot data.
