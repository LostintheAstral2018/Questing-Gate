-- Questing Gate - Illustrated guides (hotfix: guide pictures and richer steps).
--
-- The "Guide" window: a picture at the top (the zone, or the step's own
-- picture), the step with a checkbox for each quest objective in the
-- middle, and Back / Skip / Arrow / Guides at the bottom. Steps tick on by
-- themselves as you accept, finish and hand in quests or reach a level.
--
--   * Steps can be for some classes only (cl=); you only see yours.
--   * A step can have several places (wp=). Every place gets a map pin;
--     the arrow points to the nearest one you have not reached yet and
--     moves on to the next nearest once you get there.
--   * Built-in guides cover WoW Forever's playable races. Guides you
--     import (QGG1 or QGG2) can be read here too.
--
-- Safety: every game value we read goes through QG.SV / QG.IsSecret; a
-- hidden value just pauses the bit that needs it. The one timer is a
-- guarded ticker that switches itself off after an error (/qg errors).
-- The window is an ordinary frame: built once, never moved in combat.
-- Copyright (c) 2026 Lost in the Astral LLC. All rights reserved. See LICENSE.txt.
local _, QG = ...

local GV = {}
QG.GuideViewer = GV
local GF = QG.GuideFormat

GV.W = 460
GV.MIN_H = 540
GV.PIC_W, GV.PIC_H = 412, 206
GV.ARRIVE = 25                 -- yards: a place counts as reached
GV.TICK = 1.0                  -- seconds between arrow checks
GV.MAX_OBJ = 6
GV.POS = { "TOPLEFT", "TOPLEFT", 360, -96 }
GV.REF = "QuestingGateGuidePics"

local GOLD = (QG.COLORS and QG.COLORS.goldText) or { 1.00, 0.82, 0.00 }
local WHITE = { 1, 1, 1 }
local SILVER = (QG.COLORS and QG.COLORS.trivial) or { 0.82, 0.90, 1.00 }

local function plain(v)
    if v == nil or (QG.IsSecret and QG.IsSecret(v)) then return nil end
    if QG.Plain then v = QG.Plain(v) end
    return v
end
local function plainNum(v) return tonumber(plain(v)) end
local function plainStr(v) v = plain(v); return type(v) == "string" and v ~= "" and v or nil end
local function sv(...) if QG.SV then return QG.SV(...) end return ... end
local function call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local r = { pcall(fn, ...) }
    if not r[1] then return nil end
    return sv(unpack(r, 2, 6))
end
local function inCombat() return (InCombatLockdown and call(InCombatLockdown)) == true end

------------------------------------------------------------------------
-- Player facts (hidden values -> unknown)
------------------------------------------------------------------------
function GV.PlayerClass()
    local _, token = call(rawget(_G, "UnitClass"), "player")
    token = plainStr(token)
    return token and token:upper() or nil
end
function GV.PlayerRace()
    local _, token, id = call(rawget(_G, "UnitRace"), "player")
    if id == 95 or id == 96 then return "Skyborne" end
    if token == "Undead" then return "Scourge" end
    return plainStr(token)
end
function GV.PlayerSide()
    local f = call(rawget(_G, "UnitFactionGroup"), "player")
    return plainStr(f)
end
function GV.PlayerLevel()
    return plainNum(call(rawget(_G, "UnitLevel"), "player")) or 1
end

------------------------------------------------------------------------
-- Quest state
------------------------------------------------------------------------
local function D() return QG.Data end
function GV.QuestDone(q)
    if not q then return false end
    local fn = (C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted) or rawget(_G, "IsQuestFlaggedCompleted")
    return call(fn, q) == true
end
function GV.InLog(q)
    if not q then return false end
    if QG.QuestIsOnQuest then
        local ok, v = pcall(QG.QuestIsOnQuest, q)
        if ok then return plain(v) and true or false end
    end
    if C_QuestLog and C_QuestLog.IsOnQuest then return call(C_QuestLog.IsOnQuest, q) == true end
    local i = plainNum(call(rawget(_G, "GetQuestLogIndexByID"), q))
    return (i or 0) > 0
