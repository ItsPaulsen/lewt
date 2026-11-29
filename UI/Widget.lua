-- The widget. Shown only inside a dungeon or raid.
--
--   ┌──────────────────────────────┐
--   │ Deadmines                    │  title
--   │ [■]  [■]  [■]  [■]  [■]      │  bosses, 5 per row, grey + tick once killed
--   │ [■]  [■]  [■]                │
--   │  ─────────────────────────   │  hairline, fading out at both ends
--   │ 18:42                 4g 24s │  run time · coin + items' vendor value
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
local GLOW = 2          -- a spotted rare's ring, outside the portrait
local RESET_SIZE = 12  -- the ↺ button, the title row's height
local TITLE_GAP = GAP + 2 -- under the title: a touch more than between rows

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

-- Reset: a muted ↺ at the title row's end that starts the run over, for
-- when Lewt can't tell the dungeon was reset. On the sample run too (so the
-- widget looks as it will), where a click does nothing.
local reset = CreateFrame("Button", nil, frame)
reset:SetSize(RESET_SIZE, RESET_SIZE)
reset:SetPoint("TOPRIGHT", -PAD, -PAD)
reset.icon = reset:CreateTexture(nil, "ARTWORK")
reset.icon:SetAllPoints()
reset.icon:SetTexture(ns.RESET)

local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
title:SetPoint("TOPLEFT", PAD, -PAD)
title:SetPoint("RIGHT", reset, "LEFT", -GAP, 0)
title:SetJustifyH("LEFT")
title:SetWordWrap(false)

-- "Rare": the label over the rares' row, when the dungeon has any.
local rareLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
rareLabel:SetJustifyH("LEFT")
rareLabel:SetText(L.RARE)

local empty = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
empty:SetHeight(ICON)
empty:SetJustifyH("LEFT")
empty:SetText(L.EMPTY)

-- Footer, under a hairline: the run time on the left, the gold total (no
-- label) on the right, each in line with the portraits' outer edges.
local divider = ns.CreateHairline(frame)
local timer = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
timer:SetPoint("BOTTOMLEFT", PAD, PAD)
timer:SetJustifyH("LEFT")
local lootTotal = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
lootTotal:SetPoint("BOTTOMRIGHT", -PAD, PAD)
lootTotal:SetJustifyH("RIGHT")

