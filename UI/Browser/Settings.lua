-- The browser's small parts: a row's hover, the checkboxes, the settings (⚙)
-- and the class toggle, and the notes for an empty list.
local addonName, ns = ...
local L = ns.L

table.insert(ns.BrowserParts, function(ui)
    -- From Window.lua
    local PAD, GAP, CONTROL_H, ROW_INSET, ROW_H = ui.PAD, ui.GAP, ui.CONTROL_H, ui.ROW_INSET, ui.ROW_H
    local ITEM_ROW_H, ITEM_ICON, SIDE_INNER_W = ui.ITEM_ROW_H, ui.ITEM_ICON, ui.SIDE_INNER_W
    local SEARCH_BG, BORDER_REST, BORDER_HOVER = ui.SEARCH_BG, ui.BORDER_REST, ui.BORDER_HOVER
    local frame = ui.frame
    -- From Columns.lua
    local itemList = ui.itemList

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
            Show = function() apply(ui.style, CLEAR, HOVER_BG); surface:Show() end,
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
            local r, g, b = unpack(ui.colors.title)
            border = { r, g, b, row.hovered and 0.6 or 0.4 }
        else
            border = row.hovered and BORDER_HOVER or BORDER_REST
        end
        row.applyBox(ui.style, border, BOX_BG) -- the fill stays; only the border responds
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
            gear.icon:SetVertexColor(unpack((open or hover) and ui.colors.value or ui.colors.label))
            applyGear(ui.style, (open and ui.colors.title) or (hover and BORDER_HOVER) or BORDER_REST, SEARCH_BG)
        end
        -- The panel, laid out and shown: its rows the settings that apply.
        function settings.Open()
            applySettings(ui.style, ui.colors.title, { 0.035, 0.035, 0.035, 1 })
            ns.StyleText(settings.title, "value", ui.style, ui.colors)
            settings.title:SetText(L.SETTINGS)
            ns.StyleText(settings.version, "label", ui.style, ui.colors, ui.style.fontSize - 1)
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
            local tc = ui.myClassFile and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[ui.myClassFile]
            if tc then
                local inset = 0.02 -- inside the icon's own ring
                usable.icon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
                usable.icon:SetTexCoord(tc[1] + inset, tc[2] - inset, tc[3] + inset, tc[4] - inset)
            end
            local on, hover = usable.On(), usable:IsMouseOver()
            usable.icon:SetDesaturated(not on)
            usable.icon:SetAlpha(on and 1 or hover and 0.9 or 0.55)
            applyBox(ui.style, (on and ui.colors.title) or (hover and BORDER_HOVER) or BORDER_REST, SEARCH_BG)
        end
        usable:SetScript("OnEnter", function(self)
            usable.Tint()
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            local plural = L.CLASS_PLURAL:format(ui.myClassName or "")
            ns.TooltipTitle((usable.On() and L.FILTERED_FOR or L.FILTER_FOR):format(plural))
            local hides = ns.FilterHides(ui.myClassFile)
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

    -- For the parts after this one.
    ui.AddHover, ui.UpdateCheckbox, ui.checkboxes = AddHover, UpdateCheckbox, checkboxes
    ui.levelToggle, ui.settingsLine, ui.emptyText = levelToggle, settingsLine, emptyText
    ui.noLoot = noLoot
end)
