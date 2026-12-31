-- CleanSweep [Forever] - the plan: which quests belong to the zone, how far they are and what is next.
-- The way is a fixed list for every zone (LIST below).
-- License: GPL-3.0-or-later

local ADDON, ns = ...
local TX, DE = ns.TX, ns.DE
local floor = math.floor

local P = {}
ns.Plan = P

local CLASSBIT = { WARRIOR = 1, PALADIN = 2, HUNTER = 4, ROGUE = 8, PRIEST = 16, SHAMAN = 64, MAGE = 128, WARLOCK = 256, DRUID = 1024 }
local MYCLASS = CLASSBIT[select(2, UnitClass("player"))] or 0
local function Has(mask, bit) return bit > 0 and floor(mask / bit) % 2 == 1 end

local STONEFAR, STONENEAR = 600, 250 -- yards: hearthstone when the target is this far and this near to the inn
local LAST = 2e8         -- cost of a quest that leads out of the zone: after everything else
local LATER = 900        -- seconds a quest stays put off with "Later"

------------------------------------------------------------
-- Which quests are for this character
------------------------------------------------------------
-- where it starts: 0 = in the zone, 1 = Stormwind, 2 = farther away
local function Far(q)
    local best = 2
    for _, t in ipairs(q.from or {}) do
        for k = 4, #t do
            local m = t[k][1]
            if m == ns.ZONES[q.zone].map then return 0 elseif m == 1453 then best = 1 end
        end
    end
    return best
end
local function Contains(list, id)
    for _, v in ipairs(list or {}) do if v == id then return true end end
end
-- the level a quest needs; one that its giver did not offer waits until the next level (C().no = { [quest] = level then })
local function LevelOf(id, q)
    local no = ns.C().no and ns.C().no[id]
    return no and ns.Level() <= no and math.max(q.lv, no + 1) or q.lv
end
P.LevelOf = LevelOf
-- class quests of other peoples (Ironforge, Darnassus) are not for a human
for id, q in pairs(ns.QUESTS) do q.foreign = q.class and q.from and not ns.SECRETS[id] and Far(q) == 2 or nil end
local function Mine(q) return not q.class or Has(q.class, MYCLASS) and not q.foreign end

-- a quest that you cannot get any more or that another one stands for
local gone, busy = {}, {}
local function Gone(id)
    if gone[id] ~= nil then return gone[id] end
    local q = ns.QUESTS[id]
    if not q or busy[id] then return false end
    if ns.Done(id) or ns.On(id) then gone[id] = false return false end
    busy[id] = true
    local r = not Mine(q)
    -- only one of them: another one is done or taken; of two equal ones the nearer one counts
    for _, o in ipairs(not r and q.ex or {}) do
        local e = ns.QUESTS[o]
        if ns.Done(o) or ns.On(o) then r = true
        elseif e and Mine(e) and Contains(e.ex, id) then
            local a, b = Far(e), Far(q)
            if a < b or a == b and o < id then r = true end
        end
        if r then break end
    end
    -- everything that leads to it is gone
    if not r and q.any then
        r = true
        for _, o in ipairs(q.any) do
            if ns.Done(o) or ns.On(o) or not ns.QUESTS[o] or not Gone(o) then r = false break end
        end
    end
    for _, o in ipairs(not r and q.all or {}) do
        if ns.QUESTS[o] and not ns.Done(o) and Gone(o) then r = true break end
    end
    -- it only sends you to the giver of another quest that is under way already
    if not r then
        for _, o in ipairs(ns.crumbOf[id] or {}) do if ns.Done(o) or ns.On(o) then r = true break end end
    end
    busy[id] = nil
    gone[id] = r
    return r
end

-- 30 Dec 2026 (Andreas): group quests belong to the way. Taken when it fits, done only with a real chance:
-- alone two levels above the quest, with others earlier. Until then you keep them.
local function NeedLevel(q)
    local n = GetNumGroupMembers and GetNumGroupMembers() or 0
    return q.ql + (n >= 3 and -2 or n == 2 and 0 or 2)
end
local function Chance(q) return not q.group or ns.Level() >= NeedLevel(q) end

-- it only comes after a group quest that has to wait
local function Behind(id, seen)
    local q = ns.QUESTS[id]
    if not q then return false end
    seen = seen or {}
    if seen[id] then return false end
    seen[id] = true
    local function Blocks(o)
        local p = ns.QUESTS[o]
        if not p or ns.Done(o) or Gone(o) or ns.On(o) and ns.Ready(o) then return false end
        return not Chance(p) or not ns.On(o) and Behind(o, seen)
    end
    local n, g = 0, 0
    for _, o in ipairs(q.any or {}) do
        if ns.Done(o) then n = 0 break end
        if ns.QUESTS[o] and not Gone(o) then n = n + 1; if Blocks(o) then g = g + 1 end end
    end
    if n > 0 and g == n then return true end
    for _, o in ipairs(q.all or {}) do if Blocks(o) then return true end end
    return false
end

-- done, ready (hand it in), active, open (take it), locked (something else first), level (soon), later (much higher level),
-- skill (profession missing), wait (taken, but too strong alone), group (only after such a quest); nil = not for you
function P.State(id)
    local q = ns.QUESTS[id]
    if not q or not Mine(q) then return nil end
    if ns.Done(id) then return "done" end
    if ns.On(id) then return ns.Ready(id) and "ready" or Chance(q) and "active" or "wait" end
    if Gone(id) or not q.from and not q.loot then return nil end
    if q.skill and not ns.WantsProf(q.skill[1]) then return nil end
    if Behind(id) then return "group" end
    if q.lv > ns.ZONES[q.zone].top and q.lv > ns.Level() then return "later" end
    local one = not q.any
    for _, o in ipairs(q.any or {}) do if ns.Done(o) then one = true break end end
    if not one then return "locked" end
    for _, o in ipairs(q.all or {}) do if not ns.Done(o) and not (ns.QUESTS[o] and Gone(o)) then return "locked" end end
    -- the quest that sends you here comes first, afterwards you would not get it any more
    for _, o in ipairs(q.crumbs or {}) do
        local c = ns.QUESTS[o]
        if c and not ns.Done(o) and not Gone(o) and c.lv <= ns.Level() then
            local s = P.State(o)
            if s == "ready" or s == "active" or s == "open" or s == "locked" then return "locked" end
        end
    end
    if LevelOf(id, q) > ns.Level() then return "level" end
    if q.skill and ns.Skill(q.skill[1]) < q.skill[2] then return "skill" end
    return "open"
