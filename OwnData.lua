-- Questing Gate 2.0.8 (Week 23): our own quest data, grown as you play.
--
-- Questing Gate has recorded quest givers, turn-ins and objective places as
-- you play since 1.3.0 (Settings, Map Marks, "Remember places you visit").
-- This file grows that record so that, one day, Questie's database is no
-- longer needed:
--   * quests offered or taken by an OBJECT (a wanted poster, a chest, a
--     book), not only by NPCs (Provider.lua records the object now);
--   * quests started from an ITEM (the item's id);
--   * each quest's title, objective text and its objectives (what kind,
--     how many), as the game shows them to you;
--   * which races, classes and faction were offered it, and the lowest
--     level it was offered at;
--   * quest chains: the quest an NPC offers right after you hand one in.
-- Everything comes from what the game shows you. Nothing is ever copied
-- from Questie's database; it is only counted, to show how far our own
-- data has come ("Your quest data", /qg data).
--
-- The window is an ordinary frame in Questing Gate window art: gold rails
-- and corners, header plaque, textured #000000 interior, recessed wells, a
-- LITA button. It is placed once and never resized or moved; its bars only
-- change width out of combat.
-- Copyright (c) 2026 Lost in the Astral LLC. All rights reserved. See LICENSE.txt.
local _, QG = ...
local OD = {}
QG.OwnData = OD

OD.W, OD.H = 440, 392
OD.POS = { "TOPLEFT", "TOPLEFT", 420, -140 }
OD.ROWS = 10
OD.CHAIN_GAP = 15          -- seconds: an offer this soon after a hand-in at the same NPC is the next step
OD.OBJ_MAX = 8

local GOLD = QG.COLORS.goldText or { 1.00, 0.82, 0.00 }
local ICE = QG.COLORS.trivial or { 0.82, 0.90, 1.00 }

local function plain(v)
    if v == nil or (QG.IsSecret and QG.IsSecret(v)) then return nil end
    if QG.Plain then v = QG.Plain(v) end
    return v
end
local function plainNum(v) return tonumber(plain(v)) end
local function plainStr(v) v = plain(v); return type(v) == "string" and v ~= "" and v or nil end
local function clean(s, max)
    s = plainStr(s); if not s then return nil end
    s = s:gsub("|", ""):gsub("[%c]", " "):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    if s == "" then return nil end
    if max and #s > max then s = s:sub(1, max) end
    return s
end
local function rec() return QG:Get("recordOwnData") and true or false end
local function inCombat() return InCombatLockdown and InCombatLockdown() and true or false end
local function now() return plainNum(GetTime and GetTime()) or 0 end

local function store()
    QuestingGateDB = QuestingGateDB or {}
    local d = QuestingGateDB.ownData
    if type(d) ~= "table" then d = {}; QuestingGateDB.ownData = d end
    for _, k in ipairs({ "givers", "finishers", "objectives", "npcs", "objects", "quests" }) do d[k] = d[k] or {} end
    d.version = math.max(tonumber(d.version) or 1, 2)
    return d
end
OD.Store = store

local function row(qid)
    local d = store()
    local r = d.quests[qid]
    if type(r) ~= "table" then r = {}; d.quests[qid] = r end
    return r
end

local function questNpc()
    local guid = QG.SafeUnitGUID and QG.SafeUnitGUID("questnpc") or nil
    guid = plainStr(guid)
    if not guid then return nil end
    local P = QG.Providers
    local id = P and P.NpcIdFromGuid and P.NpcIdFromGuid(guid)
    if id then return "npc", id end
    id = P and P.ObjectIdFromGuid and P.ObjectIdFromGuid(guid)
    if id then return "object", id end
    return nil
end

local function me()
    local race = UnitRace and select(2, QG.SV(UnitRace("player")))
    local class = UnitClass and select(2, QG.SV(UnitClass("player")))
    local fac = UnitFactionGroup and QG.SV(UnitFactionGroup("player"))
    return plainStr(race), plainStr(class), plainStr(fac), plainNum(UnitLevel and QG.SV(UnitLevel("player")))
end

-- "Kobold Vermin slain: 3/10" -> "Kobold Vermin slain"
function OD.StripCount(t)
    t = clean(t, 120); if not t then return nil end
    t = t:gsub("^%d+%s*/%s*%d+%s+", ""):gsub("%s*:?%s*%d+%s*/%s*%d+%s*$", "")
    return t ~= "" and t or nil
end

