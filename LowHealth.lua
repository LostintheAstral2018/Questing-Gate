-- Questing Gate - Low-health warning (2.0.4, Week 17).
-- When your health drops to the warning level (25% by default), a deep
-- ruby glow pulses at the edges of the screen and an alert sound plays
-- once. It re-arms after you heal back up. Easy to turn off (Settings >
-- Bags, stock and health, or "/qg lowhp off"). It is a picture on top of
-- the screen only: it never touches your unit frames, never takes clicks,
-- and it works in combat because it changes nothing the game protects.
-- Copyright (c) 2026 Lost in the Astral LLC. All rights reserved. See LICENSE.txt.
local _, QG = ...

local LH = {}
QG.LowHealth = LH

LH.REARM = 10          -- re-arm once health is this many points above the level
LH.SOUND_GAP = 8       -- seconds between alert sounds
LH.PULSE = 1.1         -- seconds per pulse
LH.EDGE = 110          -- glow depth at the screen edges
LH.RUBY = { 0.467, 0.047, 0.106 }    -- QG.COLORS.ruby (deep jewel tone)
LH.GLOW = { 0.86, 0.08, 0.16 }       -- the lit edge of the ruby glow
LH.triggers, LH.sounds = 0, 0

local function plain(v)
    if v == nil or (QG.IsSecret and QG.IsSecret(v)) then return nil end
    return v
end
local function plainNum(v) return tonumber(plain(v)) end
local function now() return (GetTime and plainNum(GetTime())) or 0 end

function LH.On() return QG:Get("lowHealthWarn") and true or false end
function LH.Level()
    local v = tonumber(QG:Get("lowHealthAt")) or 25
    return math.max(5, math.min(60, math.floor(v + 0.5)))
end

-- Player health in percent, or nil when the client hides it (secret values).
function LH.Percent()
    local cur = UnitHealth and plainNum(QG.SV(UnitHealth("player")))
    local max = UnitHealthMax and plainNum(QG.SV(UnitHealthMax("player")))
    if cur and max and max > 0 then return cur * 100 / max end
    local pctFn = rawget(_G, "UnitHealthPercent")
    if pctFn then
        local ok, v = pcall(pctFn, "player")
        v = ok and plainNum(v)
        if v then return (v <= 1) and v * 100 or v end
    end
    return nil
end

------------------------------------------------------------------------
-- The glow: four ruby gradients on a click-through overlay frame
------------------------------------------------------------------------
local glow
local function getGlow()
    if glow then return glow end
    local f = CreateFrame("Frame", "QuestingGateLowHealthGlow", UIParent)
    f:SetAllPoints(UIParent)
    if f.SetFrameStrata then f:SetFrameStrata("BACKGROUND") end
    f:EnableMouse(false)
    if f.SetIgnoreParentAlpha then pcall(f.SetIgnoreParentAlpha, f, true) end
    local function edge(p1, p2, horiz, flip)
        local t = QG.SafeCreateTexture(f, nil, "ARTWORK")
        t:SetPoint(p1); t:SetPoint(p2)
        if horiz then t:SetHeight(LH.EDGE) else t:SetWidth(LH.EDGE) end
        t:SetColorTexture(1, 1, 1, 1)
        local inner = CreateColor and CreateColor(LH.RUBY[1], LH.RUBY[2], LH.RUBY[3], 0)
        local outer = CreateColor and CreateColor(LH.GLOW[1], LH.GLOW[2], LH.GLOW[3], 0.85)
        local ok = inner and outer and t.SetGradient and pcall(t.SetGradient, t, horiz and "VERTICAL" or "HORIZONTAL",
            flip and inner or outer, flip and outer or inner)
        if not ok then t:SetColorTexture(LH.RUBY[1], LH.RUBY[2], LH.RUBY[3], 0.35) end
        return t
    end
    -- VERTICAL gradients run bottom -> top; HORIZONTAL run left -> right
    f.top = edge("TOPLEFT", "TOPRIGHT", true, true)
    f.bottom = edge("BOTTOMLEFT", "BOTTOMRIGHT", true, false)
    f.left = edge("TOPLEFT", "BOTTOMLEFT", false, false)
    f.right = edge("TOPRIGHT", "BOTTOMRIGHT", false, true)
    f.t0 = 0
    f:SetScript("OnUpdate", QG.GuardOnUpdate("LowHealth.lua:78", function(self)
        local p = ((now() - (self.t0 or 0)) % LH.PULSE) / LH.PULSE
        self:SetAlpha(0.35 + 0.65 * (0.5 + 0.5 * math.cos(p * 2 * math.pi)))
    end))
    f:Hide()
    glow = f
    return f
