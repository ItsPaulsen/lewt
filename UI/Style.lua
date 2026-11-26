-- Lewt's look: a near-black panel with a 1px black border, round portraits,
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
    line = 13,      -- text line height for 11pt text
    fontSize = 11,  -- condensed, like AtlasLoot; secondary numbers go one smaller
    -- HUD surface (the widget): light over the game, so the world shows through.
    bg = { 2 / 255, 2 / 255, 2 / 255, 0.80 },
    -- Window surface (the browser): near-opaque for reading, in EllesmereUI's
    -- warm near-black (#110F0C), a touch lighter at the top for depth.
    windowBg = { 0.069, 0.058, 0.047, 0.96 },
    windowBgTop = { 0.098, 0.085, 0.071, 0.96 },
    -- The browser's sidebar (navigation): a black wash over the window surface.
    sidebarBg = { 0, 0, 0, 0.30 },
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
-- size overrides the style's font size (numbers next to text go one smaller).
function ns.StyleText(fs, role, style, colors, size)
    fs:SetFontObject(GameFontHighlightSmall)
    if style.font then fs:SetFont(style.font, size or style.fontSize, "") end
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

-- A panel's surface and border, with rounded corners, coloured by a style.
-- kind "window" gets the window surface with its gradient; anything else the
-- HUD surface.
--
-- WoW has no corner radius, so the shape is built from pieces:
--   surface: a middle band, two side bands, and a quarter disk in each corner
--   border:  four straight 1px edges, and a ring in each corner, which is a
--            quarter disk with the inner disk masked out
-- The corner images (Media/Corners, made by scripts/make-corners.py) are white
-- and tinted here. Sizes use physical pixels, so the ring stays 1px.
local CORNERS = "Interface\\AddOns\\" .. addonName .. "\\Media\\Corners\\"
local RADIUS = 6
local CORNER_KEYS = { "tl", "tr", "bl", "br" }
local CORNER_POINT = { tl = "TOPLEFT", tr = "TOPRIGHT", bl = "BOTTOMLEFT", br = "BOTTOMRIGHT" }
local CORNER_SIGN = { tl = { 1, -1 }, tr = { -1, -1 }, bl = { 1, 1 }, br = { -1, 1 } }

local function Lerp(a, b, t)
    return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t, a[4] + (b[4] - a[4]) * t }
end

local function SetGradient(texture, bottom, top)
    texture:SetColorTexture(1, 1, 1, 1)
    local ok = CreateColor and pcall(texture.SetGradient, texture, "VERTICAL",
        CreateColor(unpack(bottom)), CreateColor(unpack(top)))
    if not ok then texture:SetColorTexture(unpack(Lerp(bottom, top, 0.5))) end
end

