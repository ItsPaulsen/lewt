-- The loot browser: every dungeon and raid, its bosses and their loot, with
-- one search across all of it. Nothing here runs until it's first opened:
-- Build() creates the frames then, so the browser costs nothing before that.
--
--   ┌───────────────────────────────────────────────────────────────────┐
--   │ [Find an item or boss ]  Blackmaw Hold              Level 55–60 × │
--   │ Dungeons                 [■] 58 Withermaw      [■] Flamebreak Tal… │
--   │  Alcaz Prison   48–53    [■] 58 Bonesnout          Trinket         │
--   │ ▌Blackmaw Hold  55–60  ▌ [■] 60 Unbound Spirit [■] Cowl of Dark A… │
--   │ Raids                    [■] ?? Bloodmane          Head, Cloth     │
--   │  Onyxia's Lair     60                                              │
--   │ [ ] All levels                                                     │
--   │ [✓] Show widget                                                    │
--   └───────────────────────────────────────────────────────────────────┘
--
-- Three columns: instances by type and level; the picked instance's bosses
-- (portrait, level in your difficulty colour, name); the picked boss's loot
-- (icon, name in its quality colour, slot). Each pick fills the next column.
-- Hover an item for its tooltip, shift-click to link it, ctrl-click to try it on.
--
-- While the browser is open the widget shows too (a sample run when not in
-- an instance) and can be dragged into place.
local addonName, ns = ...
local L = ns.L

-- The compact sidebar's names: the common short forms players write.
local SHORT = {
    [389] = "RFC", [43] = "WC", [36] = "DM", [33] = "SFK", [34] = "Stocks",
    [48] = "BFD", [90] = "Gnomer", [47] = "RFK", [129] = "RFD", [70] = "Ulda",
    [209] = "ZF", [349] = "Mara", [109] = "ST", [230] = "BRD", [289] = "Scholo",
    [189003] = "SM:GY", [189004] = "SM:Lib", [189001] = "SM:Arm", [189002] = "SM:Cath",
    [429001] = "DM:E", [429002] = "DM:N", [429003] = "DM:W",
    [329001] = "Strat:L", [329002] = "Strat:UD",
    [229001] = "LBRS", [229002] = "UBRS",
    [249] = "Ony", [409] = "MC", [469] = "BWL", [509] = "AQ20", [531] = "AQ40", [309] = "ZG",
    -- Forever's own, as Warcraft Tavern's Forever dungeon guide writes them.
    [2999] = "RoL", [3065] = "HoT", [2998] = "ESW", [2959] = "CoD", [2970] = "DC",
    [3039] = "KDS", [2994] = "Alcaz", [2974] = "BMH", [3001] = "Terrace",
    -- Forever's raids: no short form had settled yet (2026-12-11), so the
    -- one word of the name; swap in what players write once there is one.
    [3052] = "Barrow", [2981] = "Hyjal",
}
-- Else the name's first word, past a leading "The".
local function ShortName(id, instance)
    local name = instance.name:gsub("^The ", "")
    return SHORT[id] or (name:match("^[^%s:]+") or name)
end

-- The player's class: its file name ("HUNTER") and its name ("Hunter").
local myClassName, myClassFile
if UnitClass then myClassName, myClassFile = UnitClass("player") end

