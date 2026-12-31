-- CleanSweep [Forever] - all quests of the zone and how far they are.
-- License: GPL-3.0-or-later

local ADDON, ns = ...
local TX, UI = ns.TX, ns.UI
local W, PAD, ROWS, ROW = 420, 14, 20, 18

local Z = {}
ns.Zone = Z
local f
local offset = 0

local GROUPS = {
    { "Missed so far", {}, true }, { "Taken", { ready = true, active = true } }, { "You can take", { open = true } },
    { "Still to come", { locked = true, level = true, skill = true } }, { "For later, when your level is higher", { later = true } },
    { "Kept: needs a group or a higher level", { wait = true } }, { "Needs a group or a higher level first", { group = true } }, { "Needs a quest from another zone first", { shut = true } }, { "Kept: needs more profession skill", { craft = true } }, { "Only if you find it: starts with a chance drop", { luck = true } }, { "Done", { done = true } },
}

local function Build()
    f = UI.Box("CleanSweepZone", W, "zonePos")
    UI.Placer(f, "zonePos", 90, -260)
    tinsert(UISpecialFrames, "CleanSweepZone")
    f.count = UI.Text(f, "GameFontHighlightSmall", UI.GREY, "RIGHT")
    f.count:SetPoint("TOPRIGHT", -30, -9)
    f.rows = {}
    for i = 1, ROWS do
        local r = CreateFrame("Frame", nil, f)
        r:SetSize(W - 2 * PAD, ROW)
        r:SetPoint("TOPLEFT", PAD, -36 - (i - 1) * ROW)
        r.right = UI.Text(r, "GameFontHighlightSmall", UI.GREY, "RIGHT"); r.right:SetPoint("RIGHT")
        r.left = UI.Text(r, "GameFontHighlight"); r.left:SetPoint("LEFT"); r.left:SetPoint("RIGHT", r.right, "LEFT", -8, 0); r.left:SetWordWrap(false)
        f.rows[i] = r
    end
    f.hint = UI.Text(f, "GameFontDisableSmall")
    f.hint:SetPoint("BOTTOMLEFT", PAD, 17)
    local again = UI.Button(f, TX("Go through the list again"), 220, 26, ns.Plan.Restart, true)
    again:SetPoint("BOTTOMRIGHT", -PAD, 10)
    UI.Tip(again, TX("Go through the list again"), TX("Starts at the first line of the list and leads you to everything that is still open. What you have done stays done."))
    f:SetHeight(36 + ROWS * ROW + 46)
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, d) offset = offset - d * 3; if ns.Plan.last then Z.Update(ns.Plan.last) end end)
end

local function Right(e, q)
    if e.state == "ready" then return TX("done, hand it in"), UI.GREEN end
    if e.state == "done" then return "", UI.GREY end
    if e.state == "craft" then
        local _, p = ns.WantsProf(q.skill[1])
        return TX("%s %d of %d"):format(p and p.name or "?", ns.Skill(q.skill[1]), q.craft), UI.GOLD
    end
    if e.state == "luck" then return TX("Level %d"):format(q.ql), UI.GREY end
    if e.state == "wait" then return TX("from level %d"):format(ns.Plan.NeedLevel(q)), UI.GOLD end
    if q.group and e.state ~= "group" then return TX("Level %d"):format(q.ql) .. ", " .. TX("elite"), UI.GOLD end
    if q.skill then
        local _, p = ns.WantsProf(q.skill[1])
        if p then return p.name, UI.ACCENT end
    end
    if q.class then return TX("Class quest") .. ", " .. TX("Level %d"):format(q.ql), UI.ACCENT end
    if e.state == "level" or e.state == "later" then return TX("from level %d"):format(ns.Plan.LevelOf(e.id, q)), UI.GREY end
    return TX("Level %d"):format(q.ql), UI.GREY
end

function Z.Update(plan)
    if not (f and f:IsShown()) then return end
    f.title:SetText(plan.title)
    f.count:SetText(TX("%d of %d quests"):format(plan.done, plan.total))
    local lines = {}
    local missed = ns.Plan.Missed(plan.zone)
    for _, g in ipairs(GROUPS) do
        local part = {}
        for _, e in ipairs(plan.list) do if g[3] and missed[e.id] or not missed[e.id] and g[2][e.state] then part[#part + 1] = e end end
        if #part > 0 then
            table.sort(part, function(a, b)
                if g[3] and missed[a.id] ~= missed[b.id] then return missed[a.id] < missed[b.id] end
                local x, y = ns.QUESTS[a.id], ns.QUESTS[b.id]
                if x.lv ~= y.lv then return x.lv < y.lv end
                if x.ql ~= y.ql then return x.ql < y.ql end
                return a.id < b.id
            end)
            lines[#lines + 1] = { head = TX(g[1]) .. " (" .. #part .. ")" }
            for _, e in ipairs(part) do lines[#lines + 1] = e end
        end
    end
    offset = math.max(0, math.min(offset, #lines - ROWS))
    for i, r in ipairs(f.rows) do
        local e = lines[i + offset]
        r:SetShown(e ~= nil)
        if e and e.head then
            r.left:SetText(e.head); r.left:SetTextColor(unpack(UI.GOLD)); r.right:SetText("")
        elseif e then
            local text, color = Right(e, ns.QUESTS[e.id])
            r.left:SetText("  " .. ns.QuestName(e.id))
            local c = e.state == "done" and 0.6 or 1
            r.left:SetTextColor(c, c, c)
            r.right:SetText(text); r.right:SetTextColor(unpack(color))
        end
    end
    f.hint:SetText(#lines > ROWS and TX("Mouse wheel: scroll") or "")
end

function Z.Toggle()
    if not f then Build() end
    offset = 0
    f:SetShown(not f:IsShown())
    if ns.Plan.last then Z.Update(ns.Plan.last) end
end
function Z.Reset() if f then f.Put() end end
