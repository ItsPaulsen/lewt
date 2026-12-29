-- Headless smoke test: loads Lewt against a stubbed WoW API
-- and plays through a run. It catches errors and wrong data shapes, not
-- visuals; the game is still the judge of how things look.
--
-- Run from the repo root: lua tests/smoke.lua

local failures = 0
local function Check(ok, message)
    if not ok then
        failures = failures + 1
        print("FAIL " .. message)
    end
end

-- Stubbed WoW API -------------------------------------------------------------

unpack = table.unpack
strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
CopyTable = function(t)
    local copy = {}
    for k, v in pairs(t) do copy[k] = type(v) == "table" and CopyTable(v) or v end
    return copy
end
print_ = print

local now = 1700000000
GetServerTime = function() return now end
GetTime = function() return now end
GetLocale = function() return "enUS" end
GetPhysicalScreenSize = function() return 2560, 1440 end
local subzone = ""
GetSubZoneText = function() return subzone end
issecretvalue = function() return false end
local playerLevel = 60
UnitClass = function() return "Mage", "MAGE", 8 end
UnitLevel = function() return playerLevel end
local units = {} -- unit token -> NPC name
UnitExists = function(unit) return units[unit] ~= nil end
UnitIsPlayer = function() return false end
local dead = {} -- unit token -> true once it's a corpse
UnitIsDead = function(unit) return dead[unit] == true end
UnitFactionGroup = function() return "Alliance", "Alliance" end
UNITDIESOTHER = "%s dies."
UnitName = function(unit) return units[unit] end

local money = 1000
GetMoney = function() return money end
-- Like Forever: no global GetCoinTextureString, only C_CurrencyInfo's.
C_CurrencyInfo = { GetCoinTextureString = function(c) return tostring(c) .. "c" end }

local instance = { inside = false, name = "Deadmines", id = 36 }
IsInInstance = function() return instance.inside, instance.inside and "party" or "none" end
GetInstanceInfo = function() return instance.name, "party", 1, "Normal", 5, 0, false, instance.id end

LOOT_ITEM_SELF = "You receive loot: %s."
LOOT_ITEM_SELF_MULTIPLE = "You receive loot: %sx%d."
INSTANCE_RESET_SUCCESS = "%s has been reset."

local Color = function(r, g, b) return { r = r, g = g, b = b, GetRGB = function() return r, g, b end } end
NORMAL_FONT_COLOR = Color(1, 0.82, 0)
HIGHLIGHT_FONT_COLOR = Color(1, 1, 1)
GREEN_FONT_COLOR = Color(0.1, 1, 0.1)
ITEM_QUALITY_COLORS = { [2] = Color(0, 1, 0), [3] = Color(0, 0.4, 1), [4] = Color(0.6, 0.2, 1) }
GameFontNormalSmall, GameFontHighlightSmall, GameFontDisableSmall = {}, {}, {}
UISpecialFrames = {}
SlashCmdList = {}

