-- Tarnished Undermine Real: a currency some of Forever's level 60 bosses
-- drop, once a day per boss. When one dies and its Real is still to be had
-- (not looted from it today, and you're under the cap), a line in the middle
-- of the screen says to loot it; it goes once you do, or after a while.
-- Silent. Which bosses: every boss with a kill event in these dungeons,
-- but those in NO_REAL, the summoned ones and the optional ones (a few of
-- those aside, OPTIONAL_REAL).
local _, ns = ...
local L = ns.L

local CURRENCY = 3469 -- Tarnished Undermine Real
local CAP = 165
local SHOWN_FOR = 10 -- seconds
-- No raids: a raid's bosses drop no Real while it's the current phase's.
-- When a new phase comes, the older phase's raids start to (add them here
-- then; Hyjal Summit, The Barrow Deeps and Onyxia's Lair are this phase's).
local DUNGEONS = {
    [329] = true, -- Stratholme
    [289] = true, -- Scholomance
    [429] = true, -- Dire Maul
    [230] = true, -- Blackrock Depths
    [229] = true, -- Blackrock Spire
    [109] = true, -- Sunken Temple
    [2974] = true, -- Blackmaw Hold
    [3001] = true, -- The Shaper's Terrace
}

local function Info()
    local ok, info = pcall(C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo, CURRENCY)
    return ok and info or nil
end

