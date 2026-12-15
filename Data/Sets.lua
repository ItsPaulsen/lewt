-- Class sets in the loot window's Sets: Tier 1 and Tier 0.5, each class's
-- versions by role, newest tier first. Kept by hand:
--  * Tier 1: the client's ItemSet table (2098-2115, via wago.tools), roles
--    as AtlasLoot Forever names them.
--  * Tier 0.5: the versions Forever's Deliana sells (Wowhead, checked
--    2026-12-15), from AtlasLoot's ItemSet list; its other versions are
--    Season of Discovery's. Roles from each version's stats.
-- Each piece: { itemID, from }, from = what drops to make it: a Tier 1
-- piece's token, a Tier 0.5 piece's Tier 0 piece (nil: none known yet).
local _, ns = ...

ns.SETS = {
    DRUID = {
        { tier = "1", name = "Grovekeeper Eclipse", role = "SPEC_BALANCE", pieces = { { 280998, 279031 }, { 280999, 279028 }, { 281000, 279024 }, { 281003 }, { 281001 }, { 281002, 279040 } } },
        { tier = "1", name = "Grovekeeper Ferocity", role = "SPEC_FERAL", pieces = { { 280992, 279031 }, { 280993, 279028 }, { 280994, 279024 }, { 280997 }, { 280995 }, { 280996, 279040 } } },
        { tier = "1", name = "Grovekeeper Rage", role = "SPEC_FERAL_TANK", pieces = { { 280986, 279031 }, { 280987, 279028 }, { 280988, 279024 }, { 280991 }, { 280989 }, { 280990, 279040 } } },
        { tier = "1", name = "Grovekeeper Raiment", role = "SPEC_RESTORATION", pieces = { { 280977, 279031 }, { 280976, 279028 }, { 280974, 279024 }, { 280965 }, { 280971 }, { 280967, 279040 } } },
        { tier = "0.5", name = "Feralheart Raiment", role = "SPEC_BALANCE", pieces = { { 226773, 16720 }, { 226778, 16718 }, { 226776, 16706 }, { 226775, 16714 }, { 226777, 16717 }, { 226772, 16716 }, { 226779, 16719 }, { 226774, 16715 } } },
        { tier = "0.5", name = "Feralheart Raiment", role = "SPEC_FERAL", pieces = { { 226792, 16720 }, { 226790, 16718 }, { 226795, 16706 }, { 226788, 16714 }, { 226793, 16717 }, { 226789, 16716 }, { 226791, 16719 }, { 226794, 16715 } } },
        { tier = "0.5", name = "Feralheart Raiment", role = "SPEC_FERAL_TANK", pieces = { { 226801, 16720 }, { 226798, 16718 }, { 226804, 16706 }, { 226796, 16714 }, { 226802, 16717 }, { 226797, 16716 }, { 226799, 16719 }, { 226803, 16715 } } },
        { tier = "0.5", name = "Feralheart Raiment", role = "SPEC_RESTORATION", pieces = { { 226786, 16720 }, { 226785, 16718 }, { 226783, 16706 }, { 226782, 16714 }, { 226784, 16717 }, { 226780, 16716 }, { 226787, 16719 }, { 226781, 16715 } } },
    },
    HUNTER = {
        { tier = "1", name = "Wildstalker Armor", role = nil, pieces = { { 280898, 279031 }, { 280897, 279028 }, { 280896, 279024 }, { 280893 }, { 280895 }, { 280894, 279040 } } },
        { tier = "0.5", name = "Beastmaster Armor", role = nil, pieces = { { 226887, 16677 }, { 226884, 16679 }, { 226886, 16674 }, { 226885, 16681 }, { 226883, 16676 }, { 226888, 16680 }, { 226882, 16678 }, { 226881, 16675 } } },
    },
    MAGE = {
        { tier = "1", name = "Manaflare Regalia", role = nil, pieces = { { 280455, 279031 }, { 280454, 279028 }, { 280450, 279024 }, { 280451 }, { 280453 }, { 280452, 279040 } } },
        { tier = "0.5", name = "Sorcerer's Regalia", role = nil, pieces = { { 226935, 16686 }, { 226936, 16689 }, { 226932, 16688 }, { 226929, 16683 }, { 226930, 16684 }, { 226934, 16685 }, { 226933, 16687 }, { 226931, 16682 } } },
    },
    PALADIN = {
        { tier = "1", name = "Justice Armor", role = "SPEC_HOLY", pieces = { { 280936, 279032 }, { 280935, 279029 }, { 280934, 279025 }, { 280931 }, { 280933 }, { 280932, 279041 } } },
        { tier = "1", name = "Justice Battleplate", role = "SPEC_PROTECTION", pieces = { { 280937, 279032 }, { 280942, 279029 }, { 280941, 279025 }, { 280938 }, { 280940 }, { 280939, 279041 } } },
        { tier = "1", name = "Justice Battlegear", role = "SPEC_RETRIBUTION", pieces = { { 280930, 279032 }, { 280929, 279029 }, { 280928, 279025 }, { 280925 }, { 280927 }, { 280926, 279041 } } },
        { tier = "0.5", name = "Soulforge Armor", role = "SPEC_HOLY", pieces = { { 226981, 16727 }, { 226979, 16729 }, { 226984, 16726 }, { 226977, 16722 }, { 226982, 16724 }, { 226978, 16723 }, { 226980, 16728 }, { 226983, 16725 } } },
        { tier = "0.5", name = "Soulforge Armor", role = "SPEC_PROTECTION", pieces = { { 226989, 16727 }, { 226987, 16729 }, { 226992, 16726 }, { 226985, 16722 }, { 226990, 16724 }, { 226986, 16723 }, { 226988, 16728 }, { 226991, 16725 } } },
        { tier = "0.5", name = "Soulforge Armor", role = "SPEC_RETRIBUTION", pieces = { { 226976, 16727 }, { 226969, 16729 }, { 226973, 16726 }, { 226970, 16722 }, { 226975, 16724 }, { 226971, 16723 }, { 226972, 16728 }, { 226974, 16725 } } },
    },
    PRIEST = {
        { tier = "1", name = "Vestments of Conviction", role = "SPEC_HEALING", pieces = { { 280918, 279032 }, { 280917, 279029 }, { 280912, 279025 }, { 280913 }, { 280915 }, { 280914, 279041 } } },
        { tier = "1", name = "Raiments of Conviction", role = "SPEC_SHADOW", pieces = { { 280924, 279032 }, { 280923, 279029 }, { 280919, 279025 }, { 280920 }, { 280922 }, { 280921, 279041 } } },
        { tier = "0.5", name = "Vestments of the Virtuous", role = "SPEC_HEALING", pieces = { { 226947, 16693 }, { 226951, 16695 }, { 226945, 16690 }, { 226949, 16697 }, { 226950, 16692 }, { 226948, 16696 }, { 226946, 16694 }, { 226952, 16691 } } },
        { tier = "0.5", name = "Vestments of the Virtuous", role = "SPEC_SHADOW", pieces = { { 226957, 16693 }, { 226955, 16695 }, { 226960, 16690 }, { 226953, 16697 }, { 226958, 16692 }, { 226954, 16696 }, { 226956, 16694 }, { 226959, 16691 } } },
    },
    ROGUE = {
        { tier = "1", name = "Grimstitch Armor", role = nil, pieces = { { 280877, 279032 }, { 280876, 279029 }, { 280879, 279025 }, { 280875 }, { 280872 }, { 280878, 279041 } } },
        { tier = "0.5", name = "Darkmantle Armor", role = nil, pieces = { { 226829, 16707 }, { 226826, 16708 }, { 226825, 16721 }, { 226830, 16710 }, { 226828, 16712 }, { 226832, 16713 }, { 226827, 16709 }, { 226831, 16711 } } },
    },
    SHAMAN = {
        { tier = "1", name = "The Spiritcaller's Storm", role = "SPEC_ELEMENTAL", pieces = { { 280963, 279033 }, { 280962, 279030 }, { 280961, 279026 }, { 280958 }, { 280960 }, { 280959, 279042 } } },
        { tier = "1", name = "The Spiritcaller's Rage", role = "SPEC_ENHANCEMENT", pieces = { { 280957, 279033 }, { 280956, 279030 }, { 280955, 279026 }, { 280952 }, { 280954 }, { 280953, 279042 } } },
        { tier = "1", name = "The Spiritcaller", role = "SPEC_RESTORATION", pieces = { { 280951, 279033 }, { 280944, 279030 }, { 280950, 279026 }, { 280949 }, { 280947 }, { 280945, 279042 } } },
        { tier = "0.5", name = "The Five Thunders", role = "SPEC_ELEMENTAL", pieces = { { 227002, 16667 }, { 227003, 16669 }, { 227004, 16666 }, { 227001, 16671 }, { 227006, 16672 }, { 227008, 16673 }, { 227005, 16668 }, { 227007, 16670 } } },
        { tier = "0.5", name = "The Five Thunders", role = "SPEC_ENHANCEMENT", pieces = { { 227021, 16667 }, { 227019, 16669 }, { 227024, 16666 }, { 227017, 16671 }, { 227022, 16672 }, { 227018, 16673 }, { 227020, 16668 }, { 227023, 16670 } } },
        { tier = "0.5", name = "The Five Thunders", role = "SPEC_RESTORATION", pieces = { { 227013, 16667 }, { 227011, 16669 }, { 227016, 16666 }, { 227009, 16671 }, { 227014, 16672 }, { 227010, 16673 }, { 227012, 16668 }, { 227015, 16670 } } },
    },
    WARLOCK = {
        { tier = "1", name = "Demonheart Raiment", role = nil, pieces = { { 280887, 279033 }, { 280882, 279030 }, { 280883, 279026 }, { 280888 }, { 280886 }, { 280889, 279042 } } },
        { tier = "0.5", name = "Deathmist Raiment", role = nil, pieces = { { 226909, 16698 }, { 226912, 16701 }, { 226906, 16700 }, { 226907, 16703 }, { 226911, 16705 }, { 226905, 16702 }, { 226910, 16699 }, { 226908, 16704 } } },
    },
    WARRIOR = {
        { tier = "1", name = "Battlegear of Glory", role = "SPEC_ARMS_FURY", pieces = { { 280904, 279033 }, { 280903, 279030 }, { 280902, 279026 }, { 280899 }, { 280901 }, { 280900, 279042 } } },
        { tier = "1", name = "Battleplate of Glory", role = "SPEC_PROTECTION", pieces = { { 280910, 279033 }, { 280909, 279030 }, { 280908, 279026 }, { 280905 }, { 280907 }, { 280906, 279042 } } },
        { tier = "0.5", name = "Battlegear of Heroism", role = "SPEC_ARMS_FURY", pieces = { { 226860, 16731 }, { 226858, 16733 }, { 226862, 16730 }, { 226863, 16735 }, { 226861, 16737 }, { 226864, 16736 }, { 226859, 16732 }, { 226857, 16734 } } },
        { tier = "0.5", name = "Battlegear of Heroism", role = "SPEC_PROTECTION", pieces = { { 226869, 16731 }, { 226867, 16733 }, { 226872, 16730 }, { 226865, 16735 }, { 226870, 16737 }, { 226866, 16736 }, { 226868, 16732 }, { 226871, 16734 } } },
    },
}
