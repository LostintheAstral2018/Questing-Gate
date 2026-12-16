-- Questing Gate - Party quests (2.0.0-beta.33).
-- Shows which party members share each quest in your log, with their
-- progress when we know it ("Also on: Amy 2/5").
--
-- Two sources:
--   1. Party members who also run Questing Gate send a short snapshot of
--      their quest log over the hidden addon channel (prefix QGPQ1). It is
--      sent only in a party, at most once every few seconds, and only when
--      their log actually changed (or when someone asks after joining).
--   2. Everyone else: the client's own UnitIsOnQuest(logIndex, unit),
--      which says "on this quest" without progress.
-- Nothing is ever read from chat text, and secret values are ignored.
-- Copyright (c) 2026 Lost in the Astral LLC. All rights reserved. See LICENSE.txt.
local _, QG = ...

local PQ = {}
QG.Party = PQ

local PREFIX = "QGPQ1"
local SEND_GAP = 4        -- seconds between our own snapshots
local MAX_LEN = 240       -- addon message payload limit is 255
local STALE = 600         -- forget a member's snapshot after 10 minutes

local queueHistory
local remote = {}         -- name -> { t = time, quests = { [id] = { {h, n, done}, ... } } }
local staging = {}        -- name -> partial snapshot being received
local lastSent, pending, lastSig = 0, false, nil
local registered = false
local retryNeeded = false
local HEARTBEAT = 240 -- renew unchanged data before the 600-second receiver expiry

local function now() return (GetTime and GetTime()) or 0 end
local function on() return QG:Get("trackerPartyProgress") end
-- 2.0.0: Performance "Share quest progress with your party" (on by default).
local function sync() return on() and QG:Get("perfPartySync") ~= false end

local function isSecret(v) return QG.IsSecret and QG.IsSecret(v) end

local function inParty()
    if IsInRaid and IsInRaid() then return false end
    if IsInGroup then
        local ok, g = pcall(IsInGroup)
        if ok and g then return true end
    end
    if GetNumPartyMembers then return (GetNumPartyMembers() or 0) > 0 end
    return false
end

local function shortName(n)
    if type(n) ~= "string" or isSecret(n) then return nil end
    return (n:match("^([^%-]+)")) or n
end

