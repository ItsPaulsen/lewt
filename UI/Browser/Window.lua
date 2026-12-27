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
local _, ns = ...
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

-- The browser is built from parts, one file each, run once in .toc order on
-- first open (ns.BuildBrowser, in Main.lua). They share the table `ui`: each
-- part takes what it needs from the ones before it at its top, and hands on
-- its own at its end. Those never change. What does change while the browser
-- runs (ui.chosen, ui.style, ui.query), or is defined in a later part
-- (ui.Render, ui.Layout), is always read as ui.<name>.
-- A file per part also keeps each one clear of Lua's limit of 200 locals.
ns.BrowserParts = {}
table.insert(ns.BrowserParts, function(ui)
    -- The player's class: its file name ("HUNTER") and its name ("Hunter").
    if UnitClass then ui.myClassName, ui.myClassFile = UnitClass("player") end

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
    ui.wideBy = 0 -- the sidebar's room, shared by bosses and loot while the wishlist hides it (Layout)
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

    -- ui.style, ui.colors: the active Lewt style, refreshed on show

    -- The compact sidebar's width: the widest short name with a row's own
    -- inset (ROW_INSET) on both sides, slimmer than the expanded sidebar's
    -- PAD + ROW_INSET; centred names need no more. Measured when the style
    -- is applied.
    local COMPACT_TEXT_X = ROW_INSET
    ui.compactW = SIDEBAR_W
    local function SideWidth() return ns.db.compact and ui.compactW or SIDEBAR_W end
    -- The bosses' rows start where the sidebar ends, or in the wishlist (no
    -- sidebar) at the window's edge, so a selected row's bar sits on that edge
    -- as the sidebar's does. The space that was beside them is the rows' now;
    -- their content starts BOSS_TEXT_X in.
    local function BossWidth()
        return (ns.db.compact and COMPACT_BOSS_W or BOSS_W) + math.floor(ui.wideBy / 2) + (ui.wideBy > 0 and PAD or PAD / 2)
    end
    local function BossRowHeight() return ns.db.compact and ROW_H or BOSS_ROW_H end
    local function ItemWidth() return (ns.db.compact and COMPACT_ITEM_W or ITEM_W) + ui.wideBy - math.floor(ui.wideBy / 2) end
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
        close.icon:SetVertexColor(unpack(hover and ui.colors.value or ui.colors.label))
        -- On hover only the border lifts (and the × turns white); the surface stays.
        ApplyCloseBox(ui.style, hover and BORDER_HOVER or BORDER_REST, SEARCH_BG)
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
        collapse.icon:SetVertexColor(unpack(hover and ui.colors.value or ui.colors.label))
        ApplyCollapseBox(ui.style, hover and BORDER_HOVER or BORDER_REST, SEARCH_BG)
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
    ui.wishOpen = false
    local function TintWish(hover)
        local tint = (ui.wishOpen and ui.colors.title) or (hover and ui.colors.value) or ui.colors.label
        wishButton.icon:SetTexture(ui.wishOpen and ns.STAR_FILLED or ns.STAR)
        wishButton.icon:SetVertexColor(unpack(tint))
        local count = ns.NeededWishCount()
        local inset = (CONTROL_H - wishButton.iconSize) / 2
        wishButton.icon:ClearAllPoints()
        wishButton.count:SetShown(count > 0)
        if count > 0 then
            ns.StyleText(wishButton.count, "label", ui.style, ui.colors, ui.style.fontSize - 1)
            wishButton.count:SetTextColor(unpack(tint))
            wishButton.count:SetText(count)
            wishButton.icon:SetPoint("LEFT", inset, 0)
            wishButton:SetWidth(inset + wishButton.iconSize + wishButton.countGap + (wishButton.count:GetStringWidth() or 0) + inset)
        else
            wishButton.icon:SetPoint("CENTER")
            wishButton:SetWidth(CONTROL_H)
        end
        ApplyWishBox(ui.style, (ui.wishOpen and ui.colors.title) or (hover and BORDER_HOVER) or BORDER_REST, SEARCH_BG)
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
            border = ui.colors.title
        elseif search:IsMouseOver() then
            border = BORDER_HOVER
        else
            border = BORDER_REST
        end
        ApplySearch(ui.style, border, SEARCH_BG)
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
        clear.icon:SetVertexColor(unpack(hover and ui.colors.value or ui.colors.label)) -- as the other icons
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

    -- For the parts after this one.
    ui.ShortName, ui.PAD, ui.GAP, ui.CONTROL_H, ui.ROW_INSET = ShortName, PAD, GAP, CONTROL_H, ROW_INSET
    ui.BOSS_W, ui.ROW_H, ui.BOSS_ROW_H, ui.PORTRAIT = BOSS_W, ROW_H, BOSS_ROW_H, PORTRAIT
    ui.ITEM_ROW_H, ui.ITEM_ICON, ui.GROUP_GAP = ITEM_ROW_H, ITEM_ICON, GROUP_GAP
    ui.SIDEBAR_W, ui.SIDE_INNER_W, ui.SIDE_TEXT_X = SIDEBAR_W, SIDE_INNER_W, SIDE_TEXT_X
    ui.BOSS_TEXT_X, ui.WHEEL_STEP, ui.SEARCH_BG = BOSS_TEXT_X, WHEEL_STEP, SEARCH_BG
    ui.BORDER_REST, ui.BORDER_HOVER, ui.ITEM_X, ui.ITEM_W = BORDER_REST, BORDER_HOVER, ITEM_X, ITEM_W
    ui.FALLBACK_ICON, ui.GetItemInfo, ui.GetItemIcon = FALLBACK_ICON, GetItemInfo, GetItemIcon
    ui.COMPACT_TEXT_X, ui.SideWidth, ui.BossWidth = COMPACT_TEXT_X, SideWidth, BossWidth
    ui.BossRowHeight, ui.ItemWidth, ui.Height, ui.frame = BossRowHeight, ItemWidth, Height, frame
    ui.ApplyChrome, ui.BODY_TOP, ui.TintClose, ui.collapse = ApplyChrome, BODY_TOP, TintClose, collapse
    ui.TintCollapse, ui.wishButton, ui.TintWish = TintCollapse, wishButton, TintWish
    ui.heading, ui.search, ui.UpdateSearchBorder, ui.clear = heading, search, UpdateSearchBorder, clear
    ui.TintClear = TintClear
end)
