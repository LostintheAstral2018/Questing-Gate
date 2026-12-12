-- Questing Gate - Escort-quest warning (2.0.0-beta.37).
-- Escort / follow / protect quests get one clear gold note:
--     "Escort quest: stay close, it fails if the NPC dies; bring a group if needed"
-- in chat when you accept the quest, in the quest details, and as a short
-- line in the tracker. We only say it when the quest database (its finish
-- event text or objective text) or the game's own objective text names an
-- escort. Unknown quests: nothing is shown. English wording is matched.
-- Copyright (c) 2026 Lost in the Astral LLC. All rights reserved. See LICENSE.txt.
local _, QG = ...

local ES = {}
QG.Escort = ES

ES.TEXT = "Escort quest: stay close, it fails if the NPC dies; bring a group if needed"
ES.SHORT = "Escort: stay close, it fails if the NPC dies"

local cache = {}
ES.checks = 0

local function plain(v)
    if v == nil or (QG.IsSecret and QG.IsSecret(v)) then return nil end
    return v
end

-- Phrases that mean "keep this NPC alive and with you".
local PATTERNS = {
    "escort",
    "accompany",
    "to safety",
    "safely to",
    "safely out",
    "safely back",
    "keep .- alive",
    "protect .- while",
    "protect .- as ",
    "protect .- during",
    "protect .- on ",
}

function ES.TextSaysEscort(text)
    text = plain(text)
    if type(text) ~= "string" or text == "" then return false end
    local low = text:lower()
    for _, p in ipairs(PATTERNS) do
        if low:find(p) then return true end
    end
    return false
end

local function texts(q)
    local out = {}
    if not q then return out end
    local te = q.triggerEnd
    if type(te) == "table" then out[#out + 1] = te[1] elseif type(te) == "string" then out[#out + 1] = te end
    local ot = q.objectivesText
    if type(ot) == "table" then for _, s in ipairs(ot) do out[#out + 1] = s end
    elseif type(ot) == "string" then out[#out + 1] = ot end
    return out
end

local function gameTexts(qid)
    local out = {}
    if C_QuestLog and C_QuestLog.GetQuestObjectives then
        local ok, objs = pcall(C_QuestLog.GetQuestObjectives, qid)
        if ok and type(objs) == "table" then
            for _, o in ipairs(objs) do
                if type(o) == "table" then out[#out + 1] = plain(o.text) end
            end
        end
    end
    return out
end

-- true when we know it is an escort, nil when unknown (never "maybe").
function ES.IsEscort(qid, extraText)
    qid = tonumber(plain(qid))
    if not QG:Get("escortWarning") then return nil end
    if extraText and ES.TextSaysEscort(extraText) then
        if qid then cache[qid] = true end
        return true
    end
    if not qid then return nil end
    if cache[qid] ~= nil then return cache[qid] or nil end
    ES.checks = ES.checks + 1
    local D = QG.Data
    local q = D and D.GetQuest and D.GetQuest(qid)
    local hit = false
    for _, s in ipairs(texts(q)) do if ES.TextSaysEscort(s) then hit = true; break end end
    if not hit then
        for _, s in ipairs(gameTexts(qid)) do if ES.TextSaysEscort(s) then hit = true; break end end
    end
    -- Only remember a "no" once the database is ready, so an early miss
    -- does not hide the note for the whole session.
    if hit or not (D and D.IsReady) or D.IsReady() then cache[qid] = hit end
    return hit or nil
end

function ES.Clear() wipe(cache) end
function ES._reset() wipe(cache); ES.checks = 0 end

-- What the quest offer said (shown before accepting).
local offered = {}
QG:RegisterEvent("QUEST_DETAIL", function()
    if not (GetQuestID and GetObjectiveText) then return end
    local ok, qid = pcall(GetQuestID)
    qid = ok and tonumber(plain(qid))
    local ok2, txt = pcall(GetObjectiveText)
    if qid and qid > 0 and ok2 then offered[qid] = plain(txt) end
end)

-- One chat note per quest per character, when you take it.
function ES.OnAccepted(a, b)
    local qid = tonumber(plain(b)) or tonumber(plain(a))
    if not qid or not QG:Get("escortWarning") then return false end
    if not ES.IsEscort(qid, offered[qid]) then return false end
    local c = rawget(_G, "QuestingGateCharDB")
    if type(c) == "table" then
        c.escortTold = type(c.escortTold) == "table" and c.escortTold or {}
        if c.escortTold[qid] then return false end
        c.escortTold[qid] = true
    end
    local G = (QG.COLORS and QG.COLORS.goldText) or { 1, 0.82, 0 }
    local hex = string.format("|cff%02x%02x%02x", G[1] * 255, G[2] * 255, G[3] * 255)
    if QG.Print then QG:Print(hex .. ES.TEXT .. "|r") end
    return true
end
QG:RegisterEvent("QUEST_ACCEPTED", ES.OnAccepted)
QG:On("DATA_READY", function() wipe(cache) end)
QG:On("SETTING_CHANGED", function(key)
    if key == "escortWarning" or key == "*" then
        if QG.RefreshTracker then QG:RefreshTracker() end
    end
end)