local function partyUnits()
    local out = {}
    for i = 1, 4 do
        local u = "party" .. i
        if UnitExists and QG.SV(UnitExists(u)) then out[#out + 1] = u end
    end
    return out
end

-- Keep realm identity; two players with the same short name are not the same sender.
local function canonical(name, realm)
    if type(name) ~= "string" or isSecret(name) or isSecret(realm) then return nil end
    local n, r = name:match("^([^%-]+)%-(.+)$")
    n = n or name
    r = r or realm
    if not r or r == "" then r = GetNormalizedRealmName and GetNormalizedRealmName() or GetRealmName and GetRealmName() end
    if type(r) ~= "string" or isSecret(r) or r == "" then return nil end
    return n:lower() .. "-" .. r:gsub("%s", ""):lower()
end
PQ.MemberKey = canonical

local function unitKey(unit)
    local api = UnitFullName or UnitName
    if api then
        local ok, name, realm = pcall(api, unit)
        if ok then return canonical(name, realm) end
    end
    return canonical(QG.SafeUnitName and QG.SafeUnitName(unit))
end
PQ.UnitKey = unitKey

local function roster()
    local current = {}
    for _, unit in ipairs(partyUnits()) do
        local key = unitKey(unit)
        if key then current[key] = true end
    end
    return current
end
local function prune()
    local current = roster()
    for key, value in pairs(staging) do
        if not current[key] or now() - value.t > 30 then staging[key] = nil end
    end
    for key, value in pairs(remote) do
        if not current[key] or now() - value.t >= STALE then remote[key] = nil end
    end
    return current
end

-- "Tough Condor Meat: 2/5" / "2/5 Tough Condor Meat" -> 2, 5
local function counts(text)
    if type(text) ~= "string" or isSecret(text) then return nil end
    local h, n = text:match("(%d+)%s*/%s*(%d+)")
    return tonumber(h), tonumber(n)
end
PQ.Counts = counts

------------------------------------------------------------------------
-- Sending
------------------------------------------------------------------------
-- New clients return an enum (Success = 0); older clients return a
-- boolean, no value, or a compatibility boolean followed by the enum.
local function accepted(ok, result, code, enum)
    if not ok or isSecret(result) or isSecret(code) then return false end
    if type(code) == "number" then result = code end
    if type(result) == "number" then return result == ((enum and enum.Success) or 0) end
    return result == nil or result == true
end
local function ensurePrefix()
    if registered then return true end
    local api = C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix or RegisterAddonMessagePrefix
    if not api then return false end
    local ok, result, code = pcall(api, PREFIX)
    registered = accepted(ok, result, code, Enum and Enum.RegisterAddonMessagePrefixResult)
    return registered
end
local function send(msg)
    local api = C_ChatInfo and C_ChatInfo.SendAddonMessage or SendAddonMessage
    if not api then return false end
    local ok, result, code = pcall(api, PREFIX, msg, "PARTY")
    return accepted(ok, result, code, Enum and Enum.SendAddonMessageResult)
end

-- id:h/n,h/n,d  (d = finished objective with no count)
local function snapshot()
    local parts = {}
    for _, id in ipairs((QG.QuestLogIds and QG.QuestLogIds()) or {}) do
        local objs = (QG.QuestObjectives and QG.QuestObjectives(id)) or {}
        local o = {}
        for _, obj in ipairs(objs) do
            local h, n = counts(obj.text)
            if h and n then o[#o + 1] = h .. "/" .. n
            else o[#o + 1] = obj.finished and "d" or "-" end
        end
        if QG.QuestIsComplete and QG.QuestIsComplete(id) then o = { "c" } end
        parts[#parts + 1] = tostring(id) .. ":" .. table.concat(o, ",")
    end
    return parts
end
PQ.Snapshot = snapshot

function PQ.SendNow(force)
    if not sync() or not inParty() then return false end
    if not ensurePrefix() then retryNeeded = true; return false end
    local parts = snapshot()
    local sig = table.concat(parts, ";")
    if not force and not retryNeeded and sig == lastSig and now() - lastSent < HEARTBEAT then return false end
    retryNeeded = true
    if not send("B") then return false end
    local buf = ""
    for _, p in ipairs(parts) do
        if #buf + #p + 1 > MAX_LEN then
            if not send("Q" .. buf) then return false end
            buf = ""
        end
        buf = (buf == "") and p or (buf .. ";" .. p)
    end
    if buf ~= "" and not send("Q" .. buf) then return false end
    -- Never commit a batch after any chunk failed; the next B replaces it.
    if not send("E") then return false end
    lastSig, lastSent, retryNeeded = sig, now(), false
    if queueHistory then queueHistory() end
    return true
end

-- Coalesce quest-log storms; never more than one snapshot per SEND_GAP.
function PQ.Queue(force)
    if pending or not sync() or not inParty() then return end
    pending = true
    local wait = math.max(1.5, SEND_GAP - (now() - lastSent))
    local function go() pending = false; PQ.SendNow(force) end
    if C_Timer and C_Timer.After then C_Timer.After(wait, go) else go() end
end

------------------------------------------------------------------------
-- Receiving
------------------------------------------------------------------------
local function parseInto(batch, payload)
    if payload == "" then return false end
    for entry in payload:gmatch("[^;]+") do
        local id, rest = entry:match("^(%d+):(.*)$")
        id = tonumber(id)
        if not id or id <= 0 or id > 2147483647 or #rest > 200 then return false end
        if batch.quests[id] then return false end
        batch.count = batch.count + 1
        if batch.count > 100 then return false end
        local objs, count = {}, 0
        for o in rest:gmatch("[^,]+") do
            count = count + 1
            if count > 32 then return false end
            local h, n = o:match("^(%d+)/(%d+)$")
            if h then
                h, n = tonumber(h), tonumber(n)
                if h > 1000000000 or n <= 0 or n > 1000000000 then return false end
                objs[#objs + 1] = {h = h, n = n, done = h >= n}
            elseif o == "d" then objs[#objs + 1] = {done = true}
            elseif o == "c" then objs.complete = true
            elseif o == "-" then objs[#objs + 1] = {done = false}
            else return false end
        end
        batch.quests[id] = objs
    end
    return true
end

-- H messages supplement a committed log snapshot. Report only IDs in
-- current party logs and only with explicit completion sharing enabled.
local historyPending, historyAt = false, -100
local function historyEnabled()
    return sync() and QG:Get("partyQuestHistory") and inParty()
end
local function absentState(id)
    local api = C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted or IsQuestFlaggedCompleted
    local inLog = C_QuestLog and C_QuestLog.IsOnQuest
    if not api or not inLog then return end
    local ok, active = pcall(inLog,id)
    if not ok or isSecret(active) or active ~= false then return end
    local read, done = pcall(api,id)
    if not read or isSecret(done) then return end
    if done == true then return "C" end
    if done == false then return "N" end
end
PQ.AbsentState = absentState
queueHistory = function()
    if historyPending or not historyEnabled() then return end
    historyPending = true
    local function flush()
        historyPending = false
        if not historyEnabled() or not ensurePrefix() then return end
        historyAt = now()
        prune()
        local seen, message, count = {}, "H", 0
        for _, peer in pairs(remote) do
            for id in pairs(peer.quests) do
                if not seen[id] then
                    if count >= 200 then return end
                    seen[id], count = true, count + 1
                    local status = absentState(id)
                    if status then
                        local token = status .. id .. ";"
                        if #message + #token > MAX_LEN then
                            if not send(message) then return end
                            message = "H"
                        end
                        message = message .. token
                    end
                end
            end
        end
        if #message > 1 then send(message) end
    end
    if C_Timer and C_Timer.After then C_Timer.After(math.max(.35,SEND_GAP-(now()-historyAt)),flush)
    elseif now()-historyAt >= SEND_GAP then flush() else historyPending=false end
end
local function receiveHistory(peer, body)
    if not peer or body == "" or not QG.QuestLogIds then return end
    local wanted, incoming, cursor = {}, {}, 1
    for _, id in ipairs(QG.QuestLogIds()) do wanted[id] = true end
    for start, status, value, finish in body:gmatch("()([CN])(%d+);()") do
        local id = tonumber(value)
        if start ~= cursor or not id or id < 1 or id > 2147483647 then return end
        cursor = finish
        if wanted[id] and not peer.quests[id] then incoming[id] = status end
    end
    if cursor ~= #body + 1 or not next(incoming) then return end
    peer.history = peer.history or {}
    for id, status in pairs(incoming) do peer.history[id] = status end
    return true
end

function PQ.OnMessage(prefix, msg, channel, sender)
    if isSecret(prefix) or isSecret(msg) or isSecret(sender) or isSecret(channel) then return end
    if prefix ~= PREFIX or channel ~= "PARTY" or not inParty() or not sync() then return end
    if type(msg) ~= "string" or #msg > 255 or #msg == 0 then return end
    local current = prune()
    local who = canonical(sender)
    if not who or not current[who] then return end
    local kind, body = msg:sub(1, 1), msg:sub(2)
    if kind == "H" and sync() then
        if receiveHistory(remote[who],body) then QG:Fire("PARTY_STATUS_CHANGED",who) end
    elseif kind == "R" and body == "" then
        PQ.Queue(true)
    elseif kind == "B" and body == "" then
        staging[who] = {t = now(), quests = {}, count = 0, chunks = 0}
    elseif kind == "Q" then
        local batch = staging[who]
        if not batch then return end
        batch.chunks = batch.chunks + 1
        if batch.chunks > 100 or not parseInto(batch, body) then staging[who] = nil end
    elseif kind == "E" and body == "" then
        local batch = staging[who]
        if not batch then return end
        remote[who] = {t = now(), quests = batch.quests}
        staging[who] = nil
        queueHistory()
        QG:Fire("PARTY_QUESTS_CHANGED", who)
    end
end

------------------------------------------------------------------------
-- Reading
------------------------------------------------------------------------
local function logIndexOf(id)
    if C_QuestLog and C_QuestLog.GetLogIndexForQuestID then
        local ok, i = pcall(C_QuestLog.GetLogIndexForQuestID, id)
        if ok and i and i > 0 then return i end
    end
    if GetQuestLogIndexByID then
        local ok, i = pcall(GetQuestLogIndexByID, id)
        if ok and i and i > 0 then return i end
    end
end

-- Planner-only view of current peers and their fresh snapshots. Callers
-- read these tables without changing or re-sending the reported state.
function PQ.PlanRoster(includeProgress)
    if not inParty() then return {} end
    local sharing = includeProgress ~= false and sync()
    if sharing then prune() end
    local members = {}
    for _, unit in ipairs(partyUnits()) do
        local key = unitKey(unit)
        local label = QG.SafeUnitName and QG.SafeUnitName(unit)
        local name = shortName(label) or ("Party member " .. unit:sub(6))
        local snapshot = sharing and key and remote[key]
        members[#members + 1] = { unit = unit, name = name, key = key, history = snapshot and snapshot.history, quests = snapshot and snapshot.quests or nil }
    end
    return members
end

function PQ.PlanNativeProgress(member, logIndex)
    if not on() or not logIndex or not UnitIsOnQuest then return false end
    local ok, value = pcall(UnitIsOnQuest, logIndex, member.unit)
    return ok and not isSecret(value) and (value == true or value == 1) or false
end

local function progressText(objs)
    if not objs then return nil end
    if objs.complete then return "done" end
    local bits, allDone, any = {}, true, false
    for _, o in ipairs(objs) do
        any = true
        if not o.done then allDone = false end
        if o.n and o.n > 1 and not o.done and #bits < 2 then bits[#bits + 1] = o.h .. "/" .. o.n end
    end
    if any and allDone then return "done" end
    if #bits > 0 then return table.concat(bits, ", ") end
    return nil
end
PQ.ProgressText = progressText

-- { { name = "Amy", progress = "2/5" | "done" | nil }, ... } for questID
function PQ.For(questID)
    local out = {}
    if not on() or not questID or not inParty() then return out end
    prune()
    local seen = {}
    local t = now()
    for _, u in ipairs(partyUnits()) do
        local name = shortName(QG.SafeUnitName and QG.SafeUnitName(u))
        local key = unitKey(u)
        if name and key and not seen[key] then
            local r = sync() and remote[key]
            if r and (t - r.t) < STALE then
                local objs = r.quests[questID]
                if objs then
                    seen[key] = true
                    out[#out + 1] = { name = name, progress = progressText(objs), synced = true }
                end
            else
                local idx = logIndexOf(questID)
                if idx and UnitIsOnQuest then
                    local ok, v = pcall(UnitIsOnQuest, idx, u)
                    if ok and not isSecret(v) and (v == true or v == 1) then
                        seen[key] = true
                        out[#out + 1] = { name = name }
                    end
                end
            end
        end
    end
    return out
end

-- "Also on: Amy 2/5, Bob" or nil
function PQ.Line(questID)
    local list = PQ.For(questID)
    if #list == 0 then return nil end
    local bits = {}
    for _, m in ipairs(list) do
        bits[#bits + 1] = m.progress and (m.name .. " " .. m.progress) or m.name
    end
    return "Also on: " .. table.concat(bits, ", ")
end

-- Party-chat blue (the game's party colour), never grey.
PQ.COLOR = { 0.67, 0.75, 1.00 }

-- Kept for older callers (Optional.lua used to stub this).
function QG.PartyQuestProgress(questID) return PQ.For(questID) end

function PQ.Status(member,id,index)
    local obj = member.quests and member.quests[id]
    if obj then
        if obj.complete then return "Ready to turn in" end
        local text = progressText(obj)
        if text == "done" then return "Objectives met" end
        return text and ("In progress · "..text) or "In progress"
    end
    if PQ.PlanNativeProgress(member,index) then return "In progress" end
    local state = member.history and member.history[id]
    if state == "C" then return "Completed" end
    if state == "N" then return "Not started" end
    return "Unknown"
end
function PQ.AddTooltip(tt,id)
    if not on() or not id then return end
    local list = PQ.PlanRoster()
    if #list == 0 then return end
    local names,index = {},logIndexOf(id)
    for _,m in ipairs(list) do names[m.name] = (names[m.name] or 0)+1 end
    QG.SafeAddLine(tt,"Party quests",1,.82,0)
    for _,m in ipairs(list) do
        local label = names[m.name]>1 and m.key or m.name
        QG.SafeAddLine(tt,label.."  ·  "..PQ.Status(m,id,index),.67,.8,1,true)
    end
end
QG:On("SETTING_CHANGED",function(k)
    if k=="trackerPartyProgress" or k=="partyQuestHistory" or k=="perfPartySync" or k=="*" then
        if not sync() then remote,staging={},{}
        elseif inParty() and ensurePrefix() then send("R"); PQ.Queue(true); queueHistory() end
    end
end)
function PQ._reset() retryNeeded = false; remote, staging, lastSent, pending, lastSig = {}, {}, 0, false, nil end
function PQ._remote() return remote end

------------------------------------------------------------------------
-- Events
------------------------------------------------------------------------
QG:RegisterEvent("CHAT_MSG_ADDON", function(prefix, msg, channel, sender)
    if not sync() then return end
    PQ.OnMessage(prefix, msg, channel, sender)
end)
QG:RegisterEvent("QUEST_LOG_UPDATE", function() if inParty() then PQ.Queue(false) end end)
QG:RegisterEvent("GROUP_ROSTER_UPDATE", function()
    if not inParty() then remote, staging = {}, {}; return end
    prune()
    if ensurePrefix() and sync() then send("R") end
    PQ.Queue(true)
end)
QG:RegisterEvent("UNIT_QUEST_LOG_CHANGED", function(unit)
    if type(unit) == "string" and not isSecret(unit) and unit:find("^party") then
        QG:Fire("PARTY_QUESTS_CHANGED", unit)
    end
end)
QG:On("LOGIN", function()
    ensurePrefix()
    if inParty() and sync() then send("R"); PQ.Queue(true) end
end)
QG:On("PARTY_QUESTS_CHANGED", function()
    if QG.RefreshTracker then QG:RefreshTracker() end
    if QG.RefreshQuestLogList then QG.RefreshQuestLogList() end
end)

-- A small maintenance tick renews unchanged snapshots and retries refused sends.
-- Queue rechecks membership and sharing preferences before sending anything.
if C_Timer and C_Timer.NewTicker then
    C_Timer.NewTicker(30, function()
        if retryNeeded or now() - lastSent >= HEARTBEAT then PQ.Queue(true) end
    end)
end
