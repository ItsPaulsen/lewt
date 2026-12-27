-- The browser's first column: the category box and its menu, and the list
-- of dungeons, classes or prices.
local _, ns = ...
local L = ns.L

table.insert(ns.BrowserParts, function(ui)
    -- From Window.lua
    local ShortName, PAD, GAP, CONTROL_H = ui.ShortName, ui.PAD, ui.GAP, ui.CONTROL_H
    local ROW_INSET, ROW_H, SIDEBAR_W = ui.ROW_INSET, ui.ROW_H, ui.SIDEBAR_W
    local SIDE_TEXT_X, SEARCH_BG, BORDER_REST = ui.SIDE_TEXT_X, ui.SEARCH_BG, ui.BORDER_REST
    local BORDER_HOVER, COMPACT_TEXT_X, SideWidth = ui.BORDER_HOVER, ui.COMPACT_TEXT_X, ui.SideWidth
    local frame = ui.frame
    -- From Columns.lua
    local list, bossScroll, itemScroll = ui.list, ui.bossScroll, ui.itemScroll
    local UpdateListFades = ui.UpdateListFades
    -- From Search.lua
    local CATEGORIES, Category, CategoryOfID = ui.CATEGORIES, ui.Category, ui.CategoryOfID
    local Sections, WISH, BuildWish, Inst = ui.Sections, ui.WISH, ui.BuildWish, ui.Inst
    local InstanceMatches = ui.InstanceMatches

    -- Instance list ----------------------------------------------------------------------

    local rows, headers = {}, {}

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
        local r, g, b = unpack(ui.colors.title)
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
        ns.StyleText(row.name, "value", ui.style, ui.colors)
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
            ui.chosen = self.instanceID
            -- A search result from another category: that category, from now on.
            if CategoryOfID(ui.chosen) ~= Category() then
                ns.db.category = CategoryOfID(ui.chosen)
                ui.Layout()
            end
            ns.db[CATEGORIES[Category()].last] = ui.chosen
            ui.chosenBoss = nil
            bossScroll:SetVerticalScroll(0)
            itemScroll:SetVerticalScroll(0)
            ns.SetPreview(true, ui.chosen) -- the sample widget shows this instance
            ui.Render()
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
    -- (ui.SwitchCategory is in Main.lua.)
    do
    ui.switch = CreateFrame("Button", nil, frame) -- the sidebar's top row, level with the breadcrumb
    ui.switch:SetHeight(CONTROL_H)
    ui.switch.text = ui.switch:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ui.switch.text:SetPoint("LEFT", ROW_INSET, 0)
    ui.switch.chevron = ui.switch:CreateTexture(nil, "ARTWORK")
    ui.switch.chevron:SetSize(10, 10)
    ui.switch.chevron:SetPoint("RIGHT", -ROW_INSET, 0)
    ui.switch.chevron:SetTexture(ns.CHEVRON_DOWN)
    local applySwitch = ns.CreateChrome(ui.switch, nil, 3)
    local menu = CreateFrame("Frame", nil, frame)
    ui.switch.menu = menu -- (Layout closes it)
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
    ui.TintSwitch = function()
        local hover = ui.switch:IsMouseOver()
        local border = (menu:IsShown() and ui.colors.title) or (hover and BORDER_HOVER) or BORDER_REST
        applySwitch(ui.style, border, SEARCH_BG)
        ui.switch.chevron:SetVertexColor(unpack((hover or menu:IsShown()) and ui.colors.value or ui.colors.label))
        ns.StyleText(ui.switch.text, "value", ui.style, ui.colors)
        -- Searching covers every category: "All" (picking one ends the search).
        local category = CategoryOf(Category())
        if ui.query ~= "" then
            ui.switch.text:SetText(L.CAT_ALL)
        else
            ui.switch.text:SetText(ns.db.compact and category.short or category.name)
        end
    end
    local function ShowMenu()
        applyMenu(ui.style, ui.colors.title, MENU_BG) -- the open box's accent border
        ns.StyleText(menu.title.text, "value", ui.style, ui.colors)
        local current = CategoryOf(Category())
        local all = ui.query ~= "" -- searching: "All" over every category
        menu.title.text:SetText(all and L.CAT_ALL or (ns.db.compact and current.short or current.name))
        menu.title.chevron:SetVertexColor(unpack(ui.colors.value))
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
                row:SetScript("OnEnter", function(self) self.text:SetTextColor(unpack(ui.colors.value)) end)
                row:SetScript("OnLeave", function(self) self.text:SetTextColor(unpack(ui.colors.label)) end)
                row:SetScript("OnClick", function(self)
                    menu:Hide()
                    ui.SwitchCategory(self.key)
                end)
                menuRows[i] = row
            end
            row.key = category.key
            ns.StyleText(row.text, "label", ui.style, ui.colors)
            row.text:SetText(ns.db.compact and category.short or category.name)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -(CONTROL_H / 2 + ROW_H / 2 + (i - 1) * ROW_H))
            row:SetPoint("RIGHT")
            row:Show()
        end
        for i = #others + 1, #menuRows do menuRows[i]:Hide() end
        -- Over the box, as wide, grown down.
        menu:SetSize(ui.switch:GetWidth(), CONTROL_H / 2 + ROW_H / 2 + #others * ROW_H + (CONTROL_H - ROW_H) / 2)
        menu:ClearAllPoints()
        menu:SetPoint("TOPLEFT", ui.switch, "TOPLEFT")
        menu:Show()
        ns.FadeIn(menu)
        ui.TintSwitch()
    end
    ui.switch:SetScript("OnClick", function()
        if menu:IsShown() then menu:Hide() else ShowMenu() end
        ui.TintSwitch()
    end)
    ui.switch:SetScript("OnEnter", ui.TintSwitch)
    ui.switch:SetScript("OnLeave", ui.TintSwitch)
    -- A click anywhere else closes the menu.
    menu:SetScript("OnShow", function(self) pcall(self.RegisterEvent, self, "GLOBAL_MOUSE_DOWN") end)
    menu:SetScript("OnHide", function(self) self:UnregisterAllEvents() ui.TintSwitch() end)
    menu:SetScript("OnEvent", function(self)
        if not self:IsMouseOver() and not ui.switch:IsMouseOver() then self:Hide() end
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
        ui.switch:ClearAllPoints()
        ui.switch:SetPoint("TOPLEFT", boxX, -PAD)
        ui.switch:SetWidth(SideWidth() - 2 * boxX)
        ui.TintSwitch()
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
                ns.StyleText(header, "title", ui.style, ui.colors)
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
        if ui.chosen == WISH then
            ui.selected = WISH
        elseif ui.chosen and listed[ui.chosen] then
            ui.selected = ui.chosen
        else
            ui.selected = firstMatch
        end
        for i = 1, rowIndex do
            SetRowSelected(rows[i], rows[i].instanceID == ui.selected)
        end
    end

    -- For the parts after this one.
    ui.AddNavStates, ui.StyleNav, ui.SetRowSelected = AddNavStates, StyleNav, SetRowSelected
    ui.rowY, ui.RenderList = rowY, RenderList
end)
