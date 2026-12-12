-- Questing Gate - right-click menu for a quest in the tracker (2.0.0-beta.33).
-- Right-clicking a quest used to open Settings. Now it opens this small
-- per-quest menu; only the tracker header / empty space opens Settings.
-- Our own frame (no UIDropDownMenu, no taint), closed by Escape, by a
-- click anywhere else, or by choosing an entry. Never shown in combat
-- for actions that need the quest log selection (share, abandon).
-- Copyright (c) 2026 Lost in the Astral LLC. All rights reserved. See LICENSE.txt.
local _, QG = ...

local TM = {}
QG.TrackerMenu = TM

local menu, rows = nil, {}
local ROW_H, W = 22, 200

local function inCombat() return InCombatLockdown and InCombatLockdown() end

local function logIndex(id)
    if C_QuestLog and C_QuestLog.GetLogIndexForQuestID then
        local ok, i = pcall(C_QuestLog.GetLogIndexForQuestID, id)
        if ok and i and i > 0 then return i end
    end
    if GetQuestLogIndexByID then
        local ok, i = pcall(GetQuestLogIndexByID, id)
        if ok and i and i > 0 then return i end
    end
end

-- Recheck at click time: the row may have left the log while its menu was open.
local function selectQuest(id)
    local idx = logIndex(id)
    if not idx then return false end
    if C_QuestLog and C_QuestLog.SetSelectedQuest and C_QuestLog.GetSelectedQuest then
        local ok = pcall(C_QuestLog.SetSelectedQuest, id)
        if not ok then return false end
        local readOK, selected = pcall(C_QuestLog.GetSelectedQuest)
        return readOK and selected == id and logIndex(id) ~= nil
    end
    if SelectQuestLogEntry and GetQuestLogSelection and GetQuestLogTitle then
        if not pcall(SelectQuestLogEntry, idx) then return false end
        local ok, selected = pcall(GetQuestLogSelection)
        if not ok or selected ~= idx then return false end
        local titleOK, _, _, _, header, _, _, _, questID = pcall(GetQuestLogTitle, idx)
        return titleOK and not header and questID == id and logIndex(id) == idx
    end
    return false
end

local function inGroup()
    if IsInGroup then local ok, g = pcall(IsInGroup); if ok then return g and true or false end end
    return GetNumPartyMembers and (GetNumPartyMembers() or 0) > 0 or false
end

local function pushable(id)
    if C_QuestLog and C_QuestLog.IsPushableQuest then
        local ok, v = pcall(C_QuestLog.IsPushableQuest, id)
        if ok then return v and true or false end
    end
    return true
end

function TM.Abandon(id)
    if inCombat() or not id then return false end
    if not selectQuest(id) then return false end
    if C_QuestLog and C_QuestLog.SetAbandonQuest and C_QuestLog.AbandonQuest then
        if not pcall(C_QuestLog.SetAbandonQuest) then return false end
        return pcall(C_QuestLog.AbandonQuest)
    elseif SetAbandonQuest and AbandonQuest then
        if not pcall(SetAbandonQuest) then return false end
        return pcall(AbandonQuest)
    else
        return false
    end
    return true
end

function TM.Share(id)
    if inCombat() or not id then return false end
    if not inGroup() or not pushable(id) or not selectQuest(id) then return false end
    if QuestLogPushQuest then return pcall(QuestLogPushQuest) end
    return false
end

-- Plain confirm: the game's StaticPopup with our own key.
local function confirmAbandon(id)
    local title = (QG.QuestTitle and QG.QuestTitle(id)) or ("quest " .. tostring(id))
    if StaticPopupDialogs and StaticPopup_Show then
        StaticPopupDialogs.QUESTINGGATE_ABANDON = StaticPopupDialogs.QUESTINGGATE_ABANDON or {
            text = "Abandon \"%s\"?",
            button1 = ACCEPT or "Accept",
            button2 = CANCEL or "Cancel",
            OnAccept = function(_, data) TM.Abandon(data) end,
            timeout = 0, whileDead = true, hideOnEscape = true, showAlert = true,
            preferredIndex = 3,
        }
        local dlg = StaticPopup_Show("QUESTINGGATE_ABANDON", QG.AsText and QG.AsText(title) or title)
        if dlg then dlg.data = id end
        return true
    end
    return false
end
TM.ConfirmAbandon = confirmAbandon

function TM.StopTracking(id)
    if not id then return end
    if C_QuestLog and C_QuestLog.RemoveQuestWatch then
        pcall(C_QuestLog.RemoveQuestWatch, id)
    elseif RemoveQuestWatch then
        local index = QG.QuestLogIndex(id)
        local row = index and index > 0 and QG.QuestLogInfo(index)
        if not row or row.isHeader or row.questID ~= id then return end
        pcall(RemoveQuestWatch, index)
    end
    if QG.RefreshTracker then QG:RefreshTracker() end
