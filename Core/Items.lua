-- How Lewt describes and sorts an item in a boss's loot, as AtlasLoot does:
-- its sub-line ("Off Hand, Shield", "Reagent", "Set item: Feet, Leather"),
-- which group it goes in, and what its "show more" drawer holds.
local _, ns = ...
local L = ns.L

local GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local GetItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant

-- Class IDs (the game's item classes).
local CONSUMABLE, WEAPON, ARMOR, REAGENT, TRADE_GOODS = 0, 2, 4, 5, 7
local CONTAINER, RECIPE, QUEST, KEY, MISC = 1, 9, 12, 13, 15
local PET = 2 -- Miscellaneous's companion pets

local function Instant(itemID)
    if not GetItemInfoInstant then return end
    local _, itemType, subType, equipLoc, _, classID, subclassID = GetItemInfoInstant(itemID)
    return itemType, subType, equipLoc, classID, subclassID
end

-- Set pieces: item ID -> its set's ID (from ns.SETS), built once.
local setOf
function ns.ItemSet(itemID)
    if not setOf then
        setOf = {}
        for setID, pieces in pairs(ns.SETS or {}) do
            for _, id in ipairs(pieces) do setOf[id] = setID end
        end
    end
    return setOf[itemID]
end

-- What an item's drawer shows: the items it leads to (ns.TOKENS: book
-- halves, quest items, Darkmoon aces), or the rest of its set; nil if none.
function ns.ItemMore(itemID)
    if not itemID then return nil end
    if ns.TOKENS and ns.TOKENS[itemID] then return ns.TOKENS[itemID] end
    local setID = ns.ItemSet(itemID)
    return setID and ns.SETS[setID] or nil
end

-- A toy, as the game's toy box knows it (false on a client without one).
local function IsToy(itemID)
    local toyBox = C_ToyBox and C_ToyBox.GetToyInfo
    if not toyBox then return false end
    local ok, toyID = pcall(toyBox, itemID)
    return ok and toyID ~= nil
end

-- The game's "used in crafting" flag (GetItemInfo's 17th value), known once
-- the game has sent the item.
local function IsCraftingReagent(itemID)
    return select(17, GetItemInfo(itemID)) == true
end

