-- Questing Gate - Gentle leveling route, first zones (2.0.5, Week 18),
-- carried on to level 60 (2.0.6, Week 20).
--
-- 2.0.6: each starting route continues zone by zone to level 60 (our own
-- zone order, from GuideRoutes60.lua), with optional dungeon stops, quests
-- new in Forever marked, and a hardcore-safe mode that leaves out elite
-- and group quests, points at quieter spots and warns before danger.
-- Quests your character cannot get (another race, a chain you skipped,
-- a breadcrumb you no longer need) are passed over on their own.
--
-- An optional do-this-next path through each starting area (levels 1 to
-- about 10), written by us and off by default. Each step is one thing to
-- do: accept a quest, do it, hand it in, set your hearthstone, hearth,
-- take a flight, or travel on. Quest, NPC and place names come from your
-- quest data at run time. Steps tick themselves off as you play; Back and
-- Skip are always there.
--
-- Advice along the route: class training, profession, gear, bag and
-- talent tips at the right steps, plus a Hearth button on hearth steps.
--
-- Guide-only automation and opt-in travel help: auto-accept can be held
-- to the guide's quests, and taking the guide's flight or setting your
-- hearthstone happens only when you turn those on (both off by default).
--
-- The panel is an ordinary frame (Questing Gate window art). The Hearth
-- button is a separate secure button anchored to the screen, created,
-- shown, hidden and placed only out of combat. Nothing here ever resizes
-- or moves in combat.
--
-- Performance: progress is re-checked on quest, level, zone and bind
-- events (coalesced, at most 4 times a second). Distance steps (hearth,
-- travel, level) poll once a second only while the panel is shown and the
-- step needs it. No timers otherwise.
-- Copyright (c) 2026 Lost in the Astral LLC. All rights reserved. See LICENSE.txt.
local _, QG = ...

local GD = {}
QG.Guide = GD

GD.HEARTHSTONE = 6948
GD.ARRIVE_YARDS = 60          -- "you are there" for hearth / travel steps
GD.FLY_DELAY = 0.4            -- seconds after the flight map opens
GD.PANEL_W, GD.PANEL_H = 340, 184   -- 2.0.5 art fix: fits three tip lines, no empty band

local GOLD = QG.COLORS.goldText or { 1.00, 0.82, 0.00 }
local ICE = QG.COLORS.trivial or { 0.82, 0.90, 1.00 }

local function plain(v)
    if v == nil or (QG.IsSecret and QG.IsSecret(v)) then return nil end
    if QG.Plain then v = QG.Plain(v) end
    return v
end
local function plainNum(v) return tonumber(plain(v)) end
local function plainStr(v) v = plain(v); return type(v) == "string" and v ~= "" and v or nil end
local function inCombat() return InCombatLockdown and InCombatLockdown() and true or false end
local function level() return plainNum(UnitLevel and QG.SV(UnitLevel("player"))) or 1 end

------------------------------------------------------------------------
-- Saved state (per character)
------------------------------------------------------------------------
local function cdb()
    local db = rawget(_G, "QuestingGateCharDB")
    if type(db) ~= "table" then return nil end
    if type(db.guide) ~= "table" then db.guide = {} end
    local g = db.guide
    if type(g.progress) ~= "table" then g.progress = {} end
    return g
end
local function progress(key)
    local g = cdb(); if not g or not key then return nil end
    local p = g.progress[key]
    if type(p) ~= "table" then p = { cursor = 1, skipped = {}, manual = {} }; g.progress[key] = p end
    p.cursor = tonumber(p.cursor) or 1
    p.skipped = type(p.skipped) == "table" and p.skipped or {}
    p.manual = type(p.manual) == "table" and p.manual or {}
    return p
end

