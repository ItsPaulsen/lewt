-- Sets in the loot window: one entry per class, its "bosses" the class's
-- Tier 1 and Tier 0.5 sets (Data/Sets.lua), newest tier first, each
-- version by its role. A piece's line names its slot and the boss that
-- drops what makes it ("Head · Onyxia"): the token stays out of sight.
-- Built once, the first time asked for.
local _, ns = ...
local L = ns.L

local CLASS_ORDER = { "DRUID", "HUNTER", "MAGE", "PALADIN", "PRIEST", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR" }

local entries, order
local madeFrom -- [what drops] = { pieces made from it }
local sourceOf -- [piece] = what drops to make it

local function Build()
    entries, order, madeFrom, sourceOf = {}, {}, {}, {}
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
                        from[itemID], sourceOf[itemID] = source, source
                        madeFrom[source] = madeFrom[source] or {}
                        table.insert(madeFrom[source], itemID)
                    end
                end
                -- Its round avatar: the set's helm (its first piece), so each
                -- set shows its own look, not its role's or class's icon.
                table.insert(kinds, {
                    name = set.name, sub = set.role and L[set.role], tier = L.SET_TIER:format(set.tier),
                    loot = loot, madeFrom = from, icon = loot[1],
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

-- What drops to make a set piece (its token, its Tier 0 piece), or nil.
function ns.PieceSource(itemID)
    if not sourceOf then Build() end
    return sourceOf[itemID]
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
