-- CleanSweep [Forever] - Loch Modan: the way through the zone, written by hand. What the letters mean stands in Plan.lua.
-- License: GPL-3.0-or-later

local ADDON, ns = ...
local DE = ns.DE

ns.AddZone({
    area = 38, map = 1432, name = "Loch Modan",
    top = 17, from = 16, to = 19,
    away = true, -- no class trainers here but for hunters
    also = { [1455] = true }, -- what leads to Ironforge belongs to the way here
    inn = { map = 1432, x = 35.53, y = 48.4, npc = 6734, name = DE and "Gastwirt Hearthstove" or "Innkeeper Hearthstove",
        town = DE and "nach Thelsamar" or "Thelsamar", place = "Thelsamar",
        names = { ["Thelsamar"] = true, ["Stoutlager Inn"] = true } },
    shops = {
        { npc = 167, map = 1432, x = 34, y = 46.5, name = "Morhan Coppertongue" },
        { npc = 1362, map = 1432, x = 24.1, y = 18.2, name = "Gothor Brumn" },
        { npc = 222, map = 1432, x = 42.9, y = 9.9, name = "Nillen Andemar" },
        { npc = 1214, map = 1432, x = 64.8, y = 66.1, name = "Aldren Cordon" },
        { npc = 954, map = 1432, x = 82.7, y = 64.1, name = "Kat Sampson" },
    },
    craft = { [1578] = 35, [86776] = 65 }, -- copper chain belts, smelting bronze
    far = { [161] = 24 }, -- leads to Dun Modr in the Wetlands, past enemies up to level 30: kept until this level
    timed = { [86667] = "to", [257] = true, [258] = true }, -- the clock runs: nothing else in between ("to" = only once you have it)
    notes = { -- see 01-05_Northshire.lua; dangers and places that are hard to find (1 Jan 2027)
        ["npc:1356"] = { "In the library of the Hall of Explorers.", "In der Bibliothek der Halle der Forscher." }, -- Prospector Stormpike
        ["npc:1093"] = { "He stands on the dam, about in the middle.", "Er steht auf dem Damm, etwa in der Mitte." }, -- Hinderweir
        ["npc:1684"] = { "On the shore northeast of Thelsamar.", "Am Ufer nordöstlich von Thelsamar." }, -- Khara Deepwater
        ["npc:1073"] = { "The way leads through Dun Algaz and the whole Wetlands. Dark Iron Dwarves stand near Dun Modr.", "Der Weg führt durch Dun Algaz und das ganze Sumpfland. Bei Dun Modr stehen Dunkeleisenzwerge." }, -- Ashlan Stonesmirk
        ["goal:86667.1"] = { "Fill the jar with snow where it lies outside the pass. It melts after about ten minutes: take it straight to Norric in the north.", "Füll das Gefäß dort mit Schnee, wo er vor dem Pass liegt. Er schmilzt nach etwa zehn Minuten: Bring ihn sofort zu Norric in den Norden." },
        ["goal:86585.1"] = { "Raise the banner near Mountaineer Ylva, then the trogg comes to you. Only with full health.", "Stell das Banner bei Gebirgsjägerin Ylva auf, dann kommt der Trogg zu dir. Nur mit vollem Leben." },
        ["goal:217.1"] = { "Grawmug stands with his two guards: lure them out one by one.", "Grawmug steht mit seinen zwei Wachen zusammen: Lock sie einzeln heraus." },
        ["goal:307.1"] = { "The crates stand in the Silver Stream Mine. The kobolds come several at a time.", "Die Kisten stehen in der Mine. Die Kobolde kommen zu mehreren." },
        ["goal:257.1"] = { "You have 15 minutes from the moment you take the quest.", "Du hast 15 Minuten, sobald du die Quest annimmst." },
        ["goal:258.1"] = { "You have 12 minutes from the moment you take the quest.", "Du hast 12 Minuten, sobald du die Quest annimmst." },
        ["goal:297.1"] = { "Two rare, strong troggs can be here: Boss Galgosh (22) and Magosh (21). Stay away from them.", "Zwei seltene, starke Troggs können hier sein: Boss Galgosh (22) und Magosh (21). Geh ihnen aus dem Weg." },
        ["goal:309.1"] = { "Talk to Miran when you are rested. Stay beside him: Dark Iron Dwarves attack on the way.", "Sprich ausgeruht mit Miran. Bleib dicht bei ihm: Unterwegs greifen Dunkeleisenzwerge an." },
        ["goal:1578.1"] = { "You make them yourself at the anvil, or look in the auction house.", "Die stellst du selbst am Amboss her oder du schaust im Auktionshaus." },
        ["goal:1578.2"] = { "You make them yourself at the anvil, or look in the auction house.", "Die stellst du selbst am Amboss her oder du schaust im Auktionshaus." },
        ["goal:86776.1"] = { "You smelt bronze from copper and tin at a forge, or look in the auction house.", "Bronze schmilzt du an einer Schmiede aus Kupfer und Zinn oder du schaust im Auktionshaus." },
        ["goal:271.1"] = { "Ol' Sooty walks around in the hills south of Thelsamar.", "Old Sooty streift durch die Hügel südlich von Thelsamar." },
        ["goal:256.1"] = { "At the very back of the ogre camp, behind many elite ogres.", "Ganz hinten im Lager der Oger, hinter vielen Elite-Ogern." },
    },
    list =
    -- Loch Modan (1 Jan 2027). What starts in Ironforge, then Thelsamar
    [[ T2039 T1578 D1578 | T416 T418 T1339 T436 T86667 T86776 T255 T256 | ]]
    -- the southern guard tower and the trogg valley
    .. [[ D418@30,50 T224 T267 H1578 D224@31,75 D267@31,75 | H224 H267 T237 | D237@31,84 T86585 D86585 | H237 H86585 T263 | D263@36,91 | H263 T217 | ]]
    -- snow from the pass, straight to the north; the dam, Algaz Station, the Silver Stream Mine, the shore
    .. [[ D86667 H86667 | T250 H250 T199 H199 T161 | H353 H1339 T307 T1338 | D307 D416@36,22 | H307 | T86614 H86614 H416 H418 | ]]
    -- the excavation, the Farstrider Lodge, the east shore and the island
    .. [[ H436 T297 T298 T86613 T385 T86758 T257 | D257@77,60 | H257 T258 | D258@75,46 | H258 T271 | H2039 T2038 D385@58,37 D86758 | D2038 | H2038 |
       H385 H86758 | D297 D86613 | H297 H86613 | ]]
    -- with the gryphon to Ironforge and back, the escort
    .. [[ H298 T301 | H301 T302 | H302 T273 | H273 T454 H454 T309 D309 H309 | T217 D217 H217 | D86776 H86776 | ]]
    -- with others or later, at last Stormwind, from where the next zone begins
    .. [[ D271 H271 T531 H531 D255 D256 H255 H256 H161 T274 H274 T278 D278 H278 T280 H280 T283 H283 | H1338 ]],
})
