-- The loot browser: every dungeon and raid, its bosses and their loot, with
-- one search across all of it. Nothing here runs until it's first opened:
-- Build() creates the frames then, so the browser costs nothing before that.
--
--   ┌──────────────────────────────────────────────────────────────┐
--   │ [Find an item or boss     ]  Deadmines         Level 17–26 × │
--   │ Dungeons                     ┌──┐ Rhahk'Zor                  │
--   │ ▌Deadmines           17–26   └──┘ [■][■][■][■]              │
--   │  Wailing Caverns     17–24   ┌──┐ Sneed                      │
--   │ Raids                        └──┘ [■][■][■]                  │
--   │  Molten Core         60–60                                   │
--   │ [✓] Show widget                                              │
--   └──────────────────────────────────────────────────────────────┘
--
-- Left: instances by type and level. Right: the selected instance's bosses,
-- each a portrait with its loot as item icons. Hover an icon for the item,
-- shift-click to link it, ctrl-click to try it on.
--
-- While the browser is open the widget shows too (a sample run when not in
-- an instance) and can be dragged into place.
local _, ns = ...
local L = ns.L

local function Build()

    local W, H = 640, 460
    local PAD = 8          -- outer inset, same as the widget
    local GAP = 6          -- between related elements
    local LIST_W = 200     -- instance list width
    local CONTROL_H = 22   -- search box and header row height
    local ROW_H = 20       -- instance list row
    local ROW_INSET = 8    -- text inset inside a list row
    local PORTRAIT = 32
    local ITEM = 24
    local ITEM_GAP = 4
    local BOSS_GAP = 12    -- between boss blocks
    local WHEEL_STEP = 48

    local FALLBACK_ICON = "Interface\\Icons\\INV_Misc_QuestionMark" -- an item icon the game hasn't sent yet
    local GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local GetItemIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
    local GetItemName = C_Item and C_Item.GetItemNameByID

    local style, colors -- the active Lewt style, refreshed on show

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

    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relativePoint, x, y = self:GetPoint()
        ns.db.browserPoint = { point, relativePoint, x, y }
    end)

    local CONTENT_X = PAD + LIST_W + PAD
    local BODY_TOP = PAD + CONTROL_H + GAP

    -- Close: a drawn ×, muted until hovered.
    local close = CreateFrame("Button", nil, frame)
    close:SetSize(CONTROL_H, CONTROL_H)
    close:SetPoint("TOPRIGHT", -PAD, -PAD)
    close.lines = {}
    for _, angle in ipairs({ 45, -45 }) do
        local line = close:CreateTexture(nil, "ARTWORK")
        line:SetSize(12, 1.5)
        line:SetPoint("CENTER")
        line:SetRotation(math.rad(angle))
        table.insert(close.lines, line)
    end
    local function TintClose(hover)
        local c = hover and colors.value or colors.label
        for _, line in ipairs(close.lines) do line:SetColorTexture(unpack(c)) end
    end
    close:SetScript("OnEnter", function() TintClose(true) end)
    close:SetScript("OnLeave", function() TintClose(false) end)
    close:SetScript("OnClick", function() frame:Hide() end)

    -- Header (right column): instance name, and its level range by the close.
    local heading = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    heading:SetPoint("TOPLEFT", CONTENT_X, -PAD)
    heading:SetHeight(CONTROL_H)
    heading:SetJustifyH("LEFT")
    heading:SetWordWrap(false)
    local levels = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    levels:SetPoint("RIGHT", close, "LEFT", -GAP, 0)
    levels:SetHeight(CONTROL_H)
    levels:SetJustifyH("RIGHT")
    heading:SetPoint("RIGHT", levels, "LEFT", -GAP, 0)

    -- Search -----------------------------------------------------------------------

    local search = CreateFrame("EditBox", nil, frame)
    search:SetSize(LIST_W, CONTROL_H)
    search:SetPoint("TOPLEFT", PAD, -PAD)
    search:SetAutoFocus(false)
    search:SetTextInsets(ROW_INSET, ROW_INSET, 0, 0)
    search.bg = search:CreateTexture(nil, "BACKGROUND")
    search.bg:SetAllPoints()
    search.border = ns.CreatePixelBorder(search, "BORDER")
    search.placeholder = search:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    search.placeholder:SetPoint("LEFT", ROW_INSET, 0)
    search:SetScript("OnEscapePressed", function(self)
        if self:GetText() ~= "" then self:SetText("") else self:ClearFocus() end
    end)
    search:SetScript("OnEnterPressed", search.ClearFocus)
    search:SetScript("OnEditFocusGained", function(self) self.border:SetColor(unpack(colors.title)) end)
    search:SetScript("OnEditFocusLost", function(self) self.border:SetColor(0, 0, 0, 1) end)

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

    -- Two checkbox rows sit at the bottom of the list column; the list stops
    -- above them.
    local listScroll, list = CreateScrollArea(PAD, LIST_W, PAD + 2 * CONTROL_H + GAP)
    local CONTENT_W = W - CONTENT_X - PAD
    local contentScroll, content = CreateScrollArea(CONTENT_X, CONTENT_W, PAD)

    -- A checkbox row the width of the list, its box lined up with the list's
    -- text inset. get() reads the setting; clicking flips it and calls
    -- row.onChange (set later, where the renderers exist).
    local BOX = 12
    local checkboxes = {}
    local function Checkbox(bottom, labelKey, get, set)
        local row = CreateFrame("Button", nil, frame)
        row:SetSize(LIST_W, CONTROL_H)
        row:SetPoint("BOTTOMLEFT", PAD, bottom)
        row.hover = row:CreateTexture(nil, "BACKGROUND")
        row.hover:SetAllPoints()
        row.hover:SetColorTexture(1, 1, 1, 0.04)
        row.hover:Hide()
        row.box = CreateFrame("Frame", nil, row)
        row.box:SetSize(BOX, BOX)
        row.box:SetPoint("LEFT", ROW_INSET, 0)
        row.boxBg = row.box:CreateTexture(nil, "BACKGROUND")
        row.boxBg:SetAllPoints()
        row.boxBorder = ns.CreatePixelBorder(row.box, "BORDER")
        row.fill = row.box:CreateTexture(nil, "ARTWORK")
        row.fill:SetPoint("TOPLEFT", 3, -3)
        row.fill:SetPoint("BOTTOMRIGHT", -3, 3)
        row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.label:SetPoint("LEFT", row.box, "RIGHT", GAP, 0)
        row.labelKey, row.get = labelKey, get
        row:SetScript("OnEnter", function(self) self.hover:Show() end)
        row:SetScript("OnLeave", function(self) self.hover:Hide() end)
        row:SetScript("OnClick", function(self)
            set(not get())
            self.fill:SetShown(get())
            if self.onChange then self.onChange() end
        end)
        table.insert(checkboxes, row)
        return row
    end

    -- "All levels": off by default, so the list shows instances near your level.
    local levelToggle = Checkbox(PAD + CONTROL_H, "ALL_LEVELS",
        function() return ns.db.allLevels == true end,
        function(on) ns.db.allLevels = on end)
    -- "Show widget": the widget's on/off switch.
    local widgetToggle = Checkbox(PAD, "SHOW_WIDGET",
        function() return ns.db.shown end,
        function(on) ns.db.shown = on end)
    widgetToggle.onChange = function() ns.Fire("SETTINGS_CHANGED") end

    local emptyText = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    emptyText:SetPoint("TOPLEFT")
    emptyText:SetText(L.NO_RESULTS)

    -- Data -----------------------------------------------------------------------------

    local sections -- { { title, { instanceIDs } } }, dungeons then raids, by level
    local function Sections()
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
        table.sort(dungeons, ByLevel)
        table.sort(raids, ByLevel)
        sections = { { L.DUNGEONS, dungeons }, { L.RAIDS, raids } }
        return sections
    end

    local function Loot(instanceID, index)
        return ns.LOOT[instanceID] and ns.LOOT[instanceID][index] or {}
    end

    local function LevelText(instance)
        local level = instance.level
        if not level then return "" end
        return ("%d–%d"):format(level[2] or level[1], level[3] or level[2] or level[1])
    end

    local chosen   -- the instance the player picked
    local selected -- the one shown: chosen, or the first match while searching
    local focus    -- a boss index to highlight (opened from the widget), or nil
    local scrollToFocus -- scroll that boss to the top on the next render

    -- Search ---------------------------------------------------------------------------
    -- Boss and instance names match at once. Item names match once the game has
    -- the item's data; the first search asks for all of it, a batch per frame, and
    -- the results fill in as it arrives.

    local query = ""
    local warmed = false

    local function Matches(text)
        return text and text:lower():find(query, 1, true) ~= nil
    end

    local function ItemMatches(itemID)
        return Matches(GetItemName and GetItemName(itemID))
    end

    local function BossMatches(instanceID, index, boss)
        if Matches(boss.name) then return true end
        for _, itemID in ipairs(Loot(instanceID, index)) do
            if ItemMatches(itemID) then return true end
        end
        return false
    end

    -- Near your level: the instance's recommended range comes within
    -- LEVEL_RANGE of your level. At 60 that starts at Maraudon (55).
    local LEVEL_RANGE = 5
    local function NearLevel(instance)
        local level = UnitLevel("player")
        local range = instance.level
        if not range or type(level) ~= "number" or level <= 0 then return true end
        local low, high = range[2] or range[1], range[3] or range[2] or range[1]
        return high >= level - LEVEL_RANGE and low <= level + LEVEL_RANGE
    end

    local function InstanceMatches(id)
        local instance = ns.INSTANCES[id]
        if query == "" then
            -- Without a search, the list keeps to your level unless "All
            -- levels" is on. The instance you're in, and the one you picked,
            -- always show, so the selection never jumps.
            local run = ns.CurrentRun()
            return ns.db.allLevels or NearLevel(instance) or id == chosen
                or (run and run.instanceID == id)
        end
        if Matches(instance.name) then return true end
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
                    if not GetItemName(itemID) then table.insert(ids, itemID) end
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
    local Render -- defined below

    local function StyleListRow(row)
        ns.StyleText(row.name, "value", style, colors)
        ns.StyleText(row.level, "label", style, colors)
        row.bar:SetColorTexture(unpack(colors.title))
    end

    local function ListRow(i)
        local row = rows[i]
        if row then return row end
        row = CreateFrame("Button", nil, list)
        row:SetSize(LIST_W, ROW_H)
        row.hover = row:CreateTexture(nil, "BACKGROUND")
        row.hover:SetAllPoints()
        row.hover:SetColorTexture(1, 1, 1, 0.04)
        row.hover:Hide()
        row.selectedBg = row:CreateTexture(nil, "BACKGROUND", nil, 1)
        row.selectedBg:SetAllPoints()
        row.selectedBg:SetColorTexture(1, 1, 1, 0.08)
        row.bar = row:CreateTexture(nil, "ARTWORK")
        row.bar:SetPoint("TOPLEFT")
        row.bar:SetPoint("BOTTOMLEFT")
        row.bar:SetWidth(2)
        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.name:SetPoint("LEFT", ROW_INSET, 0)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)
        row.level = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.level:SetPoint("RIGHT", -ROW_INSET, 0)
        row.level:SetJustifyH("RIGHT")
        row.name:SetPoint("RIGHT", row.level, "LEFT", -GAP, 0)
        row:SetScript("OnEnter", function(self) self.hover:Show() end)
        row:SetScript("OnLeave", function(self) self.hover:Hide() end)
        row:SetScript("OnClick", function(self)
            chosen = self.instanceID
            ns.db.browserInstance = chosen
            focus = nil
            contentScroll:SetVerticalScroll(0)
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

    local rowY = {} -- instance ID -> its row's offset in the list, from the last render

    local function RenderList()
        wipe(rowY)
        local y, rowIndex, headerIndex = 0, 0, 0
        local firstMatch
        for _, section in ipairs(Sections()) do
            local shown = {}
            for _, id in ipairs(section[2]) do
                if InstanceMatches(id) then table.insert(shown, id) end
            end
            if #shown > 0 then
                headerIndex = headerIndex + 1
                local header = Header(headerIndex)
                ns.StyleText(header, "label", style, colors)
                header:SetText(section[1])
                header:ClearAllPoints()
                header:SetPoint("TOPLEFT", ROW_INSET, -y)
                header:Show()
                y = y + ROW_H
                for _, id in ipairs(shown) do
                    firstMatch = firstMatch or id
                    rowIndex = rowIndex + 1
                    local row = ListRow(rowIndex)
                    StyleListRow(row)
                    row.instanceID = id
                    row.name:SetText(ns.INSTANCES[id].name)
                    row.level:SetText(LevelText(ns.INSTANCES[id]))
                    row:ClearAllPoints()
                    row:SetPoint("TOPLEFT", 0, -y)
                    row:Show()
                    rowY[id] = y
                    y = y + ROW_H
                end
                y = y + GAP
            end
        end
        for i = rowIndex + 1, #rows do rows[i]:Hide() end
        for i = headerIndex + 1, #headers do headers[i]:Hide() end
        list:SetHeight(math.max(1, y))

        -- Show the picked instance, or the first match while a search hides it.
        if chosen and InstanceMatches(chosen) then selected = chosen else selected = firstMatch end
        for i = 1, rowIndex do
            local isSelected = rows[i].instanceID == selected
            rows[i].selectedBg:SetShown(isSelected)
            rows[i].bar:SetShown(isSelected)
        end
    end

    -- Boss blocks --------------------------------------------------------------------------

    local blocks = {}

    local function Item_OnEnter(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetItemByID(self.itemID)
        GameTooltip:Show()
    end

    local function Item_OnClick(self)
        local link = select(2, GetItemInfo(self.itemID))
        if link then HandleModifiedItemClick(link) end
    end

    local function ItemButton(block, i)
        local button = block.items[i]
        if button then return button end
        button = CreateFrame("Button", nil, block)
        button:SetSize(ITEM, ITEM)
        button.icon = button:CreateTexture(nil, "ARTWORK")
        button.icon:SetAllPoints()
        button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        button.border = ns.CreatePixelBorder(button, "OVERLAY")
        button:SetScript("OnEnter", Item_OnEnter)
        button:SetScript("OnLeave", function() GameTooltip:Hide() end)
        button:SetScript("OnClick", Item_OnClick)
        block.items[i] = button
        return button
    end

    local function Block(i)
        local block = blocks[i]
        if block then return block end
        block = CreateFrame("Frame", nil, content)
        block:SetWidth(CONTENT_W)
        block.portrait = block:CreateTexture(nil, "ARTWORK")
        block.portrait:SetSize(PORTRAIT, PORTRAIT)
        block.portrait:SetPoint("TOPLEFT")
        local holder = CreateFrame("Frame", nil, block)
        holder:SetAllPoints(block.portrait)
        block.edge = ns.CreatePixelBorder(holder, "OVERLAY")
        -- The boss's first letter, on a plain tile, when there's no portrait yet.
        block.initial = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        block.initial:SetPoint("CENTER")
        block.name = block:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        block.name:SetPoint("TOPLEFT", PORTRAIT + GAP, 0)
        block.name:SetJustifyH("LEFT")
        block.name:SetWordWrap(false)
        block.tag = block:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall") -- "Rare", muted, after the name
        block.tag:SetPoint("LEFT", block.name, "RIGHT", GAP, 0)
        block.tag:SetText(L.RARE)
        block.empty = block:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        block.items = {}
        -- The boss opened from the widget: a soft tile behind its block,
        -- reaching a little past it so the portrait doesn't touch its edge.
        block.highlight = block:CreateTexture(nil, "BACKGROUND")
        block.highlight:SetPoint("TOPLEFT", -4, 4)
        block.highlight:SetPoint("BOTTOMRIGHT", 4, -4)
        block.highlight:SetColorTexture(1, 1, 1, 0.06)
        blocks[i] = block
        return block
    end

    local function RenderContent()
        local instance = selected and ns.INSTANCES[selected]
        heading:SetText(instance and instance.name or "")
        levels:SetText(instance and instance.level and L.LEVELS:format(instance.level[2] or instance.level[1], instance.level[3] or instance.level[2]) or "")
        emptyText:SetShown(not instance)
        if not instance then
            for _, block in ipairs(blocks) do block:Hide() end
            return
        end

        local itemsWidth = CONTENT_W - PORTRAIT - GAP
        local perRow = math.max(1, math.floor((itemsWidth + ITEM_GAP) / (ITEM + ITEM_GAP)))
        local line = style.line
        local y, count = 0, 0
        -- Searching shows only the bosses that match. A match on the instance
        -- name shows them all; a match on an item shows its boss's whole loot
        -- row, the other items dimmed.
        local wholeInstance = query == "" or Matches(instance.name)
        local focusY

        for index, boss in ipairs(instance.bosses) do
            local bossName = wholeInstance or Matches(boss.name)
            if bossName or BossMatches(selected, index, boss) then
                count = count + 1
                local block = Block(count)
                local loot = Loot(selected, index)

                ns.StyleText(block.name, "value", style, colors)
                ns.StyleText(block.empty, "label", style, colors)
                ns.StyleText(block.tag, "label", style, colors)
                block.name:SetText(boss.name)
                block.name:SetHeight(line)
                block.tag:SetShown(boss.rare == true)

                ns.StyleText(block.initial, "label", style, colors)
                ns.DrawPortrait(block.portrait, block.initial, selected, boss)
                block.edge:SetColor(0, 0, 0, 1)

                for i, itemID in ipairs(loot) do
                    local button = ItemButton(block, i)
                    local row, col = math.floor((i - 1) / perRow), (i - 1) % perRow
                    button:ClearAllPoints()
                    button:SetPoint("TOPLEFT", PORTRAIT + GAP + col * (ITEM + ITEM_GAP), -(line + GAP + row * (ITEM + ITEM_GAP)))
                    button.itemID = itemID
                    button.icon:SetTexture(GetItemIcon(itemID) or FALLBACK_ICON)
                    local quality = C_Item.GetItemQualityByID and C_Item.GetItemQualityByID(itemID)
                    local qc = quality and quality >= 2 and ITEM_QUALITY_COLORS[quality]
                    if qc then button.border:SetColor(qc.r, qc.g, qc.b, 1) else button.border:SetColor(0, 0, 0, 1) end
                    button:SetAlpha((bossName or ItemMatches(itemID)) and 1 or 0.3)
                    button:Show()
                end
                for i = #loot + 1, #block.items do block.items[i]:Hide() end

                block.empty:SetShown(#loot == 0)
                block.empty:ClearAllPoints()
                block.empty:SetPoint("TOPLEFT", PORTRAIT + GAP, -(line + GAP))
                block.empty:SetText(L.NO_LOOT)

                local itemRows = math.ceil(#loot / perRow)
                local itemsHeight = #loot > 0 and (itemRows * ITEM + (itemRows - 1) * ITEM_GAP) or line
                local height = math.max(PORTRAIT, line + GAP + itemsHeight)
                block:SetHeight(height)
                block:ClearAllPoints()
                block:SetPoint("TOPLEFT", 0, -y)
                block.highlight:SetShown(index == focus)
                if index == focus then focusY = y end
                block:Show()
                y = y + height + BOSS_GAP
            end
        end
        for i = count + 1, #blocks do blocks[i]:Hide() end
        content:SetHeight(math.max(1, y - BOSS_GAP))

        -- Opened on a boss: bring it to the top, its highlight just in view.
        if scrollToFocus and focusY then
            scrollToFocus = false
            if contentScroll.UpdateScrollChildRect then contentScroll:UpdateScrollChildRect() end
            local max = math.max(0, content:GetHeight() - contentScroll:GetHeight())
            contentScroll:SetVerticalScroll(math.min(max, math.max(0, focusY - 4)))
        end
    end

    Render = function()
        RenderList()
        RenderContent()
    end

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
    local function ScheduleRefilter(delay)
        if not pending then
            pending = true
            C_Timer.After(delay or 0.15, Refilter)
        end
    end

    search:SetScript("OnTextChanged", function(self)
        query = strtrim(self:GetText() or ""):lower()
        search.placeholder:SetShown(self:GetText() == "")
        if query ~= "" then WarmItemNames() end
        listScroll:SetVerticalScroll(0)
        contentScroll:SetVerticalScroll(0)
        if query ~= "" then focus = nil end
        ScheduleRefilter()
    end)

    -- Item data arriving: icons, quality borders and search results fill in.
    local itemEvents = CreateFrame("Frame")
    itemEvents:SetScript("OnEvent", function() ScheduleRefilter(0.3) end)

    -- Style and showing -------------------------------------------------------------------------

    local function ApplyStyle()
        style = ns.ActiveStyle()
        colors = style.Colors()
        ApplyChrome(style)
        ns.StyleText(heading, "title", style, colors)
        ns.StyleText(levels, "label", style, colors)
        ns.StyleText(search, "value", style, colors)
        ns.StyleText(search.placeholder, "label", style, colors)
        ns.StyleText(emptyText, "label", style, colors)
        search.placeholder:SetText(L.SEARCH)
        for _, row in ipairs(checkboxes) do
            ns.StyleText(row.label, "value", style, colors)
            row.label:SetText(L[row.labelKey])
            row.boxBg:SetColorTexture(1, 1, 1, 0.04)
            row.boxBorder:SetColor(0, 0, 0, 1)
            row.fill:SetColorTexture(unpack(colors.title))
        end
        search.bg:SetColorTexture(1, 1, 1, 0.04)
        search.border:SetColor(0, 0, 0, 1)
        TintClose(false)
    end

    frame:SetScript("OnShow", function()
        ApplyStyle()
        for _, row in ipairs(checkboxes) do row.fill:SetShown(row.get()) end
        ns.SetPreview(true, chosen)
        pcall(itemEvents.RegisterEvent, itemEvents, "GET_ITEM_INFO_RECEIVED")
        Render()
    end)
    frame:SetScript("OnHide", function()
        ns.SetPreview(false)
        itemEvents:UnregisterAllEvents()
        search:ClearFocus()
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
        -- Fill the search box (used by the tests).
        Search = function(text)
            search:SetText(text or "")
        end,
        -- Show the browser on an instance (or the last one viewed), or hide it.
        -- With a boss index, that boss is scrolled to and highlighted.
        Toggle = function(instanceID, bossIndex)
            if frame:IsShown() and not instanceID then
                frame:Hide()
                return
            end
            if bossIndex and search:GetText() ~= "" then search:SetText("") end -- a search could hide it
            focus, scrollToFocus = bossIndex, bossIndex ~= nil
            chosen = instanceID or chosen or ns.db.browserInstance
            if not (chosen and ns.INSTANCES[chosen]) then
                chosen = Sections()[1][2][1]
            end
            local point = ns.db.browserPoint
            frame:ClearAllPoints()
            if point then
                frame:SetPoint(point[1], UIParent, point[2], point[3], point[4])
            else
                frame:SetPoint("CENTER")
            end
            if frame:IsShown() then
                ns.SetPreview(true, chosen)
                Render()
            else
                frame:Show()
            end
        end,
    }
end

-- Build the browser the first time it's needed.
function ns.BuildBrowser()
    if not ns.Browser then Build() end
end
