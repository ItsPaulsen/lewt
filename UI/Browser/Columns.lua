-- The browser's three scrolling columns: their fades, the loot's scroll bar,
-- the sidebar's band and the line between bosses and loot.
local _, ns = ...

table.insert(ns.BrowserParts, function(ui)
    -- From Window.lua
    local PAD, CONTROL_H, BOSS_W, SIDEBAR_W = ui.PAD, ui.CONTROL_H, ui.BOSS_W, ui.SIDEBAR_W
    local WHEEL_STEP, ITEM_X, ITEM_W, Height = ui.WHEEL_STEP, ui.ITEM_X, ui.ITEM_W, ui.Height
    local frame, BODY_TOP = ui.frame, ui.BODY_TOP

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
        if not ui.style then return end
        local on = thumb.dragging or thumb:IsMouseOver()
        applyThumb(ui.style, { 0, 0, 0, 0 }, on and THUMB_HOVER or THUMB_REST)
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
        local wash = ui.style.sidebarBg[4]
        local function SidebarColour(fromBottom)
            local t = fromBottom / Height()
            local c = {}
            for k = 1, 3 do
                c[k] = (ui.style.windowBg[k] + (ui.style.windowBgTop[k] - ui.style.windowBg[k]) * t) * (1 - wash)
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
            local left = scroll == bossScroll and ui.wideBy > 0 and px or 0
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
                for k = 1, 3 do c[k] = ui.style.windowBg[k] + (ui.style.windowBgTop[k] - ui.style.windowBg[k]) * t end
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

    -- For the parts after this one.
    ui.LINE_Y, ui.listScroll, ui.list, ui.bossScroll = LINE_Y, listScroll, list, bossScroll
    ui.bossList, ui.itemScroll, ui.itemList = bossList, itemScroll, itemList
    ui.UpdateThumb, ui.ApplySidebar, ui.listFoot = UpdateThumb, ApplySidebar, listFoot
    ui.footLine, ui.Gradient, ui.listHead = footLine, Gradient, listHead
    ui.UpdateListFades, ui.ApplyListFoot, ui.bossFades = UpdateListFades, ApplyListFoot, bossFades
    ui.itemFades, ui.dividerTop, ui.dividerBottom = itemFades, dividerTop, dividerBottom
end)