-- A tier token (Onyxia's Corrupted Helms): an epic miscellaneous item
-- traded for a set piece. Returns the slot and the classes it's for, from
-- the pieces it leads to (ns.TOKENS: "CLASS_DRUID", piece, ...); nil if it
-- isn't one. A token with no pieces listed yet: true, no slot or classes.
local IsMount -- below
local function TokenFor(itemID)
    local _, _, _, classID, subclassID = Instant(itemID)
    if classID ~= MISC or subclassID == PET or select(3, GetItemInfo(itemID)) ~= 4 then return nil end
    if IsMount(itemID) then return nil end -- an epic mount isn't a token (Mossmane Groverunner)
    local more = ns.TOKENS and ns.TOKENS[itemID]
    if not more then return true end
    local slot, classes, nextIsPiece = nil, {}, false
    for _, entry in ipairs(more) do
        if type(entry) == "string" and entry:find("^CLASS_") then
            table.insert(classes, entry:sub(7))
            nextIsPiece = true
        elseif nextIsPiece and type(entry) == "number" and not slot then
            local equipLoc = select(3, Instant(entry))
            slot = equipLoc and equipLoc ~= "" and _G[equipLoc] or nil
            nextIsPiece = false
        end
    end
    if #classes == 0 then return nil end -- leads to other things (a Darkmoon ace)
    return true, slot, classes
end

-- What each class's loot shows: armour by subclass (1 cloth, 2 leather, 3
-- mail, 4 plate, 6 shield, 7 libram, 8 idol, 9 totem). What it can wear,
-- less cloth for those who never pick it (the user's call, 2026-12-11);
-- leather and mail stay for mail and plate wearers, where one is sometimes
-- best. Druids keep cloth: their healers wear it.
local CAN_WEAR = {
    WARRIOR = { [2] = true, [3] = true, [4] = true, [6] = true },
    PALADIN = { [2] = true, [3] = true, [4] = true, [6] = true, [7] = true },
    HUNTER = { [2] = true, [3] = true },
    SHAMAN = { [2] = true, [3] = true, [6] = true, [9] = true },
    ROGUE = { [2] = true },
    DRUID = { [1] = true, [2] = true, [8] = true },
    PRIEST = { [1] = true }, MAGE = { [1] = true }, WARLOCK = { [1] = true },
}
local ALL_ARMOUR = { [1] = true, [2] = true, [3] = true, [4] = true, [6] = true }
-- 0/1 axe 1H/2H, 2 bow, 3 gun, 4/5 mace, 6 polearm, 7/8 sword, 10 staff,
-- 13 fist, 15 dagger, 16 thrown, 18 crossbow, 19 wand (14 misc and 20
-- fishing poles: anyone).
local CAN_WIELD = {
    WARRIOR = { [0] = true, [1] = true, [2] = true, [3] = true, [4] = true, [5] = true, [6] = true, [7] = true,
        [8] = true, [10] = true, [13] = true, [15] = true, [16] = true, [18] = true },
    PALADIN = { [0] = true, [1] = true, [4] = true, [5] = true, [6] = true, [7] = true, [8] = true },
    HUNTER = { [0] = true, [1] = true, [2] = true, [3] = true, [6] = true, [7] = true, [8] = true, [10] = true,
        [13] = true, [15] = true, [16] = true, [18] = true },
    ROGUE = { [0] = true, [2] = true, [3] = true, [4] = true, [7] = true, [13] = true, [15] = true, [16] = true,
        [18] = true },
    SHAMAN = { [0] = true, [1] = true, [4] = true, [5] = true, [10] = true, [13] = true, [15] = true },
    DRUID = { [4] = true, [5] = true, [10] = true, [13] = true, [15] = true },
    PRIEST = { [4] = true, [10] = true, [15] = true, [19] = true },
    MAGE = { [7] = true, [10] = true, [15] = true, [19] = true },
    WARLOCK = { [7] = true, [10] = true, [15] = true, [19] = true },
}

-- Set pieces a token leads to, by the class listed before them (ns.TOKENS:
-- "CLASS_DRUID", piece, ...): gathered once.
local pieceClass
local function PieceClass(itemID)
    if not pieceClass then
        pieceClass = {}
        for _, entries in pairs(ns.TOKENS or {}) do
            local class
            for _, entry in ipairs(entries) do
                if type(entry) == "string" then
                    class = entry:match("^CLASS_(.+)")
                elseif class and type(entry) == "number" then
                    pieceClass[entry] = class
                end
            end
        end
    end
    return pieceClass[itemID]
end

-- What an item's equip lines are for: spell damage, healing, spell hit or
-- crit ("Increases damage and healing done by magical spells and
-- effects", "Improves your chance to hit with spells"); Defense
-- ("Increased Defense +7"); a druid's forms ("Increased Feral Combat"); or
-- physical (Strength, Agility, Attack Power, dodge, parry, block). Hit and
-- crit say nothing: casters' items have the same "chance to hit" line. Read
-- from the game's item stats (any language) and its tooltip text (English)
-- once it has the item; nil until then.
local NO_SPELLS = { HUNTER = true, ROGUE = true, WARRIOR = true } -- never pick spell gear
local NO_DEFENSE = { HUNTER = true, ROGUE = true, PRIEST = true, MAGE = true, WARLOCK = true } -- nor tanking gear
-- Never pick physical gear: hidden unless it has spell lines too.
local NO_PHYSICAL = { PRIEST = true, MAGE = true, WARLOCK = true }
-- Shamans fight with two-handers: a one-hander is a caster's or a healer's,
-- so one without spell lines isn't theirs (the user's call, 2026-12-11).
local SPELL_ONE_HANDERS = { SHAMAN = true }
local ONE_HAND = { INVTYPE_WEAPON = true, INVTYPE_WEAPONMAINHAND = true, INVTYPE_WEAPONOFFHAND = true }
local LINES = {
    spell = { "spells and effects", "with spells", "healing done", "spell power", "spell damage" },
    defense = { "increased defense", "defense +" },
    -- Druid gear: "Increased Feral Combat +1", "+120 Attack Power in Cat,
    -- Bear, and Dire Bear forms only".
    feral = { "feral combat", "in cat, bear" },
    physical = { "attack power", "dodged or parried", "dodge an attack", "parry an attack", "block value", "block attacks" },
}
local PHYSICAL_STATS = { "STRENGTH", "AGILITY", "ATTACK_POWER", "DODGE", "PARRY", "BLOCK" }
local gearLines = {}
local function GearLines(itemID)
    if gearLines[itemID] then return gearLines[itemID] end
    if not GetItemInfo(itemID) then return nil end -- its lines aren't in yet
    local found = {}
    -- The game's own stats first: fixed keys, the same in every language
    -- ("ITEM_MOD_SPELL_DAMAGE_DONE_SHORT", "ITEM_MOD_DEFENSE_SKILL_RATING").
    local Stats = (C_Item and C_Item.GetItemStats) or GetItemStats
    local okStats, stats = pcall(Stats or error, "item:" .. itemID)
    if okStats and type(stats) == "table" then
        for stat, value in pairs(stats) do
            local key = tostring(stat)
            for _, name in ipairs(PHYSICAL_STATS) do
                if key:find(name, 1, true) and (tonumber(value) or 0) > 0 then found.physical = true end
            end
            if key:find("SPELL", 1, true) or key:find("HEALING", 1, true) or key:find("_DAMAGE_DONE", 1, true) then
                found.spell = true
            end
            if key:find("DEFENSE", 1, true) then found.defense = true end
            if key:find("FERAL", 1, true) then found.feral = true end
        end
    end
    -- Then the equip lines, in English: where the game doesn't count a
    -- bonus as a stat ("Increases damage and healing done by magical
    -- spells and effects").
    local Get = C_TooltipInfo and C_TooltipInfo.GetItemByID
    local ok, data = pcall(Get or error, itemID)
    if not ok or not data or not data.lines or #data.lines == 0 then
        if okStats and type(stats) == "table" then gearLines[itemID] = found return found end
        return nil
    end
    for _, line in ipairs(data.lines) do
        local text = ns.Plain(line.leftText)
        text = type(text) == "string" and text:lower()
        if text then
            if text:find("^%+%d+ strength") or text:find("^%+%d+ agility") then found.physical = true end
            for kind, phrases in pairs(LINES) do
                for _, phrase in ipairs(phrases) do
                    if text:find(phrase, 1, true) then found[kind] = true end
                end
            end
        end
    end
    gearLines[itemID] = found
    return found
end

-- The classes an item says it's for ("Classes: Paladin", in the game's
-- language): a set of names, false for none, nil until the game has sent it.
local classLines = {}
local function ClassLine(itemID)
    if classLines[itemID] ~= nil then return classLines[itemID] end
    if not GetItemInfo(itemID) then return nil end
    local Get = C_TooltipInfo and C_TooltipInfo.GetItemByID
    local ok, data = pcall(Get or error, itemID)
    if not ok or not data or not data.lines or #data.lines == 0 then return nil end
    local start = (ITEM_CLASSES_ALLOWED or "Classes: %s"):match("^(.-)%%s") or "Classes: "
    local found = false
    for _, line in ipairs(data.lines) do
        local text = ns.Plain(line.leftText)
        if type(text) == "string" and start ~= "" and text:sub(1, #start) == start then
            found = {}
            for name in text:sub(#start + 1):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gmatch("[^,]+") do
                found[strtrim(name)] = true
            end
        end
    end
    classLines[itemID] = found
    return found
end
local function ForClass(itemID, class)
    local names = ClassLine(itemID)
    if not names then return true end
    local male, female = LOCALIZED_CLASS_NAMES_MALE, LOCALIZED_CLASS_NAMES_FEMALE
    local known = male and male[class] or (class:sub(1, 1) .. class:sub(2):lower())
    return names[known] == true or (female and female[class] and names[female[class]] == true) or false
end

-- What the class filter hides for a class, for its tooltip: "Hides cloth,
-- plate, shields, spell gear and weapons you can't use". Built from the
-- same tables, so it says what the filter does.
function ns.FilterHides(class)
    local wear = CAN_WEAR[class]
    if not wear then return nil end
    local parts = {}
    for _, subclass in ipairs({ 1, 2, 3, 4, 6 }) do
        if not wear[subclass] then table.insert(parts, L.ARMOUR_NAMES[subclass]) end
    end
    if NO_SPELLS[class] then table.insert(parts, L.SPELL_GEAR) end
    if NO_PHYSICAL[class] then table.insert(parts, L.PHYSICAL_GEAR) end
    if NO_DEFENSE[class] then table.insert(parts, L.DEFENSE_GEAR) end
    if class ~= "DRUID" then table.insert(parts, L.FERAL_GEAR) end
    if SPELL_ONE_HANDERS[class] then table.insert(parts, L.PHYSICAL_ONE_HANDERS) end
    table.insert(parts, L.OTHER_WEAPONS)
    local last = table.remove(parts)
    return L.HIDES:format(#parts > 0 and (table.concat(parts, ", ") .. " " .. L.AND .. " " .. last) or last)
end

-- Whether a class ("HUNTER") would use an item: the classes it says it's
-- for, its armour type, its kind of
-- weapon, a tier token's or set piece's class, spell gear (not for
-- hunters, rogues, warriors), physical gear (not for priests, mages,
-- warlocks), Defense (not for those, hunters, rogues), feral gear (druids
-- only), one-handers without spell lines (not for shamans). Everything that isn't gear
-- (bags, recipes, reagents) and what any class wears (cloaks, rings,
-- necks, trinkets, off-hand items) is usable. Unknown until the game sends
-- the item: then usable, so nothing vanishes while it loads.
function ns.UsableBy(itemID, class)
    if not class or not CAN_WEAR[class] then return true end
    local _, _, equipLoc, classID, subclassID = Instant(itemID)
    local token, _, classes = TokenFor(itemID)
    if token and classes then
        for _, c in ipairs(classes) do if c == class then return true end end
        return false
    end
    local only = PieceClass(itemID)
    if only then return only == class end
    if not ForClass(itemID, class) then return false end -- "Classes: Paladin" (a class book)
    if (classID == ARMOR or classID == WEAPON) and (NO_SPELLS[class] or NO_DEFENSE[class] or class ~= "DRUID") then
        local lines = GearLines(itemID)
        if lines and lines.feral and class ~= "DRUID" then return false end -- Feral Combat: a druid's
        if lines and NO_SPELLS[class] and lines.spell then return false end -- no spell gear for hunters, rogues, warriors
        if lines and NO_DEFENSE[class] and lines.defense then return false end -- no Defense for hunters, rogues, casters
        if lines and NO_PHYSICAL[class] and lines.physical and not lines.spell then return false end -- nor physical gear for casters
    end
    if classID == WEAPON and SPELL_ONE_HANDERS[class] and ONE_HAND[equipLoc] then
        local lines = GearLines(itemID)
        if lines and not lines.spell then return false end -- a shaman's one-hander casts
    end
    if classID == ARMOR then
        if equipLoc == "INVTYPE_CLOAK" or not ALL_ARMOUR[subclassID] and subclassID ~= 7
            and subclassID ~= 8 and subclassID ~= 9 then
            return true -- cloaks; 0: rings, necks, trinkets, held in off hand
        end
        return CAN_WEAR[class][subclassID] == true
    end
    if classID == WEAPON and subclassID and subclassID ~= 14 and subclassID ~= 20 then
        return CAN_WIELD[class][subclassID] == true
    end
    return true
end

-- A class's name in the player's language ("DRUID": "Druid").
local function ClassName(class)
    local names = LOCALIZED_CLASS_NAMES_MALE
    return names and names[class] or (class:sub(1, 1) .. class:sub(2):lower())
end

-- A token's sub-line after "Set token:": "Head · Druid, Hunter, Mage".
local function TokenLine(itemID)
    local _, slot, classes = TokenFor(itemID)
    local parts = {}
    if slot then table.insert(parts, slot) end
    if classes and #classes > 0 then
        local names = {}
        for _, class in ipairs(classes) do table.insert(names, ClassName(class)) end
        table.insert(parts, table.concat(names, ", "))
    end
    return table.concat(parts, " · ")
end

-- Items the game files oddly, named by hand.
local LABEL = {
    [17008] = L.QUEST, -- Small Scroll: starts a quest
    [18269] = L.FOOD_DRINK, -- Gordok Green Grog
    [18284] = L.FOOD_DRINK, -- Kreeg's Stout Beatdown
    [19318] = L.FOOD_DRINK, -- Bottled Alterac Spring Water (Alterac Valley)
    [19301] = L.FOOD_DRINK, -- Alterac Manna Biscuit
    [19307] = L.FIRST_AID, -- Alterac Heavy Runecloth Bandage
    [19060] = L.FOOD_DRINK, -- Warsong Gulch Enriched Ration
    [19061] = L.FOOD_DRINK, -- Warsong Gulch Iron Ration
    [19062] = L.FOOD_DRINK, -- Warsong Gulch Field Ration
    [19045] = L.MISC, -- Stormpike Battle Standard (Alterac Valley)
    [19046] = L.MISC, -- Frostwolf Battle Standard
    [18606] = L.MISC, -- Alliance Battle Standard (a rank reward)
    [18607] = L.MISC, -- Horde Battle Standard
}

-- Gear: weapons and armour (what you equip, so what you can "have").
function ns.IsGear(itemID)
    local classID = select(4, Instant(itemID))
    return classID == WEAPON or classID == ARMOR
end

-- A mount: what the game's mount list says, or one of the PvP mounts.
local pvpMounts
IsMount = function(itemID)
    if C_MountJournal and C_MountJournal.GetMountFromItem then
        local ok, mountID = pcall(C_MountJournal.GetMountFromItem, itemID)
        if ok and ns.Plain(mountID) then return true end
    end
    if not pvpMounts then
        pvpMounts = {}
        for _, side in pairs(ns.PVP and ns.PVP.mounts or {}) do
            for _, id in ipairs(side) do pvpMounts[id] = true end
        end
    end
    return pvpMounts[itemID] == true
end

-- Consumables the game files loosely ("Other", "Consumable"), named by what
-- they are: food and drink, bandages (First Aid), potions. By the game's
-- own kind where it has one, else by what using it does, else by its name.
local CONSUMABLE_KIND = { [1] = "POTION", [5] = "FOOD_DRINK", [7] = "FIRST_AID" }
local USE_KIND = { Drink = "FOOD_DRINK", Food = "FOOD_DRINK", Refreshment = "FOOD_DRINK", ["First Aid"] = "FIRST_AID" }
local function ConsumableKind(itemID, subclassID)
    if CONSUMABLE_KIND[subclassID] then return L[CONSUMABLE_KIND[subclassID]] end
    local Spell = (C_Item and C_Item.GetItemSpell) or GetItemSpell
    local use = Spell and ns.Plain((Spell(itemID)))
    if use and USE_KIND[use] then return L[USE_KIND[use]] end
    local name = GetItemInfo(itemID)
    if name then
        if name:find("Potion", 1, true) then return L.POTION end
        if name:find("Bandage", 1, true) then return L.FIRST_AID end
        if name:find("Water", 1, true) or name:find("Biscuit", 1, true) or name:find("Ration", 1, true) then
            return L.FOOD_DRINK
        end
    end
end

-- The sub-line without the set prefix.
local function Line(itemID)
    if LABEL[itemID] then return LABEL[itemID] end
    local itemType, subType, equipLoc, classID, subclassID = Instant(itemID)
    if not classID then return "" end
    local slot = equipLoc and equipLoc ~= "" and _G[equipLoc] or nil
    local gear = classID == WEAPON or classID == ARMOR
    -- Recipes: the profession that learns them ("Tailoring"). Keys: "Key".
    if classID == RECIPE and subType then return subType end
    if classID == KEY then return itemType or subType or "" end
    -- A quest item, whatever class the game files it under (Divino-matic Rod
    -- is a consumable): its bind type says so (GetItemInfo's 14th value).
    if classID == QUEST or (not gear and select(14, GetItemInfo(itemID)) == 4) then return L.QUEST end
    if IsToy(itemID) then return L.TOY end -- Piccolo of the Flaming Fire
    if IsMount(itemID) then return L.MOUNT end -- Reins of the Black War Tiger (the game files it as junk)
    if classID == MISC and subclassID == PET then return L.PET end -- Cat Carrier (Siamese)
    if classID == CONSUMABLE then
        local kind = ConsumableKind(itemID, subclassID) -- Bottle of Alterac Spring Water: Food & Drink
        if kind then return kind end
        -- The game's "Other": Scroll of the Saber, Eye of Arachnida (some
        -- flagged as crafting reagents too).
        if subclassID == 8 then return L.MISC end
    end
    -- Anything used in crafting that isn't gear is a reagent, whatever the
    -- game files it under (Undeath Engine is "Miscellaneous"); so are Trade Goods, the old Reagent class and
    -- Miscellaneous's own Reagent kind (subclass 1).
    if not gear and (IsCraftingReagent(itemID) or classID == TRADE_GOODS or classID == REAGENT
        or (classID == MISC and subclassID == 1)) then
        return L.REAGENT
    end
    -- Miscellaneous: "Miscellaneous", but mounts (5) keep their name.
    if classID == MISC and subclassID ~= 5 then return L.MISC end
    -- Weapons: "Staff", "Bow" (two hands or ranged go without saying),
    -- "Two-Hand Sword", "One-Hand, Axe".
    if classID == WEAPON and subclassID and L.WEAPONS[subclassID] then
        local name = L.WEAPONS[subclassID]
        if L.WEAPON_ALONE[subclassID] then return name end
        if L.WEAPON_TWO_HAND[subclassID] then return L.TWO_HAND:format(name) end
        return slot and (slot .. ", " .. name) or name
    end
    -- Shields: "Off Hand, Shield" (an off hand isn't always one). Cloaks:
    -- just "Back" (always cloth).
    if classID == ARMOR and subclassID == 6 then return slot and (slot .. ", " .. L.SHIELD) or L.SHIELD end
    if equipLoc == "INVTYPE_CLOAK" and slot then return slot end
    local armour = classID == ARMOR and subclassID and subclassID >= 1 and subclassID <= 4
    if (armour or classID == WEAPON) and subType then
        return slot and (slot .. ", " .. subType) or subType
    end
    return slot or subType or itemType or ""
end

-- Bind on equip (GetItemInfo's 14th value is 2): can be bought or traded,
-- not only farmed. Known once the game has sent the item.
function ns.IsBoE(itemID)
    return select(14, GetItemInfo(itemID)) == 2
end

-- The slots of the gear an item leads to, in its order: "Neck, Finger,
-- Trinket" (Head of Onyxia); nil for none, or more than fit the line.
local MAX_SLOTS = 3
local function LeadsToSlots(itemID)
    local slots, seen = {}, {}
    for _, entry in ipairs(ns.TOKENS[itemID]) do
        if type(entry) == "number" and entry ~= 0 and entry ~= itemID and ns.IsGear(entry) then
            local equipLoc = select(3, Instant(entry))
            local slot = equipLoc and equipLoc ~= "" and _G[equipLoc]
            if slot and not seen[slot] then
                seen[slot] = true
                table.insert(slots, slot)
            end
        end
    end
    return #slots > 0 and #slots <= MAX_SLOTS and table.concat(slots, ", ") or nil
end

local function Green(text) return "|cff00ff00" .. text .. "|r" end

-- An item's sub-line. Green at its start means a click opens it: a set
-- piece's "Set item:", a tier token's "Set token:", and any other item that
-- leads to more by what it is ("Quest: Neck, Finger, Trinket"). A BoE's
-- ends "· BoE".
function ns.ItemLine(itemID)
    -- A tier token: "Set token:" in green, then its slot and classes.
    if TokenFor(itemID) then
        local text = TokenLine(itemID)
        return Green(L.SET_TOKEN) .. (text ~= "" and (" " .. text) or "")
    end
    local text = Line(itemID)
    if ns.TOKENS and ns.TOKENS[itemID] and not ns.ItemSet(itemID) and text ~= "" then
        local slots = not ns.IsGear(itemID) and LeadsToSlots(itemID)
        text = slots and (Green(text .. ":") .. " " .. slots) or Green(text)
    end
    if ns.IsBoE(itemID) then text = text ~= "" and (text .. " · " .. L.BOE) or L.BOE end
    if ns.ItemSet(itemID) then return Green(L.SET_ITEM) .. " " .. text end
    return text
end

-- What search matches an item by, lower case: its name, its sub-line
-- ("Hands, Leather"), the words people use for its slot ("gloves"), "set
-- item" and "boe". Built once the game has sent the item (until then, nil),
-- then kept: typing searches a few thousand items per key.
local searchText = {}
function ns.ItemSearchText(itemID)
    local text = searchText[itemID]
    if text then return text end
    local name = GetItemInfo(itemID)
    if not name then return nil end
    local equipLoc = select(3, Instant(itemID))
    text = table.concat({
        name, Line(itemID), L.SLOT_WORDS[equipLoc or ""] or "",
        ns.ItemSet(itemID) and L.SET_ITEM or "", ns.IsBoE(itemID) and L.BOE or "",
        TokenFor(itemID) and (L.SET_TOKEN .. " " .. TokenLine(itemID)) or "",
    }, "\n"):lower()
    searchText[itemID] = text
    return text
end

-- Items the server says it doesn't have (AtlasLoot lists some that
-- Forever's version of a boss doesn't drop): left out of the browser and
-- the loot strip, not "Loading…" or an empty icon for ever.
local absent = {}
function ns.IsAbsent(itemID)
    return absent[itemID] == true
end
ns.On("GET_ITEM_INFO_RECEIVED", function(itemID, success)
    itemID, success = ns.Plain(itemID), ns.Plain(success)
    if itemID and success == false and not absent[itemID] then
        absent[itemID] = true
        ns.Fire("ITEM_ABSENT", itemID)
    end
end)

-- Which group an item goes in, top to bottom, each a gap apart:
--   1 epic drops (or not loaded yet: it moves down once it is)
--   2 rare drops
--   3 green and lower drops
--   4 tier tokens: an epic miscellaneous item (Onyxia's Corrupted Helms),
--     traded for a set piece; under the gear, apart from the extras
--   5 any other epic that leads to gear (Head of Onyxia, Pristine Hide of
--     the Beast)
--   6 mounts
--   7 profession recipes (books go with the extras)
--   8 extras: bags, consumables, reagents, quest items, keys,
--     miscellaneous, and items that lead to more (book halves)
-- Gear always stays with the drops.
function ns.ItemGroup(itemID)
    local _, _, _, classID, subclassID = Instant(itemID)
    local gear = classID == WEAPON or classID == ARMOR
    if classID == RECIPE and subclassID ~= 0 then return 7 end
    if TokenFor(itemID) then return 4 end
    if not gear and ns.TOKENS and ns.TOKENS[itemID] and select(3, GetItemInfo(itemID)) == 4 then return 5 end
    if not gear and IsMount(itemID) then return 6 end
    if not gear and (classID == CONTAINER or classID == CONSUMABLE or classID == REAGENT or classID == TRADE_GOODS
        or classID == RECIPE or classID == QUEST or classID == KEY or classID == MISC
        or IsCraftingReagent(itemID) or (ns.TOKENS and ns.TOKENS[itemID])) then
        return 8
    end
    local quality = select(3, GetItemInfo(itemID))
    if quality and quality <= 2 then return 3 end
    if quality == 3 then return 2 end
    return 1
end

-- The order within a group. Gear: weapons (two-hand, main hand, one-hand,
-- off hand, shield, held in off hand, ranged, relic), then trinkets, rings,
-- neck and cloaks, then armour by type (cloth, leather, mail, plate), each
-- head to feet. Extras: bags first. Ties keep AtlasLoot's order.
local WEAPON_SLOT = {
    INVTYPE_2HWEAPON = 1, INVTYPE_WEAPONMAINHAND = 2, INVTYPE_WEAPON = 3, INVTYPE_WEAPONOFFHAND = 4,
    INVTYPE_SHIELD = 5, INVTYPE_HOLDABLE = 6, INVTYPE_RANGED = 7, INVTYPE_RANGEDRIGHT = 7,
    INVTYPE_THROWN = 7, INVTYPE_RELIC = 8,
    INVTYPE_TRINKET = 10, INVTYPE_FINGER = 11, INVTYPE_NECK = 12, INVTYPE_CLOAK = 13,
}
local ARMOUR_SLOT = {
    INVTYPE_HEAD = 1, INVTYPE_SHOULDER = 2, INVTYPE_CHEST = 3, INVTYPE_ROBE = 3, INVTYPE_WRIST = 4,
    INVTYPE_HAND = 5, INVTYPE_WAIST = 6, INVTYPE_LEGS = 7, INVTYPE_FEET = 8,
}
local function Rank(itemID, group)
    local _, _, equipLoc, classID, subclassID = Instant(itemID)
    if group == 8 then return classID == CONTAINER and 1 or 2 end
    if group > 3 then return 0 end
    if WEAPON_SLOT[equipLoc] then return WEAPON_SLOT[equipLoc] end
    if ARMOUR_SLOT[equipLoc] then
        -- Cloth 1 to plate 4; anything else (a shirt, a tabard) after plate.
        local kind = (classID == ARMOR and subclassID and subclassID >= 1 and subclassID <= 4) and subclassID or 5
        return 20 + kind * 10 + ARMOUR_SLOT[equipLoc]
    end
    return 99
end

-- Sorts one group's items (as ns.ItemGroup puts them); order maps an item
-- to its place in AtlasLoot's list.
function ns.SortGroup(items, group, order)
    local rank = {}
    for _, itemID in ipairs(items) do rank[itemID] = Rank(itemID, group) end
    table.sort(items, function(a, b)
        if rank[a] ~= rank[b] then return rank[a] < rank[b] end
        return (order[a] or 0) < (order[b] or 0)
    end)
end
