-- Questing Gate - Class trainer reminder (2.0.0-beta.35).
-- On reaching a level where new class skills usually unlock (every even
-- level from 2 in Classic), one gentle note in chat and a tracker line
-- naming the nearest trainer for your class, with a rough travel time.
-- Shown once per level; dismissed by right-clicking the tracker line,
-- or by visiting a trainer. The option turns it off. Never opens a window.
-- Copyright (c) 2026 Lost in the Astral LLC. All rights reserved. See LICENSE.txt.
local _, QG = ...

local TR = {}
QG.Trainer = TR

local function plainNum(v)
    if v == nil or (QG.IsSecret and QG.IsSecret(v)) then return nil end
    return tonumber(v)
end
local function plainStr(v)
    if v == nil or (QG.IsSecret and QG.IsSecret(v)) then return nil end
    if QG.Plain then v = QG.Plain(v) end
    return type(v) == "string" and v or nil
end
local function level() return plainNum(UnitLevel and QG.SV(UnitLevel("player"))) or 1 end
local function maxLevel()
    local m = GetMaxPlayerLevel and plainNum(select(2, pcall(GetMaxPlayerLevel)))
    return m or 60
end
local function db()
    local c = rawget(_G, "QuestingGateCharDB")
    if type(c) ~= "table" then return nil end
    c.trainer = type(c.trainer) == "table" and c.trainer or {}
    return c.trainer
end

-- Classic: class trainers have new ranks on every even level.
function TR.HasNewSkills(lvl)
    lvl = plainNum(lvl)
    return lvl ~= nil and lvl >= 2 and lvl <= maxLevel() and lvl % 2 == 0
end

local function className()
    if not UnitClass then return nil end
    local ok, loc = QG.SV(pcall(UnitClass, "player"))
    return ok and plainStr(loc) or nil
end

-- Nearest trainer for your class (and side), by database or what you recorded.
function TR.Nearest()
    local D = QG.Data
    local list = D and D.townsfolk and D.townsfolk.classtrainer
    local cls = className()
    if not (list and cls) then return nil end
    local want = cls:lower()
    local RT = QG.Route
    local from = RT and RT.Player and RT.Player()
    local best, bd, bestAny
    for _, e in ipairs(list) do
        if e.kind == "npc" then
            local n = D.GetNpc and D.GetNpc(e.id)
            local sub = n and plainStr(n.subName)
            if sub and sub:lower():find(want, 1, true) and (not D.FactionOk or D.FactionOk(nil, "npc", e.id)) then
                local sp = n.spawns and n.spawns[1]
                local w = sp and RT and RT.WorldOf(sp.mapID, sp.x, sp.y)
                local zone
                if sp and C_Map and C_Map.GetMapInfo then
                    local info = select(2, pcall(C_Map.GetMapInfo, sp.mapID))
                    zone = type(info) == "table" and plainStr(info.name) or nil
                end
                local cand = { name = plainStr(n.name) or "your trainer", zone = zone, world = w, mapID = sp and sp.mapID, x = sp and sp.x, y = sp and sp.y }
                bestAny = bestAny or cand
                if w and from and (from.inst == nil or w.inst == nil or from.inst == w.inst) then
                    local d = RT.Dist(from, w)
                    if not bd or d < bd then best, bd = cand, d end
                end
            end
        end
    end
    if best and bd then best.eta = bd / ((RT and RT.Speed()) or 7) end
    return best or bestAny
end

-- Pending reminder for this level, or nil.
function TR.Pending()
    if not QG:Get("trainerReminder") then return nil end
    local d = db(); if not d then return nil end
    local lvl = level()
    if d.pending and d.pending == lvl and not d.dismissed then return lvl end
    return nil
end

local function where(t)
    if not t then return "" end
    local s = t.name .. (t.zone and (" in " .. t.zone) or "")
    local eta = t.eta and QG.Route and QG.Route.FormatETA(t.eta)
    return s .. (eta and (" (" .. eta .. ")") or "")
end

function TR.TrackerLine()
    local lvl = TR.Pending()
    if not lvl then return nil end
    local t = TR.Nearest()
    return "New skills at your trainer" .. (t and (": " .. t.name .. (t.zone and (", " .. t.zone) or "")) or "")
end

-- Called after a level-up (and by tests). One note per level, ever.
function TR.OnLevel(lvl)
    lvl = plainNum(lvl) or level()
    if not QG:Get("trainerReminder") then return false end
    local d = db(); if not d then return false end
    if not TR.HasNewSkills(lvl) then return false end
    if d.reminded and d.reminded >= lvl then return false end   -- no repeats
    d.reminded, d.pending, d.dismissed = lvl, lvl, nil
    local t = TR.Nearest()
    if QG.Print then
        QG:Print("level " .. lvl .. ": new class skills are ready to learn."
            .. (t and (" Nearest trainer: " .. where(t) .. ".") or "")
            .. " Right-click the tracker line to dismiss.")
    end
    if QG.RefreshTracker then QG:RefreshTracker() end
    return true
end

function TR.Dismiss()
    local d = db(); if not d then return end
    d.dismissed = true
    if QG.RefreshTracker then QG:RefreshTracker() end
end

QG:RegisterEvent("PLAYER_LEVEL_UP", function(newLevel)
    local lvl = plainNum(newLevel)
    if QG.SafeAfter then QG.SafeAfter(1.5, function() TR.OnLevel(lvl) end) else TR.OnLevel(lvl) end
end)
-- Visiting any trainer clears it.
QG:RegisterEvent("TRAINER_SHOW", function() local d = db(); if d and d.pending then TR.Dismiss() end end)
QG:On("SETTING_CHANGED", function(key)
    if key == "trainerReminder" or key == "*" then if QG.RefreshTracker then QG:RefreshTracker() end end
end)
