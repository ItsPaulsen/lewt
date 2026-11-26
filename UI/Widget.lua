-- The widget. Shown only inside a dungeon or raid.
--
--   ┌──────────────────────────────────────┐
--   │ The Deadmines                  12:34 │  title · run time
--   │ (●)(●)(●)(●)(●)(●)(●)                │  bosses, grey + tick once killed
--   │ Loot value                    4g 24s │  coin + items' vendor value; hover splits it
--   └──────────────────────────────────────┘
--
-- One content inset (PAD) on every side. Text on the left and the icon row
-- share the left edge; the run time and loot total share the right edge.
-- Colours, fonts and chrome come from the active style (Style.lua); the
-- text line height does too, because it follows the font.
local _, ns = ...
local L = ns.L
local GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo

local PAD = 8          -- content inset, all sides
local LINE = 12        -- text line height; set from the style in Layout()
local ICON = 28        -- boss portrait size
local GAP = 6          -- between portraits, and between rows
local PER_ROW = 8      -- portraits per row before wrapping
local MIN_CONTENT = 200 -- narrowest content width, so the title has room
local CHECK = 12       -- killed tick size

local FALLBACK_ICON = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01"
local ROUND_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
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
local bg = frame:CreateTexture(nil, "BACKGROUND")
bg:SetAllPoints()

local borders = {}
for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
    local edge = frame:CreateTexture(nil, "BORDER")
    if side == "TOP" or side == "BOTTOM" then
        edge:SetPoint(side .. "LEFT")
        edge:SetPoint(side .. "RIGHT")
    else
        edge:SetPoint("TOP" .. side)
        edge:SetPoint("BOTTOM" .. side)
    end
    edge.horizontal = side == "TOP" or side == "BOTTOM"
    borders[side] = edge
end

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

-- Footer: the same label-left, value-right pair as the header above it.
local lootLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
local lootTotal = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
lootLabel:SetPoint("BOTTOMLEFT", PAD, PAD)
lootLabel:SetJustifyH("LEFT")
lootLabel:SetText(L.LOOT_VALUE)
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
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM", 0, -4)
    GameTooltip:AddLine((kill and kill.name) or boss.name, 1, 1, 1)
    if kill then
        GameTooltip:AddLine(L.KILLED_AT:format(ns.FormatDuration(kill.at - run.startedAt)), 0.6, 0.6, 0.6)
    else
        GameTooltip:AddLine(L.ALIVE, 0.6, 0.6, 0.6)
    end
    if boss.loot and #boss.loot > 0 then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L.LOOT, NORMAL_FONT_COLOR:GetRGB())
        for _, itemID in ipairs(boss.loot) do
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

    -- Two art textures, one per shape, so switching style never has to
    -- undo a mask: round (game look) and square (EllesmereUI look).
    p.round = p:CreateTexture(nil, "ARTWORK")
    p.round:SetAllPoints()
    p.square = p:CreateTexture(nil, "ARTWORK")
    p.square:SetAllPoints()

    -- The square shape's 1px black edge, drawn inside the portrait.
    p.edges = {}
    for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        local edge = p:CreateTexture(nil, "OVERLAY", nil, -1)
        edge:SetColorTexture(0, 0, 0, 1)
        if side == "TOP" or side == "BOTTOM" then
            edge:SetPoint(side .. "LEFT")
            edge:SetPoint(side .. "RIGHT")
        else
            edge:SetPoint("TOP" .. side)
            edge:SetPoint("BOTTOM" .. side)
        end
        edge.horizontal = side == "TOP" or side == "BOTTOM"
        p.edges[side] = edge
    end

    p.check = p:CreateTexture(nil, "OVERLAY")
    p.check:SetSize(CHECK, CHECK)
    p.check:SetPoint("BOTTOMRIGHT")  -- inside the portrait's square, on the circle's edge
    p.check:SetTexture(CHECK_TEXTURE)

    portraits[index] = p
    return p
end

-- The game draws creature portraits round. The square shape crops to the
-- largest square inside that circle, so no transparent corners show.
local SQUARE_CROP = 0.1464  -- (1 - 1/sqrt(2)) / 2

local function SetArt(p, boss, round)
    p.round:SetShown(round)
    p.square:SetShown(not round)
    for _, edge in pairs(p.edges) do
        edge:SetShown(not round)
        if edge.horizontal then edge:SetHeight(ns.Pixel(p)) else edge:SetWidth(ns.Pixel(p)) end
    end
    p.art = round and p.round or p.square

    local art = p.art
    if boss.display and SetPortraitTextureFromCreatureDisplayID then
        SetPortraitTextureFromCreatureDisplayID(art, boss.display)
        if round then
            art:SetTexCoord(0, 1, 0, 1)
        else
            art:SetTexCoord(SQUARE_CROP, 1 - SQUARE_CROP, SQUARE_CROP, 1 - SQUARE_CROP)
        end
    else
        art:SetTexture(FALLBACK_ICON)
        art:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        -- Round, like a portrait, so the row reads as one set.
        if round and art.SetMask and not p.masked then
            art:SetMask(ROUND_MASK)
            p.masked = true
        end
    end
