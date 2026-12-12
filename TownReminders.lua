-- Questing Gate - Town and bag reminders (2.0.1, Week 11).
-- Gentle notes so a trip to town is worth it:
--   * bags nearly full (a few free slots left), with any grey junk to sell
--   * repairs due (an equipped item is low on durability)
--   * on reaching a town or inn: one short list of what to do there
--     (sell junk, repair, train new skills)
-- One chat note per event, never repeated until things change, and an
-- optional gold "Town:" line under your quests while bags or repairs need
-- you. Left-click the line: arrow to the nearest repair or general goods
-- NPC. Right-click: hide it until the state changes. Nothing is sold,
-- repaired or moved by this file.
-- Copyright (c) 2026 Lost in the Astral LLC. All rights reserved. See LICENSE.txt.
local _, QG = ...

local TW = {}
QG.Town = TW

TW.checks = 0             -- how many full checks ran (tests / perf)

local function plain(v)
    if v == nil or (QG.IsSecret and QG.IsSecret(v)) then return nil end
    return v
end
local function plainNum(v) return tonumber(plain(v)) end
local function plainStr(v) v = plain(v); return type(v) == "string" and v ~= "" and v or nil end

-- Equipped slots that wear down (shirt 4 and tabard 19 never do).
local DURABLE = { 1, 3, 5, 6, 7, 8, 9, 10, 16, 17, 18 }
local SLOT_NAME = {
    [1] = "head", [3] = "shoulders", [5] = "chest", [6] = "belt", [7] = "legs",
    [8] = "boots", [9] = "bracers", [10] = "gloves", [16] = "main hand",
    [17] = "off hand", [18] = "ranged",
}
TW.SLOT_NAME = SLOT_NAME

function TW.On() return QG:Get("townReminders") and true or false end

function TW.BagLimit()
    local n = math.floor(tonumber(QG:Get("townBagSlots")) or 4)
    if n < 0 then n = 0 end
    return n
end

function TW.RepairLimit()
    local n = tonumber(QG:Get("townRepairAt")) or 25
    if n < 1 then n = 1 elseif n > 90 then n = 90 end
    return n
end

