# Lewt

A small widget for WoW Forever dungeons and raids, and a window with every dungeon's loot, for planning before you go in. It shows bosses, run time and loot, and nothing else: no quests, maps, routes, drop rates, PvP or crafting.

```
┌──────────────────────────────┐
│ Deadmines              18:42 │
│ [■]  [■]  [■]  [■]  [■]      │
│ [■]  [■]  [■]                │
│                       4g 24s │
└──────────────────────────────┘
```

## The widget

Shown only inside a dungeon or raid.

- **Bosses:** one portrait each, in order, five to a row. The widget is always one full row wide, so it keeps its size from dungeon to dungeon. Killed bosses turn grey and get a tick. Hover a boss for its loot; click it to open Lewt on that boss, scrolled to and highlighted. Rares sit in a row of their own, faded until one is seen alive, then lit; they don't count toward finishing the run.
- **Portraits:** Classic bosses have them from the start. Forever's new bosses aren't in any data Lewt can use, so they start as a tile with their first letter, and Lewt learns each one's portrait the first time you see that boss (nameplate, target or mouseover). Learned portraits are kept for your account.
- **Run time:** starts at your first fight inside (waiting at the entrance doesn't count). It keeps running if you die and run back, or `/reload`, and stops (in green) when every boss the run needs is dead; summoned and optional bosses don't count. A boss that dies twice means the dungeon was reset: a new run starts. The ↺ beside the title starts one by hand.
- **Wings:** Dire Maul (East, West, North), Scarlet Monastery (Graveyard, Library, Armory, Cathedral), Blackrock Spire (Lower, Upper) and Stratholme (Living, Undead) are one instance to the game, but Lewt treats each wing as its own dungeon: the widget works out which wing you're in from your subzone (or the first boss you kill) and shows that wing's bosses, so a wing run completes on its own.
- **Rares:** a separate row under the bosses lists the rares this dungeon can have. They don't count toward completing the run; one the game reports kills for is ticked off when it dies.
- **Gold:** the coin you looted plus what a vendor pays for the items you looted, under the run time, in gold and silver (copper only while it's under 1 silver). Hover it for the Gold Summary: looted gold and vendor gold, separately. Your share of party coin counts; vendor sales, mail, trades and quest rewards don't.

## The loot window

`/lewt`, or click Lewt in the addons button by the minimap. Inside an instance it opens on that instance. Three columns, each pick filling the next:

- **Instances:** dungeons and raids, grouped and sorted by level. The list keeps to instances near your level (within 5 levels; at 60 it starts at Maraudon); "All levels" shows the rest. The ↙ beside the close button makes the window compact: short names in the sidebar (RFC, DM:W, UBRS, Ony), bosses without portraits, narrower columns, and no search or settings; ↗ brings it back.
- **Bosses:** a round portrait and the name. Forever's new bosses' portraits come from creature caches and hand-checked Wowhead IDs (`scripts/portrait-overrides.lua`); any still missing are learned the first time you see the boss in game.
- **Loot:** the picked boss's items, each with its icon, name in its quality colour and slot ("Head, Cloth", "Trinket"). Hover for the item's tooltip, shift-click to link it, ctrl-click to try it on.

One search box finds instances, bosses and items, and shows only the bosses that match. Item names match once the game has the item's data; the first search asks for it, and results fill in as it arrives.

The window's frames aren't built until you first open it, so it costs nothing before that. The loot data is item ID numbers only, about 24 KB.

## Look

One look, always the same: panels with 3px rounded corners and a faint white 1px border (brighter along the top), as EllesmereUI's frame, round boss portraits with a 1px ring, square item icons, the Expressway font and a soft bronze accent (#DCA77F). The widget's surface is light (#020202 at 80%) so the game shows through during a run; the loot window's is opaque neutral #111111 (a touch lighter at the top), as EllesmereUI's Dark Mode frames, for reading. In the loot window, the instance list sits in a darker full-width sidebar (the selected row gets a bronze bar and a wash that fades to the right, as in EllesmereUI's menu), a 1px line separates bosses from loot, and the window casts a soft shadow.

## Commands

| | |
|---|---|
| `/lewt` | Open Lewt |
| `/lewt help` | List the commands |
| `/lewt reset` | Start the current run over |

In the addons button by the minimap: click to open Lewt, right-click to show or hide the widget.

The widget can be dragged into place any time. While Lewt is open, it shows too (a sample run when you're not in an instance). "Show widget", a checkbox at the bottom of the dungeon list, turns it on or off.

## Install (development)

Link the repo into the game's AddOns folder, so edits show up after `/reload`:

```bash
ln -s "$PWD" "/Applications/World of Warcraft/_forever_/Interface/AddOns/Lewt"
```

## Where things are

| | |
|---|---|
| `Lewt.toc` | The manifest: game version, saved variables, load order |
| `Core/Init.lua` | Namespace, saved settings, event hub |
| `Core/Run.lua` | The current run: kills, time, coin, items; opening Lewt |
| `Core/Portraits.lua` | Boss portraits, and learning the ones the data lacks |
| `Core/Sample.lua` | The sample run the widget shows while Lewt is open |
| `Core/Slash.lua` | `/lewt` and the addon compartment |
| `UI/Style.lua` | The look, and the shared panel and border helpers |
| `UI/Widget.lua` | The widget |
| `UI/Browser.lua` | The loot window, built on first open |
| `Data/Instances.lua` | Instances and bosses. Generated |
| `Data/Loot.lua` | Item IDs per boss. Generated |
| `Media/Fonts/` | Expressway, with its licence (SIL Open Font License) |
| `Media/Corners/` | Rounded-corner images, made by `scripts/make-corners.py` |
| `Locales/` | Text. Add `deDE.lua` etc. that only override what they translate |
| `scripts/` | The data job |
| `tests/smoke.lua` | Headless test: loads the addon against a stubbed WoW API and plays a run |

## Data

The two data files store only IDs: encounter, creature, display and item IDs. The game supplies names, icons, quality and vendor prices at runtime, in the player's language.

They're generated by `scripts/build-data.sh` from:

- **The WoW Forever client's own tables** (DungeonEncounter and Map, from [wago.tools](https://wago.tools)): which bosses each instance has, in order, and the IDs the game reports when one dies.
- **AtlasLoot Forever's loot tables:** bosses' creature and portrait IDs, level ranges and loot.

To update, install or unpack the latest AtlasLoot Forever, then:

```bash
scripts/build-data.sh "/Applications/World of Warcraft/_forever_/Interface/AddOns"
```

It prints a report: raids left out because they aren't out on Forever yet, instances it couldn't place, bosses with no kill event, and client bosses AtlasLoot has no entry for. Names that don't line up between the two sources go in the `ALIASES` table in `scripts/build-data.lua`.

**Portraits for Forever's new bosses:** AtlasLoot has no display IDs for them, so the job takes them from game creature caches: `Cache/WDB/<locale>/creaturecache.wdb`, which holds what Forever's server told that client about every creature it met. Pass caches from other computers as extra arguments; this install's own cache is read too. A cache only covers creatures met since the last game update (WoW clears it then), so copy it after running the dungeons you want. Bosses no cache has yet can be typed into `scripts/portrait-overrides.lua`, with a note of where each number came from; the report flags any override a cache disagrees with. Until then, Lewt learns portraits in game.

```bash
scripts/build-data.sh "/Applications/World of Warcraft/_forever_/Interface/AddOns" ~/Desktop/creaturecache.wdb
```

**Which raids are listed:** only raids that are out on Forever. A raid counts as out once AtlasLoot gives it Forever loot (item IDs from 250000 up) or lists it as Forever content; until then it's left out. Molten Core, Blackwing Lair and the rest appear by themselves the first time the job runs after AtlasLoot adds their Forever loot.

**When to update:** the generated files record the client build and AtlasLoot version they came from. Every Monday a GitHub check compares that build with Forever's latest and opens an issue when it changed. After updating AtlasLoot, rerun the job yourself; GitHub can't see your AddOns folder.

## Testing

```bash
lua tests/smoke.lua
```

It catches errors and wrong data shapes, not visuals; check those in the game (open `/lewt` outside a dungeon to see the widget's sample run). CI runs it and luacheck on every push.

## Rules it follows

Lewt follows Blizzard's UI Add-On Development Policy and the WoW API's limits:

- **Free and open:** no payments, ads or donation requests in game, and no obfuscated code.
- **Uses only what the game gives addons:** boss kills from `ENCOUNTER_END`, money from `PLAYER_MONEY`, loot from loot chat lines. It doesn't read the combat log, which WoW Forever closes to addons, and it skips any value the client marks as secret.
- **Automates nothing:** it never acts for the player, sends no chat or addon messages, and has no network access.
- **Points the game at its own art:** portraits and icons are drawn by the game; Lewt ships no Blizzard images.

## Release

Tag a version and push it. The packager builds the zip:

```bash
git tag v0.1.0 && git push --tags
```

Publishing to CurseForge or Wago needs a project ID in `Lewt.toc` and the API key as a repo secret (see `.github/workflows/release.yml`).

## Licence

GPL-2.0-or-later (see `LICENSE`), because the loot data comes in part from AtlasLoot Forever (GPL-2.0). The Expressway font is under the SIL Open Font License.
