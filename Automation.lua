-- Questing Gate - Automation: auto-accept, auto-turn-in, dialog skip.
local _, QG = ...

-- Gossip icons that mean "a service" (never auto-clicked). File IDs of
-- Interface\GossipFrame\*GossipIcon.
local SERVICE_ICONS = {
    [132050] = true, -- banker
    [132051] = true, -- battlemaster
    [132052] = true, -- innkeeper / hearthstone binder
    [132054] = true, -- spirit healer
    [132055] = true, -- petition (guild charter)
    [132056] = true, -- tabard
    [132057] = true, -- flight master
    [132058] = true, -- trainer
    [132059] = true, -- unlearn
    [132060] = true, -- vendor
}
local CHAT_ICON = 132053 -- Interface\GossipFrame\GossipGossipIcon (plain chat)
local QUEST_FLAG = Enum.GossipOptionRecFlags and Enum.GossipOptionRecFlags.QuestLabelPrepend or 1
local MAX_AUTO_STEPS = 6   -- safety: stop clicking through after this many steps

local autoSteps = 0
local warnedRewardFor
local lastPickedQuest

-- 2.1.26: native gossip/quest frames also handle these events. Selecting
-- or accepting inside that dispatch can race their window transitions.
-- Keep just one deferred action, bound to the same NPC, phase and offer.
local interactionEpoch = 0
local interactionPhase, pendingInteraction
local observedCost
local function cancelInteraction(keepCost)
    if keepCost ~= true then observedCost = nil end
    interactionEpoch = interactionEpoch + 1
    pendingInteraction, interactionPhase = nil, nil
end

local function interactionNPC()
    if not QG.SafeUnitGUID then return nil end
    return QG.SafeUnitGUID("questnpc") or QG.SafeUnitGUID("npc")
end

local function offerID()
    local id = GetQuestID and GetQuestID()
    if QG.IsSecret and QG.IsSecret(id) then return nil end
    return type(id) == "number" and id > 0 and id or nil
end

