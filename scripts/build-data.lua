-- Builds Lewt's data files from two sources:
--
--   1. The WoW Forever client's own tables, from wago.tools: DungeonEncounter
--      (boss-kill encounter IDs, per instance, in order) and Map (instance
--      names and types).
--   2. AtlasLoot Forever's loot tables (GPL-2.0): bosses, creature and
--      display IDs, level ranges, and item IDs.
--
-- Writes:
--   Data/Instances.lua               instances and bosses, loaded at login
--   Data/Loot.lua                    item IDs per boss
--   Data/Tokens.lua                  items that lead to more items (book
--                                    halves, quest items, tokens)
--
-- Run it through scripts/build-data.sh, which fetches the client tables.
-- Usage: lua scripts/build-data.lua <AtlasLoot AddOns dir> <DungeonEncounter.csv> <Map.csv> <build> [creaturecache.wdb ...]
--
-- Portraits for bosses AtlasLoot has no display ID for (Forever's new ones)
-- come from game creature caches (Cache/WDB/<locale>/creaturecache.wdb:
-- what Forever's server told that client about each creature it met), then
-- from scripts/portrait-overrides.lua.
--
-- AtlasLoot's files are Lua, so they run here, in a sandbox: an environment
-- with stubs for the WoW and AtlasLoot API they touch, and no io, os,
-- require or load. They can only fill in tables.

local addonsDir, encounterCsv, mapCsv, build, itemCsv = ...
local cachePaths = { select(6, ...) }
assert(addonsDir and encounterCsv and mapCsv, "usage: lua build-data.lua <AtlasLoot AddOns dir> <DungeonEncounter.csv> <Map.csv> <build> <ItemSparse.csv> [creature caches]")
build = build or "unknown"

-- CSV ------------------------------------------------------------------------

-- Parses the whole file at once: quoted fields can hold commas, quotes ("")
-- and line breaks.
local function ReadCsv(path)
    local file = assert(io.open(path, "r"), "can't open " .. path)
    local text = file:read("a"):gsub("\r\n", "\n")
    file:close()

    local records, record, field, quoted = {}, {}, {}, false
    local i, n = 1, #text
    while i <= n do
        local c = text:sub(i, i)
        if quoted then
            if c == '"' and text:sub(i + 1, i + 1) == '"' then
                table.insert(field, '"'); i = i + 1
            elseif c == '"' then
                quoted = false
            else
                table.insert(field, c)
            end
        elseif c == '"' then
            quoted = true
        elseif c == "," then
            table.insert(record, table.concat(field)); field = {}
        elseif c == "\n" then
            table.insert(record, table.concat(field)); field = {}
            table.insert(records, record); record = {}
        else
            table.insert(field, c)
        end
        i = i + 1
    end
    if #field > 0 or #record > 0 then
        table.insert(record, table.concat(field))
        table.insert(records, record)
    end

    local header, rows = records[1], {}
    for r = 2, #records do
        local row = {}
        for k, name in ipairs(header) do row[name] = records[r][k] end
        table.insert(rows, row)
    end
    return rows
end

-- Names are matched loosely: "The Hall of Thanes" = "Hall of Thanes".
local function Key(name)
    name = (name or ""):lower():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|t.-|t", ""):gsub("|T.-|t", "")
    name = name:gsub("^the ", ""):gsub("[^%w]", "")
    return name
end

-- Edit distance, for names that differ by a typo ("Geilhast" / "Gelihast").
local function Distance(a, b)
    local previous = {}
    for j = 0, #b do previous[j] = j end
    for i = 1, #a do
        local current = { [0] = i }
        for j = 1, #b do
            local cost = a:sub(i, i) == b:sub(j, j) and 0 or 1
            current[j] = math.min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + cost)
        end
        previous = current
    end
    return previous[#b]
end

-- Same boss? Exact key, one name containing the other, or a small typo.
local function SameName(a, b)
    a, b = Key(a), Key(b)
    if a == "" or b == "" then return false end
    if a == b then return true end
    if #a >= 6 and #b >= 6 and (a:find(b, 1, true) or b:find(a, 1, true)) then return true end
    return #a >= 6 and #b >= 6 and Distance(a, b) <= 2
end

-- Client tables ----------------------------------------------------------------

local maps = {}
for _, row in ipairs(ReadCsv(mapCsv)) do
    maps[tonumber(row.ID)] = { name = row.MapName_lang, instanceType = tonumber(row.InstanceType), size = tonumber(row.MaxPlayers) }
end
-- Raid sizes the client's Map table leaves at 0 (Forever's new raids), from
-- Blizzard's raid announcements. The browser lists raids 10, 20, then 40.
local RAID_SIZE = {
    [2981] = 20, -- Hyjal Summit
    [3052] = 10, -- The Barrow Deeps
}
for id, size in pairs(RAID_SIZE) do
    if maps[id] and (maps[id].size or 0) == 0 then maps[id].size = size end
end

local mapByName = {}
for id, map in pairs(maps) do
    if map.instanceType == 1 or map.instanceType == 2 then
        mapByName[Key(map.name)] = mapByName[Key(map.name)] or id
    end
end

-- AtlasLoot name -> the game's, where they differ and no prefix rule below
-- bridges them. Hyjal Summit (Forever, from 2026-12-09) is "Mount Hyjal" in
-- AtlasLoot, after the zone.
local MAP_ALIASES = {
    ["Mount Hyjal"] = "Hyjal Summit",
}

local function FindMapByName(...)
    for i = 1, select("#", ...) do
        local name = select(i, ...)
        local alias = MAP_ALIASES[name] and mapByName[Key(MAP_ALIASES[name])]
        if alias then return alias end
        local key = Key(name)
        if mapByName[key] then return mapByName[key] end
    end
    -- "Dire Maul East" -> "Dire Maul": the longest instance name the key starts with.
    local best, bestLength = nil, 0
    for i = 1, select("#", ...) do
        local key = Key(select(i, ...))
        for mapKey, id in pairs(mapByName) do
            if #mapKey >= 6 and #mapKey > bestLength and key:sub(1, #mapKey) == mapKey then
                best, bestLength = id, #mapKey
            end
        end
    end
    return best
end

-- Season of Discovery's raid versions of the 5-man dungeons (10-player
-- Blackfathom Deeps and Gnomeregan, 20-player Sunken Temple): Forever never
-- fires their events, so no boss leans on one (Ogom and Baron Aquanis had
-- only those, and never ticked off). Left off, and ignored at run time.
local SOD_DIFFICULTIES = { [198] = true, [215] = true }
local sodEncounters = {}

local encountersByMap = {}
for _, row in ipairs(ReadCsv(encounterCsv)) do
    local mapID = tonumber(row.MapID)
    if SOD_DIFFICULTIES[tonumber(row.DifficultyID)] then
        sodEncounters[tonumber(row.ID)] = true
    else
        encountersByMap[mapID] = encountersByMap[mapID] or {}
        table.insert(encountersByMap[mapID], {
            id = tonumber(row.ID),
            name = row.Name_lang,
            order = tonumber(row.OrderIndex) or 0,
        })
    end
end
-- Kill events the game fires that the client's tables don't list yet
-- (raids newer than the build wago.tools has), by our boss names. The game
-- names some differently ("Bandalar, Summit Guardian", "Sylvestris and
-- Stormwraith"), so name matching alone missed them. IDs from BigWigs
-- Forever's boss modules (v12.1.4, 2026-12-14). Once the client's tables
-- list an ID, its row is kept and only renamed to ours.
local KNOWN_ENCOUNTERS = {
    [2981] = { -- Hyjal Summit
        { 3337, "Bandalar" }, { 3344, "Ancient of Decay" }, { 3339, "Time-Lost Battalion" },
        { 3340, "Sylvestris Dusksong" }, { 3338, "Old Gloomlurker" }, { 3345, "Gharalis the Abyssal" },
        { 3346, "Kathris the Haunted" }, { 3341, "Anara Chillwind" }, -- "Priestess of the Eclipse"
        { 3342, "Elder Minderel" }, -- "The Restoration of Ala'ro"
        { 3343, "Tracker Stillwind" }, { 3347, "Council of Thorns" }, { 3348, "Nythus the Dreambound" },
        { 3349, "The Wild King" },
    },
    [3052] = { -- The Barrow Deeps
        { 3491, "Chillhowl" }, { 3489, "Khalith the Dreadspinner" }, { 3484, "Amethrax" },
        { 3486, "Elder Tangleclaw" }, { 3483, "Well of Sorrow" }, { 3487, "Del'lynar Songwood" },
        { 3485, "Ravus and Darlissa" }, { 3490, "Sonya Darkhallow" },
        -- 2026-12-16: the hidden ninth, behind Sonya (resurrect her after
        -- the kill); BigWigs_Forever 12.1.10's Umbrinoth module.
        { 3488, "Umbrinoth" },
    },
}
for mapID, list in pairs(KNOWN_ENCOUNTERS) do
    encountersByMap[mapID] = encountersByMap[mapID] or {}
    for order, known in ipairs(list) do
        local row
        for _, encounter in ipairs(encountersByMap[mapID]) do
            if encounter.id == known[1] then row = encounter end
        end
        if row then
            row.name = known[2]
        else
            table.insert(encountersByMap[mapID], { id = known[1], name = known[2], order = order })
        end
    end
end
for _, list in pairs(encountersByMap) do
    table.sort(list, function(a, b) return a.order < b.order or (a.order == b.order and a.id < b.id) end)
end

-- AtlasLoot sandbox --------------------------------------------------------------

-- A stand-in for any API the files touch that we don't care about: it can be
-- called, indexed and joined to strings, and always gives itself back.
local stub = setmetatable({}, {
    __call = function(self) return self end,
    __index = function(self) return self end,
    __concat = function(a, b)
        return (type(a) == "string" and a or "") .. (type(b) == "string" and b or "")
    end,
    __tostring = function() return "" end,
})

local collected = {} -- AtlasLoot module name -> its data table

local function NewDataObject()
    local object = {}
    local methods = {
        AddDifficulty = function(_, name) return "DIFF:" .. tostring(name) end,
        AddContentType = function(_, name) return tostring(name) end,
        AddItemTableType = function(_, name) return tostring(name) end,
        AddExtraItemTableType = function(_, name) return tostring(name) end,
    }
    return setmetatable(object, { __index = methods })
end

local AtlasLoot = {
    CLASSIC_VERSION_NUM = 1,
    Locales = setmetatable({}, { __index = function(_, key) return key end }),
    ReturnForGameVersion = function(classic) return classic end,
    GameVersion_EQ = function() return true end,
    GameVersion_GE = function() return true end,
    GameVersion_LT = function() return false end,
    -- Forever runs every Classic phase's content.
    Data = { ContentPhase = { GetActivePhase = function() return 6 end } },
    ItemDB = {
        Add = function(_, moduleName)
            collected[moduleName] = collected[moduleName] or NewDataObject()
            return collected[moduleName]
        end,
    },
}
setmetatable(AtlasLoot, { __index = stub })

local function Sandbox()
    local env = {
        AtlasLoot = AtlasLoot,
        string = string, table = table, math = math,
        pairs = pairs, ipairs = ipairs, next = next, select = select, type = type,
        tostring = tostring, tonumber = tonumber, unpack = table.unpack,
        setmetatable = setmetatable, getmetatable = getmetatable,
        format = string.format, strsplit = stub, wipe = stub,
        UnitFactionGroup = function() return "Alliance" end,
        FACTION_ALLIANCE = "Alliance", FACTION_HORDE = "Horde",
        C_Map = { GetAreaInfo = function(id) return "AREA:" .. tostring(id) end },
        C_Seasons = nil,
    }
    env.getfenv = function() return env end
    env._G = env
    return setmetatable(env, { __index = function(_, key)
        if key == "C_Seasons" then return nil end
        return stub
    end })
end

local function RunAtlasLootFile(moduleName, file)
    local path = addonsDir .. "/" .. moduleName .. "/" .. file
    local handle = io.open(path, "r")
    if not handle then return false end
    local source = handle:read("a")
    handle:close()
    local chunk = assert(load(source, "@" .. path, "t", Sandbox()))
    local ok, err = pcall(chunk, moduleName)
    if not ok then error(path .. ": " .. tostring(err)) end
    return true
end

local MODULE = "AtlasLootClassic_DungeonsAndRaids"
-- data.lua only. Forever's .toc also loads data-tbc.lua (Burning Crusade
-- instances Forever doesn't have) and drop rates. The module also ships
-- forever.lua, an old file of "loot will be updated" placeholders no .toc
-- loads; reading it after data.lua hid Forever's real loot.
assert(RunAtlasLootFile(MODULE, "data.lua"), "no " .. MODULE .. "/data.lua under " .. addonsDir)

-- Merge ----------------------------------------------------------------------------

local LOOT_DIFFICULTIES = { "DIFF:NORMAL", "DIFF:40RAID", "DIFF:20RAID" }

local function ItemIDs(boss)
    local list
    for _, diff in ipairs(LOOT_DIFFICULTIES) do
        if type(boss[diff]) == "table" then list = boss[diff]; break end
    end
    if not list then return {} end
    local ids, seen = {}, {}
    for _, entry in ipairs(list) do
        local id = type(entry) == "table" and entry[2]
        if type(id) == "number" and id > 0 and not seen[id] then
            seen[id] = true
            table.insert(ids, id)
        end
    end
    return ids
end

-- Bosses AtlasLoot marks rare that are regular bosses (each with its own
-- kill event).
-- Hidden, optional bosses: listed with a "Bonus boss" line, not as rares.
-- Kept here, since AtlasLoot's name for them changes ("Umbrinoth (Bonus Boss)"
-- in 1.7.2, plain "Umbrinoth" marked rare on 2026-12-22); any it still calls
-- "(Bonus Boss)" are added as its tables are read.
local BONUS = {
    ["Umbrinoth"] = true, -- The Barrow Deeps
}

