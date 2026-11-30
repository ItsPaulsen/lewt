-- The current run: which instance, when it started, which bosses died, and
-- what the player looted. Saved per character, so a /reload or a ghost run
-- back from the graveyard keeps it.
--
-- Everything here comes from events and APIs Blizzard gives addons on
-- purpose: ENCOUNTER_END for kills, PLAYER_MONEY and the loot chat lines for
-- loot. WoW Forever closes the combat log to addons, so Lewt never reads it.
local _, ns = ...

local Plain, Now = ns.Plain, ns.Now
local GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo

-- Back inside the same instance within this time: the same run.
local RESUME_WINDOW = 30 * 60
-- Seconds between a coin chat line and the money change it belongs to.
local MONEY_WINDOW = 2

local function NewRun(instanceID, name)
    return {
        instanceID = instanceID,
        name = name,
        startedAt = nil, -- set at the first fight inside (see below)
        kills = {},  -- [boss index] = { at = time, name = name from the game }
        spotted = {}, -- [rare's kill key] = time it was first seen alive
        extra = {},  -- kills of bosses the data doesn't know, in kill order
        money = 0,   -- copper looted
        itemValue = 0, -- vendor value of looted items, copper
    }
end

function ns.CurrentRun()
    return ns.inside and ns.charDB.run or nil
end

-- What the widget shows: the real run, or, while the browser is open outside
-- an instance, a sample run so the widget can be seen and moved.
function ns.DisplayRun()
    return (ns.inside and ns.charDB.run) or ns.previewRun
end

-- Preview mode, on while the browser is open: the widget shows (a sample run
-- of the browser's instance when not in one) and can be dragged.
function ns.SetPreview(on, instanceID)
    ns.preview = on
    ns.previewRun = nil
    if on and not (ns.inside and ns.charDB.run) then
        local id = instanceID and ns.INSTANCES[instanceID] and instanceID or 36
        ns.previewRun = ns.FakeRun(id)
    end
    ns.Fire("RUN_UPDATED")
end

-- Which data entry a run shows: the instance's own, or for an instance split
-- into wings (Dire Maul, Scarlet Monastery, Blackrock Spire) the wing you're
-- in (run.wing), the first wing until that's known.
-- The data entry a run shows: the instance, or for one with wings the wing
-- you're in, nil until Lewt knows which (no guessing: see UpdateWing and
-- the wing signs below).
function ns.DataID(run)
    if not run then return nil end
    if run.wing then return run.wing end
    if ns.INSTANCES[run.instanceID] then return run.instanceID end
    return nil
end

-- Whether a run is in a winged instance whose wing isn't known yet.
function ns.WingUnknown(run)
    return run ~= nil and not run.wing and ns.WINGS[run.instanceID] ~= nil
end

function ns.InstanceData(run)
    return run and ns.INSTANCES[ns.DataID(run)]
end

-- A boss's key in a run's kills (and spotted rares): its entry and its name,
-- not its place in the list, so a run in progress keeps its kills when an
-- update reorders the bosses.
function ns.KillKey(dataID, index)
    local instance = ns.INSTANCES[dataID]
    local boss = instance and instance.bosses[index]
    return dataID .. ":" .. (boss and boss.name or index)
end

-- Item IDs for one boss (Data/Loot.lua).
-- A boss's loot as Lewt shows it: shirts left out (a cosmetic slot, never
-- worth listing). Worked out once per boss; the slot is known at once, even
-- for items the game hasn't sent yet.
local shownLoot = {}
local GetItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
function ns.GetLoot(instanceID, bossIndex)
    -- A PvP class's kinds of gear carry their items themselves.
    local entry = ns.Entry and type(instanceID) == "string" and ns.Entry(instanceID)
    if entry then return entry.bosses[bossIndex] and entry.bosses[bossIndex].loot end
    local instance = ns.LOOT and ns.LOOT[instanceID]
    local raw = instance and instance[bossIndex]
    if not raw then return nil end
    shownLoot[instanceID] = shownLoot[instanceID] or {}
    local list = shownLoot[instanceID][bossIndex]
    if not list then
        list = {}
        for _, itemID in ipairs(raw) do
            local equipLoc = GetItemInfoInstant and select(4, GetItemInfoInstant(itemID))
            if equipLoc ~= "INVTYPE_BODY" then table.insert(list, itemID) end
        end
        shownLoot[instanceID][bossIndex] = list
    end
    return list
