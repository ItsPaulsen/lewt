-- How Lewt describes and sorts an item in a boss's loot, as AtlasLoot does:
-- its sub-line ("Off Hand, Shield", "Reagent", "Set item: Feet, Leather"),
-- which group it goes in, and what its "show more" drawer holds.
local _, ns = ...
local L = ns.L

local GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local GetItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant

-- Class IDs (the game's item classes).
local CONSUMABLE, WEAPON, ARMOR, REAGENT, TRADE_GOODS = 0, 2, 4, 5, 7
local RECIPE, QUEST, KEY, MISC = 9, 12, 13, 15

local function Instant(itemID)
    if not GetItemInfoInstant then return end
    local _, itemType, subType, equipLoc, _, classID, subclassID = GetItemInfoInstant(itemID)
    return itemType, subType, equipLoc, classID, subclassID
end

-- Set pieces: item ID -> its set's ID (from ns.SETS), built once.
local setOf
function ns.ItemSet(itemID)
    if not setOf then
        setOf = {}
        for setID, pieces in pairs(ns.SETS or {}) do
            for _, id in ipairs(pieces) do setOf[id] = setID end
        end
    end
    return setOf[itemID]
end

-- What an item's drawer shows: the items it leads to (ns.TOKENS: book
-- halves, quest items, Darkmoon aces), or the rest of its set; nil if none.
function ns.ItemMore(itemID)
    if not itemID then return nil end
    if ns.TOKENS and ns.TOKENS[itemID] then return ns.TOKENS[itemID] end
    local setID = ns.ItemSet(itemID)
    return setID and ns.SETS[setID] or nil
end

-- A toy, as the game's toy box knows it (false on a client without one).
local function IsToy(itemID)
    local toyBox = C_ToyBox and C_ToyBox.GetToyInfo
    if not toyBox then return false end
    local ok, toyID = pcall(toyBox, itemID)
    return ok and toyID ~= nil
end

-- The game's "used in crafting" flag (GetItemInfo's 17th value), known once
-- the game has sent the item.
local function IsCraftingReagent(itemID)
    return select(17, GetItemInfo(itemID)) == true
end

-- Items the game files oddly, named by hand.
local LABEL = {
    [18269] = L.FOOD_DRINK, -- Gordok Green Grog
    [18284] = L.FOOD_DRINK, -- Kreeg's Stout Beatdown
    [19318] = L.FOOD_DRINK, -- Bottled Alterac Spring Water (Alterac Valley)
    [19301] = L.FOOD_DRINK, -- Alterac Manna Biscuit
    [19307] = L.FIRST_AID, -- Alterac Heavy Runecloth Bandage
    [19060] = L.FOOD_DRINK, -- Warsong Gulch Enriched Ration
    [19061] = L.FOOD_DRINK, -- Warsong Gulch Iron Ration
    [19062] = L.FOOD_DRINK, -- Warsong Gulch Field Ration
    [19045] = L.OTHER, -- Stormpike Battle Standard (Alterac Valley)
    [19046] = L.OTHER, -- Frostwolf Battle Standard
    -- Use items the game flags as crafting reagents: shown as what they are.
    [13508] = L.MISC, -- Eye of Arachnida
    [13509] = L.MISC, -- Clutch of Foresight
    [13514] = L.MISC, -- Wail of the Banshee
}

-- Gear: weapons and armour (what you equip, so what you can "have").
function ns.IsGear(itemID)
    local classID = select(4, Instant(itemID))
    return classID == WEAPON or classID == ARMOR
end

-- A mount: what the game's mount list says, or one of the PvP mounts.
local pvpMounts
local function IsMount(itemID)
    if C_MountJournal and C_MountJournal.GetMountFromItem then
        local ok, mountID = pcall(C_MountJournal.GetMountFromItem, itemID)
        if ok and ns.Plain(mountID) then return true end
    end
    if not pvpMounts then
        pvpMounts = {}
        for _, side in pairs(ns.PVP and ns.PVP.mounts or {}) do
            for _, id in ipairs(side) do pvpMounts[id] = true end
        end
    end
    return pvpMounts[itemID] == true
end

-- Consumables the game files loosely ("Other", "Consumable"), named by what
-- they are: food and drink, bandages (First Aid), potions. By the game's
-- own kind where it has one, else by what using it does, else by its name.
local CONSUMABLE_KIND = { [1] = "POTION", [5] = "FOOD_DRINK", [7] = "FIRST_AID" }
local USE_KIND = { Drink = "FOOD_DRINK", Food = "FOOD_DRINK", Refreshment = "FOOD_DRINK", ["First Aid"] = "FIRST_AID" }
local function ConsumableKind(itemID, subclassID)
    if CONSUMABLE_KIND[subclassID] then return L[CONSUMABLE_KIND[subclassID]] end
    local Spell = (C_Item and C_Item.GetItemSpell) or GetItemSpell
    local use = Spell and ns.Plain((Spell(itemID)))
    if use and USE_KIND[use] then return L[USE_KIND[use]] end
    local name = GetItemInfo(itemID)
    if name then
        if name:find("Potion", 1, true) then return L.POTION end
        if name:find("Bandage", 1, true) then return L.FIRST_AID end
        if name:find("Water", 1, true) or name:find("Biscuit", 1, true) or name:find("Ration", 1, true) then
            return L.FOOD_DRINK
        end
    end
