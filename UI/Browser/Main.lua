-- The browser as a whole: drawing it, switching category, the layout, the
-- style, and ns.Browser, what the rest of Lewt opens it with.
local _, ns = ...
local L = ns.L

table.insert(ns.BrowserParts, function(ui)
    -- From Window.lua
    local ShortName, PAD, GAP, CONTROL_H = ui.ShortName, ui.PAD, ui.GAP, ui.CONTROL_H
    local ROW_INSET, SIDE_INNER_W, BOSS_TEXT_X = ui.ROW_INSET, ui.SIDE_INNER_W, ui.BOSS_TEXT_X
    local BORDER_REST, COMPACT_TEXT_X, SideWidth = ui.BORDER_REST, ui.COMPACT_TEXT_X, ui.SideWidth
    local BossWidth, ItemWidth, Height, frame = ui.BossWidth, ui.ItemWidth, ui.Height, ui.frame
    local ApplyChrome, BODY_TOP, TintClose = ui.ApplyChrome, ui.BODY_TOP, ui.TintClose
    local collapse, TintCollapse, wishButton = ui.collapse, ui.TintCollapse, ui.wishButton
    local TintWish, heading, search = ui.TintWish, ui.heading, ui.search
    local UpdateSearchBorder, clear, TintClear = ui.UpdateSearchBorder, ui.clear, ui.TintClear
    -- From Columns.lua
    local LINE_Y, listScroll, list, bossScroll = ui.LINE_Y, ui.listScroll, ui.list, ui.bossScroll
    local bossList, itemScroll, itemList = ui.bossList, ui.itemScroll, ui.itemList
    local ApplySidebar, listFoot, footLine = ui.ApplySidebar, ui.listFoot, ui.footLine
    local Gradient, listHead, ApplyListFoot = ui.Gradient, ui.listHead, ui.ApplyListFoot
    local bossFades, itemFades, dividerTop = ui.bossFades, ui.itemFades, ui.dividerTop
    local dividerBottom = ui.dividerBottom
    -- From Settings.lua
    local UpdateCheckbox, checkboxes, levelToggle = ui.UpdateCheckbox, ui.checkboxes, ui.levelToggle
    local settingsLine, emptyText, noLoot = ui.settingsLine, ui.emptyText, ui.noLoot
    -- From Search.lua
    local CATEGORIES, Category, Sections, WISH = ui.CATEGORIES, ui.Category, ui.Sections, ui.WISH
    local BuildWish, Inst, InstanceMatches = ui.BuildWish, ui.Inst, ui.InstanceMatches
    local WarmItemNames = ui.WarmItemNames
    -- From List.lua
    local rowY, RenderList = ui.rowY, ui.RenderList
    -- From Bosses.lua
    local RenderBosses = ui.RenderBosses

    ui.Render = function()
        -- Into or out of the wishlist: the sidebar goes or comes back first.
        if ui.wishOpen ~= (ui.chosen == WISH) then
            ui.wishOpen = ui.chosen == WISH
            ui.Layout()
        end
        TintWish(wishButton:IsMouseOver())
        RenderList()
        RenderBosses()
        ui.RenderItems()
    end

    local function UpdatePlaceholder()
        search.placeholder:SetText(L.SEARCH) -- the search covers every category
    end

    -- To another category: its last pick (or its first entry; in PvP your
    -- class), a fresh search.
    ui.SwitchCategory = function(key)
        ns.db.category = key
        if search:GetText() ~= "" then search:SetText("") end
        ui.chosen = ns.db[CATEGORIES[Category()].last]
        if not Inst(ui.chosen) then ui.chosen = Sections()[1][2][1] end
        ui.chosenBoss = nil
        listScroll:SetVerticalScroll(0)
        bossScroll:SetVerticalScroll(0)
        itemScroll:SetVerticalScroll(0)
        UpdatePlaceholder()
        ui.Layout()
        ui.Render()
    end

    -- The ★: the wishlist; again (or picking anything in the list) goes back.
    local beforeWish
    wishButton:SetScript("OnClick", function()
        if ui.chosen == WISH then
            ui.chosen = beforeWish or ui.chosen
        else
            -- The wishlist is its own view: a search would only empty it.
            if search:GetText() ~= "" then search:SetText("") end
            beforeWish, ui.chosen = ui.chosen, WISH
        end
        ui.chosenBoss = nil
        bossScroll:SetVerticalScroll(0)
        itemScroll:SetVerticalScroll(0)
        ui.Render()
    end)

    -- Turning "All levels" on or off adds or removes rows around the
    -- selection. Keep the selected row where it was on screen.
    levelToggle.onChange = function()
        local before = ui.selected and rowY[ui.selected] and rowY[ui.selected] - listScroll:GetVerticalScroll()
        ui.Render()
        local after = ui.selected and rowY[ui.selected]
        local max = math.max(0, list:GetHeight() - listScroll:GetHeight())
        listScroll:SetVerticalScroll(math.min(max, math.max(0, (after and before) and after - before or 0)))
    end

    -- Search input, throttled so typing stays smooth.
    local pending
    local function Refilter()
        pending = nil
        if frame:IsShown() then ui.Render() end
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
        local was = ui.query
        ui.query = strtrim(self:GetText() or ""):lower()
        -- Searching shows its results in the sidebar: out of the wishlist.
        if ui.query ~= "" and ui.chosen == WISH then
            ui.chosen, ui.chosenBoss = beforeWish or ns.db[CATEGORIES[Category()].last], nil
        end
        -- Starting or clearing a search shows or hides "All levels", and
        -- the category box says "All" or its category.
        if (was == "") ~= (ui.query == "") then ui.Layout(); ui.TintSwitch() end
        search.placeholder:SetShown(self:GetText() == "")
        clear:SetShown(self:GetText() ~= "")
        UpdateSearchBorder()
        if ui.query ~= "" then WarmItemNames() end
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
    ui.Layout = function()
        local compact = ns.db.compact
        local sideW = SideWidth()
        -- The wishlist gathers every category, so no list of one category
        -- fits beside it: the sidebar goes (its category box, list and "All
        -- levels"), the bosses move to the window's left edge, and the
        -- room is shared half and half by the bosses and the loot. The window
        -- keeps its size; the ★ (or a search) brings the sidebar back.
        local inWish = ui.chosen == WISH
        ui.wideBy = inWish and (sideW + PAD / 2 - PAD) or 0
        local bossX = inWish and 0 or sideW -- flush: see BossWidth (Snap never gives 0, so 0 skips it below)
        local itemX = bossX + BossWidth() + PAD
        local px = ns.Pixel(frame)
        frame:SetSize(itemX + ItemWidth() + PAD, Height())
        -- Compact has no settings row: the sidebar and columns go to the bottom.
        local bottom = compact and PAD or ns.Snap(LINE_Y + GAP, px)
        ApplySidebar(inWish and { 0, 0, 0, 0 } or ui.style.sidebarBg, sideW, not compact and LINE_Y or nil)
        ui.switch:SetShown(not inWish)
        if inWish then ui.switch.menu:Hide() end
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
        frame.usable:SetShown(not compact and ui.myClassFile ~= nil)
        frame.usable:ClearAllPoints()
        frame.usable:SetPoint("RIGHT", frame.gear, "LEFT", -GAP, 0)
        if compact then frame.settings:Hide() end
        if frame.settings:IsShown() then frame.settings.Open() end
        -- "All levels" filters the dungeon list only: it sits at the foot of
        -- the sidebar, over the settings line, while the list shows dungeons.
        -- A search covers every level, so it hides while you search.
        local levels = not compact and not inWish and Category() == "dungeons" and ui.query == ""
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
        ui.Layout()
        ui.Render()
        TintCollapse(collapse:IsMouseOver())
    end)

    local function ApplyStyle()
        ui.style = ns.ActiveStyle()
        ui.colors = ui.style.Colors()
        ApplyChrome(ui.style)
        -- VERTICAL gradients run bottom to top.
        Gradient(dividerTop, "VERTICAL", { 1, 1, 1, ns.HAIRLINE_A }, { 1, 1, 1, 0 })
        Gradient(dividerBottom, "VERTICAL", { 1, 1, 1, 0 }, { 1, 1, 1, ns.HAIRLINE_A })
        dividerTop:SetWidth(ns.Pixel(frame))
        dividerBottom:SetWidth(ns.Pixel(frame))
        -- The breadcrumb matches the sidebar's section headers: accent, a size up.
        ns.StyleText(heading, "title", ui.style, ui.colors, ui.style.fontSize + 1)
        ns.StyleText(search, "value", ui.style, ui.colors)
        ns.StyleText(search.placeholder, "label", ui.style, ui.colors)
        ns.StyleText(emptyText.title, "value", ui.style, ui.colors)
        ns.StyleText(emptyText.hint, "label", ui.style, ui.colors, ui.style.fontSize - 1)
        ns.StyleText(noLoot, "label", ui.style, ui.colors)
        UpdatePlaceholder()
        for _, row in ipairs(checkboxes) do
            ns.StyleText(row.label, "value", ui.style, ui.colors)
            row.label:SetText(L[row.labelKey])
            row.fill:SetVertexColor(unpack(ui.colors.title))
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
        ns.StyleText(measure, "value", ui.style, ui.colors)
        for id, instance in pairs(ns.INSTANCES) do
            measure:SetText(ShortName(id, instance))
            widest = math.max(widest, measure:GetStringWidth() or 0)
        end
        for _, id in ipairs(ns.PvPOrder()) do -- Sets lists the same classes
            measure:SetText(ShortName(id, ns.Entry(id)))
            widest = math.max(widest, measure:GetStringWidth() or 0)
        end
        ns.StyleText(measure, "title", ui.style, ui.colors) -- the headers' size
        for _, title in ipairs({ L.DUNGEONS, L.RAIDS }) do
            measure:SetText(title)
            widest = math.max(widest, measure:GetStringWidth() or 0)
        end
        -- The switcher box's short name, its ▾ and insets fit too.
        ns.StyleText(measure, "value", ui.style, ui.colors)
        for _, category in ipairs(CATEGORIES) do
            measure:SetText(category.short)
            widest = math.max(widest, (measure:GetStringWidth() or 0) + 10 + 2 * ROW_INSET + GAP)
        end
        ui.compactW = ns.Snap(math.ceil(widest) + 2 * COMPACT_TEXT_X, ns.Pixel(frame))
        ui.Layout()
    end

    frame:SetScript("OnShow", function()
        ns.FadeIn(frame)
        ApplyStyle()
        for _, row in ipairs(checkboxes) do UpdateCheckbox(row) end
        ns.SetPreview(true, ui.chosen)
        pcall(itemEvents.RegisterEvent, itemEvents, "GET_ITEM_INFO_RECEIVED")
        ui.Render()
    end)
    frame:SetScript("OnHide", function()
        ns.SetPreview(false)
        itemEvents:UnregisterAllEvents()
        search:ClearFocus()
    end)

    ns.Listen("WISHLIST_CHANGED", function()
        if frame:IsShown() then ui.Render() end
    end)
    ns.Listen("STYLE_CHANGED", function()
        if frame:IsShown() then ApplyStyle(); ui.Render() end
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
        SwitchCategory = function(key) ui.SwitchCategory(key) end,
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
            if instanceID and instanceID ~= ui.chosen then ui.chosenBoss = nil end
            if bossIndex then ui.chosenBoss, ui.scrollToBoss = bossIndex, true end
            -- Opened on a dungeon (from the widget): the dungeons.
            if instanceID and ns.INSTANCES[instanceID] and Category() ~= "dungeons" then
                ns.db.category = "dungeons"
                UpdatePlaceholder()
                ui.Layout()
            end
            ui.chosen = instanceID or ui.chosen
                or ns.db[CATEGORIES[Category()].last]
            if ui.chosen ~= WISH and not Inst(ui.chosen) then
                ui.chosen = Sections()[1][2][1]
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
                ns.SetPreview(true, ui.chosen)
                ui.Render()
            else
                frame:Show()
            end
        end,
        -- The wishlist, as its ★ opens it (the ★ again goes back). From the
        -- widget's count: on the first boss of that dungeon with one of the
        -- items it counted.
        OpenWishlist = function(dataID, items)
            if search:GetText() ~= "" then search:SetText("") end
            if ui.chosen ~= WISH then beforeWish = ui.chosen end
            local at
            if dataID then
                BuildWish()
                local counted = {}
                for _, itemID in ipairs(items or {}) do counted[itemID] = true end
                for i, boss in ipairs(ui.wish and ui.wish.bosses or {}) do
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
end)

-- Build the browser the first time it's needed: every part, in .toc order.
function ns.BuildBrowser()
    if ns.Browser then return end
    local ui = {}
    for _, part in ipairs(ns.BrowserParts) do part(ui) end
end
