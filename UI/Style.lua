-- Lewt's look: a near-black panel with a faint white 1px border, round portraits,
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
    -- The panel border, as EllesmereUI's "Original" frame (measured from its
    -- art): a faint white line, a little brighter along the top edge.
    borderColor = { 1, 1, 1, 0.10 },
    borderTop = { 1, 1, 1, 0.20 },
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
local RADIUS = 3 -- as EllesmereUI's frame corners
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

-- radius defaults to the panels' 3; other boxes (the search box, item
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
        -- A brighter top edge, unless a caller set its own border colour.
        if not borderColor and style.borderTop then edges.top:SetColorTexture(unpack(style.borderTop)) end
        for _, key in ipairs(CORNER_KEYS) do rings[key]:SetVertexColor(unpack(border)) end
    end

    -- The window's gradient depends on its height; the widget changes size.
    frame:HookScript("OnSizeChanged", function()
        if last then Apply(last[1], last[2], last[3]) end
    end)
    return Apply
end

-- A soft drop shadow around a window: a light edge, 22% at the frame and gone
-- by 24 units, centred, tuned by eye against EllesmereUI in game. The straight sides are gradient strips, one per stretch of
-- the curve below, so they size exactly at any scale; the four corners are
-- one small image (Media/Corners/shadow-corner), mirrored.
-- Distance out (units) -> alpha (0-255). scripts/make-corners.py draws the
-- corner image from the same stops: keep the two in step.
local SHADOW_SPREAD, SHADOW_RADIUS = 24, 3 -- the radius follows the panels' corners
local SHADOW_STOPS = { { 0, 56 }, { 6, 36 }, { 12, 20 }, { 18, 8 }, { 24, 0 } }

function ns.CreateShadow(frame)
    local function Texture() return frame:CreateTexture(nil, "BACKGROUND", nil, -8) end
    local function Fade(texture, orientation, fromA, toA)
        texture:SetColorTexture(1, 1, 1, 1)
        local ok = CreateColor and pcall(texture.SetGradient, texture, orientation,
            CreateColor(0, 0, 0, fromA / 255), CreateColor(0, 0, 0, toA / 255))
        if not ok then texture:SetColorTexture(0, 0, 0, (fromA + toA) / 510) end
    end
    local r = SHADOW_RADIUS
    for k = 1, #SHADOW_STOPS - 1 do
        local d0, a0 = SHADOW_STOPS[k][1], SHADOW_STOPS[k][2]
        local d1, a1 = SHADOW_STOPS[k + 1][1], SHADOW_STOPS[k + 1][2]
        -- Gradients run left to right (HORIZONTAL) or bottom to top (VERTICAL).
        local top = Texture()
        top:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", r, d0)
        top:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -r, d1)
        Fade(top, "VERTICAL", a0, a1)
        local bottom = Texture()
        bottom:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", r, -d0)
        bottom:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -r, -d1)
        Fade(bottom, "VERTICAL", a1, a0)
        local left = Texture()
        left:SetPoint("TOPRIGHT", frame, "TOPLEFT", -d0, -r)
        left:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", -d1, r)
        Fade(left, "HORIZONTAL", a1, a0)
        local right = Texture()
        right:SetPoint("TOPLEFT", frame, "TOPRIGHT", d0, -r)
        right:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", d1, r)
        Fade(right, "HORIZONTAL", a0, a1)
    end
    -- Corners: the image is the top-left one; texcoords mirror it for the rest.
    local size = SHADOW_SPREAD + r
    local corners = {
        { "BOTTOMRIGHT", "TOPLEFT", r, -r, 0, 1, 0, 1 },
        { "BOTTOMLEFT", "TOPRIGHT", -r, -r, 1, 0, 0, 1 },
        { "TOPRIGHT", "BOTTOMLEFT", r, r, 0, 1, 1, 0 },
        { "TOPLEFT", "BOTTOMRIGHT", -r, r, 1, 0, 1, 0 },
    }
    for _, c in ipairs(corners) do
        local corner = Texture()
        corner:SetTexture(CORNERS .. "shadow-corner")
        corner:SetVertexColor(0, 0, 0, 1)
        corner:SetSize(size, size)
        corner:SetPoint(c[1], frame, c[2], c[3], c[4])
        corner:SetTexCoord(c[5], c[6], c[7], c[8])
    end
