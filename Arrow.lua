-- CleanSweep [Forever] - the direction arrow, the same as in Fieldkit and Where to Train?: a round icon, an arrow
-- circling it in the direction to walk, the distance and the name below, short sounds.
-- Shift + drag moves it, right-click switches it off.
-- License: GPL-3.0-or-later

local ADDON, ns = ...
local TX = ns.TX
local floor, sqrt, sin, cos, atan2, abs, pi = math.floor, math.sqrt, math.sin, math.cos, math.atan2, math.abs, math.pi

local SIZE, ICON, ORBIT = 64, 34, 27
local ARRIVED = 10          -- yards
local AREA = 25             -- yards, for a place where something is to do
local OFF_COURSE, ON_COURSE = pi / 4, pi / 9
local SOUND_GAP = 3

local frame, ring, icon, arrow, dist, name
local target
local MapPin -- forward: the target on the world map
local offCourse, lastSound, lastPos, lastMove = false, -100, nil, 0

local A = {}
ns.Arrow = A

local SOUNDS = {
    right = { "IG_MINIMAP_ZOOM_IN", 864 }, left = { "IG_MINIMAP_ZOOM_OUT", 867 },
    back = { "IG_MAINMENU_OPTION_CHECKBOX_ON", 856 }, there = { "MAP_PING", 3175 },
}
local function Play(kind)
    if ns.S().arrowSound == false then return end
    local n = SOUNDS[kind]
    pcall(PlaySound, (SOUNDKIT and SOUNDKIT[n[1]]) or n[2], "SFX")
end

local function Place()
    frame:ClearAllPoints()
    frame:SetPoint("TOP", UIParent, "TOP", ns.S().arrowX or 0, ns.S().arrowY or -230)
end

local function Update()
    local t = target
    if not t then frame:Hide() return end
    local pc, px, py = ns.PlayerWorld()
    if not (pc and t.cont and pc == t.cont) then
        arrow:Hide()
        dist:SetText(TX("other region"))
        dist:SetTextColor(0.7, 0.7, 0.7)
        return
    end
    local dx, dy = t.wx - px, t.wy - py -- north, west
    local yards = sqrt(dx * dx + dy * dy)
    dist:SetText(ns.DistText(yards) or "")
    local now = GetTime()
    if not lastPos or abs(px - lastPos[1]) + abs(py - lastPos[2]) > 0.3 then lastMove = now end
    lastPos = { px, py }
    if yards <= (t.area and AREA or ARRIVED) then
        if not t.near then Play("there") end
        t.near = true
        arrow:Hide()
        dist:SetText(TX("Here"))
        dist:SetTextColor(0.3, 1, 0.3)
        return
    elseif yards > AREA * 2 then
        t.near = nil -- walked away again: the next arrival gets its sound
    end
    local facing = GetPlayerFacing and GetPlayerFacing()
    if type(facing) ~= "number" then
        arrow:Hide()
        dist:SetTextColor(1, 0.82, 0)
        return
    end
    local rel = (atan2(dy, dx) - facing + pi) % (2 * pi) - pi
    arrow:Show()
    arrow:ClearAllPoints()
    arrow:SetPoint("CENTER", ring, "CENTER", -sin(rel) * ORBIT, cos(rel) * ORBIT)
    arrow:SetRotation(rel)
    local a = abs(rel)
    local r, g, b = 1, 0.3, 0.3
    if a < ON_COURSE * 1.5 then r, g, b = 0.3, 1, 0.3 elseif a < pi / 2 then r, g, b = 1, 0.85, 0.2 end
    arrow:SetVertexColor(r, g, b)
    dist:SetTextColor(r, g, b)
    local quiet = (now - lastMove > 1) or InCombatLockdown() or (UnitOnTaxi and UnitOnTaxi("player"))
    if a > OFF_COURSE then
        if not offCourse and not quiet and now - lastSound > SOUND_GAP then
            Play(rel > 0 and "left" or "right")
            lastSound, offCourse = now, true
        end
    elseif a < ON_COURSE and offCourse then
        offCourse = false
        if not quiet then Play("back") end
    end
end

