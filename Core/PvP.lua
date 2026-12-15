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

-- Every battleground: Data/PvP.lua's (from AtlasLoot) and those kept by
-- hand until AtlasLoot has them (Data/PvPBattlegrounds.lua), each placed
-- before the one it names (by the level you can join it), else last.
local function Battlegrounds(pvp)
    local list = {}
    for _, bg in ipairs(pvp.battlegrounds or {}) do table.insert(list, bg) end
    for _, bg in ipairs(ns.PVP_BATTLEGROUNDS or {}) do
        local at = #list + 1
        for i, other in ipairs(list) do
            if other.name == bg.before then at = i break end
        end
        table.insert(list, at, bg)
    end
    return list
end

-- Whether a class may use an item: the game's class mask for it (bit:
-- class ID - 1), where the data has one (Data/PvP.lua's allowed).
local CLASS_ID = { WARRIOR = 1, PALADIN = 2, HUNTER = 3, ROGUE = 4, PRIEST = 5, SHAMAN = 7, MAGE = 8, WARLOCK = 9, DRUID = 11 }
local function Allowed(class, itemID)
    local mask = ns.PVP and ns.PVP.allowed and ns.PVP.allowed[itemID]
    local id = CLASS_ID[class]
    if not mask or not id then return true end
    return math.floor(mask / 2 ^ (id - 1)) % 2 == 1
end

-- Within a group, gear in the character sheet's order: head down to feet,
-- then jewellery, then the rest (weapons, tabards, mounts) as listed.
local SLOT_ORDER = {
    INVTYPE_HEAD = 1, INVTYPE_NECK = 2, INVTYPE_SHOULDER = 3, INVTYPE_CLOAK = 4,
    INVTYPE_CHEST = 5, INVTYPE_ROBE = 5, INVTYPE_WRIST = 6, INVTYPE_HAND = 7,
    INVTYPE_WAIST = 8, INVTYPE_LEGS = 9, INVTYPE_FEET = 10, INVTYPE_FINGER = 11, INVTYPE_TRINKET = 12,
}
local function SlotOrder(itemID)
    local Instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    local equipLoc = Instant and select(4, Instant(itemID))
    return SLOT_ORDER[equipLoc or ""] or 99
end

-- Ranks (Data/PvPRanks.lua): an item's rank, the label over its group
-- ("Rank 13"), and a list ordered by rank, highest first, with
-- what needs none after it in its own order. Returns the list and its labels.
local function RankLabel(rank)
    return L.PVP_RANK:format(rank)
end
local function ByRank(items, rankOf)
    local ranks = ns.PVP_RANKS
    rankOf = rankOf or function(id) return ranks and ranks.items[id] end
    local list, place, from = {}, {}, {}
    for i, id in ipairs(items or {}) do
        list[i], place[id] = id, i
        local rank = rankOf(id)
        if rank then from[id] = RankLabel(rank) end
    end
    table.sort(list, function(a, b)
        local ra, rb = rankOf(a) or 0, rankOf(b) or 0
        if ra ~= rb then return ra > rb end
        local sa, sb = SlotOrder(a), SlotOrder(b)
        if sa ~= sb then return sa < sb end
        return place[a] < place[b]
    end)
    return list, from
end

-- Where some of a list needs a rank, the rest says it needs none ("No
-- rank"), so the last group isn't left without a label.
local function LabelTheRest(list, from)
    if not next(from) then return end
    for _, id in ipairs(list) do from[id] = from[id] or L.PVP_NO_RANK end
end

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
    local battlegrounds = Battlegrounds(pvp)
    for _, class in ipairs(pvp.classes) do
        local kinds = {}
        -- shared: the same for every class (weapons, battlegrounds, mounts).
        local function Add(name, items, icon, sub, from, art, shared)
            if items and #items > 0 then
                table.insert(kinds, { name = name, loot = items, icon = icon, sub = sub, from = from,
                    texture = art and art.texture, classIcon = art and art.class, shared = shared })
            end
        end
        -- One row per set (its two tiers together): the epic pieces by the
        -- rank their seal needs, highest first, then the rare ones. A class
        -- with several sets a tier gets one per spec, with the spec's icon.
        local ids = pvp.sets[class] and pvp.sets[class][side] or {}
        local words, items = {}, {}
        for _, setID in ipairs(ids) do
            local set = pvp.setPieces[setID]
            local word = set and set.name:match("(%S+)$")
            if word then
                if not items[word] then items[word] = {}; table.insert(words, word) end
                for _, id in ipairs(set.items) do table.insert(items[word], id) end
                -- and its own wrists and belt (no set bonus, so not in it)
                for _, id in ipairs(pvp.extras and pvp.extras[setID] or {}) do
                    if Allowed(class, id) then table.insert(items[word], id) end
                end
            end
        end
        -- Named for who it's for: "Class Set", or with several, by spec
        -- ("Feral Set"); the set's own word (Sanctuary) said little.
        local several = #words > 1
        for _, word in ipairs(words) do
            local spec = several and SPEC[word]
            local art = several and SPEC_ICON[word] and { texture = "Interface\\Icons\\" .. SPEC_ICON[word] }
                or { class = class }
            local list, from = ByRank(items[word])
            LabelTheRest(list, from)
            Add(spec and L.PVP_SPEC_SET:format(L[spec]) or L.PVP_CLASS_SET, list, nil, nil, from, art)
        end
        -- Weapons: the Swords skill's icon.
        -- Every one needs the top rank.
        local weaponRank = ns.PVP_RANKS and ns.PVP_RANKS.weapons
        local weapons, weaponFrom = ByRank(pvp.weapons[side], function() return weaponRank end)
        Add(L.PVP_WEAPONS, weapons, Pick(pvp.weapons[side], Blade), nil, weaponFrom,
            { texture = "Interface\\Icons\\INV_Sword_04" }, true)
        for _, bg in ipairs(battlegrounds) do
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
            Add(bg.name, wearable, bg.mark or MARK[bg.name], nil, from, nil, true)
        end
        -- Rank Rewards: all a rank unlocks besides set upgrades, weapons and
        -- mounts (the insignias, cloaks and neck from the misc armour, the
        -- tabard, potions, herald and banner), by rank; your faction's
        -- battle standard as its icon.
        local rewards = {}
        for _, id in ipairs(pvp.armor.Misc and pvp.armor.Misc[side] or {}) do table.insert(rewards, id) end
        local extra = ns.PVP_RANKS and ns.PVP_RANKS.rewards[side] or {}
        for _, id in ipairs(extra) do table.insert(rewards, id) end
        local rewardList, rewardFrom = ByRank(rewards)
        LabelTheRest(rewardList, rewardFrom)
        Add(L.PVP_RANK_REWARDS, rewardList, extra[#extra], nil, rewardFrom, nil, true)
        -- Mounts: the war mounts by rank; one from a battleground by the
        -- standing it needs there ("Exalted · Alterac Valley").
        local mounts, mountFrom = ByRank(pvp.mounts[side])
        for _, mountID in ipairs(mounts) do
            for _, bg in ipairs(battlegrounds) do
                local standing = not mountFrom[mountID] and bg.standing and bg.standing[mountID]
                if standing then
                    local name = _G["FACTION_STANDING_LABEL" .. standing] or STANDING[standing]
                    mountFrom[mountID] = L.PVP_FROM:format(name, bg.name)
                end
            end
        end
        LabelTheRest(mounts, mountFrom)
        Add(L.PVP_MOUNTS, mounts, MOUNT[side], nil, mountFrom, nil, true)
        local id = "pvp:" .. class
        local names = LOCALIZED_CLASS_NAMES_MALE
        entries[id] = { name = names and names[class] or (class:sub(1, 1) .. class:sub(2):lower()), class = class, pvp = true, bosses = kinds }
        table.insert(order, id)
    end
end

-- The PvP entries' IDs, in class order, yours first.
function ns.PvPOrder()
    if not order then Build() end
    local mine = UnitClass and select(2, UnitClass("player"))
    local sorted = {}
    for _, id in ipairs(order) do
        if entries[id].class == mine then table.insert(sorted, 1, id) else table.insert(sorted, id) end
    end
    return sorted
end

-- A loot window entry: a dungeon or raid (ns.INSTANCES), a PvP or Sets
-- class, or a Reals price.
function ns.Entry(id)
    if type(id) == "string" and id:sub(1, 5) == "real:" then return ns.RealEntry and ns.RealEntry(id) end
    if type(id) == "string" and id:sub(1, 4) == "set:" then return ns.SetEntry and ns.SetEntry(id) end
    if type(id) == "string" and id:sub(1, 4) == "pvp:" then
        if not entries then Build() end
        return entries[id]
    end
    return id and ns.INSTANCES[id]
end
