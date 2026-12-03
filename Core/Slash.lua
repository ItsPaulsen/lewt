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

-- The button's tooltip (AddOns button and minimap button alike): near the
-- instance cap, the same lines as the run time's, since outside a dungeon
-- the widget isn't there to hover. Then the clicks.
local function FillTooltip()
    ns.TooltipTitle(addonName) -- as the widget's tooltips
    if ns.AddInstanceLines() then
        ns.TooltipGap(2) -- as the widget's tooltips: the hints belong to the tooltip
    end
    ns.TooltipHint(L.COMPARTMENT_HINT)
    ns.TooltipHint(L.COMPARTMENT_HINT_RIGHT)
end

function Lewt_OnAddonCompartmentEnter(_, button)
    GameTooltip:SetOwner(button, "ANCHOR_LEFT")
    FillTooltip()
    GameTooltip:Show()
end

function Lewt_OnAddonCompartmentLeave()
    GameTooltip:Hide()
end

-- The minimap button: the standard one most addons make (LibDBIcon), so
-- minimap addons that gather buttons into a bar (as EllesmereUI's does, which
-- hides the AddOns button) have Lewt too. Lewt doesn't bundle the library:
-- nearly every setup has it through another addon, and without it there's
-- simply no button. Same clicks as the AddOns button; on or off in the loot
-- window ("Minimap button").
local function Libraries()
    local stub = _G.LibStub
    local broker = stub and stub("LibDataBroker-1.1", true)
    local icon = stub and stub("LibDBIcon-1.0", true)
    if broker and icon then return broker, icon end
end

function ns.MinimapAvailable()
    return Libraries() ~= nil
end

local registered = false
function ns.UpdateMinimapButton()
    local broker, icon = Libraries()
    if not broker then return end
    ns.db.minimap = ns.db.minimap or {}
    ns.db.minimap.hide = not ns.db.minimapButton -- LibDBIcon's own flag
    if not registered then
        registered = true
        local launcher = broker:NewDataObject(addonName, {
            type = "launcher",
            icon = "Interface\\AddOns\\" .. addonName .. "\\Media\\Icon",
            OnClick = function(_, button) Lewt_OnAddonCompartmentClick(nil, button) end,
            OnTooltipShow = function(tip)
                if tip == GameTooltip then return FillTooltip() end
                tip:AddLine(addonName, 1, 1, 1) -- another tooltip: plain lines
                tip:AddLine(L.COMPARTMENT_HINT, unpack(ns.TIP_MUTED))
                tip:AddLine(L.COMPARTMENT_HINT_RIGHT, unpack(ns.TIP_MUTED))
            end,
        })
        if launcher then icon:Register(addonName, launcher, ns.db.minimap) end
    end
    if ns.db.minimap.hide then icon:Hide(addonName) else icon:Show(addonName) end
end

-- After every addon has loaded, so a library another addon brings is there.
ns.On("PLAYER_LOGIN", function() ns.UpdateMinimapButton() end)

