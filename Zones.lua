-- CleanSweep [Forever] - the zones. Every zone stands for itself (31 Dec 2026, Andreas) and has two files: its way (13-17_Westfall.lua)
-- and its quests (13-17_WestfallQuests.lua, generated). The numbers are the levels (1 Jan 2027, Andreas). A new zone = these two files in the TOC.
-- License: GPL-3.0-or-later

local ADDON, ns = ...

ns.ZONES, ns.QUESTS, ns.INNS, ns.SHOPS = {}, {}, {}, {}
ns.FOE, ns.KIND, ns.HUNT, ns.NOTES = {}, {}, {}, {}

function ns.AddZone(z)
    ns.ZONES[#ns.ZONES + 1] = z
    ns.INNS[#ns.ZONES] = z.inn
    for k, v in pairs(z.notes or {}) do ns.NOTES[k] = v end
    for _, s in ipairs(z.shops or {}) do ns.SHOPS[#ns.SHOPS + 1] = s end
end
function ns.ZoneIndex(area)
    for i, z in ipairs(ns.ZONES) do if z.area == area then return i end end
end

-- area = the zone; quests: [questId] = { n = name, d = German name, lv = needed level, ql = quest level,
--   class = class mask, skill = { skill line, value }, group = needs a group, any = { one of these first },
--   all = { all of these first }, ex = { only one of these and this }, crumbs = { these only lead here }, from = targets,
--   loot = item that starts it, to = targets, obj = { { "monster" | "object" | "item" | "event", targets ... }, ... } }
-- target = { npcId (object: -id), name, German name, { uiMapId, x, y, x, y, ... }, ... }
-- foe: level of the enemies at a goal: ["quest.goal"], ["quest.goal@x,y"] = that group of the list
-- kind: [npc] = highest level, where several kinds of enemies carry the same thing
-- hunt: enemies to gain a level with: { npc, name, German name, { map, x, y, ... }, level = highest level }
function ns.AddQuests(area, quests, foe, kind, hunt)
    local i = ns.ZoneIndex(area)
    local z = ns.ZONES[i]
    for id, q in pairs(quests) do q.zone = i; ns.QUESTS[id] = q end
    for k, v in pairs(foe) do ns.FOE[k] = v end
    for k, v in pairs(kind) do ns.KIND[k] = v end
    for _, h in ipairs(hunt) do ns.HUNT[#ns.HUNT + 1] = h end
    for _, id in ipairs(z.strong or {}) do ns.QUESTS[id].strong = true end
    for _, id in ipairs(z.luck or {}) do ns.QUESTS[id].luck = true end
    for id, skill in pairs(z.craft or {}) do ns.QUESTS[id].craft = skill end
    for id, b in pairs(z.bring or {}) do ns.QUESTS[id].bring = b end
    for id, t in pairs(z.timed or {}) do ns.QUESTS[id].timed = t end
    for id, lv in pairs(z.far or {}) do ns.QUESTS[id].far = lv end
    for id, lv in pairs(z.hard or {}) do ns.QUESTS[id].hard = lv end
end
