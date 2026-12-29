-- The current run: which instance, when it started, which bosses died, and
-- what the player looted. Saved per character, so a /reload or a ghost run
-- back from the graveyard keeps it.
--
-- Everything here comes from events and APIs Blizzard gives addons on
-- purpose: ENCOUNTER_END for kills, PLAYER_MONEY and the loot chat lines for
-- loot. WoW Forever closes the combat log to addons, so Lewt never reads it.
local _, ns = ...

local L = ns.L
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
        enteredAt = Now(), -- when you first came in (a run you joined started before it)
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
    -- Picking something that isn't a dungeon (the wishlist, PvP, Reals)
    -- keeps the sample widget on the dungeon it showed.
    local keep = on and ns.preview and ns.previewRun and not (instanceID and ns.INSTANCES[instanceID])
    ns.preview = on
    if not keep then
        ns.previewRun = nil
        if on and not (ns.inside and ns.charDB.run) then
            local id = instanceID and ns.INSTANCES[instanceID] and instanceID or 36
            ns.previewRun = ns.FakeRun(id)
        end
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

-- Whether a boss with no loot listed has loot nobody knows yet, shown as
-- "Loot unknown" rather than "No loot listed": an instance Forever remade
-- (Onyxia's Lair before its loot came out), one whose loot is still filling
-- in (a new raid's boss), or a Forever instance with no loot listed at all.
function ns.LootPending(instanceID, instance, boss)
    if not instance then return false end
    if instance.lootPending or (boss and boss.lootPartial) then return true end
    if not instance.forever then return false end
    for index in ipairs(instance.bosses or {}) do
        if #(ns.GetLoot(instanceID, index) or {}) > 0 then return false end
    end
    return true
end

-- Item IDs for one boss (Data/Loot.lua).
-- A boss's loot as Lewt shows it: shirts left out (a cosmetic slot, never
-- worth listing). Worked out once per boss; the slot is known at once, even
-- for items the game hasn't sent yet.
local shownLoot = {}
-- Items each faction has its own copy of: the other faction's is left out.
local FACTION_ITEMS = {
    [18422] = "Horde", [18423] = "Alliance", -- Head of Onyxia
    [270866] = "Horde", [270865] = "Alliance", -- Titan Relic (Excavation Site): starts each side's own quest
}
local GetItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
function ns.GetLoot(instanceID, bossIndex)
    -- A PvP or Real class's kinds of items carry their items themselves.
    local entry = ns.Entry and type(instanceID) == "string" and ns.Entry(instanceID)
    if entry then return entry.bosses[bossIndex] and entry.bosses[bossIndex].loot end
    local instance = ns.LOOT and ns.LOOT[instanceID]
    local raw = instance and instance[bossIndex]
    if not raw then return nil end
    shownLoot[instanceID] = shownLoot[instanceID] or {}
    local list = shownLoot[instanceID][bossIndex]
    if not list then
        local ok, faction = pcall(UnitFactionGroup, "player")
        faction = ok and ns.Plain(faction) or nil
        list = {}
        for _, itemID in ipairs(raw) do
            local equipLoc = GetItemInfoInstant and select(4, GetItemInfoInstant(itemID))
            local other = faction and FACTION_ITEMS[itemID] and FACTION_ITEMS[itemID] ~= faction
            if equipLoc ~= "INVTYPE_BODY" and not other then table.insert(list, itemID) end
        end
        -- Kept once the faction is known (both heads show until then).
        if faction then shownLoot[instanceID][bossIndex] = list end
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

-- dataID, items: from the widget's ★ count, to open on that dungeon's boss.
function ns.OpenWishlist(dataID, items)
    ns.BuildBrowser()
    ns.Browser.OpenWishlist(dataID, items)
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
-- Entering combat inside starts the clock: yours, or a group member's near
-- you (the tank pulling while you drink), so everyone's run starts at the
-- same pull, Lewt or not. Near: close enough to see (about 100 yards), so
-- someone fighting outside the instance doesn't count.
ns.On("PLAYER_REGEN_DISABLED", function() StartClock(ns.CurrentRun()) end)
ns.On("UNIT_FLAGS", function(unit)
    local run = ns.CurrentRun()
    if not run or run.startedAt or type(unit) ~= "string" then return end
    if not (unit:match("^party%d$") or unit:match("^raid%d+$")) then return end
    if Plain(UnitAffectingCombat(unit)) and Plain(UnitIsVisible(unit)) then StartClock(run) end
end)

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

-- How many fresh instances this hour, the cap, and when one frees up: the
-- oldest that still counts against the cap drops out an hour after you went
-- in (at 4 of 5, what one more run leaves you waiting for). Nil with none.
function ns.InstancesThisHour()
    local entries = RecentEntries()
    local oldest = entries[math.max(1, #entries - CAP + 1)]
    return #entries, CAP, oldest and oldest + HOUR or nil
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
        -- Came in by a wing's own door: that wing, until a kill says otherwise.
        local door = ns.DoorWing and ns.DoorWing(instanceID)
        if door then ns.charDB.run.wing, ns.charDB.run.wingBy = door, "door" end
    end

    local cameIn = not ns.inside
    ns.inside = true
    ns.Fire("RUN_UPDATED")
    -- Coming in: ask the group's other Lewts what's happened here already.
    if cameIn and ns.AskGroup then ns.AskGroup(instanceID) end
end

ns.On("PLAYER_ENTERING_WORLD", UpdateLocation)
ns.On("ZONE_CHANGED_NEW_AREA", UpdateLocation)

-- Wings: the subzone you're in names your wing. The game gives subzone names
-- in your language, and each wing lists its subzones' area IDs, whose names
-- the game also gives; matching the two works in every language. A subzone
-- two wings share (Blackrock Spire's first hall) names neither. Rooms are
-- also known by their English names, where an area's name and the subzone
-- text don't agree.
local WING_ROOMS = {
    ["hordemar city"] = "Lower Blackrock Spire", ["mok'doom"] = "Lower Blackrock Spire",
    ["tazz'alaor"] = "Lower Blackrock Spire", ["skitterweb tunnels"] = "Lower Blackrock Spire",
    ["the storehouse"] = "Lower Blackrock Spire", ["halycon's lair"] = "Lower Blackrock Spire",
    ["chamber of battle"] = "Lower Blackrock Spire",
    ["dragonspire hall"] = "Upper Blackrock Spire", ["hall of binding"] = "Upper Blackrock Spire",
    ["the rookery"] = "Upper Blackrock Spire", ["blackrock stadium"] = "Upper Blackrock Spire",
    ["the furnace"] = "Upper Blackrock Spire", ["spire throne"] = "Upper Blackrock Spire",
    ["the beast's lair"] = "Upper Blackrock Spire",
    ["warpwood quarter"] = "Dire Maul: East", ["the hidden reach"] = "Dire Maul: East",
    ["the conservatory"] = "Dire Maul: East", ["the shrine of eldretharr"] = "Dire Maul: East",
    ["capital gardens"] = "Dire Maul: West", ["court of the highborne"] = "Dire Maul: West",
    ["prison of immol'thar"] = "Dire Maul: West", ["the athenaeum"] = "Dire Maul: West",
    ["gordok commons"] = "Dire Maul: North", ["the gordok commons"] = "Dire Maul: North",
    ["halls of destruction"] = "Dire Maul: North",
    ["king's square"] = "Stratholme: Living", ["market row"] = "Stratholme: Living",
    ["crusaders' square"] = "Stratholme: Living", ["festival lane"] = "Stratholme: Living",
    ["the scarlet bastion"] = "Stratholme: Living", ["the hall of lights"] = "Stratholme: Living",
    ["the hoard"] = "Stratholme: Living", ["the crimson throne"] = "Stratholme: Living",
    ["elders' square"] = "Stratholme: Undead", ["the gauntlet"] = "Stratholme: Undead",
    ["slaughter square"] = "Stratholme: Undead", ["the slaughter house"] = "Stratholme: Undead",
    ["chamber of atonement"] = "Scarlet Monastery: Graveyard", ["forlorn cloister"] = "Scarlet Monastery: Graveyard",
    ["honor's tomb"] = "Scarlet Monastery: Graveyard",
    ["huntsman's cloister"] = "Scarlet Monastery: Library", ["gallery of treasures"] = "Scarlet Monastery: Library",
    ["athenaeum"] = "Scarlet Monastery: Library",
    ["training grounds"] = "Scarlet Monastery: Armory", ["footman's armory"] = "Scarlet Monastery: Armory",
    ["crusader's armory"] = "Scarlet Monastery: Armory", ["hall of champions"] = "Scarlet Monastery: Armory",
    ["chapel gardens"] = "Scarlet Monastery: Cathedral", ["crusader's chapel"] = "Scarlet Monastery: Cathedral",
}

-- The door: where you were just before entering. Stratholme's and Dire
-- Maul's wings have doors of their own (Blackrock Spire's share one), so the
-- one you came through names your wing from the start. [map ID, x, y] of
-- each door on its zone's map; near one (and clearly nearer than the rest).
local DOORS = {
    [429] = { -- Dire Maul, in Feralas (1444)
        ["Dire Maul: East"] = { 1444, 0.648, 0.302 },  -- Warpwood Quarter's
        ["Dire Maul: North"] = { 1444, 0.624, 0.249 }, -- Gordok Commons'
        ["Dire Maul: West"] = { 1444, 0.603, 0.307 },  -- Capital Gardens'
    },
    [329] = {
        ["Stratholme: Living"] = { 1423, 0.277, 0.104 }, -- the main gate
        ["Stratholme: Undead"] = { 1423, 0.416, 0.171 }, -- the service entrance
    },
}
local DOOR_NEAR, DOOR_APART = 250, 100 -- yards
local outside -- { x, y, continent }: where you were last, outside an instance
local function Position()
    if not UnitPosition then return nil end
    local ok, x, y, _, continent = pcall(UnitPosition, "player")
    x, y, continent = ok and Plain(x), ok and Plain(y), ok and Plain(continent)
    if type(x) == "number" and type(y) == "number" and continent then return { x, y, continent } end
end
ns.On("PLAYER_LEAVING_WORLD", function()
    if not IsInInstance() then outside = Position() end
end)
local function DoorWing(instanceID)
    local doors = DOORS[instanceID]
    if not (doors and outside and C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
    local list = {}
    for wing, door in pairs(doors) do
        local ok, continent, pos = pcall(C_Map.GetWorldPosFromMapPos, door[1], CreateVector2D(door[2], door[3]))
        if ok and pos and continent == outside[3] then
            local wx, wy = pos.x, pos.y
            if wx and wy then
                table.insert(list, { wing = wing, d = math.sqrt((wx - outside[1]) ^ 2 + (wy - outside[2]) ^ 2) })
            end
        end
    end
    table.sort(list, function(a, b) return a.d < b.d end)
    local best, other = list[1], list[2]
    if not best or best.d > DOOR_NEAR or (other and other.d < best.d + DOOR_APART) then return nil end
    for _, dataID in ipairs(ns.WINGS[instanceID] or {}) do
        if ns.INSTANCES[dataID].name == best.wing then return dataID end
    end
end
ns.DoorWing = DoorWing -- (for the tests)
ns.SetOutside = function(pos) outside = pos end -- (for the tests)
local function WingOfSubzone(wings, subzone)
    local found
    for _, dataID in ipairs(wings) do
        if WING_ROOMS[subzone:lower()] == ns.INSTANCES[dataID].name then return dataID end
        for _, areaID in ipairs(ns.INSTANCES[dataID].areas or {}) do
            local ok, areaName = pcall(C_Map.GetAreaInfo, areaID)
            if ok and areaName == subzone then
                if found and found ~= dataID then return nil end -- shared: neither
                found = dataID
            end
        end
    end
    return found
end
function ns.WingOfSubzone(instanceID, subzone) -- (for the tests)
    return ns.WINGS[instanceID] and WingOfSubzone(ns.WINGS[instanceID], subzone)
end

local function UpdateWing()
    local run = ns.CurrentRun()
    local wings = run and ns.WINGS[run.instanceID]
    if not wings then return end
    local subzone = Plain(GetSubZoneText())
    if not subzone or subzone == "" then return end
    local dataID = WingOfSubzone(wings, subzone)
    if dataID and run.wing ~= dataID and run.wingBy ~= "kill" then
        run.wing = dataID
        ns.Fire("RUN_UPDATED")
    end
end
ns.On("PLAYER_ENTERING_WORLD", UpdateWing)
ns.On("ZONE_CHANGED", UpdateWing)
ns.On("ZONE_CHANGED_INDOORS", UpdateWing)

-- Resets. "<instance> has been reset." Entering again after that is a new
-- run, even within the resume window. Only whoever reset (the group
-- leader) gets that line, so their Lewt tells the group's other Lewts
-- with a hidden addon message: their next entry is a new run too. Nothing
-- shows in chat; the widget starting over says it.
local PREFIX = "Lewt"
if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
    C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
end

-- The run you're out of, if it's in that instance, starts over next time.
local function Reset(instanceName)
    local run = ns.charDB.run
    if run and not ns.inside and instanceName and run.name == instanceName then run.stale = true end
end

local function GroupChannel()
    if IsInRaid and IsInRaid() then return "RAID" end
    if IsInGroup and LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
    if IsInGroup and IsInGroup() then return "PARTY" end
end

local RESET_PATTERN, STILL_INSIDE_PATTERN
ns.On("CHAT_MSG_SYSTEM", function(text)
    text = Plain(text)
    if not text or not INSTANCE_RESET_SUCCESS then return end
    RESET_PATTERN = RESET_PATTERN or ns.FormatToPattern(INSTANCE_RESET_SUCCESS)
    local name = text:match(RESET_PATTERN)
    -- "Players still inside": in a party it still resets for everyone
    -- outside (and whoever leaves after).
    if not name and INSTANCE_RESET_FAILED and not (IsInRaid and IsInRaid()) then
        STILL_INSIDE_PATTERN = STILL_INSIDE_PATTERN or ns.FormatToPattern(INSTANCE_RESET_FAILED)
        name = text:match(STILL_INSIDE_PATTERN)
    end
    if not name then return end
    Reset(name)
    local channel = GroupChannel()
    if channel and C_ChatInfo and C_ChatInfo.SendAddonMessage then
        pcall(C_ChatInfo.SendAddonMessage, PREFIX, "reset:" .. name, channel)
    end
end)

-- Another Lewt in the group reset an instance.
ns.On("CHAT_MSG_ADDON", function(prefix, message, _, sender)
    if Plain(prefix) ~= PREFIX then return end
    message, sender = Plain(message), Plain(sender)
    if not (message and sender) then return end
    local me = UnitName("player")
    if (Ambiguate and Ambiguate(sender, "none") or sender:match("^[^-]+")) == me then return end
    Reset(message:match("^reset:(.+)$"))
end)

-- Boss kills ---------------------------------------------------------------

-- A boss with a kill event: the game reports its death for sure.
function ns.IsTracked(boss)
    return boss.encounters ~= nil and #boss.encounters > 0
end

-- Entries that aren't one creature you kill: a chest, a group of minibosses,
-- a raid's trash. And the horse in Shadowfang Keep's stables: no boss, so its
-- loot is in the browser only.
local NOT_A_FIGHT = {
    ["Fel Steed / Shadow Charger"] = true,
    ["Trash"] = true,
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

-- The names a death can come under: "A / B" and
-- "Izha'Rel and Tor'Rel" are either; a fight named for no creature dies as
-- the one the data names (Time-Lost Battalion: Vaelorian).
local function DeathNames(boss)
    local names = {}
    for name in (boss.name:gsub(" and ", " / ") .. " / "):gmatch("(.-) / ") do names[#names + 1] = name end
    for _, name in ipairs(boss.diesAs or {}) do names[#names + 1] = name end
    return names
end

local CheckComplete -- below

-- One half of a pair (Dreamscythe & Weaver) dead: the pair is, once both are.
local function KillHalf(run, key, boss, part)
    run.halves = run.halves or {}
    run.halves[key] = run.halves[key] or {}
    run.halves[key][part] = run.halves[key][part] or Now()
    local both = true
    for n = 1, #boss.parts do both = both and run.halves[key][n] ~= nil end
    if both and not run.kills[key] then run.kills[key] = { at = Now() } end
end

-- A pair's halves by name, in its order: "Dreamscythe & Weaver".
local function HalfNames(boss)
    local names = {}
    for name in (boss.name .. " & "):gmatch("(.-) & ") do names[#names + 1] = name end
    return names
end

-- A boss of the current run dying by name (no kill event for it): ticked off.
-- A pair's half too: Forever sends no kill event for some (Sunken Temple's
-- dragons), so its death line or corpse counts. Should the event come after
-- all, it confirms the half instead of starting a new run.
local function KilledByName(run, name)
    local data, dataID = ns.InstanceData(run), ns.DataID(run)
    if not data or not name then return end
    for index, boss in ipairs(data.bosses) do
        if boss.parts then
            for part, halfName in ipairs(HalfNames(boss)) do
                local key = ns.KillKey(dataID, index)
                local halves = run.halves and run.halves[key]
                if halfName == name and boss.parts[part] and not (halves and halves[part]) then
                    if not run.startedAt then run.startedAt = Now() end
                    KillHalf(run, key, boss, part)
                    run.namedHalves = run.namedHalves or {}
                    run.namedHalves[key] = run.namedHalves[key] or {}
                    run.namedHalves[key][part] = true
                    ns.Fire("RUN_UPDATED")
                    CheckComplete(run)
                    return
                end
            end
        end
        if not ns.IsTracked(boss) and not NOT_A_FIGHT[boss.name] then
            for _, deathName in ipairs(DeathNames(boss)) do
                if deathName == name then
                    local key = ns.KillKey(dataID, index)
                    if not run.kills[key] then
                        if not run.startedAt then run.startedAt = Now() end
                        -- named: a kill event that comes after confirms it, not a reset
                        run.kills[key] = { at = Now(), named = true }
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
function CheckComplete(run)
    local data, dataID = ns.InstanceData(run), ns.DataID(run)
    if not data or run.completedAt then return end
    for index, boss in ipairs(data.bosses) do
        if ns.IsNeeded(boss) and not run.kills[ns.KillKey(dataID, index)] then return end
    end
    run.completedAt = Now()
    -- The fastest clear of this dungeon (or wing) so far.
    local took = ns.RunElapsed(run)
    -- A run you joined partway isn't your clear, nor one with bosses killed
    -- before it (the raid lockout's): no best time from it.
    local earlier = false
    for _, kill in pairs(run.kills) do earlier = earlier or kill.saved == true end
    if run.startedAt and took > 0 and not run.joined and not earlier then
        local best = ns.db.best[dataID]
        if not best or took < best then ns.db.best[dataID] = took end
        -- Faster than the best so far (not a first clear): Lewt's notice.
        if best and took < best and ns.ShowNotice then
            local c = ns.ACCENT -- Lewt's bronze
            local text = ns.FormatDuration(took) -- under "New best"
            local function Byte(v) return math.floor(v * 255 + 0.5) end
            ns.ShowNotice(c and ("|cff%02x%02x%02x%s|r"):format(Byte(c[1]), Byte(c[2]), Byte(c[3]), text) or text, L.NEW_BEST)
        end
    end
end

-- A kill event the data has no ID for yet (a raid newer than the client's
-- files: The Barrow Deeps): the boss of this run's instance it names, if
-- one without a kill event of its own has that name. "Khalith" finds
-- "Khalith the Dreadspinner", and the other way round.
local function Folded(name)
    return (name:lower():gsub("^the ", ""))
end
local function SameBoss(a, b)
    a, b = Folded(a), Folded(b)
    if #a > #b then a, b = b, a end
    return a == b or (#a >= 4 and b:sub(1, #a + 1) == a .. " ")
end
local function HitByName(run, encounterName)
    local data, dataID = ns.InstanceData(run), ns.DataID(run)
    if not data or not encounterName then return end
    for index, boss in ipairs(data.bosses) do
        if not ns.IsTracked(boss) and not boss.parts then
            local names = DeathNames(boss)
            table.insert(names, 1, boss.name)
            for _, name in ipairs(names) do
                if SameBoss(name, encounterName) then return { dataID, { index } } end
            end
        end
    end
end

-- A logged kill's boss in this run's instance by its event ID, now that the
-- data knows it (Hyjal Summit's, added after the raid opened).
local function HitByID(run, encounterID)
    local hit = encounterID and ns.ENCOUNTER_INDEX[encounterID]
    local data = hit and ns.INSTANCES[hit[1]]
    if data and (data.parent or hit[1]) == run.instanceID then return hit end
end

-- Extras a run logged before Lewt knew them (by ID or by name): onto their
-- bosses.
local function AdoptExtras(run)
    if not run or not run.extra or #run.extra == 0 then return end
    local kept = {}
    for _, kill in ipairs(run.extra) do
        local hit = HitByID(run, kill.id) or HitByName(run, kill.name)
        local key = hit and ns.KillKey(hit[1], hit[2][1])
        if key then
            run.kills[key] = run.kills[key] or { at = kill.at, name = kill.name }
        else
            table.insert(kept, kill)
        end
    end
    if #kept < #run.extra then
        run.extra = kept
        CheckComplete(run)
    end
end
ns.On("PLAYER_ENTERING_WORLD", function() AdoptExtras(ns.charDB and ns.charDB.run) end)

ns.On("ENCOUNTER_END", function(encounterID, encounterName, _, _, success)
    encounterID, encounterName, success = Plain(encounterID), Plain(encounterName), Plain(success)
    local run = ns.CurrentRun()
    if not run or success ~= 1 or not encounterID then return end
    -- Not a boss on Forever (an event left over from another version)
    if ns.IGNORED_ENCOUNTERS and ns.IGNORED_ENCOUNTERS[encounterID] then return end

    -- An ID the data knows for another instance than this one, or none: the
    -- boss it names here, if any.
    local hit = ns.ENCOUNTER_INDEX[encounterID]
    local known = hit and ns.INSTANCES[hit[1]]
    if not (known and (known.parent or hit[1]) == run.instanceID) then
        hit = HitByName(run, encounterName) or hit
    end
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
            if part ~= nil and hitData.bosses[index].parts then
                -- A pair's half: again only if its event already came (not
                -- just its death by name).
                local named = run.namedHalves and run.namedHalves[key]
                if halves and halves[part] ~= nil then
                    if named and named[part] then named[part] = nil else again = true end
                end
            else
                -- Ticked from its corpse or death line first: this event
                -- confirms it.
                local kill = run.kills[key]
                if kill and kill.saved then
                    -- Ticked from the raid lockout a moment ago: this kill,
                    -- with its time (set below).
                    run.kills[key] = nil
                elseif kill and kill.named then
                    kill.named = nil
                else
                    again = again or kill ~= nil
                end
            end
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
    if hitData and hitData.parent and run.wing and run.wing ~= hit[1]
        and (run.wingBy == "kill" or next(run.kills) or run.completedAt) then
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
            if part and boss.parts then
                KillHalf(run, key, boss, part) -- a pair: dead once both halves are
            elseif not run.kills[key] then
                -- One event for a group (The Lost Dwarves) names the group, not
                -- each boss, so the name is kept only for a single boss.
                run.kills[key] = { at = Now(), name = #indexes == 1 and encounterName or nil }
            end
            -- The game's name for the fight, as the raid lockout gives it:
            -- remembered for this boss (below).
            if #indexes == 1 and encounterName and hitData.raid then
                ns.db.lockNames = ns.db.lockNames or {}
                ns.db.lockNames[hit[1]] = ns.db.lockNames[hit[1]] or {}
                ns.db.lockNames[hit[1]][Folded(encounterName)] = boss.name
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

-- Raid lockouts --------------------------------------------------------------
-- A raid you're saved to: the game keeps which of its bosses your raid has
-- killed until the reset (Raid Info, and the "x of y bosses" dialog on the
-- way in). Back days later, or after another instance in between, Lewt starts
-- a new run: the bosses the lockout has dead are ticked off in it, with no
-- time ("killed earlier"). A raid you join partway counts the same way.
-- The lockout gives names, no IDs: matched to our bosses by the name each
-- kill gave before (lockNames), or by name ("Bandalar, Summit Guardian" is
-- Bandalar).

-- [instance ID] = { names of the bosses dead, as the game gives them }
local lockouts = {}

local function ReadLockouts()
    if not (GetNumSavedInstances and GetSavedInstanceInfo and GetSavedInstanceEncounterInfo) then return end
    lockouts = {}
    for i = 1, (Plain(GetNumSavedInstances()) or 0) do
        local _, _, _, _, locked, _, _, _, _, _, numBosses, _, _, instanceID = GetSavedInstanceInfo(i)
        locked, numBosses, instanceID = Plain(locked), Plain(numBosses), Plain(instanceID)
        if locked and instanceID then
            local dead = {}
            for j = 1, (numBosses or 0) do
                local name, _, killed = GetSavedInstanceEncounterInfo(i, j)
                name, killed = Plain(name), Plain(killed)
                if name and killed then table.insert(dead, name) end
            end
            lockouts[instanceID] = dead
        end
    end
end

local function LockName(a, b)
    a, b = Folded(a), Folded(b)
    if #a > #b then a, b = b, a end
    local after = b:sub(#a + 1, #a + 1)
    return a == b or (#a >= 4 and b:sub(1, #a) == a and (after == " " or after == ","))
end

-- The boss a lockout name is, in this run's instance: its index or nil.
local function LockedBoss(data, dataID, name)
    local learned = ns.db.lockNames and ns.db.lockNames[dataID]
    learned = learned and learned[Folded(name)]
    for index, boss in ipairs(data.bosses) do
        if ns.IsTracked(boss) and not boss.parts then
            if learned then
                if boss.name == learned then return index end
            elseif LockName(boss.name, name) then
                return index
            end
        end
    end
end

-- The run's bosses the lockout has dead, ticked off.
local function ApplyLockout(run)
    local data, dataID = ns.InstanceData(run), ns.DataID(run)
    local dead = run and data and data.raid and lockouts[run.instanceID]
    if not dead then return end
    local changed = false
    for _, name in ipairs(dead) do
        local index = LockedBoss(data, dataID, name)
        local key = index and ns.KillKey(dataID, index)
        if key and not run.kills[key] then
            run.kills[key] = { saved = true, name = name }
            changed = true
        end
    end
    if changed then
        CheckComplete(run)
        ns.Fire("RUN_UPDATED")
    end
end
ns.ApplyLockout = ApplyLockout -- for the tests

ns.On("UPDATE_INSTANCE_INFO", function()
    ReadLockouts()
    ApplyLockout(ns.CurrentRun())
end)
-- Ask on the way in (the answer comes as UPDATE_INSTANCE_INFO), and at login
-- for a /reload inside.
ns.On("PLAYER_ENTERING_WORLD", function()
    if RequestRaidInfo then RequestRaidInfo() end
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
    -- (Scarshield mobs guard both wings' way in: not a sign.)
    ["Lower Blackrock Spire"] = { "Spirestone ", "Smolderthorn ", "Firebrand ", "Bloodaxe ", "Spire Spider" },
    ["Upper Blackrock Spire"] = { "Blackhand ", "Rage Talon ", "Chromatic ", "Rookery " },
    ["Dire Maul: East"] = { "Whip Lasher", "Wildspawn ", "Warpwood ", "Phase Lasher", "Fel Lash" },
    ["Dire Maul: West"] = { "Petrified Treant", "Ironbark Protector", "Eldreth ", "Arcane Aberration",
        "Mana Remnant", "Residual Monstrosity" },
    ["Dire Maul: North"] = { "Gordok " },
    -- Scarlet Monastery: each wing's own Scarlets (Myrmidons, Defenders,
    -- Chaplains and Monks guard more than one: not signs). Its four doors sit
    -- in one hall, a few yards apart, so the door can't tell them.
    ["Scarlet Monastery: Graveyard"] = { "Scarlet Sentry", "Scarlet Scryer", "Scarlet Torturer",
        "Unfettered Spirit", "Anguished Dead", "Haunting Phantasm" },
    ["Scarlet Monastery: Library"] = { "Scarlet Gallant", "Scarlet Beastmaster", "Scarlet Diviner",
        "Scarlet Adept", "Scarlet Tracking Hound" },
    ["Scarlet Monastery: Armory"] = { "Scarlet Soldier", "Scarlet Evoker", "Scarlet Guardsman",
        "Scarlet Protector", "Scarlet Conjuror" },
    ["Scarlet Monastery: Cathedral"] = { "Scarlet Sorcerer", "Scarlet Wizard", "Scarlet Centurion",
        "Scarlet Champion", "Scarlet Abbot" },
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
                    if run.wing and (next(run.kills) or run.completedAt) then
                        -- The other wing has kills (the group's, say): this
                        -- wing is a run of its own, its clock not started.
                        local fresh = ns.NewWingRun(run, dataID)
                        fresh.wingBy, fresh.startedAt = "sign", nil
                    else
                        run.wing, run.wingBy = dataID, "sign"
                    end
                    ns.Fire("RUN_UPDATED")
                end
                return
            end
        end
    end
end

-- again: a second look at a mob seen earlier. It never moves you from a wing
-- already known (you may have walked on since).
local function Spot(unit, again)
    local run = ns.CurrentRun()
    if not run or not Plain(UnitExists(unit)) or Plain(UnitIsPlayer(unit)) then return end
    local name = Plain(UnitName(unit))
    if not name then return end
    if ns.WINGS[run.instanceID] and not (again and run.wing) then SignWing(run, name) end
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
-- One look isn't always enough: a mob the game first meets this session is
-- "Unknown" until its name arrives, names can be withheld in a fight, and
-- the wing may not be known yet. So the nameplates up are looked at again
-- when a name arrives, when a fight ends and when the run's wing settles.
local plates = {} -- [unit] = true, the nameplates up now
ns.On("NAME_PLATE_UNIT_ADDED", function(unit)
    unit = Plain(unit)
    if not unit then return end
    plates[unit] = true
    Spot(unit)
end)
ns.On("UNIT_NAME_UPDATE", function(unit)
    unit = Plain(unit)
    if unit and (plates[unit] or unit == "target") then Spot(unit) end
end)
local looking = false -- a sighting can settle the wing, which looks again
local function LookAgain()
    if looking then return end
    looking = true
    for unit in pairs(plates) do
        if not Plain(UnitIsDead(unit)) then Spot(unit, true) end
    end
    looking = false
end
ns.On("PLAYER_REGEN_ENABLED", LookAgain)
local lookedRun, lookedID
ns.Listen("RUN_UPDATED", function()
    local run = ns.CurrentRun()
    local dataID = ns.DataID(run)
    if run == lookedRun and dataID == lookedID then return end
    lookedRun, lookedID = run, dataID
    if dataID then LookAgain() end
end)
-- A death you see, for bosses with no kill event (Goraluk): at 60 no death
-- line comes, so catch the corpse as it falls. A mob's nameplate goes as it
-- dies, and your target's health hits zero.
ns.On("NAME_PLATE_UNIT_REMOVED", function(unit)
    unit = Plain(unit)
    if not unit then return end
    plates[unit] = nil
    if Plain(UnitIsDead(unit)) then Spot(unit) end
end)
ns.On("UNIT_HEALTH", function(unit)
    if Plain(unit) == "target" and Plain(UnitIsDead("target")) then Spot("target") end
end)

-- The group's run ------------------------------------------------------------
-- Coming into an instance, Lewt asks the group's other Lewts (hidden addon
-- messages, nothing in chat) what's happened here: when the run started and
-- who's dead. Joining a run halfway, your widget ticks the bosses killed
-- before you came and times the run from its first pull; coming back after
-- a death, it catches up on kills made while you were out. A run you joined
-- partway never sets a best time. Without another Lewt in the group,
-- nothing changes.
--
--   ask:<instance ID>                         who's here, what's done?
--   run:<instance ID>:<wing or 0>:<started>    the answer, to the one asking,
--   kill:<instance ID>:<time>:<kill key>       then one line per kill
-- Times are the realm's server time, the same for everyone in the group.
local function Send(message, channel, target)
    if not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return end
    pcall(C_ChatInfo.SendAddonMessage, PREFIX, message, channel, target)
end

function ns.AskGroup(instanceID)
    local channel = GroupChannel()
    if channel and instanceID then Send("ask:" .. instanceID, channel) end
end

local JOIN_GRACE = 15 -- seconds: a run started this soon before you came in is still yours
-- Older news than a long run is a run from before a reset: left out.
local MAX_AGE = 3 * 60 * 60
local function Recent(time)
    if time and time > 0 and Now() - time <= MAX_AGE then return time end
end

local function Merge(run, wing, startedAt, key, at)
    local changed = false
    if wing and not run.wing and ns.INSTANCES[wing] then
        run.wing, run.wingBy, changed = wing, "group", true
    end
    if startedAt and (not run.startedAt or startedAt < run.startedAt) then
        run.startedAt, changed = startedAt, true
        if run.enteredAt and startedAt < run.enteredAt - JOIN_GRACE then run.joined = true end
    end
    -- A kill in another wing than this run's isn't this run's.
    local keyWing = key and tonumber(key:match("^(%d+):"))
    if key and run.wing and keyWing and keyWing ~= run.wing and ns.INSTANCES[keyWing]
        and ns.INSTANCES[keyWing].parent then
        key = nil
    end
    if key and at and not run.kills[key] then
        run.kills[key], changed = { at = at }, true
        if run.enteredAt and at < run.enteredAt then run.joined = true end
    end
    if changed then
        CheckComplete(run)
        ns.Fire("RUN_UPDATED")
    end
end

ns.On("CHAT_MSG_ADDON", function(prefix, message, _, sender)
    if Plain(prefix) ~= PREFIX then return end
    message, sender = Plain(message), Plain(sender)
    if not (message and sender) then return end
    local me = UnitName("player")
    if (Ambiguate and Ambiguate(sender, "none") or sender:match("^[^-]+")) == me then return end
    local run = ns.CurrentRun()
    if not run then return end

    -- Someone came in: tell them, if it's this instance and there's news.
    local asked = tonumber(message:match("^ask:(%d+)$"))
    if asked then
        if asked ~= run.instanceID or not (run.startedAt or next(run.kills)) then return end
        -- A finished run is most likely an earlier copy's (several runs in a
        -- row: a new run starts only at the next kill), or the other wing's:
        -- nothing to tell someone coming in.
        if run.completedAt then return end
        Send(("run:%d:%s:%d"):format(run.instanceID, run.wing or 0, run.startedAt or 0), "WHISPER", sender)
        for key, kill in pairs(run.kills) do
            Send(("kill:%d:%d:%s"):format(run.instanceID, kill.at or 0, key), "WHISPER", sender)
        end
        return
    end

    local id, wing, started = message:match("^run:(%d+):([^:]+):(%d+)$")
    if id and tonumber(id) == run.instanceID then
        started = tonumber(started)
        wing = tonumber(wing)
        Merge(run, wing ~= 0 and wing or nil, Recent(tonumber(started)))
        return
    end
    local killID, at, key = message:match("^kill:(%d+):(%d+):(.+)$")
    if killID and tonumber(killID) == run.instanceID then
        at = Recent(tonumber(at))
        if at then Merge(run, nil, nil, key, at) end
    end
end)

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
    if ns.WishDropped then ns.WishDropped(itemID) end -- starred: say so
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
