-- CleanSweep [Forever] - help with the talents (31 Dec 2026, Andreas): no window of our own. The hints stand in the talent
-- window of the game: beside every tree what it is good for, on the talents the level they are due, a gold frame around the next one.
-- Nothing is learned by itself. The guide says when there is a point to spend (kind "talents" in Plan.lua).
-- License: GPL-3.0-or-later

local ADDON, ns = ...
local TX, UI = ns.TX, ns.UI

local M = {}
ns.Talents = M
local MY = select(2, UnitClass("player"))
local D = ns.TALENTS[MY]
local floor = math.floor

------------------------------------------------------------
-- The data: rows, orders
------------------------------------------------------------
local home = {} -- [talent] = { tree, row, number in the row }
for t, tree in ipairs(D and D.trees or {}) do
    tree.rows = {}
    for row in tree.grid:gmatch("[^|]+") do
        local r = {}
        for name, max in row:gmatch("([^,:]+):(%d+)") do
            r[#r + 1] = { name = name, max = tonumber(max) }
            home[name] = { t, #tree.rows + 1, #r }
        end
        tree.rows[#tree.rows + 1] = r
    end
    tree.points = {}
    for name, n in tree.order:gmatch("([^,]-) (%d+)%f[%D]") do
        for _ = 1, tonumber(n) do tree.points[#tree.points + 1] = name end
    end
end

------------------------------------------------------------
-- Reading the talents of the game
------------------------------------------------------------
local function Active()
    local S = C_SpecializationInfo
    local g = S and S.GetActiveSpecGroup and S.GetActiveSpecGroup() or 1
    local id = S and S.GetCombatConfigIDForSpecGroup and S.GetCombatConfigIDForSpecGroup(g)
    return id or C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_ClassTalents.GetActiveConfigID(), g
end
local function NameOf(id, node, english)
    local entry = node.entryIDs and node.entryIDs[1] and C_Traits.GetEntryInfo(id, node.entryIDs[1])
    local def = entry and entry.definitionID and C_Traits.GetDefinitionInfo(entry.definitionID)
    if not def then return english end
    if def.overrideName and def.overrideName ~= "" then return def.overrideName end
    return def.spellID and C_Spell.GetSpellName(def.spellID) or english
end
-- { trees = { { name, spent, right, top } }, free = points left, staged, at = { [talent] = { node, name, rank, max, edge } }, sure }
local function Read(id)
    local cfg = id and C_Traits.GetConfigInfo(id)
    local tree = cfg and cfg.treeIDs and cfg.treeIDs[1]
    if not tree then return end
    local out, byGroup = { trees = {}, at = {}, sure = D ~= nil }, {}
    local money = (C_Traits.GetTreeCurrencyInfo(id, tree, false) or {})[1]
    out.free = money and money.quantity or 0
    out.staged = C_Traits.ConfigHasStagedChanges and C_Traits.ConfigHasStagedChanges(id) or false
    for _, g in ipairs(C_Traits.GetGroupDisplayInfoByTreeID(tree) or {}) do
        local t = { name = g.displayName, spent = 0, nodes = {}, right = 0, left = 1e9, top = 1e9 }
        out.trees[#out.trees + 1], byGroup[g.groupID] = t, t
    end
    for _, node in ipairs(C_Traits.GetTreeNodes(tree) or {}) do
        local n = C_Traits.GetNodeInfo(id, node)
        if n and n.isVisible ~= false and (n.maxRanks or 0) > 0 and n.posX and n.posY then
            for _, g in ipairs(n.groupIDs or {}) do
                local t = byGroup[g]
                if t then
                    t.spent = t.spent + (n.ranksPurchased or 0)
                    t.nodes[#t.nodes + 1] = { id = node, info = n }
                    t.right, t.left, t.top = math.max(t.right, n.posX), math.min(t.left, n.posX), math.min(t.top, n.posY)
                    break
                end
            end
        end
    end
    table.sort(out.trees, function(a, b) return a.left < b.left end)
    if #out.trees ~= 3 then out.sure = false end
    for i, t in ipairs(out.trees) do
        table.sort(t.nodes, function(a, b) return a.info.posY < b.info.posY end)
        -- the rows of the game: the heights differ by a hair within a row
        local rows, last = {}, nil
        for _, n in ipairs(t.nodes) do
            if not last or n.info.posY - last > 200 then rows[#rows + 1] = {} end
            last = n.info.posY
            table.insert(rows[#rows], n)
        end
        local mine = D and D.trees[i] and D.trees[i].rows or {}
        if #mine ~= #rows then out.sure = false end
        for r, row in ipairs(rows) do
            table.sort(row, function(a, b) return a.info.posX < b.info.posX end)
            local m = mine[r] or {}
            if #m ~= #row then out.sure = false end
            for k, n in ipairs(row) do
                local e = m[k]
                -- the tree is not the one we know: better no advice than a wrong one
                if not e or e.max ~= n.info.maxRanks then out.sure = false
                else out.at[e.name] = { node = n.id, name = NameOf(id, n.info, e.name), rank = n.info.ranksPurchased or 0, max = e.max, edge = n.info.meetsEdgeRequirements ~= false } end
            end
        end
    end
    return out
end
local cache, when = {}, {}
function M.Wipe() cache = {} end
function M.State(id)
    if not id then id = Active() end
    if not id or not C_Traits then return end
    if cache[id] and GetTime() - when[id] < 10 then return cache[id] end
    local ok, s = pcall(Read, id)
    if not ok then
        if not M.told then M.told = true; ns.Print("talents: " .. tostring(s)) end
        s = nil
    end
    cache[id], when[id] = s, GetTime()
    return s
end

------------------------------------------------------------
-- Which tree, which point next
------------------------------------------------------------
-- chosen by the player, else where most points are, else the suggested one
function M.Tree(s, group)
    local c = ns.C()
    if c.talent and c.talent[group or 1] then return c.talent[group or 1] end
    local best, most = D and D.suggest or 1, 0
    for i, t in ipairs(s and s.trees or {}) do if t.spent > most then best, most = i, t.spent end end
    return best
end
function M.Choose(tree, group)
    local c = ns.C()
    c.talent = c.talent or {}
    c.talent[group or 1] = tree
    M.Update(); ns.Refresh()
end
-- the points still to come, from what is really learned: { { name, rank, level }, ... }. Who has spent some otherwise
-- keeps them, the list goes on with the next one that can be learned.
function M.Coming(s, tree)
    local list = {}
    if not (s and s.sure and D) then return list end
    local rank, spent, points = {}, {}, D.trees[tree].points
    for name, e in pairs(s.at) do rank[name] = e.rank end
    for i, t in ipairs(s.trees) do spent[i] = t.spent end
    local level, free = ns.Level(), s.free
    for n = 1, free + math.max(0, 60 - level) do
        local count, pick = {}, nil
        for _, name in ipairs(points) do
            count[name] = (count[name] or 0) + 1
            local e, h = s.at[name], home[name]
            if count[name] > rank[name] and spent[h[1]] >= 5 * (h[2] - 1) then
                -- a talent that needs another one: the order of our lists takes care of it, the game says it for the next point
                if n > 1 or e.edge then pick = name break end
            end
        end
        if not pick then break end
        rank[pick] = rank[pick] + 1
        spent[home[pick][1]] = spent[home[pick][1]] + 1
        list[n] = { name = pick, rank = rank[pick], level = n <= free and level or level + n - free }
    end
    return list
end
local function Why(name) local w = D and D.why[name]; return w and (ns.DE and w[2] or w[1]) or "" end

-- is there something to do? nil or { free, first, staged, tree = name of the suggested tree, next = name, rank, max, why }
function M.Due()
    if ns.Level() < 10 then return end
    local id, group = Active()
    local s = M.State(id)
    if not s or s.free <= 0 and not s.staged then return end
    local spent = 0
    for _, t in ipairs(s.trees) do spent = spent + t.spent end
    local e = { free = s.free, staged = s.staged and s.free <= 0, first = spent == 0 and not (ns.C().talent and ns.C().talent[group]) }
    local tree = M.Tree(s, group)
    e.tree = D and s.trees[tree] and s.trees[tree].name
    local n = M.Coming(s, tree)[1]
    if n then e.next, e.rank, e.max, e.why = s.at[n.name].name, n.rank, s.at[n.name].max, Why(n.name) end
    return e
end
function M.StepText(e)
    local key = GetBindingKey and GetBindingKey("TOGGLETALENTS")
    local open = key and TX("Open the talent window (key %s)."):format(key) or TX("Open the talent window.")
    if e.staged then return TX("Confirm your talents"), TX("In the talent window click \"%s\"."):format(TALENT_FRAME_APPLY_BUTTON_TEXT or "Apply Changes") end
    if e.first then
        local t = open
        if e.tree then t = t .. "\n" .. TX("Suggested for leveling: %s. Beside the trees you see what each one is good for."):format("|cffffd100" .. e.tree .. "|r") end
        return TX("Now it is time to choose your talents"), t
    end
    local t = e.next and ("|cffffd100%s %d/%d|r\n%s"):format(e.next, e.rank, e.max, e.why) or TX("Choose freely what you like.")
    return e.free == 1 and TX("You have a new talent point") or TX("You have %d talent points"):format(e.free), t .. "\n" .. open
end

------------------------------------------------------------
-- In the talent window of the game
------------------------------------------------------------
local top, panels, marks, glow
local PW = 132
local function Win() return PlayerSpellsFrame and PlayerSpellsFrame.TalentsFrame end
local function Panel(i)
    local p = CreateFrame("Frame", nil, top)
    p:SetSize(PW, 380)
    p.head = UI.Text(p, "GameFontNormalSmall", UI.GOLD)
    p.good = UI.Text(p, "GameFontHighlightSmall", UI.GREEN)
    p.bad = UI.Text(p, "GameFontHighlightSmall", { 1, 0.55, 0.45 })
    p.next = UI.Text(p, "GameFontHighlightSmall")
    for _, t in ipairs({ p.head, p.good, p.bad, p.next }) do t:SetWidth(PW); t:SetSpacing(2) end
    p.b = UI.Button(p, TX("Show the way"), PW, 24, function() M.Choose(i, p.group) end)
    UI.Tip(p.b, TX("Show the way"), TX("Marks the talents of this tree in the order for leveling. You learn them yourself."))
    return p
end
local function Mark()
    local m = CreateFrame("Frame", nil, top)
    m:SetSize(38, 13)
    m.bg = m:CreateTexture(nil, "ARTWORK")
    m.bg:SetAllPoints(); m.bg:SetColorTexture(0, 0, 0, 0.75)
    m.text = UI.Text(m, "GameFontHighlightSmall", UI.GOLD, "CENTER")
    m.text:SetPoint("CENTER")
    return m
end
local function Make(win)
    top = CreateFrame("Frame", nil, win)
    top:SetAllPoints(win)
    top:SetFrameLevel(win.ButtonsParent:GetFrameLevel() + 200)
    panels, marks = {}, {}
    for i = 1, 3 do panels[i] = Panel(i) end
    glow = CreateFrame("Frame", nil, top, "BackdropTemplate")
    glow:SetSize(50, 50)
    glow:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 3 })
    glow:SetBackdropBorderColor(1, 0.82, 0, 1)
    glow:SetScript("OnUpdate", function(self) self:SetAlpha(0.65 + 0.35 * math.sin(GetTime() * 4)) end)
end
function M.Update()
    local win = Win()
    if not win or not win:IsVisible() then return end
    local id = win.GetConfigID and win:GetConfigID()
    local s = D and not (win.IsInspecting and win:IsInspecting()) and id and M.State(id)
    if not s or #s.trees ~= 3 or not win.ButtonsParent then if top then top:Hide() end return end
    if not top then Make(win) end
    top:Show()
    local group = win.GetTab and win:GetTab() or 1
    local tree = M.Tree(s, group)
    local coming = M.Coming(s, tree)
    local px, py = 0, 0
    if win.GetPanOffset then px, py = win:GetPanOffset() end
    for i, p in ipairs(panels) do
        local t, d = s.trees[i], D.trees[i]
        p.group = group
        p:ClearAllPoints()
        p:SetPoint("TOPLEFT", win.ButtonsParent, "TOPLEFT", t.right / 10 - px + 32, -t.top / 10 + py - 4) -- below the line under the name of the tree
        local y = 0
        local function Put(f, text, gap)
            f:SetShown(text ~= nil)
            if not text then return end
            f:SetText(text); f:ClearAllPoints(); f:SetPoint("TOPLEFT", 0, y)
            y = y - f:GetStringHeight() - (gap or 8)
        end
        Put(p.head, i == D.suggest and TX("Suggested for leveling") or i == tree and TX("Your choice") or nil)
        Put(p.good, "+ " .. (ns.DE and d.good[2] or d.good[1]))
        Put(p.bad, "- " .. (ns.DE and d.bad[2] or d.bad[1]), 10)
        p.b:ClearAllPoints(); p.b:SetPoint("TOPLEFT", 0, y)
        p.b.on = i == tree
        p.b.text:SetText(i == tree and TX("Way is shown") or TX("Show the way"))
        p.b.Look()
        p.b:SetShown(s.sure)
        if s.sure then y = y - 36 end
        local n = coming[1]
        local text
        if i == tree and n then
            text = "|cffffd100" .. (s.free > 0 and TX("Now:") or TX("At level %d:"):format(n.level)) .. "\n" .. s.at[n.name].name .. " " .. n.rank .. "/" .. s.at[n.name].max .. "|r\n" .. Why(n.name)
        elseif i == tree and not s.sure then text = TX("This tree has changed in the game, so there is no order for now.") end
        Put(p.next, text)
    end
    -- the levels: for every talent the next stretch in which it is due
    local span = {}
    for _, e in ipairs(coming) do
        local r = span[e.name]
        if not r then span[e.name] = { e.level, e.level }
        elseif not r.over and e.level - r[2] <= 1 then r[2] = e.level else r.over = true end
    end
    local k = 0
    for name, r in pairs(span) do
        local b = win.nodeIDToButton and win.nodeIDToButton[s.at[name].node]
        if b then
            k = k + 1
            marks[k] = marks[k] or Mark()
            local m = marks[k]
            m.text:SetText(r[1] == r[2] and tostring(r[1]) or r[1] .. "-" .. r[2])
            m:ClearAllPoints(); m:SetPoint("BOTTOM", b, "TOP", 0, -1)
            m:Show()
        end
    end
    for i = k + 1, #marks do marks[i]:Hide() end
    local n = coming[1]
    local b = n and s.free > 0 and win.nodeIDToButton and win.nodeIDToButton[s.at[n.name].node]
    glow:SetShown(b ~= nil and b ~= false)
    if b then glow:ClearAllPoints(); glow:SetPoint("CENTER", b, "CENTER") end
end

local queued
local function Soon()
    M.Wipe()
    if queued then return end
    queued = true
    C_Timer.After(0.1, function()
        queued = false
        local ok, err = pcall(M.Update)
        if not ok and not M.told then M.told = true; ns.Print("talents: " .. tostring(err)) end
        if CleanSweepCharDB then ns.Refresh() end
    end)
end
local hooked
local function Hook()
    local win = Win()
    if hooked or not win then return end
    hooked = true
    win:HookScript("OnShow", Soon)
    if EventRegistry then
        EventRegistry:RegisterCallback("TalentFrameBase.ButtonsUpdated", Soon, M)
        EventRegistry:RegisterCallback("TalentFrameBase.ConfigUpdated", Soon, M)
    end
    if win:IsVisible() then Soon() end
end
local ev = CreateFrame("Frame")
for _, e in ipairs({ "ADDON_LOADED", "PLAYER_LEVEL_UP", "PLAYER_TALENT_UPDATE", "TRAIT_NODE_CHANGED", "TRAIT_CONFIG_UPDATED", "TRAIT_TREE_CURRENCY_INFO_UPDATED", "ACTIVE_PLAYER_SPECIALIZATION_CHANGED" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, event)
    if event == "ADDON_LOADED" then Hook() return end
    Soon()
end)
