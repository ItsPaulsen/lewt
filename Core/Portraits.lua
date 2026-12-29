-- Boss portraits. Classic bosses come with a display ID in the data, and the
-- game draws their portrait from it. Most of Forever's new bosses have one
-- too (from creature caches and scripts/portrait-overrides.lua); for any that
-- don't, Lewt learns it as you play: when a boss of the instance you're in
-- shows up on a nameplate, as your target or under your mouse, the game's own
-- model frame tells us its display ID, and it's remembered (per account).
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
        local key = Key(ns.DataID(run), boss)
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
ns.On("UNIT_NAME_UPDATE", function(unit) Learn(Plain(unit) or "") end) -- its name came late

-- Drawing -----------------------------------------------------------------------

-- Avatars are round: the game draws creature portraits round, and its own
-- portrait mask clips the letter tile (and anything else) to the same circle.
-- A 1px black ring sits behind, the portrait inset 1px inside it.
local ROUND_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
-- Masks clip image textures, not plain colour fills, so solid colours here are
-- drawn from a white image and tinted.
local WHITE = "Interface\\Buttons\\WHITE8X8"
ns.WHITE = WHITE

-- Clips texture to a circle; the mask belongs to host.
local function Round(host, texture)
    local mask = host:CreateMaskTexture()
    mask:SetTexture(ROUND_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(texture)
    texture:AddMaskTexture(mask)
end
ns.Round = Round

-- A raid's trash: a skull, for the mobs between the bosses.
local TRASH_ICON = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01"

-- A round avatar filling `host` (a frame sized to it). Returns a table with
-- .art (the portrait texture), .initial (the letter, without a portrait) and
-- :Draw(instanceID, boss).
function ns.CreateAvatar(host)
    local avatar = {}
    avatar.ring = host:CreateTexture(nil, "ARTWORK", nil, -1)
    avatar.ring:SetAllPoints()
    avatar.ring:SetTexture(WHITE)
    avatar.ring:SetVertexColor(0, 0, 0, 1)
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
        -- A kind of PvP gear: its class's icon, cropped a touch inside the
        -- icon's own ring...
        local tc = boss.classIcon and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[boss.classIcon]
        if tc then
            local inset = 0.015
            self.art:SetVertexColor(1, 1, 1, 1)
            self.art:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
            self.art:SetTexCoord(tc[1] + inset, tc[2] - inset, tc[3] + inset, tc[4] - inset)
            self.initial:Hide()
            return
        end
        -- ...or an icon (a texture, or an item's), round like a portrait.
        local texture = boss.texture or (boss.trash and TRASH_ICON)
        if texture or boss.icon then
            self.art:SetVertexColor(1, 1, 1, 1)
            -- (This client has the icon lookup under C_Item only.)
            local Icon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
            self.art:SetTexture(texture or (Icon and boss.icon and Icon(boss.icon)) or ns.QUESTION_ICON)
            self.art:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            self.initial:Hide()
            return
        end
        local display = ns.PortraitFor(instanceID, boss)
        if display and SetPortraitTextureFromCreatureDisplayID then
            self.art:SetVertexColor(1, 1, 1, 1)
            SetPortraitTextureFromCreatureDisplayID(self.art, display)
            self.art:SetTexCoord(0, 1, 0, 1)
            self.initial:Hide()
        else
            self.art:SetTexture(WHITE) -- a dark tile, opaque over the ring
            self.art:SetVertexColor(0.11, 0.11, 0.11, 1)
            self.art:SetTexCoord(0, 1, 0, 1)
            -- The first letter, whole even when it's more than one byte (é, ä).
            self.initial:SetText((boss.name or "?"):match("^[%z\1-\127\194-\244][\128-\191]*") or "?")
            self.initial:Show()
        end
    end

    return avatar
end
