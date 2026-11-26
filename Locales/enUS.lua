-- English strings. Other locales go in their own file and only override what
-- they translate: a missing key falls back to the English text (the key itself).
local _, ns = ...

ns.L = setmetatable({}, {
    __index = function(t, key)
        rawset(t, key, key)
        return key
    end,
})

local L = ns.L

L.EMPTY = "Kills show up here"
L.GOLD_SUMMARY = "Gold Summary"
L.LOOTED_GOLD = "Looted gold"
L.ITEMS_COUNT = "Vendor items (%d)"
L.KILLED_AT = "Killed at %s"
L.SPOTTED_AT = "Spotted at %s" -- a rare, first seen alive
L.LOOT = "Loot"
L.RUN_COMPLETE = "Run complete"
L.CLICK_TO_BROWSE = "Click: open in Lewt"

L.CMD_HELP = "/lewt opens the loot browser, where you can also show and move the widget. Also: /lewt reset, demo, scale <0.5-2>"
L.CMD_SHOWN = "Widget shown in dungeons and raids."
L.CMD_HIDDEN = "Widget hidden. Turn it back on in /lewt."
L.CMD_RESET = "Run reset."
L.CMD_SCALE = "Scale set to %s."
L.DEMO_SHOWN = "Demo: %s, drawn in %.2f ms. /lewt demo next for another, /lewt demo to stop."
L.DEMO_OFF = "Demo stopped."
L.COMPARTMENT_HINT = "Click to browse loot"
L.COMPARTMENT_HINT_RIGHT = "Right-click to show or hide the widget"

-- Loot browser
L.SEARCH = "Find an item or boss"
L.SHOW_WIDGET = "Show widget"
L.ALL_LEVELS = "All levels"
L.DUNGEONS = "Dungeons"
L.RAIDS = "Raids"
L.NO_LOOT = "No loot listed"
-- A Forever dungeon whose loot isn't in the data yet.
L.LOOT_NOT_READY = "This dungeon's loot isn't in Lewt yet. It will come in an update."
L.NO_RESULTS = "Nothing matches"
L.RARE = "Rare"
