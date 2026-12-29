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
local WISH_MARK = 10   -- wishlist star on a portrait, a little under the tick
local WISH_EDGE = 4    -- its dark edge: a star this much larger behind it
local GLOW = 2          -- a spotted rare's ring, outside the portrait
local RESET_SIZE = 12  -- the ↺ button, the title row's height
local TITLE_GAP = GAP + 2 -- under the title: a touch more than between rows


local function WishMark(parent, sublevel) return ns.WishMark(parent, sublevel, WISH_MARK, WISH_EDGE) end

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

local ToggleStrip, CloseStrip -- the loot strip, below

local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
title:SetPoint("TOPLEFT", PAD, -PAD)
title:SetPoint("RIGHT", reset, "LEFT", -GAP, 0)
title:SetJustifyH("LEFT")
title:SetWordWrap(false)
-- Starred items still to drop here (from bosses not yet killed): a grey
-- "·", then a small star and their count, a size down, after the name.
-- Hidden at none. The star and count open the wishlist.
local DOT_GAP = 4 -- either side of the ·
local wishDot = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
wishDot:SetText("·")
local wishCount = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
wishCount:SetJustifyH("LEFT")
wishCount:SetWordWrap(false)
local wishLink = CreateFrame("Button", nil, frame)
wishLink:SetAllPoints(wishCount)
wishLink:RegisterForDrag("LeftButton")
wishLink:SetScript("OnDragStart", function() frame:GetScript("OnDragStart")(frame) end)
wishLink:SetScript("OnDragStop", function() frame:GetScript("OnDragStop")(frame) end)
-- The dungeon's name opens Lewt on it (at the next boss), as /lewt does:
-- it brightens on hover. Only the name itself, not the space after it
-- (sized to the text in Layout). Drags still move the widget.
local titleLink = CreateFrame("Button", nil, frame)
titleLink:SetPoint("TOPLEFT", title, "TOPLEFT")
titleLink:SetPoint("BOTTOMLEFT", title, "BOTTOMLEFT")
titleLink:RegisterForDrag("LeftButton")
titleLink:SetScript("OnDragStart", function() frame:GetScript("OnDragStart")(frame) end)
titleLink:SetScript("OnDragStop", function() frame:GetScript("OnDragStop")(frame) end)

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

-- The game's cap on fresh instances an hour, as tooltip lines (the run
-- time's and the AddOns button's). Only once it starts to matter: 3 of 5,
-- two left. With it, the next reset: when the oldest drops off the count (at
-- 4 of 5, how long one more run would leave you waiting; at 5 of 5, when you
-- can go in).
function ns.AddInstanceLines()
    local count, cap, freeAt = ns.InstancesThisHour()
    if count < cap - 2 then return false end
    local muted = ns.TIP_MUTED
    GameTooltip:AddDoubleLine(L.INSTANCES, L.COUNT_OF:format(count, cap), muted[1], muted[2], muted[3], 1, 1, 1)
    if freeAt then
        -- "16:37 (23m)": the clock time, then how long until it, muted.
        local minutes = math.max(1, math.ceil((freeAt - ns.Now()) / 60))
        local function Hex(v) return math.floor(v * 255 + 0.5) end
        local wait = ("|cff%02x%02x%02x%s|r"):format(Hex(muted[1]), Hex(muted[2]), Hex(muted[3]),
            L.IN_MINUTES:format(minutes))
        GameTooltip:AddDoubleLine(L.NEXT_RESET, date("%H:%M", freeAt) .. " " .. wait,
            muted[1], muted[2], muted[3], 1, 1, 1)
    end
    return true
end

