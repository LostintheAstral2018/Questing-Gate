-- Questing Gate - Turn-in route and smarter travel (2.0.0-beta.35).
--
-- From the quests in your log (unfinished objectives and ready turn-ins,
-- located through the quest database), plans a short visiting order on
-- your continent: nearest stop first, then 2-opt to untangle crossings.
-- Each leg gets a rough travel time from your current run / mount speed,
-- and a flight is suggested when it is clearly faster: flight masters you
-- are known to have (learned when you open a flight map), otherwise ones
-- from the quest database marked "if you have it".
--
-- Shown as a "Turn-in route" section in the Quest Log, a "Next stop" line
-- in the tracker, numbered frameless marks on the Quest Log map and the
-- world map (only while you have the route view open), and an optional
-- arrow to the next stop.
--
-- Performance: events only mark the route stale. It is rebuilt on demand
-- (Quest Log list, tracker refresh, map refresh), at most every 5 seconds,
-- and only after a quest change or after you moved a fair way. No timers.
-- Copyright (c) 2026 Lost in the Astral LLC. All rights reserved. See LICENSE.txt.
local _, QG = ...

local RT = {}
QG.Route = RT

RT.MAX_STOPS = 20
RT.MERGE_YARDS = 35        -- stops this close are one stop (same NPC, same camp)
RT.MIN_GAP = 5             -- seconds between rebuilds
RT.MOVE_YARDS = 150        -- rebuild after moving this far (when asked)
RT.FLY_SPEED = 30          -- yards / second on a flight path (rough)
RT.FLY_OVERHEAD = 20       -- seconds: talk to the flight master, take off, land
RT.SPAWN_CAP = 200         -- spawn points looked at per objective
RT.DEFAULT_SPEED = 7       -- run speed, yards / second

local function guideActive()
    local guide = QG.ActiveGuide
    return QG:Get("guideOn") or (guide and guide.IsBook and guide.IsBook())
end

function RT.Enabled()
    -- Old standalone view stays dormant, including saved route waypoints.
    -- GuideOrder owns routing now. Planner.Build remains available on demand.
    return false
end

local function plainNum(v)
    if v == nil or (QG.IsSecret and QG.IsSecret(v)) then return nil end
    return tonumber(v)
end
local function plainStr(v)
    if v == nil or (QG.IsSecret and QG.IsSecret(v)) then return nil end
    if QG.Plain then v = QG.Plain(v) end
    return type(v) == "string" and v or nil
end

------------------------------------------------------------------------
-- Pure helpers (tested)
------------------------------------------------------------------------
function RT.Dist(a, b)
    local dx, dy = (a.wx or 0) - (b.wx or 0), (a.wy or 0) - (b.wy or 0)
    return math.sqrt(dx * dx + dy * dy)
end
local D_ = RT.Dist

