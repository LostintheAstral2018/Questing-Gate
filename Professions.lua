-- Questing Gate - Profession reminder (2.0.2, Week 13).
-- For each profession you know:
--   * when you can train the next rank (Journeyman, Expert, Artisan), one
--     chat note naming the nearest trainer who teaches it
--   * at the rank cap but too low a level: when the next rank opens
--   * First Aid, Fishing and Cooking ranks that come from a book or a
--     quest say so instead of sending you to a trainer
--   * profession quests from the quest database you can take now
-- A gold "Profession:" line under your quests while a rank is waiting.
-- Left-click: arrow to the trainer. Right-click: hide it until the next
-- rank. Guide only: nothing is trained, bought or opened by this file.
-- Copyright (c) 2026 Lost in the Astral LLC. All rights reserved. See LICENSE.txt.
local _, QG = ...

local P = {}
QG.Prof = P

local function plain(v)
    if v == nil or (QG.IsSecret and QG.IsSecret(v)) then return nil end
    return v
end
local function plainNum(v) return tonumber(plain(v)) end
local function plainStr(v) v = plain(v); return type(v) == "string" and v ~= "" and v or nil end
local function level() return plainNum(UnitLevel and QG.SV(UnitLevel("player"))) or 1 end
local function inCombat() return InCombatLockdown and InCombatLockdown() and true or false end

-- Classic skill lines.
P.SKILL = {
    Alchemy = 171, Blacksmithing = 164, Enchanting = 333, Engineering = 202,
    Herbalism = 182, Leatherworking = 165, Mining = 186, Skinning = 393,
    Tailoring = 197, Cooking = 185, ["First Aid"] = 129, Fishing = 356,
}
P.NAME = {}
for n, id in pairs(P.SKILL) do P.NAME[id] = n end

-- Words in a trainer's title that mean "teaches this profession".
P.STEMS = {
    [171] = { "alchemist", "alchemy" }, [164] = { "blacksmith" },
    [333] = { "enchant" }, [202] = { "engineer" }, [182] = { "herbalis", "herbalism" },
    [165] = { "leatherwork" }, [186] = { "miner", "mining" }, [393] = { "skinner", "skinning" },
    [197] = { "tailor" }, [185] = { "cook", "chef" }, [129] = { "first aid", "physician", "trauma surgeon" },
    [356] = { "fisherman", "fishing" },
}
local NOT_TRAINER = { "suppl", "vendor", "merchant", "goods" }
-- Specialization trainers (Shadoweave, Gnome Engineer, Armor Crafter ...)
-- teach a specialty, not the next rank.
local SPECIALTY = { "shadoweave", "mooncloth", "spellfire", "gnome", "goblin", "dragonscale",
    "elemental leather", "tribal", "armor crafter", "weapon crafter", "armorsmith", "weaponsmith",
    "hammersmith", "swordsmith", "axesmith", "transmut", "elixir", "potion master" }

-- Ranks: cap, skill needed to learn the next one, level needed.
P.RANKS = {
    { name = "Apprentice", cap = 75,  skill = 0,   level = 5 },
    { name = "Journeyman", cap = 150, skill = 50,  level = 10 },
    { name = "Expert",     cap = 225, skill = 125, level = 20 },
    { name = "Artisan",    cap = 300, skill = 200, level = 35 },
}

-- Ranks that are not taught by an ordinary trainer.
P.SPECIAL = {
    [129] = { [3] = { how = "book", what = "Expert First Aid - Under Wraps", from = "a First Aid trainer or Alliance/Horde supply vendor" },
              [4] = { how = "quest", what = "Triage", from = "Doctor Gustaf VanHowzen (Theramore) or Doctor Gregory Victor (Arathi Highlands)" } },
    [356] = { [3] = { how = "book", what = "Expert Fishing - The Bass and You", from = "Old Man Heming in Booty Bay" },
              [4] = { how = "quest", what = "Nat Pagle, Angler Extreme", from = "Nat Pagle (Dustwallow Marsh)" } },
    [185] = { [3] = { how = "book", what = "Expert Cookbook", from = "Shandrina (Ashenvale) or Wulmort Jinglepocket (Ironforge)" },
              [4] = { how = "trainer", what = nil, from = "Dirge Quikcleave in Gadgetzan" } },
}

function P.On() return QG:Get("professionReminder") and true or false end

------------------------------------------------------------------------
-- What you know
------------------------------------------------------------------------
local function rankIndex(maxRank)
    for i, r in ipairs(P.RANKS) do if maxRank <= r.cap then return i end end
    return #P.RANKS
end

