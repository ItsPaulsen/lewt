-- Lewt's look: a near-black panel with a black 1px border, round portraits,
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
-- at any UI scale.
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
ns.ACCENT = ACCENT

ns.STYLE_FONT = LATIN_FONT_OK and EXPRESSWAY or nil -- Lewt's font, where it has the letters

local STYLE = {
    line = 13,      -- text line height for 11pt text
    fontSize = 11,  -- condensed, like AtlasLoot; secondary numbers go one smaller
    -- HUD surface (the widget): light over the game, so the world shows through.
    bg = { 2 / 255, 2 / 255, 2 / 255, 0.80 },
    -- Window surface (the loot window): opaque for reading, neutral as
    -- EllesmereUI's Dark Mode frames (#111111, no warm tint), a touch lighter
    -- at the top for depth. Fully opaque: the list's fades are painted in
    -- this colour, and with any of the world showing through, their edge
    -- flickered as the window moved over it.
    windowBg = { 0x11 / 255, 0x11 / 255, 0x11 / 255, 1 },     -- #111111
    windowBgTop = { 0x17 / 255, 0x17 / 255, 0x17 / 255, 1 },  -- #171717
    -- The browser's sidebar (navigation): a black wash over the window surface.
    sidebarBg = { 0, 0, 0, 0.30 },
    -- The panel border: solid black, as dark-mode unit frames. It cuts the
    -- panel out of the world behind it, and stays quieter than a light line.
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

-- Shared values the pieces of Lewt reuse rather than restate.
-- Bordered controls inside a panel (search, close box, checkboxes): white 10%
-- at rest, 20% on hover or focus. A light edge, unlike the panels' black one,
-- so they read as something to use.
ns.BORDER_REST, ns.BORDER_HOVER = { 1, 1, 1, 0.10 }, { 1, 1, 1, 0.20 }
-- Hairline dividers peak at this much white in their middle.
ns.HAIRLINE_A = 0.12
-- Muted lines in tooltips ("Killed at", hints).
ns.TIP_MUTED = { 0.6, 0.6, 0.6 }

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

-- Round a length to whole screen pixels (at least one). Panels are built
-- from pieces laid edge to edge; where a join falls between two pixels the
-- game can leave a 1px gap that shows the world through. Snapped joins can't.
local function Snap(value, px)
    return math.max(px, math.floor(value / px + 0.5) * px)
end
ns.Snap = Snap

-- Put a frame on whole screen pixels: its size, and its top-left corner
-- (re-anchored there). Call after sizing or moving it.
function ns.SnapFrame(frame)
    local px = Pixel(frame)
    local width, height = frame:GetSize()
    if width and height and width > 0 then frame:SetSize(Snap(width, px), Snap(height, px)) end
    local left, top = frame:GetLeft(), frame:GetTop()
    if not (left and top) then return end
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", Snap(left, px), Snap(top, px))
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

-- Every gradient in Lewt: a white fill shaded from one { r, g, b, a } to
-- another, left to right (HORIZONTAL) or bottom to top (VERTICAL). A client
-- without colour gradients gets the midpoint as a flat fill.
function ns.Gradient(texture, orientation, from, to)
    texture:SetColorTexture(1, 1, 1, 1)
    local ok = CreateColor and pcall(texture.SetGradient, texture, orientation,
        CreateColor(unpack(from)), CreateColor(unpack(to)))
    if not ok then texture:SetColorTexture(unpack(Lerp(from, to, 0.5))) end
end

local function SetGradient(texture, bottom, top) ns.Gradient(texture, "VERTICAL", bottom, top) end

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
        local px = Pixel(frame)
        local r = Snap(radius or RADIUS, px)
        local inner = r - px
        -- A radius of one screen pixel or less (a thin thumb on a scaled-down
        -- UI) leaves no curve to draw: square corners. A corner sized 0
        -- would show its image at full size instead of not at all.
        local round = inner > 0
        if not round then r, inner = 0, 0 end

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
            fills[key]:SetShown(round)
            rings[key]:SetShown(round)
            if round then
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

-- A soft drop shadow around a window: a light edge, 22% at the frame and gone
-- by 24 units, centred, tuned by eye against EllesmereUI in game. The straight sides are gradient strips, one per stretch of
-- the curve below, so they size exactly at any scale; the four corners are
-- one small image (Media/Corners/shadow-corner), mirrored.
-- Distance out (units) -> alpha (0-255). scripts/make-corners.py draws the
-- corner image from the same stops: keep the two in step.
local SHADOW_SPREAD, SHADOW_RADIUS = 24, 3 -- the radius follows the panels' corners
local SHADOW_STOPS = { { 0, 56 }, { 6, 36 }, { 12, 20 }, { 18, 8 }, { 24, 0 } }

-- A horizontal hairline as the browser's dividers: white from 0% at its ends
-- to 12% at its middle, 1 screen pixel tall. Two halves, one gradient each.
-- Returns a frame-less object: :SetPoints(left, right, y) places it between
-- two x offsets from parent's left, y up from its bottom; :Apply() redraws.
function ns.CreateHairline(parent)
    local line = { left = parent:CreateTexture(nil, "ARTWORK"), right = parent:CreateTexture(nil, "ARTWORK") }
    function line:SetPoints(x1, x2, y)
        local mid = (x1 + x2) / 2
        self.left:ClearAllPoints()
        self.left:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", x1, y)
        self.left:SetPoint("BOTTOMRIGHT", parent, "BOTTOMLEFT", mid, y)
        self.right:ClearAllPoints()
        self.right:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", mid, y)
        self.right:SetPoint("BOTTOMRIGHT", parent, "BOTTOMLEFT", x2, y)
    end
    function line:Apply()
        local px = Pixel(parent)
        self.left:SetHeight(px)
        self.right:SetHeight(px)
        ns.Gradient(self.left, "HORIZONTAL", { 1, 1, 1, 0 }, { 1, 1, 1, ns.HAIRLINE_A })
        ns.Gradient(self.right, "HORIZONTAL", { 1, 1, 1, ns.HAIRLINE_A }, { 1, 1, 1, 0 })
    end
    function line:SetShown(shown)
        self.left:SetShown(shown)
        self.right:SetShown(shown)
    end
    return line
end

function ns.CreateShadow(frame)
    local function Texture() return frame:CreateTexture(nil, "BACKGROUND", nil, -8) end
    local function Fade(texture, orientation, fromA, toA)
        ns.Gradient(texture, orientation, { 0, 0, 0, fromA / 255 }, { 0, 0, 0, toA / 255 })
    end
    local px = Pixel(frame)
    local r = Snap(SHADOW_RADIUS, px)
    for k = 1, #SHADOW_STOPS - 1 do
        local d0, a0 = Snap(SHADOW_STOPS[k][1], px), SHADOW_STOPS[k][2]
        local d1, a1 = Snap(SHADOW_STOPS[k + 1][1], px), SHADOW_STOPS[k + 1][2]
        if k == 1 then d0 = 0 end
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
    local size = Snap(SHADOW_SPREAD, px) + r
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

-- Item icons: a square with slightly rounded corners (Media/Corners).
ns.ICON_MASK = CORNERS .. "rounded-mask"

-- A × (close, clear search) as one white image, tinted where it's used.
ns.CROSS = CORNERS .. "cross"
ns.CHEVRON = CORNERS .. "chevron" -- ›, for the breadcrumb
ns.GEAR = CORNERS .. "gear" -- ⚙, the loot window's settings
ns.CHEVRON_DOWN = CORNERS .. "chevron-down" -- ▾, for the category switcher
ns.CHECK = "Interface\\RaidFrame\\ReadyCheck-Ready" -- done: a killed boss, gear you have
ns.STAR, ns.STAR_FILLED = CORNERS .. "star", CORNERS .. "star-fill" -- the wishlist: to star, starred
-- The armour skills' own icons (the spellbook's Cloth, Leather, Mail, Plate
-- Mail), by armour subclass: what each armour type looks like in the game.
ns.ARMOR_ICON = {
    [1] = "Interface\\Icons\\INV_Chest_Cloth_21",
    [2] = "Interface\\Icons\\INV_Chest_Leather_09",
    [3] = "Interface\\Icons\\INV_Chest_Chain_05",
    [4] = "Interface\\Icons\\INV_Chest_Plate01",
}
ns.QUESTION_ICON = "Interface\\Icons\\INV_Misc_QuestionMark" -- loot not known, or not sent yet
ns.RESET = CORNERS .. "reset" -- ↺, the widget's reset button
ns.ARROW = CORNERS .. "arrow" -- ↙, flipped both ways with SetTexCoord for ↗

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
    -- Apply(color[, newWidth[, bottom]]): a new width for a sidebar that
    -- collapses; bottom: where it ends, above a footer (square there), or at
    -- the window's bottom (rounded).
    return function(color, newWidth, bottom)
        width = newWidth or width
        local px = Pixel(frame)
        local r = Snap(RADIUS, px)
        local above = bottom and Snap(bottom, px) or nil
        band:ClearAllPoints()
        band:SetPoint("TOPLEFT", r, -px)
        band:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", Snap(width, px), above or px)
        band:SetColorTexture(unpack(color))
        side:ClearAllPoints()
        side:SetPoint("TOPLEFT", px, -r)
        side:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", r, above or r)
        side:SetColorTexture(unpack(color))
        for key, corner in pairs(corners) do
            local point, sx, sy = CORNER_POINT[key], CORNER_SIGN[key][1], CORNER_SIGN[key][2]
            corner:ClearAllPoints()
            corner:SetPoint(point, sx * px, sy * px)
            corner:SetSize(math.max(r - px, 0.01), math.max(r - px, 0.01)) -- never 0 (full size)
            corner:SetShown(r - px > 0 and (key ~= "bl" or not above))
            corner:SetVertexColor(unpack(color))
        end
    end