local function Make()
    frame = CreateFrame("Frame", "CleanSweepArrow", UIParent)
    frame:SetSize(SIZE, SIZE + 28)
    frame:SetFrameStrata("DIALOG") -- 23 Dec 2026 (Andreas): always above every window
    frame:SetFrameLevel(400)
    frame:SetClampedToScreen(true)
    local function Round(tex)
        local m = frame:CreateMaskTexture()
        m:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        m:SetAllPoints(tex)
        tex:AddMaskTexture(m)
    end
    local function Disc(size, sub, r, g, b)
        local t = frame:CreateTexture(nil, "BACKGROUND", nil, sub)
        t:SetSize(size, size)
        t:SetPoint("CENTER", frame, "TOP", 0, -SIZE / 2)
        t:SetTexture("Interface\\Buttons\\WHITE8x8")
        t:SetVertexColor(r, g, b, 1)
        Round(t)
        return t
    end
    Disc(ICON + 6, 1, 0.85, 0.68, 0.25)
    ring = Disc(ICON + 2, 2, 0.05, 0.05, 0.05)
    icon = frame:CreateTexture(nil, "ARTWORK")
    icon:SetSize(ICON - 2, ICON - 2)
    icon:SetPoint("CENTER", ring, "CENTER")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    Round(icon)
    arrow = frame:CreateTexture(nil, "OVERLAY")
    local ok = pcall(arrow.SetAtlas, arrow, "Navigation-Tracked-Arrow", false)
    if not ok or not arrow:GetAtlas() then arrow:SetTexture("Interface\\Minimap\\MinimapArrow") end
    arrow:SetSize(22, 18)
    dist = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    dist:SetPoint("TOP", ring, "BOTTOM", 0, -6)
    name = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    name:SetPoint("TOP", dist, "BOTTOM", 0, -1)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self) if IsShiftKeyDown() then self:StartMoving() end end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local x, top = self:GetCenter(), self:GetTop()
        local mid, stop = UIParent:GetCenter(), UIParent:GetTop()
        if x and top and mid and stop then ns.S().arrowX, ns.S().arrowY = floor(x - mid + 0.5), floor(top - stop + 0.5) end
        Place()
    end)
    frame:SetScript("OnMouseUp", function(_, button) if button == "RightButton" then ns.S().arrow = false; A.Clear(); ns.Print(TX("Direction arrow switched off. You can switch it on again in the setup.")) end end)
    frame:SetScript("OnEnter", function(self)
        if not target then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(target.name, 1, 1, 1)
        if target.task then GameTooltip:AddLine(target.task, 1, 0.82, 0, true) end
        GameTooltip:AddLine(TX("Right-click: switch off."), 0.5, 0.75, 1)
        GameTooltip:AddLine(TX("Shift + drag: move."), 0.5, 0.75, 1)
        GameTooltip:AddLine("Clean Sweep", 0.5, 0.5, 0.5)
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local acc = 0
    frame:SetScript("OnUpdate", function(_, el)
        acc = acc + el
        if acc < 0.05 then return end
        acc = 0
        Update()
    end)
    frame:Hide()
end

local ICONS = { from = "Interface\\GossipFrame\\AvailableQuestIcon", to = "Interface\\GossipFrame\\ActiveQuestIcon",
    obj = "Interface\\Icons\\Ability_DualWield", buy = "Interface\\Icons\\INV_Misc_Coin_01", spells = "Interface\\Icons\\INV_Misc_Book_09", learn = "Interface\\Icons\\INV_Misc_Book_09",
    rank = "Interface\\Icons\\INV_Misc_Book_09", meet = "Interface\\Icons\\INV_Misc_Book_09" }
-- points to the step that is to be done now
function A.Follow(plan)
    local s = plan and plan.now
    local p = s and s.place
    if not p or ns.S().arrow == false or not ns.Window.IsShown() then A.Clear() return end
    if target and target.key == s.key and target.map == p.map and target.x == p.x and target.y == p.y then return end
    if not frame then Make() end
    local cont, wx, wy = ns.World(p.map, p.x, p.y)
    local title, task = ns.StepText(s)
    local same = target and target.key == s.key -- only the nearest spot changed: no new sound
    local near = same and target.near
    target = { key = s.key, map = p.map, x = p.x, y = p.y, name = p.name or title, task = title == p.name and task or title .. ": " .. task, area = s.kind == "obj", near = near,
        cont = cont, wx = wx, wy = wy, icon = ICONS[s.kind] or "Interface\\Icons\\INV_Misc_Note_01" }
    icon:SetTexture(target.icon)
    name:SetText(target.name)
    if not same then offCourse, lastPos = false, nil end
    Place()
    frame:Show()
    Update()
    MapPin()
end
function A.Clear()
    target = nil
    if frame then frame:Hide() end
    MapPin()
end

------------------------------------------------------------
-- The target on the world map (30 Dec 2026, Andreas), the same as in Fieldkit: a round icon where the
-- arrow leads. Its own frame on the map, so the game's waypoint and other addons stay as they are.
------------------------------------------------------------
do
    local pin
    local hookedMap = false
    -- where the target is on the map shown (0 to 1), nil: not on it
    local function Spot(map)
        if map == target.map then return target.x / 100, target.y / 100 end
        if not (target.cont and C_Map.GetMapPosFromWorldPos and CreateVector2D) then return nil end
        local ok, m, pos = pcall(C_Map.GetMapPosFromWorldPos, target.cont, CreateVector2D(target.wx, target.wy), map)
        if not ok or m ~= map or not pos then return nil end
        local x, y = pos.x, pos.y
        if pos.GetXY then x, y = pos:GetXY() end
        if type(x) ~= "number" or type(y) ~= "number" or x <= 0 or x >= 1 or y <= 0 or y >= 1 then return nil end
        return x, y
    end
    local function MakePin(canvas)
        pin = CreateFrame("Frame", "CleanSweepMapPin", canvas)
        pin:SetSize(30, 30)
        pin:SetFrameLevel(canvas:GetFrameLevel() + 3000) -- over the map's own marks
        local function Disc(layer, sub, size, r, g, b)
            local t = pin:CreateTexture(nil, layer, nil, sub)
            t:SetSize(size, size)
            t:SetPoint("CENTER")
            if r then t:SetTexture("Interface\\Buttons\\WHITE8x8"); t:SetVertexColor(r, g, b, 1) end
            if t.AddMaskTexture and pin.CreateMaskTexture then
                local m = pin:CreateMaskTexture()
                m:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
                m:SetAllPoints(t)
                t:AddMaskTexture(m)
            end
            return t
        end
        Disc("BACKGROUND", 1, 30, 0.05, 0.05, 0.05)
        Disc("BACKGROUND", 2, 28, 1, 0.82, 0)
        Disc("BACKGROUND", 3, 24, 0.05, 0.05, 0.05)
        pin.icon = Disc("ARTWORK", 1, 22)
        pin.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        pin:SetScript("OnEnter", function(self)
            if not target then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(target.name, 1, 1, 1)
            if target.task then GameTooltip:AddLine(target.task, 1, 0.82, 0) end
            GameTooltip:AddLine("Clean Sweep", 0.5, 0.5, 0.5)
            GameTooltip:Show()
        end)
        pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
        pin:EnableMouse(true)
        if pin.SetMouseClickEnabled then pin:SetMouseClickEnabled(false) end -- clicks go on to the map
    end
    local function Show()
        local WM = _G.WorldMapFrame
        if not (WM and WM.GetCanvas and WM.GetMapID) then return end
        local x, y
        if target and ns.S().mapPin ~= false and WM:IsShown() then
            local map = WM:GetMapID()
            if type(map) == "number" then x, y = Spot(map) end
        end
        if not x then if pin then pin:Hide() end return end
        local canvas = WM:GetCanvas()
        if not pin then MakePin(canvas) end
        -- the map is zoomed, the mark keeps its size
        local zoom = WM.GetCanvasScale and WM:GetCanvasScale() or 1
        if type(zoom) ~= "number" or zoom <= 0 then zoom = 1 end
        pin:SetScale(1 / zoom)
        pin:ClearAllPoints()
        pin:SetPoint("CENTER", canvas, "TOPLEFT", canvas:GetWidth() * x * zoom, -canvas:GetHeight() * y * zoom)
        pin.icon:SetTexture(target.icon or "Interface\\Icons\\INV_Misc_Map_01")
        pin:Show()
    end
    function MapPin()
        local WM = _G.WorldMapFrame
        if WM and not hookedMap and WM.OnMapChanged then
            hookedMap = true
            local function Again() pcall(Show) end
            WM:HookScript("OnShow", Again)
            hooksecurefunc(WM, "OnMapChanged", Again)
            if WM.OnCanvasScaleChanged then hooksecurefunc(WM, "OnCanvasScaleChanged", Again) end
        end
        pcall(Show)
    end
    A.MapPin = MapPin
end
