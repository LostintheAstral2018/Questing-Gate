-- Questing Gate - Class-quest reminder (2.0.0-beta.36).
-- When you reach a level where a quest for your class opens up (from the
-- quest database), one short chat line and a tracker line say where to
-- start it. Each quest is announced once, ever; right-click the tracker
-- line to dismiss, or just pick the quest up. The option turns it off.
-- Copyright (c) 2026 Lost in the Astral LLC. All rights reserved. See LICENSE.txt.
local _, QG = ...

local CQ = {}
QG.ClassQuests = CQ

local function plainNum(v)
    if v == nil or (QG.IsSecret and QG.IsSecret(v)) then return nil end
    return tonumber(v)
end
local function level() return plainNum(UnitLevel and QG.SV(UnitLevel("player"))) or 1 end

-- Browse recorded class quests independently of the reminder preference.
function CQ.Reference(readyOnly, unlocksOnly)
    local data = QG.Data
    if not data or not data.indexed then return nil end
    local entries = {}
    local playerLevel = level()
    for _, id in ipairs(data.classQuests or {}) do
        local unlock = unlocksOnly and QG.ClassUnlocks and QG.ClassUnlocks[id]
        local quest = (not unlocksOnly or unlock) and data.GetQuest(id)
        local eligible = quest and data.GuideQuestEligible(quest, true)
        local verifiedUnlock = unlock and eligible == true and plainNum(quest.requiredClasses) == unlock.classMask
        if quest and quest.hidden ~= true and quest.hidden ~= 1
            and ((not unlocksOnly and eligible ~= false) or verifiedUnlock) then
            local minimum = plainNum(quest.requiredLevel)
            local maximum = plainNum(quest.requiredMaxLevel)
            local status
            if data.InLog(id) then
                status = "In your log"
            elseif data.IsQuestDone(id) and not data.IsRepeatable(quest) then
                status = "Completed"
            elseif data.IsAvailable(quest, true) then
                status = "Available"
            elseif minimum and minimum > playerLevel then
                status = "Level " .. minimum
            elseif maximum and maximum > 0 and maximum < playerLevel then
                status = "Past level limit"
            else
                status = "Requirements unmet"
            end
            if not readyOnly or status == "Available" or status == "In your log" then
                entries[#entries + 1] = {
                    id = id, kind = "quest", minimum = minimum, classStatus = status,
                    unlock = verifiedUnlock and unlock.title or nil,
                }
            end
        end
    end
    table.sort(entries, function(a, b)
        local aLevel, bLevel = a.minimum or 0, b.minimum or 0
        if aLevel ~= bLevel then return aLevel < bLevel end
        return a.id < b.id
    end)
    return entries
end

local function db()
    local c = rawget(_G, "QuestingGateCharDB")
    if type(c) ~= "table" then return nil end
    c.classQuests = type(c.classQuests) == "table" and c.classQuests or {}
    local d = c.classQuests
    d.told = type(d.told) == "table" and d.told or {}
    d.pending = type(d.pending) == "table" and d.pending or {}
    return d
end