end

-- Lewt's own tooltips (on the game's GameTooltip). Some lines get another
-- font size for this tooltip only: each is put back when the tooltip is
-- cleared, so other tooltips are untouched.
local resized = {}
local function AddResized(text, size, r, g, b, wrap)
    GameTooltip:AddLine(text, r, g, b, wrap)
    local line = _G["GameTooltipTextLeft" .. GameTooltip:NumLines()]
    if not line then return end
    local font, was, flags = line:GetFont()
    if not font then return end
    resized[line] = resized[line] or { font, was, flags }
    line:SetFont(font, size(was), flags)
end
GameTooltip:HookScript("OnTooltipCleared", function()
    for line, f in pairs(resized) do line:SetFont(f[1], f[2], f[3]) end
    wipe(resized)
end)
-- The title: white, two sizes under the game's tooltip title, in line with
-- the widget's and the loot strip's titles.
function ns.TooltipTitle(text)
    AddResized(text, function(size) return size - 2 end, 1, 1, 1)
end
-- A small gap: a blank line is a whole text line tall, so it's shrunk.
function ns.TooltipGap(height)
    AddResized(" ", function() return height end)
end
-- A hint at the foot: muted, one size under the body text, so it reads as
-- help, not content. A long one wraps at the tooltip's usual width instead
-- of stretching it ("Hides cloth, mail, plate, ...").
function ns.TooltipHint(text)
    local r, g, b = unpack(ns.TIP_MUTED)
    AddResized(text, function(size) return size - 1 end, r, g, b, true)