-- Hovering the gold total splits it into coin and items (the rest of the
-- line, the timer included, isn't part of it).
local footer = CreateFrame("Frame", nil, frame)
footer:SetPoint("BOTTOMLEFT", timer, "BOTTOMRIGHT", PAD, 0)
footer:SetPoint("BOTTOMRIGHT", -PAD, PAD)
footer:EnableMouse(true)

-- Boss portraits -----------------------------------------------------------

local portraits = {}

-- A small gap in a tooltip. A blank line is a whole text line tall, so its
-- font is shrunk to the gap's height for this tooltip only, and put back when
-- the tooltip is cleared, so other tooltips are untouched.
local shrunk = {}
local function Keep(line)
    if shrunk[line] then return true end
    local font, size, flags = line:GetFont()
    if not font then return false end
    shrunk[line] = { font, size, flags, line:GetJustifyH() }
    return true
end
local function TooltipGap(height)
    GameTooltip:AddLine(" ")
    local line = _G["GameTooltipTextLeft" .. GameTooltip:NumLines()]
    if not line or not Keep(line) then return end
    local font, _, flags = line:GetFont()
    line:SetFont(font, height, flags)
end
-- A tooltip's title at the body text's size, centred over it, as a small
-- heading rather than the game's big one. Call after Show, once the
-- tooltip's width is known.
local function CenterTitle()
    local line, body = _G.GameTooltipTextLeft1, _G.GameTooltipText -- the body lines' font
    if not line or not body or not Keep(line) then return end
    local _, size = body:GetFont()
    local font, _, flags = line:GetFont()
    line:SetFont(font, size, flags)
    GameTooltip:Show() -- re-measure with the smaller title
    line:SetWidth(GameTooltip:GetWidth() - 2 * 10) -- the tooltip's own side padding
    line:SetJustifyH("CENTER")
end
GameTooltip:HookScript("OnTooltipCleared", function()
    for line, f in pairs(shrunk) do
        line:SetFont(f[1], f[2], f[3])
        line:SetJustifyH(f[4] or "LEFT")
        line:SetWidth(0)
    end
    wipe(shrunk)
end)

local tipEvents -- set below
local function Portrait_OnEnter(self)
    if tipEvents and tipEvents.owner ~= self then
        tipEvents.owner = self
        pcall(tipEvents.RegisterEvent, tipEvents, "GET_ITEM_INFO_RECEIVED")
    end
    local boss, kill, run = self.boss, self.kill, self.run
    local loot = self.index and ns.GetLoot(ns.DataID(run), self.index)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT") -- beside the portrait, as DungeonJournal's tracker
    GameTooltip:AddLine((kill and kill.name) or boss.name, 1, 1, 1)
    -- Killed: when. Alive needs no line: the full-colour portrait says it.
    if kill then
        GameTooltip:AddLine(L.KILLED_AT:format(ns.FormatDuration(kill.at - (run.startedAt or kill.at))), unpack(ns.TIP_MUTED))
    elseif self.spotted then
        GameTooltip:AddLine(L.SPOTTED_AT:format(ns.FormatDuration(math.max(0, self.spotted - (run.startedAt or self.spotted)))), unpack(ns.TIP_MUTED))
    end
    if loot and #loot > 0 then
        TooltipGap(6)
        GameTooltip:AddLine(L.LOOT, NORMAL_FONT_COLOR:GetRGB())
        -- Items the game hasn't sent yet are left out, not shown as a
        -- placeholder; the tooltip redraws as they arrive.
        for _, itemID in ipairs(loot) do
            local name, _, quality, _, _, _, _, _, _, icon = GetItemInfo(itemID)
            if name then
                local color = ITEM_QUALITY_COLORS[quality] or HIGHLIGHT_FONT_COLOR
                GameTooltip:AddLine(("|T%s:0|t %s"):format(icon, name), color.r, color.g, color.b)
            else
                C_Item.RequestLoadItemDataByID(itemID)
            end
        end
    end
    TooltipGap(6)
    GameTooltip:AddLine(L.CLICK_TO_BROWSE, unpack(ns.TIP_MUTED)) -- one short, muted line
    GameTooltip:Show()
end

-- While a portrait's tooltip is up, item data arriving redraws it.
tipEvents = CreateFrame("Frame")
tipEvents:SetScript("OnEvent", function(self)
    local owner = self.owner
    if owner and GameTooltip:IsShown() and GameTooltip:GetOwner() == owner then
        Portrait_OnEnter(owner)
    else
        self:UnregisterAllEvents()
    end
end)

local function Portrait_OnLeave()
    GameTooltip:Hide()
    tipEvents.owner = nil
    tipEvents:UnregisterAllEvents()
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
            ns.OpenBrowser(ns.DataID(self.run), self.index)
        end
    end)

    -- Round, with a 1px ring; a letter tile until there's a portrait.
    p.avatar = ns.CreateAvatar(p)

    -- A spotted rare's glow: a 2px ring in the accent colour just outside
    -- the avatar, pulsing for a few seconds when it's first seen, then
    -- steady. Masks clip images, not colour fills: a tinted white image.
    p.glow = p:CreateTexture(nil, "BACKGROUND")
    p.glow:SetPoint("TOPLEFT", -GLOW, GLOW)
    p.glow:SetPoint("BOTTOMRIGHT", GLOW, -GLOW)
    p.glow:SetTexture(ns.WHITE)
    ns.Round(p, p.glow)
    p.glow:Hide()
    p.pulse = p.glow:CreateAnimationGroup()
    p.pulse:SetLooping("BOUNCE")
    local fade = p.pulse:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0.25)
    fade:SetDuration(0.5)
    fade:SetSmoothing("IN_OUT")


    p.check = p:CreateTexture(nil, "OVERLAY")
    p.check:SetSize(CHECK, CHECK)
    p.check:SetPoint("BOTTOMRIGHT")
    p.check:SetTexture(CHECK_TEXTURE)

    portraits[index] = p
    return p
end

local function SetArt(p, boss, instanceID)
    p.avatar:Draw(instanceID, boss)
end

