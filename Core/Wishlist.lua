-- The wishlist: items you've starred, one list per character (each wants
-- other gear). Star them in the loot window, or Alt-click in the loot strip;
-- the widget marks the bosses that can drop one.
local _, ns = ...
local L = ns.L

local function Items()
    ns.charDB.wish = ns.charDB.wish or {}
    return ns.charDB.wish
end

function ns.IsWished(itemID)
    return itemID ~= nil and Items()[itemID] == true
end

-- Starred set pieces made from an item (a Tier 1 token).
local function StarredPieces(itemID)
    local starred = {}
    for _, piece in ipairs(ns.PiecesMadeFrom and ns.PiecesMadeFrom(itemID) or {}) do
        if ns.IsWished(piece) then table.insert(starred, piece) end
    end
    return starred
end

-- Its star shows filled: starred itself, or what makes a starred set piece
-- (one wish, two places).
function ns.IsStarred(itemID)
    return ns.IsWished(itemID) or (itemID ~= nil and #StarredPieces(itemID) > 0)
end

-- Star it, or take the star off: off the item and any set pieces it makes,
-- so a token's filled star unstars the piece behind it.
function ns.ToggleWish(itemID)
    if not itemID then return end
    local items = Items()
    if ns.IsStarred(itemID) then
        items[itemID] = nil
        for _, piece in ipairs(StarredPieces(itemID)) do items[piece] = nil end
    else
        items[itemID] = true
    end
    ns.Fire("WISHLIST_CHANGED")
    ns.Fire("RUN_UPDATED") -- the widget's markers
end

-- Gear you have: equipped, in your bags or (once seen) your bank. Only
-- gear: owning a key or a reagent doesn't mean you're done with it.
local function HasGear(itemID)
    if not ns.IsGear(itemID) then return false end
    -- This client has them under C_Item; older ones as globals.
    local Equipped = (C_Item and C_Item.IsEquippedItem) or IsEquippedItem
    local Count = (C_Item and C_Item.GetItemCount) or GetItemCount
    if Equipped and Equipped(itemID) then return true end
    return (Count and Count(itemID, true) or 0) > 0
end

-- What leads to gear (a Tier 1 token, the Head of Onyxia) counts as had
-- while you hold it, and once you have any gear it leads to (it was turned
-- in for it).
function ns.HasItem(itemID)
    if not itemID then return false end
    if HasGear(itemID) then return true end
    local leadsToGear = false
    for _, piece in ipairs(ns.PiecesMadeFrom and ns.PiecesMadeFrom(itemID) or {}) do
        if HasGear(piece) then return true end
        leadsToGear = true
    end
    for _, entry in ipairs(ns.TOKENS and ns.TOKENS[itemID] or {}) do
        if type(entry) == "number" and entry > 0 and ns.IsGear(entry) then
            if HasGear(entry) then return true end
            leadsToGear = true
        end
    end
    if not leadsToGear then return false end
    local Count = (C_Item and C_Item.GetItemCount) or GetItemCount
    return (Count and Count(itemID, true) or 0) > 0
end

-- Starred and not had yet: what still counts (the widget's markers). What
-- drops to make a starred set piece counts too (its token), while you don't have the piece: its boss gets the star, its drop
-- the usual notice.
function ns.IsNeededWish(itemID)
    if not itemID or ns.HasItem(itemID) then return false end
    if ns.IsWished(itemID) then return true end
    for _, piece in ipairs(StarredPieces(itemID)) do
        if not ns.HasItem(piece) then return true end
    end
    return false
end


-- Getting or losing gear redraws the ticks and markers.
local function GearChanged() ns.Fire("WISHLIST_CHANGED") ns.Fire("RUN_UPDATED") end
ns.On("BAG_UPDATE_DELAYED", GearChanged)
ns.On("PLAYER_EQUIPMENT_CHANGED", GearChanged)

-- A starred item you don't have yet just dropped (on a corpse or in a
-- roll): Lewt's notice names it, once per run.
local alerted, alertedRun = {}, nil
function ns.WishDropped(itemID)
    if not itemID or not ns.IsNeededWish(itemID) or not ns.ShowNotice then return end
    local run = ns.CurrentRun()
    if run ~= alertedRun then alerted, alertedRun = {}, run end
    if alerted[itemID] then return end
    alerted[itemID] = true
    local Info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local name, _, quality = Info(itemID)
    local color = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    name = name or (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(itemID)) or L.WISHLIST
    ns.ShowNotice(color and color.hex and (color.hex .. name .. "|r") or name)
end

-- How many starred items you don't have yet (the loot window's ★), as
-- the wishlist lists them: a set piece as its token, where one drops, so
-- piece and token starred count once.
function ns.NeededWishCount()
    local counted = {}
    for itemID in pairs(Items()) do
        if not ns.HasItem(itemID) then
            local source = ns.PieceSource and ns.PieceSource(itemID)
            counted[(source and ns.DropBoss(source)) and source or itemID] = true
        end
    end
    local count = 0
    for _ in pairs(counted) do count = count + 1 end
    return count
