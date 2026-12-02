-- Battlegrounds AtlasLoot doesn't list yet, kept by hand: each reward and
-- the standing it needs, from Wowhead's Forever PvP guide (its vendor
-- tables and its vendors' lists, checked 2026-12-02; the game's files hide
-- many of these). Same shape as Data/PvP.lua's battlegrounds, which
-- Core/PvP.lua lists after them. Drop one here once the build script
-- finds it in AtlasLoot.
--
-- standing: the game's standing label number (5 Friendly, 6 Honored,
-- 7 Revered, 8 Exalted).
local _, ns = ...

ns.PVP_BATTLEGROUNDS = {
    -- Darkspear Islands: Theramore Expeditionary Force (Alliance) and
    -- Darkspear Raiders (Horde). The same rewards under each side's names,
    -- in the same order; most come in level brackets, highest first.
    {
        name = "Darkspear Islands",
        mark = 274895, -- Darkspear Islands Mark of Honor
        before = "Alterac Valley", -- from level 28: after Arathi Basin (20), before AV (51)
        Alliance = {
            271953, 271955, 271954, 271956, 272957, 271957, 271959, 271945, 271948, 271950, 271940, 271946, 271949, 271951, 271941, 276504, -- Exalted: shoulders (60), gloves (60, 50) for each armour type, tabard
            271932, 271933, 271934, 271935, 271928, 271929, 271930, 271931, 271936, 271937, 271938, 271939, 271924, 271925, 271926, 271927, -- Revered: off-hand, spellblade, mace, two-hand reaper (58, 48, 38, 28)
            271907, 271921, 271922, 271923, 271917, 271918, 271919, 271920, 271913, 271914, 271915, 271916, 271908, 271909, 271910, 271911, 17348, 17351, -- Honored: cloak, neck, two rings (58, 48, 38, 28), Major Healing / Mana Draught
            271903, 271905, 271906, 271904, 17349, 17352, 272055, 272054, 272053, 272058, 272057, 272056, -- Friendly: two trinkets (48, 33), Superior Healing / Mana Draught, rations, bandages
        },
        Horde = {
            272103, 272105, 272104, 272106, 272958, 272107, 272108, 272097, 272099, 272101, 272095, 272098, 272100, 272102, 272096, 276502, -- Exalted: shoulders (60), gloves (60, 50) for each armour type, tabard
            272087, 272088, 272089, 272090, 272083, 272084, 272085, 272086, 272091, 272092, 272093, 272094, 272079, 272080, 272081, 272082, -- Revered: off-hand, spellblade, mace, two-hand reaper (58, 48, 38, 28)
            272063, 272076, 272077, 272078, 272072, 272073, 272074, 272075, 272068, 272069, 272070, 272071, 272064, 272065, 272066, 272067, 17348, 17351, -- Honored: cloak, neck, two rings (58, 48, 38, 28), Major Healing / Mana Draught
            272061, 272059, 272060, 272062, 17349, 17352, 272055, 272054, 272053, 272058, 272057, 272056, -- Friendly: two trinkets (48, 33), Superior Healing / Mana Draught, rations, bandages
        },
        standing = {
            [271953] = 8, [272103] = 8, [271955] = 8, [272105] = 8, [271954] = 8, [272104] = 8, [271956] = 8, [272106] = 8,
            [272957] = 8, [272958] = 8, [271957] = 8, [272107] = 8, [271959] = 8, [272108] = 8, [271945] = 8, [272097] = 8,
            [271948] = 8, [272099] = 8, [271950] = 8, [272101] = 8, [271940] = 8, [272095] = 8, [271946] = 8, [272098] = 8,
            [271949] = 8, [272100] = 8, [271951] = 8, [272102] = 8, [271941] = 8, [272096] = 8, [276504] = 8, [276502] = 8,
            [271932] = 7, [272087] = 7, [271933] = 7, [272088] = 7, [271934] = 7, [272089] = 7, [271935] = 7, [272090] = 7,
            [271928] = 7, [272083] = 7, [271929] = 7, [272084] = 7, [271930] = 7, [272085] = 7, [271931] = 7, [272086] = 7,
            [271936] = 7, [272091] = 7, [271937] = 7, [272092] = 7, [271938] = 7, [272093] = 7, [271939] = 7, [272094] = 7,
            [271924] = 7, [272079] = 7, [271925] = 7, [272080] = 7, [271926] = 7, [272081] = 7, [271927] = 7, [272082] = 7,
            [271907] = 6, [272063] = 6, [271921] = 6, [272076] = 6, [271922] = 6, [272077] = 6, [271923] = 6, [272078] = 6,
            [271917] = 6, [272072] = 6, [271918] = 6, [272073] = 6, [271919] = 6, [272074] = 6, [271920] = 6, [272075] = 6,
            [271913] = 6, [272068] = 6, [271914] = 6, [272069] = 6, [271915] = 6, [272070] = 6, [271916] = 6, [272071] = 6,
            [271908] = 6, [272064] = 6, [271909] = 6, [272065] = 6, [271910] = 6, [272066] = 6, [271911] = 6, [272067] = 6,
            [271903] = 5, [272061] = 5, [271905] = 5, [272059] = 5, [271906] = 5, [272060] = 5, [271904] = 5, [272062] = 5,
            [17348] = 6, [17351] = 6, [17349] = 5, [17352] = 5,
            [272055] = 5, [272054] = 5, [272053] = 5, [272058] = 5, [272057] = 5, [272056] = 5,
        },
    },
}
