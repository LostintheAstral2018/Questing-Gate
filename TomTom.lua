-- Questing Gate - Send a quest to TomTom if it is installed (1.6.0).
-- No-op (with a short chat note) when TomTom is not there. We never bundle it.
local _, QG = ...

QG.TomTom = QG.TomTom or {}
local T = QG.TomTom

-- Keep only our current destination. Never remove a point created by the
-- player or another addon, and do not rely on TomTom's global clear commands.
local ownedUID, ownedTomTom, ownedQuestID
local callbackProvider

local function forgetWaypoint()
    ownedUID, ownedTomTom, ownedQuestID = nil, nil, nil
end

local function waypointValidity(provider, uid)
    if type(provider.IsValidWaypoint) ~= "function" then return nil end
    local ok, valid = pcall(provider.IsValidWaypoint, provider, uid)
    if ok and type(valid) == "boolean" then return valid end
end

local function watchRemoval(provider)
    if callbackProvider == provider or type(provider.RegisterCallback) ~= "function" then return end
    local ok = pcall(provider.RegisterCallback, T, "WaypointRemoved", function(_, uid)
        if ownedTomTom == provider and ownedUID == uid then forgetWaypoint() end
    end)
    if ok then callbackProvider = provider end
end

function T.Clear(uid)
    if not ownedUID or (uid ~= nil and uid ~= ownedUID) then return false end
    local provider, oldUID = ownedTomTom, ownedUID
    if waypointValidity(provider, oldUID) == false then
        forgetWaypoint()
        return true
    end
    local ok, removed = pcall(provider.RemoveWaypoint, provider, oldUID)
    -- The supported API returns nil on success. An explicit rejection
    -- or a point still present after the call must block replacement.
    if ownedTomTom == provider and ownedUID == oldUID then
        local valid = waypointValidity(provider, oldUID)
        if valid == true or (valid == nil and (not ok or removed == false)) then
            return false, "TomTom could not remove the previous waypoint."
        end
        forgetWaypoint()
    end
    return true
end

QG:RegisterEvent("QUEST_REMOVED", function(id)
    if id and id == ownedQuestID then T.Clear(ownedUID) end
end)

function T.Available()
    local TT = _G.TomTom
    return TT and (type(TT.AddWaypoint) == "function" or type(TT.AddMFWaypoint) == "function")
        and type(TT.RemoveWaypoint) == "function" and true or false
end

local function firstSpot(questId)
    if not questId or not QG.Data then return end
    local mapID = QG.LogMap and QG.LogMap.GetMapID and QG.LogMap:GetMapID()
    if not mapID and C_Map and C_Map.GetBestMapForUnit then
        mapID = QG.SV(C_Map.GetBestMapForUnit("player"))
    end
    local function from(list)
        for _, p in ipairs(list or {}) do
            if p.questId == questId and p.x and p.y then
                return p.mapID or mapID, p.x, p.y
            end
        end
    end
    if mapID then
        local m, x, y = from(QG.Data.TurnInPins and QG.Data.TurnInPins(mapID))
        if m then return m, x, y end
        m, x, y = from(QG.Data.ObjectivePins and QG.Data.ObjectivePins(mapID))
        if m then return m, x, y end
        m, x, y = from(QG.Data.AvailablePins and QG.Data.AvailablePins(mapID))
        if m then return m, x, y end
    end
    -- last resort: first starter / finisher spawn from the database
    local q = QG.Data.GetQuest and QG.Data.GetQuest(questId)
    if not q then return end
    local function try(list)
        for _, s in ipairs(list or {}) do
            local e = s.kind == "npc" and QG.Data.GetNpc and QG.Data.GetNpc(s.id)
                or s.kind == "object" and QG.Data.GetObject and QG.Data.GetObject(s.id)
            local sp = e and e.spawns and e.spawns[1]
            if sp then return sp.mapID, sp.x, sp.y end
        end
    end
    local m, x, y = try(q.finishers)
    if m then return m, x, y end
    -- A known pickup location does not establish where a ready quest ends.
    if QG.Data.QuestReadyToTurnIn and QG.Data.QuestReadyToTurnIn(questId) then return end
    return try(q.starters)
end

function T.Owns(uid)
    if uid == nil or uid ~= ownedUID or ownedTomTom ~= _G.TomTom then return false end
    local valid = waypointValidity(ownedTomTom, uid)
    if valid == false then
        forgetWaypoint()
        return false
    end
    return true, valid
end

function T.Send(questId, mapID, x, y, title, options)
    options = options or {}
    local function announce(message)
        if not options.silent then QG:Print(message) end
    end
    if not T.Available() then
        announce("TomTom is not installed.")
        return false
    end
    if not mapID or not x then
        mapID, x, y = firstSpot(questId)
    end
    if not mapID or not x or not y then
        announce("no map location known for " .. (title or ("quest " .. tostring(questId))) .. ".")
        return false
    end
    x, y = tonumber(x), tonumber(y)
    if not x or not y or x ~= x or y ~= y then return false end
    -- Callers may supply 0-100 coordinates; TomTom expects normalized 0-1.
    local x01, y01 = x, y
    if x01 > 1 or y01 > 1 then x01, y01 = x01 / 100, y01 / 100 end
    if x01 < 0 or y01 < 0 or x01 > 1 or y01 > 1 then return false end
    title = title or (questId and QG.QuestTitle and QG.QuestTitle(questId)) or "Quest"
    local TT = _G.TomTom
    local opts = { title = title, persistent = false, minimap = true, world = true, crazy = true, from = "Questing Gate", source = "Questing Gate" }
    -- Remove our old point before adding another. If cleanup fails, do not
    -- add a second marker and let the caller use Questing Gate's own arrow.
    if ownedUID then
        local cleared, reason = T.Clear()
        if not cleared then
            if not options.managedByWay then announce(reason) end
            return false, nil, reason
        end
    end
    if type(TT.WaypointExists) == "function" then
        local ok, exists = pcall(TT.WaypointExists, TT, mapID, x01, y01, title)
        if ok and exists == true then
            announce("TomTom already has a waypoint with this title and location.")
            return false
        end
    end
    watchRemoval(TT)
    local ok, uid
    if TT.AddWaypoint then
        ok, uid = pcall(TT.AddWaypoint, TT, mapID, x01, y01, opts)
    end
    if (not ok or not uid) and TT.AddMFWaypoint then
        ok, uid = pcall(TT.AddMFWaypoint, TT, mapID, x01, y01, opts)
    end
    if ok and uid then
        ownedUID, ownedTomTom, ownedQuestID = uid, TT, questId
        if not options.managedByWay and QG.Way and QG.Way.AdoptTomTom then
            QG.Way.AdoptTomTom(questId, mapID, x01, y01, title, uid)
        end
    end
    if ok and uid and TT.SetCrazyArrow then
        pcall(TT.SetCrazyArrow, TT, uid, 15, title)
    end
    -- Only report success when TomTom actually handed back a waypoint
    -- (a uid). A pcall that returns true with a nil uid is a failed add,
    -- not a route and not a success. We send one point, never a multi-quest path.
    if ok and uid then
        announce("waypoint sent to TomTom: " .. title)
        return true, uid
    end
    announce("TomTom did not accept the waypoint.")
    return false
end

function T.SendEntry(e)
    if not e then return false end
    local qid = e.questId or e.id
    return T.Send(qid, e.mapID, e.x, e.y, e.name)
end
