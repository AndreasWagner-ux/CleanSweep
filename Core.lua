-- CleanSweep [Forever] - saved data, places, distances and what the game knows about a quest.
-- License: GPL-3.0-or-later

local ADDON, ns = ...
local TX = ns.TX
local DE = ns.DE
local QL = C_QuestLog or {}

ns.DB = NexusDB_AW_API

------------------------------------------------------------
-- Saved data
------------------------------------------------------------
-- CleanSweepDB: base, notes; CleanSweepCharDB: settings, profs = { [key] = true } or false (none wanted), nil = not asked yet,
-- later = { [quest] = time } put off with "Later", area = the zone being done, at = { [area] = place in its list }
-- 1 Jan 2027 (Andreas: he switched something off for one character, and it was back later): every character has its own
-- settings. CleanSweepDB.base = what was set for all before, a new character starts with it.
local function Copy(t)
    if type(t) ~= "table" then return t end
    local n = {}
    for k, v in pairs(t) do n[k] = Copy(v) end
    return n
end
function ns.InitDB()
    CleanSweepDB = CleanSweepDB or {}
    CleanSweepCharDB = CleanSweepCharDB or {}
    CleanSweepDB.base = CleanSweepDB.base or CleanSweepDB.settings or {}
    CleanSweepCharDB.settings = CleanSweepCharDB.settings or Copy(CleanSweepDB.base)
    CleanSweepDB.settings = CleanSweepCharDB.settings -- everybody reads it here
    local s = CleanSweepDB.settings
    if s.units == nil then s.units = DE and "m" or "yd" end
    CleanSweepCharDB.later = CleanSweepCharDB.later or {}
end
function ns.S() return CleanSweepDB.settings end
function ns.C() return CleanSweepCharDB end
function ns.Print(text) print("|cff80d4ffClean Sweep|r " .. text) end
function ns.Level() return ns.newLevel or UnitLevel("player") or 1 end

