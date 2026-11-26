-- Looks. "ellesmere" follows EllesmereUI (its font setting and accent
-- colour) and is the default when EllesmereUI is loaded. "standard" is
-- Lewt's own look, used everywhere else.
--
-- A style only decides colours, fonts and chrome. Sizes and spacing stay in
-- Widget.lua, so both looks share one layout.
local addonName, ns = ...

-- Expressway (EllesmereUI's open-licence build of it, see Media/Fonts) is the
-- default font. It has Latin and Cyrillic letters only, so Korean and Chinese
-- clients keep the game's font.
local EXPRESSWAY = "Interface\\AddOns\\" .. addonName .. "\\Media\\Fonts\\Expressway.ttf"
local LATIN_FONT_OK = not ({ koKR = true, zhCN = true, zhTW = true })[GetLocale()]

-- EllesmereUI, when it's loaded and running. It goes dormant on clients it
-- doesn't support (EUI_CLIENT_BLOCKED); Lewt treats that as not installed.
local function EUI()
    local E = _G.EllesmereUI
    if E and not _G.EUI_CLIENT_BLOCKED and E.GetFontPath and E.ResolveActiveAccent then
        return E
    end
end

local function EUIAccent()
    local ok, r, g, b = pcall(EUI().ResolveActiveAccent)
    if ok and r then return r, g, b end
    return 12 / 255, 210 / 255, 157 / 255  -- EllesmereUI's default teal
end

-- One physical screen pixel in a frame's own units, so 1px lines stay sharp
-- at any UI scale and widget scale.
local function Pixel(frame)
    local _, height = GetPhysicalScreenSize()
    local scale = frame and frame:GetEffectiveScale() or UIParent:GetEffectiveScale()
    if not height or height == 0 or not scale or scale == 0 then return 1 end
    return 768 / height / scale
end

-- Both looks share the panel: a near-black surface with a 1px black border,
-- the way EllesmereUI draws its bars and panels.
local SURFACE = { 2 / 255, 2 / 255, 2 / 255, 0.80 }
local BORDER = { 0, 0, 0, 1 }

local styles = {}

styles.standard = {
    line = 14,           -- text line height for 12pt text
    fontSize = 12,
    roundPortraits = false,
    bg = SURFACE,
    borderColor = BORDER,
    Font = function()
        return LATIN_FONT_OK and EXPRESSWAY or nil, "", true
    end,
    Colors = function()
        return {
            title = { NORMAL_FONT_COLOR:GetRGB() },
            value = { 1, 1, 1, 1 },
            label = { 1, 1, 1, 0.53 },
            complete = { 0.251, 1, 0.349, 1 },
        }
    end,
}

-- The same panel, with EllesmereUI's font setting (Expressway unless the
-- player changed it) and its accent colour on the title.
styles.ellesmere = {
    line = 14,
    fontSize = 12,
    roundPortraits = false,
    bg = SURFACE,
    borderColor = BORDER,
    Font = function()
        local E = EUI()
        local ok, path = pcall(E.GetFontPath)
        local flags = E.GetFontOutlineFlag and select(2, pcall(E.GetFontOutlineFlag)) or ""
        local shadow = E.GetFontUseShadow and select(2, pcall(E.GetFontUseShadow))
        return ok and path or EXPRESSWAY, type(flags) == "string" and flags or "", shadow ~= false
    end,
    Colors = function()
        local r, g, b = EUIAccent()
        return {
            title = { r, g, b, 1 },
            value = { 1, 1, 1, 1 },
            label = { 1, 1, 1, 0.53 },
            complete = { 0.251, 1, 0.349, 1 },
        }
    end,
}

function ns.HasEllesmere()
    return EUI() ~= nil
end

-- The style to draw with: the saved choice, or EllesmereUI's when it's
-- loaded. A saved "ellesmere" falls back to the standard look without it.
function ns.ActiveStyleName()
    local choice = ns.db and ns.db.style or "auto"
    if choice == "standard" then return "standard" end
    if EUI() then return "ellesmere" end
    return "standard"
end

function ns.ActiveStyle()
    return styles[ns.ActiveStyleName()]
end

-- Set a font string's font and colour for a role: "title", "value" or "label".
-- A game font object goes on first: it carries the drop shadow, which only
-- renders when it comes from a font object, and SetFont keeps it.
function ns.StyleText(fs, role, style, colors)
    local path, flags, shadow = style.Font()
    fs:SetFontObject(GameFontHighlightSmall)
    local E = EUI()
    if path and E and E.SetFontFamily and style == styles.ellesmere then
        E.SetFontFamily(fs, path, style.fontSize, flags, shadow)
    elseif path then
        fs:SetFont(path, style.fontSize, flags)
    end
    if not fs:GetFont() then fs:SetFontObject(GameFontHighlightSmall) end
    fs:SetTextColor(unpack(colors[role]))
end

ns.Pixel = Pixel

-- Redraw when the screen or UI scale changes, so 1px lines stay 1px.
ns.On("UI_SCALE_CHANGED", function() ns.Fire("STYLE_CHANGED") end)
ns.On("DISPLAY_SIZE_CHANGED", function() ns.Fire("STYLE_CHANGED") end)

-- Redraw when the EllesmereUI accent colour changes.
ns.Listen("READY", function()
    local E = EUI()
    if E and E.RegAccent then
        E.RegAccent({ type = "callback", fn = function() ns.Fire("STYLE_CHANGED") end })
    end
end)
