-- CleanSweep [Forever] - the plan: which quests belong to the zone, how far they are and what is next.
-- The way is a fixed list for every zone (list in 01-05_Northshire.lua, 05-13_Elwynn.lua ...). Every zone stands for itself.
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
    if ns.C().skip and ns.C().skip[id] then gone[id] = true return true end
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
-- hard: the same for quests without an elite, whose many enemies are stronger than what the zone makes of you
-- far: it only leads to somebody far away, through a zone that is too dangerous before this level
local function TooFar(q) return q.far and ns.Level() < q.far end
local function NeedLevel(q)
    if q.far then return q.far end
    local n = GetNumGroupMembers and GetNumGroupMembers() or 0
    if q.hard then return q.hard - (n >= 3 and 3 or n == 2 and 1 or 0) end
    return q.ql + (n >= 3 and -2 or n == 2 and 0 or 2)
end
local function Chance(q) return not (q.group or q.hard) or ns.Level() >= NeedLevel(q) end

-- it only comes after a group quest that has to wait
local function Behind(id, seen)
    local q = ns.QUESTS[id]
    if not q then return false end
    seen = seen or {}
    if seen[id] then return false end
    seen[id] = true
    local function Blocks(o)
        local p = ns.QUESTS[o]
        if not p or ns.Done(o) or Gone(o) then return false end
        if TooFar(p) then return true end
        if ns.On(o) and ns.Ready(o) then return false end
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
-- skill (profession missing), wait (taken, but too strong alone), group (only after such a quest), luck (starts with a chance drop), craft (taken, but the profession skill is still too low: q.craft); nil = not for you
function P.State(id)
    local q = ns.QUESTS[id]
    if not q or not Mine(q) then return nil end
    if ns.Done(id) then return "done" end
    if ns.On(id) and q.craft and not ns.Ready(id) and ns.Skill(q.skill[1]) < q.craft then return "craft" end
    if ns.On(id) and TooFar(q) then return "wait" end
    if ns.On(id) then return ns.Ready(id) and "ready" or Chance(q) and "active" or "wait" end
    if Gone(id) or not q.from and not q.loot then return nil end
    if q.skill and not ns.WantsProf(q.skill[1]) then return nil end
    if Behind(id) or q.strong and ns.Level() < NeedLevel(q) then return "group" end
    if q.lv > ns.ZONES[q.zone].top and q.lv > ns.Level() then return "later" end
    -- starts with a chance drop: nobody is sent to farm it, but once the item is in the bag it counts
    if q.luck then
        local ok, n = pcall((C_Item and C_Item.GetItemCount) or GetItemCount, q.loot or 0)
        if not (q.loot and ok and (tonumber(n) or 0) > 0) then return "luck" end
    end
    local one = not q.any
    for _, o in ipairs(q.any or {}) do if ns.Done(o) then one = true break end end
    if not one then
        for _, o in ipairs(q.any) do if ns.QUESTS[o] and P.State(o) == "luck" then return "luck" end end
        return "locked"
    end
    for _, o in ipairs(q.all or {}) do if not ns.Done(o) and not (ns.QUESTS[o] and Gone(o)) then return "locked" end end
    -- the quest that sends you here comes first, afterwards you would not get it any more
    for _, o in ipairs(q.crumbs or {}) do
        local c = ns.QUESTS[o]
        if c and not ns.Done(o) and not Gone(o) and c.lv <= ns.Level() and (c.zone == q.zone or ns.On(o)) then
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
        if not o.finished and (o.numRequired or 0) > 1 and (o.numFulfilled or 0) >= o.numRequired then o.finished = true end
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
        -- of several kinds of enemies that carry the same thing the weaker ones, as long as the others are above you
        if d < 1e5 and ns.KIND[p.npc] and ns.KIND[p.npc] > ns.Level() then d = d + 5e4 end
        if used[p] and time() - used[p] < USED then d = d + 1e5 end
        if not bestD or d < bestD then best, bestD = p, d end
    end
    if bestD and bestD >= 1e5 and bestD < 1e6 then bestD = bestD - 1e5 end
    if bestD and bestD >= 5e4 and bestD < 1e5 then bestD = bestD - 5e4 end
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
-- themselves. B = buy the bait before. A = buy what a quest needs before it is offered, V = make it (q.bring). S = new spells, P = professions (first and next rank): at the latest here, earlier when a trainer stands beside the way. | = everything before it comes first: a goal whose enemies are too strong waits, the way goes on
-- up to the next | and then a level has to be gained (31 Dec 2026, Andreas: died more often than ever). What is missing in the list is done at the next stop beside it, or at the end.
------------------------------------------------------------
local Bait, BaitPlaces -- below
-- "Fishin' Time": the bait can be bought before, then he takes it at once (31 Dec 2026)
local BAIT = { { 6529, 1, "Shiny Bauble", "Glänzendes Schmuckstück" }, { 6530, 3, "Nightcrawlers", "Nachtkriecher" } }
local baitAt
function BaitPlaces()
    baitAt = baitAt or Points({ { 5494, "Catherine Leland", false, { 1453, 55.09, 69.76 } } })
    return baitAt
