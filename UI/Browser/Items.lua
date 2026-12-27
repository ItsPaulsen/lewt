-- The browser's third column: the picked boss's loot, and the drawer of what
-- a token leads to.
local _, ns = ...
local L = ns.L

table.insert(ns.BrowserParts, function(ui)
    -- From Window.lua
    local GAP, ROW_INSET, ITEM_ROW_H, ITEM_ICON = ui.GAP, ui.ROW_INSET, ui.ITEM_ROW_H, ui.ITEM_ICON
    local GROUP_GAP, ITEM_W, FALLBACK_ICON = ui.GROUP_GAP, ui.ITEM_W, ui.FALLBACK_ICON
    local GetItemInfo, GetItemIcon, ItemWidth = ui.GetItemInfo, ui.GetItemIcon, ui.ItemWidth
    local frame = ui.frame
    -- From Columns.lua
    local itemList, UpdateThumb, itemFades = ui.itemList, ui.UpdateThumb, ui.itemFades
    -- From Settings.lua
    local AddHover, noLoot = ui.AddHover, ui.noLoot
    -- From Search.lua
    local WISH, Inst, Loot, myClass = ui.WISH, ui.Inst, ui.Loot, ui.myClass
    local LeadsToMatch, NameMatches = ui.LeadsToMatch, ui.NameMatches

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
        drawer.applyChrome(ui.style, nil, ui.style.windowBg) -- the panels' black border
        local x, y, width, used = 0, 0, 0, 0
        -- Searching for what the token leads to: the items that match stay
        -- bright, the rest fade back, as the filter's off icon does.
        local leadsTo = ui.query ~= "" and LeadsToMatch(row.itemID)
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
                    b.applyBorder(ui.style, { 0, 0, 0, 1 }, { 0, 0, 0, 0 })
                else
                    b.icon:SetTexture(GetItemIcon(entry) or FALLBACK_ICON)
                    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                    if not GetItemInfo(entry) and C_Item and C_Item.RequestLoadItemDataByID then
                        C_Item.RequestLoadItemDataByID(entry)
                    end
                    local _, _, quality = GetItemInfo(entry)
                    local qc = quality and ITEM_QUALITY_COLORS[quality]
                    b.applyBorder(ui.style, qc and { qc.r, qc.g, qc.b, quality == 1 and 0.6 or 1 } or { 0, 0, 0, 1 }, { 0, 0, 0, 0 })
                end
                local px = ns.Pixel(b)
                b.icon:ClearAllPoints()
                b.icon:SetPoint("TOPLEFT", px, -px)
                b.icon:SetPoint("BOTTOMRIGHT", -px, px)
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", DRAWER_PAD + x, -(DRAWER_PAD + y))
                local lit = not leadsTo or class or (b.itemID and ui.Matches((GetItemInfo(b.itemID)))) -- class icons are labels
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
            row.star.icon:SetVertexColor(unpack(ui.colors.title))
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

    ui.RenderItems = function()
        local instance = Inst(ui.selected)
        if instance and ui.selected ~= WISH then Prefetch(ui.selected) end -- (the wishlist's are its bosses')
        local boss = instance and ui.selectedBoss and instance.bosses[ui.selectedBoss]
        -- Another boss's loot fades in (not while typing a search: every
        -- key would flicker it).
        local lootKey = tostring(ui.selected) .. ":" .. tostring(ui.selectedBoss)
        if itemList._lootKey and itemList._lootKey ~= lootKey and ui.query == "" then ns.FadeIn(itemList) end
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
        local allLit = ui.query == "" or NameMatches(instance) or (boss and not otherClass and ui.Matches(boss.name))
        local usableOnly = frame.usable.On()
        local hiddenByClass = 0
        local function Listed(itemID)
            if ns.IsAbsent(itemID) or not (allLit or ui.ItemMatches(itemID, ui.selected)) then return false end
            if usableOnly and not ns.UsableBy(itemID, ui.myClassFile) then
                hiddenByClass = hiddenByClass + 1
                return false
            end
            return true
        end
        local groups = { {}, {}, {}, {}, {}, {}, {}, {} } -- see ns.ItemGroup
        local order = {} -- item ID -> its place in AtlasLoot's list
        for position, itemID in ipairs(boss and Loot(ui.selected, ui.selectedBoss) or {}) do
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
            for _, itemID in ipairs(Loot(ui.selected, ui.selectedBoss)) do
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
        if ui.selected == WISH then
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
                    ns.StyleText(label, "value", ui.style, ui.colors)
                    label:SetHeight(ui.style.line)
                    label:SetText(groupNames[g])
                    label:ClearAllPoints()
                    label:SetPoint("TOPLEFT", (ITEM_ROW_H - ITEM_ICON) / 2, -y)
                    label:SetPoint("RIGHT", -ROW_INSET, 0)
                    label:Show()
                    y = y + ui.style.line + LABEL_GAP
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
        local line = ui.style.line
        -- The boss these items are from: their tooltips name only the others
        -- that drop them (Core/Sources.lua).
        local here = boss and { boss.dataID or ui.selected, boss.index or ui.selectedBoss }

        for i, itemID in ipairs(loot) do
            local row = ItemRow(i)
            row:SetWidth(ItemWidth())
            row.itemID = itemID
            row.lewtSource = here
            UpdateStar(row)
            -- Item names a step larger than the slot line under them, as in AtlasLoot.
            ns.StyleText(row.name, "value", ui.style, ui.colors, ui.style.fontSize + 1)
            -- The slot line a size down, so the name leads.
            ns.StyleText(row.slot, "label", ui.style, ui.colors, ui.style.fontSize - 1)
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
            row.applyIcon(ui.style, border, { 0, 0, 0, 0 })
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
            ns.StyleText(row.name, "label", ui.style, ui.colors, ui.style.fontSize + 1)
            row.name:SetHeight(line + 1)
            row.name:SetText(title)
            ns.StyleText(row.slot, "label", ui.style, ui.colors, ui.style.fontSize - 1)
            row.slot:SetHeight(line - 1)
            row.slot:SetText(why)
            -- Placed as an item's icon is: a row never used for an item
            -- (the one after a boss's last) has it unplaced, so blank.
            local px = ns.Pixel(row.iconFrame)
            row.icon:ClearAllPoints()
            row.icon:SetPoint("TOPLEFT", px, -px)
            row.icon:SetPoint("BOTTOMRIGHT", -px, px)
            row.icon:SetTexture(FALLBACK_ICON)
            row.applyIcon(ui.style, { 0, 0, 0, 1 }, { 0, 0, 0, 0 })
            row:EnableMouse(false)
            row:SetAlpha(1)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -top)
            row:Show()
        end
        local pending = ui.selected ~= WISH and ns.LootPending(ui.selected, instance, boss)
        if boss and #loot == 0 and pending then
            NoteRow(1, 0, L.LOOT_PENDING, L.LOOT_PENDING_WHY)
        elseif boss and #loot > 0 and ui.query == "" and ui.selected ~= WISH and boss.lootPartial then
            -- Some loot known, maybe more to come (a new raid boss): the same row after
            -- the items, a group's space apart.
            y = y + GROUP_GAP
            NoteRow(#loot + 1, y, L.LOOT_MORE, L.LOOT_MORE_WHY)
            y = y + ITEM_ROW_H
        end
        -- Everything hidden by the class toggle: say so, not "No loot listed".
        noLoot:SetText(hiddenByClass > 0 and L.NOTHING_USABLE:format(L.CLASS_PLURAL:format(ui.myClassName or "")) or L.NO_LOOT)
        noLoot:SetShown(boss ~= nil and #loot == 0 and not pending)
        itemList:SetHeight(math.max(1, y))
        C_Timer.After(0, function() UpdateThumb(); itemFades.Update() end) -- once the new height has settled
        RefreshDrawer()
    end
end)
