-- Questing Gate - Gentle unspent-talent reminder at login and on level-up.
-- Chat line plus a short toast. Never opens the talent frame (taint-safe).
-- Setting: talentReminder.
local _, QG = ...

QG.TalentReminder = QG.TalentReminder or {}
local T = QG.TalentReminder

local GOLD = (QG.COLORS and QG.COLORS.gold) or { 0.90, 0.75, 0.32 }
local lastRemindAt, lastRemindLevel
local toast, toastFS

function T.Unspent()
    local n
    if GetUnspentTalentPoints then
        local ok, v = pcall(GetUnspentTalentPoints)
        if ok then n = tonumber(v) end
    end
    if not n and GetNumUnspentTalents then
        local ok, v = pcall(GetNumUnspentTalents)
        if ok then n = tonumber(v) end
    end
    if not n and GetNumTalentPoints then
        local ok, v = pcall(GetNumTalentPoints)
        if ok then n = tonumber(v) end
    end
    if not n and UnitCharacterPoints then
        local ok, v = pcall(UnitCharacterPoints, "player")
        if ok then n = tonumber(v) end
    end
    return n or 0
end

function T.TalentsAvailable()
    local level = (UnitLevel and QG.SV(UnitLevel("player"))) or 0
    -- Classic talents open at 10; later expansions may be earlier.
    if GetNumTalentTabs then
        local ok, tabs = pcall(GetNumTalentTabs)
        if ok and tonumber(tabs) and tonumber(tabs) > 0 and level >= 10 then return true end
        if ok and tonumber(tabs) == 0 then return false end
    end
    return level >= 10
end

local function ensureToast()
    if toast then return toast end
    toast = CreateFrame("Frame", "QuestingGateTalentToast", UIParent)
    toast:SetSize(320, 48)
    toast:SetPoint("TOP", UIParent, "TOP", 0, -140)
    toast:SetFrameStrata("HIGH")
    toast:EnableMouse(true)
    toast:SetScript("OnMouseUp", function(self) self:Hide() end)
    local bg = QG.SafeCreateTexture(toast, nil, "BACKGROUND")
    if QG.MEDIA then bg:SetTexture(QG.MEDIA .. "plaque")
    else bg:SetColorTexture(0, 0, 0, 0.8) end
    bg:SetAllPoints()
    toastFS = (QG.CreateFontString and QG.CreateFontString(toast, "OVERLAY", "GameFontNormal"))
        or toast:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    if toastFS and toastFS.SetFontObject then pcall(toastFS.SetFontObject, toastFS, "GameFontNormal") end
    toastFS:SetPoint("CENTER", 0, 0)
    toastFS:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    if toastFS.SetWidth then toastFS:SetWidth(300) end
    if toastFS.SetWordWrap then toastFS:SetWordWrap(true) end
    toast:Hide()
    return toast
end

function T.HideToast()
    if toast then toast:Hide() end
end

function T.MaybeRemind(reason)
    if not QG:Get("talentReminder") then return false end
    if not T.TalentsAvailable() then return false end
    local n = T.Unspent()
    if n <= 0 then return false end
    local now = (GetTime and GetTime()) or 0
    local level = (UnitLevel and QG.SV(UnitLevel("player"))) or 0
    -- Once per login for "login"; always for level-up. Throttle: 10 min
    -- unless the level changed.
    if reason ~= "level" and lastRemindAt and (now - lastRemindAt) < 600 and lastRemindLevel == level then
        return false
    end
    lastRemindAt, lastRemindLevel = now, level
    local pts = (n == 1) and "1 unspent talent point" or (tostring(n) .. " unspent talent points")
    local msg = "you have " .. pts .. ". Open your talents (N) when you are ready."
    -- 2.0.2: talent advisor adds a guide-only suggestion (never spends).
    local adv = QG.TalentAdvisor and QG.TalentAdvisor.SuggestText and QG.TalentAdvisor.SuggestText(n)
    if adv then msg = msg .. " " .. adv end
    if QG.Print then QG:Print(msg) end
    ensureToast()
    if QG.SafeSetText then QG.SafeSetText(toastFS, "You have " .. pts .. ".")
    elseif toastFS then toastFS:SetText("You have " .. pts .. ".") end
    toast:Show()
    if QG.SafeAfter then
        QG.SafeAfter(8, function() if toast then toast:Hide() end end)
    end
    return true, n
end

QG:RegisterEvent("PLAYER_ENTERING_WORLD", function()
    if QG.SafeAfter then
        QG.SafeAfter(3, function() T.MaybeRemind("login") end)
    else
        T.MaybeRemind("login")
    end
end)

QG:RegisterEvent("PLAYER_LEVEL_UP", function()
    -- Points are granted after the event; a short delay lets the API catch up.
    if QG.SafeAfter then
        QG.SafeAfter(0.75, function() T.MaybeRemind("level") end)
    else
        T.MaybeRemind("level")
    end
end)

QG:On("SETTING_CHANGED", function(key)
    if (key == "talentReminder" or key == "*") and not QG:Get("talentReminder") then
        T.HideToast()
    end
end)
