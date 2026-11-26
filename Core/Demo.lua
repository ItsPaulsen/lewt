-- /lewt demo: shows the widget anywhere, with a made-up run, so it can be
-- designed and checked without entering a dungeon. It prints how long the
-- widget took to draw.
--
--   /lewt demo          start (Deadmines), or stop
--   /lewt demo next     the next instance, in level order
--   /lewt demo raid     a raid, to see a big boss grid
local _, ns = ...
local L = ns.L

local order -- instance IDs in level order
local function Order()
    if not order then
        order = {}
        for id in pairs(ns.INSTANCES) do table.insert(order, id) end
        table.sort(order, function(a, b)
            local la = ns.INSTANCES[a].level and ns.INSTANCES[a].level[1] or 99
            local lb = ns.INSTANCES[b].level and ns.INSTANCES[b].level[1] or 99
            if la ~= lb then return la < lb end
            return ns.INSTANCES[a].name < ns.INSTANCES[b].name
        end)
    end
    return order
end

-- A run 18 minutes in, with the first half of the bosses dead. Also the
-- sample run the widget shows while the browser is open.
function ns.FakeRun(instanceID)
    local data = ns.INSTANCES[instanceID]
    local now = ns.Now()
    local run = {
        instanceID = instanceID,
        name = data.name,
        startedAt = now - 18 * 60 - 42,
        kills = {},
        extra = {},
        money = 12408,
        itemValue = 30400,
        itemCount = 9,
    }
    local tracked = {}
    for index, boss in ipairs(data.bosses) do
        if ns.IsTracked(boss) and not boss.rare then table.insert(tracked, index) end
    end
    for i = 1, math.floor(#tracked / 2) do
        run.kills[ns.KillKey(instanceID, tracked[i])] = { at = run.startedAt + i * 150 }
    end
    -- The first rare spotted, so the demo shows a lit one beside faded ones.
    run.spotted = {}
    for index, boss in ipairs(data.bosses) do
        if boss.rare then
            run.spotted[ns.KillKey(instanceID, index)] = run.startedAt + 300
            break
        end
    end
    return run
end

local function Show(instanceID)
    ns.demoRun = ns.FakeRun(instanceID)
    ns.demoRun.demo = true -- shown even when the widget is turned off
    local started = debugprofilestop()
    ns.Fire("RUN_UPDATED")
    local ms = debugprofilestop() - started
    ns.Print(L.DEMO_SHOWN:format(ns.demoRun.name, ms))
end

function ns.Demo(arg)
    local list = Order()
    if arg == "next" then
        local current = ns.demoRun and ns.demoRun.instanceID
        local nextIndex = 1
        for i, id in ipairs(list) do
            if id == current then nextIndex = i % #list + 1 end
        end
        Show(list[nextIndex])
    elseif arg == "raid" then
        local pick
        for _, id in ipairs(list) do
            if ns.INSTANCES[id].raid then
                local count = 0
                for _, boss in ipairs(ns.INSTANCES[id].bosses) do
                    if ns.IsTracked(boss) then count = count + 1 end
                end
                if not pick or count > pick.count then pick = { id = id, count = count } end
            end
        end
        if pick then Show(pick.id) end
    elseif ns.demoRun then
        ns.demoRun = nil
        ns.Fire("RUN_UPDATED")
        ns.Print(L.DEMO_OFF)
    else
        Show(ns.INSTANCES[36] and 36 or list[1])
    end
end
