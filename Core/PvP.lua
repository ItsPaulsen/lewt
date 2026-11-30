-- PvP in the loot window: one entry per class, its "bosses" the kinds of
-- gear it gets (its honor sets, armour, weapons, each battleground's
-- rewards, mounts), each with its items for your faction. Built once, the
-- first time asked for.
local _, ns = ...
local L = ns.L

local ARMOR_OF = {
    WARRIOR = "Plate", PALADIN = "Plate",
    HUNTER = "Mail", SHAMAN = "Mail",
    ROGUE = "Leather", DRUID = "Leather",
    MAGE = "Cloth", PRIEST = "Cloth", WARLOCK = "Cloth",
}
local ARMOR_SUBCLASS = { Cloth = 1, Leather = 2, Mail = 3, Plate = 4 }

-- Each kind's round avatar: the class's icon; a battleground, its Mark of
-- Honor; mounts, your faction's war mount (items, so the game gives their
-- icons).
local MARK = { ["Warsong Gulch"] = 20558, ["Arathi Basin"] = 20559, ["Alterac Valley"] = 20560 }
local MOUNT = { Alliance = 18242, Horde = 18246 } -- Reins of the Black War Tiger, Whistle of the Black War Raptor

local entries, order

local function Faction()
    local faction = UnitFactionGroup and UnitFactionGroup("player")
    return faction == "Horde" and "Horde" or "Alliance"
end

-- Battleground rewards a class can wear: its own armour type, and anything
-- that isn't cloth, leather, mail or plate (rings, cloaks, weapons, tabards).
local function Wearable(class, itemID)
    local Instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if not Instant then return true end
    local _, _, _, equipLoc, _, classID, subclassID = Instant(itemID)
    if classID ~= 4 or equipLoc == "INVTYPE_CLOAK" then return true end
    local own = ARMOR_SUBCLASS[ARMOR_OF[class]]
    if subclassID and subclassID >= 1 and subclassID <= 4 then return subclassID == own end
    return true
end

local function Build()
    local pvp, side = ns.PVP, Faction()
    if not pvp then entries, order = {}, {} return end
    entries, order = {}, {}
    for _, class in ipairs(pvp.classes) do
        local kinds = {}
        local function Add(name, items, icon, sub)
            if items and #items > 0 then
                table.insert(kinds, { name = name, loot = items, icon = icon, classIcon = not icon and class or nil, sub = sub })
            end
        end
        -- Sets under a second line saying which: rare (the lower ranks) or epic.
        for _, setID in ipairs(pvp.sets[class] and pvp.sets[class][side] or {}) do
            local set = pvp.setPieces[setID]
            if set then Add(set.name, set.items, nil, set.epic and L.PVP_EPIC_SET or L.PVP_RARE_SET) end
        end
        local armor = {}
        for _, kind in ipairs({ ARMOR_OF[class], "Misc" }) do
            for _, id in ipairs(pvp.armor[kind] and pvp.armor[kind][side] or {}) do table.insert(armor, id) end
        end
        Add(L.PVP_ARMOR, armor)
        Add(L.PVP_WEAPONS, pvp.weapons[side])
        for _, bg in ipairs(pvp.battlegrounds) do
            local wearable = {}
            for _, id in ipairs(bg[side]) do
                if Wearable(class, id) then table.insert(wearable, id) end
            end
            Add(bg.name, wearable, MARK[bg.name])
        end
        Add(L.PVP_MOUNTS, pvp.mounts[side], MOUNT[side])
        local id = "pvp:" .. class
        local names = LOCALIZED_CLASS_NAMES_MALE
        entries[id] = { name = names and names[class] or (class:sub(1, 1) .. class:sub(2):lower()), class = class, pvp = true, bosses = kinds }
        table.insert(order, id)
    end
end

-- The PvP entries' IDs, in class order, yours first.
function ns.PvPOrder()
    if not order then Build() end
    local mine = select(2, UnitClass and UnitClass("player"))
    local sorted = {}
    for _, id in ipairs(order) do
        if entries[id].class == mine then table.insert(sorted, 1, id) else table.insert(sorted, id) end
    end
    return sorted
end

-- A loot window entry: a dungeon or raid (ns.INSTANCES), or a PvP class.
function ns.Entry(id)
    if type(id) == "string" and id:sub(1, 4) == "pvp:" then
        if not entries then Build() end
        return entries[id]
    end
    return id and ns.INSTANCES[id]
end
