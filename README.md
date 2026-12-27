# Lewt

**Bosses, run time and loot. Nothing else.**

A light dungeon and raid tracker for WoW Forever. One window holds every dungeon's loot, and a small widget follows your run.

[Get Lewt on CurseForge](https://www.curseforge.com/wow/addons/lewt-forever)

<img src="assets/readme/loot-window.png" alt="The loot window" width="838">

## The loot window

`/lewt`, or click Lewt in the AddOns button by the minimap. Inside a dungeon it opens at the next boss.

- **Dungeons** near your level ("All levels" for the rest), their bosses, and each boss's loot.
- **One search** for dungeons, bosses and items, by name, slot or kind ("gloves", "cloth", "trinket", "boe").
- Bind-on-equip items say **BoE**.
- **Loot in groups:** epic, rare, green, recipes, then extras (quest items, keys, reagents).
- **Set pieces, book halves and Darkmoon aces:** click to show the rest.
- **Shift-click** links an item, **Ctrl-click** tries it on, hold **Shift** to compare.
- **Categories:** the box at the top of the list switches between **Dungeons & Raids**, **PvP** (per class, your faction's honor sets (with their wrists and belts), rank rewards, weapons, battleground rewards (Darkspear Islands too) and mounts, each by the rank or reputation it needs) and **Undermine Reals** (what the Real vendor sells, by price, then by kind). The search covers every category at once.
- **Wishlist:** hover an item and click its star (or Alt-click it in a boss's loot). The **★** by the window's controls (with how many you don't have yet) gathers them from every category, and the widget marks bosses that drop one. When one drops, Lewt's notice names it.
- **↙** makes the window compact.
- **Item tooltips** anywhere in the game say which bosses drop the item, unless another addon already does (**Drop sources on tooltips** in the settings).

## The widget

Shows inside a dungeon or raid. Drag it anywhere.

<img src="assets/readme/widget-and-loot.png" alt="The widget, with a boss's loot beside it" width="838">

- **Bosses** tick off as they die. Hover one for what it dropped; click it for its loot beside the widget, right-click to open Lewt on it. Click the dungeon name to open Lewt.
- **★ and a number** after the dungeon's name: starred items still to drop here. Click it for the wishlist.
- **Rares** sit in their own row: faded until seen alive, then lit.
- **Run time** starts at the group's first fight (yours or a nearby group member's) and turns green when every needed boss is dead. Summoned and optional bosses don't count. Hover for your best time, and near the 5 instances an hour, how many you've used. Beat your best and Lewt says so.
- **Gold** is the coin you looted plus what your loot sells for. Hover for the split.
- **Tarnished Undermine Real:** when a boss that drops one dies, the middle of the screen says **Lewt** over the Real's name, until you loot it. Not for a boss you've looted today, or at the cap. Turn it off with **Undermine Real reminder** in the loot window's settings (⚙).
- **↺** starts the run over. Lewt also does this itself when the dungeon is reset (by you, or by a group leader with Lewt) or a boss you've killed dies again.
- **Joining a run halfway:** with another Lewt in the group, the widget ticks the bosses already dead and times the run from its first pull (no best time from it).
- **Wings** (Dire Maul, Scarlet Monastery, Blackrock Spire, Stratholme) count as dungeons of their own.

## Commands

| | |
|---|---|
| `/lewt` | Open Lewt |
| `/lewt reset` | Start the current run over |

AddOns button (or the minimap button): click to open Lewt, right-click to show or hide the widget. Near the 5 instances an hour, its tooltip shows how many you've used and the next reset. "Minimap button" in the loot window's settings (⚙) turns it off.

---

## Development

Link the repo into AddOns, so edits show up after `/reload`:

```bash
ln -s "$PWD" "/Applications/World of Warcraft/_forever_/Interface/AddOns/Lewt"
```

Test and lint (CI runs both on every push):

```bash
lua tests/smoke.lua && luacheck .
```

| | |
|---|---|
| `Core/Init.lua` | Namespace, saved settings, event hub |
| `Core/Run.lua` | The run: kills, time, gold, completion |
| `Core/Items.lua` | How an item is labelled and grouped |
| `Core/Portraits.lua` | Boss portraits, learned in game when missing |
| `Core/Sample.lua` | The sample run shown while Lewt is open |
| `Core/Slash.lua` | `/lewt` and the AddOns button |
| `UI/Style.lua` | The look: colours, panels, borders, shared values |
| `UI/Widget.lua` | The widget |
| `UI/Browser/` | The loot window, built on first open: a file per part (window, columns, settings, search, list, bosses, items), put together in `Main.lua` |
| `Data/` | Instances, loot and item links. Generated |
| `Media/` | Images and the Expressway font |
| `scripts/` | The data job, and the image makers |
| `assets/` | Logo, screenshots, CurseForge text |

### Data

`scripts/build-data.sh` builds `Data/` from the Forever client's tables ([wago.tools](https://wago.tools)) and AtlasLoot Forever's loot. Only IDs are stored; the game supplies names, icons and prices.

```bash
scripts/build-data.sh "/Applications/World of Warcraft/_forever_/Interface/AddOns"
```

What the sources miss is kept by hand in `scripts/build-data.lua` (merges, pairs, route order, wings, summons, extra drops, hidden items) and `scripts/portrait-overrides.lua`. A weekly check opens an issue when Forever's client changes.

### Release

Rename **Unreleased** in `CHANGELOG.md` to the version, commit, then:

```bash
git tag 0.7.2 && git push origin 0.7.2
```

GitHub and CurseForge get "Lewt-0.7.2". A `-beta1` tag goes out as a beta.

### Rules

Free, no ads. Uses only what the game gives addons, never the combat log. Automates nothing, sends nothing.

GPL-2.0-or-later (the loot data comes from AtlasLoot). Expressway: SIL Open Font License.