end

P.NeedLevel = NeedLevel

------------------------------------------------------------
-- Steps
------------------------------------------------------------
local function Points(targets, first)
    local out = {}
    for i = first or 1, #(targets or {}) do
        local t = targets[i]
        for k = 4, #t do
            local m = t[k]
            for n = 2, #m, 2 do
                out[#out + 1] = { npc = t[1], map = m[1], x = m[n], y = m[n + 1], name = DE and t[3] or t[2] }
            end
        end
    end
    return out
end
-- the places of a quest do not change: made once
local pointCache = {}
local function Cached(id, key, targets, first)
    local k = id .. key
    if not pointCache[k] then pointCache[k] = Points(targets, first) end
    return pointCache[k]
end

-- 30 Dec 2026 (Andreas: kobold tracks): what was clicked is no target any more for a while
local USED = 300 -- seconds
local used, had = {}, {}
local pc, px, py -- the player, read once for every plan
local function Progress(key, have, points)
    if had[key] and have and have > had[key] then
        for _, p in ipairs(points) do if ns.Dist(p, pc, px, py) < 40 then used[p] = time() end end
    end
    had[key] = have
end

-- the goals of a quest that are still open: { text, points, have, need }
-- all = the finished ones too
local function Goals(id, q, all)
    local out, count = {}, {}
    for i, o in ipairs(ns.Objectives(id)) do
        local kind = o.type or "?"
        count[kind] = (count[kind] or 0) + 1
        if not o.finished or all then
            local at, n = nil, 0
            for j, d in ipairs(q.obj or {}) do
                if d[1] == kind then
                    n = n + 1
                    if n == count[kind] then at = j break end
                end
            end
            at = at or q.obj and q.obj[i] and i
            local points = at and Cached(id, "o" .. at, q.obj[at], 2) or {}
            if at and q.obj[at][1] == "object" and not o.finished then Progress(id .. ":" .. i, o.numFulfilled, points) end
            out[#out + 1] = {
                at = at, text = o.text ~= "" and o.text or nil, have = o.numFulfilled, need = o.numRequired, index = i, finished = o.finished or nil,
                points = points,
            }
        end
    end
    return out
end

-- 30 Dec 2026 (Andreas): books that teach a gathering profession, one of them is the reward for "Rascally Rodents",
-- and the tools without which skinning and mining do not work
local BOOKS = { [393] = 247846, [182] = 247841, [186] = 247840 }
local BOOKNAME = { [393] = { "Pelt Collecting for Beginners", "Pelzjagd für Anfänger" }, [182] = { "Wild Harvest" }, [186] = { "Mining for Dummies" } }
local BOOKQUEST = 91743
local TOOLS = { [393] = 7005, [186] = 2901 }
local TOOLNAME = { [393] = { "Skinning Knife", "Kürschnermesser" }, [186] = { "Mining Pick", "Spitzhacke" } }
local TOOLCOST = 10 -- copper
local SELLERS = {
    { 152, "Brother Danil", "Bruder Danil", { 1429, 47.49, 41.56 } }, { 66, "Tharynn Bouden", false, { 1429, 41.82, 67.16 } },
    { 1250, "Drake Lindgren", false, { 1429, 83.31, 66.69 } },
}
-- the junior trainers sell the tool of their profession too
local JUNIOR = { [393] = { 247227, "Riley Peltskinner", false, { 1429, 46.96, 39.92 } }, [186] = { 247226, "Kelsey Fargo", false, { 1429, 47.18, 32.16 } } }
local sellers = {}
local function Sellers(line)
    if not sellers[line] then
        sellers[line] = Points({ SELLERS[1], SELLERS[2], SELLERS[3], JUNIOR[line] })
    end
    return sellers[line]
end
local function Count(item)
    local fn = (C_Item and C_Item.GetItemCount) or GetItemCount
    local ok, n = pcall(fn, item)
    return ok and tonumber(n) or 0
end
local function ItemName(item, names)
    local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local ok, n = pcall(fn, item)
    return ok and type(n) == "string" and n or DE and names[2] or names[1]
end

-- the profession the book from Brother Paxton should teach: the first one you want and do not have yet
local function BookFor()
    for _, line in ipairs({ 393, 182, 186 }) do
        local want, p = ns.WantsProf(line)
        if want and p and ns.Skill(line) == 0 then return line, p end
    end
end

local function Near(points)
    local best, bestD
    for _, p in ipairs(points) do
        local d = ns.Dist(p, pc, px, py)
        if used[p] and time() - used[p] < USED then d = d + 1e5 end
        if not bestD or d < bestD then best, bestD = p, d end
    end
    if bestD and bestD >= 1e5 and bestD < 1e6 then bestD = bestD - 1e5 end
    return best, bestD or 1e7
end

local function Step(list, kind, id, points, extra)
    local p, d = Near(points)
    local s = { kind = kind, quest = id, place = p, dist = d, cost = d, points = points }
    for k, v in pairs(extra or {}) do s[k] = v end
    s.key = kind .. ":" .. (id or s.prof and s.prof.key or "") .. ":" .. (s.index or "")
    list[#list + 1] = s
    return s
end

------------------------------------------------------------
-- The list (30 Dec 2026, Andreas: sent all over the place, and after a death somewhere else)
-- One fixed order for every zone, written by hand. The next step only depends on what is done, never on where you
-- stand: death, a way to the vendor or /reload change nothing. T = take, D = do, H = hand in, K = clue; D47@40,81 = the group of
-- enemies near these coordinates; L7 = not further before level 7. Class quests and professions of others are left out by
-- themselves. What is missing in the list is done at the next stop beside it, or at the end.
------------------------------------------------------------
local LIST = {
    -- Northshire
    [[ T783 H783 T7 T5261 H5261 T33 D7 T91741 H91741 T92124 H92124 T91743 H7
       T3100 T3101 T3102 T3103 T3104 T3105 T92479 T15 T18 D33 H33 H3100 H3101 H3102 H3103 H3104 H3105 T1598 D91743 D15
       H91743 T91745 H15 T21 H92479 D1598 D18 H1598 H18 T3903 T6 H3903 T3904 D3904 D6 H3904 T3905 H3905 H6
       D21 H91745 T91752 H21 T54 T96627 D91752 H91752 T91758 H91758 T91772 T2158 ]],
    -- Elwynn. Goldshire
    [[ D91772 H96627 T95998 D95998 H95998 T96626 T97915 T97916 T97917 T97918 T97919 T97920 T97921 T97922 T97923 T97924 T97925
       H5623 T5624 D5624 H5624
       H91772 H54 T62 T91775 T47 T60 H2158 D96626 H96626 D97916 H97916 D97919 H97919 D97915 H97915 D97921 H97921
       ]] -- the lake east of it
    .. [[ T99127 T99143 T91751 D97924 H97924 D97922 H97922 D97920 H97920 D99127 H99127 T99128 D99128 D99143 H99128 H99143 T99129
       H99129 T99130 ]] -- the farms in the south and the Fargodeep Mine
    .. [[ T106 T88 T85 H106 T111 D99130.1@33,84 H111 T107 H85 T86 D86@43,87 D99130.2@41,87 H86 T84 H84 T87
       D62 D60@40,81 D47@40,81 D91775 D87 H87 ]] -- Goldshire
    .. [[ H47 H99130 T99131 H62 T76 H91775 T91777 T40 H40 T35 H60 T61 H107 T112 T99143 H99131 D112 ]] -- the east, first time: Tower of Azora, the bridge, Eastvale, Rolf
    .. [[ L7 T91725 T91723 T91753 H35 T37 T52 T91733 T83 D97925 H97925 T91732 T5545 D5545 H5545 H37 T45 H45 T71
       D52.1@79,62 D52.2@67,64 H52 H71 T39 ]] -- the Jasperlode Mine, the tower and the north
    .. [[ D91732 D91723@63,57 D91753@63,57 D76 D91777 H91723 T91724 H91753 D91751@67,61 D91724@74,51 D91725@67,41 T123@68,43 T91746@74,40
       H91725 H91724 H91751 H91746 ]] -- Goldshire
    .. [[ H112 T114 H39 T59 H76 T239 T109 H123 T147 T1097 ]] -- the east, second time: the pumpkin patch, the river, Eastvale
    .. [[ L9 T46 D88 D147 D83@70,80 D91733.2 D91733.1 D91733.3 D46@77,84 T91740@76,84 H91740 H59 H83 H91732 H91733 H46 H147 ]]
    -- Northshire once more, then Stormwind with the class quests
    .. [[ T1638 T1685 T1860 T2205 T94774 T94792 D94792 H94792 T94863 D94863 H94863 T94864 D94864 H94864 T94793 H94793 T2998
       H91777 H61 H97917 D97917 D97918 H97918 D97923 H97923 H1097
       H1638 T1639 H1639 T1640 D1640 H1640 T1665 H1665 T1666 H1685 T1688 H1860 T1861 H2205 T2206 H94774 T94773 D94773 H94773
       K95771.1 K95771.2 H2998 T1642 H1642 T1643 H1643 T1644 ]] -- south and west
    .. [[ H114 H88 D1644@40,80 D2206 K95771.3 T95771 H95771 H239 T11 T91738 T176 D11@26,89 D176 H11 D1861 D91738@25,58 H91738 H176
       H1666 T1667 D1667 H1667 D1688 H1688 T1689 D1689 H1689 H2206 H1861
       H1644 T1780 H1780 T1781 H1781 T1786 D1786 H1786 T1787 D1787@74,51 H1787 T1788 H1788 ]],
}
local KIND = { T = "from", D = "obj", H = "to" }
local lists = {}
local function Between(p, x, y) return math.abs(p.x - x) < 6 and math.abs(p.y - y) < 7 end
local function List(zi)
    if lists[zi] or not LIST[zi] then return lists[zi] end
    local l = {}
    for c, id, rest in LIST[zi]:gmatch("([TDHLK])(%d+)([%d%.@,]*)") do
        id = tonumber(id)
        local q = ns.QUESTS[id]
        if c == "L" then l[#l + 1] = { level = id }
        elseif c == "K" then -- a clue of a hidden quest
            local n = tonumber(rest:match("%d+"))
            l[#l + 1] = { kind = "clue", quest = id, index = n, points = { ns.SECRETS[id].steps[n] }, key = "clue:" .. id .. ":" .. n }
        elseif q then
            local only, x, y = tonumber(rest:match("^%.(%d+)")), rest:match("@(%d+),(%d+)")
            local function Add(targets, key, index, first)
                local all = Cached(id, key, targets, first)
                local pts = all
                if x then
                    pts = {}
                    for _, p in ipairs(all) do if Between(p, tonumber(x), tonumber(y)) then pts[#pts + 1] = p end end
                    if #pts == 0 then pts = all end
                end
                l[#l + 1] = { kind = KIND[c], quest = id, index = index, points = pts, key = KIND[c] .. ":" .. id .. ":" .. (index or "") }
            end
            if c == "T" then Add(q.from, "f")
            elseif c == "H" then Add(q.to, "t")
            else for i, o in ipairs(q.obj or {}) do if not only or only == i then Add(o, "o" .. i, i, 2) end end end
        end
    end
    lists[zi] = l
    return l
end
-- is this entry of the list still to be done?
local function Pending(e)
    if e.level then return ns.Level() < e.level end
    local st = P.State(e.quest)
    if not st or st == "done" or st == "later" or st == "skill" or st == "wait" or st == "group" then return false end
    if e.kind == "from" then return not ns.On(e.quest) and not (ns.SECRETS[e.quest] and st == "open") end
    if e.kind == "clue" then return st == "open" and e.index >= (select(2, ns.Clue(e.quest)) or 1) end
    if e.kind == "to" or not ns.On(e.quest) then return true end
    if st == "ready" then return false end
    for _, g in ipairs(Goals(e.quest, ns.QUESTS[e.quest])) do if g.index == e.index then return true end end
    return false
end
local function Beside(a, b)
    for _, p in ipairs(a) do for _, o in ipairs(b) do if ns.DistFrom(p, o) < 120 then return true end end end
    return false
end
-- the place of a step in the list; what lies behind you comes at the next stop beside it, else at the end
local function Rank(l, s, from)
    local at
    for i, e in ipairs(l) do
        if e.key == s.key then
            at = at or i
            if i >= from then s.entry = e return i end
        end
    end
    if at then s.entry = l[at] end
    if s.kind ~= "obj" and s.points and #s.points > 0 then
        for i = from, #l do
            local e = l[i]
            if e.kind and e.kind ~= "obj" and not (e.kind == "from" and ns.QUESTS[e.quest].loot) and #e.points > 0 and Pending(e) and Beside(e.points, s.points) then return i - 0.5 end
        end
    end
    return at and 1000 + at or 3000 + math.min(s.dist, 9000) / 10
end

local AREA = 180 -- yards around you or the goal: what can be had there is listed
local HUB = 80 -- yards: people this near are visited first
local current -- the step being done
local held -- { key, place }: where the arrow points; it does not jump

-- { zone, title, done, total, now, here, area, later = n, group = n, finished, list = { { id, state }, ... } }
function P.Make()
    -- dead: nothing of the way changes, only back to the body
    local body = ns.Body()
    if body ~= nil and P.last then
        local old = P.last.now and P.last.now.kind ~= "corpse" and P.last.now or P.last.alive
        P.last = { zone = P.last.zone, title = P.last.title, done = P.last.done, total = P.last.total, later = P.last.later, group = P.last.group,
            list = P.last.list, take = P.last.take, alive = old,
            now = { kind = "corpse", key = "corpse", place = body or nil } }
        return P.last
    end
    wipe(gone)
    pc, px, py = ns.PlayerWorld()
    local level, now = ns.Level(), time()
    local zi = ns.C().zone or 1
    if zi > #ns.ZONES then zi = #ns.ZONES end
    local zone = ns.ZONES[zi]
    local plan = { zone = zi, title = ns.AreaName(zone.area), done = 0, total = 0, later = 0, group = 0, list = {}, take = {} }
    local steps, wait, needSkill, here = {}, nil, {}, {}
    local passing = {}
    local inside -- the level the next quest inside of the zone waits for
    for id, q in pairs(ns.QUESTS) do
        if q.zone <= zi then
            local st = P.State(id)
            if st then
                -- what leads out of the starting area is taken there and done in the next zone
                local mine = q.zone == zi or q.out and q.zone == zi - 1
                here[id] = mine
                local open = st ~= "done" and st ~= "later" and st ~= "group"
                -- a quest that leads out of the zone is done here once you have it
                local leaves = open and (st == "ready" or st == "active") and not q.class and (not q.obj and q.leaves or q.out and q.zone == zi)
                if mine then
                    plan.list[#plan.list + 1] = { id = id, state = st }
                    if st == "later" then plan.later = plan.later + 1
                    elseif st == "group" then plan.group = plan.group + 1
                    else
                        plan.total = plan.total + 1
                        if st == "done" or st == "wait" or leaves then plan.done = plan.done + 1 end
                    end
                end
                if st == "wait" then
                    plan.take[#plan.take + 1] = id
                    -- there are often others at such an enemy (Andreas): a reminder when you pass by
                    for _, g in ipairs(Goals(id, q)) do
                        local s = Step(passing, "obj", id, g.points, g)
                        s.elite, s.mates = true, true
                        if s.dist > 80 then passing[#passing] = nil end
                    end
                elseif leaves then plan.take[#plan.take + 1] = id
                elseif st == "ready" then Step(steps, "to", id, Cached(id, "t", q.to))
                elseif st == "active" then
                    local goals = Goals(id, q)
                    for _, g in ipairs(goals) do
                        local s = Step(steps, "obj", id, g.points, g)
                        s.cost = s.cost + 30 + math.max(0, q.ql - level - 2) * 300
                        s.elite = q.group
                    end
                    -- the game does not know the goals for a moment: from the data, never "hand it in"
                    if #goals == 0 and q.obj and #ns.Objectives(id) == 0 then
                        for i in ipairs(q.obj) do
                            goals[i] = true
                            Step(steps, "obj", id, Cached(id, "o" .. i, q.obj[i], 2), { index = i }).elite = q.group
                        end
                    end
                    if #goals == 0 then Step(steps, "to", id, Cached(id, "t", q.to)) end
                elseif st == "open" and ns.SECRETS[id] then
                    local c, n = ns.Clue(id)
                    local s = Step(steps, "clue", id, { c }, { text = c.text, index = n })
                    ns.Beside(id, n, s.dist)
                elseif st == "open" then
                    local s = Step(steps, "from", id, Cached(id, "f", q.from))
                    s.loot = q.loot
                    s.cost = math.max(0, s.cost - 40)
                    if q.loot then s.cost = s.cost + 200 end
                elseif st == "level" then
                    local lv = LevelOf(id, q)
                    if not wait or lv < wait then wait = lv end
                    if lv == q.lv and mine and not q.out and not q.class and (not inside or q.lv < inside) then inside = q.lv end
                elseif st == "skill" then needSkill[q.skill[1]] = true end
            end
        end
    end
    for line, item in pairs(BOOKS) do
        if ns.Skill(line) == 0 and Count(item) > 0 then
            local _, p = ns.WantsProf(line)
            Step(steps, "read", nil, {}, { line = line, item = item, prof = p, index = line }).cost = -1
        end
        local tool, rank = TOOLS[line], ns.Skill(line)
        if tool and rank > 0 and rank < 75 and Count(tool) == 0 and (GetMoney() or 0) >= TOOLCOST then
            Step(steps, "buy", nil, Sellers(line), { line = line, item = tool, index = line })
            steps[#steps].cost = steps[#steps].dist * 0.3 -- soon: every animal before that is lost
        end
    end
    -- 30 Dec 2026 (Andreas: mining was chosen, but nobody sent him to the trainer): every wanted profession is learned
    -- as soon as a trainer is in reach, in the starting area with its junior trainers. One of them comes from the book.
    local book
    if not ns.Done(BOOKQUEST) and P.State(BOOKQUEST) then book = BookFor() end
    for _, p in ipairs(ns.Profs()) do
        if ns.Skill(p.line) == 0 and p.line ~= book and ns.WantsProf(p.line) and not (BOOKS[p.line] and Count(BOOKS[p.line]) > 0) then
            local all, lv, cost = ns.ProfTeachers(p)
            local near = {}
            for _, t in ipairs(all) do
                local b = zone.box
                if b and t.map == zone.map and t.x > b[1] and t.x < b[3] and t.y > b[2] and t.y < b[4]
                    or not b and (needSkill[p.line] or t.map == zone.map or t.map == 1453) then near[#near + 1] = t end
            end
            if #near > 0 and level >= lv and (GetMoney() or 0) >= cost then Step(steps, "learn", nil, near, { prof = p }) end
        end
    end
    -- new spells: soon after they can be learned, in the starting area only from the trainers there
    local new, sum, who, enough = ns.NewSpells()
    if #new > 0 then
        local near, b = {}, zone.box
        for _, t in ipairs(who) do
            if not b or t.map == zone.map and t.x > b[1] and t.x < b[3] and t.y > b[2] and t.y < b[4] then near[#near + 1] = t end
        end
        if #near > 0 then
            local s = Step(steps, "spells", nil, near, { spells = new, sum = sum, enough = enough })
            s.cost = s.dist * 0.3
        end
    end
    -- the hearthstone belongs to the inn of the zone as long as there is something left to do
    local inn, bound = ns.INNS[zi], ns.BoundInn()
    if inn and inn ~= bound and #steps > 0 and GetBindLocation then Step(steps, "bind", nil, { inn }, { town = inn.town }) end
    for _, s in ipairs(steps) do
        local q = s.quest and ns.QUESTS[s.quest]
        -- class quests as soon as the level is high enough
        if q and q.class then s.cost = s.cost * 0.1 end
        -- out of the zone only when nothing else is left; its giver counts when you stand beside him
        if q and q.out and q.zone == zi and not (s.kind == "from" and s.dist < 25) then s.cost = s.cost + LAST; s.out = true end
        local t = ns.C().later[s.quest or s.key]
        if t and now - t < LATER then s.cost = s.cost + 1e8; s.off = true end
    end
    -- what you are doing stays the goal until it is done or put off, also after /reload
    local c = ns.C()
    current = current or c.current
    local keep
    for _, s in ipairs(steps) do if s.key == current and not s.off then keep = s end end
    c.at = c.at or {}
    local l, from = List(zi) or {}, c.at[zi] or 1
    for _, s in ipairs(steps) do
        if s.kind == "read" then s.rank = 0
        elseif s.off then s.rank = 1e5 + s.cost
        else s.rank = Rank(l, s, from) end
    end
    table.sort(steps, function(a, b) if a.rank ~= b.rank then return a.rank < b.rank end return a.key < b.key end)
    -- a level that has to be reached before the list goes on
    local gate
    for i, e in ipairs(l) do if i >= from and e.level and level < e.level then gate = gate or { i, e.level } end end
    if gate and steps[1] and steps[1].rank > gate[1] and not keep then steps, wait, inside = {}, gate[2], nil end

    local best = steps[1]
    if best and best.out and not best.off and inside then best, keep, steps, wait = nil, nil, {}, inside end
    -- nobody is left behind: first everybody in the place where you are, the nearest first, then on with the list
    if best and not keep and best.kind ~= "read" and not best.out then
        local near
        for _, s in ipairs(steps) do
            if (s.kind ~= "obj" and s.kind ~= "clue" or s.kind == "obj" and s.rank >= 1000) and not s.loot and not s.off and not s.out and s.place and s.dist < HUB
                and (not near or s.dist < near.dist or s.dist == near.dist and s.rank < near.rank) then near = s end
        end
        if best.rank < 1000 and not (near and near ~= best) then c.at[zi] = math.max(from, floor(best.rank)) end
        best = near or best
    end
    if best and keep and best.kind ~= "read" and not (keep.out and not best.out) then best = keep end
    current = best and best.key
    c.current = current
    -- where exactly: the group of the list, and there the same spot until you have reached it
    if best and best.points then
        if best.entry and best.kind ~= "clue" and best.entry.points ~= best.points then
            local p, d = Near(best.entry.points)
            if p and d < 1e5 and not (used[p] and time() - used[p] < USED) then best.place, best.dist = p, d end
        end
        if held and held.key == best.key and held.place and held.place ~= best.place and not used[held.place] and Contains(best.points, held.place) then
            local d = ns.Dist(held.place, pc, px, py)
            if d > 40 and best.dist > d * 0.4 then best.place, best.dist = held.place, d end
        end
        if not (held and held.key == best.key) then held = { key = best.key } end
        held.place = best.place
    end
    plan.now = best
    if best then
        -- far away from it, but the inn is right beside it
        if bound and best.place and best.dist < 1e6 and best.dist > STONEFAR and ns.DistFrom(best.place, bound) < STONENEAR and ns.StoneReady() then
            plan.stone = bound.town
        end
        -- everything else that is done with the same person belongs to this stop
        plan.here = {}
        local npc = best.kind ~= "obj" and best.place and best.place.npc
        for _, s in ipairs(steps) do
            if npc and s ~= best and s.kind ~= "obj" and s.place and s.place.npc == npc and not s.off then
                plan.here[#plan.here + 1] = s
                s.along = true -- not listed again below
            end
        end
        -- 30 Dec 2026 (Andreas): no list "on the way" any more, only the step itself; a strong enemy right beside you is one line
        plan.passing = passing[1]
        -- 30 Dec 2026 (Andreas): nothing about what comes later, but everything that is to be had in this area:
        -- around the goal you go to, with a person around yourself
        plan.area = {}
        local wanted = {}
        for _, s in ipairs(steps) do if s.kind == "obj" and not s.off and s.points then wanted[#wanted + 1] = s end end
        -- what is complete stays in the list (green) until the quest is handed in
        for id, q in pairs(ns.QUESTS) do
            if q.obj and ns.On(id) and P.State(id) then
                for _, g in ipairs(Goals(id, q, true)) do
                    if g.finished then g.kind, g.quest, g.rank, g.key = "obj", id, 1e6, "obj:" .. id .. ":" .. g.index; wanted[#wanted + 1] = g end
                end
            end
        end
        for _, s in ipairs(wanted) do
            do
                local n = 0
                for _, p in ipairs(s.points) do
                    local d = best.kind == "obj" and best.place and ns.DistFrom(p, best.place) or best.kind ~= "obj" and ns.Dist(p, pc, px, py) or 1e7
                    if d < AREA then n = n + 1 end
                end
                -- a single one that got lost here does not count
                if s == best or n >= 3 or n > 0 and n * 2 >= #s.points then plan.area[#plan.area + 1] = s end
            end
        end
        table.sort(plan.area, function(a, b) if (a == best) ~= (b == best) then return a == best end if a.rank ~= b.rank then return a.rank < b.rank end return a.key < b.key end)
    elseif wait then plan.now = { kind = "level", level = wait, key = "level" .. wait }
    elseif plan.done >= plan.total then plan.finished = true
    else plan.now = { kind = "none", key = "none" } end
    -- going through the list again: nothing open here, on to the next zone
    local kind = plan.now and plan.now.kind
    if c.again and (plan.finished or kind == "level" or kind == "none") and zi < c.again then
        c.zone = zi + 1
        return P.Make()
    end
    if c.again and zi >= c.again then c.again = nil end
    P.last = plan
    return plan
end

-- "Later": the quest waits a while, the next one comes up
function P.Later()
    local s = P.last and P.last.now
    if s and s.kind == "corpse" then return end
    if s and s.kind ~= "level" and s.kind ~= "none" then ns.C().later[s.quest or s.key] = time() end
    current, held, ns.C().current = nil, nil, nil
    ns.Refresh()
end
-- 30 Dec 2026 (Andreas): once more from the first line of the list, to catch what was missed. What is done stays done;
-- zones without anything open are passed by until the zone you are in.
function P.Restart()
    local c = ns.C()
    c.again = math.max(c.zone or 1, c.again or 1)
    c.zone, c.at, c.later, c.no, c.current = 1, {}, {}, nil, nil
    current, held = nil, nil
    wipe(used)
    ns.Refresh()
end
-- quests of the zone whose next step lies behind the place in the list that you had reached: { [quest] = place }
function P.Missed(zi)
    local l, out = List(zi), {}
    if not l then return out end
    local first, done = {}, {}
    for i, e in ipairs(l) do
        if e.kind then first[e.key] = i end -- the last place where the step stands
        if e.kind == "to" and ns.Done(e.quest) and not ns.QUESTS[e.quest].class then done[#done + 1] = i end
    end
    -- how far you have been: a few quests done out of order do not count
    table.sort(done, function(a, b) return a > b end)
    local reached = math.max(ns.C().at and ns.C().at[zi] or 1, done[4] or 1)
    for id in pairs(ns.QUESTS) do
        local st, key = P.State(id), nil
        if st == "open" then key = "from:" .. id .. ":"
        elseif st == "ready" then key = "to:" .. id .. ":"
        elseif st == "active" then
            local g = Goals(id, ns.QUESTS[id])[1]
            key = g and "obj:" .. id .. ":" .. g.index or "to:" .. id .. ":"
        end
        if key and first[key] and first[key] < reached then out[id] = first[key] end
    end
    return out
end
function P.NextZone()
    local z = ns.C().zone or 1
    if z < #ns.ZONES then ns.C().zone = z + 1 end
    current, ns.C().current = nil, nil
    ns.Refresh()
end

-- what a quest asks for, as the game writes it, also before you have taken it: "7 Rough Wolf Pelts"
local asked = {}
local function Preview(id)
    local q, t = ns.QUESTS[id], {}
    for _, o in ipairs(ns.Objectives(id)) do
        if type(o.text) == "string" and o.text ~= "" and not o.text:match("^%s*:?%s*%d+/%d+%s*$") then t[#t + 1] = (o.text:gsub("%d+/(%d+)", "%1")) end
    end
    if #t == 0 then
        if not asked[id] and C_QuestLog and C_QuestLog.RequestLoadQuestByID then
            asked[id] = true -- the answer comes with QUEST_DATA_LOAD_RESULT
            pcall(C_QuestLog.RequestLoadQuestByID, id)
        end
        for _, d in ipairs(q.obj or {}) do
            local who = (d[1] == "monster" or d[1] == "object") and d[2]
            if who then t[#t + 1] = DE and who[3] or who[2] end
        end
    end
    if #t == 0 and q.to and not q.obj then
        local who = q.to[1]
        return TX("Leads you to %s."):format(DE and who[3] or who[2])
    end
    return #t > 0 and TX("Goal: %s"):format(table.concat(t, ", ")) or nil
end
-- the stop with a person: one line for everything you do there, and what it is about
function ns.StopText(plan)
    local lines, all = {}, { plan.now }
    for _, s in ipairs(plan.here or {}) do all[#all + 1] = s end
    -- first hand in, then take, then the rest
    local order = { to = 1, from = 2, spells = 3, learn = 4, buy = 5, bind = 6, clue = 7 }
    table.sort(all, function(a, b)
        local x, y = order[a.kind] or 9, order[b.kind] or 9
        if x ~= y then return x < y end
        return a.key < b.key
    end)
    for _, s in ipairs(all) do
        local _, text = ns.StepText(s)
        lines[#lines + 1] = text
        local hint = ns.StepHint(s)
        if hint then lines[#lines + 1] = "|cffffd100" .. hint .. "|r" end
        if s.kind == "from" then
            local goal = Preview(s.quest)
            if goal then lines[#lines + 1] = "|cffa9b3c0" .. goal .. "|r" end
            local q = ns.QUESTS[s.quest]
            if q.group then
                lines[#lines + 1] = "|cffff9933" .. (Chance(q) and TX("Strong enemy, elite.") or TX("Strong enemy, elite: alone from level %d. Take it, you keep it until then."):format(q.ql + 2)) .. "|r"
            end
        end
    end
    return table.concat(lines, "\n")
end

-- a goal: which enemies count, what else counts with them, and where the quest is handed in
local function Names(targets)
    local names, seen_ = {}, {}
    for k = 2, #(targets or {}) do
        local id, name = targets[k][1], DE and targets[k][3] or targets[k][2]
        if id ~= 0 and name and not seen_[name] then seen_[name] = true; names[#names + 1] = name end
    end
    return names
end
local function Plain(t) return (t:gsub("^%d+/%d+%s+", ""):gsub("%s*:%s*%d+%s*/%s*%d+%s*$", "")) end
function ns.GoalText(plan)
    local s = plan.now
    local q, lines = ns.QUESTS[s.quest], {}
    local mine = s.at and q.obj and q.obj[s.at]
    local function Line(t, color) lines[#lines + 1] = "|cff" .. (color or "a9b3c0") .. t .. "|r" end
    local names = Names(mine)
    if #names > 0 and (mine[1] ~= "monster" or #names > 1) then
        Line(TX("From: %s"):format(table.concat(names, ", ", 1, math.min(3, #names)) .. (#names > 3 and ", ..." or "")))
    end
    Line(TX("Quest level %d"):format(q.ql))
    return table.concat(lines, "\n")
end

-- 30 Dec 2026 (Andreas): red = still everything to get, yellow = half of it, green = complete
function ns.CountColor(have, need, finished)
    if finished or need and need > 0 and (have or 0) >= need then return { 0.35, 0.90, 0.35 } end
    if need and need > 0 and (have or 0) * 2 >= need then return { 1, 0.82, 0 } end
    return { 1, 0.35, 0.30 }
end
-- the list of the area: { text, num = "0/7", sub = the enemies that carry an item }
function ns.AreaRows(plan)
    local rows = {}
    for i, s in ipairs(plan.area or {}) do
        if i > 8 then break end
        local q = ns.QUESTS[s.quest]
        local d = s.at and q.obj and q.obj[s.at]
        local t = s.text and Plain(s.text):gsub("%s+getötet$", ""):gsub("%s+slain$", ""):gsub("%s+killed$", "") or ""
        local names = Names(d)
        if t == "" then t = names[1] or ns.QuestName(s.quest) end
        local row = { text = t .. (s.elite and " |cffff9933" .. TX("elite") .. "|r" or ""), num = "" }
        if s.need and s.need > 0 then row.num = (s.have or 0) .. "/" .. s.need end
        row.color = ns.CountColor(s.have, s.need, s.finished)
        if d and d[1] == "item" and #names > 0 and names[1] ~= t then
            row.sub = table.concat(names, ", ", 1, math.min(3, #names)) .. (#names > 3 and ", ..." or "")
        end
        rows[i] = row
    end
    return rows
end

-- which reward fits: the book of a profession you want and do not have yet
function ns.StepHint(s)
    if s.kind ~= "to" or s.quest ~= BOOKQUEST then return end
    local line, p = BookFor()
    if line then return TX("Choose as reward: %s, it teaches %s."):format(ItemName(BOOKS[line], BOOKNAME[line]), p.name) end
end

------------------------------------------------------------
-- Texts of a step: title, line below
------------------------------------------------------------
function ns.StepText(s)
    local who = s.place and s.place.name
    if s.kind == "level" then return TX("Reach level %d"):format(s.level), TX("No quest here is open for your level. Fight enemies until then.") end
    if s.kind == "corpse" then return TX("You died"), s.place and TX("Go back to your body. After that it goes on where you were.") or TX("After that it goes on where you were.") end
    if s.kind == "none" then return TX("Nothing open right now"), TX("The rest needs something that is not known yet.") end
    if s.kind == "spells" then
        local names = {}
        for i = 1, math.min(6, #s.spells) do names[i] = ns.SpellName(s.spells[i].id) or "?" end
        local t = #s.spells == 1 and TX("Learn a new spell") or TX("Learn %d new spells"):format(#s.spells)
        return who or t, t .. ": " .. table.concat(names, ", ") .. (#s.spells > 6 and ", ..." or "") .. " (" .. ns.Money(s.sum) .. ")"
            .. (s.enough < #s.spells and "\n" .. TX("Your money is enough for %d of them."):format(s.enough) or "")
    elseif s.kind == "read" then
        return ItemName(s.item, BOOKNAME[s.line]), s.prof and TX("Read the book in your bag: it teaches %s."):format(s.prof.name) or TX("Read the book in your bag.")
    elseif s.kind == "buy" then
        local t = TX("Buy: %s"):format(ItemName(s.item, TOOLNAME[s.line]))
        return who or t, who and t or ""
    end
    if s.kind == "clue" then return who, TX(ns.SECRETS[s.quest].steps[s.index].text) end
    if s.kind == "bind" then return who, TX("Set your hearthstone here (%s)"):format(s.town) end
    -- first who to go to, then what for (30 Dec 2026, Andreas: some quests are named after a person)
    if s.kind == "learn" then
        local t = TX("Learn %s"):format(s.prof.name)
        return who or t, who and t or ""
    end
    local name = ns.QuestName(s.quest)
    if s.kind == "from" or s.kind == "to" then
        local t = (s.kind == "to" and TX("Hand in \"%s\"") or s.loot and TX("Get the item that starts \"%s\"") or TX("Take \"%s\"")):format(name)
        return who or t, who and t or ""
    end
    -- the game writes "Kobold Vermin slain: 6/10"; the numbers stand on the right
    local t = s.text or who or "?"
    if s.need and s.need > 1 then t = t:gsub("^%d+/%d+%s+", ""):gsub("%s*:%s*%d+%s*/%s*%d+%s*$", "") end
    if s.mates then t = t .. " |cffff9933(" .. TX("elite, look for others") .. ")|r"
    elseif s.elite then t = t .. " |cffff9933(" .. TX("strong enemy, elite") .. ")|r" end
    return name, t
end

------------------------------------------------------------
-- Refresh: a moment after something changed, and while you walk
------------------------------------------------------------
local queued
function ns.Refresh()
    if queued then return end
    queued = true
    C_Timer.After(0.2, function()
        queued = false
        local ok, plan = pcall(P.Make)
        if not ok then
            if not ns.told then ns.told = true; ns.Print("plan: " .. tostring(plan)) end
            return
        end
        ns.Arrow.Follow(plan)
        ns.Window.Update(plan)
        ns.Zone.Update(plan)
    end)
end

ns.crumbOf = {}
for id, q in pairs(ns.QUESTS) do
    for _, o in ipairs(q.crumbs or {}) do
        ns.crumbOf[o] = ns.crumbOf[o] or {}
        table.insert(ns.crumbOf[o], id)
    end
    -- handed in outside of the zone and Stormwind
    if q.to then
        local near
        for _, t in ipairs(q.to) do
            for k = 4, #t do if t[k][1] == ns.ZONES[q.zone].map or t[k][1] == 1453 then near = true end end
        end
        q.leaves = not near
        -- 30 Dec 2026 (Andreas: sent out of Northshire long before it was done): it leads out of the starting area
        local b = ns.ZONES[q.zone].box
        if b and not q.class then
            q.out = true
            for _, t in ipairs(q.to) do
                for k = 4, #t do
                    for n = 2, #t[k], 2 do
                        local x, y = t[k][n], t[k][n + 1]
                        if t[k][1] == ns.ZONES[q.zone].map and x > b[1] and x < b[3] and y > b[2] and y < b[4] then q.out = nil end
                    end
                end
            end
        end
    end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:SetScript("OnEvent", function(_, event, a, b)
    if event == "ADDON_LOADED" then
        if a ~= ADDON then return end
        ev:UnregisterEvent("ADDON_LOADED")
        ns.InitDB()
        for _, e in ipairs({ "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED", "QUEST_LOG_UPDATE", "PLAYER_ENTERING_WORLD",
            "PLAYER_LEVEL_UP", "SKILL_LINES_CHANGED", "ZONE_CHANGED_NEW_AREA", "QUEST_DATA_LOAD_RESULT", "BAG_UPDATE_DELAYED", "SPELLS_CHANGED", "GROUP_ROSTER_UPDATE", "HEARTHSTONE_BOUND", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST" }) do
            pcall(ev.RegisterEvent, ev, e)
        end
        return
    elseif event == "QUEST_ACCEPTED" then
        ns.Taken(type(b) == "number" and b or a) -- (log index, quest) or (quest)
    elseif event == "QUEST_TURNED_IN" then ns.TurnedIn(a)
    elseif event == "SKILL_LINES_CHANGED" then ns.WipeSkills(); ns.WipeSpells()
    elseif event == "HEARTHSTONE_BOUND" then ns.JustBound()
    elseif event == "SPELLS_CHANGED" then ns.WipeSpells()
    elseif event == "PLAYER_LEVEL_UP" then
        -- UnitLevel still says the old level for a moment
        ns.newLevel = a
        C_Timer.After(2, function() ns.newLevel = nil; ns.Refresh() end)
    elseif event == "PLAYER_ENTERING_WORLD" then
        ns.WipeSkills()
        C_Timer.After(2, function()
            ns.Minimap()
            if select(3, UnitRace("player")) ~= 1 then
                if not ns.C().raceTold then ns.C().raceTold = true; ns.Print(TX("So far there are only the zones of the humans.")) end
                return
            end
            if ns.C().profs == nil then ns.Setup.AskProfs() end
            if ns.C().shown ~= false then ns.Window.Show() end
            ns.Refresh()
        end)
        return
    end
    ns.Refresh()
end)
-- while you walk something else can be nearer
C_Timer.NewTicker(3, function()
    if CleanSweepCharDB and ns.Window.IsShown() and not (UnitOnTaxi and UnitOnTaxi("player")) then ns.Refresh() end
end)
