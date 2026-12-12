-- Questing Gate - Performance controls (2.0.0).
-- One simple preset (Light / Balanced / Full) plus a few switches:
--   * minimap marks follow you while you move,
--   * map mark density (fewer / normal / more),
--   * build the quest database in the background after login,
--   * share quest progress with your party.
-- Balanced is the default and matches how 2.0.0-beta.37 behaved.
-- "/qg perf" prints a short plain-words readout.
-- Copyright (c) 2026 Lost in the Astral LLC. All rights reserved. See LICENSE.txt.
local _, QG = ...

local PF = {}
QG.Perf = PF

PF.ORDER = { "light", "balanced", "full" }
PF.LABEL = { light = "Light", balanced = "Balanced", full = "Full", custom = "Custom" }
PF.HELP = {
    light = "Fewer map marks. The minimap updates when you stop moving. Quest progress sharing is off. Quest information loads more slowly.",
    balanced = "Normal map marks. The minimap updates while you move. Quest sharing is on, and quest information loads after sign-in.",
    full = "More map marks, faster minimap updates, and faster loading of quest information. Quest sharing is on.",
    custom = "Uses the options you chose yourself.",
}
-- The switches each preset sets.
PF.PRESETS = {
    light    = { perfMinimapMoving = false, perfMarkDensity = "low",    perfBackgroundDB = true, perfPartySync = false },
    balanced = { perfMinimapMoving = true,  perfMarkDensity = "normal", perfBackgroundDB = true, perfPartySync = true },
    full     = { perfMinimapMoving = true,  perfMarkDensity = "high",   perfBackgroundDB = true, perfPartySync = true },
}
PF.KEYS = { "perfMinimapMoving", "perfMarkDensity", "perfBackgroundDB", "perfPartySync" }
PF.DENSITY_ORDER = { "low", "normal", "high" }
PF.DENSITY_LABEL = { low = "Fewer", normal = "Normal", high = "More" }

-- Pace numbers that come with the preset (not separate switches).
local PACE = {
    light    = { minimap = 1.0,  batch = 30 },
    balanced = { minimap = 0.5,  batch = 80 },
    full     = { minimap = 0.25, batch = 200 },
    custom   = { minimap = 0.5,  batch = 80 },
}

local function plain(v)
    if v == nil or (QG.IsSecret and QG.IsSecret(v)) then return nil end
    return v
end

function PF.Preset()
    local p = QG:Get("perfPreset")
    if PF.LABEL[p] then return p end
    return "balanced"
end

-- Which preset the current switches match ("custom" if none).
function PF.Match()
    for _, name in ipairs(PF.ORDER) do
        local ok = true
        for k, v in pairs(PF.PRESETS[name]) do
            if QG:Get(k) ~= v then ok = false; break end
        end
        if ok then return name end
    end
    return "custom"
end

local applying = false
function PF.SetPreset(name)
    local set = PF.PRESETS[name]
    if not set then return false end
    applying = true
    for _, k in ipairs(PF.KEYS) do QG:Set(k, set[k]) end
    QG:Set("perfPreset", name)
    applying = false
    PF.Apply()
    return true
end