end

-- An on/off switch, as EllesmereUI's (values from its code, at 0.8 scale to
-- suit Lewt's smaller text): a pill track and a round knob inset 2.
--   off  track #444 at 65%, knob white at 50%, on the left
--   on   track in the accent at 75%, knob white, on the right
-- It slides between them in 0.075s, colours blending along.
-- Returns an object with :SetOn(on, animate) and :SetAccent(r, g, b).
local SWITCH_W, SWITCH_H, SWITCH_PAD, SWITCH_DUR = 32, 16, 2, 0.075
local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

function ns.CreateSwitch(parent)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetSize(SWITCH_W, SWITCH_H)
    local h = SWITCH_H

    -- The track: a middle band and two half circles (a circle mask laid over
    -- each half-width end), so the translucent pieces never overlap.
    local track = {}
    local function Piece(left, right)
        local t = frame:CreateTexture(nil, "BACKGROUND")
        t:SetPoint("TOPLEFT", left, 0)
        t:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", right, 0)
        table.insert(track, t)
        return t
    end
    Piece(h / 2, SWITCH_W - h / 2)
    for _, side in ipairs({ { 0, h / 2, 0 }, { SWITCH_W - h / 2, SWITCH_W, SWITCH_W - h } }) do
        local cap = Piece(side[1], side[2])
        local mask = frame:CreateMaskTexture()
        mask:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetPoint("TOPLEFT", side[3], 0)
        mask:SetSize(h, h)
        cap:AddMaskTexture(mask)
    end

    local d = h - 2 * SWITCH_PAD
    local knob = frame:CreateTexture(nil, "ARTWORK")
    knob:SetSize(d, d)
    local knobMask = frame:CreateMaskTexture()
    knobMask:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    knobMask:SetAllPoints(knob)
    knob:AddMaskTexture(knobMask)

    local switch = { frame = frame, accent = { 1, 1, 1 } }
    local progress, target = 0, 0
    local function Mix(a, b, p) return a + (b - a) * p end
    local function Apply(p)
        local r, g, b = unpack(switch.accent)
        for _, piece in ipairs(track) do
            piece:SetColorTexture(Mix(0.267, r, p), Mix(0.267, g, p), Mix(0.267, b, p), Mix(0.65, 0.75, p))
        end
        knob:SetColorTexture(1, 1, 1, Mix(0.5, 1, p))
        knob:ClearAllPoints()
        knob:SetPoint("TOPLEFT", math.floor(Mix(SWITCH_PAD, SWITCH_W - SWITCH_PAD - d, p) + 0.5), -SWITCH_PAD)
    end
    frame:SetScript("OnUpdate", nil)
    local function Animate(_, elapsed)
        local step = elapsed / SWITCH_DUR
        progress = target > progress and math.min(target, progress + step) or math.max(target, progress - step)
        Apply(progress)
        if progress == target then frame:SetScript("OnUpdate", nil) end
    end
    function switch.SetOn(_, on, animate)
        target = on and 1 or 0
        if animate then
            frame:SetScript("OnUpdate", Animate)
        else
            progress = target
            Apply(progress)
        end
    end
    function switch.SetAccent(_, r, g, b)
        switch.accent = { r, g, b }
        Apply(progress)
    end
    Apply(progress)
    return switch
end

-- Item icons: a square with slightly rounded corners (Media/Corners).
ns.ICON_MASK = CORNERS .. "rounded-mask"

-- A × (close, clear search) as one white image, tinted where it's used.
ns.CROSS = CORNERS .. "cross"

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
