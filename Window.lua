-- CleanSweep [Forever] - the small window while you play: what is to do now and what can be had in this area.
-- Also the shared look of all windows, the minimap button and /sweep.
-- License: GPL-3.0-or-later

local ADDON, ns = ...
local TX = ns.TX

local BG, BORDER, ACCENT = { 0.06, 0.07, 0.09, 0.95 }, { 0.22, 0.26, 0.32 }, { 0.50, 0.83, 1.00 }
local GOLD, GREY, GREEN = { 1, 0.82, 0 }, { 0.66, 0.70, 0.75 }, { 0.5, 0.9, 0.5 }
local WHITE = "Interface\\Buttons\\WHITE8x8"
local W, PAD = 320, 12

local M = {}
ns.Window = M

------------------------------------------------------------
-- Look
------------------------------------------------------------
local UI = {}
ns.UI = UI
UI.ACCENT, UI.GOLD, UI.GREY, UI.GREEN = ACCENT, GOLD, GREY, GREEN

function UI.Text(parent, font, color, justify)
    local t = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
    t:SetJustifyH(justify or "LEFT")
    if color then t:SetTextColor(color[1], color[2], color[3]) end
    return t
end
function UI.Box(name, width, posKey, titleText)
    local f = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
    f:SetSize(width, 200)
    f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    f:SetBackdropColor(unpack(BG))
    f:SetBackdropBorderColor(BORDER[1], BORDER[2], BORDER[3], 1)
    f:SetFrameStrata("MEDIUM")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        -- kept by its top edge: the window grows downwards
        local x, top = self:GetCenter(), self:GetTop()
        local mid, stop = UIParent:GetCenter(), UIParent:GetTop()
        if x and top and mid and stop then ns.S()[posKey] = { math.floor(x - mid + 0.5), math.floor(top - stop + 0.5) } end
        self.Put()
    end)
    f:Hide()
    local bar = f:CreateTexture(nil, "ARTWORK")
    bar:SetPoint("TOPLEFT", 1, -1); bar:SetPoint("TOPRIGHT", -1, -1); bar:SetHeight(26)
    bar:SetColorTexture(0.10, 0.12, 0.15, 1)
    f.title = UI.Text(f, "GameFontNormal", ACCENT)
    f.title:SetPoint("TOPLEFT", PAD, -8)
    f.title:SetText(titleText or "")
    f.x = CreateFrame("Button", nil, f)
    f.x:SetSize(24, 24)
    f.x:SetPoint("TOPRIGHT", -2, -2)
    f.x.t = UI.Text(f.x, "GameFontHighlight", nil, "CENTER")
    f.x.t:SetPoint("CENTER"); f.x.t:SetText("x")
    f.x:SetScript("OnEnter", function(self) self.t:SetTextColor(1, 0.4, 0.4) end)
    f.x:SetScript("OnLeave", function(self) self.t:SetTextColor(1, 1, 1) end)
    f.x:SetScript("OnClick", function() f:Hide() end)
    return f
end
function UI.Placer(f, posKey, x, y)
    f.Put = function()
        local p = ns.S()[posKey]
        f:ClearAllPoints()
        f:SetPoint("TOP", UIParent, "TOP", p and p[1] or x, p and p[2] or y)
    end
    f.Put()
end
function UI.Button(parent, text, width, height, onClick, strong)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(width, height)
    b:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    b.text = UI.Text(b, "GameFontHighlight", nil, "CENTER")
    b.text:SetPoint("LEFT", 4, 0); b.text:SetPoint("RIGHT", -4, 0)
    b.text:SetWordWrap(false)
    b.text:SetText(text)
    function b.Look(over)
        if b.on or strong then
            b:SetBackdropColor(0.12, 0.29, 0.38, 1); b:SetBackdropBorderColor(ACCENT[1], ACCENT[2], ACCENT[3], 1)
        else
            b:SetBackdropColor(over and 0.18 or 0.12, over and 0.22 or 0.15, over and 0.27 or 0.18, 1)
            b:SetBackdropBorderColor(BORDER[1], BORDER[2], BORDER[3], 1)
        end
    end
    b.Look()
    b:SetScript("OnEnter", function(self) self.Look(true); if self.tip then self.tip(self) end end)
    b:SetScript("OnLeave", function(self) self.Look(); GameTooltip:Hide() end)
    b:SetScript("OnClick", onClick)
    return b
