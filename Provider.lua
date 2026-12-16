-- Questing Gate - Data-source layer.
-- The rest of the addon talks only to QG.Data, so a different database can be
-- swapped in later (our own, grown from places you visit) without changing
-- the screens. Providers are read-only at this layer.
--
-- "questiedb" reads the optional QuestieDB add-on at runtime (LibQuestieDB /
-- QuestDB / NpcDB / ItemDB / ObjectDB only — never Questie UI globals).
-- "own" serves data this character has recorded. "none" is the empty fallback
-- so every current feature still works when no database is present.
local _, QG = ...

QG.Providers = QG.Providers or {}
local P = QG.Providers
P.list = P.list or {}
P.activeName = "none"

------------------------------------------------------------------------
-- Small helpers
------------------------------------------------------------------------
local function okp(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c, d = pcall(fn, ...)
    if ok then return a, b, c, d end
end

local function band(a, b)
    -- Always a 53-bit-safe AND. LuaBitOp / bit32 truncate at 32 bits and
    -- would drop Forever race-mask bits 32 and 33 (QuestieDB's own comment
    -- calls this out). The math loop is exact for every integer the
    -- double can hold.
    a, b = math.floor(tonumber(a) or 0), math.floor(tonumber(b) or 0)
    if a < 0 then a = a % 2^53 end
    if b < 0 then b = b % 2^53 end
    local r, p = 0, 1
    while a > 0 and b > 0 do
        if a % 2 == 1 and b % 2 == 1 then r = r + p end
        a, b, p = math.floor(a / 2), math.floor(b / 2), p * 2
    end
    return r
end

-- Coordinates from a database are usually 0-100; our own records are 0-1.
local function normXY(x, y)
    x, y = tonumber(x), tonumber(y)
    if not x or not y then return nil end
    if x > 1 or y > 1 then x, y = x / 100, y / 100 end
    if x < 0 or y < 0 or x > 1 or y > 1 then return nil end
    return x, y
end

local function vec(x, y)
    if CreateVector2D then
        local v = okp(CreateVector2D, x, y)
        if v then return v end
    end
    return { x = x, y = y, GetXY = function() return x, y end }
end

-- Upstream HereBeDragons (BSD, Nevcairiel), for zone↔world math and
-- (in MapWorld) pins on WorldMapFrame. Silent if the library is missing.
function QG.GetHBD()
    if QG._hbd == false then return nil end
    if QG._hbd then return QG._hbd end
    local lib
    if LibStub then
        local ok, a = pcall(function() return LibStub("HereBeDragons-2.0", true) end)
        if ok then lib = a end
    end
    if lib and lib.GetWorldCoordinatesFromZone then
        QG._hbd = lib
        return lib
    end
    QG._hbd = false
    return nil
end

function QG.GetHBDPins()
    if QG._hbdPins == false then return nil end
    if QG._hbdPins then return QG._hbdPins end
    local lib
    if LibStub then
        local ok, a = pcall(function() return LibStub("HereBeDragons-Pins-2.0", true) end)
        if ok then lib = a end
    end
    if lib and lib.AddWorldMapIconMap then
        QG._hbdPins = lib
        return lib
    end
    QG._hbdPins = false
    return nil
end

function P.Project(fromMap, x, y, toMap, allowOutside)
    if not fromMap or not toMap or not x or not y then return nil end
    local function finish(px, py)
        if not px or not py then return nil end
        if not allowOutside and (px < 0 or py < 0 or px > 1 or py > 1) then return nil end
        return px, py
    end
    if fromMap == toMap then return finish(x, y) end
    -- Prefer upstream HereBeDragons (Forever-calibrated world rectangles).
    local HBD = QG.GetHBD and QG.GetHBD()
    if HBD and HBD.GetWorldCoordinatesFromZone and HBD.GetZoneCoordinatesFromWorldInstance then
        local wx, wy, instance = HBD:GetWorldCoordinatesFromZone(x, y, fromMap)
        if wx and wy and instance then
            local px, py = HBD:GetZoneCoordinatesFromWorldInstance(wx, wy, instance, toMap, false)
            if px and py then return finish(px, py) end
        end
    end
    -- Fallback: the game's C_Map world-pos APIs.
    if not (C_Map and C_Map.GetWorldPosFromMapPos and C_Map.GetMapPosFromWorldPos) then return nil end
    local continent, world = okp(C_Map.GetWorldPosFromMapPos, fromMap, vec(x, y))
    if not world then return nil end
    local _, pos = okp(C_Map.GetMapPosFromWorldPos, continent, world, toMap)
    if not pos then return nil end
    local px, py
    if pos.GetXY then px, py = pos:GetXY() else px, py = pos.x, pos.y end
    return finish(px, py)
end
local function playerLevel()
    return (UnitLevel and QG.SV(UnitLevel("player"))) or 1
end

local function isTrivial(level)
    level = tonumber(level) or 0
    if level <= 0 then return false end
    local green = (GetQuestGreenRange and GetQuestGreenRange()) or 5
    return level < playerLevel() - green
end

-- Session cache so marks update immediately on accept / turn-in, even
-- when the game API lags behind. Keep justAccepted until the log catches
-- up or the game confirms that the quest was removed or turned in.
-- justTurnedIn stays for the session: a completed quest must not
-- reappear if the flagged-complete API is missing.
local justAccepted, justTurnedIn = {}, {}

function QG.QuestTurnInConfirmed(id)
    return justTurnedIn[id] == true
end

local function apiFlaggedComplete(id)
    if QG.QuestIsFlaggedCompleted then
        return QG.QuestIsFlaggedCompleted(id) and true or false
    end
    if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then
        local v = okp(C_QuestLog.IsQuestFlaggedCompleted, id)
        if v ~= nil then return v and true or false end
    end
    if IsQuestFlaggedCompleted then
        local v = okp(IsQuestFlaggedCompleted, id)
        if v ~= nil then return v and true or false end
    end
    return false
end

local function flaggedComplete(id)
    if not id then return false end
    if justTurnedIn[id] then return true end
    return apiFlaggedComplete(id)
end

local function apiInLog(id)
    if QG.QuestIsOnQuest then
        return QG.QuestIsOnQuest(id) and true or false
    end
    if C_QuestLog and C_QuestLog.IsOnQuest then
        local v = okp(C_QuestLog.IsOnQuest, id)
        if v ~= nil then return v and true or false end
    end
    if C_QuestLog and C_QuestLog.GetLogIndexForQuestID then
        local i = okp(C_QuestLog.GetLogIndexForQuestID, id)
        return i and i > 0
    end
    if GetQuestLogIndexByID then
        local i = okp(GetQuestLogIndexByID, id)
        return i and i > 0
    end
    return false
end

local function inLog(id)
    if not id then return false end
    if QG.QuestTurnInConfirmed(id) then return false end
    if justAccepted[id] then return true end
    return apiInLog(id)
end

local function nativeLogQuestIds()
    if QG.QuestLogIds then
        return QG.QuestLogIds()
    end
    local ids = {}
    if not (C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo) then return ids end
    local n = C_QuestLog.GetNumQuestLogEntries() or 0
    n = tonumber(n) or 0
    for i = 1, n do
        local info = C_QuestLog.GetInfo(i)
        if info and info.questID and not info.isHeader then
            ids[#ids + 1] = info.questID
        end
    end
    return ids
end

local function logQuestIds()
    local ids, present = {}, {}
    for _, id in ipairs(nativeLogQuestIds()) do
        if not QG.QuestTurnInConfirmed(id) then
            ids[#ids + 1] = id
            present[id] = true
        end
    end
    for id in pairs(justAccepted) do
        if not present[id] then ids[#ids + 1] = id end
    end
    return ids
end

local function questIsComplete(id)
    if not id then return false end
    if QG.QuestIsComplete then return QG.QuestIsComplete(id) and true or false end
    if C_QuestLog and C_QuestLog.IsComplete then
        local v = okp(C_QuestLog.IsComplete, id)
        if v ~= nil then return v and true or false end
    end
    return false
end

-- Ready to turn in: the log says complete, OR every objective row is
-- finished. On some clients IsComplete is late or missing, which used
-- to hide the "?" and also (once all rows were finished) the objective
-- dots — leaving a complete quest with no mark at Sentinel Hill.
local function questObjectives(id)
    return C_QuestLog and C_QuestLog.GetQuestObjectives and okp(C_QuestLog.GetQuestObjectives, id)
end

local function allObjectivesFinished(objs)
    if type(objs) ~= "table" or #objs == 0 then return false end
    for _, o in ipairs(objs) do
        if not o.finished then return false end
    end
    return true
end

local function questReadyToTurnIn(id)
    return questIsComplete(id) or allObjectivesFinished(questObjectives(id))
end

local function seedCompletedCache()
    if GetQuestsCompleted then
        local t = okp(GetQuestsCompleted)
        if type(t) == "table" then
            for id, v in pairs(t) do
                if v and type(id) == "number" and not justTurnedIn[id] then
                    justTurnedIn[id] = "history"
                end
            end
        end
    end
end

local function noteAccepted(qid)
    if type(qid) == "number" and qid > 0 then
        justAccepted[qid] = true
        justTurnedIn[qid] = nil
    end
end

local function noteTurnedIn(qid)
    if type(qid) == "number" and qid > 0 then
        justTurnedIn[qid] = true
        justAccepted[qid] = nil
    end
end

local function reconcileCache()
    if not next(justAccepted) then return end
    for _, id in ipairs(nativeLogQuestIds()) do
        justAccepted[id] = nil
    end
end

-- Public Classic race / class bitmasks (game values, not from any add-on).
local RACE = {
    Human = 1, Orc = 2, Dwarf = 4, NightElf = 8, Scourge = 16, Undead = 16,
    Tauren = 32, Gnome = 64, Troll = 128, Goblin = 256, BloodElf = 512, Draenei = 1024,
    Worgen = 2097152, Pandaren = 8388608,
}
local CLASS = {
    WARRIOR = 1, PALADIN = 2, HUNTER = 4, ROGUE = 8, PRIEST = 16,
    DEATHKNIGHT = 32, SHAMAN = 64, MAGE = 128, WARLOCK = 256, MONK = 512, DRUID = 1024,
}
-- QuestieDB Forever uses two extra bits for Skyborne, split by race ID.
local SKYBORNE = { [95] = 4294967296, [96] = 8589934592 }
local ALLIANCE = 1 + 4 + 8 + 64 + 1024 + 2097152 + SKYBORNE[95]
local HORDE = 2 + 16 + 32 + 128 + 256 + 512 + SKYBORNE[96]

local function exactPlayerRaceMask()
    local name, token, id = QG.SV(okp(UnitRace, "player"))
    if SKYBORNE[id] then return SKYBORNE[id] end
    if token == "Skyborne" then
        local side = QG.SV(okp(UnitFactionGroup, "player"))
        if side == "Alliance" then return SKYBORNE[95] end
        if side == "Horde" then return SKYBORNE[96] end
    end
    return RACE[token] or RACE[name]
end

local function playerRaceMask()
    local exact = exactPlayerRaceMask()
    if exact then return exact end
    local fg = UnitFactionGroup and QG.SV(UnitFactionGroup("player"))
    if fg == "Alliance" then return ALLIANCE end
    if fg == "Horde" then return HORDE end
    return 0
end

local function playerClassMask()
    -- Same first-return trap as playerRaceMask: `and` would drop the
    -- class file token, leave the mask at 0, and hide every
    -- class-restricted quest from everyone, including that class.
    local name, token
    if UnitClass then
        name, token = QG.SV(UnitClass("player"))
    end
    if token and CLASS[token] then return CLASS[token] end
    if name and CLASS[name] then return CLASS[name] end
    if type(name) == "string" and CLASS[string.upper(name)] then
        return CLASS[string.upper(name)]
    end
    return 0
end

local function idList(t)
    if type(t) ~= "table" then return {} end
    local out = {}
    for _, v in ipairs(t) do
        if type(v) == "number" then out[#out + 1] = v
        elseif type(v) == "table" and type(v[1]) == "number" then out[#out + 1] = v[1] end
    end
    return out
end

------------------------------------------------------------------------
-- Empty provider (always ready; no locations)
------------------------------------------------------------------------
local none = { name = "none" }
function none:IsReady() return true end
function none:Describe() return "no database" end
function none:GetQuest() return nil end
function none:GetNpc() return nil end
function none:GetItem() return nil end
function none:GetObject() return nil end
function none:EachQuest(cb, done) if done then done() end end
function none:AreaToMap() return nil end
function none:MapToAreas() return {} end
P.list.none = none

------------------------------------------------------------------------
-- QuestieDB provider — read-only, no Questie UI globals
------------------------------------------------------------------------
local qdb = { name = "questiedb", ready = false, L = nil, areaToMap = {}, mapToAreas = {} }

local function field(entity, id, key)
    if not entity or not id then return nil end
    local fn = entity[key]
    if type(fn) == "function" then
        local v = okp(fn, id)
        if v ~= nil then return v end
    end
    if type(entity.Get) == "function" then
        return okp(entity.Get, id, key)
    end
end

local function eatZoneTable(self, t)
    if type(t) == "string" then
        local loader = loadstring or load
        if loader then
            local fn = okp(loader, t)
            if type(fn) == "function" then t = okp(fn) end
        end
        -- Some clients block loadstring. Scan "[area]=uiMap" pairs ourselves.
        if type(t) == "string" then
            local parsed = {}
            for a, m in t:gmatch("%[(%d+)%]%s*=%s*(%-?%d+)") do
                parsed[tonumber(a)] = tonumber(m)
            end
            t = parsed
        end
    end
    if type(t) ~= "table" then return end
    for k, v in pairs(t) do
        if type(k) == "number" and type(v) == "number" and v > 0 then
            self.areaToMap[k] = v
        end
    end
end

local function buildZoneMaps(self, L)
    self.areaToMap, self.mapToAreas = {}, {}
    local support = L and L.Support
    local get = support and support.Get
    local zone = type(get) == "function" and (okp(get, "ZoneDB") or okp(get, "Zone"))
    if not zone and type(L) == "table" then
        zone = L.ZoneDB or L.Zone
    end
    if not zone then zone = _G.ZoneDB end
    local priv = zone and (zone.private or zone)
    if type(priv) == "table" then
        eatZoneTable(self, priv.areaIdToUiMapId)
        eatZoneTable(self, priv.areaIdToUiMapIdOverride)
        eatZoneTable(self, zone.areaIdToUiMapId)
        -- beta.33.3: sub-zones (Moonbrook, Sentinel Hill, ...) that have
        -- no map of their own resolve through their parent zone, and an
        -- override of 0 means "never show" (e.g. the Deeprun Tram).
        self.parentArea, self.suppressed = {}, {}
        local function eatParents(t)
            if type(t) == "string" then
                local loader = loadstring or load
                local fn = loader and okp(loader, t)
                t = (type(fn) == "function" and okp(fn)) or t
                if type(t) == "string" then
                    local parsed = {}
                    for a, p in t:gmatch("%[(%d+)%]%s*=%s*(%d+)") do parsed[tonumber(a)] = tonumber(p) end
                    t = parsed
                end
            end
            if type(t) ~= "table" then return end
            for k, v in pairs(t) do
                if type(k) == "number" and type(v) == "number" and v > 0 and k ~= v then self.parentArea[k] = v end
            end
        end
        eatParents(priv.subZoneToParentZone)
        eatParents(priv.subZoneToParentZoneOverride)
        local function eatSuppressed(t)
            if type(t) == "string" then
                for a, m in t:gmatch("%[(%d+)%]%s*=%s*(%-?%d+)") do
                    if tonumber(m) == 0 and tonumber(a) ~= 0 then self.suppressed[tonumber(a)] = true end
                end
            elseif type(t) == "table" then
                for k, v in pairs(t) do if v == 0 and k ~= 0 then self.suppressed[k] = true end end
            end
        end
        eatSuppressed(priv.areaIdToUiMapIdOverride)
        for a in pairs(self.suppressed) do self.areaToMap[a] = nil end
    end
    for area, map in pairs(self.areaToMap) do
        self.mapToAreas[map] = self.mapToAreas[map] or {}
        local list = self.mapToAreas[map]
        list[#list + 1] = area
    end
end

-- Public Classic areaId -> uiMapID fallback (vanilla Eastern Kingdoms and
-- Kalimdor, from the game's own AreaTable / UiMapID). Used only when
-- QuestieDB's ZoneDB table is missing a zone, so pins are not dropped
-- or placed on a guessed id. This is game data, not copied from Questie.
local FALLBACK_AREA_TO_UIMAP = {
    [1] = 1426, [3] = 1418, [4] = 1419, [8] = 1435, [10] = 1431, [11] = 1437,
    [12] = 1429, [14] = 1411, [15] = 1445, [16] = 1447, [17] = 1413, [28] = 1422, [33] = 1434,
    [36] = 1416, [38] = 1432, [40] = 1436, [41] = 1430, [44] = 1433, [45] = 1417,
    [46] = 1428, [47] = 1425, [51] = 1427, [85] = 1420, [130] = 1421, [139] = 1423,
    [141] = 1438, [148] = 1439, [215] = 1412, [267] = 1424, [331] = 1440,
    [357] = 1444, [361] = 1448, [400] = 1441, [405] = 1443, [406] = 1442,
    [440] = 1446, [490] = 1449, [493] = 1450, [618] = 1452, [1377] = 1451,
    [1497] = 1458, [1519] = 1453, [1537] = 1455, [1637] = 1454, [1638] = 1456,
    [1657] = 1457,
}

-- Flatten a QuestieDB spawn list { [areaId] = { {x,y}, ... } } into our {mapID,x,y}.
local function flattenSpawns(self, spawns)
    local out = {}
    if type(spawns) ~= "table" then return out end
    for area, coords in pairs(spawns) do
        if type(coords) == "table" then
            local map = self:AreaToMap(area)
            if map then
                for _, c in ipairs(coords) do
                    if type(c) == "table" then
                        local x, y = normXY(c[1] or c.x or c.X, c[2] or c.y or c.Y)
                        if x then out[#out + 1] = { mapID = map, x = x, y = y, area = area } end
                    end
                end
            end
        end
    end
    return out
end

-- Waypoints: { [areaId] = { { {x,y}, {x,y}, ... }, ... } } — a list of paths per zone.
local function flattenWaypoints(self, wp)
    local out = {}
    if type(wp) ~= "table" then return out end
    for area, paths in pairs(wp) do
        if type(paths) == "table" then
            local map = self:AreaToMap(area)
            if map then
                -- A single path may be a flat list of points; or a list of paths.
                local function asPath(path)
                    if type(path) ~= "table" then return end
                    local pts = {}
                    for _, c in ipairs(path) do
                        if type(c) == "table" then
                            local x, y = normXY(c[1] or c.x or c.X, c[2] or c.y or c.Y)
                            if x then pts[#pts + 1] = { x = x, y = y } end
                        end
                    end
                    if #pts >= 2 then out[#out + 1] = { mapID = map, points = pts, area = area } end
                end
                if paths[1] and type(paths[1]) == "table" and type(paths[1][1]) == "table" then
                    for _, path in ipairs(paths) do asPath(path) end
                else
                    asPath(paths)
                end
            end
        end
    end
    return out
end

function qdb:AreaToMap(area)
    if not area then return nil end
    if self.areaToMap[area] then return self.areaToMap[area] end
    if self.suppressed and self.suppressed[area] then return nil end
    -- beta.33.3: a sub-zone without its own map uses its parent zone's map
    -- (QuestieDB's subZoneToParentZone; up to a few levels).
    local p, guard = self.parentArea and self.parentArea[area], 0
    while p and guard < 6 do
        if self.areaToMap[p] then
            self.areaToMap[area] = self.areaToMap[p]
            return self.areaToMap[p]
        end
        if FALLBACK_AREA_TO_UIMAP[p] then return FALLBACK_AREA_TO_UIMAP[p] end
        p, guard = self.parentArea[p], guard + 1
    end
    -- Known Classic areaIds first, before treating the raw number as a
    -- uiMapID: C_Map.GetMapInfo(1519) may return some other map (or a
    -- stub) and would otherwise swallow Stormwind's area id.
    local fb = FALLBACK_AREA_TO_UIMAP[area]
    if fb then
        if not (C_Map and C_Map.GetMapInfo) then return fb end
        local info = okp(C_Map.GetMapInfo, fb)
        if info or not C_Map.GetMapInfo then return fb end
        -- Client doesn't know this uiMapID (retail vs Classic). Still
        -- return it so a fixture / this client's missing info doesn't
        -- drop the pin in tests; in-game SetMap on a bad id just hides.
        return fb
    end
    -- beta.33.3: never guess that an area id is also a map id when the
    -- database gave us its zone tables (that put marks on unrelated maps).
    if next(self.areaToMap) ~= nil then
        self.unmapped = self.unmapped or {}
        self.unmapped[area] = (self.unmapped[area] or 0) + 1
        return nil
    end
    if C_Map and C_Map.GetMapInfo and okp(C_Map.GetMapInfo, area) then return area end
    return nil
end
function qdb:MapToAreas(mapID)
    return (mapID and self.mapToAreas[mapID]) or {}
end

function qdb:IsReady() return self.ready and self.Quest ~= nil end
function qdb:Describe()
    if self:IsReady() then return "quest database (ready)" end
    if self.tried then return "quest database (not usable)" end
    return "quest database (not loaded)"
end

local function entityOf(self, kind)
    if kind == "Quest" then return self.Quest end
    if kind == "Npc" then return self.Npc end
    if kind == "Item" then return self.Item end
    if kind == "Object" then return self.Object end
end

local function asFieldText(v)
    if v == nil then return nil end
    if QG.AsText then
        local s = QG.AsText(v)
        return (s ~= "") and s or nil
    end
    if type(v) == "string" then return v end
    if type(v) == "number" then return tostring(v) end
    return nil
end

function qdb:GetQuest(id)
    local E = self.Quest
    if not E or not id then return nil end
    if E.Exists and not okp(E.Exists, id) then return nil end
    local name = asFieldText(field(E, id, "name"))
    if not name and not field(E, id, "questLevel") then return nil end
    local starters, finishers, objectives = {}, {}, {}
    local sb = field(E, id, "startedBy")
    if type(sb) == "table" then
        for _, nid in ipairs(idList(sb[1])) do starters[#starters + 1] = { kind = "npc", id = nid } end
        for _, oid in ipairs(idList(sb[2])) do starters[#starters + 1] = { kind = "object", id = oid } end
        for _, iid in ipairs(idList(sb[3])) do starters[#starters + 1] = { kind = "item", id = iid } end
    end
    local fb = field(E, id, "finishedBy")
    if type(fb) == "table" then
        for _, nid in ipairs(idList(fb[1])) do finishers[#finishers + 1] = { kind = "npc", id = nid } end
        for _, oid in ipairs(idList(fb[2])) do finishers[#finishers + 1] = { kind = "object", id = oid } end
    end
    local ob = field(E, id, "objectives")
    local ordering = self.L and self.L.ObjectiveFirst or {}
    local function append(o, first)
        if first and first[id] then table.insert(objectives, 1, o)
        else objectives[#objectives + 1] = o end
    end
    if type(ob) == "table" then
        local kinds = {"npc", "object", "item"}
        for group = 1, 3 do
            local first = group == 2 and ordering.objectObjectiveFirst or group == 3 and ordering.itemObjectiveFirst
            for index, row in ipairs(ob[group] or {}) do
                if type(row) == "table" and row[1] then
                    append({kind = kinds[group], id = row[1], text = asFieldText(row[2]), iconFile = row[3], sourceGroup = group, sourceIndex = index}, first)
                end
            end
        end
        local rep = ob[4]
        if type(rep) == "table" and type(rep[1]) == "number" then
            append({kind = "reputation", id = rep[1], value = rep[2], sourceGroup = 4})
        end
        for index, row in ipairs(ob[5] or {}) do
            if type(row) == "table" then
                local ids = idList(row[1])
                append({kind = "npc", id = row[2] or ids[1], ids = ids, text = asFieldText(row[3]), iconFile = row[4], sourceGroup = 5, sourceIndex = index}, ordering.killCreditObjectiveFirst)
            end
        end
        for index, row in ipairs(ob[6] or {}) do
            if type(row) == "table" and row[1] then
                append({kind = "spell", id = row[1], text = asFieldText(row[2]), itemId = row[3], sourceGroup = 6, sourceIndex = index}, ordering.spellObjectiveFirst)
            end
        end
    end
    local trigger = field(E, id, "triggerEnd")
    if type(trigger) == "table" then
        append({kind = "event", id = 0, text = asFieldText(trigger[1]), spawns = flattenSpawns(self, trigger[2])}, ordering.eventObjectiveFirst)
    end
    for index, o in ipairs(objectives) do
        o.databaseIndex = index
        -- Spell/event objectives can have no text but have a defined order in
        -- the database, including its ObjectiveFirst corrections.
        if o.kind == "spell" or o.kind == "event" then o.objectiveIndex = index end
    end
    -- Hidden-objective rows carry either explicit locations or typed entity
    -- references, and optionally the live objective they depend on.
    for index, row in ipairs(field(E, id, "extraObjectives") or {}) do
        if type(row) == "table" then
            local refs = {}
            for _, ref in ipairs(type(row[5]) == "table" and row[5] or {}) do
                local kind = type(ref) == "table" and ({monster="npc", object="object", item="item"})[ref[1]]
                if kind and tonumber(ref[2]) then refs[#refs + 1] = {kind = kind, id = tonumber(ref[2])} end
            end
            append({kind = "extra", id = index, text = asFieldText(row[3]), iconFile = row[2],
                objectiveIndex = tonumber(row[4]), references = refs,
                spawns = #refs == 0 and flattenSpawns(self, row[1]) or {}})
        end
    end
    -- Hidden required items are objectives after pickup, never acceptance gates.
    local items = {}
    for _, o in ipairs(objectives) do if o.kind == "item" then items[o.id] = true end end
    for _, itemId in ipairs(field(E, id, "requiredSourceItems") or {}) do
        if type(itemId) == "number" and itemId > 0 and not items[itemId] then
            append({kind = "item", id = itemId, hiddenSource = true})
            items[itemId] = true
        end
    end
    return {
        id = id, name = name, level = field(E, id, "questLevel"),
        requiredLevel = field(E, id, "requiredLevel"),
        requiredMaxLevel = field(E, id, "requiredMaxLevel"),
        requiredRaces = field(E, id, "requiredRaces"),
        requiredClasses = field(E, id, "requiredClasses"),
        specialFlags = field(E, id, "specialFlags") or 0,
        preQuestSingle = field(E, id, "preQuestSingle"),
        preQuestGroup = field(E, id, "preQuestGroup"),
        exclusiveTo = field(E, id, "exclusiveTo"),
        parentQuest = field(E, id, "parentQuest"),
        nextQuest = field(E, id, "nextQuestInChain"),
        childQuests = field(E, id, "childQuests"),
        questFlags = field(E, id, "questFlags") or 0,
        zoneOrSort = field(E, id, "zoneOrSort"),
        sourceItemId = field(E, id, "sourceItemId"),
        requiredSourceItems = field(E, id, "requiredSourceItems"),
        requiredMinRep = field(E, id, "requiredMinRep") or field(E, id, "minReputation"),
        requiredMaxRep = field(E, id, "requiredMaxRep") or field(E, id, "maxReputation"),
        requiredSkill = field(E, id, "requiredSkill"),
        requiredSpell = field(E, id, "requiredSpell"),
        requiredSpecialization = field(E, id, "requiredSpecialization"),
        availableUntilCompleted = field(E, id, "availableUntilCompleted"),
        availableStartingWith = field(E, id, "availableStartingWith"),
        requiredRanks = field(E, id, "requiredRanks"),
        disabledByQuest = field(E, id, "disabledByQuest"),
        extraObjectives = field(E, id, "extraObjectives"),
        objectiveTextLines = field(E, id, "objectivesText"),
        hidden = field(E, id, "hidden") or field(E, id, "hiddenQuest"),
        breadcrumbs = field(E, id, "breadcrumbs"),
        breadcrumbFor = field(E, id, "breadcrumbForQuestId"),
        triggerEnd = field(E, id, "triggerEnd"),   -- beta.37: escort / event text
        -- Optional prose (many QuestieDB builds have none; we only show it
        -- when present, and never invent it).
        description = asFieldText(field(E, id, "description") or field(E, id, "questDescription")),
        objectivesText = asFieldText(field(E, id, "objectivesText") or field(E, id, "objectiveText")),
        starters = starters, finishers = finishers, objectives = objectives,
    }
end

function qdb:GetNpc(id)
    local E = self.Npc
    if not E or not id then return nil end
    if E.Exists and not okp(E.Exists, id) then return nil end
    return {
        id = id, name = asFieldText(field(E, id, "name")),
        starts = field(E, id, "questStarts"), ends = field(E, id, "questEnds"),
        spawns = flattenSpawns(self, field(E, id, "spawns")),
        waypoints = flattenWaypoints(self, field(E, id, "waypoints")),
        npcFlags = field(E, id, "npcFlags") or 0,
        subName = field(E, id, "subName"),
        friendlyToFaction = field(E, id, "friendlyToFaction"),
        faction = field(E, id, "faction"),
    }
end

function qdb:GetItem(id)
    local E = self.Item
    if not E or not id then return nil end
    if E.Exists and not okp(E.Exists, id) then return nil end
    return {
        id = id, name = asFieldText(field(E, id, "name")),
        npcDrops = idList(field(E, id, "npcDrops")),
        objectDrops = idList(field(E, id, "objectDrops")),
        itemDrops = idList(field(E, id, "itemDrops")),
        vendors = idList(field(E, id, "vendors")),
        startQuest = field(E, id, "startQuest"),
    }
end

function qdb:GetObject(id)
    local E = self.Object
    if not E or not id then return nil end
    if E.Exists and not okp(E.Exists, id) then return nil end
    return {
        id = id, name = asFieldText(field(E, id, "name")),
        starts = field(E, id, "questStarts"), ends = field(E, id, "questEnds"),
        spawns = flattenSpawns(self, field(E, id, "spawns")),
    }
end

function qdb:EachQuest(cb, done)
    local E = self.Quest
    if not E or type(E.GetAllIds) ~= "function" then if done then done() end return end
    local ids = okp(E.GetAllIds)
    if type(ids) ~= "table" then if done then done() end return end
    -- hashmap form
    if ids[1] == nil then
        local arr = {}
        for k in pairs(ids) do if type(k) == "number" then arr[#arr + 1] = k end end
        ids = arr
    end
    local i, n, BATCH = 0, #ids, (QG.Perf and QG.Perf.Batch and QG.Perf.Batch()) or 80
    local function slice()
        local stop = math.min(i + BATCH, n)
        while i < stop do
            i = i + 1
            cb(ids[i])
        end
        if i < n then
            if C_Timer and C_Timer.After and not QG._syncIndex then
                C_Timer.After(0, slice)
            else
                slice()
            end
        elseif done then
            done()
        end
    end
    if n == 0 then if done then done() end else slice() end
end

function qdb:EachEntity(kind, cb, done)
    local E = entityOf(self, kind)
    if not E or type(E.GetAllIds) ~= "function" then if done then done() end return end
    local ids = okp(E.GetAllIds)
    if type(ids) ~= "table" then if done then done() end return end
    if ids[1] == nil then
        local arr = {}
        for k in pairs(ids) do if type(k) == "number" then arr[#arr + 1] = k end end
        ids = arr
    end
    local i, n, BATCH = 0, #ids, (QG.Perf and QG.Perf.Batch and QG.Perf.Batch()) or 80
    local function slice()
        local stop = math.min(i + BATCH, n)
        while i < stop do
            i = i + 1
            cb(ids[i])
        end
        if i < n then
            if C_Timer and C_Timer.After and not QG._syncIndex then
                C_Timer.After(0, slice)
            else
                slice()
            end
        elseif done then
            done()
        end
    end
    if n == 0 then if done then done() end else slice() end
end
function qdb:EachNpc(cb, done) self:EachEntity("Npc", cb, done) end
function qdb:EachItem(cb, done) self:EachEntity("Item", cb, done) end
function qdb:EachObject(cb, done) self:EachEntity("Object", cb, done) end

function qdb:IdsByName(kind, name)
    local E = entityOf(self, kind)
    if not E or type(E.IdsByName) ~= "function" or type(name) ~= "string" then return nil end
    return okp(E.IdsByName, name)
end

function qdb:TryAttach()
    self.tried = true
    local L = _G.LibQuestieDB
    -- Standalone QuestieDB publishes LibQuestieDB and the entity globals.
    -- Never require a Questie (UI) global — Scott runs QuestieDB alone.
    local Quest = (type(L) == "table" and L.Quest) or _G.QuestDB
    local Npc = (type(L) == "table" and L.Npc) or _G.NpcDB
    local Item = (type(L) == "table" and L.Item) or _G.ItemDB
    local Object = (type(L) == "table" and L.Object) or _G.ObjectDB
    if type(Quest) ~= "table" or type(Npc) ~= "table" then
        self.ready = false
        return false
    end
    if type(L) == "table" and type(L.RequireContract) == "function" then
        -- Written against contract 4 (QuestieDB 1.0.15 on Forever). Range check
        -- is theirs; we still attach if Get exists, and warn once on mismatch.
        local ok, msg = L.RequireContract(4)
        if not ok and not self.warnContract then
            self.warnContract = true
            QG:Print("the quest database add-on is a different version than expected; some map marks may be missing.")
        end
    end
    self.L, self.Quest, self.Npc, self.Item, self.Object = L, Quest, Npc, Item, Object
    if type(L) == "table" then pcall(buildZoneMaps, self, L) end
    self.ready = true
    return true
end
P.list.questiedb = qdb

------------------------------------------------------------------------
-- Own-data provider + recorder (places the player actually visits)
-- Default ON from 1.3.0 (Scott, 2:02 PM PT). Never copies Questie data.
------------------------------------------------------------------------
local function store()
    QuestingGateDB = QuestingGateDB or {}
    local d = QuestingGateDB.ownData
    if type(d) ~= "table" then
        d = { version = 1, givers = {}, finishers = {}, objectives = {}, npcs = {}, objects = {} }
        QuestingGateDB.ownData = d
    end
    d.givers = d.givers or {}
    d.finishers = d.finishers or {}
    d.objectives = d.objectives or {}
    d.npcs = d.npcs or {}
    d.objects = d.objects or {}
    d.drops = d.drops or {}       -- [itemId][npcId] = { kills, loots }
    d.townsfolk = d.townsfolk or {} -- [npcId] = { flags, role, mapID, x, y }
    d.routes = d.routes or {}     -- [npcId] = { { mapID, x, y }, ... }
    d.quests = d.quests or {}     -- [questId] = { name, level, requiredLevel } — never copied from Questie
    return d
end

local function playerPos()
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return nil end
    local map = QG.SV(C_Map.GetBestMapForUnit("player"))
    local pos = map and QG.SV(C_Map.GetPlayerMapPosition(map, "player"))
    if not pos then return nil end
    local x, y
    if pos.GetXY then x, y = pos:GetXY() else x, y = pos.x, pos.y end
    x = QG.Plain and QG.Plain(x) or x
    y = QG.Plain and QG.Plain(y) or y
    if not x then return nil end
    return map, x, y
end

local function npcIdFromGuid(guid)
    if type(guid) ~= "string" then return nil end
    local id = guid:match("[Cc]reature%-%d+%-%d+%-%d+%-%d+%-(%d+)")
        or guid:match("[Vv]ehicle%-%d+%-%d+%-%d+%-%d+%-(%d+)")
    return tonumber(id)
end

local function recordSpot(list, kind, id, name, map, x, y)
    if not id or not map or not x then return end
    -- de-dupe near-identical spots
    for _, s in ipairs(list) do
        if s.kind == kind and s.id == id and s.mapID == map then
            local dx, dy = (s.x or 0) - x, (s.y or 0) - y
            if dx * dx + dy * dy < 0.0004 then return end
        end
    end
    list[#list + 1] = { kind = kind, id = id, name = name, mapID = map, x = x, y = y }
end

local own = { name = "own" }
function own:IsReady() return true end
function own:HasData()
    local d = QuestingGateDB and QuestingGateDB.ownData
    if type(d) ~= "table" then return false end
    return next(d.givers or {}) or next(d.finishers or {}) or next(d.objectives or {})
end
function own:Describe()
    if self:HasData() then return "your recorded places" end
    return "your recorded places (empty)"
end

function own:GetQuest(id)
    local d = store()
    local g, f, o = d.givers[id], d.finishers[id], d.objectives[id]
    if not g and not f and not o then return nil end
    local meta = d.quests and d.quests[id]
    local name = asFieldText((meta and meta.name)
        or (C_QuestLog and C_QuestLog.GetTitleForQuestID and okp(C_QuestLog.GetTitleForQuestID, id))
        or nil)
    local starters, finishers, objectives = {}, {}, {}
    for _, s in ipairs(g or {}) do starters[#starters + 1] = { kind = s.kind, id = s.id } end
    for _, s in ipairs(f or {}) do finishers[#finishers + 1] = { kind = s.kind, id = s.id } end
    if type(o) == "table" then
        for key, row in pairs(o) do
            if type(row) == "table" and row.id then
                objectives[#objectives + 1] = { kind = row.kind or "npc", id = row.id, text = asFieldText(row.name) }
            end
        end
    end
    return {
        id = id, name = name,
        level = meta and meta.level,
        requiredLevel = meta and meta.requiredLevel,
        starters = starters, finishers = finishers, objectives = objectives,
        specialFlags = 0,
        _fromOwn = true,
    }
end

local function spotsFor(kind, id)
    local d = store()
    local out = {}
    local function take(rows)
        for _, s in ipairs(rows or {}) do
            if s.kind == kind and s.id == id and s.mapID and s.x then
                out[#out + 1] = { mapID = s.mapID, x = s.x, y = s.y }
            end
        end
    end
    for _, rows in pairs(d.givers) do take(rows) end
    for _, rows in pairs(d.finishers) do take(rows) end
    for _, bucket in pairs(d.objectives) do
        if type(bucket) == "table" then
            for _, row in pairs(bucket) do
                if type(row) == "table" and row.kind == kind and row.id == id then
                    for _, s in ipairs(row.spots or {}) do
                        if s.mapID and s.x then out[#out + 1] = { mapID = s.mapID, x = s.x, y = s.y } end
                    end
                end
            end
        end
    end
    return out
end

function own:GetNpc(id)
    local d = store()
    local n = d.npcs[id]
    local starts, ends = {}, {}
    for qid, rows in pairs(d.givers) do
        for _, s in ipairs(rows) do if s.kind == "npc" and s.id == id then starts[#starts + 1] = qid end end
    end
    for qid, rows in pairs(d.finishers) do
        for _, s in ipairs(rows) do if s.kind == "npc" and s.id == id then ends[#ends + 1] = qid end end
    end
    if not n and #starts == 0 and #ends == 0 and #spotsFor("npc", id) == 0 then return nil end
    return { id = id, name = n and n.name, starts = starts, ends = ends, spawns = spotsFor("npc", id) }
end

function own:GetItem(id)
    local d = store()
    local drops = d.drops and d.drops[id]
    local npcDrops, name = {}, nil
    if type(drops) == "table" then
        for nid, row in pairs(drops) do
            if type(nid) == "number" and type(row) == "table" then
                npcDrops[#npcDrops + 1] = nid
                if not name and type(row.name) == "string" then name = row.name end
            end
        end
        if not name and type(drops.name) == "string" then name = drops.name end
    end
    -- Also surface an item we recorded as a quest objective.
    local spots = spotsFor("item", id)
    if #npcDrops == 0 and #spots == 0 then
        -- still return if we recorded a name under objects? no.
        local found = false
        for _, bucket in pairs(d.objectives or {}) do
            if type(bucket) == "table" then
                for _, row in pairs(bucket) do
                    if type(row) == "table" and row.kind == "item" and row.id == id then
                        found = true
                        name = name or row.name
                    end
                end
            end
        end
        if not found then return nil end
    end
    return { id = id, name = name, npcDrops = npcDrops, objectDrops = {}, itemDrops = {}, vendors = {},
             spawns = spots, _fromOwn = true }
end

function own:GetObject(id)
    local d = store()
    local o = d.objects[id]
    local sp = spotsFor("object", id)
    if not o and #sp == 0 then return nil end
    return { id = id, name = o and o.name, starts = {}, ends = {}, spawns = sp }
end

function own:EachQuest(cb, done)
    local d = store()
    local seen = {}
    local function walk(t)
        for qid in pairs(t or {}) do
            if not seen[qid] then seen[qid] = true; cb(qid) end
        end
    end
    walk(d.givers); walk(d.finishers); walk(d.objectives)
    if done then done() end
end

function own:EachNpc(cb, done)
    local d = store()
    for id in pairs(d.npcs or {}) do cb(id) end
    if done then done() end
end
function own:EachItem(cb, done)
    -- 1.7.4: walk recorded drops so item-started quests and drop-rate
    -- tooltips can use our store (T12). We never copy Questie item data.
    local d = store()
    if type(cb) == "function" then
        for id in pairs(d.drops or {}) do cb(id) end
        -- Item objective rows (an item we looted for a quest).
        for _, bucket in pairs(d.objectives or {}) do
            if type(bucket) == "table" then
                for _, row in pairs(bucket) do
                    if type(row) == "table" and (row.kind == "item") and row.id then
                        cb(row.id)
                    end
                end
            end
        end
    end
    if done then done() end
end
function own:EachObject(cb, done)
    local d = store()
    for id in pairs(d.objects or {}) do cb(id) end
    if done then done() end
end

function own:AreaToMap() return nil end
function own:MapToAreas() return {} end

-- Recorder: only what the player actually encounters. Never reads QuestieDB into the store.
local function recordUnit(questId, bucket, unit)
    unit = unit or "questnpc"
    -- 2.0.8: an object quest giver has a GUID on "questnpc" even where
    -- UnitExists says no, so look at the GUID first.
    local guid = (QG.SafeUnitGUID and QG.SafeUnitGUID(unit)) or nil
    guid = QG.Plain and QG.Plain(guid) or guid
    if type(guid) ~= "string" or guid == "" then
        if UnitExists and QG.SV(UnitExists("target")) then unit = "target" else return end
        guid = (QG.SafeUnitGUID and QG.SafeUnitGUID(unit)) or nil
        guid = QG.Plain and QG.Plain(guid) or guid
    end
    local id = npcIdFromGuid(guid or "")
    local kind = "npc"
    -- 2.0.8: quests given or taken by an object (a wanted poster, a chest, a book)
    if not id and type(guid) == "string" then
        id = tonumber(guid:match("^[Gg]ame[Oo]bject%-%d+%-%d+%-%d+%-%d+%-(%d+)"))
        if id then kind = "object" end
    end
    local name = (QG.SafeUnitName and QG.SafeUnitName(unit)) or nil
    name = QG.Plain and QG.Plain(name) or name
    if type(name) ~= "string" then name = nil end
    local map, x, y = playerPos()
    if not (id and map) then return end
    local d = store()
    local who = (kind == "object") and d.objects or d.npcs
    who[id] = who[id] or { name = name }
    if name then who[id].name = name end
    d[bucket][questId] = d[bucket][questId] or {}
    recordSpot(d[bucket][questId], kind, id, name, map, x, y)
end
P.ObjectIdFromGuid = function(guid)
    return type(guid) == "string" and tonumber(guid:match("^[Gg]ame[Oo]bject%-%d+%-%d+%-%d+%-%d+%-(%d+)")) or nil
end

local function recordObjective(questId, kind, id, name)
    local map, x, y = playerPos()
    if not (id and map) then return end
    local d = store()
    local q = d.objectives[questId] or {}
    d.objectives[questId] = q
    local key = (kind or "npc") .. ":" .. id
    local row = q[key] or { kind = kind or "npc", id = id, name = name, spots = {} }
    q[key] = row
    if name then row.name = name end
    recordSpot(row.spots, kind or "npc", id, name, map, x, y)
    if kind == "npc" then
        d.npcs[id] = d.npcs[id] or { name = name }
        if name then d.npcs[id].name = name end
    end
end

function P.RecordQuestGiver(questId)
    if not QG:Get("recordOwnData") or not questId then return end
    recordUnit(questId, "givers")
end
function P.RecordQuestFinisher(questId)
    if not QG:Get("recordOwnData") or not questId then return end
    recordUnit(questId, "finishers")
end
function P.RecordObjective(questId, kind, id, name)
    if not QG:Get("recordOwnData") or not questId or not id then return end
    recordObjective(questId, kind, id, name)
end
function P.RecordQuestMeta(questId, name, level, requiredLevel)
    if not QG:Get("recordOwnData") or not questId then return end
    local d = store()
    local row = d.quests[questId] or {}
    if name and name ~= "" then row.name = name end
    if level then row.level = level end
    if requiredLevel then row.requiredLevel = requiredLevel end
    d.quests[questId] = row
end
function P.NpcIdFromGuid(guid) return npcIdFromGuid(guid) end

function P.RecordDropKill(npcId)
    if not QG:Get("recordOwnData") or not npcId then return end
    local d = store()
    -- We don't yet know which item; increment kills on every item this npc is known to drop,
    -- and a generic bucket for later association.
    d.drops._kills = d.drops._kills or {}
    d.drops._kills[npcId] = (d.drops._kills[npcId] or 0) + 1
end

function P.RecordDropLoot(itemId, npcId)
    if not QG:Get("recordOwnData") or not itemId or not npcId then return end
    local d = store()
    d.drops[itemId] = d.drops[itemId] or {}
    local row = d.drops[itemId][npcId] or { kills = d.drops._kills and d.drops._kills[npcId] or 0, loots = 0 }
    row.loots = (row.loots or 0) + 1
    row.kills = math.max(row.kills or 0, d.drops._kills and d.drops._kills[npcId] or 0)
    d.drops[itemId][npcId] = row
end

function P.RecordTownsfolk(npcId, flags, role, mapID, x, y)
    if not QG:Get("recordOwnData") or not npcId then return end
    local d = store()
    local row = d.townsfolk[npcId] or {}
    row.flags = flags or row.flags
    row.role = role or row.role
    if mapID and x and y then row.mapID, row.x, row.y = mapID, x, y end
    local name = (QG.SafeUnitName and QG.SafeUnitName("target")) or nil
    if name then row.name = name end
    d.townsfolk[npcId] = row
end

function P.RecordRoutePoint(npcId, mapID, x, y)
    if not QG:Get("recordOwnData") or not npcId or not mapID or not x or not y then return end
    local d = store()
    local path = d.routes[npcId] or {}
    local last = path[#path]
    if last and last.mapID == mapID then
        local dx, dy = (last.x or 0) - x, (last.y or 0) - y
        if dx * dx + dy * dy < 0.0004 then return end  -- ignore a tiny shuffle
    end
    if #path >= 80 then table.remove(path, 1) end
    path[#path + 1] = { mapID = mapID, x = x, y = y }
    d.routes[npcId] = path
end

function P.OwnDropRate(itemId, npcId)
    local d = QuestingGateDB and QuestingGateDB.ownData
    local row = d and d.drops and d.drops[itemId] and d.drops[itemId][npcId]
    if not row then return nil end
    local k = math.max(tonumber(row.kills) or 0, tonumber(d.drops._kills and d.drops._kills[npcId]) or 0)
    if k <= 0 then return nil end
    return (row.loots or 0) / k * 100
end

P.list.own = own

------------------------------------------------------------------------
-- Facade: QG.Data
------------------------------------------------------------------------
QG.Data = QG.Data or {}
local D = QG.Data

-- How many of the playable classes a requiredClasses mask names.
function D.ClassCount(mask)
    local n = 0
    for _, bitv in ipairs({ 1, 2, 4, 8, 16, 64, 128, 256, 1024 }) do
        if band(mask, bitv) ~= 0 then n = n + 1 end
    end
    return n
end

D.indexed = false
D.byMapAvailable = {}   -- mapID -> { {quest, starter entity, spawn} }
D.npcStarts = {}        -- npcId -> {questIds}
D.npcEnds = {}
D.npcObjectives = {}    -- npcId -> { {questId, text, count} }
D.itemObjectives = {}
D.objectObjectives = {}
D.objectStarts, D.objectEnds = {}, {}

-- Shared by ordinary and off-map objectives and the map cache stamp.
local function isQuestTracked(qid)
    if C_QuestLog and C_QuestLog.GetQuestWatchType then
        local ok, watch = pcall(C_QuestLog.GetQuestWatchType, qid)
        if ok and not (QG.IsSecret and QG.IsSecret(watch)) then
            return watch ~= nil and watch ~= false
        end
    end
    if GetQuestLogIndexByID and IsQuestWatched then
        local ok, idx = pcall(GetQuestLogIndexByID, qid)
        if QG.Plain then idx = QG.Plain(idx) end
        if ok and type(idx) == "number" and idx > 0 then
            local okWatch, watch = pcall(IsQuestWatched, idx)
            if okWatch and not (QG.IsSecret and QG.IsSecret(watch)) then
                return watch and true or false
            end
        end
    end
    -- Clients without a readable watch list keep showing objective marks.
    return true
end
D.IsQuestTracked = isQuestTracked

-- Cheap quest-log stamp; include the exact tracked IDs only when a map
-- display depends on watch state. Other consumers do not read the watch API.
function D.LogStamp(includeWatches)
    local acc, n = 0, 0
    local watches = includeWatches and {} or nil
    for _, qid in ipairs(logQuestIds()) do
        qid = tonumber(qid) or 0
        if qid > 0 then
            n = n + 1
            acc = acc + qid * 17
            if watches and isQuestTracked(qid) then watches[#watches + 1] = qid end
            local complete = questIsComplete(qid)
            local objs = questObjectives(qid)
            if complete or allObjectivesFinished(objs) then acc = acc + 3 end
            if type(objs) == "table" then
                for i, o in ipairs(objs) do
                    acc = acc + (tonumber(o.numFulfilled) or 0) * (8 + i)
                    if o.finished then acc = acc + 11 end
                end
            end
        end
    end
    return n, acc, watches and table.concat(watches, ",") or nil
end

function P.Register(name, provider) P.list[name] = provider end

function P.Use(name)
    local prov = P.list[name] or none
    P.activeName = name or "none"
    P.active = prov
    D.indexed = false
    QG:Fire("DATA_SOURCE", P.activeName)
    if prov.IsReady and prov:IsReady() and name ~= "none" then
        -- 2.0.0: "Build the quest database in the background" off = wait
        -- until the Quest Log or a map is first opened.
        if QG.Perf and QG.Perf.BackgroundDB and not QG.Perf.BackgroundDB() and not D.everIndexed then
            D.deferred = true
            QG:Fire("DATA_READY", false)
        else
            D.Rebuild()
        end
    else
        QG:Fire("DATA_READY", false)
    end
end

function P.AutoSelect()
    -- 2.0.0-beta item 47: QuestieDB is fully optional. TryAttach is
    -- silent when the addon is missing; we never error and never copy it.
    qdb:TryAttach()
    if D.ResetForeverCache then D.ResetForeverCache() end
    local pref = (QG.DataSourcePref and QG.DataSourcePref()) or "auto"
    -- useOwnDataOnly (legacy, default OFF) and dataSource == "own":
    -- our store only, no QuestieDB reads into the screens.
    if pref == "own" or QG:Get("useOwnDataOnly") then
        P.Use("own")
        return
    end
    if pref == "questiedb" then
        if qdb:IsReady() then
            P.Use("questiedb")
        elseif own:HasData() then
            -- Preferred QuestieDB is missing; fall back to our recordings.
            P.Use("own")
        else
            P.Use("none")
        end
        return
    end
    -- auto (default): QuestieDB if ready (merged with own), else own, else none.
    if qdb:IsReady() then
        -- QuestieDB is the active iterator; D.GetQuest / GetNpc still
        -- merge in recorded spots so QuestieDB-missing quests appear.
        P.Use("questiedb")
    elseif own:HasData() then
        P.Use("own")
    else
        P.Use("none")
    end
end

function P.Active() return P.active or none end

-- Facade: screens and settings call QG.Data.AutoSelect.
function D.AutoSelect()
    return P.AutoSelect()
end


-- 2.0.1: quests that are new in WoW Forever (not in the original game).
-- Scott's QuestieDB is the Forever build: it carries the original quests
-- AND the new ones, so "not in the database" can't tell them apart.
-- Quest ids can: every original-game quest (including the later Classic
-- Era events, up to 65610) sits below 70000; everything Forever added
-- (78142 Bewitchments and Glamours, 92109 My First Alchemy Set, ...) is
-- 70000 or above. Works with or without the database. Cached per quest.
D.FOREVER_NEW = D.FOREVER_NEW or {}   -- extra known new quests (ids), always marked
D.FOREVER_FIRST_ID = 70000
local foreverCache = {}
function qdb:HasQuest(id)
    local E = self.Quest
    if not E or not id then return false end
    if E.Exists then return okp(E.Exists, id) and true or false end
    return (field(E, id, "name") ~= nil) or (field(E, id, "questLevel") ~= nil)
end
function D.ClassicDBReady() return qdb:IsReady() and true or false end
function D.IsNewToForever(id)
    if id == nil or (QG.IsSecret and QG.IsSecret(id)) then return false end
    id = tonumber(id)
    if not id or id <= 0 then return false end
    local v = foreverCache[id]
    if v == nil then
        v = (D.FOREVER_NEW[id] or id >= D.FOREVER_FIRST_ID) and true or false
        foreverCache[id] = v
    end
    return v
end
function D.ResetForeverCache() foreverCache = {} end

function D.UseOwnOnly()
    if QG:Get("useOwnDataOnly") then return true end
    local pref = QG.DataSourcePref and QG.DataSourcePref()
    return pref == "own"
end

function D.IsReady()
    if D.UseOwnOnly() then return true end  -- own provider is always ready, even when empty
    local p = P.Active()
    if p and p.name == "none" then return false end
    if qdb:IsReady() then return true end
    return own:HasData() and true or false
end

-- Semantic source: "questiedb" | "own" | "both" | "none".
-- When own is empty and QuestieDB is ready, this stays "questiedb" so
-- existing behaviour and tests are unchanged until the player records.
function D.SourceName()
    if D.UseOwnOnly() then return "own" end
    local hasQ = qdb:IsReady()
    local hasO = own:HasData()
    if hasQ and hasO then return "both" end
    if hasQ then return "questiedb" end
    if hasO then return "own" end
    return (P.active and P.active.name) or "none"
end

function D.SourceCounts()
    return D.counts or { qdb = 0, own = 0, ownOnly = 0, spots = 0 }
end

function D.StatusText()
    local c = D.SourceCounts()
    local src = D.SourceName()
    local function n(x) return tostring(x or 0) end
    if D.UseOwnOnly() then
        return "places you've visited (" .. n(c.own) .. " quests, " .. n(c.spots) .. " spots)"
    end
    if src == "both" then
        local extra = (c.ownOnly and c.ownOnly > 0) and (", " .. n(c.ownOnly) .. " found only by you") or ""
        return "quest database and places you've visited (" .. n(c.qdb) .. " + " .. n(c.own) .. " quests" .. extra .. ")"
    end
    if src == "questiedb" then
        return "quest database (" .. n(c.qdb) .. " quests)" .. ((c.own and c.own > 0) and ("; " .. n(c.own) .. " from places you've visited") or "")
    end
    if src == "own" then
        return "places you've visited (" .. n(c.own) .. " quests, " .. n(c.spots) .. " spots)"
    end
    return "no quest data yet"
end

-- Merge helpers: QuestieDB is primary; own store fills gaps. Never writes
-- either way.
local function mergeByKey(a, b, keyfn)
    local out, seen = {}, {}
    for _, row in ipairs(a or {}) do
        local k = keyfn(row)
        if k and not seen[k] then
            seen[k] = true
            out[#out + 1] = row
        elseif not k then
            out[#out + 1] = row
        end
    end
    for _, row in ipairs(b or {}) do
        local k = keyfn(row)
        if k and not seen[k] then
            seen[k] = true
            out[#out + 1] = row
        elseif not k then
            out[#out + 1] = row
        end
    end
    return out
end

local function mergeSpawns(a, b)
    local out = {}
    for _, s in ipairs(a or {}) do out[#out + 1] = s end
    for _, s in ipairs(b or {}) do
        local dup
        for _, e in ipairs(out) do
            if e.mapID == s.mapID then
                local dx, dy = (e.x or 0) - (s.x or 0), (e.y or 0) - (s.y or 0)
                if dx * dx + dy * dy < 0.0004 then dup = true; break end
            end
        end
        if not dup then out[#out + 1] = s end
    end
    return out
end

local function mergeQuest(a, b)
    if a and not b then return a end
    if b and not a then return b end
    local q = {}
    for k, v in pairs(a) do q[k] = v end
    for k, v in pairs(b) do
        if q[k] == nil or q[k] == "" then q[k] = v end
    end
    q.starters = mergeByKey(a.starters, b.starters, function(s) return s and (tostring(s.kind) .. ":" .. tostring(s.id)) end)
    q.finishers = mergeByKey(a.finishers, b.finishers, function(s) return s and (tostring(s.kind) .. ":" .. tostring(s.id)) end)
    q.objectives = mergeByKey(a.objectives, b.objectives, function(s) return s and (tostring(s.kind or "") .. ":" .. tostring(s.id or "") .. ":" .. tostring(s.text or "")) end)
    q._fromQdb = true
    q._fromOwn = true
    return q
end

local function mergeEntity(a, b)
    if a and not b then return a end
    if b and not a then return b end
    local e = {}
    for k, v in pairs(a) do e[k] = v end
    for k, v in pairs(b) do
        if e[k] == nil or e[k] == "" then e[k] = v end
    end
    e.starts = mergeByKey(a.starts, b.starts, function(id) return id end)
    e.ends = mergeByKey(a.ends, b.ends, function(id) return id end)
    -- mergeByKey already handles numeric IDs and missing source lists.
    e.spawns = mergeSpawns(a.spawns, b.spawns)
    e.waypoints = mergeSpawns(a.waypoints, b.waypoints)
    e.npcDrops = mergeByKey(a.npcDrops, b.npcDrops, function(id) return id end)
    e._fromQdb = true
    e._fromOwn = true
    return e
end

local function sourcesOff()
    if D.UseOwnOnly() then return false end
    local p = P.Active()
    return p and p.name == "none"
end

function D.GetQuest(id)
    if not id then return nil end
    if D.UseOwnOnly() then return own:GetQuest(id) end
    if sourcesOff() then return nil end
    local a = qdb:IsReady() and qdb:GetQuest(id) or nil
    local b = own:GetQuest(id)
    if a and b then return mergeQuest(a, b) end
    return a or b
end

-- First starter (NPC, object or item) with a name and, if known, a spawn
-- on the map. Used by available-quest details and LogMap:ShowQuest.
function D.QuestGiverSpot(questId)
    local q = questId and D.GetQuest(questId)
    if not q then return nil end
    local function resolve(kind, id)
        if not kind or not id then return end
        local e
        if kind == "npc" then e = D.GetNpc and D.GetNpc(id)
        elseif kind == "object" then e = D.GetObject and D.GetObject(id)
        elseif kind == "item" then e = D.GetItem and D.GetItem(id)
        end
        if not e then return { kind = kind, id = id } end
        local spawn = e.spawns and e.spawns[1]
        local zone
        if spawn and spawn.mapID and C_Map and C_Map.GetMapInfo then
            local info = C_Map.GetMapInfo(spawn.mapID)
            zone = info and info.name
        end
        return {
            kind = kind, id = id, name = e.name,
            mapID = spawn and spawn.mapID, x = spawn and spawn.x, y = spawn and spawn.y,
            zone = zone,
        }
    end
    for _, s in ipairs(q.starters or {}) do
        local g = resolve(s.kind, s.id)
        if g and (g.name or g.mapID) then return g, q end
    end
    return nil, q
end
function D.GetNpc(id)
    if not id then return nil end
    if D.UseOwnOnly() then return own:GetNpc(id) end
    if sourcesOff() then return nil end
    local a = qdb:IsReady() and qdb:GetNpc(id) or nil
    local b = own:GetNpc(id)
    if a and b then return mergeEntity(a, b) end
    return a or b
end
function D.GetItem(id)
    if not id then return nil end
    if D.UseOwnOnly() then return own:GetItem(id) end
    if sourcesOff() then return nil end
    local a = qdb:IsReady() and qdb:GetItem(id) or nil
    local b = own:GetItem(id)
    if a and b then return mergeEntity(a, b) end
    return a or b
end
function D.GetObject(id)
    if not id then return nil end
    if D.UseOwnOnly() then return own:GetObject(id) end
    if sourcesOff() then return nil end
    local a = qdb:IsReady() and qdb:GetObject(id) or nil
    local b = own:GetObject(id)
    if a and b then return mergeEntity(a, b) end
    return a or b
end

-- Read only the requested QuestieDB node IDs in this zone. QuestieDB stores
-- object coordinates as percentages, including points less than one percent.
function D.GatheringSpawns(ids, mapID)
    if D.UseOwnOnly() or sourcesOff() or not qdb:IsReady() or not qdb.Object then return nil end
    local out = {}
    for _, id in ipairs(ids) do
        local areas = field(qdb.Object, id, "spawns")
        if type(areas) == "table" then
            local name
            for area, coords in pairs(areas) do
                if type(coords) == "table" and qdb:AreaToMap(area) == mapID then
                    name = name or asFieldText(field(qdb.Object, id, "name")) or false
                    if name then
                        for _, c in ipairs(coords) do
                            if type(c) == "table" then
                                local x, y = tonumber(c[1]), tonumber(c[2])
                                if x and y and x >= 0 and x <= 100 and y >= 0 and y <= 100 and (x > 0 or y > 0) then
                                    out[#out + 1] = { id = id, name = name, mapID = mapID, x = x / 100, y = y / 100 }
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    return out
end

local function prequestsMet(q)
    -- preQuestSingle: any one complete; preQuestGroup: all complete
    if type(q.preQuestSingle) == "table" and #q.preQuestSingle > 0 then
        local any = false
        for _, id in ipairs(q.preQuestSingle) do
            if flaggedComplete(id) then any = true; break end
        end
        -- if we have no completion info for any of them, be conservative and still show
        -- only fail when we *know* none are done — we can only know "done" not "not done"
        -- for quests we have never seen, flaggedComplete is false, so this filter hides
        -- chains whose earlier quests aren't done. That's correct.
        if not any then return false end
    end
    if type(q.preQuestGroup) == "table" then
        for _, id in ipairs(q.preQuestGroup) do
            local done = flaggedComplete(math.abs(id))
            -- QuestieDB: negative group entries require that exact quest;
            -- positive entries also accept one of its completed exclusive alternatives.
            if not done and id > 0 then
                local prerequisite = D.GetQuest(id)
                for _, alternative in ipairs(prerequisite and prerequisite.exclusiveTo or {}) do
                    if flaggedComplete(alternative) then done = true; break end
                end
            end
            if not done then return false end
        end
    end
    if q.parentQuest and q.parentQuest > 0 and not inLog(q.parentQuest) then
        return false
    end
    if type(q.exclusiveTo) == "table" then
        for _, id in ipairs(q.exclusiveTo) do
            if flaggedComplete(id) or inLog(id) then return false end
        end
    end
    return true
end

local function isRepeatable(q)
    -- CMaNGOS QUEST_SPECIAL_FLAGS_REPEATABLE = 1 (public wiki)
    return q and band(q.specialFlags or 0, 1) ~= 0
end


-- Reputation: Questie stores { factionId, raw standing value }. If we cannot
-- read the player's standing, we leave the quest visible (never starve the map).
local function currentStanding(factionId)
    if not factionId then return nil end
    if C_Reputation and C_Reputation.GetFactionDataByID then
        local ok, info = pcall(C_Reputation and C_Reputation.GetFactionDataByID, factionId)
        if ok and type(info) == "table" then
            return info.currentStanding or info.reactionValue or info.barValue
        end
    end
    if GetFactionInfoByID then
        local ok, name, desc, standingId, barMin, barMax, barValue = pcall(GetFactionInfoByID, factionId)
        if ok and type(barValue) == "number" then return barValue end
    end
    return nil
end

local function reputationOk(q)
    local function pair(rep)
        if type(rep) ~= "table" then return nil, nil end
        return rep[1] or rep.factionId or rep.id, rep[2] or rep.value or rep.standing
    end
    local fac, need = pair(q.requiredMinRep)
    if fac and need then
        local v = currentStanding(fac)
        if v ~= nil and v < need then return false end
    end
    fac, need = pair(q.requiredMaxRep)
    if fac and need then
        local v = currentStanding(fac)
        if v ~= nil and v >= need then return false end
    end
    return true
end

-- Profession skill. requiredSkill is { skillLineId, minRank }. If we can
-- list professions and the skill is missing, the player does not qualify.
-- If we cannot list them at all, leave the quest visible.
local function playerSkillRank(skillId)
    if not skillId then return nil, false end
    if GetProfessions and GetProfessionInfo then
        local ok, a, b, c, d, e = pcall(GetProfessions)
        if ok then
            local complete = true
            local slots = {a, b, c, d, e}
            for slot = 1, 5 do
                local idx = slots[slot]
                if idx then
                    local ok2, name, icon, rank, maxRank, nSpells, offs, skillLine = pcall(GetProfessionInfo, idx)
                    if ok2 and skillLine == skillId and type(rank) == "number" then return rank, true end
                    if not ok2 or type(skillLine) ~= "number" then complete = false end
                end
            end
            -- Successful empty enumeration is proof of no professions. An
            -- errored/partial enumeration is not proof of a missing skill.
            if complete then return nil, true end
        end
    end
    if QG.Prof and QG.Prof.Known then
        local ok, known, complete = pcall(QG.Prof.Known)
        if ok and type(known) == "table" then
            for _, prof in ipairs(known) do
                if prof.id == skillId and type(prof.rank) == "number" then return prof.rank, true end
            end
            if complete == true then return nil, true end
        end
    end
    return nil, false
end

local function skillOk(q)
    local sk = q.requiredSkill
    if type(sk) ~= "table" then return true end
    local skillId, need = sk[1] or sk.id, sk[2] or sk.value or sk.level
    if not skillId or not need then return true end
    local rank, sure = playerSkillRank(skillId)
    if rank ~= nil then return rank >= need end
    if sure then return false end  -- we looked, they don't have it
    return true                    -- we couldn't check; don't hide
end

local function itemCount(itemId)
    if not itemId then return nil end
    if GetItemCount then
        local ok, n = pcall(GetItemCount, itemId, false)
        if ok and type(n) == "number" then return n end
    end
    if C_Item and C_Item.GetItemCount then
        local ok, n = pcall(C_Item and C_Item.GetItemCount, itemId, false)
        if ok and type(n) == "number" then return n end
    end
    return nil
end

-- Learned profession tier spell IDs (game data), checked against Questie's
-- Modules/QuestieProfessions.lua. A skill-point total is NOT a learned tier.
local PROFESSION_TIERS = {
    [129] = {3273, 3274, 7924, 10846, 27028, 45542, 74559, 110406}, -- First Aid
    [164] = {2018, 3100, 3538, 9785, 29844, 51300, 76666, 110396}, -- Blacksmithing
    [165] = {2108, 3104, 3811, 10662, 32549, 51302, 81199, 110423}, -- Leatherworking
    [171] = {2259, 3101, 3464, 11611, 28596, 51304, 80731, 105206}, -- Alchemy
    [182] = {2366, 2368, 3570, 11993, 28695, 50300, 74519, 110413}, -- Herbalism
    [185] = {2550, 3102, 3413, 18260, 33359, 51296, 88053, 104381}, -- Cooking
    [186] = {2575, 2576, 3564, 10248, 29354, 50310, 74517, 102161}, -- Mining
    [197] = {3908, 3909, 3910, 12180, 26790, 51309, 75156, 110426}, -- Tailoring
    [202] = {4036, 4037, 4038, 12656, 30350, 51306, 82774, 110403}, -- Engineering
    [333] = {7411, 7412, 7413, 13920, 28029, 51313, 74258, 110400}, -- Enchanting
    [356] = {7620, 7731, 7732, 18248, 33095, 51294, 88868, 110410}, -- Fishing
    [393] = {8613, 8617, 8618, 10768, 32678, 50305, 74522, 102216}, -- Skinning
    [755] = {25229, 25230, 28894, 28895, 28897, 51311, 73318, 110420}, -- Jewelcrafting
    [762] = {33388, 33391, 34090, 34091, 90265}, -- Riding
    [773] = {45357, 45358, 45359, 45360, 45361, 45363, 86008, 110417}, -- Inscription
    [794] = {78670, 88961, 89718, 89719, 89720, 89721, 89722, 110393}, -- Archaeology
}
local PROFESSION_SPECIALIZATIONS = {
    [171] = {28677, 28675, 28672}, -- alchemy
    [164] = {9788, 9787}, -- armor/weaponsmith
    [202] = {20219, 20222}, -- engineering
    [165] = {10656, 10658, 10660}, -- leatherworking
    [197] = {26798, 26801, 26797}, -- tailoring
}
local SPECIALIZATION_SPELLS = {[17041]=true, [17040]=true, [17039]=true}
for _, ids in pairs(PROFESSION_SPECIALIZATIONS) do
    for _, id in ipairs(ids) do SPECIALIZATION_SPELLS[id] = true end
end
local function knownSpell(id)
    local api = IsSpellKnown or IsPlayerSpell or (C_SpellBook and C_SpellBook.IsSpellKnown)
    if not api then return nil end
    local ok, known = pcall(api, id)
    if QG.IsSecret and QG.IsSecret(known) then return nil end
    if ok and type(known) == "boolean" then return known end
    return nil
end
local function specializationOk(required)
    required = tonumber(required)
    if not required or required <= 0 then return true end
    local specs = PROFESSION_SPECIALIZATIONS[required]
    if specs then
        -- A profession ID requests the unspecialized branch of that profession.
        for _, id in ipairs(specs) do if knownSpell(id) == true then return false end end
        return true
    end
    if SPECIALIZATION_SPELLS[required] then return knownSpell(required) ~= false end
    if PROFESSION_TIERS[required] then
        local rank, sure = playerSkillRank(required)
        if rank then return true end
        if sure then return false end
        local unknown = false
        for _, id in ipairs(PROFESSION_TIERS[required]) do
            local known = knownSpell(id)
            if known == true then return true end
            if known == nil then unknown = true end
        end
        return unknown
    end
    -- Unknown future profession IDs cannot be interpreted as spell IDs.
    return true
end
local function ranksOk(required)
    if type(required) ~= "table" or #required == 0 then return true end
    local matched, unknown, negative = false, false, false
    for _, pair in ipairs(required) do
        local skill, tier = type(pair) == "table" and tonumber(pair[1]), type(pair) == "table" and tonumber(pair[2])
        if tier and tier < 0 then negative = true end
        local ids = skill and PROFESSION_TIERS[skill]
        if not ids or not tier or tier == 0 or tier % 1 ~= 0 or not ids[math.abs(tier)] then
            unknown = true
        else
            local first, last = math.abs(tier), tier < 0 and math.abs(tier) or #ids
            for i = first, last do
                local known = knownSpell(ids[i])
                if known == true then matched = true end
                if known == nil then unknown = true end
            end
        end
    end
    -- Source semantics: positive alternatives require a learned tier or higher;
    -- negative entries exclude their exact learned tier, not every higher tier.
    if negative then return not matched end
    return matched or unknown
end

-- Profession associations are source metadata, not hard-coded quest IDs.
-- Standard quest-sort IDs cover profession quests without requiredSkill rows.
local PROFESSION_SORT = {[-324]=129, [-121]=164, [-182]=165, [-181]=171,
    [-24]=182, [-304]=185, [-264]=197, [-201]=202, [-101]=356,
    [-371]=773, [-373]=755, [-377]=794, [-398]=762}
local SPECIALIZATION_PROFESSION = {[17041]=164, [17040]=164, [17039]=164}
for skill, spells in pairs(PROFESSION_SPECIALIZATIONS) do
    for _, spell in ipairs(spells) do SPECIALIZATION_PROFESSION[spell] = skill end
end
local function questProfessionIds(q)
    local out, seen = {}, {}
    local function add(id)
        id = tonumber(id)
        if id and id > 0 and not seen[id] then seen[id] = true; out[#out + 1] = id end
    end
    if type(q.requiredSkill) == "table" then add(q.requiredSkill[1] or q.requiredSkill.id) end
    for _, row in ipairs(type(q.requiredRanks) == "table" and q.requiredRanks or {}) do
        if type(row) == "table" then add(row[1]) end
    end
    local spec = tonumber(q.requiredSpecialization)
    add(spec and (SPECIALIZATION_PROFESSION[spec] or (PROFESSION_TIERS[spec] and spec)))
    add(PROFESSION_SORT[tonumber(q.zoneOrSort)])
    return out
end
local function knowsProfession(id)
    local rank, sure = playerSkillRank(id)
    if rank ~= nil then return true end
    if sure then return false end
    for _, spell in ipairs(PROFESSION_TIERS[id] or {}) do
        if knownSpell(spell) == true then return true end
    end
    return false -- unknown profession is never a positive recommendation
end

-- Source items are obtained/used during a quest; they do not gate acceptance.
-- Only enforce extra requirements whose semantics the database defines.
local function extraRequirementsOk(q)
    local untilID, startID, disabled = tonumber(q.availableUntilCompleted), tonumber(q.availableStartingWith), tonumber(q.disabledByQuest)
    if untilID and untilID > 0 and flaggedComplete(untilID) then return false end
    if startID and startID > 0 and not inLog(startID) and not flaggedComplete(startID) then return false end
    if disabled and disabled > 0 and inLog(disabled) then return false end
    local spell = tonumber(q.requiredSpell)
    local spellAPI = IsPlayerSpell or IsSpellKnown
    if spell and spell ~= 0 and spellAPI then
        local ok, known = pcall(spellAPI, math.abs(spell))
        if ok and ((spell > 0 and known == false) or (spell < 0 and known == true)) then return false end
    end
    if not specializationOk(q.requiredSpecialization) then return false end
    if not ranksOk(q.requiredRanks) then return false end
    return true
end

-- Guide callers may ignore the map-only trivial-quest display preference.
function D.IsAvailable(q, ignoreMapTrivial)
    if type(q) ~= "table" then q = D.GetQuest(q) end
    if not q or not q.id then return false, false end
    if inLog(q.id) then return false, false end
    if flaggedComplete(q.id) and not isRepeatable(q) then return false, false end
    local lvl = playerLevel()
    if q.requiredLevel and q.requiredLevel > lvl then return false, false end
    if q.requiredMaxLevel and q.requiredMaxLevel > 0 and lvl > q.requiredMaxLevel then return false, false end
    local rm, cm = q.requiredRaces or 0, q.requiredClasses or 0
    if rm ~= 0 and band(rm, playerRaceMask()) == 0 then return false, false end
    if cm ~= 0 and band(cm, playerClassMask()) == 0 then return false, false end
    if not prequestsMet(q) then return false, false end
    if not reputationOk(q) then return false, false end
    if not skillOk(q) then return false, false end
    if not extraRequirementsOk(q) then return false, false end
    if q.hidden == true or q.hidden == 1 then return false, false end
    -- A breadcrumb is hidden once its follow-up is in the log or already done.
    local dest = q.breadcrumbFor
    if dest and dest ~= 0 and (inLog(dest) or (flaggedComplete(dest) and not isRepeatable({ id = dest, specialFlags = 0 }))) then
        return false, false
    end
    -- nextQuestInChain: this quest becomes unavailable once that quest is
    -- active or completed (QuestieDB field meaning, applied generally).
    local nxt = q.nextQuest
    if nxt and nxt ~= 0 and (inLog(nxt) or flaggedComplete(nxt)) then
        return false, false
    end
    if not D.FactionOk(q) then return false, false end
    local trivial = isTrivial(q.level or 0)
    if trivial and not ignoreMapTrivial and not QG:Get("mapShowTrivial") then return false, true end
    return true, trivial
end

local function entitySpawns(kind, id)
    if kind == "npc" then
        local n = D.GetNpc(id)
        return (n and n.spawns) or {}, n and n.name
    elseif kind == "object" then
        local o = D.GetObject(id)
        return (o and o.spawns) or {}, o and o.name
    elseif kind == "item" then
        local it = D.GetItem(id)
        if not it then return {}, nil end
        local spots = {}
        for _, nid in ipairs(it.npcDrops or {}) do
            local n = D.GetNpc(nid)
            for _, s in ipairs((n and n.spawns) or {}) do
                spots[#spots + 1] = { mapID = s.mapID, x = s.x, y = s.y, npcId = nid, itemId = id }
            end
        end
        for _, oid in ipairs(it.objectDrops or {}) do
            local o = D.GetObject(oid)
            for _, s in ipairs((o and o.spawns) or {}) do
                spots[#spots + 1] = { mapID = s.mapID, x = s.x, y = s.y, objectId = oid, itemId = id }
            end
        end
        for _, nid in ipairs(it.vendors or {}) do
            local n = D.GetNpc(nid)
            for _, s in ipairs((n and n.spawns) or {}) do
                spots[#spots + 1] = { mapID = s.mapID, x = s.x, y = s.y, npcId = nid, itemId = id }
            end
        end
        return spots, it.name
    end
    return {}, nil
end

-- One source of objective locations for map pins, route and target assistance.
-- A reputation total is not a place. It only gains a location through an
-- explicit extra-objective reference; no faction capital or giver is invented.
local function objectiveTargets(o)
    local targets = {}
    local function add(kind, id, item, itemSource)
        if kind == "item" then
            local it = D.GetItem(id)
            if not it then return end
            local itemInfo = {id = id, name = it.name, vendors = it.vendors or {}}
            for _, nid in ipairs(it.npcDrops or {}) do add("npc", nid, itemInfo, "drop") end
            for _, oid in ipairs(it.objectDrops or {}) do add("object", oid, itemInfo, "pickup") end
            for _, nid in ipairs(it.vendors or {}) do add("npc", nid, itemInfo, "vendor") end
        elseif kind == "npc" or kind == "object" then
            local spots, name = entitySpawns(kind, id)
            targets[#targets + 1] = {kind = kind, id = id, name = name, item = item, itemSource = itemSource, spawns = spots}
        end
    end
    if type(o) ~= "table" then return targets end
    if o.kind == "extra" then
        for _, ref in ipairs(o.references or {}) do add(ref.kind, ref.id) end
    elseif o.kind == "spell" then
        if o.itemId and o.itemId > 0 then add("item", o.itemId) end
    elseif o.kind == "item" then add("item", o.id)
    elseif o.kind == "npc" or o.kind == "object" then
        for _, id in ipairs(o.ids or {o.id}) do add(o.kind, id) end
    end
    if type(o.spawns) == "table" and #o.spawns > 0 then
        targets[#targets + 1] = {kind = "event", id = o.id or 0, name = o.text, spawns = o.spawns}
    end
    return targets
end
local function objectiveSpawns(o)
    local spots, name, seen = {}, o and o.text, {}
    for _, target in ipairs(objectiveTargets(o)) do
        name = name or target.name
        for _, sp in ipairs(target.spawns or {}) do
            local key = tostring(sp.mapID)..":"..tostring(sp.x)..":"..tostring(sp.y)..":"..target.kind..":"..tostring(target.id)..":"..tostring(target.itemSource)
            if not seen[key] then
                seen[key] = true
                local copy = {}
                for k, v in pairs(sp) do copy[k] = v end
                copy.npcId = target.kind == "npc" and target.id or copy.npcId
                copy.objectId = target.kind == "object" and target.id or copy.objectId
                copy.itemId = target.item and target.item.id or copy.itemId
                copy.itemSource = target.itemSource
                spots[#spots + 1] = copy
            end
        end
    end
    return spots, name
end
function D.ObjectiveTargets(o) return objectiveTargets(o) end
function D.ObjectiveSpawns(o) return objectiveSpawns(o) end

local function pushRef(t, key, val)
    if not key then return end
    t[key] = t[key] or {}
    local list = t[key]
    list[#list + 1] = val
end

function D.Rebuild()
    D.rebuildGeneration = (D.rebuildGeneration or 0) + 1
    local generation = D.rebuildGeneration
    D.byMapAvailable, D.npcStarts, D.npcEnds = {}, {}, {}
    D.npcObjectives, D.itemObjectives, D.objectObjectives = {}, {}, {}
    D.objectStarts, D.objectEnds = {}, {}
    -- beta.36: chain links, class quests and items that belong to quests
    D.chainNextOf, D.chainPrevOf, D.classQuests, D.itemUses = {}, {}, {}, {}
    D.chainMapAdditionalNextOf = {}
    D.dungeonQuests = {}    -- beta.37: dungeon area id -> quests for that dungeon
    D.profQuests = {}       -- 2.0.2: profession skill line id -> quests that need it
    local DG = QG.Dungeons and QG.Dungeons.AREA
    local myClass = playerClassMask()
    D.indexed = false
    D.counts = { qdb = 0, own = 0, ownOnly = 0, spots = 0 }
    local seen = {}

    local function ingest(id)
        if generation ~= D.rebuildGeneration then return end
        if not id or seen[id] then return end
        seen[id] = true
        local q = D.GetQuest(id)
        if not q then return end
        -- counts: qdb-only, own-only, both
        local inQ = (not D.UseOwnOnly()) and qdb:IsReady() and qdb:GetQuest(id)
        local inO = own:GetQuest(id)
        if inQ then D.counts.qdb = D.counts.qdb + 1 end
        if inO then D.counts.own = D.counts.own + 1 end
        if inO and not inQ then D.counts.ownOnly = D.counts.ownOnly + 1 end
        for _, s in ipairs(q.starters or {}) do
            if s.kind == "npc" then pushRef(D.npcStarts, s.id, id)
            elseif s.kind == "object" then pushRef(D.objectStarts, s.id, id) end
            local spots = entitySpawns(s.kind, s.id)
            for _, sp in ipairs(spots) do
                local m = sp.mapID
                D.byMapAvailable[m] = D.byMapAvailable[m] or {}
                D.byMapAvailable[m][#D.byMapAvailable[m] + 1] = {
                    questId = id, kind = "available", entityKind = s.kind, entityId = s.id,
                    x = sp.x, y = sp.y, mapID = m,
                }
            end
        end
        for _, s in ipairs(q.finishers or {}) do
            if s.kind == "npc" then pushRef(D.npcEnds, s.id, id)
            elseif s.kind == "object" then pushRef(D.objectEnds, s.id, id) end
        end
        -- beta.36 indexes (cheap; built in the same pass)
        local function link(a, b)
            a, b = tonumber(a), tonumber(b)
            if not a or not b or a <= 0 or b <= 0 or a == b then return end
            pushRef(D.chainNextOf, a, b); pushRef(D.chainPrevOf, b, a)
        end
        if q.nextQuest and q.nextQuest ~= 0 then link(id, q.nextQuest) end
        if type(q.preQuestSingle) == "table" then for _, pq in ipairs(q.preQuestSingle) do link(pq, id) end end
        if type(q.preQuestGroup) == "table" then
            for _, pq in ipairs(q.preQuestGroup) do
                link(pq, id)
                -- Keep exact negative prerequisites visible in the interactive map.
                local signed = tonumber(pq)
                if signed and signed < 0 and -signed ~= id then pushRef(D.chainMapAdditionalNextOf, -signed, id) end
            end
        end
        local parentQuest = tonumber(q.parentQuest)
        if parentQuest and parentQuest > 0 and parentQuest ~= id then
            pushRef(D.chainMapAdditionalNextOf, parentQuest, id)
        end
        local rc = tonumber(q.requiredClasses) or 0
        if rc > 0 and myClass > 0 and band(rc, myClass) ~= 0 and D.ClassCount(rc) <= 4 then
            D.classQuests[#D.classQuests + 1] = id
        end
        local zs = tonumber(q.zoneOrSort)
        if DG and zs and zs > 0 and DG[zs] then pushRef(D.dungeonQuests, DG[zs].area or zs, id) end
        for _, skill in ipairs(questProfessionIds(q)) do pushRef(D.profQuests, skill, id) end
        local function useItem(iid) iid = tonumber(iid); if iid and iid > 0 then pushRef(D.itemUses, iid, id) end end
        for _, s in ipairs(q.starters or {}) do if s.kind == "item" then useItem(s.id) end end
        useItem(q.sourceItemId)
        if type(q.requiredSourceItems) == "table" then for _, iid in ipairs(q.requiredSourceItems) do useItem(iid) end end
        for _, o in ipairs(q.objectives or {}) do
            if o.kind == "item" then useItem(o.id) end
            if o.kind == "spell" then useItem(o.itemId) end
            if o.kind == "spell" or o.kind == "extra" then
                for _, target in ipairs(objectiveTargets(o)) do
                    local ref = {questId = id, text = o.text, objectiveIndex = o.objectiveIndex}
                    if target.kind == "npc" then pushRef(D.npcObjectives, target.id, ref)
                    elseif target.kind == "object" then pushRef(D.objectObjectives, target.id, ref) end
                    if target.item then useItem(target.item.id); pushRef(D.itemObjectives, target.item.id, ref) end
                end
            end
            local ids = o.ids or { o.id }
            for _, eid in ipairs(ids) do
                if o.kind == "npc" then pushRef(D.npcObjectives, eid, { questId = id, text = o.text, count = o.count })
                elseif o.kind == "item" then pushRef(D.itemObjectives, eid, { questId = id, text = o.text, count = o.count })
                elseif o.kind == "object" then pushRef(D.objectObjectives, eid, { questId = id, text = o.text, count = o.count }) end
            end
        end
    end

    local function finish()
        if generation ~= D.rebuildGeneration then return end
        -- recorded spots (givers, finishers, objective rows)
        local d = QuestingGateDB and QuestingGateDB.ownData
        local spots = 0
        if type(d) == "table" then
            local function countRows(t)
                local n = 0
                for _, rows in pairs(t or {}) do
                    if type(rows) == "table" then
                        if rows[1] then n = n + #rows
                        else
                            for _, row in pairs(rows) do
                                if type(row) == "table" then
                                    n = n + (row.spots and #row.spots or 1)
                                end
                            end
                        end
                    end
                end
                return n
            end
            spots = countRows(d.givers) + countRows(d.finishers) + countRows(d.objectives)
        end
        D.counts.spots = spots
        D.indexed = true; D.everIndexed = true; D.deferred = false
        -- beta.33.3: a new index (late QuestieDB, new recordings) must
        -- never be hidden behind a cached pin list for the same map.
        D.buildGen = (D.buildGen or 0) + 1
        QG:Fire("DATA_READY", true)
    end

    -- Walk both sources (unless the test switch says own-only). qdb:EachQuest
    -- is batched and calls `done` when finished; own:EachQuest is synchronous.
    local pending = 1
    local function oneDone()
        if generation ~= D.rebuildGeneration then return end
        pending = pending - 1
        if pending <= 0 then finish() end
    end
    if (not D.UseOwnOnly()) and qdb:IsReady() and qdb.EachQuest then
        pending = pending + 1
        qdb:EachQuest(ingest, oneDone)
    end
    pending = pending + 1
    own:EachQuest(ingest, oneDone)
    oneDone()
end

local function copySpawn(s, mapID, x, y)
    local c = {}
    for k, v in pairs(s) do c[k] = v end
    c.srcMapID = s.mapID
    c.srcX, c.srcY = s.x, s.y
    c.mapID, c.x, c.y = mapID, x, y
    return c
end

-- Minimap pins may cross a map-ID boundary only when the client says
-- both maps are in the same Zone, via Micro children. Never infer a
-- relationship from coordinate overlap, a shared continent, or floors.
local function minimapZoneRoot(mapID, roots)
    if roots[mapID] ~= nil then return roots[mapID] end
    local types = Enum and Enum.UIMapType
    local mapInfo = C_Map and C_Map.GetMapInfo
    local cursor, root = mapID, false
    if types and types.Zone and mapInfo then
        for _ = 1, 12 do
            local info = mapInfo(cursor)
            if not info then break end
            if info.mapType == types.Zone then root = cursor; break end
            if not types.Micro or info.mapType ~= types.Micro
                or not info.parentMapID or info.parentMapID <= 0 or cursor == info.parentMapID then break end
            cursor = info.parentMapID
        end
    end
    roots[mapID] = root
    return root
end
local function sameMinimapZone(a, b, roots)
    if not a or not b then return false end
    if a == b then return true end
    roots = roots or {}
    local r = minimapZoneRoot(a, roots)
    return r and r == minimapZoneRoot(b, roots) or false
end
D.MapsShareMinimapZone = sameMinimapZone

-- keep a spawn on `mapID`: exact match, or (when allowProject) translated
-- through world coordinates so a subzone Defias appears on Westfall.
local function onMap(spawns, mapID, allowProject, minimapRoots)
    local out = {}
    local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
    local continent = info and Enum and Enum.UIMapType and info.mapType and info.mapType <= (Enum.UIMapType.Continent or 2)
    for _, s in ipairs(spawns or {}) do
        if s.mapID == mapID then
            s.srcMapID = s.srcMapID or s.mapID
            s.srcX = s.srcX or s.x
            s.srcY = s.srcY or s.y
            out[#out + 1] = s
        elseif allowProject and s.mapID and (not minimapRoots or sameMinimapZone(s.mapID, mapID, minimapRoots)) then
            local x, y = P.Project(s.mapID, s.x, s.y, mapID)
            if x then out[#out + 1] = copySpawn(s, mapID, x, y) end
        end
    end
    return out, continent
end


-- Side of an NPC from QuestieDB's friendlyToFaction / faction fields.
-- Returns "Alliance", "Horde", or nil (both / unknown). Never guesses
-- from a zone name — unknown stays visible.
local function parseSide(f)
    if type(f) == "number" then
        -- Well-known WoW faction IDs (general, not character-specific).
        local ALLIANCE_FAC = {
            [47]=true, [54]=true, [69]=true, [72]=true, [469]=true,
            [589]=true, [930]=true, [946]=true, [978]=true,
        }
        local HORDE_FAC = {
            [67]=true, [68]=true, [76]=true, [81]=true, [530]=true,
            [911]=true, [922]=true, [941]=true,
        }
        if ALLIANCE_FAC[f] then return "Alliance" end
        if HORDE_FAC[f] then return "Horde" end
        return nil
    end
    if type(f) ~= "string" or f == "" then return nil end
    local u = string.upper(f)
    if u == "ALLIANCE" or u == "A" then return "Alliance" end
    if u == "HORDE" or u == "H" then return "Horde" end
    local hasA = u:find("A", 1, true)
    local hasH = u:find("H", 1, true)
    if hasA and not hasH then return "Alliance" end
    if hasH and not hasA then return "Horde" end
    return nil
end

local function npcSide(entityId)
    local n = D.GetNpc(entityId)
    if not n then return nil end
    return parseSide(n.friendlyToFaction) or parseSide(n.faction)
end

local function npcFactionOk(entityKind, entityId)
    if entityKind ~= "npc" or not entityId then return true end
    local side = npcSide(entityId)
    if not side then return true end
    local pf = UnitFactionGroup and QG.SV(UnitFactionGroup("player"))
    if type(pf) ~= "string" or pf == "" then return true end
    return side == pf
end

-- Quest's faction from its race mask, then from starter NPCs when the
-- mask is 0 or mixed. "requiredRaces = 0" used to mean "anyone", which
-- let Horde-only Grom'gol givers (empty friendlyToFaction) show to
-- Alliance on the continent.
function D.QuestSide(q)
    if type(q) ~= "table" then q = D.GetQuest(q) end
    if not q then return nil end
    local rm = q.requiredRaces or 0
    if rm ~= 0 then
        local a = band(rm, ALLIANCE) ~= 0
        local h = band(rm, HORDE) ~= 0
        if a and not h then return "Alliance" end
        if h and not a then return "Horde" end
    end
    local a, h = false, false
    for _, s in ipairs(q.starters or {}) do
        if s.kind == "npc" and s.id then
            local side = npcSide(s.id)
            if side == "Alliance" then a = true
            elseif side == "Horde" then h = true end
        end
    end
    if a and not h then return "Alliance" end
    if h and not a then return "Horde" end
    return nil
end

function D.FactionOk(q, entityKind, entityId)
    if type(q) ~= "table" then q = D.GetQuest(q) end
    local pf = UnitFactionGroup and QG.SV(UnitFactionGroup("player"))
    if type(pf) ~= "string" or pf == "" then return true end
    if entityKind and entityId and not npcFactionOk(entityKind, entityId) then
        return false
    end
    if q then
        local side = D.QuestSide(q)
        if side and side ~= pf then return false end
    end
    return true
end

-- Identity fit only: active/completed status, level and prerequisites belong
-- to route adaptation or IsAvailable, not this visibility decision.
function D.GuideQuestEligible(q, identityOnly)
    if type(q) ~= "table" then q = D.GetQuest(q) end
    if not q then return nil end
    local unknown = false
    local cm, rm = tonumber(q.requiredClasses) or 0, tonumber(q.requiredRaces) or 0
    local mine = playerClassMask()
    if cm ~= 0 then
        if mine == 0 then unknown = true elseif band(cm, mine) == 0 then return false end
    end
    if rm ~= 0 then
        local exactRace = exactPlayerRaceMask()
        if not exactRace then unknown = true elseif band(rm, exactRace) == 0 then return false end
    end
    local side = D.QuestSide(q)
    local playerSide = UnitFactionGroup and okp(UnitFactionGroup, "player")
    if side then
        if type(playerSide) ~= "string" or playerSide == "" then unknown = true
        elseif side ~= playerSide then return false end
    end
    if identityOnly then
        if unknown then return nil end
        return true
    end
    if not skillOk(q) or not specializationOk(q.requiredSpecialization) or not ranksOk(q.requiredRanks) then return false end
    if type(q.requiredSkill) == "table" then
        local _, sure = playerSkillRank(q.requiredSkill[1] or q.requiredSkill.id)
        if not sure then unknown = true end
    end
    if (q.requiredRanks or (tonumber(q.requiredSpecialization) or 0) > 0)
        and not (IsSpellKnown or IsPlayerSpell or (C_SpellBook and C_SpellBook.IsSpellKnown)) then unknown = true end
    if unknown then return nil end
    return true
end

-- Add-on suggestions, not extra synthetic guide steps. These are drawn from
-- the current database indexes, and never create quest IDs or coordinates.
function D.PersonalQuestSuggestions(limit)
    local out = {}
    if not D.indexed then return out end
    limit = math.max(1, math.min(20, math.floor(tonumber(limit) or 3)))
    local candidates = {}
    local cm = playerClassMask()
    if cm ~= 0 then
        for _, id in ipairs(D.classQuests or {}) do candidates[id] = {kind = "class"} end
    end
    for skill, ids in pairs(D.profQuests or {}) do
        if knowsProfession(skill) then
            for _, id in ipairs(ids) do
                if not candidates[id] then candidates[id] = {kind = "profession", professionId = skill}
                elseif candidates[id].kind == "profession" and skill < candidates[id].professionId then candidates[id].professionId = skill end
            end
        end
    end
    local map = C_Map and C_Map.GetBestMapForUnit and okp(C_Map.GetBestMapForUnit, "player")
    for id, tag in pairs(candidates) do
        local q = D.GetQuest(id)
        if q and not inLog(id) and not flaggedComplete(id) and D.GuideQuestEligible(q) == true and D.IsAvailable(q, true) then
            local spot = D.QuestGiverSpot(id)
            if spot and spot.mapID and spot.x and spot.y then
                out[#out + 1] = {id = id, questId = id, name = q.name or ("Quest " .. id),
                    level = q.level, requiredLevel = q.requiredLevel, kind = tag.kind,
                    professionId = tag.professionId, spot = spot,
                    mapID = spot.mapID, x = spot.x, y = spot.y,
                    nearby = spot.mapID == map}
            end
        end
    end
    table.sort(out, function(a, b)
        if a.nearby ~= b.nearby then return a.nearby end
        if a.kind ~= b.kind then return a.kind == "class" end
        local al, bl = tonumber(a.requiredLevel) or tonumber(a.level) or 0, tonumber(b.requiredLevel) or tonumber(b.level) or 0
        if al ~= bl then return al > bl end
        return a.id < b.id
    end)
    while #out > limit do out[#out] = nil end
    return out
end

function D.FactionOkForPin(p)
    if not p then return true end
    return D.FactionOk(p.questId, p.entityKind, p.entityId)
end


-- True when `child` is a descendant of `parent` (subzone, microdungeon, etc.).
-- Used so we project child-map pins up onto a zone or continent, but never
-- project a sibling zone (Stormwind) onto another (Westfall).
local function isDescendantMap(child, parent)
    if not child or not parent or child == parent then return false end
    if not (C_Map and C_Map.GetMapInfo) then return false end
    local info, guard = C_Map.GetMapInfo(child), 0
    while type(info) == "table" and info.parentMapID and guard < 8 do
        if info.parentMapID == parent then return true end
        info = C_Map.GetMapInfo(info.parentMapID)
        guard = guard + 1
    end
    return false
end

-- Quest IDs the built-in Map & Quest Log would put on this map
-- (C_QuestLog.GetQuestsOnMap, plus C_QuestLine.GetAvailableQuestLines
-- when present). Used to cut available "!" clutter to native density.
function D.NativeQuestsOnMap(mapID)
    local ids, n, nAvail = {}, 0, 0
    if not mapID then return ids, 0, 0 end
    local function add(id)
        id = tonumber(id)
        if not id or id <= 0 or ids[id] then return end
        ids[id] = true
        n = n + 1
        if not inLog(id) then nAvail = nAvail + 1 end
    end
    if C_QuestLog and C_QuestLog.GetQuestsOnMap then
        local ok, list = pcall(C_QuestLog and C_QuestLog.GetQuestsOnMap, mapID)
        if ok and type(list) == "table" then
            for _, q in ipairs(list) do
                if type(q) == "table" then
                    add(q.questID or q.questId or q.QuestID)
                elseif type(q) == "number" then
                    add(q)
                end
            end
        end
    end
    if C_QuestLine and C_QuestLine.GetAvailableQuestLines then
        local ok, lines = pcall(C_QuestLine and C_QuestLine.GetAvailableQuestLines, mapID)
        if ok and type(lines) == "table" then
            for _, ln in ipairs(lines) do
                if type(ln) == "table" then
                    add(ln.questID or ln.questId or ln.QuestID)
                end
            end
        end
    end
    return ids, n, nAvail
end

function D.AvailablePins(mapID, minimapRoots)
    if not QG:Get("mapAvailableIcons") or not mapID then return {} end
    local raw = D.byMapAvailable[mapID] or {}
    -- Include pins from child maps projected up, on continents AND zones
    -- (Questie draws subzone-keyed starters on the parent zone via HBD).
    -- We still skip this on microdungeons (mapType > Zone).
    local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
    local zoneOrUp = info and Enum and Enum.UIMapType and info.mapType
        and info.mapType <= (Enum.UIMapType.Zone or 3)
    if zoneOrUp or minimapRoots then
        raw = { unpack(raw) }
        for m, list in pairs(D.byMapAvailable) do
            local related
            if minimapRoots then
                related = sameMinimapZone(m, mapID, minimapRoots)
            elseif zoneOrUp then
                related = isDescendantMap(m, mapID)
            end
            if m ~= mapID and related then
                for _, e in ipairs(list) do
                    local x, y = P.Project(e.mapID, e.x, e.y, mapID)
                    if x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
                        raw[#raw + 1] = { questId = e.questId, kind = "available", entityKind = e.entityKind,
                            entityId = e.entityId, x = x, y = y, mapID = mapID }
                    end
                end
            end
        end
    end
    -- merge same quest + same entity, then filter availability
    local seen, out = {}, {}
    -- When the game reports start-quest POIs on this map, use that as
    -- an allow-list so our "!" density is close to the native Map &
    -- Quest Log. If it reports none (only in-log, or the API is empty),
    -- keep our database list, still gated by InLevelRange.
    -- beta.33.3: the database is the source of truth. The game's own
    -- list (GetQuestsOnMap / quest lines) used to be an allow-list here:
    -- whenever it named even one quest, every other database "!" on the
    -- map was dropped, so most givers vanished from both maps.
    local nativeAllow = nil
    for _, e in ipairs(raw) do
        local key = tostring(e.questId) .. ":" .. tostring(e.entityKind) .. ":" .. tostring(e.entityId)
        -- keep first spot of that entity (enough for a "!")
        if not seen[key] then
            seen[key] = true
            local ok, trivial = D.IsAvailable(e.questId)
            if ok and D.FactionOk(e.questId, e.entityKind, e.entityId) and (not D.InLevelRange or D.InLevelRange(e.questId)) then
                if nativeAllow and not nativeAllow[e.questId] then
                    -- not on the native list; skip this "!"
                else
                    local q = D.GetQuest(e.questId)
                    out[#out + 1] = {
                        kind = "available", questId = e.questId, name = q and q.name,
                        level = q and q.level, trivial = trivial,
                        qkind = D.QuestKind and D.QuestKind(q) or "normal",
                        pinStyle = D.QuestPinStyle(q, "available", trivial),
                        x = e.x, y = e.y, mapID = mapID,
                        entityKind = e.entityKind, entityId = e.entityId,
                    }
                end
            end
        end
    end
    -- Per-quest icon cap (default 30), then 2% thinning of the same
    -- quest's remaining starters. One "!" per giver already happened
    -- via collapseSameGiver later in Cluster.
    out = D.CapPerQuest(out, QG:Get("mapAvailablePerQuest") or 30)
    return out
end

-- All quests that have a starter on this map, grouped by Alliance / Horde /
-- Neutral, without the player's faction or "doable" filters. Used by the
-- Browse "Quests by Faction" tab (the map itself still hides the other side).
function D.QuestsByFaction(mapID)
    local A, H, N = {}, {}, {}
    if not mapID then return A, H, N end
    local raw = {}
    for _, e in ipairs(D.byMapAvailable[mapID] or {}) do
        raw[#raw + 1] = e
    end
    if isDescendantMap then
        for m, list in pairs(D.byMapAvailable) do
            if m ~= mapID and isDescendantMap(m, mapID) then
                for _, e in ipairs(list) do raw[#raw + 1] = e end
            end
        end
    end
    local seen = {}
    local function add(qid)
        qid = tonumber(qid)
        if not qid or seen[qid] then return end
        seen[qid] = true
        local q = D.GetQuest(qid)
        if not q then return end
        local side = (D.QuestSide and D.QuestSide(q)) or "Neutral"
        local row = { questId = qid, name = q.name, level = q.level, side = side, kind = "quest", id = qid }
        if side == "Alliance" then A[#A + 1] = row
        elseif side == "Horde" then H[#H + 1] = row
        else N[#N + 1] = row end
    end
    for _, e in ipairs(raw) do add(e.questId) end
    local function byLevel(a, b)
        local la, lb = tonumber(a.level) or 0, tonumber(b.level) or 0
        if la ~= lb then return la < lb end
        return (a.name or "") < (b.name or "")
    end
    table.sort(A, byLevel)
    table.sort(H, byLevel)
    table.sort(N, byLevel)
    return A, H, N
end

-- Only hidden item objectives consult the bags outside of normal log progress.
-- Remember the state already displayed for each active quest.
local hiddenBagObjectives = {}
local function objectiveFinished(questId, objective, liveRows)
    if type(objective) ~= "table" then return false, nil end
    if objective.kind == "reputation" then
        local standing = currentStanding(objective.id)
        local need = tonumber(objective.value)
        local name
        if C_Reputation and C_Reputation.GetFactionDataByID then
            local info = okp(C_Reputation.GetFactionDataByID, objective.id)
            name = type(info) == "table" and info.name or nil
        elseif GetFactionInfoByID then name = okp(GetFactionInfoByID, objective.id) end
        local text = (type(name) == "string" and name or ("Reputation " .. tostring(objective.id)))
        if standing and need then return standing >= need, text .. ": " .. standing .. "/" .. need end
        return false, text
    end
    if objective.hiddenSource then
        local itemId = objective.id
        local count = itemCount(itemId)
        local owned = count ~= nil and count > 0
        if questId and itemId then
            local items = hiddenBagObjectives[questId]
            if not items then items = {}; hiddenBagObjectives[questId] = items end
            if items[itemId] == nil then items[itemId] = owned end
        end
        if owned then return true, objective.text end
    end
    local objs = liveRows
    if objs == nil then objs = questObjectives(questId) end
    if type(objs) ~= "table" then return false, nil end
    local index = objective.objectiveIndex
    if type(index) == "number" and index > 0 and index % 1 == 0 and type(objs[index]) == "table" then
        local live = objs[index]
        return live.finished and true or false, objective.text or live.text, live.type
    end
    -- Unlinked extra objectives are intentionally hidden from the live log.
    -- Similar wording is not permission to borrow another row's completion.
    if objective.kind == "extra" then return false, nil end
    local text = objective.text
    if not text or text == "" then
        local getter = objective.kind == "npc" and D.GetNpc or objective.kind == "object" and D.GetObject or objective.kind == "item" and D.GetItem
        local entity = getter and getter(objective.id)
        text = entity and entity.name
    end
    local needle = (QG.SafeLower and QG.SafeLower(text)) or ""
    if needle == "" then return false, nil end
    local matched, matchedText
    for _, o in ipairs(objs) do
        local t = (QG.Plain and QG.Plain(o.text)) or ""
        local tl = (QG.SafeLower and QG.SafeLower(t)) or ""
        if tl ~= "" and (tl:find(needle, 1, true) or needle:find(tl, 1, true)) then
            -- Ambiguous names are unknown, never borrowed from another objective.
            if matched then return false, nil end
            matched, matchedText = o, t
        end
    end
    if matched then return matched.finished and true or false, matchedText, matched.type end
    return false, nil
end

-- Copy of a database objective with game-log text filled in, so
-- ObjectiveIconKind can see "slain" when QuestieDB left text empty.
local function enrichObjective(qid, o, liveRows)
    local e = {}
    for k, v in pairs(o or {}) do e[k] = v end
    local finished, gameText, gameKind = objectiveFinished(qid, o, liveRows)
    if QG.Plain then gameKind = QG.Plain(gameKind) end
    e.liveKind = gameKind
    if type(gameText) == "string" and gameText ~= "" then
        e.text = gameText
    end
    return e, finished, e.text
end


------------------------------------------------------------------------
-- 2.0.0-beta.4: map-icon categories (same set as Questie's Icon Options,
-- original LITA art). Objective kinds and quest-pin styles are decided
-- here so MapIcons only looks up a cell and a size slider.
------------------------------------------------------------------------

local TALK_HINT = { "talk to", "speak to", "speak with", "talk with", "listen to", "gossip", "report to", "report back" }
local INTERACT_HINT = { "use ", "click", "touch", "activate", "operate", "ring the", "light the" }
local SLAY_HINT = { "slain", "killed", "kill ", "defeat", "destroy", "slay" }
local EVENT_HINT = { "explore", "witness", "investigate", "enter the", "visit " }

local function hay(o)
    return string.lower(QG.AsText and QG.AsText(o and o.text) or tostring((o and o.text) or ""))
end

local function hasHint(text, list)
    for _, w in ipairs(list) do
        if text:find(w, 1, true) then return true end
    end
    return false
end

local OBJECTIVE_FILE_KIND = {
    [1] = "slay", [2] = "loot", [3] = "event", [4] = "object", [5] = "talk", [17] = "interact",
}
local PICKUP_HINT = { "collect ", "gather ", "pick up ", "retrieve ", "recover ", "loot " }
local DELIVERY_HINT = { "deliver ", "return the", "bring the" }

-- A source can describe an actionable pickup or drop even when the
-- objective's overall goal is to use the resulting item somewhere else.
function D.ObjectiveIconKind(o, spot)
    if type(o) ~= "table" then return "event" end
    local source = spot and spot.itemSource
    if source == "drop" then return "drop" end
    if source == "vendor" then return "buy" end
    if source == "pickup" then return "loot" end

    local text = hay(o)
    local icon = OBJECTIVE_FILE_KIND[o.iconFile]
    local k = o.kind or o.Type or o.type
    local live = o.liveKind
    if QG.Escort and QG.Escort.TextSaysEscort(text) then return "escort" end
    if hasHint(text, SLAY_HINT) then return "slay" end
    if k == "item" or live == "item" then return "loot" end
    if hasHint(text, TALK_HINT) then return "talk" end
    if hasHint(text, DELIVERY_HINT) then return "deliver" end
    if hasHint(text, EVENT_HINT) then return "explore" end
    if k == "object" and hasHint(text, PICKUP_HINT) then return "loot" end
    if hasHint(text, INTERACT_HINT) or k == "spell" or k == "interact" then return "interact" end
    if icon then return icon end
    if k == "talk" or k == "object" then return k end
    if k == "npc" or k == "monster" or k == "killcredit" or live == "monster" then return "slay" end
    return "event"
end

-- Available / complete marks: normal gold, metallic-silver trivial,
-- teal repeatable (and daily), amber event/holiday, ruby PvP.
-- "Unavailable" (too high, or low-level dimmed) uses the silver cell.
function D.QuestPinStyle(q, role, trivial)
    role = (role == "complete" or role == "turnin") and "complete" or "available"
    if trivial then return role .. "_trivial" end
    local kind = (q and D.QuestKind and D.QuestKind(q)) or "normal"
    if kind == "repeatable" or kind == "daily" then return role .. "_repeatable" end
    if kind == "holiday" then return role .. "_event" end
    if kind == "pvp" then return role .. "_pvp" end
    return role
end

-- Andrew's monotone-chain convex hull. pts are {x=,y=} in 0-1 map space.
-- Original implementation (a standard algorithm; not copied from Questie).
function D.ConvexHull(pts)
    if type(pts) ~= "table" or #pts < 3 then return pts or {} end
    local p = {}
    for i = 1, #pts do
        local x, y = pts[i].x or pts[i][1], pts[i].y or pts[i][2]
        if x and y then p[#p + 1] = { x = x, y = y } end
    end
    if #p < 3 then return p end
    table.sort(p, function(a, b)
        if a.x == b.x then return a.y < b.y end
        return a.x < b.x
    end)
    -- de-dupe exact copies
    local u = { p[1] }
    for i = 2, #p do
        if p[i].x ~= u[#u].x or p[i].y ~= u[#u].y then u[#u + 1] = p[i] end
    end
    p = u
    if #p < 3 then return p end
    local function cross(o, a, b)
        return (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x)
    end
    local lower = {}
    for i = 1, #p do
        while #lower >= 2 and cross(lower[#lower - 1], lower[#lower], p[i]) <= 0 do
            lower[#lower] = nil
        end
        lower[#lower + 1] = p[i]
    end
    local upper = {}
    for i = #p, 1, -1 do
        while #upper >= 2 and cross(upper[#upper - 1], upper[#upper], p[i]) <= 0 do
            upper[#upper] = nil
        end
        upper[#upper + 1] = p[i]
    end
    lower[#lower] = nil
    upper[#upper] = nil
    local hull = {}
    for i = 1, #lower do hull[#hull + 1] = lower[i] end
    for i = 1, #upper do hull[#hull + 1] = upper[i] end
    return hull
end

-- Project a foreign-map point onto this map's edge (for off-map quest
-- marks). Returns nil when the point already sits on this map, or when
-- the client cannot convert coordinates.
-- Project a foreign-map (or already-out-of-range) point onto this
-- map's edge. Returns nil when the point already sits on this map,
-- when it is too far to count as "just off", or when we cannot convert.
-- The optional 5th argument of P.Project is required so a neighbouring
-- zone is not dropped before we can clamp it.
local function clampMapEdge(px, py)
    if not px or not py then return nil end
    if px >= 0 and px <= 1 and py >= 0 and py <= 1 then return nil end
    -- "Just off this map": within 60% of a map-side past the border.
    if px < -0.6 or px > 1.6 or py < -0.6 or py > 1.6 then return nil end
    local cx = math.min(0.96, math.max(0.04, px))
    local cy = math.min(0.96, math.max(0.04, py))
    return cx, cy, "edge"
end

function D.ProjectToMapEdge(mapID, srcMap, x, y)
    if not mapID or not srcMap or not x or not y then return nil end
    return clampMapEdge(P.Project(srcMap, x, y, mapID, true))
end

-- In-log objective and turn-in marks whose target sits just off the
-- open map. One pin per quest, at the nearest edge. Never drawn on
-- continents, and MapIcons skips them on the minimap.
function D.EdgePins(mapID)
    if not QG:Get("mapEdgeIcons") or not mapID then return {} end
    local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
    local continent = info and Enum and Enum.UIMapType and info.mapType and info.mapType <= (Enum.UIMapType.Continent or 2)
    if continent then return {} end

    local function distOutside(px, py)
        local cx = math.min(1, math.max(0, px))
        local cy = math.min(1, math.max(0, py))
        local dx, dy = px - cx, py - cy
        return math.sqrt(dx * dx + dy * dy)
    end

    local hideUntracked = QG:Get("mapHideUntracked")
    local showObjectives = QG:Get("mapObjectiveSpawns")

    -- Closest just-off spawn per quest.
    local best = {} -- qid -> {dist, pin}
    local function consider(qid, pin, srcMap, sx, sy)
        local px, py = P.Project(srcMap, sx, sy, mapID, true)
        if not px or not py then return end
        if px >= 0 and px <= 1 and py >= 0 and py <= 1 then return end
        local ex, ey = clampMapEdge(px, py)
        if not ex then return end
        local d = distOutside(px, py)
        local cur = best[qid]
        if not cur or d < cur.dist then
            pin.x, pin.y, pin.mapID = ex, ey, mapID
            pin.edge = true
            pin.kind = pin.kind or "spawn"
            best[qid] = { dist = d, pin = pin }
        end
    end

    for _, qid in ipairs(logQuestIds()) do
        local q = D.GetQuest(qid)
        if q then
            local complete = questIsComplete(qid)
            local liveRows
            if not complete then
                liveRows = questObjectives(qid) or false
                complete = allObjectivesFinished(liveRows)
            end
            if complete then
                for _, s in ipairs(q.finishers or {}) do
                    local spots, name = entitySpawns(s.kind, s.id)
                    for _, sp in ipairs(spots or {}) do
                        consider(qid, {
                            kind = "turnin", questId = qid,
                            name = (q and q.name) or name,
                            entityKind = s.kind, entityId = s.id,
                            pinStyle = D.QuestPinStyle and D.QuestPinStyle(q, "complete", false) or nil,
                            text = "Just off this map",
                        }, sp.mapID or mapID, sp.x, sp.y)
                    end
                end
            elseif showObjectives and (not hideUntracked or isQuestTracked(qid)) then
                for _, o in ipairs(q.objectives or {}) do
                    local enriched, finished, gameText = enrichObjective(qid, o, liveRows)
                    if not finished then
                        local ids = o.ids or { o.id }
                        local spots, name = objectiveSpawns(o)
                        local icon = D.ObjectiveIconKind(enriched)
                        for _, sp in ipairs(spots or {}) do
                            consider(qid, {
                                kind = "spawn", questId = qid, name = (q and q.name),
                                text = (gameText or o.text or name or "Just off this map") .. " (just off this map)",
                                level = q and q.level,
                                entityKind = o.kind, entityId = o.id,
                                iconKind = sp.itemSource and D.ObjectiveIconKind(enriched, sp) or icon,
                                itemId = (o.kind == "item" and o.id) or sp.itemId,
                                npcId = sp.npcId or (o.kind == "npc" and (o.id or (ids and ids[1]))) or nil,
                            }, sp.mapID or mapID, sp.x, sp.y)
                        end
                    end
                end
            end
        end
    end
    local out = {}
    for _, v in pairs(best) do out[#out + 1] = v.pin end
    return out
end

function D.ObjectivePins(mapID, minimapRoots)
    if not QG:Get("mapObjectiveSpawns") or not mapID then return {} end
    local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
    local continent = info and Enum and Enum.UIMapType and info.mapType and info.mapType <= (Enum.UIMapType.Continent or 2)
    if continent and QG:Get("mapHideOnContinent") then return {} end
    local out = {}
    local hideUntracked = QG:Get("mapHideUntracked")
    for _, qid in ipairs(logQuestIds()) do
        if hideUntracked and not isQuestTracked(qid) then
            -- skip untracked objectives; available and turn-in marks still show
        elseif not questIsComplete(qid) then
            local liveRows = questObjectives(qid) or false
            local q = not allObjectivesFinished(liveRows) and D.GetQuest(qid)
            if q then
                for _, o in ipairs(q.objectives or {}) do
                    local enriched, finished, gameText = enrichObjective(qid, o, liveRows)
                    if not finished then
                        local ids = o.ids or { o.id }
                        local spots, name = objectiveSpawns(o)
                        -- Project subzone spawns onto this zone (and the
                        -- continent, when that is the open map) through
                        -- world coordinates. Exact-map-only used to drop
                        -- Defias marks whose DB map was a Westfall subzone.
                        local on = onMap(spots, mapID, true, minimapRoots)
                        local icon = D.ObjectiveIconKind(enriched)
                        for _, sp in ipairs(on) do
                            out[#out + 1] = {
                                kind = "spawn", questId = qid, name = (q and q.name),
                                text = gameText or o.text or name,
                                level = q and q.level,
                                x = sp.x, y = sp.y, mapID = mapID,
                                entityKind = o.kind, entityId = o.id,
                                iconKind = sp.itemSource and D.ObjectiveIconKind(enriched, sp) or icon,
                                itemId = (o.kind == "item" and o.id) or sp.itemId,
                                npcId = sp.npcId or (o.kind == "npc" and (o.id or (ids and ids[1]))) or nil,
                            }
                        end
                    end
                end
            end
        end
    end
    return out
end

function D.QuestReadyToTurnIn(id) return questReadyToTurnIn(id) end
-- 2.0.0-beta.35 (turn-in route): spawn spots of an npc / object / item
-- source, and an objective's live state (enriched, finished, game text).
function D.EntitySpawns(kind, id) return entitySpawns(kind, id) end
-- beta.36 helpers for chains, leftovers and class quests
function D.IsQuestDone(id) return flaggedComplete(tonumber(id)) end
function D.InLog(id) return inLog(tonumber(id)) end
function D.IsRepeatable(q) return isRepeatable(q) end
function D.ClassMask() return playerClassMask() end
function D.Band(a, b) return band(a, b) end
function D.RaceMask() return playerRaceMask() end
-- Reward items a database lists for a quest (only read when asked).
function D.QuestRewardItems(id)
    local E = qdb and qdb.ready and qdb.Quest
    if not E or not id then return nil end
    local out = {}
    for _, key in ipairs({ "rewardChoiceItems", "rewardItems" }) do
        for _, iid in ipairs(idList(field(E, id, key))) do out[#out + 1] = iid end
    end
    return (#out > 0) and out or nil
end
function D.ObjectiveState(qid, o) return enrichObjective(qid, o) end

function D.TurnInPins(mapID, minimapRoots)
    if not QG:Get("mapTurnInIcons") or not mapID then return {} end
    local out = {}
    for _, qid in ipairs(logQuestIds()) do
        local complete = questReadyToTurnIn(qid)
        -- show finishers for complete quests always; also for incomplete if we want "where it ends"
        -- the request is "turn-in icons for all quests (from DB finisher)" — show for complete ones
        -- and for quests in the log that are ready. Also show a quieter mark? Just complete is clearer.
        if complete then
            local q = D.GetQuest(qid)
            if q then
                for _, s in ipairs(q.finishers or {}) do
                    local spots, name = entitySpawns(s.kind, s.id)
                    local on = onMap(spots, mapID, true, minimapRoots)
                    for _, sp in ipairs(on) do
                        out[#out + 1] = {
                            kind = "turnin", questId = qid, name = (q and q.name) or name,
                            x = sp.x, y = sp.y, mapID = mapID,
                            entityKind = s.kind, entityId = s.id,
                            pinStyle = D.QuestPinStyle(q, "complete", false),
                        }
                    end
                end
            end
        end
    end
    return out
end

-- Merge pins that sit close together. Never given foreign pins.
-- 1.6.2 (Questie-like):
--   * count is ALWAYS the number of distinct quest IDs, never spawn points.
--   * Available marks: one "!" per quest giver (same entity). Several
--     available quests at that giver become one pin whose number is how
--     many distinct quests it offers. Different givers merge only when
--     they genuinely overlap (default ~1.2% of the map).
--   * Objective spawn dots are thinned when they overlap, and never get
--     a numbered badge (a swarm of mob dots must not become "41").
--   * Kinds are never mixed into one badge.
-- Same-giver collapse happens even when mapClusterIcons is off (one "!"
-- per NPC is the rule). Spatial merge of different givers honors the setting.

local function distinctQuestIds(members)
    local seen, n, first = {}, 0, nil
    for _, p in ipairs(members or {}) do
        local id = p.questId
        if id and not seen[id] then
            seen[id] = true
            n = n + 1
            first = first or id
        end
    end
    return n, first
end

local function averageXY(g)
    local cx, cy = 0, 0
    for _, p in ipairs(g) do cx, cy = cx + (p.x or 0), cy + (p.y or 0) end
    return cx / math.max(1, #g), cy / math.max(1, #g)
end

local function copyPin(src, x, y, members, count)
    local p = {}
    for k, v in pairs(src) do p[k] = v end
    p.x, p.y, p.members, p.count = x, y, members, count
    return p
end

local function unionFind(pins, dist)
    local n = #pins
    local parent = {}
    for i = 1, n do parent[i] = i end
    local function find(i)
        while parent[i] ~= i do parent[i] = parent[parent[i]]; i = parent[i] end
        return i
    end
    local d2 = dist * dist
    for i = 1, n do
        local pi = pins[i]
        for j = i + 1, n do
            local pj = pins[j]
            local dx, dy = (pi.x or 0) - (pj.x or 0), (pi.y or 0) - (pj.y or 0)
            if dx * dx + dy * dy <= d2 then
                local a, b = find(i), find(j)
                if a ~= b then parent[b] = a end
            end
        end
    end
    local groups = {}
    for i = 1, n do
        local r = find(i)
        groups[r] = groups[r] or {}
        groups[r][#groups[r] + 1] = pins[i]
    end
    local out = {}
    for _, g in pairs(groups) do out[#out + 1] = g end
    return out
end

local function flattenMembers(group)
    local members = {}
    for _, p in ipairs(group) do
        if p.members then
            for _, m in ipairs(p.members) do members[#members + 1] = m end
        else
            members[#members + 1] = p
        end
    end
    return members
end

-- Collapse several available (or turn-in) pins from the same giver into one.
local function collapseSameGiver(list, kind)
    local buckets, order = {}, {}
    for _, p in ipairs(list) do
        local key
        if p.entityKind and p.entityId then
            key = tostring(p.entityKind) .. ":" .. tostring(p.entityId)
        else
            -- no giver identity: treat each exact coordinate as its own giver
            key = "xy:" .. string.format("%.4f:%.4f", p.x or 0, p.y or 0)
        end
        if not buckets[key] then
            buckets[key] = {}
            order[#order + 1] = key
        end
        buckets[key][#buckets[key] + 1] = p
    end
    local collapsed = {}
    for _, key in ipairs(order) do
        local g = buckets[key]
        local cx, cy = averageXY(g)
        local nq, qid = distinctQuestIds(g)
        local p = copyPin(g[1], cx, cy, g, nq)
        p.questId = qid or p.questId
        p.kind = kind
        collapsed[#collapsed + 1] = p
    end
    return collapsed
end

local function mergeOverlapping(list, dist, kind)
    if #list < 2 then return list end
    local groups = unionFind(list, dist)
    local merged = {}
    for _, g in ipairs(groups) do
        if #g == 1 then
            merged[#merged + 1] = g[1]
        else
            local members = flattenMembers(g)
            local cx, cy = averageXY(g)
            local nq, qid = distinctQuestIds(members)
            local p = copyPin(g[1], cx, cy, members, nq)
            p.questId = qid or p.questId
            p.kind = kind
            merged[#merged + 1] = p
        end
    end
    return merged
end

-- Default spawn-cluster radius: about 5% of the map. 0.012 (same-spot)
-- left Westfall sprayed with ~80 tiny dots. Available and turn-in marks
-- never use this: they only collapse the same giver.
-- 1.5% of a 0–1 zone map (Questie-like minimum-distance skip). Not a
-- merge into a numbered "!": nearby extra icons are dropped, and the
-- kept mark can carry the dropped pins as members for a combined tooltip.
QG.THIN_DIST = 0.015
QG.SPAWN_CLUSTER_DIST = 0.015
-- 2.0.0-beta.11: a town or hillside (about 12% of a zone map) becomes
-- one objective icon. Average-linkage (centroid distance) so nearby
-- sub-camps of the same area merge, while a named hillside a bit
-- further off stays its own icon. Cap is a few areas per quest, not
-- 25 dots.
QG.AREA_DIST = 0.12
QG.AVAILABLE_PER_QUEST = 30
QG.OBJECTIVE_PER_QUEST = 4

function D.CapPerQuest(pins, cap)
    cap = tonumber(cap) or 0
    if cap <= 0 or not pins then return pins or {} end
    local counts, out = {}, {}
    for _, p in ipairs(pins) do
        local id = p.questId or 0
        counts[id] = (counts[id] or 0) + 1
        if counts[id] <= cap then out[#out + 1] = p end
    end
    return out
end

-- Keep pins at least `dist` apart within the same quest and kind
-- (and, for objectives, the same icon kind). Nearest to the zone
-- centre is preferred, so a field of mobs becomes a spread of marks
-- instead of a pile or a single numbered "!".
function D.ThinNearby(pins, dist)
    if not pins or #pins < 2 then return pins or {} end
    dist = tonumber(dist) or (QG.THIN_DIST or 0.015)
    if dist <= 0 then return pins end
    local d2 = dist * dist
    local function key(p)
        local k = p.kind or "spawn"
        local q = tostring(p.questId or "?")
        if k == "spawn" then
            return k .. ":" .. q .. ":" .. tostring(p.iconKind or p.entityKind or "slay")
        end
        return k .. ":" .. q
    end
    local buckets, order = {}, {}
    for _, p in ipairs(pins) do
        local k = key(p)
        if not buckets[k] then buckets[k] = {}; order[#order + 1] = k end
        buckets[k][#buckets[k] + 1] = p
    end
    local out = {}
    for _, k in ipairs(order) do
        local group = buckets[k]
        table.sort(group, function(a, b)
            local da = (a.x or 0.5) - 0.5; da = da * da + ((a.y or 0.5) - 0.5) ^ 2
            local db = (b.x or 0.5) - 0.5; db = db * db + ((b.y or 0.5) - 0.5) ^ 2
            return da < db
        end)
        local kept = {}
        for _, p in ipairs(group) do
            local closeTo = nil
            for _, kpt in ipairs(kept) do
                local dx = (p.x or 0) - (kpt.x or 0)
                local dy = (p.y or 0) - (kpt.y or 0)
                if dx * dx + dy * dy < d2 then closeTo = kpt; break end
            end
            if not closeTo then
                kept[#kept + 1] = p
            else
                -- Keep the dropped pin as a member so a combined tooltip
                -- can list every nearby objective / quest, not only the
                -- one we drew.
                local members = flattenMembers({ closeTo, p })
                closeTo.members = members
                local nq = select(1, distinctQuestIds(members))
                if nq and nq > 1 then closeTo.count = nq end
            end
        end
        for _, p in ipairs(kept) do out[#out + 1] = p end
    end
    return out
end


-- When several quests share the same objective kind (slay, loot, …)
-- in the same area — Westfall's three Defias kill objectives over
-- Moonbrook — show one icon with a combined tooltip instead of three
-- overlapping sets. Never promotes a swarm into a numbered "!".
function D.MergeSharedSpawns(pins, dist)
    if not pins or #pins < 2 then return pins or {} end
    dist = tonumber(dist) or (QG.THIN_DIST or 0.015)
    if dist <= 0 then return pins end
    local spawns, rest = {}, {}
    for _, p in ipairs(pins) do
        if p.kind == "spawn" then
            spawns[#spawns + 1] = p
        else
            rest[#rest + 1] = p
        end
    end
    if #spawns < 2 then return pins end
    local buckets, order = {}, {}
    for _, p in ipairs(spawns) do
        local k = tostring(p.iconKind or p.entityKind or "slay")
        if not buckets[k] then buckets[k] = {}; order[#order + 1] = k end
        buckets[k][#buckets[k] + 1] = p
    end
    local out = {}
    for _, k in ipairs(order) do
        local groups = unionFind(buckets[k], dist)
        for _, g in ipairs(groups) do
            if #g == 1 then
                out[#out + 1] = g[1]
            else
                local members = flattenMembers(g)
                local cx, cy = averageXY(g)
                local nq, qid = distinctQuestIds(members)
                local p = copyPin(g[1], cx, cy, members, (nq and nq > 1) and nq or nil)
                p.questId = qid or p.questId
                p.kind = "spawn"
                p.hub = nil
                out[#out + 1] = p
            end
        end
    end
    for _, p in ipairs(rest) do out[#out + 1] = p end
    return out
end

-- When merging a set of objective markers from different sources,
-- …), pick one icon by majority, then by a distinctive-type priority
-- on a tie (talk before interact before explore before loot before
-- slay). The tooltip still lists every member. "event" is explore,
-- "object" is interact, raw npc/monster kinds are slay.
local ICON_KIND_ALIAS = {
    object = "interact",
    npc = "slay", monster = "slay", killcredit = "slay",
}
local ICON_KIND_PRIORITY = {
    escort = 1, talk = 2, interact = 3, explore = 4, event = 5,
    deliver = 6, buy = 7, loot = 8, drop = 9, slay = 10,
}

local function normalizedIconKind(p)
    if type(p) == "string" then
        local k = ICON_KIND_ALIAS[p] or p
        return k
    end
    local k = (p and (p.iconKind or p.entityKind)) or "slay"
    return ICON_KIND_ALIAS[k] or k or "slay"
end

function D.PickObjectiveIconKind(members)
    local counts, order = {}, {}
    for _, m in ipairs(members or {}) do
        local k = normalizedIconKind(m)
        if not counts[k] then
            counts[k] = 0
            order[#order + 1] = k
        end
        counts[k] = counts[k] + 1
    end
    local best, bestN, bestP
    for _, k in ipairs(order) do
        local n = counts[k]
        local p = ICON_KIND_PRIORITY[k] or 50
        if not best or n > bestN or (n == bestN and p < bestP) then
            best, bestN, bestP = k, n, p
        end
    end
    return best or "slay"
end

-- Merge every spawn in the same objective *area* into one pin, across
-- quests and icon kinds. The icon sits at the centroid; members are
-- flattened so the tooltip can list every quest and target that's
-- there. Average-linkage (merge while centroids are within `dist`)
-- keeps Moonbrook and the Dagger Hills as two icons, and merges
-- overlapping sub-camps of the same area into one. The drawn icon is
-- majority / priority (see PickObjectiveIconKind), not "whatever
-- happened to be first".
function D.MergeObjectiveAreas(pins, dist)
    if not pins or #pins < 2 then return pins or {} end
    dist = tonumber(dist) or (QG.AREA_DIST or 0.12)
    if dist <= 0 then return pins end
    local spawns, rest = {}, {}
    for _, p in ipairs(pins) do
        if p.kind == "spawn" then
            spawns[#spawns + 1] = p
        else
            rest[#rest + 1] = p
        end
    end
    if #spawns <= 1 then return pins end

    local clusters, kinds = {}, {}
    for i, p in ipairs(spawns) do
        clusters[i] = { p }
        kinds[i] = normalizedIconKind(p)
    end
    -- Average-linkage: merge while the centroids are within `dist`.
    -- Complete-linkage (farthest-pair) was too conservative: two camps
    -- whose edges were 0.07 apart stayed separate because their
    -- combined diameter exceeded 0.12, which left a Venn of overlapping
    -- icons on Westfall. Centroid distance matches "one icon per area".
    local function centroid(g)
        return averageXY(flattenMembers(g))
    end
    local d2 = dist * dist
    while #clusters > 1 do
        local best, bi, bj = d2 + 1, nil, nil
        local cents = {}
        for i = 1, #clusters do
            local cx, cy = centroid(clusters[i])
            cents[i] = { cx, cy }
        end
        for i = 1, #clusters - 1 do
            for j = i + 1, #clusters do
                if kinds[i] == kinds[j] then
                    local dx = cents[i][1] - cents[j][1]
                    local dy = cents[i][2] - cents[j][2]
                    local d = dx * dx + dy * dy
                    if d <= d2 and d < best then best, bi, bj = d, i, j end
                end
            end
        end
        if not bi then break end
        for _, p in ipairs(clusters[bj]) do
            clusters[bi][#clusters[bi] + 1] = p
        end
        table.remove(clusters, bj)
        table.remove(kinds, bj)
    end

    local out = {}
    for _, g in ipairs(clusters) do
        local members = flattenMembers(g)
        -- Centroid of every original spawn (flattened), so the icon
        -- sits in the middle of the area, not on a leftover thin-pin.
        local cx, cy = averageXY(members)
        local nq, first = distinctQuestIds(members)
        local ik = D.PickObjectiveIconKind(members)
        -- Prefer a member whose kind matches the chosen icon, so the
        -- leftover fields (entity name, text) aren't from a minority type.
        local src = g[1]
        for _, p in ipairs(members) do
            if normalizedIconKind(p) == ik then src = p; break end
        end
        local pin = copyPin(src, cx, cy, members, (nq and nq > 1) and nq or nil)
        pin.kind = "spawn"
        pin.areaHub = true
        pin.iconKind = ik
        if first then pin.questId = first end
        out[#out + 1] = pin
    end
    for _, p in ipairs(rest) do out[#out + 1] = p end
    return out
end

-- Cap spawn marks per quest. After MergeObjectiveAreas each pin is
-- already one area, so we keep the busiest areas (most member spawns)
-- rather than farthest-from-centre dots. Available and turn-in marks
-- are left alone.
function D.CapSpawnsPerQuest(pins, cap)

    cap = tonumber(cap) or 0
    if cap <= 0 or not pins then return pins or {} end
    local byQ, qorder, rest = {}, {}, {}
    for _, p in ipairs(pins) do
        if p.kind == "spawn" then
            local id = p.questId or 0
            if not byQ[id] then byQ[id] = {}; qorder[#qorder + 1] = id end
            byQ[id][#byQ[id] + 1] = p
        else
            rest[#rest + 1] = p
        end
    end
    local function densest(g, n)
        if #g <= n then return g end
        local scored = {}
        for i, p in ipairs(g) do
            local m = p.members
            scored[i] = { p = p, n = (type(m) == "table" and #m) or 1, i = i }
        end
        table.sort(scored, function(a, b)
            if a.n ~= b.n then return a.n > b.n end
            return a.i < b.i
        end)
        local kept = {}
        local types, included = {}, {}
        for _, row in ipairs(scored) do
            local kind = normalizedIconKind(row.p)
            if not types[kind] then
                types[kind], included[row.p] = true, true
                kept[#kept + 1] = row.p
                if #kept == n then return kept end
            end
        end
        for _, row in ipairs(scored) do
            if not included[row.p] then
                kept[#kept + 1] = row.p
                if #kept == n then break end
            end
        end
        return kept
    end
    local out = {}
    for _, id in ipairs(qorder) do
        for _, p in ipairs(densest(byQ[id], cap)) do
            out[#out + 1] = p
        end
    end
    for _, p in ipairs(rest) do out[#out + 1] = p end
    return out
end

function D.Cluster(pins, dist)
    if not pins or #pins == 0 then return pins or {} end
    -- 0.012 is "the same spot" (~1.2% of the map). The old 0.026–0.028
    -- merged a whole district of Stormwind into one "41" when it was
    -- applied to available marks. Spawn dots use a wider default.
    dist = dist or QG.SPAWN_CLUSTER_DIST or 0.015
    local byKind = { available = {}, turnin = {}, spawn = {}, other = {} }
    for _, p in ipairs(pins) do
        local k = p.kind
        if k ~= "available" and k ~= "turnin" and k ~= "spawn" then k = "other" end
        byKind[k][#byKind[k] + 1] = p
    end
    local out = {}

    -- One "!" (or "?") per giver. Never merge different nearby NPCs —
    -- that is what turned Stormwind into a single "41". The number on
    -- the pin is distinct quests for THAT giver only (collapseSameGiver).
    -- mapClusterIcons still thins overlapping spawn dots, below.
    local avail = collapseSameGiver(byKind.available, "available")
    for _, p in ipairs(avail) do out[#out + 1] = p end

    local turn = collapseSameGiver(byKind.turnin, "turnin")
    for _, p in ipairs(turn) do out[#out + 1] = p end

    -- Spawn marks: always thin nearby duplicates of the same quest and
    -- icon kind (default 1.5% of the map). A kill and a loot in the same
    -- field stay two icons. We never merge them into a numbered "!".
    -- mapClusterIcons used to gate this; thinning is the default look
    -- (Scott, Westfall beta.8: overlapping rings became a coloured mass)
    -- and is no longer optional. Cross-quest merge and the per-quest
    -- cap run afterwards in collect().
    local spawns = byKind.spawn
    if #spawns > 1 and D.ThinNearby then
        for _, pin in ipairs(D.ThinNearby(spawns, QG.THIN_DIST or 0.015)) do
            out[#out + 1] = pin
        end
    else
        for _, pin in ipairs(spawns) do out[#out + 1] = pin end
    end

    for _, p in ipairs(byKind.other) do out[#out + 1] = p end
    return out
end

-- Same-spot / town-hub merge for available and turn-in marks of
-- different givers. Cluster already collapsed same-NPC marks. This
-- passes a tight radius on a zone (a pile at Sentinel Hill becomes one
-- numbered mark) and a wider radius on a continent (one mark per town).
QG.ZONE_HUB_DIST = 0.008
QG.CONTINENT_HUB_DIST = 0.038

function D.MergeHubs(pins, radius)
    if not pins or #pins < 2 then return pins or {} end
    radius = tonumber(radius) or 0
    if radius <= 0 then return pins end
    local marks, rest = {}, {}
    for _, p in ipairs(pins) do
        if (p.kind == "available" or p.kind == "turnin") and D.FactionOkForPin(p) then
            marks[#marks + 1] = p
        elseif p.kind == "available" or p.kind == "turnin" then
            -- opposite-faction pin: drop it (belt and braces for continent hubs)
        else
            rest[#rest + 1] = p
        end
    end
    if #marks < 2 then
        for _, p in ipairs(marks) do rest[#rest + 1] = p end
        return rest
    end
    local groups = unionFind(marks, radius)
    local out = {}
    for _, g in ipairs(groups) do
        if #g == 1 then
            out[#out + 1] = g[1]
        else
            local members = flattenMembers(g)
            local kept = {}
            for _, m in ipairs(members) do
                if D.FactionOkForPin(m) then kept[#kept + 1] = m end
            end
            if #kept == 1 then
                out[#out + 1] = kept[1]
            elseif #kept > 1 then
                local cx, cy = averageXY(kept)
                local n, first = distinctQuestIds(kept)
                local allTurn = true
                for _, m in ipairs(kept) do
                    if m.kind ~= "turnin" then allTurn = false; break end
                end
                local pin = copyPin(kept[1], cx, cy, kept, n > 1 and n or nil)
                pin.kind = allTurn and "turnin" or "available"
                pin.hub = true
                pin.questId = first
                -- A mixed or multi-NPC hub is never "trivial" just because
                -- one member was.
                local anyNonTrivial = false
                for _, m in ipairs(kept) do
                    if not m.trivial then anyNonTrivial = true; break end
                end
                if anyNonTrivial then pin.trivial = false end
                out[#out + 1] = pin
            end
        end
    end
    for _, p in ipairs(rest) do out[#out + 1] = p end
    return out
end

local function questTitle(id)
    local q = D.GetQuest(id)
    if q and q.name then return q.name end
    if C_QuestLog and C_QuestLog.GetTitleForQuestID then
        return okp(C_QuestLog.GetTitleForQuestID, id) or ("Quest " .. tostring(id))
    end
    return "Quest " .. tostring(id)
end

local function progressLine(questId, hint)
    local objs = C_QuestLog and C_QuestLog.GetQuestObjectives and okp(C_QuestLog.GetQuestObjectives, questId)
    if type(objs) ~= "table" then return hint, false end
    if hint then
        local needle = (QG.SafeLower and QG.SafeLower(hint)) or ""
        if needle ~= "" then
            for _, o in ipairs(objs) do
                local t = (QG.Plain and QG.Plain(o.text)) or ""
                local tl = (QG.SafeLower and QG.SafeLower(t)) or ""
                if tl ~= "" and (tl:find(needle, 1, true) or needle:find(tl, 1, true)) then
                    return t, o.finished and true or false
                end
            end
        end
    end
    -- first unfinished, else first
    for _, o in ipairs(objs) do if not o.finished then return o.text, false end end
    if objs[1] then return objs[1].text, objs[1].finished and true or false end
    return hint, false
end

function D.TooltipForNpc(id, name)
    local lines = {}
    if not QG:Get("mapTooltips") and not QG:Get("questObjectSparkle") then return lines end
    if not id and name and P.Active().IdsByName then
        local ids = P.Active():IdsByName("Npc", name)
        id = ids and ids[1]
    end
    if not id then return lines end
    -- in-log objectives first
    for _, ref in ipairs(D.npcObjectives[id] or {}) do
        if inLog(ref.questId) then
            local text, done = progressLine(ref.questId, ref.text)
            lines[#lines + 1] = { questId = ref.questId, name = questTitle(ref.questId), text = text, finished = done, role = "objective" }
        end
    end
    -- also items this npc drops that are objectives
    local npc = D.GetNpc(id)
    -- item objectives: if we have a drop reverse we'd use it; check log items' npcDrops
    for _, qid in ipairs(logQuestIds()) do
        local q = D.GetQuest(qid)
        for _, o in ipairs((q and q.objectives) or {}) do
            if o.kind == "item" then
                local it = D.GetItem(o.id)
                local drops = it and it.npcDrops or {}
                for _, nid in ipairs(drops) do
                    if nid == id then
                        local text, done = progressLine(qid, o.text or (it and it.name))
                        local dropText = text
                        if QG:Get("mapDropRates") and D.FormatDropRate then
                            local s = D.FormatDropRate(o.id, id)
                            if s then dropText = (text or "") .. (text and "  " or "") .. s end
                        end
                        lines[#lines + 1] = { questId = qid, name = questTitle(qid), text = dropText, finished = done, role = "drop" }
                    end
                end
            end
        end
    end
    if QG:Get("npcGiveTakeTooltip") then
        for _, qid in ipairs(D.npcStarts[id] or {}) do
            local ok = D.IsAvailable(qid)
            if ok then
                lines[#lines + 1] = { questId = qid, name = questTitle(qid), text = "Available", finished = false, role = "start" }
            elseif inLog(qid) then
                lines[#lines + 1] = { questId = qid, name = questTitle(qid), text = "In your log", finished = false, role = "start" }
            end
        end
        for _, qid in ipairs(D.npcEnds[id] or {}) do
            if inLog(qid) then
                local ready = questIsComplete(qid)
                lines[#lines + 1] = { questId = qid, name = questTitle(qid), text = ready and "Ready to turn in" or "Turn in here", finished = ready, role = "end" }
            end
        end
    end
    return lines
end

function D.TooltipForItem(id, name)
    local lines = {}
    if not QG:Get("mapTooltips") and not QG:Get("questObjectSparkle") then return lines end
    if not id and name and P.Active().IdsByName then
        local ids = P.Active():IdsByName("Item", name)
        id = ids and ids[1]
    end
    if not id then return lines end
    for _, ref in ipairs(D.itemObjectives[id] or {}) do
        if inLog(ref.questId) then
            local text, done = progressLine(ref.questId, ref.text)
            lines[#lines + 1] = { questId = ref.questId, name = questTitle(ref.questId), text = text, finished = done, role = "objective" }
        end
    end
    local it = D.GetItem(id)
    if it and it.startQuest then
        local qid = it.startQuest
        if D.IsAvailable(qid) then
            lines[#lines + 1] = { questId = qid, name = questTitle(qid), text = "Starts a quest", finished = false, role = "start" }
        end
    end
    return lines
end

function D.TooltipForObject(id, name)
    local lines = {}
    if not QG:Get("mapTooltips") and not QG:Get("questObjectSparkle") then return lines end
    if not id and name and P.Active().IdsByName then
        local ids = P.Active():IdsByName("Object", name)
        id = ids and ids[1]
    end
    if not id then return lines end
    for _, ref in ipairs(D.objectObjectives[id] or {}) do
        if inLog(ref.questId) then
            local text, done = progressLine(ref.questId, ref.text)
            lines[#lines + 1] = { questId = ref.questId, name = questTitle(ref.questId), text = text, finished = done, role = "objective" }
        end
    end
    for _, qid in ipairs(D.objectStarts[id] or {}) do
        if D.IsAvailable(qid) then
            lines[#lines + 1] = { questId = qid, name = questTitle(qid), text = "Available", finished = false, role = "start" }
        end
    end
    for _, qid in ipairs(D.objectEnds[id] or {}) do
        if inLog(qid) then
            local ready = questIsComplete(qid)
            lines[#lines + 1] = { questId = qid, name = questTitle(qid), text = ready and "Ready to turn in" or "Turn in here", finished = ready, role = "end" }
        end
    end
    return lines
end

------------------------------------------------------------------------
-- Lifecycle
------------------------------------------------------------------------
local function trySelect()
    local prev = P.activeName
    if qdb:TryAttach() then
        if prev ~= "questiedb" then P.Use("questiedb") end
        return
    end
    if P.activeName == "none" and own:HasData() then P.Use("own") end
end

QG:On("READY", function()
    store()
    seedCompletedCache()
    trySelect()
end)
QG:On("LOGIN", function()
    seedCompletedCache()
    trySelect()
    -- QuestieDB on Forever is baked and should be queryable at load, but
    -- corrections may finish a moment later — one delayed retry, no spam.
    if C_Timer and C_Timer.After then
        C_Timer.After(2, function()
            if not qdb:IsReady() then trySelect()
            elseif not D.indexed and not D.deferred then D.Rebuild() end
        end)
    end
end)

QG:RegisterEvent("ADDON_LOADED", function(name)
    if name == "QuestieDB" then trySelect() end
end)

-- Coalesce pin-rebuild requests. QUEST_LOG_UPDATE can fire many times
-- a second; firing DATA_PINS_DIRTY on each one used to walk every pin
-- and dump diagnostics.
local dirtyPending, requirementsDirty, bagDirty, pinsDirty = false, false, false, false
local lastPinFlush

local function hiddenInventoryChanged()
    local counts, changed = {}, false
    for _, items in pairs(hiddenBagObjectives) do
        for itemId, owned in pairs(items) do
            if counts[itemId] == nil then
                local count = itemCount(itemId)
                counts[itemId] = count ~= nil and count > 0
            end
            if counts[itemId] ~= owned then
                changed = true
                items[itemId] = counts[itemId]
            end
        end
    end
    return changed
end
local function queuePinsDirty(inventoryOnly)
    if not inventoryOnly then pinsDirty = true end
    if dirtyPending then return end
    dirtyPending = true
    local function fire()
        dirtyPending = false
        if D.IsReady and D.IsReady() then
            if QG._perf then QG._perf.dirty = (QG._perf.dirty or 0) + 1 end
            local inventoryChanged = bagDirty and hiddenInventoryChanged()
            local changedPins, changedEligibility = pinsDirty, requirementsDirty
            bagDirty, pinsDirty, requirementsDirty = false, false, false
            if inventoryChanged or changedPins or changedEligibility then
                lastPinFlush = GetTime and GetTime() or nil
            end
            if changedEligibility or inventoryChanged then
                local reason = changedEligibility and "eligibility" or "inventory"
                D.buildGen = (D.buildGen or 0) + 1
                QG:Fire("DATA_READY", true, reason)
            elseif changedPins then
                QG:Fire("DATA_PINS_DIRTY")
            end
        end
    end
    local now = GetTime and GetTime()
    -- Keep expensive listeners out of the first NPC interaction frames.
    -- The leading window batches confirmation, inventory and log changes.
    local delay = math.max(0.12, now and lastPinFlush and (0.40 - (now - lastPinFlush)) or 0)
    if QG.SafeAfter then
        QG.SafeAfter(delay, fire)
    elseif C_Timer and C_Timer.After then
        C_Timer.After(delay, fire)
    else
        fire()
    end
end

-- Recorder events
-- QUEST_ACCEPTED and QUEST_TURNED_IN still do their bookkeeping, then
-- share the same pin refresh queue as the related quest log events.
QG:RegisterEvent("QUEST_ACCEPTED", function(a, b)
    local qid = b or a
    if type(qid) ~= "number" then qid = a end
    if type(qid) == "number" and qid > 0 and qid < 1000000 then
        noteAccepted(qid)
        P.RecordQuestGiver(qid)
        local title = (QG.QuestTitle and QG.QuestTitle(qid))
            or (C_QuestLog and C_QuestLog.GetTitleForQuestID and okp(C_QuestLog.GetTitleForQuestID, qid))
        local level = C_QuestLog and C_QuestLog.GetQuestDifficultyLevel and okp(C_QuestLog.GetQuestDifficultyLevel, qid)
        P.RecordQuestMeta(qid, title, level, nil)
    elseif type(b) == "number" then
        noteAccepted(b)
        P.RecordQuestGiver(b)
    end
    queuePinsDirty()
end)
QG:RegisterEvent("QUEST_TURNED_IN", function(qid)
    if type(qid) == "number" then
        hiddenBagObjectives[qid] = nil
        noteTurnedIn(qid)
        P.RecordQuestFinisher(qid)
    end
    queuePinsDirty()
end)
QG:RegisterEvent("QUEST_COMPLETE", function()
    local qid = GetQuestID and GetQuestID()
    if qid and qid > 0 then
        -- Dialog is up; the quest is not turned in yet. Do not cache complete.
        P.RecordQuestFinisher(qid)
    end
end)

-- Learning a tier or gaining reputation can change quest eligibility.
for _, event in ipairs({"SPELLS_CHANGED", "SKILL_LINES_CHANGED", "UPDATE_FACTION"}) do
    QG:RegisterEvent(event, function() requirementsDirty = true; queuePinsDirty() end)
end
QG:RegisterEvent("BAG_UPDATE_DELAYED", function()
    if not next(hiddenBagObjectives) then return end
    bagDirty = true
    queuePinsDirty(true)
end)

QG:RegisterEvent("QUEST_REMOVED", function(qid)
    if type(qid) == "number" then
        justAccepted[qid] = nil
        hiddenBagObjectives[qid] = nil
    end
    queuePinsDirty()
end)
QG:RegisterEvent("QUEST_LOG_UPDATE", function()
    reconcileCache()
    queuePinsDirty()
end)
QG:RegisterEvent("QUEST_WATCH_LIST_CHANGED", function()
    -- A watch-only change can change the active quest even without the filter.
    queuePinsDirty()
end)
QG:RegisterEvent("PLAYER_LEVEL_UP", function()
    queuePinsDirty()
end)
QG:RegisterEvent("ZONE_CHANGED_NEW_AREA", function()
    queuePinsDirty()
end)

-- When a targeted mob is needed for a log quest, remember where you met it.
QG:RegisterEvent("PLAYER_TARGET_CHANGED", function()
    if not QG:Get("recordOwnData") then return end
    if not UnitExists or not QG.SV(UnitExists("target")) then return end
    if UnitIsPlayer and QG.SV(UnitIsPlayer("target")) then return end
    local guid = (QG.SafeUnitGUID and QG.SafeUnitGUID("target")) or nil
    guid = QG.Plain and QG.Plain(guid) or guid
    local id = npcIdFromGuid(guid or "")
    if not id then return end
    local name = (QG.SafeUnitName and QG.SafeUnitName("target")) or nil
    name = QG.Plain and QG.Plain(name) or name
    -- only record if a log quest needs this npc (from whatever provider is active, or name match)
    local needed = D.npcObjectives[id]
    if needed then
        for _, ref in ipairs(needed) do
            if inLog(ref.questId) then P.RecordObjective(ref.questId, "npc", id, name) end
        end
        return
    end
    -- without a provider, match the target name against objective text
    if name then
        local needle = (QG.SafeLower and QG.SafeLower(name)) or ""
        if needle == "" then return end
        for _, qid in ipairs(logQuestIds()) do
            local objs = C_QuestLog and C_QuestLog.GetQuestObjectives and okp(C_QuestLog.GetQuestObjectives, qid)
            for _, o in ipairs(objs or {}) do
                local t = (QG.Plain and QG.Plain(o.text)) or ""
                local tl = (QG.SafeLower and QG.SafeLower(t)) or ""
                if tl ~= "" and needle ~= "" and tl:find(needle, 1, true) then
                    P.RecordObjective(qid, "npc", id, name)
                end
            end
        end
    end
end)

QG:On("SETTING_CHANGED", function(key)
    if key == "useOwnDataOnly" or key == "*" then
        P.AutoSelect()
    end
end)
