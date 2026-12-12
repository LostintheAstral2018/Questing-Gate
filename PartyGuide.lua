-- Questing Gate - Party guide sharing and announcements (2.0.7, Week 21).
--
-- * Your current guide step goes to party members who also run Questing
--   Gate, over the hidden addon channel (prefix QGPG1), and theirs come to
--   you: "Kaelith: Do: The People's Militia" under your Guide line in the
--   tracker, and /qg party lists them. Only in a party (not a raid), only
--   when your step changes (at most once every few seconds).
-- * Optional: say "Reached level N!" in party chat when you level up (off
--   until you turn it on).
-- * The leveling report's Share button posts a one-line summary in party
--   chat when you press it.
--
-- What a member sends is numbers only (step number, count, kind, quest id,
-- level) plus a short route title; we check every field, ignore anything
-- else, drop colour / link codes from the title, and write the step in our
-- own words from your quest data. Secret values are skipped.
-- Copyright (c) 2026 Lost in the Astral LLC. All rights reserved. See LICENSE.txt.
local _, QG = ...

local PG = {}
QG.PartyGuide = PG

local PREFIX = "QGPG1"
PG.PREFIX = PREFIX
PG.SEND_GAP = 3
PG.STALE = 600
PG.MAX_SHOWN = 4

local remote = {}       -- name -> { t, i, n, k, q, lv, title }
local lastSent, pending, lastSig, registered = -100, false, nil, false
local announced = {}
local retryNeeded = false
local HEARTBEAT = 240 -- renew unchanged data before the 600-second receiver expiry

local function isSecret(v) return QG.IsSecret and QG.IsSecret(v) end
local function now() local t = GetTime and GetTime(); if isSecret(t) then return 0 end return tonumber(t) or 0 end
local function shareOn() return QG:Get("partyShareStep") and true or false end
local function showOn() return QG:Get("partyShowSteps") and true or false end

local function inParty()
    if IsInRaid and IsInRaid() then return false end
    if IsInGroup then
        local ok, g = pcall(IsInGroup)
        if ok and g and not isSecret(g) then return true end
    end
    if GetNumPartyMembers then return (tonumber(GetNumPartyMembers()) or 0) > 0 end
    return false
end
PG.InParty = inParty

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

------------------------------------------------------------------------
-- Our step, as numbers
------------------------------------------------------------------------
local KINDS = { A = 1, C = 1, T = 1, B = 1, H = 1, G = 1, L = 1, F = 1, D = 1, N = 1 }

function PG.Message()
    local a = QG.ActiveGuide and QG.ActiveGuide.State()
    if not a then return "S0" end
    local r, i, s, n = a.route, a.index, a.step, a.count
    local lv = tonumber(UnitLevel and QG.SV(UnitLevel("player"))) or 0
    local title = tostring(r.title or ""):gsub("[|;:%c]", ""):sub(1, 32)
    if not s then return "S" .. n .. ":" .. n .. ":E:0:" .. lv .. ":" .. title end
    return "S" .. i .. ":" .. n .. ":" .. s.k .. ":" .. (tonumber(s.q) or 0) .. ":" .. lv .. ":" .. title
end

function PG.SendNow(force)
    if not shareOn() or not inParty() then return false end
    if not ensurePrefix() then retryNeeded = true; return false end
    local msg = PG.Message()
    if not force and not retryNeeded and msg == lastSig and now() - lastSent < HEARTBEAT then return false end
    retryNeeded = true
    if not send(msg) then return false end
    lastSig, lastSent, retryNeeded = msg, now(), false
    return true
end

function PG.Queue(force)
    if pending or not shareOn() or not inParty() then return end
    pending = true
    local wait = math.max(0.5, PG.SEND_GAP - (now() - lastSent))
    local function go() pending = false; PG.SendNow(force) end
    if QG.SafeAfter then QG.SafeAfter(wait, go) else go() end