end

local function SetKilled(p, killed)
    p.art:SetDesaturated(killed)
    p.art:SetAlpha(killed and 0.45 or 1)
    p.check:SetShown(killed)
end

-- Layout -------------------------------------------------------------------

function ns.FormatDuration(seconds)
    seconds = math.floor(seconds)
    local h, m, s = math.floor(seconds / 3600), math.floor(seconds / 60) % 60, seconds % 60
    if h > 0 then return ("%d:%02d:%02d"):format(h, m, s) end
    return ("%d:%02d"):format(m, s)
end

local function Money(copper)
    local text = copper > 0 and GetCoinTextureString(copper)
    return (text and text ~= "") and text or "0"
end

footer:SetScript("OnEnter", function(self)
    local run = ns.CurrentRun()
    if not run then return end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM", 0, -4)
    GameTooltip:AddLine(L.LOOT_VALUE, 1, 1, 1)
    GameTooltip:AddDoubleLine(L.COIN, Money(run.money), 0.6, 0.6, 0.6, 1, 1, 1)
    GameTooltip:AddDoubleLine(L.ITEMS_COUNT:format(run.itemCount), Money(run.itemValue), 0.6, 0.6, 0.6, 1, 1, 1)
    GameTooltip:AddLine(L.LOOT_VALUE_HINT, 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
end)
footer:SetScript("OnLeave", function() GameTooltip:Hide() end)
footer:RegisterForDrag("LeftButton")
footer:SetScript("OnDragStart", function() frame:GetScript("OnDragStart")(frame) end)
footer:SetScript("OnDragStop", function() frame:GetScript("OnDragStop")(frame) end)

-- The list of portraits to show: the instance's bosses in order, then any
-- boss the data doesn't know, as it dies.
local function Entries(run)
    local list = {}
    local data = ns.InstanceData(run)
    if data then
        for index, boss in ipairs(data.bosses) do
            table.insert(list, { boss = boss, kill = run.kills[index] })
        end
    end
    for _, kill in ipairs(run.extra) do
        table.insert(list, { boss = { name = kill.name or "?" }, kill = kill })
    end
    return list
end

local colors -- the active style's colours, set in ApplyStyle()

local function UpdateTimer()
    local run = ns.CurrentRun()
    if not run or not colors then return end
    timer:SetText(ns.FormatDuration(ns.RunElapsed(run)))
    timer:SetTextColor(unpack(run.completedAt and colors.complete or colors.value))
end

local style -- the active style, set in ApplyStyle()

local function ApplyStyle()
    style = ns.ActiveStyle()
    colors = style.Colors()
    LINE = style.line

    bg:SetColorTexture(unpack(style.bg))

    local px = ns.Pixel(frame)
    for _, edge in pairs(borders) do
        edge:SetColorTexture(unpack(style.borderColor))
        if edge.horizontal then edge:SetHeight(px) else edge:SetWidth(px) end
    end

    ns.StyleText(title, "title", style, colors)
    ns.StyleText(timer, "value", style, colors)
    ns.StyleText(lootTotal, "value", style, colors)
    ns.StyleText(lootLabel, "label", style, colors)
    ns.StyleText(empty, "label", style, colors)

    for _, fs in ipairs({ title, timer, lootLabel, lootTotal }) do
        fs:SetHeight(LINE)
    end
    footer:SetHeight(LINE)
    empty:ClearAllPoints()
    empty:SetPoint("TOPLEFT", PAD, -(PAD + LINE + GAP))
end

local function Layout()
    local run = ns.CurrentRun()
    if not run or not ns.db.shown then
        frame:Hide()
        return
    end

    if not style then ApplyStyle() end
    title:SetText(run.name or "")
    UpdateTimer()
    lootTotal:SetText(Money(run.money + run.itemValue))

    local entries = Entries(run)
    for i, entry in ipairs(entries) do
        local p = GetPortrait(i)
        local row, col = math.floor((i - 1) / PER_ROW), (i - 1) % PER_ROW
        p:ClearAllPoints()
        p:SetPoint("TOPLEFT", PAD + col * (ICON + GAP), -(PAD + LINE + GAP + row * (ICON + GAP)))
        p.boss, p.kill, p.run = entry.boss, entry.kill, run
        SetArt(p, entry.boss, style.roundPortraits)
        SetKilled(p, entry.kill ~= nil)
        p:Show()
    end
    for i = #entries + 1, #portraits do
        portraits[i]:Hide()
    end
    empty:SetShown(#entries == 0)

    local columns = math.min(math.max(#entries, 1), PER_ROW)
    local rows = math.max(1, math.ceil(#entries / PER_ROW))
    local iconsWidth = columns * ICON + (columns - 1) * GAP
    local iconsHeight = rows * ICON + (rows - 1) * GAP

    frame:SetSize(
        PAD + math.max(iconsWidth, MIN_CONTENT) + PAD,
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

function ns.ResetPosition()
    ns.db.point = CopyTable(ns.DEFAULTS.point)
    RestorePosition()
end

frame:SetScript("OnDragStart", function(self)
    if not ns.db.locked then self:StartMoving() end
end)

frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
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