end
-- what is missing of it, nil = nothing
function Bait()
    local t = {}
    for _, b in ipairs(BAIT) do
        local n = b[2] - Count(b[1])
        if n > 0 then t[#t + 1] = n .. " x " .. ItemName(b[1], { b[3], b[4] }) end
    end
    return #t > 0 and table.concat(t, ", ") or nil
end
-- a quest that is only offered with an item in your bag (q.bring): what is missing for it, "buy" or "brew"
local function Bring(id, q)
    local b = q.bring
    if not b or ns.On(id) or Count(b.item) > 0 then return nil end
    return Count(b.need[1]) >= b.need[2] and "brew" or "buy"
end
local LISTVERSION = 3 -- count up when the order of LIST changes
local KIND = { T = "from", D = "obj", H = "to" }
local lists = {}
local function Between(p, x, y) return math.abs(p.x - x) < 6 and math.abs(p.y - y) < 7 end
local function List(zi)
    if lists[zi] or not ns.ZONES[zi].list then return lists[zi] end
    local l = {}
    for c, id, rest in ns.ZONES[zi].list:gmatch("([TDHLKBSPAV|])(%d*)([%d%.@,]*)") do
        id = tonumber(id)
        local q = ns.QUESTS[id]
        if c == "L" then l[#l + 1] = { level = id }
        elseif c == "|" then l[#l + 1] = { stop = true }
        elseif c == "S" or c == "P" then l[#l + 1] = { trainer = c }
        elseif c == "B" then l[#l + 1] = { kind = "buy", quest = id, points = BaitPlaces(), key = "buy:" .. id .. ":bait" }
        elseif c == "A" or c == "V" then
            local b, kind = q.bring, c == "A" and "buy" or "brew"
            l[#l + 1] = { kind = kind, quest = id, points = Cached(id, kind, kind == "buy" and b.from or b.at), key = kind .. ":" .. id .. ":bring" }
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
                l[#l + 1] = { kind = KIND[c], quest = id, index = index, points = pts, key = KIND[c] .. ":" .. id .. ":" .. (index or ""),
                    foe = index and (x and ns.FOE[id .. "." .. index .. "@" .. x .. "," .. y] or ns.FOE[id .. "." .. index]) }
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
    if e.stop or e.trainer then return false end
    if e.level then return ns.Level() < e.level end
    local st = P.State(e.quest)
    if not st or st == "done" or st == "later" or st == "skill" or st == "wait" or st == "group" or st == "luck" or st == "craft" then return false end
    local b = ns.QUESTS[e.quest].bring
    if b and (e.kind == "buy" or e.kind == "brew") then return st == "open" and Bring(e.quest, ns.QUESTS[e.quest]) == e.kind end
    if e.kind == "buy" then return st == "open" and Bait() end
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
    local visit = (s.kind == "spells" or s.kind == "meet" and s.index == "class") and "S" or (s.kind == "learn" or s.kind == "rank" or s.kind == "meet") and "P"
    if s.kind ~= "obj" and s.points and #s.points > 0 then
        for i = from, #l do
            local e = l[i]
            if visit and e.trainer == visit then return i + math.min(s.dist, 9000) / 1e5 end -- the nearest first
            if e.kind and e.quest and e.kind ~= "obj" and not (e.kind == "from" and ns.QUESTS[e.quest].loot) and #e.points > 0 and Pending(e) and Beside(e.points, s.points) then return i - 0.5 end
        end
    end
    return at and 1000 + at or 3000 + math.min(s.dist, 9000) / 10
end

-- 31 Dec 2026 (Andreas): one or two levels above the enemies, else you only die. With others at your side earlier.
local function Need(s)
    local q = s.quest and ns.QUESTS[s.quest]
    if s.kind ~= "obj" and s.kind ~= "brew" or not q or q.group then return 0 end
    local foe = s.kind == "brew" and q.bring.foe or s.entry and s.entry.foe or ns.FOE[s.quest .. "." .. (s.at or s.index or "")]
    s.foe = foe
    if not foe then return 0 end
    local n = GetNumGroupMembers and GetNumGroupMembers() or 0
    -- x.5 = several stand together at one spot (31 Dec 2026, Andreas: The Stolen Tome was too much at level 4)
    local pack = foe > floor(foe)
    foe = floor(foe)
    s.foe, s.pack = foe, pack
    -- 31 Dec 2026 (Andreas: Surena Caledon was left out although he fought right beside her): a class quest is done as soon as you
    -- are as strong as its enemies, with a warning instead of a wait
    if q.class and foe >= 4 then
        s.risky = ns.Level() < foe + 1 + (pack and 1 or 0) or nil
        return foe - (n >= 2 and 1 or 0)
    end
    return foe < 4 and 0 or foe + (foe >= 7 and foe < 17 and 1 or 0) + (pack and 1 or 0) - (n >= 3 and 3 or n == 2 and 1 or 0)
end
-- a goal with one fixed place counts like a person (31 Dec 2026, Andreas: Sam's campfire was passed over for somebody 50 yards away)
local function OneSpot(s)
    if not s.place or not s.points then return false end
    local n = 0
    for _, p in ipairs(s.points) do if p.map == s.place.map then n = n + 1 end end
    return n == 1
end
-- enemies to gain a level with: the strongest ones that are not above you
local hunt = {}
local function Hunt(level, map)
    local best
    -- a place the zone recommends for your level comes first
    for _, z in ipairs(ns.ZONES) do
        for _, f in ipairs(z.map == map and z.farm or {}) do
            if ns.Level() >= f[1] and ns.Level() <= f[2] then
                local d = ns.Dist(f, pc, px, py)
                if d < 2500 then return f, d, f.foe end
            end
        end
    end
    -- not the strongest ones wherever they are, but the ones that are near: 300 yards count like one level (31 Dec 2026, Andreas:
    -- sent from the trainer all the way back to Eastvale for 400 experience)
    local cost
    for i, h in ipairs(ns.HUNT) do
        if h[4][1] == map then
            hunt[i] = hunt[i] or Points({ h })
            local _, d = Near(hunt[i])
            local w = d + (h.level <= level and (level - h.level) * 300 or 5000 + (h.level - level) * 300)
            if not cost or w < cost then best, cost = h, w; best.i = i end
        end
    end
    if not best then return end
    hunt[best.i] = hunt[best.i] or Points({ best })
    local p, d = Near(hunt[best.i])
    return p, d, best.level
end

local PUSH = 8 -- fights: a level this near is finished before the way leads out of town
local CITY = 25 -- fights: the same for level 10 before Stormwind
local STAY = 600 -- yards: goals this near are done before a longer way
local AREA = 180 -- yards around you or the goal: what can be had there is listed
local SHOPNEAR = 150 -- yards: a vendor this near is worth the stop when bags or gear need it
local DETOUR, ASIDE = 120, { learn = true, rank = true, meet = true, spells = true, buy = true, bind = true } -- yards
local HUB = 80 -- yards: people this near are visited first
-- do all these places lie outside of the zone and of Stormwind?
local function Outside(maps, zi)
    for m in pairs(ns.ZONES[zi].also or {}) do if maps and maps[m] then return false end end
    return maps and next(maps) and not maps[1453] and not maps[ns.ZONES[zi].map] or false
end
-- 31 Dec 2026 (Andreas): every zone stands for itself. What belongs to it: its own quests, and what is taken in another zone but done here
local function Belongs(id, q, zi, st)
    if q.zone == zi then return true end
    if q.class then return false end
    local log = st == "ready" or st == "active" or st == "wait"
    local home, map = ns.ZONES[q.zone], ns.ZONES[zi].map
    if q.out and home.area == ns.ZONES[zi].before then return log or st == "done" end
    local where = q.goalMaps or q.endMaps
    if not where or not where[map] or where[home.map] then return false end
    return log or st == "done" or st == "open" and q.fromMaps and q.fromMaps[map] or false
end
-- locked by a quest of another zone: it does not count here
local function Shut(id, zi, seen)
    local q = ns.QUESTS[id]
    seen = seen or {}
    if seen[id] then return false end
    seen[id] = true
    local function Blocks(o)
        local p, st = ns.QUESTS[o], P.State(o)
        if not p or not st or st == "done" then return false end
        return not Belongs(o, p, zi, st) or st == "locked" and Shut(o, zi, seen)
    end
    local n, b = 0, 0
    for _, o in ipairs(q.any or {}) do
        if ns.Done(o) then n = 0 break end
        if ns.QUESTS[o] and not Gone(o) then n = n + 1; if Blocks(o) then b = b + 1 end end
    end
    if n > 0 and b == n then return true end
    for _, o in ipairs(q.all or {}) do if not ns.Done(o) and Blocks(o) then return true end end
    return false
end
-- state of a quest in this zone; second value: it leads out of the zone and is done here once you have it; nil = not in this zone
local function Look(id, q, zi)
    local st = P.State(id)
    if not st or not Belongs(id, q, zi, st) then return nil, nil, st end
    if st == "locked" and Shut(id, zi) then st = "shut" end
    local leaves = (st == "ready" or st == "active") and not q.class and not q.far
        and (not q.obj and Outside(q.endMaps, zi) or Outside(q.goalMaps, zi) or q.out and q.zone == zi)
    return st, leaves, st
end
local NOTCOUNTED = { later = true, group = true, luck = true, shut = true, craft = true }
-- done, all: for the choice of the zones
function P.Count(zi)
    wipe(gone)
    local done, total = 0, 0
    for id, q in pairs(ns.QUESTS) do
        local st, leaves = Look(id, q, zi)
        if st and not NOTCOUNTED[st] then
            total = total + 1
            if st == "done" or st == "wait" or leaves then done = done + 1 end
        end
    end
    return done, total
end
-- the zone that fits your level: the first one that is not finished
function P.Suggest()
    local level, fits, last = ns.Level(), nil, nil
    for i, z in ipairs(ns.ZONES) do
        local done, total = P.Count(i)
        if done < total and level >= z.from - 1 then
            last = i
            if level <= z.to and not fits then fits = i end
        end
    end
    return fits or last or 1
end
-- the zone being done: saved by its area, before 31 Dec 2026 by its number
local function Current()
    local c = ns.C()
    if not c.area then
        local old = c.zone and ({ 9, 12 })[c.zone]
        if old and c.at then c.at = { [9] = c.at[1], [12] = c.at[2] } end
        c.zone, c.again = nil, nil
        c.area = old or ns.ZONES[P.Suggest()].area
    end
    local i = ns.ZoneIndex(c.area)
    if not i then i = P.Suggest(); c.area = ns.ZONES[i].area end
    return i
end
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
    local zi = Current()
    local zone = ns.ZONES[zi]
    local plan = { zone = zi, title = ns.AreaName(zone.area), done = 0, total = 0, later = 0, group = 0, list = {}, take = {} }
    local steps, wait, needSkill = {}, nil, {}
    local passing = {}
    local inside -- the level the next quest inside of the zone waits for
    for id, q in pairs(ns.QUESTS) do
        do
            local st, leaves, any = Look(id, q, zi)
            -- from another zone, but to be handed in right beside you
            if not st and any == "ready" then
                local s = Step(steps, "to", id, Cached(id, "t", q.to))
                if s.dist > 2 * HUB then steps[#steps] = nil end
            end
            if st then
                plan.list[#plan.list + 1] = { id = id, state = st }
                if st == "later" then plan.later = plan.later + 1
                elseif st == "group" then plan.group = plan.group + 1
                elseif not NOTCOUNTED[st] then
                    plan.total = plan.total + 1
                    if st == "done" or st == "wait" or leaves then plan.done = plan.done + 1 end
                end
                if st == "wait" then
                    plan.take[#plan.take + 1] = id
                    -- there are often others at such an enemy (Andreas): a reminder when you pass by
                    for _, g in ipairs(Goals(id, q)) do
                        local s = Step(passing, "obj", id, g.points, g)
                        s.elite, s.mates, s.hard = q.group, true, q.hard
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
                elseif st == "open" and q.loot and Count(q.loot) > 0 then
                    -- the item is in your bag already: a right-click takes the quest
                    Step(steps, "read", nil, {}, { start = id, item = q.loot, index = "start" .. id }).cost = -1
                elseif st == "open" and Bring(id, q) then
                    local b, kind = q.bring, Bring(id, q)
                    if kind == "brew" then Step(steps, "brew", id, Cached(id, "brew", b.at), { index = "bring", bring = b })
                    elseif (GetMoney() or 0) >= b.cost then
                        Step(steps, "buy", id, Cached(id, "buy", b.from), { index = "bring", item = b.need[1], bring = b })
                    end
                elseif st == "open" then
                    local s = Step(steps, "from", id, Cached(id, "f", q.from))
                    s.loot = q.loot
                    s.cost = math.max(0, s.cost - 40)
                    if q.loot then s.cost = s.cost + 200 end
                elseif st == "level" then
                    local lv = LevelOf(id, q)
                    if not wait or lv < wait then wait = lv end
                    if lv == q.lv and not q.out and not q.class and (not inside or q.lv < inside) then inside = q.lv end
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
    if zone.area == 12 and P.State(95065) == "open" and Bait() and (GetMoney() or 0) >= 400 then
        Step(steps, "buy", 95065, BaitPlaces(), { index = "bait", item = 6529, bait = Bait() })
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
    -- the next rank of what you have learned
    for _, p in ipairs(ns.Profs()) do
        local r, all = ns.NextRank(p)
        local near = {}
        for _, t in ipairs(r and all or {}) do
            local b = zone.box
            if (t.map == zone.map or t.map == 1453) and not (b and (t.map ~= zone.map or t.x < b[1] or t.x > b[3] or t.y < b[2] or t.y > b[4])) then near[#near + 1] = t end
        end
        if #near > 0 then Step(steps, "rank", nil, near, { prof = p, up = r }) end
    end
    -- the trainers in Stormwind, once: so that you know where they are
    ns.Meet(pc, px, py)
    if not zone.box then
        for key, e in pairs(ns.Unmet()) do Step(steps, "meet", nil, e[1], { index = key, prof = e[2] }) end
    end
    -- new spells: soon after they can be learned, in the starting area only from the trainers there
    local new, sum, who, enough = ns.NewSpells()
    -- 31 Dec 2026 (Andreas): the way to the trainer is shown twice, the very first time and in the capital (ns.Meet). After that
    -- everybody knows it, and there is Where to Train? for the rest
    local me = ns.C()
    if not me.taught and (level >= 8 or me.lesson and #new == 0) then me.taught, me.lesson = true, nil end
    if #new > 0 and not me.taught then
        me.lesson = true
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
    if inn and inn ~= bound and #steps > 0 and GetBindLocation then Step(steps, "bind", nil, { inn }, { town = inn.place }) end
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
    -- the order of the list was changed: places in the old one say nothing any more
    if c.list ~= LISTVERSION then c.list, c.at, c.current, c.ahead, current, keep = LISTVERSION, nil, nil, nil, nil, nil end
    c.at = c.at or {}
    local l, from = List(zi) or {}, c.at[zone.area] or 1
    -- a class quest that only sends you to somebody you are standing near already: go to him directly instead of there and back
    -- (31 Dec 2026, Andreas: Remen in Goldshire sends you to Gakin in Stormwind, where we had just been)
    for o, to in pairs(ns.crumbOf) do
        local q = ns.QUESTS[o]
        if q and q.class and q.from and not (c.skip and c.skip[o]) and P.State(o) == "open" then
            local _, far = Near(Cached(o, "from", q.from))
            for _, n in ipairs(to) do
                local t = ns.QUESTS[n]
                local _, near = Near(Cached(n, "from", t.from))
                if Mine(t) and t.lv <= level and near < 600 and far > 600 then
                    c.skip = c.skip or {}
                    c.skip[o] = true
                    wipe(gone)
                end
            end
        end
    end
    -- 31 Dec 2026 (Andreas: class quests as soon as you are high enough): one that was passed in the list because the level was
    -- missing then is taken now. The list goes back to it, once for each quest
    for i, e in ipairs(l) do
        if i >= from then break end
        local q = (e.kind == "from" or e.kind == "to") and ns.QUESTS[e.quest]
        -- also one that you took yourself and that only has to be handed in (31 Dec 2026: Gakin's Summons, sent to Blixie instead)
        if q and q.class and not (c.back and c.back[e.key]) and P.State(e.quest) == (e.kind == "from" and "open" or "ready") then
            c.back = c.back or {}
            c.back[e.key] = true
            from = i
            c.at[zone.area] = i
            current, keep, c.current = nil, nil, nil
            break
        end
    end
    for _, s in ipairs(steps) do
        if s.kind == "read" then s.rank = 0
        elseif s.off then s.rank = 1e5 + s.cost
        else s.rank = Rank(l, s, from) end
    end
    -- nobody goes to Stormwind only to see where the trainers are
    for i = #steps, 1, -1 do if steps[i].kind == "meet" and steps[i].rank >= 1000 and steps[i].dist > 700 then table.remove(steps, i) end end
    -- a zone without trainers: to the trainer only when the list has brought you to Stormwind anyway (S)
    if zone.away then
        local ok = {}
        for _, s in ipairs(steps) do
            if not ((s.kind == "spells" or s.kind == "learn" or s.kind == "rank" or s.kind == "meet") and s.dist > 700) then ok[#ok + 1] = s elseif keep == s then keep = nil end
        end
        steps = ok
    end
    local all = {}
    for i, s in ipairs(steps) do all[i] = s end
    -- too strong for you yet: it waits, the way goes on up to the next | of the list
    local low, first, stop -- the lowest level that helps, the first place that waits, how far you may go on
    if c.brave ~= level then
        for _, s in ipairs(steps) do
            local need = not s.off and Need(s) or 0
            if need > level then
                s.low = need
                local again
                if s.rank < 1000 then
                    for i = floor(s.rank) + 1, #l do if l[i].key == s.key then again = true break end end
                    if not again and (not first or s.rank < first) then first = s.rank end
                end
                if not again and (not low or need < low) then low = need end
            end
        end
        for i = first and floor(first) or #l + 1, #l do if l[i].stop then stop = i break end end
        local ok = {}
        -- handing in is never too hard: what is done in this place is handed in before you go anywhere else
        local function Close(s) return s.kind == "to" and s.dist < 700 or s.kind == "from" and not s.loot and s.dist < HUB end
        for _, s in ipairs(steps) do
            if not s.low and not (stop and not Close(s) and (s.quest or s.dist > 700) and s.rank > stop and s.rank < 1000) and not (low and s.out and s.kind ~= "from") then ok[#ok + 1] = s end
        end
        -- 31 Dec 2026 (Andreas: quests, no grinding): before you have to gain a level by fighting, first the errands
        -- in the city, where nobody has to be fought (the stretch of the list with the trainers), done as a whole ...
        local ahead = c.ahead
        if ahead and ahead.area ~= zone.area then ahead = nil end
        local function Stretch(lo, hi)
            local t, quest = {}, false
            for _, s in ipairs(steps) do
                if not s.low and not s.off and not s.loot and (s.rank > lo and s.rank <= hi or not s.quest and s.dist < 700 or Close(s)) and not (s.out and s.kind ~= "from") then
                    t[#t + 1] = s
                    if s.quest and s.rank > lo and s.rank <= hi then quest = true end
                end
            end
            return quest and t
        end
        local list = ahead and Stretch(ahead.lo, ahead.hi)
        if ahead and not list then ahead = nil end
        local function None() for _, s in ipairs(ok) do if s.rank < 1000 then return false end end return true end -- nothing of the list
        local function Later(all)
            local lo, city = stop, false
            for i = stop + 1, #l do
                city = city or l[i].trainer ~= nil
                if l[i].level and l[i].level > level + 1 then break end
                if l[i].stop or i == #l then
                    list = (all or city) and Stretch(lo, i)
                    if list then ahead = { area = zone.area, lo = lo, hi = i } break end
                    if city and not all then break end
                    lo, city = i, false
                end
            end
        end
        if not ahead and None() and stop then Later() end
        -- ... then the easiest of the goals that are a bit early, one level is no wall; only then what lies far ahead in the list
        if not ahead and None() and low then
            for _, s in ipairs(steps) do
                if s.low and not s.out and not s.off and (s.low == level + 1 or low > level + 1 and not s.pack and s.foe and s.foe <= level + 1) then s.risky = true; ok[#ok + 1] = s end
            end
        end
        if not ahead and None() and stop then Later(true) end
        c.ahead = ahead
        if ahead then ok = list end
        steps = ok
        if keep then
            local there
            for _, s in ipairs(steps) do if s == keep then there = true end end
            if not there then keep = nil end
        end
    else for _, s in ipairs(steps) do Need(s) end end
    table.sort(steps, function(a, b) if a.rank ~= b.rank then return a.rank < b.rank end return a.key < b.key end)
    -- a level that has to be reached before the list goes on
    local gate
    for i, e in ipairs(l) do if i >= from and e.level and level + 1 < e.level then gate = gate or { i, e.level } end end
    if gate and steps[1] and steps[1].rank > gate[1] and steps[1].rank < 1000 and not keep then steps, wait, inside = {}, gate[2], nil end

    local best = steps[1]
    if best and best.out and not best.off and inside then best, keep, steps, wait = nil, nil, {}, inside end
    -- nobody is left behind: first everybody in the place where you are, the nearest first, then on with the list
    if best and not keep and best.kind ~= "read" and not best.out then
        local near
        for _, s in ipairs(steps) do
            if (s.kind ~= "obj" and s.kind ~= "clue" or s.kind == "obj" and (s.rank >= 1000 or OneSpot(s))) and not s.loot and not s.off and not s.out and s.place and s.dist < HUB
                and (not near or s.dist < near.dist or s.dist == near.dist and s.rank < near.rank) then near = s end
        end
        if best.rank < 1000 and not (near and near ~= best) then if not c.ahead then c.at[zone.area] = math.max(from, math.min(floor(best.rank), first and floor(first) or 1e6)) end end
        best = near or best
    end
    if best and keep and best.kind ~= "read" and not (keep.out and not best.out) then best = keep end
    -- 31 Dec 2026 (Andreas: walked past the herbalism trainer on the way to a quest): trainers, tools and the inn come first
    -- when they cost hardly any detour
    if best and best.place and best.dist < 1e5 and best.kind ~= "read" then
        local pick, extra
        for _, s in ipairs(steps) do
            if (ASIDE[s.kind] or s.quest and ns.QUESTS[s.quest].craft) and s ~= best and not s.off and s.place and s.dist < 1e5 then
                local more = s.dist + ns.DistFrom(best.place, s.place) - best.dist
                if more < DETOUR and (not extra or more < extra) then pick, extra = s, more end
            end
        end
        if pick then best = pick; best.aside = true end
        -- 31 Dec 2026 (Andreas: Guard Thomas stood on the way to Goldshire): what is done is handed in when it lies on a long way,
        -- and a goal of your class quest is not walked past
        if best.dist > 400 and best.place then
            local to, extra
            for _, s in ipairs(steps) do
                if (s.kind == "to" or s.kind == "obj" and ns.QUESTS[s.quest].class and not s.low) and s ~= best and not s.off and not s.out and s.place and s.dist < best.dist then
                    local more = s.dist + ns.DistFrom(best.place, s.place) - best.dist
                    if (more < 250 or s.kind == "to" and s.dist < 250) and (not extra or more < extra) then to, extra = s, more end
                end
            end
            if to then best = to; best.aside = true end
        end
    end
    -- 31 Dec 2026 (Andreas: sent to the trainer with the wizards at Stone Cairn Lake still to do): before a long way first finish what
    -- you have taken and what can be done around you or with a small detour, wherever it stands in the list
    if best and best.kind ~= "read" and best.dist > STAY + 100 and best.dist < 1e6 then
        local pick
        for _, s in ipairs(all) do
            if s.kind == "obj" and not s.off and not s.out and not s.elite and s.place
                and (s.dist < STAY or best.place and best.dist > 900 and s.dist < best.dist and s.dist + ns.DistFrom(best.place, s.place) - best.dist < 450) and (not s.low or s.low == level + 1 and not s.pack)
                and (not pick or s.dist < pick.dist) then pick = s end
        end
        if pick then
            if pick.low then pick.risky = true end
            best = pick
            best.aside = true
            local there
            for _, s in ipairs(steps) do if s == pick then there = true end end
            if not there then steps[#steps + 1] = pick end
        end
    end
    -- 1 Jan 2027: a quest whose time is running comes before everything else
    for _, s in ipairs(steps) do
        local t = s.quest and ns.QUESTS[s.quest].timed
        if t and not s.off and (s.kind == "to" or s.kind == "obj" and t == true) and not (best and best.kind == "read") then
            if best ~= s then best = s; best.aside = true end
            break
        end
    end
    -- 31 Dec 2026 (Andreas): repair and sell in between. At once when it is urgent, else when somebody for it is near
    local want, why = ns.ShopNeed()
    if want and not (c.later.shop and now - c.later.shop < LATER) then
        local s = Step({}, "shop", nil, ns.SHOPS, { why = why })
        s.key, s.rank = "shop", 0
        if s.dist < 1e6 and (want == "now" or s.dist < SHOPNEAR and not (best and (best.kind == "read" or best.kind == "obj" and best.dist < SHOPNEAR))) then best = s end
    end
    -- 31 Dec 2026 (Andreas: "we MUST bring people to Dungar"): the flight master of Stormwind is a fixed step, the first one as soon
    -- as the way leads into the city or you are there; only what is done right where you stand comes before
    local city = ns.FLY[1]
    if not ns.CanFly(city) and not (c.later.taxi and now - c.later.taxi < LATER) and not (best and best.dist < 40) then
        local ok, map = pcall(C_Map.GetBestMapForUnit, "player")
        if (ok and map == city.map or best and best.place and best.place.map == city.map) and ns.Dist(city, pc, px, py) < 3000 then
            best = Step({}, "taxi", nil, { city })
            best.key, best.rank = "taxi", 0
        end
    end
    -- the same for the flight master of the zone you are in, once you are in his town
    if not (c.later.taxi and now - c.later.taxi < LATER) and not (best and (best.dist < 40 or best.kind == "taxi")) then
        for _, f in ipairs(ns.FLY) do
            if f.map == zone.map and not ns.CanFly(f) and ns.Dist(f, pc, px, py) < 250 then
                best = Step({}, "taxi", nil, { f })
                best.key, best.rank = "taxi", 0
            end
        end
    end
    -- a flight point you do not know yet and that is near
    if not (best and (best.kind == "shop" or best.kind == "read" or best.kind == "obj" and best.dist < SHOPNEAR)) and not (c.later.taxi and now - c.later.taxi < LATER) then
        local f = ns.NewFlight(pc, px, py)
        local d = f and ns.Dist(f, pc, px, py)
        -- nearer than the goal, or hardly out of the way
        if f and not (best and best.dist <= d and not (best.place and d + ns.DistFrom(f, best.place) - best.dist < 200)) then best = Step({}, "taxi", nil, { f }); best.key, best.rank = "taxi", 0 end
    end
    -- 31 Dec 2026 (Andreas, 505 experience before level 10): when the way leads out of town, the few fights before level 10 are
    -- worth it (talents, class quest, spells): level first, then the trainer, then on. Only for 10: at 12 it was nonsense, the
    -- quests bring the rest on the way (Andreas, 400 experience short, sent back to Eastvale)
    local push = c.push
    if push and level >= push then push = nil end
    if not push and best and best.place and best.dist > 500 and best.dist < 1e6 and not best.risky and not (c.later.push and now - c.later.push < LATER) then
        local miss = (UnitXPMax("player") or 0) - (UnitXP("player") or 0)
        local fight = 45 + 5 * level
        if miss <= 0 then -- nothing to say
        elseif level == 9 and best.place.map == 1453 and miss <= CITY * fight and ns.ClassTrainerDist(pc, px, py) < 1500 and Hunt(level, zone.map) then
            -- 31 Dec 2026 (Andreas): level 10 before the way to Stormwind: then the trainer, the class quest, and the city only once
            push = level + 1
        elseif level == 9 and best.quest and best.kind ~= "to" and miss <= PUSH * fight and ns.ClassTrainerDist(pc, px, py) < 900 then
            local wc, wx, wy = ns.At(best.place)
            -- only when the enemies are close by; otherwise the quests on the way bring the little that is missing
            local _, d = Hunt(level, zone.map)
            if ns.ClassTrainerDist(wc, wx, wy) > 500 and d and d < 1500 then push = level + 1 end
        end
    end
    -- started by an older version or meanwhile far away from everything: no way back only for that
    if push and push > level then
        local _, d = Hunt(level, zone.map)
        if push ~= 10 or not d or d > 1500 then push = nil end
    end
    c.push = push
    if push and push > level then
        local p, d, foe = Hunt(level, zone.map)
        if p then best = { kind = "level", push = true, level = push, key = "push", rank = 0, cost = 0, place = p, dist = d, foe = foe, miss = (UnitXPMax("player") or 0) - (UnitXP("player") or 0) }
        else c.push = nil end
    end
    -- 31 Dec 2026 (Andreas): from level 10 the guide says when a talent is to be chosen
    if not (c.later.talents and now - c.later.talents < LATER) then
        local e = ns.Talents.Due()
        if e then best = { kind = "talents", key = "talents", rank = 0, dist = 1e7, cost = 0, e = e } end
    end
    if not (best and (best.aside or best.kind == "shop" or best.kind == "taxi" or best.kind == "talents" or best.kind == "level")) then
        current = best and best.key
        c.current = current
    end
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
        -- what is complete is not listed any more (31 Dec 2026, Andreas: "still to get" means still)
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
    elseif low then
        local p, d, foe = Hunt(level - 1, zone.map)
        plan.now = { kind = "level", level = low, low = true, key = "level" .. low, place = p, dist = d, foe = foe }
    elseif wait then plan.now = { kind = "level", level = wait, key = "level" .. wait }
    elseif plan.done >= plan.total then plan.finished = true
    else plan.now = { kind = "none", key = "none" } end
    -- 31 Dec 2026 (Andreas: flight points whenever possible): first to the flight master when that is faster
    local go = plan.now
    -- 1 Jan 2027: between Stormwind and Ironforge, and through the pass into Loch Modan, the straight line leads into the mountains
    local road, riding = nil, false
    if go and go.place and not plan.stone then road, riding = ns.Road(go.place, pc) end
    if riding and go.kind ~= "corpse" then
        plan.now = { kind = "road", key = "road", goal = go, road = road, dist = 1e7 }
        plan.here, plan.area = {}, {}
    elseif go and go.place and not plan.stone and not (c.later.fly and now - c.later.fly < LATER) then
        local a, b = ns.Flight(go.place, go.dist, pc, px, py)
        -- a flight that does not get over the mountains is no help: then to the next place of the road, also with the gryphon
        if road and not (b and ns.Side(b.map) == ns.Side(go.place.map)) then a, b = ns.Flight(road, ns.Dist(road, pc, px, py), pc, px, py) end
        if a then plan.now = { kind = "fly", key = "fly", place = a, dist = ns.Dist(a, pc, px, py), to = b, goal = go }; plan.here, plan.area = {}, {} end
    end
    if road and plan.now == go then
        plan.now = { kind = "road", key = "road", place = road, dist = ns.Dist(road, pc, px, py), goal = go, road = road }
        plan.here, plan.area = {}, {}
    end
    P.last = plan
    return plan
end

-- "Later": the quest waits a while, the next one comes up
function P.Later()
    local s = P.last and P.last.now
    if s and s.kind == "corpse" then return end
    if s and s.kind == "road" then s = s.goal end
    if s and (s.kind == "fly" or s.kind == "taxi") then ns.C().later[s.kind] = time(); ns.Refresh() return end
    if s and s.kind == "talents" then ns.C().later.talents = time(); ns.Refresh() return end
    if s and s.kind == "shop" then ns.C().later.shop = time(); ns.Refresh() return end
    if s and s.push then ns.C().push, ns.C().later.push = nil, time(); ns.Refresh() return end
    if s and s.kind == "level" then if s.low then ns.C().brave = ns.Level() end
    elseif s and s.kind ~= "none" then ns.C().later[s.quest or s.key] = time() end
    current, held, ns.C().current = nil, nil, nil
    ns.Refresh()
end
-- 30 Dec 2026 (Andreas): once more from the first line of the list of this zone, to catch what was missed. What is done stays done.
function P.Restart()
    local c = ns.C()
    c.at, c.later, c.no, c.current, c.brave, c.push, c.back, c.skip = c.at or {}, {}, nil, nil, nil, nil, nil, nil
    c.at[c.area or 0], c.ahead = nil, nil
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
    local reached = math.max(ns.C().at and ns.C().at[ns.ZONES[zi].area] or 1, done[4] or 1)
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
-- the player chose a zone
function P.Choose(area)
    local c = ns.C()
    if ns.ZoneIndex(area) then c.area = area end
    current, held, c.current = nil, nil, nil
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
    local order = { to = 1, from = 2, spells = 3, learn = 4, rank = 4, meet = 4, buy = 5, shop = 5, taxi = 5, bind = 6, clue = 7 }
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
    if ns.NOTE and ns.NOTE[s.quest] then Line(TX(ns.NOTE[s.quest]), "ffd100") end
    Line(TX("Quest level %d"):format(q.ql) .. (s.foe and ", " .. TX("enemies up to level %d"):format(s.foe) .. (s.pack and ", " .. TX("several at once") or "") or ""))
    return table.concat(lines, "\n")
end

-- goals that need a word: where to get it
ns.NOTE = { [92749] = "Made by engineers (Rough Dynamite), otherwise from the auction house or another player. If you do not want to buy it now: Later." }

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
    if s.push then
        return TX("Reach level %d"):format(s.level), TX("Only %d experience to go. At level 10 there are talents and your class quest, so do it before the way leads out of here."):format(s.miss)
            .. "\n" .. TX("Good until then: %s (up to level %d)"):format(s.place.name, s.foe) .. (s.place.tip and "\n|cffa9b3c0" .. s.place.tip .. "|r" or "")
    end
    if s.kind == "level" and s.low then
        local t = TX("The next goals have enemies that are too strong for you. At level %d you have it easier."):format(s.level)
        if s.place then t = t .. "\n" .. TX("Good until then: %s (up to level %d)"):format(s.place.name, s.foe) .. (s.place.tip and "\n|cffa9b3c0" .. s.place.tip .. "|r" or "") end
        return TX("Reach level %d"):format(s.level), t
    end
    if s.kind == "talents" then return ns.Talents.StepText(s.e) end
    if s.kind == "fly" then
        local t = ns.StepText(s.goal)
        return who, TX("Fly to: %s"):format(ns.ZoneName(s.to.map)) .. "\n|cffa9b3c0" .. TX("From there on to: %s"):format(s.goal.place.name and s.goal.kind ~= "obj" and s.goal.place.name or t) .. "|r"
    end
    if s.kind == "road" then
        local t = ns.StepText(s.goal)
        return s.place and who or TX("On the way"), TX(s.road.text) .. "\n|cffa9b3c0" .. TX("From there on to: %s"):format(s.goal.place.name and s.goal.kind ~= "obj" and s.goal.place.name or t) .. "|r"
    end
    if s.kind == "taxi" then return who, TX("Talk to the flight master, then you can fly from here.") end
    if s.kind == "shop" then return who, TX("Repair and sell") .. "\n|cffffd100" .. s.why .. "|r" end
    if s.kind == "level" then return TX("Reach level %d"):format(s.level), TX("No quest here is open for your level. Fight enemies until then.") end
    if s.kind == "corpse" then return TX("You died"), s.place and TX("Go back to your body. After that it goes on where you were.") or TX("After that it goes on where you were.") end
    if s.kind == "none" then return TX("Nothing open right now"), TX("The rest needs something that is not known yet.") end
    if s.kind == "spells" then
        local names = {}
        for i = 1, math.min(6, #s.spells) do names[i] = ns.SpellName(s.spells[i].id) or "?" end
        local t = #s.spells == 1 and TX("Learn a new spell") or TX("Learn %d new spells"):format(#s.spells)
        return who or t, t .. ": " .. table.concat(names, ", ") .. (#s.spells > 6 and ", ..." or "") .. " (" .. ns.Money(s.sum) .. ")"
            .. (s.enough < #s.spells and "\n" .. TX("Your money is enough for %d of them."):format(s.enough) or "")
    elseif s.kind == "read" and s.start then
        local n = ns.QuestName(s.start)
        return ItemName(s.item, { n, n }), TX("Right-click it in your bag: it starts \"%s\"."):format(n)
    elseif s.kind == "read" then
        return ItemName(s.item, BOOKNAME[s.line]), s.prof and TX("Read the book in your bag: it teaches %s."):format(s.prof.name) or TX("Read the book in your bag.")
    elseif s.bring then
        local b, name = s.bring, ns.QuestName(s.quest)
        local need, item = b.need[2] .. " x " .. ItemName(b.need[1], { b.need[3], b.need[4] }), ItemName(b.item, b.names)
        local t = s.kind == "buy" and TX("Buy: %s"):format(need) or TX("Hand in %s here, you get \"%s\"."):format(need, item)
        return who or t, t .. "\n|cffa9b3c0" .. TX("Without \"%s\" in your bag nobody offers you \"%s\"."):format(item, name) .. "|r"
    elseif s.kind == "buy" then
        if s.bait then return who, TX("Buy: %s"):format(s.bait) .. "\n" .. TX("For \"%s\", then you do not have to come back."):format(ns.QuestName(s.quest)) end
        local t = TX("Buy: %s"):format(ItemName(s.item, TOOLNAME[s.line]))
        return who or t, who and t or ""
    end
    if s.kind == "clue" then return who, TX(ns.SECRETS[s.quest].steps[s.index].text) end
    if s.kind == "bind" then return who, TX("Set your hearthstone here (%s)"):format(s.town) end
    -- first who to go to, then what for (30 Dec 2026, Andreas: some quests are named after a person)
    if s.kind == "meet" then
        return who, (s.prof and TX("Your trainer for %s in Stormwind."):format(s.prof.name) or TX("Your class trainer in Stormwind.")) 
            .. (s.index == "class" and #ns.NewSpells() > 0 and "\n" .. TX("You can learn %d new spells right now."):format(#ns.NewSpells()) or "")
            .. "\n|cffa9b3c0" .. TX("Remember this place, you will come back here to learn.") .. "|r"
    end
    if s.kind == "rank" then return who, TX("%s: learn the next rank, up to skill %d (%s)"):format(s.prof.name, s.up.max, ns.Money(s.up.cost or 0)) end
    if s.kind == "learn" then
        local t = TX("Learn %s"):format(s.prof.name)
        return who or t, who and t or ""
    end
    local name = ns.QuestName(s.quest)
    if s.kind == "from" or s.kind == "to" then
        local item = s.loot and ItemName(s.loot, { "", "" }) or ""
        if item ~= "" then local l = TX("Get \"%s\", it starts \"%s\""):format(item, name); return who or l, who and l or "" end
        local t = (s.kind == "to" and TX("Hand in \"%s\"") or s.loot and TX("Get the item that starts \"%s\"") or TX("Take \"%s\"")):format(name)
        return who or t, who and t or ""
    end
    -- the game writes "Kobold Vermin slain: 6/10"; the numbers stand on the right
    local t = s.text or who or "?"
    if s.need and s.need > 1 then t = t:gsub("^%d+/%d+%s+", ""):gsub("%s*:%s*%d+%s*/%s*%d+%s*$", "") end
    if s.mates then t = t .. " |cffff9933(" .. TX("elite, look for others") .. ")|r"
    elseif s.elite then t = t .. " |cffff9933(" .. TX("strong enemy, elite") .. ")|r"
    elseif s.risky then t = t .. "\n|cffff9933" .. (s.pack and TX("Several as strong as you stand together: go in rested and lure them out one by one.") or TX("As strong as you: one at a time, and rest in between.")) .. "|r" end
    -- the enemies here can carry the start of another quest: worth a look, not worth a wait (31 Dec 2026)
    if s.kind == "obj" then
        for id, q in pairs(ns.QUESTS) do
            if q.luck and q.loot and q.zone == (ns.QUESTS[s.quest] or q).zone and P.State(id) == "luck" then
                for _, f in ipairs(q.from or {}) do
                    local hit
                    for _, pt in ipairs(s.points or {}) do if pt.npc == f[1] then hit = true break end end
                    if hit then
                        local item = ItemName(q.loot, { "", "" })
                        t = t .. "\n|cffa9b3c0" .. (item ~= "" and TX("With luck they drop \"%s\": right-click it, it starts \"%s\"."):format(item, ns.QuestName(id)) or TX("With luck they drop something that starts \"%s\"."):format(ns.QuestName(id))) .. "|r"
                        break
                    end
                end
            end
        end
    end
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
    -- where the goals and the end are: what lies in another zone is taken here and done there (P.Make, Outside)
    if q.obj and not q.class and not q.skill then
        q.goalMaps = {}
        for _, o in ipairs(q.obj) do
            for i = 2, #o do for k = 4, #o[i] do q.goalMaps[o[i][k][1]] = true end end
        end
    end
    -- handed in outside of the zone and Stormwind
    q.fromMaps = {}
    for _, t in ipairs(q.from or {}) do for k = 4, #t do q.fromMaps[t[k][1]] = true end end
    if q.to then
        q.endMaps = {}
        for _, t in ipairs(q.to) do for k = 4, #t do q.endMaps[t[k][1]] = true end end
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
            "PLAYER_LEVEL_UP", "SKILL_LINES_CHANGED", "ZONE_CHANGED_NEW_AREA", "QUEST_DATA_LOAD_RESULT", "BAG_UPDATE_DELAYED", "SPELLS_CHANGED", "GROUP_ROSTER_UPDATE", "HEARTHSTONE_BOUND", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST",
            "UPDATE_INVENTORY_DURABILITY", "TAXIMAP_OPENED", "UI_INFO_MESSAGE", "MERCHANT_SHOW", "MERCHANT_CLOSED" }) do
            pcall(ev.RegisterEvent, ev, e)
        end
        return
    elseif event == "QUEST_ACCEPTED" then
        ns.Taken(type(b) == "number" and b or a) -- (log index, quest) or (quest)
    elseif event == "QUEST_TURNED_IN" then ns.TurnedIn(a)
    elseif event == "SKILL_LINES_CHANGED" then ns.WipeSkills(); ns.WipeSpells()
    elseif event == "MERCHANT_SHOW" then ns.AtShop()
    elseif event == "TAXIMAP_OPENED" then ns.AtTaxi()
    elseif event == "UI_INFO_MESSAGE" then
        if not (ERR_NEWTAXIPATH and (a == ERR_NEWTAXIPATH or b == ERR_NEWTAXIPATH)) then return end
        ns.AtTaxi()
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
