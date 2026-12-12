-- Questing Gate - Where to quest next + level-up time (2.0.0-beta.34).
--
-- Next area: from your level, faction, the quests you have done and the
-- quest database, ranks the questing zones that have the most quests you
-- can pick up right now, with a rough XP total. Only quest names are ever
-- shown (no objectives or story beyond the title).
--
-- Level-up time: watches your XP bar over this play session (a rolling
-- hour of active play; long idle gaps are not counted) and says roughly
-- how long until the next level, plus how many of the quests in your log
-- it would take.
--
-- Performance: events only flip flags or append one number. The zone scan
-- runs on demand (Quest Log open, or the optional tracker line), at most
-- every 10 seconds, and only when something changed. Nothing ticks while
-- hidden. Every game value goes through issecretvalue-safe helpers.
-- Copyright (c) 2026 Lost in the Astral LLC. All rights reserved. See LICENSE.txt.
local _, QG = ...

local PL = {}
QG.Planner = PL

PL.WINDOW = 3600       -- rolling window of active play, seconds
PL.IDLE_CAP = 300      -- a gap longer than this counts as 5 minutes at most
PL.MIN_ACTIVE = 180    -- need 3 minutes of play ...
PL.MIN_EVENTS = 2      -- ... and two XP gains before showing a time
PL.MAX_EVENTS = 400
PL.HUB_MIN_GAP = 10    -- seconds between zone scans
PL.HUB_MAX = 3

local function plainNum(v)
    if v == nil or (QG.IsSecret and QG.IsSecret(v)) then return nil end
    return tonumber(v)
end
local function plainStr(v)
    if v == nil or (QG.IsSecret and QG.IsSecret(v)) then return nil end
    if QG.Plain then v = QG.Plain(v) end
    return type(v) == "string" and v or nil
end
local function now() return (time and time()) or 0 end
local function playerLevel() return plainNum(UnitLevel and QG.SV(UnitLevel("player"))) or 1 end
local function maxLevel()
    local m = GetMaxPlayerLevel and plainNum(select(2, pcall(GetMaxPlayerLevel)))
    return m or plainNum(rawget(_G, "MAX_PLAYER_LEVEL")) or 60
end
local function commas(n)
    if QG.QuestXP and QG.QuestXP.Commas then return QG.QuestXP.Commas(n) end
    return tostring(math.floor(n + 0.5))
end

------------------------------------------------------------------------
-- Rough quest XP (for quests you have not opened yet)
------------------------------------------------------------------------
-- A smooth curve fitted to typical Classic quest rewards (lvl 10 ~600,
-- 20 ~1,400, 30 ~2,400, 40 ~3,700, 60 ~7,000), cut the way the game
-- cuts it once a quest is 6+ levels below you. Always shown as "about".
local LOW_CUT = { [6] = 0.8, [7] = 0.6, [8] = 0.4, [9] = 0.2 }
function PL.EstimateQuestXP(questLevel, plvl)
    questLevel = plainNum(questLevel); plvl = plainNum(plvl) or playerLevel()
    if not questLevel or questLevel <= 0 then questLevel = plvl end
    local base = 45 * questLevel + 1.2 * questLevel * questLevel
    local diff = plvl - questLevel
    local mult = 1
    if diff >= 10 then mult = 0.1 elseif LOW_CUT[diff] then mult = LOW_CUT[diff] end
    return math.floor(base * mult / 5 + 0.5) * 5
end

------------------------------------------------------------------------
-- XP per hour (session, rolling)
------------------------------------------------------------------------
local queueRecommendations
local S = { events = {}, start = nil, lastXP = nil, lastMax = nil, lastLvl = nil }
PL._state = S

-- Active seconds from `from` through each event to `to`, every gap capped.
local function activeSpan(events, from, to)
    local t, prev = 0, from
    for _, e in ipairs(events) do
        if e.t > prev then t = t + math.min(e.t - prev, PL.IDLE_CAP) end
        prev = math.max(prev, e.t)
    end
    if to and to > prev then t = t + math.min(to - prev, PL.IDLE_CAP) end
    return t
end
PL.ActiveSpan = activeSpan