-- Keep the recent dialogue steps in memory for /qg diag. An NPC can
-- stop between two events without producing a Lua error.
local recentSteps = {}
local function trace(step, questID)
    if type(questID) ~= "number" or (QG.IsSecret and QG.IsSecret(questID)) then questID = nil end
    if #recentSteps >= 24 then table.remove(recentSteps, 1) end
    recentSteps[#recentSteps + 1] = { step = step, questID = questID, at = GetTime and GetTime() }
end

function QG.QuestInteractionTrace()
    local snapshot = {}
    for i, entry in ipairs(recentSteps) do snapshot[i] = entry end
    return snapshot
end

local function phaseVisible(phase)
    local frame
    if phase == "gossip" then frame = _G.GossipFrame
    elseif phase == "greeting" then frame = _G.QuestFrameGreetingPanel or _G.QuestFrame
    elseif phase == "progress" then frame = _G.QuestFrameProgressPanel or _G.QuestFrame
    elseif phase == "reward" then frame = _G.QuestFrameRewardPanel or _G.QuestFrame
    else frame = _G.QuestFrameDetailPanel or _G.QuestFrame end
    if frame and frame.IsVisible then return frame:IsVisible() end
    return not frame or not frame.IsShown or frame:IsShown()
end

-- A hidden or incomplete panel can still be loading. A different NPC
-- or quest cancels the request immediately. Only retry reading state,
-- never repeat an accept, advance or reward command.
local function interactionReady(phase, npc, quest, needsQuest)
    if npc then
        local currentNPC = interactionNPC()
        if not currentNPC then return nil, "NPC not ready" end
        if currentNPC ~= npc then return false, "NPC changed" end
    end
    local current
    if needsQuest then
        current = offerID()
        if not current then return nil, "quest ID not ready" end
        if quest and current ~= quest then return false, "quest changed" end
    end
    if not phaseVisible(phase) then return nil, "window not ready" end
    return true, current
end

local function waitForInteraction(firstDelay, check, act, stopped)
    local attempts = 0
    local function poll()
        attempts = attempts + 1
        local ready, detail = check()
        if ready then
            act(detail)
        elseif ready == nil and attempts < 8 then
            -- Allow late panel data after a hitch. Recheck identity and
            -- cancellation every time. Never repeat an action.
            QG.SafeAfter(attempts < 5 and 0.10 or 0.20, poll)
        else
            stopped(detail)
        end
    end
    QG.SafeAfter(firstDelay, poll)
end

local function deferInteraction(phase, action)
    cancelInteraction(phase == "progress")
    -- SafeAfter intentionally runs inline without C_Timer.
    if not (C_Timer and type(C_Timer.After) == "function" and type(QG.SafeAfter) == "function") then return end
    if InCombatLockdown and InCombatLockdown() then return end
    local questPage = phase == "detail" or phase == "progress"
    interactionPhase = phase
    local ticket = {epoch=interactionEpoch, npc=interactionNPC(), quest=questPage and offerID() or nil}
    pendingInteraction = ticket
    waitForInteraction(0.10, function()
        if pendingInteraction ~= ticket or interactionEpoch ~= ticket.epoch or interactionPhase ~= phase then return false end
        if QG:Paused() or (InCombatLockdown and InCombatLockdown()) then return false end
        return interactionReady(phase, ticket.npc, ticket.quest, questPage)
    end, function()
        pendingInteraction = nil
        action()
    end, function(reason)
        if pendingInteraction == ticket then pendingInteraction = nil end
        if reason then trace(phase .. ": " .. reason, ticket.quest) end
    end)
end

QG:RegisterEvent("PLAYER_REGEN_DISABLED", cancelInteraction)
QG:RegisterEvent("PLAYER_LEAVING_WORLD", cancelInteraction)
QG:RegisterEvent("QUEST_ACCEPTED", function(index, questID)
    local id = questID or index
    trace("QUEST_ACCEPTED", id)
    if id and interactionPhase == "detail" and pendingInteraction
        and (pendingInteraction.quest or offerID()) == id then
        cancelInteraction()
    end
end)

local function isRepeatableOffer(questID)
    if QuestIsDaily() or QuestIsWeekly() then return true end
    return questID and C_QuestLog.IsRepeatableQuest and C_QuestLog.IsRepeatableQuest(questID) or false
end

local function isTrivial(questID)
    return questID and C_QuestLog.IsQuestTrivial and C_QuestLog.IsQuestTrivial(questID) or false
end

-- Does the open turn-in want gold, currency, or items that aren't quest items?
local function turnInCosts()
    local money = GetQuestMoneyToGet and GetQuestMoneyToGet()
    local currencies = 0
    if GetNumQuestCurrencies then currencies = GetNumQuestCurrencies() end
    local items = GetNumQuestItems and GetNumQuestItems()
    if type(money) == "number" and money > 0 then return "gold" end
    if type(currencies) == "number" and currencies > 0 then return "currency" end
    local incomplete = type(money) ~= "number" or type(currencies) ~= "number" or type(items) ~= "number"
    for i = 1, tonumber(items) or 0 do
        local link = GetQuestItemLink and GetQuestItemLink("required", i)
        local classID
        if link and C_Item and C_Item.GetItemInfoInstant then
            classID = select(6, C_Item.GetItemInfoInstant(link))
        end
        local questClass = Enum and Enum.ItemClass and Enum.ItemClass.Questitem
        if classID and questClass then
            if classID ~= questClass then return "items" end
        else
            incomplete = true
        end
    end
    return nil, incomplete
end

local function pauseForTurnInCost()
    local id, npc = offerID(), interactionNPC()
    local cost, incomplete = turnInCosts()
    if observedCost and (observedCost.quest ~= id or (npc and observedCost.npc ~= npc)) then
        observedCost = nil
    end
    if cost and id and npc then
        observedCost = { quest = id, npc = npc, cost = cost }
    end
    if not QG:Get("stopForCost") then return false end
    if observedCost and npc then cost = observedCost.cost end
    if not cost then
        if not incomplete and not observedCost then return false end
        QG:Print("paused: turn-in cost information is unavailable. Review the quest manually.")
        return true
    end
    QG:Print("paused: this turn-in takes " .. cost .. ". Finish it yourself if you're happy to.")
    return true
end

local function isRepeatFrequency(freq)
    if not freq then return false end
    local F = Enum.QuestFrequency
    if F and F.Daily then
        return freq == F.Daily or freq == F.Weekly or (F.ResetByScheduler and freq == F.ResetByScheduler) or false
    end
    return freq >= 2
end

local function allowAutoType(questID)
    if QG.Data and QG.Data.AllowAutoType then
        return QG.Data.AllowAutoType(questID)
    end
    -- without the data extras, keep the 1.4.0 PvP safety
    if questID and QuestFlagsPVP and GetQuestID and GetQuestID() == questID then
        local ok, r = pcall(QuestFlagsPVP)
        if ok and r and not QG:Get("autoAcceptPvP") then return false end
    end
    return true
end

local function passesOfferFilters(info)
    if QG:Get("skipRepeatable") and (info.repeatable or isRepeatFrequency(info.frequency)) then return false end
    if QG:Get("skipTrivial") and info.isTrivial then return false end
    if info.isIgnored then return false end
    local qid = info.questID or info.questId
    if qid and not allowAutoType(qid) then return false end
    -- 2.0.5: guide-only auto-accept (when you turned it on)
    if QG.Guide and QG.Guide.AllowsAuto and not QG.Guide.AllowsAuto(qid) then return false end
    return true
end

local function safeOption(opt)
    if not opt or not opt.gossipOptionID then return false end
    if opt.status and opt.status ~= 0 then return false end
    if bit.band(opt.flags or 0, QUEST_FLAG) ~= 0 then return true end
    local icon = opt.overrideIconID or opt.icon
    if SERVICE_ICONS[icon] then return false end
    return icon == CHAT_ICON
end

local function gossipCall(method, ...)
    local fn = C_GossipInfo and C_GossipInfo[method]
    if type(fn) ~= "function" then return nil end
    trace(method)
    return fn(...)
end

-- NPC chat window (modern gossip)
local function handleGossip()
    if QG:Paused() then return end
    if autoSteps >= MAX_AUTO_STEPS then return end
    if not C_GossipInfo then return end
    local active = (C_GossipInfo.GetActiveQuests and C_GossipInfo.GetActiveQuests()) or {}
    local avail = (C_GossipInfo.GetAvailableQuests and C_GossipInfo.GetAvailableQuests()) or {}
    local options = (C_GossipInfo.GetOptions and C_GossipInfo.GetOptions()) or {}

    if QG:Get("autoTurnIn") then
        for _, q in ipairs(active) do
            if q.isComplete then
                autoSteps = autoSteps + 1
                return gossipCall("SelectActiveQuest", q.questID)
            end
        end
    end
    if QG:Get("autoAccept") then
        for _, q in ipairs(avail) do
            if passesOfferFilters(q) then
                autoSteps = autoSteps + 1
                return gossipCall("SelectAvailableQuest", q.questID)
            end
        end
    end
    if not QG:Get("skipDialog") then return end
    if #active + #avail == 1 and #options == 0 then
        autoSteps = autoSteps + 1
        local q = active[1] or avail[1]
        if active[1] then return gossipCall("SelectActiveQuest", q.questID) end
        return gossipCall("SelectAvailableQuest", q.questID)
    end
    if #active + #avail == 0 then
        -- An orange "(Quest)" option is always worth following.
        local questOpts = {}
        for _, o in ipairs(options) do
            if o.gossipOptionID and bit.band(o.flags or 0, QUEST_FLAG) ~= 0 then table.insert(questOpts, o) end
        end
        if #questOpts == 1 and safeOption(questOpts[1]) then
            autoSteps = autoSteps + 1
            return gossipCall("SelectOption", questOpts[1].gossipOptionID)
        end
        if QG:Get("autoContinue") and #options == 1 and safeOption(options[1]) then
            autoSteps = autoSteps + 1
            return gossipCall("SelectOption", options[1].gossipOptionID)
        end
    end
end

QG:RegisterEvent("GOSSIP_SHOW", function()
    trace("GOSSIP_SHOW")
    if QG.Guide and QG.Guide.ConsumeTravelGossip and QG.Guide.ConsumeTravelGossip() then
        cancelInteraction()
        return
    end
    deferInteraction("gossip", handleGossip)
end)

QG:RegisterEvent("GOSSIP_CLOSED", function(interactionIsContinuing)
    trace("GOSSIP_CLOSED")
    -- Closing gossip while opening a quest is not the end of the NPC
    -- interaction. It can arrive after QUEST_DETAIL; keep that offer.
    if not interactionIsContinuing then
        autoSteps = 0
        cancelInteraction()
    elseif interactionPhase == "gossip" then
        cancelInteraction()
    end
end)
QG:RegisterEvent("QUEST_FINISHED", function()
    trace("QUEST_FINISHED")
    cancelInteraction()
    autoSteps = 0
    lastPickedQuest = nil
    if QG.ClearQuestRewardHighlight then QG.ClearQuestRewardHighlight() end
end)

-- Old-style quest greeting (NPC with a plain list of several quests)
local function handleGreeting()
    if QG:Paused() then return end
    if QG:Get("autoTurnIn") then
        for i = 1, GetNumActiveQuests() do
            local _, isComplete = GetActiveTitle(i)
            if isComplete then return SelectActiveQuest(i) end
        end
    end
    if QG:Get("autoAccept") then
        for i = 1, GetNumAvailableQuests() do
            local trivial, frequency, repeatable = GetAvailableQuestInfo(i)
            local qid
            if GetAvailableQuestID then qid = GetAvailableQuestID(i) end
            if not qid and GetAvailableID then qid = GetAvailableID(i) end
            if passesOfferFilters({ isTrivial = trivial, frequency = frequency, repeatable = repeatable, questID = qid }) then
                return SelectAvailableQuest(i)
            end
        end
    end
end
QG:RegisterEvent("QUEST_GREETING", function()
    trace("QUEST_GREETING")
    deferInteraction("greeting", handleGreeting)
end)

-- Quest offer page. One handler for shared-quest decline and auto-accept,
-- so the two can never both act on the same offer (2.0.0-beta.4).
local function declineSharedOffer()
    if UnitIsPlayer and QG.SV(UnitIsPlayer("questnpc")) then
        local name = (QG.SafeUnitName and QG.SafeUnitName("questnpc")) or ""
        local guid = (QG.SafeUnitGUID and QG.SafeUnitGUID("questnpc")) or nil
        if QG.ShouldDeclineShare then
            local yes, why = QG.ShouldDeclineShare(name, guid)
            if yes then
                if QG.DeclineShare then QG.DeclineShare(name, why) end
                return true
            end
        end
    end
    return false
end
local function handleDetail(questStartItemID)
    if declineSharedOffer() then return end
    if QG:Paused() or not QG:Get("autoAccept") then return end
    if questStartItemID and questStartItemID ~= 0 then return end -- game shows its own pop-up
    local questID = GetQuestID()
    if C_QuestLog and C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(questID) then return end
    if QG:Get("skipRepeatable") and isRepeatableOffer(questID) then return end
    if QG:Get("skipTrivial") and isTrivial(questID) then return end
    if QuestFlagsPVP and QuestFlagsPVP() and not QG:Get("autoAcceptPvP") then return end
    if not allowAutoType(questID) then return end
    if QG.Guide and QG.Guide.AllowsAuto and not QG.Guide.AllowsAuto(questID) then return end
    trace("Accept quest", offerID())
    if QuestGetAutoAccept() then
        AcknowledgeAutoAcceptQuest()
    else
        AcceptQuest()
    end
end
QG:RegisterEvent("QUEST_DETAIL", function(questStartItemID)
    trace("QUEST_DETAIL", offerID())
    -- Shared-quest blocking has always been independent of pickup/Shift
    -- settings. Preserve that behavior, including when automation is off.
    if declineSharedOffer() then
        cancelInteraction()
        return
    end
    if questStartItemID and questStartItemID ~= 0 then
        cancelInteraction()
        return -- item-start popup belongs to the game
    end
    deferInteraction("detail", function() handleDetail(questStartItemID) end)
end)

-- "Do you have the items?" page
local function handleProgress()
    if not QG:Get("autoTurnIn") then return end
    if not IsQuestCompletable() then return end
    if pauseForTurnInCost() then return end
    trace("CompleteQuest", offerID())
    CompleteQuest()
end

QG:RegisterEvent("QUEST_PROGRESS", function()
    trace("QUEST_PROGRESS", offerID())
    deferInteraction("progress", handleProgress)
end)

-- 2.0.0-beta.16: highlight (and, with auto-turn-in, select) the best
-- choice reward for this character's class and talent tree. Our own
-- overlay only — we do not restyle Blizzard's reward buttons.
local rewardOverlay
local rewardPickPending
local rewardGeneration = 0
local rewardQuest
local rewardAttempt

local function clearRewardHighlight()
    if rewardOverlay then rewardOverlay:Hide() end
    rewardPickPending = nil
    rewardAttempt = nil
    rewardQuest = nil
    rewardGeneration = rewardGeneration + 1
end

function QG.ClearQuestRewardHighlight()
    clearRewardHighlight()
end

local function rewardChoiceButton(index)
    if not index or type(_G) ~= "table" then return nil end
    local names = {
        "QuestInfoRewardsFrameQuestInfoItem" .. index,
        "QuestRewardItem" .. index,
        "QuestInfoItem" .. index,
        "QuestInfoRewardItem" .. index,
        "QuestFrameRewardPanelQuestRewardItem" .. index,
    }
    for _, n in ipairs(names) do
        local f = _G[n]
        if f then
            local t = f.type or f.objectType
            if not t or t == "choice" or t == "reward" then return f end
        end
    end
    local rf = _G.QuestInfoRewardsFrame
    if rf and type(rf.RewardButtons) == "table" then
        local f = rf.RewardButtons[index]
        if f then return f end
    end
    -- Walk children looking for type + index.
    local parents = { rf, _G.QuestRewardFrame, _G.QuestFrameRewardPanel, _G.QuestInfoFrame }
    for _, parent in ipairs(parents) do
        if parent and parent.GetNumChildren then
            local n = parent:GetNumChildren() or 0
            for i = 1, n do
                local ch = select(i, parent:GetChildren())
                if ch then
                    local t = ch.type or ch.objectType
                    local idx = ch.index or (ch.GetID and ch:GetID())
                    if (t == "choice" or not t) and tonumber(idx) == index then return ch end
                end
            end
        end
    end
    return nil
end

local function ensureOverlay(btn)
    if not CreateFrame or not btn then return nil end
    if not rewardOverlay then
        rewardOverlay = CreateFrame("Frame", "QuestingGateRewardHighlight", btn)
        rewardOverlay:EnableMouse(false)
        local star = QG.SafeCreateTexture(rewardOverlay, nil, "OVERLAY")
        star:SetTexture("Interface\\Common\\ReputationStar")
        star:SetSize(16, 16)
        star:SetPoint("TOPRIGHT", rewardOverlay, "TOPRIGHT", 4, 4)
        rewardOverlay.star = star
        local label = (QG.CreateFontString and QG.CreateFontString(rewardOverlay, "OVERLAY", "GameFontNormalSmall"))
            or rewardOverlay:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        if label then
            if label.SetFontObject then pcall(label.SetFontObject, label, "GameFontNormalSmall") end
            label:SetTextColor(0.90, 0.75, 0.32)
            label:SetPoint("BOTTOM", rewardOverlay, "TOP", 0, 2)
            QG.SafeSetText(label, "Suggested")
            rewardOverlay.label = label
        end
    end
    rewardOverlay:SetParent(btn)
    if rewardOverlay.SetFrameLevel and btn.GetFrameLevel then
        rewardOverlay:SetFrameLevel((btn:GetFrameLevel() or 1) + 6)
    end
    rewardOverlay:ClearAllPoints()
    rewardOverlay:SetAllPoints(btn)
    rewardOverlay:Show()
    return rewardOverlay
end

local function currentChoices()
    local n = (GetNumQuestChoices and GetNumQuestChoices()) or 0
    n = tonumber(n) or 0
    local out = {}
    for i = 1, n do
        local name, tex, num, quality, usable, itemID
        if GetQuestItemInfo then
            name, tex, num, quality, usable, itemID = GetQuestItemInfo("choice", i)
        end
        local link
        if GetQuestItemLink then
            local ok, l = pcall(GetQuestItemLink, "choice", i)
            if ok then link = l end
        end
        if not itemID and type(link) == "string" then
            itemID = tonumber(link:match("item:(%d+)"))
        end
        out[i] = {
            name = name, texture = tex, numItems = num or 1,
            quality = quality, isUsable = usable, itemID = itemID, link = link,
        }
    end
    return out
end

-- Stars the suggested choice on the game's reward panel. Returns the
-- 1-based index and the reason, or nil.
function QG.HighlightBestQuestReward()
    local choices = currentChoices()
    if #choices < 2 then
        clearRewardHighlight()
        return nil, nil
    end
    if type(QG.BestRewardChoice) ~= "function" then return nil, nil end
    local best, why, mode, ready = QG:BestRewardChoice(choices)
    if not best then return nil, nil end
    local btn = rewardChoiceButton(best)
    local ov = btn and ensureOverlay(btn)
    -- 2.0.1: when no reward is an upgrade, the star marks the one that
    -- sells for the most gold, and the label says so.
    if ov and ov.label then QG.SafeSetText(ov.label, mode == "sell" and "Sells for most" or "Suggested") end
    QG.lastRewardMode = mode
    return best, why, choices[best], mode, ready
end

local function rewardPanelStillOpen()
    local n = (GetNumQuestChoices and GetNumQuestChoices()) or 0
    if tonumber(n) and tonumber(n) > 0 then
        local qf = _G.QuestFrame or _G.QuestFrameRewardPanel
        if qf and qf.IsShown and not qf:IsShown() then return false end
        return true
    end
    return false
end

-- Shared QUEST_COMPLETE body (exported so the load-check can call it).
function QG.HandleQuestComplete()
    rewardGeneration = rewardGeneration + 1
    local generation = rewardGeneration
    rewardPickPending = nil
    rewardAttempt = nil
    local epoch = interactionEpoch
    local npc = interactionNPC()
    local id = offerID()
    rewardQuest = id

    local function rewardReadiness()
        if generation ~= rewardGeneration or epoch ~= interactionEpoch
            or (InCombatLockdown and InCombatLockdown()) then return false end
        return interactionReady("reward", npc, id, true)
    end
    local function highlightAndMaybePick(current)
        id = current
        rewardQuest = current
        local n = tonumber(GetNumQuestChoices and GetNumQuestChoices()) or 0
        local best, why, item
        if n > 1 and QG:Get("smartRewardPick") then
            best, why, item = QG.HighlightBestQuestReward()
        end
        if (QG.Paused and QG:Paused()) or (InCombatLockdown and InCombatLockdown()) then return end
        if not QG:Get("autoTurnIn") then return end
        if pauseForTurnInCost() then return end
        if n == 0 then
            if GetQuestReward then
                trace("GetQuestReward", id)
                GetQuestReward(0)
            end
            return
        end
        if n == 1 then
            if GetQuestReward then
                trace("GetQuestReward", id)
                GetQuestReward(1)
            end
            return
        end
        -- Several choices.
        if not QG:Get("smartRewardPick") then
            if warnedRewardFor ~= id then
                warnedRewardFor = id
                QG:Print("this quest lets you choose a reward. Pick one, or turn on 'Pick the best quest reward' in settings.")
            end
            return
        end
        if not best then
            best, why, item = QG.HighlightBestQuestReward()
        end
        if not best or not GetQuestReward then
            if warnedRewardFor ~= id then
                warnedRewardFor = id
                QG:Print("this quest lets you choose a reward. We could not pick one — choose it yourself.")
            end
            return
        end
        local pending = { quest = id, index = best, why = why, item = item }
        rewardPickPending = pending
        local delay = 0.45
        local function pick()
            if rewardPickPending ~= pending or not rewardReadiness() then return end
            if lastPickedQuest == id then return end
            if (QG.Paused and QG:Paused()) or not QG:Get("autoTurnIn") or not QG:Get("smartRewardPick") then return end
            if not rewardPanelStillOpen() then return end
            if pauseForTurnInCost() then return end
            -- Re-score at the point of action. Never pick from incomplete item information.
            local latest, whyNow, itemNow, _, ready = QG.HighlightBestQuestReward()
            if not latest or ready ~= true then
                rewardPickPending = nil
                QG:Print("reward information is still loading; choose your reward manually or reopen the quest.")
                return
            end
            if latest ~= pending.index then
                pending.index, pending.why, pending.item = latest, whyNow, itemNow
                if QG.SafeAfter then QG.SafeAfter(delay, pick) end
                return
            end
            rewardPickPending = nil
            rewardAttempt = { quest = id, item = itemNow, index = latest, why = whyNow }
            trace("GetQuestReward", id)
            local ok, result = pcall(GetQuestReward, latest)
            if not ok or result == false then
                rewardAttempt = nil
                QG:Print("the reward was not confirmed; choose it manually or reopen the quest.")
            end
        end
        if QG.SafeAfter then
            QG.SafeAfter(delay, pick)
        else
            pick()
        end
    end

    -- The game finishes building reward buttons just after this event.
    if C_Timer and C_Timer.After and QG.SafeAfter then
        waitForInteraction(0, rewardReadiness, highlightAndMaybePick, function(reason)
            if reason then trace("reward: " .. reason, id) end
        end)
    end
end

QG:RegisterEvent("QUEST_COMPLETE", function()
    trace("QUEST_COMPLETE", offerID())
    cancelInteraction(true)
    QG.HandleQuestComplete()
end)

QG:RegisterEvent("GET_ITEM_INFO_RECEIVED", function()
    if not rewardPickPending and not (rewardOverlay and rewardOverlay.IsShown and rewardOverlay:IsShown()) then
        return
    end
    -- Item stats just arrived; re-score and refresh the star.
    if QG:Get("smartRewardPick") then
        QG.HighlightBestQuestReward()
    end
end)


-- Only the game's completed turn-in event confirms a reward was received.
QG:RegisterEvent("QUEST_TURNED_IN", function(id)
    trace("QUEST_TURNED_IN", id)
    if observedCost and observedCost.quest == id then observedCost = nil end
    if id and interactionPhase == "progress" and pendingInteraction
        and (pendingInteraction.quest or offerID()) == id then
        cancelInteraction()
    end
    if id and (rewardQuest == id or (not rewardQuest and offerID() == id)) then
        rewardGeneration = rewardGeneration + 1
        rewardPickPending, rewardQuest = nil, nil
    end
    if rewardAttempt and rewardAttempt.quest == id then
        rewardAttempt = nil
        lastPickedQuest = id
        QG:Print("quest turn-in confirmed.")
    end
end)
