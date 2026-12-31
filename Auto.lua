-- CleanSweep [Forever] - takes and hands in the quests of your way by itself while you talk to somebody.
-- Only quests that the plan knows and wants now; a reward you can choose is always left to you.
-- License: GPL-3.0-or-later

local ADDON, ns = ...

local function On() return ns.S().auto ~= false and not IsShiftKeyDown() and not InCombatLockdown() end
local function Want(id) return id and ns.QUESTS[id] and ns.C().shown ~= false and ns.Plan.State(id) == "open" end
local function Finish(id) return id and ns.QUESTS[id] and ns.C().shown ~= false and (ns.On(id) and ns.Ready(id)) end
local function Later(fn) C_Timer.After(0.1, function() pcall(fn) end) end

local function Gossip()
    local G = C_GossipInfo
    if not G then return end
    for _, q in ipairs(G.GetActiveQuests and G.GetActiveQuests() or {}) do
        if Finish(q.questID) or q.isComplete and ns.QUESTS[q.questID] then G.SelectActiveQuest(q.questID) return end
    end
    for _, q in ipairs(G.GetAvailableQuests and G.GetAvailableQuests() or {}) do
        if Want(q.questID) then G.SelectAvailableQuest(q.questID) return end
    end
end

-- somebody with several quests and no talk: only the names are certain here
local function Greeting()
    for i = 1, GetNumActiveQuests and GetNumActiveQuests() or 0 do
        local title, complete = GetActiveTitle(i)
        if complete then
            for id in pairs(ns.QUESTS) do
                if ns.On(id) and ns.QuestName(id) == title then SelectActiveQuest(i) return end
            end
        end
    end
    for i = 1, GetNumAvailableQuests and GetNumAvailableQuests() or 0 do
        local id = GetAvailableQuestInfo and select(5, GetAvailableQuestInfo(i))
        if Want(id) then SelectAvailableQuest(i) return end
    end
end

-- 30 Dec 2026 (Andreas: sent to somebody who had no quest for him): what is planned here but not offered waits for the
-- next level; as soon as it is offered it counts again.
local handed = 0
local function Offered()
    local who = ns.Talking()
    if not who then return end
    ns.Met(who)
    local G, list = C_GossipInfo, nil
    if not (G and G.GetAvailableQuests) or GetTime() - handed < 5 then return end
    list = G.GetAvailableQuests()
    if type(list) ~= "table" then return end
    local has, c = {}, ns.C()
    for _, q in ipairs(list) do if q.questID then has[q.questID] = true end end
    for id, q in pairs(ns.QUESTS) do
        local here
        for _, t in ipairs(not q.loot and q.from or {}) do if t[1] == who then here = true end end
        if here and has[id] then if c.no then c.no[id] = nil end
        elseif here and not ns.SECRETS[id] and ns.Plan.State(id) == "open" then c.no = c.no or {}; c.no[id] = ns.Level() end
    end
    ns.Refresh()
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "GOSSIP_SHOW", "QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE", "QUEST_TURNED_IN", "ITEM_TEXT_BEGIN", "ITEM_TEXT_READY" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, event)
    if not CleanSweepCharDB then return end
    if event == "QUEST_TURNED_IN" then handed = GetTime() return
    elseif event == "ITEM_TEXT_BEGIN" or event == "ITEM_TEXT_READY" then ns.Met(ns.Talking()) return
    elseif event == "GOSSIP_SHOW" then pcall(Offered)
    elseif event == "QUEST_DETAIL" and ns.C().no and GetQuestID then ns.C().no[GetQuestID() or 0] = nil end
    if not On() then return end
    if event == "GOSSIP_SHOW" then Later(Gossip)
    elseif event == "QUEST_GREETING" then Later(Greeting)
    else
        local id = GetQuestID and GetQuestID()
        if not (id and ns.QUESTS[id]) then return end
        if event == "QUEST_DETAIL" then
            if Want(id) then Later(AcceptQuest) end
        elseif event == "QUEST_PROGRESS" then
            if IsQuestCompletable() and ns.C().shown ~= false then Later(CompleteQuest) end
        elseif event == "QUEST_COMPLETE" then
            local n = GetNumQuestChoices() or 0
            if n <= 1 and ns.C().shown ~= false then Later(function() GetQuestReward(n) end) end
        end
    end
end)