-- Class quests that open at a level in (fromLevel, toLevel] and you can take now.
function CQ.Opened(fromLevel, toLevel)
    local D = QG.Data
    local out = {}
    if not D or not D.indexed or not D.classQuests then return out end
    for _, qid in ipairs(D.classQuests) do
        local q = D.GetQuest(qid)
        local req = q and (tonumber(q.requiredLevel) or tonumber(q.level))
        if req and req > fromLevel and req <= toLevel and D.IsAvailable(q) then
            out[#out + 1] = qid
        end
    end
    table.sort(out)
    return out
end

-- Where to start: "Name, Zone" (and the spot for the arrow).
function CQ.Where(qid)
    local D = QG.Data
    local g = D and D.QuestGiverSpot and D.QuestGiverSpot(qid)
    if not g then return nil end
    local name = (QG.AsText and g.name and QG.AsText(g.name)) or g.name
    local zone = (QG.AsText and g.zone and QG.AsText(g.zone)) or g.zone
    if type(name) ~= "string" or name == "" then name = nil end
    if type(zone) ~= "string" or zone == "" then zone = nil end
    return { name = name, zone = zone, mapID = g.mapID, x = g.x, y = g.y,
        text = (name and zone and (name .. ", " .. zone)) or name or zone }
end

function CQ.Title(qid)
    local q = QG.Data and QG.Data.GetQuest(qid)
    local n = q and q.name
    if QG.AsText and n then n = QG.AsText(n) end
    return (type(n) == "string" and n ~= "") and n or ("Quest " .. qid)
end

-- Drop pending quests you have picked up, finished, or can no longer take.
local function prune(d)
    local D = QG.Data
    local keep = {}
    for _, qid in ipairs(d.pending) do
        if D and not D.InLog(qid) and not D.IsQuestDone(qid) then keep[#keep + 1] = qid end
    end
    d.pending = keep
end

function CQ.Pending()
    if not QG:Get("classQuestReminder") then return nil end
    local d = db(); if not d then return nil end
    prune(d)
    return d.pending[1], #d.pending
end

function CQ.TrackerLine()
    local qid, n = CQ.Pending()
    if not qid then return nil end
    local w = CQ.Where(qid)
    return "Class quest: " .. CQ.Title(qid) .. (w and w.text and (" (" .. w.text .. ")") or "")
        .. ((n or 1) > 1 and ("  +" .. (n - 1) .. " more") or "")
end

-- Check after a level-up (and once when the database is ready).
function CQ.Check(lvl)
    lvl = plainNum(lvl) or level()
    if not QG:Get("classQuestReminder") then return 0 end
    local d = db(); if not d then return 0 end
    local D = QG.Data
    if not D or not D.indexed then return 0 end
    -- Revisit eligible quests: prerequisites can unlock without a level-up.
    -- On first use quietly baseline already-available older quests to avoid backlog spam.
    local first = d.lastLevel == nil
    local fresh = {}
    for _, qid in ipairs(CQ.Opened(-1, lvl)) do
        if not d.told[qid] then
            local q = D.GetQuest(qid)
            local req = q and (tonumber(q.requiredLevel) or tonumber(q.level))
            d.told[qid] = true
            if not (first and req and req < lvl) then fresh[#fresh + 1] = qid end
        end
    end
    d.lastLevel = lvl
    if #fresh == 0 then return 0 end
    for _, qid in ipairs(fresh) do d.pending[#d.pending + 1] = qid end
    if QG.Print then
        local w = CQ.Where(fresh[1])
        QG:Print("a class quest is ready: " .. CQ.Title(fresh[1])
            .. (w and w.text and (". Start it with " .. w.text) or "")
            .. (#fresh > 1 and (" (+" .. (#fresh - 1) .. " more)") or "")
            .. ". Right-click the tracker line to dismiss.")
    end
    if QG.RefreshTracker then QG:RefreshTracker() end
    return #fresh
end

function CQ.Dismiss()
    local d = db(); if not d then return end
    d.pending = {}
    if QG.RefreshTracker then QG:RefreshTracker() end
end

function CQ.PointArrow()
    local qid = CQ.Pending()
    local w = qid and CQ.Where(qid)
    if w and w.mapID and QG.Way and QG.Way.Set then QG.Way.Set(w.mapID, w.x, w.y, CQ.Title(qid)) end
end

QG:RegisterEvent("PLAYER_LEVEL_UP", function(newLevel)
    local lvl = plainNum(newLevel)
    if QG.SafeAfter then QG.SafeAfter(2.0, function() CQ.Check(lvl) end) else CQ.Check(lvl) end
end)
QG:RegisterEvent("QUEST_TURNED_IN", function()
    if QG.SafeAfter then QG.SafeAfter(0.5, function() CQ.Check() end) else CQ.Check() end
end)
local checkedOnce = false
QG:On("DATA_READY", function()
    if checkedOnce then return end
    checkedOnce = true
    CQ.Check()
end)
QG:RegisterEvent("QUEST_ACCEPTED", function()
    local d = db()
    if d and #d.pending > 0 and QG.RefreshTracker then QG:RefreshTracker() end
end)
QG:On("SETTING_CHANGED", function(key)
    if key == "classQuestReminder" or key == "*" then
        CQ.Check()
        if QG.RefreshTracker then QG:RefreshTracker() end
    end
end)
function CQ._reset() checkedOnce = false end