------------------------------------------------------------------------
-- Recording (only what the game shows you)
------------------------------------------------------------------------
local lastHandIn = nil       -- { q, kind, id, t }
local completeNpc = nil      -- who you are handing in to

function OD.OnDetail(startItem)
    if not rec() then return end
    local qid = plainNum(GetQuestID and GetQuestID())
    if not qid or qid <= 0 or qid >= 1000000 then return end
    local r = row(qid)
    local title = clean(GetTitleText and GetTitleText(), 80)
    if title then r.name = title end
    local obj = clean(GetObjectiveText and GetObjectiveText(), 400)
    if obj then r.goal = obj end
    local item = plainNum(startItem)
    if item and item > 0 then r.startItem = item end
    local race, class, fac, lvl = me()
    if race then r.races = r.races or {}; r.races[race] = true end
    if class then r.classes = r.classes or {}; r.classes[class] = true end
    if fac then r.factions = r.factions or {}; r.factions[fac] = true end
    if lvl and (not r.minSeen or lvl < r.minSeen) then r.minSeen = lvl end
    -- the next step of a chain: offered right after a hand-in, by the same NPC
    local kind, id = questNpc()
    local L = lastHandIn
    if L and kind and id and L.kind == kind and L.id == id and L.q ~= qid and now() - L.t <= OD.CHAIN_GAP then
        r.prev = L.q
        row(L.q).next = qid
    end
    -- an object or item start is a giver too (Provider records NPCs and objects on accept)
    r.seen = (r.seen or 0) + 1
end

