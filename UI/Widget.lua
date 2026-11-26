-- The widget. Shown only inside a dungeon or raid.
--
--   ┌──────────────────────────────┐
--   │ Deadmines              18:42 │  title · run time
--   │ [■]  [■]  [■]  [■]  [■]      │  bosses, 5 per row, grey + tick once killed
--   │ [■]  [■]  [■]                │
--   │                       4g 24s │  coin + items' vendor value; hover splits it
--   └──────────────────────────────┘
--
-- One content inset (PAD) on every side. The widget is always exactly one
-- full row of portraits wide, so its width never changes between instances
-- and the last column lines up with the run time and loot total. Text and
-- the first column share the left edge.
-- Colours, fonts and chrome come from Style.lua; the text line height does
-- too, because it follows the font.
local _, ns = ...
local L = ns.L
local GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo

local PAD = 8          -- content inset, all sides
local LINE = 12        -- text line height; set from the style in Layout()
local ICON = 32        -- boss portrait size
local GAP = 6          -- between portraits, and between rows
local PER_ROW = 5      -- portraits per row before wrapping
local CONTENT_W = PER_ROW * ICON + (PER_ROW - 1) * GAP -- one full row: 184
local CHECK = 12       -- killed tick size

local CHECK_TEXTURE = "Interface\\RaidFrame\\ReadyCheck-Ready"

local frame = CreateFrame("Frame", "LewtWidget", UIParent)
frame:Hide()
frame:SetFrameStrata("MEDIUM")
frame:SetClampedToScreen(true)
frame:SetMovable(true)
frame:EnableMouse(true)
frame:RegisterForDrag("LeftButton")
if frame.SetDontSavePosition then frame:SetDontSavePosition(true) end

-- Chrome: a surface and a 1px border, coloured by the style.
local ApplyChrome = ns.CreateChrome(frame)

local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
local timer = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
timer:SetPoint("TOPRIGHT", -PAD, -PAD)
timer:SetJustifyH("RIGHT")
title:SetPoint("TOPLEFT", PAD, -PAD)
title:SetPoint("RIGHT", timer, "LEFT", -PAD, 0)
title:SetJustifyH("LEFT")
title:SetWordWrap(false)

local empty = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
empty:SetHeight(ICON)
empty:SetJustifyH("LEFT")
empty:SetText(L.EMPTY)

-- Footer: the gold total, no label, right-aligned under the run time.
local lootTotal = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
lootTotal:SetPoint("BOTTOMRIGHT", -PAD, PAD)
lootTotal:SetJustifyH("RIGHT")

-- Hovering the footer line splits the total into coin and items.
local footer = CreateFrame("Frame", nil, frame)
footer:SetPoint("BOTTOMLEFT", PAD, PAD)
footer:SetPoint("BOTTOMRIGHT", -PAD, PAD)
footer:EnableMouse(true)

-- Boss portraits -----------------------------------------------------------

local portraits = {}

local function Portrait_OnEnter(self)
    local boss, kill, run = self.boss, self.kill, self.run
    local loot = self.index and ns.GetLoot(run.instanceID, self.index)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM", 0, -4)
    GameTooltip:AddLine((kill and kill.name) or boss.name, 1, 1, 1)
    if kill then
        GameTooltip:AddLine(L.KILLED_AT:format(ns.FormatDuration(kill.at - run.startedAt)), 0.6, 0.6, 0.6)
    else
        GameTooltip:AddLine(L.ALIVE, 0.6, 0.6, 0.6)
    end
    if loot and #loot > 0 then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L.LOOT, NORMAL_FONT_COLOR:GetRGB())
        for _, itemID in ipairs(loot) do
            local name, _, quality, _, _, _, _, _, _, icon = GetItemInfo(itemID)
            if name then
                local color = ITEM_QUALITY_COLORS[quality] or HIGHLIGHT_FONT_COLOR
                GameTooltip:AddLine(("|T%s:0|t %s"):format(icon, name), color.r, color.g, color.b)
            else
                C_Item.RequestLoadItemDataByID(itemID)
                GameTooltip:AddLine(L.LOADING, 0.6, 0.6, 0.6)
            end
        end
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L.CLICK_TO_BROWSE, 0.6, 0.6, 0.6)
    GameTooltip:Show()
end

local function Portrait_OnLeave()
    GameTooltip:Hide()
end