-- Open path from `start` through every point once. Nearest neighbour,
-- then 2-opt until nothing improves (capped). Returns an index list.
function RT.Order(start, pts)
    local n = #pts
    local order, used = {}, {}
    local cur = start
    for _ = 1, n do
        local best, bd
        for i = 1, n do
            if not used[i] then
                local d = D_(cur, pts[i])
                if not bd or d < bd then best, bd = i, d end
            end
        end
        used[best] = true
        order[#order + 1] = best
        cur = pts[best]
    end
    local function P(k) if k == 0 then return start end return pts[order[k]] end
    local improved, guard = true, 0
    while improved and guard < 50 do
        improved, guard = false, guard + 1
        for i = 1, n - 1 do
            for k = i + 1, n do
                local a, b, c = P(i - 1), P(i), P(k)
                local dnow = D_(a, b)
                local dnew = D_(a, c)
                if k < n then
                    local e = P(k + 1)
                    dnow = dnow + D_(c, e)
                    dnew = dnew + D_(b, e)
                end
                if dnew < dnow - 0.01 then
                    local lo, hi = i, k
                    while lo < hi do order[lo], order[hi] = order[hi], order[lo]; lo, hi = lo + 1, hi - 1 end
                    improved = true
                end
            end
        end
    end
    return order
end

function RT.PathLength(start, pts, order)
    local t, cur = 0, start
    for _, i in ipairs(order) do t = t + D_(cur, pts[i]); cur = pts[i] end
    return t
end

-- "about 2 min", "about 1h 5m", "under a minute"
function RT.FormatETA(sec)
    sec = plainNum(sec)
    if not sec or sec < 0 then return nil end
    if sec < 60 then return "under a minute" end
    local m = math.floor(sec / 60 + 0.5)
    if m < 60 then return "about " .. m .. " min" end
    local h = math.floor(m / 60); m = m - h * 60
    return "about " .. h .. "h" .. (m > 0 and (" " .. m .. "m") or "")
end

-- Best flight for one leg, or nil when walking/riding is about as quick.
-- masters: { { name, wx, wy, known = bool } } on the same continent.
function RT.FlightLeg(a, b, speed, masters)
    speed = (speed and speed > 0) and speed or RT.DEFAULT_SPEED
    local walk = D_(a, b) / speed
    if not masters or #masters < 2 then return nil, walk end
    local function nearest(p)
        local best, bd
        for _, m in ipairs(masters) do
            local d = D_(p, m)
            if not bd or d < bd then best, bd = m, d end
        end
        return best, bd
    end
    local f1, d1 = nearest(a)
    local f2, d2 = nearest(b)
    if not f1 or not f2 or f1 == f2 then return nil, walk end
    local fly = d1 / speed + D_(f1, f2) / RT.FLY_SPEED + RT.FLY_OVERHEAD + d2 / speed
    if fly < walk * 0.75 and walk - fly > 60 then
        return { from = f1.name, to = f2.name, known = (f1.known and f2.known) and true or false, time = fly }, fly
    end
    return nil, walk
end

------------------------------------------------------------------------
-- Game glue
------------------------------------------------------------------------
local function normXY(x, y)
    x, y = plainNum(x), plainNum(y)
    if not x or not y then return nil end
    if x > 1 or y > 1 then x, y = x / 100, y / 100 end
    if x < 0 or y < 0 or x > 1 or y > 1 then return nil end
    return x, y
end

local function worldOf(mapID, x, y)
    mapID = plainNum(mapID); x, y = normXY(x, y)
    if not mapID or not x or not (QG.Way and QG.Way.WorldPos) then return nil end
    local wx, wy, inst = QG.Way.WorldPos(mapID, x, y)
    wx, wy = plainNum(wx), plainNum(wy)
    if not wx or not wy then return nil end
    return { wx = wx, wy = wy, inst = plainNum(inst) or inst, mapID = mapID, x = x, y = y }
end
RT.WorldOf = worldOf

function RT.Player()
    if not (QG.Way and QG.Way.PlayerWorld) then return nil end
    local x, y, inst = QG.Way.PlayerWorld()
    x, y = plainNum(x), plainNum(y)
    if not x or not y then return nil end
    return { wx = x, wy = y, inst = plainNum(inst) or inst }
end

-- Run (or mount) speed in yards per second.
-- Reorder only currently actionable stops supplied by the guide. Use
-- world yards, keep different instances separate, and never replace an
-- authored path with a longer one. A missing coordinate is a boundary.
function RT.GuideOrder(candidates)
    if #candidates < 2 or not QG:Get("turnInRoute") then return end
    local start = RT.Player()
    if not start then return end
    local pts, original = {}, {}
    for i, candidate in ipairs(candidates) do
        if i > 12 then break end
        local best, distance
        for _, point in ipairs(candidate.points or {}) do
            local p = RT.WorldOf(point.m or point.mapID, point.x, point.y)
            if p and p.inst == start.inst then
                local d = RT.Dist(start, p)
                if not distance or d < distance then best, distance = p, d end
            end
        end
        if not best then break end
        pts[i], original[i] = best, i
    end
    if #pts < 2 then return end
    local order = RT.Order(start, pts)
    local before, after = RT.PathLength(start, pts, original), RT.PathLength(start, pts, order)
    if before - after < 5 then order = original; after = before end
    local result = {}
    for i, j in ipairs(order) do result[i] = candidates[j].index end
    return result, before, after
end

function RT.Speed()
    if GetUnitSpeed then
        local ok, cur, run = QG.SV(pcall(GetUnitSpeed, "player"))
        cur, run = ok and plainNum(cur), ok and plainNum(run)
        if run and run > 0 then return math.max(run, cur or 0) end
        if cur and cur > 0 then return cur end
    end
    return RT.DEFAULT_SPEED
end

local function sameCont(p, s) return p.inst == nil or s.inst == nil or p.inst == s.inst end

-- Nearest spot of a spawn list to `from`, on the same continent.
local function nearestSpot(spawns, from)
    local best, bd
    for i, sp in ipairs(spawns or {}) do
        if i > RT.SPAWN_CAP then break end
        local w = worldOf(sp.mapID, sp.x, sp.y)
        if w and sameCont(from, w) then
            local d = D_(from, w)
            if not bd or d < bd then best, bd = w, d end
        end
    end
    return best
end

local function entityName(kind, id)
    local D = QG.Data
    local e = (kind == "npc" and D.GetNpc and D.GetNpc(id)) or (kind == "object" and D.GetObject and D.GetObject(id)) or nil
    return e and plainStr(e.name) or nil
end

-- One candidate stop per quest: the turn-in NPC when ready, else the
-- nearest place for an unfinished objective.
function RT.CollectStops(from)
    local D = QG.Data
    local out = {}
    if not (D and D.GetQuest and D.EntitySpawns) or not from then return out end
    for _, qid in ipairs((QG.QuestLogIds and QG.QuestLogIds()) or {}) do
        qid = plainNum(qid)
        local q = qid and D.GetQuest(qid)
        if q then
            local title = plainStr(q.name) or (QG.QuestTitle and QG.QuestTitle(qid)) or ("Quest " .. qid)
            local ready = D.QuestReadyToTurnIn and D.QuestReadyToTurnIn(qid)
            if ready then
                local best, who
                for _, f in ipairs(q.finishers or {}) do
                    local w = nearestSpot(D.EntitySpawns(f.kind, f.id), from)
                    if w and (not best or D_(from, w) < D_(from, best)) then best, who = w, entityName(f.kind, f.id) end
                end
                if best then
                    best.kind, best.quests, best.who = "turnin", { qid }, who
                    best.label = "Turn in " .. title
                    out[#out + 1] = best
                end
            else
                local best, what
                for _, o in ipairs(q.objectives or {}) do
                    local _, finished, gameText = D.ObjectiveState(qid, o)
                    if not finished then
                        local spots = D.ObjectiveSpawns and D.ObjectiveSpawns(o) or {}
                        local w = nearestSpot(spots, from)
                        if w and (not best or D_(from, w) < D_(from, best)) then best, what = w, plainStr(gameText) or plainStr(o.text) end
                    end
                end
                if best then
                    best.kind, best.quests = "objective", { qid }
                    best.label = title
                    best.who = what
                    out[#out + 1] = best
                end
            end
        end
    end
    -- merge stops at the same spot (one NPC taking several quests)
    local merged = {}
    for _, s in ipairs(out) do
        local into
        for _, m in ipairs(merged) do
            if m.kind == s.kind and D_(m, s) <= RT.MERGE_YARDS then into = m; break end
        end
        if into then
            into.quests[#into.quests + 1] = s.quests[1]
            into.extra = (into.extra or 0) + 1
        else
            merged[#merged + 1] = s
        end
    end
    return merged
end

------------------------------------------------------------------------
-- Flight masters
------------------------------------------------------------------------
local function charDB()
    local db = rawget(_G, "QuestingGateCharDB")
    if type(db) ~= "table" then return nil end
    db.knownFlights = type(db.knownFlights) == "table" and db.knownFlights or {}
    return db
end

-- Called when a flight map opens: remember every node this character can use.
function RT.RecordTaxiNodes()
    if guideActive() then return 0 end
    local db = charDB(); if not db then return 0 end
    local n = 0
    local mapID = GetTaxiMapID and plainNum(select(2, pcall(GetTaxiMapID)))
    if C_TaxiMap and C_TaxiMap.GetAllTaxiNodes and mapID then
        local ok, nodes = pcall(C_TaxiMap.GetAllTaxiNodes, mapID)
        local UNREACH = (Enum and Enum.FlightPathState and Enum.FlightPathState.Unreachable) or 2
        if ok and type(nodes) == "table" then
            for _, node in ipairs(nodes) do
                local name = plainStr(node.name)
                local st = plainNum(node.state)
                local pos = node.position
                local px, py
                if type(pos) == "table" then
                    if pos.GetXY then px, py = pos:GetXY() else px, py = pos.x, pos.y end
                end
                if name and st and st ~= UNREACH then
                    local w = worldOf(mapID, px, py)
                    if w then
                        db.knownFlights[name] = { wx = w.wx, wy = w.wy, inst = w.inst }
                        n = n + 1
                    end
                end
            end
        end
    end
    if n > 0 then RT.MarkDirty() end
    return n
end

-- Known masters on this continent; otherwise database ones ("if you have it").
function RT.Masters(inst)
    local out = {}
    local db = charDB()
    if db then
        for name, e in pairs(db.knownFlights) do
            if type(e) == "table" and (inst == nil or e.inst == nil or e.inst == inst) then
                out[#out + 1] = { name = name, wx = e.wx, wy = e.wy, inst = e.inst, known = true }
            end
        end
    end
    if #out >= 2 then return out, true end
    out = {}
    local D = QG.Data
    local list = D and D.townsfolk and D.townsfolk.flight
    for _, e in ipairs(list or {}) do
        if e.kind == "npc" and (not D.FactionOk or D.FactionOk(nil, "npc", e.id)) then
            local n = D.GetNpc and D.GetNpc(e.id)
            local sp = n and n.spawns and n.spawns[1]
            local w = sp and worldOf(sp.mapID, sp.x, sp.y)
            if w and (inst == nil or w.inst == nil or w.inst == inst) then
                local zone
                if C_Map and C_Map.GetMapInfo then
                    local info = select(2, pcall(C_Map.GetMapInfo, w.mapID))
                    zone = type(info) == "table" and plainStr(info.name) or nil
                end
                out[#out + 1] = { name = zone or plainStr(n.name) or "flight master", wx = w.wx, wy = w.wy, inst = w.inst, known = false }
            end
        end
    end
    return out, false
end

------------------------------------------------------------------------
-- Build + cache
------------------------------------------------------------------------
local cache, dirty, builtAt, builtFrom = nil, true, -1e9, nil
function RT.MarkDirty()
    if RT.Enabled() then dirty = true end
end

function RT.Build(from, groundOnly)
    if guideActive() then return nil end
    from = from or RT.Player()
    if not from then return nil end
    local pts = RT.CollectStops(from)
    if #pts == 0 then return { stops = {}, total = 0 } end
    local order = RT.Order(from, pts)
    local speed = groundOnly and RT.DEFAULT_SPEED or RT.Speed()
    local masters = not groundOnly and QG:Get("routeFlights") and RT.Masters(from.inst) or nil
    local stops, cur, t = {}, from, 0
    for i, idx in ipairs(order) do
        if i > RT.MAX_STOPS then break end
        local s = pts[idx]
        local fl, leg = RT.FlightLeg(cur, s, speed, masters)
        t = t + leg
        s.n, s.flight, s.legTime, s.eta = i, fl, leg, t
        stops[#stops + 1] = s
        cur = s
    end
    return { stops = stops, total = t, speed = speed, more = math.max(0, #order - #stops) }
end

-- Cached route (or nil). Rebuilds only when stale and not more than every 5s.
function RT.Get(force)
    if not RT.Enabled() then return nil end
    local D = QG.Data
    if not (D and D.IsReady and D.IsReady()) then return cache end
    local t = (GetTime and GetTime()) or 0
    local stale = dirty
    if not stale and builtFrom then
        local p = RT.Player()
        if p and (p.inst ~= builtFrom.inst or D_(p, builtFrom) > RT.MOVE_YARDS) then stale = true end
    end
    if cache and not force and (not stale or t - builtAt < RT.MIN_GAP) then return cache end
    local from = RT.Player()
    local r = RT.Build(from)
    cache, dirty, builtAt, builtFrom = r, false, t, from
    RT.builds = (RT.builds or 0) + 1
    if QG._perf then QG._perf.route = (QG._perf.route or 0) + 1 end
    RT.SyncArrow()
    RT.SyncMapPins()
    return cache
end

function RT.NextStop()
    local r = RT.Get()
    return r and r.stops and r.stops[1] or nil
end

-- Short texts
function RT.StopText(s)
    if not s then return nil end
    local more = (s.extra and s.extra > 0) and (" (+" .. s.extra .. (s.extra == 1 and " more quest)" or " more quests)")) or ""
    return s.label .. more
end
function RT.StopDetail(s)
    local parts = {}
    if s.who then parts[#parts + 1] = s.who end
    local eta = RT.FormatETA(s.eta)
    if eta then parts[#parts + 1] = eta end
    return table.concat(parts, " - ")
end
function RT.FlightText(fl)
    if not fl then return nil end
    return "Fly " .. fl.from .. " to " .. fl.to .. (fl.known and "" or " (if you have it)")
end
function RT.TrackerLine()
    if not (RT.Enabled() and QG:Get("trackerRouteLine")) then return nil end
    local s = RT.NextStop()
    if not s then return nil end
    local eta = RT.FormatETA(s.eta)
    return "Next stop: " .. RT.StopText(s) .. (eta and (" (" .. eta .. ")") or "")
end

------------------------------------------------------------------------
-- Optional arrow to the next stop (never replaces a waypoint you set)
------------------------------------------------------------------------
local arrowKey, automaticWaypoint

local function clearArrow(allRouteWaypoints)
    local W = QG.Way
    local cur = W and W.Get and W.Get()
    if cur and (cur == automaticWaypoint or (allRouteWaypoints and cur.qgRoute)) then
        W.Clear()
    end
    arrowKey, automaticWaypoint = nil, nil
end

function RT.SyncArrow()
    if not RT.Enabled() then return end
    local W = QG.Way
    if not (W and W.Set) then return end
    local s = cache and cache.stops and cache.stops[1]
    if not (QG:Get("routeArrow") and s) then clearArrow(); return end
    local cur = W.Get and W.Get()
    if cur and cur ~= automaticWaypoint then return end
    local key = s.mapID .. ":" .. math.floor(s.x * 1000) .. ":" .. math.floor(s.y * 1000)
    if key == arrowKey then return end
    arrowKey = key
    local w = W.Set(s.mapID, s.x, s.y, RT.StopText(s), { silent = true, noHandoff = true })
    if type(w) == "table" then w.qgRoute = true; automaticWaypoint = w end
end

function RT.ClickStop(stop)
    if not (stop and RT.Enabled()) then return end
    if not RT.view then RT.SetView(true) end
    if QG.LogMap and QG.LogMap.SetMap and stop.mapID then
        pcall(QG.LogMap.SetMap, QG.LogMap, stop.mapID)
    end
    if RT.Enabled() and QG.Way and QG.Way.Set then
        local waypoint = QG.Way.Set(stop.mapID, stop.x, stop.y, RT.StopText(stop))
        if type(waypoint) == "table" then waypoint.qgRoute = true end
    end
end

------------------------------------------------------------------------
-- Numbered Atlas route markers (Quest Log map + world map), route view only
------------------------------------------------------------------------
RT.view = false
local logPins, worldPins = {}, {}
local REF = "QuestingGateRoute"

local function makePin(parent)
    local f = CreateFrame("Button", nil, parent)
    f:SetSize(34, 24)
    local panel = QG.SafeCreateTexture(f, nil, "BACKGROUND")
    panel:SetTexture(QG.MEDIA .. "atlas_engraved_header")
    panel:SetAllPoints(f)
    local sign = QG.SafeCreateTexture(f, nil, "ARTWORK")
    sign:SetTexture(QG.MEDIA .. "tracker_route_pin")
    sign:SetSize(14, 16)
    sign:SetPoint("LEFT", 2, 0)
    local fs = QG.CreateFontString(f, "OVERLAY", "QGFontPin")
    fs:SetPoint("CENTER", 6, 0)
    local g = (QG.COLORS and QG.COLORS.goldText) or { 1, 0.82, 0 }
    fs:SetTextColor(1, 0.96, 0.86)
    f.num = fs
    f:EnableMouse(true)
    f:RegisterForClicks("LeftButtonUp")
    f:SetScript("OnClick", function(self)
        if not RT.Enabled() then return end
        local stop, map = self.stop, QG.LogMap
        if self.onCanvas and stop and stop.quests and stop.quests[1] and map and map.SelectQuestInMap then
            map:SelectQuestInMap(stop.quests[1])
        end
    end)
    f:SetScript("OnEnter", function(self)
        if not (RT.Enabled() and GameTooltip and self.stop) then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        QG.SafeTooltipSetText(GameTooltip, self.stop.n .. ". " .. RT.StopText(self.stop), g[1], g[2], g[3])
        local det = RT.StopDetail(self.stop)
        if det ~= "" then QG.SafeAddLine(GameTooltip, det, 1, 1, 1, true) end
        if self.stop.flight then QG.SafeAddLine(GameTooltip, RT.FlightText(self.stop.flight), 0.82, 0.90, 1.00, true) end
        if self.onCanvas and QG.LogMap and QG.LogMap.host == "map" then
            QG.SafeAddLine(GameTooltip, "Click to select this stop's quest.", 1, 1, 1)
        end
        GameTooltip:Show()
    end)
    f:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    return f
end

local function hideFrom(list, i) for k = i, #list do list[k]:Hide(); list[k].stop = nil end end

function RT.SyncLogPins()
    if not RT.Enabled() then return end
    local M = QG.LogMap
    if not (M and M.GetArt) then return end
    local art, layer, mapID = M:GetArt()
    local r = RT.view and cache
    if not (r and art and layer and mapID and art.GetWidth) then hideFrom(logPins, 1); return end
    local w, h = art:GetWidth() or 0, art:GetHeight() or 0
    local n = 0
    for _, s in ipairs(r.stops) do
        local x, y = s.x, s.y
        if s.mapID ~= mapID then x, y = QG.Providers.Project(s.mapID, s.x, s.y, mapID) end
        if x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
            n = n + 1
            local p = logPins[n] or makePin(layer); logPins[n] = p
            if p.GetParent and p:GetParent() ~= layer then p:SetParent(layer) end
            p:SetFrameLevel((layer:GetFrameLevel() or 1) + 70)
            p:ClearAllPoints(); p:SetPoint("CENTER", layer, "TOPLEFT", x * w, -y * h)
            QG.SafeSetText(p.num, tostring(s.n)); p.stop, p.onCanvas = s, true; p:Show()
        end
    end
    hideFrom(logPins, n + 1)
    RT.logPinCount = n
end

function RT.SyncWorldPins()
    if not RT.Enabled() then return end
    local lib = QG.GetHBDPins and QG.GetHBDPins()
    if not (lib and lib.AddWorldMapIconMap) then return end
    pcall(lib.RemoveAllWorldMapIcons, lib, REF)
    local r = RT.view and cache
    if not r then hideFrom(worldPins, 1); RT.worldPinCount = 0; return end
    local show = _G.HBD_PINS_WORLDMAP_SHOW_CONTINENT or 2
    local n = 0
    for _, s in ipairs(r.stops) do
        n = n + 1
        local p = worldPins[n] or makePin(UIParent); worldPins[n] = p
        QG.SafeSetText(p.num, tostring(s.n)); p.stop = s
        if pcall(lib.AddWorldMapIconMap, lib, REF, p, s.mapID, s.x, s.y, show) then p:Show() else p:Hide(); n = n - 1 end
    end
    hideFrom(worldPins, n + 1)
    RT.worldPinCount = n
end

function RT.SyncMapPins()
    RT.SyncLogPins()
    RT.SyncWorldPins()
end

function RT.SetView(on)
    if not RT.Enabled() then return end
    RT.view = on and true or false
    if RT.view then RT.Get() end
    RT.SyncMapPins()
    if QG.RefreshQuestLogList then QG.RefreshQuestLogList() end
end
function RT.ToggleView() RT.SetView(not RT.view) end

-- Quest Log map redraws: put our numbers back on top (only when viewing).
local hooked
function RT.HookLogMap()
    if hooked or not (QG.LogMap and QG.LogMap.RefreshPins and hooksecurefunc) then return end
    hooked = true
    hooksecurefunc(QG.LogMap, "RefreshPins", function() if RT.Enabled() and RT.view then RT.SyncLogPins() end end)
end

------------------------------------------------------------------------
-- Events: mark stale, nothing heavier
------------------------------------------------------------------------
local function stale() RT.MarkDirty() end
QG:RegisterEvent("QUEST_LOG_UPDATE", stale)
QG:RegisterEvent("QUEST_TURNED_IN", stale)
QG:RegisterEvent("QUEST_ACCEPTED", stale)
QG:RegisterEvent("QUEST_REMOVED", stale)
QG:RegisterEvent("ZONE_CHANGED_NEW_AREA", stale)
QG:RegisterEvent("TAXIMAP_OPENED", function() RT.RecordTaxiNodes() end)
QG:On("DATA_READY", stale)
QG:On("LOGIN", function() RT.HookLogMap() end)
QG:RegisterEvent("PLAYER_ENTERING_WORLD", function() RT.HookLogMap(); stale() end)
local function refreshViews()
    if QG.RefreshTracker then QG:RefreshTracker() end
    if QG.RefreshQuestLogList then QG.RefreshQuestLogList() end
end

local routeWasEnabled
local function reconcileAvailability()
    local enabled = RT.Enabled()
    if routeWasEnabled == enabled then return end
    routeWasEnabled = enabled
    if enabled then
        RT.MarkDirty()
    else
        cache, dirty, builtAt, builtFrom = nil, true, -1e9, nil
        clearArrow(true)
        hideFrom(logPins, 1)
        hideFrom(worldPins, 1)
        if (RT.worldPinCount or 0) > 0 then
            local lib = QG.GetHBDPins and QG.GetHBDPins()
            if lib and lib.RemoveAllWorldMapIcons then pcall(lib.RemoveAllWorldMapIcons, lib, REF) end
        end
        RT.logPinCount, RT.worldPinCount = 0, 0
    end
    refreshViews()
end

QG:On("GUIDE_ACTIVITY_CHANGED", reconcileAvailability)
QG:On("SETTING_CHANGED", function(key)
    if key == "turnInRoute" or key == "*" then
        if not QG:Get("turnInRoute") then RT.view = false end
        reconcileAvailability()
    end
    if not RT.Enabled() then return end
    if key == "trackerRouteLine" or key == "routeArrow" or key == "routeFlights" or key == "*" then
        RT.MarkDirty()
        RT.SyncArrow()
        RT.SyncMapPins()
        refreshViews()
    end
end)

-- test hook
function RT._reset()
    cache, dirty, builtAt, builtFrom = nil, true, -1e9, nil
    arrowKey, automaticWaypoint, routeWasEnabled, RT.view = nil, nil, nil, false
end