end
-- live objectives: { text, done } from the game
function GV.Objectives(q)
    local out = {}
    if not (q and C_QuestLog and C_QuestLog.GetQuestObjectives) then return out end
    local objs = call(C_QuestLog.GetQuestObjectives, q)
    if type(objs) ~= "table" or (QG.IsSecretTable and QG.IsSecretTable(objs)) then return out end
    for i = 1, math.min(#objs, 10) do
        local o = objs[i]
        if type(o) == "table" and not (QG.IsSecretTable and QG.IsSecretTable(o)) then
            local text = plainStr(rawget(o, "text"))
            local fin = plain(rawget(o, "finished"))
            out[i] = { text = text or ("Objective " .. i), done = fin == true }
        else
            out[i] = { text = "Objective " .. i, done = false }
        end
    end
    return out
end
function GV.Ready(q)
    local d = D()
    if d and d.QuestReadyToTurnIn then
        local ok, v = pcall(d.QuestReadyToTurnIn, q)
        if ok then return plain(v) and true or false end
    end
    local objs = GV.Objectives(q)
    if #objs == 0 then return false end
    for _, o in ipairs(objs) do if not o.done then return false end end
    return true
end

function GV.QuestName(q)
    local d = D()
    local ok, qq = pcall(function() return d and d.GetQuest and d.GetQuest(q) end)
    local n = ok and type(qq) == "table" and plainStr(qq.name)
    if not n and QG.QuestTitle then local ok2, t = pcall(QG.QuestTitle, q); n = ok2 and plainStr(t) end
    return n or ("Quest " .. tostring(q))
end
function GV.NpcName(n, nk)
    local d = D()
    local ok, e = pcall(function()
        if not d then return nil end
        if nk == "object" and d.GetObject then return d.GetObject(n) end
        return d.GetNpc and d.GetNpc(n)
    end)
    return ok and type(e) == "table" and plainStr(e.name) or nil
end
GV.MAPNAMES = {
    [1411] = "Durotar", [1413] = "The Barrens", [1417] = "Arathi Highlands", [1418] = "Badlands",
    [1419] = "Blasted Lands", [1420] = "Tirisfal Glades", [1422] = "Western Plaguelands", [1423] = "Eastern Plaguelands",
    [1424] = "Hillsbrad Foothills", [1425] = "The Hinterlands", [1428] = "Burning Steppes", [1429] = "Elwynn Forest",
    [1431] = "Duskwood", [1432] = "Loch Modan", [1433] = "Redridge Mountains", [1434] = "Stranglethorn Vale",
    [1435] = "Swamp of Sorrows", [1436] = "Westfall", [1437] = "Wetlands", [1440] = "Ashenvale",
    [1441] = "Thousand Needles", [1442] = "Stonetalon Mountains", [1443] = "Desolace", [1444] = "Feralas",
    [1445] = "Dustwallow Marsh", [1446] = "Tanaris", [1447] = "Azshara", [1448] = "Felwood",
    [1449] = "Un'Goro Crater", [1451] = "Silithus", [1452] = "Winterspring",
}
function GV.ZoneName(m)
    if not m then return nil end
    if C_Map and C_Map.GetMapInfo then
        local info = call(C_Map.GetMapInfo, m)
        if type(info) == "table" and not (QG.IsSecretTable and QG.IsSecretTable(info)) then
            local n = plainStr(rawget(info, "name"))
            if n then return n end
        end
    end
    return GV.MAPNAMES[m]
end

------------------------------------------------------------------------
-- Guides: built-in (QG.GuideBuiltins, QGG2 text, read on first use) and
-- your own (2.0.7+ "Your guides", when present)
------------------------------------------------------------------------
local cache = {}
GV.parsed = 0
function GV.List()
    local out = {}
    local side = GV.PlayerSide()
    for _, b in ipairs(QG.GuideBuiltins or {}) do
        if b.race ~= "Skyborne" or side == b.side then
            out[#out + 1] = { key = b.key, title = b.title, side = b.side, race = b.race, builtin = b }
        end
    end
    local MG = QG.MyGuides
    if MG and MG.List then
        local ok, list = pcall(MG.List)
        for _, g in ipairs(ok and list or {}) do
            out[#out + 1] = { key = "my" .. tostring(g.id), title = g.title, mine = g }
        end
    end
    return out
end
function GV.Get(key)
    if not key then return nil end
    local built = cache[key]
    if built and (built.race ~= "Skyborne" or GV.PlayerSide() == built.side) then return built end
    for _, e in ipairs(GV.List()) do
        if e.key == key then
            if e.builtin then
                local g, err
                if e.builtin.build then g, err = e.builtin.build() else g, err = GF.Import(e.builtin.text) end
                if not g then
                    if QG.GuardNote then QG.GuardNote("GuideViewer:" .. key, err) end
                    return nil
                end
                GV.parsed = GV.parsed + 1
                g.key, g.title = key, e.builtin.title or g.title
                cache[key] = g
                return g
            elseif e.mine then
                local g = e.mine
                return { key = key, id = g.id, title = g.title, levels = g.levels, steps = g.steps or {}, img = g.img, side = g.side, editHistory = g.editHistory }
            end
        end
    end
    return nil
end
function GV._dropCache() cache = {} end

function GV.DefaultKey()
    local race, side = GV.PlayerRace(), GV.PlayerSide()
    local list = GV.List()
    for _, e in ipairs(list) do if e.builtin and race and e.race == race and (not side or not e.side or e.side == "Any" or e.side == side) then return e.key end end
    for _, e in ipairs(list) do if e.builtin and side and e.side == side then return e.key end end
    for _, e in ipairs(list) do if not side or not e.side or e.side == "Any" or e.side == side then return e.key end end
    return nil
end

local function cdb()
    local c = rawget(_G, "QuestingGateCharDB")
    if type(c) ~= "table" then return nil end
    if type(c.guideBook) ~= "table" then c.guideBook = { pos = {}, arrow = true } end
    if type(c.guideBook.pos) ~= "table" then c.guideBook.pos = {} end
    return c.guideBook
end
GV._cdb = cdb

local function matchesSide(g)
    local side = GV.PlayerSide()
    return not (g and side and g.side and g.side ~= "Any" and g.side ~= side)
end
function GV.Key()
    local c = cdb()
    local k = c and c.key
    local current = k and GV.Get(k)
    if current and matchesSide(current) then
        local freshSelection = not c.selectedGuide and not (c.manual and c.manual[k]) and (tonumber(c.pos[k]) or 1) <= 1
        local differentRace = current.race and current.race ~= GV.PlayerRace()
        if not (freshSelection and differentRace and (k == "qg_human" or k == "qg_orc")) then return k end
    end
    k = GV.DefaultKey()
    if c then c.key = k end
    return k
end
function GV.Guide() return GV.Get(GV.Key()) end

-- the steps you see (your class only), as indexes into the guide
local visible, visibleFor = nil, nil
function GV.Visible(g)
    g = g or GV.Guide()
    if not g then return {} end
    local class = GV.PlayerClass()
    local hardcore, dungeons = QG:Get("guideHardcore"), QG:Get("guideDungeons")
    local function applies(step)
        if step.u and hardcore then return false end
        if step.k == "D" and not dungeons then return false end
        local data = D()
        local eligible = not (step.q and data and data.GuideQuestEligible and data.GuideQuestEligible(step.q) == false)
        if step.checkOffer and GV.PlayerRace() == "Skyborne" and GV.PlayerSide() == g.side then
            eligible = true
        end
        return GF.ForClass(step, class) and eligible
    end
    local remapped = QG.MyGuides and QG.MyGuides.RemapBookProgress and QG.MyGuides.RemapBookProgress(g, applies)
    local tag = tostring(g.key) .. "|" .. tostring(class) .. "|" .. #g.steps .. "|" .. tostring(GV.eligibilityVersion or 0)
        .. "|" .. tostring(hardcore) .. "|" .. tostring(dungeons) .. "|" .. #(g.editHistory or {})
    if not remapped and visibleFor == tag and visible then return visible end
    local old, oldKey = visible, visibleFor and visibleFor:match("^([^|]+)")
    visible = {}
    for i, step in ipairs(g.steps) do
        if applies(step) then visible[#visible + 1] = i end
    end
    local c = cdb()
    if not remapped and old and oldKey == tostring(g.key) and c and c.pos[g.key] then
        local original = old[c.pos[g.key]]
        if original then
            local nextIndex = #visible
            for i, j in ipairs(visible) do if j >= original then nextIndex = i; break end end
            c.pos[g.key] = math.max(1, nextIndex)
        end
    end
    visibleFor = tag
    return visible
end

function GV.Index()
    local c, g = cdb(), GV.Guide()
    if not (c and g) then return nil end
    local vis = GV.Visible(g)
    local i = tonumber(c.pos[g.key]) or 1
    if #vis == 0 then return nil end
    i = math.max(1, math.min(i, #vis))
    return i, #vis, g.steps[vis[i]], g
end

local function onStartMap(guide)
    if not (guide.startMap and C_Map) then return false end
    local map = plainNum(call(C_Map.GetBestMapForUnit, "player"))
    for _ = 1, 10 do
        if not map or map == 0 then break end
        if map == guide.startMap then return true end
        local info = call(C_Map.GetMapInfo, map)
        if type(info) ~= "table" or (QG.IsSecretTable and QG.IsSecretTable(info)) then break end
        map = plainNum(rawget(info, "parentMapID"))
    end
    return false
end

-- Position the existing guide using live quest state and QuestieDB facts.
-- This moves only the cursor: it never marks an unfinished quest complete.
function GV.Adapt(levelHint)
    local c, g, data = cdb(), GV.Guide(), D()
    if not (c and g and data and data.GetQuest and data.IsAvailable) then return false end
    if c.manual and c.manual[g.key] then return false end
    if not ((C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted) or rawget(_G, "IsQuestFlaggedCompleted")) then return false end
    local lvl = plainNum(levelHint) or GV.PlayerLevel()
    if GV.factGuide ~= g or GV.factVersion ~= GV.eligibilityVersion then
        GV.factGuide, GV.factVersion, GV.questFacts = g, GV.eligibilityVersion, {}
    end
    local vis, facts, first, active = GV.Visible(g), GV.questFacts, {}, nil
    local skipped = c.skipped and c.skipped[g.key] or {}
    local currentStep = vis[tonumber(c.pos[g.key]) or 1]
    local current = currentStep and g.steps[currentStep]
    if current and current.checkOffer and not skipped[currentStep] and not GV.Done(current) then
        -- Let the game or the player's Skip finish this uncertain step.
        return false
    end
    local starting = onStartMap(g)
    local lastStep = starting and g.startCount or #g.steps
    if starting then
        for j = currentStep or 1, lastStep do
            local step = g.steps[j]
            if step.k == "A" and step.checkOffer and not skipped[j] and not GV.Done(step) then
                lastStep = j
                break
            end
        end
    end
    local completeAPI = (C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted) or rawget(_G, "IsQuestFlaggedCompleted")
    local completionByQuest, logByQuest = {}, {}
    local function completion(q)
        local done = completionByQuest[q]
        if done == nil then
            done = call(completeAPI, q)
            completionByQuest[q] = done == nil and "unknown" or done
        end
        if done ~= "unknown" then return done end
    end
    local function inLog(q)
        if logByQuest[q] == nil then logByQuest[q] = GV.InLog(q) and true or false end
        return logByQuest[q]
    end
    local function quest(q)
        if facts[q] == nil then facts[q] = call(data.GetQuest, q) or false end
        return facts[q] or nil
    end
    -- Use a single membership snapshot instead of asking the client about
    -- every quest in a level 1-60 book during each NPC transaction.
    local members
    if QG.QuestLogIds then
        local ids = QG.QuestLogIds()
        if ids and #ids > 0 then
            members = {}
            for _, id in ipairs(ids) do members[id] = true end
        end
    end
    local candidates, seen = {}, {}
    local optimize = QG:Get("turnInRoute") and QG.Route and QG.Route.GuideOrder
    GV.routePreview = nil
    -- Keep unfinished quests already in the log, even if now below our level.
    for i, j in ipairs(vis) do
        if j > lastStep then break end
        local step = g.steps[j]
        if step.q then
            if step.k == "A" and not first[step.q] then first[step.q] = i end
            if (not active or (optimize and #candidates < 12)) and (step.k == "T" or step.k == "C") and not skipped[j]
                and (not members or members[step.q]) and not seen[step.q]
                and inLog(step.q) and completion(step.q) == false then
                local ready = GV.Ready(step.q)
                if (step.k == "T" and ready) or (step.k == "C" and not ready) then
                    active = active or i
                    if optimize and #candidates < 12 then
                        seen[step.q] = true
                        -- Do not expand hundreds of database spawns just to score a stop.
                        local points = GF.Points(step)
                        if #points == 0 or (QG:Get("guideHardcore") and step.hx and step.hy) then
                            points = GV.StepPoints(step)
                        end
                        candidates[#candidates+1] = {index=i, points=points}
                    end
                end
            end
        end
    end
    if optimize then
        local order = optimize(candidates)
        if order then
            active = order[1]
            GV.routePreview = {guide=g, visible=vis, order=order}
        end
    end
    local function resolve(q, seen)
        if seen[q] then return nil end
        seen[q] = true
        if completion(q) ~= false then return nil end
        local info = quest(q)
        if not info or not first[q] or skipped[vis[first[q]]] then return nil end
        if data.GuideQuestEligible and data.GuideQuestEligible(info) ~= true then return nil end
        if info.requiredLevel and info.requiredLevel > lvl then return nil end
        if call(data.IsAvailable, info, true) == true then return first[q] end
        local function need(id)
            id = tonumber(id) or 0
            if id <= 0 or completion(id) ~= false or inLog(id) then return nil end
            return resolve(id, seen)
        end
        if type(info.preQuestSingle) == "table" then
            local satisfied = false
            for _, id in ipairs(info.preQuestSingle) do if id > 0 and completion(id) == true then satisfied = true end end
            if not satisfied then
                for _, id in ipairs(info.preQuestSingle) do local i = need(id); if i then return i end end
            end
        end
        for _, id in ipairs(type(info.preQuestGroup) == "table" and info.preQuestGroup or {}) do
            local fulfilled = GV.QuestDone(math.abs(id))
            if not fulfilled and id > 0 then
                local pre = quest(id)
                for _, alt in ipairs(pre and pre.exclusiveTo or {}) do if GV.QuestDone(alt) then fulfilled = true end end
            end
            if not fulfilled then local i = need(math.abs(id)); if i then return i end end
        end
        if info.parentQuest and info.parentQuest > 0 and not inLog(info.parentQuest) then return need(info.parentQuest) end
    end
    local target, dependency = active, false
    if not target then
        -- Five levels below through two above is the normal useful quest band.
        -- Route order is retained within it, including required earlier chains.
        for i, j in ipairs(vis) do
            if j > lastStep then break end
            local step = g.steps[j]
            if step.k == "A" and step.q and not skipped[j] and completion(step.q) == false and not inLog(step.q) then
                local info = quest(step.q)
                local qlevel = info and plainNum(info.level)
                if qlevel and qlevel >= math.max(1, lvl - 5) and qlevel <= lvl + 2 then
                    target = resolve(step.q, {})
                    if target then dependency = target ~= i; break end
                end
            end
        end
    end
    if target and not active and not dependency then
        -- Retain the immediate travel/context before this quest, not the old
        -- starting-zone introduction. Explicitly skipped steps remain skipped.
        local context = target
        for i = target - 1, math.max(1, target - 3), -1 do
            local step = g.steps[vis[i]]
            if step.q or step.k == "L" or skipped[vis[i]] then break end
            if step.k == "N" or step.k == "G" or step.k == "F" or step.k == "B" or step.k == "H" then context = i else break end
        end
        local current = tonumber(c.pos[g.key]) or 1
        if current >= context and current <= target then target = current else target = context end
    end
    if not target or c.pos[g.key] == target then return false end
    c.pos[g.key], GV.reached = target, {}
    GV.Refresh()
    return true
end
function GV.UpdateSuggestions(force)
    local now = plainNum(GetTime and GetTime()) or 0
    if not force and GV.suggestionTime and now - GV.suggestionTime < 5 then return end
    GV.suggestionTime = now
    local data = D()
    GV.suggestions = data and data.PersonalQuestSuggestions and data.PersonalQuestSuggestions(3) or {}
end
function GV.OpenSuggestion(item)
    local data = D()
    local id = item and (item.id or item.questId)
    local quest = id and data and data.GetQuest and data.GetQuest(id)
    if not quest or not data.IsAvailable or data.IsAvailable(quest, true) ~= true then return false end
    if data.GuideQuestEligible and data.GuideQuestEligible(id) ~= true then return false end
    local spot = data.QuestGiverSpot and data.QuestGiverSpot(id)
    if not (spot and spot.mapID and spot.x and spot.y and QG.Way and QG.Way.Set) then return false end
    GV.suggestionWay = QG.Way.Set(spot.mapID, spot.x, spot.y, item.name or quest.name, {silent=true})
    if GV.suggestionWay then GV.Paint() end
    return GV.suggestionWay ~= nil
end
local function hasSuggestionWaypoint()
    local way = QG.Way
    return GV.suggestionWay ~= nil and way and way.Get and way.Get() == GV.suggestionWay
end

local function clearSuggestionWaypoint()
    if hasSuggestionWaypoint() and QG.Way.Clear then QG.Way.Clear() end
    GV.suggestionWay = nil
end

function GV.Resume()
    clearSuggestionWaypoint()
    local c, g = cdb(), GV.Guide()
    if c and g and c.manual then c.manual[g.key] = nil end
    GV.Adapt(); GV.Advance(); GV.Refresh()
end

function GV.SetIndex(i, manual)
    local c, g = cdb(), GV.Guide()
    if not (c and g) then return end
    local n = #GV.Visible(g)
    c.manual = c.manual or {}; c.manual[g.key] = manual ~= false
    c.pos[g.key] = math.max(1, math.min(i, math.max(1, n)))
    GV.reached = {}
    GV.Refresh()
end
function GV.Next()
    local i, n, step, g = GV.Index()
    if not i or i >= n then return end
    local c = cdb()
    c.skipped = c.skipped or {}; c.skipped[g.key] = c.skipped[g.key] or {}
    if step and not GV.Done(step) then c.skipped[g.key][GV.Visible(g)[i]] = true end
    GV.SetIndex(i + 1, false)
end
function GV.Back()
    local i = GV.Index()
    if i and i > 1 then GV.SetIndex(i - 1) end
end

function GV.Select(key)
    local c = cdb()
    if not (c and GV.Get(key)) or not matchesSide(GV.Get(key)) then return false end
    c.key, c.selectedGuide = key, true
    visible, visibleFor = nil, nil
    GV.reached = {}
    GV.Adapt()
    GV.Refresh()
    return true
end
function GV.CycleGuide()
    local list, cur = GV.List(), GV.Key()
    if #list == 0 then return end
    local at = 1
    for i, e in ipairs(list) do if e.key == cur then at = i end end
    for offset = 1, #list do
        local nxt = list[((at - 1 + offset) % #list) + 1]
        if GV.Select(nxt.key) then return true end
    end
    return false
end

------------------------------------------------------------------------
-- Done? (auto-advance)
------------------------------------------------------------------------
function GV.Done(s)
    if not s then return false end
    local k = s.k
    if k == "A" then return GV.InLog(s.q) or GV.QuestDone(s.q) end
    if k == "T" then return GV.QuestDone(s.q) end
    if k == "C" then return GV.QuestDone(s.q) or (GV.InLog(s.q) and GV.Ready(s.q)) end
    if k == "L" then return GV.PlayerLevel() >= (s.lv or 99) end
    return false
end

function GV.Advance()
    local saved, guide = cdb(), GV.Guide()
    if saved and guide and saved.manual and saved.manual[guide.key] then return 0 end
    local i, n, s = GV.Index()
    if not i then return 0 end
    local moved = 0
    while s and i < n and GV.Done(s) and moved < 50 do
        i = i + 1; moved = moved + 1
        local c, g = cdb(), GV.Guide()
        c.pos[g.key] = i
        local vis = GV.Visible(g)
        s = g.steps[vis[i]]
    end
    if moved > 0 then GV.reached = {}; GV.Refresh() end
    return moved
end

------------------------------------------------------------------------
-- What the step says
------------------------------------------------------------------------
-- step marks: the quest icons every build has, plus our own step icons
-- shipped with the guide book (media\guides\step_*.tga)
GV.ICONS = { A = "qicon_available", T = "qicon_complete", C = "qicon_slay", B = "guides\\step_hearth", H = "guides\\step_hearth",
             G = "guides\\step_travel", F = "guides\\step_flight", L = "guides\\step_levelup", D = "guides\\step_dungeon", N = "guides\\step_note" }
GV.WARN = { p = "they stand in groups; pull one at a time.", s = "only a few of them; expect a wait.",
            e = "escort; extra enemies attack along the way." }

-- "Step 12 of 1628 · Levels 1-60 · Zone", shortened so it fits one line
GV.WHERE_FIT, GV.CAP_FIT = 44, 46
function GV.WhereLine(i, n, levels, zone)
    local z = zone and ("  ·  " .. zone) or ""
    local tries = {
        "Step " .. i .. " of " .. n .. (levels and ("  ·  Levels " .. levels) or "") .. z,
        "Step " .. i .. " of " .. n .. z,
        "Step " .. i .. "/" .. n .. z,
    }
    for _, t in ipairs(tries) do if #t <= GV.WHERE_FIT then return t end end
    return "Step " .. i .. " of " .. n
end

local function cap1(t) return t and (t:sub(1, 1):upper() .. t:sub(2)) or t end
function GV.StepText(s)
    if not s then return "", nil end
    local k = s.k
    local title, detail
    if k == "A" then
        title = "Accept: " .. GV.QuestName(s.q)
        local who = GV.NpcName(s.n, s.nk); detail = who and ("from " .. who) or nil
        if s.checkOffer then detail = (detail and (detail .. " · ") or "") .. s.checkOffer end
    elseif k == "T" then
        title = "Turn in: " .. GV.QuestName(s.q)
        local who = GV.NpcName(s.n, s.nk); detail = who and ("to " .. who) or nil
    elseif k == "C" then
        title = "Do: " .. GV.QuestName(s.q)
        local z = GV.ZoneName(s.m); detail = z and ("in " .. z) or nil
    elseif k == "B" then
        title = "Make " .. cap1(s.town or "this inn") .. " your home"
        local who = GV.NpcName(s.n, s.nk); detail = who and ("Talk to " .. who .. " at the inn.") or "Set your hearthstone at the inn."
    elseif k == "H" then
        title = "Hearth to " .. cap1(s.town or "your inn"); detail = "Use your hearthstone."
    elseif k == "G" then
        title = "Travel to " .. (s.t or GV.ZoneName(s.m) or "the next zone")
    elseif k == "F" then
        title = "Fly to " .. (s.to or GV.ZoneName(s.m) or "the next flight point")
    elseif k == "L" then
        title = "Reach level " .. tostring(s.lv)
        detail = "Fight nearby enemies until you ding."
    elseif k == "D" then
        title = "Optional dungeon: " .. (GF.DUNGEONS[s.dg] or "a dungeon nearby"); detail = "Needs a group. Skip it to keep questing."
    elseif k == "N" then
        title = s.zn and ("Welcome to " .. s.zn) or "Note"
        detail = s.t
    end
    if s.bookMap and s.t and k == "T" then detail = (detail and (detail .. " · ") or "") .. s.t end
    if s.fv and (k == "A" or k == "T" or k == "C") then detail = (detail and (detail .. "  ·  ") or "") .. "new in Forever" end
    return title, detail
end

function GV.Tips(s)
    local out = {}
    if not s then return out end
    for code in tostring(s.w or ""):gmatch(".") do
        if GV.WARN[code] then out[#out + 1] = "|cffFFD100Careful:|r " .. GV.WARN[code] end
    end
    if s.u and s.k == "A" then out[#out + 1] = "|cffFFD100Elite:|r bring a friend, or skip it." end
    if s.ml and s.k == "C" and s.ml >= GV.PlayerLevel() + 2 then out[#out + 1] = "|cffFFD100Careful:|r level " .. s.ml .. " enemies here." end
    for _, key in ipairs(s.adv or {}) do
        local t = GF.ADVICE[key] or (QG.Guide and QG.Guide.ADVICE and QG.Guide.ADVICE[key])
        if t then out[#out + 1] = t end
    end
    if s.cl then out[#out + 1] = "For " .. table.concat(s.cl, ", "):lower():gsub("(%a)(%w*)", function(a, b) return a:upper() .. b end) .. " only." end
    while #out > 3 do table.remove(out) end
    return out
end

-- Objective rows: { text, done }. The game's live text when the quest is
-- in your log, our quest data otherwise; all ticked once it is done.
function GV.ObjectiveRows(s)
    local rows = {}
    if not (s and s.q and (s.k == "C" or s.k == "T")) then return rows end
    local done = GV.QuestDone(s.q)
    local live = GV.InLog(s.q) and GV.Objectives(s.q) or {}
    local base = live
    -- the guide's own objective names fill in what the game does not say
    for i, w in ipairs(s.ot or {}) do
        if not base[i] then base[i] = { text = w, done = false }
        elseif base[i].text == ("Objective " .. i) then base[i].text = w end
    end
    if #base == 0 then
        local d = D()
        local ok, qq = pcall(function() return d and d.GetQuest and d.GetQuest(s.q) end)
        for i, o in ipairs(ok and type(qq) == "table" and qq.objectives or {}) do
            if i > 10 then break end
            base[i] = { text = plainStr(type(o) == "table" and o.text) or ("Objective " .. i), done = false }
        end
    end
    local want = s.ob
    for i, o in ipairs(base) do
        local pick = not want
        if want then for _, w in ipairs(want) do if w == i then pick = true end end end
        if pick and #rows < GV.MAX_OBJ then rows[#rows + 1] = { text = o.text, done = done or o.done } end
    end
    if s.k == "T" and #rows == 0 then return rows end
    return rows
end

-- The picture for a step: its own, else the last zone picture before it,
-- else the guide's cover.
function GV.PictureFor(g, idx)
    if not g then return nil end
    local s = g.steps[idx]
    if s and s.img then return s.img, s.cap, s.zn end
    for j = (idx or 1) - 1, 1, -1 do
        local p = g.steps[j]
        if p and p.img and GF.PICTURES[p.img] and (p.bookMap or GF.PICTURES[p.img].kind == "zone") then
            return p.img, nil, p.zn
        end
    end
    return g.img, nil, nil
end

------------------------------------------------------------------------
-- Places: pins for every place, arrow to the nearest not yet reached
------------------------------------------------------------------------
GV.reached = {}
local pins, usedPins = {}, 0
local ourWay
local function hbdPins() return QG.GetHBDPins and QG.GetHBDPins() or nil end

local function pinFrame(i)
    local p = pins[i]
    if p then return p end
    p = CreateFrame("Frame", nil, UIParent)
    p:SetSize(18, 18)
    p.tex = QG.SafeCreateTexture(p, nil, "ARTWORK")
    p.tex:SetAllPoints()
    p.tex:SetTexture(GF.PIC_DIR .. "wp_pin")
    if p.EnableMouse then p:EnableMouse(true) end
    p:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.title or "Guide", GOLD[1], GOLD[2], GOLD[3])
        if self.sub then GameTooltip:AddLine(self.sub, 1, 1, 1) end
        GameTooltip:Show()
    end)
    p:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    p:Hide()
    pins[i] = p
    return p
end

function GV.ClearPins()
    local L = hbdPins()
    if L then
        if L.RemoveAllWorldMapIcons then pcall(L.RemoveAllWorldMapIcons, L, GV.REF) end
        if L.RemoveAllMinimapIcons then pcall(L.RemoveAllMinimapIcons, L, GV.REF) end
    end
    for i = 1, #pins do pins[i]:Hide() end
    usedPins = 0
end

-- Extra places for a "do" step from your quest data: the camps where its
-- enemies or objects are, on the step's own map (nearest few, grouped).
GV.CAMP_R = 0.04
local extraCache = setmetatable({}, { __mode = "k" })
function GV.ExtraPoints(s)
    if not (s and s.k == "C" and s.q and s.m) then return {} end
    if extraCache[s] then return extraCache[s] end
    local out = {}
    local d = D()
    local ok = pcall(function()
        local q = d and d.GetQuest and d.GetQuest(s.q)
        if type(q) ~= "table" then return end
        local spots = {}
        for oi, o in ipairs(q.objectives or {}) do
            local pick = not s.ob
            for _, w in ipairs(s.ob or {}) do if w == oi then pick = true end end
            if pick and type(o) == "table" then
                for _, eid in ipairs(o.ids or { o.id }) do
                    local e
                    if o.kind == "npc" and d.GetNpc then e = d.GetNpc(eid)
                    elseif o.kind == "object" and d.GetObject then e = d.GetObject(eid) end
                    for _, sp in ipairs((type(e) == "table" and e.spawns) or {}) do
                        local m, x, y = plainNum(sp.mapID), plainNum(sp.x), plainNum(sp.y)
                        if m == s.m and x and y then
                            if x > 1 or y > 1 then x, y = x / 100, y / 100 end
                            if #spots < 400 then spots[#spots + 1] = { x = x, y = y } end
                        end
                    end
                end
            end
        end
        -- group into camps
        local camps = {}
        for _, sp in ipairs(spots) do
            local into
            for _, c in ipairs(camps) do
                if math.abs(c.x - sp.x) < GV.CAMP_R and math.abs(c.y - sp.y) < GV.CAMP_R then into = c; break end
            end
            if into then
                into.n = into.n + 1
                into.x = into.x + (sp.x - into.x) / into.n
                into.y = into.y + (sp.y - into.y) / into.n
            else
                camps[#camps + 1] = { x = sp.x, y = sp.y, n = 1 }
            end
        end
        table.sort(camps, function(a, b) return a.n > b.n end)
        for i = 1, math.min(4, #camps) do
            out[#out + 1] = { m = s.m, x = math.floor(camps[i].x * 10000 + 0.5) / 10000, y = math.floor(camps[i].y * 10000 + 0.5) / 10000, tag = "camp" }
        end
    end)
    if not ok then out = {} end
    extraCache[s] = out
    return out
end

-- every place for a step: the guide's own, then camps from quest data
function GV.StepPoints(s)
    if s and QG:Get("guideHardcore") and s.m and s.hx and s.hy then
        return {{m = s.m, x = s.hx, y = s.hy, tag = "quiet"}}
    end
    local pts = GF.Points(s)
    if #pts == 0 and s and s.bookMap and s.n and s.k ~= "H" then
        local data = D()
        local spawns = data and data.EntitySpawns and data.EntitySpawns(s.nk or "npc", s.n) or {}
        local at
        for _, spawn in ipairs(spawns) do
            if spawn.mapID and spawn.x and spawn.y then
                at = at or spawn
                if spawn.mapID == s.bookMap then at = spawn; break end
            end
        end
        if at then pts[1] = { m=at.mapID, x=at.x, y=at.y, tag="giver" } end
    end
    for _, p in ipairs(GV.ExtraPoints(s)) do
        local near = false
        for _, q in ipairs(pts) do
            if q.m == p.m and math.abs(q.x - p.x) < GV.CAMP_R and math.abs(q.y - p.y) < GV.CAMP_R then near = true; break end
        end
        if not near and #pts < GF.MAX_WP then pts[#pts + 1] = p end
    end
    return pts
end

function GV.Points()
    local i, _, s = GV.Index()
    return i and GV.StepPoints(s) or {}, s
end

function GV.ShowPins()
    GV.ClearPins()
    local c = cdb()
    if not (c and c.arrow ~= false) then return 0 end
    local pts, s = GV.Points()
    local L = hbdPins()
    local title = s and GV.StepText(s) or "Guide"
    for i, p in ipairs(pts) do
        local f = pinFrame(i)
        f.title, f.sub = title, (#pts > 1) and ("Place " .. i .. " of " .. #pts) or nil
        local big = (GV.target == i)
        f:SetSize(big and 22 or 16, big and 22 or 16)
        if L and L.AddWorldMapIconMap then
            local flag = L.HBD_PINS_WORLDMAP_SHOW_PARENT or 1
            pcall(L.AddWorldMapIconMap, L, GV.REF, f, p.m, p.x, p.y, flag)
        end
        if L and L.AddMinimapIconMap then
            local mf = pinFrame(#pts + i)
            mf.title, mf.sub = f.title, f.sub
            mf:SetSize(big and 16 or 12, big and 16 or 12)
            pcall(L.AddMinimapIconMap, L, GV.REF, mf, p.m, p.x, p.y, true, true)
        end
        usedPins = i
    end
    return #pts
end

local function dist(p)
    local W = QG.Way
    if not (W and W.WorldPos and W.PlayerWorld) then return nil end
    local ok1, px, py, pi = pcall(W.PlayerWorld)
    local ok2, dx, dy, di = pcall(W.WorldPos, p.m, p.x, p.y)
    if not (ok1 and ok2) then return nil end
    px, py, dx, dy = plainNum(px), plainNum(py), plainNum(dx), plainNum(dy)
    if not (px and py and dx and dy) then return nil end
    if pi and di and plain(pi) ~= plain(di) then return nil end
    local ex, ey = dx - px, dy - py
    return math.sqrt(ex * ex + ey * ey)
end
GV._dist = dist

-- index of the nearest place not reached yet (the first one when no
-- distances are known), after marking places you are standing on
function GV.Nearest(pts)
    pts = pts or GV.Points()
    local best, bestD
    for i, p in ipairs(pts) do
        if not GV.reached[i] then
            local d = dist(p)
            if d and d <= GV.ARRIVE and #pts > 1 then
                GV.reached[i] = true
            elseif d and (not bestD or d < bestD) then
                best, bestD = i, d
            elseif not d and not best then
                best = i
            end
        end
    end
    if not best then
        -- all reached: start the cycle again
        local any = false
        for i in pairs(GV.reached) do if pts[i] then any = true end end
        if any and #pts > 1 then
            GV.reached = {}
            -- One bounded restart: do not immediately mark the same nearby
            -- points reached again (which formerly recursed forever).
            for i, p in ipairs(pts) do
                local d = dist(p)
                if d and (not bestD or d < bestD) then best, bestD = i, d
                elseif not d and not best then best = i end
            end
        end
    end
    return best, bestD
end

local function routeOwnsArrow()
    if QG.ActiveGuide and QG.ActiveGuide.IsBook() then return false end
    local GD = QG.Guide
    if not (GD and GD.On) then return false end
    local ok, on = pcall(GD.On)
    return ok and on and QG:Get("guideArrow") ~= false
end

function GV.SyncArrow()
    local W = QG.Way
    local c = cdb()
    if not (W and W.Set and c) then return end
    local cur = W.Get and W.Get()
    local mine = cur ~= nil and cur == ourWay
    if not c.active or c.arrow == false or (GV.win and GV.win.followOn == false) or routeOwnsArrow() then
        if mine and W.Clear then W.Clear(); ourWay = nil end
        return
    end
    -- a waypoint you set yourself always wins
    if cur and not mine then return end
    local pts, s = GV.Points()
    if #pts == 0 then
        if mine and W.Clear then W.Clear(); ourWay = nil end
        GV.target = nil
        return
    end
    local i = GV.Nearest(pts)
    if not i then return end
    -- Arrival clears the waypoint, not the unfinished quest. Do not re-send
    -- the same camp every refresh while the player is still standing there.
    local distance = dist(pts[i])
    if distance and distance <= GV.ARRIVE then
        if mine and W.Clear then W.Clear("arrived") end
        ourWay = nil
        GV.target = i
        return
    end
    local p = pts[i]
    local title = s and GV.StepText(s) or "Guide"
    if #pts > 1 then title = title .. " (" .. i .. "/" .. #pts .. ")" end
    local changed = GV.target ~= i or not mine
        or cur.mapID ~= p.m or cur.x ~= p.x or cur.y ~= p.y or cur.title ~= title
    GV.target = i
    if changed then
        local ok, way = pcall(W.Set, p.m, p.x, p.y, title, { silent = true })
        if ok and way then ourWay = way end
        GV.ShowPins()
        GV.Paint()
    end
end

local ticker
function GV.StartTicker()
    if ticker or not (C_Timer and C_Timer.NewTicker) then return end
    local fn = QG.GuardTicker and QG.GuardTicker("GuideViewer.lua:ticker", function() GV.SyncArrow() end) or function() GV.SyncArrow() end
    ticker = C_Timer.NewTicker(GV.TICK, fn)
end
function GV.StopTicker()
    if ticker and ticker.Cancel then pcall(ticker.Cancel, ticker) end
    ticker = nil
end
function GV._ticker() return ticker end

------------------------------------------------------------------------
-- The window
------------------------------------------------------------------------
local win
local function fs(parent, font, color, w)
    local t = QG.CreateFontString(parent, "OVERLAY", font)
    if w then t:SetWidth(w) end
    if t.SetWordWrap then t:SetWordWrap(true) end
    if t.SetNonSpaceWrap then t:SetNonSpaceWrap(true) end
    t:SetJustifyH("LEFT")
    if t.SetJustifyV then t:SetJustifyV("TOP") end
    if color then t:SetTextColor(color[1], color[2], color[3]) end
    if t.SetShadowColor then t:SetShadowColor(0, 0, 0, 1); if t.SetShadowOffset then t:SetShadowOffset(1, -1) end end
    return t
end
local function textH(t, fallback)
    local h = t and t.GetStringHeight and select(2, pcall(t.GetStringHeight, t))
    h = plainNum(h)
    if not h or h <= 0 then h = fallback or 14 end
    return math.ceil(h)
end

-- recessed metallic inset: #000000 base, our grain, sculpted trim
local function inset(parent, file, cw)
    local f = CreateFrame("Frame", nil, parent)
    if QG.PassMouse then QG.PassMouse(f) end
    local bg = QG.SafeCreateTexture(f, nil, "BACKGROUND", nil, -5)
    bg:SetColorTexture(0, 0, 0, 1)
    bg:SetPoint("TOPLEFT", 6, -6); bg:SetPoint("BOTTOMRIGHT", -6, 6)
    f.bg = bg
    local border = CreateFrame("Frame", nil, f)
    border:SetAllPoints(f)
    if QG.PassMouse then QG.PassMouse(border) end
    if border.SetFrameLevel and f.GetFrameLevel then pcall(border.SetFrameLevel, border, (f:GetFrameLevel() or 1) + 10) end
    QG:NineSlice(border, file, cw or 20, 96, "OVERLAY", 0)
    f.border = border
    return f
end

local GUIDE_PANEL_W, GUIDE_OPEN_W, GUIDE_PANEL_MIN_H = 338, 670, 610
local GUIDE_CARD_W, GUIDE_CARD_H = 272, 66
local GUIDE_OPEN_PIC_H = 196

local function guideChoices(active)
    local recommended = GV.DefaultKey()
    local list, ordered = GV.List(), {}
    local function addCard(e, hint)
        local label = e.builtin and e.race or e.title
        ordered[#ordered + 1] = {key = e.key, title = e.title, label = label, mine = e.mine, side = e.side, hint = hint}
    end
    for _, e in ipairs(list) do
        if e.key == recommended then addCard(e, "Recommended for this character."); break end
    end
    local savedShown
    for _, e in ipairs(list) do
        if e.mine and e.key == active and e.key ~= recommended then
            addCard(e, "Your saved route."); savedShown = e.key
            break
        end
    end
    if not savedShown then
        for _, e in ipairs(list) do
            if e.mine and e.key ~= recommended and matchesSide(e.mine) then
                addCard(e, "Your saved route."); savedShown = e.key
                break
            end
        end
    end
    local textGuideOn = QG.Guide and QG.Guide.On and QG.Guide.On()
    ordered[#ordered + 1] = {
        off = true,
        title = active and "Stop this guide" or "Guide inactive",
        hint = active and (textGuideOn and "Text guide resumes." or "End guide directions.") or "Choose a guide to start.",
    }
    for _, e in ipairs(list) do
        if e.mine and e.key ~= savedShown and e.key ~= recommended and matchesSide(e.mine) then
            addCard(e, "Your saved route.")
        end
    end
    for _, e in ipairs(list) do
        if e.builtin and e.key ~= recommended and matchesSide(e) then
            addCard(e, "Another route for your faction.")
        end
    end
    return ordered
end

local function makeGuideCard(panel)
    local b = CreateFrame("Button", nil, panel.content)
    b:SetSize(GUIDE_CARD_W, GUIDE_CARD_H)
    QG:PaintInset(b, {cw = 12})
    if b.qgInsetBorder and QG.NineSlice then
        b.qgInsetBorder:Hide()
        QG:NineSlice(b, "atlas_hub_brass", 14, 23, "BORDER", 1)
    end
    b.tint = QG.SafeCreateTexture(b, nil, "BACKGROUND", nil, -1)
    b.tint:SetPoint("TOPLEFT", 6, -6); b.tint:SetPoint("BOTTOMRIGHT", -6, 6)
    b.tint:SetColorTexture(0.49, 0.3, 0.04, 0.36)
    b.preview = QG.SafeCreateTexture(b, nil, "ARTWORK", nil, 0)
    b.preview:SetSize(60, 45); b.preview:SetPoint("RIGHT", -13, 0)
    b.mark = QG.SafeCreateTexture(b, nil, "ARTWORK", nil, 1)
    b.mark:SetTexture(QG.MEDIA .. "check")
    b.mark:SetSize(19, 19); b.mark:SetPoint("TOPLEFT", 11, -13)
    b.title = fs(b, "QGFontLabel", GOLD, 155)
    b.title:SetPoint("TOPLEFT", 35, -10)
    b.title:SetWordWrap(false)
    b.hint = fs(b, "QGFontHelp", WHITE, 155)
    b.hint:SetPoint("TOPLEFT", 35, -30)
    b:SetScript("OnEnter", function(self)
        if GameTooltip and self.choice then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            QG.SafeTooltipSetText(GameTooltip, self.choice.title, 1, 1, 1)
            GameTooltip:Show()
        end
        self.tint:Show()
    end)
    b:SetScript("OnLeave", function(self)
        if GameTooltip then GameTooltip:Hide() end
        if not self.active then self.tint:Hide() end
    end)
    b:SetScript("OnClick", function(self)
        local choice = self.choice
        if not choice then return end
        if choice.off then
            GV.Stop()
            GV.Paint()
        elseif GV.Select(choice.key) then
            local c = cdb()
            if c and not c.active then GV.Show() end
        end
    end)
    return b
end

local function refreshGuidePanel(f, c, guide)
    local panel = f.guidePanel
    if not f.guidePanelOpen then panel:Hide(); return end

    local active = c and c.active and guide and guide.key
    local ordered = guideChoices(active)
    local y = 0
    for i, e in ipairs(ordered) do
        local row = panel.rows[i]
        if not row then row = makeGuideCard(panel); panel.rows[i] = row end
        row.choice = e
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -y)
        row.active = (e.key and e.key == active) or (e.off and not active)
        if row.active then row.tint:Show() else row.tint:Hide() end
        row.mark:SetTexCoord(row.active and 0.50 or 0, row.active and 0.75 or 0.25, 0, 1)
        QG.SafeSetText(row.title, e.label or e.title)
        QG.SafeSetText(row.hint, e.hint)
        local art = e.mine and GF.PICTURES[e.mine.img]
        if not art then
            art = e.key and e.key == active and guide.img and GF.PICTURES[guide.img]
                or e.side and GF.PICTURES[e.side == "Horde" and "seal_horde" or "seal_alliance"]
        end
        row.preview:SetTexture(art and art.file or GF.PIC_DIR .. (e.off and "step_note" or "step_travel"))
        row.preview:SetSize((art and art.kind == "zone") and 60 or 45, 45)
        row:Show()
        y = y + GUIDE_CARD_H + 6
    end
    for i = #ordered + 1, #panel.rows do panel.rows[i]:Hide(); panel.rows[i].choice = nil end
    local mg = QG.MyGuides
    panel.savedID = active and active:match("^my%d+$") and guide.id
    if panel.addNote and mg and mg.Get then
        local saved = panel.savedID and mg.Get(panel.savedID)
        panel.addNote:SetEnabled(saved ~= nil)
        panel.share:SetEnabled(saved ~= nil)
        panel.record:SetText((saved and mg.Recording() == panel.savedID) and "Stop recording" or "Record")
    end
    panel.content:SetHeight(math.max(1, y))
    panel:Show()
    local offset = math.min(panel.scroll:GetVerticalScroll() or 0, math.max(0, y - panel.scroll:GetHeight()))
    if panel.scroll.ScrollBar then panel.scroll.ScrollBar:SetValue(offset) else panel.scroll:SetVerticalScroll(offset) end
end

local function buildGuidePanel(f)
    local panel = inset(f, "inset", 20)
    panel:SetPoint("TOPLEFT", f, "TOPLEFT", GUIDE_OPEN_W + 3, -79)
    panel:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 69)
    local title = fs(panel, "QGFontHeader", GOLD)
    title:SetPoint("TOPLEFT", 17, -14)
    QG.SafeSetText(title, "Your guides")
    local rule = QG:GoldDivider(panel)
    rule:SetPoint("TOPLEFT", 16, -40); rule:SetPoint("TOPRIGHT", -16, -40)
    panel.scroll = CreateFrame("ScrollFrame", "QuestingGateGuideChoicesScroll", panel, "UIPanelScrollFrameTemplate")
    panel.scroll:SetPoint("TOPLEFT", 12, -50)
    local mg = QG.MyGuides
    panel.scroll:SetPoint("BOTTOMRIGHT", -33, (mg and mg.Show) and 79 or 22)
    panel.content = CreateFrame("Frame", nil, panel.scroll)
    panel.content:SetSize(GUIDE_CARD_W, 1)
    panel.scroll:SetScrollChild(panel.content)
    QG:LitaScrollBar(panel.scroll)
    panel.rows = {}
    if mg and mg.Show then
        local function manageSaved()
            if panel.savedID then mg.Select(panel.savedID) end
            return mg.Show()
        end
        local manage = QG:LitaButton(panel, "Manage saved guides", 166, 24, manageSaved, "gold")
        manage:SetPoint("BOTTOMLEFT", 15, 13)
        local import = QG:LitaButton(panel, "Import", 88, 24, function() mg.ShowText("import") end, "gold")
        import:SetPoint("LEFT", manage, "RIGHT", 6, 0)
        panel.record = QG:LitaButton(panel, "Record", 110, 24, function()
            if not panel.savedID then manageSaved(); return end
            if mg.Recording() == panel.savedID then mg.StopRecording() else mg.StartRecording(panel.savedID) end
            GV.Paint()
        end, "gold")
        panel.record:SetPoint("BOTTOMLEFT", 15, 43)
        panel.addNote = QG:LitaButton(panel, "Add note", 82, 24, function()
            local manager = manageSaved()
            if manager and manager.note then manager.note:SetFocus() end
        end, "gold")
        panel.addNote:SetPoint("LEFT", panel.record, "RIGHT", 5, 0)
        panel.share = QG:LitaButton(panel, "Share", 66, 24, function()
            local saved = panel.savedID and mg.Get(panel.savedID)
            if saved then mg.ShowText("share", mg.Export(saved)) end
        end, "gold")
        panel.share:SetPoint("LEFT", panel.addNote, "RIGHT", 5, 0)
    end
    panel:Hide()
    return panel
end

local function build()
    if win then return win end
    local W = GV.W
    local f = CreateFrame("Frame", "QuestingGateGuideBook", UIParent)
    f:SetSize(W, 520)
    f:SetPoint(GV.POS[1], UIParent, GV.POS[2], GV.POS[3], GV.POS[4])
    if f.SetFrameStrata then f:SetFrameStrata("MEDIUM") end
    f:SetClampedToScreen(true); f:EnableMouse(true)
    f:SetMovable(true)
    if f.RegisterForDrag then
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", function(self) if not inCombat() then self:StartMoving() end end)
        f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    end
    f.deco = QG:Decorate(f, { scale = 0.3, title = "Leveling Guide", crest = false, titleFont = "QGLogPlaque", titleColor = GOLD })
    -- textured dark interior: #000000, then our jewel-toned grain
    local fill = QG.SafeCreateTexture(f, nil, "BACKGROUND", nil, -6)
    fill:SetTexture(GF.PIC_DIR .. "guide_bg")
    fill:SetPoint("TOPLEFT", 6, -6); fill:SetPoint("BOTTOMRIGHT", -6, 6)
    f.fill = fill
    f.close = QG:LitaClose(f, 20, function() GV.Hide() end)
    f.close.tip = function(tt)
        QG.SafeTooltipSetText(tt, "Hide reader", 1, 1, 1)
        QG.SafeAddLine(tt, "Guide directions stay active.", 1, 1, 1, true)
    end
    f.close:SetPoint("TOPRIGHT", -10, -10)

    -- header: faction seal, guide name, where you are
    f.seal = QG.SafeCreateTexture(f, nil, "ARTWORK", nil, 3)
    f.seal:SetSize(40, 40)
    f.seal:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -34)
    f.gname = fs(f, "QGFontLabel", GOLD, W - 76)
    f.gname:SetPoint("TOPLEFT", f, "TOPLEFT", 62, -38)
    if f.gname.SetWordWrap then f.gname:SetWordWrap(false) end
    f.where = fs(f, "QGFontHelp", WHITE, W - 76)
    f.where:SetPoint("TOPLEFT", f, "TOPLEFT", 62, -58)
    if f.where.SetWordWrap then f.where:SetWordWrap(false) end

    -- The zone illustration stays in place when the guide selector opens.
    local pw, ph = GV.PIC_W, GV.PIC_H
    f.picBox = inset(f, "inset", 20)
    f.picBox:SetSize(pw + 16, ph + 16)
    f.picBox:SetPoint("TOPLEFT", f, "TOPLEFT", (W - pw - 16) / 2, -80)
    f.pic = QG.SafeCreateTexture(f.picBox, nil, "ARTWORK", nil, 0)
    f.pic:SetSize(pw, ph)
    f.pic:SetPoint("CENTER", f.picBox, "CENTER", 0, 0)
    f.mapPreview = CreateFrame("Frame", nil, f.picBox)
    f.mapPreview:SetPoint("CENTER", f.picBox, "CENTER")
    if QG.PassMouse then QG.PassMouse(f.mapPreview) end
    f.stepPlaque = QG:HeaderStrip(f, 22)
    f.stepPlaque:SetSize(180, 22); f.stepPlaque:SetPoint("BOTTOM", f.picBox, "TOP", 0, 2)
    f.stepCounter = fs(f.stepPlaque, "QGFontLabel", GOLD)
    f.stepCounter:SetPoint("CENTER", 0, 0)
    local caption = CreateFrame("Frame", nil, f.picBox)
    caption:SetPoint("BOTTOMLEFT", 8, 8); caption:SetPoint("BOTTOMRIGHT", -8, 8); caption:SetHeight(24)
    if QG.PassMouse then QG.PassMouse(caption) end
    f.capBand = QG.SafeCreateTexture(caption, nil, "BACKGROUND")
    f.capBand:SetAllPoints()
    f.capBand:SetColorTexture(0, 0, 0, 0.72)
    f.cap = fs(caption, "QGFontLabel", GOLD)
    f.cap:SetPoint("LEFT", 10, 0); f.cap:SetPoint("RIGHT", -10, 0)
    f.cap:SetHeight(16)
    if f.cap.SetJustifyV then f.cap:SetJustifyV("MIDDLE") end
    if f.cap.SetWordWrap then f.cap:SetWordWrap(false) end
    if QG.SafeSetDrawLayer then QG.SafeSetDrawLayer(f.cap, "OVERLAY", 7) end

    -- middle: the step, its objectives and tips, in a gold-trimmed well
    local sw = pw + 16
    f.stepBox = inset(f, "inset", 20)
    f.stepBox:SetWidth(sw)
    f.stepBox:SetPoint("TOP", f.picBox, "BOTTOM", 0, -6)
    -- Keep the artwork and navigation fixed while long steps scroll inside the well.
    f.stepScroll = CreateFrame("ScrollFrame", "QuestingGateGuideStepScroll", f.stepBox, "UIPanelScrollFrameTemplate")
    f.stepScroll:SetPoint("TOPLEFT", f.stepBox, "TOPLEFT", 8, -8)
    f.stepScroll:SetPoint("BOTTOMRIGHT", f.stepBox, "BOTTOMRIGHT", -28, 8)
    f.stepContent = CreateFrame("Frame", nil, f.stepScroll)
    f.stepContent:SetSize(sw - 36, 1)
    f.stepScroll:SetScrollChild(f.stepContent)
    QG:LitaScrollBar(f.stepScroll)
    local tw = sw - 96
    f.icon = QG.SafeCreateTexture(f.stepContent, nil, "ARTWORK", nil, 1)
    f.icon:SetSize(30, 30)
    f.icon:SetPoint("TOPLEFT", f.stepContent, "TOPLEFT", 6, -4)
    f.stepLabel = fs(f.stepContent, "QGFontHelp", GOLD, tw)
    f.stepLabel:SetPoint("TOPLEFT", f.stepContent, "TOPLEFT", 42, -8)
    QG.SafeSetText(f.stepLabel, "Current step")
    f.title = fs(f.stepContent, "QGFontQuest", WHITE, tw)
    f.detail = fs(f.stepContent, "QGFontHelp", GOLD, tw)
    f.obj = {}
    for i = 1, GV.MAX_OBJ do
        local box = QG.SafeCreateTexture(f.stepContent, nil, "ARTWORK", nil, 1)
        box:SetTexture(QG.MEDIA .. "check")
        box:SetSize(16, 16)
        local t = fs(f.stepContent, "QGFontHelp", WHITE, tw - 22)
        f.obj[i] = { box = box, text = t }
    end
    f.tips = {}
    for i = 1, 3 do f.tips[i] = fs(f.stepContent, "QGFontHelp", WHITE, tw) end
    f.wayLine = fs(f.stepContent, "QGFontHelp", SILVER, tw)
    f.progress = fs(f.stepContent, "QGFontHelp", SILVER, tw)
    f.progressBar = CreateFrame("StatusBar", nil, f.stepContent)
    f.progressBar:SetHeight(6)
    f.progressBar:SetStatusBarTexture(QG.MEDIA .. "bar_fill")
    local progressBg = QG.SafeCreateTexture(f.progressBar, nil, "BACKGROUND")
    progressBg:SetAllPoints(); progressBg:SetColorTexture(0.21, 0.16, 0.09, 1)
    f.suggestionRule = QG:GoldDivider(f.stepContent)
    f.resume = QG:LitaButton(f.stepContent, "Resume automatic guide", tw, 24, function() GV.Resume() end)
    f.suggestionTitle = fs(f.stepContent, "QGFontHelp", GOLD, tw)
    f.suggestions = {}
    for k = 1, 3 do
        local button = QG:LitaButton(f.stepContent, "", tw, 26, function()
            local item = GV.suggestions and GV.suggestions[k]
            if not GV.OpenSuggestion(item) and QG.Print then QG:Print("That suggested quest is no longer available, or its starting location is not known.") end
        end)
        f.suggestions[k] = button
    end

    -- bottom: buttons (raised 3D, centred labels)
    f.footer = inset(f, "inset", 18)
    f.footer:SetPoint("BOTTOMLEFT", 16, 14); f.footer:SetPoint("BOTTOMRIGHT", -16, 14)
    f.footer:SetHeight(44)
    local footerFill = QG.SafeCreateTexture(f.footer, nil, "BACKGROUND", nil, -1)
    footerFill:SetTexture(QG.MEDIA .. "approved_atlas_left")
    footerFill:SetPoint("TOPLEFT", 6, -6); footerFill:SetPoint("BOTTOMLEFT", 6, 6)
    footerFill:SetWidth(134)
    local footerRight = QG.SafeCreateTexture(f.footer, nil, "BACKGROUND", nil, -1)
    footerRight:SetTexture(QG.MEDIA .. "approved_atlas_right")
    footerRight:SetPoint("TOPRIGHT", -6, -6); footerRight:SetPoint("BOTTOMRIGHT", -6, 6)
    footerRight:SetWidth(57)
    f.btns = {}
    local function btn(label, fn, color)
        local b = QG:LitaButton(f.footer, label, 76, 24, fn, color)
        f.btns[#f.btns + 1] = b
        return b
    end
    f.back = btn("Back", function() GV.Back() end)
    f.skip = btn("Skip", function() GV.Next() end, "gold")
    f.arrow = btn("Arrow", function()
        local c = cdb(); if not c then return end
        c.arrow = (c.arrow == false)
        if not c.arrow then clearSuggestionWaypoint() end
        GV.reached = {}
        GV.Refresh()
    end, "gold")
    f.guides = btn("Guides", function()
        f.guidePanelOpen = not f.guidePanelOpen
        GV.Paint()
    end, "gold")
    f.guidePanel = buildGuidePanel(f)
    f.followOn = true
    f:Hide()
    win = f
    GV.win = f
    return f
end
GV._build = build
GV._get = function() return win end

-- Use the game's own map tiles when a route has no matching illustration.
-- The same preview frames the dungeon's established entrance marker.
function QG:PaintGuideMapPreview(art, mapID, width, height, x, y)
    if mapID and mapID == art.previewID and width == art.previewWidth and height == art.previewHeight
        and x == art.previewX and y == art.previewY then return true end
    art.previewID = nil
    for _, tile in ipairs(art.mapTiles or {}) do tile:Hide() end
    if art.mapMarker then art.mapMarker:Hide() end
    local map = C_Map
    if not (mapID and map and map.GetMapArtLayers and map.GetMapArtLayerTextures) then return false end
    local layers = call(map.GetMapArtLayers, mapID)
    local layer = type(layers) == "table" and not (QG.IsSecretTable and QG.IsSecretTable(layers)) and layers[1]
    local files = layer and call(map.GetMapArtLayerTextures, mapID, 1)
    if not (type(layer) == "table" and type(files) == "table")
        or (QG.IsSecretTable and (QG.IsSecretTable(layer) or QG.IsSecretTable(files))) then return false end
    local w, h = plainNum(layer.layerWidth), plainNum(layer.layerHeight)
    local tw, th = plainNum(layer.tileWidth), plainNum(layer.tileHeight)
    if not (w and h and tw and th and w > 0 and h > 0 and tw > 0 and th > 0) then return false end
    local cols, rows = math.ceil(w / tw), math.ceil(h / th)
    if cols * rows > 128 or #files == 0 then return false end

    local viewW, viewH = w, h
    local left, top = 0, 0
    if x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
        local aspect = width / height
        viewW = math.min(w * 0.58, h * aspect)
        viewH = viewW / aspect
        left = math.max(0, math.min(w - viewW, x * w - viewW / 2))
        top = math.max(0, math.min(h - viewH, y * h - viewH / 2))
    end
    local scale = math.min(width / viewW, height / viewH)
    local padX, padY = (width - viewW * scale) / 2, (height - viewH * scale) / 2
    art.mapTiles = art.mapTiles or {}
    local shown = 0
    for row = 0, rows - 1 do
        for col = 0, cols - 1 do
            local tx, ty = col * tw, row * th
            local a, b = math.max(tx, left), math.min(tx + tw, left + viewW)
            local c, d = math.max(ty, top), math.min(ty + th, top + viewH)
            local asset = plain(files[row * cols + col + 1])
            if b > a and d > c and (type(asset) == "string" or type(asset) == "number") then
                shown = shown + 1
                local tile = art.mapTiles[shown]
                if not tile then
                    tile = QG.SafeCreateTexture(art, nil, "ARTWORK", nil, 0)
                    art.mapTiles[shown] = tile
                end
                tile:SetTexture(asset)
                tile:SetTexCoord((a-tx)/tw, (b-tx)/tw, (c-ty)/th, (d-ty)/th)
                tile:SetSize((b-a)*scale, (d-c)*scale)
                tile:ClearAllPoints()
                tile:SetPoint("TOPLEFT", padX+(a-left)*scale, -padY-(c-top)*scale)
                tile:Show()
            end
        end
    end
    if shown == 0 then return false end
    art.previewID, art.previewWidth, art.previewHeight = mapID, width, height
    art.previewX, art.previewY = x, y
    if viewW ~= w then
        local marker = art.mapMarker or QG.SafeCreateTexture(art, nil, "OVERLAY", nil, 1)
        art.mapMarker = marker
        marker:SetTexture(QG.MEDIA .. "dungeon_mark")
        marker:SetSize(22, 22); marker:ClearAllPoints()
        marker:SetPoint("CENTER", art, "TOPLEFT", padX+(x*w-left)*scale, -padY-(y*h-top)*scale)
        marker:Show()
    end
    return true
end

local coldridgeArt = { file = QG.MEDIA .. [[guides\approved_coldridge]], kind = "zone", w = 911, h = 243 }

local function setPic(f, name, width, height, mapID, zone)
    local p = zone == "Coldridge Valley" and mapID == 1426 and coldridgeArt or (name and GF.PICTURES[name])
    -- Keep the native map below the caption and reuse its textures as the guide advances.
    f.mapPreview:SetSize(width, height)
    if not (p and p.kind == "zone") and QG:PaintGuideMapPreview(f.mapPreview, mapID, width, height) then
        f.mapPreview:Show()
        f.pic:Hide()
        return
    end
    f.mapPreview:Hide()
    if p then
        f.pic:SetTexture(p.file)
        if p.kind == "seal" then
            f.pic:SetTexCoord(0, 1, 0, 1); f.pic:SetSize(height - 24, height - 24)
        else
            local crop = math.max(0, (1 - (height / width) * (p.w / p.h)) / 2)
            f.pic:SetTexCoord(0, 1, crop, 1 - crop); f.pic:SetSize(width, height)
        end
        f.pic:Show()
    else
        f.pic:Hide()
    end
end

-- lay out the middle and size the window to fit (no empty band)
function GV.Paint()
    local f = win
    if not (f and f:IsShown()) then return end
    if QG._perf then QG._perf.guideBook = (QG._perf.guideBook or 0) + 1 end
    local i, n, s, g = GV.Index()
    local c = cdb()
    local inactive = c and not c.active
    if inactive then s = nil end
    local screenW = UIParent.GetWidth and UIParent:GetWidth() or 1024
    local screenH = UIParent.GetHeight and UIParent:GetHeight() or 768
    local wideReader = screenW >= 780 and screenH >= 540
    local chooserOnly = f.guidePanelOpen and not wideReader
    local showStepPlaque = wideReader and not inactive and i ~= nil
    local pictureTop = showStepPlaque and 103 or 80
    local leftWidth = wideReader and GUIDE_OPEN_W or GV.W
    local pictureWidth = leftWidth - (GV.W - GV.PIC_W)
    local pictureHeight = wideReader and GUIDE_OPEN_PIC_H or GV.PIC_H
    f.guidePanel:ClearAllPoints()
    if chooserOnly then
        local margin = (GV.W - GUIDE_PANEL_W + 16) / 2
        f.guidePanel:SetPoint("TOPLEFT", f, "TOPLEFT", margin, -79)
        f.guidePanel:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -margin, 69)
    else
        f.guidePanel:SetPoint("TOPLEFT", f, "TOPLEFT", leftWidth + 3, -79)
        f.guidePanel:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 69)
    end
    if chooserOnly then f.picBox:Hide(); f.stepBox:Hide() else f.picBox:Show(); f.stepBox:Show() end
    local textWidth = pictureWidth - 80
    f.picBox:ClearAllPoints()
    f.picBox:SetPoint("TOPLEFT", f, "TOPLEFT", (GV.W - GV.PIC_W - 16) / 2, -pictureTop)
    f.picBox:SetSize(pictureWidth + 16, pictureHeight + 16)
    f.stepBox:SetWidth(pictureWidth + 16)
    f.stepContent:SetWidth(pictureWidth - 20)
    for _, t in ipairs({f.title, f.detail, f.wayLine, f.progress, f.suggestionTitle}) do t:SetWidth(textWidth) end
    for _, t in ipairs(f.tips) do t:SetWidth(textWidth) end
    for _, o in ipairs(f.obj) do o.text:SetWidth(textWidth - 22) end
    f.progressBar:SetWidth(textWidth)
    -- Your guide stays available for reopening, even when its route is off.
    local sealName = g and g.side == "Horde" and "seal_horde" or (g and g.side == "Alliance" and "seal_alliance") or nil
    if g and g.img and GF.PICTURES[g.img] and GF.PICTURES[g.img].kind == "seal" then sealName = g.img end
    if sealName then f.seal:SetTexture(GF.PICTURES[sealName].file); f.seal:Show() else f.seal:Hide() end
    QG.SafeSetText(f.gname, (not inactive and g and g.title) or "Illustrated guide stopped")
    local zoneName
    if g and i then
        local vis = GV.Visible(g)
        local img, cap, zn = GV.PictureFor(g, vis[i])
        zoneName = zn
        local current = vis[i] and g.steps[vis[i]]
        local mapID = current and (current.bookMap or current.m)
        setPic(f, img, pictureWidth, pictureHeight, mapID, zn)
        local captxt = cap or zn
        if captxt and #captxt > GV.CAP_FIT and zn then captxt = zn end
        if captxt then QG.SafeSetText(f.cap, captxt); f.cap:Show(); f.capBand:Show() else f.cap:Hide(); f.capBand:Hide() end
        local where = inactive and "Choose a guide to start again."
            or (showStepPlaque and (zoneName or "") or GV.WhereLine(i, n, g.levels, zoneName))
        QG.SafeSetText(f.where, where)
    else
        setPic(f, nil, pictureWidth, pictureHeight); f.cap:Hide(); f.capBand:Hide()
        QG.SafeSetText(f.where, "Type /qg book after you import a guide.")
    end
    if showStepPlaque then
        QG.SafeSetText(f.stepCounter, string.format("Step %d of %d", i, n))
        f.stepPlaque:Show()
    else
        f.stepPlaque:Hide()
    end
    -- step
    local title, detail = GV.StepText(s)
    if inactive then title, detail = "", "Open Guides to choose a route." end
    if s then
        f.icon:SetTexture(QG.MEDIA .. (GV.ICONS[s.k] or "guides\\step_note")); f.icon:Show()
    else
        f.icon:Hide()
    end
    local y = -25
    f.title:ClearAllPoints(); f.title:SetPoint("TOPLEFT", f.stepContent, "TOPLEFT", 42, y)
    QG.SafeSetText(f.title, title or "")
    y = y - textH(f.title, 16) - 3
    if detail then
        f.detail:ClearAllPoints(); f.detail:SetPoint("TOPLEFT", f.stepContent, "TOPLEFT", 42, y)
        QG.SafeSetText(f.detail, detail); f.detail:Show()
        y = y - textH(f.detail, 14) - 4
    else
        f.detail:Hide()
    end
    y = math.min(y, -46)       -- clear the icon
    local rows, completed = GV.ObjectiveRows(s), 0
    for k = 1, GV.MAX_OBJ do
        local o, r = f.obj[k], rows[k]
        if r then
            o.box:ClearAllPoints(); o.box:SetPoint("TOPLEFT", f.stepContent, "TOPLEFT", 42, y)
            o.box:SetTexCoord(r.done and 0.50 or 0, r.done and 0.75 or 0.25, 0, 1)
            o.text:ClearAllPoints(); o.text:SetPoint("TOPLEFT", f.stepContent, "TOPLEFT", 64, y - 1)
            QG.SafeSetText(o.text, r.text)
            if r.done then
                completed = completed + 1
                o.text:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
            else
                o.text:SetTextColor(1, 1, 1)
            end
            o.box:Show(); o.text:Show()
            y = y - math.max(18, textH(o.text, 14) + 4)
        else
            o.box:Hide(); o.text:Hide()
        end
    end
    if #rows > 0 then
        f.progress:ClearAllPoints(); f.progress:SetPoint("TOPLEFT", f.stepContent, "TOPLEFT", 42, y)
        QG.SafeSetText(f.progress, string.format("Objectives complete: %d of %d", completed, math.min(#rows, GV.MAX_OBJ)))
        f.progress:Show()
        y = y - textH(f.progress, 14) - 4
        f.progressBar:ClearAllPoints(); f.progressBar:SetPoint("TOPLEFT", f.stepContent, "TOPLEFT", 42, y)
        f.progressBar:SetMinMaxValues(0, #rows); f.progressBar:SetValue(completed); f.progressBar:Show()
        y = y - 12
    else
        f.progress:Hide(); f.progressBar:Hide()
    end
    local tips = GV.Tips(s)
    for k = 1, 3 do
        local t = f.tips[k]
        if tips[k] then
            t:ClearAllPoints(); t:SetPoint("TOPLEFT", f.stepContent, "TOPLEFT", 42, y)
            QG.SafeSetText(t, tips[k]); t:Show()
            y = y - textH(t, 14) - 3
        else
            t:Hide()
        end
    end
    local pts = s and GV.StepPoints(s) or {}
    if #pts > 0 and c then
        local line
        if c.arrow == false then line = "Arrow off. " .. #pts .. (#pts == 1 and " place" or " places") .. " on your map when it is on."
        elseif routeOwnsArrow() then line = #pts .. (#pts == 1 and " place" or " places") .. " pinned. The leveling route has the arrow."
        elseif #pts > 1 then line = "Place " .. (GV.target or 1) .. " of " .. #pts .. ": the arrow takes you to the nearest."
        else line = "The arrow points the way." end
        f.wayLine:ClearAllPoints(); f.wayLine:SetPoint("TOPLEFT", f.stepContent, "TOPLEFT", 42, y)
        QG.SafeSetText(f.wayLine, line); f.wayLine:Show()
        y = y - textH(f.wayLine, 14) - 3
    else
        f.wayLine:Hide()
    end
    if not inactive and ((c and g and c.manual and c.manual[g.key]) or hasSuggestionWaypoint()) then
        f.resume:ClearAllPoints(); f.resume:SetPoint("TOPLEFT", f.stepContent, "TOPLEFT", 42, y)
        f.resume:Show(); y = y - 30
    else f.resume:Hide() end
    local suggestions = (not inactive and GV.suggestions) or {}
    if #suggestions > 0 then
        f.suggestionRule:ClearAllPoints()
        f.suggestionRule:SetPoint("TOPLEFT", f.stepContent, "TOPLEFT", 9, y)
        f.suggestionRule:SetPoint("TOPRIGHT", f.stepContent, "TOPRIGHT", -9, y)
        f.suggestionRule:Show(); y = y - 12
        f.suggestionTitle:ClearAllPoints(); f.suggestionTitle:SetPoint("TOPLEFT", f.stepContent, "TOPLEFT", 42, y)
        QG.SafeSetText(f.suggestionTitle, "Suggested for your class / professions — click for directions")
        f.suggestionTitle:Show(); y = y - textH(f.suggestionTitle, 28) - 5
    else f.suggestionTitle:Hide(); f.suggestionRule:Hide() end
    for k = 1, 3 do
        local item, button = suggestions[k], f.suggestions[k]
        if item then
            button:SetText((item.kind == "class" and "Class: " or "Profession: ") .. tostring(item.name))
            if button.FitLabel then button:FitLabel(GV.W - 100) end
            button:ClearAllPoints(); button:SetPoint("TOPLEFT", f.stepContent, "TOPLEFT", 42, y)
            button:Show(); y = y - 32
        else button:Hide() end
    end
    local contentH = -y + 12
    f.stepContent:SetHeight(contentH)
    local fixedH = pictureTop + pictureHeight + 16 + 6 + 69
    -- Leave room around the window; clamp content, never the bottom buttons.
    local maxH = math.max(fixedH + 80, screenH - 40)
    local windowH = math.min(maxH, math.max(f.guidePanelOpen and GUIDE_PANEL_MIN_H or GV.MIN_H, fixedH + contentH + 16))
    local boxH = windowH - fixedH
    f.stepBox:SetHeight(boxH)
    local stepKey = tostring(g and g.key) .. ":" .. tostring(i) .. (inactive and ":off" or "")
    if f.stepKey ~= stepKey then
        f.stepScroll:SetVerticalScroll(0)
        f.stepKey = stepKey
    else
        local offset = f.stepScroll:GetVerticalScroll() or 0
        f.stepScroll:SetVerticalScroll(math.min(offset, math.max(0, contentH - (boxH - 16))))
    end
    f.arrow:SetText((c and c.arrow == false) and "Arrow off" or "Arrow on")
    if f.arrow.FitLabel then f.arrow:FitLabel(76) end
    -- Spread the controls across the footer and keep them outside the scroller.
    local width = leftWidth + ((f.guidePanelOpen and not chooserOnly) and GUIDE_PANEL_W or 0)
    local portion = (width - 32) / #f.btns
    for j, b in ipairs(f.btns) do
        b:ClearAllPoints()
        b:SetPoint("LEFT", f.footer, "LEFT", portion * (j - 0.5) - b:GetWidth() / 2, 0)
    end
    local showStepControls = not inactive and not chooserOnly
    f.back:SetEnabled(showStepControls and (i or 1) > 1)
    f.skip:SetEnabled(showStepControls and i ~= nil and i < (n or 0))
    f.arrow:SetEnabled(showStepControls)
    f.guides:SetText(f.guidePanelOpen and "Close list" or "Guides")
    f:SetSize(width, windowH)
    f:SetScale(math.min(1, math.max(0.1, (screenW - 36) / width), math.max(0.1, (screenH - 40) / windowH)))
    refreshGuidePanel(f, c, g)
end

function GV.Refresh()
    if QG.ActiveGuide then QG.ActiveGuide.Notify() end
    if win and win:IsShown() then GV.Paint() end
    local c = cdb()
    if c and c.active then
        GV.target = nil
        GV.ShowPins()
        GV.SyncArrow()
        if c.arrow ~= false then GV.StartTicker() else GV.StopTicker() end
    end
end

function GV.Show()
    local f = build()
    local c = cdb()
    if c and not c.active then
        c.active = true
        if QG.Fire then QG:Fire("GUIDE_ACTIVITY_CHANGED") end
    end
    if QG.Guide then QG.Guide.HidePanel(); QG.Guide.SyncArrow(nil) end
    f:Show()
    GV.UpdateSuggestions()
    GV.Adapt()
    GV.Advance()
    GV.Refresh()
    return f
end
function GV.Hide()
    if win then win:Hide() end
end
function GV.Stop()
    local c = cdb()
    local wasActive = c and c.active
    if c then c.active = false end
    GV.StopTicker(); GV.ClearPins()
    clearSuggestionWaypoint()
    local W = QG.Way
    if W and W.Get and ourWay and W.Get() == ourWay and W.Clear then W.Clear() end
    ourWay = nil
    if QG.Guide then QG.Guide.Refresh() end
    if wasActive and QG.Fire then QG:Fire("GUIDE_ACTIVITY_CHANGED") end
    if QG.ActiveGuide then QG.ActiveGuide.Notify() end
end
function GV.Toggle()
    if win and win:IsShown() then GV.Hide() else GV.Show() end
end

function GV.Slash(arg)
    arg = (plainStr(arg) or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if arg == "stop" or arg == "off" then GV.Stop(); GV.Hide(); QG:Print("guide pins and arrow are off. /qg book opens it again."); return end
    if arg == "sync" or arg == "resume" then GV.Resume(); return end
    if arg == "next" or arg == "skip" then GV.Next(); return end
    if arg == "back" then GV.Back(); return end
    if arg == "list" then
        for _, e in ipairs(GV.List()) do QG:Print(e.title .. ((e.key == GV.Key()) and "  (open)" or "")) end
        return
    end
    GV.Toggle()
end

------------------------------------------------------------------------
-- Events: tick steps off as you play
------------------------------------------------------------------------
QG:RegisterEvent("DISPLAY_SIZE_CHANGED", GV.Paint)
QG:RegisterEvent("UI_SCALE_CHANGED", GV.Paint)
QG:On("TEXT_SCALED", GV.Paint)
QG:On("MY_GUIDES_CHANGED", GV.Paint)
QG:On("SETTING_CHANGED", function(key)
    if key == "guideHardcore" or key == "guideDungeons" or key == "turnInRoute" or key == "*" then
        GV.eligibilityVersion = (GV.eligibilityVersion or 0) + 1
        local c = cdb()
        if c and c.active then GV.Adapt(); GV.Advance(); GV.Refresh() end
    end
end)
local lastQuestMembership
local function questMembership()
    if not QG.QuestLogIds then return nil end
    local ids = {}
    for _, value in ipairs(QG.QuestLogIds() or {}) do
        local id = plainNum(value)
        if id then ids[#ids + 1] = id end
    end
    table.sort(ids)
    return table.concat(ids, ",")
end

local function onChange(levelHint, forceSuggestions, refresh)
    local c = cdb()
    if not (c and c.active) then return end
    -- Suggestions are only visible in the reader. Avoid rebuilding the
    -- full recommendation list behind a closed book at every quest update.
    if win and win:IsShown() then GV.UpdateSuggestions(false) end
    -- Loot changes current objective counts without changing which quests
    -- are in the log. Advance the current step without rescanning the route.
    local membership = questMembership()
    local _, _, current = GV.Index()
    if levelHint or forceSuggestions or refresh or not membership or membership ~= lastQuestMembership
        or (current and current.k == "C" and GV.Done(current)) then
        GV.Adapt(levelHint)
    end
    lastQuestMembership = membership
    local moved = GV.Advance()
    if moved and moved > 0 then return end -- Advance already refreshes the reader and arrow.
    if refresh then GV.Refresh()
    elseif win and win:IsShown() then GV.Paint() end
end

-- Loot and level-ups can fire quest, spell, and skill events together.
local pendingChange, pendingLevel, pendingSuggestions, pendingRefresh
local function queueChange(levelHint, forceSuggestions, refresh)
    local c = cdb()
    if not (c and c.active) then return end
    pendingLevel = levelHint or pendingLevel
    pendingSuggestions = forceSuggestions or pendingSuggestions
    pendingRefresh = refresh or pendingRefresh
    if pendingChange then return end
    pendingChange = true
    local function update()
        local level, suggestions, redraw = pendingLevel, pendingSuggestions, pendingRefresh
        pendingChange, pendingLevel, pendingSuggestions, pendingRefresh = nil, nil, nil, nil
        QG.SafeCall(onChange, level, suggestions, redraw)
    end
    if QG.SafeAfter then QG.SafeAfter(0.50, update)
    elseif C_Timer and C_Timer.After then C_Timer.After(0.50, update)
    else update() end
end
QG:On("DATA_READY", function(_, reason)
    if reason == "inventory" then return end -- hidden map objectives do not change guide requirements
    extraCache = setmetatable({}, { __mode = "k" })
    GV.eligibilityVersion = (GV.eligibilityVersion or 0) + 1
    queueChange(nil, true, true)
end)
QG:RegisterEvent("QUEST_ACCEPTED", function() queueChange(nil, true) end)
QG:RegisterEvent("QUEST_TURNED_IN", function() queueChange(nil, true) end)
QG:RegisterEvent("ZONE_CHANGED_NEW_AREA", function()
    local c = cdb()
    if c and c.active then GV.UpdateSuggestions(true) end
    if win and win:IsShown() then GV.Paint() end
end)
for _, event in ipairs({"SKILL_LINES_CHANGED", "SPELLS_CHANGED", "LEARNED_SPELL_IN_TAB", "UPDATE_FACTION"}) do
    QG:RegisterEvent(event, function()
        GV.eligibilityVersion = (GV.eligibilityVersion or 0) + 1
        queueChange(nil, true)
    end)
end
QG:RegisterEvent("PLAYER_LEVEL_UP", function(newLevel)
    queueChange(plainNum(newLevel), true)
end)
QG:RegisterEvent("QUEST_LOG_UPDATE", function() queueChange() end)
QG:RegisterEvent("PLAYER_ENTERING_WORLD", function()
    local c = cdb()
    lastQuestMembership = nil
    if c and c.active then QG.SafeCall(onChange, nil, false, true) end
end)

-- one short hello, once per account
QG:RegisterEvent("PLAYER_LOGIN", function()
    local db = rawget(_G, "QuestingGateDB")
    if QG:Get("welcome") and type(db) == "table" and not db.guideBookHello then
        db.guideBookHello = true
        if QG.Print then QG:Print("illustrated leveling guides for WoW Forever. Type /qg book.") end
    end
end)

------------------------------------------------------------------------
-- /qg book, /qgbook
------------------------------------------------------------------------
do
    local prev = SlashCmdList and SlashCmdList.QUESTINGGATE
    if SlashCmdList and type(prev) == "function" then
        SlashCmdList.QUESTINGGATE = function(input, ...)
            local raw = plainStr(input) or ""
            local cmd, rest = raw:match("^%s*(%S+)%s*(.-)%s*$")
            if cmd and cmd:lower() == "book" then
                QG.SafeCall(GV.Slash, rest)
                return
            end
            return prev(input, ...)
        end
    end
    if SlashCmdList then
        SLASH_QUESTINGGATEBOOK1 = "/qgbook"
        SlashCmdList.QUESTINGGATEBOOK = function(input) QG.SafeCall(GV.Slash, input) end
    end
end

------------------------------------------------------------------------
-- Your guides (2.0.7+): share and import QGG2 too. QGG1 is unchanged.
------------------------------------------------------------------------
do
    local MG = QG.MyGuides
    if MG and MG.Import and not MG._qgg2 then
        MG._qgg2 = true
        local oldImport, oldExport, oldShow = MG.Import, MG.Export, MG.ShowText
        MG.Import = function(text)
            local t = plainStr(text)
            if t and t:gsub("%s+", ""):match("^QGG2:") then return GF.Import(t) end
            return oldImport(text)
        end
        MG.Export = function(g)
            if type(g) == "table" and GF.UsesNew(g) then return GF.Export(g) end
            return oldExport(g)
        end
        if oldShow then
            MG.ShowText = function(mode, text)
                local f = oldShow(mode, text)
                if mode == "import" and f and f.help then
                    QG.SafeSetText(f.help, "Paste a guide someone shared (it starts with QGG1: or QGG2:), then press Import.")
                end
                return f
            end
        end
        QG:On("MY_GUIDES_CHANGED", function() visible, visibleFor = nil, nil; if win and win:IsShown() then GV.Paint() end end)
    end
end

function GV._reset()
    GV.StopTicker(); GV.ClearPins(); cache = {}; visible, visibleFor = nil, nil
    GV.reached, GV.target, ourWay = {}, nil, nil
    if win then win:Hide() end
end
