-- Tarnished Undermine Reals in the loot window: what Forever's Real vendor
-- sells, by price (the dearest first), each price's items split by kind:
-- trinkets, cloaks, rings, belts by armour type, relics by kind. Built once,
-- the first time asked for. The class filter hides the prices and kinds with
-- nothing for your class (UI/Browser.lua).
local _, ns = ...
local L = ns.L
local GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo

local ARMOR = { [1] = "REAL_CLOTH", [2] = "REAL_LEATHER", [3] = "REAL_MAIL", [4] = "REAL_PLATE" }
local RELIC = { [7] = "REAL_LIBRAMS", [8] = "REAL_IDOLS", [9] = "REAL_TOTEMS" }
local KIND_ORDER = {
    "REAL_TRINKETS", "REAL_CLOAKS", "REAL_RINGS", "REAL_CLOTH", "REAL_LEATHER", "REAL_MAIL", "REAL_PLATE",
    "REAL_IDOLS", "REAL_LIBRAMS", "REAL_TOTEMS", "REAL_OTHER",
}

-- A kind's icon: a plain one of that kind from the game's icons (as the
-- armour skills' for belts), so each reads as its kind, not one item.
local KIND_ICON = {
    REAL_TRINKETS = "INV_Jewelry_Talisman_01",
    REAL_CLOAKS = "INV_Misc_Cape_02",
    REAL_RINGS = "INV_Jewelry_Ring_02",
    REAL_IDOLS = "INV_Relics_IdolofHealth",
    REAL_LIBRAMS = "INV_Relics_LibramofHope",
    REAL_TOTEMS = "INV_Relics_TotemofRebirth",
}

local function KindOf(itemID)
    local Instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    local _, _, _, equipLoc, _, classID, subclassID = (Instant or function() end)(itemID)
    if equipLoc == "INVTYPE_TRINKET" then return "REAL_TRINKETS" end
    if equipLoc == "INVTYPE_CLOAK" then return "REAL_CLOAKS" end
    if equipLoc == "INVTYPE_FINGER" then return "REAL_RINGS" end
    if classID == 4 and RELIC[subclassID] then return RELIC[subclassID] end
    if classID == 4 and ARMOR[subclassID] then return ARMOR[subclassID] end
    return "REAL_OTHER"
end

local entries, order
local function Build()
    entries, order = {}, {}
    local byPrice, prices = {}, {}
    for _, row in ipairs(ns.REAL_VENDOR or {}) do
        local price = row[2]
        if not byPrice[price] then byPrice[price] = {}; table.insert(prices, price) end
        table.insert(byPrice[price], row[1])
    end
    table.sort(prices, function(a, b) return a > b end) -- the dearest first
    for _, price in ipairs(prices) do
        local byKind = {}
        for _, itemID in ipairs(byPrice[price]) do
            local kind = KindOf(itemID)
            byKind[kind] = byKind[kind] or {}
            table.insert(byKind[kind], itemID)
        end
        local kinds = {}
        for _, kind in ipairs(KIND_ORDER) do
            local items = byKind[kind]
            if items then
                -- Belts by armour type: that armour skill's icon.
                local armor
                for subclass, k in pairs(ARMOR) do if k == kind then armor = subclass end end
                local texture = (armor and ns.ARMOR_ICON and ns.ARMOR_ICON[armor])
                    or (KIND_ICON[kind] and "Interface\\Icons\\" .. KIND_ICON[kind])
                table.insert(kinds, { name = L[kind], loot = items, texture = texture, icon = items[1] })
            end
        end
        local id = "real:" .. price
        entries[id] = { name = L.REAL_PRICE:format(price), pvp = true, reals = true, bosses = kinds }
        table.insert(order, id)
    end
end

-- The prices' IDs, the dearest first.
function ns.RealsOrder()
    if not order then Build() end
    return order
end

-- Whether any of these items is one the class would use (ns.UsableBy). Items
-- the game hasn't sent are asked for, and count until they're here.
function ns.AnyUsable(items, class)
    local any = false
    for _, itemID in ipairs(items or {}) do
        if not GetItemInfo(itemID) and C_Item and C_Item.RequestLoadItemDataByID then
            C_Item.RequestLoadItemDataByID(itemID)
        end
        any = any or ns.UsableBy(itemID, class)
    end
    return any
end

-- Whether a price has anything the class would use.
function ns.RealPriceUsable(entry, class)
    local any = false
    for _, kind in ipairs(entry.bosses) do any = ns.AnyUsable(kind.loot, class) or any end
    return any
end

function ns.RealEntry(id)
    if not entries then Build() end
    return entries[id]
end
