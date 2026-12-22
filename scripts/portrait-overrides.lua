-- Boss portraits typed in by hand, for bosses the game cache doesn't have yet
-- (a raid nobody here has entered, say). The data job uses these only where
-- neither AtlasLoot nor a creature cache gives a display ID, and its report
-- flags any override a cache disagrees with. force = true uses it even so:
-- for a boss with two looks, where the sources pick the other one.
--
-- Each entry notes where its number came from, so it can be checked again.
-- The ones below were read from Wowhead's Forever NPC pages on 2026-11-26
-- (the boss links in its "Dungeons Overview" and "Blackmaw Hold" guides).
-- A boss's own display is the one in its page's "View in 3D" button (next to
-- -- its NPC ID); other display IDs on the page belong to its loot. Zone pages
-- (Krol'dok Stronghold, The Shaper's Terrace) list the bosses to look up.
return {
    ["The Hall of Thanes"] = {
        ["Faldrim Anvilmar"] = { display = 142826, npc = 261306, source = "wowhead.com/forever/npc=261306" },
        ["Magmatus"] = { display = 1070, npc = 261316, source = "wowhead.com/forever/npc=261316" },
        ["Plunder"] = { display = 142840, npc = 261311, source = "wowhead.com/forever/npc=261311" },
        ["Durgen Dirgehammer"] = { display = 142837, npc = 261319, source = "wowhead.com/forever/npc=261319" },
    },
    ["Ruins of Lordaeron"] = {
        ["Witherfang"] = { display = 144189, npc = 250483, source = "wowhead.com/forever/npc=250483" },
        ["The Baron"] = { display = 144188, npc = 250660, source = "wowhead.com/forever/npc=250660" },
        ["Viktor the Vile"] = { display = 139455, npc = 256035, source = "wowhead.com/forever/npc=256035" },
        ["The Abandoned"] = { display = 138667, npc = 250631, source = "wowhead.com/forever/npc=250631" },
        ["Bjork"] = { display = 144170, npc = 256097, source = "wowhead.com/forever/npc=256097" },
        ["Rath'mael"] = { display = 144175, npc = 250657, source = "wowhead.com/forever/npc=250657" },
        ["Lordaeron Captain"] = { display = 139050, npc = 255699, source = "wowhead.com/forever/npc=255699" },
    },
    ["Excavation Site: Wetlands"] = {
        ["Saltspine"] = { display = 144209, npc = 260322, source = "wowhead.com/forever/npc=260322" },
        ["Shadetooth"] = { display = 144210, npc = 260325, source = "wowhead.com/forever/npc=260325" },
        ["Relic Guardian"] = { display = 144224, npc = 260326, source = "wowhead.com/forever/npc=260326" },
    },
    ["City of Dalaran"] = {
        ["Atrexis the Grave Knight"] = { display = 145787, npc = 247126, source = "wowhead.com/forever/npc=247126" },
        ["Arcane Anomaly"] = { display = 129891, npc = 245999, source = "wowhead.com/forever/npc=245999" },
        ["Arcanic Enigma"] = { display = 129900, npc = 246016, source = "wowhead.com/forever/npc=246016" },
        ["Unstable Sentinel"] = { display = 129954, npc = 246017, source = "wowhead.com/forever/npc=246017" },
        ["Fel Ancient"] = { display = 129894, npc = 246003, source = "wowhead.com/forever/npc=246003" },
        ["Lyn the Ignored"] = { display = 130235, npc = 247032, source = "wowhead.com/forever/npc=247032" },
        ["Shade of the Archmage"] = { display = 130061, npc = 246020, source = "wowhead.com/forever/npc=246020" },
        ["Mana Devourer"] = { display = 129895, npc = 246008, source = "wowhead.com/forever/npc=246008" },
    },
    ["The Drowned City"] = {
        ["Zul'Alai"] = { display = 144475, npc = 258905, source = "wowhead.com/forever/npc=258905" },
        ["Var'Taka"] = { display = 144487, npc = 258924, source = "wowhead.com/forever/npc=258924" },
        ["Primeval Elemental"] = { display = 143898, npc = 263886, source = "wowhead.com/forever/npc=263886" },
        ["Captain Dreadrise"] = { display = 142144, npc = 260042, source = "wowhead.com/forever/npc=260042" },
        ["Min'loth the Serpent"] = { display = 142286, npc = 260243, source = "wowhead.com/forever/npc=260243" },
        -- The client's encounter is "Deathless Guardians", a group of these.
        ["Deathless Guardians"] = { display = 142268, npc = 260213, source = "wowhead.com/forever/npc=260213" },
        ['"Pyromancer" Braxton'] = { display = 142457, npc = 260468, source = "wowhead.com/forever/npc=260468" },
        ["Umbra"] = { display = 144022, npc = 264172, source = "wowhead.com/forever/npc=264172" },
        ["Gill"] = { display = 144023, npc = 264177, source = "wowhead.com/forever/npc=264177" },
    },
    ["Alcaz Prison"] = {
        ["Tidemistress Ca'zass"] = { display = 4973, npc = 255997, source = "wowhead.com/forever/npc=255997" },
        ["Overseer Wrex"] = { display = 7914, npc = 255391, source = "wowhead.com/forever/npc=255391" },
        ["The Questioner"] = { display = 140092, npc = 256236, source = "wowhead.com/forever/npc=256236" },
        ["Katerina the Cleaner"] = { display = 2317, npc = 257016, source = "wowhead.com/forever/npc=257016" },
        ["Zarla Ober"] = { display = 139053, npc = 255707, source = "wowhead.com/forever/npc=255707" },
        ["Blazeroar"] = { display = 149885, npc = 255702, source = "wowhead.com/forever/npc=255702" },
    },
    ["Blackmaw Hold"] = {
        ["Sabella No-Eyes"] = { display = 6829, npc = 269151, source = "wowhead.com/forever/npc=269151" },
        ["Withermaw"] = { display = 140708, npc = 247195, source = "wowhead.com/forever/npc=247195" },
        ["Impaan the Imprisoner"] = { display = 130432, npc = 247206, source = "wowhead.com/forever/npc=247206" },
        ["Bonesnout the Unbroken"] = { display = 130427, npc = 247198, source = "wowhead.com/forever/npc=247198" },
        ["Unbound Spirit"] = { display = 131644, npc = 247231, source = "wowhead.com/forever/npc=247231" },
        ["Clawbert"] = { display = 131321, npc = 247996, source = "wowhead.com/forever/npc=247996" },
        ["Blackmaw Behemoth"] = { display = 130436, npc = 247207, source = "wowhead.com/forever/npc=247207" },
        ["Elder Shaman Bloodmane"] = { display = 130440, npc = 247209, source = "wowhead.com/forever/npc=247209" },
        ["Varrox Bleakhoof"] = { display = 130447, npc = 247234, source = "wowhead.com/forever/npc=247234" },
        ["Moontouched Wanderer"] = { display = 12235, npc = 269104, source = "wowhead.com/forever/npc=269104" },
        ["Mopes"] = { display = 130499, npc = 247412, source = "wowhead.com/forever/npc=247412" },
        ["Gortek the Apprentice"] = { display = 145808, npc = 269111, source = "wowhead.com/forever/npc=269111" },
        ["Tunnelweb Matriarch"] = { display = 2424, npc = 250034, source = "wowhead.com/forever/npc=250034" },
    },
    ["Krol'dok Stronghold"] = {
        ["Slavecrusher Grox"] = { display = 141217, npc = 258966, source = "wowhead.com/forever/npc=258966" },
        ["Twilight Commander Zarmok"] = { display = 141219, npc = 258972, source = "wowhead.com/forever/npc=258972" },
        ["War Handler Ashka"] = { display = 141443, npc = 259281, source = "wowhead.com/forever/npc=259281" },
        ["Bossman Toof"] = { display = 14424, npc = 264773, source = "wowhead.com/forever/npc=264773" },
        ["Nar'gurk"] = { display = 141215, npc = 258964, source = "wowhead.com/forever/npc=258964" },
        ["Overlord Mugg"] = { display = 141218, npc = 258968, source = "wowhead.com/forever/npc=258968" },
        ["Kroog"] = { display = 17273, npc = 262716, source = "wowhead.com/forever/npc=262716" },
    },
    ["Stormwind Stockade"] = {
        ["Dextren Ward"] = { display = 2149, npc = 1663, source = "wowhead.com/forever/npc=1663" },
        -- AtlasLoot gives these three Bruegal's look (2142); each has its own
        -- (Wowhead, 2026-12-22).
        ["Targorr the Dread"] = { display = 517, npc = 1696, force = true, source = "wowhead.com/forever/npc=1696" },
        ["Hamhock"] = { display = 3250, npc = 1717, force = true, source = "wowhead.com/forever/npc=1717" },
        ["Bazil Thredd"] = { display = 1621, npc = 1716, force = true, source = "wowhead.com/forever/npc=1716" },
    },
    -- AtlasLoot gives these Jergosh's look (11429); each has its own (Wowhead,
    -- 2026-12-22).
    ["Ragefire Chasm"] = {
        ["Oggleflint"] = { display = 11611, npc = 11517, force = true, source = "wowhead.com/forever/npc=11517" },
        ["Bazzalan"] = { display = 2007, npc = 11519, force = true, source = "wowhead.com/forever/npc=11519" },
    },
    -- AtlasLoot gives them Aku'mai's and Earthcaller Halmgar's looks (Wowhead,
    -- 2026-12-22).
    ["Blackfathom Deeps"] = {
        ["Lorgus Jett"] = { display = 12822, npc = 12902, force = true, source = "wowhead.com/forever/npc=12902" },
    },
    ["Razorfen Kraul"] = {
        ["Roogug"] = { display = 6110, npc = 6168, force = true, source = "wowhead.com/forever/npc=6168" },
    },
    ["Blackrock Depths"] = {
        ["Hurley Blackbreath"] = { display = 8658, npc = 9537, source = "wowhead.com/forever/npc=9537" },
        ["Ribbly Screwspigot"] = { display = 8667, npc = 9543, source = "wowhead.com/forever/npc=9543" },
        ["Plugger Spazzring"] = { display = 8652, npc = 9499, source = "wowhead.com/forever/npc=9499" },
        -- Merged events (see MERGE in build-data.lua), each shown by who runs it.
        ["Ring of Law"] = { display = 9329, npc = 10096, source = "wowhead.com/forever/npc=10096" }, -- High Justice Grimstone
        ["The Seven"] = { display = 8687, npc = 9039, source = "wowhead.com/forever/npc=9039" }, -- Doom'rel
        ["Secret Safe"] = { display = 8655, npc = 9476, source = "AtlasLoot's Watchman Doomgrip" },
    },
    ["Blackrock Spire"] = {
        ["Lord Valthalak"] = { display = 14308, npc = 16042, source = "wowhead.com/forever/npc=16042" },
    },
    ["The Shaper's Terrace"] = {
        ["Titanosaur"] = { display = 142989, npc = 253201, source = "wowhead.com/forever/npc=253201" },
        ["Thunderhoof"] = { display = 144514, npc = 261812, source = "wowhead.com/forever/npc=261812" },
        ["Venomridge"] = { display = 144511, npc = 261813, source = "wowhead.com/forever/npc=261813" },
        ["Direhorn Matriarch"] = { display = 144515, npc = 262127, source = "wowhead.com/forever/npc=262127" },
        ["Cinder"] = { display = 143035, npc = 261974, source = "wowhead.com/forever/npc=261974" },
        ["King Op"] = { display = 143129, npc = 261993, source = "wowhead.com/forever/npc=261993" },
        ["Snowtalon"] = { display = 143122, npc = 262297, source = "wowhead.com/forever/npc=262297" },
        ["Bolt"] = { display = 143063, npc = 262081, source = "wowhead.com/forever/npc=262081" },
        ["Vitrix"] = { display = 147098, npc = 272561, source = "wowhead.com/forever/npc=272561" },
        ["Nanaya"] = { display = 143832, npc = 261809, source = "wowhead.com/forever/npc=261809" },
        ["Izha'Rel and Tor'Rel"] = { display = 143039, npc = 261811, source = "wowhead.com/forever/npc=261811" }, -- Tor'Rel
    },
    ["Stratholme"] = {
        ["The Great Fras Siabi"] = { display = 10475, npc = 11058, source = "wowhead.com/forever/npc=11058" },
        ["Sothos and Jarien"] = { display = 16003, npc = 16102, source = "wowhead.com/forever/npc=16102" }, -- Sothos
        -- The demon he becomes, not Grand Crusader Dathrohan, the human he starts as.
        ["Balnazzar"] = { display = 10691, npc = 10813, force = true, source = "wowhead.com/forever/npc=10813" },
    },
    ["Sunken Temple"] = {
        -- Pairs listed as one: the first dragon's portrait.
        ["Morphaz & Hazzas"] = { display = 7975, npc = 5719, source = "wowhead.com/forever/npc=5719" },
        ["Dreamscythe & Weaver"] = { display = 7553, npc = 5721, source = "wowhead.com/forever/npc=5721" },
    },
    ["Scholomance"] = {
        ["Kormok"] = { display = 16020, npc = 16118, source = "wowhead.com/forever/npc=16118" },
    },
    ["Dire Maul"] = {
        ["Lord Hel'nurath"] = { display = 14556, npc = 14506, source = "wowhead.com/forever/npc=14506" },
        -- His chest, shown by Knot himself (the gnome you free to open it).
        ["Knot Thimblejack's Cache"] = { display = 14381, npc = 14338, source = "wowhead.com/forever/npc=14338" },
        -- The tribute chest, shown by King Gordok, whose tribute it is.
        ["Gordok Tribute Chest"] = { display = 11583, npc = 11501, source = "King Gordok's display" },
    },
    ["Uldaman"] = {
        -- The three as one: Baelog's portrait.
        ["The Lost Dwarves"] = { display = 5710, npc = 6906, source = "Baelog's display" },
    },
    ["Zul'Farrak"] = {
        ["Sandarr Dunereaver"] = { display = 9291, npc = 10080, source = "wowhead.com/forever/npc=10080" },
    },
    ["Shadowfang Keep"] = {
        ["Arugal's Voidwalker"] = { display = 1131, npc = 4627, source = "wowhead.com/forever/npc=4627" },
    },
    -- Read 2026-12-10, the day after it opened: the bosses Wowhead had a page
    -- for (its boss links are in achievement=64019, Conqueror of the Wilds).
    -- The rest, and all of The Barrow Deeps, had none yet.
    -- AtlasLoot 1.6.6 no longer gives her display; it's her Classic one.
    ["Onyxia's Lair"] = {
        ["Onyxia"] = { display = 8570, npc = 10184, source = "wowhead.com/forever/npc=10184" },
    },
    ["Hyjal Summit"] = {
        ["Bandalar"] = { display = 136071, npc = 249790, source = "wowhead.com/forever/npc=249790" },
        ["Old Gloomlurker"] = { display = 140148, npc = 250070, source = "wowhead.com/forever/npc=250070" },
        ["Elder Minderel"] = { display = 138023, npc = 253861, source = "wowhead.com/forever/npc=253861" },
        ["Sylvestris Dusksong"] = { display = 140306, npc = 257638, source = "wowhead.com/forever/npc=257638" },
        ["Gharalis the Abyssal"] = { display = 138177, npc = 250075, source = "wowhead.com/forever/npc=250075" },
        -- Later the same day.
        ["Nythus the Dreambound"] = { display = 137726, npc = 250078, source = "wowhead.com/forever/npc=250078" },
        -- The council as one: Elder Sendariel's portrait.
        ["Council of Thorns"] = { display = 136168, npc = 250082, source = "wowhead.com/forever/npc=250082" },
        -- That evening, once Wowhead had their pages.
        ["Ancient of Decay"] = { display = 137771, npc = 250076, source = "wowhead.com/forever/npc=250076" },
        ["Kathris the Haunted"] = { display = 136184, npc = 250077, source = "wowhead.com/forever/npc=250077" },
        ["Anara Chillwind"] = { display = 136065, npc = 249787, source = "wowhead.com/forever/npc=249787" },
        ["Tracker Stillwind"] = { display = 136167, npc = 250074, source = "wowhead.com/forever/npc=250074" },
        -- The three as one: Vaelorian's portrait, the one you loot.
        ["Time-Lost Battalion"] = { display = 136165, npc = 250081, source = "wowhead.com/forever/npc=250081" },
        -- The Wild King's page is under his name, Valdrus Blackthorne.
        ["The Wild King"] = { display = 136172, npc = 250079, source = "wowhead.com/forever/npc=250079" },
    },
    -- 2026-12-10: Amethrax first, the rest that evening. Sonya Darkhallow
    -- has a page though nobody has reached her yet.
    ["The Barrow Deeps"] = {
        ["Amethrax"] = { display = 144670, npc = 259907, source = "wowhead.com/forever/npc=259907" },
        ["Chillhowl"] = { display = 141938, npc = 259867, source = "wowhead.com/forever/npc=259867" },
        ["Khalith the Dreadspinner"] = { display = 144154, npc = 259902, source = "wowhead.com/forever/npc=259902" },
        ["Elder Tangleclaw"] = { display = 145087, npc = 259904, source = "wowhead.com/forever/npc=259904" },
        ["Well of Sorrow"] = { display = 144287, npc = 259866, source = "wowhead.com/forever/npc=259866" },
        ["Sonya Darkhallow"] = { display = 142071, npc = 259912, source = "wowhead.com/forever/npc=259912" },
        ["Del'lynar Songwood"] = { display = 142070, npc = 259911, source = "wowhead.com/forever/npc=259911" }, -- 2026-12-11
        -- 2026-12-16. Two bosses in one fight: Ravus's look (Darlissa, npc
        -- 259906, is display 2834).
        ["Ravus and Darlissa"] = { display = 105317, npc = 259905, source = "wowhead.com/forever/npc=259905" },
        ["Umbrinoth"] = { display = 144614, npc = 259913, source = "wowhead.com/forever/npc=259913" }, -- 2026-12-16
    },
}