end

function ns.HasWishes()
    return next(Items()) ~= nil
end

-- A boss's starred items (and what makes a starred set piece), in its
-- loot's order; only those not had yet with neededOnly.
function ns.WishedLoot(dataID, bossIndex, neededOnly)
    local wished = {}
    local test = neededOnly and ns.IsNeededWish or ns.IsStarred
    for _, itemID in ipairs(ns.GetLoot(dataID, bossIndex) or {}) do
        if test(itemID) then table.insert(wished, itemID) end
    end
    return wished
end

-- Shared drops: an item more than SHARED bosses of one dungeon can drop
-- (Scholomance's set pieces drop from ten). It belongs to the dungeon, not
-- a boss: the widget's "★ N" counts it, but no boss gets a star for it.
local SHARED = 3
local dropCounts = {} -- [dataID] = { [itemID] = bosses that drop it }
function ns.DropCount(dataID, itemID)
    local counts = dropCounts[dataID]
    if not counts then
        counts = {}
        local entry = ns.Entry(dataID)
        for index in ipairs(entry and entry.bosses or {}) do
            for _, id in ipairs(ns.GetLoot(dataID, index) or {}) do counts[id] = (counts[id] or 0) + 1 end
        end
        dropCounts[dataID] = counts
    end
    return counts[itemID] or 0
end
function ns.IsSharedDrop(dataID, itemID)
    return ns.DropCount(dataID, itemID) > SHARED
end
ns.SHARED_DROP = SHARED

-- Whether a boss gets a star: a starred item you don't have yet that's its
-- own (not a shared drop).
function ns.BossMarked(dataID, bossIndex)
    for _, itemID in ipairs(ns.WishedLoot(dataID, bossIndex, true)) do
        if not ns.IsSharedDrop(dataID, itemID) then return true end
    end
    return false
end

-- Every boss (or kind of PvP gear) with a starred item: { dataID, index,
-- boss, items } in the given order of entries. An item listed in several
-- (PvP weapons under every class) counts at its first. A starred set piece
-- shows as its token, under the boss that drops it (dungeons come first):
-- what drops, where, as when the token itself is starred. One with no
-- known source stays in its set.
function ns.WishedBosses(order)
    local found, seen = {}, {}
    if not ns.HasWishes() then return found end
    for _, dataID in ipairs(order) do
        local entry = ns.Entry(dataID)
        for index, boss in ipairs(entry and entry.bosses or {}) do
            local items = {}
            for _, itemID in ipairs(ns.WishedLoot(dataID, index)) do
                if not seen[itemID] then
                    seen[itemID] = true
                    table.insert(items, itemID)
                    -- its pieces are counted here, not again in Sets
                    for _, piece in ipairs(StarredPieces(itemID)) do seen[piece] = true end
                end
            end
            if #items > 0 then
                table.insert(found, { dataID = dataID, index = index, boss = boss, items = items })
            end
        end
    end
    return found
end
