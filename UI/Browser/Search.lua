-- What the browser shows: the categories and their sections, the wishlist,
-- and what matches the search and the class filter.
local _, ns = ...
local L = ns.L

table.insert(ns.BrowserParts, function(ui)
    -- From Window.lua
    local GetItemInfo, frame = ui.GetItemInfo, ui.frame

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
    ui.query = "" -- the search, lower case (filled in below)
    local function Sections()
        -- Searching: every category's matches, each under its header.
        if ui.query ~= "" then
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
        ui.wish = #bosses > 0 and { name = L.WISHLIST, bosses = bosses } or nil
    end
    local function Inst(id)
        if id == WISH then return ui.wish end
        return ns.Entry(id)
    end

    local function Loot(instanceID, index)
        if instanceID == WISH then
            local boss = ui.wish and ui.wish.bosses[index]
            local items = {}
            for _, itemID in ipairs(boss and boss.items or {}) do
                if ns.IsStarred(itemID) then table.insert(items, itemID) end -- a token for a starred piece too
            end
            return items
        end
        return ns.GetLoot(instanceID, index) or {}
    end

    -- ui.chosen: the instance the player picked
    -- ui.selected: the one shown: chosen, or the first match while searching
    -- ui.chosenBoss: the boss index the player picked (or the widget opened on)
    -- ui.selectedBoss: the one shown: chosenBoss, or the first visible boss
    -- ui.scrollToBoss: bring the selected boss into view on the next render

    -- Search ---------------------------------------------------------------------------
    -- Boss and instance names match at once. Item names match once the game has
    -- the item's data; the first search asks for all of it, a batch per frame, and
    -- the results fill in as it arrives.

    local warmed = false

    -- Every word of the search somewhere in the text, in any order
    -- ("two-handed sword", "sword 2h").
    do
        local words, wordsOf = {}, nil
        ui.Matches = function(text)
            if not text then return false end
            if wordsOf ~= ui.query then
                wordsOf, words = ui.query, {}
                for word in ui.query:gmatch("%S+") do table.insert(words, word) end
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
            if type(entry) == "number" and entry ~= 0 and entry ~= itemID and ui.Matches((GetItemInfo(entry))) then
                return true
            end
        end
        return false
    end
    do
        local firstEntry -- [itemID] = the first PvP entry that lists it, gathered once
        ui.ItemMatches = function(itemID, instanceID)
            local entry = type(instanceID) == "string" and ns.Entry(instanceID)
            if not (entry and entry.class) then
                return ui.Matches(ns.ItemSearchText(itemID)) or LeadsToMatch(itemID)
            end
            -- Sets: each piece is in one set. Other classes' by name only.
            if entry.sets then
                if entry.class == myClass then return ui.Matches(ns.ItemSearchText(itemID)) end
                return ui.Matches((GetItemInfo(itemID)))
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
            if entry.class == myClass then return ui.Matches(ns.ItemSearchText(itemID)) end
            return ui.Matches((GetItemInfo(itemID)))
        end
    end

    -- Whether the search names an instance itself (then all of it shows).
    -- A class (PvP) only by the start of its name, 3 letters or more ("sha"
    -- for Shaman): one letter is in most class names.
    local function NameMatches(instance)
        if not instance then return false end
        if instance.class then
            return #ui.query >= 3 and instance.name:lower():sub(1, #ui.query) == ui.query
        end
        return ui.Matches(instance.name)
    end

    local function BossMatches(instanceID, index, boss)
        -- Another class's kinds of gear ("Armor") aren't matched by name;
        -- its sets are ("Grovekeeper").
        local entry = ns.Entry(instanceID)
        local other = entry and entry.class and not entry.sets and entry.class ~= myClass
        if not other and ui.Matches(boss.name) then return true end
        for _, itemID in ipairs(Loot(instanceID, index)) do
            if ui.ItemMatches(itemID, instanceID) then return true end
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
        if instance.reals and frame.usable.On() and not ns.RealPriceUsable(instance, ui.myClassFile) then return false end
        if ui.query == "" then
            if instance.pvp then return true end
            -- Without a search, the list keeps to your level unless "All
            -- levels" is on. The instance you're in, and the one you picked,
            -- always show, so the selection never jumps.
            local run = ns.CurrentRun()
            return ns.db.allLevels or NearLevel(instance) or id == ui.chosen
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

    -- For the parts after this one.
    ui.CATEGORIES, ui.Category, ui.CategoryOfID = CATEGORIES, Category, CategoryOfID
    ui.Sections, ui.WISH, ui.BuildWish, ui.Inst, ui.Loot = Sections, WISH, BuildWish, Inst, Loot
    ui.myClass, ui.LeadsToMatch, ui.NameMatches = myClass, LeadsToMatch, NameMatches
    ui.BossMatches, ui.InstanceMatches, ui.WarmItemNames = BossMatches, InstanceMatches, WarmItemNames
end)
