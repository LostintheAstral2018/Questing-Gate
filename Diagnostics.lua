-- Questing Gate - xpcall-guarded diagnostics dump (2.0.0-beta.20).
-- Writes QuestingGateDB.diag so a silent Lua error (scriptErrors CVar
-- off on Forever) can still be read from SavedVariables after a reload.
-- A failure inside the dump itself must never break the addon.
-- Copyright (c) 2026 Lost in the Astral LLC. All rights reserved. See LICENSE.txt.
local ADDON, QG = ...

local function copyErrors()
    local out = {}
    if QG.FlushDebugErrors then pcall(QG.FlushDebugErrors) end
    local db = _G.QuestingGateDB
    local list = (type(db) == "table" and type(db.debugErrors) == "table" and db.debugErrors) or {}
    local n = #list
    local from = n - 19
    if from < 1 then from = 1 end
    for i = from, n do
        local e = list[i]
        if type(e) == "table" then
            out[#out + 1] = {
                msg = e.msg,
                stack = e.stack,
                kind = e.kind,
                time = e.time,
                count = e.count,
                version = e.version,
            }
        end
    end
    return out
end

local function safeCall(fn, ...)
    if type(fn) ~= "function" then return nil end
    local n = select("#", ...)
    local a, b, c, d = ...
    local ok, r
    if n >= 4 then
        ok, r = pcall(fn, a, b, c, d)
    elseif n == 3 then
        ok, r = pcall(fn, a, b, c)
    elseif n == 2 then
        ok, r = pcall(fn, a, b)
    elseif n == 1 then
        ok, r = pcall(fn, a)
    else
        ok, r = pcall(fn)
    end
    if ok then return r end
    return nil
end

local function currentMaps()
    local maps = {}
    if C_Map and C_Map.GetBestMapForUnit then
        maps.player = QG.SV(safeCall(C_Map.GetBestMapForUnit, "player"))
    end
    local M = QG.LogMap
    if M and M.GetMapID then
        maps.log = safeCall(M.GetMapID, M)
    end
    local W = _G.WorldMapFrame
    if W and W.GetMapID then
        maps.world = safeCall(W.GetMapID, W)
    end
    maps.currentMapId = maps.player or maps.log or maps.world
    return maps
end

local function kindCounts(pins)
    local by = { available = 0, turnin = 0, spawn = 0, cluster = 0, other = 0 }
    if type(pins) ~= "table" then return by, 0 end
    local n = 0
    for _, e in ipairs(pins) do
        n = n + 1
        local k = (type(e) == "table" and e.kind) or "other"
        if by[k] == nil then k = "other" end
        by[k] = by[k] + 1
    end
    return by, n
end

local function pinCounts(mapID, heavy)
    local out = {
        source = nil,
        dataReady = false,
        log = 0,
        world = 0,
        minimap = 0,
        collected = 0,
        byKind = { available = 0, turnin = 0, spawn = 0, cluster = 0, other = 0 },
        available = 0,
        turnin = 0,
        objective = 0,
        edge = 0,
    }
    local D = QG.Data
    if D then
        if D.SourceName then out.source = safeCall(D.SourceName) end
        if D.IsReady then out.dataReady = safeCall(D.IsReady) and true or false end
        if D.SourceCounts then out.sourceCounts = safeCall(D.SourceCounts) end
        if mapID and out.dataReady then
            if D.AvailablePins then
                local t = safeCall(D.AvailablePins, mapID)
                out.available = type(t) == "table" and #t or 0
            end
            if D.TurnInPins then
                local t = safeCall(D.TurnInPins, mapID)
                out.turnin = type(t) == "table" and #t or 0
            end
            if D.ObjectivePins then
                local t = safeCall(D.ObjectivePins, mapID)
                out.objective = type(t) == "table" and #t or 0
            end
            if D.EdgePins then
                local t = safeCall(D.EdgePins, mapID)
                out.edge = type(t) == "table" and #t or 0
            end
        end
    end
    local MI = QG.MapIcons
    if QG.NativeAreas then
        out.nativeAreaMarkers = { state = QG.NativeAreas.status or "idle", grid = QG.NativeAreas.GRID }
    end
    if MI then
        out.log = tonumber(MI.logCount) or 0
        out.minimap = tonumber(MI.mmCount) or 0
        -- CollectForMap is heavy (walks every pin). Only do it on a
        -- manual / login dump, never on a hot-path or error-wrapper dump.
        if heavy and mapID and MI.CollectForMap then
            local pins = safeCall(MI.CollectForMap, MI, mapID)
            local by, n = kindCounts(pins)
            out.collected = n
            out.byKind = by
        end
    end
    local MW = QG.MapWorld
    if MW then
        out.world = tonumber(MW.count) or 0
    end
    local C = QG.Compat
    if C then
        out.rareScanner = {
            available = C.RareScannerAvailable and C.RareScannerAvailable() or false,
            setting = QG.Get and QG:Get("rareScannerLogMap") or false,
        }
        if C._LastRS then
            for k, v in pairs(C._LastRS) do
                out.rareScanner[k] = v
            end
        end
        if C._RarePoolStats then
            local ok, n, shown = pcall(C._RarePoolStats)
            if ok then
                out.rareScanner.pool = n
                out.rareScanner.shown = shown
            end
        end
    end
    return out
