-- Questing Gate - Quest-chain view (2.0.0-beta.36).
-- Shows the chain a quest belongs to as steps: done / now / next / later.
-- Names only, never quest text, so nothing is spoiled. An optional hint
-- names a notable end reward ("Chain ends with a weapon reward") when the
-- database or your own earlier sightings know it. Unknown chains: nothing.
-- Built on demand (tooltips, details) and cached until your quests change.
-- Copyright (c) 2026 Lost in the Astral LLC. All rights reserved. See LICENSE.txt.
local _, QG = ...

local CH = {}
QG.Chain = CH

local MAX_WALK = 25        -- steps followed each way (cycle-safe)
local SHOW_BEFORE, SHOW_AFTER = 2, 5
CH.COLORS = {
    done = { 0.25, 0.85, 0.35 },
    current = { 1.00, 0.82, 0.00 },
    next = { 1, 1, 1 },
    later = { 0.82, 0.90, 1.00 },   -- metallic silver-blue, never grey
}
CH.COLORS.earlier = CH.COLORS.later
CH.LABEL = { earlier = "Earlier", done = "Done", current = "Now", next = "Next", later = "Later" }

local cache = {}
CH.builds = 0

local function plain(v)
    if v == nil or (QG.IsSecret and QG.IsSecret(v)) then return nil end
    return v
end

local function D() return QG.Data end

-- A quest fits this character: class, race and side.
local function fits(q)
    local Dd = D()
    if not q or not Dd then return false end
    local rc = tonumber(q.requiredClasses) or 0
    if rc > 0 and Dd.ClassMask and Dd.Band then
        local m = Dd.ClassMask()
        if m > 0 and Dd.Band(rc, m) == 0 then return false end
    end
    local rr = tonumber(q.requiredRaces) or 0
    if rr > 0 and Dd.RaceMask and Dd.Band then
        local m = Dd.RaceMask()
        if m > 0 and Dd.Band(rr, m) == 0 then return false end
    end
    if Dd.FactionOk and not Dd.FactionOk(q) then return false end
    return true
end

local function done(id) local Dd = D(); return Dd and Dd.IsQuestDone and Dd.IsQuestDone(id) or false end
local function inLog(id) local Dd = D(); return Dd and Dd.InLog and Dd.InLog(id) or false end

