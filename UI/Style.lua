-- Lewt's look: a near-black panel with a 1px black border, square portraits,
-- the Expressway font, white text with dimmed-white labels, and a soft bronze
-- accent. There's one look, always the same.
--
-- The look only decides colours, fonts and chrome. Sizes and spacing stay in
-- Widget.lua and Browser.lua.
local addonName, ns = ...

-- Expressway (EllesmereUI's open-licence build of it, see Media/Fonts). It has
-- Latin and Cyrillic letters only, so Korean and Chinese clients keep the
-- game's font.
local EXPRESSWAY = "Interface\\AddOns\\" .. addonName .. "\\Media\\Fonts\\Expressway.ttf"
local LATIN_FONT_OK = not ({ koKR = true, zhCN = true, zhTW = true })[GetLocale()]

-- One physical screen pixel in a frame's own units, so 1px lines stay sharp
-- at any UI scale and widget scale.
local function Pixel(frame)
    local _, height = GetPhysicalScreenSize()
    local scale = frame and frame:GetEffectiveScale() or UIParent:GetEffectiveScale()
    if not height or height == 0 or not scale or scale == 0 then return 1 end
    return 768 / height / scale
end

-- The accent: soft bronze #DCA77F, the colour EllesmereUI uses on the Forever
-- client, for titles, the selected row, focus, the checkbox and the widget's
-- edit-mode border. Green is kept only for "done" (a completed run, a killed
-- boss's tick).
local ACCENT = { 220 / 255, 167 / 255, 127 / 255, 1 }

local STYLE = {
    line = 14,      -- text line height for 12pt text
    fontSize = 12,
    bg = { 2 / 255, 2 / 255, 2 / 255, 0.80 },
    borderColor = { 0, 0, 0, 1 },
    font = LATIN_FONT_OK and EXPRESSWAY or nil,
    colors = {
        title = ACCENT,
        value = { 1, 1, 1, 1 },
        label = { 1, 1, 1, 0.53 },
        complete = { 0.251, 1, 0.349, 1 },
    },
}
function STYLE.Colors() return STYLE.colors end

function ns.ActiveStyle()
    return STYLE
end

-- Set a font string's font and colour for a role: "title", "value" or "label".
-- A game font object goes on first: it carries the drop shadow, which only
-- renders when it comes from a font object, and SetFont keeps it.
function ns.StyleText(fs, role, style, colors)
    fs:SetFontObject(GameFontHighlightSmall)
    if style.font then fs:SetFont(style.font, style.fontSize, "") end
    if not fs:GetFont() then fs:SetFontObject(GameFontHighlightSmall) end
    fs:SetTextColor(unpack(colors[role]))
end

ns.Pixel = Pixel

-- A 1px border drawn inside a frame's edges, sharp at any scale. Used for the
-- panels, portraits and item icons.
function ns.CreatePixelBorder(frame, layer, sublevel)
    local border = { edges = {} }
    for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        local edge = frame:CreateTexture(nil, layer or "BORDER", nil, sublevel or 0)
        if side == "TOP" or side == "BOTTOM" then
            edge:SetPoint(side .. "LEFT")
            edge:SetPoint(side .. "RIGHT")
        else
            edge:SetPoint("TOP" .. side)
            edge:SetPoint("BOTTOM" .. side)
        end
        edge.horizontal = side == "TOP" or side == "BOTTOM"
        table.insert(border.edges, edge)
    end
    function border:SetColor(r, g, b, a)
        local px = Pixel(frame)
        for _, edge in ipairs(self.edges) do
            edge:SetColorTexture(r, g, b, a or 1)
            if edge.horizontal then edge:SetHeight(px) else edge:SetWidth(px) end
        end
    end
    function border:SetShown(shown)
        for _, edge in ipairs(self.edges) do edge:SetShown(shown) end
    end
    return border
end

-- A panel's surface and border, coloured by a style.
function ns.CreateChrome(frame)
    local bg = frame:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    local border = ns.CreatePixelBorder(frame, "BORDER")
    return function(style, borderColor)
        bg:SetColorTexture(unpack(style.bg))
        border:SetColor(unpack(borderColor or style.borderColor))
    end
end

-- Redraw when the screen or UI scale changes, so 1px lines stay 1px.
ns.On("UI_SCALE_CHANGED", function() ns.Fire("STYLE_CHANGED") end)
ns.On("DISPLAY_SIZE_CHANGED", function() ns.Fire("STYLE_CHANGED") end)
