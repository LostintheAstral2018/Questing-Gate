-- Questing Gate - Experience on every quest (2.0.0-beta.32).
-- Learns how much XP each quest in your log gives and remembers it per
-- character, so the Quest Log and the tracker can show it, warn when a
-- hand-in would level you, and flag quests that have gone low-level.
--
-- Performance: nothing runs on a timer while idle. The log is only
-- re-scanned when its quest IDs change, on level-up, or on
-- login, and then only for quests we do not know yet, a few per frame,
-- never in combat. A scan restores whatever quest was selected before.
local _, QG = ...

local X = {}
QG.QuestXP = X

local SCAN_DEBOUNCE, SCAN_STEP, PER_STEP = 1.0, 0.10, 3

local function plainNum(v)
    if v == nil or (QG.IsSecret and QG.IsSecret(v)) then return nil end
    return tonumber(v)
end

local function playerLevel()
    return plainNum(UnitLevel and QG.SV(UnitLevel("player"))) or 1
end

local function maxLevel()
    local m = GetMaxPlayerLevel and plainNum(select(2, pcall(GetMaxPlayerLevel)))
    return m or plainNum(rawget(_G, "MAX_PLAYER_LEVEL")) or 60
end

local function store()
    local db = rawget(_G, "QuestingGateCharDB")
    if type(db) ~= "table" then return nil end
    if type(db.questXP) ~= "table" then db.questXP = {} end
    return db.questXP
end

-- Remember one quest's XP at the current level. Zero is a real answer
-- (no XP); secrets and junk are ignored.
function X.Note(qid, xp)
    qid, xp = plainNum(qid), plainNum(xp)
    if not qid or qid <= 0 or not xp or xp < 0 then return end
    local s = store(); if not s then return end
    local lvl = playerLevel()
    local old = s[qid]
    if old and old.xp == xp and old.lvl == lvl then return end
    s[qid] = { xp = math.floor(xp + 0.5), lvl = lvl }
    X.changed = true
end

-- XP for a quest at your current level, or nil if not known yet.
function X.Get(qid)
    qid = plainNum(qid); if not qid then return nil end
    local s = store(); if not s then return nil end
    local e = s[qid]
    if type(e) ~= "table" or e.lvl ~= playerLevel() then return nil end
    return e.xp
end

local function commas(n)
    local s = tostring(math.floor(n + 0.5))
    local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    if out:sub(1, 1) == "," then out = out:sub(2) end
    return out
end
X.Commas = commas

-- "Low level" uses the game's own green range, the same rule as the
-- metallic-silver title colour.
function X.IsLowLevel(questLevel)
    questLevel = plainNum(questLevel)
    if not questLevel or questLevel <= 0 then return false end
    local green = (GetQuestGreenRange and plainNum(select(2, pcall(GetQuestGreenRange)))) or 8
    return (playerLevel() - questLevel) > green
end

function X.WouldLevel(xp)
    xp = plainNum(xp)
    if not xp or xp <= 0 then return false end
    if playerLevel() >= maxLevel() then return false end
    local cur = plainNum(UnitXP and QG.SV(UnitXP("player")))
    local need = plainNum(UnitXPMax and QG.SV(UnitXPMax("player")))
    if not cur or not need or need <= 0 then return false end
    return cur + xp >= need
end

-- Colours follow the art rules: bright gold for the XP figure and the
-- level-up note, metallic ice-silver for low level. Never grey.
X.GOLD = { 1.00, 0.82, 0.00 }
X.LEVEL = { 1.00, 0.93, 0.45 }
X.SILVER = QG.COLORS and QG.COLORS.trivial or { 0.82, 0.90, 1.00 }