-- Killed: grey, faded, ticked. A rare not seen yet: grey and faded, no
-- tick (it may not have spawned). Otherwise full colour.
local function SetKilled(p, killed, unseen)
    local dim = killed or unseen
    p.avatar.art:SetDesaturated(dim)
    p.avatar.art:SetAlpha(dim and 0.45 or 1)
    p.avatar.initial:SetAlpha(dim and 0.45 or 1)
    p.check:SetShown(killed)
end

-- Rares spotted in the last few seconds pulse; after that the glow holds.
local PULSE_SECONDS = 4
local pulsing = {}
local function SetGlow(p, spotted, key, color)
    local on = spotted and not p.kill
    p.glow:SetShown(on)
    if on then
        p.glow:SetVertexColor(unpack(color))
        if pulsing[key] then
            if not p.pulse:IsPlaying() then p.pulse:Play() end
        else
            p.pulse:Stop()
            p.glow:SetAlpha(1)
        end
    else
        p.pulse:Stop()
    end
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
    -- Centred under the whole widget, not just the gold.
    GameTooltip:SetOwner(self, "ANCHOR_NONE")
    GameTooltip:SetPoint("TOP", frame, "BOTTOM", 0, -4)
    GameTooltip:AddLine(L.GOLD_SUMMARY, 1, 1, 1)
    TooltipGap(4)
    GameTooltip:AddDoubleLine(L.LOOTED_GOLD, Money(run.money), ns.TIP_MUTED[1], ns.TIP_MUTED[2], ns.TIP_MUTED[3], 1, 1, 1)
    GameTooltip:AddDoubleLine(L.VENDOR_VALUE, Money(run.itemValue), ns.TIP_MUTED[1], ns.TIP_MUTED[2], ns.TIP_MUTED[3], 1, 1, 1)
    GameTooltip:Show()
    CenterTitle()
end)
footer:SetScript("OnLeave", function() GameTooltip:Hide() end)
footer:RegisterForDrag("LeftButton")
footer:SetScript("OnDragStart", function() frame:GetScript("OnDragStart")(frame) end)
footer:SetScript("OnDragStop", function() frame:GetScript("OnDragStop")(frame) end)

-- The list of portraits to show: the instance's bosses in order, then any
-- boss the data doesn't know, as it dies. Only bosses the game reports kills
-- for are listed. Rares get a row of their own under the bosses, as in
-- DungeonJournal: they say what this dungeon can spawn, and never count
-- toward completing the run. Faded until seen alive (they may not spawn),
-- then lit with a glow; a rare the game reports kills for is ticked off.
local function Entries(run)
    local list, rares = {}, {}
    local data, dataID = ns.InstanceData(run), ns.DataID(run)
    if data then
        for index, boss in ipairs(data.bosses) do
            local key = ns.KillKey(dataID, index)
            local entry = { boss = boss, kill = run.kills[key], index = index, key = key }
            if boss.rare then entry.spotted = run.spotted and run.spotted[key] end
            -- The other faction's bosses are friendly to you, and summons
            -- (Tier 0.5) are seldom fought: neither shows, though a summon
            -- shows once it's been killed.
            if ns.ForMyFaction(boss) and (not boss.summon or entry.kill) then
                if boss.rare then
                    table.insert(rares, entry)
                elseif ns.IsTracked(boss) then
                    table.insert(list, entry)
                end
            end
        end
    end
    for _, kill in ipairs(run.extra) do
        table.insert(list, { boss = { name = kill.name or "?" }, kill = kill })
    end
    return list, rares
end

local colors -- the active style's colours, set in ApplyStyle()

local function TintReset(hover)
    if colors then reset.icon:SetVertexColor(unpack(hover and colors.value or colors.label)) end
end
reset:SetScript("OnEnter", function(self)
    TintReset(true)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(L.RESET_RUN, 1, 1, 1)
    GameTooltip:AddLine(L.RESET_RUN_HINT, ns.TIP_MUTED[1], ns.TIP_MUTED[2], ns.TIP_MUTED[3], true)
    GameTooltip:Show()
end)
reset:SetScript("OnLeave", function()
    TintReset(false)
    GameTooltip:Hide()
end)
reset:SetScript("OnClick", function(self)
    GameTooltip:Hide()
    if self.live then ns.ResetRun() end
end)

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
    ns.StyleText(rareLabel, "label", style, colors)
    rareLabel:SetHeight(LINE)

    for _, fs in ipairs({ title, timer, lootTotal }) do
        fs:SetHeight(LINE)
    end
    footer:SetHeight(LINE)
    divider:Apply()
    empty:ClearAllPoints()
    empty:SetPoint("TOPLEFT", PAD, -(PAD + LINE + TITLE_GAP))