-- Pure: XP per hour from a list of { t = epoch, xp = gained }, oldest
-- first. Walks back from now, adding each gain and the (capped) time it
-- took, until a full window of active play is covered. Returns xp/hour,
-- or nil when there is not enough play yet.
function PL.ComputeRate(events, startT, t)
    if type(events) ~= "table" or not startT then return nil end
    local n = #events
    if n == 0 then return nil end
    t = t or now()
    local cap = PL.IDLE_CAP
    local acc = math.min(math.max(0, t - events[n].t), cap)
    local xp, kept = 0, 0
    for k = n, 1, -1 do
        if acc >= PL.WINDOW then break end
        xp = xp + (events[k].xp or 0); kept = kept + 1
        local prevT = (k > 1) and events[k - 1].t or startT
        acc = acc + math.min(math.max(0, events[k].t - prevT), cap)
    end
    if kept < PL.MIN_EVENTS or xp <= 0 or acc < PL.MIN_ACTIVE then return nil end
    return xp * 3600 / acc
end

local function readXP()
    local cur = plainNum(UnitXP and QG.SV(UnitXP("player")))
    local mx = plainNum(UnitXPMax and QG.SV(UnitXPMax("player")))
    return cur, mx, playerLevel()
end

function PL.ResetSession()
    S.events, S.start = {}, now()
    S.lastXP, S.lastMax, S.lastLvl = readXP()
end

