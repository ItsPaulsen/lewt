-- Class sets in the loot window's Sets: Tier 1 and Tier 0.5, each class's
-- versions by role, newest tier first. Kept by hand:
--  * Tier 1: the client's ItemSet table (2098-2115, via wago.tools), roles
--    as AtlasLoot Forever names them.
--  * Tier 0.5: the versions Forever's Deliana sells (Wowhead, checked
--    2026-12-15), from AtlasLoot's ItemSet list; its other versions are
--    Season of Discovery's. Roles from each version's stats.
-- Each piece: { itemID, from }, from = the token that drops to make a
-- Tier 1 piece. Tier 0.5 pieces have none:
-- they're upgraded at a vendor, and the Tier 0 piece is on its boss.
local _, ns = ...

ns.SETS = {
    DRUID = {
        { tier = "1", name = "Grovekeeper Eclipse", role = "SPEC_BALANCE", pieces = { { 280998, 279031 }, { 280999, 279028 }, { 281000, 279024 }, { 281003, 279034 }, { 281001, 279037 }, { 281002, 279040 } } },
        { tier = "1", name = "Grovekeeper Ferocity", role = "SPEC_FERAL", pieces = { { 280992, 279031 }, { 280993, 279028 }, { 280994, 279024 }, { 280997, 279034 }, { 280995, 279037 }, { 280996, 279040 } } },
        { tier = "1", name = "Grovekeeper Rage", role = "SPEC_FERAL_TANK", pieces = { { 280986, 279031 }, { 280987, 279028 }, { 280988, 279024 }, { 280991, 279034 }, { 280989, 279037 }, { 280990, 279040 } } },
        { tier = "1", name = "Grovekeeper Raiment", role = "SPEC_RESTORATION", pieces = { { 280977, 279031 }, { 280976, 279028 }, { 280974, 279024 }, { 280965, 279034 }, { 280971, 279037 }, { 280967, 279040 } } },
        { tier = "0.5", name = "Feralheart Raiment", role = "SPEC_BALANCE", pieces = { { 226773 }, { 226778 }, { 226776 }, { 226775 }, { 226777 }, { 226772 }, { 226779 }, { 226774 } } },
        { tier = "0.5", name = "Feralheart Raiment", role = "SPEC_FERAL", pieces = { { 226792 }, { 226790 }, { 226795 }, { 226788 }, { 226793 }, { 226789 }, { 226791 }, { 226794 } } },
        { tier = "0.5", name = "Feralheart Raiment", role = "SPEC_FERAL_TANK", pieces = { { 226801 }, { 226798 }, { 226804 }, { 226796 }, { 226802 }, { 226797 }, { 226799 }, { 226803 } } },
        { tier = "0.5", name = "Feralheart Raiment", role = "SPEC_RESTORATION", pieces = { { 226786 }, { 226785 }, { 226783 }, { 226782 }, { 226784 }, { 226780 }, { 226787 }, { 226781 } } },
    },
    HUNTER = {
        { tier = "1", name = "Wildstalker Armor", role = nil, pieces = { { 280898, 279031 }, { 280897, 279028 }, { 280896, 279024 }, { 280893, 279034 }, { 280895, 279037 }, { 280894, 279040 } } },
        { tier = "0.5", name = "Beastmaster Armor", role = nil, pieces = { { 226887 }, { 226884 }, { 226886 }, { 226885 }, { 226883 }, { 226888 }, { 226882 }, { 226881 } } },
    },
    MAGE = {
        { tier = "1", name = "Manaflare Regalia", role = nil, pieces = { { 280455, 279031 }, { 280454, 279028 }, { 280450, 279024 }, { 280451, 279034 }, { 280453, 279037 }, { 280452, 279040 } } },
        { tier = "0.5", name = "Sorcerer's Regalia", role = nil, pieces = { { 226935 }, { 226936 }, { 226932 }, { 226929 }, { 226930 }, { 226934 }, { 226933 }, { 226931 } } },
    },
    PALADIN = {
        { tier = "1", name = "Justice Armor", role = "SPEC_HOLY", pieces = { { 280936, 279032 }, { 280935, 279029 }, { 280934, 279025 }, { 280931, 279035 }, { 280933, 279038 }, { 280932, 279041 } } },
        { tier = "1", name = "Justice Battleplate", role = "SPEC_PROTECTION", pieces = { { 280937, 279032 }, { 280942, 279029 }, { 280941, 279025 }, { 280938, 279035 }, { 280940, 279038 }, { 280939, 279041 } } },
        { tier = "1", name = "Justice Battlegear", role = "SPEC_RETRIBUTION", pieces = { { 280930, 279032 }, { 280929, 279029 }, { 280928, 279025 }, { 280925, 279035 }, { 280927, 279038 }, { 280926, 279041 } } },
        { tier = "0.5", name = "Soulforge Armor", role = "SPEC_HOLY", pieces = { { 226981 }, { 226979 }, { 226984 }, { 226977 }, { 226982 }, { 226978 }, { 226980 }, { 226983 } } },
        { tier = "0.5", name = "Soulforge Armor", role = "SPEC_PROTECTION", pieces = { { 226989 }, { 226987 }, { 226992 }, { 226985 }, { 226990 }, { 226986 }, { 226988 }, { 226991 } } },
        { tier = "0.5", name = "Soulforge Armor", role = "SPEC_RETRIBUTION", pieces = { { 226976 }, { 226969 }, { 226973 }, { 226970 }, { 226975 }, { 226971 }, { 226972 }, { 226974 } } },
    },
    PRIEST = {
        { tier = "1", name = "Vestments of Conviction", role = "SPEC_HEALING", pieces = { { 280918, 279032 }, { 280917, 279029 }, { 280912, 279025 }, { 280913, 279035 }, { 280915, 279038 }, { 280914, 279041 } } },
        { tier = "1", name = "Raiments of Conviction", role = "SPEC_SHADOW", pieces = { { 280924, 279032 }, { 280923, 279029 }, { 280919, 279025 }, { 280920, 279035 }, { 280922, 279038 }, { 280921, 279041 } } },
        { tier = "0.5", name = "Vestments of the Virtuous", role = "SPEC_HEALING", pieces = { { 226947 }, { 226951 }, { 226945 }, { 226949 }, { 226950 }, { 226948 }, { 226946 }, { 226952 } } },
        { tier = "0.5", name = "Vestments of the Virtuous", role = "SPEC_SHADOW", pieces = { { 226957 }, { 226955 }, { 226960 }, { 226953 }, { 226958 }, { 226954 }, { 226956 }, { 226959 } } },
    },
    ROGUE = {
        { tier = "1", name = "Grimstitch Armor", role = nil, pieces = { { 280877, 279032 }, { 280876, 279029 }, { 280879, 279025 }, { 280875, 279035 }, { 280872, 279038 }, { 280878, 279041 } } },
        { tier = "0.5", name = "Darkmantle Armor", role = nil, pieces = { { 226829 }, { 226826 }, { 226825 }, { 226830 }, { 226828 }, { 226832 }, { 226827 }, { 226831 } } },
    },
    SHAMAN = {
        { tier = "1", name = "The Spiritcaller's Storm", role = "SPEC_ELEMENTAL", pieces = { { 280963, 279033 }, { 280962, 279030 }, { 280961, 279026 }, { 280958, 279036 }, { 280960, 279039 }, { 280959, 279042 } } },
        { tier = "1", name = "The Spiritcaller's Rage", role = "SPEC_ENHANCEMENT", pieces = { { 280957, 279033 }, { 280956, 279030 }, { 280955, 279026 }, { 280952, 279036 }, { 280954, 279039 }, { 280953, 279042 } } },
        { tier = "1", name = "The Spiritcaller", role = "SPEC_RESTORATION", pieces = { { 280951, 279033 }, { 280944, 279030 }, { 280950, 279026 }, { 280949, 279036 }, { 280947, 279039 }, { 280945, 279042 } } },
        { tier = "0.5", name = "The Five Thunders", role = "SPEC_ELEMENTAL", pieces = { { 227002 }, { 227003 }, { 227004 }, { 227001 }, { 227006 }, { 227008 }, { 227005 }, { 227007 } } },
        { tier = "0.5", name = "The Five Thunders", role = "SPEC_ENHANCEMENT", pieces = { { 227021 }, { 227019 }, { 227024 }, { 227017 }, { 227022 }, { 227018 }, { 227020 }, { 227023 } } },
        { tier = "0.5", name = "The Five Thunders", role = "SPEC_RESTORATION", pieces = { { 227013 }, { 227011 }, { 227016 }, { 227009 }, { 227014 }, { 227010 }, { 227012 }, { 227015 } } },
    },
    WARLOCK = {
        { tier = "1", name = "Demonheart Raiment", role = nil, pieces = { { 280887, 279033 }, { 280882, 279030 }, { 280883, 279026 }, { 280888, 279036 }, { 280886, 279039 }, { 280889, 279042 } } },
        { tier = "0.5", name = "Deathmist Raiment", role = nil, pieces = { { 226909 }, { 226912 }, { 226906 }, { 226907 }, { 226911 }, { 226905 }, { 226910 }, { 226908 } } },
    },
    WARRIOR = {
        { tier = "1", name = "Battlegear of Glory", role = "SPEC_ARMS_FURY", pieces = { { 280904, 279033 }, { 280903, 279030 }, { 280902, 279026 }, { 280899, 279036 }, { 280901, 279039 }, { 280900, 279042 } } },
        { tier = "1", name = "Battleplate of Glory", role = "SPEC_PROTECTION", pieces = { { 280910, 279033 }, { 280909, 279030 }, { 280908, 279026 }, { 280905, 279036 }, { 280907, 279039 }, { 280906, 279042 } } },
        { tier = "0.5", name = "Battlegear of Heroism", role = "SPEC_ARMS_FURY", pieces = { { 226860 }, { 226858 }, { 226862 }, { 226863 }, { 226861 }, { 226864 }, { 226859 }, { 226857 } } },
        { tier = "0.5", name = "Battlegear of Heroism", role = "SPEC_PROTECTION", pieces = { { 226869 }, { 226867 }, { 226872 }, { 226865 }, { 226870 }, { 226866 }, { 226868 }, { 226871 } } },
    },
}