end

-- The sub-line without the set prefix.
local function Line(itemID)
    if LABEL[itemID] then return LABEL[itemID] end
    local itemType, subType, equipLoc, classID, subclassID = Instant(itemID)
    if not classID then return "" end
    local slot = equipLoc and equipLoc ~= "" and _G[equipLoc] or nil
    local gear = classID == WEAPON or classID == ARMOR
    -- Recipes: the profession that learns them ("Tailoring"). Keys: "Key".
    if classID == RECIPE and subType then return subType end
    if classID == KEY then return itemType or subType or "" end
    if IsToy(itemID) then return L.TOY end -- Piccolo of the Flaming Fire
    if IsMount(itemID) then return L.MOUNT end -- Reins of the Black War Tiger (the game files it as junk)
    if classID == CONSUMABLE then
        local kind = ConsumableKind(itemID, subclassID) -- Bottle of Alterac Spring Water: Food & Drink
        if kind then return kind end
    end
    if classID == QUEST then return L.QUEST end
    -- Anything used in crafting that isn't gear is a reagent, whatever the
    -- game files it under (Undeath Engine is "Miscellaneous"); so are Trade Goods, the old Reagent class and
    -- Miscellaneous's own Reagent kind (subclass 1).
    if not gear and (IsCraftingReagent(itemID) or classID == TRADE_GOODS or classID == REAGENT
        or (classID == MISC and subclassID == 1)) then
        return L.REAGENT
    end
    -- Miscellaneous: "Miscellaneous", but pets and mounts (2, 5) keep their name.
    if classID == MISC and subclassID ~= 2 and subclassID ~= 5 then return L.MISC end
    -- Weapons: "Staff", "Bow" (two hands or ranged go without saying),
    -- "Two-Hand Sword", "One-Hand, Axe".
    if classID == WEAPON and subclassID and L.WEAPONS[subclassID] then
        local name = L.WEAPONS[subclassID]
        if L.WEAPON_ALONE[subclassID] then return name end
        if L.WEAPON_TWO_HAND[subclassID] then return L.TWO_HAND:format(name) end
        return slot and (slot .. ", " .. name) or name
    end
    -- Shields: "Off Hand, Shield" (an off hand isn't always one). Cloaks:
    -- just "Back" (always cloth).
    if classID == ARMOR and subclassID == 6 then return slot and (slot .. ", " .. L.SHIELD) or L.SHIELD end
    if equipLoc == "INVTYPE_CLOAK" and slot then return slot end
    local armour = classID == ARMOR and subclassID and subclassID >= 1 and subclassID <= 4
    if (armour or classID == WEAPON) and subType then
        return slot and (slot .. ", " .. subType) or subType
    end
    return slot or subType or itemType or ""
end

-- Bind on equip (GetItemInfo's 14th value is 2): can be bought or traded,
-- not only farmed. Known once the game has sent the item.
function ns.IsBoE(itemID)
    return select(14, GetItemInfo(itemID)) == 2
end

-- An item's sub-line; a set piece's starts "Set item:" in green, a BoE's
-- ends "· BoE".
function ns.ItemLine(itemID)
    local text = Line(itemID)
    if ns.IsBoE(itemID) then text = text ~= "" and (text .. " · " .. L.BOE) or L.BOE end
    if ns.ItemSet(itemID) then return "|cff00ff00" .. L.SET_ITEM .. "|r " .. text end
    return text
end

-- What each class can ever wear and wield (Classic's rules: what it can
-- train, so a hunter "uses" mail before 40). Armour and weapon subclasses;
-- a kind not listed here (rings, cloaks, off-hands, fishing poles) anyone can.
local ARMOR_KINDS = { [1] = true, [2] = true, [3] = true, [4] = true, [6] = true, [7] = true, [8] = true, [9] = true }
local WEAPON_KINDS = {}
for _, k in ipairs({ 0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 15, 16, 18, 19 }) do WEAPON_KINDS[k] = true end
local function Set(list) local s = {} for _, k in ipairs(list) do s[k] = true end return s end
local PROFICIENT = { -- class -> { armour kinds, weapon kinds }
    WARRIOR = { Set({ 1, 2, 3, 4, 6 }), Set({ 0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 15, 16, 18 }) },
    PALADIN = { Set({ 1, 2, 3, 4, 6, 7 }), Set({ 0, 1, 4, 5, 6, 7, 8 }) },
    HUNTER = { Set({ 1, 2, 3 }), Set({ 0, 1, 2, 3, 6, 7, 8, 10, 13, 15, 16, 18 }) },
    ROGUE = { Set({ 1, 2 }), Set({ 2, 3, 4, 7, 13, 15, 16, 18 }) },
    PRIEST = { Set({ 1 }), Set({ 4, 10, 15, 19 }) },
    SHAMAN = { Set({ 1, 2, 3, 6, 9 }), Set({ 0, 1, 4, 5, 10, 13, 15 }) },
    MAGE = { Set({ 1 }), Set({ 7, 10, 15, 19 }) },
    WARLOCK = { Set({ 1 }), Set({ 7, 10, 15, 19 }) },
    DRUID = { Set({ 1, 2, 8 }), Set({ 4, 5, 10, 13, 15 }) },
}

-- The item's "Classes: ..." line, if it has one, leaves your class out
-- (Beaststalker for a shaman). Read from the game's tooltip data.
local classesPrefix = ITEM_CLASSES_ALLOWED and ITEM_CLASSES_ALLOWED:match("^(.-)%%s")
local function OtherClassesOnly(itemID)
    local GetTip = C_TooltipInfo and C_TooltipInfo.GetItemByID
    if not (GetTip and classesPrefix and classesPrefix ~= "") then return false end
    local ok, data = pcall(GetTip, itemID)
    if not ok or type(data) ~= "table" then return false end
    local myName = ns.Plain((UnitClass("player")))
    for _, line in ipairs(data.lines or {}) do
        local text = ns.Plain(line.leftText)
        if type(text) == "string" and text:sub(1, #classesPrefix) == classesPrefix then
            return myName ~= nil and not text:find(myName, #classesPrefix + 1, true)
        end
    end
    return false
end

-- Whether your class can use an item: its armour or weapon kind, and any
-- class restriction. Unknown classes and items not sent yet count as usable;
-- the answer is kept once the item is known.
local usable = {}
function ns.CanUse(itemID)
    if usable[itemID] ~= nil then return usable[itemID] end
    if not GetItemInfo(itemID) then return true end
    local _, _, _, classID, subclassID = Instant(itemID)
    local class = select(2, UnitClass("player"))
    local rules = PROFICIENT[ns.Plain(class) or ""]
    local ok = true
    if rules and classID == ARMOR and ARMOR_KINDS[subclassID] then ok = rules[1][subclassID] == true end
    if rules and classID == WEAPON and WEAPON_KINDS[subclassID] then ok = rules[2][subclassID] == true end
    if ok and OtherClassesOnly(itemID) then ok = false end
    usable[itemID] = ok
    return ok
end

-- What search matches an item by, lower case: its name, its sub-line
-- ("Hands, Leather"), the words people use for its slot ("gloves"), "set
-- item" and "boe". Built once the game has sent the item (until then, nil),
-- then kept: typing searches a few thousand items per key.
local searchText = {}
function ns.ItemSearchText(itemID)
    local text = searchText[itemID]
    if text then return text end
    local name = GetItemInfo(itemID)
    if not name then return nil end
    local equipLoc = select(3, Instant(itemID))
    text = table.concat({
        name, Line(itemID), L.SLOT_WORDS[equipLoc or ""] or "",
        ns.ItemSet(itemID) and L.SET_ITEM or "", ns.IsBoE(itemID) and L.BOE or "",
    }, "\n"):lower()
    searchText[itemID] = text
    return text
end

-- Which group an item goes in, top to bottom, each a gap apart:
--   1 epic drops (or not loaded yet: it moves down once it is)
--   2 rare drops
--   3 green and lower drops
--   4 profession recipes (books go with the extras)
--   5 extras: consumables, reagents, quest items, keys, miscellaneous,
--     and items that lead to more (book halves)
-- Gear always stays with the drops.
function ns.ItemGroup(itemID)
    local _, _, _, classID, subclassID = Instant(itemID)
    local gear = classID == WEAPON or classID == ARMOR
    if classID == RECIPE and subclassID ~= 0 then return 4 end
    if not gear and (classID == CONSUMABLE or classID == REAGENT or classID == TRADE_GOODS
        or classID == RECIPE or classID == QUEST or classID == KEY or classID == MISC
        or IsCraftingReagent(itemID) or (ns.TOKENS and ns.TOKENS[itemID])) then
        return 5
    end
    local quality = select(3, GetItemInfo(itemID))
    if quality and quality <= 2 then return 3 end
    if quality == 3 then return 2 end
    return 1
end