end

-- The wishlist mark: a small star in the accent in a frame's top right
-- corner, a dark star a little larger behind it so it stays clear on light
-- art. Hidden until shown. Returns the star and its edge (show both).
function ns.WishMark(parent, sublevel, size, edge)
    local back = parent:CreateTexture(nil, "OVERLAY", nil, sublevel)
    back:SetSize(size + edge, size + edge)
    back:SetTexture(ns.STAR_FILLED)
    back:SetVertexColor(0, 0, 0, 0.85)
    local mark = parent:CreateTexture(nil, "OVERLAY", nil, sublevel + 1)
    mark:SetSize(size, size)
    mark:SetPoint("TOPRIGHT")
    mark:SetTexture(ns.STAR_FILLED)
    mark:SetVertexColor(unpack(ACCENT))
    back:SetPoint("CENTER", mark)
    mark:Hide()
    back:Hide()
    return mark, back
end

-- Motion: fades only, short, easing out. Nothing slides: the game draws
-- text on whole pixels, so text in a moving frame shakes. Appearing takes a
-- little longer than going away (a close is asked for; nobody should wait
-- on it).
ns.FADE_IN, ns.FADE_OUT = 0.16, 0.12

-- Fades write the frame's alpha each frame (one driver for all), rather
-- than an Alpha animation: a masked texture (the rounded corners) doesn't
-- follow an animation's alpha and drew too bright until redrawn.
local fades = {} -- frame -> { from, to, start, duration, out, done }
local driver
local function Step()
    local now, running = GetTime(), false
    for frame, f in pairs(fades) do
        local p = math.min(1, (now - f.start) / f.duration)
        -- Ease out arriving (fast, then settling); ease in leaving.
        local e = f.out and (1 - (1 - p) ^ 3) or p ^ 3
        frame:SetAlpha(f.from + (f.to - f.from) * e)
        if p >= 1 then
            fades[frame] = nil
            if f.done then f.done(frame) end
        else
            running = true
        end
    end
    if not running and not next(fades) then driver:Hide() end
