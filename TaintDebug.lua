-- Questing Gate - file-scope blocked-action capture (1.6.3) and event
-- safety helper (1.6.4). FIRST file in every .toc, so this frame exists
-- before any other addon code runs, and so every later RegisterEvent
-- can go through QG.SafeRegisterEvent.
-- 2.0.0-beta.29: we no longer hook seterrorhandler. A global hook
-- puts our taint on every error path in the game (including
-- Blizzard's) and put TaintDebug.lua itself on the stack of the
-- "secret string value" error Scott saw at login. Errors from our
-- own handlers are captured with xpcall/pcall (QG.SafeCall, Core
-- OnEvent / Fire) and still saved to QuestingGateDB.debugErrors
-- for /qg errors. Saved errors from a previous addon version are
-- purged on load.
-- Copyright (c) 2026 Lost in the Astral LLC. All rights reserved. See LICENSE.txt.
local ADDON, QG = ...

local RED  = "|cffff2020"
local GOLD = "|cffD4AF37"

------------------------------------------------------------------------
-- 1.6.4: event denylist + IsEventValid. pcall does NOT stop the
-- ADDON_ACTION_FORBIDDEN popup, so we must not call Frame:RegisterEvent
-- at all on a forbidden or invalid event.
--
-- COMBAT_LOG_EVENT_UNFILTERED is valid on this client but forbidden for
-- addons (Midnight-era / Interface 16001). TaintDebug on 1.6.3 caught
-- "ADDON_ACTION_FORBIDDEN  func=Frame:RegisterEvent()  InCombatLockdown=false"
-- at login, which was our recorder registering that event.
------------------------------------------------------------------------
QG.FORBIDDEN_EVENTS = {
    COMBAT_LOG_EVENT_UNFILTERED = true,
    COMBAT_LOG_EVENT = true,
}

function QG.IsEventAllowed(event)
    if type(event) ~= "string" or event == "" then return false end
    if QG.FORBIDDEN_EVENTS[event] then return false end
    -- Any combat-log family event, including future names.
    if event:sub(1, 10) == "COMBAT_LOG" then return false end
    if C_EventUtils and C_EventUtils.IsEventValid then
        local ok, valid = pcall(C_EventUtils and C_EventUtils.IsEventValid, event)
        if ok and valid == false then return false end
    end
    return true
end

function QG.SafeRegisterEvent(frame, event)
    if not frame or type(frame.RegisterEvent) ~= "function" then return false end
    if not QG.IsEventAllowed(event) then return false end
    -- pcall does not stop an ADDON_ACTION_FORBIDDEN popup, which is why
    -- the denylist runs first. pcall here only swallows a Lua error if
    -- this client has no such event (C_EventUtils missing or stale).
    local ok = pcall(frame.RegisterEvent, frame, event)
    return ok and true or false
end

------------------------------------------------------------------------
-- Blocked-action capture. Only prints a red line when something is
-- actually blocked. Login "debug:" InCombatLockdown lines are gone
-- (they were chat spam); lockdown is still stored silently in SV.
------------------------------------------------------------------------
local buf, chatBuf = {}, {}
local loginLock = {}
local pewNoted = false

local function chatRed(msg)
    local line = GOLD .. "Questing Gate|r " .. RED .. msg .. "|r"
    local f = DEFAULT_CHAT_FRAME or _G.ChatFrame1
    if f and f.AddMessage then
        pcall(f.AddMessage, f, line)
    else
        chatBuf[#chatBuf + 1] = line
    end
end

local function flushChat()
    local f = DEFAULT_CHAT_FRAME or _G.ChatFrame1
    if not f or not f.AddMessage then return end
    for i = 1, #chatBuf do
        pcall(f.AddMessage, f, chatBuf[i])
    end
    for i = #chatBuf, 1, -1 do chatBuf[i] = nil end
end

local function flushDB()
    local db = _G.QuestingGateDB
    if type(db) ~= "table" then return end
    db.debugBlocked = db.debugBlocked or {}
    db.debugLoginLockdown = db.debugLoginLockdown or {}
    for i = 1, #buf do
        db.debugBlocked[#db.debugBlocked + 1] = buf[i]
    end
    for i = #buf, 1, -1 do buf[i] = nil end
    for k, v in pairs(loginLock) do
        db.debugLoginLockdown[k] = v
    end
    while #db.debugBlocked > 50 do table.remove(db.debugBlocked, 1) end
end

local function record(event, addon, func, extra)
    local entry = {
        t = (time and time()) or 0,
        event = tostring(event or ""),
        addon = tostring(addon or ""),
        func = tostring(func or ""),
        extra = extra ~= nil and tostring(extra) or nil,
        inCombat = not not (InCombatLockdown and InCombatLockdown()),
    }
    -- Preserve a bounded call trace even when the client reports UNKNOWN().
    -- This is diagnostic evidence, not proof that the recorder caused it.
    if type(debugstack) == "function" then
        local ok, trace = pcall(debugstack, 2, 16, 0)
        if ok and type(trace) == "string" then entry.stack = trace:sub(1, 6000) end
    end
    local line = "blocked action: " .. entry.event .. "  func=" .. entry.func
    if entry.addon ~= "" then line = line .. "  addon=" .. entry.addon end
    line = line .. "  InCombatLockdown=" .. tostring(entry.inCombat)
    chatRed(line)
    buf[#buf + 1] = entry
    flushDB()
end

local function noteLock(event)
    -- Silent: no chat. Stored so we can still answer lockdown-at-login
    -- from SavedVariables if we ever need to.
    loginLock[event] = not not (InCombatLockdown and InCombatLockdown())
    flushDB()
end

-- Created at file scope, before any other Questing Gate file runs.
local f = CreateFrame("Frame", "QuestingGateBlockedCapture")
QG.SafeRegisterEvent(f, "ADDON_ACTION_BLOCKED")
QG.SafeRegisterEvent(f, "ADDON_ACTION_FORBIDDEN")
QG.SafeRegisterEvent(f, "ADDON_LOADED")
QG.SafeRegisterEvent(f, "PLAYER_LOGIN")
QG.SafeRegisterEvent(f, "PLAYER_ENTERING_WORLD")
f:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
        record(event, ...)
        return
    end
    if event == "ADDON_LOADED" then
        local name = ...
        if name == "QuestingGate" or name == ADDON then
            if type(_G.QuestingGateDB) ~= "table" then
                _G.QuestingGateDB = {}
            end
            noteLock("ADDON_LOADED")
            if QG.PurgeOldDebugErrors then QG.PurgeOldDebugErrors() end
            if QG.FlushDebugErrors then QG.FlushDebugErrors() end
        end
        return
    end
    if event == "PLAYER_LOGIN" then
        flushChat()
        noteLock("PLAYER_LOGIN")
        return
    end
    if event == "PLAYER_ENTERING_WORLD" then
        if pewNoted then return end
        pewNoted = true
        flushChat()
        noteLock("PLAYER_ENTERING_WORLD")
    end
end)


------------------------------------------------------------------------
-- 2.0.0-beta.29: RecordDebugError / PrintDebugErrors / NoteUncaughtOnce
-- for /qg errors. Callers (QG.SafeCall, Core OnEvent and Fire) wrap
-- our handlers with xpcall/pcall. There is no global seterrorhandler.
------------------------------------------------------------------------
local errBuf = {}
local sessionCounts = {}  -- kind\0msg -> times seen this session

local function fromOurFiles(msg, stack)
    -- Attribute by the error MESSAGE only (WoW prefixes it with the
    -- file and line that failed). Our addon name is unique — "Questie"
    -- / "QuestieDB" do not contain it. Do not use the stack: this hook
    -- itself lives in TaintDebug.lua, so every stack would look like
    -- "ours" and we would wrongly save other addons' errors.
    if type(msg) == "string" and msg:find("QuestingGate", 1, true) then
        return true
    end
    return false
end

local function nowStr()
    if date then
        local ok, s = pcall(date, "%Y-%m-%d %H:%M:%S")
        if ok and type(s) == "string" then return s end
    end
    if time then return tostring(time()) end
    return "?"
end

function QG.FlushDebugErrors()
    local db = _G.QuestingGateDB
    if type(db) ~= "table" then return end
    db.debugErrors = db.debugErrors or {}
    for i = 1, #errBuf do
        db.debugErrors[#db.debugErrors + 1] = errBuf[i]
    end
    for i = #errBuf, 1, -1 do errBuf[i] = nil end
    while #db.debugErrors > 20 do table.remove(db.debugErrors, 1) end
end

-- Drop SavedVariables errors recorded under a previous addon version
-- so a 1.7.4 SetHighlightTexture line is not reprinted at login on 2.x.
-- This-session errBuf is kept (those already carry the current version).
function QG.PurgeOldDebugErrors()
    local db = _G.QuestingGateDB
    if type(db) ~= "table" then return end
    local ver = tostring(QG.VERSION or "?")
    if db.debugErrorVersion ~= ver then
        db.debugErrors = {}
        db.debugErrorVersion = ver
    end
end

-- Returns true the first time this (kind, msg) is seen this session,
-- false on repeats (the stored entry's count is bumped).
function QG.RecordDebugError(msg, stack, kind)
    local raw = tostring(msg or "")
    if raw:find("no GetMapPOIs", 1, true) then
        return false
    end
    local entry = {
        msg = raw,
        stack = tostring(stack or ""),
        kind = kind or "lua",
        version = tostring(QG.VERSION or "?"),
        time = nowStr(),
        count = 1,
    }
    local key = entry.kind .. "\0" .. entry.msg
    if sessionCounts[key] then
        sessionCounts[key] = sessionCounts[key] + 1
        local db = _G.QuestingGateDB
        local list = errBuf
        if type(db) == "table" and type(db.debugErrors) == "table" and #db.debugErrors > 0 then
            list = db.debugErrors
        end
        for i = #list, 1, -1 do
            local e = list[i]
            if e and e.kind == entry.kind and e.msg == entry.msg then
                e.count = sessionCounts[key]
                break
            end
        end
        return false
    end
    sessionCounts[key] = 1
    errBuf[#errBuf + 1] = entry
    QG.FlushDebugErrors()
    return true
end

local function sayGold(s)
    if QG.Print then
        QG:Print(s)
    else
        local line = GOLD .. "Questing Gate|r " .. tostring(s)
        local f = DEFAULT_CHAT_FRAME or _G.ChatFrame1
        if f and f.AddMessage then
            pcall(f.AddMessage, f, line)
        else
            print(line)
        end
    end
end

-- At most one short summary in chat for uncaught errors this session.
-- NoteInitError already prints a specific "failed to start" line and
-- sets QG._errorSummaryPrinted, so we do not double up.
function QG.NoteUncaughtOnce()
    if QG._errorSummaryPrinted then return end
    QG._errorSummaryPrinted = true
    sayGold("something went wrong. Type |cffffffff/qg errors|r for details.")
end

function QG.PrintDebugErrors()
    QG.FlushDebugErrors()
    local db = _G.QuestingGateDB
    local list = (type(db) == "table" and db.debugErrors) or {}
    local n = #list
    local function say(s)
        if QG.Print then QG:Print(s) else sayGold(s) end
    end
    if n == 0 then
        say("no captured Lua errors from Questing Gate.")
        return
    end
    say(tostring(n) .. " captured error(s) from Questing Gate (most recent last):")
    local from = n - 9
    if from < 1 then from = 1 end
    for i = from, n do
        local e = list[i]
        local line = (e.time or "") .. "  v" .. (e.version or "?") .. "  [" .. (e.kind or "lua") .. "]  " .. (e.msg or "")
        if type(e.count) == "number" and e.count > 1 then
            line = line .. "  (x" .. tostring(e.count) .. ")"
        end
        if QG.PrintRed then QG:PrintRed(line) else chatRed(line) end
        if e.stack and e.stack ~= "" and e.kind == "lua" then
            -- One short stack line so /qg errors is readable.
            local first = e.stack:match("([^\n]+)")
            if first then say("    " .. first) end
        end
    end
end

-- 2.0.0-beta.29: no seterrorhandler. fromOurFiles is kept for
-- diagnostics that want to attribute a message, but we never
-- install a global hook.
