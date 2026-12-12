-- Questing Gate - Quest progress/completion sounds (stock game kits) and
-- party chat for accept / progress / finish (1.6.0).
local _, QG = ...

-- Public Blizzard SOUNDKIT names. We look the number up on the client's own
-- SOUNDKIT table; numeric and string fallbacks are the well-known Classic
-- kit ids / names, used only when that table is missing.
local KITS = {
    accept   = { "IG_QUEST_LOG_OPEN",      882, "igQuestLogOpen" },
    progress = { "IG_QUEST_LIST_SELECT",   875, "igQuestListSelect" },
    complete = { "IG_QUEST_LIST_COMPLETE", 878, "igQuestListComplete" },
    turnin   = { "IG_QUEST_LIST_COMPLETE", 878, "igQuestListComplete" },
}

-- 2.0.0-beta.32: choice of quest-progress sound. Every option is a stock
-- game sound (public SOUNDKIT names, Classic ids as fallback). Accept,
-- complete and turn-in keep the game's quest sounds; "Off" silences all.
local SOUND_SETS = {
    quest = { label = "Game quest sound" },
    chime = { label = "Chime",       progress = { "MAP_PING",                       3175, nil } },
    bell  = { label = "Bell",        progress = { "READY_CHECK",                    8960, "ReadyCheck" } },
    click = { label = "Soft click",  progress = { "IG_MAINMENU_OPTION_CHECKBOX_ON", 856,  "igMainMenuOptionCheckBoxOn" } },
    coin  = { label = "Coins",       progress = { "LOOT_WINDOW_COIN_SOUND",         120,  "LOOTWINDOWCOINSOUND" } },
    off   = { label = "Off" },
}
local SOUND_ORDER = { "quest", "chime", "bell", "click", "coin", "off" }

local function currentSet()
    if QG:Get("questSounds") == false then return "off" end
    local k = QG:Get("questSoundSet") or "quest"
    if not SOUND_SETS[k] then k = "quest" end
    return k
end

local function playRow(row)
    if not row or not PlaySound then return end
    local id = (SOUNDKIT and row[1] and SOUNDKIT[row[1]]) or row[2]
    local ok = pcall(PlaySound, id, "SFX")
    if not ok and row[3] then pcall(PlaySound, row[3], "SFX") end
end

local lastPlay, lastPlayAt = nil, 0
local function play(which)
    local set = currentSet()
    if set == "off" then return end
    if not PlaySound then return end
    local now = (GetTime and GetTime()) or 0
    if which == lastPlay and (now - lastPlayAt) < 0.6 then return end
    lastPlay, lastPlayAt = which, now
    local row = KITS[which]
    if which == "progress" and SOUND_SETS[set].progress then row = SOUND_SETS[set].progress end
    playRow(row)
end

-- Settings: pick the next sound and play a sample of it.
local function cycleSet()
    local cur, idx = currentSet(), 1
    for i, k in ipairs(SOUND_ORDER) do if k == cur then idx = i end end
    local nxt = SOUND_ORDER[(idx % #SOUND_ORDER) + 1]
    QG:Set("questSoundSet", nxt)
    QG:Set("questSounds", nxt ~= "off")
    if nxt ~= "off" then playRow(SOUND_SETS[nxt].progress or KITS.progress) end
    return nxt
end

local lastParty, lastPartyAt = "", 0
local PARTY_GAP = 8

local function inParty()
    if IsInRaid and IsInRaid() then return false end
    if IsInGroup then return IsInGroup() and true or false end
    if GetNumPartyMembers then return (GetNumPartyMembers() or 0) > 0 end
    if GetNumGroupMembers then return (QG.SV(GetNumGroupMembers()) or 0) > 0 and not (IsInRaid and IsInRaid()) end
    return false
end

local function partySay(msg, throttle)
    if not QG:Get("partyChat") then return end
    if not inParty() then return end
    if type(msg) ~= "string" or msg == "" then return end
    if throttle then
        local now = (GetTime and GetTime()) or 0
        if msg == lastParty and (now - lastPartyAt) < PARTY_GAP then return end
        lastParty, lastPartyAt = msg, now
    end
    if SendChatMessage then pcall(SendChatMessage, msg, "PARTY") end
end

local function questName(id)
    if not id then return "a quest" end
    if QG.QuestTitle then
        local n = QG.QuestTitle(id)
        if n and n ~= "" then return n end
    end
    return "Quest " .. tostring(id)
end

-- Objective snapshots so we only announce a step when it actually finishes.
local snap, completed = {}, {}
local function snapshot(id)
    if not id then return end
    local objs = (QG.QuestObjectives and QG.QuestObjectives(id)) or {}
    if type(objs) ~= "table" then return end
    local s = {}
    for i, o in ipairs(objs) do
        s[i] = { finished = o.finished and true or false, text = o.text or "" }
    end
    snap[id] = s
end

local function diffObjectives(id)
    if not id then return end
    local prev = snap[id]
    snapshot(id)
    local now = snap[id]
    if not prev or not now then return end
    for i, o in ipairs(now) do
        local p = prev[i]
        if o.finished and (not p or not p.finished) then
            return o.text or "objective complete"
        end
    end
end

QG:RegisterEvent("QUEST_ACCEPTED", function(a, b)
    local qid = b or a
    if type(qid) ~= "number" then qid = a end
    if type(qid) ~= "number" then return end
    snapshot(qid)
    completed[qid] = false
    play("accept")
    partySay("Accepted: " .. questName(qid), false)
end)

QG:RegisterEvent("QUEST_TURNED_IN", function(qid)
    if type(qid) ~= "number" then return end
    snap[qid], completed[qid] = nil, nil
    play("turnin")
    partySay("Turned in: " .. questName(qid), false)
end)

local function updateQuest(qid)
    local finished = QG.QuestIsComplete and QG.QuestIsComplete(qid) and true or false
    local wasComplete = completed[qid]
    completed[qid] = finished
    if finished then
        snapshot(qid)
        if not wasComplete then
            play("complete")
            partySay("Ready to turn in: " .. questName(qid), true)
        end
        return
    end
    local text = diffObjectives(qid)
    if text then
        play("progress")
        partySay(questName(qid) .. ": " .. text, true)
    end
end
QG:RegisterEvent("QUEST_WATCH_UPDATE", function(qid)
    if type(qid) == "number" then updateQuest(qid) end
end)
QG:RegisterEvent("UNIT_QUEST_LOG_CHANGED", function(unit)
    if unit and unit ~= "player" then return end
    for qid in pairs(snap) do updateQuest(qid) end
end)

QG:RegisterEvent("PLAYER_LOGIN", function()
    -- seed snapshots so the first objective finish is detected
    local ids = QG.QuestLogIds and QG.QuestLogIds() or {}
    for _, id in ipairs(ids) do
        snapshot(id)
        completed[id] = QG.QuestIsComplete and QG.QuestIsComplete(id) and true or false
    end
end)

QG.Sounds = {
    Play = play, Party = partySay, Cycle = cycleSet, Current = currentSet,
    Label = function(k) return (SOUND_SETS[k or currentSet()] or SOUND_SETS.quest).label end,
    ORDER = SOUND_ORDER,
}
