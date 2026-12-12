-- Questing Gate - Quest status icons on NPC gossip and quest-greeting windows (1.5.0).
-- Own LITA ! / ? marks next to the game's quest titles. We never replace the gossip frame.
local _, QG = ...

local icons = {}

local function acquire(parent, i)
    icons[parent] = icons[parent] or {}
    local t = icons[parent][i]
    if not t then
        t = QG.SafeCreateTexture(parent, nil, "OVERLAY")
        t:SetSize(14, 14)
        icons[parent][i] = t
    end
    t:Show()
    return t
end

local function mark(tex, kind)
    tex:SetTexture(QG.MEDIA .. "qpins")
    if kind == "available" then tex:SetTexCoord(0.25, 0.50, 0, 1)
    else tex:SetTexCoord(0, 0.25, 0, 1) end
    if kind == "active" then tex:SetVertexColor(0.64, 0.66, 0.72)
    else tex:SetVertexColor(1, 1, 1) end
end

-- Modern gossip (C_GossipInfo + scroll box or titled buttons).
local function decorateGossip()
    if InCombatLockdown and InCombatLockdown() then return end
    if not QG:Get("gossipQuestIcons") then return end
    local frame = _G.GossipFrame
    if not frame or (frame.IsShown and not frame:IsShown()) then return end
    -- Greeting panel buttons, several client shapes.
    local candidates = {}
    local function walk(f, depth)
        if not f or depth > 8 then return end
        local isBtn = false
            if f.GetObjectType then local ok, ty = pcall(f.GetObjectType, f); isBtn = ok and ty == "Button" end
            if not isBtn and f.IsObjectType then local ok, r = pcall(f.IsObjectType, f, "Button"); isBtn = ok and r end
            if isBtn and f:IsShown() then
            candidates[#candidates + 1] = f
        end
        if f.GetChildren then
            local kids = { f:GetChildren() }
            for _, c in ipairs(kids) do walk(c, depth + 1) end
        end
    end
    local gp = frame.GreetingPanel or frame
    walk(gp, 0)
    -- Legacy numbered buttons.
    for i = 1, 32 do
        local b = _G["GossipTitleButton" .. i] or _G["GossipGreetingScrollChildFrame"] and nil
        if b and b:IsShown() then candidates[#candidates + 1] = b end
    end
    -- Match available / active quests by button text.
    local avail, active = {}, {}
    if C_GossipInfo then
        if C_GossipInfo.GetAvailableQuests then
            for _, q in ipairs(C_GossipInfo.GetAvailableQuests() or {}) do
                local k = QG.SafeLower and QG.SafeLower(q.title or q.Name) or nil
                if k and k ~= "" then avail[k] = "available" end
            end
        end
        if C_GossipInfo.GetActiveQuests then
            for _, q in ipairs(C_GossipInfo.GetActiveQuests() or {}) do
                local kind = (q.isComplete or q.complete) and "turnin" or "active"
                local k = QG.SafeLower and QG.SafeLower(q.title or q.Name) or nil
                if k and k ~= "" then active[k] = kind end
            end
        end
    end
    if GetNumAvailableQuests then
        for i = 1, GetNumAvailableQuests() do
            local title = GetAvailableTitle and GetAvailableTitle(i)
            local k = title and (QG.SafeLower and QG.SafeLower(title))
            if k and k ~= "" then avail[k] = "available" end
        end
    end
    if GetNumActiveQuests then
        for i = 1, GetNumActiveQuests() do
            local title, complete = GetActiveTitle and GetActiveTitle(i)
            local k = title and (QG.SafeLower and QG.SafeLower(title))
            if k and k ~= "" then active[k] = complete and "turnin" or "active" end
        end
    end
    -- If we couldn't read any titles, leave the frame alone.
    if not next(avail) and not next(active) then return end
    local seen = {}
    for _, b in ipairs(candidates) do
        if not seen[b] then
            seen[b] = true
            local text = (QG.SafeGetText and QG.SafeGetText(b))
                or (b.GetFontString and b:GetFontString() and QG.SafeGetText and QG.SafeGetText(b:GetFontString()))
                or ""
            if QG.IsSecret and QG.IsSecret(text) then text = "" end
            -- strip colour codes and leading "- "
            if type(text) == "string" and text ~= "" then
                text = tostring(text):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("^%s*%-?%s*", "")
            else
                text = ""
            end
            local key = (QG.SafeLower and QG.SafeLower(text)) or ""
            local kind = avail[key] or active[key]
            if kind then
                local t = acquire(b, 1)
                mark(t, kind)
                t:ClearAllPoints()
                t:SetPoint("RIGHT", b, "LEFT", -2, 0)
            end
        end
    end
end

local function decorateGreeting()
    if InCombatLockdown and InCombatLockdown() then return end
    if not QG:Get("gossipQuestIcons") then return end
    local panel = _G.QuestFrameGreetingPanel
    if not panel or (panel.IsShown and not panel:IsShown()) then return end
    for i = 1, 32 do
        local b = _G["QuestTitleButton" .. i]
        if b and b:IsShown() then
            local isActive = (b.isActive == 1 or b.isActive == true)
            -- An active quest is only ready if the game confirms it.
            local kind = isActive and "active" or "available"
            if isActive and GetNumActiveQuests then
                local title = (QG.SafeGetText and QG.SafeGetText(b)) or ""
                title = title:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
                for j = 1, GetNumActiveQuests() do
                    local t, complete = GetActiveTitle(j)
                    if t and title:find(t, 1, true) then
                        kind = complete and "turnin" or "active"
                    end
                end
            end
            local t = acquire(b, 1)
            mark(t, kind)
            t:ClearAllPoints()
            t:SetPoint("RIGHT", b, "LEFT", -2, 0)
        elseif b then
            if icons[b] then for _, t in ipairs(icons[b]) do t:Hide() end end
        end
    end
end

local function refresh()
    if InCombatLockdown and InCombatLockdown() then return end
    -- Gossip buttons are reused for other NPCs and ordinary dialogue.
    -- Clear our old marks before matching the current titles.
    for _, list in pairs(icons) do for _, t in ipairs(list) do t:Hide() end end
    if not QG:Get("gossipQuestIcons") then
        for _, list in pairs(icons) do for _, t in ipairs(list) do t:Hide() end end
        return
    end
    decorateGossip()
    decorateGreeting()
end

QG:RegisterEvent("GOSSIP_SHOW", function()
    if C_Timer and C_Timer.After then C_Timer.After(0, refresh) else refresh() end
end)
QG:RegisterEvent("QUEST_GREETING", function()
    if C_Timer and C_Timer.After then C_Timer.After(0, refresh) else refresh() end
end)
QG:RegisterEvent("GOSSIP_CLOSED", function()
    for _, list in pairs(icons) do for _, t in ipairs(list) do t:Hide() end end
end)
QG:On("SETTING_CHANGED", function(key)
    if key == "*" or key == "gossipQuestIcons" then refresh() end
end)

QG.GossipIcons = { Refresh = refresh }