end
local function Tween(frame, from, to, duration, out, done)
    if not driver then
        driver = CreateFrame("Frame")
        driver:SetScript("OnUpdate", Step)
    end
    fades[frame] = { from = from, to = to, start = GetTime(), duration = duration, out = out, done = done }
    frame:SetAlpha(from)
    driver:Show()
end

-- "in" or "out" while a fade plays on frame.
function ns.Fading(frame)
    local f = fades[frame]
    return f and (f.to > f.from and "in" or "out") or nil
end

-- A shown frame fades in, from where it is (0 if it wasn't fading).
function ns.FadeIn(frame)
    local from = fades[frame] and (frame:GetAlpha() or 0) or 0
    Tween(frame, from, 1, ns.FADE_IN, true)
end

-- A shown frame fades out, then hides, its alpha back to full; hidden
-- already: nothing to do.
function ns.FadeOut(frame)
    if not frame:IsShown() or ns.Fading(frame) == "out" then return end
    Tween(frame, frame:GetAlpha() or 1, 0, ns.FADE_OUT, false, function(f)
        f:Hide()
        f:SetAlpha(1)
    end)
end

-- A shown texture (no text) pops in: from a little smaller, fading up.
function ns.Pop(texture)
    local group = texture._lewtPop
    if not group then
        group = texture:CreateAnimationGroup()
        local scale = group:CreateAnimation("Scale")
        if scale.SetScaleFrom then
            scale:SetScaleFrom(0.6, 0.6)
            scale:SetScaleTo(1, 1)
        else
            scale:SetScale(1 / 0.6, 1 / 0.6) -- older clients: by a factor
        end
        scale:SetOrigin("CENTER", 0, 0)
        local alpha = group:CreateAnimation("Alpha")
        alpha:SetFromAlpha(0)
        alpha:SetToAlpha(1)
        for _, a in ipairs({ scale, alpha }) do
            a:SetDuration(ns.FADE_IN)
            a:SetSmoothing("OUT")
        end
        texture._lewtPop = group
    end
    group:Restart()
end

-- Redraw when the screen or UI scale changes, so 1px lines stay 1px.
ns.On("UI_SCALE_CHANGED", function() ns.Fire("STYLE_CHANGED") end)
ns.On("DISPLAY_SIZE_CHANGED", function() ns.Fire("STYLE_CHANGED") end)