local function Build()

    local W, H = 680, 480
    local COMPACT_H = 320 -- compact is shorter too
    local PAD = 8          -- outer inset, same as the widget; also between columns
    local GAP = 6          -- between related elements
    local CONTROL_H = 22   -- search box and header row height
    local ROW_INSET = 8    -- content inset inside a row, in every column
    local LIST_W = 170     -- column 1: instances
    local BOSS_W = 190     -- column 2: bosses
    local ROW_H = 20       -- instance row
    local BOSS_ROW_H = 34
    local PORTRAIT = 26    -- boss avatars, a little larger than item icons; inset 4 in their row, as the icons
    local ITEM_ROW_H = 32
    local ITEM_ICON = 24 -- inset 4 in its row, as before
    local GROUP_GAP = ITEM_ROW_H / 2 -- between groups of loot: half a row
    -- The sidebar: column 1, full height from the window's left edge to
    -- halfway across the gap to the bosses. Its rows run the full width,
    -- their text kept where the column's content starts.
    local SIDEBAR_W = PAD + LIST_W + PAD / 2
    -- Inside the sidebar, the same margin on both sides: controls (search,
    -- checkboxes) sit PAD in; row text sits PAD + ROW_INSET in, from the left
    -- for names and from the right for level ranges.
    local SIDE_INNER_W = SIDEBAR_W - 2 * PAD
    local SIDE_TEXT_X = PAD + ROW_INSET
    -- (Row text ends SIDE_TEXT_X in from the right too.)
    local BOSS_TEXT_X = 12 -- the bosses' content, title and headers: a little tighter, beside a portrait
    local wideBy = 0 -- the sidebar's room, shared by bosses and loot while the wishlist hides it (Layout)
    local WHEEL_STEP = 48
    -- EllesmereUI's input surface: dark and recessed (search field, close box).
    local SEARCH_BG = { 0.025, 0.025, 0.025, 0.35 } -- neutral, as the window
    -- Every bordered control (search field, close box, checkboxes) shares
    -- one border: white at 10% at rest, lifting to 20% on hover or focus.
    local BORDER_REST, BORDER_HOVER = ns.BORDER_REST, ns.BORDER_HOVER
    local ITEM_X = PAD + LIST_W + PAD + BOSS_W + PAD
    local ITEM_W = W - ITEM_X - PAD
    -- Compact: bosses without avatars in plain rows, and both columns
    -- narrower; long names end in "...".
    local COMPACT_BOSS_W, COMPACT_ITEM_W = 150, 220

    local FALLBACK_ICON = ns.QUESTION_ICON -- an item icon the game hasn't sent yet
    local GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local GetItemIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon

    local style, colors -- the active Lewt style, refreshed on show

    -- The compact sidebar's width: the widest short name with a row's own
    -- inset (ROW_INSET) on both sides, slimmer than the expanded sidebar's
    -- PAD + ROW_INSET; centred names need no more. Measured when the style
    -- is applied.
    local COMPACT_TEXT_X = ROW_INSET
    local compactW = SIDEBAR_W
    local function SideWidth() return ns.db.compact and compactW or SIDEBAR_W end
    -- The bosses' rows start where the sidebar ends, or in the wishlist (no
    -- sidebar) at the window's edge, so a selected row's bar sits on that edge
    -- as the sidebar's does. The space that was beside them is the rows' now;
    -- their content starts BOSS_TEXT_X in.
    local function BossWidth()
        return (ns.db.compact and COMPACT_BOSS_W or BOSS_W) + math.floor(wideBy / 2) + (wideBy > 0 and PAD or PAD / 2)
    end
    local function BossRowHeight() return ns.db.compact and ROW_H or BOSS_ROW_H end
    local function ItemWidth() return (ns.db.compact and COMPACT_ITEM_W or ITEM_W) + wideBy - math.floor(wideBy / 2) end
    local function Height() return ns.db.compact and COMPACT_H or H end

    -- Frame ----------------------------------------------------------------------

    local frame = CreateFrame("Frame", "LewtBrowser", UIParent)
    frame:Hide()
    frame:SetSize(W, H)
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    if frame.SetDontSavePosition then frame:SetDontSavePosition(true) end
    table.insert(UISpecialFrames, "LewtBrowser") -- Escape closes it
    local ApplyChrome = ns.CreateChrome(frame, "window")
    ns.CreateShadow(frame)

    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        ns.SnapFrame(self) -- whole pixels, so no seams open between pieces
        local point, _, relativePoint, x, y = self:GetPoint()
        ns.db.browserPoint = { point, relativePoint, x, y }
    end)

    local BODY_TOP = PAD + CONTROL_H + GAP

    -- Close: a ×, muted until hovered. One image (Media/Corners/cross), so a
    -- muted tint never doubles up where the strokes cross.
    local close = CreateFrame("Button", nil, frame)
    close:SetSize(CONTROL_H, CONTROL_H)
    close:SetPoint("TOPRIGHT", -PAD, -PAD)
    close.icon = close:CreateTexture(nil, "ARTWORK")
    close.icon:SetSize(12, 12)
    close.icon:SetPoint("CENTER")
    close.icon:SetTexture(ns.CROSS)
    -- Boxed like the search field: its dark recessed surface and faint border
    -- (10% white, 15% on hover), 3px corners.
    local ApplyCloseBox = ns.CreateChrome(close, nil, 3)
    local function TintClose(hover)
        close.icon:SetVertexColor(unpack(hover and colors.value or colors.label))
        -- On hover only the border lifts (and the × turns white); the surface stays.
        ApplyCloseBox(style, hover and BORDER_HOVER or BORDER_REST, SEARCH_BG)
    end
    close:SetScript("OnEnter", function() TintClose(true) end)
    close:SetScript("OnLeave", function() TintClose(false) end)
    -- Closing: the window fades out, and the sample widget with it, both
    -- at once (not the widget after the window has gone).
    function frame.Close()
        if ns.Fading(frame) ~= "out" then ns.SetPreview(false) end
        ns.FadeOut(frame)
    end
    close:SetScript("OnClick", function() frame.Close() end)

    -- Compact: a ↙ beside the close, as EllesmereUI's window controls, that
    -- shrinks the window (short names, no avatars, narrower columns); ↗ grows
    -- it back. Boxed exactly like the close. Its click is set up with Layout.
    local collapse = CreateFrame("Button", nil, frame)
    collapse:SetSize(CONTROL_H, CONTROL_H)
    collapse:SetPoint("RIGHT", close, "LEFT", -GAP, 0)
    collapse.icon = collapse:CreateTexture(nil, "ARTWORK")
    collapse.icon:SetSize(12, 12)
    collapse.icon:SetPoint("CENTER")
    collapse.icon:SetTexture(ns.ARROW)
    local ApplyCollapseBox = ns.CreateChrome(collapse, nil, 3)
    local function TintCollapse(hover)
        collapse.icon:SetVertexColor(unpack(hover and colors.value or colors.label))
        ApplyCollapseBox(style, hover and BORDER_HOVER or BORDER_REST, SEARCH_BG)
    end
    -- Its tooltip names what it does now: "Compact", or "Expand" when compact
    -- (the ↙ isn't self-evident; the × is, so it has none).
    collapse:SetScript("OnEnter", function(self)
        TintCollapse(true)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        ns.TooltipTitle(ns.db.compact and L.EXPAND or L.COMPACT)
        GameTooltip:Show()
    end)
    collapse:SetScript("OnLeave", function() TintCollapse(false) GameTooltip:Hide() end)

    -- The wishlist: a ★ beside the compact button, boxed the same. An outline
    -- normally; filled in the accent, its border too, while the wishlist is
    -- open. Its click is set up with the list. With starred items you don't
    -- have yet, their count follows the star, a size down, in the star's
    -- colour, and the box widens to hold it (the same inset both ends).
    local wishButton = CreateFrame("Button", nil, frame)
    wishButton.iconSize, wishButton.countGap = 12, 3 -- (fields: Build is at Lua's 200-locals limit)
    wishButton:SetSize(CONTROL_H, CONTROL_H)
    wishButton:SetPoint("RIGHT", collapse, "LEFT", -GAP, 0)
    wishButton.icon = wishButton:CreateTexture(nil, "ARTWORK")
    wishButton.icon:SetSize(wishButton.iconSize, wishButton.iconSize)
    wishButton.icon:SetPoint("CENTER")
    wishButton.count = wishButton:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    wishButton.count:SetPoint("LEFT", wishButton.icon, "RIGHT", wishButton.countGap, 0)
    local ApplyWishBox = ns.CreateChrome(wishButton, nil, 3)
    local wishOpen = false
    local function TintWish(hover)
        local tint = (wishOpen and colors.title) or (hover and colors.value) or colors.label
        wishButton.icon:SetTexture(wishOpen and ns.STAR_FILLED or ns.STAR)
        wishButton.icon:SetVertexColor(unpack(tint))
        local count = ns.NeededWishCount()
        local inset = (CONTROL_H - wishButton.iconSize) / 2
        wishButton.icon:ClearAllPoints()
        wishButton.count:SetShown(count > 0)
        if count > 0 then
            ns.StyleText(wishButton.count, "label", style, colors, style.fontSize - 1)
            wishButton.count:SetTextColor(unpack(tint))
            wishButton.count:SetText(count)
            wishButton.icon:SetPoint("LEFT", inset, 0)
            wishButton:SetWidth(inset + wishButton.iconSize + wishButton.countGap + (wishButton.count:GetStringWidth() or 0) + inset)
        else
            wishButton.icon:SetPoint("CENTER")
            wishButton:SetWidth(CONTROL_H)
        end
        ApplyWishBox(style, (wishOpen and colors.title) or (hover and BORDER_HOVER) or BORDER_REST, SEARCH_BG)
    end
    wishButton:SetScript("OnEnter", function(self)
        TintWish(true)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        ns.TooltipTitle(L.WISHLIST)
        GameTooltip:Show()
    end)
    wishButton:SetScript("OnLeave", function() TintWish(false) GameTooltip:Hide() end)

    -- Header (over columns 2 and 3): instance name, its level range by the close.
    local heading = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    heading:SetPoint("TOPLEFT", SIDEBAR_W + BOSS_TEXT_X, -PAD) -- placed in Layout
    heading:SetHeight(CONTROL_H)
    heading:SetJustifyH("LEFT")
    heading:SetWordWrap(false)
    heading:SetPoint("RIGHT", wishButton, "LEFT", -GAP, 0)

    -- Search -----------------------------------------------------------------------

    local search = CreateFrame("EditBox", nil, frame)
    -- At the right end of the settings row, along the window's bottom (the
    -- category box has the sidebar's top). Placed in Layout.
    search:SetSize(SIDE_INNER_W, CONTROL_H) -- the sidebar's width (Layout keeps it so)
    search:SetAutoFocus(false)
    search:SetTextInsets(ROW_INSET, CONTROL_H, 0, 0) -- room for the clear × on the right
    -- Rounded, like the panels but smaller. The border lights up while the
    -- box has focus or holds text, so a filtered list always shows why.
    local ApplySearch = ns.CreateChrome(search, nil, 3)
    -- EllesmereUI's search field: a dark, recessed surface and a faint white
    -- border (10% at rest, 20% on hover). It turns accent while it has focus
    -- or holds text, so it's clear where typing goes and why a list is
    -- filtered.
    local function UpdateSearchBorder()
        -- Accent while you're typing in it, or while a search is filtering the
        -- list; otherwise the shared border, lifting on hover.
        local border
        if search:HasFocus() or search:GetText() ~= "" then
            border = colors.title
        elseif search:IsMouseOver() then
            border = BORDER_HOVER
        else
            border = BORDER_REST
        end
        ApplySearch(style, border, SEARCH_BG)
    end

    -- Clear: a drawn × inside the box, there only while it holds text.
    local clear = CreateFrame("Button", nil, search)
    clear:SetSize(CONTROL_H, CONTROL_H)
    clear:SetPoint("RIGHT")
    clear:Hide()
    clear.icon = clear:CreateTexture(nil, "ARTWORK")
    clear.icon:SetSize(9, 9)
    clear.icon:SetPoint("CENTER")
    clear.icon:SetTexture(ns.CROSS)
    local function TintClear(hover)
        clear.icon:SetVertexColor(unpack(hover and colors.value or colors.label)) -- as the other icons
    end
    clear:SetScript("OnEnter", function() TintClear(true) end)
    clear:SetScript("OnLeave", function() TintClear(false) end)
    clear:SetScript("OnClick", function()
        search:SetText("")
        search:ClearFocus()
    end)
    search.placeholder = search:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    search.placeholder:SetPoint("LEFT", ROW_INSET, 0)
    search:SetScript("OnEscapePressed", function(self)
        if self:GetText() ~= "" then self:SetText("") else self:ClearFocus() end
    end)
    search:SetScript("OnEnterPressed", search.ClearFocus)
    search:SetScript("OnEditFocusGained", UpdateSearchBorder)
    search:SetScript("OnEditFocusLost", UpdateSearchBorder)
    search:SetScript("OnEnter", UpdateSearchBorder)
    search:SetScript("OnLeave", UpdateSearchBorder)

    -- Scrolling areas ----------------------------------------------------------------
    -- A plain scroll frame moved by the mouse wheel: no scroll bar to style or
    -- draw, and nothing to update while it isn't scrolling.

    local function CreateScrollArea(left, width, bottom)
        local scroll = CreateFrame("ScrollFrame", nil, frame)
        scroll:SetPoint("TOPLEFT", left, -BODY_TOP)
        scroll:SetPoint("BOTTOMLEFT", left, bottom)
        scroll:SetWidth(width)
        local child = CreateFrame("Frame", nil, scroll)
        child:SetSize(width, 1)
        scroll:SetScrollChild(child)
        scroll:EnableMouseWheel(true)
        scroll:SetScript("OnMouseWheel", function(self, delta)
            local max = math.max(0, child:GetHeight() - self:GetHeight())
            self:SetVerticalScroll(math.min(max, math.max(0, self:GetVerticalScroll() - delta * WHEEL_STEP)))
        end)
        return scroll, child
    end

    -- The settings sit in one row along the window's bottom, under a
    -- hairline across it; the sidebar and the columns end at that line. The
    -- list starts at the window's very edge, so a selected row's bar covers
    -- the 1px window border instead of sitting beside it. The list runs down
    -- to the line, under an 8px fade, so scrolling text melts away before it
    -- reaches it.
    local LINE_Y = PAD + CONTROL_H + PAD -- the bar's controls: as much space over them as under
    local FADE_H = 8
    local listScroll, list = CreateScrollArea(0, SIDEBAR_W, LINE_Y + 1)
    local bossScroll, bossList = CreateScrollArea(SIDEBAR_W, BOSS_W, PAD) -- placed in Layout
    local itemScroll, itemList = CreateScrollArea(ITEM_X, ITEM_W, PAD)

    -- The loot's scroll bar, as EllesmereUI's: a thin rounded thumb in the
    -- margin right of the column, no track, shown only when the loot doesn't fit.
    -- Its length is the share of the loot in view; it follows the wheel,
    -- can be dragged, and brightens on hover.
    local THUMB_W, THUMB_MIN = 3, 16
    local THUMB_REST, THUMB_HOVER = { 1, 1, 1, 0.18 }, { 1, 1, 1, 0.35 }
    local thumb = CreateFrame("Frame", nil, frame)
    thumb:SetFrameLevel(itemScroll:GetFrameLevel() + 6)
    thumb:SetWidth(THUMB_W)
    thumb:EnableMouse(true)
    local applyThumb = ns.CreateChrome(thumb, nil, THUMB_W / 2)
    local function TintThumb()
        if not style then return end
        local on = thumb.dragging or thumb:IsMouseOver()
        applyThumb(style, { 0, 0, 0, 0 }, on and THUMB_HOVER or THUMB_REST)
    end
    local function MaxScroll()
        return math.max(0, (itemList:GetHeight() or 0) - (itemScroll:GetHeight() or 0))
    end
    local function UpdateThumb()
        local view, content = itemScroll:GetHeight() or 0, itemList:GetHeight() or 0
        if content <= view + 0.5 or view <= 0 then
            thumb:Hide()
            return
        end
        local px = ns.Pixel(frame)
        local h = ns.Snap(math.max(THUMB_MIN, view * view / content), px)
        local y = ns.Snap((itemScroll:GetVerticalScroll() or 0) / MaxScroll() * (view - h), px)
        thumb:SetHeight(h)
        thumb:ClearAllPoints()
        -- In the margin right of the loot column, clear of the rows' hover:
        -- 3px past the column, 2px inside the window's border.
        thumb:SetPoint("TOPLEFT", itemScroll, "TOPRIGHT", ns.Snap(PAD - THUMB_W - 2, px), -y)
        thumb:Show()
        TintThumb()
    end
    itemScroll:HookScript("OnVerticalScroll", UpdateThumb)
    thumb:SetScript("OnEnter", TintThumb)
    thumb:SetScript("OnLeave", TintThumb)
    thumb:SetScript("OnMouseDown", function(self)
        local _, cursorY = GetCursorPosition()
        self.dragging = { cursorY / self:GetEffectiveScale(), itemScroll:GetVerticalScroll() or 0 }
        TintThumb()
    end)
    thumb:SetScript("OnMouseUp", function(self)
        self.dragging = nil
        TintThumb()
    end)
    thumb:SetScript("OnUpdate", function(self)
        if not self.dragging then return end
        local _, cursorY = GetCursorPosition()
        local moved = self.dragging[1] - cursorY / self:GetEffectiveScale()
        local view = itemScroll:GetHeight() or 1
        local travel = math.max(1, view - (self:GetHeight() or 0))
        local scroll = self.dragging[2] + moved / travel * MaxScroll()
        itemScroll:SetVerticalScroll(math.min(MaxScroll(), math.max(0, scroll)))
    end)

    -- Column 1 is navigation: a darker sidebar, full height, ending halfway
    -- across the gap to the bosses. Bosses and loot are split by one 1px
    -- line, inset to the content's top and bottom.
    local ApplySidebar = ns.CreateSidebar(frame, SIDEBAR_W)

    -- The hairline: 0% to 12% white at its middle and back, across the sidebar.
    -- The fade over the list's foot: the sidebar's own colour, solid at the
    -- line, clear 8px up. Both sit above the list in a frame of their own.
    local listFoot = CreateFrame("Frame", nil, frame)
    listFoot:SetFrameLevel(listScroll:GetFrameLevel() + 5)
    listFoot:SetPoint("BOTTOMLEFT", 0, LINE_Y)
    listFoot:SetSize(SIDEBAR_W, FADE_H + 1)
    local footLine = ns.CreateHairline(listFoot) -- placed in Layout
    -- Each fade: a solid band at the list's edge, then the gradient. A
    -- gradient's last pixel row is never quite opaque, so without the band
    -- the text showed through right at the edge. Placed in ApplyListFoot.
    local fade = listFoot:CreateTexture(nil, "BACKGROUND")
    local fadeSolid = listFoot:CreateTexture(nil, "BACKGROUND")
    local Gradient = ns.Gradient
    -- The same fade at the list's top, under the category box.
    local listHead = CreateFrame("Frame", nil, frame)
    listHead:SetFrameLevel(listScroll:GetFrameLevel() + 5)
    listHead:SetPoint("TOPLEFT", 0, -BODY_TOP)
    listHead:SetSize(SIDEBAR_W, FADE_H)
    local fadeTop = listHead:CreateTexture(nil, "BACKGROUND")
    local fadeTopSolid = listHead:CreateTexture(nil, "BACKGROUND")

    -- Each fade shows only when there's list to fade: the top one once you've
    -- scrolled down, the bottom one while there's more below.
    local function UpdateListFades()
        local scroll = listScroll:GetVerticalScroll() or 0
        local max = math.max(0, (list:GetHeight() or 0) - (listScroll:GetHeight() or 0))
        fadeTop:SetShown(scroll > 0.5)
        fadeTopSolid:SetShown(scroll > 0.5)
        fade:SetShown(scroll < max - 0.5)
        fadeSolid:SetShown(scroll < max - 0.5)
    end
    listScroll:HookScript("OnVerticalScroll", UpdateListFades)

    local FADE_SOLID = 2 -- the solid band, at the list's edge
    local function ApplyListFoot(footY, headY)
        local px = ns.Pixel(frame)
        -- Whole screen pixels, so no part-covered pixel row shows where a
        -- fade ends. Fades start 1px in, inside the window's border.
        local solid, fadeH = ns.Snap(FADE_SOLID, px), ns.Snap(FADE_H, px)
        listFoot:SetHeight(px + solid + fadeH)
        -- The band reaches 1px past the list's edge and the gradient overlaps
        -- the band by 1px: while the window is dragged it sits between whole
        -- pixels, and without the overlaps a sliver of list showed there.
        fadeSolid:ClearAllPoints()
        fadeSolid:SetPoint("BOTTOMLEFT", px, 0)
        fadeSolid:SetPoint("BOTTOMRIGHT", 0, 0)
        fadeSolid:SetHeight(px + solid)
        fade:ClearAllPoints()
        fade:SetPoint("BOTTOMLEFT", px, solid)
        fade:SetPoint("TOPRIGHT")
        listHead:SetHeight(solid + fadeH)
        fadeTopSolid:ClearAllPoints()
        fadeTopSolid:SetPoint("TOPLEFT", px, px)
        fadeTopSolid:SetPoint("TOPRIGHT", 0, px)
        fadeTopSolid:SetHeight(px + solid)
        fadeTop:ClearAllPoints()
        fadeTop:SetPoint("TOPLEFT", px, -(solid - px))
        fadeTop:SetPoint("BOTTOMRIGHT")
        footLine:Apply()
        -- The sidebar's colour at a height: the window's gradient there, under
        -- the sidebar's black wash.
        local wash = style.sidebarBg[4]
        local function SidebarColour(fromBottom)
            local t = fromBottom / Height()
            local c = {}
            for k = 1, 3 do
                c[k] = (style.windowBg[k] + (style.windowBgTop[k] - style.windowBg[k]) * t) * (1 - wash)
            end
            return c
        end
        local foot, head = SidebarColour(footY), SidebarColour(Height() - headY)
        Gradient(fade, "VERTICAL", { foot[1], foot[2], foot[3], 1 }, { foot[1], foot[2], foot[3], 0 })
        Gradient(fadeTop, "VERTICAL", { head[1], head[2], head[3], 0 }, { head[1], head[2], head[3], 1 })
        fadeSolid:SetColorTexture(foot[1], foot[2], foot[3], 1)
        fadeTopSolid:SetColorTexture(head[1], head[2], head[3], 1)
        UpdateListFades()
    end

    -- The boss and loot columns' fades: the dungeon list's build (a solid
    -- band at the edge reaching 1px past it, then the gradient overlapping
    -- the band by 1px, on whole pixels), in the window's own colour at that
    -- height. Each shows only when there's list past it.
    local function ColumnFades(scroll, child)
        local fades = {}
        local head, foot = CreateFrame("Frame", nil, frame), CreateFrame("Frame", nil, frame)
        for _, f in ipairs({ head, foot }) do f:SetFrameLevel(scroll:GetFrameLevel() + 5) end
        head:SetPoint("TOPLEFT", scroll, "TOPLEFT")
        head:SetPoint("TOPRIGHT", scroll, "TOPRIGHT")
        foot:SetPoint("BOTTOMLEFT", scroll, "BOTTOMLEFT")
        foot:SetPoint("BOTTOMRIGHT", scroll, "BOTTOMRIGHT")
        local headSolid, headFade = head:CreateTexture(nil, "BACKGROUND"), head:CreateTexture(nil, "BACKGROUND")
        local footSolid, footFade = foot:CreateTexture(nil, "BACKGROUND"), foot:CreateTexture(nil, "BACKGROUND")
        function fades.Update()
            local at = scroll:GetVerticalScroll() or 0
            local max = math.max(0, (child:GetHeight() or 0) - (scroll:GetHeight() or 0))
            head:SetShown(at > 0.5)
            foot:SetShown(at < max - 0.5)
        end
        function fades.Apply()
            local px = ns.Pixel(frame)
            local solid, fadeH = ns.Snap(FADE_SOLID, px), ns.Snap(FADE_H, px)
            -- At the window's edge (the wishlist's bosses): inside its border.
            local left = scroll == bossScroll and wideBy > 0 and px or 0
            head:SetPoint("TOPLEFT", scroll, "TOPLEFT", left, 0)
            foot:SetPoint("BOTTOMLEFT", scroll, "BOTTOMLEFT", left, 0)
            head:SetHeight(solid + fadeH)
            foot:SetHeight(solid + fadeH)
            headSolid:ClearAllPoints()
            headSolid:SetPoint("TOPLEFT", 0, px)
            headSolid:SetPoint("TOPRIGHT", 0, px)
            headSolid:SetHeight(px + solid)
            headFade:ClearAllPoints()
            headFade:SetPoint("TOPLEFT", 0, -(solid - px))
            headFade:SetPoint("BOTTOMRIGHT")
            footSolid:ClearAllPoints()
            footSolid:SetPoint("BOTTOMLEFT", 0, -px)
            footSolid:SetPoint("BOTTOMRIGHT", 0, -px)
            footSolid:SetHeight(px + solid)
            footFade:ClearAllPoints()
            footFade:SetPoint("BOTTOMLEFT", 0, solid - px)
            footFade:SetPoint("TOPRIGHT")
            -- The window's colour at the column's top and bottom.
            local function At(fromBottom)
                local t, c = fromBottom / Height(), {}
                for k = 1, 3 do c[k] = style.windowBg[k] + (style.windowBgTop[k] - style.windowBg[k]) * t end
                return c
            end
            local top, bottom = At(Height() - BODY_TOP), At(PAD)
            headSolid:SetColorTexture(top[1], top[2], top[3], 1)
            Gradient(headFade, "VERTICAL", { top[1], top[2], top[3], 0 }, { top[1], top[2], top[3], 1 })
            footSolid:SetColorTexture(bottom[1], bottom[2], bottom[3], 1)
            Gradient(footFade, "VERTICAL", { bottom[1], bottom[2], bottom[3], 1 }, { bottom[1], bottom[2], bottom[3], 0 })
            fades.Update()
        end
        scroll:HookScript("OnVerticalScroll", fades.Update)
        return fades
    end
    local bossFades = ColumnFades(bossScroll, bossList)
    local itemFades = ColumnFades(itemScroll, itemList)
    -- The boss/loot divider: the same hairline as above the switches, standing
    -- up: 0% to 12% white at its middle and back. Two halves, one gradient
    -- each, placed by Layout.
    local dividerTop = frame:CreateTexture(nil, "ARTWORK")
    local dividerBottom = frame:CreateTexture(nil, "ARTWORK")

    -- Item rows' hover: a faint light surface with rounded corners,
    -- concentric with the item icon's (its 3px radius plus the 4px the icon
    -- is inset), so the two curves run parallel. No border, no bar: it isn't
    -- a selection. Returns an object with Show and Hide.
    local HOVER_BG, CLEAR = { 1, 1, 1, 0.04 }, { 0, 0, 0, 0 }
    local function AddHover(row)
        local surface = CreateFrame("Frame", nil, row)
        surface:SetAllPoints()
        surface:SetFrameLevel(row:GetFrameLevel()) -- under the icon
        local apply = ns.CreateChrome(surface, nil, 3 + (ITEM_ROW_H - ITEM_ICON) / 2)
        surface:Hide()
        return {
            Show = function() apply(style, CLEAR, HOVER_BG); surface:Show() end,
            Hide = function() surface:Hide() end,
        }
    end

    -- A setting row: a checkbox, lined up with the list's text, then its label.
    -- EllesmereUI's checkbox logic at our scale: a 14px box with 3px corners,
    -- an accent square inset 3px when checked. The fill never changes; the
    -- border lifts on hover, and takes the accent when checked. The label rests
    -- at 80% and comes up on hover or when checked. Our fill is a step lighter
    -- than EllesmereUI's, to sit clear of the darker sidebar. The whole row toggles it; no hover surface.
    -- get() reads the setting; a click flips it and calls row.onChange (set
    -- later, where the renderers exist).
    local BOX, BOX_INSET = 14, 3
    local BOX_BG = { 0.14, 0.14, 0.14, 1 }
    local function UpdateCheckbox(row)
        local on = row.get()
        row.fill:SetShown(on)
        local border
        if on then
            local r, g, b = unpack(colors.title)
            border = { r, g, b, row.hovered and 0.6 or 0.4 }
        else
            border = row.hovered and BORDER_HOVER or BORDER_REST
        end
        row.applyBox(style, border, BOX_BG) -- the fill stays; only the border responds
        row.label:SetAlpha((on or row.hovered) and 1 or 0.8)
    end
    local checkboxes = {}
    local function Checkbox(labelKey, get, set)
        local row = CreateFrame("Button", nil, frame)
        row:SetSize(SIDE_INNER_W, CONTROL_H) -- sized to its label in Layout
        row.box = CreateFrame("Frame", nil, row)
        row.box:SetSize(BOX, BOX)
        row.box:SetPoint("LEFT", ROW_INSET, 0)
        row.applyBox = ns.CreateChrome(row.box, nil, 3)
        -- The checked square, its corners softened a touch (the item icons'
        -- mask: 1/8 of its size, 1px here). Masks clip images, not colour
        -- fills, so it's a white image tinted the accent.
        row.fill = row.box:CreateTexture(nil, "ARTWORK")
        row.fill:SetPoint("TOPLEFT", BOX_INSET, -BOX_INSET)
        row.fill:SetPoint("BOTTOMRIGHT", -BOX_INSET, BOX_INSET)
        row.fill:SetTexture(ns.WHITE)
        local fillMask = row.box:CreateMaskTexture()
        fillMask:SetTexture(ns.ICON_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        fillMask:SetAllPoints(row.fill)
        row.fill:AddMaskTexture(fillMask)
        row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.label:SetPoint("LEFT", row.box, "RIGHT", GAP, 0)
        row.label:SetPoint("RIGHT", -ROW_INSET, 0)
        row.label:SetJustifyH("LEFT")
        row.labelKey, row.get = labelKey, get
        row:SetScript("OnClick", function(self)
            set(not get())
            UpdateCheckbox(self)
            if self.onChange then self.onChange() end
        end)
        row:SetScript("OnEnter", function(self) self.hovered = true; UpdateCheckbox(self) end)
        row:SetScript("OnLeave", function(self) self.hovered = false; UpdateCheckbox(self) end)
        table.insert(checkboxes, row)
        return row
    end

    -- "All levels": off by default, so the list shows instances near your level.
    local levelToggle = Checkbox("ALL_LEVELS",
        function() return ns.db.allLevels == true end,
        function(on) ns.db.allLevels = on end)
    -- "Show widget": the widget's on/off switch.
    local widgetToggle = Checkbox("SHOW_WIDGET",
        function() return ns.db.shown end,
        function(on) ns.db.shown = on end)
    widgetToggle.onChange = function() ns.Fire("SETTINGS_CHANGED") end
    -- "Real reminder": the line to loot a Tarnished Undermine Real (on by default).
    Checkbox("REAL_REMINDER",
        function() return ns.db.realReminder ~= false end,
        function(on) ns.db.realReminder = on end)
    -- "Drops from" on item tooltips (on by default; Core/Sources.lua).
    Checkbox("ITEM_SOURCES",
        function() return ns.db.itemSources ~= false end,
        function(on) ns.db.itemSources = on end)
    -- "Minimap button": only where a minimap button can be made (Core/Slash.lua).
    local minimapToggle = Checkbox("MINIMAP_BUTTON",
        function() return ns.db.minimapButton ~= false end,
        function(on) ns.db.minimapButton = on end)
    minimapToggle.onChange = function() ns.UpdateMinimapButton() end

    -- Settings: a ⚙ at the bottom bar's right end, boxed as the window's
    -- controls; it opens a panel upward, in the category menu's style: a
    -- "Settings" heading over a divider, then the checkboxes. A click
    -- anywhere else closes it.
    frame.gear, frame.settings = CreateFrame("Button", nil, frame), CreateFrame("Frame", nil, frame)
    do
        local gear, settings = frame.gear, frame.settings
        gear:SetSize(CONTROL_H, CONTROL_H)
        gear.icon = gear:CreateTexture(nil, "ARTWORK")
        gear.icon:SetSize(13, 13)
        gear.icon:SetPoint("CENTER")
        gear.icon:SetTexture(ns.GEAR)
        local applyGear = ns.CreateChrome(gear, nil, 3)
        settings:SetFrameLevel(frame:GetFrameLevel() + 40)
        settings:EnableMouse(true)
        settings:Hide()
        local applySettings = ns.CreateChrome(settings, nil, 3)
        settings.title = settings:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        settings.title:SetPoint("TOPLEFT", ROW_INSET, -PAD / 2) -- a little in from the top, as from the side
        settings.title:SetHeight(CONTROL_H)
        -- The version, faint and a size down, at the heading row's right end
        -- (where the checkboxes' text ends). Only a packaged build has one;
        -- a dev copy's "@project-version@" shows nothing.
        settings.version = settings:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        settings.version:SetPoint("TOPRIGHT", -ROW_INSET, -PAD / 2)
        settings.version:SetHeight(CONTROL_H)
        settings.version:SetJustifyH("RIGHT")
        local getMeta = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
        local version = getMeta and getMeta(addonName, "Version")
        settings.versionText = version and not version:find("@", 1, true) and "v" .. version or ""
        function gear.Tint()
            local open, hover = settings:IsShown(), gear:IsMouseOver()
            -- Open: the border in the accent, the icon white (as the category
            -- box: its border, not its ▾, shows it's open).
            gear.icon:SetVertexColor(unpack((open or hover) and colors.value or colors.label))
            applyGear(style, (open and colors.title) or (hover and BORDER_HOVER) or BORDER_REST, SEARCH_BG)
        end
        -- The panel, laid out and shown: its rows the settings that apply.
        function settings.Open()
            applySettings(style, colors.title, { 0.035, 0.035, 0.035, 1 })
            ns.StyleText(settings.title, "value", style, colors)
            settings.title:SetText(L.SETTINGS)
            ns.StyleText(settings.version, "label", style, colors, style.fontSize - 1)
            settings.version:SetText(settings.versionText)
            -- No divider: the heading is a row like the others, one row's
            -- step over the first setting.
            local y, widest = PAD / 2 + CONTROL_H, (settings.title:GetStringWidth() or 0)
                + (settings.versionText ~= "" and GAP * 2 + (settings.version:GetStringWidth() or 0) or 0)
            for _, row in ipairs(checkboxes) do
                if row ~= levelToggle and (row ~= minimapToggle or ns.MinimapAvailable()) then
                    row:SetParent(settings)
                    row:ClearAllPoints()
                    row:SetPoint("TOPLEFT", 0, -y)
                    row:SetPoint("RIGHT")
                    row:Show()
                    widest = math.max(widest, BOX + GAP + (row.label:GetStringWidth() or 0))
                    y = y + CONTROL_H
                else
                    if row ~= levelToggle then row:Hide() end
                end
            end
            settings:SetSize(math.ceil(widest) + 2 * ROW_INSET, y + PAD / 2)
            settings:ClearAllPoints()
            settings:SetPoint("BOTTOMRIGHT", gear, "TOPRIGHT", 0, GAP / 2)
            if not settings:IsShown() then
                settings:Show()
                ns.FadeIn(settings) -- opening; a relayout while open doesn't fade
            end
            gear.Tint()
        end
        gear:SetScript("OnClick", function()
            if settings:IsShown() then settings:Hide() else settings.Open() end
        end)
        gear:SetScript("OnEnter", function(self)
            gear.Tint()
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            ns.TooltipTitle(L.SETTINGS)
            GameTooltip:Show()
        end)
        gear:SetScript("OnLeave", function() gear.Tint() GameTooltip:Hide() end)
        settings:SetScript("OnShow", function(self) pcall(self.RegisterEvent, self, "GLOBAL_MOUSE_DOWN") end)
        settings:SetScript("OnHide", function(self) self:UnregisterAllEvents() gear.Tint() end)
        settings:SetScript("OnEvent", function(self)
            if not self:IsMouseOver() and not gear:IsMouseOver() then self:Hide() end
        end)
        -- The settings live in the panel from the start (hidden with it).
        for _, row in ipairs(checkboxes) do
            if row ~= levelToggle then row:SetParent(settings) end
        end
    end
    -- Usable by your class: your class's icon in a box beside the ⚙, boxed
    -- the same. Off, it's dimmed and grey like the other controls' icons;
    -- on, in colour with the accent border, as the ★ when open. Hides the
    -- loot your class can't use (ns.UsableBy). Per character. Its click is
    -- set up with the list.
    frame.usable = CreateFrame("Button", nil, frame)
    do
        local usable = frame.usable
        usable:SetSize(CONTROL_H, CONTROL_H)
        usable.icon = usable:CreateTexture(nil, "ARTWORK")
        usable.icon:SetSize(14, 14)
        usable.icon:SetPoint("CENTER")
        local applyBox = ns.CreateChrome(usable, nil, 3)
        function usable.On() return ns.charDB.usableOnly == true end
        function usable.Tint()
            local tc = myClassFile and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[myClassFile]
            if tc then
                local inset = 0.02 -- inside the icon's own ring
                usable.icon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
                usable.icon:SetTexCoord(tc[1] + inset, tc[2] - inset, tc[3] + inset, tc[4] - inset)
            end
            local on, hover = usable.On(), usable:IsMouseOver()
            usable.icon:SetDesaturated(not on)
            usable.icon:SetAlpha(on and 1 or hover and 0.9 or 0.55)
            applyBox(style, (on and colors.title) or (hover and BORDER_HOVER) or BORDER_REST, SEARCH_BG)
        end
        usable:SetScript("OnEnter", function(self)
            usable.Tint()
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            local plural = L.CLASS_PLURAL:format(myClassName or "")
            ns.TooltipTitle((usable.On() and L.FILTERED_FOR or L.FILTER_FOR):format(plural))
            local hides = ns.FilterHides(myClassFile)
            if hides then ns.TooltipHint(hides) end
            GameTooltip:Show()
        end)
        usable:SetScript("OnLeave", function() usable.Tint() GameTooltip:Hide() end)
        usable.onClick = function(self) -- the tooltip follows: "Filter" becomes "Filtered"
            if self:IsMouseOver() then self:GetScript("OnEnter")(self) end
        end
    end
    -- The line over the settings row: a plain 1px light line, edge to edge
    -- inside the window's border (as a status bar's).
    local settingsLine = frame:CreateTexture(nil, "ARTWORK")

    -- Nothing to show (no search results, an empty wishlist): the columns
    -- and their divider go, and a short note sits in the middle of their
    -- space, a little over centre: what happened, then what to try, muted
    -- and a size down. Placed in Layout.
    local emptyText = CreateFrame("Frame", nil, frame)
    emptyText.title = emptyText:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    emptyText.title:SetPoint("BOTTOM", emptyText, "CENTER", 0, 24)
    emptyText.hint = emptyText:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    emptyText.hint:SetPoint("TOP", emptyText.title, "BOTTOM", 0, -4)
    for _, fs in ipairs({ emptyText.title, emptyText.hint }) do
        fs:SetJustifyH("CENTER")
        fs:SetPoint("LEFT", emptyText, "LEFT", PAD, 0)
        fs:SetPoint("RIGHT", emptyText, "RIGHT", -PAD, 0)
        fs:SetWordWrap(true)
    end
    emptyText:Hide()
    local noLoot = itemList:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    noLoot:SetPoint("TOPLEFT", (ITEM_ROW_H - ITEM_ICON) / 2, -(ROW_H - 12) / 2) -- in line with the item icons
    noLoot:SetPoint("RIGHT", -ROW_INSET, 0) -- the longer note wraps
    noLoot:SetJustifyH("LEFT")
    noLoot:SetWordWrap(true)
    noLoot:SetText(L.NO_LOOT)
    -- Data -----------------------------------------------------------------------------

    local DUNGEON_ORDER = {
        "The Hall of Thanes", "Ragefire Chasm", "Ruins of Lordaeron", "Deadmines", "Wailing Caverns",
        "Shadowfang Keep", "Blackfathom Deeps", "Stormwind Stockade", "Excavation Site: Wetlands",
        "City of Dalaran", "Gnomeregan", "Razorfen Kraul", "Scarlet Monastery: Graveyard",
        "Scarlet Monastery: Library", "The Drowned City", "Scarlet Monastery: Armory",
        "Scarlet Monastery: Cathedral", "Razorfen Downs", "Krol'dok Stronghold", "Uldaman", "Zul'Farrak",
        "Maraudon", "Alcaz Prison", "Sunken Temple", "Blackrock Depths", "Lower Blackrock Spire",
        "Upper Blackrock Spire", "Dire Maul: East", "Dire Maul: West", "Dire Maul: North", "Blackmaw Hold",
        "Scholomance", "Stratholme: Living", "Stratholme: Undead", "The Shaper's Terrace",
    }
    -- The categories the list switches between (its top header): Dungeons
    -- (and raids), Sets, PvP, Undermine Reals. Each: its names, where its
    -- last pick is kept, and (Sets, PvP, Reals) its list.
    local CATEGORIES = {
        dungeons = { key = "dungeons", name = L.CAT_PVE, short = L.CAT_PVE_SHORT, last = "browserInstance" },
        sets = { key = "sets", name = L.CAT_SETS, short = L.CAT_SETS, last = "browserSets", list = function() return ns.SetsOrder() end },
        pvp = { key = "pvp", name = L.PVP, short = L.PVP, last = "browserPvP", list = function() return ns.PvPOrder() end },
        reals = { key = "reals", name = L.CAT_REALS, short = L.CAT_REALS_SHORT, last = "browserReals",
            list = function() return ns.RealsOrder() end },
    }
    CATEGORIES[1], CATEGORIES[2], CATEGORIES[3], CATEGORIES[4] = -- menu order
        CATEGORIES.dungeons, CATEGORIES.sets, CATEGORIES.pvp, CATEGORIES.reals
    local function Category()
        return CATEGORIES[ns.db.category or ""] and ns.db.category or "dungeons"
    end
    -- An entry's category, by its ID.
    local function CategoryOfID(id)
        local prefix = type(id) == "string" and id:match("^(%a+):")
        return prefix == "pvp" and "pvp" or prefix == "real" and "reals" or prefix == "set" and "sets" or "dungeons"
    end

    local sections -- { { title, { instanceIDs } } }, dungeons in DUNGEON_ORDER, raids by level and size
    local function DungeonSections()
        if sections then return sections end
        local dungeons, raids = {}, {}
        for id, instance in pairs(ns.INSTANCES) do
            table.insert(instance.raid and raids or dungeons, id)
        end
        local function ByLevel(a, b)
            local la = ns.INSTANCES[a].level and ns.INSTANCES[a].level[2] or 99
            local lb = ns.INSTANCES[b].level and ns.INSTANCES[b].level[2] or 99
            if la ~= lb then return la < lb end
            return ns.INSTANCES[a].name < ns.INSTANCES[b].name
        end
        -- Dungeons in the order you reach them; one not listed (a new one)
        -- goes after these, by level.
        local rank = {}
        for i, name in ipairs(DUNGEON_ORDER) do rank[name] = i end
        table.sort(dungeons, function(a, b)
            local ra, rb = rank[ns.INSTANCES[a].name] or 999, rank[ns.INSTANCES[b].name] or 999
            if ra ~= rb then return ra < rb end
            return ByLevel(a, b)
        end)
        -- Raids by level, then size: 10, 20, then 40 players.
        table.sort(raids, function(a, b)
            local la = ns.INSTANCES[a].level and ns.INSTANCES[a].level[2] or 99
            local lb = ns.INSTANCES[b].level and ns.INSTANCES[b].level[2] or 99
            if la ~= lb then return la < lb end
            local sa, sb = ns.INSTANCES[a].size or 99, ns.INSTANCES[b].size or 99
            if sa ~= sb then return sa < sb end
            return ns.INSTANCES[a].name < ns.INSTANCES[b].name
        end)
        -- No "Dungeons" header: the category box over the list says it.
        sections = { { nil, dungeons }, { L.RAIDS, raids } }
        return sections
    end
    -- The list's sections in the chosen category; PvP: the classes, yours first.
    local classSections = {}
    local searchSections
    local query = "" -- the search, lower case (filled in below)
    local function Sections()
        -- Searching: every category's matches, each under its header.
        if query ~= "" then
            local level = UnitLevel("player")
            if not searchSections or searchSections.level ~= level then
                local dungeons = DungeonSections()
                -- The short sections first, so they show without scrolling;
                -- the dungeons last, nearest your level first (0 inside its
                -- recommended range, else how far out), ties in the list's
                -- own order turned round: at 60, The Shaper's Terrace first.
                local function Away(id)
                    local range = ns.INSTANCES[id].level or {}
                    local low = range[2] or range[1] or 0
                    local high = range[3] or low
                    if type(level) ~= "number" or level <= 0 then return 0 end
                    return level < low and low - level or level > high and level - high or 0
                end
                local place, nearest = {}, {}
                for i, id in ipairs(dungeons[1][2]) do place[id] = i; table.insert(nearest, id) end
                table.sort(nearest, function(a, b)
                    local da, db = Away(a), Away(b)
                    if da ~= db then return da < db end
                    return place[a] > place[b]
                end)
                searchSections = {
                    { L.RAIDS, dungeons[2][2] }, { L.CAT_REALS, ns.RealsOrder() },
                    { L.CAT_SETS, ns.SetsOrder() }, { L.PVP, ns.PvPOrder() }, { L.DUNGEONS, nearest },
                    level = level,
                }
            end
            return searchSections
        end
        local key = Category()
        if CATEGORIES[key].list then
            classSections[key] = classSections[key] or { { nil, CATEGORIES[key].list() } } -- no header
            return classSections[key]
        end
        return DungeonSections()
    end

    -- The wishlist (the ★ by the window's controls), as an entry of its
    -- own: its bosses are those with a starred item, from every category
    -- (grouped under its dungeon's or class's name), its loot only the starred
    -- items. Rebuilt on every render; nil while nothing is starred.
    local WISH = "wishlist"
    local wish
    local function BuildWish()
        local order = {}
        for _, section in ipairs(DungeonSections()) do
            for _, id in ipairs(section[2]) do table.insert(order, id) end
        end
        for _, id in ipairs(ns.SetsOrder()) do table.insert(order, id) end
        for _, id in ipairs(ns.PvPOrder()) do table.insert(order, id) end
        for _, id in ipairs(ns.RealsOrder()) do table.insert(order, id) end
        local bosses = {}
        local mine = select(2, UnitClass("player"))
        -- Over each group, where it's from: the dungeon, the Reals' price,
        -- "PvP" ("PvP · Mage" for another class's) or "Sets" (the same).
        local function From(entry)
            if not entry.class then return entry.name end
            local kind = entry.sets and L.CAT_SETS or L.PVP
            return entry.class == mine and kind or (kind .. " · " .. entry.name)
        end
        for _, found in ipairs(ns.WishedBosses(order)) do
            table.insert(bosses, setmetatable({
                dataID = found.dataID, index = found.index, items = found.items,
                dungeon = From(ns.Entry(found.dataID)),
                rare = false, -- (its spawning isn't what matters here)
            }, { __index = found.boss }))
        end
        wish = #bosses > 0 and { name = L.WISHLIST, bosses = bosses } or nil
    end
    local function Inst(id)
        if id == WISH then return wish end
        return ns.Entry(id)
    end

    local function Loot(instanceID, index)
        if instanceID == WISH then
            local boss = wish and wish.bosses[index]
            local items = {}
            for _, itemID in ipairs(boss and boss.items or {}) do
                if ns.IsStarred(itemID) then table.insert(items, itemID) end -- a token for a starred piece too
            end
            return items
        end
        return ns.GetLoot(instanceID, index) or {}
    end

    local chosen   -- the instance the player picked
    local selected -- the one shown: chosen, or the first match while searching
    local chosenBoss   -- the boss index the player picked (or the widget opened on)
    local selectedBoss -- the one shown: chosenBoss, or the first visible boss
    local scrollToBoss -- bring the selected boss into view on the next render

    -- Search ---------------------------------------------------------------------------
    -- Boss and instance names match at once. Item names match once the game has
    -- the item's data; the first search asks for all of it, a batch per frame, and
    -- the results fill in as it arrives.

    local warmed = false

    -- Every word of the search somewhere in the text, in any order
    -- ("two-handed sword", "sword 2h").
    local Matches
    do
        local words, wordsOf = {}, nil
        Matches = function(text)
            if not text then return false end
            if wordsOf ~= query then
                wordsOf, words = query, {}
                for word in query:gmatch("%S+") do table.insert(words, word) end
            end
            text = text:lower()
            for _, word in ipairs(words) do
                if not text:find(word, 1, true) then return false end
            end
            return true
        end
    end

    -- An item matches by its name, slot or kind ("gloves", "cloth",
    -- "trinket", "boe"); see ns.ItemSearchText. In PvP, each item shows
    -- once, under the first class listing it (yours first), so what every
    -- class has (weapons, trinkets, mounts) doesn't show nine times over;
    -- and other classes' gear only by its name ("satin cowl"), so "sword"
    -- or "mail" stays with your own.
    local myClass = UnitClass and select(2, UnitClass("player"))
    -- A token (book half, quest item, tier token) also matches by the names
    -- of the items it leads to, so searching a set piece finds its token
    -- ("Grovekeeper Antlers" shows the helm token). Names only: "ring"
    -- shouldn't bring up every quest that rewards one.
    local function LeadsToMatch(itemID)
        local more = ns.TOKENS and ns.TOKENS[itemID]
        for _, entry in ipairs(more or {}) do
            if type(entry) == "number" and entry ~= 0 and entry ~= itemID and Matches((GetItemInfo(entry))) then
                return true
            end
        end
        return false
    end
    local ItemMatches
    do
        local firstEntry -- [itemID] = the first PvP entry that lists it, gathered once
        ItemMatches = function(itemID, instanceID)
            local entry = type(instanceID) == "string" and ns.Entry(instanceID)
            if not (entry and entry.class) then
                return Matches(ns.ItemSearchText(itemID)) or LeadsToMatch(itemID)
            end
            -- Sets: each piece is in one set. Other classes' by name only.
            if entry.sets then
                if entry.class == myClass then return Matches(ns.ItemSearchText(itemID)) end
                return Matches((GetItemInfo(itemID)))
            end
            if not firstEntry then
                firstEntry = {}
                for _, id in ipairs(ns.PvPOrder()) do
                    for _, kind in ipairs(ns.Entry(id).bosses) do
                        for _, item in ipairs(kind.loot or {}) do firstEntry[item] = firstEntry[item] or id end
                    end
                end
            end
            if firstEntry[itemID] ~= instanceID then return false end
            if entry.class == myClass then return Matches(ns.ItemSearchText(itemID)) end
            return Matches((GetItemInfo(itemID)))
        end
    end

    -- Whether the search names an instance itself (then all of it shows).
    -- A class (PvP) only by the start of its name, 3 letters or more ("sha"
    -- for Shaman): one letter is in most class names.
    local function NameMatches(instance)
        if not instance then return false end
        if instance.class then
            return #query >= 3 and instance.name:lower():sub(1, #query) == query
        end
        return Matches(instance.name)
    end

    local function BossMatches(instanceID, index, boss)
        -- Another class's kinds of gear ("Armor") aren't matched by name;
        -- its sets are ("Grovekeeper").
        local entry = ns.Entry(instanceID)
        local other = entry and entry.class and not entry.sets and entry.class ~= myClass
        if not other and Matches(boss.name) then return true end
        for _, itemID in ipairs(Loot(instanceID, index)) do
            if ItemMatches(itemID, instanceID) then return true end
        end
        return false
    end

    -- Near your level: the instance's recommended range comes within 5 of
    -- your level, and it's recommended from no more than 8 under it (one
    -- you've outgrown drops off, though its range reaches yours). At 60 the
    -- list starts at Blackrock Depths (52); Maraudon (46) and Sunken Temple
    -- (50) are for levelling.
    local function NearLevel(instance)
        local level = UnitLevel("player")
        local range = instance.level
        if not range or type(level) ~= "number" or level <= 0 then return true end
        local low, high = range[2] or range[1], range[3] or range[2] or range[1]
        return high >= level - 5 and low <= level + 5 and low >= level - 8
    end

    local function InstanceMatches(id)
        local instance = Inst(id)
        if not instance then return false end
        -- The class filter on: Sets and PvP list your class only (another's
        -- sets would all be "Nothing for", its PvP only what yours has).
        if instance.class and instance.class ~= myClass and frame.usable.On() then return false end
        -- ... and a Reals price with nothing for your class goes.
        if instance.reals and frame.usable.On() and not ns.RealPriceUsable(instance, myClassFile) then return false end
        if query == "" then
            if instance.pvp then return true end
            -- Without a search, the list keeps to your level unless "All
            -- levels" is on. The instance you're in, and the one you picked,
            -- always show, so the selection never jumps.
            local run = ns.CurrentRun()
            return ns.db.allLevels or NearLevel(instance) or id == chosen
                or (run and ns.DataID(run) == id)
        end
        if NameMatches(instance) then return true end
        for index, boss in ipairs(instance.bosses) do
            if BossMatches(id, index, boss) then return true end
        end
        return false
    end

    local function WarmItemNames()
        if warmed or not (C_Item and C_Item.RequestLoadItemDataByID) then return end
        warmed = true
        local ids = {}
        for _, bosses in pairs(ns.LOOT) do
            for _, loot in ipairs(bosses) do
                for _, itemID in ipairs(loot) do
                    if not GetItemInfo(itemID) then table.insert(ids, itemID) end
                end
            end
        end
        -- What tokens lead to, so search finds a token by its pieces.
        for _, more in pairs(ns.TOKENS or {}) do
            for _, itemID in ipairs(more) do
                if type(itemID) == "number" and itemID ~= 0 and not GetItemInfo(itemID) then table.insert(ids, itemID) end
            end
        end
        for _, ids2 in ipairs({ ns.SetsOrder(), ns.PvPOrder(), ns.RealsOrder() }) do
            for _, id in ipairs(ids2) do
                for _, kind in ipairs(ns.Entry(id).bosses) do
                    for _, itemID in ipairs(kind.loot) do
                        if not GetItemInfo(itemID) then table.insert(ids, itemID) end
                    end
                end
            end
        end
        local i = 1
        local function Batch()
            for _ = 1, 100 do
                if not ids[i] then return end
                C_Item.RequestLoadItemDataByID(ids[i])
                i = i + 1
            end
            C_Timer.After(0, Batch)
        end
        Batch()
    end

    -- Instance list ----------------------------------------------------------------------

    local rows, headers = {}, {}
    local Render, Layout -- defined below

    -- Menu rows (instances and bosses) use EllesmereUI's menu values, so both
    -- columns select alike:
    --   text      white at 60%, 86% on hover, 100% when selected
    --   selected  a 3px accent bar on the left edge, an accent wash fading
    --             right from 15%, and 1px grey lines top and bottom fading
    --             right from 50%
    --   hover     a faint light wash (3%) and a 3px light bar at 25%
    -- Bars are 3 whole screen pixels, sharp at any UI scale (2 read too thin;
    -- a half pixel would blur).
    local function BarWidth(row) return 3 * ns.Pixel(row) end
    local NAV_TEXT_A, NAV_HOVER_A, NAV_SELECTED_A = 0.6, 0.86, 1
    local NAV_HOVER_RGB = { 1, 1, 1 } -- neutral white, no tint

    local function Fade(texture, r, g, b, startA)
        ns.Gradient(texture, "HORIZONTAL", { r, g, b, startA }, { r, g, b, 0 })
    end

    local function UpdateNav(row)
        local on, hovered = row.selected, row.hovered and not row.selected
        row.glow:SetShown(on)
        row.lineTop:SetShown(on)
        row.lineBottom:SetShown(on)
        row.bar:SetShown(on)
        row.hoverGlow:SetShown(hovered)
        row.hoverBar:SetShown(hovered)
        row.name:SetAlpha(on and NAV_SELECTED_A or hovered and NAV_HOVER_A or NAV_TEXT_A)
    end

    local function AddNavStates(row)
        local function Edge(texture, point)
            texture:SetPoint("TOP" .. point)
            texture:SetPoint("BOTTOM" .. point)
            texture:SetWidth(BarWidth(row))
        end
        row.hoverGlow = row:CreateTexture(nil, "BACKGROUND")
        row.hoverGlow:SetAllPoints()
        row.glow = row:CreateTexture(nil, "BACKGROUND", nil, 1)
        row.glow:SetAllPoints()
        row.lineTop = row:CreateTexture(nil, "BORDER")
        row.lineTop:SetPoint("TOPLEFT")
        row.lineTop:SetPoint("TOPRIGHT")
        row.lineBottom = row:CreateTexture(nil, "BORDER")
        row.lineBottom:SetPoint("BOTTOMLEFT")
        row.lineBottom:SetPoint("BOTTOMRIGHT")
        row.hoverBar = row:CreateTexture(nil, "ARTWORK")
        Edge(row.hoverBar, "LEFT")
        row.bar = row:CreateTexture(nil, "ARTWORK", nil, 1)
        Edge(row.bar, "LEFT")
        row:SetScript("OnEnter", function(self) self.hovered = true; UpdateNav(self) end)
        row:SetScript("OnLeave", function(self) self.hovered = false; UpdateNav(self) end)
    end

    local function StyleNav(row)
        row.bar:SetWidth(BarWidth(row))
        row.hoverBar:SetWidth(BarWidth(row))
        local r, g, b = unpack(colors.title)
        row.bar:SetColorTexture(r, g, b, 1)
        Fade(row.glow, r, g, b, 0.15)
        local px = ns.Pixel(row)
        for _, line in ipairs({ row.lineTop, row.lineBottom }) do
            Fade(line, 0.7, 0.7, 0.7, 0.5)
            line:SetHeight(px)
        end
        Fade(row.hoverGlow, NAV_HOVER_RGB[1], NAV_HOVER_RGB[2], NAV_HOVER_RGB[3], 0.03)
        row.hoverBar:SetColorTexture(NAV_HOVER_RGB[1], NAV_HOVER_RGB[2], NAV_HOVER_RGB[3], 0.25)
    end

    local function SetRowSelected(row, on)
        row.selected = on
        UpdateNav(row)
    end

    -- Names only, no level ranges. Compact: short names, centred; the full
    -- name shows on hover.
    local function StyleListRow(row)
        ns.StyleText(row.name, "value", style, colors)
        StyleNav(row)
        local compact = ns.db.compact
        row:SetWidth(ns.Snap(SideWidth(), ns.Pixel(row))) -- the sidebar band's exact width
        row.name:ClearAllPoints()
        if compact then
            row.name:SetPoint("LEFT", COMPACT_TEXT_X, 0)
            row.name:SetPoint("RIGHT", -COMPACT_TEXT_X, 0)
            row.name:SetJustifyH("CENTER")
        else
            row.name:SetPoint("LEFT", SIDE_TEXT_X, 0)
            row.name:SetPoint("RIGHT", -SIDE_TEXT_X, 0)
            row.name:SetJustifyH("LEFT")
        end
    end

    local function ListRow(i)
        local row = rows[i]
        if row then return row end
        row = CreateFrame("Button", nil, list)
        row:SetSize(SIDEBAR_W, ROW_H)
        AddNavStates(row)
        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.name:SetPoint("LEFT", SIDE_TEXT_X, 0)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)
        row:HookScript("OnEnter", function(self)
            if not ns.db.compact then return end
            local instance = Inst(self.instanceID)
            if not instance then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            ns.TooltipTitle(instance.name) -- the full name only
            GameTooltip:Show()
        end)
        row:HookScript("OnLeave", function(self)
            if GameTooltip:GetOwner() == self then GameTooltip:Hide() end
        end)
        row:SetScript("OnClick", function(self)
            chosen = self.instanceID
            -- A search result from another category: that category, from now on.
            if CategoryOfID(chosen) ~= Category() then
                ns.db.category = CategoryOfID(chosen)
                Layout()
            end
            ns.db[CATEGORIES[Category()].last] = chosen
            chosenBoss = nil
            bossScroll:SetVerticalScroll(0)
            itemScroll:SetVerticalScroll(0)
            ns.SetPreview(true, chosen) -- the sample widget shows this instance
            Render()
        end)
        rows[i] = row
        return row
    end

    local function Header(i)
        local header = headers[i]
        if header then return header end
        header = list:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        header:SetHeight(ROW_H)
        header:SetJustifyH("LEFT")
        headers[i] = header
        return header
    end

    -- The category switcher: a box at the top of the list, styled as the
    -- search field (dark inset surface, faint border lifting on hover, accent
    -- while its menu is open), the category in white and a ▾ at its end. It
    -- opens a small menu of the categories, in the set drawer's style;
    -- choosing one shows its list, and the search covers that one only.
    local switch, TintSwitch, SwitchCategory -- SwitchCategory: defined below
    do
    switch = CreateFrame("Button", nil, frame) -- the sidebar's top row, level with the breadcrumb
    switch:SetHeight(CONTROL_H)
    switch.text = switch:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    switch.text:SetPoint("LEFT", ROW_INSET, 0)
    switch.chevron = switch:CreateTexture(nil, "ARTWORK")
    switch.chevron:SetSize(10, 10)
    switch.chevron:SetPoint("RIGHT", -ROW_INSET, 0)
    switch.chevron:SetTexture(ns.CHEVRON_DOWN)
    local applySwitch = ns.CreateChrome(switch, nil, 3)
    local menu = CreateFrame("Frame", nil, frame)
    switch.menu = menu -- (Layout closes it)
    menu:SetFrameLevel(frame:GetFrameLevel() + 40)
    menu:EnableMouse(true)
    menu:Hide()
    local applyMenu = ns.CreateChrome(menu, nil, 3)
    -- Open, the menu is the box grown down: its title row (the category and
    -- a ▴) over a divider, then the choices, all in one border.
    menu.title = CreateFrame("Button", nil, menu)
    menu.title:SetPoint("TOPLEFT")
    menu.title:SetPoint("TOPRIGHT")
    menu.title:SetHeight(CONTROL_H)
    menu.title.text = menu.title:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    menu.title.text:SetPoint("LEFT", ROW_INSET, 0)
    menu.title.chevron = menu.title:CreateTexture(nil, "ARTWORK")
    menu.title.chevron:SetSize(10, 10)
    menu.title.chevron:SetPoint("RIGHT", -ROW_INSET, 0)
    menu.title.chevron:SetTexture(ns.CHEVRON_DOWN)
    menu.title.chevron:SetTexCoord(0, 1, 1, 0) -- ▴: it closes
    menu.title:SetScript("OnClick", function() menu:Hide() end)
    local MENU_BG = { 0.035, 0.035, 0.035, 1 } -- the box's surface over the sidebar, opaque
    local menuRows = {}
    local function CategoryOf(key)
        for _, category in ipairs(CATEGORIES) do
            if category.key == key then return category end
        end
    end
    TintSwitch = function()
        local hover = switch:IsMouseOver()
        local border = (menu:IsShown() and colors.title) or (hover and BORDER_HOVER) or BORDER_REST
        applySwitch(style, border, SEARCH_BG)
        switch.chevron:SetVertexColor(unpack((hover or menu:IsShown()) and colors.value or colors.label))
        ns.StyleText(switch.text, "value", style, colors)
        -- Searching covers every category: "All" (picking one ends the search).
        local category = CategoryOf(Category())
        if query ~= "" then
            switch.text:SetText(L.CAT_ALL)
        else
            switch.text:SetText(ns.db.compact and category.short or category.name)
        end
    end
    local function ShowMenu()
        applyMenu(style, colors.title, MENU_BG) -- the open box's accent border
        ns.StyleText(menu.title.text, "value", style, colors)
        local current = CategoryOf(Category())
        local all = query ~= "" -- searching: "All" over every category
        menu.title.text:SetText(all and L.CAT_ALL or (ns.db.compact and current.short or current.name))
        menu.title.chevron:SetVertexColor(unpack(colors.value))
        -- No divider: the choices follow the title row one row's step apart,
        -- as they follow each other (centre to centre: ROW_H).
        -- The other categories only: the title row already names this one.
        local others = {}
        for _, category in ipairs(CATEGORIES) do
            if all or category.key ~= Category() then table.insert(others, category) end
        end
        for i, category in ipairs(others) do
            local row = menuRows[i]
            if not row then
                row = CreateFrame("Button", nil, menu)
                row:SetHeight(ROW_H)
                row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.text:SetPoint("LEFT", ROW_INSET, 0)
                row:SetScript("OnEnter", function(self) self.text:SetTextColor(unpack(colors.value)) end)
                row:SetScript("OnLeave", function(self) self.text:SetTextColor(unpack(colors.label)) end)
                row:SetScript("OnClick", function(self)
                    menu:Hide()
                    SwitchCategory(self.key)
                end)
                menuRows[i] = row
            end
            row.key = category.key
            ns.StyleText(row.text, "label", style, colors)
            row.text:SetText(ns.db.compact and category.short or category.name)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -(CONTROL_H / 2 + ROW_H / 2 + (i - 1) * ROW_H))
            row:SetPoint("RIGHT")
            row:Show()
        end
        for i = #others + 1, #menuRows do menuRows[i]:Hide() end
        -- Over the box, as wide, grown down.
        menu:SetSize(switch:GetWidth(), CONTROL_H / 2 + ROW_H / 2 + #others * ROW_H + (CONTROL_H - ROW_H) / 2)
        menu:ClearAllPoints()
        menu:SetPoint("TOPLEFT", switch, "TOPLEFT")
        menu:Show()
        ns.FadeIn(menu)
        TintSwitch()
    end
    switch:SetScript("OnClick", function()
        if menu:IsShown() then menu:Hide() else ShowMenu() end
        TintSwitch()
    end)
    switch:SetScript("OnEnter", TintSwitch)
    switch:SetScript("OnLeave", TintSwitch)
    -- A click anywhere else closes the menu.
    menu:SetScript("OnShow", function(self) pcall(self.RegisterEvent, self, "GLOBAL_MOUSE_DOWN") end)
    menu:SetScript("OnHide", function(self) self:UnregisterAllEvents() TintSwitch() end)
    menu:SetScript("OnEvent", function(self)
        if not self:IsMouseOver() and not switch:IsMouseOver() then self:Hide() end
    end)
    end

    local rowY = {} -- instance ID -> its row's offset in the list, from the last render

    local function RenderList()
        wipe(rowY)
        local y, rowIndex, headerIndex = 0, 0, 0
        local firstMatch
        local compact = ns.db.compact
        BuildWish()
        local listed = {}
        -- The switcher box, at the sidebar's top (in compact, a little in
        -- from the narrow sidebar's edges).
        local boxX = compact and math.floor(PAD / 2) or PAD
        switch:ClearAllPoints()
        switch:SetPoint("TOPLEFT", boxX, -PAD)
        switch:SetWidth(SideWidth() - 2 * boxX)
        TintSwitch()
        for _, section in ipairs(Sections()) do
            local shown = {}
            for _, id in ipairs(section[2]) do
                if InstanceMatches(id) then table.insert(shown, id) end
            end
            if #shown > 0 and section[1] then
                headerIndex = headerIndex + 1
                local header = Header(headerIndex)
                -- Section headers: the rows' size, in the accent colour (the
                -- colour sets them apart; a size larger was too much).
                ns.StyleText(header, "title", style, colors)
                header:SetText(section[1])
                -- Compact keeps the headers centred over the short names.
                header:ClearAllPoints()
                if compact then
                    header:SetPoint("TOPLEFT", COMPACT_TEXT_X, -y)
                    header:SetPoint("TOPRIGHT", -COMPACT_TEXT_X, -y)
                    header:SetJustifyH("CENTER")
                else
                    header:SetPoint("TOPLEFT", SIDE_TEXT_X, -y)
                    header:SetWidth(0)
                    header:SetJustifyH("LEFT")
                end
                header:Show()
                y = y + ROW_H
            end
            if #shown > 0 then
                for _, id in ipairs(shown) do
                    firstMatch = firstMatch or id
                    rowIndex = rowIndex + 1
                    local row = ListRow(rowIndex)
                    StyleListRow(row)
                    row.instanceID = id
                    row.name:SetText(compact and ShortName(id, Inst(id)) or Inst(id).name)
                    row:ClearAllPoints()
                    row:SetPoint("TOPLEFT", 0, -y)
                    row:Show()
                    rowY[id] = y
                    listed[id] = true
                    y = y + ROW_H
                end
                y = y + GAP
            end
        end
        for i = rowIndex + 1, #rows do rows[i]:Hide() end
        C_Timer.After(0, UpdateListFades) -- once the new height has settled
        for i = headerIndex + 1, #headers do headers[i]:Hide() end
        list:SetHeight(math.max(1, y))

        -- Show the picked instance, or the first match while a search hides it.
        if chosen == WISH then
            selected = WISH
        elseif chosen and listed[chosen] then
            selected = chosen
        else
            selected = firstMatch
        end
        for i = 1, rowIndex do
            SetRowSelected(rows[i], rows[i].instanceID == selected)
        end
    end

    -- Bosses (column 2) ---------------------------------------------------------------------

    local bossRows = {}
    local RenderItems -- defined below

    local WISH_MARK, WISH_EDGE = 10, 4 -- the widget's star, the same size: smaller didn't read
    local function BossRow(i)
        local row = bossRows[i]
        if row then return row end
        row = CreateFrame("Button", nil, bossList)
        row:SetSize(BOSS_W, BOSS_ROW_H)
        AddNavStates(row)
        -- Round avatar with a 1px ring; a letter tile until there's a portrait.
        row.portrait = CreateFrame("Frame", nil, row)
        row.portrait:SetSize(PORTRAIT, PORTRAIT)
        row.portrait:SetPoint("LEFT", BOSS_TEXT_X, 0)
        row.avatar = ns.CreateAvatar(row.portrait)
        -- A boss with starred loot you don't have yet: the widget's star, on
        -- the portrait's corner; in compact rows (no portraits), at the end.
        row.wish, row.wishBack = ns.WishMark(row.portrait, 5, WISH_MARK, WISH_EDGE)
        row.wishEnd = row:CreateTexture(nil, "OVERLAY")
        row.wishEnd:SetSize(WISH_MARK + 2, WISH_MARK + 2)
        row.wishEnd:SetTexture(ns.STAR_FILLED)
        row.wishEnd:SetVertexColor(unpack(ns.ACCENT))
        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)
        -- A second line under the name, for a summon ("Tier 0.5 summon").
        row.sub = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.sub:SetJustifyH("LEFT")
        row.sub:SetWordWrap(false)
        -- Rares: the game's own rare marker (the silver dragon from nameplates,
        -- as AtlasLoot uses) at the end of the row; the word "Rare" where the
        -- client lacks that atlas.
        row.tag = row:CreateTexture(nil, "OVERLAY")
        row.tag:SetSize(14, 14)
        row.tag:SetPoint("RIGHT", -ROW_INSET, 0)
        local ok, found = false, false
        if row.tag.SetAtlas then ok, found = pcall(row.tag.SetAtlas, row.tag, "nameplates-icon-elite-silver") end
        if not ok or found == false then -- SetAtlas returns false for an atlas it doesn't have
            row.tag:Hide()
            row.tag = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.tag:SetPoint("RIGHT", -ROW_INSET, 0)
            row.tag:SetText(L.RARE)
            row.tagIsText = true
        end
        row:SetScript("OnClick", function(self)
            chosenBoss = self.index
            itemScroll:SetVerticalScroll(0)
            Render()
        end)
        bossRows[i] = row
        return row
    end

    -- Headers over a class's sets in Sets ("Tier 1", "Tier 0.5") and over
    -- each dungeon's bosses in the wishlist: the
    -- sidebar's section headers, accent and a row tall, their text where
    -- the rows' content starts (the portraits' edge).
    local bossHeaders = {}
    local function BossHeader(i)
        if not bossHeaders[i] then
            local header = bossList:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            header:SetHeight(ROW_H)
            header:SetJustifyH("LEFT")
            header:SetWordWrap(false)
            bossHeaders[i] = header
        end
        return bossHeaders[i]
    end

    local function RenderBosses()
        local instance = Inst(selected)
        heading:SetText(instance and instance.name or (selected == WISH and L.WISHLIST) or "")
        -- Nothing starred yet, or no search results: say so, and what to try.
        if selected == WISH then
            emptyText.title:SetText(L.WISH_EMPTY_TITLE)
            emptyText.hint:SetText(L.WISH_EMPTY)
        else
            local typed = strtrim(search:GetText() or ""):gsub("|", "||")
            emptyText.title:SetText(typed ~= "" and L.NO_RESULTS_FOR:format(typed) or L.NO_RESULTS)
            emptyText.hint:SetText(typed ~= "" and L.NO_RESULTS_HINT or "")
        end
        emptyText:SetShown(not instance)
        dividerTop:SetShown(instance ~= nil)
        dividerBottom:SetShown(instance ~= nil)
        selectedBoss = nil
        if not instance then
            for _, row in ipairs(bossRows) do row:Hide() end
            for _, header in ipairs(bossHeaders) do header:Hide() end
            bossList:SetHeight(1)
            return
        end

        -- Searching shows only the bosses that match; a match on the
        -- instance's name shows them all.
        local wholeInstance = query == "" or NameMatches(instance)
        local compact = ns.db.compact
        local nameX = compact and BOSS_TEXT_X or BOSS_TEXT_X + PORTRAIT + GAP
        local rowH = BossRowHeight()

        -- The class filter on: a kind of Reals item with nothing for your
        -- class (a warrior's Librams) isn't listed.
        local filterKinds = instance.reals and frame.usable.On()
        local shown = {}
        for index, boss in ipairs(instance.bosses) do
            if (wholeInstance or BossMatches(selected, index, boss))
                and (not filterKinds or ns.AnyUsable(boss.loot, myClassFile)) then
                table.insert(shown, index)
                if index == chosenBoss then selectedBoss = index end
            end
        end
        selectedBoss = selectedBoss or shown[1]

        -- The title as a breadcrumb: the dungeon (accent), a muted ›, the boss
        -- (white), so it's clear what the loot column shows.
        local current = selectedBoss and instance.bosses[selectedBoss]
        if current then
            -- The › as an image at the text's size, tinted the muted grey: the
            -- font's own glyph read too small beside the names.
            local size = style.fontSize + 1
            local chevron = ("|T%s:%d:%d:0:0:32:32:0:32:0:32:140:140:140|t"):format(ns.CHEVRON, size, size)
            heading:SetText(instance.name .. " " .. chevron .. " |cffffffff" .. current.name .. "|r")
        end

        -- Summoned Tier 0.5 bosses (Theldren, Sothos and Jarien) and a raid's
        -- trash last, half a row apart, as the loot's groups are. In
        -- the wishlist they stay with their dungeon.
        local bosses, summons = {}, {}
        for _, index in ipairs(shown) do
            local boss = instance.bosses[index]
            local apart = (boss.summon or boss.trash) and selected ~= WISH
            table.insert(apart and summons or bosses, index)
        end
        local firstSummon = #bosses > 0 and #summons > 0 and #bosses + 1 or nil
        for _, index in ipairs(summons) do table.insert(bosses, index) end
        shown = bosses

        local y, selectedY = 0, nil
        local headerIndex, group = 0, nil
        for i, index in ipairs(shown) do
            if i == firstSummon then y = y + GROUP_GAP end
            local boss, row = instance.bosses[index], BossRow(i)
            -- Sets: a header where a tier starts, the sidebar's gap before
            -- the next one. The wishlist: the same, where a dungeon starts
            -- (compact: its short name, as in the sidebar).
            local under
            if selected == WISH then
                local entry = ns.Entry(boss.dataID)
                under = compact and not entry.class and ShortName(boss.dataID, entry) or boss.dungeon
            elseif instance.sets then
                under = boss.tier
            end
            if under ~= group then
                if group then y = y + GAP end
                group = under
                headerIndex = headerIndex + 1
                local header = BossHeader(headerIndex)
                ns.StyleText(header, "title", style, colors)
                header:SetText(group)
                header:ClearAllPoints()
                header:SetPoint("TOPLEFT", BOSS_TEXT_X, -y)
                header:SetPoint("RIGHT", -ROW_INSET, 0)
                header:Show()
                y = y + ROW_H
            end
            row.index = index
            ns.StyleText(row.name, "value", style, colors)
            if row.tagIsText then ns.StyleText(row.tag, "label", style, colors) end
            ns.StyleText(row.avatar.initial, "label", style, colors)
            StyleNav(row)

            row:SetSize(BossWidth(), rowH)
            row.portrait:SetShown(not compact)
            if not compact then row.avatar:Draw(boss.dataID or selected, boss) end
            row.name:SetText(boss.name)
            row.name:ClearAllPoints()
            -- A summon's name sits over a muted "Tier 0.5 summon" line, the
            -- pair centred on the portrait, as an item's name over its slot.
            -- Compact rows are one line.
            local sub = (boss.summon or boss.bonus or boss.sub) and not compact
            row.sub:SetShown(sub and true or false)
            if sub then
                ns.StyleText(row.sub, "label", style, colors, style.fontSize - 1)
                -- "Bonus boss", "Tier 0.5 summon", or its own kind ("Paladin
                -- mount quest").
                if boss.sub then
                    row.sub:SetText(boss.sub) -- a PvP set: "Rare set", "Epic set"
                elseif boss.bonus then
                    row.sub:SetText(L.BONUS_BOSS) -- Umbrinoth: hidden, not needed for a clear
                else
                    row.sub:SetText(boss.summonKind and L["SUMMON_" .. boss.summonKind:upper()] or L.SUMMON)
                end
                row.name:SetHeight(style.line)
                row.sub:SetHeight(style.line - 1)
                row.name:SetPoint("BOTTOMLEFT", row, "LEFT", nameX, 0)
                row.sub:ClearAllPoints()
                row.sub:SetPoint("TOPLEFT", row, "LEFT", nameX, 0)
                row.sub:SetPoint("RIGHT", -ROW_INSET, 0)
            else
                row.name:SetHeight(0)
                row.name:SetPoint("LEFT", nameX, 0)
            end
            row.tag:SetShown(boss.rare == true)
            -- Starred loot of its own (a shared drop stars no boss). Not in
            -- the wishlist: every boss there is for what you starred.
            local wished = selected ~= WISH and ns.BossMarked(selected, index)
            row.wish:SetShown(wished and not compact)
            row.wishBack:SetShown(wished and not compact)
            row.wishEnd:SetShown(wished and compact)
            -- The name ends before what sits at the row's end: the compact
            -- star, the rare marker, both (star first), or neither.
            local last, lastPoint, lastGap = row, "RIGHT", -ROW_INSET
            if boss.rare then last, lastPoint, lastGap = row.tag, "LEFT", -GAP end
            row.wishEnd:ClearAllPoints()
            if wished and compact then
                row.wishEnd:SetPoint("RIGHT", last, lastPoint, lastGap, 0)
                last, lastPoint, lastGap = row.wishEnd, "LEFT", -GAP
            end
            row.name:SetPoint("RIGHT", last, lastPoint, lastGap, 0)

            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -y)
            SetRowSelected(row, index == selectedBoss)
            if index == selectedBoss then selectedY = y end
            row:Show()
            y = y + rowH
        end
        for i = #shown + 1, #bossRows do bossRows[i]:Hide() end
        for i = headerIndex + 1, #bossHeaders do bossHeaders[i]:Hide() end
        bossList:SetHeight(math.max(1, y))
        C_Timer.After(0, bossFades.Update) -- once the new height has settled

        -- Opened on a boss from the widget: make sure its row is in view.
        if scrollToBoss and selectedY then
            scrollToBoss = false
            if bossScroll.UpdateScrollChildRect then bossScroll:UpdateScrollChildRect() end
            local top, height = bossScroll:GetVerticalScroll(), bossScroll:GetHeight()
            if selectedY < top or selectedY + rowH > top + height then
                local max = math.max(0, y - height)
                bossScroll:SetVerticalScroll(math.min(max, selectedY))
            end
        end
    end

    -- Items (column 3) ------------------------------------------------------------------------

    local itemRows = {}
    local ToggleDrawer -- the "show more" drawer, below

    local drawer -- the "show more" panel, built on first use (below)
    local DrawerEntries, SlotText = ns.ItemMore, ns.ItemLine -- Core/Items.lua

    -- The drawer: AtlasLoot's "show more" for items that lead to more items
    -- (a book half to the whole book and its plans, a quest item to its
    -- rewards). A small panel under the item, the linked items as icons in
    -- lines (0 in the data starts a new line). Built on first use.
    local DRAWER_ICON, DRAWER_GAP, DRAWER_PAD = 24, 4, 6
    local function DrawerIcon(i)
        drawer.icons = drawer.icons or {}
        local b = drawer.icons[i]
        if b then return b end
        b = CreateFrame("Button", nil, drawer)
        b:SetSize(DRAWER_ICON, DRAWER_ICON)
        b.applyBorder = ns.CreateChrome(b, nil, 3)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        local mask = b:CreateMaskTexture()
        mask:SetTexture(ns.ICON_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(b.icon)
        b.icon:AddMaskTexture(mask)
        b:SetScript("OnEnter", function(self)
            if not self.itemID then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetItemByID(self.itemID)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        b:SetScript("OnClick", function(self)
            local link = self.itemID and select(2, GetItemInfo(self.itemID))
            if link and IsModifiedClick() then HandleModifiedItemClick(link) end
        end)
        drawer.icons[i] = b
        return b
    end
    local function LayoutDrawer(row)
        if not drawer then
            drawer = CreateFrame("Frame", nil, frame)
            drawer:SetFrameLevel(frame:GetFrameLevel() + 30)
            drawer:EnableMouse(true)
            -- Corners concentric with the icons': their 3px plus the padding.
            drawer.applyChrome = ns.CreateChrome(drawer, nil, 3 + DRAWER_PAD)
        end
        drawer.row, drawer.itemID = row, row.itemID
        drawer.applyChrome(style, nil, style.windowBg) -- the panels' black border
        local x, y, width, used = 0, 0, 0, 0
        -- Searching for what the token leads to: the items that match stay
        -- bright, the rest fade back, as the filter's off icon does.
        local leadsTo = query ~= "" and LeadsToMatch(row.itemID)
        for _, entry in ipairs(DrawerEntries(row.itemID) or {}) do
            if entry == 0 then
                if x > 0 then x, y = 0, y + DRAWER_ICON + DRAWER_GAP end
            else
                used = used + 1
                local b = DrawerIcon(used)
                local class = type(entry) == "string" and entry:match("^CLASS_(.+)")
                b.itemID = not class and entry or nil
                if class then
                    -- A class icon, marking the items after it as that class's.
                    b.icon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
                    local c = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
                    if c then b.icon:SetTexCoord(c[1], c[2], c[3], c[4]) end
                    b.applyBorder(style, { 0, 0, 0, 1 }, { 0, 0, 0, 0 })
                else
                    b.icon:SetTexture(GetItemIcon(entry) or FALLBACK_ICON)
                    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                    if not GetItemInfo(entry) and C_Item and C_Item.RequestLoadItemDataByID then
                        C_Item.RequestLoadItemDataByID(entry)
                    end
                    local _, _, quality = GetItemInfo(entry)
                    local qc = quality and ITEM_QUALITY_COLORS[quality]
                    b.applyBorder(style, qc and { qc.r, qc.g, qc.b, quality == 1 and 0.6 or 1 } or { 0, 0, 0, 1 }, { 0, 0, 0, 0 })
                end
                local px = ns.Pixel(b)
                b.icon:ClearAllPoints()
                b.icon:SetPoint("TOPLEFT", px, -px)
                b.icon:SetPoint("BOTTOMRIGHT", -px, px)
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", DRAWER_PAD + x, -(DRAWER_PAD + y))
                local lit = not leadsTo or class or (b.itemID and Matches((GetItemInfo(b.itemID)))) -- class icons are labels
                b:SetAlpha(lit and 1 or 0.55)
                b:Show()
                x = x + DRAWER_ICON + DRAWER_GAP
                width = math.max(width, x - DRAWER_GAP)
            end
        end
        for i = used + 1, #(drawer.icons or {}) do drawer.icons[i]:Hide() end
        drawer:SetSize(2 * DRAWER_PAD + width, 2 * DRAWER_PAD + y + DRAWER_ICON)
        -- Under the item's icon, its left edge on the icon's.
        drawer:ClearAllPoints()
        drawer:SetPoint("TOPLEFT", row.iconFrame, "BOTTOMLEFT", 0, -GAP / 2)
        drawer:Show()
    end
    ToggleDrawer = function(row)
        if drawer and drawer:IsShown() and drawer.row == row then
            drawer:Hide()
            return
        end
        LayoutDrawer(row)
        GameTooltip:Hide()
    end
    -- After the list redraws: keep an open drawer while its item is still
    -- in its row (item data arriving redraws the list), redrawn so quality
    -- borders fill in; close it otherwise.
    local function RefreshDrawer()
        if not (drawer and drawer:IsShown()) then return end
        local row = drawer.row
        if row and row:IsShown() and row.itemID == drawer.itemID then
            LayoutDrawer(row)
        else
            drawer:Hide()
        end
    end

    local TIP_INDENT = 48 -- an item tooltip above its row starts this far in from the name
    -- The game decides on a comparison ("Equipped") when an item's tooltip
    -- is filled in: with auto-compare off, only if Shift is down right then.
    -- Bags and AtlasLoot fill it again when a modifier changes, so pressing
    -- Shift while hovering works there; this does the same for Lewt's items.
    local modifierWatch = CreateFrame("Frame")
    modifierWatch:SetScript("OnEvent", function(self)
        local row = self.row
        if row and row:IsMouseOver() and GameTooltip:GetOwner() == row then
            for _, tip in ipairs({ ShoppingTooltip1, ShoppingTooltip2 }) do
                if tip then tip:Hide() end -- shown again by the refill while Shift is down
            end
            row:GetScript("OnEnter")(row)
        end
    end)
    -- The star: filled in the accent when starred; an outline, muted, while
    -- the row is hovered (white under the mouse); hidden otherwise. Gear you
    -- have gets the green tick instead, nothing to star (a starred one can
    -- still be taken off the list by clicking it).
    local STAR_SIZE = 14
    local function UpdateStar(row)
        local wished = ns.IsStarred(row.itemID)
        local hovered = row:IsMouseOver()
        local had = ns.HasItem(row.itemID)
        row.star:EnableMouse(not had or wished)
        if had then
            row.star:SetShown(true)
            row.star.icon:SetTexture(ns.CHECK)
            row.star.icon:SetVertexColor(1, 1, 1, 1)
            return
        end
        row.star:SetShown(row.itemID ~= nil and (wished or hovered))
        row.star.icon:SetTexture(wished and ns.STAR_FILLED or ns.STAR)
        if wished then
            row.star.icon:SetVertexColor(unpack(colors.title))
        elseif row.star:IsMouseOver() then
            row.star.icon:SetVertexColor(1, 1, 1, 1)
        else
            row.star.icon:SetVertexColor(1, 1, 1, 0.4)
        end
    end

    local LABEL_GAP = 3 -- under a group's label, before its first item
    local groupLabels = {}
    local function GroupLabel(i)
        if not groupLabels[i] then
            local label = itemList:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            label:SetJustifyH("LEFT")
            label:SetWordWrap(false)
            groupLabels[i] = label
        end
        return groupLabels[i]
    end

    local function ItemRow(i)
        local row = itemRows[i]
        if row then return row end
        row = CreateFrame("Button", nil, itemList)
        row:SetSize(ITEM_W, ITEM_ROW_H)
        row.hover = AddHover(row)
        -- Slightly rounded: a 3px-radius border in the item's quality colour,
        -- the icon inside it clipped by a rounded mask to the inner curve.
        row.iconFrame = CreateFrame("Frame", nil, row)
        row.iconFrame:SetSize(ITEM_ICON, ITEM_ICON)
        -- Inset as much from the left as from the top and bottom, so the
        -- hover frames the icon evenly.
        row.iconFrame:SetPoint("LEFT", (ITEM_ROW_H - ITEM_ICON) / 2, 0)
        row.applyIcon = ns.CreateChrome(row.iconFrame, nil, 3)
        row.icon = row.iconFrame:CreateTexture(nil, "ARTWORK")
        row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        local mask = row.iconFrame:CreateMaskTexture()
        mask:SetTexture(ns.ICON_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(row.icon)
        row.icon:AddMaskTexture(mask)
        -- Name over slot, the pair centred on the icon.
        -- The wishlist star at the row's end: an outline while the row is
        -- hovered (click to star), filled in the accent once starred.
        row.star = CreateFrame("Button", nil, row)
        row.star:SetSize(STAR_SIZE, STAR_SIZE)
        row.star:SetPoint("RIGHT", -ROW_INSET, 0)
        row.star.icon = row.star:CreateTexture(nil, "OVERLAY")
        row.star.icon:SetAllPoints()
        row.star:SetScript("OnClick", function(self)
            ns.ToggleWish(self:GetParent().itemID)
        end)
        row.star:SetScript("OnEnter", function(self)
            local parent = self:GetParent()
            parent.hover:Show()
            UpdateStar(parent)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if ns.HasItem(parent.itemID) then ns.TooltipTitle(L.HAVE_IT) end
            ns.TooltipHint(ns.IsStarred(parent.itemID) and L.WISH_REMOVE or L.WISH_ADD)
            GameTooltip:Show()
        end)
        row.star:SetScript("OnLeave", function(self)
            local parent = self:GetParent()
            if not parent:IsMouseOver() then parent.hover:Hide() end
            UpdateStar(parent)
            GameTooltip:Hide()
        end)
        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.name:SetPoint("BOTTOMLEFT", row.iconFrame, "RIGHT", GAP, 0)
        row.name:SetPoint("RIGHT", row.star, "LEFT", -GAP, 0)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)
        row.slot = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.slot:SetPoint("TOPLEFT", row.iconFrame, "RIGHT", GAP, 0)
        row.slot:SetPoint("RIGHT", row.star, "LEFT", -GAP, 0)
        row.slot:SetJustifyH("LEFT")
        row.slot:SetWordWrap(false)
        row:SetScript("OnEnter", function(self)
            self.hover:Show()
            UpdateStar(self)
            modifierWatch.row = self
            pcall(modifierWatch.RegisterEvent, modifierWatch, "MODIFIER_STATE_CHANGED")
            GameTooltip:SetOwner(self, "ANCHOR_NONE")
            GameTooltip:SetPoint("BOTTOMLEFT", self.name, "TOPLEFT", 0, 0) -- placed below, once sized
            GameTooltip:SetItemByID(self.itemID)
            if DrawerEntries(self.itemID) then
                GameTooltip:AddLine(L.CLICK_SHOW_MORE, unpack(ns.TIP_MUTED))
            end
            GameTooltip:Show()
            -- Above the item, its left edge 48 in from the item's name, as
            -- AtlasLoot does: the lists beside stay clear, and a comparison opens on
            -- its right. Where the screen has no room above, beside the
            -- item's text instead, level with the row's top.
            local scale = GameTooltip:GetEffectiveScale()
            local above = (UIParent:GetTop() or 0) * UIParent:GetEffectiveScale()
                - (self:GetTop() or 0) * self:GetEffectiveScale()
            GameTooltip:ClearAllPoints()
            if (GameTooltip:GetHeight() or 0) * scale + 4 <= above then
                GameTooltip:SetPoint("BOTTOMLEFT", self.name, "TOPLEFT", TIP_INDENT, (self:GetTop() - self.name:GetTop()) + 4)
            else
                -- A name cut short with "..." ends at its box, not its full length.
                local function Shown(fs) return math.min(fs:GetStringWidth() or 0, fs:GetWidth() or math.huge) end
                local textWidth = math.max(Shown(self.name), Shown(self.slot))
                -- Never over the star at the row's end.
                local afterStar = (self.star:GetRight() or 0) - (self.iconFrame:GetRight() or 0) + 4
                GameTooltip:SetPoint("TOPLEFT", self.iconFrame, "TOPRIGHT", math.max(GAP + textWidth + 12, afterStar), 0)
            end
        end)
        row:SetScript("OnLeave", function(self)
            if not self.star:IsMouseOver() then self.hover:Hide() end
            UpdateStar(self)
            modifierWatch.row = nil
            modifierWatch:UnregisterAllEvents()
            GameTooltip:Hide()
        end)
        -- Shift/Ctrl-click: link or try on, as anywhere in the game. A plain
        -- click on an item that leads to more items opens its drawer.
        row:SetScript("OnClick", function(self)
            if not self.itemID then return end
            if IsModifiedClick() then
                local link = select(2, GetItemInfo(self.itemID))
                if link then HandleModifiedItemClick(link) end
            elseif DrawerEntries(self.itemID) then
                ToggleDrawer(self)
            end
        end)
        row.isLewtItem = true
        itemRows[i] = row
        return row
    end

    -- Comparison tooltips ("Equipped", from Shift or an addon that always
    -- compares) open on the item tooltip's left by default. Ours sits inside
    -- the window, so on the left they'd cover the lists: put them on its
    -- right instead, outside the window, when there's room on screen.
    -- The game places them after showing them, and again as they change, so
    -- every placement of theirs is caught (their SetPoint) and redone here.
    local placing = false
    local function CompareToRight()
        if placing then return end
        local owner = GameTooltip:IsShown() and GameTooltip:GetOwner()
        if not (owner and owner.isLewtItem) then return end
        local tips = {}
        for _, tip in ipairs({ ShoppingTooltip1, ShoppingTooltip2 }) do
            if tip and tip:IsShown() then table.insert(tips, tip) end
        end
        if #tips == 0 then return end
        -- Room on the right, in screen pixels: tooltips may be scaled apart
        -- from the rest of the UI.
        local edge = (GameTooltip:GetRight() or 0) * GameTooltip:GetEffectiveScale()
        for _, tip in ipairs(tips) do edge = edge + tip:GetWidth() * tip:GetEffectiveScale() end
        if edge > UIParent:GetRight() * UIParent:GetEffectiveScale() then return end
        placing = true
        local prev = GameTooltip
        for _, tip in ipairs(tips) do
            tip:ClearAllPoints()
            tip:SetPoint("TOPLEFT", prev, "TOPRIGHT", 0, 0)
            prev = tip
        end
        placing = false
    end
    for _, tip in ipairs({ ShoppingTooltip1, ShoppingTooltip2 }) do
        if tip and hooksecurefunc then
            hooksecurefunc(tip, "SetPoint", CompareToRight)
            -- Its width is known once shown: check again a frame later.
            tip:HookScript("OnShow", function() C_Timer.After(0, CompareToRight) end)
        end
    end

    -- Picking an instance asks the game for all its bosses' items at once,
    -- so the next boss's loot is usually here before it's clicked.
    local prefetched = {}
    local function Prefetch(instanceID)
        if prefetched[instanceID] or not (C_Item and C_Item.RequestLoadItemDataByID) then return end
        prefetched[instanceID] = true
        for index in ipairs(Inst(instanceID).bosses) do
            for _, itemID in ipairs(Loot(instanceID, index)) do
                if not GetItemInfo(itemID) then C_Item.RequestLoadItemDataByID(itemID) end
            end
        end
    end

    RenderItems = function()
        local instance = Inst(selected)
        if instance and selected ~= WISH then Prefetch(selected) end -- (the wishlist's are its bosses')
        local boss = instance and selectedBoss and instance.bosses[selectedBoss]
        -- Another boss's loot fades in (not while typing a search: every
        -- key would flicker it).
        local lootKey = tostring(selected) .. ":" .. tostring(selectedBoss)
        if itemList._lootKey and itemList._lootKey ~= lootKey and query == "" then ns.FadeIn(itemList) end
        itemList._lootKey = lootKey
        -- Drops first, then a row's space, then the extras AtlasLoot sets
        -- apart, in its order: food, drink and other consumables (class 0:
        -- Stomper Kreeg's drinks), reagents (class 5, 7, or used in crafting:
        -- Righteous Orb), recipes (9), quest items (12), keys (13),
        -- miscellaneous (15: Amber Voodoo Feather) and items that lead to
        -- more (book halves). Gear (class 2, 4) always stays with the drops.
        -- Groups, half a row's space between each, as AtlasLoot lays them out:
        -- epic drops, then rare ones, then green and lower ones (Guard
        -- Mol'dar: five blues, then greens), then tier tokens (Onyxia's
        -- Corrupted Helms), then profession recipes when there are
        -- several, then the other extras above, books among them (Knot
        -- Thimblejack's Cache: the patterns, then Gordok Ogre Suit and Ogre
        -- Tannin; The Beast: its book with the quest items).
        -- While searching, only the items that match show, unless the
        -- instance or boss itself is what matched (then all its loot).
        local otherClass = instance and instance.class and not instance.sets and instance.class ~= myClass
        local allLit = query == "" or NameMatches(instance) or (boss and not otherClass and Matches(boss.name))
        local usableOnly = frame.usable.On()
        local hiddenByClass = 0
        local function Listed(itemID)
            if ns.IsAbsent(itemID) or not (allLit or ItemMatches(itemID, selected)) then return false end
            if usableOnly and not ns.UsableBy(itemID, myClassFile) then
                hiddenByClass = hiddenByClass + 1
                return false
            end
            return true
        end
        local groups = { {}, {}, {}, {}, {}, {}, {}, {} } -- see ns.ItemGroup
        local order = {} -- item ID -> its place in AtlasLoot's list
        for position, itemID in ipairs(boss and Loot(selected, selectedBoss) or {}) do
            order[itemID] = position
            if Listed(itemID) then
                -- A set (Sets): one list head to feet, as the data has it;
                -- blue and epic pieces mixed, no gaps.
                local group = boss.madeFrom and 1 or ns.ItemGroup(itemID)
                table.insert(groups[group], itemID)
            end
        end
        -- A boss folded from several (Ring of Law, the Lost Dwarves): a group
        -- per one who drops it, in the loot's order, then what they share.
        local from = boss and boss.from
        local groupNames = {} -- group index -> who drops it, a label over it
        if from then
            local byName, names, shared = {}, {}, {}
            for _, itemID in ipairs(Loot(selected, selectedBoss)) do
                if Listed(itemID) then
                    local name = from[itemID]
                    if name then
                        if not byName[name] then byName[name] = {}; table.insert(names, name) end
                        table.insert(byName[name], itemID)
                    else
                        table.insert(shared, itemID)
                    end
                end
            end
            groups, groupNames = {}, {}
            for i, name in ipairs(names) do
                table.insert(groups, byName[name])
                groupNames[i] = name
            end
            table.insert(groups, shared)
        end
        -- A lone recipe isn't a group of its own: it joins the other extras,
        -- in AtlasLoot's order (Zigris: Plans: Annihilator by his footlocker).
        if not from and #groups[7] == 1 then
            table.insert(groups[8], groups[7][1])
            table.sort(groups[8], function(a, b) return order[a] < order[b] end)
            groups[7] = {}
        end
        -- Each group in Lewt's order: gear by slot, extras bags first
        -- (ns.SortGroup).
        if not from and not (boss and boss.madeFrom) then
            for g = 1, 8 do ns.SortGroup(groups[g], g, order) end
        end
        -- In the wishlist, gear you have goes last, a group of its own (so
        -- half a row apart from the rest, when there is a rest).
        if selected == WISH then
            local had = {}
            for g = 1, #groups do
                local kept = {}
                for _, itemID in ipairs(groups[g]) do
                    table.insert(ns.HasItem(itemID) and had or kept, itemID)
                end
                groups[g] = kept
            end
            table.insert(groups, had)
        end
        local loot, itemY, y = {}, {}, 0
        local labelIndex = 0
        for g, group in ipairs(groups) do
            if #group > 0 then
                if #loot > 0 then y = y + GROUP_GAP end -- the space before a group
                -- Who drops this group: their name over it, white as boss names
                -- are, in line with the icons, a little space under it.
                if groupNames[g] then
                    labelIndex = labelIndex + 1
                    local label = GroupLabel(labelIndex)
                    ns.StyleText(label, "value", style, colors)
                    label:SetHeight(style.line)
                    label:SetText(groupNames[g])
                    label:ClearAllPoints()
                    label:SetPoint("TOPLEFT", (ITEM_ROW_H - ITEM_ICON) / 2, -y)
                    label:SetPoint("RIGHT", -ROW_INSET, 0)
                    label:Show()
                    y = y + style.line + LABEL_GAP
                end
                for _, itemID in ipairs(group) do
                    table.insert(loot, itemID)
                    itemY[#loot] = y
                    y = y + ITEM_ROW_H
                end
            end
        end
        for i = labelIndex + 1, #groupLabels do groupLabels[i]:Hide() end
        local function RowY(i) return itemY[i] end
        local line = style.line
        -- The boss these items are from: their tooltips name only the others
        -- that drop them (Core/Sources.lua).
        local here = boss and { boss.dataID or selected, boss.index or selectedBoss }

        for i, itemID in ipairs(loot) do
            local row = ItemRow(i)
            row:SetWidth(ItemWidth())
            row.itemID = itemID
            row.lewtSource = here
            UpdateStar(row)
            -- Item names a step larger than the slot line under them, as in AtlasLoot.
            ns.StyleText(row.name, "value", style, colors, style.fontSize + 1)
            -- The slot line a size down, so the name leads.
            ns.StyleText(row.slot, "label", style, colors, style.fontSize - 1)
            row.name:SetHeight(line + 1)
            row.slot:SetHeight(line - 1)
            local px = ns.Pixel(row.iconFrame)
            row.icon:ClearAllPoints()
            row.icon:SetPoint("TOPLEFT", px, -px)
            row.icon:SetPoint("BOTTOMRIGHT", -px, px)
            row.icon:SetTexture(GetItemIcon(itemID) or FALLBACK_ICON)

            -- An item the game hasn't sent yet keeps its place but stays
            -- invisible, then fades in once it's here: no placeholder text.
            local name, _, quality = GetItemInfo(itemID)
            if name then
                local qc = ITEM_QUALITY_COLORS[quality] or HIGHLIGHT_FONT_COLOR
                row.name:SetText(name)
                row.name:SetTextColor(qc.r, qc.g, qc.b)
            else
                C_Item.RequestLoadItemDataByID(itemID) -- fills in on GET_ITEM_INFO_RECEIVED
                row.name:SetText("")
            end
            row:EnableMouse(name ~= nil)
            -- A set piece: its slot and the boss that drops what makes it.
            row.slot:SetText(boss and boss.madeFrom and ns.SetPieceLine(boss, itemID) or SlotText(itemID))

            -- The border shows the item's quality, grey and white included. White
            -- (common) is at 60%, so the plainest items don't outshine the rest.
            local qc = quality and ITEM_QUALITY_COLORS[quality]
            local border = { 0, 0, 0, 1 }
            if qc then border = { qc.r, qc.g, qc.b, quality == 1 and 0.6 or 1 } end
            row.applyIcon(style, border, { 0, 0, 0, 0 })
            if not name then
                row.waiting = itemID
                row:SetAlpha(0)
            elseif row.waiting == itemID and UIFrameFadeIn then
                row.waiting = nil
                UIFrameFadeIn(row, 0.15, 0, 1)
            else
                row.waiting = nil
                row:SetAlpha(1)
            end

            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -RowY(i))
            row:Show()
        end
        for i = #loot + 1, #itemRows do itemRows[i]:Hide() end
        -- Loot not known yet (ns.LootPending: a Forever raid's boss, or an
        -- instance Forever remade): one row in the items' style, the game's
        -- question-mark icon and a line saying so, as AtlasLoot Forever shows
        -- it. Otherwise a plain "No loot".
        local function NoteRow(i, top, title, why)
            local row = ItemRow(i)
            row:SetWidth(ItemWidth())
            row.itemID, row.waiting = nil, nil
            UpdateStar(row)
            ns.StyleText(row.name, "label", style, colors, style.fontSize + 1)
            row.name:SetHeight(line + 1)
            row.name:SetText(title)
            ns.StyleText(row.slot, "label", style, colors, style.fontSize - 1)
            row.slot:SetHeight(line - 1)
            row.slot:SetText(why)
            -- Placed as an item's icon is: a row never used for an item
            -- (the one after a boss's last) has it unplaced, so blank.
            local px = ns.Pixel(row.iconFrame)
            row.icon:ClearAllPoints()
            row.icon:SetPoint("TOPLEFT", px, -px)
            row.icon:SetPoint("BOTTOMRIGHT", -px, px)
            row.icon:SetTexture(FALLBACK_ICON)
            row.applyIcon(style, { 0, 0, 0, 1 }, { 0, 0, 0, 0 })
            row:EnableMouse(false)
            row:SetAlpha(1)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -top)
            row:Show()
        end
        local pending = selected ~= WISH and ns.LootPending(selected, instance, boss)
        if boss and #loot == 0 and pending then
            NoteRow(1, 0, L.LOOT_PENDING, L.LOOT_PENDING_WHY)
        elseif boss and #loot > 0 and query == "" and selected ~= WISH and boss.lootPartial then
            -- Some loot known, maybe more to come (a new raid boss): the same row after
            -- the items, a group's space apart.
            y = y + GROUP_GAP
            NoteRow(#loot + 1, y, L.LOOT_MORE, L.LOOT_MORE_WHY)
            y = y + ITEM_ROW_H
        end
        -- Everything hidden by the class toggle: say so, not "No loot listed".
        noLoot:SetText(hiddenByClass > 0 and L.NOTHING_USABLE:format(L.CLASS_PLURAL:format(myClassName or "")) or L.NO_LOOT)
        noLoot:SetShown(boss ~= nil and #loot == 0 and not pending)
        itemList:SetHeight(math.max(1, y))
        C_Timer.After(0, function() UpdateThumb(); itemFades.Update() end) -- once the new height has settled
        RefreshDrawer()
    end

    Render = function()
        -- Into or out of the wishlist: the sidebar goes or comes back first.
        if wishOpen ~= (chosen == WISH) then
            wishOpen = chosen == WISH
            Layout()
        end
        TintWish(wishButton:IsMouseOver())
        RenderList()
        RenderBosses()
        RenderItems()
    end

    local function UpdatePlaceholder()
        search.placeholder:SetText(L.SEARCH) -- the search covers every category
    end

    -- To another category: its last pick (or its first entry; in PvP your
    -- class), a fresh search.
    SwitchCategory = function(key)
        ns.db.category = key
        if search:GetText() ~= "" then search:SetText("") end
        chosen = ns.db[CATEGORIES[Category()].last]
        if not Inst(chosen) then chosen = Sections()[1][2][1] end
        chosenBoss = nil
        listScroll:SetVerticalScroll(0)
        bossScroll:SetVerticalScroll(0)
        itemScroll:SetVerticalScroll(0)
        UpdatePlaceholder()
        Layout()
        Render()
    end

    -- The ★: the wishlist; again (or picking anything in the list) goes back.
    local beforeWish
    wishButton:SetScript("OnClick", function()
        if chosen == WISH then
            chosen = beforeWish or chosen
        else
            -- The wishlist is its own view: a search would only empty it.
            if search:GetText() ~= "" then search:SetText("") end
            beforeWish, chosen = chosen, WISH
        end
        chosenBoss = nil
        bossScroll:SetVerticalScroll(0)
        itemScroll:SetVerticalScroll(0)
        Render()
    end)

    -- Turning "All levels" on or off adds or removes rows around the
    -- selection. Keep the selected row where it was on screen.
    levelToggle.onChange = function()
        local before = selected and rowY[selected] and rowY[selected] - listScroll:GetVerticalScroll()
        Render()
        local after = selected and rowY[selected]
        local max = math.max(0, list:GetHeight() - listScroll:GetHeight())
        listScroll:SetVerticalScroll(math.min(max, math.max(0, (after and before) and after - before or 0)))
    end

    -- Search input, throttled so typing stays smooth.
    local pending
    local function Refilter()
        pending = nil
        if frame:IsShown() then Render() end
    end
    frame.usable:SetScript("OnClick", function(self)
        ns.charDB.usableOnly = not self.On() or nil
        self.Tint()
        self.onClick(self)
        Refilter()
    end)
    local function ScheduleRefilter(delay)
        if not pending then
            pending = true
            C_Timer.After(delay or 0.15, Refilter)
        end
    end

    search:SetScript("OnTextChanged", function(self)
        local was = query
        query = strtrim(self:GetText() or ""):lower()
        -- Searching shows its results in the sidebar: out of the wishlist.
        if query ~= "" and chosen == WISH then
            chosen, chosenBoss = beforeWish or ns.db[CATEGORIES[Category()].last], nil
        end
        -- Starting or clearing a search shows or hides "All levels", and
        -- the category box says "All" or its category.
        if (was == "") ~= (query == "") then Layout(); TintSwitch() end
        search.placeholder:SetShown(self:GetText() == "")
        clear:SetShown(self:GetText() ~= "")
        UpdateSearchBorder()
        if query ~= "" then WarmItemNames() end
        listScroll:SetVerticalScroll(0)
        bossScroll:SetVerticalScroll(0)
        itemScroll:SetVerticalScroll(0)
        ScheduleRefilter()
    end)

    -- Item data arriving: icons, quality borders and search results fill in
    -- (an item the server doesn't have drops out: ns.IsAbsent).
    local itemEvents = CreateFrame("Frame")
    itemEvents:SetScript("OnEvent", function()
        ScheduleRefilter(0.05) -- soon: rows are waiting to fade in
    end)

    -- Style and showing -------------------------------------------------------------------------

    -- Layout: expanded or compact. Compact hides the search and settings and
    -- narrows the sidebar; the bosses and loot keep their widths, moving left,
    -- and the window narrows by the same amount.
    local measure = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    measure:Hide()
    Layout = function()
        local compact = ns.db.compact
        local sideW = SideWidth()
        -- The wishlist gathers every category, so no list of one category
        -- fits beside it: the sidebar goes (its category box, list and "All
        -- levels"), the bosses move to the window's left edge, and the
        -- room is shared half and half by the bosses and the loot. The window
        -- keeps its size; the ★ (or a search) brings the sidebar back.
        local inWish = chosen == WISH
        wideBy = inWish and (sideW + PAD / 2 - PAD) or 0
        local bossX = inWish and 0 or sideW -- flush: see BossWidth (Snap never gives 0, so 0 skips it below)
        local itemX = bossX + BossWidth() + PAD
        local px = ns.Pixel(frame)
        frame:SetSize(itemX + ItemWidth() + PAD, Height())
        -- Compact has no settings row: the sidebar and columns go to the bottom.
        local bottom = compact and PAD or ns.Snap(LINE_Y + GAP, px)
        ApplySidebar(inWish and { 0, 0, 0, 0 } or style.sidebarBg, sideW, not compact and LINE_Y or nil)
        switch:SetShown(not inWish)
        if inWish then switch.menu:Hide() end
        listScroll:SetShown(not inWish)
        listHead:SetShown(not inWish)
        listFoot:SetShown(not inWish)

        -- The bottom bar: the search at its left end (under the list it
        -- filters), the ⚙ at its right (on the loot's right edge).
        search:SetShown(not compact)
        search:ClearAllPoints()
        search:SetPoint("BOTTOMLEFT", PAD, PAD)
        search:SetWidth(sideW - 2 * PAD) -- the sidebar's column, as the category box over it
        frame.gear:SetShown(not compact)
        frame.gear:ClearAllPoints()
        frame.gear:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", itemX + ItemWidth(), PAD)
        frame.usable:SetShown(not compact and myClassFile ~= nil)
        frame.usable:ClearAllPoints()
        frame.usable:SetPoint("RIGHT", frame.gear, "LEFT", -GAP, 0)
        if compact then frame.settings:Hide() end
        if frame.settings:IsShown() then frame.settings.Open() end
        -- "All levels" filters the dungeon list only: it sits at the foot of
        -- the sidebar, over the settings line, while the list shows dungeons.
        -- A search covers every level, so it hides while you search.
        local levels = not compact and not inWish and Category() == "dungeons" and query == ""
        levelToggle:SetShown(levels)
        levelToggle:SetWidth(SIDE_INNER_W)
        levelToggle:ClearAllPoints()
        levelToggle:SetPoint("BOTTOMLEFT", PAD, LINE_Y + GAP)
        settingsLine:ClearAllPoints()
        settingsLine:SetPoint("BOTTOMLEFT", px, LINE_Y)
        settingsLine:SetPoint("BOTTOMRIGHT", -px, LINE_Y)
        settingsLine:SetHeight(px)
        settingsLine:SetColorTexture(unpack(BORDER_REST))
        settingsLine:SetShown(not compact)
        collapse.icon:SetTexCoord(compact and 1 or 0, compact and 0 or 1, compact and 1 or 0, compact and 0 or 1) -- ↗ when compact

        -- The list runs down to the hairline over "All levels", or the line
        -- over the settings, or, without them (compact), the bottom inset.
        local listBottom = ns.Snap(compact and PAD or levels and LINE_Y + GAP + CONTROL_H + GAP or LINE_Y + 1, px)
        -- The list starts under the category box, in compact too.
        local listTop = ns.Snap(BODY_TOP, px) -- under the category box, compact too
        listScroll:ClearAllPoints()
        listScroll:SetPoint("TOPLEFT", 0, -listTop)
        listScroll:SetPoint("BOTTOMLEFT", 0, listBottom)
        listHead:ClearAllPoints()
        listHead:SetPoint("TOPLEFT", 0, -listTop)
        local bandW = ns.Snap(sideW, px)
        listScroll:SetWidth(bandW)
        list:SetWidth(bandW)
        -- The list, its rows and fades end exactly where the sidebar band
        -- does: its width in whole pixels (as CreateSidebar draws it). A raw
        -- width could end partway into a pixel and leave a sliver beside it.
        listHead:SetWidth(bandW)
        listFoot:ClearAllPoints()
        listFoot:SetPoint("BOTTOMLEFT", 0, listBottom - px)
        listFoot:SetWidth(bandW)
        footLine:SetPoints(0, bandW, 0)
        footLine:SetShown(levels) -- over "All levels"; the settings line spans the window
        ApplyListFoot(listBottom - px, listTop)
        bossFades.Apply()
        itemFades.Apply()

        heading:ClearAllPoints()
        heading:SetPoint("TOPLEFT", bossX + BOSS_TEXT_X, -PAD) -- over the portraits
        heading:SetPoint("RIGHT", wishButton, "LEFT", -GAP, 0)
        for _, area in ipairs({ { bossScroll, bossList, inWish and 0 or ns.Snap(bossX, px), BossWidth() }, { itemScroll, itemList, itemX, ItemWidth() } }) do
            area[1]:ClearAllPoints()
            area[1]:SetPoint("TOPLEFT", area[3], -BODY_TOP)
            area[1]:SetPoint("BOTTOMLEFT", area[3], bottom)
            area[1]:SetWidth(area[4])
            area[2]:SetWidth(area[4])
        end
        local x = ns.Snap(itemX - PAD / 2, px)
        local MID_Y = ns.Snap((Height() - BODY_TOP + bottom) / 2, px) -- halfway, from the bottom
        -- The note for nothing to show: over the bosses' and loot's space.
        emptyText:ClearAllPoints()
        emptyText:SetPoint("TOPLEFT", frame, "TOPLEFT", bossX + PAD, -BODY_TOP)
        emptyText:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", itemX + ItemWidth(), bottom)
        dividerTop:ClearAllPoints()
        dividerTop:SetPoint("TOP", frame, "TOPLEFT", x, -BODY_TOP)
        dividerTop:SetPoint("BOTTOM", frame, "BOTTOMLEFT", x, MID_Y)
        dividerBottom:ClearAllPoints()
        dividerBottom:SetPoint("TOP", frame, "BOTTOMLEFT", x, MID_Y)
        dividerBottom:SetPoint("BOTTOM", frame, "BOTTOMLEFT", x, bottom)
    end

    -- Shrinking keeps the window's right edge in place, so the button stays
    -- under the mouse.
    collapse:SetScript("OnClick", function()
        local right, top = frame:GetRight(), frame:GetTop()
        ns.db.compact = not ns.db.compact
        -- A search can't stay hidden while it filters the list.
        if ns.db.compact and search:GetText() ~= "" then search:SetText("") end
        search:ClearFocus()
        if right and top then
            frame:ClearAllPoints()
            frame:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", right, top)
            ns.db.browserPoint = { "TOPRIGHT", "BOTTOMLEFT", right, top }
        end
        Layout()
        Render()
        TintCollapse(collapse:IsMouseOver())
    end)

    local function ApplyStyle()
        style = ns.ActiveStyle()
        colors = style.Colors()
        ApplyChrome(style)
        -- VERTICAL gradients run bottom to top.
        Gradient(dividerTop, "VERTICAL", { 1, 1, 1, ns.HAIRLINE_A }, { 1, 1, 1, 0 })
        Gradient(dividerBottom, "VERTICAL", { 1, 1, 1, 0 }, { 1, 1, 1, ns.HAIRLINE_A })
        dividerTop:SetWidth(ns.Pixel(frame))
        dividerBottom:SetWidth(ns.Pixel(frame))
        -- The breadcrumb matches the sidebar's section headers: accent, a size up.
        ns.StyleText(heading, "title", style, colors, style.fontSize + 1)
        ns.StyleText(search, "value", style, colors)
        ns.StyleText(search.placeholder, "label", style, colors)
        ns.StyleText(emptyText.title, "value", style, colors)
        ns.StyleText(emptyText.hint, "label", style, colors, style.fontSize - 1)
        ns.StyleText(noLoot, "label", style, colors)
        UpdatePlaceholder()
        for _, row in ipairs(checkboxes) do
            ns.StyleText(row.label, "value", style, colors)
            row.label:SetText(L[row.labelKey])
            row.fill:SetVertexColor(unpack(colors.title))
            UpdateCheckbox(row)
        end
        UpdateSearchBorder()
        TintClear(false)
        TintClose(false)
        TintCollapse(false)
        TintWish(false)
        frame.gear.Tint()
        frame.usable.Tint()
        local widest = 0
        ns.StyleText(measure, "value", style, colors)
        for id, instance in pairs(ns.INSTANCES) do
            measure:SetText(ShortName(id, instance))
            widest = math.max(widest, measure:GetStringWidth() or 0)
        end
        for _, id in ipairs(ns.PvPOrder()) do -- Sets lists the same classes
            measure:SetText(ShortName(id, ns.Entry(id)))
            widest = math.max(widest, measure:GetStringWidth() or 0)
        end
        ns.StyleText(measure, "title", style, colors) -- the headers' size
        for _, title in ipairs({ L.DUNGEONS, L.RAIDS }) do
            measure:SetText(title)
            widest = math.max(widest, measure:GetStringWidth() or 0)
        end
        -- The switcher box's short name, its ▾ and insets fit too.
        ns.StyleText(measure, "value", style, colors)
        for _, category in ipairs(CATEGORIES) do
            measure:SetText(category.short)
            widest = math.max(widest, (measure:GetStringWidth() or 0) + 10 + 2 * ROW_INSET + GAP)
        end
        compactW = ns.Snap(math.ceil(widest) + 2 * COMPACT_TEXT_X, ns.Pixel(frame))
        Layout()
    end

    frame:SetScript("OnShow", function()
        ns.FadeIn(frame)
        ApplyStyle()
        for _, row in ipairs(checkboxes) do UpdateCheckbox(row) end
        ns.SetPreview(true, chosen)
        pcall(itemEvents.RegisterEvent, itemEvents, "GET_ITEM_INFO_RECEIVED")
        Render()
    end)
    frame:SetScript("OnHide", function()
        ns.SetPreview(false)
        itemEvents:UnregisterAllEvents()
        search:ClearFocus()
    end)

    ns.Listen("WISHLIST_CHANGED", function()
        if frame:IsShown() then Render() end
    end)
    ns.Listen("STYLE_CHANGED", function()
        if frame:IsShown() then ApplyStyle(); Render() end
    end)

    ns.Browser = {
        -- The instance IDs the list shows right now (used by the tests).
        Listed = function()
            local ids = {}
            for _, section in ipairs(Sections()) do
                for _, id in ipairs(section[2]) do
                    if InstanceMatches(id) then table.insert(ids, id) end
                end
            end
            return ids
        end,
        usable = frame.usable, -- the class toggle (used by the tests)
        -- Switch category, as the menu does (used by the tests).
        SwitchCategory = function(key) SwitchCategory(key) end,
        -- Fill the search box (used by the tests).
        Search = function(text)
            search:SetText(text or "")
        end,
        -- Show the browser on an instance (or the last one viewed), or hide it.
        -- With a boss index, that boss is selected and its loot shown.
        Toggle = function(instanceID, bossIndex)
            local closing = ns.Fading(frame) == "out"
            if frame:IsShown() and not instanceID and not closing then
                frame.Close()
                return
            end
            if closing then ns.FadeIn(frame) end -- opened again while it fades out
            if bossIndex and search:GetText() ~= "" then search:SetText("") end -- a search could hide it
            if instanceID and instanceID ~= chosen then chosenBoss = nil end
            if bossIndex then chosenBoss, scrollToBoss = bossIndex, true end
            -- Opened on a dungeon (from the widget): the dungeons.
            if instanceID and ns.INSTANCES[instanceID] and Category() ~= "dungeons" then
                ns.db.category = "dungeons"
                UpdatePlaceholder()
                Layout()
            end
            chosen = instanceID or chosen
                or ns.db[CATEGORIES[Category()].last]
            if chosen ~= WISH and not Inst(chosen) then
                chosen = Sections()[1][2][1]
            end
            local point = ns.db.browserPoint
            frame:ClearAllPoints()
            if point then
                frame:SetPoint(point[1], UIParent, point[2], point[3], point[4])
            else
                frame:SetPoint("CENTER")
            end
            ns.SnapFrame(frame)
            if frame:IsShown() then
                ns.SetPreview(true, chosen)
                Render()
            else
                frame:Show()
            end
        end,
        -- The wishlist, as its ★ opens it (the ★ again goes back). From the
        -- widget's count: on the first boss of that dungeon with one of the
        -- items it counted.
        OpenWishlist = function(dataID, items)
            if search:GetText() ~= "" then search:SetText("") end
            if chosen ~= WISH then beforeWish = chosen end
            local at
            if dataID then
                BuildWish()
                local counted = {}
                for _, itemID in ipairs(items or {}) do counted[itemID] = true end
                for i, boss in ipairs(wish and wish.bosses or {}) do
                    if not at and boss.dataID == dataID then
                        for _, itemID in ipairs(boss.items) do
                            if counted[itemID] then at = i break end
                        end
                    end
                end
            end
            ns.Browser.Toggle(WISH, at)
        end,
    }
end

-- Build the browser the first time it's needed.
function ns.BuildBrowser()
    if not ns.Browser then Build() end
end