-- Hovering the run time: this dungeon's best time, and, once you're near
-- the game's cap, the fresh instances entered this hour (with when the next
-- is free, once it's reached).
local timerHit = CreateFrame("Frame", nil, frame)
timerHit:SetPoint("TOPLEFT", timer, "TOPLEFT")
timerHit:SetPoint("BOTTOMRIGHT", timer, "BOTTOMRIGHT")
timerHit:EnableMouse(true)
timerHit:SetScript("OnEnter", function(self)
    local run = ns.DisplayRun()
    if not run then return end
    local muted = ns.TIP_MUTED
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    ns.TooltipTitle(L.TIME)
    local best = ns.DataID(run) and ns.db.best[ns.DataID(run)]
    if best then
        GameTooltip:AddDoubleLine(L.BEST, ns.FormatDuration(best), muted[1], muted[2], muted[3], 1, 1, 1)
    else
        GameTooltip:AddLine(L.NO_BEST, muted[1], muted[2], muted[3]) -- no finished run here yet
    end
    ns.AddInstanceLines()
    GameTooltip:Show()
end)
timerHit:SetScript("OnLeave", function() GameTooltip:Hide() end)
timerHit:RegisterForDrag("LeftButton")
timerHit:SetScript("OnDragStart", function() frame:GetScript("OnDragStart")(frame) end)
timerHit:SetScript("OnDragStop", function() frame:GetScript("OnDragStop")(frame) end)

