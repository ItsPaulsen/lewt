-- English strings. Other locales go in their own file and only override what
-- they translate: a missing key falls back to the English text (the key itself).
local _, ns = ...

ns.L = setmetatable({}, {
    __index = function(t, key)
        rawset(t, key, key)
        return key
    end,
})

local L = ns.L

L.EMPTY = "Kills show up here"
L.WING_UNKNOWN = "Finding your wing..." -- a winged dungeon, before its first mobs
L.GOLD_SUMMARY = "Gold"
L.REAL = "Undermine Real" -- as Lewt says it, without "Tarnished"
L.REAL_REMINDER = "Undermine Real reminder"
L.MINIMAP_BUTTON = "Minimap button"
L.ITEM_SOURCES = "Drop sources on tooltips" -- the "Drops from" line on item tooltips
L.SETTINGS = "Settings"
L.COMPACT = "Compact"
L.EXPAND = "Expand"
L.NEW_BEST = "New best"
L.REAL_LEWT = "Lewt" -- over the Real: the verb (slang for loot), and our name
L.WISHLIST = "Wishlist"
L.WISH_EMPTY_TITLE = "Nothing starred yet"
L.WISH_EMPTY = "Star an item to collect it here."
L.PVP = "PvP"
L.CAT_PVE = "Dungeons & Raids"
L.CAT_PVE_SHORT = "PvE"
L.CAT_ALL = "All" -- the category box while searching (the search covers every category)
L.CAT_REALS = "Undermine Reals"
L.CAT_REALS_SHORT = "Reals"
L.CAT_SETS = "Sets"
L.SET_TIER = "Tier %s" -- over a class's sets in Sets: "Tier 1", "Tier 0.5"
L.REAL_PRICE = "%d Reals"
L.REAL_TRINKETS = "Trinkets"
L.REAL_CLOAKS = "Cloaks"
L.REAL_RINGS = "Rings"
L.REAL_CLOTH = "Cloth"
L.REAL_LEATHER = "Leather"
L.REAL_MAIL = "Mail"
L.REAL_PLATE = "Plate"
L.REAL_IDOLS = "Idols"
L.REAL_LIBRAMS = "Librams"
L.REAL_TOTEMS = "Totems"
L.REAL_OTHER = "Other"
L.PVP_WEAPONS = "Weapons"
L.PVP_MOUNTS = "Mounts"
L.PVP_RANK_REWARDS = "Rank Rewards"
L.PVP_RANK = "Rank %d" -- over a group of PvP gear, as the game's PvP window says it
L.PVP_NO_RANK = "No rank" -- over PvP gear that needs no rank (honor and marks only)
L.PVP_FROM = "%s · %s" -- a battleground mount: "Exalted · Alterac Valley"
L.PVP_CLASS_SET = "Class Set"
L.PVP_SPEC_SET = "%s Set"
L.MOUNT = "Mount"
L.PET = "Pet"
L.SPEC_FERAL = "Feral"
L.SPEC_BALANCE = "Balance"
L.SPEC_RESTORATION = "Restoration"
L.SPEC_ELEMENTAL = "Elemental"
L.SPEC_ENHANCEMENT = "Enhancement"
L.SPEC_HOLY = "Holy"
L.SPEC_RETRIBUTION = "Retribution"
L.SPEC_HEALING = "Healing"
L.SPEC_SHADOW = "Shadow"
L.SPEC_FERAL_TANK = "Feral Tank"
L.SPEC_PROTECTION = "Protection"
L.SPEC_ARMS_FURY = "Arms & Fury"
L.WISH_ADD = "Add to wishlist"
L.WISH_REMOVE = "Remove from wishlist"
L.HAVE_IT = "You have this"
L.WISH_ALT_CLICK = "Alt-click: Add to wishlist"
L.WISH_ALT_CLICK_REMOVE = "Alt-click: Remove from wishlist"
L.WISH_HERE = "Starred items still to drop here" -- the widget's ★ count
L.CLICK_OPEN_WISHLIST = "Left-click: Open the wishlist"
L.TIME = "Time"
L.BEST = "Best"
L.NO_BEST = "No best time yet" -- the run time's tooltip, before a finished run here
L.INSTANCES = "Instances"
L.COUNT_OF = "%d of %d"
L.NEXT_RESET = "Next reset"
L.IN_MINUTES = "(%dm)"
L.LOOTED_GOLD = "Looted"
L.VENDOR_VALUE = "Vendor"
L.KILLED_AT = "Killed +%s" -- time into the run, as the widget's timer
L.KILLED_EARLIER = "Killed earlier this lockout" -- a raid boss dead before this run (the raid lockout)
L.SPOTTED_AT = "Spotted +%s" -- a rare, first seen alive
L.CLICK_LOOT = "Left-click: See loot"
L.RIGHT_CLICK_OPEN = "Right-click: Open in Lewt"
L.DROPPED = "Dropped"

L.CMD_HELP = "/lewt opens Lewt. /lewt reset starts the run over."
L.CMD_SHOWN = "Widget shown in dungeons and raids."
L.CMD_HIDDEN = "Widget hidden. Turn it back on in /lewt."
L.CMD_RESET = "Run reset."
L.RESET_RUN = "Start the run over"
L.RESET_RUN_HINT = "Clears the time, kills and gold."
L.COMPARTMENT_HINT = "Left-click: Open Lewt"
L.COMPARTMENT_HINT_RIGHT = "Right-click: Show or hide the widget"

