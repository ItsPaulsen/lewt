-- Item sources on tooltips: the bosses that drop an item, anywhere the
-- game shows it (bags, chat links, the auction house). One line per
-- dungeon: "Overlord Wyrmthalak · Lower Blackrock Spire", the bosses in the
-- accent, the dungeon in grey.
--
-- Another addon may already name where an item drops: if the tooltip
-- holds one of its bosses' names by the time Lewt adds to it, Lewt leaves it
-- there, so no one reads it twice. (Lewt hooks in after the others for
-- that.) In Lewt's own loot window and loot strip the boss you're looking
-- at goes without saying: only the others show, after "Also".
local _, ns = ...
local L = ns.L

local MAX_LINES = 3 -- dungeons named; the rest as "and N more"

-- Item ID -> { { dataID, index }, ... } over every dungeon and raid, built
-- on the first item tooltip.
local index
local function Index()
    if index then return index end
    index = {}
    for dataID, instance in pairs(ns.INSTANCES or {}) do
        for bossIndex in ipairs(instance.bosses or {}) do
            for _, itemID in ipairs(ns.GetLoot(dataID, bossIndex) or {}) do
                local list = index[itemID]
                if not list then list = {}; index[itemID] = list end
                table.insert(list, { dataID, bossIndex })
            end
        end
    end
    return index
end

-- Who drops it, by the boss's own name (a boss folded from several, like
-- the Ring of Law, names the one).
local function BossName(dataID, bossIndex, itemID)
    local boss = ns.INSTANCES[dataID].bosses[bossIndex]
    return boss.from and boss.from[itemID] or boss.name
end

-- The boss that drops an item, by name (its first, where several do).
function ns.DropBoss(itemID)
    local source = Index()[itemID]
    return source and BossName(source[1][1], source[1][2], itemID)
end

-- Whether the tooltip already names one of the item's bosses (another
-- addon's source line), below the item's own name.
local function AlreadyNamed(tooltip, itemID)
    local frameName = tooltip.GetName and tooltip:GetName()
    if not frameName or not tooltip.NumLines then return false end
    local sources = Index()[itemID]
    for i = 2, tooltip:NumLines() do
        local line = _G[frameName .. "TextLeft" .. i]
        local text = line and ns.Plain(line:GetText())
        if type(text) == "string" then
            for _, source in ipairs(sources) do
                if text:find(BossName(source[1], source[2], itemID), 1, true) then return true end
            end
        end
    end
    return false
end

-- Grey, as tooltips' muted text (ns.TIP_MUTED), then back to the line's colour.
local function Grey(text)
    local r, g, b = unpack(ns.TIP_MUTED)
    local function Byte(v) return math.floor(v * 255 + 0.5) end
    return ("|cff%02x%02x%02x%s|r"):format(Byte(r), Byte(g), Byte(b), text)
end

-- The lines: dungeons in the order first met, each with its bosses.
local function Lines(itemID, here)
    local sources = Index()[itemID]
    if not sources then return end
    local byDungeon, order = {}, {}
    for _, source in ipairs(sources) do
        local dataID, bossIndex = source[1], source[2]
        if not (here and here[1] == dataID and here[2] == bossIndex) then
            if not byDungeon[dataID] then
                byDungeon[dataID] = {}
                table.insert(order, dataID)
            end
            local name = BossName(dataID, bossIndex, itemID)
            local names = byDungeon[dataID]
            if names[#names] ~= name then table.insert(names, name) end
        end
    end
    if #order == 0 then return end
    local lines = {}
    for i, dataID in ipairs(order) do
        if i > MAX_LINES then
            table.insert(lines, Grey(L.SOURCE_MORE:format(#order - MAX_LINES)))
            break
        end
        -- The bosses in the accent (the line's colour), the dungeon after a
        -- "·" in grey; in Lewt's own loot, a grey "Also" first.
        -- A shared drop (more than ns.SHARED_DROP bosses): how many, not
        -- every name ("Any of 6 bosses · Scholomance").
        local names = byDungeon[dataID]
        local who = #names > ns.SHARED_DROP and L.SOURCE_BOSSES:format(#names) or table.concat(names, ", ")
        local text = who .. Grey(" · " .. ns.INSTANCES[dataID].name)
        if i == 1 and here then text = Grey(L.SOURCE_ALSO) .. " " .. text end
        table.insert(lines, text)
    end
    return lines
end

local function OnItem(tooltip, data)
    if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end -- not the comparisons
    if tooltip.IsForbidden and tooltip:IsForbidden() then return end
    local itemID = data and ns.Plain(data.id)
    if not itemID and tooltip.GetItem then
        local _, link = tooltip:GetItem()
        link = ns.Plain(link)
        itemID = link and tonumber(link:match("item:(%d+)"))
    end
    if ns.db.itemSources == false then return end -- turned off in the settings
    if type(itemID) ~= "number" or not Index()[itemID] or AlreadyNamed(tooltip, itemID) then return end
    local owner = tooltip.GetOwner and tooltip:GetOwner()
    local lines = Lines(itemID, owner and owner.lewtSource)
    if not lines then return end
    local r, g, b = unpack(ns.ACCENT)
    for _, text in ipairs(lines) do tooltip:AddLine(text, r, g, b) end
end

-- Hooked a moment after login, so other addons' source lines (added at
-- login) are already on the tooltip when Lewt looks.
local function Hook()
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, OnItem)
        return
    end
    for _, tooltip in ipairs({ GameTooltip, ItemRefTooltip }) do
        if tooltip and tooltip.HookScript then
            tooltip:HookScript("OnTooltipSetItem", function(self) OnItem(self) end)
        end
    end
end
ns.On("PLAYER_LOGIN", function() C_Timer.After(1, Hook) end)

ns.SourceLines = Lines -- for the smoke test
