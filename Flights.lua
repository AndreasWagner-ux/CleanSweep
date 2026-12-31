-- CleanSweep [Forever] - flight masters (31 Dec 2026, Andreas: flight points whenever possible).
-- Places from QuestieDB (https://github.com/Questie/QuestieDB), GPLv3.
-- License: GPL-3.0-or-later

local ADDON, ns = ...

-- of the Alliance: { npc, map, x, y, name }
local LIST = {
    { 352, 1453, 71.29, 72.23, "Dungar Longdrink" }, { 523, 1436, 56.55, 52.64, "Thor" }, { 931, 1433, 25.5, 59.41, "Ariena Stormfeather" },
    { 2409, 1431, 77.49, 44.29, "Felicia Maline" }, { 1573, 1455, 55.5, 47.74, "Gryth Thurden" }, { 1572, 1432, 33.94, 50.95, "Thorgrum Borrelson" },
    { 1571, 1437, 9.49, 59.69, "Shellei Brondir" }, { 2299, 1428, 84.33, 68.33, "Borgus Stoutarm" }, { 2432, 1424, 49.34, 52.27, "Darla Harris" },
    { 2835, 1417, 45.73, 46.1, "Cedrik Prose" }, { 2859, 1434, 27.53, 77.79, "Gyll" }, { 2941, 1427, 37.94, 30.86, "Lanie Reed" },
    { 8018, 1425, 11.07, 46.15, "Guthrum Thunderfist" }, { 8609, 1419, 65.54, 24.34, "Alexandra Constantine" },
    { 12596, 1422, 42.92, 85.06, "Bibilfaz Featherwhistle" }, { 12617, 1423, 71.81, 49.6, "Khaelyn Steelwing" },
    { 3838, 1438, 58.4, 94.02, "Vesprystus" }, { 3841, 1439, 36.34, 45.58, "Caylais Moonfeather" }, { 4267, 1440, 34.41, 47.99, "Daelyshia" },
    { 4319, 1444, 89.5, 45.85, "Thyssiana" }, { 8019, 1444, 30.24, 43.25, "Fyldren Moonfeather" }, { 4321, 1445, 67.48, 51.3, "Baldruc" },
    { 4407, 1442, 36.44, 7.18, "Teloren" }, { 6706, 1443, 64.66, 10.54, "Baritanas Skyriver" }, { 7823, 1446, 51.01, 29.34, "Bera Stonehammer" },
    { 10897, 1450, 48.1, 67.34, "Sindrayl" }, { 11138, 1452, 62.33, 36.61, "Maethrya" }, { 12577, 1447, 11.9, 77.59, "Jarrodenus" },
    { 12578, 1448, 62.49, 24.24, "Mishellena" }, { 15177, 1451, 50.58, 34.45, "Cloud Skydancer" },
}
ns.FLY = {}
for i, e in ipairs(LIST) do ns.FLY[i] = { npc = e[1], map = e[2], x = e[3], y = e[4], name = e[5] } end

-- do you know the flight point? Only what was seen counts (C().fly). What the map of the game says about it is not reliable: it
-- called Stormwind known although Dungar had never been visited (31 Dec 2026, Andreas: the first one has to be visited too)
function ns.CanFly(f)
    local c = ns.C()
    return c.fly and c.fly[f.npc] or false
end
-- the flight map is open or a new flight point was learned: whoever stands beside you is known, and all you could fly to
function ns.AtTaxi()
    local c = ns.C()
    c.fly = c.fly or {}
    local pc, px, py = ns.PlayerWorld()
    for _, f in ipairs(ns.FLY) do if ns.Dist(f, pc, px, py) < 40 then c.fly[f.npc] = true end end
    pcall(function()
        local reach, S = {}, Enum.FlightPathState
        for _, n in ipairs(C_TaxiMap.GetAllTaxiNodes(GetTaxiMapID())) do if n.state == S.Current or n.state == S.Reachable then reach[n.nodeID] = true end end
        for _, f in ipairs(ns.FLY) do
            for _, n in ipairs(C_TaxiMap.GetTaxiNodesForMap(f.map)) do
                local x, y = n.position:GetXY()
                if reach[n.nodeID] and math.abs(x * 100 - f.x) < 3 and math.abs(y * 100 - f.y) < 3 then c.fly[f.npc] = true end
            end
        end
    end)
end

local NEAR = 300 -- yards: an unknown flight point this near is worth the way
function ns.NewFlight(pc, px, py)
    local best, bestD
    for _, f in ipairs(ns.FLY) do
        local d = ns.Dist(f, pc, px, py)
        if d < NEAR and (not bestD or d < bestD) and not ns.CanFly(f) then best, bestD = f, d end
    end
    return best
end

-- from where to where is it faster than on foot? Counted in yards on foot: no way is straight (1.2), a gryphon is about four
-- times as fast, and talking to the flight master takes a moment
local FAR, FOOT, AIR, TALK, GAIN = 800, 1.2, 0.3, 100, 0.75
function ns.Flight(place, dist, pc, px, py)
    if dist < FAR or dist >= 1e5 then return end
    local limit, a, b = dist * FOOT * GAIN, nil, nil
    local known = {}
    for _, f in ipairs(ns.FLY) do if ns.CanFly(f) then known[#known + 1] = f end end
    if #known < 2 then return end
    for _, f in ipairs(known) do
        local to = ns.Dist(f, pc, px, py)
        if to * FOOT < limit then
            for _, t in ipairs(known) do
                if t ~= f then
                    local cost = to * FOOT + TALK + ns.DistFrom(t, f) * AIR + ns.DistFrom(place, t) * FOOT
                    if cost < limit then limit, a, b = cost, f, t end
                end
            end
        end
    end
    return a, b
end