local function GetPortrait(index)
    local p = portraits[index]
    if p then return p end

    p = CreateFrame("Frame", nil, frame)
    p:SetSize(ICON, ICON)
    p:EnableMouse(true)
    p:SetScript("OnEnter", Portrait_OnEnter)
    p:SetScript("OnLeave", Portrait_OnLeave)
    -- The widget can be dragged by its portraits too.
    p:RegisterForDrag("LeftButton")
    p:SetScript("OnDragStart", function() frame:GetScript("OnDragStart")(frame) end)
    p:SetScript("OnDragStop", function() frame:GetScript("OnDragStop")(frame) end)
    -- A click (not the end of a drag) opens the browser on this instance.
    p:SetScript("OnMouseUp", function(self, button)
        if button == "LeftButton" and not frame.dragging and self.run then
            GameTooltip:Hide()
            ns.OpenBrowser(self.run.instanceID, self.index)
        end
    end)

    p.art = p:CreateTexture(nil, "ARTWORK")
    p.art:SetAllPoints()
    -- The boss's first letter, on a plain tile, when there's no portrait yet.
    p.initial = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.initial:SetPoint("CENTER")

    -- A 1px black edge, drawn inside the portrait.
    p.edge = ns.CreatePixelBorder(p, "OVERLAY", -1)

    p.check = p:CreateTexture(nil, "OVERLAY")
    p.check:SetSize(CHECK, CHECK)
    p.check:SetPoint("BOTTOMRIGHT")
    p.check:SetTexture(CHECK_TEXTURE)

    portraits[index] = p
    return p
end

local function SetArt(p, boss, instanceID)
    p.edge:SetColor(0, 0, 0, 1)
    ns.DrawPortrait(p.art, p.initial, instanceID, boss)
end

local function SetKilled(p, killed)
    p.art:SetDesaturated(killed)
    p.art:SetAlpha(killed and 0.45 or 1)
    p.initial:SetAlpha(killed and 0.45 or 1)
    p.check:SetShown(killed)
end

-- Layout -------------------------------------------------------------------

function ns.FormatDuration(seconds)
    seconds = math.floor(seconds)
    local h, m, s = math.floor(seconds / 3600), math.floor(seconds / 60) % 60, seconds % 60
    if h > 0 then return ("%d:%02d:%02d"):format(h, m, s) end
    return ("%d:%02d"):format(m, s)
end

-- Money as "4[g] 28[s] 8[c]" with the coin icons. Forever has the game's own
-- formatter under C_CurrencyInfo (older clients had it global); if neither
-- exists, Lewt builds the same thing itself.
local COIN = "%d|TInterface\\MoneyFrame\\UI-%sIcon:0:0:2:0|t"
local function FormatCoins(copper)
    local parts = {}
    local gold, silver, rest = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    if gold > 0 then table.insert(parts, COIN:format(gold, "Gold")) end
    if silver > 0 then table.insert(parts, COIN:format(silver, "Silver")) end
    if rest > 0 then table.insert(parts, COIN:format(rest, "Copper")) end
    return table.concat(parts, " ")
end
local CoinText = (C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString)
    or _G.GetCoinTextureString or FormatCoins

