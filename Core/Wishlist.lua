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

function ns.HasWishes()
    return next(Items()) ~= nil
end

-- A boss's starred items, in its loot's order.
function ns.WishedLoot(dataID, bossIndex)
    local wished = {}
    for _, itemID in ipairs(ns.GetLoot(dataID, bossIndex) or {}) do
        if ns.IsWished(itemID) then table.insert(wished, itemID) end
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
