-- The wishlist: items you've starred, one list per character (each wants
-- other gear). Star them in the loot window, or Alt-click in the loot strip;
-- the widget marks the bosses that can drop one.
local _, ns = ...

local function Items()
    ns.charDB.wish = ns.charDB.wish or {}
    return ns.charDB.wish
end

function ns.IsWished(itemID)
    return itemID ~= nil and Items()[itemID] == true
end

function ns.ToggleWish(itemID)
    if not itemID then return end
    local items = Items()
    items[itemID] = not items[itemID] or nil
    ns.Fire("WISHLIST_CHANGED")
    ns.Fire("RUN_UPDATED") -- the widget's markers
end

-- Gear you have: equipped, in your bags or (once seen) your bank. Only
-- gear: owning a key or a reagent doesn't mean you're done with it.
function ns.HasItem(itemID)
    if not itemID or not ns.IsGear(itemID) then return false end
    -- This client has them under C_Item; older ones as globals.
    local Equipped = (C_Item and C_Item.IsEquippedItem) or IsEquippedItem
    local Count = (C_Item and C_Item.GetItemCount) or GetItemCount
    if Equipped and Equipped(itemID) then return true end
    return (Count and Count(itemID, true) or 0) > 0
end

-- Starred and not had yet: what still counts (the widget's markers).
function ns.IsNeededWish(itemID)
    return ns.IsWished(itemID) and not ns.HasItem(itemID)
end

-- Getting or losing gear redraws the ticks and markers.
local function GearChanged() ns.Fire("WISHLIST_CHANGED") ns.Fire("RUN_UPDATED") end
ns.On("BAG_UPDATE_DELAYED", GearChanged)
ns.On("PLAYER_EQUIPMENT_CHANGED", GearChanged)

function ns.HasWishes()
    return next(Items()) ~= nil
end

-- A boss's starred items, in its loot's order; only those not had yet
-- with neededOnly.
function ns.WishedLoot(dataID, bossIndex, neededOnly)
    local wished = {}
    local test = neededOnly and ns.IsNeededWish or ns.IsWished
    for _, itemID in ipairs(ns.GetLoot(dataID, bossIndex) or {}) do
        if test(itemID) then table.insert(wished, itemID) end
    end
    return wished
end

-- Every boss with a starred item: { dataID, index, boss } in the loot
-- window's dungeon order (order: data IDs in that order).
function ns.WishedBosses(order)
    local found = {}
    if not ns.HasWishes() then return found end
    for _, dataID in ipairs(order) do
        local instance = ns.INSTANCES[dataID]
        for index, boss in ipairs(instance and instance.bosses or {}) do
            if #ns.WishedLoot(dataID, index) > 0 then
                table.insert(found, { dataID = dataID, index = index, boss = boss })
            end
        end
    end
    return found
end
