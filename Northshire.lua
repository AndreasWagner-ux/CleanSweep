-- CleanSweep [Forever] - Northshire Valley: the way through the zone, written by hand. What the letters mean stands in Plan.lua.
-- License: GPL-3.0-or-later

local ADDON, ns = ...
local DE = ns.DE

ns.AddZone({
    area = 9, map = 1429, name = "Northshire Valley",
    top = 6, -- highest level a quest may need to belong to it
    from = 1, to = 5, -- levels, for the choice of the zones
    box = { 42, 28, 57, 50 }, -- left, top, right, bottom on the map: what is handed in outside of it is done last
    shops = { { npc = 1213, map = 1429, x = 47.7, y = 41.5, name = "Godric Rothgar" } }, -- they repair and buy (NexusDB)
    notes = { -- "npc:id" or "goal:quest.goal" = { English, German }; from players
        ["npc:952"] = { "He stands upstairs in the bell tower of the abbey.", "Er steht oben im Glockenturm der Abtei." }, -- Brother Neals
    },
    list =
    -- Northshire
    [[ T783 H783 T7 T5261 H5261 T33 D7 T91741 H91741 T92124 H92124 T91743 H7
       T3100 T3101 T3102 T3103 T3104 T3105 T92479 T15 T18 D33 H33 H3100 H3101 H3102 H3103 H3104 H3105 T1598 D91743 D15
       H91743 T91745 H15 T21 D21 H91745 T91752 H21 T54 H92479 D18 H18 T3903 T6 H3903 T3904 D3904 D1598 D6 H3904 T3905 H3905 H1598 H6
       | T96627 D91752 H91752 T91758 H91758 T91772 T2158 ]],
})