------------------------------------------------------------------------
-- Routes
------------------------------------------------------------------------
-- 2.0.7: ours, plus your own and imported guides (QG.MyGuides).
local merged, mergedFor, mergedBase
function GD.Routes()
    local base = QG.GuideRoutes or {}
    local MG = QG.MyGuides
    if not (MG and MG.Routes) then return base end
    local v = MG.Version()
    if merged and mergedFor == v and mergedBase == #base then return merged end
    merged = {}
    for _, r in ipairs(base) do merged[#merged + 1] = r end
    for _, r in ipairs(MG.Routes()) do merged[#merged + 1] = r end
    mergedFor, mergedBase = v, #base
    return merged
end

-- 2.0.6: a block is a compact string ("A q=… n=…;C q=… m=… x=… y=…"),
-- read once, the first time a route that uses it is shown.
GD.parsed = 0
local function parseBlock(bk)
    local B = QG.GuideBlocks and QG.GuideBlocks[bk]
    if type(B) ~= "table" then return nil end
    if B.steps then return B.steps end
    local out = {}
    for chunk in string.gmatch(B.s or "", "[^;]+") do
        local st = { k = chunk:match("^(%a)"), bk = bk }
        for key, v in chunk:gmatch("(%a+)=([^ ]+)") do
            if key == "adv" then
                local a = {}
                for w in v:gmatch("[^+]+") do a[#a + 1] = w end
                st.adv = a
            elseif key == "nk" or key == "dg" or key == "w" then st[key] = v
            else st[key] = tonumber(v) or v end
        end
        out[#out + 1] = st
    end
    B.steps = out
    GD.parsed = GD.parsed + 1
    return out
end
GD._parseBlock = parseBlock

-- The steps a route uses right now: the starting area alone, or (with
-- "Carry on to level 60") the starting area and then its zone blocks.
function GD.Steps(r)
    if type(r) ~= "table" then return {} end
    r.base = r.base or r.steps or {}
    local chain = QG:Get("guideFull") and QG.GuideChains and QG.GuideChains[r.key]
    if not chain then r.steps = r.base; return r.base end
    if not r.full then
        local all = {}
        for _, st in ipairs(r.base) do all[#all + 1] = st end
        for _, bk in ipairs(chain) do
            for _, st in ipairs(parseBlock(bk) or {}) do all[#all + 1] = st end
        end
        r.full = all
    end
    r.steps = r.full
    return r.full
end

function GD.Levels(r)
    if not r then return nil end
    local chain = QG:Get("guideFull") and QG.GuideChains and QG.GuideChains[r.key]
    return chain and "1-60" or r.levels
end

function GD.ByKey(key)
    for _, r in ipairs(GD.Routes()) do if r.key == key then GD.Steps(r); return r end end
    return nil
end

local function raceFile()
    if not UnitRace then return nil end
    local ok, _, file = QG.SV(pcall(UnitRace, "player"))
    return ok and plainStr(file) or nil
end
local function faction()
    if not UnitFactionGroup then return nil end
    local ok, f = QG.SV(pcall(UnitFactionGroup, "player"))
    return ok and plainStr(f) or nil
end

-- Your race's starting route; otherwise the first one for your side.
function GD.RouteFor(race, side)
    race, side = race or raceFile(), side or faction()
    local fallback
    for _, r in ipairs(GD.Routes()) do
        if race and r.races and r.races[race] then return r end
        if not fallback and side and r.faction == side then fallback = r end
    end
    return fallback
end

function GD.On() return QG:Get("guideOn") and true or false end

function GD.Active()
    if not GD.On() then return nil end
    local g = cdb()
    local key = g and g.route
    local r = (key and GD.ByKey(key)) or GD.RouteFor()
    if r and g and g.route ~= r.key then g.route = r.key end
    if r then GD.Steps(r) end
    return r
end

-- Quest ids the active route touches (for guide-only auto-accept).
local questSet, questSetFor
function GD.QuestSet(r)
    r = r or GD.Active()
    if not r then return {} end
    if questSetFor == r.steps then return questSet end
    questSet, questSetFor = {}, r.steps
    for _, s in ipairs(r.steps or {}) do if s.q then questSet[s.q] = true end end
    return questSet
end

-- Auto-accept is held to the guide's quests only when you asked for that.
-- Shared selection, backed by the two existing saved guide states.
local AG = {}
QG.ActiveGuide = AG
function AG.IsBook()
    local v = QG.GuideViewer
    local c = v and v._cdb and v._cdb()
    return c and c.active and true or false
end
function AG.State()
    local v = QG.GuideViewer
    if AG.IsBook() then
        local i, n, step, route = v.Index()
        if route then return {source="book", route=route, index=i, count=n, step=step} end
        return nil
    end
    local route = GD.Active()
    if not route then return nil end
    local i, step = GD.Shown(route)
    return {source="legacy", route=route, index=i, count=GD.Count(route), step=step}
end
function AG.AllowsAuto(qid)
    if not QG:Get("guideAcceptOnly") then return true end
    local a = AG.State()
    if not a then return true end
    qid = plainNum(qid)
    if not qid then return false end
    if a.source == "legacy" then return GD.QuestSet(a.route)[qid] == true end
    for _, j in ipairs(QG.GuideViewer.Visible(a.route)) do
        if tonumber(a.route.steps[j].q) == qid then return true end
    end
    return false
end
function GD.AllowsAuto(qid) return AG.AllowsAuto(qid) end
function AG.TrackerLine()
    if not QG:Get("guideTracker") then return nil end
    local a = AG.State()
    if not (a and a.step) then return nil end
    local title
    if a.source == "book" then
        local detail
        title, detail = QG.GuideViewer.StepText(a.step)
        if a.step.k == "N" and title == "Note" then
            return "Read guide note", detail
        end
    else
        title = GD.StepText(a.step, a.route)
    end
    return title and ("Guide: " .. title) or nil
end
function AG.Show()
    if AG.IsBook() then return QG.GuideViewer.Show() end
    return GD.ShowPanel()
end
local activeSignature
function AG.Notify()
    local a = AG.State()
    local sig = a and (a.source .. ":" .. tostring(a.route.key) .. ":" .. tostring(a.index) .. ":" .. tostring(a.count)) or "off"
    if sig ~= activeSignature then
        activeSignature = sig
        if QG.RefreshTracker then QG:RefreshTracker() end
        if QG.Fire then QG:Fire("GUIDE_STEP", a and a.route, a and a.index, a and a.step) end
    end
end

------------------------------------------------------------------------
-- Step facts
------------------------------------------------------------------------
local function D() return QG.Data end

local function band(a, b)
    local d = D()
    if d and d.Band then return d.Band(a, b) end
    return bit and bit.band(a, b) or 0
end

local function questDone(id) local d = D(); return d and d.IsQuestDone and d.IsQuestDone(id) and true or false end
local function inLog(id) local d = D(); return d and d.InLog and d.InLog(id) and true or false end

function GD.Hardcore() return QG:Get("guideHardcore") and true or false end

-- 2.0.6: a 1-60 quest step your character cannot get now or later (another
-- race's quest, a chain you skipped, a breadcrumb you no longer need, too
-- high a level for a quest with a level cap). A quest you are simply not
-- high enough level for yet is not blocked: the route waits for you.
local function blocked(s)
    if not ((s.bk or s.cg) and s.q) then return false end
    if inLog(s.q) or questDone(s.q) then return false end
    local d = D()
    if not (d and d.IsAvailable and d.GetQuest) then return false end
    local q = d.GetQuest(s.q)
    if not q then return true end
    if (tonumber(q.requiredLevel) or 1) > level() then return false end
    local ok, trivial = d.IsAvailable(q)
    return not ok and not trivial
end
GD._blocked = blocked

-- Does this step apply to you? (race / class quests are skipped quietly)
function GD.Applies(s)
    if not s then return false end
    if s.k == "D" and not QG:Get("guideDungeons") then return false end
    if s.u and GD.Hardcore() then return false end        -- elite / group: not on a hardcore run
    if not s.q then return true end
    local d = D()
    local q = d and d.GetQuest and d.GetQuest(s.q)
    if not q then return false end
    local rm, cm = tonumber(q.requiredRaces) or 0, tonumber(q.requiredClasses) or 0
    if rm ~= 0 and d.RaceMask and band(rm, d.RaceMask()) == 0 then return false end
    if cm ~= 0 and d.ClassMask and band(cm, d.ClassMask()) == 0 then return false end
    if blocked(s) then return false end
    return true
end

function GD.Block(s) return s and s.bk and QG.GuideBlocks and QG.GuideBlocks[s.bk] or nil end
local function dungeon(s)
    local DG = QG.Dungeons
    if not (s and s.dg and DG and DG.LIST) then return nil end
    for _, g in ipairs(DG.LIST) do if g.key == s.dg then return g end end
    return nil
end
GD._dungeon = dungeon
-- "Sentinel Hill" vs your bind location; "the Crossroads" = "The Crossroads",
-- "Theramore" = "Theramore Isle".
local function sameTown(a, b)
    if not (a and b) then return false end
    a, b = a:lower():gsub("^the ", ""), b:lower():gsub("^the ", "")
    return a == b or a:find(b, 1, true) ~= nil or b:find(a, 1, true) ~= nil
end
GD._sameTown = sameTown
local function ready(id) local d = D(); return d and d.QuestReadyToTurnIn and d.QuestReadyToTurnIn(id) and true or false end

local function bindName()
    if not GetBindLocation then return nil end
    local ok, v = pcall(GetBindLocation)
    return ok and plainStr(v) or nil
end

local function playerMap()
    if not (C_Map and C_Map.GetBestMapForUnit) then return nil end
    local ok, m = QG.SV(pcall(C_Map.GetBestMapForUnit, "player"))
    return ok and plainNum(m) or nil
end

-- Where a step happens: { mapID, x, y, name }.
function GD.Target(s)
    if not s then return nil end
    if s.k == "D" then
        local g = dungeon(s)
        local e = g and g.entrance
        if e then return { mapID = e[1], x = e[2], y = e[3], name = g.name } end
        return nil
    end
    local d = D()
    if s.n and d then
        local e = (s.nk == "object" and d.GetObject and d.GetObject(s.n)) or (d.GetNpc and d.GetNpc(s.n))
        local sp = e and e.spawns
        if type(sp) == "table" and sp[1] then
            local pick = sp[1]
            local here = playerMap()
            for _, p in ipairs(sp) do if p.mapID == here then pick = p; break end end
            return { mapID = pick.mapID, x = pick.x, y = pick.y, name = plainStr(e.name) }
        end
    end
    if s.m and s.x and s.y then
        local B = GD.Block(s)
        return { mapID = s.m, x = s.x, y = s.y, name = s.t or (s.k == "G" and B and B.town) or nil }
    end
    return nil
end

-- Where the arrow points for a "do" step: the camp, or on a hardcore run
-- the quieter part of it (targets standing alone, not in packs).
function GD.Camp(s)
    if not (s and s.m) then return nil end
    if GD.Hardcore() and s.hx and s.hy then return { mapID = s.m, x = s.hx, y = s.hy } end
    return { mapID = s.m, x = s.x, y = s.y }
end

local function yardsTo(t)
    local RT = QG.Route
    if not (t and RT and RT.WorldOf and RT.Player) then return nil end
    local a, b = RT.Player(), RT.WorldOf(t.mapID, t.x, t.y)
    if not (a and b) then return nil end
    if a.inst ~= nil and b.inst ~= nil and a.inst ~= b.inst then return nil end
    return RT.Dist(a, b)
end
GD._yardsTo = yardsTo

-- Is this step done? (manual: you pressed Skip / Next on it)
function GD.Done(s, r, i)
    local p = r and progress(r.key)
    if p and i and (p.manual[i] or p.skipped[i]) then return true end
    local k = s.k
    if k == "A" then return inLog(s.q) or questDone(s.q) end
    if k == "C" then return questDone(s.q) or (inLog(s.q) and ready(s.q)) end
    if k == "T" then return questDone(s.q) end
    if k == "B" then
        local b = bindName()
        local B = GD.Block(s)
        if s.town then return sameTown(b, s.town) end
        if B then return sameTown(b, B.town) end
        return b ~= nil and r ~= nil and r.bind ~= nil and b == r.bind
    end
    if k == "D" then
        local g = dungeon(s)
        return g ~= nil and level() > (tonumber(g.max) or 60)
    end
    if k == "L" then return level() >= (tonumber(s.lv) or 1) end
    if k == "F" then return s.m ~= nil and playerMap() == s.m end
    if k == "G" then
        if s.m == nil or playerMap() ~= s.m then return false end
        if not (s.x and s.y) then return true end
        local d = yardsTo({ mapID = s.m, x = s.x, y = s.y })
        return d ~= nil and d <= GD.ARRIVE_YARDS * 2
    end
    if k == "H" then
        local d = yardsTo(GD.Target(s))
        return d ~= nil and d <= GD.ARRIVE_YARDS * 3
    end
    return false
end

-- A hearth, home, level, flight or travel step you went past: the next
-- quest step after it is already done (you walked instead, or bound
-- elsewhere), so the route does not wait on it.
local function passedBy(r, i)
    local steps = r.steps
    for j = i + 1, math.min(#steps, i + 40) do
        local t = steps[j]
        if t.q and GD.Applies(t) then return GD.Done(t, r, j) end
    end
    return false
end
GD._passedBy = passedBy

-- Move the cursor past finished and not-for-you steps. Returns index, step.
function GD.Current(r)
    r = r or GD.Active()
    if not r then return nil end
    local p = progress(r.key)
    local steps = r.steps or {}
    local i = math.max(1, p and p.cursor or 1)
    while i <= #steps do
        local s = steps[i]
        if GD.Applies(s) and not GD.Done(s, r, i) and (s.q or not passedBy(r, i)) then break end
        i = i + 1
    end
    if p then p.cursor = i end
    if i > #steps then return #steps + 1, nil end
    -- Keep the saved cursor at the earliest unfinished step. Only nearby
    -- in-log tasks may move ahead of it, never travel, pickups or gates.
    local route = QG.Route
    if QG:Get("turnInRoute") and route and route.GuideOrder then
        local candidates = {}
        for j=i, math.min(i+11, #steps) do
            local step = steps[j]
            if step.k ~= "C" and step.k ~= "T" then break end
            if GD.Applies(step) and not GD.Done(step,r,j) then
                if not inLog(step.q) or (step.k=="T" and not ready(step.q)) then break end
                local point = step.k=="C" and step.m and GD.Camp(step) or GD.Target(step)
                if not point then break end
                candidates[#candidates+1] = {index=j, points={point}}
            end
        end
        local order = route.GuideOrder(candidates)
        if order then i = order[1] end
    end
    return i, steps[i]
end

function GD.Count(r)
    r = r or GD.Active()
    return r and #(r.steps or {}) or 0
end

------------------------------------------------------------------------
-- Words (ours). Names come from your quest data.
------------------------------------------------------------------------
local function questName(id)
    local d = D()
    local q = d and d.GetQuest and d.GetQuest(id)
    return (q and plainStr(q.name)) or (QG.QuestTitle and QG.QuestTitle(id)) or ("quest " .. tostring(id))
end
local function zoneName(mapID)
    if not (mapID and C_Map and C_Map.GetMapInfo) then return nil end
    local ok, info = pcall(C_Map.GetMapInfo, mapID)
    return ok and type(info) == "table" and plainStr(info.name) or nil
end

-- First unfinished objective, as the game says it ("Kobold Vermin: 4/10").
local function objectiveLine(qid)
    local d = D()
    local q = d and d.GetQuest and d.GetQuest(qid)
    if not (q and d.ObjectiveState) then return nil end
    for _, o in ipairs(q.objectives or {}) do
        local ok, _, finished, gameText = pcall(d.ObjectiveState, qid, o)
        if ok and not finished then return plainStr(gameText) or plainStr(o.text) end
    end
    return nil
end

local function cap1(t) return t and (t:sub(1, 1):upper() .. t:sub(2)) or t end
GD.FOREVER_TAG = "  ·  new in Forever"

function GD.StepText(s, r)
    if not s then return nil end
    r = r or GD.Active()
    local B = GD.Block(s)
    if s.k == "D" then
        local g = dungeon(s)
        return "Optional dungeon: " .. ((g and g.name) or "a dungeon nearby"),
            g and ("Levels " .. g.min .. "-" .. g.max .. ", needs a group. Skip it to keep questing.") or nil
    end
    if B and s.k == "G" then
        local zone = zoneName(s.m)
        return "Travel to " .. (zone and (zone .. ": " .. B.town) or cap1(B.town)), "Levels " .. tostring(B.levels) .. " here."
    end
    if B and (s.k == "B" or s.k == "H") then
        local t = GD.Target(s)
        local who = t and t.name
        if s.k == "B" then
            return "Make " .. cap1(B.town) .. " your home", who and ("Talk to " .. who .. " and set your hearthstone here.") or "Set your hearthstone at the inn."
        end
        return "Hearth to " .. cap1(B.town), "Use your hearthstone (the Hearth button below)."
    end
    if s.k == "N" then
        return "Note: " .. tostring(s.t or ""), "From the guide. Press Skip when you are done."
    end
    if s.town and (s.k == "B" or s.k == "H") then
        local t = GD.Target(s)
        local who = t and t.name
        if s.k == "B" then
            return "Make " .. cap1(s.town) .. " your home", who and ("Talk to " .. who .. " and set your hearthstone here.") or "Set your hearthstone at the inn."
        end
        return "Hearth to " .. cap1(s.town), "Use your hearthstone (the Hearth button below)."
    end
    local title, detail = GD._stepText(s, r)
    if s.fv and detail and QG:Get("markForeverQuests") and (s.k == "A" or s.k == "T") then detail = detail .. GD.FOREVER_TAG end
    return title, detail
end

function GD._stepText(s, r)
    local t = GD.Target(s)
    local who = t and t.name
    local where = t and zoneName(t.mapID)
    local k = s.k
    if k == "A" then
        return "Accept: " .. questName(s.q), who and ("from " .. who .. (where and ("  ·  " .. where) or "")) or where
    elseif k == "C" then
        if not inLog(s.q) and not questDone(s.q) then
            return "Do: " .. questName(s.q), "Not in your quest log yet: pick it up first."
        end
        return "Do: " .. questName(s.q), objectiveLine(s.q) or (where and ("in " .. where)) or nil
    elseif k == "T" then
        return "Turn in: " .. questName(s.q), who and ("to " .. who .. (where and ("  ·  " .. where) or "")) or where
    elseif k == "B" then
        local town = (r and r.bind) or where or "this town"
        return "Make " .. town .. " your home", who and ("Talk to " .. who .. " and set your hearthstone here.") or "Set your hearthstone at the inn."
    elseif k == "H" then
        local town = (r and r.bind) or where or "your inn"
        return "Hearth to " .. town, "Use your hearthstone (the Hearth button below)."
    elseif k == "F" then
        return "Fly to " .. (s.to or zoneName(s.m) or "the next zone"), who and ("Talk to " .. who .. ", the flight master.") or nil
    elseif k == "G" then
        local last = not (r and r.steps and r.steps[#r.steps] ~= s)
        return "Travel to " .. (s.t or zoneName(s.m) or "the next zone"),
            last and "This starting route ends here. Well done." or "Your route carries on from here."
    elseif k == "L" then
        return "Reach level " .. tostring(s.lv), "Fight a few beasts nearby at a comfortable level until you get there."
    end
    return nil
end

-- Advice along the route (only what applies right now).
GD.ADVICE = {
    prof = "Professions: two gathering skills, plus First Aid.",
    gear = "Gear: a town vendor weapon is worth it now.",
    bags = "Bags: two 6-slot bags from the goods vendor.",
    -- 2.0.6, along the 1-60 route
    upgrade = "Gear: check the auction house for upgrades.",
    mount = "Level 40: a riding trainer can teach you to ride.",
    boat = "Other continent: take a boat or zeppelin.",
    fly = "Flight master in town: learn the flight path.",
}
-- Hardcore and danger notes (ours). "Careful:" is gold, the rest ice.
GD.CAREFUL = "|cffFFD100Careful:|r "
GD.WARN = {
    p = "they stand in groups; pull one at a time.",
    s = "only a few of them; expect a wait.",
    e = "escort; extra enemies attack along the way.",
}
local function talentPoints()
    local T = QG.TalentReminder
    local n = T and T.Unspent and T.Unspent()
    return plainNum(n) or 0
end
local function hearthCooldown()
    local fn = (C_Container and C_Container.GetItemCooldown) or rawget(_G, "GetItemCooldown")
    if not fn then return nil end
    local ok, start, dur = pcall(fn, GD.HEARTHSTONE)
    start, dur = ok and plainNum(start), ok and plainNum(dur)
    if not start or not dur or start == 0 or dur <= 1.5 then return 0 end
    local now = GetTime and plainNum(GetTime()) or 0
    return math.max(0, start + dur - now)
end
GD._hearthCooldown = hearthCooldown

function GD.Advice(s)
    if not (s and QG:Get("guideAdvice")) then return {} end
    local out = {}
    local hc = GD.Hardcore()
    -- danger first (always on a hardcore run; the elite note on any run)
    if s.k == "D" and hc then out[#out + 1] = GD.CAREFUL .. "group only; one wipe ends the run." end
    if s.k == "L" and hc then out[#out + 1] = GD.CAREFUL .. "fight only enemies at or below your level." end
    if s.k == "C" and hc then
        local ml, lv = tonumber(s.ml), level()
        if ml and ml >= lv + 2 then out[#out + 1] = GD.CAREFUL .. "level " .. ml .. " enemies here. Wait for level " .. (ml - 1) .. "." end
        for code in tostring(s.w or ""):gmatch(".") do
            if GD.WARN[code] then out[#out + 1] = GD.CAREFUL .. GD.WARN[code] end
        end
        if s.hx then out[#out + 1] = "The arrow points to a quieter part of the camp." end
    end
    if s.k == "A" and s.u and not hc then out[#out + 1] = "Elite enemies: bring a friend, or skip it." end
    if s.k == "A" and s.bk then
        local d = D()
        local q = d and d.GetQuest and d.GetQuest(s.q)
        local need = q and tonumber(q.requiredLevel)
        if need and need > level() and not inLog(s.q) then
            out[#out + 1] = "Needs level " .. need .. ": do nearby quests or fight a little first."
        end
    end
    for _, key in ipairs(s.adv or {}) do
        if key == "train" then
            local TR = QG.Trainer
            local lvl = level()
            if TR and TR.HasNewSkills and TR.HasNewSkills(lvl) then
                local t = TR.Nearest and TR.Nearest()
                out[#out + 1] = "New class skills: visit " .. ((t and t.name) or "your class trainer") .. ((t and t.zone) and (" in " .. t.zone) or "") .. "."
            end
        elseif key == "talent" then
            local TA = QG.TalentAdvisor
            local txt = level() >= 10 and TA and TA.SuggestText and TA.SuggestText(1)
            if txt then out[#out + 1] = "Talent point ready. " .. txt
            elseif level() >= 10 then out[#out + 1] = "First talent point ready: open your talents (N)."
            else out[#out + 1] = "Level 10 brings your first talent point." end
        elseif key == "talents" then
            local n = talentPoints()
            if n > 0 then
                local TA = QG.TalentAdvisor
                local txt = TA and TA.SuggestText and TA.SuggestText(n)
                out[#out + 1] = "Talent points to spend: " .. n .. "." .. (txt and (" " .. txt) or "")
            end
        elseif key == "hearth" then
            local cd = hearthCooldown()
            if cd and cd > 0 then
                out[#out + 1] = "Hearthstone ready in " .. math.ceil(cd / 60) .. " min; walk or do the next step."
            end
        elseif GD.ADVICE[key] then
            out[#out + 1] = GD.ADVICE[key]
        end
    end
    return out
end

-- Frameless icon for a step: media file + tex coords.
function GD.Icon(s)
    local k = s and s.k
    if k == "A" then return QG.MEDIA .. "qicon_available", 0, 1, 0, 1 end
    if k == "T" then return QG.MEDIA .. "qicon_complete", 0, 1, 0, 1 end
    if k == "C" then
        local d = D()
        local q = d and d.GetQuest and d.GetQuest(s.q)
        local o = q and q.objectives and q.objectives[1]
        local kind = (o and d.ObjectiveIconKind and d.ObjectiveIconKind(o)) or "slay"
        local art = QG.NativeArt and QG.NativeArt.OUR
        return (art and art[kind]) or (QG.MEDIA .. "qicon_slay"), 0, 1, 0, 1
    end
    -- 2.0.5 art fix: our own frameless glyphs (no ring), like the quest marks
    if k == "D" then return QG.MEDIA .. "qicon_dungeon", 0, 1, 0, 1 end
    if k == "N" then return QG.MEDIA .. "qicon_note", 0, 1, 0, 1 end
    local file = (k == "F" and "qicon_flight") or ((k == "B" or k == "H") and "qicon_hearth")
        or (k == "L" and "qicon_levelup") or "qicon_travel"
    return QG.MEDIA .. file, 0, 1, 0, 1
end

------------------------------------------------------------------------
-- Moving along
------------------------------------------------------------------------
function GD.Next()
    local r = GD.Active(); if not r then return nil end
    local i, s = GD.Shown(r)
    if not s then return nil end
    local p = progress(r.key)
    if p.pinned then
        p.pinned = nil                      -- leave the step you went back to
    elseif not GD.Done(s, r, i) then
        p.manual[i] = true                  -- you skipped it
    end
    if i <= p.cursor then p.cursor = i + 1 end
    GD.Refresh()
    return i
end
GD.Skip = GD.Next

function GD.Back()
    local r = GD.Active(); if not r then return nil end
    local p = progress(r.key)
    local i = (GD.Current(r)) or 1
    local j = i - 1
    while j >= 1 and not GD.Applies(r.steps[j]) do j = j - 1 end
    if j < 1 then return nil end
    p.manual[j], p.skipped[j] = nil, nil
    -- show it even if the game already counts it as done
    p.cursor = j
    p.pinned = j
    GD.Refresh()
    return j
end

-- Playing on lets go of a step you went Back to.
function GD.Unpin()
    local r = GD.Active(); if not r then return end
    local p = progress(r.key)
    if p then p.pinned = nil end
end

function GD.Reset(key)
    local g = cdb(); if not g then return end
    key = key or g.route
    if key then g.progress[key] = nil end
    GD.Refresh()
end

function GD.Select(key)
    local r = GD.ByKey(key)
    if not r then return nil end
    local g = cdb(); if g then g.route = r.key end
    questSetFor = nil
    GD.Refresh()
    return r
end

-- Current step for display: Back pins an earlier step until you move on.
function GD.Shown(r)
    r = r or GD.Active()
    if not r then return nil end
    local p = progress(r.key)
    if p and p.pinned and r.steps[p.pinned] then
        return p.pinned, r.steps[p.pinned]
    end
    return GD.Current(r)
end

------------------------------------------------------------------------
-- Arrow and tracker line
------------------------------------------------------------------------
local arrowKey
function GD.SyncArrow(s)
    local W = QG.Way
    if not (W and W.Set) then return end
    local cur = W.Get and W.Get()
    local on = not AG.IsBook() and GD.On() and QG:Get("guideArrow") and s
    if not on then
        if arrowKey and cur and cur.qgGuide then W.Clear() end
        arrowKey = nil
        return
    end
    if cur and not (cur.qgGuide or cur.qgRoute) then return end   -- yours wins
    local t = GD.Target(s)
    if s.k == "C" and s.m then t = GD.Camp(s) end
    if not (t and t.mapID and t.x) then return end
    local key = tostring(s.k) .. ":" .. tostring(s.q or s.n or s.m) .. ":" .. t.mapID .. ":" .. math.floor(t.x * 1000)
    if key == arrowKey then return end
    arrowKey = key
    local title = GD.StepText(s)
    local w = W.Set(t.mapID, t.x, t.y, title, { silent = true, noHandoff = true })
    if type(w) == "table" then w.qgGuide = true end
end

function GD.TrackerLine() return AG.TrackerLine() end

------------------------------------------------------------------------
-- The panel (Questing Gate window art; ordinary frame)
------------------------------------------------------------------------
local panel, hearthBtn
local pendingHearth, pendingPlace = nil, false
GD.POS = { "TOPLEFT", "TOPLEFT", 24, -150 }
local BTN_H = 24
local BTN_W, BTN_PAD = 84, 16
GD.HELP_W = 112
local HEARTH_X, HEARTH_Y = GD.PANEL_W - 18 - BTN_W, -(GD.PANEL_H - BTN_PAD - BTN_H)

local function getPanel()
    if panel then return panel end
    local W_, H_ = GD.PANEL_W, GD.PANEL_H
    local f = CreateFrame("Frame", "QuestingGateGuidePanel", UIParent)
    f:SetSize(W_, H_)
    f:SetPoint(GD.POS[1], UIParent, GD.POS[2], GD.POS[3], GD.POS[4])
    if f.SetFrameStrata then f:SetFrameStrata("MEDIUM") end
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f.deco = QG:Decorate(f, { scale = 0.3, title = "Leveling route", crest = false, titleFont = "QGLogPlaque",
                              titleColor = QG.COLORS.goldText })
    local fill = QG.SafeCreateTexture(f, nil, "BACKGROUND", nil, -6)
    fill:SetTexture(QG.MEDIA .. ((QG.INSET and QG.INSET.FILL) or "panel_fill"))
    fill:SetPoint("TOPLEFT", 6, -6); fill:SetPoint("BOTTOMRIGHT", -6, 6)
    f.fill = fill
    f.close = QG:LitaClose(f, 20, function() GD.HidePanel(true) end)
    f.close:SetPoint("TOPRIGHT", -10, -10)
    f.count = QG.CreateFontString(f, "OVERLAY", "QGSetHelp")
    f.count:SetPoint("TOPLEFT", 22, -44); f.count:SetWidth(W_ - 44); f.count:SetJustifyH("LEFT")
    f.count:SetTextColor(ICE[1], ICE[2], ICE[3])
    if f.count.SetWordWrap then f.count:SetWordWrap(false) end
    f.icon = QG.SafeCreateTexture(f, nil, "ARTWORK")
    f.icon:SetSize(28, 28); f.icon:SetPoint("TOPLEFT", 20, -64)
    f.title = QG.CreateFontString(f, "OVERLAY", "QGSetLabel")
    f.title:SetPoint("TOPLEFT", 56, -64); f.title:SetWidth(W_ - 56 - 22); f.title:SetJustifyH("LEFT")
    f.title:SetTextColor(1, 1, 1)
    if f.title.SetWordWrap then f.title:SetWordWrap(false) end
    f.detail = QG.CreateFontString(f, "OVERLAY", "QGSetHelp")
    f.detail:SetPoint("TOPLEFT", 56, -82); f.detail:SetWidth(W_ - 56 - 22); f.detail:SetJustifyH("LEFT")
    f.detail:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    if f.detail.SetWordWrap then f.detail:SetWordWrap(false) end
    f.advice = QG.CreateFontString(f, "OVERLAY", "QGSetHelp")
    f.advice:SetPoint("TOPLEFT", 22, -102); f.advice:SetWidth(W_ - 44); f.advice:SetJustifyH("LEFT")
    f.advice:SetTextColor(ICE[1], ICE[2], ICE[3])
    if f.advice.SetWordWrap then f.advice:SetWordWrap(true) end
    if f.advice.SetMaxLines then pcall(f.advice.SetMaxLines, f.advice, 3) end
    f.back = QG:LitaButton(f, "Back", BTN_W, BTN_H, function() GD.Back() end)
    f.back:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 18, BTN_PAD)
    f.skip = QG:LitaButton(f, "Skip", BTN_W, BTN_H, function() GD.Next() end)
    f.skip:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 18 + BTN_W + 8, BTN_PAD)
    -- 2.0.7: "Ask for help" on group / elite / dungeon steps (it only fills your chat box)
    f.help = QG:LitaButton(f, "Ask for help", GD.HELP_W, BTN_H, function()
        local HM = QG.HelpMsg
        if HM then HM.Ask(f.step) end
    end, "blue")
    f.help:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -18, BTN_PAD)
    f.help.tip = function(tt)
        QG.SafeTooltipSetText(tt, "Ask for help", GOLD[1], GOLD[2], GOLD[3])
        QG.SafeAddLine(tt, "Puts a ready-made message in your chat box. Pick a channel and press Enter to send it, or Escape.", ICE[1], ICE[2], ICE[3], true)
    end
    f.help:Hide()
    f.ticker = 0
    f:SetScript("OnUpdate", QG.GuardOnUpdate("Guide.lua:776", function(self, el)
        if not self.needsPoll then return end
        self.ticker = self.ticker + (el or 0)
        if self.ticker < 1 then return end
        self.ticker = 0
        QG.SafeCall(GD.Refresh)
    end))
    f:Hide()
    panel = f
    return f
end
GD._getPanel = getPanel
function GD._hearthPos() return HEARTH_X, HEARTH_Y end

-- Secure Hearth button (item: Hearthstone), anchored to the screen.
local function hearthPlace()
    if not hearthBtn then return end
    if inCombat() then pendingPlace = true; return end
    local p = GD.POS
    hearthBtn:ClearAllPoints()
    hearthBtn:SetPoint("TOPLEFT", UIParent, p[2], p[3] + HEARTH_X, p[4] + HEARTH_Y)
    pendingPlace = false
end

local function getHearth()
    if hearthBtn then return hearthBtn end
    if inCombat() then return nil end
    local b = CreateFrame("Button", "QuestingGateGuideHearth", UIParent, "SecureActionButtonTemplate")
    if b.SetFrameStrata then b:SetFrameStrata("MEDIUM") end
    b:SetFrameLevel(40)
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("type", "item")
    b:SetAttribute("item", "item:" .. GD.HEARTHSTONE)
    if QG.PaintLitaButton then
        QG:PaintLitaButton(b, "Hearth", BTN_H, "purple", { "Hearth" })
        -- same width as Back / Skip when the label fits (it does), so the row matches
        if (b._qgFixedW or 0) < BTN_W then b:SetSize(BTN_W, BTN_H); b._qgFixedW = BTN_W end
        HEARTH_X = GD.PANEL_W - 18 - (b._qgFixedW or BTN_W)
    else
        b:SetSize(BTN_W, BTN_H)
    end
    b:HookScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        QG.SafeTooltipSetText(GameTooltip, "Hearthstone", GOLD[1], GOLD[2], GOLD[3])
        local r = GD.Active()
        QG.SafeAddLine(GameTooltip, "Back to " .. ((r and r.bind) or "your inn") .. ". You click; the guide never uses it for you.", ICE[1], ICE[2], ICE[3], true)
        GameTooltip:Show()
    end)
    b:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    b:Hide()
    hearthBtn = b
    hearthPlace()
    return b
end
GD._getHearth = getHearth

function GD.SetHearthShown(on)
    on = on and true or false
    if inCombat() then pendingHearth = on; return false end
    local b = on and getHearth() or hearthBtn
    if b then if on then b:Show() else b:Hide() end end
    pendingHearth = nil
    return true
end

local userClosed = false
function GD.HidePanel(byUser)
    if byUser then userClosed = true end
    if panel then panel:Hide() end
    GD.SetHearthShown(false)
end

function GD.ShowPanel()
    if AG.IsBook() then QG.GuideViewer.Stop(); QG.GuideViewer.Hide() end
    userClosed = false
    GD.Refresh(true)
end

local lastLine
local function syncTracker()
    local line = GD.TrackerLine()
    if line ~= lastLine then
        lastLine = line
        if QG.RefreshTracker then QG:RefreshTracker() end
    end
end

-- "Northshire and Elwynn Forest", or for a 1-60 block "Redridge Mountains (levels 18-20)".
function GD.Where(s, r)
    local B = GD.Block(s)
    if B then return (zoneName(B.m) or cap1(B.town)) .. " (levels " .. tostring(B.levels) .. ")" end
    return (r and r.title) or ""
end

-- Fill the panel and arrow from the current step.
function GD.Refresh(force)
    local i, s = GD._fill(force)
    syncTracker()
    AG.Notify()
    return i, s
end

function GD._fill(force)
    if AG.IsBook() then
        GD.HidePanel(); GD.SyncArrow(nil)
        return nil
    end
    if QG._perf then QG._perf.guide = (QG._perf.guide or 0) + 1 end
    local r = GD.Active()
    if not r then
        if panel then panel:Hide() end
        GD.SetHearthShown(false)
        GD.SyncArrow(nil)
        return nil
    end
    local i, s = GD.Shown(r)
    GD.SyncArrow(s)
    local wantPanel = QG:Get("guidePanel") and not userClosed
    if not wantPanel then
        if panel then panel:Hide() end
        GD.SetHearthShown(false)
        return i, s
    end
    local f = getPanel()
    local n = GD.Count(r)
    if s then
        QG.SafeSetText(f.count, "Step " .. i .. " of " .. n .. "  ·  " .. GD.Where(s, r))
        if QG.FitText then QG.FitText(f.count, GD.PANEL_W - 44, 9) end
        local title, detail = GD.StepText(s, r)
        QG.SafeSetText(f.title, title or "")
        if QG.FitText then QG.FitText(f.title, GD.PANEL_W - 56 - 22, 10) end
        QG.SafeSetText(f.detail, detail or "")
        if QG.FitText then QG.FitText(f.detail, GD.PANEL_W - 56 - 22, 9) end
        local adv = GD.Advice(s)
        while #adv > 3 do table.remove(adv) end
        QG.SafeSetText(f.advice, table.concat(adv, "\n"))
        local tex, l, rr, t, b = GD.Icon(s)
        f.icon:SetTexture(tex); f.icon:SetTexCoord(l, rr, t, b); f.icon:Show()
    else
        QG.SafeSetText(f.count, "Route finished  ·  " .. r.title)
        QG.SafeSetText(f.title, "You have finished this route.")
        QG.SafeSetText(f.detail, "Well done. Turn the guide off in settings or pick another with /qg guide list.")
        QG.SafeSetText(f.advice, "")
        f.icon:Hide()
    end
    f.needsPoll = s ~= nil and (s.k == "H" or s.k == "G" or s.k == "F" or s.k == "L") or false
    f.step = s
    if not f:IsShown() then f:Show() end
    GD.SetHearthShown(s ~= nil and s.k == "H" and QG:Get("guideHearthButton"))
    local HM = QG.HelpMsg
    local wantHelp = s ~= nil and s.k ~= "H" and QG:Get("guideHelpButton") and HM and HM.StepNeedsHelp(s) or false
    if wantHelp then f.help:Show() else f.help:Hide() end
    return i, s
end

------------------------------------------------------------------------
-- Opt-in travel help (both off by default; never in combat)
------------------------------------------------------------------------
local flewFor, boundFor, bindPending
local flightPending, taxiEpoch, guideEpoch = nil, 0, 0
local taxiOpen, gossipConsumed = false, false
local function clock() return plainNum(GetTime and GetTime()) or 0 end
local function npcGUID() return plainStr(QG.SafeUnitGUID and QG.SafeUnitGUID("npc")) end
local function npcMatches(step, guid)
    local id = guid and tonumber(guid:match("^%a+%-%d+%-%d+%-%d+%-%d+%-(%d+)"))
    return step.n and id == tonumber(step.n)
end
local function travelState(kind, setting)
    if inCombat() or (QG.Paused and QG:Paused()) or not QG:Get(setting) then return nil end
    local a = AG.State()
    if not (a and a.step and a.step.k == kind) then return nil end
    a.key = a.source .. ":" .. a.route.key .. ":" .. tostring(a.index)
    return a
end
local function sameStep(a, ticket)
    return a and a.key == ticket.key and a.step == ticket.step and guideEpoch == ticket.epoch
end
local function cleanName(v)
    v = plainStr(v)
    return v and v:lower():gsub("^%s+", ""):gsub("%s+$", "")
end
local function destination(want)
    if not (NumTaxiNodes and TaxiNodeName and TaxiNodeGetType) then return nil end
    want = cleanName(want)
    if not want then return nil end
    local found, label
    for node = 1, math.min(plainNum(NumTaxiNodes()) or 0, 1000) do
        local name = plainStr(TaxiNodeName(node))
        local full = cleanName(name)
        -- A supplied town may match "Town, Zone", never a substring of another town.
        local town = full and cleanName(full:match("^([^,]+),") or full)
        if (full == want or town == want) and plainStr(TaxiNodeGetType(node)) == "REACHABLE" then
            if found then return nil end
            found, label = node, name
        end
    end
    return found, label
end
QG:On("GUIDE_STEP", function()
    guideEpoch = guideEpoch + 1
    flightPending, bindPending, flewFor, boundFor = nil, nil, nil, nil
end)
QG:RegisterEvent("TAXIMAP_CLOSED", function() taxiOpen = false; taxiEpoch = taxiEpoch + 1; flightPending = nil end)
function GD.OnTaxiMap()
    taxiEpoch = taxiEpoch + 1
    taxiOpen, flightPending = true, nil
    local a = travelState("F", "guideAutoFly")
    if not (a and a.step.to and TakeTaxiNode) then return false end
    local guid = npcGUID()
    if not guid or (a.step.n and not npcMatches(a.step, guid)) then return false end
    if flewFor == a.key and UnitOnTaxi and UnitOnTaxi("player") then return false end
    local node, name = destination(a.step.to)
    if not node then return false end
    local ticket = {key=a.key, step=a.step, epoch=guideEpoch, menu=taxiEpoch, guid=guid, node=node, name=name, expires=clock()+5}
    flightPending = ticket
    local function go()
        if flightPending ~= ticket then return end
        flightPending = nil
        local current = travelState("F", "guideAutoFly")
        if not sameStep(current, ticket) or not taxiOpen or taxiEpoch ~= ticket.menu or npcGUID() ~= ticket.guid or clock() > ticket.expires then return end
        local selected, label = destination(ticket.step.to)
        if selected ~= ticket.node or label ~= ticket.name then return end
        local ok, result = pcall(TakeTaxiNode, selected)
        if ok and result ~= false then
            flewFor = ticket.key
            QG:Print("flying to " .. ticket.name .. " (the selected guide's flight; travel help is on).")
        end
    end
    if QG.SafeAfter then QG.SafeAfter(GD.FLY_DELAY, go) else go() end
    return true
end

local INN_ICON = 132052
function GD.ConsumeTravelGossip()
    local used = gossipConsumed
    gossipConsumed = false
    return used
end
function GD.OnGossip()
    gossipConsumed = false
    bindPending = nil
    local a = travelState("B", "guideAutoBind")
    if not a then return false end
    local guid = npcGUID()
    -- Without a specific innkeeper ID there is no safe automatic choice.
    if not npcMatches(a.step, guid) then return false end
    if boundFor == a.key and a.step.town and GetBindLocation and cleanName(GetBindLocation()) == cleanName(a.step.town) then return false end
    if not (C_GossipInfo and C_GossipInfo.GetOptions and C_GossipInfo.SelectOption) then return false end
    local options = C_GossipInfo.GetOptions() or {}
    local choice
    for _, o in ipairs(options) do
        if o.gossipOptionID and (o.overrideIconID or o.icon) == INN_ICON then
            if choice then return false end
            choice = o.gossipOptionID
        end
    end
    if not choice then return false end
    local ticket = {key=a.key, step=a.step, epoch=guideEpoch, guid=guid, expires=clock()+15}
    bindPending, gossipConsumed = ticket, true
    local ok, result = pcall(C_GossipInfo.SelectOption, choice)
    if not ok or result == false then if bindPending == ticket then bindPending = nil end; return false end
    return true
end

function GD.OnConfirmBinder()
    local ticket = bindPending
    bindPending = nil
    if not ticket then return false end
    local a = travelState("B", "guideAutoBind")
    if not sameStep(a, ticket) or npcGUID() ~= ticket.guid or not npcMatches(ticket.step, ticket.guid) or clock() > ticket.expires then return false end
    local ok, result = false, false
    if type(rawget(_G, "ConfirmBinder")) == "function" then
        ok, result = pcall(ConfirmBinder)
    elseif C_PlayerInteractionManager and C_PlayerInteractionManager.ConfirmationInteraction and Enum and Enum.PlayerInteractionType then
        ok, result = pcall(C_PlayerInteractionManager.ConfirmationInteraction, Enum.PlayerInteractionType.Binder)
    end
    if ok and result ~= false then
        boundFor = ticket.key
        if StaticPopup_Hide then pcall(StaticPopup_Hide, "CONFIRM_BINDER") end
        QG:Print("hearthstone set to " .. (a.step.town or a.route.bind or "this inn") .. " (the selected guide's step; travel help is on).")
        return true
    end
    return false
end

------------------------------------------------------------------------
-- Slash: /qg guide [on|off|list|<route>|next|back|reset|show]
------------------------------------------------------------------------
function GD.Slash(arg)
    arg = (plainStr(arg) or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if arg == "on" then QG:Set("guideOn", true); GD.ShowPanel()
    elseif arg == "off" then QG:Set("guideOn", false); GD.HidePanel(); GD.SyncArrow(nil)
    elseif arg == "list" then
        local parts = {}
        for _, r in ipairs(GD.Routes()) do parts[#parts + 1] = r.key .. " (" .. r.title .. ", " .. r.faction .. ", levels " .. GD.Levels(r) .. ")" end
        QG:Print("routes: " .. table.concat(parts, "; ") .. ". Pick one with /qg guide <name>.")
        return parts
    elseif arg == "next" or arg == "skip" then GD.Next()
    elseif arg == "back" then GD.Back()
    elseif arg == "reset" then GD.Reset()
    elseif arg == "show" or arg == "" and GD.On() then GD.ShowPanel()
    elseif arg ~= "" and GD.ByKey(arg) then
        QG:Set("guideOn", true); GD.Select(arg); GD.ShowPanel()
    elseif arg ~= "" then QG:Print("no route called \"" .. arg .. "\". /qg guide list shows them.")
    end
    local r = GD.Active()
    if not r then QG:Print("leveling route: off. /qg guide on turns it on (it is optional)."); return nil end
    local i, s = GD.Shown(r)
    local title = s and GD.StepText(s, r)
    local line = "leveling route: " .. r.title .. ", step " .. tostring(math.min(i or 1, GD.Count(r))) .. " of " .. GD.Count(r) .. (title and (": " .. title) or ": finished") .. "."
    QG:Print(line)
    return line
end

------------------------------------------------------------------------
-- Events
------------------------------------------------------------------------
local queued = false
local function queue()
    if queued then return end
    queued = true
    local function run() queued = false; if GD.On() then QG.SafeCall(GD.Refresh) end end
    if QG.SafeAfter then QG.SafeAfter(0.25, run) else run() end
end
GD._queue = queue

for _, ev in ipairs({ "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED", "UNIT_QUEST_LOG_CHANGED", "QUEST_LOG_UPDATE",
                      "PLAYER_LEVEL_UP", "ZONE_CHANGED_NEW_AREA", "HEARTHSTONE_BOUND", "PLAYER_CONTROL_GAINED" }) do
    QG:RegisterEvent(ev, function()
        if not GD.On() then return end
        if ev == "QUEST_ACCEPTED" or ev == "QUEST_TURNED_IN" or ev == "PLAYER_LEVEL_UP" then GD.Unpin() end
        queue()
    end)
end
QG:RegisterEvent("PLAYER_ENTERING_WORLD", function() if GD.On() then queue() end end)
QG:RegisterEvent("TAXIMAP_OPENED", function() QG.SafeCall(GD.OnTaxiMap) end)
QG:RegisterEvent("GOSSIP_SHOW", function() QG.SafeCall(GD.OnGossip) end)
QG:RegisterEvent("CONFIRM_BINDER", function() QG.SafeCall(GD.OnConfirmBinder) end)
QG:RegisterEvent("PLAYER_REGEN_ENABLED", function()
    if pendingPlace then hearthPlace() end
    if pendingHearth ~= nil then GD.SetHearthShown(pendingHearth) end
end)
QG:On("SETTING_CHANGED", function(key)
    if type(key) ~= "string" then return end
    if key == "*" or key == "guideAutoFly" or key == "guideAutoBind" or key == "enabled" or key == "shiftPause" then
        flightPending, bindPending = nil, nil
    end
    if key == "*" or key:find("^guide") then
        questSetFor = nil
        if GD.On() then queue() else GD.HidePanel(); GD.SyncArrow(nil) end
        if key == "guideOn" and QG.Fire then QG:Fire("GUIDE_ACTIVITY_CHANGED") end
    end
end)
QG:On("READY", function() if GD.On() then queue() end end)

function GD._reset()
    flewFor, boundFor, bindPending, arrowKey, questSetFor, lastLine = nil, nil, nil, nil, nil, nil
    flightPending, taxiOpen = nil, false
    taxiEpoch, guideEpoch = taxiEpoch + 1, guideEpoch + 1
    pendingHearth, pendingPlace, userClosed, queued = nil, false, false, false
    if panel then panel:Hide() end
    if hearthBtn and not inCombat() then hearthBtn:Hide() end
end
function GD._pending() return pendingHearth, pendingPlace end
function GD._state() return { flewFor = flewFor, boundFor = boundFor, bindPending = bindPending, userClosed = userClosed } end
