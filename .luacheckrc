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
    "C_Item", "C_Timer", "CopyTable", "CreateFrame", "GameTooltip",
    "GameTooltip_AnchorComparisonTooltips", "ShoppingTooltip1", "ShoppingTooltip2",
    "TooltipComparisonManager", "hooksecurefunc", "UIFrameFadeIn", "UnitIsDead",
    "C_CurrencyInfo", "GetCoinTextureString", "GetInstanceInfo", "GetItemInfo", "GetMoney",
    "GetServerTime", "GetTime", "GetLocale", "GetPhysicalScreenSize", "IsInInstance", "Item", "issecretvalue",
    "SetPortraitTextureFromCreatureDisplayID", "strtrim", "UIParent",
    "GameFontNormalSmall", "GameFontHighlightSmall", "GameFontDisableSmall",
    "GREEN_FONT_COLOR", "HIGHLIGHT_FONT_COLOR", "NORMAL_FONT_COLOR", "ITEM_QUALITY_COLORS",
    "C_AddOns", "C_Map", "GetSubZoneText", "CreateColor", "Enum", "GetItemInfoInstant", "GetQuestDifficultyColor", "UnitExists", "UnitIsPlayer", "UnitName", "wipe", "UnitLevel", "debugprofilestop", "GetItemIcon", "HandleModifiedItemClick", "UISpecialFrames",
    "INSTANCE_RESET_SUCCESS", "LOOT_ITEM_SELF", "LOOT_ITEM_SELF_MULTIPLE",
}