end
LH._getGlow = getGlow

local armed, lastSound = true, -1e9

function LH.Start()
    LH.triggers = LH.triggers + 1
    if QG:Get("lowHealthFlash") then
        local g = getGlow()
        g.t0 = now()
        g:Show()
    end
    if QG:Get("lowHealthSound") and now() - lastSound >= LH.SOUND_GAP then
        lastSound = now()
        LH.sounds = LH.sounds + 1
        local kit = rawget(_G, "SOUNDKIT")
        local id = (kit and kit.RAID_WARNING) or 8959
        if PlaySound then pcall(PlaySound, id, "Master") end
    end
end

function LH.Stop() if glow then glow:Hide() end end

-- One health reading. Returns "warn", "low", "clear" or nil.
function LH.Check()
    if not LH.On() then LH.Stop(); armed = true; return nil end
    local dead = UnitIsDeadOrGhost and plain(QG.SV(UnitIsDeadOrGhost("player")))
    if dead then LH.Stop(); armed = true; return "clear" end
    local pct = LH.Percent()
    if not pct then return nil end
    local lvl = LH.Level()
    if pct <= lvl then
        if armed then armed = false; LH.Start(); return "warn" end
        return "low"
    end
    if glow and glow:IsShown() and pct > lvl then LH.Stop() end
    if pct >= lvl + LH.REARM then armed = true end
    return "clear"
end

-- "/qg lowhp [on|off|<percent>]"
function LH.Slash(arg)
    arg = (arg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if arg == "on" or arg == "off" then
        QG:Set("lowHealthWarn", arg == "on")
    elseif tonumber(arg) then
        QG:Set("lowHealthAt", math.max(5, math.min(60, math.floor(tonumber(arg) + 0.5))))
        QG:Set("lowHealthWarn", true)
    end
    QG:Print("low-health warning: " .. (LH.On() and ("on, at " .. LH.Level() .. "% health") or "off")
        .. " (flash " .. (QG:Get("lowHealthFlash") and "on" or "off") .. ", sound " .. (QG:Get("lowHealthSound") and "on" or "off") .. ").")
end

function LH._reset() armed, lastSound = true, -1e9; LH.triggers, LH.sounds = 0, 0; LH.Stop() end

------------------------------------------------------------------------
-- Events
------------------------------------------------------------------------
local function onUnit(unit)
    if unit ~= nil and plain(unit) ~= "player" then return end
    LH.Check()
end
QG:RegisterEvent("UNIT_HEALTH", onUnit)
QG:RegisterEvent("UNIT_HEALTH_FREQUENT", onUnit)   -- older clients (skipped where the event does not exist)
QG:RegisterEvent("UNIT_MAXHEALTH", onUnit)
QG:RegisterEvent("PLAYER_DEAD", function() LH.Stop(); armed = true end)
QG:RegisterEvent("PLAYER_ENTERING_WORLD", function() LH.Check() end)
QG:On("SETTING_CHANGED", function(key)
    if key == "lowHealthWarn" or key == "lowHealthFlash" or key == "lowHealthAt" or key == "*" then
        if not (LH.On() and QG:Get("lowHealthFlash")) then LH.Stop() end
        armed = true
        LH.Check()
    end
end)
