-- Questing Gate - Highlight on world objects, units and items needed for
-- an active quest. Forever has no supported API to attach a 3-D sparkle
-- to a world object, so we do three things the client does allow:
--   1. A gold tooltip line ("Needed for: …") when you mouse over a
--      matching object, item or unit (in addition to our usual tooltip).
--   2. A gentle gold glow on the unit's nameplate (units only). The old
--      glow that followed the cursor over objects was removed in beta.33.
--   3. The same gentle glow around our existing nameplate quest icons.
-- We never copy Questie art or hook Questie's object frames, and we
-- never restyle someone else's nameplates — only our own child glow.
local _, QG = ...

QG.Sparkle = QG.Sparkle or {}
local S = QG.Sparkle

local GOLD = (QG.COLORS and QG.COLORS.gold) or { 0.90, 0.75, 0.32 }
local glow, glowTex
local shownUntil = 0
local pulseAcc = 0

local function ensure()
    if glow then return glow end
    glow = CreateFrame("Frame", "QuestingGateSparkle", UIParent)
    glow:SetSize(48, 48)
    glow:SetFrameStrata("TOOLTIP")
    glow:EnableMouse(false)
    glowTex = QG.SafeCreateTexture(glow, nil, "OVERLAY")
    if QG.MEDIA then
        glowTex:SetTexture(QG.MEDIA .. "glow_round")
    end
    if glowTex.SetBlendMode then glowTex:SetBlendMode("ADD") end
    glowTex:SetAllPoints()
    glowTex:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.85)
    glow:Hide()
    glow:SetScript("OnUpdate", QG.GuardOnUpdate("Sparkle.lua:35", function(self, el)
        pulseAcc = pulseAcc + (el or 0)
        local a = 0.45 + 0.40 * math.sin(pulseAcc * 4)
        if glowTex and glowTex.SetAlpha then glowTex:SetAlpha(a) end
        local ttUp = GameTooltip and GameTooltip.IsShown and GameTooltip:IsShown()
        if not ttUp then
            local now = (GetTime and GetTime()) or 0
            if shownUntil <= 0 or now > shownUntil then
                self:Hide()
            end
        end
    end))
    return glow
end

function S.IsNeeded(lines)
    if type(lines) ~= "table" then return false end
    for _, L in ipairs(lines) do
        if L and L.role == "objective" and not L.finished then return true, L end
        if L and L.role == "drop" and not L.finished then return true, L end
    end
    return false
end

function S.Hide()
    if glow then glow:Hide() end
    shownUntil = 0
end

-- 2.0.0-beta.33: removed. This drew a pulsing orange-gold ring that
-- followed the mouse around the 3D world (and lingered 6 seconds) after
-- hovering a quest object. Nobody asked for it. Hovering a needed object
-- now only adds the tooltip line; nothing follows the cursor.
function S.ShowAtCursor()
    S.Hide()
    return nil
end

function S.ShowOnFrame(region, line)
    if not QG:Get("questObjectSparkle") then return end
    if not region then return nil end
    local f = ensure()
    f:SetSize(48, 48)
    -- Read the region's screen rect (safe in combat) and anchor only
    -- to UIParent. SetPoint relative to a nameplate errors or taints
    -- when the plate is protected.
    local l, b, w, h
    if region.GetRect then
        local ok, a, bb, c, d = pcall(region.GetRect, region)
        if ok then l, b, w, h = a, bb, c, d end
    end
    if not l and region.GetLeft then
        local ok, a = pcall(region.GetLeft, region)
        local ok2, bb = pcall(region.GetBottom, region)
        local ok3, c = pcall(region.GetWidth, region)
        local ok4, d = pcall(region.GetHeight, region)
        if ok and ok2 then l, b, w, h = a, bb, (ok3 and c) or 0, (ok4 and d) or 0 end
    end
    if not l then return nil end
    f._followCursor = false
    f:ClearAllPoints()
    if f.SetParent and UIParent then f:SetParent(UIParent) end
    f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", l + (w or 0) / 2, b + (h or 0) / 2)
    f:Show()
    shownUntil = ((GetTime and GetTime()) or 0) + 6
    return f
end

function S.OnAnnotate(tooltip, lines, kind)
    if not QG:Get("questObjectSparkle") then
        -- Don't hide a nameplate glow from here; only the mouseover glow.
        return false
    end
    local needed, line = S.IsNeeded(lines)
    if not needed then
        return false
    end
    -- Extra tooltip line, only if the usual map-tooltip text is off
    -- (when it is on, Annotate already listed the quest). When it is
    -- on we still sparkle, and add a short "Needed for" only if the
    -- existing lines did not already say so.
    if tooltip and line then
        -- If mapTooltips painted the quest name, skip a duplicate heading.
        if not QG:Get("mapTooltips") then
            QG.SafeAddLine(tooltip, "Needed for: " .. QG.AsText(line.name or "a quest"), GOLD[1], GOLD[2], GOLD[3])
            if line.text then
                QG.SafeAddLine(tooltip, "    " .. QG.AsText(line.text), 1, 1, 1)
            end
            if tooltip.Show then tooltip:Show() end
        end
    end
    -- Units: try the mouseover nameplate; objects/items: the cursor.
    if kind == "unit" and C_NamePlate and C_NamePlate.GetNamePlateForUnit and UnitExists and QG.SV(UnitExists("mouseover")) then
        local ok, plate = pcall(C_NamePlate and C_NamePlate.GetNamePlateForUnit, "mouseover")
        local region = ok and plate and (plate.UnitFrame or plate)
        if region then
            S.ShowOnFrame(region, line)
            return true
        end
    end
    -- objects and items: tooltip line only (no cursor ring)
    return true
end

-- Nameplate-icon glow: a child of OUR icon frame, toggled from Nameplates.lua.
function S.AttachNameplateGlow(parent)
    if not parent then return nil end
    if parent.qgSparkle then return parent.qgSparkle end
    local t = QG.SafeCreateTexture(parent, nil, "BACKGROUND")
    if QG.MEDIA then t:SetTexture(QG.MEDIA .. "glow_round") end
    if t.SetBlendMode then t:SetBlendMode("ADD") end
    t:SetPoint("CENTER")
    t:SetSize((parent.GetWidth and parent:GetWidth() or 18) * 2.1,
              (parent.GetHeight and parent:GetHeight() or 18) * 2.1)
    t:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.7)
    t:Hide()
    parent.qgSparkle = t
    return t
end

function S.SetNameplateGlow(parent, on)
    if not parent then return end
    local t = S.AttachNameplateGlow(parent)
    if on and QG:Get("questObjectSparkle") then t:Show() else t:Hide() end
end

QG:On("SETTING_CHANGED", function(key)
    if key == "questObjectSparkle" or key == "*" then
        if not QG:Get("questObjectSparkle") then S.Hide() end
    end
end)