-- One short line for a quest, or nil when nothing to show.
-- Returns text, {r,g,b}, kind ("levelup" | "low" | nil)
function X.Line(qid, questLevel)
    if not QG:Get("showQuestXP") and not QG:Get("xpWarnings") then return nil end
    if playerLevel() >= maxLevel() then return nil end
    local xp = X.Get(qid)
    local parts, col, kind = {}, X.GOLD, nil
    if QG:Get("showQuestXP") and xp and xp > 0 then parts[#parts + 1] = commas(xp) .. " XP" end
    if QG:Get("xpWarnings") then
        if xp and X.WouldLevel(xp) then
            parts[#parts + 1] = "Turn-in levels you up!"; col, kind = X.LEVEL, "levelup"
        elseif X.IsLowLevel(questLevel) then
            parts[#parts + 1] = "Low level: reduced XP"; col, kind = X.SILVER, "low"
        end
    end
    if #parts == 0 then return nil end
    return table.concat(parts, "  -  "), col, kind
end

------------------------------------------------------------------------
-- Learning XP
------------------------------------------------------------------------
local function notifyChanged()
    if not X.changed then return end
    X.changed = false
    if QG.RefreshTracker then QG:RefreshTracker() end
    -- The Quest Log listens for this and only redraws while it is open.
    QG:Fire("QUEST_XP_UPDATED")
end

-- Quest NPC dialogs: the offered / completed quest is on screen.
local function fromDialog()
    local qid = GetQuestID and plainNum(select(2, pcall(GetQuestID)))
    local xp = GetRewardXP and plainNum(select(2, pcall(GetRewardXP)))
    if qid and xp then X.Note(qid, xp); notifyChanged() end
end
QG:RegisterEvent("QUEST_DETAIL", fromDialog)
QG:RegisterEvent("QUEST_COMPLETE", fromDialog)

-- Background fill for log quests we do not know yet.
local function selected()
    if C_QuestLog and C_QuestLog.GetSelectedQuest then
        local ok, v = pcall(C_QuestLog.GetSelectedQuest); if ok then return "id", v end
    end
    if GetQuestLogSelection then
        local ok, v = pcall(GetQuestLogSelection); if ok then return "index", v end
    end
end

local function select_(kind, v)
    if v == nil then return end
    if kind == "id" and C_QuestLog and C_QuestLog.SetSelectedQuest then pcall(C_QuestLog.SetSelectedQuest, v)
    elseif kind == "index" and SelectQuestLogEntry then pcall(SelectQuestLogEntry, v) end
end

local function readXP(qid)
    if C_QuestLog and C_QuestLog.SetSelectedQuest then
        pcall(C_QuestLog.SetSelectedQuest, qid)
    elseif SelectQuestLogEntry and QG.QuestLogIndex then
        local idx = QG.QuestLogIndex(qid); if not idx then return nil end
        pcall(SelectQuestLogEntry, idx)
    end
    if not GetQuestLogRewardXP then return nil end
    local ok, v = pcall(GetQuestLogRewardXP, qid)
    return ok and plainNum(v) or nil
end

local queue, scanning, scanTimer, lastStamp, forcePending = {}, false, nil, nil, false
local function busy()
    if InCombatLockdown and InCombatLockdown() then return true end
    -- Do not touch the selection under the stock quest log while it is open.
    local native = rawget(_G, "QuestLogFrame")
    if native and native.IsShown and native:IsShown() then return true end
    return false
end

local step
step = function()
    scanning = false
    if busy() then return end -- resumes on the next log change / combat end
    local kind, prev = selected()
    local n = 0
    while #queue > 0 and n < PER_STEP do
        local qid = table.remove(queue)
        if X.Get(qid) == nil then
            local xp = readXP(qid)
            if xp then X.Note(qid, xp) end
            n = n + 1
        end
    end
    select_(kind, prev)
    X.scans = (X.scans or 0) + n
    if #queue > 0 and C_Timer and C_Timer.After then
        scanning = true; C_Timer.After(SCAN_STEP, step)
    else
        notifyChanged()
    end
end

local function plan(force)
    scanTimer = nil
    if not (QG:Get("showQuestXP") or QG:Get("xpWarnings")) then return end
    if playerLevel() >= maxLevel() then return end
    -- Progress counters are irrelevant to rewards. Read quest IDs once;
    -- a turn-in and an accept can replace IDs without changing the count.
    local ids = {}
    for _, qid in ipairs((QG.QuestLogIds and QG.QuestLogIds()) or {}) do
        qid = plainNum(qid)
        if qid and qid > 0 then ids[#ids + 1] = qid end
    end
    local stamp = table.concat(ids, ",")
    if not force and stamp == lastStamp and #queue == 0 then return end
    lastStamp = stamp
    queue = {}
    for _, qid in ipairs(ids) do
        if X.Get(qid) == nil then queue[#queue + 1] = qid end
    end
    if #queue > 0 and not scanning then
        scanning = true
        if C_Timer and C_Timer.After then C_Timer.After(0, step) else step() end
    end
end

local function schedule(force)
    -- Don't drop a level-up/login refresh behind an ordinary log event.
    forcePending = forcePending or force
    if scanTimer then return end
    local function run()
        local refresh = forcePending
        forcePending = false
        plan(refresh)
    end
    if C_Timer and C_Timer.NewTimer then
        scanTimer = C_Timer.NewTimer(SCAN_DEBOUNCE, run)
    elseif C_Timer and C_Timer.After then
        scanTimer = true; C_Timer.After(SCAN_DEBOUNCE, run)
    else
        run()
    end
end
X.Schedule = schedule
X.ScanNow = function() plan(true) end

QG:RegisterEvent("QUEST_LOG_UPDATE", function() schedule(false) end)
QG:RegisterEvent("QUEST_ACCEPTED", function() schedule(true) end)
QG:RegisterEvent("PLAYER_ENTERING_WORLD", function() schedule(true) end)
QG:RegisterEvent("PLAYER_REGEN_ENABLED", function() if #queue > 0 then schedule(true) end end)
QG:RegisterEvent("PLAYER_LEVEL_UP", function()
    -- XP values change with level; forget them and relearn.
    local s = store(); if s then for k in pairs(s) do s[k] = nil end end
    schedule(true)
end)
QG:RegisterEvent("QUEST_TURNED_IN", function(qid)
    qid = plainNum(qid)
    local s = store(); if s and qid then s[qid] = nil end
end)
-- Your XP bar moving can flip "levels you up"; redraw only, no scan.
local xpTimer
QG:RegisterEvent("PLAYER_XP_UPDATE", function()
    if xpTimer or not QG:Get("xpWarnings") then return end
    xpTimer = true
    local function go() xpTimer = nil; X.changed = true; notifyChanged() end
    if C_Timer and C_Timer.After then C_Timer.After(1.0, go) else go() end
end)

QG:On("SETTING_CHANGED", function(key)
    if key == "showQuestXP" or key == "xpWarnings" or key == "*" then
        X.changed = true; notifyChanged(); schedule(true)
    end
end)
