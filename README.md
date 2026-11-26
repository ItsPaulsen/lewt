# Lewt

A small widget for WoW Forever dungeons and raids. It shows the bosses, the run time and what you looted, and nothing else.

```
┌──────────────────────────────────────┐
│ The Deadmines                  12:34 │
│ (●)(●)(●)(●)(●)(●)(●)                │
│ Loot value                    4g 24s │
└──────────────────────────────────────┘
```

- **Bosses:** one portrait each, in order. Killed bosses turn grey and get a tick. Hover a boss to see its name and loot.
- **Run time:** starts when you enter. It keeps running if you die and run back, or `/reload`, and stops (in green) when every boss is dead.
- **Loot value:** coin you looted plus what a vendor pays for the items you looted. Hover it to see the two parts. Your share of party coin counts; vendor sales, mail, trades and quest rewards don't.

It shows only inside a dungeon or raid.

**Looks:** a near-black panel with a 1px black border, square portraits and the Expressway font. With EllesmereUI installed, Lewt follows it by default: its font setting and its accent colour on the title. `/lewt style standard` turns that off.

## Install (development)

Link the repo into the game's addon folder, so edits show up after `/reload`:

```bash
ln -s "$PWD" "/Applications/World of Warcraft/_forever_/Interface/AddOns/Lewt"
```

Change the path to match your WoW install.

## Commands

| | |
|---|---|
| `/lewt show` / `hide` | Show or hide the widget in instances |
| `/lewt lock` / `unlock` | Stop or allow dragging |
| `/lewt reset` | Start the current run over |
| `/lewt position` | Move the widget back to its default spot |
| `/lewt style auto` | `auto` (EllesmereUI's look when it's loaded), `ellesmere` or `standard` |
| `/lewt scale 1.2` | Size, 0.5 to 2 |

Clicking Lewt in the addons button by the minimap shows or hides it too.

## Where things are

| | |
|---|---|
| `Lewt.toc` | The manifest: game version, saved variables, load order |
| `Core/Init.lua` | Namespace, saved settings, event hub |
| `Core/Run.lua` | The current run: kills, time, coin, items |
| `Core/Slash.lua` | `/lewt` and the addon compartment |
| `UI/Style.lua` | The two looks: EllesmereUI and standard |
| `Media/Fonts/` | Expressway, with its licence (SIL Open Font License) |
| `UI/Widget.lua` | The widget |
| `Data/Instances.lua` | Instances, bosses, encounter IDs, portraits, loot IDs |
| `Locales/` | Text. Add `deDE.lua` etc. that only override what they translate |

## Data

`Data/Instances.lua` stores only IDs: encounter, creature, display and item IDs. The game supplies names, icons, quality and vendor prices at runtime, in the player's language. That keeps the file small and means a new item only needs its ID.

Addons can't go online, so new data reaches players in a new release. The plan is a scheduled job that regenerates `Data/Instances.lua` and tags a release. The release workflow then publishes it, and addon managers update it.

## Rules it follows

Lewt follows Blizzard's UI Add-On Development Policy and the WoW API's limits:

- **Free and open:** no payments, ads or donation requests in game, and no obfuscated code.
- **Uses only what the game gives addons:** boss kills from `ENCOUNTER_END`, money from `PLAYER_MONEY`, loot from loot chat lines. It doesn't read the combat log, which WoW Forever closes to addons, and it skips any value the client marks as secret.
- **Automates nothing:** it never acts for the player, sends no chat or addon messages, and has no network access.
- **Data:** only game IDs, gathered from the client's own tables and community-documented sources. Nothing is scraped from Wowhead or other sites.

## Release

Tag a version and push it. The packager fills in the version and builds the zip:

```bash
git tag v0.1.0 && git push --tags
```

Publishing to CurseForge or Wago needs a project ID in `Lewt.toc` and the API key as a repo secret (see `.github/workflows/release.yml`).
