std = "lua51"
max_line_length = false
exclude_files = { ".release", "tests", "scripts" }

-- Globals Lewt creates.
globals = {
    "LewtDB",
    "LewtCharDB",
    "SLASH_LEWT1",
    "SlashCmdList",
    "Lewt_OnAddonCompartmentClick",
    "Lewt_OnAddonCompartmentEnter",
    "Lewt_OnAddonCompartmentLeave",
}

-- WoW API Lewt reads.
read_globals = {
    "C_Item", "C_AddOns", "GetAddOnMetadata", "C_Timer", "CopyTable", "CreateFrame", "GameTooltip", "ItemRefTooltip", "TooltipDataProcessor", "C_TooltipInfo", "GetItemStats", "Enum", "ShoppingTooltip1", "ShoppingTooltip2", "hooksecurefunc", "UIFrameFadeIn", "UnitIsDead", "UnitFactionGroup", "IsModifiedClick", "CLASS_ICON_TCOORDS", "C_ToyBox", "GetCursorPosition", "UNITDIESOTHER", "SELFKILLOTHER", "COMBATLOG_XPGAIN_FIRSTPERSON", "COMBATLOG_XPGAIN_FIRSTPERSON_UNNAMED", "GetNumLootItems", "GetLootSlotLink", "GetLootRollItemLink",
    "C_CurrencyInfo", "GetCoinTextureString", "GetInstanceInfo", "GetItemInfo", "GetMoney",
    "GetServerTime", "GetTime", "GetLocale", "GetPhysicalScreenSize", "IsInInstance", "Item", "issecretvalue",
    "SetPortraitTextureFromCreatureDisplayID", "strtrim", "UIParent",
    "GameFontNormalSmall", "GameFontHighlightSmall", "GameFontDisableSmall", "HIGHLIGHT_FONT_COLOR", "NORMAL_FONT_COLOR", "ITEM_QUALITY_COLORS", "C_Map", "GetSubZoneText", "CreateColor", "GetItemInfoInstant", "UnitExists", "UnitIsPlayer", "UnitName", "wipe", "UnitLevel", "GetItemIcon", "HandleModifiedItemClick", "UISpecialFrames",
    "INSTANCE_RESET_SUCCESS", "INSTANCE_RESET_FAILED", "GetNumSavedInstances", "GetSavedInstanceInfo", "GetSavedInstanceEncounterInfo", "RequestRaidInfo", "C_ChatInfo", "IsInRaid", "IsInGroup", "LE_PARTY_CATEGORY_INSTANCE", "Ambiguate", "UnitAffectingCombat", "UnitIsVisible", "LOOT_ITEM_SELF", "LOOT_ITEM_SELF_MULTIPLE", "date", "IsAltKeyDown", "UnitClass", "LibStub", "C_MountJournal", "GetItemSpell", "UnitPosition", "CreateVector2D", "C_DateAndTime", "GameFontHighlightLarge", "UIFrameFadeOut", "LOCALIZED_CLASS_NAMES_MALE", "LOCALIZED_CLASS_NAMES_FEMALE", "ITEM_CLASSES_ALLOWED", "IsEquippedItem", "GetItemCount",
}