end

local function Layout()
    local run = ns.DisplayRun()
    if not run or not ns.db.shown then
        frame:Hide()
        return
    end

    if not style then ApplyStyle() end
    -- While the browser is open it sits above it, so it can always be grabbed.
    ApplyChrome(style)
    frame:SetFrameStrata(ns.preview and "DIALOG" or "MEDIUM")
    -- In a wing, the wing's name ("Dire Maul: East"); otherwise the game's.
    local data = ns.InstanceData(run)
    title:SetText(data and data.parent and data.name or run.name or "")
    reset.live = run == ns.CurrentRun() -- the sample run shows it, but it does nothing there
    TintReset(reset:IsMouseOver())
    UpdateTimer()
    lootTotal:SetText(Money(run.money + run.itemValue))

    local entries, rares = Entries(run)
    local used = 0
    -- Lay out a grid of portraits from top (distance down from the frame's
    -- top); returns its height.
    local function Grid(list, top)
        for i, entry in ipairs(list) do
            used = used + 1
            local p = GetPortrait(used)
            local row, col = math.floor((i - 1) / PER_ROW), (i - 1) % PER_ROW
            p:ClearAllPoints()
            p:SetPoint("TOPLEFT", PAD + col * (ICON + GAP), -(top + row * (ICON + GAP)))
            p.boss, p.kill, p.run, p.index = entry.boss, entry.kill, run, entry.index
            p.spotted = entry.spotted
            ns.StyleText(p.avatar.initial, "label", style, colors)
            SetArt(p, entry.boss, ns.DataID(run))
            local isRare = entry.boss.rare == true
            SetKilled(p, entry.kill ~= nil, isRare and not entry.spotted)
            SetGlow(p, isRare and entry.spotted, entry.key, colors.title)
            p:Show()
        end
        local rows = math.max(1, math.ceil(#list / PER_ROW))
        return rows * ICON + (rows - 1) * GAP
    end

    local top = PAD + LINE + TITLE_GAP
    top = top + Grid(entries, top) + GAP
    -- In a winged dungeon before its wing is known: say Lewt is on it.
    empty:SetText(ns.WingUnknown(run) and L.WING_UNKNOWN or L.EMPTY)
    empty:SetShown(#entries == 0)
    rareLabel:SetShown(#rares > 0)
    if #rares > 0 then
        rareLabel:ClearAllPoints()
        rareLabel:SetPoint("TOPLEFT", PAD, -top)
        top = top + LINE + GAP
        top = top + Grid(rares, top) + GAP
    end
    for i = used + 1, #portraits do
        portraits[i]:Hide()
    end

    -- The hairline sits a GAP under the last row and a GAP over the footer,
    -- inset to the content's edges.
    divider:SetPoints(PAD, PAD + CONTENT_W, PAD + LINE + GAP)
    frame:SetSize(PAD + CONTENT_W + PAD, top + 1 + GAP + LINE + PAD)
    frame:Show()
    ns.SnapFrame(frame)
end

-- Position -----------------------------------------------------------------

local function RestorePosition()
    local point, relativePoint, x, y = unpack(ns.db.point)
    frame:ClearAllPoints()
    frame:SetPoint(point, UIParent, relativePoint, x, y)
end

-- Drag it anywhere, any time (by its surface, portraits or footer). A
-- drag only starts after the mouse moves a little, so clicks stay clicks.
frame:SetScript("OnDragStart", function(self)
    self.dragging = true
    self:StartMoving()
end)

frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    -- The mouse-up that ends a drag arrives after this; it isn't a click.
    C_Timer.After(0, function() self.dragging = false end)
    ns.SnapFrame(self) -- whole pixels, so no seams open between pieces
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
ns.Listen("RARE_SPOTTED", function(key)
    pulsing[key] = true
    C_Timer.After(PULSE_SECONDS, function()
        pulsing[key] = nil
        Layout()
    end)
end)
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