function OD.OnAccepted(qid)
    if not rec() then return end
    qid = plainNum(qid); if not qid or qid <= 0 then return end
    local r = row(qid)
    local objs = C_QuestLog and C_QuestLog.GetQuestObjectives and select(2, pcall(C_QuestLog.GetQuestObjectives, qid))
    if type(objs) == "table" then
        local out = {}
        for i, o in ipairs(objs) do
            if i > OD.OBJ_MAX then break end
            if type(o) == "table" then
                out[#out + 1] = { k = plainStr(o.type) or "other", t = OD.StripCount(o.text), n = plainNum(o.numRequired) }
            end
        end
        r.obj = out
    end
    if not r.name then
        local t = C_QuestLog and C_QuestLog.GetTitleForQuestID and select(2, pcall(C_QuestLog.GetTitleForQuestID, qid))
        r.name = clean(t, 80) or r.name
    end
    local _, _, _, lvl = me()
    if lvl and (not r.minSeen or lvl < r.minSeen) then r.minSeen = lvl end
end

function OD.OnComplete()
    local kind, id = questNpc()
    completeNpc = kind and { kind = kind, id = id } or nil
end

function OD.OnTurnedIn(qid)
    qid = plainNum(qid); if not qid then return end
    local c = completeNpc
    lastHandIn = { q = qid, kind = c and c.kind, id = c and c.id, t = now() }
    completeNpc = nil
    if not rec() then return end
    local r = row(qid)
    r.done = (r.done or 0) + 1
end

------------------------------------------------------------------------
-- How far our own data has come
------------------------------------------------------------------------
local function has(t) return type(t) == "table" and next(t) ~= nil end

-- What we know of one quest: who gives it, who takes it, where its
-- objectives are, and its title.
function OD.Status(qid)
    local d = store()
    local r = d.quests[qid]
    local giver = has(d.givers[qid]) or (type(r) == "table" and r.startItem ~= nil)
    local finisher = has(d.finishers[qid])
    local meta = type(r) == "table" and r.name ~= nil
    local spots
    if type(r) == "table" and type(r.obj) == "table" and #r.obj == 0 then spots = true      -- nothing to do but talk
    else spots = has(d.objectives[qid]) end
    return { giver = giver, finisher = finisher, spots = spots, meta = meta,
             complete = giver and finisher and spots and meta }
end

function OD.Quests()
    local d, seen, out = store(), {}, {}
    for _, t in ipairs({ d.givers, d.finishers, d.objectives, d.quests }) do
        for q in pairs(t) do
            q = tonumber(q)
            if q and not seen[q] then seen[q] = true; out[#out + 1] = q end
        end
    end
    table.sort(out)
    return out
end

function OD.Summary()
    local d = store()
    local total, complete, chains, objectGivers, itemStarts = 0, 0, 0, 0, 0
    for _, q in ipairs(OD.Quests()) do
        total = total + 1
        if OD.Status(q).complete then complete = complete + 1 end
        local r = d.quests[q]
        if type(r) == "table" then
            if r.next then chains = chains + 1 end
            if r.startItem then itemStarts = itemStarts + 1 end
        end
        for _, s in ipairs(d.givers[q] or {}) do if s.kind == "object" then objectGivers = objectGivers + 1; break end end
    end
    local npcs, objects = 0, 0
    for _ in pairs(d.npcs) do npcs = npcs + 1 end
    for _ in pairs(d.objects) do objects = objects + 1 end
    return { quests = total, complete = complete, chains = chains, objectGivers = objectGivers, itemStarts = itemStarts, npcs = npcs, objects = objects }
end

local function zoneOf(mapID)
    if not (mapID and C_Map and C_Map.GetMapInfo) then return nil end
    local m, guard = mapID, 0
    while m and guard < 6 do
        local ok, info = pcall(C_Map.GetMapInfo, m)
        if not ok or type(info) ~= "table" then return nil end
        local t = plainNum(info.mapType)
        if t == 3 or t == nil then return m, plainStr(info.name) end
        if t < 3 then return nil end
        m = plainNum(info.parentMapID); guard = guard + 1
    end
    return nil
end

local function giverMap(d, q)
    for _, b in ipairs({ d.givers[q], d.finishers[q] }) do
        for _, s in ipairs(b or {}) do if s.mapID then return s.mapID end end
    end
    for _, r in pairs(d.objectives[q] or {}) do
        if type(r) == "table" then for _, s in ipairs(r.spots or {}) do if s.mapID then return s.mapID end end end
    end
    return nil
end

-- Per zone: quests you recorded there, how many are complete, and how many
-- quests the database (when one is loaded) places there for your faction.
-- The database is only counted, never copied.
function OD.Zones()
    local d, zones, order = store(), {}, {}
    local function zrow(m, name)
        local z = zones[m]
        if not z then z = { mapID = m, name = name or ("Map " .. m), ours = 0, complete = 0, db = 0, both = 0, onlyOurs = 0, ids = {} }; zones[m] = z; order[#order + 1] = z end
        return z
    end
    for _, q in ipairs(OD.Quests()) do
        local m, name = zoneOf(giverMap(d, q))
        if m then
            local z = zrow(m, name)
            z.ours = z.ours + 1; z.ids[q] = true
            if OD.Status(q).complete then z.complete = z.complete + 1 end
        end
    end
    local Dt = QG.Data
    local fac = select(3, me())
    for _, z in ipairs(order) do
        if Dt and Dt.QuestsByFaction and Dt.ClassicDBReady and Dt.ClassicDBReady() then
            local A, H, N = Dt.QuestsByFaction(z.mapID)
            local mine = (fac == "Horde") and H or A
            local seen = {}
            for _, list in ipairs({ mine or {}, N or {} }) do
                for _, e in ipairs(list) do
                    local q = tonumber(e.questId)
                    if q and not seen[q] then
                        seen[q] = true
                        z.db = z.db + 1
                        if z.ids[q] and OD.Status(q).complete then z.both = z.both + 1 end
                    end
                end
            end
            for q in pairs(z.ids) do if not seen[q] then z.onlyOurs = z.onlyOurs + 1 end end
        end
        z.ids = nil
    end
    table.sort(order, function(a, b) if a.ours ~= b.ours then return a.ours > b.ours end return a.name < b.name end)
    return order
end

function OD.Lines()
    local s = OD.Summary()
    local zones = OD.Zones()
    local db, both, onlyOurs = 0, 0, 0
    for _, z in ipairs(zones) do db = db + z.db; both = both + z.both; onlyOurs = onlyOurs + z.onlyOurs end
    local l1 = s.quests .. (s.quests == 1 and " quest" or " quests") .. " recorded, " .. s.complete .. " complete (giver, turn-in, objective places and title)."
    local l2
    if db > 0 then
        l2 = "On the maps you've played, your data alone covers " .. both .. " of " .. db .. " quests (" .. math.floor(both * 100 / db + 0.5) .. "%)"
            .. (onlyOurs > 0 and (", plus " .. onlyOurs .. " the database doesn't have.") or ".")
    else
        l2 = "No quest database loaded: Questing Gate uses your own data (" .. s.complete .. " complete quests)."
    end
    local l3 = (rec() and "Recording is on." or "Recording is off (Settings, Map Marks).") .. " Nothing is ever copied from Questie's database."
    return { l1, l2, l3 }, zones
end

function OD.Report()
    local lines = OD.Lines()
    for _, l in ipairs(lines) do QG:Print("your quest data: " .. l) end
    return lines
end

------------------------------------------------------------------------
-- Window: Your quest data
------------------------------------------------------------------------
local win
local top = 0
local cache = nil      -- lines and zones, worked out when the window opens or the data changes
local function well(parent, x, y, w, h)
    local f = QG:LitaWell(parent)
    f:SetPoint("TOPLEFT", x, y); f:SetSize(w, h)
    return f
end

local function build()
    if win then return win end
    local W, H = OD.W, OD.H
    local f = CreateFrame("Frame", "QuestingGateOwnData", UIParent)
    f:SetSize(W, H)
    f:SetPoint(OD.POS[1], UIParent, OD.POS[2], OD.POS[3], OD.POS[4])
    if f.SetFrameStrata then f:SetFrameStrata("MEDIUM") end
    f:SetClampedToScreen(true); f:EnableMouse(true)
    f.deco = QG:Decorate(f, { scale = 0.3, title = "Your quest data", crest = false, titleFont = "QGLogPlaque", titleColor = QG.COLORS.goldText })
    local fill = QG.SafeCreateTexture(f, nil, "BACKGROUND", nil, -6)
    fill:SetTexture(QG.MEDIA .. ((QG.INSET and QG.INSET.FILL) or "panel_fill"))
    fill:SetPoint("TOPLEFT", 6, -6); fill:SetPoint("BOTTOMRIGHT", -6, 6)
    f.fill = fill
    f.close = QG:LitaClose(f, 20, function() OD.Hide() end)
    f.close:SetPoint("TOPRIGHT", -10, -10)
    f.top = well(f, 16, -42, W - 32, 62)
    f.lines = {}
    for i = 1, 3 do
        local fs = QG.CreateFontString(f.top, "OVERLAY", "QGSetHelp")
        fs:SetPoint("TOPLEFT", 10, -8 - (i - 1) * 16); fs:SetWidth(W - 52); fs:SetJustifyH("LEFT")
        fs:SetTextColor((i == 3) and ICE[1] or 1, (i == 3) and ICE[2] or 1, (i == 3) and ICE[3] or 1)
        if fs.SetWordWrap then fs:SetWordWrap(false) end
        f.lines[i] = fs
    end
    f.mid = well(f, 16, -110, W - 32, 26 + OD.ROWS * 18 + 6)
    f.head = QG.CreateFontString(f.mid, "OVERLAY", "QGSetHelp")
    f.head:SetPoint("TOPLEFT", 10, -7); f.head:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    QG.SafeSetText(f.head, "Zone")
    f.legend = QG.CreateFontString(f.mid, "OVERLAY", "QGSetHelp")
    f.legend:SetPoint("TOPRIGHT", -10, -7); f.legend:SetJustifyH("RIGHT"); f.legend:SetTextColor(ICE[1], ICE[2], ICE[3])
    QG.SafeSetText(f.legend, "complete yours  /  quests there")
    local BAR_X = 150
    f.barW = W - 32 - BAR_X - 92
    f.rows = {}
    for i = 1, OD.ROWS do
        local y = -26 - (i - 1) * 18
        local r = {}
        r.name = QG.CreateFontString(f.mid, "OVERLAY", "QGSetHelp")
        r.name:SetPoint("TOPLEFT", 10, y); r.name:SetWidth(BAR_X - 16); r.name:SetJustifyH("LEFT"); r.name:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
        if r.name.SetWordWrap then r.name:SetWordWrap(false) end
        r.track = QG.SafeCreateTexture(f.mid, nil, "ARTWORK")
        if r.track.SetColorTexture then r.track:SetColorTexture(0, 0, 0, 1) end
        r.track:SetPoint("TOPLEFT", BAR_X, y - 2); r.track:SetHeight(8); r.track:SetWidth(f.barW)
        r.bar = QG.SafeCreateTexture(f.mid, nil, "OVERLAY")
        r.bar:SetTexture(QG.MEDIA .. "bar_fill"); r.bar:SetPoint("TOPLEFT", BAR_X, y - 2); r.bar:SetHeight(8)
        r.part = QG.SafeCreateTexture(f.mid, nil, "ARTWORK", nil, 1)
        if r.part.SetColorTexture then r.part:SetColorTexture(ICE[1], ICE[2], ICE[3], 0.9) end
        r.part._ice = true
        r.part:SetPoint("TOPLEFT", BAR_X, y - 9); r.part:SetHeight(2)
        r.val = QG.CreateFontString(f.mid, "OVERLAY", "QGSetHelp")
        r.val:SetPoint("TOPRIGHT", -10, y); r.val:SetJustifyH("RIGHT"); r.val:SetTextColor(1, 1, 1)
        f.rows[i] = r
    end
    if f.mid.EnableMouseWheel then f.mid:EnableMouseWheel(true) end
    f.mid:SetScript("OnMouseWheel", function(_, d) top = math.max(0, top - d * 3); OD.Redraw() end)
    f.record = QG:LitaButton(f, "Recording: on", 140, 24, function() QG:Set("recordOwnData", not QG:Get("recordOwnData")); OD.Redraw() end, "blue")
    f.record:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 18, 16)
    f.record.tip = function(tt)
        QG.SafeTooltipSetText(tt, "Remember places you visit", GOLD[1], GOLD[2], GOLD[3])
        QG.SafeAddLine(tt, "Quest givers, turn-ins, objective places, titles and chains, from what the game shows you. Kept on your computer.", ICE[1], ICE[2], ICE[3], true)
    end
    f:Hide()
    win = f
    return f
end
OD._get = function() return win end

local pendingBars = false
local function setBars(f, zones)
    if inCombat() then pendingBars = true; return end
    pendingBars = false
    for i = 1, OD.ROWS do
        local r, z = f.rows[i], zones[top + i]
        if z then
            local den = (z.db > 0) and z.db or math.max(1, z.ours)
            local done = (z.db > 0) and z.both or z.complete
            r.track:Show()
            if done > 0 then r.bar:SetWidth(math.max(1, f.barW * math.min(1, done / den))); r.bar:Show() else r.bar:Hide() end
            if z.ours > done then r.part:SetWidth(math.max(1, f.barW * math.min(1, z.ours / den))); r.part:Show() else r.part:Hide() end
        else
            r.track:Hide(); r.bar:Hide(); r.part:Hide()
        end
    end
end

function OD.Redraw()
    if not (win and win:IsShown()) then return end
    if QG._perf then QG._perf.ownData = (QG._perf.ownData or 0) + 1 end
    local f = win
    if not cache then local l, z = OD.Lines(); cache = { l, z } end
    local lines, zones = cache[1], cache[2]
    for i = 1, 3 do QG.SafeSetText(f.lines[i], lines[i] or ""); if QG.FitText then QG.FitText(f.lines[i], OD.W - 52, 9) end end
    top = math.max(0, math.min(top, #zones - OD.ROWS))
    for i = 1, OD.ROWS do
        local r, z = f.rows[i], zones[top + i]
        if z then
            QG.SafeSetText(r.name, z.name)
            if QG.FitText then QG.FitText(r.name, 134, 9) end
            QG.SafeSetText(r.val, (z.db > 0) and (z.both .. " / " .. z.db) or (z.complete .. " / " .. z.ours))
        else
            QG.SafeSetText(r.name, (i == 1) and "Play a little: zones fill in as you quest." or ""); QG.SafeSetText(r.val, "")
        end
    end
    setBars(f, zones)
    if f.record.SetText then f.record:SetText(rec() and "Recording: on" or "Recording: off") end
end

function OD.Show()
    local f = build()
    cache = nil
    f:Show(); OD.Redraw()
    return f
end
function OD.Hide() if win then win:Hide() end end
function OD.Toggle() if win and win:IsShown() then OD.Hide() else OD.Show() end end

------------------------------------------------------------------------
-- Events
------------------------------------------------------------------------
QG:RegisterEvent("QUEST_DETAIL", function(startItem) QG.SafeCall(OD.OnDetail, startItem) end)
QG:RegisterEvent("QUEST_ACCEPTED", function(a, b)
    local q = (type(b) == "number" and b) or a
    QG.SafeCall(OD.OnAccepted, q)
end)
QG:RegisterEvent("QUEST_COMPLETE", function() QG.SafeCall(OD.OnComplete) end)
QG:RegisterEvent("QUEST_TURNED_IN", function(q) QG.SafeCall(OD.OnTurnedIn, q) end)
QG:RegisterEvent("PLAYER_REGEN_ENABLED", function() if pendingBars and win and win:IsShown() then QG.SafeCall(OD.Redraw) end end)
QG:On("SETTING_CHANGED", function(key) if key == "recordOwnData" or key == "*" then cache = nil; OD.Redraw() end end)

function OD._reset() lastHandIn, completeNpc, top, cache = nil, nil, 0, nil; if win then win:Hide() end end
