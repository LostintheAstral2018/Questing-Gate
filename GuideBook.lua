-- Questing Gate - Your own guides (2.0.7, Week 21).
--
-- Use our route, a friend's, your own, or none. Make a guide by recording
-- as you play (accept, finish, hand in, set your hearthstone), or start
-- from a copy of ours; then edit it (move, remove, add a note), share it
-- as a text you copy, and import someone else's.
--
-- A shared guide is plain data: step kinds, quest / NPC / map ids, places,
-- and short notes. Importing never runs anything. Every field is checked,
-- notes lose any colour / link / texture codes, and a guide that does not
-- check out is refused with the reason. Quest and NPC names always come
-- from your own quest data, never from the text.
--
-- Guides live in your account's saved variables (QuestingGateDB.myGuides).
-- The window is an ordinary frame in Questing Gate window art: built once,
-- never moved or resized; editing works any time (it is only data).
-- Copyright (c) 2026 Lost in the Astral LLC. All rights reserved. See LICENSE.txt.
local _, QG = ...

local MG = {}
QG.MyGuides = MG

MG.MAX_STEPS = 4000
MG.MAX_TEXT = 200000          -- characters in a shared guide
MG.NOTE_MAX = 80
MG.TITLE_MAX = 40
MG.KINDS = { A = 1, C = 1, T = 1, B = 1, H = 1, G = 1, L = 1, F = 1, D = 1, N = 1 }

local GOLD = QG.COLORS.goldText or { 1.00, 0.82, 0.00 }
local ICE = QG.COLORS.trivial or { 0.82, 0.90, 1.00 }

local function plain(v)
    if v == nil or (QG.IsSecret and QG.IsSecret(v)) then return nil end
    if QG.Plain then v = QG.Plain(v) end
    return v
end
local function plainNum(v) return tonumber(plain(v)) end
local function plainStr(v) v = plain(v); return type(v) == "string" and v ~= "" and v or nil end
local function now() return plainNum(time and time()) or 0 end

------------------------------------------------------------------------
-- Text safety: notes and titles are shown as plain words only
------------------------------------------------------------------------
-- Drop every "|" (colour, link, texture and escape codes all start with
-- it) and control characters; squeeze spaces; cap the length.
function MG.Clean(s, max)
    if QG.GuideFormat and QG.GuideFormat.Clean then return QG.GuideFormat.Clean(s, max or MG.NOTE_MAX) end
    if type(s) ~= "string" then return nil end
    s = s:gsub("|", ""):gsub("[%c]", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
    if #s > (max or MG.NOTE_MAX) then s = s:sub(1, max or MG.NOTE_MAX) end
    return s ~= "" and s or nil
end

local function enc(s)
    return (tostring(s):gsub("[^%w%.'!?()%-]", function(c) return string.format("%%%02X", c:byte()) end))
end
local function dec(s)
    return (s:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end))
end
MG._enc, MG._dec = enc, dec

-- Adler-32: catches a guide cut short or changed by a paste.
function MG.Sum(s)
    local a, b = 1, 0
    local n = #s
    local i = 1
    while i <= n do
        local j = math.min(n, i + 3999)
        local bytes = { s:byte(i, j) }
        for k = 1, #bytes do
            a = (a + bytes[k]) % 65521
            b = (b + a) % 65521
        end
        i = j + 1
    end
    return string.format("%08x", b * 65536 + a)
end

------------------------------------------------------------------------
-- Step fields (what a guide may hold)
------------------------------------------------------------------------
-- kind of value, then limits
local FIELDS = {
    q = { "int", 1, 999999 }, n = { "int", 1, 99999999 }, m = { "int", 1, 99999 }, lv = { "int", 1, 80 },
    x = { "frac" }, y = { "frac" }, hx = { "frac" }, hy = { "frac" }, ml = { "int", 1, 80 },
    u = { "flag" }, fv = { "flag" },
    nk = { "enum", { npc = 1, object = 1 } }, w = { "pat", "^[pse]+$" },
    dg = { "dungeon" }, adv = { "adv" },
    t = { "text" }, to = { "text" }, town = { "text" },
}
local ORDER = { "q", "n", "nk", "m", "x", "y", "hx", "hy", "lv", "ml", "u", "fv", "w", "dg", "to", "town", "t", "adv" }
MG.FIELDS = FIELDS

local function knownAdvice(k)
    local GD = QG.Guide
    return (k == "train" or k == "talent" or k == "talents" or k == "hearth") or (GD and GD.ADVICE and GD.ADVICE[k] ~= nil)
end
local function knownDungeon(k)
    local DG = QG.Dungeons
    for _, g in ipairs((DG and DG.LIST) or {}) do if g.key == k then return true end end
    return false
end

-- value from text -> checked value, or nil
local function check(key, raw)
    local f = FIELDS[key]
    if not f then return nil end
    local kind = f[1]
    if kind == "int" then
        local v = tonumber(raw)
        if v and v == math.floor(v) and v >= f[2] and v <= f[3] then return v end
    elseif kind == "frac" then
        local v = tonumber(raw)
        if v and v >= 0 and v <= 1 then return math.floor(v * 10000 + 0.5) / 10000 end
    elseif kind == "flag" then
        if raw == "1" or raw == 1 or raw == true then return 1 end
    elseif kind == "enum" then
        if f[2][raw] then return raw end
    elseif kind == "pat" then
        if type(raw) == "string" and #raw <= 3 and raw:match(f[2]) then return raw end
    elseif kind == "dungeon" then
        if type(raw) == "string" and knownDungeon(raw) then return raw end
    elseif kind == "adv" then
        local out = {}
        for w in tostring(raw):gmatch("[^+]+") do if knownAdvice(w) and #out < 4 then out[#out + 1] = w end end
        if #out > 0 then return out end
    elseif kind == "text" then
        return MG.Clean(type(raw) == "string" and raw or nil)
    end
    return nil
