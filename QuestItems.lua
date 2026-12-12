-- Questing Gate - Quest item buttons, inside the tracker on each quest's row.
-- Item lookup uses the quest-log APIs (GetQuestLogSpecialItemInfo) and C_Item,
-- never Blizzard bag frames, so Bagnon / BagBrother do not get in the way.
-- The buttons are secure (so clicking really uses the item).
--
-- 1.6.3: SecureActionButtonTemplate buttons are parented to their own
-- UIParent-anchored holder (QuestingGateItemHolder), never to the tracker
-- (a non-secure frame we show, hide, move and fade). Anything that moves,
-- shows or hides a parent of a protected button, or calls SetAttribute, is
-- blocked in combat — and may be blocked at load if the client treats the
-- login / loading screen as lockdown. Every CreateFrame / SetAttribute /
-- Show / Hide / SetPoint on these buttons is gated by InCombatLockdown()
-- and by a PLAYER_ENTERING_WORLD + short delay flag, and queued for
-- PLAYER_REGEN_ENABLED. Nothing touches them during the login loading
-- screen (the 1.6.2 LOGIN getButton(1) "exists before key bindings fire"
-- path is gone). Combat-locked item actions remain visible; alpha is not
-- a safe way to disable their clickable area.
local _, QG = ...

local buttons, active = {}, {}
local holder
local worldReady, dirty = false, false
local GOLD = { 0.80, 0.63, 0.33 }      -- matches the frame's bronze-gold rails
local GOLD_HI = { 1.00, 0.88, 0.58 }
local GOLD_DARK = { 0.22, 0.14, 0.04 }

BINDING_HEADER_QUESTINGGATE = "Questing Gate"
_G["BINDING_NAME_CLICK QuestingGateItemButton1:LeftButton"] = "Use first quest item"

local function locked()
    -- Treat the login / loading screen as locked even if InCombatLockdown
    -- is false: we do not know whether this client reports lockdown then,
    -- and creating a secure button during load is a login-popup candidate.
    if not worldReady or QG._inCombat then return true end
    if InCombatLockdown and InCombatLockdown() then return true end
    return false
end

function QG:ItemButtonSize()
    local _, size = QGFontQuest:GetFont()
    return math.floor((size or 15) * 1.6 + 0.5)
end

local function edge(b, layer, sub, c, inset, thick)
    -- a square ring: four thin bars
    local bars = {}
    for i = 1, 4 do
        local t = QG.SafeCreateTexture(b, nil, layer, nil, sub)
        t:SetColorTexture(c[1], c[2], c[3], 1)
        bars[i] = t
    end
    bars[1]:SetPoint("TOPLEFT", inset, -inset);      bars[1]:SetPoint("TOPRIGHT", -inset, -inset);      bars[1]:SetHeight(thick)
    bars[2]:SetPoint("BOTTOMLEFT", inset, inset);    bars[2]:SetPoint("BOTTOMRIGHT", -inset, inset);    bars[2]:SetHeight(thick)
    bars[3]:SetPoint("TOPLEFT", inset, -inset);      bars[3]:SetPoint("BOTTOMLEFT", inset, inset);      bars[3]:SetWidth(thick)
    bars[4]:SetPoint("TOPRIGHT", -inset, -inset);    bars[4]:SetPoint("BOTTOMRIGHT", -inset, inset);    bars[4]:SetWidth(thick)
end

local function getHolder()
    if holder then return holder end
    if locked() then dirty = true; return nil end
    holder = CreateFrame("Frame", "QuestingGateItemHolder", UIParent)
    holder:SetSize(1, 1)
    -- Parked on UIParent. We never move, Show, or Hide this holder in
    -- combat. Child buttons are hidden only outside lockdown.
    holder:SetPoint("CENTER")
    if holder.SetFrameStrata then holder:SetFrameStrata("HIGH") end
    if holder.EnableMouse then holder:EnableMouse(false) end
    holder:SetAlpha(1)
    return holder
end

