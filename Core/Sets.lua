-- Sets in the loot window: one entry per class, its "bosses" the class's
-- Tier 1 and Tier 0.5 sets (Data/Sets.lua), newest tier first, each
-- version by its role. A piece's line names its slot and the boss that
-- drops what makes it ("Head · Onyxia"): the token stays out of sight.
-- Built once, the first time asked for.
local _, ns = ...
local L = ns.L

-- A set's round avatar: its role's icon, as PvP's sets; a class with one
-- set a tier, the class's icon.
local ROLE_ICON = {
    DRUID = { SPEC_BALANCE = "Spell_Nature_StarFall", SPEC_FERAL = "Ability_Druid_CatForm",
        SPEC_FERAL_TANK = "Ability_Racial_BearForm", SPEC_RESTORATION = "Spell_Nature_HealingTouch" },
    PALADIN = { SPEC_HOLY = "Spell_Holy_HolyBolt", SPEC_PROTECTION = "Spell_Holy_DevotionAura",
        SPEC_RETRIBUTION = "Spell_Holy_AuraOfLight" },
    PRIEST = { SPEC_HEALING = "Spell_Holy_Renew", SPEC_SHADOW = "Spell_Shadow_ShadowWordPain" },
    SHAMAN = { SPEC_ELEMENTAL = "Spell_Nature_Lightning", SPEC_ENHANCEMENT = "Spell_Nature_LightningShield",
        SPEC_RESTORATION = "Spell_Nature_MagicImmunity" },
    WARRIOR = { SPEC_ARMS_FURY = "Ability_Warrior_InnerRage", SPEC_PROTECTION = "Ability_Warrior_DefensiveStance" },
}

local CLASS_ORDER = { "DRUID", "HUNTER", "MAGE", "PALADIN", "PRIEST", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR" }

local entries, order
local madeFrom -- [what drops] = { pieces made from it }

local function Build()
    entries, order, madeFrom = {}, {}, {}
    local names = LOCALIZED_CLASS_NAMES_MALE
    for _, class in ipairs(CLASS_ORDER) do
        local sets = ns.SETS and ns.SETS[class]
        if sets then
            local kinds = {}
            for _, set in ipairs(sets) do
                local loot, from = {}, {}
                for _, piece in ipairs(set.pieces) do
                    local itemID, source = piece[1], piece[2]
                    table.insert(loot, itemID)
                    if source then
                        from[itemID] = source
                        madeFrom[source] = madeFrom[source] or {}
                        table.insert(madeFrom[source], itemID)
                    end
                end
                local icon = set.role and ROLE_ICON[class] and ROLE_ICON[class][set.role]
                table.insert(kinds, {
                    name = set.name, sub = set.role and L[set.role], tier = L.SET_TIER:format(set.tier),
                    loot = loot, madeFrom = from,
                    texture = icon and ("Interface\\Icons\\" .. icon), classIcon = not icon and class or nil,
                })
            end
            local id = "set:" .. class
            entries[id] = { name = names and names[class] or (class:sub(1, 1) .. class:sub(2):lower()),
                class = class, sets = true, pvp = true, bosses = kinds }
            table.insert(order, id)
        end
    end
end

-- The Sets entries' IDs, in class order, yours first.
function ns.SetsOrder()
    if not order then Build() end
    local mine = UnitClass and select(2, UnitClass("player"))
    local sorted = {}
    for _, id in ipairs(order) do
        if entries[id].class == mine then table.insert(sorted, 1, id) else table.insert(sorted, id) end
    end
    return sorted
end

function ns.SetEntry(id)
    if not entries then Build() end
    return entries[id]
end

-- The set pieces made from what drops (a Tier 1 token, a Tier 0 piece),
-- or nil: a starred piece counts its token, so its boss gets the star and
-- the drop is called out.
function ns.PiecesMadeFrom(itemID)
    if not madeFrom then Build() end
    return madeFrom[itemID]
end

-- A piece's line: its slot, and who drops what makes it ("Head · Onyxia");
-- just the slot where nothing does (the Tier 0 wrists and belts are world
-- drops, Tier 1 hands and legs have no source yet).
function ns.SetPieceLine(boss, itemID)
    local Instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    local equipLoc = Instant and select(4, Instant(itemID))
    local slot = equipLoc and equipLoc ~= "" and _G[equipLoc] or ""
    local source = boss.madeFrom and boss.madeFrom[itemID]
    local who = source and ns.DropBoss and ns.DropBoss(source)
    if who and slot ~= "" then return slot .. " · " .. who end
    return who or slot
end