-- Hovering the gold total splits it into coin and items (the rest of the
-- line, the timer included, isn't part of it).
local footer = CreateFrame("Frame", nil, frame)
footer:SetPoint("BOTTOMLEFT", timer, "BOTTOMRIGHT", PAD, 0)
footer:SetPoint("BOTTOMRIGHT", -PAD, PAD)
footer:EnableMouse(true)

-- Boss portraits -----------------------------------------------------------

local portraits = {}

local TooltipGap, TooltipHint, TooltipTitle = ns.TooltipGap, ns.TooltipHint, ns.TooltipTitle

local tipEvents -- set below
local stripOwner -- the portrait whose loot strip is open (the strip is below)
local function Portrait_OnEnter(self)
    -- Its loot is open beside the widget: no tooltip over it.
    if self == stripOwner then return end
    if tipEvents and tipEvents.owner ~= self then
        tipEvents.owner = self
        pcall(tipEvents.RegisterEvent, tipEvents, "GET_ITEM_INFO_RECEIVED")
    end
    local boss, kill, run = self.boss, self.kill, self.run
    -- Killed: what it dropped (seen on its corpse or in the group's rolls).
    local key = self.index and ns.KillKey(ns.DataID(run), self.index)
    local loot = kill and key and run.drops and run.drops[key]
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT") -- beside the portrait
    TooltipTitle((kill and kill.name) or boss.name)
    -- Killed: when. Alive needs no line: the full-colour portrait says it.
    if kill and not kill.at then
        GameTooltip:AddLine(L.KILLED_EARLIER, unpack(ns.TIP_MUTED)) -- from the raid lockout
    elseif kill then
        GameTooltip:AddLine(L.KILLED_AT:format(ns.FormatDuration(kill.at - (run.startedAt or kill.at))), unpack(ns.TIP_MUTED))
    elseif self.spotted then
        GameTooltip:AddLine(L.SPOTTED_AT:format(ns.FormatDuration(math.max(0, self.spotted - (run.startedAt or self.spotted)))), unpack(ns.TIP_MUTED))
    end
    if loot and #loot > 0 then
        TooltipGap(6)
        GameTooltip:AddLine(L.DROPPED, NORMAL_FONT_COLOR:GetRGB())
        -- Items the game hasn't sent yet are left out, not shown as a
        -- placeholder; the tooltip redraws as they arrive.
        for _, itemID in ipairs(loot) do
            local name, _, quality, _, _, _, _, _, _, icon = GetItemInfo(itemID)
            if name then
                local color = ITEM_QUALITY_COLORS[quality] or HIGHLIGHT_FONT_COLOR
                -- A starred item that dropped: the star after its name.
                local star = ""
                if ns.IsStarred(itemID) then
                    local r, g, b = unpack(ns.ACCENT)
                    star = ("  |T%s:0:0:0:0:32:32:0:32:0:32:%d:%d:%d|t"):format(ns.STAR_FILLED, r * 255, g * 255, b * 255)
                end
                GameTooltip:AddLine(("|T%s:0|t %s%s"):format(icon, name, star), color.r, color.g, color.b)
            else
                C_Item.RequestLoadItemDataByID(itemID)
            end
        end
    end
    if self.index then
        TooltipGap(2) -- less than before "Dropped": the hints belong to the tooltip, a section doesn't start
        TooltipHint(L.CLICK_LOOT) -- one action a line
        TooltipHint(L.RIGHT_CLICK_OPEN)
    end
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
    -- Click: the boss's loot as a strip beside the widget. Right-click: the
    -- full Lewt window on that boss. (Not at the end of a drag.)
    p:SetScript("OnMouseUp", function(self, button)
        if frame.dragging or not self.run then return end
        GameTooltip:Hide()
        if button == "RightButton" then
            ns.OpenBrowser(ns.DataID(self.run), self.index)
        elseif button == "LeftButton" and self.index then
            ToggleStrip(self)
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
    -- The boss whose loot strip is open: a thin white ring, quieter than a
    -- spotted rare's accent glow.
    p.openRing = p:CreateTexture(nil, "BACKGROUND", nil, 1)
    p.openRing:SetPoint("TOPLEFT", -GLOW, GLOW)
    p.openRing:SetPoint("BOTTOMRIGHT", GLOW, -GLOW)
    p.openRing:SetTexture(ns.WHITE)
    p.openRing:SetVertexColor(1, 1, 1, 0.55)
    ns.Round(p, p.openRing)
    p.openRing:Hide()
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
    p.check:SetTexture(ns.CHECK)
    -- A boss that can drop something on your wishlist (the tick has the
    -- bottom right).
    p.wish, p.wishBack = WishMark(p, 1)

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

-- A kill as it happens: its tick pops in. Kills the widget already showed
-- (and every kill when it first shows a run) just stand.
local ticked, tickedRun = {}, nil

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
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT") -- beside it, as the portraits' and ↺'s
    TooltipTitle(L.GOLD_SUMMARY)
    GameTooltip:AddDoubleLine(L.LOOTED_GOLD, Money(run.money), ns.TIP_MUTED[1], ns.TIP_MUTED[2], ns.TIP_MUTED[3], 1, 1, 1)
    GameTooltip:AddDoubleLine(L.VENDOR_VALUE, Money(run.itemValue), ns.TIP_MUTED[1], ns.TIP_MUTED[2], ns.TIP_MUTED[3], 1, 1, 1)
    GameTooltip:Show()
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
            -- Not shown: the other faction's bosses (friendly to you), and
            -- side errands (Tier 0.5 summons, the plans summons). Optional
            -- fights (the Secret Safe, Princess Moira) are often skipped:
            -- they show once killed. A raid's bonus boss (Umbrinoth) always
            -- shows: a clear doesn't need him, but a raid may go for him.
            local errand = boss.summon or boss.errand
            if ns.ForMyFaction(boss) and not errand and (not boss.optional or boss.bonus or entry.kill) then
                if boss.rare then
                    table.insert(rares, entry)
                elseif ns.IsShown(boss) then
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
ns.WidgetEntries = Entries -- for the smoke test

local colors -- the active style's colours, set in ApplyStyle()

-- Star and number in one colour: the accent, white while hovered.
local function SetWishCount(hover)
    local color = hover and colors.value or colors.title
    local r, g, b = unpack(color)
    wishCount:SetText(("|T%s:0:0:0:0:32:32:0:32:0:32:%d:%d:%d|t %d"):format(
        ns.STAR_FILLED, r * 255, g * 255, b * 255, wishCount.n or 0))
    wishCount:SetTextColor(r, g, b)
end

local function TintReset(hover)
    if colors then reset.icon:SetVertexColor(unpack(hover and colors.value or colors.label)) end
end
reset:SetScript("OnEnter", function(self)
    TintReset(true)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    TooltipTitle(L.RESET_RUN)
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
    ns.StyleText(wishCount, "title", style, colors, style.fontSize - 1)
    ns.StyleText(wishDot, "label", style, colors, style.fontSize - 1)
    wishCount:SetHeight(LINE)
    wishDot:SetHeight(LINE)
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

-- The loot strip ----------------------------------------------------------
-- A boss's loot as icons beside the widget, in the loot window's groups
-- (epic, rare, green, recipes, extras: each starts a row). Hover for the
-- item, Shift-click to link it. It closes a moment after the mouse leaves,
-- or on clicking the boss again, or Escape.

local STRIP_ICON, STRIP_GAP, STRIP_PAD, STRIP_PER_ROW = 24, 4, 6, 6 -- 6 a row: a little narrower than the widget
local strip = CreateFrame("Frame", "LewtLootStrip", UIParent)
strip:Hide()
strip:SetFrameStrata("DIALOG")
strip:SetClampedToScreen(true)
strip:EnableMouse(true)
table.insert(UISpecialFrames, "LewtLootStrip") -- Escape closes it
local applyStrip = ns.CreateChrome(strip) -- the widget's corners: the two read as one set
strip.heading = strip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
strip.heading:SetPoint("TOPLEFT", STRIP_PAD, -STRIP_PAD)
strip.heading:SetJustifyH("LEFT")
local stripIcons = {}
local stripKey   -- and its boss (portraits are reused as the widget redraws)

local function StripIcon(i)
    local b = stripIcons[i]
    if b then return b end
    b = CreateFrame("Button", nil, strip)
    b:SetSize(STRIP_ICON, STRIP_ICON)
    b.applyBorder = ns.CreateChrome(b, nil, 3)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local mask = b:CreateMaskTexture()
    mask:SetTexture(ns.ICON_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(b.icon)
    b.icon:AddMaskTexture(mask)
    -- Starred (or had: the tick), inside the icon's top right corner.
    b.wish, b.wishBack = WishMark(b, 6)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if self.itemID then
            GameTooltip:SetItemByID(self.itemID)
            if ns.IsStarred(self.itemID) then
                ns.TooltipHint(L.WISH_ALT_CLICK_REMOVE)
            elseif not ns.HasItem(self.itemID) then
                ns.TooltipHint(L.WISH_ALT_CLICK)
            end
        else -- the "?" of a boss with no loot listed: why
            TooltipTitle(self.noteTitle)
            if self.noteWhy then GameTooltip:AddLine(self.noteWhy, unpack(ns.TIP_MUTED)) end
        end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", function(self)
        if not self.itemID then return end
        if IsAltKeyDown() then
            if ns.HasItem(self.itemID) and not ns.IsStarred(self.itemID) then return end -- you have it
            ns.ToggleWish(self.itemID)
            self:GetScript("OnEnter")(self) -- the hint follows
            return
        end
        local link = select(2, GetItemInfo(self.itemID))
        if link and IsModifiedClick() then HandleModifiedItemClick(link) end
    end)
    stripIcons[i] = b
    return b
end

local function LayoutStrip()
    local p = stripOwner
    if not p or not p.index then return end
    local loot = ns.GetLoot(ns.DataID(p.run), p.index) or {}
    ns.StyleText(strip.heading, "value", style, colors) -- white, as the tooltips' titles: the accent is the widget's own title
    strip.heading:SetHeight(LINE)
    strip.heading:SetText(p.boss.name)
    -- In groups, each starting a row; within a group, by slot (ns.SortGroup).
    local byGroup, order = {}, {}
    for position, itemID in ipairs(loot) do
        order[itemID] = position
        if not ns.IsAbsent(itemID) then -- as the browser: one the server doesn't have is left out
            local g = ns.ItemGroup(itemID)
            byGroup[g] = byGroup[g] or {}
            table.insert(byGroup[g], itemID)
        end
    end
    for g, list in pairs(byGroup) do ns.SortGroup(list, g, order) end -- as the loot window orders them
    local x, y, width, used = 0, LINE + STRIP_GAP, 0, 0
    for g = 1, 8 do
        local list = byGroup[g]
        if list then
            -- A new group: a new row, set apart by the strip's padding (as the
            -- loot window spaces its groups).
            if x > 0 then x, y = 0, y + STRIP_ICON + STRIP_GAP + STRIP_PAD end
            for _, itemID in ipairs(list) do
                if x >= STRIP_PER_ROW * (STRIP_ICON + STRIP_GAP) then x, y = 0, y + STRIP_ICON + STRIP_GAP end
                used = used + 1
                local b = StripIcon(used)
                b.itemID = itemID
                b.lewtSource = { ns.DataID(p.run), p.index } -- its tooltip names only the other bosses
                -- Gear you have: the tick; starred: the star.
                local had, wished = ns.HasItem(itemID), ns.IsStarred(itemID)
                b.wish:SetShown(had or wished)
                b.wishBack:SetShown(wished and not had)
                b.wish:SetTexture(had and ns.CHECK or ns.STAR_FILLED)
                if had then b.wish:SetVertexColor(1, 1, 1, 1) else b.wish:SetVertexColor(unpack(colors.title)) end
                b.icon:SetTexture((C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(itemID)) or (GetItemIcon and GetItemIcon(itemID)))
                local px = ns.Pixel(b)
                b.icon:ClearAllPoints()
                b.icon:SetPoint("TOPLEFT", px, -px)
                b.icon:SetPoint("BOTTOMRIGHT", -px, px)
                local _, _, quality = GetItemInfo(itemID)
                if not quality and C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(itemID) end
                local qc = quality and ITEM_QUALITY_COLORS[quality]
                b.applyBorder(style, qc and { qc.r, qc.g, qc.b, quality == 1 and 0.6 or 1 } or { 0, 0, 0, 1 }, { 0, 0, 0, 0 })
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", STRIP_PAD + x, -(STRIP_PAD + y))
                b:Show()
                x = x + STRIP_ICON + STRIP_GAP
                width = math.max(width, x - STRIP_GAP)
            end
        end
    end
    -- A "?" whose tooltip says what isn't known, as the loot window's note
    -- row: the boss's whole loot, or (a new raid) maybe more of it.
    local function NoteIcon(heading, why)
        used = used + 1
        local b = StripIcon(used)
        b.itemID = nil
        b.wish:Hide()
        b.wishBack:Hide()
        b.noteTitle, b.noteWhy = heading, why
        b.icon:SetTexture(ns.QUESTION_ICON)
        local px = ns.Pixel(b)
        b.icon:ClearAllPoints()
        b.icon:SetPoint("TOPLEFT", px, -px)
        b.icon:SetPoint("BOTTOMRIGHT", -px, px)
        b.applyBorder(style, { 0, 0, 0, 1 }, { 0, 0, 0, 0 })
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", STRIP_PAD + x, -(STRIP_PAD + y))
        b:Show()
        width = math.max(width, x + STRIP_ICON)
    end
    local instance = ns.InstanceData(p.run)
    local boss = instance and instance.bosses and instance.bosses[p.index]
    if used == 0 then
        local pending = ns.LootPending(ns.DataID(p.run), instance, boss)
        NoteIcon(pending and L.LOOT_PENDING or L.NO_LOOT, pending and L.LOOT_PENDING_WHY or nil)
    elseif boss and boss.lootPartial then
        x, y = 0, y + STRIP_ICON + STRIP_GAP + STRIP_PAD -- a group of its own, as in the loot window
        NoteIcon(L.LOOT_MORE, L.LOOT_MORE_WHY)
    end
    for i = used + 1, #stripIcons do stripIcons[i]:Hide() end
    width = math.max(width, math.ceil(strip.heading:GetStringWidth() or 0))
    strip:SetSize(2 * STRIP_PAD + width, 2 * STRIP_PAD + y + (used > 0 and STRIP_ICON or 0))
    applyStrip(style) -- the widget's surface and border: one set; the portrait's ring marks it open
    -- Beside the widget, one screen pixel off it (it reads as part of the
    -- widget), on whichever side has room.
    strip:ClearAllPoints()
    local px = ns.Pixel(strip)
    local right = (frame:GetRight() or 0) * frame:GetEffectiveScale()
    local room = UIParent:GetRight() * UIParent:GetEffectiveScale() - right
    if room >= (strip:GetWidth() + px) * strip:GetEffectiveScale() then
        strip:SetPoint("TOPLEFT", frame, "TOPRIGHT", px, 0)
    else
        strip:SetPoint("TOPRIGHT", frame, "TOPLEFT", -px, 0)
    end
end

-- While the strip is open, item data arriving redraws it.
local stripEvents = CreateFrame("Frame")
stripEvents:SetScript("OnEvent", function() if strip:IsShown() then LayoutStrip() end end)
ns.Listen("ITEM_ABSENT", function() if strip:IsShown() then LayoutStrip() end end) -- it drops out

-- It closes by itself once the mouse has been away from both the widget and
-- the strip for a moment; coming back in time keeps it open.
local STRIP_AWAY = 2 -- seconds
local stripAway = 0
strip:SetScript("OnUpdate", function(self, elapsed)
    if self:IsMouseOver() or frame:IsMouseOver() then
        stripAway = 0
        return
    end
    stripAway = stripAway + elapsed
    if stripAway >= STRIP_AWAY then CloseStrip() end
end)

CloseStrip = function()
    if stripOwner and stripOwner.openRing then stripOwner.openRing:Hide() end
    stripOwner, stripKey = nil, nil
    strip:Hide()
end
strip:SetScript("OnHide", function()
    if stripOwner then CloseStrip() end
    stripEvents:UnregisterAllEvents()
end)
ToggleStrip = function(p)
    if strip:IsShown() and stripOwner == p then
        CloseStrip()
        return
    end
    if stripOwner and stripOwner.openRing then stripOwner.openRing:Hide() end
    stripOwner = p
    stripKey = ns.KillKey(ns.DataID(p.run), p.index)
    p.openRing:Show()
    LayoutStrip()
    if not strip:IsShown() then
        strip:Show()
        ns.FadeIn(strip) -- opening; moving to another boss while open doesn't fade
    end
    pcall(stripEvents.RegisterEvent, stripEvents, "GET_ITEM_INFO_RECEIVED")
    stripAway = 0
end

titleLink:SetScript("OnEnter", function()
    if colors then title:SetTextColor(unpack(colors.value)) end
end)
titleLink:SetScript("OnLeave", function()
    if colors then title:SetTextColor(unpack(colors.title)) end
end)
-- The ★ count: brightens on hover, says what it counts, opens the wishlist.
-- While hovered, every boss that can drop one of them shows its star, the
-- bosses a shared drop (Scholomance's set pieces) stars none of otherwise;
-- the tooltip names the items, as a killed boss's names what it dropped.
wishLink:SetScript("OnEnter", function(self)
    self.hovered = true
    if frame.Layout then frame.Layout() end -- the stars
    if colors then SetWishCount(true) end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    TooltipTitle(L.WISHLIST)
    GameTooltip:AddLine(L.WISH_HERE, unpack(ns.TIP_MUTED))
    TooltipGap(6) -- as before a boss's "Dropped" list
    for _, itemID in ipairs(wishCount.items or {}) do
        local name, _, quality, _, _, _, _, _, _, icon = GetItemInfo(itemID)
        if name then
            local color = ITEM_QUALITY_COLORS[quality] or HIGHLIGHT_FONT_COLOR
            GameTooltip:AddLine(("|T%s:0|t %s"):format(icon, name), color.r, color.g, color.b)
        else
            C_Item.RequestLoadItemDataByID(itemID)
        end
    end
    TooltipGap(2) -- as the boss tooltips: the hint belongs to the tooltip
    TooltipHint(L.CLICK_OPEN_WISHLIST)
    GameTooltip:Show()
end)
wishLink:SetScript("OnLeave", function(self)
    self.hovered = false
    if frame.Layout then frame.Layout() end
    if colors then SetWishCount(false) end
    GameTooltip:Hide()
end)
wishLink:SetScript("OnClick", function()
    if frame.dragging then return end
    local run = ns.DisplayRun()
    ns.OpenWishlist(run and ns.DataID(run), wishCount.items)
end)
titleLink:SetScript("OnClick", function()
    if frame.dragging then return end
    local run = ns.DisplayRun()
    ns.OpenBrowser(run and ns.DataID(run), run and ns.NextBoss(run))
end)

local function Layout()
    local run = ns.DisplayRun()
    if not run or not ns.db.shown then
        ns.FadeOut(frame) -- (hidden already: nothing)
        return
    end

    if not style then ApplyStyle() end
    -- While the browser is open it sits above it, so it can always be grabbed.
    ApplyChrome(style)
    frame:SetFrameStrata(ns.preview and "DIALOG" or "MEDIUM")
    -- In a wing, the wing's name ("Dire Maul: East"); otherwise the game's.
    local data = ns.InstanceData(run)
    title:SetText(data and data.parent and data.name or run.name or "")
    local entries, rares = Entries(run)
    -- Starred items still to drop: from bosses (and rares) not killed yet,
    -- each item once.
    local stillToDrop, seen, items = 0, {}, {}
    for _, list in ipairs({ entries, rares }) do
        for _, entry in ipairs(list) do
            if entry.index and not entry.kill then
                for _, itemID in ipairs(ns.WishedLoot(ns.DataID(run), entry.index, true)) do
                    if not seen[itemID] then
                        seen[itemID], stillToDrop = true, stillToDrop + 1
                        table.insert(items, itemID)
                    end
                end
            end
        end
    end
    wishCount.items = items
    -- A shared drop (Scholomance's set pieces) stars one boss: the next
    -- living one, in kill order, that can drop it, your next chance.
    local nextChance = {} -- [boss index] = true
    local dataID = ns.DataID(run)
    for _, itemID in ipairs(items) do
        if ns.IsSharedDrop(dataID, itemID) then
            local found = false
            for _, list in ipairs({ entries, rares }) do
                for _, entry in ipairs(list) do
                    if not found and entry.index and not entry.kill then
                        for _, id in ipairs(ns.GetLoot(dataID, entry.index) or {}) do
                            if id == itemID then found = true break end
                        end
                        if found then nextChance[entry.index] = true end
                    end
                end
            end
        end
    end
    local countWidth = 0
    wishCount:SetShown(stillToDrop > 0)
    wishDot:SetShown(stillToDrop > 0)
    wishLink:SetShown(stillToDrop > 0)
    if stillToDrop > 0 then
        wishCount.n = stillToDrop
        SetWishCount(wishLink:IsMouseOver())
        wishCount:SetWidth(wishCount:GetStringWidth() or 0)
        countWidth = DOT_GAP + (wishDot:GetStringWidth() or 0) + DOT_GAP + (wishCount:GetStringWidth() or 0) + GAP
    end
    -- The name gives way to the count, then the ↺.
    local room = CONTENT_W - RESET_SIZE - GAP - countWidth
    title:SetPoint("RIGHT", reset, "LEFT", -GAP - countWidth, 0)
    local nameWidth = math.min(title:GetStringWidth() or 0, room) -- a cut-off name: up to the count or ↺
    titleLink:SetWidth(math.max(1, nameWidth))
    wishDot:ClearAllPoints()
    wishDot:SetPoint("LEFT", title, "LEFT", nameWidth + DOT_GAP, 0)
    wishCount:ClearAllPoints()
    wishCount:SetPoint("LEFT", wishDot, "RIGHT", DOT_GAP, 0)
    reset.live = run == ns.CurrentRun() -- the sample run shows it, but it does nothing there
    TintReset(reset:IsMouseOver())
    UpdateTimer()
    lootTotal:SetText(Money(run.money + run.itemValue))
    -- A raid has no footer: its time and gold aren't what a raid is about.
    local showFooter = not (data and data.raid)
    for _, region in ipairs({ divider, timer, timerHit, lootTotal, footer }) do region:SetShown(showFooter) end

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
            if entry.key and ticked[entry.key] == "new" then
                ticked[entry.key] = "seen"
                ns.Pop(p.check)
            end
            SetGlow(p, isRare and entry.spotted, entry.key, colors.title)
            -- A living boss with starred loot of its own not had yet, or
            -- the next chance at a shared drop; while the ★ count is
            -- hovered, every living boss with one. Killed: no star, as the
            -- count leaves it out (what dropped, its tooltip shows).
            local wished = entry.index and not entry.kill and (ns.BossMarked(ns.DataID(run), entry.index)
                or nextChance[entry.index]
                or (wishLink.hovered and #ns.WishedLoot(ns.DataID(run), entry.index, true) > 0))
            p.wish:SetShown(wished and true or false)
            p.wishBack:SetShown(wished and true or false)
            if wished then
                p.wish:SetVertexColor(unpack(colors.title))
                p.wishBack:SetAlpha(1)
            end
            p:Show()
        end
        local rows = math.max(1, math.ceil(#list / PER_ROW))
        return rows * ICON + (rows - 1) * GAP
    end

    local fresh = run ~= tickedRun
    if fresh then ticked, tickedRun = {}, run end
    for _, list in ipairs({ entries, rares }) do
        for _, entry in ipairs(list) do
            if entry.kill and entry.key and not ticked[entry.key] then
                ticked[entry.key] = fresh and "seen" or "new"
            end
        end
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
    -- The loot strip follows its boss to whichever portrait shows it now;
    -- it closes if that boss is gone (another run, another wing).
    if strip:IsShown() then
        local owner
        for i = 1, used do
            local p = portraits[i]
            p.openRing:Hide()
            if p.index and ns.KillKey(ns.DataID(run), p.index) == stripKey then owner = p end
        end
        if owner then
            stripOwner = owner
            owner.openRing:Show()
            LayoutStrip()
        else
            CloseStrip()
        end
    end
    for i = used + 1, #portraits do
        portraits[i]:Hide()
    end

    -- The hairline sits a GAP under the last row and a GAP over the footer,
    -- inset to the content's edges.
    -- With no footer (a raid), the last row ends a PAD from the bottom, as
    -- from the sides.
    divider:SetPoints(PAD, PAD + CONTENT_W, PAD + LINE + GAP)
    if showFooter then
        frame:SetSize(PAD + CONTENT_W + PAD, top + 1 + GAP + LINE + PAD)
    else
        frame:SetSize(PAD + CONTENT_W + PAD, top - GAP + PAD)
    end
    -- Appearing (or back while it fades out): it fades in, as the loot
    -- window does; a redraw while shown doesn't.
    if not frame:IsShown() or ns.Fading(frame) == "out" then
        frame:Show()
        ns.FadeIn(frame)
    end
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
    if CloseStrip then CloseStrip() end
end)

ns.Listen("READY", RestorePosition)
ns.Listen("RARE_SPOTTED", function(key)
    pulsing[key] = true
    C_Timer.After(PULSE_SECONDS, function()
        pulsing[key] = nil
        Layout()
    end)
end)
frame.Layout = Layout -- for the ★ count's hover, above it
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
