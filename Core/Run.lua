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
        startedAt = Now(),
        kills = {},  -- [boss index] = { at = time, name = name from the game }
        extra = {},  -- kills of bosses the data doesn't know, in kill order
        money = 0,   -- copper looted
        itemValue = 0, -- vendor value of looted items, copper
        itemCount = 0,
    }
end

function ns.CurrentRun()
    if ns.demoRun then return ns.demoRun end
    return ns.inside and ns.charDB.run or nil
end

-- What the widget shows: the demo, the real run, or, while the browser is
-- open outside an instance, a sample run so the widget can be seen and moved.
function ns.DisplayRun()
    return ns.demoRun or (ns.inside and ns.charDB.run) or ns.previewRun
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

function ns.InstanceData(run)
    return run and ns.INSTANCES[run.instanceID]
end

-- Item IDs for one boss. Loot lives in the Lewt_Browser addon, which the game
-- loads only when first asked, so it costs nothing until someone looks.
function ns.GetLoot(instanceID, bossIndex)
    if not LewtLoot and C_AddOns.LoadAddOn then
        C_AddOns.LoadAddOn("Lewt_Browser")
    end
    local instance = LewtLoot and LewtLoot[instanceID]
    return instance and instance[bossIndex]
end

-- Open (or close) the loot browser, loading it first if needed.
function ns.OpenBrowser(instanceID)
    if not LewtLoot and C_AddOns.LoadAddOn then
        C_AddOns.LoadAddOn("Lewt_Browser")
    end
    if ns.Browser then
        ns.Browser.Toggle(instanceID)
    else
        ns.Print(ns.L.BROWSER_MISSING)
    end
end

function ns.RunElapsed(run)
    local stop = run.completedAt or run.leftAt or Now()
    return math.max(0, stop - run.startedAt)
end

function ns.ResetRun()
    local run = ns.CurrentRun()
    if run then
        ns.charDB.run = NewRun(run.instanceID, run.name)
    else
        ns.charDB.run = nil
    end
    ns.Fire("RUN_UPDATED")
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
    end

    ns.inside = true
    ns.Fire("RUN_UPDATED")
end

ns.On("PLAYER_ENTERING_WORLD", UpdateLocation)
ns.On("ZONE_CHANGED_NEW_AREA", UpdateLocation)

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

-- A boss Lewt can tick off: the game reports its kill. Bosses without a
-- kill event (chests, some rares, Ring of Law challengers) are browser-only.
function ns.IsTracked(boss)
    return boss.encounters ~= nil and #boss.encounters > 0
end

-- Complete when every tracked boss that isn't a rare is dead. Instances with
-- wings (Scarlet Monastery, Dire Maul) never complete: no run clears them all.
local function CheckComplete(run)
    local data = ns.InstanceData(run)
    if not data or data.wings or run.completedAt then return end
    for index, boss in ipairs(data.bosses) do
        if ns.IsTracked(boss) and not boss.rare and not run.kills[index] then return end
    end
    run.completedAt = Now()
end

ns.On("ENCOUNTER_END", function(encounterID, encounterName, _, _, success)
    encounterID, encounterName, success = Plain(encounterID), Plain(encounterName), Plain(success)
    local run = ns.CurrentRun()
    if not run or success ~= 1 or not encounterID then return end

    local hit = ns.ENCOUNTER_INDEX[encounterID]
    if hit and hit[1] == run.instanceID then
        local indexes = hit[2]
        for _, index in ipairs(indexes) do
            if not run.kills[index] then
                -- One event for a group (The Lost Dwarves) names the group, not
                -- each boss, so the name is kept only for a single boss.
                run.kills[index] = { at = Now(), name = #indexes == 1 and encounterName or nil }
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
            count = tonumber(count) or 1
            run.itemCount = run.itemCount + count
            AddItemValue(run, itemID, count)
            return
        end
    end
end)
