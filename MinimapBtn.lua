-- Questing Gate - LITA medallion minimap button (1.6.0).
-- Orbits our minimap ring (or the game Minimap if the skin is off).
-- Left-click opens the quest log; right-click opens settings. Draggable.
-- The decorative 6-o'clock crest on the ring stays where it is; this button
-- defaults to 45 degrees from the top (upper-right) so they don't overlap.
local _, QG = ...

local DEG_DEFAULT = 45
local SIZE = 28
local PAD = 8

local btn, dragging

local function angle()
    return tonumber(QG:Get("minimapButtonAngle")) or DEG_DEFAULT
end

local function host()
    return Minimap
end

local function radius()
    local m = host()
    if not m then return 80 end
    local w = (m.GetWidth and m:GetWidth()) or 140
    return (w / 2) + PAD
end

local function place(dragAngle)
    if not btn or not host() then return end
    -- beta.33: with the gold ring on, the ring lays out every minimap
    -- button evenly (MM.Layout); our angle only sets our place in line.
    local MM = QG.MinimapSkin
    local ringActive = MM and MM.IsActive and MM.IsActive()
    if ringActive and not dragging and MM.QueueLayout then
        if MM.RaiseButton then MM.RaiseButton(btn) end
        MM.QueueLayout()
        return
    end
    if btn.GetScale and btn:GetScale() ~= 1 then btn:SetScale(1) end
    local a = dragAngle or angle()
    -- 0 degrees is top, clockwise (matches Blizzard minimap convention).
    local rad = math.rad(a)
    local r = radius() * ((host():GetEffectiveScale() or 1) / (btn:GetEffectiveScale() or 1))
    local x, y = r * math.sin(rad), r * math.cos(rad)
    btn:ClearAllPoints()
    btn:SetPoint("CENTER", host(), "CENTER", x, y)
    -- Keep the ring's button layer while dragging. Only restore the
    -- unskinned layer when the ring is off.
    if not ringActive then
        btn:SetFrameStrata("MEDIUM")
        btn:SetFrameLevel((host().GetFrameLevel and host():GetFrameLevel() or 0) + 8)
    end
end

local function angleFromCursor()
    local m = host()
    if not m then return angle() end
    local cx, cy = m:GetCenter()
    local sx, sy
    if GetCursorPosition and UIParent then
        local s = m:GetEffectiveScale() or 1
        sx, sy = GetCursorPosition()
        sx, sy = sx / s, sy / s
    end
    if not cx or not sx then return angle() end
    -- atan2(x, y) so 0 is top, clockwise
    local deg = math.deg(math.atan2(sx - cx, sy - cy))
    if deg < 0 then deg = deg + 360 end
    return deg
end

local function cancelDrag()
    if not dragging then return end
    dragging = false
    btn.qgMinimapDragging = nil
    btn:SetScript("OnUpdate", nil)
end

local function applyShown()
    if not btn then return end
    local m = host()
    if QG:Get("minimapButton") and m and (not m.IsVisible or m:IsVisible()) then
        btn:Show()
        place()
    else
        cancelDrag()
        btn:Hide()
    end
end

local function build()
    if btn then return btn end
    local m = host()
    if not m then return end
    -- 1.6.3: parent to UIParent, never Minimap. place() SetPoints
    -- relative to the minimap so we orbit it without being its child.
    btn = CreateFrame("Button", "QuestingGateMinimapButton", UIParent)
    btn:SetSize(SIZE, SIZE)
    btn:SetFrameStrata("MEDIUM")
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:RegisterForDrag("LeftButton")
    -- 1.7.5: Forever rejects SetHighlightTexture(nil); a new Button has no highlight anyway.
    -- beta.33: frameless medallion (no gold bezel ring around it)
    local crest = QG.SafeCreateTexture(btn, nil, "ARTWORK")
    crest:SetPoint("CENTER")
    crest:SetSize(SIZE - 4, SIZE - 4)
    crest:SetTexture(QG.MEDIA .. "crest")
    local GT = QG.COLORS.goldText or { 1.00, 0.82, 0.00 }
    local shine = QG.SafeCreateTexture(btn, nil, "OVERLAY")
    shine:SetAllPoints()
    -- Metallic gold sheen on hover, never a flat white (which read as grey).
    shine:SetColorTexture(GT[1], GT[2], GT[3], 0.22)
    if shine.SetBlendMode then shine:SetBlendMode("ADD") end
    shine:Hide()
    local crestSize = SIZE - 4
    btn:SetScript("OnEnter", function(self)
        shine:Show()
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        QG.SafeTooltipSetText(GameTooltip, QG.NAME, GT[1], GT[2], GT[3])
        QG.SafeAddLine(GameTooltip, "Left-click: quest log", 1, 1, 1)
        QG.SafeAddLine(GameTooltip, "Right-click: settings", 1, 1, 1)
        QG.SafeAddLine(GameTooltip, "Drag to move around the ring.", 1, 1, 1)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function()
        shine:Hide()
        if crest and crest.SetSize then crest:SetSize(crestSize, crestSize) end
        if GameTooltip then GameTooltip:Hide() end
    end)
    btn:SetScript("OnMouseDown", function()
        if crest and crest.SetSize then crest:SetSize(crestSize - 2, crestSize - 2) end
    end)
    btn:SetScript("OnMouseUp", function()
        if crest and crest.SetSize then crest:SetSize(crestSize, crestSize) end
    end)
    btn:SetScript("OnClick", function(_, button)
        if dragging then return end
        if button == "RightButton" then
            if QG.ToggleWindow then QG:ToggleWindow() end
        else
            if QG.ToggleQuestLog then QG:ToggleQuestLog()
            elseif ToggleQuestLog then ToggleQuestLog() end
        end
    end)
    btn:SetScript("OnDragStart", function()
        dragging = true
        btn.qgMinimapDragging = true
        btn:SetScript("OnUpdate", QG.GuardOnUpdate("MinimapBtn.lua:136", function()
            place(angleFromCursor())
        end))
    end)
    btn:SetScript("OnDragStop", function()
        if not dragging then return end
        btn:SetScript("OnUpdate", nil)
        local a = angleFromCursor()
        dragging = false
        btn.qgMinimapDragging = nil
        QG:Set("minimapButtonAngle", a)
    end)
    -- Keep us above the ring if the minimap is resized.
    if m.HookScript then
        pcall(m.HookScript, m, "OnSizeChanged", function() if QG:Get("minimapButton") then place() end end)
        pcall(m.HookScript, m, "OnShow", function() applyShown() end)
        pcall(m.HookScript, m, "OnHide", function()
            cancelDrag()
            btn:Hide()
        end)
    end
    return btn
end

function QG:ApplyMinimapButton()
    if not Minimap then return end
    build()
    applyShown()
end

QG:On("READY", function() QG:ApplyMinimapButton() end)
QG:On("SETTING_CHANGED", function(key)
    if key == "*" or key == "minimapButton" or key == "minimapButtonAngle" or key == "minimapSkin" then
        QG:ApplyMinimapButton()
    end
end)

-- If the minimap appears after READY (some skins delay it).
QG:RegisterEvent("PLAYER_ENTERING_WORLD", function()
    QG:ApplyMinimapButton()
end)
