-- Boss portraits and levels. Classic bosses come with a display ID and a level
-- in the data. Forever's new bosses don't: no source Lewt can use lists them.
-- So Lewt learns them as you play: when a boss of the instance you're in
-- shows up on a nameplate, as your target or under your mouse, the game gives
-- its level, and its own model frame its display ID. Both are remembered (per
-- account) from then on, in the widget and the browser.
local _, ns = ...
local Plain = ns.Plain

local function Key(instanceID, boss)
    return instanceID .. ":" .. boss.name
end

-- The display ID to draw a boss with: the data's, or one learned in game.
function ns.PortraitFor(instanceID, boss)
    if boss.display then return boss.display end
    local learned = ns.db and ns.db.portraits
    return learned and instanceID and learned[Key(instanceID, boss)]
end

-- A boss's level: the data's, or one learned in game. 999 is a skull boss.
function ns.LevelFor(instanceID, boss)
    if boss.level then return boss.level end
    local learned = ns.db and ns.db.levels
    return learned and instanceID and learned[Key(instanceID, boss)]
end

-- A level as the game shows it: "??" for a skull boss.
function ns.LevelText(level)
    return level >= 999 and "??" or tostring(level)
end

-- The game's difficulty colour for a level, against your character's level:
-- grey, green, yellow, orange or red.
function ns.LevelColor(level)
    local c = GetQuestDifficultyColor and GetQuestDifficultyColor(level >= 999 and 999 or level)
    if c then return c.r, c.g, c.b end
    return 1, 0.82, 0
end

-- One colour for a level range: the colour of the level in the range closest
-- to yours. Below it, its lowest level (how far above you it is); inside it,
-- your own level (yellow); above it, its highest level (how far below you).
function ns.RangeColor(low, high)
    local mine = UnitLevel("player")
    if type(mine) ~= "number" or mine <= 0 then return ns.LevelColor(low) end
    return ns.LevelColor(math.min(high, math.max(low, mine)))
end

-- Learning --------------------------------------------------------------------

local model -- a hidden model frame, made on first use
local pending -- the boss being read, while the model loads

local function ReadDisplay()
    if not pending then return end
    local ok, display = pcall(model.GetDisplayInfo, model)
    display = ok and Plain(display)
    if type(display) == "number" and display > 0 then
        ns.db.portraits[pending] = display
        ns.Fire("RUN_UPDATED")
    end
    pending = nil
end

local function Learn(unit)
    local run = ns.CurrentRun()
    local data = run and ns.InstanceData(run)
    if not data then return end

    local exists = Plain(UnitExists(unit))
    if not exists or Plain(UnitIsPlayer(unit)) then return end
    local name = Plain(UnitName(unit))
    if not name then return end

    for _, boss in ipairs(data.bosses) do
        local key = Key(run.instanceID, boss)
        if boss.name == name and not boss.level and not ns.db.levels[key] then
            local level = Plain(UnitLevel(unit))
            if type(level) == "number" and level ~= 0 then
                ns.db.levels[key] = level < 0 and 999 or level -- -1 is the game's "??"
                ns.Fire("RUN_UPDATED")
            end
        end
        if not boss.display and not ns.db.portraits[key] and boss.name == name and not pending then
            if not model then
                model = CreateFrame("PlayerModel", nil, UIParent)
                model:SetSize(1, 1)
                model:SetPoint("TOPLEFT", UIParent, "BOTTOMRIGHT") -- off screen
                model:SetAlpha(0)
            end
            if pcall(model.SetUnit, model, unit) then
                pending = key
                -- The model needs a moment to load before it reports its display.
                C_Timer.After(0.2, ReadDisplay)
            end
            return
        end
    end
end

ns.On("PLAYER_TARGET_CHANGED", function() Learn("target") end)
ns.On("UPDATE_MOUSEOVER_UNIT", function() Learn("mouseover") end)
ns.On("NAME_PLATE_UNIT_ADDED", function(unit) Learn(Plain(unit) or "") end)

-- Drawing -----------------------------------------------------------------------

-- The game draws creature portraits round; square ones crop to the largest
-- square inside that circle, so no transparent corners show.
local SQUARE_CROP = 0.1464 -- (1 - 1/sqrt(2)) / 2

-- Draw a boss into a portrait texture. Without a portrait, the tile shows the
-- boss's first letter in `initial`, a font string over the texture.
function ns.DrawPortrait(texture, initial, instanceID, boss)
    local display = ns.PortraitFor(instanceID, boss)
    if display and SetPortraitTextureFromCreatureDisplayID then
        SetPortraitTextureFromCreatureDisplayID(texture, display)
        texture:SetTexCoord(SQUARE_CROP, 1 - SQUARE_CROP, SQUARE_CROP, 1 - SQUARE_CROP)
        initial:Hide()
    else
        texture:SetColorTexture(1, 1, 1, 0.06)
        texture:SetTexCoord(0, 1, 0, 1)
        -- The first letter, whole even when it's more than one byte (é, ä).
        initial:SetText((boss.name or "?"):match("^[%z\1-\127\194-\244][\128-\191]*") or "?")
        initial:Show()
    end
end
