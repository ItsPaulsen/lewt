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

-- Each kind's round avatar: a set, its spec's icon (a class with one set a
-- tier: the class's icon); armour, a chest piece; weapons, an axe or sword;
-- a battleground, its Mark of Honor; mounts, your faction's war mount.
local SPEC_ICON = {
    Sanctuary = "Ability_Racial_BearForm", Wildhide = "Spell_Nature_StarFall", Refuge = "Spell_Nature_HealingTouch",
    Earthshaker = "Spell_Nature_Lightning", Thunderfist = "Spell_Nature_LightningShield", Wartide = "Spell_Nature_MagicImmunity",
    Aegis = "Spell_Holy_HolyBolt", Vindication = "Spell_Holy_AuraOfLight",
    Raiment = "Spell_Holy_Renew", Investiture = "Spell_Shadow_ShadowWordPain",
}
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

-- The first item that passes test (by its slot, class and subclass), or
-- the first item.
local function Pick(items, test)
    local Instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    for _, id in ipairs(items) do
        if Instant then
            local _, _, _, equipLoc, _, classID, subclassID = Instant(id)
            if test(equipLoc, classID, subclassID) then return id end
        end
    end
    return items[1]
end
local function Chest(loc) return loc == "INVTYPE_CHEST" or loc == "INVTYPE_ROBE" end
local BLADES = { [0] = true, [1] = true, [7] = true, [8] = true } -- axes and swords, one- and two-handed
local function Blade(_, classID, subclassID) return classID == 2 and BLADES[subclassID] == true end

-- Which spec a class's set is for, where it has several (druid, shaman,
-- paladin, priest): by the set's last word, as the later arena sets use them.
local SPEC = {
    Sanctuary = "SPEC_FERAL", Wildhide = "SPEC_BALANCE", Refuge = "SPEC_RESTORATION",
    Earthshaker = "SPEC_ELEMENTAL", Thunderfist = "SPEC_ENHANCEMENT", Wartide = "SPEC_RESTORATION",
    Aegis = "SPEC_HOLY", Vindication = "SPEC_RETRIBUTION",
    Raiment = "SPEC_HEALING", Investiture = "SPEC_SHADOW",
}

-- Reputation standings by number, where the game's own names are missing.
local STANDING = { [5] = "Friendly", [6] = "Honored", [7] = "Revered", [8] = "Exalted" }

local function Build()
    local pvp, side = ns.PVP, Faction()
    if not pvp then entries, order = {}, {} return end
    entries, order = {}, {}
    for _, class in ipairs(pvp.classes) do
        local kinds = {}
        -- shared: the same for every class (weapons, battlegrounds, mounts).
        local function Add(name, items, icon, sub, from, art, shared)
            if items and #items > 0 then
                table.insert(kinds, { name = name, loot = items, icon = icon, sub = sub, from = from,
                    texture = art and art.texture, classIcon = art and art.class, shared = shared })
            end
        end
        -- One row per set (its two tiers together); its loot falls into the
        -- usual groups, so the epic pieces sit over the rare ones. A class
        -- with several sets a tier gets one per spec, with the spec's icon.
        local ids = pvp.sets[class] and pvp.sets[class][side] or {}
        local words, items = {}, {}
        for _, setID in ipairs(ids) do
            local set = pvp.setPieces[setID]
            local word = set and set.name:match("(%S+)$")
            if word then
                if not items[word] then items[word] = {}; table.insert(words, word) end
                for _, id in ipairs(set.items) do table.insert(items[word], id) end
            end
        end
        -- Named for who it's for: "Class Set", or with several, by spec
        -- ("Feral Set"); the set's own word (Sanctuary) said little.
        local several = #words > 1
        for _, word in ipairs(words) do
            local spec = several and SPEC[word]
            local art = several and SPEC_ICON[word] and { texture = "Interface\\Icons\\" .. SPEC_ICON[word] }
                or { class = class }
            Add(spec and L.PVP_SPEC_SET:format(L[spec]) or L.PVP_CLASS_SET, items[word], nil, nil, nil, art)
        end
        local armor = {}
        for _, kind in ipairs({ ARMOR_OF[class], "Misc" }) do
            for _, id in ipairs(pvp.armor[kind] and pvp.armor[kind][side] or {}) do table.insert(armor, id) end
        end
        -- Armor: your class's armour skill icon (Plate Mail, Leather...).
        local skill = ({ Cloth = 1, Leather = 2, Mail = 3, Plate = 4 })[ARMOR_OF[class]]
        Add(L.PVP_ARMOR, armor, Pick(armor, Chest), nil, nil, ns.ARMOR_ICON and { texture = ns.ARMOR_ICON[skill] })
        -- Weapons: the Swords skill's icon, as Armor has its armour skill's.
        Add(L.PVP_WEAPONS, pvp.weapons[side], Pick(pvp.weapons[side], Blade), nil, nil,
            { texture = "Interface\\Icons\\INV_Sword_04" }, true)
        for _, bg in ipairs(pvp.battlegrounds) do
            local wearable = {}
            for _, id in ipairs(bg[side]) do
                if Wearable(class, id) then table.insert(wearable, id) end
            end
            -- Grouped by the standing each needs, a label over each group
            -- (as a boss folded from several shows who drops what), Exalted first.
            local from = {}
            for _, id in ipairs(wearable) do
                local standing = bg.standing and bg.standing[id]
                from[id] = standing and (_G["FACTION_STANDING_LABEL" .. standing] or STANDING[standing]) or nil
            end
            Add(bg.name, wearable, MARK[bg.name], nil, from, nil, true)
        end
        Add(L.PVP_MOUNTS, pvp.mounts[side], MOUNT[side], nil, nil, nil, true)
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
    if type(id) == "string" and id:sub(1, 5) == "real:" then return ns.RealEntry and ns.RealEntry(id) end
    if type(id) == "string" and id:sub(1, 4) == "pvp:" then
        if not entries then Build() end
        return entries[id]
    end
    return id and ns.INSTANCES[id]
end