local NOT_RARE = {
    ["Pyromancer Loregrain"] = true, -- Blackrock Depths
    ["Targorr the Dread"] = true, ["Hamhock"] = true, ["Bazil Thredd"] = true, -- Stormwind Stockade (Bruegal is the rare)
    ["Roogug"] = true, -- Razorfen Kraul: its first boss
}

-- AtlasLoot entries folded into one boss, named as the game's kill event
-- names it, so the event ticks it off and the browser lists it once with all
-- the loot. The merged boss takes its portrait from the overrides.
local MERGE = {
    -- Blackrock Depths: the Ring of Law sends one of six challengers; one event.
    ["Gorosh the Dervish"] = "Ring of Law", ["Grizzle"] = "Ring of Law",
    ["Eviscerator"] = "Ring of Law", ["Ok'thor the Breaker"] = "Ring of Law",
    ["Anub'shiah"] = "Ring of Law", ["Hedrum the Creeper"] = "Ring of Law",
    -- The Seven: seven dwarves, one event, their loot in a chest.
    ["Chest of The Seven"] = "The Seven",
    -- The Secret Safe (the game's event calls it "The Vault"): the Dark
    -- Coffer and Watchman Doomgrip, who guards it.
    ["Dark Coffer"] = "Secret Safe", ["Watchman Doomgrip"] = "Secret Safe",
    -- Uldaman: Baelog, Eric and Olaf, one kill event for the three.
    ["Baelog"] = "The Lost Dwarves", ['Eric "The Swift"'] = "The Lost Dwarves", ["Olaf"] = "The Lost Dwarves",
    -- Verek, Warder Stilgiss's dog, fought with him.
    ["Verek"] = "Warder Stilgiss",
    -- The Drowned City: Deathless Marrow is one of the Deathless Guardians.
    ["Deathless Marrow"] = "Deathless Guardians",
}
-- Merged entries whose loot isn't another creature's: no "dropped by".
local NO_SOURCE = { ["Chest of The Seven"] = true }

-- Two bosses fought apart, each with its own kill event, listed as one (as
-- DungeonJournal groups them): their loot together, ticked off once both
-- are dead. Each event counts for its own half, so the second kill isn't
-- taken for a reset dungeon.
local PAIRS = {
    ["Morphaz & Hazzas"] = { "Morphaz", "Hazzas" },         -- Sunken Temple
    ["Dreamscythe & Weaver"] = { "Dreamscythe", "Weaver" }, -- Sunken Temple
}
for pair, parts in pairs(PAIRS) do
    for _, part in ipairs(parts) do MERGE[part] = pair end
end

-- AtlasLoot entries that hold several bosses' loot, in sections headed by
-- who drops it: header name -> boss (false: not loot, left out). Each boss
-- takes its portrait from the overrides.
local SPLIT = {
    -- Blackrock Depths: the Grim Guzzler's three bosses.
    ["Guzzler"] = {
        ["Hurley Blackbreath"] = "Hurley Blackbreath",
        ["Lokhtos Darkbargainer"] = false, -- sold for Thorium Brotherhood reputation
        ["Ribbly Screwspigot"] = "Ribbly Screwspigot",
        ["Plugger Spazzring"] = "Plugger Spazzring",
        ["Forever"] = "Plugger Spazzring", -- Brewmancer Nightcap: Wowhead lists Plugger as its source
    },
}

-- AtlasLoot entries left out: no kill event, and nothing worth browsing (a
-- quest item, keys, or one minor drop).
local DROP = {
    ["Techbot"] = true, -- Gnomeregan: Techbot CPU Shell only
    ["Maraudos"] = true, ["Veng"] = true, -- Maraudon: Khan gems for a quest
    ["Sandfury Executioner"] = true, -- Zul'Farrak: Executioner's Key
    ["Razorfen Spearhide"] = true, -- Razorfen Kraul: Armor Piercer only
    ["Arugal's Voidwalker"] = true, -- Shadowfang Keep: Rift Bracers only
    ["Stratholme Courier"] = true, -- Stratholme: postbox keys
    ["Blood Steward of Kirtonos"] = true, -- Scholomance: Blood of Innocents, to summon Kirtonos
}

-- AtlasLoot's Tier 0.5 summons ("Theldren - Tier 0.5 Sets"): bosses you
-- summon for the dungeon set upgrade quest. AtlasLoot files them as extra
-- lists; Lewt lists them as bosses, at the bottom, apart.
local function IsSummon(entry)
    return type(entry) == "table" and type(entry.name) == "string" and entry.name:find("Tier 0%.5") ~= nil
end

local function IsBoss(entry)
    if type(entry) ~= "table" or type(entry.name) ~= "string" then return false end
    if IsSummon(entry) then return true end
    if entry.ExtraList or entry.IgnoreAsSource then return false end
    local key = Key(entry.name)
    -- Trash lists, AtlasLoot's "loot coming soon" placeholders and its list
    -- of drops not yet placed on a boss ("UNCONFIRMED WICH BOSS DROPS THIS",
    -- 1.6.7) aren't bosses.
    return not key:find("trash") and not key:find("lootwillbeupdated") and not key:find("unconfirmed")
end

-- Left out of a raid's trash loot: not gear or a recipe.
local NOT_TRASH_LOOT = {
    [275985] = true, -- Unsullied Owl Statuette: a quest item, for a little reputation
}

-- Several AtlasLoot entries can be one game instance: Scarlet Monastery's
-- wings, Lower and Upper Blackrock Spire, Dire Maul's wings, and Forever
-- dungeons listed twice. They merge into one instance. Entries with an
-- InstanceID go first, so their names and level ranges win.
local entries = {}
for key, entry in pairs(collected[MODULE] or {}) do
    if type(entry) == "table" and type(entry.items) == "table" then
        table.insert(entries, { key = key, entry = entry })
    end
end
table.sort(entries, function(a, b)
    local ia, ib = a.entry.InstanceID and 0 or 1, b.entry.InstanceID and 0 or 1
    if ia ~= ib then return ia < ib end
    return a.key < b.key
end)

local instances, report = {}, { unmapped = {}, noKill = {}, unmatched = {}, skippedBoss = {} }

for _, item in ipairs(entries) do
    local key, entry = item.key, item.entry
    local name = tostring(entry.name or key):gsub("|c.-|r", ""):gsub("|T.-|t", "")
    local instanceID = tonumber(entry.InstanceID)
    if not instanceID or not maps[instanceID] then
        instanceID = FindMapByName(name, key)
    end
    if not instanceID then
        table.insert(report.unmapped, key)
    else
        local map = maps[instanceID]
        local instance = instances[instanceID]
        if not instance then
            instance = {
                id = instanceID,
                name = map.name ~= "" and map.name or name,
                raid = map.instanceType == 2,
                size = map.instanceType == 2 and (map.size or 0) > 0 and map.size or nil,
                level = type(entry.LevelRange) == "table" and entry.LevelRange or nil,
                bosses = {},
                parts = 0,
                wingList = {},
            }
            instances[instanceID] = instance
        end
        instance.parts = instance.parts + 1
        if entry.ContentType and tostring(entry.ContentType):find("Forever") then instance.forever = true end
        -- AtlasLoot Forever's "Loot will be updated asap!" rows: Forever has
        -- remade this instance and its loot isn't known yet, so its old
        -- Classic loot is left out and Lewt says so.
        for _, bossEntry in ipairs(entry.items) do
            for _, diff in ipairs(LOOT_DIFFICULTIES) do
                for _, row in ipairs(type(bossEntry) == "table" and type(bossEntry[diff]) == "table" and bossEntry[diff] or {}) do
                    if type(row) == "table" and type(row[4]) == "string" and row[4]:lower():find("loot will be updated") then
                        instance.lootPending = true
                    end
                end
            end
        end
        instance.level = instance.level or (type(entry.LevelRange) == "table" and entry.LevelRange or nil)

        -- A wing: an AtlasLoot entry with its own subzones (Dire Maul East,
        -- Scarlet Monastery's Armory, Lower Blackrock Spire). Named
        -- "<dungeon>: <wing>" (Dire Maul: East, Scarlet Monastery: Armory),
        -- as the short names write it (DM:E, SM:Arm); a wing with a name of
        -- its own keeps it (Lower Blackrock Spire).
        local wingName = name
        -- AtlasLoot writes a wing as "<area> - West" or, lately, "<area> West".
        local part = name:match("^AREA:%d+ %- (.+)$") or name:match("^AREA:%d+ (.+)$")
        if part then
            wingName = instance.name .. ": " .. part
        elseif name ~= instance.name and name:sub(1, #instance.name + 1) == instance.name .. " " then
            wingName = instance.name .. ": " .. name:sub(#instance.name + 2) -- "Dire Maul East" -> "Dire Maul: East"
        end
        local wing = {
            name = wingName,
            level = type(entry.LevelRange) == "table" and entry.LevelRange or nil,
            areas = type(entry.SubAreaIDs) == "table" and entry.SubAreaIDs or nil,
            bosses = {},
        }
        table.insert(instance.wingList, wing)
        local function InWing(boss)
            for _, b in ipairs(wing.bosses) do if b == boss then return end end
            table.insert(wing.bosses, boss)
        end

        -- One AtlasLoot entry, or one part of a split one, as a boss: a new
        -- one, or more loot for one already listed under that name.
        -- source: for a boss folded into another (MERGE), its own name, kept
        -- per item so the loot window can show who drops what.
        local function AddBoss(bossEntry, name, loot, merged, source)
            -- A bonus boss (BONUS): listed by his own name with a "Bonus
            -- boss" line, not as a rare.
            local bonus
            name, bonus = name:gsub(" %(Bonus Boss%)$", "")
            if bonus > 0 then BONUS[name] = true end
            if BONUS[name] then
                bossEntry = setmetatable({ specialType = false }, { __index = bossEntry })
            end
            local function Note(boss)
                if not source then return end
                boss.sources = boss.sources or {}
                for _, id in ipairs(loot) do
                    boss.sources[id] = boss.sources[id] or {}
                    boss.sources[id][source] = true
                end
            end
            local existing
            for _, boss in ipairs(instance.bosses) do
                if SameName(boss.name, name) then existing = boss; break end
            end
            if existing then
                -- Same boss listed twice: keep one, with every item.
                local seen = {}
                for _, id in ipairs(existing.loot) do seen[id] = true end
                for _, id in ipairs(loot) do
                    if not seen[id] then table.insert(existing.loot, id) end
                end
                Note(existing)
                InWing(existing)
            else
                local npc = bossEntry.npcID
                table.insert(instance.bosses, {
                    name = name,
                    npc = not merged and (tonumber(npc) or (type(npc) == "table" and tonumber(npc[1]))) or nil,
                    display = not merged and type(bossEntry.DisplayIDs) == "table" and type(bossEntry.DisplayIDs[1]) == "table"
                        and tonumber(bossEntry.DisplayIDs[1][1]) or nil,
                    rare = (bossEntry.specialType == "rare" and not NOT_RARE[name]) or nil,
                    subArea = tonumber(bossEntry.SubAreaID), -- the subzone it stands in
                    -- AtlasLoot gives a number or a range { low, high };
                    -- 999 means a skull boss ("??" in the game).
                    level = type(bossEntry.Level) == "table" and tonumber(bossEntry.Level[1])
                        or tonumber(bossEntry.Level),
                    encounters = {},
                    loot = loot,
                })
                Note(instance.bosses[#instance.bosses])
                InWing(instance.bosses[#instance.bosses])
            end
        end

        -- A raid's trash list: written as an entry of its own, after the bosses.
        for _, listEntry in ipairs(instance.raid and entry.items or {}) do
            if type(listEntry) == "table" and type(listEntry.name) == "string" and Key(listEntry.name) == "trash" then
                instance.trash = instance.trash or {}
                for _, itemID in ipairs(ItemIDs(listEntry)) do
                    if not NOT_TRASH_LOOT[itemID] then table.insert(instance.trash, itemID) end
                end
            end
        end

        for _, bossEntry in ipairs(entry.items) do
            local cleanName = IsBoss(bossEntry) and (bossEntry.name:gsub(" %- Tier 0%.5.*$", ""):gsub("'s Heirlooms$", ""):gsub("%s+$", ""))
            if cleanName and not DROP[cleanName] then
                local split = SPLIT[cleanName]
                if split then
                    -- Its loot comes in sections, each under a header row
                    -- naming who drops it: one boss per section.
                    local order, parts, current = {}, {}, nil
                    local list
                    for _, diff in ipairs(LOOT_DIFFICULTIES) do
                        if type(bossEntry[diff]) == "table" then list = bossEntry[diff]; break end
                    end
                    for _, row in ipairs(list or {}) do
                        if type(row) == "table" and type(row[2]) == "string" then
                            current = split[row[4]]
                            if current and not parts[current] then
                                parts[current] = {}
                                table.insert(order, current)
                            end
                        elseif current and type(row) == "table" and type(row[2]) == "number" and row[2] > 0 then
                            table.insert(parts[current], row[2])
                        end
                    end
                    for _, name in ipairs(order) do AddBoss(bossEntry, name, parts[name], true) end
                else
                    local merged = MERGE[cleanName]
                    AddBoss(bossEntry, merged or cleanName, ItemIDs(bossEntry), merged,
                        merged and not NO_SOURCE[cleanName] and cleanName or nil)
                    if IsSummon(bossEntry) then
                        for _, boss in ipairs(instance.bosses) do
                            if SameName(boss.name, cleanName) then boss.summon = true end
                        end
                    end
                end
            end
        end
    end
end

-- Bosses neither AtlasLoot nor the client's kill events list, added by hand
-- (by client instance ID) at the end of the list. Checked on the instance's
-- Wowhead zone page; loot for them is in EXTRA_LOOT.
local EXTRA_BOSSES = {
    [209] = { { name = "Sandarr Dunereaver", npc = 10080, rare = true } }, -- Zul'Farrak: a rare on the dunes outside
    [33] = { { name = "Arugal's Voidwalker", npc = 4627 } }, -- Shadowfang Keep: Arugal's elite voidwalkers
    [2999] = { { name = "Lordaeron Captain", rare = true } }, -- Ruins of Lordaeron: a rare
    [429] = { -- Dire Maul
        -- Summoned in the pentagram near Immol'thar (warlock epic mount quest).
        { name = "Lord Hel'nurath", npc = 14506, wing = "Dire Maul: West" },
        -- The tribute run's chest, given once King Gordok is dead.
        { name = "Gordok Tribute Chest", wing = "Dire Maul: North" },
    },
    [3039] = { -- Krol'dok Stronghold
        { name = "Kroog", npc = 262716, rare = true }, -- a rare elite there
    },
    [2974] = { -- Blackmaw Hold: a named NPC with drops of its own (Wowhead)
        { name = "Mopes", npc = 247412, rare = true },
        { name = "Sabella No-Eyes", npc = 269151, rare = true }, -- a rare spawn
        { name = "Moontouched Wanderer", rare = true }, -- a rare
    },
    [3001] = { -- The Shaper's Terrace: a rare elite with a kill event, not a boss
        { name = "King Op", rare = true },
    },
    [2970] = { -- The Drowned City: its rare elites (AtlasLoot has Gill, not as a rare)
        { name = '"Pyromancer" Braxton', npc = 260468, rare = true },
        { name = "Umbra", npc = 264172, rare = true },
        { name = "Gill", npc = 264177, rare = true },
    },
}

-- Drops Wowhead records that AtlasLoot Forever doesn't list, by boss, from
-- each instance's Wowhead zone page ("Drops", and each item's own page where
-- it has several sources). Added to AtlasLoot's loot, never in place of it:
-- items already listed are skipped, so these merge away as AtlasLoot catches
-- up. Trash and zone-wide drops are left out. Checked 2026-11-28 against
-- every Forever dungeon.
local EXTRA_LOOT = {
    [429] = { -- Dire Maul
        ["Lord Hel'nurath"] = { 18755, 18756, 18754, 18757 },
        ["Tendris Warpwood"] = { 273120 }, -- Blueprint: Seed Hybridizer
        -- The tribute chest's gear and schematic (its potions and food left out).
        ["Gordok Tribute Chest"] = { 18538, 18528, 18529, 18500, 18537, 18533, 18495, 18534, 18499, 18532,
            18530, 18531, 18479, 18480, 18478, 18476, 18475, 18482, 18477, 18481, 18655 },
    },
    -- Forever's own boss drops (blueprints, formulas, quest items for its new
    -- quests) and the rares added above. Checked 2026-11-30.
    [3065] = { ["Durgen Dirgehammer"] = { 274286 } },  -- The Hall of Thanes: his head (quest)
    [2999] = { ["Rath'mael"] = { 273085 } },           -- Ruins of Lordaeron: Blueprint: Fermenter
    [43] = {                                           -- Wailing Caverns
        ["Lady Anacondra"] = { 273098 },               -- Blueprint: Field Guide
        ["Lord Serpentis"] = { 273087 },               -- Blueprint: Journeyman Campfire
    },
    [33] = {                                           -- Shadowfang Keep
        ["Razorclaw the Butcher"] = { 273096 },        -- Blueprint: Tanning Rack
        ["Arugal's Voidwalker"] = { 5943 },            -- Rift Bracers
    },
    [2998] = { ["Relic Guardian"] = { 270866 } },      -- Excavation Site: Wetlands: Titan Relic (quest)
    [2959] = { ["Shade of the Archmage"] = { 273103 } }, -- City of Dalaran: Blueprint: Arcane Salvager
    [47] = { ["Charlga Razorflank"] = { 274463 } },    -- Razorfen Kraul: Tattered Note (quest)
    [189] = { ["Houndmaster Loksey"] = { 274292, 273109 } }, -- Scarlet Monastery: his boomerang, Blueprint: Trapper's Workbench
    [109] = { ["Jammal'an the Prophet"] = { 273119 } }, -- Sunken Temple: Blueprint: Fishing Hut
    [230] = { ["Magmus"] = { 277129 } },               -- Blackrock Depths: Fragment of the Firelands (quest)
    [229] = {                                          -- Blackrock Spire
        ["Pyroguard Emberseer"] = { 249520 },          -- Formula: Molten Heart of the Mountain
        ["Mother Smolderweb"] = { 249521 },            -- Formula: Dormant Heart of the Mountain
        ["The Beast"] = { 273109 },                    -- Blueprint: Trapper's Workbench
        ["Quartermaster Zigris"] = { 273115 },         -- Blueprint: Iron Oven
    },
    [209] = {                                          -- Zul'Farrak
        ["Chief Ukorz Sandscalp"] = { 9511 },          -- Bloodletter Scalpel (Ruuzlu's, fought with him)
        ["Sandarr Dunereaver"] = { 274660, 274659 },
    },
    [3001] = { -- The Shaper's Terrace, wowhead.com/forever/zone=16667
        ["Titanosaur"] = { 280009, 280010, 280011 },
        ["Venomridge"] = { 280015, 280016, 280017 },
        ["Thunderhoof"] = { 280018, 280019, 280020 },
        ["Direhorn Matriarch"] = { 280021, 280022, 280045 },
        ["Cinder"] = { 280028, 280029 },
        ["Bolt"] = { 280031, 280032 },
        ["Snowtalon"] = { 280026, 280027 },
        ["King Op"] = { 280026, 280027 },
        -- Vitrix drops from Cinder's, Bolt's, King Op's and Snowtalon's loot.
        ["Vitrix"] = { 280026, 280027, 280028, 280029, 280031, 280032 },
        ["Izha'Rel and Tor'Rel"] = { 280012, 280013, 280014 },
        ["Nanaya"] = { 280023, 280024, 280025, 272028, 273116, 273128 },
    },
    [2974] = { -- Blackmaw Hold, wowhead.com/forever/zone=16554
        ["Elder Shaman Bloodmane"] = { 280069 }, -- Shamanic Wristguards
        ["Mopes"] = { 280081, 280082 },
        ["Sabella No-Eyes"] = { 280083, 280084 },
    },
    -- Hyjal Summit: drops Wowhead has seen (or lists) for these bosses that
    -- AtlasLoot doesn't have yet, from each boss's Wowhead page. Checked
    -- 2026-12-10, a day after it opened; Battalion's is its Controller NPC's.
    [2981] = {
        ["Bandalar"] = { 278213, 278214, 278215, 278513, 18202, 278496 },
        ["Time-Lost Battalion"] = { 278254, 278266, 278520, 278539 }, -- 278539: Vaelorian's page
        ["Old Gloomlurker"] = { 278503, 278508, 278510 },
        ["Elder Minderel"] = { 278323, 278223, -- 2026-12-16: Great Bear's Mark, Fang of the Forlorn
            278312, 278313, 278317, 278319, 278480, 278541, 278318, 278320, 278542, 278222, 278322, 278501, 278321, 278544 }, -- 2026-12-13: Snowdrift Bindings, Wildfang Chainmail
        ["Sylvestris Dusksong"] = { 278499, -- 2026-12-16: Kindred Bands
            278219, 278220, 278275, 278280, 278546, 18203, 278272, 278273, 278277, 278278, 278294, 278295, 278296, 278547, 278298, 278537 },
        -- Checked again later that day: Wowhead's Hyjal loot guide, each
        -- item's "Dropped by", and the boss pages that had come up by then.
        ["Ancient of Decay"] = { 278271, 279486, 272403, 278216, 278217, 278236, 278237, 278238, 278239, 278240, 278247, 278248, 278250, 278251, 278253, 278270, 278511, 279484, 279485, 278497 },
        ["Kathris the Haunted"] = { 278229, 278445, 278453, 278474, 278505 },
        ["Anara Chillwind"] = { 278540, -- 2026-12-16: Starlight Throwing Knives
            278221, 278300, 278301, 278307, 278310, 278311, 278524, 278538, 279487 },
        ["Tracker Stillwind"] = { 278412, 278390, 16665, 278389, 278410,
            278393 }, -- 2026-12-16: Primeval Beast Girdle
        -- His loot is in a chest, the Dreambound Cache (object=673725).
        ["Nythus the Dreambound"] = { 278394, 278405, 278429, 278464, 278473, 278475,
            278408 }, -- 2026-12-23: Chaps of Faded Reverie, 29 in 266 chests
        ["The Wild King"] = { 278477, 280213, 278427, 278481, 279482, 280207, 291869,
            -- 2026-12-16, after 12 kills: Temerabor, Wild God's Favor, King's
            -- Covenant, Bracers of the Unmade King, Ritualforged Breastplate
            278478, 278487, 278495, 280208, 280210,
            280212, -- 2026-12-18: Band of Fallen Ambition, on his boss page
            280603 }, -- 2026-12-20: Gray Druid Moose Mount (Mossmane Groverunner since 12-22), "Dropped by" Valdrus Blackthorne
        -- Council of Thorns: Elder Sendariel, Lady Starsong (250083) and Mave
        -- Whisperwind (250085); 2026-12-12 their pages placed four of
        -- AtlasLoot 1.6.7's unplaced drops on them, and one on Anara.
        ["Council of Thorns"] = { 278443, 278456, 278407, 278409, 278447, 278457, 278454 }, -- Elder Sendariel's, one of the council
        -- Topped up that evening from every boss page (the drops above
        -- each boss's own line too).
        ["Gharalis the Abyssal"] = { 278545, 279492 },
        -- 2026-12-11: each boss page again added an item or more to Ancient
        -- of Decay, Sylvestris, Kathris, Anara, Minderel, Stillwind and The
        -- Wild King (his after 2 kills).
        -- 2026-12-13: every boss page again (Lady Starsong's Astralthorn Dagger
        -- on Council of Thorns); nothing new on the others.
        -- 2026-12-16: every boss page but Council of Thorns and Nythus
        -- (Wowhead's human check): new drops on five, above.
    },
    -- The Barrow Deeps, 2026-12-10: Wowhead's Barrow loot guide, each item's
    -- "Dropped by", and Amethrax's page. Each of the first bosses also drops
    -- its Corrupted Shard, a piece of the Brooch of the Wardens (Well of
    -- Sorrow's too: its Corrupted Sorrowful Shard; out 2026-12-22, back 2026-12-26). Topped up that evening
    -- from the boss pages; Chillhowl's skinned leather left out.
    -- Onyxia: AtlasLoot 1.6.6 left these out, but Wowhead saw each drop in
    -- 56 Forever kills (2026-12-11). Her bag, sacks of gems, scale and sinew
    -- left out (the user, 2026-12-22: gear and the Head only).
    [249] = {
        ["Onyxia"] = { 17067,
            -- Head of Onyxia, Horde's and Alliance's (Core/Run.lua shows
            -- each faction its own): 84 each in 217 kills (2026-12-13).
            18422, 18423 },
    },
    [3052] = {
        ["Chillhowl"] = { 277172, 278666, 18204, 278616, 278656, 278607, 278615 },
        ["Khalith the Dreadspinner"] = { 277174, 279496, 278659, 278660, 278935 },
        ["Amethrax"] = { 277179, 278614, 278658, 278662, 278919, 278663, 279494 },
        ["Elder Tangleclaw"] = { 277175, 278947, 278961, 279497 },
        ["Well of Sorrow"] = { 277178, 278931, 278661, 278927, 278933,
            278667, 279495 }, -- 2026-12-11: Sorrow's Reflection, Leggings of Overwhelming Power
        -- 2026-12-16: the Tier 1 glove tokens, each class group's (boss page).
        ["Ravus and Darlissa"] = { 279034, 279035, 279036,
            278670 }, -- 2026-12-18: Edge of Obsession, Wowhead's "Dropped by" Darlissa
        -- 2026-12-19: his boss page (Fallen World Girdle, Darklash Girdle,
        -- Legwraps of Gathering Flame, Warhide Vest, Defiance Waistcord).
        -- Left and Right Tusk of Umbrinoth: placed by their name (first seen
        -- 2026-12-17, no "Dropped by" yet); follow a source if one differs.
        -- 2026-12-20: Del'lynar and Sonya leave a chest, Del'lynar's Effects
        -- and Cache of the Warden; Wowhead lists their loot on the chest
        -- (object=665113, object=651023), not the boss.
        ["Del'lynar Songwood"] = { 278943 }, -- Bracers of Elsewhere
        ["Sonya Darkhallow"] = { 278957, 278976, 278979, 278980 },
        ["Umbrinoth"] = { 278926, 278951, 278970, 278973, 278986, 278990, 280573,
            278685, 278915, -- 2026-12-22: Armplates of Dominion, Pauldrons of Shattered Summits ("Dropped by" Umbrinoth)
            278948, -- 2026-12-23: Destructive Bindings, a gear guide lists it under Umbrinoth
            278987 }, -- 2026-12-25: Doomwarden Spaulders, moved here from Sonya by the same guide (AtlasLoot has Sonya)
    },
    [3039] = { -- Krol'dok Stronghold, wowhead.com/forever/zone=16842
        ["Overlord Mugg"] = { 275010 }, -- Strongly Scented Hood
        ["Slavecrusher Grox"] = { 273101 }, -- Blueprint: Expert Campfire
        ["Kroog"] = { 279857, 279863 },
    },
    [2994] = { -- Alcaz Prison, wowhead.com/forever/zone=16620
        ["Blazeroar"] = { 276744, 276745, 276746 }, -- AtlasLoot lists the first two under Zarla Ober
        ["The Questioner"] = { 274029 }, -- Ornate Shackle Key (quest)
        ["Tidemistress Ca'zass"] = { 273883 }, -- her head (quest)
    },
    [2970] = { -- The Drowned City, wowhead.com/forever/zone=16550
        -- 271718, Linken's Boots of Iron: about 1% from every boss (2026-12-29).
        ["Zul'Alai"] = { 274598, 274599, 274600, 271718 },
        ["Var'Taka"] = { 274601, 274602, 274613, 271718 },
        ["Captain Dreadrise"] = { 274603, 274604, 274605, 271718 },
        ["Deathless Guardians"] = { 274606, 274607, 274614, 271718 }, -- Deathless Marrow's
        ["Primeval Elemental"] = { 274611, 274612, 274615, 271718 },
        ["Min'loth the Serpent"] = { 274608, 274609, 274610, 271718 },
        ["Gill"] = { 286646, 286649, 271718 },
        ['"Pyromancer" Braxton'] = { 286650, 286651, 271718 },
        ["Umbra"] = { 286658, 286662, 271718 },
    },
}

-- Client encounter name -> AtlasLoot boss names, where names don't line up:
-- one kill event for a group of bosses, or the two sources naming a boss
-- differently. Checked by hand; extend when the report lists a new mismatch.
local ALIASES = {
    ["Edge of Madness"] = { "Gri'lek", "Hazza'rah", "Renataki", "Wushoolay" },
    ["Silithid Royalty"] = { "Bug Trio" },
    ["Overseer Mugg"] = { "Overlord Mugg" },
    ["Infurnus"] = { "Magmatus" }, -- The Hall of Thanes: the client's name for AtlasLoot's Magmatus
    ["The Butcher"] = { "The Baron" }, -- Ruins of Lordaeron: the client's kill event for AtlasLoot's The Baron
    ["The Vault"] = { "Secret Safe" }, -- Blackrock Depths: the game's name for the Secret Safe
    ["Kirtonos"] = { "Kirtonos the Herald" }, -- Scholomance: the client's short name
    -- The Shaper's Terrace: one event once both ravasaurs are dead (seen in a
    -- run 2026-12-02: it fired when the second of the two died).
    ["Ravasaur Hunters"] = { "Izha'Rel and Tor'Rel" },
    ["Jarien and Sothos"] = { "Sothos and Jarien" }, -- Stratholme: the client names them the other way round
}
-- Fights with no kill event whose name is no creature's: the creature whose
-- death (its corpse, as you see it fall) ticks the fight off. The one you
-- loot when it's over.
local DIES_AS = {
    -- Hyjal Summit: Vaelorian, Basaltus and Astraea; Vaelorian holds the
    -- loot (the user's run, 2026-12-11; his Wowhead page has the drops).
    ["Time-Lost Battalion"] = { "Vaelorian" },
    -- Hyjal Summit: The Wild King is Valdrus Blackthorne (his Wowhead page).
    ["The Wild King"] = { "Valdrus Blackthorne" },
    -- Hyjal Summit: Elder Sendariel's Wowhead page holds the council's loot.
    ["Council of Thorns"] = { "Elder Sendariel" },
}

-- Bosses with no kill event of their own, dead by the time their partner's
-- event comes: that event ticks them too. Their death by name may never
-- reach Lewt at 60 (no XP line, and the combat log is closed).
local FOUGHT_WITH = {
    ["Gyth"] = "Warchief Rend Blackhand", -- Upper Blackrock Spire: Rend rides Gyth; Gyth dies first
}
for pair, parts in pairs(PAIRS) do
    for _, part in ipairs(parts) do ALIASES[part] = { pair } end
    -- The client also has one event for both ("Dreamscythe and Weaver"):
    -- it ticks the whole pair.
    ALIASES[table.concat(parts, " and ")] = { pair }
end

-- Client encounters that aren't bosses on Forever: left over from other
-- versions of the game the client shares its data with.
-- Bosses a run can end without, as DungeonJournal decides: summoned with an
-- item or at an object, spawned by a quest, or optional side fights. They
-- stay in the loot list, show in the widget once killed, and don't hold a run
-- open.
local OPTIONAL = {
    ["Baron Aquanis"] = true,            -- Blackfathom Deeps: summoned at the Fathom Stone
    ["Plaguemaw the Rotting"] = true,    -- Razorfen Downs: comes with a quest
    ["Gahz'rilla"] = true,               -- Zul'Farrak: summoned with the Mallet of Zul'Farrak
    ["Sergeant Bly"] = true,             -- Zul'Farrak: an ally you free; a fight only if you choose it
    ["Avatar of Hakkar"] = true,         -- Sunken Temple: needs the Filled Egg of Hakkar
    ["Princess Moira Bronzebeard"] = true, -- Blackrock Depths
    ["Secret Safe"] = true,              -- Blackrock Depths: needs the Shadowforge key
    ["Kormok"] = true,                   -- Scholomance: summoned with an item
    ["Lord Valthalak"] = true,           -- Upper Blackrock Spire: summoned with an item
    ["Solakar Flamewreath"] = true,      -- Upper Blackrock Spire: the Rookery's egg event, mostly skipped
    ["Lord Hel'nurath"] = true,          -- Dire Maul: a warlock summon
    ["Malor the Zealous"] = true, ["Postmaster Malown"] = true, ["Ezra Grimm"] = true, -- Stratholme
    ["Crimson Hammersmith"] = true, ["Black Guard Swordsmith"] = true, -- Stratholme: summoned for plans
    ["Lyn the Ignored"] = true,
    ["Arugal's Voidwalker"] = true,      -- Shadowfang Keep: not a boss of its own
    ["Primeval Elemental"] = true,       -- The Drowned City: hidden underwater off the main path, between Var'Taka and Captain Dreadrise
    ["Umbrinoth"] = true,                -- The Barrow Deeps: behind Sonya, raised after her kill; not in the raid's count
    ["Cho'Rush the Observer"] = true,    -- Dire Maul North: turns friendly when King Gordok dies first (a tribute run)
    ["Gordok Tribute Chest"] = true,     -- Dire Maul: a chest          -- City of Dalaran: summoned with the Tome of Dalaran
}
-- Other summoned bosses, listed with the Tier 0.5 summons (last, apart, off
-- the widget) under a line of their own: name -> its kind (the line's text
-- is in Locales, SUMMON_<KIND>).
local SUMMON_KIND = {
    ["Death Knight Darkreaver"] = "paladin", -- Scholomance: the paladin's epic mount quest
    ["Lord Hel'nurath"] = "warlock",         -- Dire Maul: the warlock's epic mount quest
}

-- In the loot window as usual, never on the widget (the summons are the
-- same): bosses summoned for plans, and what isn't one boss you'd count.
local ERRAND = {
    ["Crimson Hammersmith"] = true, ["Black Guard Swordsmith"] = true, -- Stratholme: summoned for plans
    ["Spawn of Hakkar"] = true, -- Sunken Temple: several of them, not one boss
    ["Burning Felguard"] = true, -- Lower Blackrock Spire: summoned by Scarshield Warlocks, by chance
}

-- Bosses only one faction fights (the other finds them friendly): left off
-- the widget for the other faction, and never needed by it.
local FACTION_ONLY = {
    ["The Lost Dwarves"] = "Horde", -- Uldaman
    ["Lordaeron Captain"] = "Horde", -- Ruins of Lordaeron
}

local SKIP = {
    -- City of Dalaran: events with no boss in any guide (8 bosses, these not
    -- among them); kept, they'd stop the run from ever completing.
    [3301] = true, -- Mana Elemental
    [3312] = true, -- Mana Wraith
    [3644] = true, -- Highland Horror (Excavation Site): not in AtlasLoot, no loot on Wowhead
}

-- Events named for the whole instance ("The Molten Core"), gathered below.
local wholeInstance = {}

-- Attach the client's encounter IDs to bosses by name. A client boss with no
-- AtlasLoot entry is added too (no loot), so its kill still counts.
for id, instance in pairs(instances) do
    for _, encounter in ipairs(encountersByMap[id] or {}) do
        -- "The Molten Core": an event for the whole raid, not a boss.
        -- A skipped event that names one of this instance's bosses is likely
        -- a mistake (Kirtonos was once skipped, and never ticked off).
        if SKIP[encounter.id] then
            for _, boss in ipairs(instance.bosses) do
                if SameName(boss.name, encounter.name) then
                    table.insert(report.skippedBoss, ("%s: %s (%d) names %s"):format(instance.name, encounter.name, encounter.id, boss.name))
                end
            end
        end
        if Key(encounter.name) == Key(instance.name) then
            wholeInstance[encounter.id] = true -- ignored at run time too, so not an extra kill
        end
        if Key(encounter.name) ~= Key(instance.name) and not SKIP[encounter.id] then
            local matches = {}
            for _, boss in ipairs(instance.bosses) do
                if SameName(boss.name, encounter.name) then matches = { boss }; break end
            end
            if #matches == 0 and ALIASES[encounter.name] then
                for _, alias in ipairs(ALIASES[encounter.name]) do
                    for _, boss in ipairs(instance.bosses) do
                        if Key(boss.name) == Key(alias) then table.insert(matches, boss) end
                    end
                end
            end
            if #matches > 0 then
                for _, match in ipairs(matches) do
                    -- A pair: which half this event is.
                    if PAIRS[match.name] then
                        for n, part in ipairs(PAIRS[match.name]) do
                            if Key(part) == Key(encounter.name) then
                                match.parts = match.parts or {}
                                match.parts[n] = match.parts[n] or {}
                                table.insert(match.parts[n], encounter.id)
                            end
                        end
                    end
                    local known = false
                    for _, e in ipairs(match.encounters) do known = known or e == encounter.id end
                    if not known then table.insert(match.encounters, encounter.id) end
                end
            else
                local added = false
                for _, boss in ipairs(instance.bosses) do
                    if boss.clientOnly and Key(boss.name) == Key(encounter.name) then
                        table.insert(boss.encounters, encounter.id); added = true
                    end
                end
                if not added then
                    table.insert(instance.bosses, { name = encounter.name, encounters = { encounter.id }, loot = {}, clientOnly = true })
                    table.insert(report.unmatched, ("%s: %s (%d)"):format(instance.name, encounter.name, encounter.id))
                end
            end
        end
    end
    for _, boss in ipairs(instance.bosses) do
        local partner = FOUGHT_WITH[boss.name]
        if partner and #boss.encounters == 0 then
            for _, other in ipairs(instance.bosses) do
                if Key(other.name) == Key(partner) then
                    for _, id in ipairs(other.encounters) do table.insert(boss.encounters, id) end
                end
            end
        end
    end
    for _, boss in ipairs(instance.bosses) do
        if #boss.encounters == 0 and not boss.rare then
            table.insert(report.noKill, instance.name .. ": " .. boss.name)
        end
    end
end

for id, instance in pairs(instances) do
    if #instance.bosses == 0 then instances[id] = nil end
end

-- Released on Forever? Forever's own items have IDs from 250000 up; Classic's
-- are far below. A raid counts as out once AtlasLoot gives it Forever loot or
-- lists it as Forever content. Until then it's Classic loot for a raid that
-- isn't open, so it's left out; rerun this job when AtlasLoot updates.
-- Dungeons are all open.
local FOREVER_ITEM_MIN = 250000

-- Raids whose loot lists are still filling in: AtlasLoot and Wowhead have
-- only what's been seen so far, so Lewt says more is to come. Take each out
-- once its lists look whole (AtlasLoot stops adding to them).
-- Bosses whose loot may still grow: "May be more loot" after their items.
-- None now: the new raids' lists are taken as complete, and late finds are
-- added as they come (the user, 2026-12-22). Shaped { [instance] = { [boss] = true } }.
local LOOT_PARTIAL = {}
for _, instance in pairs(instances) do
    if instance.lootPending then
        for _, boss in ipairs(instance.bosses) do boss.loot = {} end
    end
end
report.unreleased = {}
for id, instance in pairs(instances) do
    if instance.raid then
        instance.level = instance.level or { 60, 60, 60 } -- Classic raids are level 60
        local released = instance.forever
        for _, boss in ipairs(instance.bosses) do
            for _, item in ipairs(boss.loot) do
                if item >= FOREVER_ITEM_MIN then released = true end
            end
        end
        if not released then
            table.insert(report.unreleased, instance.name)
            instances[id] = nil
        end
    end
end

-- The AtlasLoot version these tables came from, recorded in the output.
local atlasLootVersion = "unknown"
local toc = io.open(addonsDir .. "/" .. MODULE .. "/" .. MODULE .. "_Forever.toc", "r")
if toc then
    atlasLootVersion = toc:read("a"):match("## Version:%s*([^\r\n]+)") or atlasLootVersion
    toc:close()
end

-- Portraits ---------------------------------------------------------------------------
-- A creature cache file: a 24-byte header ("BOMW", client build, locale),
-- then records of NPC ID, size and data. The data holds the name and a
-- display list: a count (1-8), the total probability, then per display its
-- ID, scale and probability. The list is found by that shape: the
-- probabilities must add up to the total (both 0 for some single looks).

local function ReadCreatureCache(path)
    local file = io.open(path, "rb")
    if not file then return nil end
    local data = file:read("a")
    file:close()
    if data:sub(1, 4) ~= "BOMW" then return nil end
    local cache = { build = string.unpack("<I4", data, 5), byNpc = {}, byName = {}, count = 0 }
    local pos = 25
    while pos + 8 <= #data + 1 do
        local npc, size = string.unpack("<I4I4", data, pos)
        if npc == 0 and size == 0 then break end
        local record = data:sub(pos + 8, pos + 7 + size)
        pos = pos + 8 + size
        local name = record:match("([\32-\126\192-\255][\32-\126\128-\255]+)\0")
        local display
        for k = 1, #record - 20 do
            local n = string.unpack("<I4", record, k)
            if n >= 1 and n <= 8 and k + 7 + 12 * n <= #record then
                local total = string.unpack("<f", record, k + 4)
                -- A creature with one look may store 0 for the total and its share.
                if total >= 0 and total <= 1000 then
                    local sum, ok, first = 0, true, nil
                    for i = 0, n - 1 do
                        local id, scale, chance = string.unpack("<I4ff", record, k + 8 + 12 * i)
                        if id == 0 or id >= 1000000 or scale <= 0 or scale >= 100 or chance < 0 then ok = false; break end
                        sum = sum + chance
                        first = first or id
                    end
                    if ok and math.abs(sum - total) < 0.01 then display = first; break end
                end
            end
        end
        if name and display then
            cache.byNpc[npc] = { name = name, display = display }
            cache.byName[name] = cache.byName[name] or { npc = npc, display = display }
            cache.count = cache.count + 1
        end
    end
    return cache
end

local caches = {}
for _, path in ipairs(cachePaths) do
    local cache = ReadCreatureCache(path)
    if cache then
        table.insert(caches, cache)
        print(("Creature cache %s: build %d, %d creatures with a display."):format(path, cache.build, cache.count))
    else
        print("Not a creature cache, skipped: " .. path)
    end
end

local function FromCache(boss)
    for _, cache in ipairs(caches) do
        local hit = (boss.npc and cache.byNpc[boss.npc]) or cache.byName[boss.name]
        if hit then return hit.display, hit.npc or boss.npc end
    end
end

for id, extras in pairs(EXTRA_BOSSES) do
    local instance = instances[id]
    if instance then
        for _, extra in ipairs(extras) do
            local existing
            for _, boss in ipairs(instance.bosses) do
                if SameName(boss.name, extra.name) then existing = boss end
            end
            local boss = existing
            if existing then
                -- Listed already: only what AtlasLoot doesn't say (rare), and
                -- the name as the game writes it, which every hand-kept
                -- table here goes by (AtlasLoot's may differ: "Pyromancer"
                -- Braxton lost its quotes there).
                existing.name = extra.name
                existing.rare = existing.rare or extra.rare
            else
                boss = { name = extra.name, npc = extra.npc, rare = extra.rare, encounters = {}, loot = {} }
                table.insert(instance.bosses, boss)
            end
            -- In a winged dungeon, into the wing named (else it's left out of
            -- wings, as client-only bosses are).
            for _, wing in ipairs(instance.wingList or {}) do
                if wing.name == extra.wing then table.insert(wing.bosses, boss) end
            end
        end
    end
end
for id, byBoss in pairs(EXTRA_LOOT) do
    local instance = instances[id]
    for _, boss in ipairs(instance and instance.bosses or {}) do
        local seen = {}
        for _, itemID in ipairs(boss.loot) do seen[itemID] = true end
        -- A folded boss whose loot is all one member's (Deathless Marrow's):
        -- what's added is that member's too, not a second group.
        local only, several
        for _, itemID in ipairs(boss.sources and boss.loot or {}) do
            local from = boss.sources[itemID] and next(boss.sources[itemID]) or boss.name
            if only and only ~= from then several = true end
            only = from
        end
        for _, itemID in ipairs(byBoss[boss.name] or {}) do
            if not seen[itemID] then
                if only and not several then boss.sources[itemID] = { [only] = true } end
                table.insert(boss.loot, itemID)
                seen[itemID] = true
            end
        end
    end
end

-- Items left out of the loot: Forever's weekly dungeon quest items (they
-- rotate between dungeons each week, so they're only worth having the week
-- their quest is up; add each new week's here), and items no longer worth
-- listing.
local HIDDEN = {
    [272028] = true, -- Freya's Sigil (The Shaper's Terrace, Nanaya)
    [10454] = true,  -- Essence of Eranikus (Sunken Temple, Shade of Eranikus)
    [286415] = true, -- Reliquary of Tyr (Blackmaw Hold, Elder Shaman Bloodmane)
    [272027] = true, -- Mark of Xavius (Blackmaw Hold, Varrox Bleakhoof)
    -- Not weekly, but gone from Forever all the same (AtlasLoot: obsolete).
    [9260] = true,   -- Volatile Rum (Dire Maul North, sold by Stomper Kreeg)
    -- Plain drinks Stomper Kreeg sells, nothing to plan around.
    [18287] = true,  -- Evermurky
    [18288] = true,  -- Molasses Firewater
    -- Listed under Onyxia, but it's Blackrock Depths' Relic Coffers' (Wowhead:
    -- no drop, only that coffer). Onyxia drops the coloured sacks.
    [11938] = true,  -- Sack of Gems
    -- AtlasLoot 1.6.6 lists it under Onyxia; in 56 Forever kills Wowhead
    -- saw it drop none (2026-12-11).
    [5396] = true,   -- Key to Searing Gorge
}
-- Items AtlasLoot lists under a boss that doesn't drop them, by instance and
-- boss: left off that boss only (the boss that does drop them keeps them).
local NOT_FROM = {
    ["Hyjal Summit"] = {
        -- AtlasLoot 1.7.0 moved them here; Wowhead saw both drop from The
        -- Wild King (Valdrus Blackthorne) only (2026-12-15).
        ["Council of Thorns"] = { [278481] = true, [291869] = true, [278408] = true }, -- Final Bloom Spaulders, Wild God's Blessing
        -- And Chaps of Faded Reverie: Nythus's chest only (2026-12-23).
    },
    ["Onyxia's Lair"] = {
        -- AtlasLoot 1.7.4 (2026-12-21 data) lists the Head of Onyxia's quest
        -- rewards under her; the Head leads to them (Data/Tokens.lua).
        -- Her bag, sacks of gems, scale and sinew: not listed (the user,
        -- 2026-12-22: her gear and the Head only).
        ["Onyxia"] = { [18403] = true, [18404] = true, [18406] = true,
            [17966] = true, [15410] = true, [18705] = true, -- Onyxia Hide Backpack, Scale of Onyxia, Mature Black Dragon Sinew
            [17962] = true, [17963] = true, [17964] = true, [17965] = true, [17969] = true }, -- the five Sacks of Gems
    },
    ["The Barrow Deeps"] = {
        -- AtlasLoot 1.7.4 lists it under Sonya; Wowhead finds it in Del'lynar's
        -- Effects, his chest, only (2026-12-20).
        ["Sonya Darkhallow"] = { [278943] = true, [278987] = true }, -- Bracers of Elsewhere, Doomwarden Spaulders
    },
}
for _, instance in pairs(instances) do
    local notFrom = NOT_FROM[instance.name] or {}
    for _, boss in ipairs(instance.bosses) do
        local wrong = notFrom[boss.name] or {}
        local kept = {}
        for _, itemID in ipairs(boss.loot) do
            if not HIDDEN[itemID] and not wrong[itemID] then table.insert(kept, itemID) end
        end
        boss.loot = kept
    end
end

local overrides = dofile("scripts/portrait-overrides.lua")
report.portraits = { cache = 0, override = 0, missing = {}, conflicts = {} }
for _, instance in pairs(instances) do
    local byBoss = overrides[instance.name] or {}
    for _, boss in ipairs(instance.bosses) do
        local cached, npc = FromCache(boss)
        local override = byBoss[boss.name]
        if override and cached and override.display ~= cached then
            table.insert(report.portraits.conflicts, ("%s: %s: override %d, cache %d (%s)"):format(
                instance.name, boss.name, override.display, cached, override.source or "no source"))
        end
        if override and override.force then
            -- A boss with two looks: the one picked by hand, whatever the sources say.
            boss.display = override.display
            report.portraits.override = report.portraits.override + 1
        elseif not boss.display then
            if cached then
                boss.display, boss.npc = cached, boss.npc or npc
                report.portraits.cache = report.portraits.cache + 1
            elseif override then
                boss.display = override.display
                report.portraits.override = report.portraits.override + 1
            else
                table.insert(report.portraits.missing, instance.name .. ": " .. boss.name)
            end
        end
    end
end

-- Write ------------------------------------------------------------------------------

local function List(values)
    local parts = {}
    for _, v in ipairs(values) do table.insert(parts, tostring(v)) end
    return "{ " .. table.concat(parts, ", ") .. " }"
end

local function Quote(s)
    return ("%q"):format(s):gsub("\\\n", "\\n")
end

local ids = {}
for id in pairs(instances) do table.insert(ids, id) end
table.sort(ids, function(a, b)
    local la, lb = instances[a].level and instances[a].level[1] or 99, instances[b].level and instances[b].level[1] or 99
    if la ~= lb then return la < lb end
    return instances[a].name < instances[b].name
end)

local HEADER = [[
-- GENERATED by scripts/build-data.sh. Don't edit by hand: change the script
-- and run it again.
--
-- Sources: the WoW Forever client's DungeonEncounter and Map tables (via
-- wago.tools) and AtlasLoot Forever's loot tables (GPL-2.0).
-- Client build: %s
-- AtlasLoot: %s
]]

-- Wings AtlasLoot keeps in a single entry: split by hand here, by boss.
-- Each wing's subzones are its bosses' (AtlasLoot gives one per boss), so the
-- widget can still tell where you are.
local MANUAL_WINGS = {
    [329] = { -- Stratholme
        -- In the order you meet them, as DungeonJournal lists them (AtlasLoot
        -- goes by its map numbers, which put Magistrate Barthilas first).
        -- The two summoned for plans, which DJ leaves out, go where they're
        -- summoned: the Swordsmith at the foot of Baroness Anastari's stairs
        -- (before her), the Hammersmith before
        -- Cannon Master Willey.
        { name = "Stratholme: Living", bosses = { "Skul", "Stratholme Courier",
            "Hearthsinger Forresten", "The Unforgiven", "Timmy the Cruel", "Malor the Zealous",
            "Postmaster Malown", "Ezra Grimm", "Crimson Hammersmith", "Cannon Master Willey",
            "Archivist Galford", "Balnazzar", "Sothos and Jarien" } },
        { name = "Stratholme: Undead", bosses = { "Stonespine", "Nerub'enkan",
            "Black Guard Swordsmith", "Baroness Anastari", "Maleki the Pallid",
            "Magistrate Barthilas", "Ramstein the Gorger", "Baron Rivendare" } },
    },
}
report.wingless = {}
for id, wingDefs in pairs(MANUAL_WINGS) do
    local inst = instances[id]
    if inst then
        local placed, wings = {}, {}
        for _, def in ipairs(wingDefs) do
            local wing = { name = def.name, level = inst.level, areas = {}, bosses = {} }
            for _, bossName in ipairs(def.bosses) do
                for _, boss in ipairs(inst.bosses) do
                    if boss.name == bossName then
                        table.insert(wing.bosses, boss)
                        placed[boss] = true
                        local known = false
                        for _, a in ipairs(wing.areas) do known = known or a == boss.subArea end
                        if boss.subArea and not known then table.insert(wing.areas, boss.subArea) end
                    end
                end
            end
            table.insert(wings, wing)
        end
        for _, boss in ipairs(inst.bosses) do
            if not placed[boss] then table.insert(report.wingless, inst.name .. ": " .. boss.name) end
        end
        inst.wingList = wings
    end
end

-- Instances with wings become one entry per wing, keyed instanceID * 1000 + n
-- (never a real instance ID), each with its parent's ID, its subzones (so the
-- widget can tell where you are) and only its own bosses. Bosses that only the
-- client lists (no AtlasLoot entry, so no known wing) are left out of wings;
-- their kills still show in the widget as extra bosses. Forever's duplicate
-- entries aren't wings: they have no subzones of their own.
local entries = {}
for _, id in ipairs(ids) do
    local inst = instances[id]
    local wings = {}
    if not inst.forever then
        for _, wing in ipairs(inst.wingList) do
            if wing.areas then table.insert(wings, wing) end
        end
    end
    if #wings > 1 then
        for n, wing in ipairs(wings) do
            table.insert(entries, {
                id = id * 1000 + n, parent = id, name = wing.name, raid = inst.raid,
                level = wing.level or inst.level, areas = wing.areas, bosses = wing.bosses,
            })
        end
    else
        table.insert(entries, inst)
    end
end

-- Bosses in the order you meet them, as DungeonJournal lists them (AtlasLoot
-- mostly follows its map numbers). By entry name; a boss not listed stays
-- right after the listed one it followed in AtlasLoot's order (summons go
-- last in the window anyway). Entries not here keep AtlasLoot's order.
local ROUTE = {
    ["Alcaz Prison"] = { "Overseer Wrex", "The Questioner", "Tidemistress Ca'zass", "Katerina the Cleaner", "Blazeroar" },
    ["Blackfathom Deeps"] = { "Ghamoo-ra", "Lady Sarevess", "Gelihast", "Lorgus Jett", "Old Serra'kis", "Twilight Lord Kelris", "Aku'mai" },
    ["Blackmaw Hold"] = { "Impaan the Imprisoner", "Bonesnout the Unbroken", "Moontouched Wanderer", "Gortek the Apprentice", "Tunnelweb Matriarch", "Withermaw", "Elder Shaman Bloodmane", "Blackmaw Behemoth", "Unbound Spirit", "Varrox Bleakhoof" },
    ["Blackrock Depths"] = { "High Interrogator Gerstahn", "Lord Roccor", "Houndmaster Grebmar", "Pyromancer Loregrain", "Fineous Darkvire", "Warder Stilgiss", "Lord Incendius", "Bael'Gar", "General Angerforge", "Golem Lord Argelmach", "Hurley Blackbreath", "Phalanx", "Ribbly Screwspigot", "Plugger Spazzring", "Ambassador Flamelash", "Panzor the Invincible", "The Seven", "Magmus", "Princess Moira Bronzebeard", "Emperor Dagran Thaurissan" },
    ["City of Dalaran"] = { "Atrexis the Grave Knight", "Arcane Anomaly", "Fel Ancient", "Unstable Sentinel", "Mana Devourer", "Arcanic Enigma", "Lyn the Ignored", "Shade of the Archmage" },
    ["Deadmines"] = { "Rhahk'Zor", "Miner Johnson", "Sneed's Shredder", "Sneed", "Gilnid", "Mr. Smite", "Captain Greenskin", "Edwin VanCleef", "Cookie" },
    ["Dire Maul: North"] = { "Guard Mol'dar", "Stomper Kreeg", "Guard Fengus", "Guard Slip'kik", "Captain Kromcrush", "Cho'Rush the Observer", "King Gordok", "Gordok Tribute Chest", "Knot Thimblejack's Cache" },
    ["Shadowfang Keep"] = { "Rethilgore", "Fel Steed / Shadow Charger", "Razorclaw the Butcher", "Baron Silverlaine", "Commander Springvale", "Odo the Blindwatcher", "Deathsworn Captain", "Arugal's Voidwalker", "Fenrus the Devourer", "Wolf Master Nandos", "Archmage Arugal" },
    ["Dire Maul: West"] = { "Tendris Warpwood", "Tsu'zee", "Magister Kalendris", "Illyanna Ravenoak", "Immol'thar", "Prince Tortheldrin", "Lord Hel'nurath" },
    -- The raids, in the order the game's journal lists them. Hyjal: Bandalar
    -- opens and The Wild King ends it (world-first clear, 2026-12-10); the
    -- middle can be done in other orders. Barrow Deeps: the first five are
    -- open, the last three sit behind the Brooch of the Wardens door, and
    -- Umbrinoth (optional) behind Sonya.
    ["Hyjal Summit"] = { "Bandalar", "Ancient of Decay", "Time-Lost Battalion", "Sylvestris Dusksong", "Old Gloomlurker", "Gharalis the Abyssal", "Kathris the Haunted", "Anara Chillwind", "Elder Minderel", "Tracker Stillwind", "Council of Thorns", "Nythus the Dreambound", "The Wild King" },
    ["The Barrow Deeps"] = { "Chillhowl", "Elder Tangleclaw", "Khalith the Dreadspinner", "Well of Sorrow", "Amethrax", "Del'lynar Songwood", "Ravus and Darlissa", "Sonya Darkhallow", "Umbrinoth" },
    ["Gnomeregan"] = { "Grubbis", "Viscous Fallout", "Electrocutioner 6000", "Crowd Pummeler 9-60", "Mekgineer Thermaplugg", "Dark Iron Ambassador" },
    ["Krol'dok Stronghold"] = { "Slavecrusher Grox", "Twilight Commander Zarmok", "War Handler Ashka", "Nar'gurk", "Bossman Toof", "Kroog", "Overlord Mugg" },
    ["Lower Blackrock Spire"] = { "Spirestone Butcher", "Spirestone Battle Lord", "Spirestone Lord Magus", "Highlord Omokk", "Shadow Hunter Vosh'gajin", "War Master Voone", "Mother Smolderweb", "Crystal Fang", "Urok Doomhowl", "Bannok Grimaxe", "Burning Felguard", "Quartermaster Zigris", "Halycon", "Gizrul the Slavener", "Ghok Bashguud", "Overlord Wyrmthalak" },
    ["Ragefire Chasm"] = { "Oggleflint", "Taragaman the Hungerer", "Jergosh the Invoker", "Bazzalan" },
    ["Razorfen Downs"] = { "Tuten'kash", "Plaguemaw the Rotting", "Mordresh Fire Eye", "Glutton", "Ragglesnout", "Amnennar the Coldbringer" },
    ["Razorfen Kraul"] = { "Roogug", "Aggem Thorncurse", "Death Speaker Jargba", "Overlord Ramtusk", "Agathelos the Raging", "Charlga Razorflank", "Blind Hunter", "Earthcaller Halmgar" },
    ["Scholomance"] = { "Kirtonos the Herald", "Jandice Barov", "Rattlegore", "Marduk Blackpool", "Vectus", "Ras Frostwhisper", "Instructor Malicia", "Doctor Theolen Krastinov", "Lorekeeper Polkelt", "The Ravenian", "Lord Alexei Barov", "Lady Illucia Barov", "Darkmaster Gandling", "Death Knight Darkreaver" },
    ["Stormwind Stockade"] = { "Targorr the Dread", "Kam Deepfury", "Hamhock", "Dextren Ward", "Bazil Thredd", "Bruegal Ironknuckle" },
    ["Sunken Temple"] = { "Balcony Minibosses", "Atal'alarion", "Jammal'an the Prophet", "Ogom the Wretched", "Dreamscythe & Weaver", "Morphaz & Hazzas", "Shade of Eranikus", "Avatar of Hakkar" },
    ["The Drowned City"] = { "Zul'Alai", "Var'Taka", "Primeval Elemental", "Captain Dreadrise", "Deathless Guardians", "Gill", "Umbra", "\"Pyromancer\" Braxton", "Min'loth the Serpent" },
    ["Ruins of Lordaeron"] = { "The Baron", "Witherfang", "Viktor the Vile", "The Abandoned", "Bjork", "Rath'mael", "Lordaeron Captain" },
    ["Uldaman"] = { "Revelosh", "The Lost Dwarves", "Ironaya", "Obsidian Sentinel", "Ancient Stone Keeper", "Galgann Firehammer", "Grimlok", "Archaedas" },
    ["Zul'Farrak"] = { "Theka the Martyr", "Antu'sul", "Witch Doctor Zum'rah", "Nekrum Gutchewer", "Shadowpriest Sezz'ziz", "Sergeant Bly", "Hydromancer Velratha", "Gahz'rilla", "Zerillis", "Dustwraith", "Chief Ukorz Sandscalp" },
}
for _, inst in ipairs(entries) do
    local route = ROUTE[inst.name]
    if route then
        local rank, last = {}, 0
        for i, name in ipairs(route) do rank[name] = i end
        for i, boss in ipairs(inst.bosses) do
            if rank[boss.name] then last = rank[boss.name] end
            boss.routeRank = rank[boss.name] or (last + i / 1000) -- unlisted: just after its predecessor
        end
        table.sort(inst.bosses, function(a, b) return a.routeRank < b.routeRank end)
    end
end

-- Bosses shown under the game's name for the fight, where it isn't the
-- creature's (2026-12-14 hotfix). Renamed last: loot, portraits and order
-- above still go by the creature's name.
local GAME_NAMES = {
    ["Hyjal Summit"] = {
        ["Sylvestris Dusksong"] = "Sylvestris and Stormwraith",
        ["Elder Minderel"] = "The Restoration of Ala'ro",
        ["Anara Chillwind"] = "Priestess of the Eclipse",
    },
}
for _, inst in ipairs(entries) do
    local names = GAME_NAMES[inst.name]
    for _, boss in ipairs(names and inst.bosses or {}) do
        boss.name = names[boss.name] or boss.name
    end
end

-- A raid's trash, last: what the mobs between its bosses drop. Not a fight:
-- optional, so it never shows in the widget or holds a clear open.
for _, inst in ipairs(entries) do
    if inst.trash and #inst.trash > 0 then
        table.insert(inst.bosses, { name = "Trash", trash = true, encounters = {}, loot = inst.trash })
    end
end

local out = { HEADER:format(build, atlasLootVersion), "local _, ns = ...", "", "ns.INSTANCES = {" }
for _, inst in ipairs(entries) do
    table.insert(out, ("    [%d] = {"):format(inst.id))
    table.insert(out, ("        name = %s,"):format(Quote(inst.name)))
    if inst.parent then table.insert(out, ("        parent = %d, -- a wing"):format(inst.parent)) end
    if inst.areas then table.insert(out, ("        areas = %s, -- its subzones"):format(List(inst.areas))) end
    if inst.raid then table.insert(out, "        raid = true,") end
    if inst.size then table.insert(out, ("        size = %d, -- players"):format(inst.size)) end
    if inst.forever then table.insert(out, "        forever = true,") end
    if inst.lootPending then table.insert(out, "        lootPending = true, -- Forever's loot not known yet") end
    if inst.level then table.insert(out, ("        level = %s,"):format(List(inst.level))) end
    table.insert(out, "        bosses = {")
    for _, boss in ipairs(inst.bosses) do
        local fields = { ("name = %s"):format(Quote(boss.name)) }
        if #boss.encounters > 0 then table.insert(fields, "encounters = " .. List(boss.encounters)) end
        -- Who drops what, in a boss folded from several (Ring of Law): every
        -- item named, the boss's own loot under its own name.
        -- An item more than one of them drops (the dragon pairs share theirs)
        -- isn't anyone's; written only when at least two names remain.
        if boss.sources then
            local parts, names = {}, {}
            for _, id in ipairs(boss.loot or {}) do
                local from, count = boss.name, 0
                for name in pairs(boss.sources[id] or {}) do from, count = name, count + 1 end
                if count <= 1 then
                    table.insert(parts, ("[%d] = %s"):format(id, Quote(from)))
                    names[from] = true
                end
            end
            local distinct = 0
            for _ in pairs(names) do distinct = distinct + 1 end
            if distinct >= 2 then table.insert(fields, "from = { " .. table.concat(parts, ", ") .. " }") end
        end
        if boss.parts then
            local parts = {}
            for n = 1, #PAIRS[boss.name] do table.insert(parts, List(boss.parts[n] or {})) end
            table.insert(fields, "parts = { " .. table.concat(parts, ", ") .. " }")
        end
        -- (npc IDs aren't written: nothing in game reads them.)
        if DIES_AS[boss.name] then
            local quoted = {}
            for _, name in ipairs(DIES_AS[boss.name]) do table.insert(quoted, (Quote(name))) end
            table.insert(fields, "diesAs = { " .. table.concat(quoted, ", ") .. " }")
        end
        if boss.display then table.insert(fields, "display = " .. boss.display) end
        if boss.rare then table.insert(fields, "rare = true") end
        local kind = SUMMON_KIND[boss.name]
        if OPTIONAL[boss.name] or BONUS[boss.name] or boss.summon or boss.trash or kind then table.insert(fields, "optional = true") end
        if boss.trash then table.insert(fields, "trash = true") end
        if BONUS[boss.name] then table.insert(fields, "bonus = true") end
        if LOOT_PARTIAL[inst.id] and LOOT_PARTIAL[inst.id][boss.name] then table.insert(fields, "lootPartial = true") end -- more loot may come
        if boss.summon or kind then table.insert(fields, "summon = true") end
        if kind then table.insert(fields, ("summonKind = %q"):format(kind)) end
        if ERRAND[boss.name] then table.insert(fields, "errand = true") end
        if FACTION_ONLY[boss.name] then table.insert(fields, ("faction = %q"):format(FACTION_ONLY[boss.name])) end
        table.insert(out, "            { " .. table.concat(fields, ", ") .. " },")
    end
    table.insert(out, "        },")
    table.insert(out, "    },")
end
table.insert(out, "}")
-- Kill events Lewt ignores (SKIP, and the events for a whole instance): not
-- bosses on Forever, so not "extra" kills on the widget either.
do
    local ids = {}
    for id in pairs(SKIP) do table.insert(ids, id) end
    for id in pairs(wholeInstance) do if not SKIP[id] then table.insert(ids, id) end end
    for id in pairs(sodEncounters) do if not SKIP[id] and not wholeInstance[id] then table.insert(ids, id) end end
    table.sort(ids)
    local parts = {}
    for _, id in ipairs(ids) do table.insert(parts, ("[%d] = true"):format(id)) end
    table.insert(out, "")
    table.insert(out, "-- Kill events that aren't bosses on Forever (or are a whole raid's): ignored, not shown as extra kills.")
    table.insert(out, "ns.IGNORED_ENCOUNTERS = { " .. table.concat(parts, ", ") .. " }")
end
table.insert(out, [[

-- Encounter ID -> { data ID, { boss indexes } }, built once at load. One
-- kill event can cover several bosses (The Lost Dwarves). The data ID is the
-- entry's key: an instance ID, or a wing's.
ns.ENCOUNTER_INDEX = {}
-- Encounter ID -> which half of a pair it kills (Morphaz & Hazzas).
ns.ENCOUNTER_PART = {}
-- Instance ID -> its wings' data IDs, for instances split into wings.
ns.WINGS = {}
for dataID, instance in pairs(ns.INSTANCES) do
    for index, boss in ipairs(instance.bosses) do
        for _, encounterID in ipairs(boss.encounters or {}) do
            local hit = ns.ENCOUNTER_INDEX[encounterID] or { dataID, {} }
            table.insert(hit[2], index)
            ns.ENCOUNTER_INDEX[encounterID] = hit
        end
        for part, ids in ipairs(boss.parts or {}) do
            for _, encounterID in ipairs(ids) do ns.ENCOUNTER_PART[encounterID] = part end
        end
    end
    if instance.parent then
        ns.WINGS[instance.parent] = ns.WINGS[instance.parent] or {}
        table.insert(ns.WINGS[instance.parent], dataID)
    end
end
for _, wings in pairs(ns.WINGS) do table.sort(wings) end
]])

local loot = { HEADER:format(build, atlasLootVersion), "-- [data ID] = { [boss index] = { item IDs } }, in Data/Instances.lua's order.", "local _, ns = ...", "", "ns.LOOT = {" }
for _, inst in ipairs(entries) do
    table.insert(loot, ("    [%d] = { -- %s"):format(inst.id, inst.name))
    for _, boss in ipairs(inst.bosses) do
        table.insert(loot, "        " .. List(boss.loot) .. ",")
    end
    table.insert(loot, "    },")
end
table.insert(loot, "}")

local function Write(path, lines)
    local file = assert(io.open(path, "w"))
    file:write(table.concat(lines, "\n"), "\n")
    file:close()
end

Write("Data/Instances.lua", out)
Write("Data/Loot.lua", loot)

-- Tokens: AtlasLoot's list of items that lead to more items (a book half to
-- the whole book and its plans, a quest item to its rewards, a token to the
-- class items it buys), from AtlasLootClassic/Data/Token.lua's Classic
-- table. Only items Lewt's loot has. Each entry keeps item IDs, 0 (a new
-- line) and "CLASS_<CLASS>" (a class icon); counts and profession spells
-- are left out.
local tokens = {}
do
    local inLoot = {}
    for _, inst in ipairs(entries) do
        for _, boss in ipairs(inst.bosses) do
            for _, id in ipairs(boss.loot) do inLoot[id] = true end
        end
    end
    local handle = io.open(addonsDir .. "/AtlasLootClassic/Data/Token.lua", "r")
    local source = handle and handle:read("a") or ""
    if handle then handle:close() end
    local classic = source:match("TOKEN_DATA%.CLASSIC = (%b{})") or ""
    local icons = setmetatable({}, { __index = function(_, class) return "CLASS_" .. class end })
    -- Every entry, by item ID: its { ... } list, or another entry's ID it
    -- points to (a Darkmoon card: "Ace of Warlords" -> the Warlords Deck's).
    local bodies, refs = {}, {}
    for idText, body in classic:gmatch("%[(%d+)%]%s*=%s*(%b{})") do bodies[tonumber(idText)] = body end
    for idText, ref in classic:gmatch("%[(%d+)%]%s*=%s*(%d+)%s*,") do refs[tonumber(idText)] = tonumber(ref) end
    for id in pairs(inLoot) do
        local body = bodies[id] or (refs[id] and bodies[refs[id]])
        if body then
            local chunk = load("return " .. body, "token", "t", { ICONS = icons })
            local ok, list = pcall(chunk or error)
            if ok and type(list) == "table" then
                local keep = {}
                for _, v in ipairs(list) do
                    if type(v) == "table" then v = v[1] end -- { itemID, count }
                    if type(v) == "number" or (type(v) == "string" and v:find("^CLASS_")) then
                        table.insert(keep, v)
                    end
                end
                -- Worth a drawer only if it shows something besides itself.
                local other = false
                for _, v in ipairs(keep) do other = other or (v ~= 0 and v ~= id) end
                if other then tokens[id] = keep end
            end
        end
    end
end
local tokenLines = { HEADER:format(build, atlasLootVersion),
    "-- [item ID] = { item IDs; 0 starts a new line; \"CLASS_<CLASS>\" a class icon }", "local _, ns = ...", "", "ns.TOKENS = {" }
local tokenIDs = {}
for id in pairs(tokens) do table.insert(tokenIDs, id) end
table.sort(tokenIDs)
for _, id in ipairs(tokenIDs) do
    local parts = {}
    for _, v in ipairs(tokens[id]) do table.insert(parts, type(v) == "string" and ("%q"):format(v) or tostring(v)) end
    table.insert(tokenLines, ("    [%d] = { %s },"):format(id, table.concat(parts, ", ")))
end
table.insert(tokenLines, "}")
-- Item sets that Lewt's loot has pieces of, from AtlasLoot's item set list
-- (AtlasLootClassic/Data/ItemSet.lua, Classic table): every piece, so a
-- set item's drawer can show the rest of its set.
local sets = {}
do
    local inLoot = {}
    for _, inst in ipairs(entries) do
        for _, boss in ipairs(inst.bosses) do
            for _, id in ipairs(boss.loot) do inLoot[id] = true end
        end
    end
    local handle = io.open(addonsDir .. "/AtlasLootClassic/Data/ItemSet.lua", "r")
    local source = handle and handle:read("a") or ""
    if handle then handle:close() end
    local classic = source:match("ITEM_SET_DATA_RAW%.CLASSIC = (%b{})") or ""
    for setText, body in classic:gmatch("%[(%d+)%]%s*=%s*(%b{})") do
        local chunk = load("return " .. body, "set", "t", {})
        local ok, data = pcall(chunk or error)
        local pieces = ok and type(data) == "table" and type(data[1]) == "table" and data[1] or {}
        local touched = false
        for _, id in ipairs(pieces) do touched = touched or inLoot[id] == true end
        if touched and #pieces > 1 then sets[tonumber(setText)] = pieces end
    end
end
table.insert(tokenLines, "")
table.insert(tokenLines, "-- [set ID] = { its pieces' item IDs }, for sets Lewt's loot has pieces of.")
table.insert(tokenLines, "ns.SETS = {")
local setIDs = {}
for id in pairs(sets) do table.insert(setIDs, id) end
table.sort(setIDs)
for _, id in ipairs(setIDs) do
    table.insert(tokenLines, ("    [%d] = %s,"):format(id, List(sets[id])))
end
table.insert(tokenLines, "}")
Write("Data/Tokens.lua", tokenLines)

-- PvP ------------------------------------------------------------------------------
-- Forever's honor gear (its own class sets, armour, weapons, mounts) and the
-- battlegrounds' reputation rewards, from AtlasLoot's PvP module, each per
-- faction. Set pieces come from AtlasLoot's item sets for Forever (it re-uses
-- set IDs with its own items). Battleground rewards keep only the highest
-- level's version where an item comes in several.
do
    local function ReadFile(path)
        local handle = io.open(path, "r")
        if not handle then return "" end
        local text = handle:read("a")
        handle:close()
        return text
    end
    local source = ReadFile(addonsDir .. "/AtlasLootClassic_PvP/data.lua")
    local env = setmetatable({
        ALLIANCE_DIFF = "Alliance", HORDE_DIFF = "Horde", NORMAL_DIFF = "Normal", LOAD_DIFF = "Alliance",
        CL_DRUID = "DRUID", CL_HUNTER = "HUNTER", CL_MAGE = "MAGE", CL_PALADIN = "PALADIN", CL_PRIEST = "PRIEST",
        CL_ROGUE = "ROGUE", CL_SHAMAN = "SHAMAN", CL_WARLOCK = "WARLOCK", CL_WARRIOR = "WARRIOR",
        AL = setmetatable({}, { __index = function(_, k) return k end }),
        ALIL = setmetatable({}, { __index = function(_, k) return k end }),
        _G = setmetatable({}, { __index = function(_, k) return k end }),
        private = {}, PVP_RANKS = { ranks = true },
    }, { __index = function() return nil end })
    local function Table(key)
        local body = source:match('data%["' .. key .. '"%]%s*=%s*(%b{})')
        if not body then return nil end
        local chunk = load("return " .. body, key, "t", env)
        local ok, value = pcall(chunk or error)
        return ok and value or nil
    end
    -- topOnly: where rows come in level brackets ("50 - 59", "60"), only the
    -- last (highest) bracket's.
    local function IDs(rows, topOnly)
        local list, seen, bracket, top = {}, {}, nil, nil
        for _, row in ipairs(rows or {}) do
            if type(row) == "table" and type(row[2]) == "string" and type(row[4]) == "string" then top = row[4] end
        end
        for _, row in ipairs(rows or {}) do
            if type(row) == "table" then
                if type(row[2]) == "string" and type(row[4]) == "string" then bracket = row[4] end
                local id = row[2]
                if type(id) == "number" and id > 0 and not seen[id] and (not topOnly or not bracket or bracket == top) then
                    seen[id] = true
                    table.insert(list, id)
                end
            end
        end
        return list
    end
    local function Sides(item, keep60)
        return { Alliance = IDs(item.Alliance or item.Normal, keep60), Horde = IDs(item.Horde or item.Normal, keep60) }
    end

    local pvp = { classes = {}, sets = {}, armor = {}, battlegrounds = {} }
    for _, class in ipairs((Table("ForeverSets") or {}).items or {}) do
        if class.name then -- (a list of ranks follows the classes)
            table.insert(pvp.classes, class.name)
            pvp.sets[class.name] = Sides(class)
        end
    end
    for _, kind in ipairs((Table("ForeverArmor") or {}).items or {}) do
        if kind.name then pvp.armor[kind.name] = Sides(kind) end
    end
    local weapons = Table("ForeverWeapons")
    pvp.weapons = weapons and weapons.items[1] and Sides(weapons.items[1]) or { Alliance = {}, Horde = {} }
    local mounts = Table("ForeverMounts")
    pvp.mounts = mounts and mounts.items[1] and Sides(mounts.items[1]) or { Alliance = {}, Horde = {} }
    for _, bg in ipairs({ { "WarsongGulch", "Warsong Gulch" }, { "ArathiBasin", "Arathi Basin" }, { "AlteracValley", "Alterac Valley" } }) do
        -- By reputation, Exalted (8) down to Friendly (5): the best first,
        -- as the loot puts epics over blues. Each item keeps the standing it needs.
        local all = { name = bg[2], Alliance = {}, Horde = {}, standing = {} }
        local seen = { Alliance = {}, Horde = {} }
        local levels = {}
        for _, level in ipairs((Table(bg[1]) or {}).items or {}) do
            local standing = tonumber(tostring(level.name):match("(%d+)$"))
            if standing then table.insert(levels, { standing = standing, sides = Sides(level, true) }) end
        end
        table.sort(levels, function(a, b) return a.standing > b.standing end)
        for _, level in ipairs(levels) do
            for _, side in ipairs({ "Alliance", "Horde" }) do
                for _, id in ipairs(level.sides[side]) do
                    if not seen[side][id] then
                        seen[side][id] = true
                        table.insert(all[side], id)
                        all.standing[id] = all.standing[id] or level.standing
                    end
                end
            end
        end
        table.insert(pvp.battlegrounds, all)
    end

    -- Forever's item sets: the second Classic table in AtlasLoot's ItemSet.lua.
    local itemSets = ReadFile(addonsDir .. "/AtlasLootClassic/Data/ItemSet.lua")
    local foreverBlock = itemSets:match("WOW_PROJECT_CAMELOT then%s*ITEM_SET_DATA_RAW%.CLASSIC = (%b{})") or ""
    local setPieces, setNames = {}, {}
    for line in foreverBlock:gmatch("[^\n]+") do
        local id, pieces, name = line:match("%[(%d+)%]%s*=%s*{%s*(%b{}).-%-%-%s*(.-)%s*$")
        if id then
            local ids = {}
            for piece in pieces:gmatch("%d+") do table.insert(ids, tonumber(piece)) end
            setPieces[tonumber(id)] = ids
            setNames[tonumber(id)] = name:gsub("'$", "") -- (one has a stray quote)
        end
    end

    local lines = { HEADER:format(build, atlasLootVersion), "local _, ns = ...", "",
        "-- Forever's honor gear and the battlegrounds' rewards, per faction.", "ns.PVP = {" }
    local function Side(sides)
        return ("{ Alliance = %s, Horde = %s }"):format(List(sides.Alliance), List(sides.Horde))
    end
    table.insert(lines, "    classes = { " .. table.concat((function()
        local q = {}
        for _, c in ipairs(pvp.classes) do table.insert(q, ("%q"):format(c)) end
        return q
    end)(), ", ") .. " },")
    table.insert(lines, "    -- [class] = its sets' IDs (rare first, then epic)")
    table.insert(lines, "    sets = {")
    for _, c in ipairs(pvp.classes) do table.insert(lines, ("        %s = %s,"):format(c, Side(pvp.sets[c]))) end
    table.insert(lines, "    },")
    table.insert(lines, "    setPieces = {")
    local used = {}
    for _, c in ipairs(pvp.classes) do
        for _, side in ipairs({ "Alliance", "Horde" }) do
            for _, id in ipairs(pvp.sets[c][side]) do used[id] = true end
        end
    end
    local usedIDs = {}
    for id in pairs(used) do if setPieces[id] then table.insert(usedIDs, id) end end
    table.sort(usedIDs)
    for _, id in ipairs(usedIDs) do
        table.insert(lines, ("        [%d] = { name = %s, items = %s },"):format(id, Quote(setNames[id] or ""), List(setPieces[id])))
    end
    table.insert(lines, "    },")
    table.insert(lines, "    armor = {")
    for _, kind in ipairs({ "Plate", "Mail", "Leather", "Cloth", "Misc" }) do
        if pvp.armor[kind] then table.insert(lines, ("        %s = %s,"):format(kind, Side(pvp.armor[kind]))) end
    end
    table.insert(lines, "    },")
    -- Armour only some classes may use (the class's own wrists and belts:
    -- Premier Magus Cuffs are a mage's), from the game's item data: the
    -- classes as a mask, bit (class ID - 1). Items any class may use are
    -- left out.
    if itemCsv then
        local masks, names = {}, {}
        local epicWaist = {} -- epic wrists and belts, upgraded with a seal (Rank 8)
        for _, row in ipairs(ReadCsv(itemCsv)) do
            local id = tonumber(row.ID)
            if id then
                masks[id], names[id] = tonumber(row.AllowableClass), row.Display_lang
                local slot = row.InventoryType
                if row.OverallQualityID == "4" and (slot == "6" or slot == "9") then table.insert(epicWaist, id) end
            end
        end
        table.sort(epicWaist)
        local ALL = 1 + 2 + 4 + 8 + 16 + 64 + 128 + 256 + 1024 -- the nine classes
        local restricted = {}
        for _, kind in ipairs({ "Plate", "Mail", "Leather", "Cloth", "Misc" }) do
            for _, side in ipairs({ "Alliance", "Horde" }) do
                for _, id in ipairs(pvp.armor[kind] and pvp.armor[kind][side] or {}) do
                    local mask = masks[id]
                    if mask and mask > 0 and (mask & ALL) ~= ALL then restricted[id] = mask & ALL end
                end
            end
        end
        local ids = {}
        for id in pairs(restricted) do table.insert(ids, id) end
        table.sort(ids)
        local parts = {}
        for _, id in ipairs(ids) do table.insert(parts, ("[%d] = %d"):format(id, restricted[id])) end
        table.insert(lines, "    allowed = { " .. table.concat(parts, ", ") .. " },")

        -- Each class set's own wrists and belt (no set bonus, so not in the
        -- set's list): the armour piece sharing the set's material word,
        -- "Premier Satin Cuffs" with the "Premier Satin ..." set. By the
        -- set's first (rare) tier's ID.
        local function Word(id)
            local name = names[id] or ""
            return name:match("^Premier Champion's (%S+)") or name:match("^Premier (%S+)")
        end
        local extras = {}
        for _, class in ipairs(pvp.classes) do
            for _, side in ipairs({ "Alliance", "Horde" }) do
                local setFor = {}
                for _, setID in ipairs(pvp.sets[class] and pvp.sets[class][side] or {}) do
                    local word = setPieces[setID] and Word(setPieces[setID][1])
                    if word and not setFor[word] then setFor[word] = setID end
                end
                local function Pair(id, word)
                    local setID = setFor[word or ""]
                    if setID then
                        extras[setID] = extras[setID] or {}
                        table.insert(extras[setID], id)
                    end
                end
                for _, kind in ipairs({ "Plate", "Mail", "Leather", "Cloth" }) do
                    for _, id in ipairs(pvp.armor[kind] and pvp.armor[kind][side] or {}) do Pair(id, Word(id)) end
                end
                -- and their epic versions (AtlasLoot leaves them out), by the
                -- Rank 8 title: "Premier Knight-Captain's Satin Cuffs" (Alliance),
                -- "Premier Legionnaire's Satin Cuffs" (Horde).
                local title = side == "Alliance" and "Knight%-Captain" or "Legionnaire"
                for _, id in ipairs(epicWaist) do
                    Pair(id, (names[id] or ""):match("^Premier " .. title .. "'s (%S+)"))
                end
            end
        end
        local setIDs = {}
        for id in pairs(extras) do table.insert(setIDs, id) end
        table.sort(setIDs)
        table.insert(lines, "    extras = {")
        for _, id in ipairs(setIDs) do table.insert(lines, ("        [%d] = %s,"):format(id, List(extras[id]))) end
        table.insert(lines, "    },")
    end
    table.insert(lines, "    weapons = " .. Side(pvp.weapons) .. ",")
    table.insert(lines, "    mounts = " .. Side(pvp.mounts) .. ",")
    table.insert(lines, "    battlegrounds = {")
    for _, bg in ipairs(pvp.battlegrounds) do
        local standing, ids = {}, {}
        for id in pairs(bg.standing) do table.insert(ids, id) end
        table.sort(ids)
        for _, id in ipairs(ids) do table.insert(standing, ("[%d] = %d"):format(id, bg.standing[id])) end
        table.insert(lines, ("        { name = %s, Alliance = %s, Horde = %s,"):format(Quote(bg.name), List(bg.Alliance), List(bg.Horde)))
        table.insert(lines, ("          standing = { %s } },"):format(table.concat(standing, ", ")))
    end
    table.insert(lines, "    },")
    table.insert(lines, "}")
    Write("Data/PvP.lua", lines)
    report.pvp = ("%d classes, %d sets, %d battlegrounds"):format(#pvp.classes, #usedIDs, #pvp.battlegrounds)
end

-- Tarnished Undermine Real ---------------------------------------------------------
-- What Forever's Real vendor sells (AtlasLoot's Collections module): the
-- items in its order, each with its price in Reals.
do
    local handle = io.open(addonsDir .. "/AtlasLootClassic_Collections/data.lua", "r")
    local source = handle and handle:read("a") or ""
    if handle then handle:close() end
    local body = source:match('data%["TarnishedUndermineReal"%]%s*=%s*(%b{})') or ""
    local lines = { HEADER:format(build, atlasLootVersion), "local _, ns = ...", "",
        "-- { item ID, price in Reals }, in the vendor's order.", "ns.REAL_VENDOR = {" }
    local count = 0
    for id, price in body:gmatch("{%s*%d+,%s*(%d+),%s*REAL_ID,%s*%[ATLASLOOT_IT_AMOUNT2%]%s*=%s*(%d+)%s*}") do
        table.insert(lines, ("    { %s, %s },"):format(id, price))
        count = count + 1
    end
    table.insert(lines, "}")
    Write("Data/Reals.lua", lines)
    report.reals = count
end

-- Report -------------------------------------------------------------------------------

local bossCount, itemCount = 0, 0
for _, inst in ipairs(entries) do
    for _, boss in ipairs(inst.bosses) do
        bossCount = bossCount + 1
        itemCount = itemCount + #boss.loot
    end
end
print(("Wrote %d entries (%d instances, wings split), %d bosses, %d loot entries."):format(#entries, #ids, bossCount, itemCount))
local function Section(title, list)
    if #list == 0 then return end
    table.sort(list)
    print(("\n%s (%d):"):format(title, #list))
    for _, line in ipairs(list) do print("  " .. line) end
end
print(("Client build %s, AtlasLoot %s."):format(build, atlasLootVersion))
print("PvP: " .. tostring(report.pvp))
print("Real vendor: " .. tostring(report.reals) .. " items")
print(("Portraits added: %d from creature caches, %d from overrides."):format(report.portraits.cache, report.portraits.override))
Section("Bosses still without a portrait (learned in game until a cache or override has them)", report.portraits.missing)
Section("Overrides a creature cache disagrees with (the cache wins; check the override)", report.portraits.conflicts)
Section("Raids left out until they're out on Forever (no Forever loot yet)", report.unreleased)
Section("Bosses in no hand-split wing (add them to MANUAL_WINGS)", report.wingless)
Section("AtlasLoot instances with no client instance", report.unmapped)
Section("Bosses with no kill event (can't be ticked off)", report.noKill)
Section("Client bosses AtlasLoot has no entry for (added without loot)", report.unmatched)
Section("Skipped kill events that name a boss (check SKIP: that boss would never tick)", report.skippedBoss)