-- Loot browser
L.SEARCH = "Search"
L.SHOW_WIDGET = "Show widget"
L.ALL_LEVELS = "All levels"
L.DUNGEONS = "Dungeons"
L.RAIDS = "Raids"
L.NO_LOOT = "No loot listed"
L.CLASS_PLURAL = "%ss" -- "Hunters"
L.FILTER_FOR = "Filter for %s" -- the class toggle's tooltip, off: "Filter for Hunters"
L.FILTERED_FOR = "Filtered for %s" -- and on
L.NOTHING_USABLE = "Nothing for %s" -- a boss's loot, all hidden by the class filter
L.HIDES = "Hides %s" -- under it, muted: "Hides cloth, plate, shields, spell gear, Defense gear, feral gear and weapons you can't use"
L.ARMOUR_NAMES = { [1] = "cloth", [2] = "leather", [3] = "mail", [4] = "plate", [6] = "shields" }
L.SPELL_GEAR = "spell gear"
L.PHYSICAL_GEAR = "physical gear" -- Strength, Agility, attack power: not a caster's
L.DEFENSE_GEAR = "Defense gear"
L.FERAL_GEAR = "feral gear" -- Feral Combat, attack power in Cat and Bear form: a druid's
L.PHYSICAL_ONE_HANDERS = "physical one-handers"
L.OTHER_WEAPONS = "weapons you can't use"
L.AND = "and"
L.REAGENT = "Reagent" -- an item's sub-line for crafting materials
-- Weapon types by the game's weapon subclass ID, singular as AtlasLoot
-- writes them.
L.WEAPONS = {
    [0] = "Axe", [1] = "Axe", [2] = "Bow", [3] = "Gun", [4] = "Mace", [5] = "Mace",
    [6] = "Polearm", [7] = "Sword", [8] = "Sword", [10] = "Staff", [13] = "Fist Weapon",
    [15] = "Dagger", [16] = "Thrown", [18] = "Crossbow", [19] = "Wand", [20] = "Fishing Pole",
}
L.WEAPON_ALONE = { [2] = true, [3] = true, [6] = true, [10] = true, [16] = true, [18] = true, [19] = true, [20] = true }
L.WEAPON_TWO_HAND = { [1] = true, [5] = true, [8] = true }
L.TWO_HAND = "Two-Hand, %s" -- as "One-Hand, Sword"
L.SHIELD = "Shield"
L.QUEST = "Quest" -- an item's sub-line for quest items
L.MISC = "Miscellaneous"
L.TOY = "Toy"
L.FOOD_DRINK = "Food & Drink" -- as the game names it
L.POTION = "Potion"
L.FIRST_AID = "First Aid"
L.SET_ITEM = "Set item:" -- before a set piece's slot line, in green
L.SET_TOKEN = "Set token:" -- before a tier token's slot and classes, in green
L.BOE = "BoE" -- at the end of a bind-on-equip item's slot line
-- Item tooltips: who drops it ("Edwin VanCleef · Deadmines").
L.SOURCE_ALSO = "Also" -- in Lewt's own loot, before the other bosses that drop it
L.SOURCE_MORE = "and %d more"
L.SOURCE_BOSSES = "Any of %d bosses" -- a drop shared by many bosses of a dungeon
-- Words people search by that the slot line doesn't say ("gloves" for
-- Hands), per slot; lower case.
L.SLOT_WORDS = {
    INVTYPE_HEAD = "helm helmet hat hood", INVTYPE_NECK = "necklace amulet",
    INVTYPE_SHOULDER = "shoulders", INVTYPE_CLOAK = "cloak cape",
    INVTYPE_CHEST = "chest", INVTYPE_ROBE = "chest robe", INVTYPE_WRIST = "bracers bracer",
    INVTYPE_HAND = "gloves gauntlets", INVTYPE_WAIST = "belt girdle", INVTYPE_LEGS = "pants leggings",
    INVTYPE_FEET = "boots", INVTYPE_FINGER = "ring", INVTYPE_HOLDABLE = "off-hand offhand",
    INVTYPE_2HWEAPON = "two-handed two hand 2h", INVTYPE_WEAPON = "one-handed one hand 1h",
    INVTYPE_WEAPONMAINHAND = "one-handed one hand 1h main-hand mainhand",
    INVTYPE_WEAPONOFFHAND = "one-handed one hand 1h off-hand offhand",
}
L.CLICK_SHOW_MORE = "Click to show more" -- an item that leads to more items (a book half, a quest item)
-- Loot not known yet (Forever remade the instance, or nothing's listed yet).
L.LOOT_PENDING = "Loot unknown"
L.LOOT_PENDING_WHY = "Not known for Forever yet"
L.LOOT_MORE = "May be more loot"
L.LOOT_MORE_WHY = "New raid, still being found"
L.NO_RESULTS = "Nothing matches"
L.NO_RESULTS_FOR = "No results for \"%s\"" -- the search, as typed
L.NO_RESULTS_HINT = "Try a boss, an item, or a slot like \"gloves\"."
L.BONUS_BOSS = "Bonus boss" -- under a hidden, optional raid boss's name (Umbrinoth)
L.SUMMON = "Tier 0.5 summon" -- under a summoned boss's name in the boss list
L.SUMMON_PALADIN = "Paladin mount quest" -- Death Knight Darkreaver
L.SUMMON_WARLOCK = "Warlock mount quest" -- Lord Hel'nurath
L.RARE = "Rare"
