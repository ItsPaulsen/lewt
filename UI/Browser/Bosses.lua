-- The browser's second column: the picked entry's bosses.
local _, ns = ...
local L = ns.L

table.insert(ns.BrowserParts, function(ui)
    -- From Window.lua
    local ShortName, GAP, ROW_INSET, BOSS_W = ui.ShortName, ui.GAP, ui.ROW_INSET, ui.BOSS_W
    local ROW_H, BOSS_ROW_H, PORTRAIT, GROUP_GAP = ui.ROW_H, ui.BOSS_ROW_H, ui.PORTRAIT, ui.GROUP_GAP
    local BOSS_TEXT_X, BossWidth, BossRowHeight = ui.BOSS_TEXT_X, ui.BossWidth, ui.BossRowHeight
    local frame, heading, search = ui.frame, ui.heading, ui.search
    -- From Columns.lua
    local bossScroll, bossList, itemScroll = ui.bossScroll, ui.bossList, ui.itemScroll
    local bossFades, dividerTop, dividerBottom = ui.bossFades, ui.dividerTop, ui.dividerBottom
    -- From Settings.lua
    local emptyText = ui.emptyText
    -- From Search.lua
    local WISH, Inst, NameMatches, BossMatches = ui.WISH, ui.Inst, ui.NameMatches, ui.BossMatches
    -- From List.lua
    local AddNavStates, StyleNav, SetRowSelected = ui.AddNavStates, ui.StyleNav, ui.SetRowSelected

    -- Bosses (column 2) ---------------------------------------------------------------------

    local bossRows = {}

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
            ui.chosenBoss = self.index
            itemScroll:SetVerticalScroll(0)
            ui.Render()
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
        local instance = Inst(ui.selected)
        heading:SetText(instance and instance.name or (ui.selected == WISH and L.WISHLIST) or "")
        -- Nothing starred yet, or no search results: say so, and what to try.
        if ui.selected == WISH then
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
        ui.selectedBoss = nil
        if not instance then
            for _, row in ipairs(bossRows) do row:Hide() end
            for _, header in ipairs(bossHeaders) do header:Hide() end
            bossList:SetHeight(1)
            return
        end

        -- Searching shows only the bosses that match; a match on the
        -- instance's name shows them all.
        local wholeInstance = ui.query == "" or NameMatches(instance)
        local compact = ns.db.compact
        local nameX = compact and BOSS_TEXT_X or BOSS_TEXT_X + PORTRAIT + GAP
        local rowH = BossRowHeight()

        -- The class filter on: a kind of Reals item with nothing for your
        -- class (a warrior's Librams) isn't listed.
        local filterKinds = instance.reals and frame.usable.On()
        local shown = {}
        for index, boss in ipairs(instance.bosses) do
            if (wholeInstance or BossMatches(ui.selected, index, boss))
                and (not filterKinds or ns.AnyUsable(boss.loot, ui.myClassFile)) then
                table.insert(shown, index)
                if index == ui.chosenBoss then ui.selectedBoss = index end
            end
        end
        ui.selectedBoss = ui.selectedBoss or shown[1]

        -- The title as a breadcrumb: the dungeon (accent), a muted ›, the boss
        -- (white), so it's clear what the loot column shows.
        local current = ui.selectedBoss and instance.bosses[ui.selectedBoss]
        if current then
            -- The › as an image at the text's size, tinted the muted grey: the
            -- font's own glyph read too small beside the names.
            local size = ui.style.fontSize + 1
            local chevron = ("|T%s:%d:%d:0:0:32:32:0:32:0:32:140:140:140|t"):format(ns.CHEVRON, size, size)
            heading:SetText(instance.name .. " " .. chevron .. " |cffffffff" .. current.name .. "|r")
        end

        -- Summoned Tier 0.5 bosses (Theldren, Sothos and Jarien) and a raid's
        -- trash last, half a row apart, as the loot's groups are. In
        -- the wishlist they stay with their dungeon.
        local bosses, summons = {}, {}
        for _, index in ipairs(shown) do
            local boss = instance.bosses[index]
            local apart = (boss.summon or boss.trash) and ui.selected ~= WISH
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
            if ui.selected == WISH then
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
                ns.StyleText(header, "title", ui.style, ui.colors)
                header:SetText(group)
                header:ClearAllPoints()
                header:SetPoint("TOPLEFT", BOSS_TEXT_X, -y)
                header:SetPoint("RIGHT", -ROW_INSET, 0)
                header:Show()
                y = y + ROW_H
            end
            row.index = index
            ns.StyleText(row.name, "value", ui.style, ui.colors)
            if row.tagIsText then ns.StyleText(row.tag, "label", ui.style, ui.colors) end
            ns.StyleText(row.avatar.initial, "label", ui.style, ui.colors)
            StyleNav(row)

            row:SetSize(BossWidth(), rowH)
            row.portrait:SetShown(not compact)
            if not compact then row.avatar:Draw(boss.dataID or ui.selected, boss) end
            row.name:SetText(boss.name)
            row.name:ClearAllPoints()
            -- A summon's name sits over a muted "Tier 0.5 summon" line, the
            -- pair centred on the portrait, as an item's name over its slot.
            -- Compact rows are one line.
            local sub = (boss.summon or boss.bonus or boss.sub) and not compact
            row.sub:SetShown(sub and true or false)
            if sub then
                ns.StyleText(row.sub, "label", ui.style, ui.colors, ui.style.fontSize - 1)
                -- "Bonus boss", "Tier 0.5 summon", or its own kind ("Paladin
                -- mount quest").
                if boss.sub then
                    row.sub:SetText(boss.sub) -- a PvP set: "Rare set", "Epic set"
                elseif boss.bonus then
                    row.sub:SetText(L.BONUS_BOSS) -- Umbrinoth: hidden, not needed for a clear
                else
                    row.sub:SetText(boss.summonKind and L["SUMMON_" .. boss.summonKind:upper()] or L.SUMMON)
                end
                row.name:SetHeight(ui.style.line)
                row.sub:SetHeight(ui.style.line - 1)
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
            local wished = ui.selected ~= WISH and ns.BossMarked(ui.selected, index)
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
            SetRowSelected(row, index == ui.selectedBoss)
            if index == ui.selectedBoss then selectedY = y end
            row:Show()
            y = y + rowH
        end
        for i = #shown + 1, #bossRows do bossRows[i]:Hide() end
        for i = headerIndex + 1, #bossHeaders do bossHeaders[i]:Hide() end
        bossList:SetHeight(math.max(1, y))
        C_Timer.After(0, bossFades.Update) -- once the new height has settled

        -- Opened on a boss from the widget: make sure its row is in view.
        if ui.scrollToBoss and selectedY then
            ui.scrollToBoss = false
            if bossScroll.UpdateScrollChildRect then bossScroll:UpdateScrollChildRect() end
            local top, height = bossScroll:GetVerticalScroll(), bossScroll:GetHeight()
            if selectedY < top or selectedY + rowH > top + height then
                local max = math.max(0, y - height)
                bossScroll:SetVerticalScroll(math.min(max, selectedY))
            end
        end
    end

    -- For the parts after this one.
    ui.RenderBosses = RenderBosses
end)