-- { {id, name, rank, max, tier}, ... } — professions only, secret-safe.
function P.Known()
    local out, seen, complete = {}, {}, false
    local function add(name, rank, maxRank, skillId)
        name, rank, maxRank = plainStr(name), plainNum(rank), plainNum(maxRank)
        local id = plainNum(skillId) or (name and P.SKILL[name])
        if not id or seen[id] or not rank or not maxRank or maxRank <= 0 then return end
        seen[id] = true
        out[#out + 1] = {id = id, name = name or P.NAME[id], rank = rank, max = maxRank, tier = rankIndex(maxRank)}
    end
    local num, info = rawget(_G, "GetNumSkillLines"), rawget(_G, "GetSkillLineInfo")
    if num and info then
        local ok, value = pcall(num)
        local n = ok and plainNum(value)
        if n and n >= 0 and n % 1 == 0 then
            local locale = GetLocale and GetLocale() or "enUS"
            complete = n <= 80 and (n == 0 or locale == "enUS" or locale == "enGB")
            for i = 1, math.min(n, 80) do
                local okI, name, isHeader, isExpanded, rank, _, _, maxRank = pcall(info, i)
                if not okI or not plainStr(name) then complete = false
                elseif plain(isHeader) then
                    local expanded = plain(isExpanded)
                    if expanded ~= true and expanded ~= 1 then complete = false end
                else add(name, rank, maxRank) end
            end
        end
    end
    local profs, pinfo = rawget(_G, "GetProfessions"), rawget(_G, "GetProfessionInfo")
    if #out == 0 and profs and pinfo then
        local okP, a, b, c, d, e = pcall(profs)
        if okP then
            local valid, slots = true, {a, b, c, d, e}
            for slot = 1, 5 do
                local rawIndex = slots[slot]
                local ix = plainNum(rawIndex)
                if rawIndex ~= nil and not ix then valid = false end
                if ix then
                    local okI, name, _, rank, maxRank, _, _, skillId = pcall(pinfo, ix)
                    local id = plainNum(skillId) or (plainStr(name) and P.SKILL[plainStr(name)])
                    if okI and id and plainNum(rank) and plainNum(maxRank) then add(name, rank, maxRank, id)
                    else valid = false end
                end
            end
            complete = complete or valid
        end
    end
    table.sort(out, function(x, y) return x.id < y.id end)
    -- Second result distinguishes a known empty list from unavailable data.
    -- Existing callers taking only the first result remain compatible.
    return out, complete
end

------------------------------------------------------------------------
-- Next rank
------------------------------------------------------------------------
-- state: "train" (go learn it now), "level" (skill is there, level is not),
-- "skill" (keep leveling the skill), "max" (Artisan already).
function P.NextRank(p, lvl)
    lvl = lvl or level()
    local nxt = P.RANKS[p.tier + 1]
    if not nxt then return { state = "max" } end
    local r = { rank = nxt.name, tier = p.tier + 1, needSkill = nxt.skill, needLevel = nxt.level,
        special = P.SPECIAL[p.id] and P.SPECIAL[p.id][p.tier + 1] or nil }
    if p.rank < nxt.skill then r.state = "skill"
    elseif lvl < nxt.level then r.state = "level"
    else r.state = "train" end
    return r
end

------------------------------------------------------------------------
-- Nearest trainer who teaches that rank
------------------------------------------------------------------------
local function lower(s) return type(s) == "string" and s:lower() or "" end
local function teaches(sub, id)
    for _, w in ipairs(NOT_TRAINER) do if sub:find(w, 1, true) then return false end end
    for _, w in ipairs(SPECIALTY) do if sub:find(w, 1, true) then return false end end
    for _, w in ipairs(P.STEMS[id] or {}) do if sub:find(w, 1, true) then return true end end
    return false
end
-- Highest rank a trainer's title says they teach (nil when it does not say).
function P.TrainerCap(sub)
    sub = lower(sub)
    if sub:find("artisan", 1, true) or sub:find("master", 1, true) or sub:find("grand", 1, true) then return 4 end
    if sub:find("expert", 1, true) then return 3 end
    if sub:find("journeyman", 1, true) then return 2 end
    if sub:find("apprentice", 1, true) or sub:find("junior", 1, true) then return 1 end
    return nil
end

function P.Trainer(id, tier)
    local TW = QG.Town
    if not (TW and TW.Nearest) then return nil end
    return TW.Nearest("profession", function(n)
        local sub = lower(QG.AsText and n.subName and QG.AsText(n.subName) or plainStr(n.subName))
        if sub == "" or not teaches(sub, id) then return nil end
        local cap = P.TrainerCap(sub)
        if cap and cap < (tier or 1) then return nil end   -- cannot teach it
        return cap and 0 or 1                              -- titles that say so first
    end)
end

------------------------------------------------------------------------
-- Profession quests you can take now
------------------------------------------------------------------------
-- rank: your skill in it (quests that need more skill are left out; the
-- game's own skill check cannot read Classic skill lines by name).
function P.Quests(id, limit, rank)
    local D = QG.Data
    if rank == nil then
        for _, p in ipairs(P.Known()) do if p.id == id then rank = p.rank end end
    end
    local out = {}
    local list = D and D.indexed and D.profQuests and D.profQuests[id]
    if type(list) ~= "table" then return out end
    for _, qid in ipairs(list) do
        local q = D.GetQuest(qid)
        local need = q and type(q.requiredSkill) == "table" and tonumber(q.requiredSkill[2]) or 0
        if q and need <= (rank or 0) and not D.InLog(qid) and not D.IsQuestDone(qid) and D.IsAvailable(q) then
            out[#out + 1] = qid
            if limit and #out >= limit then break end
        end
    end
    return out
end

local function title(qid)
    local q = QG.Data and QG.Data.GetQuest(qid)
    local n = q and q.name
    if QG.AsText and n then n = QG.AsText(n) end
    return (type(n) == "string" and n ~= "") and n or ("Quest " .. qid)
end
P.Title = title

local function where(t)
    if not t then return nil end
    return t.name .. (t.zone and (", " .. t.zone) or "")
end

------------------------------------------------------------------------
-- Status (what the tracker and chat read)
------------------------------------------------------------------------
function P.Status()
    local lvl = level()
    local s = {}
    for _, p in ipairs(P.Known()) do
        local nr = P.NextRank(p, lvl)
        if nr.state == "train" or nr.state == "level" then
            local e = { id = p.id, name = p.name, rank = p.rank, max = p.max, next = nr }
            e.sig = p.id .. ":" .. nr.tier .. ":" .. nr.state
            if nr.state == "train" and not (nr.special and nr.special.how ~= "trainer") then
                if nr.special and nr.special.how == "trainer" then e.trainerText = nr.special.from
                else e.trainer = P.Trainer(p.id, nr.tier) end
            end
            s[#s + 1] = e
        end
    end
    P.cache = s
    return s
end

-- One line of advice for an entry.
function P.Advice(e)
    local nr, label = e.next, e.next.rank .. " " .. e.name
    if nr.state == "level" then
        return label .. " opens at level " .. nr.needLevel .. " (your skill is ready)"
    end
    local sp = nr.special
    if sp and sp.how == "book" then return label .. " comes from a book: " .. sp.what .. " (" .. sp.from .. ")" end
    if sp and sp.how == "quest" then return label .. " comes from a quest: " .. sp.what .. " (" .. sp.from .. ")" end
    local t = e.trainerText or where(e.trainer)
    return "train " .. label .. (t and (" with " .. t) or " at a " .. e.name .. " trainer")
end

------------------------------------------------------------------------
-- Character memory
------------------------------------------------------------------------
local function cdb()
    local c = rawget(_G, "QuestingGateCharDB")
    if type(c) ~= "table" then return { told = {}, toldQ = {}, dismissed = {} } end
    c.prof = type(c.prof) == "table" and c.prof or {}
    local d = c.prof
    d.told = type(d.told) == "table" and d.told or {}
    d.toldQ = type(d.toldQ) == "table" and d.toldQ or {}
    d.dismissed = type(d.dismissed) == "table" and d.dismissed or {}
    if type(d.hidden) == "string" then d.dismissed[d.hidden] = true; d.hidden = nil end
    return d
end
P._cdb = cdb

-- A rank you can walk to a trainer for comes before one from a book or quest.
local function firstShown(s)
    local d = cdb()
    local later
    for _, e in ipairs(s) do
        if e.next.state == "train" and not d.dismissed[e.sig] then
            if e.trainer or e.trainerText then return e end
            later = later or e
        end
    end
    return later
end

function P.TrackerLine(s)
    if not (P.On() and QG:Get("trackerProfLine")) then return nil end
    s = s or P.cache or P.Status()
    local e = firstShown(s)
    if not e then return nil end
    local more = 0
    local dismissed = cdb().dismissed
    for _, other in ipairs(s) do
        if other ~= e and other.next.state == "train" and not dismissed[other.sig] then
            more = more + 1
        end
    end
    local special = e.next.special
    local action = special and special.how
    local label = action == "book" and "Find a book for " or
        action == "quest" and "Quest for " or "Train "
    return label .. e.next.rank .. " " .. e.name
        .. (more > 0 and (" (+" .. more .. " more)") or "")
end

function P.LineTarget()
    local e = firstShown(P.cache or P.Status())
    return e
end

function P.Dismiss()
    local e = P.LineTarget()
    if e and e.sig then cdb().dismissed[e.sig] = true end
    if QG.RefreshTracker then QG:RefreshTracker() end
end

function P.Arrow()
    local e = P.LineTarget()
    local t = e and e.trainer
    if t and t.mapID and QG.Way and QG.Way.Set then
        QG.Way.Set(t.mapID, t.x, t.y, t.name)
        return t
    end
    if e then QG:Print(P.Advice(e) .. ".") end
    return nil
end

-- Tooltip lines for the tracker button.
function P.TooltipLines()
    local out = {}
    for _, e in ipairs(P.cache or P.Status()) do
        out[#out + 1] = P.Advice(e)
        for _, qid in ipairs(P.Quests(e.id, 2, e.rank)) do out[#out + 1] = "  quest: " .. title(qid) end
    end
    return out
end

------------------------------------------------------------------------
-- Chat notes: once per (profession, rank, state)
------------------------------------------------------------------------
local deferred = false
function P.Check()
    if not P.On() then return 0 end
    if inCombat() then deferred = true; return 0 end
    local s = P.Status()
    local d = cdb()
    local said = 0
    for _, e in ipairs(s) do
        if not d.told[e.sig] then
            d.told[e.sig] = true
            QG:Print(P.Advice(e) .. ".")
            said = said + 1
        end
    end
    -- Profession quests you can take now (each named once, ever).
    for _, p in ipairs(P.Known()) do
        local fresh = {}
        for _, qid in ipairs(P.Quests(p.id, 6, p.rank)) do
            if not d.toldQ[qid] then d.toldQ[qid] = true; fresh[#fresh + 1] = qid end
        end
        if #fresh > 0 then
            local w = QG.ClassQuests and QG.ClassQuests.Where and QG.ClassQuests.Where(fresh[1])
            QG:Print(p.name .. " quest open: " .. title(fresh[1])
                .. (w and w.text and (" (" .. w.text .. ")") or "")
                .. (#fresh > 1 and (" +" .. (#fresh - 1) .. " more") or "") .. ".")
            said = said + 1
        end
    end
    if QG.RefreshTracker then QG:RefreshTracker() end
    return said
end

-- "/qg prof": everything at once.
function P.Report()
    local known = P.Known()
    if #known == 0 then QG:Print("no professions found yet."); return 0 end
    local lvl = level()
    for _, p in ipairs(known) do
        local nr = P.NextRank(p, lvl)
        local line = p.name .. " " .. p.rank .. "/" .. p.max .. ": "
        if nr.state == "max" then line = line .. "Artisan, nothing left to train."
        elseif nr.state == "skill" then line = line .. nr.rank .. " at skill " .. nr.needSkill .. "."
        else
            local e = { id = p.id, name = p.name, next = nr }
            if nr.state == "train" and not nr.special then e.trainer = P.Trainer(p.id, nr.tier) end
            if nr.special and nr.special.how == "trainer" then e.trainerText = nr.special.from end
            line = line .. P.Advice(e) .. "."
        end
        local qs = P.Quests(p.id, 3, p.rank)
        if #qs > 0 then
            local names = {}
            for _, q in ipairs(qs) do names[#names + 1] = title(q) end
            line = line .. " Quests: " .. table.concat(names, ", ") .. "."
        end
        QG:Print(line)
    end
    return #known
end

------------------------------------------------------------------------
-- Events (skill changes are batched)
------------------------------------------------------------------------
local pending = false
local function queue()
    if pending or not P.On() then return end
    pending = true
    local function go() pending = false; P.Check() end
    if QG.SafeAfter then QG.SafeAfter(1.5, go) else go() end
end
P.Queue = queue

QG:RegisterEvent("SKILL_LINES_CHANGED", queue)
QG:RegisterEvent("PLAYER_LEVEL_UP", queue)
QG:RegisterEvent("TRAINER_CLOSED", queue)
QG:RegisterEvent("PLAYER_REGEN_ENABLED", function()
    if deferred then deferred = false; queue() end
end)
QG:On("LOGIN", function() queue() end)
QG:On("DATA_READY", function() queue() end)
QG:On("SETTING_CHANGED", function(key)
    if key == "professionReminder" or key == "trackerProfLine" or key == "*" then
        P.cache = nil
        if QG.RefreshTracker then QG:RefreshTracker() end
    end
end)

function P._reset()
    pending, deferred, P.cache = false, false, nil
    local d = cdb(); d.told, d.toldQ, d.hidden, d.dismissed = {}, {}, nil, {}
end