------------------------------------------------------------
-- Places and distances
------------------------------------------------------------
local worldCache = {}
function ns.World(map, x, y)
    if not (map and x and y and C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return end
    local ok, cont, pos = pcall(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(x / 100, y / 100))
    if not ok or not cont or not pos then return end
    local wx, wy = pos.x, pos.y
    if pos.GetXY then wx, wy = pos:GetXY() end
    if type(wx) ~= "number" then return end
    return cont, wx, wy
end
function ns.PlayerWorld()
    if not (C_Map and C_Map.GetBestMapForUnit) then return end
    local ok, map = pcall(C_Map.GetBestMapForUnit, "player")
    if not ok or type(map) ~= "number" then return end
    local ok2, pos = pcall(C_Map.GetPlayerMapPosition, map, "player")
    if not ok2 or not pos or not pos.GetXY then return end
    local x, y = pos:GetXY()
    if type(x) ~= "number" then return end
    return ns.World(map, x * 100, y * 100)
end
-- 30 Dec 2026 (Andreas: died in the mine and was sent to the marshal, who stands next to the graveyard)
-- dead: where your body lies, false while the game does not say it
function ns.Body()
    local ok, dead = pcall(UnitIsDeadOrGhost, "player")
    if not ok or dead ~= true then return end
    local ok2, here = pcall(C_Map.GetBestMapForUnit, "player")
    for _, map in ipairs({ ok2 and here or 1429, 1429, 1453, 1436, 1431, 1433 }) do
        local ok3, pos = pcall(C_DeathInfo and C_DeathInfo.GetCorpseMapPosition or error, map)
        if ok3 and pos and pos.GetXY then
            local x, y = pos:GetXY()
            if type(x) == "number" and (x > 0 or y > 0) then return { map = map, x = x * 100, y = y * 100, name = TX("Your body") } end
        end
    end
    return false
end
local function WorldOf(p)
    local key = p.map * 1e6 + math.floor(p.x * 10) * 1000 + math.floor(p.y * 10)
    local w = worldCache[key]
    if not w then
        w = { ns.World(p.map, p.x, p.y) }
        if w[1] then worldCache[key] = w end
    end
    return w
end
ns.At = function(p) local w = WorldOf(p) return w[1], w[2], w[3] end
-- yards; 1e6 = other continent, 1e7 = unknown
function ns.Dist(p, pc, px, py)
    if not pc then return 1e7 end
    local w = WorldOf(p)
    if not w[1] then return 1e7 end
    if w[1] ~= pc then return 1e6 end
    return math.sqrt((w[2] - px) ^ 2 + (w[3] - py) ^ 2)
end
function ns.DistFrom(p, q)
    local w = WorldOf(q)
    return ns.Dist(p, w[1], w[2], w[3])
end
function ns.DistText(d)
    if not d or d >= 1e7 then return nil end
    if d >= 1e6 then return TX("other continent") end
    if ns.S().units == "m" then
        local m = d * 0.9144
        if m >= 1000 then
            local t = string.format("%.1f km", m / 1000)
            return DE and (t:gsub("%.", ",")) or t
        end
        return math.floor(m + 0.5) .. " m"
    end
    return math.floor(d + 0.5) .. " yd"
end
function ns.ZoneName(map)
    local ok, info = pcall(C_Map.GetMapInfo, map)
    return ok and info and info.name or "?"
end
function ns.AreaName(area)
    local ok, n = pcall(C_Map.GetAreaInfo, area)
    local i = ns.ZoneIndex(area)
    return ok and type(n) == "string" and n ~= "" and n or i and ns.ZONES[i].name or "?"
end

------------------------------------------------------------
-- Hidden quests: the giver offers nothing until you have followed the clues (30 Dec 2026, Andreas: Ada Gelhardt)
------------------------------------------------------------
-- lv = level from which it is suggested; steps: id = npc (object: -id), done = talked to / clicked, saved in C().clue
ns.SECRETS = {
    [95771] = { lv = 9, steps = {
        { id = 205278, map = 1453, x = 49.28, y = 46.28, name = DE and "Bruder Romulus" or "Brother Romulus", text = "Hidden quest, clue 1 of 3: ask him in the Cathedral of Light what is wrong." },
        { id = -402215, map = 1453, x = 45.2, y = 43.6, name = DE and "Verkohlte Notiz" or "Charred Note", text = "Hidden quest, clue 2 of 3: the note lies at the very bottom of the catacombs under the cathedral, on a stone slab beside a burning candle. Take the stairs near Brother Romulus and read it." },
        { id = 205153, map = 1431, x = 4.41, y = 28.35, name = "Ada Gelhardt", text = "Hidden quest, clue 3 of 3: tell her the words about the candle from the note, then that Brother Romulus sent you. She attacks (level 10) and gives up in the end. After that she has the quest for you." },
    } },
}
for id, e in pairs(ns.SECRETS) do if ns.QUESTS and ns.QUESTS[id] then ns.QUESTS[id].lv = e.lv end end
function ns.Clue(id)
    local e = ns.SECRETS[id]
    local n = e and ns.C().clue and ns.C().clue[id] or 1
    return e and e.steps[n], n
end
local function ClueDone(id, n)
    local c = ns.C()
    c.clue = c.clue or {}
    c.clue[id] = math.min(#ns.SECRETS[id].steps, math.max(c.clue[id] or 1, n + 1))
    ns.Refresh()
end
-- you talked to somebody or clicked something
function ns.Met(who)
    for id, e in pairs(ns.SECRETS) do
        local _, now = ns.Clue(id)
        for n, s in ipairs(e.steps) do if s.id == who and n >= now and ns.Level() >= e.lv then ClueDone(id, n) end end
    end
end
-- the note may open without telling the addon: two minutes beside it count as found
local beside = {}
function ns.Beside(id, n, dist)
    if ns.SECRETS[id].steps[n].id > 0 or dist > 25 then beside[id] = nil return end
    beside[id] = beside[id] or GetTime()
    if GetTime() - beside[id] > 120 then beside[id] = nil; ClueDone(id, n) end
end

-- who you are talking to: npc id, object: -id
function ns.Talking()
    local ok, kind, id = pcall(function()
        local g = UnitGUID("npc") or UnitGUID("questnpc")
        if not g then return end
        local k, i = g:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)")
        return k, tonumber(i)
    end)
    return ok and id and (kind == "GameObject" and -id or id) or nil
end

------------------------------------------------------------
-- The inn of a zone and the hearthstone (30 Dec 2026, Andreas: set it in Goldshire)
------------------------------------------------------------
-- ns.INNS: [index in ZONES] = innkeeper; names = how the game may call the place in GetBindLocation
local STONE = 6948
local function Bound()
    local ok, n = pcall(GetBindLocation)
    return ok and type(n) == "string" and n ~= "" and n or nil
end
-- the inn the hearthstone leads to, if it is one of ours
function ns.BoundInn()
    local at, mine = Bound(), ns.C().inn
    if not at then return end
    for _, inn in pairs(ns.INNS) do
        if inn.names[at] or mine and mine.npc == inn.npc and mine.at == at then return inn end
    end
end
-- HEARTHSTONE_BOUND: whatever the game calls this place, it is the inn you stand in
function ns.JustBound()
    C_Timer.After(0.5, function()
        local pc, px, py = ns.PlayerWorld()
        ns.C().inn = nil
        for _, inn in pairs(ns.INNS) do
            if ns.Dist(inn, pc, px, py) < 60 then ns.C().inn = { npc = inn.npc, at = Bound() } end
        end
        ns.Refresh()
    end)
end
function ns.StoneReady()
    local count = (C_Item and C_Item.GetItemCount) or GetItemCount
    local cool = (C_Container and C_Container.GetItemCooldown) or (C_Item and C_Item.GetItemCooldown) or GetItemCooldown
    local ok, ready = pcall(function()
        if count(STONE) < 1 then return false end
        local _, duration = cool(STONE)
        return duration < 2 -- the global cooldown does not count
    end)
    return ok and ready
end

------------------------------------------------------------
-- Repair and sell (31 Dec 2026, Andreas)
------------------------------------------------------------
-- ns.SHOPS: they repair and buy; places from NexusDB, in the files of the zones, so that its big list does not have to be loaded
local AGAIN = 900 -- seconds: after a visit it does not ask again for what you wanted to keep
local sold, repaired = -AGAIN, -AGAIN
function ns.AtShop()
    sold = GetTime()
    if CanMerchantRepair and CanMerchantRepair() then repaired = GetTime() end
end
-- the most worn piece, 0 to 1
local function Worn()
    local low = 1
    for slot = 1, 18 do
        local ok, now, max = pcall(GetInventoryItemDurability, slot)
        if ok and now and max and max > 0 and now / max < low then low = now / max end
    end
    return low
end
-- free places in the normal bags, nil = the game does not say it
local function Free()
    local fn = (C_Container and C_Container.GetContainerNumFreeSlots) or GetContainerNumFreeSlots
    local n
    for bag = 0, 4 do
        local ok, free, kind = pcall(fn, bag)
        if ok and type(free) == "number" and (kind or 0) == 0 then n = (n or 0) + free end
    end
    return n
end
-- "now" = go there first, "soon" = when somebody is near, nil = not needed; and the reason
function ns.ShopNeed()
    if MerchantFrame and MerchantFrame:IsShown() then return end
    local t, want, why = GetTime(), nil, {}
    local worn, free = Worn(), Free()
    if t - repaired >= AGAIN and worn <= 0.6 then
        want = worn <= 0.25 and "now" or "soon"
        why[1] = TX("Your most worn piece is at %d%%."):format(math.floor(worn * 100))
    end
    if t - sold >= AGAIN and free and free <= 4 then
        want = free <= 1 and "now" or want or "soon"
        why[#why + 1] = free == 1 and TX("Only one free place left in your bags.") or TX("%d free places left in your bags."):format(free)
    end
    return want, table.concat(why, " ")
end

------------------------------------------------------------
-- What the game says about a quest
------------------------------------------------------------
local function Try(f, ...)
    if not f then return end
    local ok, v = pcall(f, ...)
    if ok then return v end
end
local turned = {} -- handed in since login: the game needs a moment until it says so itself
function ns.TurnedIn(id) turned[id] = true end
function ns.Taken(id) turned[id] = nil end
function ns.On(id) return not turned[id] and Try(QL.IsOnQuest, id) == true end
function ns.Done(id) return turned[id] or Try(QL.IsQuestFlaggedCompleted, id) == true end
function ns.Ready(id) return Try(QL.IsComplete, id) == true or Try(QL.ReadyForTurnIn, id) == true end
function ns.Objectives(id)
    local l = Try(QL.GetQuestObjectives, id)
    return type(l) == "table" and l or {}
end
-- the name in the client language, else from the data
function ns.QuestName(id)
    local n = Try(QL.GetTitleForQuestID, id)
    if type(n) == "string" and n ~= "" then return n end
    local q = ns.QUESTS[id]
    return q and (DE and q.d or q.n) or "?"
end

------------------------------------------------------------
-- Professions
------------------------------------------------------------
-- { key, skill line, name in the client language, second = cooking, fishing, first aid }
local profs
function ns.Profs()
    if profs then return profs end
    profs = {}
    local ok, all = pcall(ns.DB.Professions)
    for _, p in ipairs(ok and all or {}) do
        profs[#profs + 1] = { key = p.key, line = p.line, name = DE and p.de or p.name, second = p.second }
    end
    table.sort(profs, function(a, b) return a.name < b.name end)
    return profs
end
-- skill lines this character has learned
local learned, highest = nil, {} -- highest = the most the learned rank allows: 75, 150 ...
function ns.WipeSkills() learned = nil end
local function Learned()
    if learned then return learned end
    learned = {}
    local list = { GetProfessions and GetProfessions() }
    if GetProfessions then
        for i = 1, 6 do
            local idx = select(i, GetProfessions())
            if idx then
                local ok, _, _, rank, max, _, _, line = pcall(GetProfessionInfo, idx)
                if ok and line then learned[line] = rank or 1; highest[line] = max end
            end
        end
    end
    if #list == 0 and not next(learned) and GetNumSkillLines and GetSkillLineInfo then
        for i = 1, GetNumSkillLines() or 0 do
            local ok, name, header, _, rank = pcall(GetSkillLineInfo, i)
            if ok and name and not header then
                for _, p in ipairs(ns.Profs()) do if p.name == name then learned[p.line] = rank or 1 end end
            end
        end
    end
    return learned
end
function ns.Skill(line) return Learned()[line] or 0 end
function ns.WantsProf(line)
    local w = ns.C().profs
    for _, p in ipairs(ns.Profs()) do
        if p.line == line then return ns.Skill(line) > 0 or (w and w[p.key]) and true or false, p end
    end
    return ns.Skill(line) > 0
end
-- who teaches the first rank of a profession; second and third value: level and copper it takes
local teachers = {}
function ns.ProfTeachers(p)
    local e = teachers[p.key]
    if e then return e[1], e[2], e[3] end
    local out = {}
    local ok, ranks = pcall(ns.DB.ProfessionRanks, p.key)
    local first = ok and ranks and ranks[1]
    local ok2, list = pcall(ns.DB.Teachers, first and first.id)
    for _, t in ipairs(ok2 and list or {}) do
        local n = type(t) == "table" and (t.npc or t[1]) or t
        local ok3, who = pcall(ns.DB.Trainer, n)
        if ok3 and who and who.map and who.x then out[#out + 1] = { map = who.map, x = who.x, y = who.y, name = who.name, npc = n } end
    end
    teachers[p.key] = { out, first and first.level or 0, first and first.cost or 0 }
    return out, teachers[p.key][2], teachers[p.key][3]
end

-- 31 Dec 2026 (Andreas: visits to the trainers in Stormwind): the next rank of a learned profession, when skill, level and
-- money are enough: { id, max, cost }, trainers
local rankTeachers = {}
function ns.NextRank(p)
    local skill, max = ns.Skill(p.line), highest[p.line]
    if skill == 0 or not max or max == 0 then return end
    local ok, ranks = pcall(ns.DB.ProfessionRanks, p.key)
    for _, r in ipairs(ok and ranks or {}) do
        if r.max > max then
            if skill < r.skill or ns.Level() < (r.level or 0) or (GetMoney() or 0) < (r.cost or 0) then return end
            local out = rankTeachers[r.id]
            if not out then
                out = {}
                local ok2, list = pcall(ns.DB.Teachers, r.id)
                for _, t in ipairs(ok2 and list or {}) do
                    local n = type(t) == "table" and (t.npc or t[1]) or t
                    local ok3, who = pcall(ns.DB.Trainer, n)
                    if ok3 and who and who.map and who.x then out[#out + 1] = { map = who.map, x = who.x, y = who.y, name = who.name, npc = n } end
                end
                rankTeachers[r.id] = out
            end
            return r, out
        end
    end
end

-- 31 Dec 2026 (Andreas): it does not matter whether there is something to learn, players should know where their trainers in
-- Stormwind are: { [key] = { trainers, profession or nil } }, only those you have not been to yet (C().met)
local CITY = 1453
local cityTeachers
function ns.Unmet()
    if not cityTeachers then
        cityTeachers = {}
        local all = {}
        local ok, list = pcall(ns.DB.ClassTrainers, (select(2, UnitClass("player"))))
        for _, t in ipairs(ok and list or {}) do if t.map == CITY and not t.top then all[#all + 1] = t end end
        cityTeachers.class = { all }
        for _, p in ipairs(ns.Profs()) do
            local out = {}
            for _, t in ipairs((ns.ProfTeachers(p))) do if t.map == CITY then out[#out + 1] = t end end
            cityTeachers[p.key] = { out, p }
        end
    end
    local met, left = ns.C().met or {}, {}
    for key, e in pairs(cityTeachers) do
        if not met[key] and #e[1] > 0 and (key == "class" or ns.WantsProf(e[2].line)) then left[key] = e end
    end
    return left
end
-- a few seconds beside one of them, or gone again after that: you have been there
local since = {}
function ns.Meet(pc, px, py)
    for key, e in pairs(ns.Unmet()) do
        local near
        for _, t in ipairs(e[1]) do if ns.Dist(t, pc, px, py) < 10 then near = true end end
        if near then since[key] = since[key] or GetTime() end
        if since[key] and (not near or GetTime() - since[key] >= 6) then
            ns.C().met = ns.C().met or {}
            ns.C().met[key] = true
        end
    end
end

------------------------------------------------------------
-- New spells at the class trainer (30 Dec 2026, Andreas: at level 4 there was already something to learn)
------------------------------------------------------------
local CLASS = select(2, UnitClass("player"))
local RACE = select(3, UnitRace("player"))
local BANK = (Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player) or 0
local spells, byId, needs, above -- all of the class; id -> entry; id -> what needs it; id -> its higher ranks
local function Spells()
    if spells then return spells end
    spells, byId, needs, above = {}, {}, {}, {}
    local side = UnitFactionGroup("player")
    local ok, all = pcall(ns.DB.ClassSpells, CLASS)
    for _, e in ipairs(ok and all or {}) do
        if (not e.race or e.race == RACE) and (not e.faction or e.faction == side) and not e.pet and not e.portal then
            spells[#spells + 1] = e
            byId[e.id] = e
            for _, r in ipairs(e.req or {}) do needs[r] = needs[r] or {}; table.insert(needs[r], e.id) end
        end
    end
    local ok2, groups = pcall(ns.DB.ReplacedSpells, CLASS)
    for _, g in ipairs(ok2 and groups or {}) do
        for i, id in ipairs(g) do
            above[id] = {}
            for k = i + 1, #g do table.insert(above[id], g[k]) end
        end
    end
    return spells
end
function ns.SpellName(id)
    local n = Try(C_Spell and C_Spell.GetSpellName, id)
    return type(n) == "string" and n ~= "" and n or nil
end
local function Direct(id)
    local B = C_SpellBook
    if B and B.IsSpellKnown then
        return Try(B.IsSpellKnown, id, BANK) == true or Try(B.IsSpellInSpellBook, id, BANK, false) == true
    end
    return Try(IsPlayerSpell, id) == true or Try(IsSpellKnown, id) == true
end
local known = {}
function ns.WipeSpells() wipe(known) end
local function Known(id)
    if known[id] ~= nil then return known[id] end
    known[id] = false -- against loops
    local v = Direct(id)
    for _, h in ipairs(not v and above[id] or {}) do if Direct(h) then v = true break end end
    -- a higher rank of the same name means this one was learned
    if not v then
        local name = ns.SpellName(id)
        for _, h in ipairs(needs[id] or {}) do
            if name and ns.SpellName(h) == name and Known(h) then v = true break end
        end
    end
    known[id] = v
    return v
end
-- what can be learned now if the money is enough for one of them, the cheapest first:
-- { spells }, sum in copper, trainers that teach some of it, for how many the money is enough
-- does the class trainer have something new for you at exactly this level?
function ns.SpellsAt(level)
    for _, s in ipairs(Spells()) do
        if s.level == level and (s.cost or 0) > 0 and not s.skills and not Known(s.id) and (not s.talent or Known(s.talent)) then return true end
    end
    return false
end
-- how far to the nearest trainer who teaches your class up to the top?
function ns.ClassTrainerDist(pc, px, py)
    local ok, all = pcall(ns.DB.ClassTrainers, CLASS)
    local best = 1e7
    for _, t in ipairs(ok and all or {}) do if not t.top then best = math.min(best, ns.Dist(t, pc, px, py)) end end
    return best
end
function ns.NewSpells()
    local level, money, list = ns.Level(), GetMoney() or 0, {}
    local pick = WhereToTrainCharDB and WhereToTrainCharDB.pick or {} -- unticked in Where to Train?: not wanted
    for _, s in ipairs(Spells()) do
        if s.level <= level and (s.cost or 0) > 0 and pick[s.id] ~= false and not Known(s.id) and (not s.talent or Known(s.talent)) and not s.skills then
            local ready = true
            for _, r in ipairs(s.req or {}) do if not Known(r) then ready = false break end end
            if ready then list[#list + 1] = s end
        end
    end
    table.sort(list, function(a, b) if a.cost ~= b.cost then return a.cost < b.cost end return a.id < b.id end)
    -- 30 Dec 2026 (Andreas): name all of them, also when the money is not enough for all: he chooses
    local sum, enough, low = 0, 0, nil
    for _, s in ipairs(list) do
        sum = sum + s.cost
        if sum <= money then enough = enough + 1 end
        if s.cost <= money and (not low or s.level < low) then low = s.level end
    end
    if not low then return {}, 0, {}, 0 end
    local ok, all = pcall(ns.DB.ClassTrainers, CLASS)
    local who = {}
    for _, t in ipairs(ok and all or {}) do if not t.top or low <= t.top then who[#who + 1] = t end end
    return list, sum, who, enough
end
function ns.Money(c)
    local g, s, k = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
    local t = {}
    if g > 0 then t[#t + 1] = g .. " " .. TX("gold") end
    if s > 0 then t[#t + 1] = s .. " " .. TX("silver") end
    if k > 0 or #t == 0 then t[#t + 1] = k .. " " .. TX("copper") end
    return table.concat(t, " ")
end
