-- CleanSweep [Forever] - the choice of the zone: every zone stands for itself (31 Dec 2026, Andreas).
-- License: GPL-3.0-or-later

local ADDON, ns = ...
local TX, UI = ns.TX, ns.UI
local W, PAD, ROW = 380, 14, 46

local C = {}
ns.Choose = C
local f

local function Build()
    f = UI.Box("CleanSweepChoose", W, "choosePos", TX("Which zone do you want to do?"))
    UI.Placer(f, "choosePos", 90, -200)
    f:SetFrameStrata("HIGH")
    tinsert(UISpecialFrames, "CleanSweepChoose")
    f.rows = {}
    for i, z in ipairs(ns.ZONES) do
        local b = UI.Button(f, "", W - 2 * PAD, ROW - 6, function()
            ns.Plan.Choose(z.area)
            f:Hide()
            ns.Window.Show()
        end)
        b:SetPoint("TOPLEFT", PAD, -38 - (i - 1) * ROW)
        b.name = UI.Text(b, "GameFontHighlight"); b.name:SetPoint("TOPLEFT", 10, -6)
        b.sub = UI.Text(b, "GameFontHighlightSmall", UI.GREY); b.sub:SetPoint("BOTTOMLEFT", 10, 6)
        b.num = UI.Text(b, "GameFontHighlight", nil, "RIGHT"); b.num:SetPoint("RIGHT", -10, 0)
        f.rows[i] = b
    end
    f:SetHeight(38 + #ns.ZONES * ROW + 8)
end
local function Fill()
    local now, fits = ns.Plan.last and ns.Plan.last.zone, ns.Plan.Suggest()
    for i, b in ipairs(f.rows) do
        local z = ns.ZONES[i]
        local done, total = ns.Plan.Count(i)
        b.name:SetText(ns.AreaName(z.area))
        b.sub:SetText(TX("Level %d to %d"):format(z.from, z.to) .. (i == now and ", " .. TX("chosen") or "")
            .. (i == fits and ", |cff80e680" .. TX("fits your level") .. "|r" or ""))
        b.num:SetText(TX("%d of %d"):format(done, total))
        b.num:SetTextColor(unpack(ns.CountColor(done, total)))
        b.on = i == now
        b.Look()
    end
end
function C.Toggle()
    if not f then Build() end
    f:SetShown(not f:IsShown())
    if f:IsShown() then Fill() end
end
function C.Reset() if f then f.Put() end end