-- "1g 20s" / "35s 10c" in plain text (tracker and tests; chat uses coin icons).
function TW.Coins(c)
    c = math.floor(tonumber(c) or 0)
    local g, s, k = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
    local t = {}
    if g > 0 then t[#t + 1] = g .. "g" end
    if s > 0 then t[#t + 1] = s .. "s" end
    if (k > 0 and g == 0) or #t == 0 then t[#t + 1] = k .. "c" end
    return table.concat(t, " ")
end

local function chatMoney(c)
    if QG.MoneyText then
        local ok, s = pcall(QG.MoneyText, c)
        if ok and type(s) == "string" then return s end
    end
    return TW.Coins(c)
end

------------------------------------------------------------------------
-- Status
------------------------------------------------------------------------
-- Free slots in ordinary bags (special bags such as quivers and soul bags
-- do not count: they cannot hold loot).
function TW.FreeSlots()
    local free, total = 0, 0
    local nb = tonumber(rawget(_G, "NUM_BAG_SLOTS")) or 4
    local C = rawget(_G, "C_Container")
    for bag = 0, nb do
        local ok, n, fam, size
        if C and C.GetContainerNumFreeSlots then
            ok, n, fam = pcall(C.GetContainerNumFreeSlots, bag)
        elseif GetContainerNumFreeSlots then
            ok, n, fam = pcall(GetContainerNumFreeSlots, bag)
        end
        if C and C.GetContainerNumSlots then
            local ok2, v = pcall(C.GetContainerNumSlots, bag); size = ok2 and plainNum(v) or 0
        elseif GetContainerNumSlots then
            local ok2, v = pcall(GetContainerNumSlots, bag); size = ok2 and plainNum(v) or 0
        end
        n, fam = ok and plainNum(n), ok and (plainNum(fam) or 0) or 0
        if (size or 0) > 0 and fam == 0 then
            total = total + size
            free = free + (n or 0)
        end
    end
    return free, total
end

-- Lowest durability among equipped items: percent (0-100) and slot, or nil.
function TW.LowestDurability()
    local fn = rawget(_G, "GetInventoryItemDurability")
    if not fn then return nil end
    local lowP, lowS
    for _, slot in ipairs(DURABLE) do
        local ok, cur, max = pcall(fn, slot)
        cur, max = ok and plainNum(cur), ok and plainNum(max)
        if cur and max and max > 0 then
            local p = math.floor(cur / max * 100 + 0.5)
            if not lowP or p < lowP then lowP, lowS = p, slot end
        end
    end
    return lowP, lowS
end

function TW.Junk()
    if not QG.FindJunk then return 0, 0 end
    local ok, list = pcall(QG.FindJunk)
    if not ok or type(list) ~= "table" then return 0, 0 end
    local value = 0
    for _, j in ipairs(list) do value = value + (tonumber(j.value) or 0) end
    return #list, value
end

function TW.Status(remindersOnly)
    TW.checks = TW.checks + 1
    local s = {}
    s.free, s.total = TW.FreeSlots()
    s.bagsLow = s.total > 0 and s.free <= TW.BagLimit()
    s.dura, s.duraSlot = TW.LowestDurability()
    s.repairDue = s.dura ~= nil and s.dura <= TW.RepairLimit()
    s.junk, s.junkValue = 0, 0
    if not remindersOnly or s.bagsLow or (s.repairDue and QG:Get("trackerTownLine")) then
        s.junk, s.junkValue = TW.Junk()
    end
    if not remindersOnly then
        s.train = QG.Trainer and QG.Trainer.Pending and QG.Trainer.Pending() or nil
    end
    TW.cache = s   -- the tracker reads this; bag and durability events refresh it
    return s
end

------------------------------------------------------------------------
-- Nearest repair / general goods NPC (database or what you recorded)
------------------------------------------------------------------------
-- accept (optional, 2.0.2): function(npc, entry) -> nil to skip, or a
-- preference number (lower wins first; distance decides within a level).
function TW.Nearest(role, accept)
    local D = QG.Data
    local list = D and D.townsfolk and D.townsfolk[role]
    if type(list) ~= "table" then return nil end
    local RT = QG.Route
    local from = RT and RT.Player and RT.Player()
    local best, bd, bestAny, bp, ap
    -- Without a distance we only ever name someone in your own zone
    -- (never "nearest" for a vendor on another continent).
    local here
    if C_Map and C_Map.GetBestMapForUnit then
        local okH, m = QG.SV(pcall(C_Map.GetBestMapForUnit, "player"))
        here = okH and plainNum(m) or nil
    end
    local px, py
    if here and C_Map.GetPlayerMapPosition then
        local okP, pos = QG.SV(pcall(C_Map.GetPlayerMapPosition, here, "player"))
        if okP and type(pos) == "table" and pos.GetXY then
            local okX, x, y = pcall(pos.GetXY, pos)
            px, py = okX and plainNum(x) or nil, okX and plainNum(y) or nil
        end
    end
    local anyD
    for _, e in ipairs(list) do
        if e.kind == "npc" and (not D.FactionOk or D.FactionOk(nil, "npc", e.id)) then
            local n = D.GetNpc and D.GetNpc(e.id)
            local sp = n and n.spawns and n.spawns[1]
            local pref = 0
            if sp and accept then
                local okA, v = pcall(accept, n, e)
                pref = okA and tonumber(v) or nil
                if not pref then sp = nil end
            end
            if sp then
                local zone
                if C_Map and C_Map.GetMapInfo then
                    local ok, info = pcall(C_Map.GetMapInfo, sp.mapID)
                    zone = ok and type(info) == "table" and plainStr(info.name) or nil
                end
                local cand = { name = plainStr(n.name) or "a vendor", zone = zone, mapID = sp.mapID, x = sp.x, y = sp.y }
                if here and sp.mapID == here then
                    local d2 = (px and py and sp.x and sp.y) and ((sp.x - px) ^ 2 + (sp.y - py) ^ 2) or math.huge
                    if not bestAny or pref < ap or (pref == ap and d2 < anyD) then bestAny, anyD, ap = cand, d2, pref end
                end
                local w = RT and RT.WorldOf and RT.WorldOf(sp.mapID, sp.x, sp.y)
                if w and from and (from.inst == nil or w.inst == nil or from.inst == w.inst) then
                    local d = RT.Dist(from, w)
                    if not bd or pref < bp or (pref == bp and d < bd) then best, bd, bp = cand, d, pref end
                end
            end
        end
    end
    if best and bd and RT and RT.Speed then best.eta = bd / (RT.Speed() or 7) end
    -- A better-matching NPC in your own zone beats a worse match measured farther away.
    if best and bestAny and ap < bp then return bestAny end
    return best or bestAny
end

local function where(t)
    if not t then return nil end
    local s = t.name .. (t.zone and (" in " .. t.zone) or "")
    local eta = t.eta and QG.Route and QG.Route.FormatETA and QG.Route.FormatETA(t.eta)
    return s .. (eta and (" (" .. eta .. ")") or "")
end

-- Where the tracker line's click points: repairs first, else a vendor.
function TW.Target(s)
    s = s or TW.Status()
    if s.repairDue then return TW.Nearest("repair") end
    return TW.Nearest("vendor") or TW.Nearest("repair")
end

------------------------------------------------------------------------
-- Tracker line
------------------------------------------------------------------------
local function cdb()
    local c = rawget(_G, "QuestingGateCharDB")
    if type(c) ~= "table" then return {} end
    c.town = type(c.town) == "table" and c.town or {}
    return c.town
end
TW._cdb = cdb

local function signature(s)
    return (s.bagsLow and ("b" .. s.free) or "") .. "|" .. (s.repairDue and "r" or "")
end

local function lineParts(s)
    local parts = {}
    if s.bagsLow then
        parts[#parts + 1] = (s.free == 0 and "bags full" or (s.free .. " free slot" .. (s.free == 1 and "" or "s")))
    end
    if s.junk > 0 and (s.bagsLow or s.repairDue) then
        parts[#parts + 1] = s.junk .. " junk (" .. TW.Coins(s.junkValue) .. ")"
    end
    if s.repairDue then parts[#parts + 1] = "repair " .. s.dura .. "%" end
    return parts
end

local function trackerLine(s)
    if not (TW.On() and QG:Get("trackerTownLine")) then return nil end
    if not s or not (s.bagsLow or s.repairDue) then return nil end
    if cdb().hiddenSig == signature(s) then return nil end
    return "Town: " .. table.concat(lineParts(s), "  ·  ")
end

function TW.TrackerLine(s)
    if not (TW.On() and QG:Get("trackerTownLine")) then return nil end
    return trackerLine(s or TW.cache or TW.Status(true))
end

function TW.Dismiss()
    cdb().hiddenSig = signature(TW.Status())
    if QG.RefreshTracker then QG:RefreshTracker() end
end

function TW.Arrow()
    local t = TW.Target()
    if t and t.mapID and QG.Way and QG.Way.Set then
        QG.Way.Set(t.mapID, t.x, t.y, t.name)
        return t
    end
    QG:Print("no repair or general goods vendor known nearby yet.")
    return nil
end

------------------------------------------------------------------------
-- Chat notes (one per event; repeat only after it clears)
------------------------------------------------------------------------
TW.lastTown = nil   -- GetTime() of the last town summary
local function now() return (GetTime and plainNum(GetTime())) or 0 end
local function inCombat() return InCombatLockdown and InCombatLockdown() and true or false end

local deferred = false

function TW.Check(s)
    if not TW.On() then return false end
    if inCombat() then deferred = true; return false end
    local previousLine = trackerLine(TW.cache)
    s = s or TW.Status(true)
    TW.cache = s
    local d = cdb()
    local said = false
    if s.bagsLow then
        if not d.bagWarned then
            d.bagWarned = true
            local msg = (s.free == 0) and "your bags are full." or ("your bags are nearly full: " .. s.free .. " free slot" .. (s.free == 1 and "" or "s") .. " left.")
            if s.junk > 0 then msg = msg .. " " .. s.junk .. " junk item" .. (s.junk == 1 and "" or "s") .. " to sell (" .. chatMoney(s.junkValue) .. ")." end
            local v = where(TW.Nearest("vendor") or TW.Nearest("repair"))
            if v then msg = msg .. " Nearest vendor: " .. v .. "." end
            QG:Print(msg)
            said = true
        end
    elseif s.free > TW.BagLimit() + 1 then
        d.bagWarned = nil      -- a little room again: the next fill-up gets a note
    end
    if s.repairDue then
        if not d.repairWarned then
            d.repairWarned = true
            local msg = "repairs due: your " .. (SLOT_NAME[s.duraSlot] or "gear") .. " is at " .. s.dura .. "%."
            local r = where(TW.Nearest("repair"))
            if r then msg = msg .. " Nearest repair: " .. r .. "." end
            QG:Print(msg)
            said = true
        end
    elseif s.dura and s.dura > TW.RepairLimit() + 10 then
        d.repairWarned = nil
    end
    if previousLine ~= trackerLine(s) and QG.RefreshTracker then QG:RefreshTracker() end
    return said
end

-- Arriving in a town or inn: one list of what is worth doing there.
TW.WORTH_REPAIR = 70   -- below this, repairing while you are in town is worth it
function TW.TownSummary(force)
    if not TW.On() then return nil end
    if not force and TW.lastTown and now() - TW.lastTown < 600 then return nil end
    local s = TW.Status()
    local todo = {}
    if s.junk > 0 then todo[#todo + 1] = "sell " .. s.junk .. " junk (" .. chatMoney(s.junkValue) .. ")" end
    if s.dura and s.dura < math.max(TW.WORTH_REPAIR, TW.RepairLimit()) then
        todo[#todo + 1] = "repair (" .. (SLOT_NAME[s.duraSlot] or "gear") .. " at " .. s.dura .. "%)"
    end
    if s.bagsLow and s.junk == 0 then todo[#todo + 1] = "make bag room (" .. s.free .. " free)" end
    if s.train then
        local t = QG.Trainer.Nearest and QG.Trainer.Nearest()
        todo[#todo + 1] = "train new skills" .. (t and t.name and (" at " .. t.name) or "")
    end
    if #todo == 0 then return nil end
    TW.lastTown = now()
    local msg = "in town: " .. table.concat(todo, ", ") .. "."
    QG:Print(msg)
    return msg
end

------------------------------------------------------------------------
-- Events: bag changes are batched (one check a second at most)
------------------------------------------------------------------------
local pending = false
local function queue()
    if pending or not TW.On() then return end
    pending = true
    local function go() pending = false; TW.Check() end
    if QG.SafeAfter then QG.SafeAfter(1.0, go) else go() end
end
TW.Queue = queue

local wasResting = nil
local function restingNow()
    if not IsResting then return false end
    local ok, v = pcall(IsResting)
    return ok and plain(v) and true or false
end
function TW.OnResting()
    local r = restingNow()
    if r and wasResting == false and not inCombat() then TW.TownSummary() end
    wasResting = r
end

QG:RegisterEvent("BAG_UPDATE_DELAYED", queue)
QG:RegisterEvent("UPDATE_INVENTORY_DURABILITY", queue)
QG:RegisterEvent("MERCHANT_CLOSED", queue)
QG:RegisterEvent("PLAYER_UPDATE_RESTING", function() TW.OnResting() end)
QG:RegisterEvent("PLAYER_REGEN_ENABLED", function()
    if deferred then deferred = false; queue() end
end)
QG:On("LOGIN", function()
    wasResting = restingNow()   -- logging in at an inn is not "arriving"
    if TW.On() then queue() end
end)
QG:On("SETTING_CHANGED", function(key)
    if key == "townReminders" or key == "trackerTownLine" or key == "townBagSlots" or key == "townRepairAt" or key == "*" then
        local d = cdb(); d.bagWarned, d.repairWarned = nil, nil
        TW.cache = nil
        if QG.RefreshTracker then QG:RefreshTracker() end
    end
end)

function TW._reset()
    pending, deferred = false, false
    wasResting, TW.lastTown, TW.checks, TW.cache = nil, nil, 0, nil
    local d = cdb(); d.bagWarned, d.repairWarned, d.hiddenSig = nil, nil, nil
end
function TW._setResting(v) wasResting = v end