-- Its name as Lewt says it: "Undermine Real", without "Tarnished" (a
-- translation can say it its own way; the game's full name otherwise).
local function RealName()
    if rawget(L, "REAL") then return L.REAL end
    local info = Info()
    return info and ns.Plain(info.name) or "Tarnished Undermine Real"
end

local function Capped()
    local info = Info()
    local have = info and ns.Plain(info.quantity)
    return type(have) == "number" and have >= CAP
end

-- Looted today, per character: [kill key] = when the day resets.
local function Looted()
    ns.charDB.reals = ns.charDB.reals or {}
    return ns.charDB.reals
end

local function DayEnds()
    local left = C_DateAndTime and C_DateAndTime.GetSecondsUntilDailyReset and C_DateAndTime.GetSecondsUntilDailyReset()
    return ns.Now() + (type(left) == "number" and left or 24 * 60 * 60)
end

-- Kills in those dungeons that drop no Real, by kill event (a pair's halves
-- have one each: Morphaz drops one, Hazzas doesn't). From players' logged
-- drops and Wowhead's "Dropped by" for the Real (checked 2026-12-03).
local NO_REAL = {
    -- Blackrock Depths: the early bosses, Ring of Law, The Seven and the rest
    [227] = true, [228] = true, [229] = true, [230] = true, [231] = true, -- Gerstahn, Roccor, Grebmar, Ring of Law, Loregrain
    [233] = true, [240] = true, [241] = true, [243] = true, -- Warder Stilgiss, Ribbly, Plugger, The Seven
    [272] = true, -- Lower Blackrock Spire: Quartermaster Zigris
    [362] = true, [363] = true, [364] = true, [365] = true, [366] = true, [367] = true, -- Dire Maul North: the guards, Kromcrush, Cho'Rush
    [2794] = true, -- Dire Maul West: Tsu'zee
    [473] = true, [2799] = true, [2800] = true, -- Stratholme: Hearthsinger Forresten, Skul, Stonespine
    [3585] = true, [3587] = true, -- Sunken Temple: Hazzas, Weaver
    [3503] = true, [3505] = true, [3597] = true, [3600] = true, [3504] = true, -- Shaper's Terrace: Cinder, Bolt, Snowtalon, Vitrix, King Op
}
-- Optional bosses that do drop one (the rest of the optional and summoned
-- ones don't).
local OPTIONAL_REAL = {
    ["Malor the Zealous"] = true, ["Postmaster Malown"] = true, ["Ezra Grimm"] = true, -- Stratholme
    ["Avatar of Hakkar"] = true, -- Sunken Temple
}

-- Can this boss drop a Real? (instanceID: the run's, not a wing's;
-- encounterID: the kill event, where known)
function ns.HasReal(instanceID, boss, encounterID)
    if DUNGEONS[instanceID] ~= true or not ns.IsTracked(boss) then return false end
    if encounterID and NO_REAL[encounterID] then return false end
    if boss.summon then return false end
    return not boss.optional or OPTIONAL_REAL[boss.name] == true
end

function ns.RealLootedToday(key)
    local until_ = Looted()[key]
    return until_ ~= nil and until_ > ns.Now()
end

-- The message -----------------------------------------------------------------------

local message = CreateFrame("Frame", nil, UIParent)
message:SetSize(600, 50)
message:SetPoint("CENTER", 0, 180)
message:SetFrameStrata("HIGH")
message:Hide()
-- Two lines, centred: "Lewt" (the verb, and the name) in white over the line
-- that matters, in its colour (an item's quality, the accent for a best).
message.title = message:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
message.title:SetPoint("BOTTOM", message, "CENTER", 0, 2)
message.text = message:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
message.text:SetPoint("TOP", message, "CENTER", 0, -2)
local hideTimer
-- Kills whose Real is still on the corpse, oldest first. A Real looted goes
-- to the oldest, however long after the kill (the message fades after a
-- while; the kill still waits). Cleared on leaving the instance.
local waiting = {}
-- A Real looted with no kill waiting for it: one fight's first boss can drop
-- it before the fight's kill event (Izha'Rel and Tor'Rel: Tor'Rel drops it,
-- the event comes once both are dead). The next kill takes it, no reminder.
local unclaimed = false

local function Hide()
    if hideTimer then hideTimer:Cancel() end
    hideTimer = nil
    if message:IsShown() and UIFrameFadeOut then
        UIFrameFadeOut(message, 0.4, message:GetAlpha(), 0)
        C_Timer.After(0.4, function() message:Hide() end)
    else
        message:Hide()
    end
end

-- Lewt's notice: a heading ("Lewt": loot it, or what happened: "New best")
-- over one line (an item, a time), in the middle of the screen, silent, gone
-- after a while. The Real reminder, a starred drop and a new best use it.
function ns.ShowNotice(text, heading)
    -- Lewt's font, with a thin outline so it reads over any scenery; the
    -- heading a size under the line.
    local font, size = message.text:GetFont()
    if font then
        message.title:SetFont(ns.STYLE_FONT or font, ns.STYLE_FONT and 15 or size - 2, "OUTLINE")
        message.text:SetFont(ns.STYLE_FONT or font, ns.STYLE_FONT and 18 or size, "OUTLINE")
    end
    message.title:SetTextColor(1, 1, 1) -- white: the line under it has the colour
    message.title:SetText(heading or L.REAL_LEWT)
    message.text:SetText(text)
    message:SetAlpha(1)
    message:Show()
    if hideTimer then hideTimer:Cancel() end
    hideTimer = C_Timer.NewTimer and C_Timer.NewTimer(SHOWN_FOR, Hide)
end

local function Show()
    local info = Info()
    local quality = info and ns.Plain(info.quality)
    local color = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    local name = RealName()
    if color then name = color.hex and (color.hex .. name .. "|r") or name end
    ns.ShowNotice(name)
end

-- The oldest kill still waiting for its Real, for the tests.
function ns.RealPending() return waiting[1] end

ns.On("ENCOUNTER_END", function(encounterID, _, _, _, success)
    encounterID, success = ns.Plain(encounterID), ns.Plain(success)
    local run = ns.CurrentRun()
    local hit = encounterID and ns.ENCOUNTER_INDEX[encounterID]
    if ns.db.realReminder == false then return end -- turned off in the loot window
    if success ~= 1 or not run or not hit or not DUNGEONS[run.instanceID] then return end
    local data = ns.INSTANCES[hit[1]]
    local index = hit[2][1]
    local boss = data and index and data.bosses[index]
    if not boss or not ns.HasReal(run.instanceID, boss, encounterID) then return end
    local key = ns.KillKey(hit[1], index)
    if ns.RealLootedToday(key) or Capped() then return end
    for _, k in ipairs(waiting) do if k == key then return end end
    if unclaimed then
        unclaimed = false
        Looted()[key] = DayEnds()
        return
    end
    table.insert(waiting, key)
    Show()
end)

-- "You receive currency: [Tarnished Undermine Real]": looted.
ns.On("CHAT_MSG_CURRENCY", function(text)
    text = ns.Plain(text)
    if type(text) ~= "string" or not text:find("currency:" .. CURRENCY .. ":", 1, true) then return end
    local key = table.remove(waiting, 1)
    local run = ns.CurrentRun()
    if key then
        Looted()[key] = DayEnds()
    elseif run and DUNGEONS[run.instanceID] then
        unclaimed = true
    end
    if #waiting == 0 then Hide() end -- the message goes once nothing waits
end)

-- Out of the instance: whatever wasn't looted stays on its corpse.
ns.On("PLAYER_ENTERING_WORLD", function()
    if not IsInInstance() then
        wipe(waiting)
        unclaimed = false
        Hide()
    end
end)