local function getButton(i)
    if buttons[i] then return buttons[i] end
    if locked() then dirty = true; return nil end
    local h = getHolder()
    if not h then return nil end
    local b = CreateFrame("Button", "QuestingGateItemButton" .. i, h, "SecureActionButtonTemplate")
    local size = QG:ItemButtonSize()
    b:SetSize(size, size)
    b:SetFrameLevel((h.GetFrameLevel and h:GetFrameLevel() or 1) + 10)
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("type", "item")
    local bg = QG.SafeCreateTexture(b, nil, "BACKGROUND")
    bg:SetAllPoints(); bg:SetColorTexture(0, 0, 0, 1)
    b.icon = QG.SafeCreateTexture(b, nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 4, -4)
    b.icon:SetPoint("BOTTOMRIGHT", -4, 4)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    -- bevelled gold border: dark outer line, gold band, bright inner line
    edge(b, "OVERLAY", 1, GOLD_DARK, 0, 1)
    edge(b, "OVERLAY", 2, GOLD, 1, 2)
    edge(b, "OVERLAY", 3, GOLD_HI, 3, 1)
    b.cooldown = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    b.cooldown:SetPoint("TOPLEFT", 4, -4)
    b.cooldown:SetPoint("BOTTOMRIGHT", -4, 4)
    b.count = QG.CreateFontString(b, "OVERLAY", "NumberFontNormalSmall")
    QG.SafeSetDrawLayer(b.count, "OVERLAY", 7)
    b.count:SetPoint("BOTTOMRIGHT", -3, 3)
    local hl = QG.SafeCreateTexture(b, nil, "HIGHLIGHT")
    hl:SetPoint("TOPLEFT", 4, -4); hl:SetPoint("BOTTOMRIGHT", -4, 4)
    hl:SetColorTexture(1, 1, 1, 0.18)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        local ok = not self.qgStale and self.logIndex and GameTooltip.SetQuestLogSpecialItem and pcall(GameTooltip.SetQuestLogSpecialItem, GameTooltip, self.logIndex)
        if not ok and self.link then GameTooltip:SetHyperlink(self.link) end
        if self.qgStale then
            GameTooltip:AddLine("Quest changed. This button still uses the original item until combat ends.", 1, 0.75, 0.25, true)
        end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:Hide()
    buttons[i] = b
    return b
end

-- Cheap visual refresh: cooldown swipe, count, range/usable tint. Safe in combat.
local function updateVisuals(b)
    -- The old log index may now belong to another quest. Keep the original
    -- item visible without borrowing that other quest's cooldown or range.
    if b.qgStale or not b.logIndex then return end
    if GetQuestLogSpecialItemCooldown then
        local start, duration, enable = GetQuestLogSpecialItemCooldown(b.logIndex)
        if start and duration and duration > 0 and enable ~= 0 then b.cooldown:SetCooldown(start, duration) else b.cooldown:Clear() end
    end
    local counted
    if b.link and C_Item and C_Item.GetItemCount then
        counted = C_Item.GetItemCount(b.link)
    end
    local count = (b.charges and b.charges > 0 and b.charges) or counted or 0
    QG.SafeSetText(b.count, count > 1 and count or "")
    local inRange = IsQuestLogSpecialItemInRange and IsQuestLogSpecialItemInRange(b.logIndex)
    local usable = not b.link or not (C_Item and C_Item.IsUsableItem) or C_Item.IsUsableItem(b.link)
    if inRange == 0 then b.icon:SetVertexColor(0.9, 0.25, 0.25)
    elseif not usable then b.icon:SetVertexColor(0.42, 0.52, 0.85)   -- dimmed with a sapphire cast, never grey
    else b.icon:SetVertexColor(1, 1, 1) end
end