-- radius defaults to the panels' 6; smaller boxes (the search box, item
-- icons) pass their own.
function ns.CreateChrome(frame, kind, radius)
    local function Texture(layer) return frame:CreateTexture(nil, layer) end
    local mid, left, right = Texture("BACKGROUND"), Texture("BACKGROUND"), Texture("BACKGROUND")
    local edges = { top = Texture("BORDER"), bottom = Texture("BORDER"), left = Texture("BORDER"), right = Texture("BORDER") }
    local fills, rings, masks = {}, {}, {}
    for _, key in ipairs(CORNER_KEYS) do
        fills[key] = Texture("BACKGROUND")
        fills[key]:SetTexture(CORNERS .. "fill-" .. key)
        rings[key] = Texture("BORDER")
        rings[key]:SetTexture(CORNERS .. "fill-" .. key)
        masks[key] = frame:CreateMaskTexture()
        masks[key]:SetTexture(CORNERS .. "inv-" .. key, "CLAMPTOWHITE", "CLAMPTOWHITE")
        rings[key]:AddMaskTexture(masks[key])
    end

    local last -- the last style and border colour, to redraw on resize

    -- bgColor overrides the HUD surface colour (the search box's, or clear).
    local function Apply(style, borderColor, bgColor)
        last = { style, borderColor, bgColor }
        local px, r = Pixel(frame), radius or RADIUS
        local inner = r - px

        -- Placement.
        mid:ClearAllPoints()
        mid:SetPoint("TOPLEFT", r, -px)
        mid:SetPoint("BOTTOMRIGHT", -r, px)
        left:ClearAllPoints()
        left:SetPoint("TOPLEFT", px, -r)
        left:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", r, r)
        right:ClearAllPoints()
        right:SetPoint("TOPRIGHT", -px, -r)
        right:SetPoint("BOTTOMLEFT", frame, "BOTTOMRIGHT", -r, r)
        for _, key in ipairs(CORNER_KEYS) do
            local point, sx, sy = CORNER_POINT[key], CORNER_SIGN[key][1], CORNER_SIGN[key][2]
            fills[key]:ClearAllPoints()
            fills[key]:SetPoint(point, sx * px, sy * px)
            fills[key]:SetSize(inner, inner)
            rings[key]:ClearAllPoints()
            rings[key]:SetPoint(point)
            rings[key]:SetSize(r, r)
            masks[key]:ClearAllPoints()
            masks[key]:SetPoint(point, sx * px, sy * px)
            masks[key]:SetSize(inner, inner)
        end
        edges.top:ClearAllPoints()
        edges.top:SetPoint("TOPLEFT", r, 0)
        edges.top:SetPoint("TOPRIGHT", -r, 0)
        edges.top:SetHeight(px)
        edges.bottom:ClearAllPoints()
        edges.bottom:SetPoint("BOTTOMLEFT", r, 0)
        edges.bottom:SetPoint("BOTTOMRIGHT", -r, 0)
        edges.bottom:SetHeight(px)
        edges.left:ClearAllPoints()
        edges.left:SetPoint("TOPLEFT", 0, -r)
        edges.left:SetPoint("BOTTOMLEFT", 0, r)
        edges.left:SetWidth(px)
        edges.right:ClearAllPoints()
        edges.right:SetPoint("TOPRIGHT", 0, -r)
        edges.right:SetPoint("BOTTOMRIGHT", 0, r)
        edges.right:SetWidth(px)

        -- Surface colour. The window's gradient runs over the whole height,
        -- so each piece takes the colour of its own stretch of it.
        if kind == "window" then
            local h = math.max(frame:GetHeight() or 1, 2 * r + 1)
            local bottom, top = style.windowBg, style.windowBgTop
            local function At(y) return Lerp(bottom, top, y / h) end -- y from the bottom
            SetGradient(mid, At(px), At(h - px))
            SetGradient(left, At(r), At(h - r))
            SetGradient(right, At(r), At(h - r))
            for _, key in ipairs(CORNER_KEYS) do
                local y = (key == "tl" or key == "tr") and h - r / 2 or r / 2
                fills[key]:SetVertexColor(unpack(At(y)))
            end
        else
            local bg = bgColor or style.bg
            for _, piece in ipairs({ mid, left, right }) do piece:SetColorTexture(unpack(bg)) end
            for _, key in ipairs(CORNER_KEYS) do fills[key]:SetVertexColor(unpack(bg)) end
        end

        -- Border colour.
        local border = borderColor or style.borderColor
        for _, edge in pairs(edges) do edge:SetColorTexture(unpack(border)) end
        for _, key in ipairs(CORNER_KEYS) do rings[key]:SetVertexColor(unpack(border)) end
    end

    -- The window's gradient depends on its height; the widget changes size.
    frame:HookScript("OnSizeChanged", function()
        if last then Apply(last[1], last[2], last[3]) end
    end)
    return Apply
end

-- A fill with rounded corners, for row hover and selection. corners "all"
-- rounds all four; "right" only the right two, for rows whose left edge
-- carries a square accent bar. Pieces, so nothing overlaps (it's translucent).
-- Returns an object with SetColor, SetShown, Show and Hide.
function ns.CreateRoundedFill(frame, radius, corners, layer, sublevel)
    local function Texture() return frame:CreateTexture(nil, layer or "BACKGROUND", nil, sublevel or 0) end
    local all = corners == "all"
    local mid, right, left = Texture(), Texture(), all and Texture() or nil
    mid:SetPoint("TOPLEFT", all and radius or 0, 0)
    mid:SetPoint("BOTTOMRIGHT", -radius, 0)
    right:SetPoint("TOPRIGHT", 0, -radius)
    right:SetPoint("BOTTOMLEFT", frame, "BOTTOMRIGHT", -radius, radius)
    if left then
        left:SetPoint("TOPLEFT", 0, -radius)
        left:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", radius, radius)
    end
    local pieces, cornerTextures = { mid, right, left }, {}
    for _, key in ipairs(all and CORNER_KEYS or { "tr", "br" }) do
        local corner = Texture()
        corner:SetTexture(CORNERS .. "fill-" .. key)
        corner:SetPoint(CORNER_POINT[key])
        corner:SetSize(radius, radius)
        table.insert(cornerTextures, corner)
    end
    local fill = {}
    function fill.SetColor(_, r, g, b, a)
        for _, piece in ipairs(pieces) do piece:SetColorTexture(r, g, b, a) end
        for _, corner in ipairs(cornerTextures) do corner:SetVertexColor(r, g, b, a) end
    end
    function fill.SetShown(_, shown)
        for _, piece in ipairs(pieces) do piece:SetShown(shown) end
        for _, corner in ipairs(cornerTextures) do corner:SetShown(shown) end
    end
    function fill:Show() self:SetShown(true) end
    function fill:Hide() self:SetShown(false) end
    return fill
end

-- A soft drop shadow around a window (Media/Corners/shadow, 9-sliced: the
-- corners keep their shape, the edges stretch). EllesmereUI's panel shadow,
-- measured from its art: a third black at the edge, fading out over 48 units
-- (theirs trails on, under 5%), centred. The image holds the alpha; it's
-- drawn in plain black. Clients without
-- sliced textures get no shadow rather than a stretched blur.
function ns.CreateShadow(frame)
    local shadow = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
    if not shadow.SetTextureSliceMargins then
        shadow:Hide()
        return shadow
    end
    shadow:SetTexture(CORNERS .. "shadow")
    shadow:SetTextureSliceMargins(56, 56, 56, 56)
    if shadow.SetTextureSliceMode and Enum and Enum.UITextureSliceMode then
        shadow:SetTextureSliceMode(Enum.UITextureSliceMode.Stretched)
    end
    shadow:SetPoint("TOPLEFT", -48, 48)
    shadow:SetPoint("BOTTOMRIGHT", 48, -48)
    shadow:SetVertexColor(0, 0, 0, 1)
    return shadow
end

-- Item icons: a square with slightly rounded corners (Media/Corners).
ns.ICON_MASK = CORNERS .. "rounded-mask"

-- A sidebar: a darker, full-height strip down a window's left side, inside its
-- border, its outer corners rounded to fit the window's. Pieces, so nothing
-- overlaps (the colour is translucent): a band right of the corner radius, a
-- band between the corners, and the two left corners.
function ns.CreateSidebar(frame, width)
    local band = frame:CreateTexture(nil, "BACKGROUND", nil, 2)
    local side = frame:CreateTexture(nil, "BACKGROUND", nil, 2)
    local corners = {}
    for _, key in ipairs({ "tl", "bl" }) do
        corners[key] = frame:CreateTexture(nil, "BACKGROUND", nil, 2)
        corners[key]:SetTexture(CORNERS .. "fill-" .. key)
    end
    return function(color)
        local px, r = Pixel(frame), RADIUS
        band:ClearAllPoints()
        band:SetPoint("TOPLEFT", r, -px)
        band:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", width, px)
        band:SetColorTexture(unpack(color))
        side:ClearAllPoints()
        side:SetPoint("TOPLEFT", px, -r)
        side:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", r, r)
        side:SetColorTexture(unpack(color))
        for key, corner in pairs(corners) do
            local point, sx, sy = CORNER_POINT[key], CORNER_SIGN[key][1], CORNER_SIGN[key][2]
            corner:ClearAllPoints()
            corner:SetPoint(point, sx * px, sy * px)
            corner:SetSize(r - px, r - px)
            corner:SetVertexColor(unpack(color))
        end
    end
end

-- Redraw when the screen or UI scale changes, so 1px lines stay 1px.
ns.On("UI_SCALE_CHANGED", function() ns.Fire("STYLE_CHANGED") end)
ns.On("DISPLAY_SIZE_CHANGED", function() ns.Fire("STYLE_CHANGED") end)
