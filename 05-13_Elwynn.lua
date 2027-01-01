-- CleanSweep [Forever] - Elwynn Forest with Stormwind: the way through the zone, written by hand. What the letters mean stands in Plan.lua.
-- License: GPL-3.0-or-later

local ADDON, ns = ...
local DE = ns.DE

ns.AddZone({
    area = 12, map = 1429, name = "Elwynn Forest",
    top = 12, from = 5, to = 13,
    before = 9, -- quests from there that lead here are done here
    inn = { map = 1429, x = 43.77, y = 65.8, npc = 295, name = DE and "Gastwirt Farley" or "Innkeeper Farley",
        town = DE and "nach Goldhain" or "Goldshire", place = DE and "Goldhain" or "Goldshire",
        names = { ["Goldhain"] = true, ["Goldshire"] = true, ["Gasthaus Zur Höhle des Löwen"] = true, ["Lion's Pride Inn"] = true } },
    shops = {
        { npc = 2046, map = 1429, x = 41.7, y = 65.7, name = "Andrew Krighton" },
        { npc = 1198, map = 1429, x = 83.3, y = 66, name = "Rallic Finn" },
        { npc = 1249, map = 1429, x = 25.2, y = 73.9, name = DE and "Rüstmeister Hudson" or "Quartermaster Hudson" },
        { npc = 1291, map = 1453, x = 62, y = 67.6, name = "Carla Granger" },
        { npc = 5509, map = 1453, x = 59.4, y = 33.9, name = "Kathrum Axehand" },
        { npc = 1312, map = 1453, x = 52.8, y = 75.2, name = "Ardwyn Cailen" },
    },
    -- [quest] = profession skill without which it cannot be finished (31 Dec 2026, Andreas: sent to Pomeroy too early); not cooking (96626)
    craft = { [97915] = 20, [97916] = 20, [97917] = 20, [97918] = 20, [97919] = 20, [97920] = 20, [97921] = 20, [97922] = 20, [97923] = 20, [97924] = 20, [97925] = 20 },
    -- where fighting is worth it when a level is missing (31 Dec 2026, tip by Andreas): { from level, to level, foe = up to level, ... }
    farm = { { 9, 10, foe = 9, map = 1429, x = 30.4, y = 64.8, npc = 116, name = DE and "Banditen der Defias in der Hütte beim Spiegelsee" or "Defias Bandits in the hut near Mirror Lake",
        tip = DE and "Zuerst die Gegner vor dem Haus, einen nach dem anderen. Drinnen steht manchmal Morgaine die Verschlagene (selten, Stufe 10): Sie kann einen guten Dolch dabeihaben. Ist sie besiegt, kommt sie nach etwa 25 Minuten wieder."
            or "First the enemies in front of the house, one at a time. Sometimes Morgaine the Sly is inside (rare, level 10): she can carry a good dagger. Once defeated she is back after about 25 minutes." } },
    luck = { 123 }, -- its start (Gold Pickup Schedule) drops from about 3 of 100 gnolls: nobody is sent to farm it (31 Dec 2026)
    strong = { 91740, 91746 }, -- what starts these is carried by an elite enemy that roams about: not alone and too early
    -- offered only with the item in your bag (31 Dec 2026, Andreas: Sergeant De Vries had no quest): need = what to buy, at = where it is made of it
    bring = { [91738] = { item = 247824, names = { "Thunder Applejack", "Donnerapfelschnaps" }, foe = 9,
        need = { 4536, 4, "Shiny Red Apple", "Glänzender roter Apfel" }, cost = 25,
        from = { { 66, "Tharynn Bouden", false, { 1429, 41.82, 67.16 } }, { 894, "Homer Stonefield", false, { 1429, 33.7, 83 } } },
        at = { { -562131, "Applejack Still", "Apfelschnapsbrenner", { 1429, 24.55, 58.04 } } } } },
    notes = { -- see 01-05_Northshire.lua
        -- by Andreas, 31 Dec 2026
        ["npc:906"] = { "He stands in the cellar of the inn in Goldshire.", "Er steht im Keller vom Gasthaus in Goldhain." }, -- Maximillian Crowe
        ["npc:5495"] = { "In the cellar of the tavern \"The Slaughtered Lamb\".", "Im Keller der Taverne \"Zum Geschlachteten Lamm\"." }, -- Ursula Deline
        ["npc:1431"] = { "The Gallina Winery is right by the canal.", "Das Weingut Gallina ist direkt am Kanal." }, -- Suzetta Gallina
        ["npc:267118"] = { "He stands in the harbor of Stormwind.", "Er steht im Hafen von Sturmwind." }, -- Gilbert Gray
        ["goal:1689.1"] = { "You find the summoning circle at the very bottom of the cellar.", "Ganz unten im Keller findest du den Beschwörungskreis." },
        ["npc:-562131"] = { "Defias bandits stand around it. The way up starts further east, at about 28, 59.", "Rundherum stehen Banditen der Defias. Der Weg hinauf beginnt weiter östlich, bei etwa 28, 59." },
        ["goal:97222.1"] = { "Up the stairs in the cheese shop, then put it down right at the top on the left, in front of the small wooden door.", "Im Käseladen die Treppe hoch und gleich oben links vor der kleinen Holztür ablegen." },
        ["goal:95998.1"] = { "Sit down at the fire (type /sit) and stay there for about a minute until you get the buff.", "Setz dich ans Feuer (/sit eingeben) und bleib etwa eine Minute sitzen, bis du den Buff bekommst." },
        ["goal:95998.2"] = { "Sit down at the fire (type /sit) and stay there for about a minute until you get the buff.", "Setz dich ans Feuer (/sit eingeben) und bleib etwa eine Minute sitzen, bis du den Buff bekommst." },
    },
    list =
    -- Elwynn. Goldshire
    [[ D91772 H96627 T95998 D95998 H95998 T96626 T97915 T97916 T97917 T97918 T97919 T97920 T97921 T97922 T97923 T97924 T97925
       H5623 T5624 D5624 H5624
       H91772 H54 T62 T91775 T47 T60 H2158 D96626 H96626 D97916 H97916 D97919 H97919 D97915 H97915 D97921 H97921
       D97924 H97924 D97922 H97922 D97920 H97920 T91751 ]] -- the farms in the south, almost without fighting
    .. [[ T106 T88 T85 H106 T111 H111 T107 H85 T86 D86@43,87 H86 T84 H84 T87 | ]] -- Goldshire and the lake east of it
    .. [[ H107 T112 T99127 T99143 D99127 H99127 T99128 D99128 D99143 D112 H99128 H99143 D97924 H97924 D97922 H97922 D97920 H97920 T99129 | ]] -- Goldshire, the farms and the Fargodeep Mine
    .. [[ H99129 T99130 H112 T114 T62 T91775 T47 T60 D99130.1@33,84 H114 D99130.2@41,87 | D62 D60@40,81 D47@40,81 D91775 D87 H87 | ]] -- Goldshire
    .. [[ H47 H99130 T99131 H99131 H62 T76 H91775 T91777 H60 T61 T1097 D97916 H97916 D97919 H97919 D97924 H97924 D97922 H97922 D97920 H97920
       T1638 T1685 T1860 T2205 T94774 T94792 D94792 H94792 T94863 D94863 H94863 T94864 D94864 H94864 T94793 H94793 ]]
    -- Stormwind, first time: errands, nobody to fight; class quests as soon as you are level 10
    .. [[ D97915 H97915 D97921 H97921 H61 T332 H332 T333 H333 T334 B95065 H334 T95065 D95065 H95065 T97220 H1097 T353 T399 H97918 H97923
       H1638 T1639 H1639 T1640 D1640 H1640 T1665 H1665 T1666 H1860 T1861 H2205 T2206 H94774 T94773 D94773 H94773 H1685 T1688
       S P H97220 T97222 D97222 H97222 | ]] -- Goldshire, the bridge, the wolves
    .. [[ L7 T40 H40 T35 T1097 H99131 T91725 T91723 T91753 D91751@67,61 H35 T37 T52 T91733 T83 D97925 H97925 T91732 T5545 | ]] -- the Jasperlode Mine and the tower
    .. [[ H37 T45 H45 T71 D91723@63,57 D91753@63,57 D91732 D76 D91777 T123@68,43 H91723 T91724 H91753 | ]] -- pumpkin patch, bears
    .. [[ D52.2@67,64 D83@70,80 D1688 H1666 T1667 H71 T39 H83 H91732 | ]] -- Goldshire, then Stormwind with the class quests
    .. [[ H39 T59 H76 T239 T109 H123 T147 H91751 T1097 D97916 H97916 D97919 H97919 D97924 H97924 D97922 H97922 D97920 H97920 H91777
       T1638 T1685 T1860 T2205 T94774 T94792 D94792 H94792 T94863 D94863 H94863 T94864 D94864 H94864 T94793 H94793 T2998 D97915 H97915 D97921 H97921
       T332 H332 T333 H333 T334 B95065 H334 T95065 D95065 H95065 T97220 H97917 D97917 D97918 H97918 D97923 H97923 H1097 T353
       H97220 T97222 D97222 H97222 T399
       H1638 T1639 H1639 T1640 D1640 H1640 T1665 H1665 T1666 H1685 T1688 H1860 T1861 H2205 T2206 H94774 T94773 D94773 H94773
       H1688 T1689 D1689 H1689 S P K95771.1 K95771.2 H2998 T1642 H1642 T1643 H1643 T1644 | ]] -- the east, second time: the forest, the river, Eastvale
    .. [[ L9 D91725@67,41 H91725 T46 T91733 D91724@74,51 D52.1@79,62 D5545 H5545 H59 D91733.2 D91733.1 D91733.3 D147 D1688 D46@77,84 T91740@76,84 H91740
       H91733 H46 H52 H91724 T91746@74,40 H91746 | ]] -- south and west
    .. [[ D88 H88 A91738 D1644@40,80 D2206 H1666 T1667 K95771.3 T95771 H95771 H239 T11 T176 D11@26,89 T123 H11 V91738 T91738 D91738@25,58 H91738 | D176 H123 T147 H176 D147 H147 D1861
       D1667 H1667 D1688 H1688 T1689 D1689 H1689 H2206 H1861
       H1644 T1780 H1780 T1781 H1781 T1786 D1786 H1786 T1787 D1787@74,51 H1787 T1788 H1788 ]],
})