-- Called on PLAYER_XP_UPDATE: one subtraction and an append.
function PL.OnXP()
    local cur, mx, lvl = readXP()
    if not cur or not mx then return end
    if not S.start then S.start = now() end
    local gained = 0
    if S.lastXP and S.lastLvl then
        if lvl > S.lastLvl then
            gained = math.max(0, (S.lastMax or 0) - S.lastXP) + cur
        elseif lvl == S.lastLvl and cur > S.lastXP then
            gained = cur - S.lastXP
        end
    end
    S.lastXP, S.lastMax, S.lastLvl = cur, mx, lvl
    if gained > 0 then
        if queueRecommendations then queueRecommendations() end
        local ev = S.events
        ev[#ev + 1] = { t = now(), xp = gained }
        if #ev > PL.MAX_EVENTS then table.remove(ev, 1) end
        -- the Quest Log redraws its "time to level" at most every 5s, and
        -- only while it is open (RefreshQuestLogList returns when hidden)
        if not PL._logPending and QG:Get("levelEstimate") and QG.SafeAfter then
            local win = rawget(_G, "QuestingGateQuestLog")
            if win and win.IsShown and win:IsShown() then
                PL._logPending = true
                QG.SafeAfter(5, function()
                    PL._logPending = nil
                    if QG.RefreshQuestLogList then QG.RefreshQuestLogList() end
                end)
            end
        end
    end
end

function PL.Rate() return PL.ComputeRate(S.events, S.start, now()) end

-- "1h 20m", "45m", "under a minute"
function PL.FormatDuration(sec)
    sec = plainNum(sec)
    if not sec or sec < 0 then return nil end
    if sec < 60 then return "under a minute" end
    local m = math.floor(sec / 60 + 0.5)
    local h = math.floor(m / 60); m = m - h * 60
    if h >= 100 then return "over 100h" end
    if h > 0 then return (m > 0) and (h .. "h " .. m .. "m") or (h .. "h") end
    return m .. "m"
end

-- "About 1h 20m to level 19", or nil (max level / no data yet / off).
function PL.TimeToLevelText()
    if not QG:Get("levelEstimate") then return nil end
    local lvl = playerLevel()
    if lvl >= maxLevel() then return nil end
    local cur, mx = readXP()
    if not cur or not mx or mx <= 0 then return nil end
    local rate = PL.Rate()
    if not rate or rate <= 0 then return nil end
    local sec = (mx - cur) / rate * 3600
    return "About " .. PL.FormatDuration(sec) .. " to level " .. (lvl + 1), rate
end

------------------------------------------------------------------------
-- Quests to level, from the quests in your log
------------------------------------------------------------------------
local function logQuestXP()
    local out, guessed = {}, false
    local lvl = playerLevel()
    for _, qid in ipairs((QG.QuestLogIds and QG.QuestLogIds()) or {}) do
        qid = plainNum(qid)
        if qid then
            local xp = QG.QuestXP and QG.QuestXP.Get(qid)
            if xp == nil then
                local qlvl
                local i = QG.QuestLogIndex and QG.QuestLogIndex(qid)
                local info = i and QG.QuestLogInfo and QG.QuestLogInfo(i)
                qlvl = info and plainNum(info.level)
                xp = PL.EstimateQuestXP(qlvl, lvl); guessed = true
            end
            if xp and xp > 0 then out[#out + 1] = xp end
        end
    end
    return out, guessed
end

-- Pure: how many of `xps` (largest first) cover `need`.
-- Returns n (or nil when they do not), total.
function PL.QuestsToCover(xps, need)
    local t = {}
    for i, v in ipairs(xps or {}) do t[i] = v end
    table.sort(t, function(a, b) return a > b end)
    local sum, total = 0, 0
    for _, v in ipairs(t) do total = total + v end
    if need <= 0 then return 0, total end
    for i, v in ipairs(t) do
        sum = sum + v
        if sum >= need then return i, total end
    end
    return nil, total
end

-- One plain line, or nil.
function PL.QuestsToLevelText()
    if not QG:Get("levelEstimate") then return nil end
    local lvl = playerLevel()
    if lvl >= maxLevel() then return nil end
    local cur, mx = readXP()
    if not cur or not mx or mx <= 0 then return nil end
    local xps, guessed = logQuestXP()
    if #xps == 0 then return nil end
    local need = mx - cur
    local n, total = PL.QuestsToCover(xps, need)
    local about = guessed and "about " or ""
    if n then
        if n == 1 then return "One quest turn-in from your log reaches level " .. (lvl + 1) end
        return "Turn in " .. about .. n .. " of your quests to reach level " .. (lvl + 1)
    end
    return "Your quests give " .. about .. commas(total) .. " of the " .. commas(need) .. " XP to level " .. (lvl + 1)
end

-- Lines for tooltips / the Quest Log, each { text, r, g, b }.
PL.GOLD = { 1.00, 0.82, 0.00 }
PL.WHITE = { 1, 1, 1 }
function PL.LevelLines()
    local out = {}
    local t = PL.TimeToLevelText()
    if t then out[#out + 1] = { t, PL.GOLD[1], PL.GOLD[2], PL.GOLD[3] } end
    local q = PL.QuestsToLevelText()
    if q then out[#out + 1] = { q, 1, 1, 1 } end
    return out
end

------------------------------------------------------------------------
-- Next questing areas
------------------------------------------------------------------------
local hubCache, hubDirty, hubAt = nil, true, -1e9
function PL.MarkDirty()
    hubDirty = true
    if queueRecommendations then queueRecommendations() end
end

local function mapName(m)
    local info = C_Map and C_Map.GetMapInfo and select(2, pcall(C_Map.GetMapInfo, m))
    return type(info) == "table" and plainStr(info.name) or nil
end

local function currentMap()
    if C_Map and C_Map.GetBestMapForUnit then
        local ok, m = QG.SV(pcall(C_Map.GetBestMapForUnit, "player"))
        m = ok and plainNum(m)
        -- climb to the zone (a cave or town sub-map counts as its zone)
        local guard = 0
        while m and guard < 6 and not (QG.ZoneLevels and QG.ZoneLevels.ForMap(m)) do
            local info = C_Map.GetMapInfo and select(2, pcall(C_Map.GetMapInfo, m))
            m = type(info) == "table" and plainNum(info.parentMapID) or nil
            guard = guard + 1
        end
        return m
    end
end
PL.CurrentZone = currentMap

-- Suitable = you can pick it up now (level, faction, race/class, done
-- quests, prerequisites), not low-level (grey), and not above you + 2.
local function suitable(q, lvl)
    local D = QG.Data
    if not (D and D.IsAvailable) then return false end
    local ok, avail, trivial = pcall(D.IsAvailable, q)
    if not ok or not avail or trivial then return false end
    local ql = plainNum(q.level) or plainNum(q.requiredLevel) or lvl
    if ql > lvl + 2 then return false end
    return true
end

-- Builds the ranked list. Pure over QG.Data / ZoneLevels; cached.
function PL.ComputeHubs()
    local D = QG.Data
    local lvl = playerLevel()
    local out = {}
    if not (D and D.byMapAvailable and D.GetQuest) then return out end
    local here = currentMap()
    local checked = {}
    for m, entries in pairs(D.byMapAvailable) do
        local range = QG.ZoneLevels and QG.ZoneLevels.ForMap(m)
        -- zones in reach: not entirely below you, not starting far above you
        if range and range[2] >= lvl - 1 and range[1] <= lvl + 3 then
            local seen, ids, xp = {}, {}, 0
            for _, e in ipairs(entries) do
                local id = e.questId
                if id and not seen[id] then
                    seen[id] = true
                    local okq = checked[id]
                    if okq == nil then
                        local q = D.GetQuest(id)
                        okq = q and suitable(q, lvl) and q or false
                        checked[id] = okq
                    end
                    if okq then
                        ids[#ids + 1] = id
                        xp = xp + PL.EstimateQuestXP(okq.level, lvl)
                    end
                end
            end
            if #ids > 0 then
                out[#out + 1] = {
                    mapID = m, name = mapName(m) or ("Zone " .. m), range = range,
                    count = #ids, xp = xp, quests = ids, here = (m == here),
                }
            end
        end
    end
    table.sort(out, function(a, b)
        if a.xp ~= b.xp then return a.xp > b.xp end
        return a.mapID < b.mapID
    end)
    for i = #out, PL.HUB_MAX + 1, -1 do out[i] = nil end
    return out
end

-- Cached; recomputes at most every HUB_MIN_GAP seconds and only if dirty.
function PL.Hubs(force, requested)
    if not requested and not QG:Get("nextHub") and not QG:Get("trackerNextHub") then return {} end
    local t = (GetTime and GetTime()) or 0
    if hubCache and not force and (not hubDirty or t - hubAt < PL.HUB_MIN_GAP) then return hubCache end
    local D = QG.Data
    if not (D and D.indexed) then return hubCache or {} end
    hubCache, hubDirty, hubAt = PL.ComputeHubs(), false, t
    PL.scans = (PL.scans or 0) + 1
    if QG._perf then QG._perf.hubScan = (QG._perf.hubScan or 0) + 1 end
    return hubCache
end

-- "Redridge Mountains (15-25): 9 quests, about 12,400 XP"
function PL.HubLine(h)
    if not h then return nil end
    local r = (h.range and QG.ZoneLevels.Text(h.range)) and (" (" .. QG.ZoneLevels.Text(h.range) .. ")") or ""
    local qs = h.count == 1 and "1 quest" or (h.count .. " quests")
    return h.name .. r, qs .. ", about " .. commas(h.xp) .. " XP" .. (h.here and "  (you are here)" or "")
end

-- Quest names only, for a tooltip.
function PL.HubQuestNames(h, max)
    local names = {}
    max = max or 10
    for i, id in ipairs(h and h.quests or {}) do
        if i > max then break end
        local q = QG.Data and QG.Data.GetQuest and QG.Data.GetQuest(id)
        local n = q and plainStr(q.name) or (QG.QuestTitle and QG.QuestTitle(id))
        if n then names[#names + 1] = n end
    end
    return names
end

-- Open our Quest Log on that zone's map (available quest marks show there).
function PL.ShowOnMap(h)
    if not (h and h.mapID and QG.OpenQuestLogMap) then return false end
    return QG:OpenQuestLogMap(h.mapID)
end

local approvedHubArt = { [1432] = "loch_modan", [1439] = "darkshore" }
local hubArt = {
    [1411] = "durotar", [1413] = "barrens", [1429] = "elwynn",
    [1417] = "arathi", [1418] = "badlands", [1419] = "blasted_lands",
    [1420] = "tirisfal", [1422] = "western_plaguelands", [1423] = "eastern_plaguelands",
    [1424] = "hillsbrad", [1425] = "hinterlands", [1428] = "burning_steppes",
    [1431] = "duskwood", [1433] = "redridge", [1434] = "stranglethorn",
    [1435] = "swamp_of_sorrows", [1436] = "westfall", [1437] = "wetlands",
    [1440] = "ashenvale", [1441] = "thousand_needles", [1442] = "stonetalon",
    [1443] = "desolace", [1444] = "feralas", [1445] = "dustwallow",
    [1446] = "tanaris", [1447] = "azshara", [1448] = "felwood",
    [1449] = "ungoro", [1451] = "silithus", [1452] = "winterspring",
}
function PL.HubArtwork(mapID)
    local approved = approvedHubArt[mapID]
    if approved then return "guides\\approved_" .. approved, true end
    local art = hubArt[mapID]
    if art then return "guides\\zone_" .. art, false end
end

------------------------------------------------------------------------
-- Explicit recommendations window, sharing the existing hub calculation.
------------------------------------------------------------------------
local recommendationWindow, pendingRefresh

local function section(parent, texture)
    local panel = CreateFrame("Frame", nil, parent)
    local fill = QG.SafeCreateTexture(panel, nil, "BACKGROUND")
    fill:SetPoint("TOPLEFT", 5, -5)
    fill:SetPoint("BOTTOMRIGHT", -5, 5)
    fill:SetTexture(QG.MEDIA .. texture)
    QG:NineSlice(panel, "atlas_hub_brass", 18, 23, "BORDER", 1)
    return panel
end

local function label(parent, font, color)
    local fs = QG:Label(parent, "", font or "QGLogObjective", unpack(color or {1, 1, 1}))
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(true)
    return fs
end

local function height(fs, value, minimum)
    QG.SafeSetText(fs, value)
    return math.ceil(math.max(minimum, fs:GetStringHeight() or minimum))
end

-- A time box, not a prediction of when a quest will complete.
function PL.SessionStops(route, minutes)
    local stops, spent = {}, 0
    local budget = minutes * 60
    for _, stop in ipairs(route and route.stops or {}) do
        local allowance = stop.kind == "turnin" and 60 or 300
        spent = spent + stop.legTime + allowance
        if spent > budget then break end
        stops[#stops + 1] = { stop = stop, time = spent, allowance = allowance }
    end
    return stops
end

local function fitScroll(f, y)
    f.content:SetHeight(y)
    if f.scroll.UpdateScrollChildRect then f.scroll:UpdateScrollChildRect() end
    f.scroll:SetVerticalScroll(math.max(0, math.min(f.scroll:GetVerticalScroll() or 0,
        math.max(0, y - f.scroll:GetHeight()))))
end

local function refreshSession(f, w)
    local panel = f.session
    panel:SetWidth(w)
    panel.heading:SetWidth(w - 124)
    panel.notes:SetWidth(w - 32)
    QG.SafeSetText(panel.heading, f.sessionMinutes .. "-minute plan")
    local route = f.sessionRoute
    local stops = PL.SessionStops(route, f.sessionMinutes)
    local status
    if f.sessionWaitingForIndex then
        status = "Quest information is still loading."
    elseif not route then
        status = "Your position or quest data is unavailable. Try Refresh once both are ready."
    elseif #route.stops == 0 then
        status = "No nearby stops with known locations were found for quests in your log."
    elseif #stops == 0 then
        status = "The first stop needs more time than this plan allows. Try a longer session."
    else
        local last = stops[#stops]
        local remaining = #route.stops + (route.more or 0) - #stops
        status = string.format("%d %s · plan uses %s", #stops,
            #stops == 1 and "stop" or "stops", QG.Route.FormatETA(last.time))
        if remaining > 0 then status = status .. " · more stops available outside this plan" end
    end
    local noteH = height(panel.notes, status
        .. "\nUses straight-line travel estimates and sets aside 1 minute per turn-in or 5 minutes per objective. Quest completion time can vary.", 32)
    local y = 79 + noteH
    for i, row in ipairs(panel.rows) do
        local item = stops[i]
        row.stop = item and item.stop
        row:SetShown(item ~= nil)
        if item then
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, -y)
            row:SetWidth(w - 24)
            local textW = w - 154
            row.title:SetWidth(textW)
            row.detail:SetWidth(textW)
            local stop = item.stop
            local titleH = height(row.title, i .. ". " .. QG.Route.StopText(stop), 19)
            local detailH = height(row.detail, QG.Route.FormatETA(item.time) .. " into this plan"
                .. (stop.who and (" · " .. stop.who) or ""), 16)
            row.map:SetShown(stop.mapID ~= nil)
            local rowH = math.max(55, titleH + detailH + 24)
            row:SetHeight(rowH)
            y = y + rowH + 8
        end
    end
    panel:SetHeight(y + 10)
    fitScroll(f, y + 12)
end

local function rebuildSession(f)
    local route, data = QG.Route, QG.Data
    f.sessionWaitingForIndex = data and not data.indexed
    f.sessionRoute = data and data.indexed and route and route.Build(nil, true) or nil
end

function PL.RefreshRecommendations()
    local f = recommendationWindow
    if not (f and f:IsShown()) then return end
    local w = f:GetWidth() - 64
    f.content:SetWidth(w)
    f.intro:SetShown(not f.sessionOpen)
    if f.session then f.session:SetShown(f.sessionOpen == true) end
    if f.sessionOpen then
        if f.sessionWaitingForIndex and QG.Data and QG.Data.indexed then rebuildSession(f) end
        for _, row in ipairs(f.rows) do row:Hide() end
        refreshSession(f, w)
        return
    end
    local ready = QG.Data and QG.Data.indexed
    local hubs = ready and PL.Hubs(false, true) or {}
    f.intro:SetWidth(w)
    local introWidth = w - 104
    f.summary:SetWidth(introWidth)
    f.progress:SetWidth(introWidth)
    local summaryH = height(f.summary, not ready and "Quest information is not ready. Recommendations appear when the database finishes loading."
        or (#hubs==0 and "No suitable areas found in the available quest information for your character. This does not mean there are no quests in the game."
        or "Areas with quests you can pick up now, ranked by estimated quest XP. Travel time is not included."), 16)
    local lines = {}
    for _, line in ipairs(PL.LevelLines()) do lines[#lines + 1] = line[1] end
    local progressH = height(f.progress, #lines > 0 and table.concat(lines, "\n")
        or "Experience estimates depend on your recent play and available quest information.", 16)
    local introH = math.max(78, 42 + summaryH + progressH)
    f.intro:SetHeight(introH)
    local y = introH + 12
    local artW = math.min(215, math.floor(w * 0.35))
    local artH = math.floor(artW * 0.56)
    for i, row in ipairs(f.rows) do
        local h = hubs[i]
        row.hub = h
        if h then
            row:SetWidth(w)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -y)
            row.image:SetSize(artW, artH)
            local art, square = PL.HubArtwork(h.mapID)
            row.scene:SetTexture(art and QG.MEDIA .. art or nil)
            row.scene:SetTexCoord(square and 0 or 0.05, square and 1 or 0.95,
                square and 0.22 or 0, square and 0.78 or 1)
            row.scene:SetShown(art ~= nil)
            row.compass:SetShown(not art)
            row.map:SetWidth(artW)
            local textWidth = w - artW - 53
            for _, fs in ipairs({row.title, row.details, row.names}) do fs:SetWidth(textWidth) end
            local title, details = PL.HubLine(h)
            local titleH = height(row.title, i .. ". " .. title, 20)
            local detailsH = height(row.details, details, 16)
            local names, parts = PL.HubQuestNames(h, 10), {}
            for _, name in ipairs(names) do parts[#parts + 1] = "• " .. name end
            if #h.quests > 10 then parts[#parts + 1] = "More quests are included in this area's total." end
            local namesH = height(row.names, #parts > 0 and table.concat(parts, "\n") or "Quest names are not available yet.", 16)
            local rowH = math.max(artH + 77, titleH + detailsH + namesH + 70)
            row:SetHeight(rowH)
            row:Show()
            y = y + rowH + 12
        else
            row:Hide()
        end
    end
    fitScroll(f, y)
end
queueRecommendations=function()
    if pendingRefresh or not (recommendationWindow and recommendationWindow:IsShown()) or not QG.SafeAfter then return end
    pendingRefresh=true
    QG.SafeAfter(PL.HUB_MIN_GAP,function()pendingRefresh=nil;PL.RefreshRecommendations()end)
end
local function fitRecommendations(f)
    local width, height = UIParent:GetWidth(), UIParent:GetHeight()
    local w = math.max(520, math.min(820, width - 40))
    local h = math.max(330, math.min(700, height - 40))
    f:SetSize(w, h)
    f:SetScale(math.min(1, math.max(0.1, (width - 40) / w), math.max(0.1, (height - 40) / h)))
end

local function showPlannerDestination(f, destination)
    if not PL.ShowOnMap(destination) then
        if QG.Print then QG:Print("Couldn't open that area on the quest map.") end
        return
    end
    local map = QG.LogMap
    if map and map.OfferUnavailableReturn then
        f.cancelMapReturn = map:OfferUnavailableReturn(destination.mapID, "Back to Planner", function()
            f.cancelMapReturn = nil
            fitRecommendations(f)
            f:Show()
            PL.RefreshRecommendations()
        end)
    end
    f:Hide()
end

local function buildSession(f)
    local panel = section(f.content, "atlas_engraved_header")
    panel:SetPoint("TOPLEFT", f.content, "TOPLEFT", 0, 0)
    panel.heading = label(panel, "QGLogTitle", PL.GOLD)
    panel.heading:SetPoint("TOPLEFT", 16, -10)
    local last
    for _, minutes in ipairs({15, 30, 60}) do
        local choice = QG:LitaButton(panel, minutes .. " min", 80, 24, function()
            f.sessionMinutes = minutes
            f.scroll:SetVerticalScroll(0)
            PL.RefreshRecommendations()
        end, "black", nil, "QGLogButton")
        if last then choice:SetPoint("LEFT", last, "RIGHT", 6, 0)
        else choice:SetPoint("TOPLEFT", 16, -36) end
        last = choice
    end
    panel.notes = label(panel)
    panel.notes:SetPoint("TOPLEFT", 16, -67)
    panel.rows = {}
    local count = QG.Route and QG.Route.MAX_STOPS or 0
    for i = 1, count do
        local row = section(panel, "atlas_engraved_header")
        row.title = label(row, "QGLogSection", PL.GOLD)
        row.title:SetPoint("TOPLEFT", 12, -10)
        row.detail = label(row)
        row.detail:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -3)
        row.map = QG:LitaButton(row, "Show on map", 108, 24, function()
            showPlannerDestination(f, row.stop)
        end, "black", nil, "QGLogButton")
        row.map:SetPoint("RIGHT", -14, 0)
        panel.rows[i] = row
    end
    panel:Hide()
    return panel
end

function PL.ShowRecommendations()
    if not recommendationWindow then
        local f=CreateFrame("Frame","QuestingGateNextAreas",UIParent)
        f:SetFrameStrata("DIALOG");f:SetClampedToScreen(true);f:EnableMouse(true);f:SetPoint("CENTER",UIParent,"CENTER")
        local deco = QG:Decorate(f, {
            scale = 0.3, title = "Where to quest next", crest = false, titleFont = "QGLogPlaque", titleColor = PL.GOLD,
        })
        deco.plaque:SetWidth(320)
        deco.title:SetWidth(274)
        local fill=QG.SafeCreateTexture(f,nil,"BACKGROUND");fill:SetColorTexture(.02,.01,.01,.98);fill:SetPoint("TOPLEFT",6,-6);fill:SetPoint("BOTTOMRIGHT",-6,6)
        f.close=QG:LitaClose(f,20,function()f:Hide()end);f.close:SetPoint("TOPRIGHT",-10,-10)
        f.refresh = QG:LitaButton(f, "Refresh", 100, 24, function()
            if f.sessionOpen then rebuildSession(f) else PL.MarkDirty() end
            PL.RefreshRecommendations()
        end)
        f.refresh:SetPoint("BOTTOMLEFT", 20, 16)
        f.sessionMinutes = 30
        f.mode = QG:LitaButton(f, "Plan a short session", 182, 24, function()
            f.sessionOpen = not f.sessionOpen
            if f.sessionOpen then
                f.session = f.session or buildSession(f)
                rebuildSession(f)
            end
            QG.SafeSetText(deco.title, f.sessionOpen and "Plan a short session" or "Where to quest next")
            f.mode:SetText(f.sessionOpen and "Where to quest next" or "Plan a short session")
            f.scroll:SetVerticalScroll(0)
            PL.RefreshRecommendations()
        end, "purple")
        f.mode:SetPoint("BOTTOMRIGHT", -20, 16)
        f.scroll=CreateFrame("ScrollFrame","QuestingGateNextAreasScroll",f,"UIPanelScrollFrameTemplate")
        f.scroll:SetPoint("TOPLEFT",22,-55);f.scroll:SetPoint("BOTTOMRIGHT",-42,54)
        f.content=CreateFrame("Frame",nil,f.scroll);f.content:SetSize(520,1);f.scroll:SetScrollChild(f.content)
        if QG.LitaScrollBar then QG:LitaScrollBar(f.scroll)end
        f.intro = section(f.content, "atlas_engraved_header")
        f.intro:SetPoint("TOPLEFT")
        local compass = QG.SafeCreateTexture(f.intro, nil, "ARTWORK")
        compass:SetTexture(QG.MEDIA .. "atlas_compass")
        compass:SetSize(55, 55); compass:SetPoint("LEFT", 16, 0)
        f.summary = label(f.intro, "QGLogObjective")
        f.summary:SetPoint("TOPLEFT", 88, -16)
        f.progress = label(f.intro, "QGLogObjective", PL.GOLD)
        f.progress:SetPoint("TOPLEFT", f.summary, "BOTTOMLEFT", 0, -8)
        f.rows = {}
        for i = 1, PL.HUB_MAX do
            local row = section(f.content, "atlas_engraved_header")
            row.image = CreateFrame("Frame", nil, row)
            row.image:SetPoint("TOPLEFT", 14, -16)
            local backing = QG.SafeCreateTexture(row.image, nil, "BACKGROUND")
            backing:SetAllPoints()
            backing:SetTexture(QG.MEDIA .. "approved_atlas_left")
            row.scene = QG.SafeCreateTexture(row.image, nil, "ARTWORK")
            row.scene:SetAllPoints()
            row.compass = QG.SafeCreateTexture(row.image, nil, "OVERLAY")
            row.compass:SetSize(46, 46); row.compass:SetPoint("CENTER")
            row.compass:SetTexture(QG.MEDIA .. "atlas_compass")
            QG:NineSlice(row.image, "atlas_hub_brass", 18, 12, "BORDER", 1)
            row.title = label(row, "QGLogTitle", PL.GOLD)
            row.title:SetPoint("TOPLEFT", row.image, "TOPRIGHT", 17, -1)
            row.details = label(row, "QGLogObjective", PL.GOLD)
            row.details:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -6)
            local caption = label(row, "QGLogObjective", PL.GOLD)
            QG.SafeSetText(caption, "Quests you can pick up")
            caption:SetPoint("TOPLEFT", row.details, "BOTTOMLEFT", 0, -9)
            row.names = label(row)
            row.names:SetPoint("TOPLEFT", caption, "BOTTOMLEFT", 0, -5)
            row.map = QG:LitaButton(row, "Show on map", 170, 28, function()
                if row.hub then showPlannerDestination(f, row.hub) end
            end, "gold", nil, "QGFontQuest")
            row.map:SetPoint("TOPLEFT", row.image, "BOTTOMLEFT", 0, -10)
            f.rows[i] = row
        end
        recommendationWindow=f
        if UISpecialFrames then UISpecialFrames[#UISpecialFrames+1]="QuestingGateNextAreas"end
    end
    local f=recommendationWindow
    if f.cancelMapReturn then
        f.cancelMapReturn()
        f.cancelMapReturn = nil
    end
    fitRecommendations(f)
    f:Show()
    local d=QG.Data;if d and d.deferred and d.Rebuild then d.deferred=false;d.Rebuild()end
    if f.sessionOpen then rebuildSession(f) end
    PL.RefreshRecommendations();return f
end
local function resizeRecommendations()
    if recommendationWindow and recommendationWindow:IsShown() then
        fitRecommendations(recommendationWindow)
        PL.RefreshRecommendations()
    end
end
QG:RegisterEvent("DISPLAY_SIZE_CHANGED", resizeRecommendations)
QG:RegisterEvent("UI_SCALE_CHANGED", resizeRecommendations)
QG:On("TEXT_SCALED",function()PL.RefreshRecommendations()end)
QG:On("DATA_SOURCE",function()PL.MarkDirty();PL.RefreshRecommendations()end)

------------------------------------------------------------------------
-- Events: flags and one append, nothing else
------------------------------------------------------------------------
QG:RegisterEvent("PLAYER_ENTERING_WORLD", function()
    if not S.start then PL.ResetSession() else S.lastXP, S.lastMax, S.lastLvl = readXP() end
    PL.MarkDirty()
end)
QG:RegisterEvent("PLAYER_XP_UPDATE", function() PL.OnXP() end)
QG:RegisterEvent("PLAYER_LEVEL_UP", function() PL.MarkDirty() end)
QG:RegisterEvent("QUEST_TURNED_IN", function() PL.MarkDirty() end)
QG:RegisterEvent("QUEST_ACCEPTED", function() PL.MarkDirty() end)
QG:RegisterEvent("QUEST_REMOVED", function() PL.MarkDirty() end)
QG:On("DATA_READY", function() PL.MarkDirty() end)
QG:On("SETTING_CHANGED", function(key)
    if key == "nextHub" or key == "trackerNextHub" or key == "levelEstimate" or key == "*" then
        PL.MarkDirty()
        if QG.RefreshTracker then QG:RefreshTracker() end
        if QG.RefreshQuestLogList then QG.RefreshQuestLogList() end
    end
end)