end

-- Entries in order. enabled(id) may return false (shown dimmed).
TM.ITEMS = {
    { text = "Set as active quest", run = function(id) if QG.SetActiveQuest then QG.SetActiveQuest(id) end end },
    { text = "Open in Quest Log", run = function(id) if QG.OpenQuestLog then QG:OpenQuestLog(id) end end },
    { text = "Show on map", run = function(id)
        if QG.SetActiveQuest then QG.SetActiveQuest(id) end
        if QG.OpenQuestLog then QG:OpenQuestLog(id) end
        if QG.LogMap and QG.LogMap.ShowQuest then pcall(QG.LogMap.ShowQuest, QG.LogMap, id) end
    end },
    { text = "Share with party", run = TM.Share,
      enabled = function(id) return not inCombat() and inGroup() and pushable(id) end },
    { text = "Stop tracking", run = TM.StopTracking },
    { text = "Abandon quest...", run = confirmAbandon, danger = true,
      enabled = function() return not inCombat() end },
}

local function mouseOver(f)
    return f and f.IsShown and f:IsShown() and f.IsMouseOver and f:IsMouseOver()
end

local function build()
    if menu then return menu end
    menu = CreateFrame("Frame", "QuestingGateTrackerMenu", UIParent)
    menu:SetFrameStrata("DIALOG")
    menu:SetClampedToScreen(true)
    menu:EnableMouse(true)
    if QG.PaintInset then QG:PaintInset(menu, { cw = 20 }) else
        local bg = QG.SafeCreateTexture(menu, nil, "BACKGROUND")
        bg:SetAllPoints(); bg:SetColorTexture(0, 0, 0, 1)
    end
    local GT = (QG.COLORS and QG.COLORS.goldText) or { 1, 0.82, 0 }
    menu.title = QG:Label(menu, "", "QGFontQuest", GT[1], GT[2], GT[3])
    -- clear of the inset's corner knots (20 px)
    menu.title:SetPoint("TOPLEFT", 24, -12)
    menu.title:SetWidth(W - 48)
    if menu.title.SetWordWrap then menu.title:SetWordWrap(false) end
    for i, item in ipairs(TM.ITEMS) do
        local b = CreateFrame("Button", nil, menu)
        b:SetSize(W - 40, ROW_H)
        b:SetPoint("TOPLEFT", 20, -34 - (i - 1) * ROW_H)
        local hl = QG.SafeCreateTexture(b, nil, "HIGHLIGHT")
        hl:SetAllPoints()
        if QG.NativeHighlight then QG.NativeHighlight(hl, 0.55) end
        local fs = QG:Label(b, item.text, "QGFontObjective", 1, 1, 1)
        fs:SetPoint("LEFT", 8, 0)
        b.fs, b.item = fs, item
        b:SetScript("OnClick", function(self)
            local id = menu.questID
            TM.Hide()
            if self.item.enabled and not self.item.enabled(id) then return end
            self.item.run(id)
        end)
        rows[i] = b
    end
    menu:SetSize(W, 34 + #TM.ITEMS * ROW_H + 20)
    if UISpecialFrames then table.insert(UISpecialFrames, "QuestingGateTrackerMenu") end
    QG:RegisterEvent("GLOBAL_MOUSE_DOWN", function()
        if menu and menu:IsShown() and not mouseOver(menu) then TM.Hide() end
    end)
    QG:RegisterEvent("PLAYER_REGEN_DISABLED", function() TM.Hide() end)
    menu:Hide()
    return menu
end

function TM.Hide() if menu then menu:Hide() end end

function TM.Open(questID, anchor)
    if not questID then return nil end
    local m = build()
    m.questID = questID
    local title = (QG.QuestTitle and QG.QuestTitle(questID)) or ("Quest " .. tostring(questID))
    QG.SafeSetText(m.title, QG.AsText and QG.AsText(title) or title)
    local GT = (QG.COLORS and QG.COLORS.goldText) or { 1, 0.82, 0 }
    for _, b in ipairs(rows) do
        local ok = not b.item.enabled or b.item.enabled(questID)
        b:SetEnabled(ok)
        if not ok then b.fs:SetTextColor(GT[1] * 0.6, GT[2] * 0.6, GT[3] * 0.6)   -- dim gold, never grey
        elseif b.item.danger then b.fs:SetTextColor(1.00, 0.35, 0.30)
        else b.fs:SetTextColor(1, 1, 1) end
    end
    m:ClearAllPoints()
    if GetCursorPosition then
        local x, y = GetCursorPosition()
        local s = (UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
        m:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", x / s - 4, y / s + 4)
    elseif anchor then
        m:SetPoint("TOPRIGHT", anchor, "TOPLEFT", -4, 0)
    else
        m:SetPoint("CENTER")
    end
    m:Show()
    return m
end