end

------------------------------------------------------------------------
-- Theirs
------------------------------------------------------------------------
function PG.Parse(body)
    if type(body) ~= "string" or #body > 120 then return nil end
    if body == "0" then return { off = true } end
    local i, n, k, q, lv, title = body:match("^(%d+):(%d+):(%a):(%d+):(%d+):?(.*)$")
    i, n, q, lv = tonumber(i), tonumber(n), tonumber(q), tonumber(lv)
    if not (i and n and k and q and lv) then return nil end
    if i < 1 or n < 1 or i > n or n > 10000 or lv > 80 or q > 999999 then return nil end
    if not (KINDS[k] or k == "E") then return nil end
    title = (title or ""):gsub("[|%c]", ""):sub(1, 32)
    return { i = i, n = n, k = k, q = (q > 0) and q or nil, lv = lv, title = title }
end

function PG.OnMessage(prefix, msg, channel, sender)
    if isSecret(prefix) or isSecret(msg) or isSecret(channel) or isSecret(sender) or prefix ~= PREFIX then return end
    if channel ~= "PARTY" or type(msg) ~= "string" or #msg > 255 then return end
    local party = QG.Party
    local who = party and party.MemberKey(sender)
    if not who or not inParty() or who == party.UnitKey("player") then return end
    local current
    for _, member in ipairs(party.PlanRoster(false)) do
        if member.key == who then current = true; break end
    end
    if not current then return end
    local kind, body = msg:sub(1, 1), msg:sub(2)
    if kind == "R" then
        PG.Queue(true)
    elseif kind == "S" then
        local st = PG.Parse(body)
        if not st then return end
        local old = remote[who]
        if old and (now() - old.t) < 0.5 then return end      -- one per member per half second
        if st.off then remote[who] = nil else st.t = now(); remote[who] = st end
        QG:Fire("PARTY_GUIDE_CHANGED", who)
    end
end

-- Our words for their step (quest names from your quest data).
function PG.StepWords(st)
    local q = st.q and QG.Data and QG.Data.GetQuest and QG.Data.GetQuest(st.q)
    local name = q and type(q.name) == "string" and not isSecret(q.name) and q.name or (st.q and QG.QuestTitle and QG.QuestTitle(st.q))
    local k = st.k
    if k == "A" then return name and ("Accept: " .. name) or "picking up a quest" end
    if k == "C" then return name and ("Do: " .. name) or "doing a quest" end
    if k == "T" then return name and ("Turn in: " .. name) or "handing in a quest" end
    if k == "B" then return "setting a hearthstone" end
    if k == "H" then return "hearthing" end
    if k == "F" then return "taking a flight" end
    if k == "G" then return "travelling" end
    if k == "L" then return "levelling up" end
    if k == "D" then return "a dungeon stop" end
    if k == "N" then return "a note in their guide" end
    if k == "E" then return "route finished" end
    return "on the route"
end