-- Copper is noise next to gold and silver, so it's dropped, unless the
-- amount is under 1 silver (a fresh run shouldn't read "0").
local function Money(copper)
    if copper >= 100 then copper = copper - copper % 100 end
    local text = copper > 0 and CoinText(copper)
    return (text and text ~= "") and text or "0"
end

footer:SetScript("OnEnter", function(self)
    local run = ns.DisplayRun()
    if not run then return end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM", 0, -4)
    GameTooltip:AddLine(L.GOLD_SUMMARY, 1, 1, 1)
    GameTooltip:AddDoubleLine(L.LOOTED_GOLD, Money(run.money), 0.6, 0.6, 0.6, 1, 1, 1)
    GameTooltip:AddDoubleLine(L.ITEMS_COUNT:format(run.itemCount), Money(run.itemValue), 0.6, 0.6, 0.6, 1, 1, 1)
    GameTooltip:Show()
end)
footer:SetScript("OnLeave", function() GameTooltip:Hide() end)
footer:RegisterForDrag("LeftButton")
footer:SetScript("OnDragStart", function() frame:GetScript("OnDragStart")(frame) end)
footer:SetScript("OnDragStop", function() frame:GetScript("OnDragStop")(frame) end)

-- The list of portraits to show: the instance's bosses in order, then any
-- boss the data doesn't know, as it dies. Only bosses the game reports kills
-- for are listed; a rare shows up once it's killed, since it may not spawn.
local function Entries(run)
    local list = {}
    local data = ns.InstanceData(run)
    if data then
        for index, boss in ipairs(data.bosses) do
            local kill = run.kills[index]
            if ns.IsTracked(boss) and (not boss.rare or kill) then
                table.insert(list, { boss = boss, kill = kill, index = index })
            end
        end
    end
    for _, kill in ipairs(run.extra) do
        table.insert(list, { boss = { name = kill.name or "?" }, kill = kill })
    end
    return list
end

local colors -- the active style's colours, set in ApplyStyle()

local function UpdateTimer()
    local run = ns.DisplayRun()
    if not run or not colors then return end
    timer:SetText(ns.FormatDuration(ns.RunElapsed(run)))
    timer:SetTextColor(unpack(run.completedAt and colors.complete or colors.value))
end

local style -- the active style, set in ApplyStyle()

local function ApplyStyle()
    style = ns.ActiveStyle()
    colors = style.Colors()
    LINE = style.line

    ApplyChrome(style)

    ns.StyleText(title, "title", style, colors)
    ns.StyleText(timer, "value", style, colors)
    ns.StyleText(lootTotal, "value", style, colors)
    ns.StyleText(empty, "label", style, colors)

    for _, fs in ipairs({ title, timer, lootTotal }) do
        fs:SetHeight(LINE)
    end
    footer:SetHeight(LINE)
    empty:ClearAllPoints()
    empty:SetPoint("TOPLEFT", PAD, -(PAD + LINE + GAP))
end

local function Layout()
    local run = ns.DisplayRun()
    if not run or (not ns.db.shown and not run.demo) then
        frame:Hide()
        return
    end

    if not style then ApplyStyle() end
    -- While the browser is open it sits above it, so it can always be grabbed.
    ApplyChrome(style)
    frame:SetFrameStrata(ns.preview and "DIALOG" or "MEDIUM")
    title:SetText(run.name or "")
    UpdateTimer()
    lootTotal:SetText(Money(run.money + run.itemValue))

    local entries = Entries(run)
    for i, entry in ipairs(entries) do
        local p = GetPortrait(i)
        local row, col = math.floor((i - 1) / PER_ROW), (i - 1) % PER_ROW
        p:ClearAllPoints()
        p:SetPoint("TOPLEFT", PAD + col * (ICON + GAP), -(PAD + LINE + GAP + row * (ICON + GAP)))
        p.boss, p.kill, p.run, p.index = entry.boss, entry.kill, run, entry.index
        ns.StyleText(p.initial, "label", style, colors)
        SetArt(p, entry.boss, run.instanceID)
        SetKilled(p, entry.kill ~= nil)
        p:Show()
    end
    for i = #entries + 1, #portraits do
        portraits[i]:Hide()
    end
    empty:SetShown(#entries == 0)

    local rows = math.max(1, math.ceil(#entries / PER_ROW))
    local iconsHeight = rows * ICON + (rows - 1) * GAP

    frame:SetSize(
        PAD + CONTENT_W + PAD,
        PAD + LINE + GAP + iconsHeight + GAP + LINE + PAD
    )
    frame:Show()
end

-- Position -----------------------------------------------------------------

local function RestorePosition()
    local point, relativePoint, x, y = unpack(ns.db.point)
    frame:ClearAllPoints()
    frame:SetPoint(point, UIParent, relativePoint, x, y)
    frame:SetScale(ns.db.scale)
end

frame:SetScript("OnDragStart", function(self)
    -- Movable only while the browser is open (or in the demo), so it never
    -- moves by accident during a run.
    local run = ns.DisplayRun()
    if ns.preview or (run and run.demo) then
        self.dragging = true
        self:StartMoving()
    end
end)

frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    -- The mouse-up that ends a drag arrives after this; it isn't a click.
    C_Timer.After(0, function() self.dragging = false end)
    local point, _, relativePoint, x, y = self:GetPoint()
    ns.db.point = { point, relativePoint, x, y }
end)

-- The run time ticks once a second while the widget is visible.
local ticker
frame:SetScript("OnShow", function()
    ticker = ticker or C_Timer.NewTicker(1, UpdateTimer)
end)
frame:SetScript("OnHide", function()
    if ticker then ticker:Cancel() end
    ticker = nil
    GameTooltip:Hide()
end)

ns.Listen("READY", RestorePosition)
ns.Listen("RUN_UPDATED", Layout)
ns.Listen("SETTINGS_CHANGED", function()
    RestorePosition()
    ApplyStyle()
    Layout()
end)
ns.Listen("STYLE_CHANGED", function()
    ApplyStyle()
    Layout()
end)
