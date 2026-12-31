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
    f = UI.Box("CleanSweepSetup", W, "setPos", "Clean Sweep")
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