-- { { name, text, same = true if that quest is in your log too }, ... }
function PG.Lines()
    local out = {}
    if not (showOn() and inParty()) then return out end
    local t = now()
    for _, member in ipairs(QG.Party.PlanRoster(false)) do
        local st = member.key and remote[member.key]
        if st and (t - st.t) < PG.STALE and #out < PG.MAX_SHOWN then
            local same = st.q and QG.Data and QG.Data.InLog and QG.Data.InLog(st.q) and true or false
            out[#out + 1] = { name = member.name, text = PG.StepWords(st), same = same, i = st.i, n = st.n, lv = st.lv, title = st.title }
        end
    end
    return out
end

-- Match the full sender identity before using a shared guide step.
-- Guide steps are suggestions, never evidence of quest-log progress.
function PG.PlanStep(member)
    if not showOn() or not inParty() or not member.key then return nil end
    local st = remote[member.key]
    if not st or now() - st.t >= PG.STALE then return nil end
    if st.k == "A" or st.k == "C" or st.k == "T" then return st.q, st.k end
end

function PG.TrackerLines()
    local out = {}
    for _, l in ipairs(PG.Lines()) do
        out[#out + 1] = l.name .. ": " .. l.text .. (l.same and "  (you have it too)" or "")
    end
    return out
end

function PG.Report()
    local lines = PG.Lines()
    if not inParty() then QG:Print("party guide steps: join a party to see them.") return {} end
    if #lines == 0 then QG:Print("party guide steps: nobody in your party is sharing a Questing Gate guide step.") return {} end
    for _, l in ipairs(lines) do
        QG:Print(l.name .. " (level " .. l.lv .. "): step " .. l.i .. " of " .. l.n .. (l.title ~= "" and (" of " .. l.title) or "") .. ": " .. l.text .. ".")
    end
    return lines
end

------------------------------------------------------------------------
-- Announcements (you choose them)
------------------------------------------------------------------------
function PG.OnLevelUp(newLevel)
    if not QG:Get("partyAnnounceLevel") or not inParty() then return false end
    newLevel = tonumber((not isSecret(newLevel)) and newLevel or nil)
    if not newLevel or announced[newLevel] then return false end
    announced[newLevel] = true
    if SendChatMessage then pcall(SendChatMessage, "Reached level " .. newLevel .. "!", "PARTY") end
    return true
end

-- The leveling report's Share button: one line in party chat.
function PG.SayInParty(text)
    if type(text) ~= "string" or text == "" then return false end
    if not inParty() then QG:Print("join a party to share it.") return false end
    text = text:gsub("|", ""):sub(1, 250)
    if SendChatMessage then pcall(SendChatMessage, text, "PARTY") end
    return true
end

------------------------------------------------------------------------
-- Events
------------------------------------------------------------------------
QG:RegisterEvent("CHAT_MSG_ADDON", function(prefix, msg, channel, sender)
    if isSecret(prefix) or prefix ~= PREFIX then return end
    QG.SafeCall(PG.OnMessage, prefix, msg, channel, sender)
end)
QG:On("GUIDE_STEP", function() if inParty() then PG.Queue(false) end end)
QG:RegisterEvent("GROUP_ROSTER_UPDATE", function()
    if not inParty() then remote = {}; QG:Fire("PARTY_GUIDE_CHANGED"); return end
    local current = {}
    for _, member in ipairs(QG.Party.PlanRoster(false)) do if member.key then current[member.key] = true end end
    for key in pairs(remote) do if not current[key] then remote[key] = nil end end
    if ensurePrefix() and showOn() then send("R") end
    PG.Queue(true)
end)
QG:RegisterEvent("PLAYER_LEVEL_UP", function(n) QG.SafeCall(PG.OnLevelUp, n) end)
QG:On("LOGIN", function() ensurePrefix(); if inParty() then if showOn() then send("R") end; PG.Queue(true) end end)
QG:On("PARTY_GUIDE_CHANGED", function() if QG.RefreshTracker then QG:RefreshTracker() end end)
QG:On("SETTING_CHANGED", function(key)
    if key == "partyShareStep" then
        if shareOn() then PG.Queue(true) elseif inParty() and ensurePrefix() then if send("S0") then lastSig = "S0" end end
    elseif key == "partyShowSteps" then
        if QG.RefreshTracker then QG:RefreshTracker() end
    end
end)

function PG._reset() retryNeeded = false; remote, lastSent, pending, lastSig, announced = {}, -100, false, nil, {} end
function PG._remote() return remote end

-- A small maintenance tick renews unchanged snapshots and retries refused sends.
-- Queue rechecks membership and sharing preferences before sending anything.
if C_Timer and C_Timer.NewTicker then
    C_Timer.NewTicker(30, function()
        if retryNeeded or now() - lastSent >= HEARTBEAT then PG.Queue(true) end
    end)
end