end
MG._check = check

-- What each kind needs to be a step at all.
local function complete(s)
    local k = s.k
    if k == "A" or k == "T" then return s.q ~= nil and s.n ~= nil end
    if k == "C" then return s.q ~= nil end
    if k == "B" or k == "H" then return s.n ~= nil end
    if k == "G" then return s.m ~= nil end
    if k == "L" then return s.lv ~= nil end
    if k == "F" then return s.n ~= nil or s.m ~= nil end
    if k == "D" then return s.dg ~= nil end
    if k == "N" then return s.t ~= nil end
    return false
end

-- A clean copy of a step (ours, recorded or imported): known fields only.
function MG.CleanStep(st)
    if QG.GuideFormat and QG.GuideFormat.CleanStep then return QG.GuideFormat.CleanStep(st) end
    if type(st) ~= "table" or not MG.KINDS[st.k] then return nil end
    local s = { k = st.k, cg = true }
    for _, key in ipairs(ORDER) do
        local v = st[key]
        if key == "adv" and type(v) == "table" then v = table.concat(v, "+") end
        if v ~= nil then s[key] = check(key, v) end
    end
    if not complete(s) then return nil end
    return s
end

------------------------------------------------------------------------
-- Share text: QGG1:<sum>:<header>#<step>;<step>;...
-- no spaces anywhere, so a paste that wraps lines still imports
------------------------------------------------------------------------
local function stepText(s)
    local parts = { s.k }
    for _, key in ipairs(ORDER) do
        local v = s[key]
        if v ~= nil then
            if key == "adv" then v = table.concat(v, "+")
            elseif key == "t" or key == "to" or key == "town" then v = enc(v) end
            parts[#parts + 1] = key .. "=" .. tostring(v)
        end
    end
    return table.concat(parts, ",")
end

function MG.Export(g)
    if type(g) ~= "table" then return nil end
    local head = "title=" .. enc(g.title or "My guide") .. ",levels=" .. enc(g.levels or "") .. ",author=" .. enc(g.author or "")
    local st = {}
    for i, s in ipairs(g.steps or {}) do st[i] = stepText(s) end
    local payload = head .. "#" .. table.concat(st, ";")
    return "QGG1:" .. MG.Sum(payload) .. ":" .. payload
end

-- text -> guide, or nil and the reason (in plain words)
function MG.Import(text)
    text = plainStr(text)
    if not text then return nil, "nothing to import." end
    if #text > MG.MAX_TEXT + 64 then return nil, "that text is too long to be a guide." end
    text = text:gsub("%s+", "")
    local sum, payload = text:match("^QGG1:(%x%x%x%x%x%x%x%x):(.+)$")
    if not sum then return nil, "that is not a Questing Gate guide (it should start with QGG1:)." end
    if MG.Sum(payload) ~= sum:lower() then return nil, "the guide text is incomplete or was changed (copy all of it, then paste again)." end
    local head, body = payload:match("^([^#]*)#(.*)$")
    if not head then return nil, "the guide text is missing its steps." end
    local g = { steps = {} }
    for key, v in head:gmatch("(%a+)=([^,]*)") do
        if key == "title" then g.title = MG.Clean(dec(v), MG.TITLE_MAX)
        elseif key == "levels" then g.levels = MG.Clean(dec(v), 12)
        elseif key == "author" then g.author = MG.Clean(dec(v), 24) end
    end
    g.title = g.title or "Imported guide"
    if g.levels and not g.levels:match("^%d+%-?%d*$") then g.levels = nil end
    local n = 0
    for chunk in body:gmatch("[^;]+") do
        n = n + 1
        if n > MG.MAX_STEPS then return nil, "a guide can hold at most " .. MG.MAX_STEPS .. " steps." end
        local k = chunk:match("^(%a)")
        if not (k and MG.KINDS[k]) then return nil, "step " .. n .. " is not a guide step." end
        local raw = { k = k }
        for key, v in chunk:gmatch(",(%a+)=([^,]*)") do
            if FIELDS[key] then
                if key == "t" or key == "to" or key == "town" then v = dec(v) end
                raw[key] = v
            end
        end
        local s = { k = k, cg = true }
        for key, v in pairs(raw) do if key ~= "k" then s[key] = check(key, v) end end
        if not complete(s) then return nil, "step " .. n .. " is missing what it needs (" .. k .. ")." end
        g.steps[n] = s
    end
    if n == 0 then return nil, "the guide has no steps." end
    return g
end

------------------------------------------------------------------------
-- Saved guides
------------------------------------------------------------------------
local function book()
    local db = rawget(_G, "QuestingGateDB")
    if type(db) ~= "table" then return nil end
    local b = db.myGuides
    if type(b) ~= "table" then b = { list = {}, nextId = 1 }; db.myGuides = b end
    if type(b.list) ~= "table" then b.list = {} end
    b.nextId = tonumber(b.nextId) or 1
    return b
end

local version = 0
local function changed(id)
    version = version + 1
    local GD = QG.Guide
    if id and GD and GD.Reset then
        local g = QuestingGateCharDB and QuestingGateCharDB.guide
        if g and g.progress then g.progress["my" .. id] = nil end
    end
    if QG.Fire then QG:Fire("MY_GUIDES_CHANGED", id) end
end
MG._changed = changed

function MG.Get(id) local b = book(); return b and b.list[tonumber(id) or -1] or nil end

function MG.List()
    local b = book(); if not b then return {} end
    local out = {}
    for id, g in pairs(b.list) do if type(g) == "table" then out[#out + 1] = g end end
    table.sort(out, function(a, c) return (a.id or 0) < (c.id or 0) end)
    return out
end

local function me() return plainStr(QG.SafeUnitName and QG.SafeUnitName("player")) end

function MG.Add(g, from)
    local b = book(); if not b then return nil end
    local id = b.nextId; b.nextId = id + 1
    g.id = id
    g.title = MG.Clean(g.title, MG.TITLE_MAX) or ("My guide " .. id)
    g.from = from or "you"
    g.author = g.author or ((from == "you" or from == nil) and me()) or nil
    g.created = now()
    g.steps = g.steps or {}
    b.list[id] = g
    changed(id)
    return g
end

function MG.New(title) return MG.Add({ title = title or "My guide", steps = {} }, "you") end

function MG.Delete(id)
    local b = book(); if not (b and b.list[id]) then return false end
    if MG.Recording() == id then MG.StopRecording() end
    b.list[id] = nil
    local g = QuestingGateCharDB and QuestingGateCharDB.guide
    if g and g.route == "my" .. id then g.route = nil end
    changed(id)
    return true
end

function MG.Rename(id, title)
    local g = MG.Get(id); title = MG.Clean(title, MG.TITLE_MAX)
    if not (g and title) then return false end
    g.title = title; changed(nil); return true
end

-- Copy any guide (ours for your race carried on to 60, or another of yours)
-- into a new guide you can edit.
function MG.CopyRoute(r, title)
    if not r then return nil end
    local GD = QG.Guide
    local steps = (GD and GD.Steps and GD.Steps(r)) or r.steps or {}
    local out = {}
    for _, st in ipairs(steps) do
        local src = st
        local B = GD and GD.Block and GD.Block(st)
        if B and (st.k == "G" or st.k == "B" or st.k == "H") then
            src = {}
            for k, v in pairs(st) do src[k] = v end
            if st.k == "G" then src.t = B.town else src.town = B.town end
        elseif not st.bk and (st.k == "B" or st.k == "H") and r.bind then
            src = {}
            for k, v in pairs(st) do src[k] = v end
            src.town = r.bind
        elseif st.k == "G" and st.t then
            src = st
        end
        local s = MG.CleanStep(src)
        if s then out[#out + 1] = s end
        if #out >= MG.MAX_STEPS then break end
    end
    local original = r.gid and MG.Get(r.gid) or r
    return MG.Add({ title = title or ("Copy of " .. (r.title or "a guide")), levels = (GD and GD.Levels and GD.Levels(r)) or r.levels,
        steps = out, img = original.img, side = original.side, race = original.race, format = original.format }, "you")
end

function MG.ImportText(text)
    local g, err = MG.Import(text)
    if not g then return nil, err end
    local saved = MG.Add(g, "import")
    return saved
end

-- Keep a small edit ledger on the account-wide guide. Per-character book
-- progress catches up lazily, including characters offline during the edit.
local function recordEdit(g, edit)
    g.editHistory = g.editHistory or {}
    g.editHistory[#g.editHistory + 1] = edit
end

function MG.RemapBookProgress(g, applies)
    local history = g and g.editHistory
    if not (g and g.id and type(history) == "table" and #history > 0) then return false end
    local c = QuestingGateCharDB and QuestingGateCharDB.guideBook
    if type(c) ~= "table" then return false end
    local key = "my" .. g.id
    c.editRevision = type(c.editRevision) == "table" and c.editRevision or {}
    local revision = tonumber(c.editRevision[key]) or 0
    revision = math.max(0, math.min(#history, math.floor(revision)))
    if revision == #history then return false end
    if not (type(c.pos) == "table" and c.pos[key]) then
        c.editRevision[key] = #history
        return false
    end
    -- Reconstruct the order this character last saw without changing the guide.
    local previous = {}
    for i, step in ipairs(g.steps or {}) do previous[i] = step end
    for i = #history, revision + 1, -1 do
        local e = history[i]
        if e.kind == "insert" then table.remove(previous, e.at)
        elseif e.kind == "remove" then table.insert(previous, e.at, e.step)
        elseif e.kind == "swap" then
            previous[e.at], previous[e.to] = previous[e.to], previous[e.at]
        end
    end
    local oldVisible = {}
    for i, step in ipairs(previous) do if applies(step) then oldVisible[#oldVisible + 1] = i end end
    local position = math.max(1, math.min(tonumber(c.pos[key]) or 1, math.max(1, #oldVisible)))
    local cursor = oldVisible[position] or 1
    local skipped = (type(c.skipped) == "table" and type(c.skipped[key]) == "table") and c.skipped[key] or {}
    local function remap(index, e, isCursor)
        if e.kind == "insert" then return index >= e.at and index + 1 or index end
        if e.kind == "remove" then
            if index == e.at then return isCursor and e.at or nil end
            return index > e.at and index - 1 or index
        end
        if e.kind == "swap" then
            if index == e.at then return e.to end
            if index == e.to then return e.at end
        end
        return index
    end
    for i = revision + 1, #history do
        local e, nextSkipped = history[i], {}
        cursor = remap(cursor, e, true)
        for index, value in pairs(skipped) do
            local original = tonumber(index)
            local target = original and remap(original, e, false)
            if target then nextSkipped[target] = value end
        end
        skipped = nextSkipped
    end
    local newVisible = {}
    for i, step in ipairs(g.steps or {}) do if applies(step) then newVisible[#newVisible + 1] = i end end
    local nextPosition = math.max(1, #newVisible)
    for i, index in ipairs(newVisible) do if index >= cursor then nextPosition = i; break end end
    c.pos[key] = nextPosition
    c.skipped = type(c.skipped) == "table" and c.skipped or {}
    c.skipped[key] = skipped
    c.editRevision[key] = #history
    return true
end

-- editing (the step list of one of your guides)
function MG.Move(id, i, d)
    local g = MG.Get(id); if not g then return nil end
    local j = i + d
    if not (g.steps[i] and g.steps[j]) then return nil end
    g.steps[i], g.steps[j] = g.steps[j], g.steps[i]
    recordEdit(g, {kind = "swap", at = i, to = j})
    changed(id); return j
end
function MG.Remove(id, i)
    local g = MG.Get(id); if not (g and g.steps[i]) then return false end
    local removed = table.remove(g.steps, i)
    recordEdit(g, {kind = "remove", at = i, step = removed})
    changed(id); return true
end
function MG.AddNote(id, text, at)
    local g = MG.Get(id); text = MG.Clean(text)
    if not (g and text) or #g.steps >= MG.MAX_STEPS then return nil end
    at = math.max(1, math.min((at or #g.steps) + 1, #g.steps + 1))
    table.insert(g.steps, at, { k = "N", t = text, cg = true })
    recordEdit(g, {kind = "insert", at = at})
    changed(id); return at
end

------------------------------------------------------------------------
-- Your guides as routes (the leveling route can follow any of them)
------------------------------------------------------------------------
local routes, routesFor = nil, -1
function MG.Routes()
    if routesFor == version and routes then return routes end
    routes = {}
    for _, g in ipairs(MG.List()) do
        routes[#routes + 1] = { key = "my" .. g.id, title = g.title, faction = "Any", levels = g.levels or "your own",
                                steps = g.steps, custom = true, gid = g.id, author = g.author, from = g.from }
    end
    routesFor = version
    return routes
end
function MG.Version() return version end

------------------------------------------------------------------------
-- Recording: steps from what you do while it is on
------------------------------------------------------------------------
local function cdb() local c = rawget(_G, "QuestingGateCharDB"); return type(c) == "table" and c or nil end
function MG.Recording() local c = cdb(); local id = c and tonumber(c.guideRecording); return (id and MG.Get(id)) and id or nil end

local open, lastMap, lastLog = {}, nil, 0
function MG.StartRecording(id)
    local c = cdb(); local g = MG.Get(id)
    if not (c and g) then return false end
    c.guideRecording = id
    open, lastMap = {}, nil
    QG:Print("recording \"" .. g.title .. "\": accept, finish and hand in quests, and set your hearthstone; they become steps.")
    return true
end
function MG.StopRecording()
    local c = cdb(); if not c then return end
    local id = c.guideRecording
    c.guideRecording = nil
    open = {}
    local g = id and MG.Get(id)
    if g then QG:Print("stopped recording \"" .. g.title .. "\" (" .. #g.steps .. " steps).") end
end

local function where()
    if not (C_Map and C_Map.GetBestMapForUnit) then return nil end
    local ok, m = QG.SV(pcall(C_Map.GetBestMapForUnit, "player"))
    m = ok and plainNum(m)
    if not m or not C_Map.GetPlayerMapPosition then return m end
    local ok2, pos = QG.SV(pcall(C_Map.GetPlayerMapPosition, m, "player"))
    if not (ok2 and pos and pos.GetXY) then return m end
    local x, y = pos:GetXY()
    x, y = plainNum(x), plainNum(y)
    if not (x and y) or (x == 0 and y == 0) then return m end
    return m, x, y
end

-- the NPC or object you are talking to: id, "npc" / "object"
local function talkingTo()
    local guid = QG.SafeUnitGUID and QG.SafeUnitGUID("npc")
    if type(guid) ~= "string" then return nil end
    local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)")
    id = tonumber(id)
    if not id then return nil end
    return id, (kind == "GameObject") and "object" or "npc"
end

local function push(st)
    local id = MG.Recording(); if not id then return nil end
    local g = MG.Get(id)
    if #g.steps >= MG.MAX_STEPS then return nil end
    local m, x, y = where()
    -- a new zone: travel there first
    if m and lastMap and m ~= lastMap and x then
        g.steps[#g.steps + 1] = { k = "G", m = m, x = math.floor(x * 10000 + 0.5) / 10000, y = math.floor(y * 10000 + 0.5) / 10000, cg = true }
    end
    if m then lastMap = m end
    local s = MG.CleanStep(st)
    if not s then return nil end
    g.steps[#g.steps + 1] = s
    changed(nil)
    return s
end
MG._push = push

local function questGiver(q, list)
    local d = QG.Data
    local qq = d and d.GetQuest and d.GetQuest(q)
    local e = qq and qq[list] and qq[list][1]
    if e then return e.id, (e.kind == "object") and "object" or "npc" end
end

function MG.OnAccepted(a, b)
    if not MG.Recording() then return end
    local q = plainNum(b) or plainNum(a)
    if not q or open[q] then return end
    local n, nk = talkingTo()
    if not n then n, nk = questGiver(q, "starters") end
    if push({ k = "A", q = q, n = n, nk = nk }) then open[q] = "open" end
end

function MG.OnTurnedIn(q)
    if not MG.Recording() then return end
    q = plainNum(q); if not q then return end
    local n, nk = talkingTo()
    if not n then n, nk = questGiver(q, "finishers") end
    push({ k = "T", q = q, n = n, nk = nk })
    open[q] = nil
end

-- a quest you accepted while recording is now ready to hand in: "do" step
-- at the spot where you finished it
function MG.OnLog()
    if not MG.Recording() then return end
    local d = QG.Data
    if not (d and d.QuestReadyToTurnIn) then return end
    for q, st in pairs(open) do
        if st == "open" and d.QuestReadyToTurnIn(q) then
            local qq = d.GetQuest and d.GetQuest(q)
            if qq and qq.objectives and #qq.objectives > 0 then
                local m, x, y = where()
                push({ k = "C", q = q, m = m, x = x, y = y })
            end
            open[q] = "done"
        end
    end
end

function MG.OnBound()
    if not MG.Recording() then return end
    local n = talkingTo()
    local town = plainStr(GetBindLocation and GetBindLocation())
    if n then push({ k = "B", n = n, town = town }) end
end

QG:RegisterEvent("QUEST_ACCEPTED", function(a, b) QG.SafeCall(MG.OnAccepted, a, b) end)
QG:RegisterEvent("QUEST_TURNED_IN", function(q) QG.SafeCall(MG.OnTurnedIn, q) end)
QG:RegisterEvent("HEARTHSTONE_BOUND", function() QG.SafeCall(MG.OnBound) end)
QG:RegisterEvent("QUEST_LOG_UPDATE", function()
    if not MG.Recording() then return end
    local t = plainNum(GetTime and GetTime()) or 0
    if t - lastLog < 1 then return end
    lastLog = t
    QG.SafeCall(MG.OnLog)
end)

------------------------------------------------------------------------
-- The window: "Your guides"
------------------------------------------------------------------------
MG.W, MG.H = 560, 452
MG.POS = { "TOPLEFT", "TOPLEFT", 300, -110 }
MG.LIST_ROWS, MG.STEP_ROWS = 17, 13
local win, txt
local sel = "ours"            -- "ours" | "none" | guide id
local selStep, listTop, stepTop = nil, 0, 0

local function GD() return QG.Guide end
local function ourRoute() local G = GD(); return G and G.RouteFor and G.RouteFor() or nil end

local function entries()
    local out = { { key = "ours", label = "Our route", sub = "picked for your race" }, { key = "none", label = "No guide", sub = "the route is off" } }
    for _, g in ipairs(MG.List()) do
        out[#out + 1] = { key = g.id, label = g.title, sub = (g.from == "import") and ("from " .. (g.author or "someone else")) or "yours" }
    end
    return out
end

local function inUse(key)
    local G = GD(); if not G then return false end
    if not G.On() then return key == "none" end
    local r = G.Active()
    if not r then return false end
    if key == "ours" then return not r.custom end
    return r.custom and r.gid == key
end

local function selectedRoute()
    if sel == "ours" then return ourRoute() end
    if sel == "none" then return nil end
    local G = GD()
    return G and G.ByKey and G.ByKey("my" .. sel) or nil
end

function MG.Use(key)
    local G = GD(); if not G then return false end
    key = key or sel
    if key == "none" then
        QG:Set("guideOn", false)
        G.HidePanel()
        G.SyncArrow(nil)
        if QG.ActiveGuide and QG.ActiveGuide.IsBook() and QG.GuideViewer then
            QG.GuideViewer.Stop()
            QG.GuideViewer.Hide()
        end
        return true
    end
    QG:Set("guideOn", true)
    local r = (key == "ours") and ourRoute() or G.ByKey("my" .. tostring(key))
    if not r then return false end
    G.Select(r.key); G.ShowPanel()
    return true
end

local function mkRow(parent, x, y, w)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, 18); b:SetPoint("TOPLEFT", x, y)
    local hl = QG.SafeCreateTexture(b, nil, "HIGHLIGHT"); hl:SetAllPoints()
    if QG.NativeHighlight then QG.NativeHighlight(hl, 0.35) end
    b.text = QG.CreateFontString(b, "OVERLAY", "QGSetHelp")
    b.text:SetPoint("LEFT", 4, 0); b.text:SetWidth(w - 8); b.text:SetJustifyH("LEFT")
    if b.text.SetWordWrap then b.text:SetWordWrap(false) end
    return b
end

local function editBox(parent, name, w, h)
    local ok, eb = pcall(CreateFrame, "EditBox", name, parent, "InputBoxTemplate")
    if not ok or not eb then eb = CreateFrame("EditBox", name, parent) end
    eb:SetSize(w, h)
    if eb.SetAutoFocus then eb:SetAutoFocus(false) end
    if QG.SafeSetFontObject then QG.SafeSetFontObject(eb, "QGSetHelp") end
    if eb.SetTextColor then eb:SetTextColor(1, 1, 1) end
    if eb.SetMaxLetters then eb:SetMaxLetters(MG.NOTE_MAX) end
    if QG.LitaInputSkin then QG:LitaInputSkin(eb, 6, 3) end
    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    return eb
end

local function build()
    if win then return win end
    local W, H = MG.W, MG.H
    local f = CreateFrame("Frame", "QuestingGateMyGuides", UIParent)
    f:SetSize(W, H)
    f:SetPoint(MG.POS[1], UIParent, MG.POS[2], MG.POS[3], MG.POS[4])
    if f.SetFrameStrata then f:SetFrameStrata("MEDIUM") end
    f:SetClampedToScreen(true); f:EnableMouse(true)
    f.deco = QG:Decorate(f, { scale = 0.3, title = "Your guides", crest = false, titleFont = "QGLogPlaque", titleColor = QG.COLORS.goldText })
    local fill = QG.SafeCreateTexture(f, nil, "BACKGROUND", nil, -6)
    fill:SetTexture(QG.MEDIA .. ((QG.INSET and QG.INSET.FILL) or "panel_fill"))
    fill:SetPoint("TOPLEFT", 6, -6); fill:SetPoint("BOTTOMRIGHT", -6, 6)
    f.fill = fill
    f.close = QG:LitaClose(f, 20, function() MG.Hide() end)
    f.close:SetPoint("TOPRIGHT", -10, -10)
    -- left: the guides to choose from
    f.left = QG:LitaWell(f); f.left:SetPoint("TOPLEFT", 16, -42); f.left:SetSize(196, 330)
    f.rows = {}
    for i = 1, MG.LIST_ROWS do
        local b = mkRow(f.left, 6, -8 - (i - 1) * 18, 184)
        b:SetScript("OnClick", function(self) if self.key ~= nil then sel = self.key; selStep, stepTop = nil, 0; MG.Redraw() end end)
        f.rows[i] = b
    end
    if f.left.EnableMouseWheel then f.left:EnableMouseWheel(true) end
    f.left:SetScript("OnMouseWheel", function(_, d) listTop = math.max(0, listTop - d * 3); MG.Redraw() end)
    -- right: the chosen guide's steps
    f.right = QG:LitaWell(f); f.right:SetPoint("TOPLEFT", 220, -42); f.right:SetSize(324, 330)
    f.name = editBox(f.right, "QuestingGateMyGuidesName", 300, 20)
    f.name:SetPoint("TOPLEFT", 12, -8)
    if f.name.SetMaxLetters then f.name:SetMaxLetters(MG.TITLE_MAX) end
    f.name:SetScript("OnEnterPressed", function(self)
        if type(sel) == "number" then MG.Rename(sel, QG.SafeGetText and QG.SafeGetText(self) or self:GetText()) end
        self:ClearFocus(); MG.Redraw()
    end)
    f.nameText = QG.CreateFontString(f.right, "OVERLAY", "QGSetLabel")
    f.nameText:SetPoint("TOPLEFT", 12, -10); f.nameText:SetWidth(300); f.nameText:SetJustifyH("LEFT")
    f.nameText:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    f.info = QG.CreateFontString(f.right, "OVERLAY", "QGSetHelp")
    f.info:SetPoint("TOPLEFT", 12, -32); f.info:SetWidth(300); f.info:SetJustifyH("LEFT")
    f.info:SetTextColor(ICE[1], ICE[2], ICE[3])
    if f.info.SetWordWrap then f.info:SetWordWrap(false) end
    f.steps = {}
    for i = 1, MG.STEP_ROWS do
        local b = mkRow(f.right, 6, -52 - (i - 1) * 18, 312)
        b:SetScript("OnClick", function(self) if self.index then selStep = self.index; MG.Redraw() end end)
        f.steps[i] = b
    end
    if f.right.EnableMouseWheel then f.right:EnableMouseWheel(true) end
    f.right:SetScript("OnMouseWheel", function(_, d) stepTop = math.max(0, stepTop - d * 3); MG.Redraw() end)
    f.note = editBox(f.right, "QuestingGateMyGuidesNote", 210, 20)
    f.note:SetPoint("TOPLEFT", 12, -298)
    f.addNote = QG:LitaButton(f.right, "Add note", 84, 22, function()
        if type(sel) ~= "number" then return end
        local t = QG.SafeGetText and QG.SafeGetText(f.note) or f.note:GetText()
        local at = MG.AddNote(sel, t, selStep)
        if at then selStep = at; f.note:SetText(""); f.note:ClearFocus() end
        MG.Redraw()
    end)
    -- the button keeps the right edge of the well; the note box takes the rest of the row
    f.addNote:SetPoint("TOPRIGHT", f.right, "TOPRIGHT", -8, -297)
    f.note:SetWidth(324 - 12 - 8 - (f.addNote:GetWidth() or 84) - 16)
    -- buttons: two rows, the same LITA 3D buttons as the rest of Questing Gate
    local BW, GAP = 92, 8
    local x0 = math.floor((W - (5 * BW + 4 * GAP)) / 2)
    local function btn(label, col, row, fn, color)
        local b = QG:LitaButton(f, label, BW, 24, fn, color)
        b:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", x0 + (col - 1) * (BW + GAP), (row == 1) and 48 or 16)
        return b
    end
    f.use = btn("Use", 1, 1, function() MG.Use(sel); MG.Redraw() end, "blue")
    f.new = btn("New", 2, 1, function() local g = MG.New(); sel, selStep, stepTop = g.id, nil, 0; MG.Redraw() end)
    f.copy = btn("Copy", 3, 1, function()
        local r = selectedRoute(); if not r then return end
        local g = MG.CopyRoute(r); if g then sel, selStep, stepTop = g.id, nil, 0 end
        MG.Redraw()
    end)
    f.record = btn("Record", 4, 1, function()
        if type(sel) ~= "number" then return end
        if MG.Recording() == sel then MG.StopRecording() else MG.StartRecording(sel) end
        MG.Redraw()
    end, "crimson")
    f.delete = btn("Delete", 5, 1, function(self)
        if type(sel) ~= "number" then return end
        local t = plainNum(GetTime and GetTime()) or 0
        if not (f.confirmAt and t - f.confirmAt < 4 and f.confirmFor == sel) then
            f.confirmAt, f.confirmFor = t, sel; f.delete:SetText("Sure?"); return
        end
        f.confirmAt = nil; f.delete:SetText("Delete")
        MG.Delete(sel); sel, selStep = "ours", nil; MG.Redraw()
    end)
    f.up = btn("Up", 1, 2, function() if type(sel) == "number" and selStep then selStep = MG.Move(sel, selStep, -1) or selStep; MG.Redraw() end end)
    f.down = btn("Down", 2, 2, function() if type(sel) == "number" and selStep then selStep = MG.Move(sel, selStep, 1) or selStep; MG.Redraw() end end)
    f.remove = btn("Remove", 3, 2, function()
        if type(sel) == "number" and selStep and MG.Remove(sel, selStep) then
            local g = MG.Get(sel); if selStep > #g.steps then selStep = (#g.steps > 0) and #g.steps or nil end
        end
        MG.Redraw()
    end)
    f.share = btn("Share", 4, 2, function() if type(sel) == "number" then MG.ShowText("share", MG.Export(MG.Get(sel))) end end)
    f.import = btn("Import", 5, 2, function() MG.ShowText("import") end)
    f:Hide()
    win = f
    return f
end
MG._get = function() return win end

local function enable(b, on) if b and b.SetEnabled then b:SetEnabled(on and true or false) end end

function MG.Redraw()
    if not (win and win:IsShown()) then return end
    if QG._perf then QG._perf.myGuides = (QG._perf.myGuides or 0) + 1 end
    local f = win
    local list = entries()
    if type(sel) == "number" and not MG.Get(sel) then sel = "ours" end
    listTop = math.max(0, math.min(listTop, #list - MG.LIST_ROWS))
    for i = 1, MG.LIST_ROWS do
        local row, e = f.rows[i], list[listTop + i]
        if e then
            row.key = e.key
            local use = inUse(e.key) and "  |cffD1E6FF· in use|r" or ""
            local rec = (type(e.key) == "number" and MG.Recording() == e.key) and "  |cffFFD100· recording|r" or ""
            QG.SafeSetText(row.text, e.label .. use .. rec)
            if e.key == sel then row.text:SetTextColor(GOLD[1], GOLD[2], GOLD[3]) else row.text:SetTextColor(1, 1, 1) end
            row:Show()
        else
            row.key = nil; row:Hide()
        end
    end
    local mine = type(sel) == "number"
    local g = mine and MG.Get(sel) or nil
    local r = selectedRoute()
    if mine then
        f.name:Show(); f.nameText:Hide()
        if not (f.name.HasFocus and f.name:HasFocus()) then f.name:SetText(g.title or "") end
    else
        f.name:Hide(); f.nameText:Show()
        QG.SafeSetText(f.nameText, (sel == "ours") and ((r and r.title) or "Our route") or "No guide")
    end
    local steps = (mine and g.steps) or (r and GD().Steps(r)) or {}
    local info
    if sel == "none" then info = "The leveling route is off. Pick a guide and press Use."
    elseif mine then info = #steps .. " steps  ·  " .. ((g.from == "import") and ("from " .. (g.author or "someone else")) or "yours") .. (g.levels and ("  ·  levels " .. g.levels) or "")
    else info = #steps .. " steps  ·  ours (written by us)  ·  levels " .. tostring(r and GD().Levels(r) or "") end
    QG.SafeSetText(f.info, info)
    stepTop = math.max(0, math.min(stepTop, #steps - MG.STEP_ROWS))
    if selStep and (selStep <= stepTop or selStep > stepTop + MG.STEP_ROWS) then stepTop = math.max(0, math.min(selStep - 1, #steps - MG.STEP_ROWS)) end
    for i = 1, MG.STEP_ROWS do
        local row, idx = f.steps[i], stepTop + i
        local s = steps[idx]
        if s and sel ~= "none" then
            row.index = mine and idx or nil
            local title = GD().StepText(s, r) or s.k
            QG.SafeSetText(row.text, idx .. "  " .. title)
            if mine and idx == selStep then row.text:SetTextColor(GOLD[1], GOLD[2], GOLD[3]) else row.text:SetTextColor(1, 1, 1) end
            row:Show()
        else
            row.index = nil
            if i == 1 and mine and #steps == 0 then
                QG.SafeSetText(row.text, "No steps yet: press Record and play, or add a note."); row.text:SetTextColor(ICE[1], ICE[2], ICE[3]); row:Show()
            else row:Hide() end
        end
    end
    f.note:SetShown(mine); f.addNote:SetShown(mine)
    enable(f.use, sel == "none" or r ~= nil); enable(f.copy, r ~= nil)
    enable(f.record, mine); enable(f.delete, mine); enable(f.share, mine)
    enable(f.up, mine and selStep and selStep > 1); enable(f.down, mine and selStep and selStep < #steps)
    enable(f.remove, mine and selStep ~= nil)
    f.record:SetText((mine and MG.Recording() == sel) and "Stop" or "Record")
end

function MG.Show()
    local f = build()
    f:Show(); MG.Redraw()
    return f
end
function MG.Hide() if win then win:Hide() end; if txt then txt:Hide() end end
function MG.Toggle() if win and win:IsShown() then MG.Hide() else MG.Show() end end
function MG.Select(key) sel, selStep, stepTop = key, nil, 0; MG.Redraw() end
function MG.SelectStep(i) selStep = i; MG.Redraw() end
function MG.Selected() return sel, selStep end

-- Share / import text window (a recessed well with a text box you copy from or paste into)
local function buildText()
    if txt then return txt end
    local W, H = 480, 260
    local f = CreateFrame("Frame", "QuestingGateGuideText", UIParent)
    f:SetSize(W, H)
    f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", MG.POS[3] + 40, MG.POS[4] - 120)
    if f.SetFrameStrata then f:SetFrameStrata("HIGH") end
    f:SetClampedToScreen(true); f:EnableMouse(true)
    f.deco = QG:Decorate(f, { scale = 0.3, title = "Share a guide", crest = false, titleFont = "QGLogPlaque", titleColor = QG.COLORS.goldText })
    local fill = QG.SafeCreateTexture(f, nil, "BACKGROUND", nil, -6)
    fill:SetTexture(QG.MEDIA .. ((QG.INSET and QG.INSET.FILL) or "panel_fill"))
    fill:SetPoint("TOPLEFT", 6, -6); fill:SetPoint("BOTTOMRIGHT", -6, 6)
    f.fill = fill
    f.close = QG:LitaClose(f, 20, function() f:Hide() end)
    f.close:SetPoint("TOPRIGHT", -10, -10)
    f.help = QG.CreateFontString(f, "OVERLAY", "QGSetHelp")
    f.help:SetPoint("TOPLEFT", 22, -42); f.help:SetWidth(W - 44); f.help:SetJustifyH("LEFT")
    f.help:SetTextColor(ICE[1], ICE[2], ICE[3])
    f.well = QG:LitaWell(f); f.well:SetPoint("TOPLEFT", 16, -62); f.well:SetSize(W - 32, 132)
    local sf = CreateFrame("ScrollFrame", "QuestingGateGuideTextScroll", f.well, "UIPanelScrollFrameTemplate")
    sf:SetPoint("TOPLEFT", 8, -8); sf:SetPoint("BOTTOMRIGHT", -28, 8)
    if QG.LitaScrollBar then pcall(QG.LitaScrollBar, QG, sf) end
    local eb = CreateFrame("EditBox", "QuestingGateGuideTextBox", sf)
    eb:SetMultiLine(true); eb:SetSize(W - 72, 116)
    if eb.SetAutoFocus then eb:SetAutoFocus(false) end
    if QG.SafeSetFontObject then QG.SafeSetFontObject(eb, "QGSetHelp") end
    if eb.SetTextColor then eb:SetTextColor(1, 1, 1) end
    if eb.SetMaxLetters then eb:SetMaxLetters(MG.MAX_TEXT + 64) end
    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    sf:SetScrollChild(eb)
    f.box, f.scroll = eb, sf
    f.status = QG.CreateFontString(f, "OVERLAY", "QGSetHelp")
    f.status:SetPoint("TOPLEFT", 22, -200); f.status:SetWidth(W - 44); f.status:SetJustifyH("LEFT")
    f.status:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    if f.status.SetWordWrap then f.status:SetWordWrap(false) end
    f.action = QG:LitaButton(f, "Import", 110, 24, function()
        if f.mode == "import" then
            local text = QG.SafeGetText and QG.SafeGetText(eb) or eb:GetText()
            local g, err = MG.ImportText(text)
            if g then
                QG.SafeSetText(f.status, "Imported \"" .. g.title .. "\" (" .. #g.steps .. " steps). Press Use to follow it.")
                sel, selStep, stepTop = g.id, nil, 0; MG.Redraw()
            else
                QG.SafeSetText(f.status, "Not imported: " .. tostring(err))
            end
        else
            eb:SetFocus(); eb:HighlightText()
        end
    end, "blue")
    f.action:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 18, 16)
    f:Hide()
    txt = f
    return f
end
MG._getText = function() return txt end

function MG.ShowText(mode, text)
    local f = buildText()
    f.mode = mode
    if f.deco and f.deco.title then QG.SafeSetText(f.deco.title, (mode == "import") and "Import a guide" or "Share a guide") end
    QG.SafeSetText(f.help, (mode == "import")
        and "Paste a guide someone shared (it starts with QGG1:), then press Import."
        or "Copy this text (Ctrl+C) and send it however you like. It holds only steps and ids.")
    f.action:SetText((mode == "import") and "Import" or "Select all")
    f.box:SetText(text or "")
    QG.SafeSetText(f.status, (mode == "import") and "" or (#(text or "") .. " characters."))
    f:Show()
    if mode ~= "import" then f.box:SetFocus(); f.box:HighlightText() end
    return f
end

QG:On("MY_GUIDES_CHANGED", function() MG.Redraw() end)
QG:On("SETTING_CHANGED", function(key) if key == "guideOn" or key == "*" then MG.Redraw() end end)

function MG.Slash(arg)
    arg = (plainStr(arg) or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if arg == "stop" then MG.StopRecording(); return end
    MG.Toggle()
end

function MG._reset() sel, selStep, listTop, stepTop = "ours", nil, 0, 0; open, lastMap, lastLog = {}, nil, 0; if win then win:Hide() end; if txt then txt:Hide() end end