end

-- Open (or close) the loot browser, optionally on a boss. Its frames are
-- built on first open.
-- The first boss the run still needs (see IsNeeded) that isn't dead yet, or
-- nil once they all are.
function ns.NextBoss(run)
    local data, dataID = ns.InstanceData(run), ns.DataID(run)
    for index, boss in ipairs(data and data.bosses or {}) do
        if ns.IsNeeded(boss) and not run.kills[ns.KillKey(dataID, index)] then
            return index
        end
    end
end

function ns.OpenBrowser(instanceID, bossIndex)
    ns.BuildBrowser()
    ns.Browser.Toggle(instanceID, bossIndex)
end

-- The run's time: from its first fight, so waiting at the entrance, buffing
-- and explaining don't count. 0:00 until then.
function ns.RunElapsed(run)
    if not run.startedAt then return 0 end
    local stop = run.completedAt or run.leftAt or Now()
    return math.max(0, stop - run.startedAt)
end

local function StartClock(run)
    if run and not run.startedAt then
        run.startedAt = Now()
        ns.Fire("RUN_UPDATED")
    end
end
-- Entering combat inside starts the clock.
ns.On("PLAYER_REGEN_DISABLED", function() StartClock(ns.CurrentRun()) end)

function ns.ResetRun()
    local run = ns.CurrentRun()
    if run then
        ns.charDB.run = NewRun(run.instanceID, run.name)
    else
        ns.charDB.run = nil
    end
    ns.Fire("RUN_UPDATED")
end