-- Pick one of several linked quests: one in your log, else one you did,
-- else the lowest id that fits you.
local function pick(ids, seen)
    local Dd = D()
    local best, rank
    local sorted = {}
    for _, id in ipairs(ids or {}) do
        id = tonumber(id)
        if id and id > 0 and not seen[id] then sorted[#sorted + 1] = id end
    end
    table.sort(sorted)
    for _, id in ipairs(sorted) do
        local q = Dd.GetQuest(id)
        if q and q.name and fits(q) then
            local r = inLog(id) and 1 or (done(id) and 2 or 3)
            if not rank or r < rank then best, rank = id, r end
        end
    end
    return best
end

local function prevIds(id, q)
    local Dd = D()
    local out = {}
    for _, v in ipairs(type(q.preQuestSingle) == "table" and q.preQuestSingle or {}) do out[#out + 1] = v end
    for _, v in ipairs(type(q.preQuestGroup) == "table" and q.preQuestGroup or {}) do out[#out + 1] = v end
    for _, v in ipairs((Dd.chainPrevOf and Dd.chainPrevOf[id]) or {}) do out[#out + 1] = v end
    return out
end
local function nextIds(id, q)
    local Dd = D()
    local out = {}
    if q.nextQuest and q.nextQuest ~= 0 then out[#out + 1] = q.nextQuest end
    for _, v in ipairs((Dd.chainNextOf and Dd.chainNextOf[id]) or {}) do out[#out + 1] = v end
    return out
end

-- Notable reward kind for an item: "weapon", "armor" or nil.
local function rewardKind(itemId)
    if not GetItemInfoInstant then return nil end
    local ok, _, _, _, equipLoc, _, classID = pcall(GetItemInfoInstant, itemId)
    if not ok then return nil end
    classID = tonumber(plain(classID))
    equipLoc = plain(equipLoc)
    if classID == 2 then return "weapon" end
    if classID == 4 and type(equipLoc) == "string" and equipLoc ~= "" and equipLoc ~= "INVTYPE_NON_EQUIP_IGNORE" then return "armor" end
    return nil
end

local function rewardItems(id)
    local list = {}
    local Dd = D()
    for _, iid in ipairs((Dd.QuestRewardItems and Dd.QuestRewardItems(id)) or {}) do list[#list + 1] = iid end
    local seen = rawget(_G, "QuestingGateDB") and QuestingGateDB.questRewards and QuestingGateDB.questRewards[id]
    for _, iid in ipairs(type(seen) == "table" and seen or {}) do list[#list + 1] = iid end
    return list
end

function CH.RewardHint(lastId)
    if not QG:Get("chainRewardHint") then return nil end
    local kind
    for _, iid in ipairs(rewardItems(lastId)) do
        local k = rewardKind(iid)
        if k == "weapon" then kind = k; break end
        kind = kind or k
    end
    if kind == "weapon" then return "Chain ends with a weapon reward" end
    if kind == "armor" then return "Chain ends with an armor reward" end
    return nil
end

-- { steps = { {id, name, status} }, index = n (current), total = n, hint } or nil
function CH.Build(qid)
    qid = tonumber(plain(qid))
    local Dd = D()
    if not qid or not Dd or not Dd.GetQuest or not QG:Get("questChain") then return nil end
    if Dd.IsReady and not Dd.IsReady() then return nil end
    if cache[qid] ~= nil then return cache[qid] or nil end
    CH.builds = CH.builds + 1
    local q = Dd.GetQuest(qid)
    if not q or not q.name then cache[qid] = false; return nil end
    local seen = { [qid] = true }
    local before, after = {}, {}
    local cur, cq = qid, q
    for _ = 1, MAX_WALK do
        local p = pick(prevIds(cur, cq), seen)
        if not p then break end
        seen[p] = true
        table.insert(before, 1, p)
        cur, cq = p, Dd.GetQuest(p)
        if not cq then break end
    end
    cur, cq = qid, q
    for _ = 1, MAX_WALK do
        local n = pick(nextIds(cur, cq), seen)
        if not n then break end
        seen[n] = true
        after[#after + 1] = n
        cur, cq = n, Dd.GetQuest(n)
        if not cq then break end
    end
    if #before + #after == 0 then cache[qid] = false; return nil end
    local steps = {}
    local function add(id, status)
        local e = Dd.GetQuest(id)
        local name = e and plain(e.name)
        if QG.AsText and name then name = QG.AsText(name) end
        steps[#steps + 1] = { id = id, name = (type(name) == "string" and name ~= "") and name or ("Quest " .. id), status = status }
    end
    for _, id in ipairs(before) do add(id, done(id) and "done" or "earlier") end
    add(qid, "current")
    local index = #steps
    local gotNext = false
    for _, id in ipairs(after) do
        if done(id) then add(id, "done")
        elseif not gotNext then add(id, "next"); gotNext = true
        else add(id, "later") end
    end
    local res = { steps = steps, index = index, total = #steps, hint = CH.RewardHint(steps[#steps].id) }
    cache[qid] = res
    return res
end

-- Lines to show: a window around the current step.
function CH.Lines(qid)
    local c = CH.Build(qid)
    if not c then return nil end
    local first = math.max(1, c.index - SHOW_BEFORE)
    local last = math.min(c.total, c.index + SHOW_AFTER)
    local out = { header = "Quest chain: step " .. c.index .. " of " .. c.total, rows = {}, hint = c.hint }
    if first > 1 then
        local allDone = true
        for i = 1, first - 1 do if c.steps[i].status ~= "done" then allDone = false; break end end
        out.rows[#out.rows + 1] = { text = (first - 1) .. " earlier step" .. ((first - 1) == 1 and "" or "s") .. (allDone and " done" or ""), status = allDone and "done" or "earlier" }
    end
    for i = first, last do
        local s = c.steps[i]
        out.rows[#out.rows + 1] = { text = CH.LABEL[s.status] .. ": " .. s.name, status = s.status, id = s.id }
    end
    if last < c.total then
        local more = c.total - last
        out.rows[#out.rows + 1] = { text = "and " .. more .. " more step" .. (more == 1 and "" or "s"), status = "later" }
    end
    return out
end

function CH.AddToTooltip(tt, qid)
    if not tt or not QG:Get("questChainTooltip") then return false end
    local L = CH.Lines(qid)
    if not L then return false end
    local G = CH.COLORS.current
    QG.SafeAddLine(tt, " ")
    QG.SafeAddLine(tt, L.header, G[1], G[2], G[3])
    for _, r in ipairs(L.rows) do
        local c = CH.COLORS[r.status] or CH.COLORS.later
        QG.SafeAddLine(tt, "  " .. r.text, c[1], c[2], c[3])
    end
    if L.hint then QG.SafeAddLine(tt, L.hint, G[1], G[2], G[3], true) end
    return true
end

function CH.Clear() wipe(cache) end
function CH._reset() wipe(cache); CH.builds = 0 end

-- Learn reward items when the game shows them (quest offer / hand-in).
local function learnRewards()
    if not GetQuestID then return end
    local ok, qid = pcall(GetQuestID)
    qid = ok and tonumber(plain(qid))
    if not qid or qid <= 0 or not GetQuestItemLink then return end
    local ids = {}
    for _, kind in ipairs({ "choice", "reward" }) do
        local nf = (kind == "choice") and GetNumQuestChoices or GetNumQuestRewards
        local okn, n = pcall(nf or function() return 0 end)
        n = okn and tonumber(plain(n)) or 0
        for i = 1, math.min(n, 10) do
            local okl, link = pcall(GetQuestItemLink, kind, i)
            link = okl and plain(link)
            local iid = type(link) == "string" and tonumber(link:match("item:(%d+)"))
            if iid then ids[#ids + 1] = iid end
        end
    end
    if #ids == 0 then return end
    QuestingGateDB = QuestingGateDB or {}
    QuestingGateDB.questRewards = QuestingGateDB.questRewards or {}
    QuestingGateDB.questRewards[qid] = ids
end
CH.LearnRewards = learnRewards

local function stale() wipe(cache) end
QG:RegisterEvent("QUEST_DETAIL", learnRewards)
QG:RegisterEvent("QUEST_COMPLETE", learnRewards)
for _, ev in ipairs({ "QUEST_TURNED_IN", "QUEST_ACCEPTED", "QUEST_REMOVED" }) do QG:RegisterEvent(ev, stale) end
QG:On("DATA_READY", stale)
QG:On("SETTING_CHANGED", function(key)
    if key == "questChain" or key == "chainRewardHint" or key == "*" then stale() end
end)
