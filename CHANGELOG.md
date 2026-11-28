# Changelog

## Unreleased

## 0.3.2

- The Tier 0.5 summons are listed with their loot, as AtlasLoot has them: Theldren, Mor Grayhoof, Lord Valthalak, Isalien, Kormok, and Sothos and Jarien. They sit at the bottom of the boss list, apart, and don't count toward finishing a run.
- Bosses are in the order you meet them, as DungeonJournal lists them, in every dungeon it covers (AtlasLoot follows its map numbers: Stratholme: Undead started at Magistrate Barthilas, BRD at Lord Roccor).

## 0.3.1

- Lewt's own logo as its icon in the addon list and the AddOns button.

## 0.3.0

**Widget**
- The run timer starts at the first fight, not on entering.
- A run starts over by itself when a boss you've killed dies again (the dungeon was reset); ↺ starts one by hand.
- Drag it any time.
- The Gold Summary shows "Vendor gold" instead of an item count.

**Loot**
- Groups, half a row apart: epic, rare, green, recipes, then extras (food, reagents, quest items, keys, books).
- More AtlasLoot-style labels: "Reagent" for anything used in crafting, "Toy", "Miscellaneous", "Food & Drink".
- Darkmoon aces open their deck.
- Left out: weekly quest items (they rotate), Volatile Rum, and plain vendor drinks.

**Look**
- The loot window is neutral dark grey, like EllesmereUI's Dark Mode frames, and fully opaque.
- All three columns fade at the top and bottom; the loot column has a thin scroll bar.
- Dire Maul's wings read "Dire Maul: East" and so on.

## 0.2.1

- The dungeon list shows names only, no level ranges.
- The › on items with more to show is gone; their tooltip says "Click to show more".
- Shirts are left out of boss loot (Master Builder's Shirt, Sawbones Shirt).
- Recipes (plans, patterns, blueprints) sit apart below the drops, with quest items and keys.
- Loot not known yet (Onyxia's Lair) reads "Loot unknown", "Not known for Forever yet" under it.

## 0.2.0

**Loot**
- Click to show more: set pieces ("Set item:" in green) open the rest of their set; book halves, quest items and tokens open what they lead to. A › marks these items.
- Item lines as AtlasLoot writes them: "Staff", "Wand", "Two-Hand Sword", "One-Hand, Axe", "Off Hand, Shield", "Back", "Reagent", "Quest".
- Quest items, keys and book halves sit a row apart below the drops.
- Hold Shift while hovering an item to compare it with what you wear.
- Smaller item rows, the item name leading.
- Forever's new dungeons get the drops Wowhead records that AtlasLoot doesn't list yet. Onyxia's Lair, remade on Forever, shows its loot as not known yet.

**Runs**
- A run is complete once every needed boss is dead, as DungeonJournal decides: summoned, quest-spawned and optional bosses don't hold it open, and the Lost Dwarves (friendly to the Alliance) are left off for Alliance players.
- Removed bosses that aren't fights of their own: Blood Steward of Kirtonos, Highland Horror, Ravasaur Hunters; King Op is a rare.

## 0.1.0

First release.

**Widget** (shows in dungeons and raids)
- Boss portraits, five to a row; killed bosses turn grey with a tick.
- Rares in their own row: faded until spotted alive, then lit with a soft pulsing glow.
- Run time and gold looted (coin plus the vendor value of drops); hover the gold for the breakdown.
- Hover a boss for its loot, click it to open Lewt on that boss.
- Follows the wing you're in (Dire Maul, Scarlet Monastery, Blackrock Spire, Stratholme).

**Loot** (`/lewt`)
- Every dungeon and raid out on Forever, with Forever's new dungeons, sorted by level and kept near your level unless "All levels" is on.
- One search across dungeons, bosses and items.
- Inside a dungeon, opens at the next boss still alive.
- Compact mode with short names (RFC, DM:W, UBRS).
- Item tooltips open above the item; comparisons stay beside them.

**Commands**
- `/lewt` opens Lewt; `/lewt reset` starts the current run over.

Loot data from AtlasLoot Classic Forever (GPL). Lewt is licensed GPL-2.0-or-later.
