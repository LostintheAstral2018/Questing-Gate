-- 2.0.8.9: automatic raid marking retired; use native manual markers.
-- Questing Gate - Raid marks on quest targets (2.0.3, Week 15).
-- When you mouse over or target a mob or NPC that one of your quests still
-- needs, it gets your chosen raid mark (a star by default), so you and your
-- group can see it. Only when your group allows it:
--   * solo: always (only you see it)
--   * in a party: when you lead it, or when you switch on "Mark in parties"
--   * in a raid: when you are the leader or an assistant
--   * never in battlegrounds or arenas
-- Never: rares (RareScanner handles those), players, dead or already
-- marked units, and never in combat. Marking is not targeting: nothing is
-- targeted for you. Setting: questRaidMarks.
-- Copyright (c) 2026 Lost in the Astral LLC. All rights reserved. See LICENSE.txt.
local _, QG = ...

local RM = {}
QG.RaidMarks = RM

RM.marks = 0              -- marks placed (tests)
RM.ICONS = { "Star", "Circle", "Diamond", "Triangle", "Moon", "Square", "Cross", "Skull" }

local function plain(v)
    if v == nil or (QG.IsSecret and QG.IsSecret(v)) then return nil end
    return v
end
local function call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b = pcall(fn, ...)
    if not ok then return nil end
    return plain(a), plain(b)
end
local function inCombat() return InCombatLockdown and InCombatLockdown() and true or false end

function RM.On() return false end
function RM.Icon()
    local i = math.floor(tonumber(QG:Get("raidMarkIcon")) or 1)
    if i < 1 or i > 8 then i = 1 end
    return i
end

-- Does the group let you mark? (reason text for the settings / tests)
function RM.Allowed()
    local inInst, kind = call(rawget(_G, "IsInInstance"))
    if inInst and (kind == "pvp" or kind == "arena") then return false, "battleground" end
    local raid = call(rawget(_G, "IsInRaid"))
    if raid then
        if QG.SV(call(rawget(_G, "UnitIsGroupLeader"), "player")) then return true, "raid leader" end
        if QG.SV(call(rawget(_G, "UnitIsGroupAssistant"), "player")) then return true, "raid assistant" end
        if call(rawget(_G, "IsEveryoneAssistant")) then return true, "everyone is assistant" end
        return false, "raid (not leader or assistant)"
    end
    local group = call(rawget(_G, "IsInGroup"))
    if group then
        if QG.SV(call(rawget(_G, "UnitIsGroupLeader"), "player")) then return true, "party leader" end
        if QG:Get("raidMarksInParty") then return true, "party (allowed in settings)" end
        return false, "party (not leader)"
    end
    return true, "solo"
end

------------------------------------------------------------------------
-- Which NPCs your quests still need (kill / talk / loot from)
------------------------------------------------------------------------
RM.need = nil
function RM.Needed()
    if RM.need then return RM.need end
    local D = QG.Data
    local need = {}
    if D and D.GetQuest and QG.QuestLogIds then
        for _, qid in ipairs(QG.QuestLogIds() or {}) do
            local q = D.GetQuest(qid)
            if q and not (D.QuestReadyToTurnIn and D.QuestReadyToTurnIn(qid)) then
                for _, o in ipairs(q.objectives or {}) do
                    local fin = false
                    if D.ObjectiveState then
                        local ok, _, f = pcall(D.ObjectiveState, qid, o)
                        fin = ok and f and true or false
                    end
                    -- the game line naming this mob / item wins over the
                    -- quest-wide guess (see Target.GameLine)
                    local function done(name)
                        local TG = QG.Target
                        if TG and TG.GameLine then
                            local t, f = TG.GameLine(qid, name)
                            if t then return f end
                        end
                        return fin
                    end
                    if o.kind == "npc" then
                        for _, nid in ipairs(o.ids or { o.id }) do
                            local n = nid and D.GetNpc(nid)
                            if n and not done(QG.AsText and QG.AsText(n.name) or n.name) then need[tonumber(nid)] = qid end
                        end
                    elseif o.kind == "item" then
                        local it = D.GetItem(o.id)
                        if it and not done(QG.AsText and QG.AsText(it.name) or it.name) then
                            for _, nid in ipairs(it.npcDrops or {}) do need[tonumber(nid)] = need[tonumber(nid)] or qid end
                        end
                    end
                end
            end
        end
    end
    RM.need = need
    return need
end

local function npcId(unit)
    local guid = QG.SafeUnitGUID and QG.SafeUnitGUID(unit)
    if type(guid) ~= "string" then return nil end
    local P = QG.Providers
    if P and P.NpcIdFromGuid then return tonumber(P.NpcIdFromGuid(guid)) end
    local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)")
    if kind == "Creature" or kind == "Vehicle" then return tonumber(id) end
    return nil
end
RM._npcId = npcId

local RARE = { rare = true, rareelite = true, worldboss = true }

-- Why a unit would not be marked (nil = mark it).
function RM.Skip(unit)
    if not RM.On() then return "off" end
    if inCombat() then return "combat" end
    if not QG.SV(call(rawget(_G, "UnitExists"), unit)) then return "none" end
    if QG.SV(call(rawget(_G, "UnitIsPlayer"), unit)) then return "player" end
    if QG.SV(call(rawget(_G, "UnitIsDead"), unit)) then return "dead" end
    local cls = QG.SV(call(rawget(_G, "UnitClassification"), unit))
    if cls and RARE[cls] then return "rare" end
    if QG.SV(call(rawget(_G, "GetRaidTargetIndex"), unit)) then return "marked" end
    local id = npcId(unit)
    if not id or not RM.Needed()[id] then return "not needed" end
    local ok, why = RM.Allowed()
    if not ok then return "group: " .. why end
    return nil, id
end

-- Automatic SetRaidTarget calls are restricted on the current client,
-- including outside combat. Do not probe the call with pcall: the game
-- can show a forbidden-action dialog without throwing a Lua error.
function RM.Try(unit)
    return false, "use the game's target-marker menu or key bindings"
end

QG:RegisterEvent("QUEST_LOG_UPDATE", function() RM.need = nil end)
QG:On("DATA_READY", function() RM.need = nil end)

function RM._reset() RM.need, RM.marks = nil, 0 end