end
function UI.Tip(b, title, text)
    b.tip = function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(title, 1, 1, 1)
        GameTooltip:AddLine(text, 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end
end
function UI.Bar(parent, height, color)
    local back = parent:CreateTexture(nil, "ARTWORK")
    back:SetHeight(height); back:SetColorTexture(0.15, 0.18, 0.22, 1)
    local fill = parent:CreateTexture(nil, "ARTWORK", nil, 1)
    fill:SetHeight(height); fill:SetPoint("TOPLEFT", back, "TOPLEFT")
    fill:SetColorTexture(color[1], color[2], color[3], 1)
    return back, function(part, width)
        part = math.max(0, math.min(1, part))
        fill:SetWidth(math.max(1, width * part))
        fill:SetShown(part > 0)
    end
end

------------------------------------------------------------
-- The window
------------------------------------------------------------
local f
local function Count(s) return s.need and s.need > 1 and ((s.have or 0) .. " / " .. s.need) or "" end

local function Build()
    f = UI.Box("CleanSweepWindow", W, "winPos")
    UI.Placer(f, "winPos", 480, -260)
    f.x:SetScript("OnClick", function() M.Hide() end)
    f.count = UI.Text(f, "GameFontHighlightSmall", GREY, "RIGHT")
    f.count:SetPoint("TOPRIGHT", -30, -9)
    f.title:SetPoint("RIGHT", f.count, "LEFT", -6, 0)
    f.title:SetWordWrap(false)
    f.zoneBack, f.zoneFill = UI.Bar(f, 3, ACCENT)
    f.zoneBack:SetPoint("TOPLEFT", 1, -27); f.zoneBack:SetPoint("TOPRIGHT", -1, -27)
    f.h1 = UI.Text(f, "GameFontNormalSmall", GOLD); f.h1:SetText(TX("Now"))
    f.name = UI.Text(f, "GameFontHighlightLarge")
    f.note = UI.Button(f, TX("Note"), 58, 18, function() ns.Notes.Open() end)
    f.note:SetPoint("TOPRIGHT", -PAD, -36)
    UI.Tip(f.note, TX("Note"), TX("Write down what helps here, for instance how to find somebody. It is shown every time you come here."))
    f.name:SetWidth(W - 2 * PAD)
    f.sub = UI.Text(f, "GameFontHighlight")
    f.num = UI.Text(f, "GameFontHighlight", nil, "RIGHT")
    f.goalBack, f.goalFill = UI.Bar(f, 7, GOLD)
    f.more = UI.Text(f, "GameFontHighlightSmall"); f.more:SetWidth(W - 2 * PAD); f.more:SetSpacing(3)
    f.h2 = UI.Text(f, "GameFontNormalSmall", GOLD); f.h2:SetText(TX("Still to get in this area"))
    f.area = {}
    for i = 1, 8 do
        local a = { num = UI.Text(f, "GameFontHighlight", GOLD, "RIGHT"), text = UI.Text(f, "GameFontHighlight"), sub = UI.Text(f, "GameFontHighlightSmall", GREY) }
        a.num:SetWidth(56); a.num:SetWordWrap(false)
        a.text:SetWidth(W - 2 * PAD - 62); a.text:SetWordWrap(false)
        a.sub:SetWidth(W - 2 * PAD - 62); a.sub:SetWordWrap(false)
        f.area[i] = a
    end
    local bw = (W - 2 * PAD - 18) / 4
    f.b1 = UI.Button(f, TX("Later"), bw, 26, function()
        if ns.Plan.last and ns.Plan.last.finished then ns.Choose.Toggle() else ns.Plan.Later() end
    end)
    f.b1.tip = function(self)
        local done = ns.Plan.last and ns.Plan.last.finished
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(self.text:GetText(), 1, 1, 1)
        local now = ns.Plan.last and ns.Plan.last.now
        GameTooltip:AddLine(done and TX("Choose the zone you want to do.") or now and now.kind == "level" and now.low and TX("Goes on with the strong enemies, until you reach the next level.") or TX("Puts this quest off for 15 minutes and shows the next one."), 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end
    f.b2 = UI.Button(f, TX("Quests"), bw, 26, function() ns.Zone.Toggle() end)
    UI.Tip(f.b2, TX("Quests"), TX("All quests of the zone and how far they are."))
    f.b4 = UI.Button(f, TX("Zones"), bw, 26, function() ns.Choose.Toggle() end)
    UI.Tip(f.b4, TX("Zones"), TX("Choose the zone you want to do."))
    f.b3 = UI.Button(f, TX("Setup"), bw, 26, function() ns.Setup.Toggle() end)
    f.b1:SetPoint("BOTTOMLEFT", PAD, 10)
    f.b2:SetPoint("LEFT", f.b1, "RIGHT", 6, 0)
    f.b4:SetPoint("LEFT", f.b2, "RIGHT", 6, 0)
    f.b3:SetPoint("LEFT", f.b4, "RIGHT", 6, 0)
end

function M.IsShown() return f ~= nil and f:IsShown() end
function M.Show()
    if not f then Build() end
    ns.C().shown = nil
    f:Show()
    ns.Refresh()
end
function M.Hide()
    ns.C().shown = false
    if f then f:Hide() end
    ns.Arrow.Clear()
end
function M.Toggle() if M.IsShown() then M.Hide() else M.Show() end end
function M.Reset() if f then f.Put() end end

function M.Update(plan)
    if not M.IsShown() then return end
    f.title:SetText(plan.title)
    f.count:SetText(TX("%d of %d quests"):format(plan.done, plan.total))
    f.zoneFill(plan.total > 0 and plan.done / plan.total or 0, W - 2)
    local y = -40
    local function At(t, x, dy, height) t:ClearAllPoints(); t:SetPoint("TOPLEFT", x, y + (dy or 0)); if height then y = y - height end t:Show() end
    local s = plan.now
    f.note:SetShown(not plan.finished and s ~= nil and ns.Notes.Key(s) ~= nil)
    f.num:Hide(); f.more:Hide(); f.goalBack:Hide(); f.goalFill(0, 1)
    if plan.finished then
        f.h1:SetText(TX("Zone done"))
        At(f.h1, PAD, 0, 16)
        f.name:SetText(TX("%s is done"):format(plan.title)); f.name:SetTextColor(unpack(GOLD))
        At(f.name, PAD, 0, f.name:GetStringHeight() + 6)
        local next = ns.ZONES[ns.Plan.Suggest()]
        local t = next.area ~= ns.ZONES[plan.zone].area and TX("Fits your level: %s"):format(ns.AreaName(next.area)) or TX("More zones will follow.")
        if plan.take[1] then
            local names = {}
            for i = 1, math.min(5, #plan.take) do names[i] = ns.QuestName(plan.take[i]) end
            t = t .. "\n" .. TX("You take with you: %s"):format(table.concat(names, ", "))
        end
        if plan.later > 0 then t = t .. "\n" .. TX("%d quests wait until your level is higher."):format(plan.later) end
        f.sub:SetText(t); f.sub:SetWidth(W - 2 * PAD)
        At(f.sub, PAD, 0, f.sub:GetStringHeight() + 10)
    elseif s then
        local title, text = ns.StepText(s)
        if s.place and s.kind ~= "obj" and s.kind ~= "fly" and s.kind ~= "road" and s.kind ~= "level" then text = ns.StopText(plan) end
        if plan.stone then text = (text ~= "" and text .. "\n" or "") .. "|cff80d4ff" .. TX("Use your hearthstone: it is ready and takes you to %s."):format(plan.stone) .. "|r" end
        local note = ns.Notes.Text(s)
        if note then text = (text ~= "" and text .. "\n" or "") .. "|cffffe08a" .. note .. "|r" end
        f.h1:SetText(TX("Now")); At(f.h1, PAD, 0, 16)
        f.name:SetText(title); f.name:SetTextColor(1, 1, 1)
        At(f.name, PAD, 0, f.name:GetStringHeight() + 5)
        local n = Count(s)
        f.sub:SetText(text); f.sub:SetWidth(W - 2 * PAD - (n ~= "" and 64 or 0))
        if n ~= "" then f.num:SetText(n); f.num:SetTextColor(unpack(ns.CountColor(s.have, s.need))); f.num:ClearAllPoints(); f.num:SetPoint("TOPRIGHT", -PAD, y); f.num:Show() end
        At(f.sub, PAD, 0, f.sub:GetStringHeight() + 6)
        if n ~= "" then
            f.goalBack:ClearAllPoints(); f.goalBack:SetPoint("TOPLEFT", PAD, y); f.goalBack:SetPoint("TOPRIGHT", -PAD, y)
            f.goalBack:Show(); f.goalFill((s.have or 0) / s.need, W - 2 * PAD)
            y = y - 13
        end
        local more = s.kind == "obj" and ns.GoalText(plan) or ""
        if plan.passing then
            more = more .. (more ~= "" and "\n" or "") .. "|cffff9933" .. (plan.passing.hard and TX("Right here: \"%s\", easier with others") or TX("Right here: \"%s\", elite, look for others")):format(ns.QuestName(plan.passing.quest)) .. "|r"
        end
        if more ~= "" then f.more:SetText(more); At(f.more, PAD, 0, f.more:GetStringHeight() + 6) end
        y = y - 4
    end
    local rows = plan.finished and {} or ns.AreaRows(plan)
    -- one line alone that stands above already is not said twice
    if #rows == 1 and s and s.kind == "obj" then rows = {} end
    f.h2:SetShown(#rows > 0)
    if #rows > 0 then At(f.h2, PAD, 0, 18) end
    for i, a in ipairs(f.area) do
        local e = rows[i]
        a.text:SetShown(e ~= nil); a.num:SetShown(e ~= nil); a.sub:SetShown(e ~= nil and e.sub ~= nil)
        if e then
            a.num:SetText(e.num); a.num:SetTextColor(unpack(e.color)); a.num:ClearAllPoints(); a.num:SetPoint("TOPRIGHT", -PAD, y)
            a.text:SetText(e.text); At(a.text, PAD, 0, 15)
            if e.sub then a.sub:SetText(e.sub); At(a.sub, PAD, 0, 13) end
            y = y - 5
        end
    end
    f.b1.text:SetText(plan.finished and TX("Zones") or s and s.low and s.kind == "level" and TX("Do it anyway") or TX("Later"))
    f.b1:SetShown(not plan.finished)
    f:SetHeight(-y + 46)
end

------------------------------------------------------------
-- Minimap button
------------------------------------------------------------
local mm
local function PlaceMM()
    local a = math.rad(ns.S().mmAngle or 160)
    local r = Minimap:GetWidth() / 2 + 6
    mm:ClearAllPoints()
    mm:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end
function ns.Minimap()
    if not mm then
        mm = CreateFrame("Button", "CleanSweepMinimapButton", Minimap)
        mm:SetSize(31, 31)
        mm:SetFrameStrata("MEDIUM"); mm:SetFrameLevel(8)
        mm:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        mm:RegisterForDrag("LeftButton")
        mm:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
        local icon = mm:CreateTexture(nil, "ARTWORK")
        icon:SetSize(19, 19); icon:SetPoint("TOPLEFT", 7, -6)
        icon:SetTexture("Interface\\Icons\\INV_Misc_Map_01"); icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        local m = mm:CreateMaskTexture()
        m:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        m:SetAllPoints(icon); icon:AddMaskTexture(m)
        local border = mm:CreateTexture(nil, "OVERLAY")
        border:SetSize(53, 53); border:SetPoint("TOPLEFT")
        border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
        mm:SetScript("OnClick", function(_, button) if button == "RightButton" then ns.Setup.Toggle() else M.Toggle() end end)
        mm:SetScript("OnDragStart", function(self)
            self:SetScript("OnUpdate", function()
                local mx, my = Minimap:GetCenter()
                local cx, cy = GetCursorPosition()
                local s = Minimap:GetEffectiveScale()
                ns.S().mmAngle = math.deg(math.atan2(cy / s - my, cx / s - mx))
                PlaceMM()
            end)
        end)
        mm:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
        mm:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:AddLine("Clean Sweep", unpack(ACCENT))
            local p = ns.Plan.last
            if p then GameTooltip:AddLine(p.title .. ": " .. TX("%d of %d quests"):format(p.done, p.total), 1, 1, 1) end
            GameTooltip:AddLine(TX("Click: show or hide the window"), 0.7, 0.7, 0.7)
            GameTooltip:AddLine(TX("Right-click: setup"), 0.7, 0.7, 0.7)
            GameTooltip:Show()
        end)
        mm:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    PlaceMM()
    mm:SetShown(ns.S().minimap ~= false)
end

SLASH_CLEANSWEEP1 = "/sweep"
SLASH_CLEANSWEEP2 = "/cleansweep"
SlashCmdList.CLEANSWEEP = function(msg)
    msg = (msg or ""):lower():match("^%s*(.-)%s*$")
    if msg == "setup" or msg == "config" then ns.Setup.Toggle()
    elseif msg == "zone" or msg == "quests" then ns.Zone.Toggle()
    elseif msg == "zones" then ns.Choose.Toggle()
    elseif msg == "note" then ns.Notes.Open(true)
    elseif msg == "restart" then ns.Plan.Restart()
    elseif msg == "reset" then
        local s = ns.S()
        s.winPos, s.zonePos, s.choosePos, s.setPos, s.arrowX, s.arrowY = nil, nil, nil, nil, nil, nil
        M.Reset(); ns.Zone.Reset(); ns.Choose.Reset(); ns.Setup.Reset()
    else M.Toggle() end
end
