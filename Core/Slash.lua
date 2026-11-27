-- /lewt commands and the addon compartment (the addons button by the minimap).
local addonName, ns = ...
local L = ns.L

local function SetShown(shown)
    ns.db.shown = shown
    ns.Print(shown and L.CMD_SHOWN or L.CMD_HIDDEN)
    ns.Fire("SETTINGS_CHANGED")
end

-- In a dungeon or raid, the browser opens on it (the wing you're in) at
-- the next boss still alive, as the widget sees it; elsewhere, where it was.
local function OpenBrowser()
    local run = ns.CurrentRun()
    ns.OpenBrowser(run and ns.DataID(run), run and ns.NextBoss(run))
end

local commands = {
    reset = function()
        ns.ResetRun()
        ns.Print(L.CMD_RESET)
    end,
}

SLASH_LEWT1 = "/lewt"
SlashCmdList.LEWT = function(input)
    local command, rest = strtrim(input or ""):lower():match("^(%S*)%s*(.-)$")
    if command == "" then
        -- Plain /lewt opens the browser (on the current instance, if inside one).
        OpenBrowser()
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
-- Left-click opens the browser; right-click shows or hides the widget.
function Lewt_OnAddonCompartmentClick(_, mouseButton)
    if mouseButton == "RightButton" then
        SetShown(not ns.db.shown)
    else
        OpenBrowser()
    end
end

function Lewt_OnAddonCompartmentEnter(_, button)
    GameTooltip:SetOwner(button, "ANCHOR_LEFT")
    GameTooltip:AddLine(addonName, 1, 1, 1)
    GameTooltip:AddLine(L.COMPARTMENT_HINT, unpack(ns.TIP_MUTED))
    GameTooltip:AddLine(L.COMPARTMENT_HINT_RIGHT, unpack(ns.TIP_MUTED))
    GameTooltip:Show()
end

function Lewt_OnAddonCompartmentLeave()
    GameTooltip:Hide()
end
