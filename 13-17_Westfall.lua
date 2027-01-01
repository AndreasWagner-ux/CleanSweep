-- CleanSweep [Forever] - Westfall: the way through the zone, written by hand. What the letters mean stands in Plan.lua.
-- License: GPL-3.0-or-later

local ADDON, ns = ...
local DE = ns.DE

ns.AddZone({
    area = 40, map = 1436, name = "Westfall",
    top = 16, from = 13, to = 17,
    away = true, -- no trainers here: new spells only when the way leads to Stormwind
    inn = { map = 1436, x = 52.9, y = 53.7, npc = 8931, name = DE and "Gastwirtin Heather" or "Innkeeper Heather",
        town = DE and "zur Späherkuppe" or "Sentinel Hill", place = DE and "Späherkuppe" or "Sentinel Hill",
        names = { ["Späherkuppe"] = true, ["Sentinel Hill"] = true } },
    shops = { { npc = 1668, map = 1436, x = 57.6, y = 53.9, name = "William MacGregor" } },
    hard = { [14] = 18, [152] = 19, [104] = 21 }, -- [quest] = level alone: many enemies, stronger than what the zone makes of you
    luck = { 184, 136, 92910 }, -- what starts them drops by chance: nobody is sent to farm it
    notes = { -- see 01-05_Northshire.lua; dangers and places that are hard to find (31 Dec 2026)
        ["npc:234"] = { "He stands at the very top of the tower.", "Er steht ganz oben im Turm." }, -- Gryan Stoutmantle
        ["npc:491"] = { "Inside the tower.", "Im Turm." }, -- Quartermaster Lewis
        ["npc:235"] = { "Inside the farmhouse.", "Im Bauernhaus." }, -- Salma Saldean
        ["goal:64.1"] = { "The wardrobe is in the house. Watch out for Benny Blaanco (level 15), he hits hard: only with full health.", "Der Schrank steht im Haus. Achtung, Benny Blaanco (Stufe 15) schlägt hart zu: nur mit vollem Leben hin." },
        ["goal:151.1"] = { "The sacks lie along the fences and walls of the farms.", "Die Säcke liegen an den Zäunen und Mauern der Höfe." },
        ["goal:12.1"] = { "They throw a net, then you cannot run away: one at a time.", "Sie werfen ein Netz, dann kannst du nicht weglaufen: einen nach dem anderen." },
        ["goal:9.1"] = { "Keep an eye out for Foe Reaper 4000 (level 20), it walks around on these fields. Stay away from it.", "Halt Ausschau nach dem Feindschnitter 4000 (Stufe 20), er läuft auf diesen Feldern herum. Geh ihm aus dem Weg." },
        ["goal:92909.2"] = { "Keep an eye out for Foe Reaper 4000 (level 20), it walks around on these fields. Stay away from it.", "Halt Ausschau nach dem Feindschnitter 4000 (Stufe 20), er läuft auf diesen Feldern herum. Geh ihm aus dem Weg." },
        ["goal:92747.1"] = { "The crates stand in the houses. The town is full of Defias: clear the surroundings of every crate first.", "Die Kisten stehen in den Häusern. Der Ort ist voller Defias: Räum zuerst rund um jede Kiste auf." },
        ["goal:14.1"] = { "They stab you in the back: always face them, one at a time.", "Sie stechen dir in den Rücken: immer ansehen und einen nach dem anderen." },
        ["goal:104.1"] = { "Old Murk-Eye walks among strong murlocs. Wait until he is alone.", "Old Murk-Eye geht zwischen starken Murlocs umher. Warte, bis er allein ist." },
    },
    list =
    -- Westfall (31 Dec 2026). The farms at the road from Elwynn, then Sentinel Hill
    [[ H184 T36 T64 T151 H36 T38 T22 T9 T92909 H109 T12 T65 T102 T6181 T153 T92742 T92744 H6181 T6281 | ]]
    -- the Molsen farm, the north, the coast in the north
    .. [[ D92742.2 D12.2@48,45 D12.1@48,45 D153@48,44 D22 D12.1@46,23 D12.2@46,23 D64 D38.2 D38.1 D92744@50,9 D38.3@50,9 D92742.1 D38.4 D151 H64 H151 H184
       H22 H38 T65 H12 T13 H153 H92742 H92744 T92745 | ]]
    -- the Jangolode Mine, the harvest golems, the quarry, the Alexston farm
    .. [[ D92745.1 D9@50,22 D92909.1 D92909.2 T92910 D9@45,35 H9 H92909 H92910 T92911 D92911 H92911 D102.1 D92745.2 D399 D13.2@35,54 D13.1@35,54 D13.1@44,69 D13.2@44,69 | ]]
    -- Moonbrook, the lighthouse and back to it with the oil, then with the gryphon to Stormwind: once, everything together
    .. [[ H13 T14 H102 H92745 T92747 | D92747 T92109 T103 T152 T104 D103 H103 | H92747 T92748 |
       H399 H6281 T6261 H6261 T6285 H92748 T92749 T92750 H92750 T92751 D92749 H92749 H92751 T92752 S P H6285 H92752 | ]]
    -- the hills in the south, the west coast from north to south
    .. [[ D14.2 D14.3 D14.1 | H136 T138 H138 T139 H139 T140 H140 D92109 H92109 T92110 D92110 H92110 D152.1 D152.2 D152.4 D152.3 D104 H152 H104 H14 ]],
})
