-- The sample run the widget shows while the browser is open outside a
-- dungeon, so it can be seen and moved: a run 18 minutes in, the first half
-- of the bosses dead and the first rare spotted.
local _, ns = ...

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
