-- Namespace, saved settings and the event hub every other file uses.
local addonName, ns = ...

local DEFAULTS = {
    shown = true,
    point = { "TOP", "TOP", 0, -140 },
    compact = false, -- the browser's sidebar collapsed to short names
    portraits = {}, -- display IDs learned in game, see Core/Portraits.lua
    entries = {}, -- when each fresh instance was entered, the last hour only (Core/Run.lua)
    best = {}, -- [data ID] = fastest completed run, seconds
    minimapButton = true, -- the minimap button, where the library for it is loaded (Core/Slash.lua)
}

-- WoW Forever hands some values to addons as "secret": they exist but can't be
-- read. Treat them as missing instead of erroring.
function ns.Plain(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end

function ns.Now()
    return GetServerTime()
end

function ns.Print(text)
    print("|cffd8a83cLewt|r " .. text)
end

-- Game events --------------------------------------------------------------

local eventFrame = CreateFrame("Frame")
local handlers = {}

-- Register a handler for a game event. An event this client doesn't know is
-- skipped quietly, so the addon keeps working if Blizzard removes one.
function ns.On(event, fn)
    if not handlers[event] then
        if not pcall(eventFrame.RegisterEvent, eventFrame, event) then return end
        handlers[event] = {}
    end
    table.insert(handlers[event], fn)
end

eventFrame:SetScript("OnEvent", function(_, event, ...)
    for _, fn in ipairs(handlers[event]) do
        fn(...)
    end
end)

-- Internal messages (between Lewt's own files) -----------------------------

local listeners = {}

function ns.Listen(message, fn)
    listeners[message] = listeners[message] or {}
    table.insert(listeners[message], fn)
end

function ns.Fire(message, ...)
    for _, fn in ipairs(listeners[message] or {}) do
        fn(...)
    end
end

-- Saved variables ----------------------------------------------------------

local function ApplyDefaults(target, defaults)
    for key, value in pairs(defaults) do
        if target[key] == nil then
            target[key] = type(value) == "table" and CopyTable(value) or value
        end
    end
end

ns.On("ADDON_LOADED", function(loaded)
    if loaded ~= addonName then return end
    LewtDB = LewtDB or {}
    LewtCharDB = LewtCharDB or {}
    ApplyDefaults(LewtDB, DEFAULTS)
    LewtDB.scale = nil -- the widget had a size setting once; it's gone
    ns.db = LewtDB
    ns.charDB = LewtCharDB
    ns.Fire("READY")
end)