-- Instances entered: the game lets an account into 5 fresh instances an
-- hour. Each fresh one is noted (re-entering the same one isn't), and only
-- the last hour is kept.
local HOUR, CAP = 60 * 60, 5

local function RecentEntries()
    local kept = {}
    for _, at in ipairs(ns.db.entries or {}) do
        if Now() - at < HOUR then table.insert(kept, at) end
    end
    ns.db.entries = kept
    return kept
end

local function NoteEntry()
    table.insert(RecentEntries(), Now())
end

-- How many fresh instances this hour, the cap, and when the next one is
-- free (only once the cap is reached).
function ns.InstancesThisHour()
    local entries = RecentEntries()
    local nextFree = #entries >= CAP and entries[#entries - CAP + 1] + HOUR or nil
    return #entries, CAP, nextFree
end

-- Location -----------------------------------------------------------------

local function UpdateLocation()
    local inInstance, instanceType = IsInInstance()
    local tracked = inInstance and (instanceType == "party" or instanceType == "raid")
    local run = ns.charDB.run

    if not tracked then
        if run and not run.leftAt then run.leftAt = Now() end
        ns.inside = false
        ns.Fire("RUN_UPDATED")
        return
    end

    local name, _, _, _, _, _, _, instanceID = GetInstanceInfo()
    name, instanceID = Plain(name), Plain(instanceID)
    if not instanceID then return end

    local resumable = run
        and run.instanceID == instanceID
        and not run.stale
        and (not run.leftAt or Now() - run.leftAt <= RESUME_WINDOW)

    if resumable then
        run.leftAt = nil
        run.name = name or run.name
    else
        local data = ns.INSTANCES[instanceID]
        ns.charDB.run = NewRun(instanceID, name or (data and data.name))
        NoteEntry()
    end

    ns.inside = true
    ns.Fire("RUN_UPDATED")
end

ns.On("PLAYER_ENTERING_WORLD", UpdateLocation)
ns.On("ZONE_CHANGED_NEW_AREA", UpdateLocation)

-- Wings: the subzone you're in names your wing. The game gives subzone names
-- in your language, and each wing lists its subzones' area IDs, whose names
-- the game also gives; matching the two works in every language.
local function UpdateWing()
    local run = ns.CurrentRun()
    local wings = run and ns.WINGS[run.instanceID]
    if not wings then return end
    local subzone = Plain(GetSubZoneText())
    if not subzone or subzone == "" then return end
    for _, dataID in ipairs(wings) do
        for _, areaID in ipairs(ns.INSTANCES[dataID].areas or {}) do
            local ok, areaName = pcall(C_Map.GetAreaInfo, areaID)
            if ok and areaName == subzone then
                if run.wing ~= dataID and run.wingBy ~= "kill" then
                    run.wing = dataID
                    ns.Fire("RUN_UPDATED")
                end
                return
            end
        end
    end
end
ns.On("PLAYER_ENTERING_WORLD", UpdateWing)
ns.On("ZONE_CHANGED", UpdateWing)
ns.On("ZONE_CHANGED_INDOORS", UpdateWing)

-- "<instance> has been reset." Entering again after that is a new run, even
-- within the resume window.
local RESET_PATTERN
ns.On("CHAT_MSG_SYSTEM", function(text)
    text = Plain(text)
    local run = ns.charDB.run
    if not text or not run or ns.inside or not INSTANCE_RESET_SUCCESS then return end
    RESET_PATTERN = RESET_PATTERN or ns.FormatToPattern(INSTANCE_RESET_SUCCESS)
    if text:match(RESET_PATTERN) then run.stale = true end
end)

-- Boss kills ---------------------------------------------------------------

-- A boss with a kill event: the game reports its death for sure.
function ns.IsTracked(boss)
    return boss.encounters ~= nil and #boss.encounters > 0
end

-- Entries that aren't one creature you kill: a chest, a group of minibosses.
local NOT_A_FIGHT = {
    ["Knot Thimblejack's Cache"] = true,
    ["Gordok Tribute Chest"] = true,
    ["Balcony Minibosses"] = true,
}
-- A boss the widget shows: one with a kill event, or one Lewt sees die by
-- name (the death lines in chat, or its corpse on a nameplate). Only those
-- with a kill event hold a run open (ns.IsNeeded), so a missed death line
-- can't keep a run from finishing.
function ns.IsShown(boss)
    return ns.IsTracked(boss) or not NOT_A_FIGHT[boss.name]
end

-- The names a death can come under: "Fel Steed / Shadow Charger" and
-- "Izha'Rel and Tor'Rel" are either.
local function DeathNames(boss)
    local names = {}
    for name in (boss.name:gsub(" and ", " / ") .. " / "):gmatch("(.-) / ") do names[#names + 1] = name end
    return names
end

-- A boss of the current run dying by name (no kill event for it): ticked off.
local function KilledByName(run, name)
    local data, dataID = ns.InstanceData(run), ns.DataID(run)
    if not data or not name then return end
    for index, boss in ipairs(data.bosses) do
        if not ns.IsTracked(boss) and not NOT_A_FIGHT[boss.name] then
            for _, deathName in ipairs(DeathNames(boss)) do
                if deathName == name then
                    local key = ns.KillKey(dataID, index)
                    if not run.kills[key] then
                        if not run.startedAt then run.startedAt = Now() end
                        run.kills[key] = { at = Now() }
                        ns.Fire("RUN_UPDATED")
                    end
                    return
                end
            end
        end
    end
end

-- The death lines: "Gyth dies.", "You have slain Gyth!", "Gyth dies, you
-- gain 1234 experience." (the game's own wording, in your language).
local DEATH_PATTERNS
local function DeathPatterns()
    if not DEATH_PATTERNS then
        DEATH_PATTERNS = {}
        for _, format in ipairs({ UNITDIESOTHER, SELFKILLOTHER, COMBATLOG_XPGAIN_FIRSTPERSON,
            COMBATLOG_XPGAIN_FIRSTPERSON_UNNAMED }) do
            if type(format) == "string" then table.insert(DEATH_PATTERNS, ns.FormatToPattern(format)) end
        end
    end
    return DEATH_PATTERNS
end
local function OnDeathLine(text)
    text = Plain(text)
    local run = ns.CurrentRun()
    if not text or not run then return end
    for _, pattern in ipairs(DeathPatterns()) do
        local name = text:match(pattern)
        if name then
            -- A mob found only in another wing than the settled one died:
            -- that wing's run starts (Undead done, now fighting in Living).
            local wing = run.wingBy == "kill" and ns.WingSignOf and ns.WingSignOf(run, name)
            if wing and wing ~= run.wing then run = ns.NewWingRun(run, wing) end
            KilledByName(run, name)
            return
        end
    end
end
ns.On("CHAT_MSG_COMBAT_HOSTILE_DEATH", OnDeathLine)
ns.On("CHAT_MSG_COMBAT_XP_GAIN", OnDeathLine)

-- A boss for your faction: some (Uldaman's Lost Dwarves) are friendly to
-- the other one, so it never fights them.
function ns.ForMyFaction(boss)
    if not boss.faction then return true end
    local ok, faction = pcall(UnitFactionGroup, "player")
    faction = ok and Plain(faction)
    return not faction or faction == boss.faction
end

-- A boss a run needs dead to count as complete: tracked, and not a rare, an
-- optional fight (summoned, quest-spawned) or the other faction's. As
-- DungeonJournal decides.
function ns.IsNeeded(boss)
    return ns.IsTracked(boss) and not boss.rare and not boss.optional and ns.ForMyFaction(boss)
end

-- Complete when every needed boss is dead, in the instance or, for one with
-- wings, in the wing you're in.
local function CheckComplete(run)
    local data, dataID = ns.InstanceData(run), ns.DataID(run)
    if not data or run.completedAt then return end
    for index, boss in ipairs(data.bosses) do
        if ns.IsNeeded(boss) and not run.kills[ns.KillKey(dataID, index)] then return end
    end
    run.completedAt = Now()
    -- The fastest clear of this dungeon (or wing) so far.
    local took = ns.RunElapsed(run)
    if run.startedAt and took > 0 then
        local best = ns.db.best[dataID]
        if not best or took < best then ns.db.best[dataID] = took end
    end
end

ns.On("ENCOUNTER_END", function(encounterID, encounterName, _, _, success)
    encounterID, encounterName, success = Plain(encounterID), Plain(encounterName), Plain(success)
    local run = ns.CurrentRun()
    if not run or success ~= 1 or not encounterID then return end

    local hit = ns.ENCOUNTER_INDEX[encounterID]
    local hitData = hit and ns.INSTANCES[hit[1]]

    -- A boss this run already has dead can only die again in a fresh copy of
    -- the dungeon: it was reset (the reset message only reaches whoever reset
    -- it). Start a new run, with this kill its first.
    -- For a pair (Morphaz & Hazzas), only the half this event kills.
    local part = ns.ENCOUNTER_PART and ns.ENCOUNTER_PART[encounterID]
    local again = false
    if hit then
        for _, index in ipairs(hit[2]) do
            local key = ns.KillKey(hit[1], index)
            local halves = run.halves and run.halves[key]
            again = again or run.kills[key] ~= nil or (part ~= nil and halves ~= nil and halves[part] ~= nil)
        end
    else
        for _, kill in ipairs(run.extra) do again = again or kill.id == encounterID end
    end
    if again then
        ns.charDB.run = NewRun(run.instanceID, run.name)
        run = ns.charDB.run
        NoteEntry() -- a reset copy: a fresh instance
    end
    -- A boss of another wing than the one this run's kills settled (Undead
    -- done, back in for Living): that wing is a run of its own.
    if hitData and hitData.parent and run.wingBy == "kill" and run.wing ~= hit[1] then
        run = ns.NewWingRun(run, hit[1])
    end
    StartClock(run) -- a kill is a fight, should the combat event have been missed
    if hit and hitData and (hitData.parent or hit[1]) == run.instanceID then
        -- A kill in a wing puts you in that wing.
        if hitData.parent then run.wing, run.wingBy = hit[1], "kill" end
        local indexes = hit[2]
        for _, index in ipairs(indexes) do
            local key = ns.KillKey(hit[1], index)
            local boss = hitData.bosses[index]
            if part and boss.parts and not run.kills[key] then
                -- A pair: dead once both halves are.
                run.halves = run.halves or {}
                run.halves[key] = run.halves[key] or {}
                run.halves[key][part] = Now()
                local both = true
                for n = 1, #boss.parts do both = both and run.halves[key][n] ~= nil end
                if both then run.kills[key] = { at = Now() } end
            elseif not run.kills[key] then
                -- One event for a group (The Lost Dwarves) names the group, not
                -- each boss, so the name is kept only for a single boss.
                run.kills[key] = { at = Now(), name = #indexes == 1 and encounterName or nil }
            end
        end
    else
        for _, kill in ipairs(run.extra) do
            if kill.id == encounterID then return end
        end
        table.insert(run.extra, { id = encounterID, at = Now(), name = encounterName })
    end

    CheckComplete(run)
    ns.Fire("RUN_UPDATED")
end)

-- Rares ---------------------------------------------------------------------
-- A rare seen alive (on a nameplate, as your target or under your mouse) is
-- "spotted": the widget lights it up. The same sightings Portraits.lua uses.

-- Wing signs: mobs found in only one wing (by name, from the start). The
-- first one seen picks the wing, until a boss kill settles it. The game
-- gives English names on an English client; other clients wait for a kill.
local WING_SIGNS = {
    ["Stratholme: Living"] = { "Crimson " },
    ["Stratholme: Undead"] = { "Thuzadin ", "Bile Spewer", "Venom Belcher", "Black Guard " },
    ["Lower Blackrock Spire"] = { "Spirestone ", "Smolderthorn ", "Scarshield " },
    ["Upper Blackrock Spire"] = { "Blackhand ", "Rage Talon ", "Chromatic ", "Rookery " },
    ["Dire Maul: East"] = { "Whip Lasher", "Wildspawn ", "Warpwood ", "Phase Lasher", "Fel Lash" },
    ["Dire Maul: West"] = { "Petrified Treant", "Ironbark Protector", "Eldreth ", "Arcane Aberration",
        "Mana Remnant", "Residual Monstrosity" },
    ["Dire Maul: North"] = { "Gordok " },
}
-- A new run for another wing of the same dungeon, started now: its first
-- kill (a boss, or a mob found only there) has just happened.
function ns.NewWingRun(run, dataID)
    local fresh = NewRun(run.instanceID, run.name)
    fresh.wing, fresh.wingBy, fresh.startedAt = dataID, "kill", Now()
    ns.charDB.run = fresh
    ns.Fire("RUN_UPDATED")
    return fresh
end

-- The wing a mob's name belongs to, if it's found in only one.
local function SignOf(run, name)
    for _, dataID in ipairs(ns.WINGS[run.instanceID] or {}) do
        for _, sign in ipairs(WING_SIGNS[ns.INSTANCES[dataID].name] or {}) do
            if name:sub(1, #sign) == sign then return dataID end
        end
    end
end
ns.WingSignOf = SignOf

local function SignWing(run, name)
    if run.wingBy == "kill" then return end
    for _, dataID in ipairs(ns.WINGS[run.instanceID] or {}) do
        for _, sign in ipairs(WING_SIGNS[ns.INSTANCES[dataID].name] or {}) do
            if name:sub(1, #sign) == sign then
                if run.wing ~= dataID then
                    run.wing, run.wingBy = dataID, "sign"
                    ns.Fire("RUN_UPDATED")
                end
                return
            end
        end
    end
end

local function Spot(unit)
    local run = ns.CurrentRun()
    if not run or not Plain(UnitExists(unit)) or Plain(UnitIsPlayer(unit)) then return end
    local name = Plain(UnitName(unit))
    if not name then return end
    if ns.WINGS[run.instanceID] then SignWing(run, name) end
    local data = ns.InstanceData(run)
    if not data then return end
    if Plain(UnitIsDead(unit)) then
        KilledByName(run, name) -- a boss's corpse: it died
        return
    end
    local dataID = ns.DataID(run)
    for index, boss in ipairs(data.bosses) do
        if boss.rare and boss.name == name then
            local key = ns.KillKey(dataID, index)
            run.spotted = run.spotted or {}
            if not run.spotted[key] and not run.kills[key] then
                run.spotted[key] = Now()
                ns.Fire("RARE_SPOTTED", key)
                ns.Fire("RUN_UPDATED")
            end
            return
        end
    end
end
ns.On("PLAYER_TARGET_CHANGED", function() Spot("target") end)
ns.On("UPDATE_MOUSEOVER_UNIT", function() Spot("mouseover") end)
ns.On("NAME_PLATE_UNIT_ADDED", function(unit) Spot(Plain(unit) or "") end)

-- Coin ---------------------------------------------------------------------
-- Money counts as loot when it arrives with the loot window open, or next to
-- a coin chat line ("You loot …", "Your share of the loot is …"). Money from
-- vendors, mail, trades and quest rewards has neither, so it isn't counted.

local lastMoney, lootOpen, lastCoinLine, pendingCoin = nil, false, 0, nil

local function ReadMoney()
    local ok, money = pcall(GetMoney)
    money = ok and Plain(money)
    return type(money) == "number" and money or nil
end

local function AddCoin(amount)
    local run = ns.CurrentRun()
    if not run then return end
    run.money = run.money + amount
    ns.Fire("RUN_UPDATED")
end

ns.On("PLAYER_ENTERING_WORLD", function() lastMoney = ReadMoney() end)
ns.On("LOOT_OPENED", function() lootOpen = true end)

-- Drops: what a killed boss dropped, from the loot window on its corpse and
-- the group's loot rolls. An item counts for a boss when it's in that boss's
-- loot table, so trash loot and other bosses' items don't mix in.
-- run.drops[kill key] = { item IDs }.
local function NoteDrop(itemID)
    local run = ns.CurrentRun()
    local data, dataID = ns.InstanceData(run), ns.DataID(run)
    if not data or not itemID then return end
    for index in ipairs(data.bosses) do
        local key = ns.KillKey(dataID, index)
        if run.kills[key] then
            for _, id in ipairs(ns.GetLoot(dataID, index) or {}) do
                if id == itemID then
                    run.drops = run.drops or {}
                    local list = run.drops[key] or {}
                    for _, seen in ipairs(list) do if seen == itemID then return end end
                    table.insert(list, itemID)
                    run.drops[key] = list
                    ns.Fire("RUN_UPDATED")
                    return
                end
            end
        end
    end
end
local function ItemIDOf(link)
    link = Plain(link)
    return type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
end
ns.On("LOOT_READY", function()
    if not GetNumLootItems or not GetLootSlotLink then return end
    for slot = 1, (Plain(GetNumLootItems()) or 0) do NoteDrop(ItemIDOf(GetLootSlotLink(slot))) end
end)
ns.On("START_LOOT_ROLL", function(rollID)
    if GetLootRollItemLink then NoteDrop(ItemIDOf(GetLootRollItemLink(Plain(rollID)))) end
end)
ns.On("LOOT_CLOSED", function() lootOpen = false end)

ns.On("PLAYER_MONEY", function()
    local money = ReadMoney()
    if not money then return end
    local delta = lastMoney and (money - lastMoney) or 0
    lastMoney = money
    if delta <= 0 then return end

    if lootOpen or GetTime() - lastCoinLine <= MONEY_WINDOW then
        AddCoin(delta)
    else
        pendingCoin = { amount = delta, at = GetTime() }
    end
end)

ns.On("CHAT_MSG_MONEY", function()
    lastCoinLine = GetTime()
    if pendingCoin and GetTime() - pendingCoin.at <= MONEY_WINDOW then
        AddCoin(pendingCoin.amount)
    end
    pendingCoin = nil
end)

-- Items --------------------------------------------------------------------
-- Only the player's own loot lines count. The patterns come from the game's
-- own strings, so they match in every client language.

function ns.FormatToPattern(format)
    local pattern = format:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
    pattern = pattern
        :gsub("%%%%%d%%%$s", "(.+)")
        :gsub("%%%%%d%%%$d", "(%%d+)")
        :gsub("%%%%s", "(.+)")
        :gsub("%%%%d", "(%%d+)")
    return "^" .. pattern .. "$"
end

local LOOT_PATTERNS -- built on first use; multiple-item lines first
local function LootPatterns()
    if not LOOT_PATTERNS then
        LOOT_PATTERNS = {}
        if LOOT_ITEM_SELF_MULTIPLE then table.insert(LOOT_PATTERNS, ns.FormatToPattern(LOOT_ITEM_SELF_MULTIPLE)) end
        if LOOT_ITEM_SELF then table.insert(LOOT_PATTERNS, ns.FormatToPattern(LOOT_ITEM_SELF)) end
    end
    return LOOT_PATTERNS
end

local function AddItemValue(run, itemID, count)
    local sellPrice = select(11, GetItemInfo(itemID))
    if sellPrice then
        run.itemValue = run.itemValue + sellPrice * count
        ns.Fire("RUN_UPDATED")
    elseif Item and Item.CreateFromItemID then
        -- Not in the client cache yet: count it once the game has loaded it.
        Item:CreateFromItemID(itemID):ContinueOnItemLoad(function()
            local price = select(11, GetItemInfo(itemID))
            if price then
                run.itemValue = run.itemValue + price * count
                ns.Fire("RUN_UPDATED")
            end
        end)
    end
end

ns.On("CHAT_MSG_LOOT", function(text)
    text = Plain(text)
    local run = ns.CurrentRun()
    if not text or not run then return end

    for _, pattern in ipairs(LootPatterns()) do
        local link, count = text:match(pattern)
        if link then
            local itemID = tonumber(link:match("item:(%d+)"))
            if not itemID then return end
            count = tonumber(count) or 1 -- the whole stack's worth counts
            AddItemValue(run, itemID, count)
            return
        end
    end
end)