function PF.CyclePreset()
    local cur = PF.Preset()
    local idx = 0
    for i, n in ipairs(PF.ORDER) do if n == cur then idx = i end end
    return PF.SetPreset(PF.ORDER[(idx % #PF.ORDER) + 1])
end

function PF.Density()
    local d = QG:Get("perfMarkDensity")
    if PF.DENSITY_LABEL[d] then return d end
    return "normal"
end
function PF.CycleDensity()
    local cur = PF.Density()
    local idx = 0
    for i, n in ipairs(PF.DENSITY_ORDER) do if n == cur then idx = i end end
    QG:Set("perfMarkDensity", PF.DENSITY_ORDER[(idx % #PF.DENSITY_ORDER) + 1])
end

-- Map marks: the cap and objective areas per quest for the density.
-- "normal" is exactly the Map Marks sliders (unchanged behaviour).
function PF.IconCap()
    local cap = tonumber(QG:Get("mapIconCap")) or 0
    local d = PF.Density()
    if d == "low" then
        if cap <= 0 or cap > 40 then cap = 40 end
    elseif d == "high" then
        cap = 0
    end
    return cap
end
function PF.ObjectivePerQuest()
    local n = tonumber(QG:Get("mapObjectivePerQuest")) or (QG.OBJECTIVE_PER_QUEST or 4)
    local d = PF.Density()
    if d == "low" then return math.min(n, 2) end
    if d == "high" then return math.max(n, 6) end
    return n
end

function PF.MinimapInterval() return (PACE[PF.Preset()] or PACE.balanced).minimap end
function PF.Batch() return (PACE[PF.Preset()] or PACE.balanced).batch end
function PF.PartySync() return QG:Get("perfPartySync") ~= false end
function PF.BackgroundDB() return QG:Get("perfBackgroundDB") ~= false end

function PF.PlayerMoving()
    if GetUnitSpeed then
        local ok, s = QG.SV(pcall(GetUnitSpeed, "player"))
        s = ok and tonumber(plain(s))
        if s then return s > 0 end
    end
    if IsPlayerMoving then
        local ok, m = pcall(IsPlayerMoving)
        return ok and plain(m) and true or false
    end
    return false
end

-- Minimap tick: skip while moving when that switch is off.
PF.mmSkipMoving = 0
function PF.MinimapTickAllowed()
    if QG:Get("perfMinimapMoving") == false and PF.PlayerMoving() then
        PF.mmSkipMoving = PF.mmSkipMoving + 1
        return false
    end
    return true
end

-- The quest database waits until it is needed when background work is off.
function PF.EnsureIndexed()
    local D = QG.Data
    if D and D.deferred and not D.indexed and D.Rebuild then
        D.deferred = false
        D.Rebuild()
        return true
    end
    return false
end

-- Re-arm the minimap ticker at the preset's pace.
function PF.Apply()
    if QG.MapIcons and QG.MapIcons.RestartMinimapTicker then QG.MapIcons.RestartMinimapTicker() end
    QG:Fire("DATA_PINS_DIRTY")
end

------------------------------------------------------------------------
-- /qg perf in plain words
------------------------------------------------------------------------
local function n(v) return tostring(math.floor((tonumber(v) or 0) + 0.5)) end
local function times(v) local s = n(v); return s .. (s == "1" and " time" or " times") end
local function per(sec) if sec >= 1 then return "once every " .. (sec == 1 and "second" or (sec .. " seconds")) end; return math.floor(1 / sec + 0.5) .. " times a second" end

function PF.Readout()
    local p = QG._perf or {}
    local lines = {}
    local preset = PF.Match()
    lines[#lines + 1] = "Performance: " .. PF.LABEL[preset] .. (preset == "balanced" and " (the default)." or ".")
    if not QG:Get("mapMinimapIcons") then
        lines[#lines + 1] = "- Minimap marks are off."
    elseif QG:Get("perfMinimapMoving") == false then
        lines[#lines + 1] = "- Minimap marks update when you stop moving (" .. per(PF.MinimapInterval()) .. " while still)."
    else
        lines[#lines + 1] = "- Minimap marks follow you as you move (" .. per(PF.MinimapInterval()) .. ")."
    end
    local d = PF.Density()
    local cap = PF.IconCap()
    lines[#lines + 1] = "- Map marks: " .. PF.DENSITY_LABEL[d]:lower() .. " (" .. (cap > 0 and ("up to " .. cap .. " per map") or "no limit")
        .. ", " .. PF.ObjectivePerQuest() .. " objective areas per quest)."
    local D = QG.Data
    local ready = D and D.indexed
    local db
    if D and D.deferred and not ready then db = "waiting until you open the Quest Log or a map"
    elseif ready then db = "ready"
    else db = "being built" end
    lines[#lines + 1] = "- Quest database: " .. (PF.BackgroundDB() and "built in the background after login" or "built when first needed")
        .. " (" .. db .. ")."
    lines[#lines + 1] = "- Party sharing: " .. (PF.PartySync() and "on (only in a party, at most once every few seconds)." or "off (party members still show as \"on this quest\").")
    lines[#lines + 1] = "- This session: quest log drawn " .. times(p.log) .. " (" .. n(p.logSkip) .. " skipped, nothing changed); minimap marks rebuilt "
        .. times(p.mm) .. ", moved " .. times(p.mmPos) .. "; tracker drawn " .. times(p.tracker) .. "."
    local rs = (QG.Compat and QG.Compat.RareScannerStatus and QG.Compat.RareScannerStatus()) or {}
    if rs.present then
        lines[#lines + 1] = "- RareScanner: found, " .. n(rs.count) .. " icons on the Quest Log map."
    else
        lines[#lines + 1] = "- RareScanner: not installed."
    end
    lines[#lines + 1] = "Type /qg perf details for the raw counters."
    return lines
end

function PF.PrintReadout()
    for _, l in ipairs(PF.Readout()) do QG:Print(l) end
end

------------------------------------------------------------------------
-- Events
------------------------------------------------------------------------
QG:On("SETTING_CHANGED", function(key)
    if applying then return end
    if key == "perfMinimapMoving" or key == "perfMarkDensity" or key == "perfBackgroundDB" or key == "perfPartySync" then
        local m = PF.Match()
        if QG:Get("perfPreset") ~= m then QG:Set("perfPreset", m) end
        if key == "perfBackgroundDB" and PF.BackgroundDB() then PF.EnsureIndexed() end
        if key == "perfMarkDensity" then QG:Fire("DATA_PINS_DIRTY") end
    elseif key == "perfPreset" then
        PF.Apply()
    elseif key == "*" then
        PF.Apply()
    end
end)

local function hookNeed()
    if not PF._logHooked and hooksecurefunc and QG.OpenQuestLog then
        PF._logHooked = true
        hooksecurefunc(QG, "OpenQuestLog", function() PF.EnsureIndexed() end)
        if QG.ToggleQuestLog then hooksecurefunc(QG, "ToggleQuestLog", function() PF.EnsureIndexed() end) end
    end
    local wmf = _G.WorldMapFrame
    if wmf and wmf.HookScript and not PF._wmHooked then
        PF._wmHooked = pcall(wmf.HookScript, wmf, "OnShow", function() PF.EnsureIndexed() end)
    end
end
QG:On("LOGIN", hookNeed)
QG:RegisterEvent("ADDON_LOADED", function(name) if name == "Blizzard_WorldMap" then hookNeed() end end)