-- list: { {questID, logIndex, top = y offset in the content frame}, ... } in display order.
-- Called only out of combat after PLAYER_ENTERING_WORLD (see locked()).
function QG:LayoutItemButtons(list)
    if locked() then dirty = true; return end
    local size = self:ItemButtonSize()
    local n = 0
    wipe(active)
    if self:Get("questItems") then
        for _, e in ipairs(list or {}) do
            local link, item, charges
            if GetQuestLogSpecialItemInfo and e.logIndex then
                link, item, charges = GetQuestLogSpecialItemInfo(e.logIndex)
            end
            if link then
                local b = getButton(n + 1)
                if not b then break end
                n = n + 1
                b.questID, b.logIndex, b.link, b.charges = e.questID, e.logIndex, link, charges
                b.qgStale = nil
                b:SetAttribute("item", link)
                b:SetSize(size, size)
                local icon = item
                if not icon and C_Item and C_Item.GetItemIconByID then
                    icon = C_Item.GetItemIconByID(link)
                end
                b.icon:SetTexture(icon or 134400)
                QG.SafeSetText(b.count, ""); b.cooldown:Clear(); b.icon:SetVertexColor(1, 1, 1)
                b:ClearAllPoints()
                -- Parent is the UIParent holder. Anchor to the tracker row
                -- so the button follows the row without being its child.
                if QG.trackerContent then
                    b:SetPoint("TOPRIGHT", QG.trackerItemAnchor or QG.trackerContent, "TOPRIGHT", 0, -e.top + 1)
                end
                b:SetAlpha(1)
                b:Show()
                updateVisuals(b)
                table.insert(active, b)
            end
        end
    end
    for i = n + 1, #buttons do
        local b = buttons[i]
        b:Hide(); b:SetAlpha(1)
        b.questID, b.logIndex, b.link, b.charges = nil, nil, nil, nil
        b:SetAttribute("item", nil)
        QG.SafeSetText(b.count, "")
    end
end

-- In combat the secure action cannot be replaced or removed by this code.
-- Keep its original icon visible and mark stale mappings until the safe rebuild.
-- Never Show / Hide / SetAttribute / SetPoint here.
function QG:CheckItemButtonsInCombat()
    for _, b in ipairs(active) do
        local idx = b.questID and QG.QuestLogIndex and QG.QuestLogIndex(b.questID)
        local link = idx and GetQuestLogSpecialItemInfo and GetQuestLogSpecialItemInfo(idx)
        if idx ~= b.logIndex or not link or link ~= b.link then
            b.qgStale = true
            dirty = true
            b:SetAlpha(1)
            b.icon:SetVertexColor(1, 0.65, 0.25)
            b.cooldown:Clear()
            QG.SafeSetText(b.count, "!")
        end
    end
end

-- An alpha-zero secure button can still receive clicks. During lockdown keep
-- the original actions visible even if the tracker fades. Outside lockdown
-- hide the actual buttons so their click areas disappear as well.
function QG:SetItemButtonsAlpha(a)
    local inLockdown = locked()
    if holder and holder.SetAlpha then holder:SetAlpha(1) end
    for _, b in ipairs(active) do
        b:SetAlpha(1)
        if not inLockdown then
            if a <= 0 then b:Hide() else b:Show() end
        end
    end
    if inLockdown then dirty = true end
end

local function markWorldReady()
    if InCombatLockdown and InCombatLockdown() then
        dirty = true
        return
    end
    worldReady = true
    if dirty then
        dirty = false
        if QG.RefreshTracker then QG:RefreshTracker() end
    end
end

-- Nothing secure is created at LOGIN or during the loading screen.
QG:RegisterEvent("PLAYER_ENTERING_WORLD", function()
    if C_Timer and C_Timer.After then
        C_Timer.After(0.5, markWorldReady)
    else
        markWorldReady()
    end
end)
QG:RegisterEvent("PLAYER_REGEN_ENABLED", function()
    if not worldReady then
        markWorldReady()
        return
    end
    if dirty then
        dirty = false
        if QG.RefreshTracker then QG:RefreshTracker() end
    end
end)

QG:On("LOGIN", function()
    -- Visual ticker only. Do not create a secure button here.
    if C_Timer and C_Timer.NewTicker then
        C_Timer.NewTicker(0.5, QG.GuardTicker("QuestItems.lua:233", function()
            for _, b in ipairs(active) do if b:IsVisible() then updateVisuals(b) end end
        end))
    end
end)