end

local function dumpInner(reason)
    QuestingGateDB = QuestingGateDB or {}
    local r = tostring(reason or "manual")
    local heavy = (r == "manual" or r == "slash" or r == "login" or r == "ready" or r == "data_ready")
    if QG._perf then QG._perf.diag = (QG._perf.diag or 0) + 1 end
    local maps = currentMaps()
    local diag = {
        version = tostring(QG.VERSION or "?"),
        reason = tostring(reason or "manual"),
        time = nil,
        lastErrors = copyErrors(),
        currentMapId = maps.currentMapId,
        playerMapId = maps.player,
        logMapId = maps.log,
        worldMapId = maps.world,
        pinCounts = pinCounts(maps.currentMapId, heavy),
    }
    if r == "slash" then
        if QG.QuestInteractionTrace then diag.questInteractions = QG.QuestInteractionTrace() end
        diag.performance = { preset = QG:Get("perfPreset") }
        for key, value in pairs(QG._perf or {}) do
            if type(value) == "number" then diag.performance[key] = value end
        end
    end
    if date then
        local ok, s = pcall(date, "%Y-%m-%d %H:%M:%S")
        if ok then diag.time = s end
    end
    if not diag.time and time then
        local ok, n = pcall(time)
        if ok then diag.time = tostring(n) end
    end
    if UnitName then
        local ok, n = QG.SV(pcall(UnitName, "player"))
        if ok then diag.player = n end
    end
    if GetRealmName then
        local ok, n = pcall(GetRealmName)
        if ok then diag.realm = n end
    end
    QuestingGateDB.diag = diag
    return diag
end

-- Public: always xpcall-guarded. A dump error cannot break the addon.
function QG.DiagDump(reason)
    local ok, result = xpcall(function()
        return dumpInner(reason)
    end, function(err)
        -- Last-ditch: try to record that the dump itself failed, still
        -- without throwing.
        pcall(function()
            QuestingGateDB = QuestingGateDB or {}
            QuestingGateDB.diag = QuestingGateDB.diag or {}
            QuestingGateDB.diag.dumpError = tostring(err)
        end)
        return nil
    end)
    if ok then return result end
    return nil
end

-- After a captured error, refresh the dump at most on the first of a
-- kind and at most once every 10 seconds — never per frame / per entity.
local lastErrorDump, initDumped = 0, false
if QG.RecordDebugError then
    local prev = QG.RecordDebugError
    function QG.RecordDebugError(msg, stack, kind)
        -- Never persist the old "no GetMapPOIs" flood, if a leftover
        -- caller still passes that string.
        local s = tostring(msg or "")
        if s:find("no GetMapPOIs", 1, true) then
            return false
        end
        local first = prev(msg, stack, kind)
        if first then
            local now = (GetTime and GetTime()) or 0
            if (now - lastErrorDump) >= 10 then
                lastErrorDump = now
                QG.DiagDump("error")
            end
        end
        return first
    end
end

if QG.NoteInitError then
    local prev = QG.NoteInitError
    function QG:NoteInitError(name, err)
        local r = prev(self, name, err)
        if not initDumped then
            initDumped = true
            QG.DiagDump("init_error")
        end
        return r
    end
end

QG:On("LOGIN", function() QG.DiagDump("login") end)
QG:On("READY", function() QG.DiagDump("ready") end)
QG:On("DATA_READY", function(_, reason)
    if not reason then QG.DiagDump("data_ready") end
end)
-- LOG_MAP_CHANGED and DATA_PINS_DIRTY used to dump on every map
-- change / quest-log update (a SavedVariables write storm). They no
-- longer dump; use /qg diag for a snapshot.