local itemCache = {}
C_Item = {
    GetItemInfo = function(id)
        id = tonumber(tostring(id):match("(%d+)"))
        if not itemCache[id] then return nil end
        local quality = (id == 279031 or id == 280603 or id == 18422) and 4 or 3 -- a Corrupted Helm, the moose, the Head: epic
        return "Item " .. id, "|Hitem:" .. id .. "|h[Item " .. id .. "]|h", quality, 20, 20, "Armor", "Cloth", 1, "", 134400, 1234,
            nil, nil, id == 8548 and 4 or 1 -- how it binds: 4 is a quest item
    end,
    GetItemNameByID = function(id) return itemCache[id] and ("Item " .. id) or nil end,
    GetItemIconByID = function() return 134400 end,
    GetItemQualityByID = function() return 3 end,
    RequestLoadItemDataByID = function(id) itemCache[id] = true end,
    -- A few items by class, as the game files them: (type, subtype, slot, class, subclass).
    GetItemInfoInstant = function(id)
        local known = {
            [19258] = { "Miscellaneous", "Junk", "", 15, 0 },      -- Ace of Warlords
            [11602] = { "Key", "Key", "", 13, 0 },                 -- Grim Guzzler Key
            [13502] = { "Weapon", "Staves", "INVTYPE_2HWEAPON", 2, 10 },
            [7724] = { "Armor", "Shields", "INVTYPE_SHIELD", 4, 6 },
            [17966] = { "Container", "Bag", "INVTYPE_BAG", 1, 0 },  -- Onyxia Hide Backpack
            [279031] = { "Miscellaneous", "Junk", "", 15, 0 },      -- Corrupted Helm of the Warden
            [18813] = { "Armor", "Miscellaneous", "INVTYPE_FINGER", 4, 0 }, -- Ring of Binding
            [16921] = { "Armor", "Cloth", "INVTYPE_HEAD", 4, 1 },
            [16939] = { "Armor", "Leather", "INVTYPE_HEAD", 4, 2 },
            [90001] = { "Weapon", "One-Handed Maces", "INVTYPE_WEAPON", 2, 4 }, -- a plain mace
            [90002] = { "Weapon", "One-Handed Maces", "INVTYPE_WEAPON", 2, 4 }, -- a healer's mace
            [277490] = { "Consumable", "Other", "", 0, 8 }, -- Scroll of the Saber
            [8548] = { "Consumable", "Other", "", 0, 8 }, -- Divino-matic Rod
            [8490] = { "Miscellaneous", "Companion Pets", "", 15, 2 }, -- Cat Carrier (Siamese)
            [90003] = { "Armor", "Leather", "INVTYPE_CHEST", 4, 2 }, -- healing leather, stats only
            [90011] = { "Armor", "Miscellaneous", "INVTYPE_FINGER", 4, 0 },
            [90012] = { "Armor", "Miscellaneous", "INVTYPE_FINGER", 4, 0 },
            [90013] = { "Armor", "Miscellaneous", "INVTYPE_FINGER", 4, 0 },
            [90014] = { "Armor", "Miscellaneous", "INVTYPE_FINGER", 4, 0 },
            [90015] = { "Armor", "Miscellaneous", "INVTYPE_FINGER", 4, 0 },
            [90016] = { "Armor", "Miscellaneous", "INVTYPE_FINGER", 4, 0 },
            [278477] = { "Weapon", "Staves", "INVTYPE_2HWEAPON", 2, 10 }, -- Sorlandris: Feral Combat
            [280455] = { "Armor", "Cloth", "INVTYPE_HEAD", 4, 1 },   -- Manaflare Crown (Tier 1, from 279031)
            [280451] = { "Armor", "Cloth", "INVTYPE_HAND", 4, 1 },   -- Manaflare hands
            [279040] = { "Miscellaneous", "Junk", "", 15, 0 },      -- Corrupted Boots of the Warden
            [280603] = { "Miscellaneous", "Mount", "", 15, 5 },     -- Gray Druid Moose Mount
            [18404] = { "Armor", "Miscellaneous", "INVTYPE_NECK", 4, 0 },    -- Onyxia Tooth Pendant
            [18403] = { "Armor", "Miscellaneous", "INVTYPE_FINGER", 4, 0 },  -- Dragonslayer's Signet
            [18406] = { "Armor", "Miscellaneous", "INVTYPE_TRINKET", 4, 0 }, -- Onyxia Blood Talisman
            [18422] = { "Quest", "Quest", "", 12, 0 },              -- Head of Onyxia
            [280894] = { "Armor", "Mail", "INVTYPE_FEET", 4, 3 },    -- Wildstalker's Greaves (Tier 1, from 279040)
        }
        local k = known[id]
        if not k then return id end
        return id, k[1], k[2], k[3], 134400, k[4], k[5]
    end,
}
INVTYPE_SHIELD, INVTYPE_2HWEAPON = "Off Hand", "Two-Hand"
local owned = {} -- item ID -> how many you have
C_Item.GetItemCount = function(id) return owned[id] or 0 end -- as this client has them
C_Item.IsEquippedItem = function() return false end
C_Map = {
    GetAreaInfo = function(id) return "Area " .. id end,
    -- A map position as world yards: 7000 yards across the map (about a
    -- zone's size), continent 0.
    GetWorldPosFromMapPos = function(_, v) return 0, { x = v.x * 7000, y = v.y * 7000 } end,
}
CreateVector2D = function(x, y) return { x = x, y = y } end
C_Timer = {
    After = function(_, fn) fn() end,
    NewTicker = function() return { Cancel = function() end } end,
}

-- Frames: every method exists; the ones the code reads back return sensible values.
local registry = {}
local function NewObject(kind, template)
    local object = { _scripts = {}, _shown = kind ~= "Frame", _text = "", _points = {} }
    -- Like the game: a FontString needs a font (a template, SetFontObject or
    -- SetFont) before SetText, or it errors with "Font not set".
    object._font = kind ~= "FontString" or template ~= nil
    local methods = {
        GetScript = function(self, name) return self._scripts[name] end,
        SetScript = function(self, name, fn) self._scripts[name] = fn end,
        Show = function(self)
            local was = self._shown
            self._shown = true
            if not was and self._scripts.OnShow then self._scripts.OnShow(self) end
        end,
        Hide = function(self)
            local was = self._shown
            self._shown = false
            if was and self._scripts.OnHide then self._scripts.OnHide(self) end
        end,
        SetShown = function(self, shown) if shown then self:Show() else self:Hide() end end,
        IsShown = function(self) return self._shown end,
        SetText = function(self, text)
            if not self._font then error("FontString:SetText(): Font not set", 2) end
            self._text = text
            if self._scripts.OnTextChanged then self._scripts.OnTextChanged(self) end
        end,
        GetText = function(self) return self._text end,
        GetFont = function() return "font", 12, "" end,
        GetPoint = function() return "TOP", nil, "TOP", 0, -140 end,
        GetEffectiveScale = function() return 1 end,
        GetHeight = function(self) return self._height or 100 end,
        SetHeight = function(self, h) self._height = h end,
        SetSize = function(self, w, h) self._width, self._height = w, h end,
        GetWidth = function(self) return self._width or 100 end,
        GetVerticalScroll = function() return 0 end,
        GetFrameLevel = function() return 1 end,
        RegisterEvent = function(self, event) registry[event] = registry[event] or {}; table.insert(registry[event], self) end,
        UnregisterAllEvents = function() end,
        CreateTexture = function() return NewObject("Texture") end,
        CreateFontString = function(_, _, _, template) return NewObject("FontString", template) end,
        CreateMaskTexture = function() return NewObject("MaskTexture") end,
        CreateAnimationGroup = function() return NewObject("AnimationGroup") end,
        CreateAnimation = function() return NewObject("Animation") end,
        IsPlaying = function(self) return self._playing == true end,
        Play = function(self) self._playing = true end,
        Stop = function(self) self._playing = false end,
        SetFontObject = function(self) self._font = true end,
        SetFont = function(self) self._font = true end,
        GetJustifyH = function() return "LEFT" end,
        GetJustifyV = function() return "MIDDLE" end,
        GetTextColor = function() return 1, 1, 1, 1 end,
        GetFontObject = function() return nil end,
        GetDisplayInfo = function() return 70001 end,
    }
    return setmetatable(object, { __index = function(_, key)
        -- Fields like _height are plain data: missing means nil, not a method.
        if type(key) == "string" and key:sub(1, 1) == "_" then return nil end
        return methods[key] or function() end
    end })
end
CreateFrame = function(kind) return NewObject(kind) end
UIParent = NewObject("Frame")
GameTooltip = NewObject("Frame")
SetPortraitTextureFromCreatureDisplayID = function() end
HandleModifiedItemClick = function() end

local function Fire(event, ...)
    for _, frame in ipairs(registry[event] or {}) do
        local handler = frame._scripts.OnEvent
        if handler then handler(frame, event, ...) end
    end
end

-- Load Lewt in its .toc order ---------------------------------------------------

local ns = {}
for line in io.lines("Lewt.toc") do
    if line ~= "" and not line:match("^#") then
        local path = line:gsub("\\", "/")
        local ok, err = pcall(assert(loadfile(path)), "Lewt", ns)
        Check(ok, "load " .. path .. ": " .. tostring(err))
    end
end

local printed = {}
ns.Print = function(text) table.insert(printed, text) end

Fire("ADDON_LOADED", "Lewt")
Check(LewtDB and LewtDB.shown == true, "saved settings get defaults")

-- A Deadmines run --------------------------------------------------------------

instance.inside = true
Fire("PLAYER_ENTERING_WORLD")
local run = ns.CurrentRun()
Check(run and run.instanceID == 36, "entering Deadmines starts a run")

Fire("ENCOUNTER_END", 2741, "Rhahk'Zor", 1, 5, 1)
Check(run.kills[ns.KillKey(36, 1)] ~= nil, "Rhahk'Zor's kill is recorded")
Check(ns.KillKey(36, 1) == "36:Rhahk'Zor", "kills are kept by boss name, so a reorder keeps them")
do -- a boss with no kill event is ticked off by its death line
    local shredder
    for index, boss in ipairs(ns.INSTANCES[36].bosses) do
        if boss.name == "Sneed's Shredder" then shredder = index end
    end
    Fire("CHAT_MSG_COMBAT_HOSTILE_DEATH", "Sneed's Shredder dies.")
    Check(shredder and run.kills[ns.KillKey(36, shredder)] ~= nil, "\"Sneed's Shredder dies.\" ticks him off")
    Check(ns.IsShown(ns.INSTANCES[36].bosses[shredder]), "so the widget shows him")
    for _, boss in ipairs(ns.INSTANCES[209].bosses) do
        if boss.name == "Sergeant Bly" then Check(boss.optional, "Sergeant Bly is an optional fight") end
    end
    local horse = ns.INSTANCES[33].bosses[2]
    Check(horse.name:find("Fel Steed") and not ns.IsShown(horse) and #ns.GetLoot(33, 2) > 0,
        "the horse in Shadowfang Keep isn't in the widget, its loot stays in the browser")
end
Fire("ENCOUNTER_END", 2741, "Rhahk'Zor", 1, 5, 0)
Fire("ENCOUNTER_END", 99999, "Mystery Boss", 1, 5, 1)
Check(#run.extra == 1, "an unknown boss kill is kept")

Fire("LOOT_OPENED")
money = money + 250
Fire("PLAYER_MONEY")
Fire("LOOT_CLOSED")
Check(run.money == 250, "coin looted with the loot window open counts")
money = money + 999
Fire("PLAYER_MONEY")
Check(run.money == 250, "vendor money doesn't count")

itemCache[273289] = true
Fire("CHAT_MSG_LOOT", "You receive loot: |cff1eff00|Hitem:273289::|h[Ogre Loincloth]|h|rx2.")
Check(run.itemValue == 2468, "a looted stack adds the whole stack's vendor value")

for _, id in ipairs({ 2742, 2743, 2745, 2744, 2747, 2746 }) do
    Fire("ENCOUNTER_END", id, "Boss", 1, 5, 1)
end
Check(run.completedAt ~= nil, "killing every tracked boss completes the run")

-- A boss this run already has dead dies again: the dungeon was reset, so a
-- new run starts with that kill.
Fire("ENCOUNTER_END", 2741, "Rhahk'Zor", 1, 5, 1)
local fresh = ns.CurrentRun()
Check(fresh ~= run and fresh.kills[ns.KillKey(36, 1)] ~= nil and fresh.completedAt == nil,
    "killing a dead boss again starts a new run with that kill")
ns.charDB.run = run -- back to the first run for the checks below

-- Leaving and coming back resumes; a reset starts over.
instance.inside = false
Fire("PLAYER_ENTERING_WORLD")
Check(ns.CurrentRun() == nil, "outside, there's no current run")
instance.inside = true
Fire("PLAYER_ENTERING_WORLD")
Check(ns.CurrentRun() == run, "coming back resumes the run")
instance.inside = false
Fire("PLAYER_ENTERING_WORLD")
Fire("CHAT_MSG_SYSTEM", "Deadmines has been reset.")
instance.inside = true
Fire("PLAYER_ENTERING_WORLD")
Check(ns.CurrentRun() ~= run, "after a reset, entering starts a new run")

-- A group member near you pulling starts your clock too.
do
    local fresh = ns.CurrentRun()
    fresh.startedAt = nil
    UnitAffectingCombat = function(unit) return unit == "party1" end
    UnitIsVisible = function(unit) return unit == "party1" end
    Fire("UNIT_FLAGS", "party2")
    Check(fresh.startedAt == nil, "a group member out of combat doesn't start the clock")
    Fire("UNIT_FLAGS", "party1")
    Check(fresh.startedAt ~= nil, "a group member near you pulling starts the clock")
    UnitAffectingCombat, UnitIsVisible = nil, nil
end

-- The leader's Lewt tells the group's other Lewts about a reset, hidden;
-- theirs starts over too. Its own message, coming back, changes nothing.
local sent = {}
C_ChatInfo = {
    RegisterAddonMessagePrefix = function() end,
    SendAddonMessage = function(prefix, message, channel) table.insert(sent, { prefix, message, channel }) end,
}
IsInGroup, IsInRaid = function() return true end, function() return false end
local partyRun = ns.charDB.run
instance.inside = false
Fire("PLAYER_ENTERING_WORLD")
Fire("CHAT_MSG_SYSTEM", "Deadmines has been reset.")
Check(sent[1] and sent[1][1] == "Lewt" and sent[1][2] == "reset:Deadmines" and sent[1][3] == "PARTY",
    "resetting in a group tells the party's Lewts, hidden")
partyRun.stale = nil
local savedPlayer = UnitName
UnitName = function(unit) if unit == "player" then return "Me" end return savedPlayer(unit) end
Fire("CHAT_MSG_ADDON", "Lewt", "reset:Deadmines", "PARTY", "Me-Realm")
Check(not partyRun.stale, "your own reset message coming back changes nothing")
Fire("CHAT_MSG_ADDON", "Lewt", "reset:Shadowfang Keep", "PARTY", "Leader-Realm")
Check(not partyRun.stale, "another instance's reset leaves your run alone")
Fire("CHAT_MSG_ADDON", "Lewt", "reset:Deadmines", "PARTY", "Leader-Realm")
Check(partyRun.stale, "the leader's reset of your instance starts your next entry over")
instance.inside = true
Fire("PLAYER_ENTERING_WORLD")
Check(ns.CurrentRun() ~= partyRun, "after the leader's reset, entering starts a new run")
IsInGroup, IsInRaid, UnitName = nil, nil, savedPlayer

-- Joining a run halfway: coming in, Lewt asks the group's Lewts; one inside
-- answers (whispered) with the start and the kills, and yours takes them.
do
    IsInGroup, IsInRaid = function() return true end, function() return false end
    sent = {}
    instance.inside = false
    Fire("PLAYER_ENTERING_WORLD")
    ns.charDB.run = nil -- someone else's run: you've never been here
    instance.inside = true
    Fire("PLAYER_ENTERING_WORLD")
    local mine = ns.CurrentRun()
    Check(sent[1] and sent[1][2] == "ask:36" and sent[1][3] == "PARTY", "coming in asks the group's Lewts")

    -- Another Lewt answers: started 20 minutes ago, VanCleef's first boss dead.
    local key = ns.KillKey(36, 1)
    Fire("CHAT_MSG_ADDON", "Lewt", ("run:36:0:%d"):format(now - 1200), "WHISPER", "Tank-Realm")
    Fire("CHAT_MSG_ADDON", "Lewt", ("kill:36:%d:%s"):format(now - 900, key), "WHISPER", "Tank-Realm")
    Check(mine.startedAt == now - 1200, "a run you join is timed from its first pull")
    Check(mine.kills[key] ~= nil, "bosses killed before you came are ticked")
    Check(mine.joined, "a run you joined partway is marked so")
    Fire("CHAT_MSG_ADDON", "Lewt", ("kill:36:%d:%s"):format(now - 5 * 3600, ns.KillKey(36, 2)), "WHISPER", "Tank-Realm")
    Check(mine.kills[ns.KillKey(36, 2)] == nil, "news from hours ago (before a reset) is left out")

    -- And you answer the next one in.
    sent = {}
    Fire("CHAT_MSG_ADDON", "Lewt", "ask:36", "PARTY", "Healer-Realm")
    local answered, kills = false, 0
    for _, m in ipairs(sent) do
        if m[2]:match("^run:36:") and m[3] == "WHISPER" then answered = true end
        if m[2]:match("^kill:36:") then kills = kills + 1 end
    end
    Check(answered and kills == 1, "a Lewt inside answers the next one in")
    Fire("CHAT_MSG_ADDON", "Lewt", "ask:999", "PARTY", "Healer-Realm")

    -- Finishing a run you joined: done, but no best time from it.
    local bestBefore = ns.db.best[36]
    for index in ipairs(ns.INSTANCES[36].bosses) do
        Fire("CHAT_MSG_ADDON", "Lewt", ("kill:36:%d:%s"):format(now - 60, ns.KillKey(36, index)), "WHISPER", "Tank-Realm")
    end
    Check(mine.completedAt ~= nil, "a joined run completes once every boss is dead")
    Check(ns.db.best[36] == bestBefore, "a joined run sets no best time")
    -- A finished run (likely an earlier copy's) isn't told to the next one in.
    sent = {}
    Fire("CHAT_MSG_ADDON", "Lewt", "ask:36", "PARTY", "Healer-Realm")
    Check(#sent == 0, "a finished run isn't sent to someone coming in")

    -- Stratholme: a friend's Lewt answers with its Living run, then you see
    -- the Undead wing's mobs. Undead is a run of its own, not finished.
    ns.charDB.run = nil
    instance.inside, instance.id, instance.name = true, 329, "Stratholme"
    Fire("PLAYER_ENTERING_WORLD")
    local strat = ns.CurrentRun()
    Fire("CHAT_MSG_ADDON", "Lewt", ("run:329:329001:%d"):format(now - 2000), "WHISPER", "Tank-Realm")
    for index in ipairs(ns.INSTANCES[329001].bosses) do
        Fire("CHAT_MSG_ADDON", "Lewt", ("kill:329:%d:%s"):format(now - 300, ns.KillKey(329001, index)), "WHISPER", "Tank-Realm")
    end
    Fire("CHAT_MSG_ADDON", "Lewt", ("kill:329:%d:%s"):format(now - 300, ns.KillKey(329002, 2)), "WHISPER", "Tank-Realm")
    Check(strat.kills[ns.KillKey(329002, 2)] == nil, "the group's kills in another wing aren't this run's")
    units.target = "Thuzadin Shadowcaster"
    Fire("PLAYER_TARGET_CHANGED")
    local undead = ns.CurrentRun()
    Check(undead ~= strat and undead.wing == 329002, "Undead mobs after Living kills start an Undead run")
    Check(undead.completedAt == nil and next(undead.kills) == nil and undead.startedAt == nil,
        "the Undead run starts clean: nothing finished, no kills, its clock waits for a fight")
    units.target = nil
    IsInGroup, IsInRaid = nil, nil
end

-- Portraits: a Forever boss with no display ID is learned from its nameplate.
instance.inside, instance.id, instance.name = true, 2974, "Blackmaw Hold"
Fire("PLAYER_ENTERING_WORLD")
-- Every Blackmaw Hold boss has one now, so one is made to lack it here.
local matriarch, savedDisplay
for _, boss in ipairs(ns.INSTANCES[2974].bosses) do
    if boss.name == "Tunnelweb Matriarch" then matriarch = boss end
end
Check(matriarch.display == 2424, "Tunnelweb Matriarch's portrait comes from the overrides")
savedDisplay, matriarch.display = matriarch.display, nil
local withermaw
for _, boss in ipairs(ns.INSTANCES[2974].bosses) do
    if boss.name == "Withermaw" then withermaw = boss end
end
Check(withermaw and withermaw.display == 140708, "Withermaw's portrait comes from the overrides")
Check(matriarch.display == nil and ns.PortraitFor(2974, matriarch) == nil, "Tunnelweb Matriarch starts without a portrait")
units.nameplate1 = "Tunnelweb Matriarch"
Fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
Check(ns.PortraitFor(2974, matriarch) == 70001, "Tunnelweb Matriarch's portrait is learned from its nameplate")
do -- the same sighting spots the rare, once
    local spottedRun, key = ns.CurrentRun(), nil
    for index, boss in ipairs(ns.INSTANCES[2974].bosses) do
        if boss == matriarch then key = ns.KillKey(2974, index) end
    end
    Check(spottedRun.spotted and spottedRun.spotted[key] ~= nil, "a rare seen on a nameplate is spotted")
end
matriarch.display = savedDisplay
Fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
units.nameplate1 = nil
do -- a rare whose name can't be read as its nameplate comes up (Stratholme)
    local function Rare()
        local run, id = ns.CurrentRun(), 329001
        for index, boss in ipairs(ns.INSTANCES[id].bosses) do
            if boss.name == "Hearthsinger Forresten" then
                return run.spotted ~= nil and run.spotted[ns.KillKey(id, index)] ~= nil
            end
        end
    end
    local function Enter(wing)
        ns.charDB.run = nil
        instance.inside, instance.id, instance.name = true, 329, "Stratholme"
        Fire("PLAYER_ENTERING_WORLD")
        ns.CurrentRun().wing = wing
        ns.Fire("RUN_UPDATED")
    end
    Enter(329001)
    units.nameplate3 = "Unknown"
    Fire("NAME_PLATE_UNIT_ADDED", "nameplate3")
    Check(not Rare(), "a mob with no name yet spots nothing")
    units.nameplate3 = "Hearthsinger Forresten"
    Fire("UNIT_NAME_UPDATE", "nameplate3")
    Check(Rare(), "a rare is spotted when its name arrives late")
    Fire("NAME_PLATE_UNIT_REMOVED", "nameplate3")

    Enter(329001)
    local open = issecretvalue
    issecretvalue = function(v) return v == "Hearthsinger Forresten" end
    Fire("NAME_PLATE_UNIT_ADDED", "nameplate3")
    Check(not Rare(), "a withheld name spots nothing")
    issecretvalue = open
    Fire("PLAYER_REGEN_ENABLED")
    Check(Rare(), "a rare whose name was withheld is spotted after the fight")
    Fire("NAME_PLATE_UNIT_REMOVED", "nameplate3")

    Enter(nil)
    Fire("NAME_PLATE_UNIT_ADDED", "nameplate3")
    Check(not Rare(), "no wing yet: nothing to spot in")
    units.nameplate4 = "Crimson Guardsman"
    Fire("NAME_PLATE_UNIT_ADDED", "nameplate4")
    Check(Rare(), "a rare seen before the wing was known is spotted once it is")
    Fire("NAME_PLATE_UNIT_REMOVED", "nameplate3")
    Fire("NAME_PLATE_UNIT_REMOVED", "nameplate4")
    units.nameplate3, units.nameplate4 = nil, nil
    ns.charDB.run = nil
    instance.id, instance.name = 2974, "Blackmaw Hold"
    Fire("PLAYER_ENTERING_WORLD")
end
units.nameplate2 = "Some Trash Mob"
Fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
instance.id, instance.name = 36, "Deadmines"

-- Pairs: Morphaz & Hazzas, two kill events, ticked off once both are dead;
-- the second kill isn't taken for a reset.
instance.inside, instance.id, instance.name = true, 109, "Sunken Temple"
Fire("PLAYER_ENTERING_WORLD")
do
    local pairRun, key = ns.CurrentRun(), nil
    for index, boss in ipairs(ns.INSTANCES[109].bosses) do
        if boss.name == "Morphaz & Hazzas" then key = ns.KillKey(109, index) end
    end
    Fire("ENCOUNTER_END", 490, "Morphaz", 1, 5, 1)
    Check(key and pairRun.kills[key] == nil, "one dragon of a pair dead: not ticked yet")
    Fire("ENCOUNTER_END", 491, "Hazzas", 1, 5, 1)
    Check(ns.CurrentRun() == pairRun, "the pair's second kill isn't taken for a reset")
    Check(pairRun.kills[key] ~= nil, "both dead: the pair is ticked off")
    Fire("ENCOUNTER_END", 490, "Morphaz", 1, 5, 1)
    Check(ns.CurrentRun() ~= pairRun, "a pair's dragon dying again starts a new run")
end
-- Sunken Temple in the order you meet them; Ogom ticks by name (no kill
-- event of his own on Forever).
do
    local names, order = {}, {}
    for _, boss in ipairs(ns.INSTANCES[109].bosses) do
        if not boss.errand then names[#names + 1] = boss.name end
    end
    order = table.concat(names, ", ")
    Check(order == "Balcony Minibosses, Atal'alarion, Jammal'an the Prophet, Ogom the Wretched, Dreamscythe & Weaver, Morphaz & Hazzas, Shade of Eranikus, Avatar of Hakkar",
        "Sunken Temple's order: " .. order)
end
-- No boss leans on a Season of Discovery event (Forever never fires them).
for _, instance in pairs(ns.INSTANCES) do
    for _, boss in ipairs(instance.bosses) do
        for _, id in ipairs(boss.encounters or {}) do
            Check(not ns.IGNORED_ENCOUNTERS[id], boss.name .. " leans on an ignored event: " .. id)
        end
    end
end
Check(not ns.IsTracked(ns.INSTANCES[48].bosses[4]) and ns.INSTANCES[48].bosses[4].name == "Baron Aquanis",
    "Baron Aquanis ticks by name, not by Season of Discovery's event")
-- Dreamscythe & Weaver: Forever may send no kill event, so their deaths by
-- name tick the pair; an event after that confirms, it's no reset.
ns.charDB.run = nil
Fire("PLAYER_ENTERING_WORLD")
do
    local pairRun, key, ogom = ns.CurrentRun(), nil, nil
    for index, boss in ipairs(ns.INSTANCES[109].bosses) do
        if boss.name == "Dreamscythe & Weaver" then key = ns.KillKey(109, index) end
        if boss.name == "Ogom the Wretched" then ogom = ns.KillKey(109, index) end
    end
    Fire("CHAT_MSG_COMBAT_HOSTILE_DEATH", "Ogom the Wretched dies.")
    Check(ogom and pairRun.kills[ogom] ~= nil, "\"Ogom the Wretched dies.\" ticks him off")
    Fire("CHAT_MSG_COMBAT_HOSTILE_DEATH", "Dreamscythe dies.")
    Check(key and pairRun.kills[key] == nil, "Dreamscythe dead by name: not ticked yet")
    Fire("ENCOUNTER_END", 3588, "Dreamscythe", 1, 5, 1)
    Check(ns.CurrentRun() == pairRun, "Dreamscythe's event after his death line isn't a reset")
    Fire("CHAT_MSG_COMBAT_HOSTILE_DEATH", "Weaver dies.")
    Check(pairRun.kills[key] ~= nil, "Weaver dead too: Dreamscythe & Weaver ticked off")
    Fire("ENCOUNTER_END", 3587, "Weaver", 1, 5, 1)
    Check(ns.CurrentRun() == pairRun, "Weaver's event after his death line isn't a reset")
    Fire("ENCOUNTER_END", 3587, "Weaver", 1, 5, 1)
    Check(ns.CurrentRun() ~= pairRun, "Weaver's event again starts a new run")
end

-- Wings: Dire Maul's subzone picks the wing, and a wing can complete.
instance.inside, instance.id, instance.name = true, 429, "Dire Maul"
Fire("PLAYER_ENTERING_WORLD")
local east
for _, dataID in ipairs(ns.WINGS[429]) do
    if ns.INSTANCES[dataID].name == "Dire Maul: East" then east = dataID end
end
Check(east ~= nil, "Dire Maul is split into wings, East among them")
Check(ns.WingUnknown(ns.CurrentRun()) and ns.DataID(ns.CurrentRun()) == nil,
    "before any sign, the wing is unknown, not guessed")
units.nameplate3 = "Gordok Brute"
Fire("NAME_PLATE_UNIT_ADDED", "nameplate3")
Check(ns.INSTANCES[ns.DataID(ns.CurrentRun())].name == "Dire Maul: North", "a Gordok mob puts you in North")
subzone = "Area " .. ns.INSTANCES[east].areas[1]
Fire("ZONE_CHANGED")
Check(ns.DataID(ns.CurrentRun()) == east, "the subzone puts you in Dire Maul: East")
for _, boss in ipairs(ns.INSTANCES[east].bosses) do
    for _, encounterID in ipairs(boss.encounters or {}) do Fire("ENCOUNTER_END", encounterID, boss.name, 1, 5, 1) end
end
Check(ns.CurrentRun().completedAt ~= nil, "killing Dire Maul: East's bosses completes the run")
do -- a boss of another wing, after this one's kills: a new run for that wing
    local eastRun, north
    eastRun = ns.CurrentRun()
    for _, dataID in ipairs(ns.WINGS[429]) do
        if ns.INSTANCES[dataID].name == "Dire Maul: North" then north = dataID end
    end
    local king
    for _, boss in ipairs(ns.INSTANCES[north].bosses) do
        if boss.name == "King Gordok" then king = boss end
    end
    Fire("ENCOUNTER_END", king.encounters[1], king.name, 1, 5, 1)
    local northRun = ns.CurrentRun()
    Check(northRun ~= eastRun and northRun.wing == north, "a North boss after East's starts a North run")
end
-- Rend rides Gyth: Rend's kill event ticks Gyth too (no event of his own,
-- and no death line reaches you at 60).
ns.charDB.run = nil
instance.inside, instance.id, instance.name = true, 229, "Blackrock Spire"
Fire("PLAYER_ENTERING_WORLD")
do
    local gyth, rend
    for index, boss in ipairs(ns.INSTANCES[229002].bosses) do
        if boss.name == "Gyth" then gyth = ns.KillKey(229002, index) end
        if boss.name == "Warchief Rend Blackhand" then rend = ns.KillKey(229002, index) end
    end
    Fire("ENCOUNTER_END", 3063, "Warchief Rend Blackhand", 1, 5, 1)
    local run = ns.CurrentRun()
    Check(rend and run.kills[rend] ~= nil, "Rend's kill event ticks Rend")
    Check(gyth and run.kills[gyth] ~= nil, "Rend's kill event ticks Gyth too")
    -- No kill event and no death line at 60: the corpse ticks him, as his
    -- nameplate goes or as your target dies.
    local goraluk, solakar
    for index, boss in ipairs(ns.INSTANCES[229002].bosses) do
        if boss.name == "Goraluk Anvilcrack" then goraluk = ns.KillKey(229002, index) end
        if boss.name == "Solakar Flamewreath" then solakar = ns.KillKey(229002, index) end
    end
    units.nameplate4, dead.nameplate4 = "Goraluk Anvilcrack", true
    Fire("NAME_PLATE_UNIT_REMOVED", "nameplate4")
    Check(goraluk and run.kills[goraluk] ~= nil, "Goraluk's nameplate going as he dies ticks him")
    units.target = "Solakar Flamewreath"
    Fire("UNIT_HEALTH", "target")
    Check(solakar and run.kills[solakar] == nil, "a living target isn't ticked")
    dead.target = true
    Fire("UNIT_HEALTH", "target")
    Check(solakar and run.kills[solakar] ~= nil, "your target dying ticks it")
    units.nameplate4, units.target, dead.nameplate4, dead.target = nil, nil, nil, nil
end
-- Hyjal Summit and The Barrow Deeps: kill events the client's tables don't
-- list yet, under names that aren't the boss's ("Bandalar, Summit
-- Guardian"). Their IDs tick the right boss.
ns.charDB.run = nil
instance.inside, instance.id, instance.name = true, 2981, "Hyjal Summit"
Fire("PLAYER_ENTERING_WORLD")
do
    local function Key(name)
        for index, boss in ipairs(ns.INSTANCES[2981].bosses) do
            if boss.name == name then return ns.KillKey(2981, index) end
        end
    end
    local run = ns.CurrentRun()
    Fire("ENCOUNTER_END", 3337, "Bandalar, Summit Guardian", 1, 20, 1)
    Fire("ENCOUNTER_END", 3340, "Sylvestris and Stormwraith", 1, 20, 1)
    Check(run.kills[Key("Bandalar")] ~= nil and run.kills[Key("Sylvestris and Stormwraith")] ~= nil and #run.extra == 0,
        "Hyjal's kill events tick their bosses, whatever they're named")
    -- A run that logged them as extras before: moved onto their bosses.
    run.kills[Key("Bandalar")] = nil
    table.insert(run.extra, { id = 3337, at = 1, name = "Bandalar, Summit Guardian" })
    Fire("PLAYER_ENTERING_WORLD")
    Check(run.kills[Key("Bandalar")] ~= nil and #run.extra == 0, "logged extras move onto their bosses by ID")
end

-- Back days later, saved to the raid: its lockout's dead bosses are ticked
-- off in the new run, with no time.
ns.charDB.run = nil
local saved = { { "Bandalar, Summit Guardian", true }, { "Old Gloomlurker", true },
    { "Kathris the Haunted", true }, { "The Wild King", false } }
GetNumSavedInstances = function() return 1 end
GetSavedInstanceInfo = function() return "Hyjal Summit", 1, 3600, 9, true, false, 0, true, 20, "20 Player", #saved, 3, true, 2981 end
GetSavedInstanceEncounterInfo = function(_, j) return saved[j][1], nil, saved[j][2], false end
Fire("PLAYER_ENTERING_WORLD")
Fire("UPDATE_INSTANCE_INFO")
do
    local function Key(name)
        for index, boss in ipairs(ns.INSTANCES[2981].bosses) do
            if boss.name == name then return ns.KillKey(2981, index) end
        end
    end
    local run = ns.CurrentRun()
    local bandalar = run.kills[Key("Bandalar")]
    Check(bandalar and bandalar.saved and not bandalar.at and run.kills[Key("Old Gloomlurker")] ~= nil
        and run.kills[Key("Kathris the Haunted")] ~= nil and run.kills[Key("The Wild King")] == nil,
        "a raid lockout ticks off the bosses it has dead, none it hasn't")
    Fire("ENCOUNTER_END", 3337, "Bandalar, Summit Guardian", 1, 20, 1)
    Check(ns.CurrentRun() == run and run.kills[Key("Bandalar")].at ~= nil,
        "a kill event right after its lockout tick is the same kill, not a fresh copy")
end
GetNumSavedInstances, GetSavedInstanceInfo, GetSavedInstanceEncounterInfo = nil, nil, nil
ns.charDB.run = nil
instance.inside, instance.id, instance.name = true, 3052, "The Barrow Deeps"
Fire("PLAYER_ENTERING_WORLD")
do
    local run = ns.CurrentRun()
    local shown = ns.WidgetEntries(run)
    Check(#shown == 9 and shown[9].boss.name == "Umbrinoth" and not shown[9].kill,
        "the widget shows Umbrinoth last, before he's killed, and no trash")
    Fire("ENCOUNTER_END", 3491, "Chillhowl", 1, 16, 1)
    Check(run.kills[ns.KillKey(3052, 1)] ~= nil and #run.extra == 0, "Barrow's kill events tick their bosses")
    Fire("ENCOUNTER_END", 93509, "Someone Else", 1, 16, 1)
    Check(#run.extra == 1, "a name no boss has stays an extra")
end
-- A boss with no kill event in the data (The Drowned City's Gill): an
-- unknown event that names it ticks it, not an extra.
ns.charDB.run = nil
instance.inside, instance.id, instance.name = true, 2970, "The Drowned City"
Fire("PLAYER_ENTERING_WORLD")
do
    local gill
    for index, boss in ipairs(ns.INSTANCES[2970].bosses) do
        if boss.name == "Gill" then gill = ns.KillKey(2970, index) end
    end
    local run = ns.CurrentRun()
    Fire("ENCOUNTER_END", 93502, "Gill", 1, 5, 1)
    Check(gill and run.kills[gill] ~= nil and #run.extra == 0, "an unknown kill event ticks the boss it names")
end
subzone = ""
instance.id, instance.name = 36, "Deadmines"

-- The Lost Dwarves: one entry for the three, ticked by their one kill event.
local uldaman
for index, boss in ipairs(ns.INSTANCES[70].bosses) do
    if boss.name == "The Lost Dwarves" then uldaman = boss end
end
Check(uldaman and #uldaman.encounters > 0, "The Lost Dwarves are one boss with their kill event")
do -- a boss folded from several keeps who drops what
    local ring
    for _, boss in ipairs(ns.INSTANCES[230].bosses) do
        if boss.name == "Ring of Law" then ring = boss end
    end
    local names = {}
    for _, name in pairs(ring and ring.from or {}) do names[name] = true end
    Check(names["Grizzle"] and names["Gorosh the Dervish"], "Ring of Law's loot says which challenger drops it")
end

-- Loot and browser ---------------------------------------------------------------

local loot = ns.GetLoot(36, 1)
Check(loot and #loot > 0, "Rhahk'Zor has loot")

local sampleOk, sampleErr = pcall(ns.FakeRun, 36)
Check(sampleOk, "the browser's sample run: " .. tostring(sampleErr))

local ok, err = pcall(ns.OpenBrowser, 36)
Check(ok, "opening the browser: " .. tostring(err))
Check(ns.Browser ~= nil, "the browser is built on first open")
do
    local usable = ns.Browser and ns.Browser.usable
    Check(usable ~= nil, "the browser has the usable-by-class toggle")
    if usable then
        usable:GetScript("OnClick")(usable)
        Check(ns.charDB.usableOnly == true, "the toggle turns the class filter on")
        usable:GetScript("OnClick")(usable)
        Check(ns.charDB.usableOnly == nil, "and off again")
    end
end
local focusOk, focusErr = pcall(ns.OpenBrowser, 36, 3)
Check(focusOk, "opening the browser on a boss: " .. tostring(focusErr))
local searchOk, searchErr = pcall(function()
    -- Find the search box: the EditBox the browser made.
    ns.Browser.Toggle(230)
end)
Check(searchOk, "browser shows Blackrock Depths: " .. tostring(searchErr))

for _, text in ipairs({ "vancleef", "item 273289", "zzz-nothing", "" }) do
    local okSearch, errSearch = pcall(ns.Browser.Search, text)
    Check(okSearch, "searching for '" .. text .. "': " .. tostring(errSearch))
end
-- Search by slot and kind.
C_Item.RequestLoadItemDataByID(13502)
C_Item.RequestLoadItemDataByID(7724)
Check((ns.ItemSearchText(13502) or ""):find("staff", 1, true) ~= nil, "a staff is found by 'staff'")
Check((ns.ItemSearchText(7724) or ""):find("shield", 1, true) ~= nil, "a shield is found by 'shield'")
Check((ns.ItemSearchText(13502) or ""):find("two-handed", 1, true) ~= nil, "a two-hand weapon is found by 'two-handed'")
-- "Drops from" on item tooltips; beside its own boss, only the others.
local vanCleefItem = ns.GetLoot(36, 8)[1]
local sourceLines = ns.SourceLines(vanCleefItem) or {}
Check((sourceLines[1] or ""):find("^Edwin VanCleef|c%x+ · Deadmines|r$") ~= nil,
    "an item's tooltip names its boss: " .. tostring(sourceLines[1]))
local also = ns.SourceLines(vanCleefItem, { 36, 8 })
Check(also == nil or not table.concat(also, " "):find("VanCleef", 1, true), "beside VanCleef, his own item doesn't name him")
-- An item the server says it doesn't have: left out (browser and strip).
local heardAbsent
ns.Listen("ITEM_ABSENT", function(itemID) heardAbsent = itemID end)
Fire("GET_ITEM_INFO_RECEIVED", 12780, false)
Check(ns.IsAbsent(12780) and heardAbsent == 12780, "an item the server doesn't have is marked absent")
Fire("GET_ITEM_INFO_RECEIVED", 13143, true)
Check(not ns.IsAbsent(13143), "an item that loads isn't absent")
-- A drop many bosses share (Scholomance's set pieces): no boss's star,
-- and the tooltip counts the bosses instead of naming them.
local scholo
for id, instance in pairs(ns.INSTANCES) do if instance.name == "Scholomance" then scholo = id end end
Check(ns.IsSharedDrop(scholo, 14636), "Cadaverous Gloves are a shared drop in Scholomance")
local sharedLine = (ns.SourceLines(14636) or {})[1] or ""
Check(sharedLine:find("^Any of %d+ bosses|c%x+ · Scholomance|r$") ~= nil, "a shared drop's tooltip counts the bosses: " .. sharedLine)
ns.ToggleWish(14636)
local starred = 0
for index in ipairs(ns.INSTANCES[scholo].bosses) do
    if ns.BossMarked(scholo, index) then starred = starred + 1 end
end
Check(starred == 0, "a shared drop stars no boss (" .. starred .. " did)")
ns.ToggleWish(14636)
-- The sample widget with a starred item still to drop, and opening the
-- wishlist from it keeps the sample on its dungeon.
ns.SetPreview(true, 36)
local okWish, errWish = pcall(ns.ToggleWish, vanCleefItem)
Check(okWish, "starring an item redraws the widget's count: " .. tostring(errWish))
local sample = ns.previewRun
local okOpen, errOpen = pcall(ns.OpenWishlist)
Check(okOpen, "the widget's count opens the wishlist: " .. tostring(errOpen))
Check(ns.previewRun == sample, "opening the wishlist keeps the sample widget's dungeon")
ns.ToggleWish(vanCleefItem)
-- Scholomance: the client's "Kirtonos" ticks Kirtonos the Herald.
do
    local hit = ns.ENCOUNTER_INDEX[2805]
    local boss = hit and ns.INSTANCES[hit[1]].bosses[hit[2][1]]
    Check(boss and boss.name == "Kirtonos the Herald", "Kirtonos's kill ticks Kirtonos the Herald")
end
-- A kill event that isn't a boss on Forever is ignored, not an extra kill.
do
    instance.inside, instance.id, instance.name = true, 109, "Sunken Temple"
    ns.charDB.run = nil
    Fire("PLAYER_ENTERING_WORLD")
    Fire("ENCOUNTER_END", 2953, "Festering Rotslime", 1, 5, 1)
    local run = ns.CurrentRun()
    Check(run and #run.extra == 0, "an ignored kill event adds no extra kill")
    Check(ns.IGNORED_ENCOUNTERS[3018], "a whole raid's event (The Molten Core) is ignored, ready for when the raid is out")
    instance.inside = false
    Fire("PLAYER_ENTERING_WORLD")
    ns.charDB.run = nil
end
-- The Shaper's Terrace: "Ravasaur Hunters" (one event once both are dead)
-- ticks Izha'Rel and Tor'Rel, not an extra boss.
do
    local hit = ns.ENCOUNTER_INDEX[3499]
    local boss = hit and ns.INSTANCES[hit[1]].bosses[hit[2][1]]
    Check(boss and boss.name == "Izha'Rel and Tor'Rel", "Ravasaur Hunters ticks Izha'Rel and Tor'Rel")
end
-- PvP gear by rank: each set's epic pieces labelled with their seal's rank,
-- highest first; weapons at 14; a Rank Rewards kind.
do
    local mage = ns.Entry("pvp:MAGE")
    local set, rewards, weaponsKind
    for _, kind in ipairs(mage.bosses) do
        if kind.name == "Class Set" then set = kind end
        if kind.name == "Rank Rewards" then rewards = kind end
        if kind.name == "Weapons" then weaponsKind = kind end
    end
    Check(rewards ~= nil and #rewards.loot == 9, "PvP's Rank Rewards has the insignias, cloaks, neck and the rest: " .. tostring(rewards and #rewards.loot))
    local last = set and set.loot[#set.loot]
    Check(last and set.from[last] == "No rank", "a set's rare pieces say they need no rank")
    local first = set and set.loot[1]
    Check(first and set.from[first] and set.from[first] == "Rank 13", "a set's first piece needs Rank 13: " .. tostring(first and set.from[first]))
    -- Every seal rank shows: 13, 12, 10 (hands), 9 (feet), 8 (the epic
    -- wrists and belt).
    local seen = {}
    for _, id in ipairs(set and set.loot or {}) do seen[set.from[id] or ""] = (seen[set.from[id] or ""] or 0) + 1 end
    Check(seen["Rank 10"] == 1 and seen["Rank 9"] == 1 and seen["Rank 8"] == 2,
        ("a set has its gloves at Rank 10, boots at 9, wrists and belt at 8 (%s, %s, %s)"):format(
            tostring(seen["Rank 10"]), tostring(seen["Rank 9"]), tostring(seen["Rank 8"])))
    local w = weaponsKind and weaponsKind.loot[1]
    Check(w and weaponsKind.from[w] and weaponsKind.from[w] == "Rank 14", "weapons need Rank 14")
    -- A mage's set has its own wrists and belt (Magus), no priest's or
    -- warlock's (Satin, Felweave); there's no Armor kind any more.
    local own, foreign = 0, 0
    for _, id in ipairs(set.loot) do
        local mask = ns.PVP.allowed[id]
        if mask then
            if math.floor(mask / 128) % 2 == 1 then own = own + 1 else foreign = foreign + 1 end
        end
    end
    Check(own == 2 and foreign == 0, ("a mage's set has its own wrists and belt (%d, %d not a mage's)"):format(own, foreign))
    for _, kind in ipairs(mage.bosses) do Check(kind.name ~= "Armor", "no Armor kind in PvP") end
    local mountsKind
    for _, kind in ipairs(mage.bosses) do if kind.name == "Mounts" then mountsKind = kind end end
    local avLabel
    for _, id in ipairs(mountsKind.loot) do
        if id == 19029 or id == 19030 then avLabel = mountsKind.from[id] end
    end
    Check(avLabel and avLabel:match("· Alterac Valley$"), "the AV mount says where it's from: " .. tostring(avLabel))
    -- Darkspear Islands, kept by hand: its Mark of Honor as the icon,
    -- Exalted first and Friendly last.
    local isles, islesAt, avAt
    for i, kind in ipairs(mage.bosses) do
        if kind.name == "Darkspear Islands" then isles, islesAt = kind, i end
        if kind.name == "Alterac Valley" then avAt = i end
    end
    Check(islesAt and avAt and islesAt + 1 == avAt, "Darkspear Islands comes right before Alterac Valley")
    Check(isles and isles.icon == 274895, "Darkspear Islands is listed, with its Mark of Honor")
    local firstIsle, lastIsle = isles and isles.loot[1], isles and isles.loot[#isles.loot]
    Check(firstIsle and isles.from[firstIsle] == "Exalted" and isles.from[lastIsle] == "Friendly",
        "Darkspear Islands runs Exalted to Friendly: " .. tostring(firstIsle and isles.from[firstIsle]))
end
-- PvP lists your class first (the search's "each item once, under the
-- first class" relies on it).
Check(ns.PvPOrder()[1] == "pvp:MAGE", "PvP lists your own class first: " .. tostring(ns.PvPOrder()[1]))
-- Search lists dungeons nearest your level first.
local function FirstDungeon()
    for _, id in ipairs(ns.Browser.Listed()) do
        local instance = ns.INSTANCES[id]
        if instance and not instance.raid then return instance end
    end
end
ns.Browser.Search("item")
local top60 = FirstDungeon()
Check(top60 and top60.name == "The Shaper's Terrace", "at 60, search lists The Shaper's Terrace first: " .. tostring(top60 and top60.name))
playerLevel = 30
ns.Browser.Search("")
ns.Browser.Search("item")
local top30 = FirstDungeon()
local r = top30 and top30.level
Check(r and r[2] <= 30 and r[3] >= 30, "at 30, search lists a dungeon for 30 first: " .. tostring(top30 and top30.name))
playerLevel = 60
ns.Browser.Search("")
-- Only raids that are out on Forever; the list keeps to your level.
Check(ns.INSTANCES[409] == nil, "Molten Core isn't listed until it's out on Forever")
Check(ns.INSTANCES[249] ~= nil, "Onyxia's Lair is listed")
Check(not ns.INSTANCES[249].lootPending and #ns.GetLoot(249, 1) > 0, "Onyxia's remade loot is listed")
Check(ns.INSTANCES[2981] ~= nil and #ns.INSTANCES[2981].bosses == 14, "Hyjal Summit is listed with its 13 bosses and its trash")
Check(ns.INSTANCES[2981].bosses[1].name == "Bandalar" and ns.INSTANCES[2981].bosses[13].name == "The Wild King", "Hyjal Summit runs from Bandalar to The Wild King")
Check(ns.INSTANCES[3052] ~= nil and #ns.INSTANCES[3052].bosses == 10, "The Barrow Deeps is listed with its 8 bosses, Umbrinoth and its trash")
for _, id in ipairs({ 2981, 3052 }) do
    local bosses = ns.INSTANCES[id].bosses
    local trash = bosses[#bosses]
    Check(trash.trash and #ns.GetLoot(id, #bosses) > 0, "a raid's trash comes last, with its loot")
    Check(not ns.IsNeeded(trash) and not ns.IsShown(trash), "trash doesn't hold a clear open or show in the widget")
end
Check(ns.INSTANCES[3052].bosses[9].optional and not ns.IsNeeded(ns.INSTANCES[3052].bosses[9]), "Umbrinoth doesn't hold a clear open")
Check(ns.INSTANCES[3052].bosses[9].bonus and not ns.INSTANCES[3052].bosses[9].rare, "Umbrinoth is a bonus boss, not a rare")
Check(ns.INSTANCES[3052].size == 10 and ns.INSTANCES[2981].size == 20 and ns.INSTANCES[249].size == 40, "Raids know their size, for the list's 10, 20, 40 order")
Check(ns.LootPending(999999, { forever = true, bosses = { { name = "New" } } }), "A new raid with no loot yet shows it as unknown")
Check(not ns.LootPending(230, ns.INSTANCES[230]), "A Classic dungeon boss with no loot shows none")
Check(not ns.INSTANCES[2981].bosses[13].lootPartial and not ns.INSTANCES[3052].bosses[8].lootPartial, "No boss says more loot may come")
Check(ns.LootPending(999, { bosses = {} }, { lootPartial = true }) and not ns.LootPending(999, { bosses = {} }, {}), "A boss with no loot yet but more to come shows it as unknown")
ns.INSTANCES[2981].bosses[13].lootPartial = true -- the row still works, for a raid to come
ns.OpenBrowser(2981, 13)
local okMore, errMore = pcall(ns.Browser.Search, "")
Check(okMore, "The Wild King's loot with the more-to-come row: " .. tostring(errMore))
ns.INSTANCES[2981].bosses[13].lootPartial = nil
ns.OpenBrowser(2981, 1)
local okDone, errDone = pcall(ns.Browser.Search, "")
Check(okDone, "Bandalar's loot without it: " .. tostring(errDone))
for id in pairs({ [2981] = true, [3052] = true }) do
    local okRaid, errRaid = pcall(ns.OpenBrowser, id, 1)
    Check(okRaid, "Lewt on " .. ns.INSTANCES[id].name .. ": " .. tostring(errRaid))
end
local okOny, errOny = pcall(ns.OpenBrowser, 249, 1)
Check(okOny, "Lewt on Onyxia's Lair: " .. tostring(errOny))
ns.OpenBrowser(230) -- back to Blackrock Depths for the checks below
ns.Browser.Search("")
local function Listed(id)
    for _, listed in ipairs(ns.Browser.Listed()) do
        if listed == id then return true end
    end
    return false
end
local maraudon, sunken, brd
for id, instance in pairs(ns.INSTANCES) do
    if instance.name == "Maraudon" then maraudon = id end
    if instance.name == "Sunken Temple" then sunken = id end
    if instance.name == "Blackrock Depths" then brd = id end
end
Check(Listed(brd) and not Listed(maraudon) and not Listed(sunken), "at 60 the list starts at Blackrock Depths")
playerLevel = 15
Check(Listed(36) and not Listed(329001), "at 15 Deadmines shows, Stratholme: Living doesn't")
Check(Listed(230), "the selected instance (Blackrock Depths) stays listed outside your level")
LewtDB.allLevels = true
Check(Listed(329001), "All levels shows everything")
LewtDB.allLevels = false
ns.Browser.Search("onyxia")
Check(Listed(249), "a search covers every level")
ns.Browser.Search("")
playerLevel = 60

-- Compact: the sidebar folds to short names, and back.
for _, compact in ipairs({ true, false }) do
    LewtDB.compact = compact
    local okCompact, errCompact = pcall(function()
        ns.Browser.Toggle() -- close
        ns.Browser.Toggle(229001) -- reopen, laid out for the new mode
    end)
    Check(okCompact, (compact and "compact" or "expanded") .. " browser: " .. tostring(errCompact))
end

-- Items are described and grouped as AtlasLoot does (Core/Items.lua).
Check(ns.ItemLine(13502) == "Staff", "a staff is just \"Staff\"")
Check(ns.ItemLine(7724) == "Off Hand, Shield", "a shield is \"Off Hand, Shield\"")
Check(ns.ItemGroup(11602) == 8 and ns.ItemGroup(13502) ~= 8, "keys go with the extras, weapons with the drops")
Check(ns.ItemGroup(17966) == 8, "bags go with the extras")
C_Item.RequestLoadItemDataByID(279031)
Check(ns.ItemGroup(279031) == 4, "tier tokens get a group of their own, under the gear")
do -- an epic mount isn't a token: its own group, under the tokens, and "Mount"
    local journal = C_MountJournal
    C_MountJournal = { GetMountFromItem = function(id) return id == 280603 and 1 or nil end }
    C_Item.RequestLoadItemDataByID(280603); C_Item.RequestLoadItemDataByID(18422)
    Check(ns.ItemGroup(280603) == 6 and ns.ItemLine(280603) == "Mount", "a mount sits under the tokens as \"Mount\": " .. ns.ItemLine(280603))
    Check(ns.ItemGroup(18422) == 5, "the Head of Onyxia sits between the tokens and mounts")
    C_MountJournal = journal
end
do -- two Titan Relics, one a side's
    local relics, mine = 0, UnitFactionGroup("player") == "Horde" and 270866 or 270865
    for _, id in ipairs(ns.GetLoot(2998, 3)) do
        if id == 270865 or id == 270866 then relics = relics + (id == mine and 1 or 100) end
    end
    Check(relics == 1, "only your faction's Titan Relic shows")
end
C_Item.RequestLoadItemDataByID(277490)
Check(ns.ItemLine(277490) == "Miscellaneous", "a consumable the game calls Other is Miscellaneous: " .. ns.ItemLine(277490))
do -- what a click opens starts green, with the slots of the gear it leads to
    local was = { INVTYPE_NECK, INVTYPE_FINGER, INVTYPE_TRINKET }
    INVTYPE_NECK, INVTYPE_FINGER, INVTYPE_TRINKET = "Neck", "Finger", "Trinket"
    C_Item.RequestLoadItemDataByID(18422)
    Check(ns.ItemLine(18422) == "|cff00ff00Quest:|r Neck, Finger, Trinket", "the Head's line says it opens, and for what: " .. ns.ItemLine(18422))
    INVTYPE_NECK, INVTYPE_FINGER, INVTYPE_TRINKET = was[1], was[2], was[3]
end
C_Item.RequestLoadItemDataByID(8548)
Check(ns.ItemLine(8548) == "Quest", "a quest item filed as a consumable is still Quest: " .. ns.ItemLine(8548))
C_Item.RequestLoadItemDataByID(8490)
Check(ns.ItemLine(8490) == "Pet", "a companion pet says so: " .. ns.ItemLine(8490))
Check(ns.ItemLine(279031):find("Set token:", 1, true) and ns.ItemLine(279031):find("Druid, Hunter, Mage", 1, true),
    "a tier token's line says it's a set token, and for whom: " .. ns.ItemLine(279031))
Check((ns.ItemSearchText(279031) or ""):find("druid", 1, true) ~= nil, "searching a class finds its tier tokens")
Check(ns.FilterHides("HUNTER") == "Hides cloth, plate, shields, spell gear, Defense gear, feral gear and weapons you can't use",
    "the filter's hint says what it hides: " .. tostring(ns.FilterHides("HUNTER")))
Check(ns.FilterHides("MAGE") == "Hides leather, mail, plate, shields, physical gear, Defense gear, feral gear and weapons you can't use",
    "a mage's hint: " .. tostring(ns.FilterHides("MAGE")))
-- Usable by a class: what it can wear or wield, less cloth for non-casters.
Check(ns.UsableBy(16921, "MAGE") and not ns.UsableBy(16939, "MAGE"), "a mage can use cloth, not leather")
Check(ns.UsableBy(16939, "HUNTER") and not ns.UsableBy(16921, "HUNTER"), "a hunter sees leather, not cloth")
Check(ns.UsableBy(16921, "DRUID"), "a druid still sees cloth")
C_TooltipInfo = { GetItemByID = function(id)
    if id == 16939 then
        return { lines = { { leftText = "Equip: Increases healing done by spells and effects by up to 22." } } }
    end
    if id == 7724 then return { lines = { { leftText = "Equip: Increased Defense +7." } } } end
    return { lines = { { leftText = "Item " .. id } } }
end }
C_Item.RequestLoadItemDataByID(16939); C_Item.RequestLoadItemDataByID(13502) -- the game has sent them
Check(not ns.UsableBy(16939, "ROGUE") and ns.UsableBy(16939, "DRUID"), "healing leather: a druid's, not a rogue's")
Check(ns.UsableBy(13502, "WARRIOR"), "a plain staff is still a warrior's")
C_Item.RequestLoadItemDataByID(16921)
Check(ns.UsableBy(16921, "DRUID"), "gear with no spell or Defense lines stays")
local tooltipWas = C_TooltipInfo.GetItemByID
C_TooltipInfo.GetItemByID = function(id)
    if id == 90002 then return { lines = { { leftText = "Equip: Increases healing done by spells and effects by up to 40." } } } end
    return tooltipWas(id)
end
C_Item.RequestLoadItemDataByID(90001); C_Item.RequestLoadItemDataByID(90002)
Check(not ns.UsableBy(90001, "SHAMAN") and ns.UsableBy(90002, "SHAMAN"),
    "a shaman's one-hander is a caster's: a plain mace goes, a healing one stays")
Check(ns.UsableBy(90001, "PALADIN"), "a plain one-hand mace is still a paladin's")
do -- Sorlandris: "Increased Feral Combat +1" makes a staff a druid's
    local get = C_TooltipInfo.GetItemByID
    C_TooltipInfo.GetItemByID = function(id)
        if id == 278477 then return { lines = { { leftText = "Equip: Increased Feral Combat +1." } } } end
        return get(id)
    end
    Check(not ns.UsableBy(278477, "HUNTER") and not ns.UsableBy(278477, "WARRIOR") and ns.UsableBy(278477, "DRUID"),
        "feral gear is a druid's only")
    Check(ns.FilterHides("HUNTER"):find("feral gear", 1, true) and not ns.FilterHides("DRUID"):find("feral", 1, true),
        "the filter's tooltip says it hides feral gear, not for druids")
    C_TooltipInfo.GetItemByID = get
end
do -- "Classes: Paladin": only a paladin's (the 15 Reals book)
    local get = C_TooltipInfo.GetItemByID
    C_TooltipInfo.GetItemByID = function(id)
        if id == 4164 then return { lines = { { leftText = "Item 4164" }, { leftText = "Classes: Paladin" } } } end
        if id == 90021 then return { lines = { { leftText = "Classes: |cffffffffPriest|r, |cff3fc7ebMage|r, Warlock" } } } end -- Magician's Cord
        return get(id)
    end
    C_Item.RequestLoadItemDataByID(4164)
    C_Item.RequestLoadItemDataByID(90021)
    Check(ns.UsableBy(90021, "PRIEST") and ns.UsableBy(90021, "WARLOCK") and not ns.UsableBy(90021, "ROGUE"), "an item for several classes is each one's")
    Check(ns.UsableBy(4164, "PALADIN") and not ns.UsableBy(4164, "WARRIOR"), "a class book is only its class's")
    C_TooltipInfo.GetItemByID = get
end
do -- Rings and the like, by their stats: Band of Fallen Ambition isn't a priest's
    local get = C_TooltipInfo.GetItemByID
    local LINES = {
        [90011] = { "+16 Strength", "+14 Agility", "Equip: Improves your chance to hit by 1.6%." },
        [90012] = { "Equip: Improves your chance to hit by 1.2%.", "Equip: Chance on harmful spellcast to deal 123 to 185 Nature or Arcane damage." }, -- Prism of Duality
        [90013] = { "+6 Intellect", "Equip: Increases damage and healing done by magical spells and effects by up to 27." },
        [90014] = { "+10 Stamina", "Equip: Increased Defense +10." },
        [90015] = { "+9 Intellect", "Equip: +38 Attack Power." }, -- Loop of Lingering Echoes
    }
    C_TooltipInfo.GetItemByID = function(id)
        if not LINES[id] then return get(id) end
        local lines = {}
        for i, text in ipairs(LINES[id]) do lines[i] = { leftText = text } end
        return { lines = lines }
    end
    for id in pairs(LINES) do C_Item.RequestLoadItemDataByID(id) end
    for _, class in ipairs({ "PRIEST", "MAGE", "WARLOCK" }) do
        Check(not ns.UsableBy(90011, class) and not ns.UsableBy(90015, class), "a Strength or attack power ring isn't a " .. class .. "'s")
        Check(ns.UsableBy(90012, class) and ns.UsableBy(90013, class), "a hit or spell ring stays for a " .. class)
        Check(not ns.UsableBy(90014, class), "a Defense ring isn't a " .. class .. "'s")
    end
    Check(ns.UsableBy(90011, "WARRIOR") and ns.UsableBy(90011, "DRUID") and ns.UsableBy(90015, "HUNTER"),
        "and stays for those who fight")
    C_TooltipInfo.GetItemByID = get
end
-- Another language: no English lines, but the game's stats name the bonus.
C_TooltipInfo = nil
C_Item.GetItemStats = function(link)
    if link == "item:90016" then return { ITEM_MOD_STRENGTH_SHORT = 16, ITEM_MOD_HIT_RATING_SHORT = 1 } end
    if link == "item:90003" then return { ITEM_MOD_SPELL_HEALING_DONE_SHORT = 40 } end
    return {}
end
C_Item.RequestLoadItemDataByID(90003)
C_Item.RequestLoadItemDataByID(90016)
Check(not ns.UsableBy(90016, "PRIEST") and ns.UsableBy(90016, "WARRIOR"), "so is physical gear")
Check(not ns.UsableBy(90003, "ROGUE"), "spell gear is known by its stats, in any language")
C_Item.GetItemStats = nil
C_TooltipInfo = nil
Check(ns.UsableBy(13502, "MAGE") and not ns.UsableBy(13502, "ROGUE"), "staves: a mage's, not a rogue's")
Check(ns.UsableBy(7724, "WARRIOR") and not ns.UsableBy(7724, "MAGE"), "shields: a warrior's, not a mage's")
Check(ns.UsableBy(18813, "MAGE") and ns.UsableBy(17966, "ROGUE"), "rings and bags are anyone's")
Check(ns.UsableBy(279031, "MAGE") and not ns.UsableBy(279031, "ROGUE"), "a tier token only for its classes")
local gear = { 16939, 7724, 18813, 16921, 13502 }
ns.SortGroup(gear, 1, { [16939] = 1, [7724] = 2, [18813] = 3, [16921] = 4, [13502] = 5 })
Check(table.concat(gear, ",") == "13502,7724,18813,16921,16939", "gear sorts weapons, shields, rings, then cloth before leather: " .. table.concat(gear, ","))
local extras = { 19258, 11602, 17966 }
ns.SortGroup(extras, 8, { [19258] = 1, [11602] = 2, [17966] = 3 })
Check(table.concat(extras, ",") == "17966,19258,11602", "a bag leads the extras, the rest keep their order")
local deck = ns.ItemMore(19258)
Check(deck and deck[1] == 19257, "Ace of Warlords opens the Warlords Deck")

-- Optional and other-faction bosses don't hold a run open (as DungeonJournal).
do
    local function Boss(instanceID, name)
        for _, boss in ipairs(ns.INSTANCES[instanceID].bosses) do
            if boss.name == name then return boss end
        end
    end
    Check(not ns.IsNeeded(Boss(48, "Baron Aquanis")), "a summoned boss isn't needed to finish a run")
    Check(not ns.IsNeeded(Boss(70, "The Lost Dwarves")), "the Lost Dwarves aren't needed by the Alliance")
    Check(ns.IsNeeded(Boss(70, "Archaedas")), "Uldaman's last boss is needed")
    Check(not ns.IsNeeded(Boss(429002, "Cho'Rush the Observer")), "Cho'Rush, friendly once King Gordok dies, isn't needed")
    Check(ns.IsNeeded(Boss(429002, "King Gordok")), "King Gordok is needed")
    Check(Boss(229002, "Solakar Flamewreath").optional, "Solakar, the skipped Rookery event, is optional")
end

-- The browser opens on the next boss still alive.
do
    local fake = { instanceID = 36, kills = {} }
    local first = ns.NextBoss(fake)
    Check(first ~= nil and ns.INSTANCES[36].bosses[first].encounters[1] ~= nil, "the next boss is a tracked one")
    fake.kills[ns.KillKey(36, first)] = { at = 0 }
    local second = ns.NextBoss(fake)
    Check(second ~= nil and second > first, "a kill moves the next boss on")
end

-- Wishlist: star an item, and its boss shows up with it; the loot window
-- opens with the Wishlist entry.
do
    local starred = ns.GetLoot(36, 1)[1]
    ns.ToggleWish(starred)
    Check(ns.IsWished(starred) and ns.HasWishes(), "an item can be starred")
    local found = ns.WishedBosses({ 36 })
    Check(#found == 1 and found[1].index == 1 and ns.WishedLoot(36, 1)[1] == starred,
        "its boss is listed with only the starred item")
end

-- PvP: one entry per class, its kinds of gear; a weapon every class lists
-- shows once in the wishlist; the list switches to the classes.
do
    local order = ns.PvPOrder()
    local warrior = ns.Entry("pvp:WARRIOR")
    Check(#order == 9 and warrior and #warrior.bosses >= 5, "PvP has nine classes, each with its kinds of gear")
    local weapons
    for index, kind in ipairs(warrior.bosses) do
        if kind.name == ns.L.PVP_WEAPONS then weapons = index end
    end
    local weapon = weapons and ns.GetLoot("pvp:WARRIOR", weapons)[1]
    ns.ToggleWish(weapon)
    local found = ns.WishedBosses(order)
    Check(weapon and #found == 1, "a weapon every class lists is in the wishlist once")
    ns.ToggleWish(weapon)
end

-- The minimap button: made through the shared libraries when another addon
-- has loaded them; hidden and shown with "Minimap button".
do
    local shown
    local broker = { NewDataObject = function(_, name, obj) obj.name = name return obj end }
    local icon = {
        Register = function() end,
        Show = function() shown = true end,
        Hide = function() shown = false end,
    }
    LibStub = function(name) return name == "LibDataBroker-1.1" and broker or name == "LibDBIcon-1.0" and icon or nil end
    ns.db.minimapButton = true
    ns.UpdateMinimapButton()
    Check(ns.MinimapAvailable() and shown == true, "with the libraries loaded, the minimap button shows")
    ns.db.minimapButton = false
    ns.UpdateMinimapButton()
    Check(shown == false, "turned off, it hides")
    ns.db.minimapButton = true
    LibStub = nil
end

local okSlash, errSlash = pcall(SlashCmdList.LEWT, "")
Check(okSlash, "plain /lewt opens the browser: " .. tostring(errSlash))
do -- gear you have is done: no longer needed; owning a key isn't
    owned[13502], owned[11602] = 1, 1
    ns.ToggleWish(13502)
    Check(ns.HasItem(13502) and not ns.IsNeededWish(13502), "starred gear you have no longer counts")
    Check(not ns.HasItem(11602), "owning a key doesn't count as having it")
    ns.ToggleWish(13502)
    owned[13502], owned[11602] = nil, nil
end
do -- a starred token is done once you have the set piece it made
    ns.ToggleWish(279040)
    Check(not ns.HasItem(279040) and ns.IsNeededWish(279040), "a starred token counts while you don't have its piece")
    owned[280894] = 1
    Check(ns.HasItem(279040) and not ns.IsNeededWish(279040), "with Wildstalker's Greaves, the boots token is had")
    owned[280894] = nil
    owned[279040] = 1
    Check(ns.HasItem(279040) and not ns.IsNeededWish(279040), "holding the token counts too")
    owned[279040] = nil
    ns.ToggleWish(279040)
end
do -- the wishlist, grouped by dungeon: a raid's boss and trash, PvP and Reals too, full and compact
    local ids = { ns.GetLoot(2981, 1)[1], ns.GetLoot(2981, #ns.INSTANCES[2981].bosses)[1],
        ns.GetLoot("pvp:MAGE", 1)[1], ns.GetLoot(ns.RealsOrder()[1], 1)[1] }
    for _, id in ipairs(ids) do ns.ToggleWish(id) end
    local was = ns.db.compact
    for _, compact in ipairs({ false, true }) do
        ns.db.compact = compact
        local ok, err = pcall(ns.OpenWishlist)
        Check(ok, "the grouped wishlist draws" .. (compact and ", compact: " or ": ") .. tostring(err))
    end
    ns.db.compact = was
    for _, id in ipairs(ids) do ns.ToggleWish(id) end
end
do -- unstar: the wishlist empties
    local starred = ns.GetLoot(36, 1)[1]
    ns.ToggleWish(starred)
    Check(not ns.IsWished(starred) and not ns.HasWishes(), "starring again removes it")
end
do -- the PvP category lists the classes, then back to the dungeons
    ns.db.category = "pvp"
    ns.Browser.Toggle(36) -- opened on a dungeon: back to the dungeons
    Check(ns.db.category == "dungeons", "opening Lewt on a dungeon shows the dungeons")
    local okSwitch, errSwitch = pcall(ns.Browser.SwitchCategory, "pvp")
    Check(okSwitch, "switching to PvP draws the window: " .. tostring(errSwitch))
    local listed = ns.Browser.Listed()
    Check(#listed == 9 and tostring(listed[1]):sub(1, 4) == "pvp:", "the PvP category lists the classes")
    -- The search covers every category: from PvP, a dungeon boss is found.
    ns.Browser.Search("rhahk")
    local found = false
    for _, id in ipairs(ns.Browser.Listed()) do found = found or id == 36 end
    Check(found, "searching from PvP finds Deadmines' Rhahk'Zor")
    ns.Browser.Search("")
    local okSets, errSets = pcall(ns.Browser.SwitchCategory, "sets")
    Check(okSets, "switching to Sets draws the window: " .. tostring(errSets))
    local sets = ns.Browser.Listed()
    Check(#sets == 9 and tostring(sets[1]):sub(1, 4) == "set:", "the Sets category lists the classes")
    local okDruid, errDruid = pcall(ns.Browser.Toggle, "set:DRUID")
    Check(okDruid, "a class's sets draw, tier headers and all: " .. tostring(errDruid))
    ns.charDB.usableOnly = true
    local mine = ns.Browser.Listed()
    Check(#mine == 1 and mine[1] == "set:MAGE", "the class filter on: Sets lists your class only")
    ns.charDB.usableOnly = nil
    local okReals, errReals = pcall(ns.Browser.SwitchCategory, "reals")
    Check(okReals and #ns.Browser.Listed() >= 4, "the Reals category lists the prices: " .. tostring(errReals))
    do -- the class filter: a price with nothing for you isn't listed
        local entry = ns.Entry(ns.RealsOrder()[1])
        local was = ns.UsableBy
        local not_mine = {}
        for _, kind in ipairs(entry.bosses) do for _, id in ipairs(kind.loot) do not_mine[id] = true end end
        ns.UsableBy = function(id, class) return not not_mine[id] and was(id, class) end
        local all = #ns.Browser.Listed()
        ns.charDB.usableOnly = true
local left = {}
        for _, id in ipairs(ns.Browser.Listed()) do left[id] = true end
        Check(not left[ns.RealsOrder()[1]] and next(left) ~= nil, "the class filter on: a price with nothing for your class is left out")
        local ok, err = pcall(ns.Browser.Toggle, ns.RealsOrder()[2])
        Check(ok, "the prices draw filtered: " .. tostring(err))
        ns.charDB.usableOnly = nil
        ns.UsableBy = was
        Check(#ns.Browser.Listed() == all, "and back with the filter off")
    end
    local dearest = ns.Entry(ns.RealsOrder()[1])
    Check(dearest and dearest.name == "125 Reals" and #dearest.bosses > 0, "the dearest price first, its items by kind")
    ns.Browser.SwitchCategory("dungeons")
    ns.db.category = "dungeons"
end
for _, command in ipairs({ "help", "reset" }) do
    local okCmd, errCmd = pcall(SlashCmdList.LEWT, command)
    Check(okCmd, "/lewt " .. command .. ": " .. tostring(errCmd))
end

-- Instances this hour: a fresh instance counts, coming back or ↺ doesn't,
-- and an hour later it's gone. A clear sets the dungeon's best time.
instance.inside, instance.id, instance.name = false, 36, "Deadmines"
Fire("PLAYER_ENTERING_WORLD")
ns.db.entries, ns.charDB.run = {}, nil
instance.inside = true
Fire("PLAYER_ENTERING_WORLD")
Check(ns.InstancesThisHour() == 1, "entering a fresh instance counts once")
instance.inside = false
Fire("PLAYER_ENTERING_WORLD")
instance.inside = true
Fire("PLAYER_ENTERING_WORLD")
ns.ResetRun()
Check(ns.InstancesThisHour() == 1, "coming back, or starting over with ↺, doesn't count")
do
    local notices = {}
    local show = ns.ShowNotice
    ns.ShowNotice = function(text, heading) table.insert(notices, (heading or "") .. " " .. text) end
    ns.db.best[36] = 900 -- an earlier, slower clear
    local fullRun = ns.CurrentRun()
    fullRun.startedAt = now - 600
    for _, id in ipairs({ 2741, 2742, 2743, 2745, 2744, 2747, 2746 }) do
        Fire("ENCOUNTER_END", id, "Boss", 1, 5, 1)
    end
    Check(ns.db.best[36] == 600, "a cleared run sets the dungeon's best time")
    Check(#notices == 1 and notices[1]:find("New best", 1, true), "beating the best says so")
    -- A starred item dropping (on a corpse or in a roll) says so, once.
    notices = {}
    ns.ToggleWish(273289)
    GetNumLootItems = function() return 1 end
    GetLootSlotLink = function() return "|Hitem:273289::|h[Ogre Loincloth]|h" end
    Fire("LOOT_READY")
    Fire("LOOT_READY")
    Check(#notices == 1, "a starred drop says so, once a run")
    ns.ToggleWish(273289)
    GetNumLootItems, GetLootSlotLink = nil, nil
    ns.ShowNotice = show
end
ns.db.entries = { now - 3000, now - 2000, now - 1000, now - 500, now - 100 }
local count, cap, nextFree = ns.InstancesThisHour()
Check(count == 5 and cap == 5 and nextFree == now - 3000 + 3600, "at the cap, the next free time is the oldest entry plus an hour")
ns.db.entries = { now - 2000, now - 1000, now - 500, now - 100 }
local _, _, freeAt = ns.InstancesThisHour()
Check(freeAt == now - 2000 + 3600, "at 4 of 5, it says when the oldest frees up too")
do -- the AddOns button's tooltip has the same lines, outside a dungeon too
    local lines, add = {}, GameTooltip.AddDoubleLine
    GameTooltip.AddDoubleLine = function(_, left, right) table.insert(lines, left .. " " .. right) end
    GameTooltip.NumLines = function() return 0 end
    date = os.date
    Lewt_OnAddonCompartmentEnter(nil, UIParent)
    GameTooltip.AddDoubleLine, GameTooltip.NumLines = add, nil
    Check(lines[1] == "Instances 4 of 5" and lines[2] and lines[2]:find("^Next reset"), "the AddOns button shows the instance cap near it")
end
ns.db.entries = { now - 3000, now - 2000, now - 1000, now - 500, now - 100 }
now = now + 3601
Check(ns.InstancesThisHour() == 0, "an hour later they no longer count")
instance.inside = false
Fire("PLAYER_ENTERING_WORLD")

-- Blackrock Spire's wings: a room shared by both names neither; a room
-- known by its name names its wing; Scarshield mobs (at both wings' way in)
-- aren't a sign.
Check(ns.WingOfSubzone(229, "Area 26683") == nil, "a subzone both Spire wings share names neither")
Check(ns.WingOfSubzone(229, "Area 26718") == 229001, "a subzone only Lower Blackrock Spire has names it")
Check(ns.WingOfSubzone(229, "The Rookery") == 229002, "The Rookery, by name, is Upper Blackrock Spire")

-- Scarlet Monastery: a wing's own mobs and rooms name it; shared Scarlets don't.
Check(ns.WingSignOf({ instanceID = 189 }, "Scarlet Torturer") == 189003, "a Scarlet Torturer means the Graveyard")
Check(ns.WingSignOf({ instanceID = 189 }, "Scarlet Myrmidon") == nil, "a Scarlet Myrmidon (more than one wing) means nothing")
Check(ns.WingOfSubzone(189, "Athenaeum") == 189004, "the Athenaeum is the Library")

-- Stratholme's doors: coming in by the main gate is Living, by the service
-- entrance Undead; from far off, neither.
ns.SetOutside({ 1960, 700, 0 })
Check(ns.DoorWing(329) == 329001, "by Stratholme's main gate: Living")
ns.SetOutside({ 2870, 1190, 0 })
Check(ns.DoorWing(329) == 329002, "by the service entrance: Undead")
ns.SetOutside({ 6300, 6300, 0 })
Check(ns.DoorWing(329) == nil, "far from both doors: neither")
ns.SetOutside({ 4536, 2114, 0 })
Check(ns.DoorWing(429) == 429001, "by Dire Maul's east door: East")
ns.SetOutside({ 4368, 1743, 0 })
Check(ns.DoorWing(429) == 429002, "by its north door: North")
ns.SetOutside({ 4221, 2149, 0 })
Check(ns.DoorWing(429) == 429003, "by its west door: West")
ns.SetOutside(nil)

-- Tarnished Undermine Real: a kill in a level 60 dungeon says to loot it;
-- looting it (the currency line) clears it, for that boss, for the day.
instance.inside, instance.id, instance.name = true, 289, "Scholomance"
Fire("PLAYER_ENTERING_WORLD")
ns.charDB.reals = {}
Fire("ENCOUNTER_END", 2811, "Rattlegore", 1, 5, 1)
local realKey = ns.RealPending()
Check(realKey ~= nil, "a boss that drops a Real says to loot it")
Fire("CHAT_MSG_CURRENCY", "You receive currency: |cff1eff00|Hcurrency:3469:1|h[Tarnished Undermine Real]|h|r")
Check(ns.RealPending() == nil and ns.RealLootedToday(realKey), "looting the Real clears it, and it's noted for the day")
ns.charDB.run = nil
Fire("PLAYER_ENTERING_WORLD")
Fire("ENCOUNTER_END", 2811, "Rattlegore", 1, 5, 1)
Check(ns.RealPending() == nil, "a boss already looted today doesn't ask again")
-- Two kills before looting: each Real goes to the oldest, whenever looted.
Fire("ENCOUNTER_END", 2804, "Jandice Barov", 1, 5, 1)
local first = ns.RealPending()
ns.charDB.reals[realKey] = nil
Fire("ENCOUNTER_END", 2811, "Rattlegore", 1, 5, 1)
Fire("CHAT_MSG_CURRENCY", "You receive currency: |Hcurrency:3469:1|h[Tarnished Undermine Real]|h")
Check(first and ns.RealLootedToday(first) and ns.RealPending() == realKey, "the first Real looted goes to the first kill")
Fire("CHAT_MSG_CURRENCY", "You receive currency: |Hcurrency:3469:1|h[Tarnished Undermine Real]|h")
Check(ns.RealPending() == nil and ns.RealLootedToday(realKey), "the second to the second")
instance.inside = false
Fire("PLAYER_ENTERING_WORLD")
-- Tor'Rel's Real looted before Izha'Rel dies: the pair's kill event takes
-- it, without a reminder.
instance.inside, instance.id, instance.name = true, 3001, "The Shaper's Terrace"
ns.charDB.run = nil
Fire("PLAYER_ENTERING_WORLD")
Fire("CHAT_MSG_CURRENCY", "You receive currency: |Hcurrency:3469:1|h[Tarnished Undermine Real]|h")
Fire("ENCOUNTER_END", 3499, "Ravasaur Hunters", 1, 5, 1)
local pairHit = ns.ENCOUNTER_INDEX[3499]
Check(ns.RealPending() == nil and ns.RealLootedToday(ns.KillKey(pairHit[1], pairHit[2][1])),
    "a Real looted before the pair's kill event goes to the pair, no reminder")
-- Cinder, Bolt, Snowtalon and Vitrix drop none: no reminder.
Fire("ENCOUNTER_END", 3503, "Cinder", 1, 5, 1)
Check(ns.RealPending() == nil, "Cinder drops no Real, so no reminder")
Fire("ENCOUNTER_END", 3498, "Titanosaur", 1, 5, 1)
Check(ns.RealPending() ~= nil, "Titanosaur drops one")
instance.inside = false
Fire("PLAYER_ENTERING_WORLD")
-- Blackrock Depths: Ring of Law drops none, Lord Incendius does.
instance.inside, instance.id, instance.name = true, 230, "Blackrock Depths"
ns.charDB.run, ns.charDB.reals = nil, {}
Fire("PLAYER_ENTERING_WORLD")
Fire("ENCOUNTER_END", 230, "Ring of Law", 1, 5, 1)
Check(ns.RealPending() == nil, "Ring of Law drops no Real, so no reminder")
Fire("ENCOUNTER_END", 232, "Lord Incendius", 1, 5, 1)
Check(ns.RealPending() ~= nil, "Lord Incendius drops one")
instance.inside = false
Fire("PLAYER_ENTERING_WORLD")
-- Stratholme: Postmaster Malown is optional but drops one.
instance.inside, instance.id, instance.name = true, 329, "Stratholme"
ns.charDB.run = nil
Fire("PLAYER_ENTERING_WORLD")
Fire("ENCOUNTER_END", 2798, "Postmaster Malown", 1, 5, 1)
Check(ns.RealPending() ~= nil, "Postmaster Malown, optional, still drops a Real")
instance.inside = false
Fire("PLAYER_ENTERING_WORLD")

-- Sets: one entry per class, yours first, newest tier first; a piece's
-- line names its slot and the boss; starring it stars the token's boss.
INVTYPE_HEAD = "Head"
do
    local order = ns.SetsOrder()
    Check(#order == 9 and order[1] == "set:MAGE", "Sets lists the classes, yours first: " .. tostring(order[1]))
    local druid = ns.Entry("set:DRUID")
    Check(druid and #druid.bosses == 8, "a druid has four Tier 1 and four Tier 0.5 sets")
    Check(druid and druid.bosses[1].tier == "Tier 1" and druid.bosses[5].tier == "Tier 0.5", "the newest tier first")
    Check(druid and druid.bosses[1].sub == "Balance", "a set says its role")
    local mage = ns.Entry("set:MAGE")
    local crown = mage and mage.bosses[1]
    Check(crown and crown.sub == nil, "a class with one set a tier has no role line")
    Check(crown and ns.SetPieceLine(crown, 280455) == "Head · Onyxia", "a piece names its slot and boss: "
        .. tostring(crown and ns.SetPieceLine(crown, 280455)))
    local ony, onyIndex
    for id, inst in pairs(ns.INSTANCES) do
        if inst.name == "Onyxia's Lair" then ony = id end
    end
    for i, boss in ipairs(ony and ns.INSTANCES[ony].bosses or {}) do
        if boss.name == "Onyxia" then onyIndex = i end
    end
    Check(not ns.BossMarked(ony, onyIndex), "Onyxia has no star before")
    ns.ToggleWish(280455)
    Check(ns.IsNeededWish(279031), "a starred piece counts its token")
    Check(ns.BossMarked(ony, onyIndex), "a starred piece stars its token's boss")
    Check(ns.IsStarred(279031) and not ns.IsWished(279031), "the token's star shows, one wish")
    local found = ns.WishedBosses({ ony, "set:MAGE" })
    Check(#found == 1 and found[1].dataID == ony and found[1].items[1] == 279031 and #found[1].items == 1,
        "the wishlist lists the token under its boss, once")
    ns.charDB.wish[279031] = true -- starred as well, from Onyxia's loot
    Check(ns.NeededWishCount() == 1, "piece and token starred count once: " .. ns.NeededWishCount())
    ns.charDB.wish[279031] = nil
    ns.ToggleWish(279031)
    Check(not ns.IsWished(280455) and not ns.IsStarred(279031), "the token's filled star unstars the piece")
    ns.ToggleWish(280455)
    ns.ToggleWish(280455)
    Check(not ns.IsNeededWish(279031), "unstarring the piece stops counting the token")
    ns.ToggleWish(280451) -- Manaflare hands: its token's boss (Ravus and Darlissa) isn't in this list
    local inSet = ns.WishedBosses({ ony, "set:MAGE" })
    Check(#inSet == 1 and inSet[1].dataID == "set:MAGE", "a piece whose token's boss isn't listed stays under its set")
    ns.ToggleWish(280451)
end

-- Preview: with the browser open outside an instance, the widget shows a
-- sample run; closing the browser ends it.
instance.inside = false
Fire("PLAYER_ENTERING_WORLD")
ns.SetPreview(true, 36)
Check(ns.DisplayRun() and ns.DisplayRun().instanceID == 36, "preview shows a sample run")
Check(ns.CurrentRun() == nil, "the sample run isn't tracked as a real run")
ns.SetPreview(false)
Check(ns.DisplayRun() == nil, "closing the browser ends the preview")

print(failures == 0 and "All checks passed." or (failures .. " check(s) failed."))
os.exit(failures == 0 and 0 or 1)
