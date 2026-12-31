-- CleanSweep [Forever] - the setup, and the question for your professions at the first start.
-- License: GPL-3.0-or-later

local ADDON, ns = ...
local TX, UI = ns.TX, ns.UI
local W, PAD = 460, 16

local U = {}
ns.Setup = U
local f, ask
local function Shine(b, on) b.on = on; b.Look() end

------------------------------------------------------------
-- The professions: two main ones, cooking, fishing and first aid on top
------------------------------------------------------------
local function ProfButtons(parent, y, width)
    local list = { {}, {} }
    for _, p in ipairs(ns.Profs()) do table.insert(list[p.second and 2 or 1], p) end
    local all = {}
    local function Refresh()
        for _, b in ipairs(all) do
            local w = ns.C().profs
            Shine(b, ns.Skill(b.prof.line) > 0 or (w and w[b.prof.key]) and true or false)
        end
    end
    local function Main()
        local n = 0
        for _, b in ipairs(all) do if b.on and not b.prof.second then n = n + 1 end end
        return n
    end
    for i, part in ipairs(list) do
        local h = UI.Text(parent, "GameFontNormalSmall", UI.GOLD)
        h:SetPoint("TOPLEFT", PAD, y)
        h:SetText(i == 1 and TX("Two main professions") or TX("Secondary professions, as many as you like"))
        y = y - 18
        local bw = (width - 2 * PAD - 12) / 3
        for n, p in ipairs(part) do
            local b = UI.Button(parent, p.name, bw, 28, function(self)
                if ns.Skill(p.line) > 0 then return end -- learned already
                local w = ns.C().profs or {}
                if not self.on and not p.second and Main() >= 2 then return end
                w[p.key] = not self.on or nil
                ns.C().profs = w
                Refresh(); ns.Refresh()
            end)
            b.prof = p
            b:SetPoint("TOPLEFT", PAD + ((n - 1) % 3) * (bw + 6), y - math.floor((n - 1) / 3) * 34)
            all[#all + 1] = b
        end
        y = y - math.ceil(#part / 3) * 34 - 8
    end
    parent.RefreshProfs = Refresh
    return y
end

function U.AskProfs()
    if not ask then
        ask = UI.Box("CleanSweepProfs", W, "setPos", TX("Which professions do you want to learn?"))
        UI.Placer(ask, "setPos", 0, -180)
        ask:SetFrameStrata("DIALOG")
        local t = UI.Text(ask, "GameFontHighlight")
        t:SetPoint("TOPLEFT", PAD, -38); t:SetWidth(W - 2 * PAD)
        t:SetText(TX("The way then leads past the trainer in time, and the quests of the profession belong to your way."))
        local y = ProfButtons(ask, -38 - t:GetStringHeight() - 14, W)
        local n = UI.Text(ask, "GameFontHighlightSmall", UI.GREY)
        n:SetPoint("TOPLEFT", PAD, y); n:SetWidth(W - 2 * PAD)
        n:SetText(TX("You can change this later in the setup. Class quests are always part of the way as soon as your level is high enough."))
        y = y - n:GetStringHeight() - 12
        local bw = (W - 2 * PAD - 8) / 2
        local no = UI.Button(ask, TX("Without professions"), bw, 30, function() ns.C().profs = false; ask:Hide(); ns.Refresh() end)
        no:SetPoint("TOPLEFT", PAD, y)
        local go = UI.Button(ask, TX("Let's go"), bw, 30, function() ns.C().profs = ns.C().profs or false; ask:Hide(); ns.Refresh() end, true)
        go:SetPoint("LEFT", no, "RIGHT", 8, 0)
        ask:SetHeight(-y + 30 + PAD)
    end
    ask:Show()
    ask.RefreshProfs()
end

------------------------------------------------------------
-- Setup
------------------------------------------------------------
local updates = {}
local function Switch(label, x, y, get, set, tip)
    local b = UI.Button(f, label, (W - 2 * PAD - 8) / 2, 28, function() set(not get()); for _, u in ipairs(updates) do u() end end)
    b:SetPoint("TOPLEFT", x, y)
    UI.Tip(b, label, tip)
    updates[#updates + 1] = function()
        Shine(b, get())
        b.text:SetText(label .. ": " .. (get() and TX("on") or TX("off")))
    end
end

local function Build()
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    f = UI.Box("CleanSweepSetup", W, "setPos", "Clean Sweep " .. (get and get(ADDON, "Version") or ""))
    UI.Placer(f, "setPos", 0, -180)
    f:SetFrameStrata("DIALOG")
    tinsert(UISpecialFrames, "CleanSweepSetup")
    local S, left, right = ns.S, PAD, W / 2 + 4
    local y = -40
    Switch(TX("Direction arrow"), left, y, function() return S().arrow ~= false end, function(v) S().arrow = v; ns.Refresh() end,
        TX("Shows the way to the next step. Shift + drag moves it."))
    Switch(TX("Sounds of the arrow"), right, y, function() return S().arrowSound ~= false end, function(v) S().arrowSound = v end,
        TX("A sound when you leave the direction and when you are there."))
    y = y - 34
    Switch(TX("Target on the map"), left, y, function() return S().mapPin ~= false end, function(v) S().mapPin = v; ns.Arrow.MapPin() end,
        TX("A round icon with a gold rim stands on the world map where the arrow leads."))
    Switch(TX("Take and hand in"), right, y, function() return S().auto ~= false end, function(v) S().auto = v end,
        TX("Takes and hands in the quests of your way by itself when you talk to somebody. If you can choose a reward, you always choose it yourself. Hold Shift while talking: not this time."))
    y = y - 34
    Switch(TX("Minimap button"), left, y, function() return S().minimap ~= false end, function(v) S().minimap = v; ns.Minimap() end,
        TX("The round button at the minimap. Without it: /sweep"))
    Switch(TX("Metres"), right, y, function() return S().units == "m" end, function(v) S().units = v and "m" or "yd" end,
        TX("Distances in metres instead of yards."))
    y = y - 44
    y = ProfButtons(f, y, W)
    local again = UI.Button(f, TX("Go through the list again"), W - 2 * PAD, 28, function() ns.Plan.Restart(); f:Hide() end, true)
    again:SetPoint("TOPLEFT", PAD, y - 4)
    UI.Tip(again, TX("Go through the list again"), TX("Starts at the first line of the list and leads you to everything that is still open. What you have done stays done."))
    f:SetHeight(-y + 36 + PAD)
end
function U.Toggle()
    if not f then Build() end
    f:SetShown(not f:IsShown())
    for _, u in ipairs(updates) do u() end
    f.RefreshProfs()
end
function U.Reset() if f then f.Put() end if ask then ask.Put() end end

------------------------------------------------------------
-- Notes (31 Dec 2026, Andreas: Brother Neals stands upstairs in the bell tower, hard to find)
------------------------------------------------------------
-- Your own ones: CleanSweepDB.notes = { [key] = { text, name, map, x, y (where you stood), t } }, for all characters.
-- Those that come with the addon: ns.NOTES = { [key] = { English, German } }. key = "npc:id" or "goal:quest.goal"
local N = {}
ns.Notes = N
ns.NOTES = ns.NOTES or {}
local nf, key, who

function N.Key(s)
    if s.kind == "obj" then
        local at = s.at or s.index
        return at and "goal:" .. s.quest .. "." .. at, ns.QuestName(s.quest)
    end
    if s.kind == "level" or s.kind == "corpse" or s.kind == "none" or s.kind == "read" or s.kind == "talents" then return end
    local p = s.place
    if p and p.npc and p.npc ~= 0 then return "npc:" .. p.npc, p.name end
end
local function Own(k) local e = ns.DBNotes()[k]; return e and e.text end
function ns.DBNotes() CleanSweepDB.notes = CleanSweepDB.notes or {} return CleanSweepDB.notes end
local function Given(k) local e = ns.NOTES[k]; return e and (ns.DE and e[2] or e[1]) end
function N.Text(s)
    local k = N.Key(s)
    local t = k and (Own(k) or Given(k))
    return t and (t:gsub("|", "||")) or nil
end

local function Save(text)
    text = (text or ""):match("^%s*(.-)%s*$")
    if text == "" or text == Given(key) then ns.DBNotes()[key] = nil
    else
        local e = { text = text, name = who, t = time() }
        pcall(function()
            local map = C_Map.GetBestMapForUnit("player")
            local x, y = C_Map.GetPlayerMapPosition(map, "player"):GetXY()
            e.map, e.x, e.y = map, math.floor(x * 10000 + 0.5) / 100, math.floor(y * 10000 + 0.5) / 100
        end)
        ns.DBNotes()[key] = e
    end
    nf:Hide()
    ns.Refresh()
end
local function BuildNote()
    local w = 360
    nf = UI.Box("CleanSweepNote", w, "notePos")
    UI.Placer(nf, "notePos", 0, -240)
    nf:SetFrameStrata("DIALOG")
    local back = CreateFrame("Frame", nil, nf, "BackdropTemplate")
    back:SetPoint("TOPLEFT", PAD, -38); back:SetPoint("TOPRIGHT", -PAD, -38); back:SetHeight(92)
    back:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    back:SetBackdropColor(0, 0, 0, 0.6); back:SetBackdropBorderColor(0.22, 0.26, 0.32, 1)
    local e = CreateFrame("EditBox", nil, back)
    e:SetPoint("TOPLEFT", 8, -8); e:SetPoint("BOTTOMRIGHT", -8, 8)
    e:SetMultiLine(true); e:SetAutoFocus(false); e:SetMaxLetters(250); e:SetFontObject("GameFontHighlight")
    e:SetScript("OnEnterPressed", function(self) Save(self:GetText()) end)
    e:SetScript("OnEscapePressed", function() nf:Hide() end)
    back:EnableMouse(true); back:SetScript("OnMouseDown", function() e:SetFocus() end)
    nf.edit = e
    local bw = (w - 2 * PAD - 8) / 2
    local del = UI.Button(nf, TX("Delete"), bw, 28, function() Save("") end)
    del:SetPoint("BOTTOMLEFT", PAD, 12)
    local ok = UI.Button(nf, TX("Save"), bw, 28, function() Save(e:GetText()) end, true)
    ok:SetPoint("LEFT", del, "RIGHT", 8, 0)
    nf:SetHeight(38 + 92 + 12 + 28 + 12)
end
-- target = for the one you have selected (/sweep note), else for the step in the window
function N.Open(target)
    local k, name
    if target then
        local ok, id = pcall(function() local kind, i = UnitGUID("target"):match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)"); return kind == "Creature" and tonumber(i) or nil end)
        if ok and id then k, name = "npc:" .. id, UnitName("target") end
    end
    local s = ns.Plan.last and ns.Plan.last.now
    if not k and s then k, name = N.Key(s) end
    if not k then return end
    if not nf then BuildNote() end
    key, who = k, name
    nf.title:SetText(TX("Note: %s"):format(name or "?"))
    nf.edit:SetText(Own(k) or Given(k) or "")
    nf:Show()
    nf.edit:SetFocus()
end
