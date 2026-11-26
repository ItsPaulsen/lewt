-- /lewt commands and the addon compartment (the addons button by the minimap).
local addonName, ns = ...
local L = ns.L

local function SetShown(shown)
    ns.db.shown = shown
    ns.Print(shown and L.CMD_SHOWN or L.CMD_HIDDEN)
    ns.Fire("SETTINGS_CHANGED")
end

local commands = {
    show = function() SetShown(true) end,
    hide = function() SetShown(false) end,
    lock = function()
        ns.db.locked = true
        ns.Print(L.CMD_LOCKED)
    end,
    unlock = function()
        ns.db.locked = false
        ns.Print(L.CMD_UNLOCKED)
    end,
    reset = function()
        ns.ResetRun()
        ns.Print(L.CMD_RESET)
    end,
    demo = function(value) ns.Demo(value) end,
    browse = function(text) ns.OpenBrowser(nil, text) end,
    position = function()
        ns.ResetPosition()
        ns.Print(L.CMD_POSITION)
    end,
    style = function(value)
        if value ~= "auto" and value ~= "ellesmere" and value ~= "standard" then
            ns.Print(L.CMD_STYLE_HELP:format(ns.ActiveStyleName()))
            return
        end
        ns.db.style = value
        if value == "ellesmere" and not ns.HasEllesmere() then
            ns.Print(L.CMD_STYLE_NO_EUI)
        else
            ns.Print(L.CMD_STYLE:format(ns.ActiveStyleName()))
        end
        ns.Fire("SETTINGS_CHANGED")
    end,
    scale = function(value)
        local scale = tonumber(value)
        if not scale then
            ns.Print(L.CMD_HELP)
            return
        end
        ns.db.scale = math.min(2, math.max(0.5, scale))
        ns.Print(L.CMD_SCALE:format(ns.db.scale))
        ns.Fire("SETTINGS_CHANGED")
    end,
}

SLASH_LEWT1 = "/lewt"
SlashCmdList.LEWT = function(input)
    local command, rest = strtrim(input or ""):lower():match("^(%S*)%s*(.-)$")
    if command == "" then
        -- Plain /lewt shows or hides the widget.
        SetShown(not ns.db.shown)
        return
    end
    local fn = commands[command]
    if fn then
        fn(rest)
    else
        ns.Print(L.CMD_HELP)
    end
end

-- Addon compartment. These names are set in Lewt.toc and must stay global.
-- Left-click opens the loot browser; right-click shows or hides the widget.
function Lewt_OnAddonCompartmentClick(_, mouseButton)
    if mouseButton == "RightButton" then
        SetShown(not ns.db.shown)
    else
        ns.OpenBrowser(ns.CurrentRun() and ns.CurrentRun().instanceID)
    end
end

function Lewt_OnAddonCompartmentEnter(_, button)
    GameTooltip:SetOwner(button, "ANCHOR_LEFT")
    GameTooltip:AddLine(addonName, 1, 1, 1)
    GameTooltip:AddLine(L.COMPARTMENT_HINT, 0.6, 0.6, 0.6)
    GameTooltip:AddLine(L.COMPARTMENT_HINT_RIGHT, 0.6, 0.6, 0.6)
    GameTooltip:Show()
end

function Lewt_OnAddonCompartmentLeave()
    GameTooltip:Hide()
end
