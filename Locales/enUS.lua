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
L.LOOT_VALUE = "Loot value"
L.COIN = "Coin"
L.ITEMS_COUNT = "Items (%d)"
L.LOOT_VALUE_HINT = "Items count at what a vendor pays for them."
L.KILLED_AT = "Killed at %s"
L.ALIVE = "Not killed yet"
L.LOOT = "Loot"
L.LOADING = "Loading…"
L.RUN_COMPLETE = "Run complete"

L.CMD_HELP = "Commands: /lewt show, hide, lock, unlock, reset, position, style, scale <0.5-2>"
L.CMD_SHOWN = "Widget shown in dungeons and raids."
L.CMD_HIDDEN = "Widget hidden. /lewt show brings it back."
L.CMD_LOCKED = "Widget locked."
L.CMD_UNLOCKED = "Widget unlocked. Drag it to move."
L.CMD_RESET = "Run reset."
L.CMD_SCALE = "Scale set to %s."
L.CMD_POSITION = "Position reset."
L.CMD_STYLE = "Style: %s."
L.CMD_STYLE_HELP = "Style is %s. Use /lewt style auto, ellesmere or standard."
L.CMD_STYLE_NO_EUI = "EllesmereUI isn't loaded, so the standard look is used until it is."
L.COMPARTMENT_HINT = "Click to show or hide the widget"
