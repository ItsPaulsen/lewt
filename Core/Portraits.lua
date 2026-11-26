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

-- Avatars are round: the game draws creature portraits round, and its own
-- portrait mask clips the letter tile (and anything else) to the same circle.
-- A 1px black ring sits behind, the portrait inset 1px inside it.
local ROUND_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

local function Round(host, texture)
    local mask = host:CreateMaskTexture()
    mask:SetTexture(ROUND_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(texture)
    texture:AddMaskTexture(mask)
end

-- A round avatar filling `host` (a frame sized to it). Returns a table with
-- .art (the portrait texture), .initial (the letter, without a portrait) and
-- :Draw(instanceID, boss).
function ns.CreateAvatar(host)
    local avatar = {}
    avatar.ring = host:CreateTexture(nil, "ARTWORK", nil, -1)
    avatar.ring:SetAllPoints()
    avatar.ring:SetColorTexture(0, 0, 0, 1)
    Round(host, avatar.ring)
    avatar.art = host:CreateTexture(nil, "ARTWORK")
    Round(host, avatar.art)
    avatar.initial = host:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    avatar.initial:SetPoint("CENTER")

    function avatar:Draw(instanceID, boss)
        local px = ns.Pixel(host)
        self.art:ClearAllPoints()
        self.art:SetPoint("TOPLEFT", px, -px)
        self.art:SetPoint("BOTTOMRIGHT", -px, px)
        local display = ns.PortraitFor(instanceID, boss)
        if display and SetPortraitTextureFromCreatureDisplayID then
            SetPortraitTextureFromCreatureDisplayID(self.art, display)
            self.art:SetTexCoord(0, 1, 0, 1)
            self.initial:Hide()
        else
            self.art:SetColorTexture(0.11, 0.10, 0.09, 1) -- a dark tile, opaque over the ring
            self.art:SetTexCoord(0, 1, 0, 1)
            -- The first letter, whole even when it's more than one byte (é, ä).
            self.initial:SetText((boss.name or "?"):match("^[%z\1-\127\194-\244][\128-\191]*") or "?")
            self.initial:Show()
        end
    end

    return avatar
end
