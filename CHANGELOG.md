# Changelog

## Unreleased

- The boss and loot columns fade at the top and bottom while there's more to scroll, as the dungeon list does.
- Dire Maul's wings are named as the others: "Dire Maul: East", "Dire Maul: West", "Dire Maul: North".
- Boss portraits in the list are 26px, inset in their rows as the item icons are; the search's clear × tints like the other icons.
- The run timer starts at the first fight inside, not on entering, so waiting at the entrance doesn't count.
- The widget can be dragged any time, not only while Lewt is open.
- The loot window is fully opaque, so its list fades no longer flicker at the edge when the window is dragged.
- The ↺ shows on the sample widget too, redrawn in the shape of Tabler's reload icon.
- The loot column shows a thin scroll bar when its loot doesn't fit, as EllesmereUI's, in the margin by the window's edge: drag it, or scroll as before.
- The dungeon list's fades and rows end on the sidebar's exact pixel edge, so no sliver shows as the window moves.
- Epic drops sit a group apart above the rare ones.
- The Gold Summary shows "Vendor gold" (what your loot sells for) instead of "Vendor items (n)", whose count mostly measured trash.
- A run starts over by itself when a boss it has dead dies again (the dungeon was reset, even if you didn't see the reset message). The widget has a ↺ button to start it over by hand.
- The loot window is neutral dark grey (#111111), like EllesmereUI's Dark Mode frames, instead of warm brown-black.
- The space between loot groups is half a row.
- A single recipe sits with the other extras instead of a group of its own (Quartermaster Zigris: Plans: Annihilator by the footlocker).
- Books sit with the quest items, not with the profession recipes (The Beast).
- Gordok Green Grog and Kreeg's Stout Beatdown say "Food & Drink".
- Darkmoon aces (Warlords, Portals, Elementals, Beasts) open their deck: the deck and its card on top, all eight cards under.
- Recipes are a group of their own, a row apart from the other extras (Knot Thimblejack's Cache: patterns, then Gordok Ogre Suit and Ogre Tannin).
- Food and drink sit apart below the drops (Stomper Kreeg's drinks, after Kreeg's Mug). Volatile Rum is gone, as it's no longer in the game, and so are the plain drinks Evermurky and Molasses Firewater.
- Green drops sit a row apart below the rare ones, as AtlasLoot lays them out (Guard Mol'dar).
- Toys say "Toy" (Piccolo of the Flaming Fire).
- Items for Forever's weekly dungeon quests are left out of the loot (Freya's Sigil, Essence of Eranikus), as they rotate.
- Miscellaneous items (Amber Voodoo Feather) say "Miscellaneous" and sit apart below the drops; anything used in crafting (Undeath Engine, Lich's Index Finger, Bottled Screams, Wail of the Banshee, Eye of Arachnida) says "Reagent" and sits apart with the other extras (Righteous Orb under the book halves).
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
