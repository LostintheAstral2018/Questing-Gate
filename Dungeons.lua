-- Questing Gate - Dungeon packing list (2.0.0-beta.37).
-- For dungeons near your level: a checklist of
--   * quests to pick up before going in (with where to get them, and the
--     first step of a prerequisite chain when the quest is not open yet),
--   * quest items to bring,
--   * keys / attunement items, if the dungeon has any.
-- Ticks come from your quest log and bags. Shown in the Quest Log
-- ("Dungeon packing list" section), on hover of a dungeon entrance mark on
-- the Quest Log map and the world map, and pickups can be shown on the map.
-- Dungeon facts below are hand-written from public game knowledge
-- (names, level ranges, entrance spots, key items). Quests come from the
-- quest database at run time. Built only when something asks for it, and
-- cached until your quests, bags or level change.
-- Copyright (c) 2026 Lost in the Astral LLC. All rights reserved. See LICENSE.txt.
local _, QG = ...

local DG = {}
QG.Dungeons = DG

-- area = the dungeon's area id (quest "zone" in the quest database).
-- entrance = { uiMapID of the outdoor zone, x, y } (0..1, rough).
-- side: "Alliance" / "Horde" when only one side can reasonably use it.
-- keys: { itemId, name, note }.
DG.LIST = {
    { key = "rfc",   name = "Ragefire Chasm",       min = 13, max = 18, area = 2437, side = "Horde", entrance = { 1454, 0.52, 0.50 } },
    { key = "wc",    name = "Wailing Caverns",      min = 17, max = 24, area = 718,  entrance = { 1413, 0.46, 0.36 } },
    { key = "dm",    name = "The Deadmines",        min = 17, max = 26, area = 1581, entrance = { 1436, 0.42, 0.72 } },
    { key = "sfk",   name = "Shadowfang Keep",      min = 22, max = 30, area = 209,  entrance = { 1421, 0.45, 0.68 } },
    { key = "bfd",   name = "Blackfathom Deeps",    min = 24, max = 32, area = 719,  entrance = { 1440, 0.14, 0.14 } },
    { key = "stocks", name = "The Stockade",        min = 24, max = 32, area = 717,  side = "Alliance", entrance = { 1453, 0.41, 0.58 } },
    { key = "gnomer", name = "Gnomeregan",          min = 29, max = 38, area = 721,  entrance = { 1426, 0.24, 0.40 },
        keys = { { 6893, "Workshop Key", "opens the workshop shortcut" } } },
    { key = "rfk",   name = "Razorfen Kraul",       min = 29, max = 38, area = 491,  entrance = { 1413, 0.42, 0.90 } },
    { key = "sm",    name = "Scarlet Monastery",    min = 30, max = 45, area = 796,  entrance = { 1420, 0.85, 0.31 },
        keys = { { 7146, "The Scarlet Key", "opens the Armory and Cathedral" } } },
    { key = "rfd",   name = "Razorfen Downs",       min = 37, max = 46, area = 722,  entrance = { 1441, 0.47, 0.23 } },
    { key = "ulda",  name = "Uldaman",              min = 41, max = 51, area = 1337, entrance = { 1418, 0.43, 0.13 } },
    { key = "zf",    name = "Zul'Farrak",           min = 44, max = 54, area = 1176, entrance = { 1446, 0.39, 0.20 },
        keys = { { 9240, "Mallet of Zul'Farrak", "summons Gahz'rilla" } } },
    { key = "mara",  name = "Maraudon",             min = 46, max = 55, area = 2100, entrance = { 1443, 0.29, 0.62 },
        keys = { { 17191, "Scepter of Celebras", "opens the portal shortcut" } } },
    { key = "st",    name = "Sunken Temple",        min = 50, max = 56, area = 1477, alt = { 1417 }, entrance = { 1435, 0.70, 0.55 } },
    { key = "brd",   name = "Blackrock Depths",     min = 52, max = 60, area = 1584, entrance = { 1427, 0.35, 0.85 },
        keys = { { 11000, "Shadowforge Key", "opens the Shadowforge doors" } } },
    { key = "brs",   name = "Blackrock Spire",      min = 55, max = 60, area = 1583, entrance = { 1428, 0.29, 0.38 },
        keys = { { 12344, "Seal of Ascension", "needed for Upper Blackrock Spire" } } },
    { key = "dme",   name = "Dire Maul",            min = 55, max = 60, area = 2557, entrance = { 1444, 0.59, 0.44 },
        keys = { { 18249, "Crescent Key", "opens the North and West wings" } } },
    { key = "strat", name = "Stratholme",           min = 58, max = 60, area = 2017, entrance = { 1423, 0.31, 0.15 },
        keys = { { 12382, "Key to the City", "opens the Service Entrance" } } },
    { key = "scholo", name = "Scholomance",         min = 58, max = 60, area = 2057, entrance = { 1422, 0.70, 0.73 },
        keys = { { 13704, "Skeleton Key", "needed to open the door" } } },
}
DG.AREA = {}
for _, g in ipairs(DG.LIST) do
    DG.AREA[g.area] = g
    for _, a in ipairs(g.alt or {}) do DG.AREA[a] = g end
end

local NEAR_BELOW, MAX_SHOWN, MAX_WALK = 3, 3, 20
DG.builds = 0

local function plain(v)
    if v == nil or (QG.IsSecret and QG.IsSecret(v)) then return nil end
    return v
end
local function level()
    local l = UnitLevel and plain(QG.SV(UnitLevel("player")))
    return tonumber(l) or 1
end
local function side()
    local f = UnitFactionGroup and plain(QG.SV(UnitFactionGroup("player")))
    return type(f) == "string" and f or nil
end
local function txt(v)
    v = plain(v)
    if QG.AsText and v then v = QG.AsText(v) end
    return (type(v) == "string" and v ~= "") and v or nil
end

function DG.ItemCount(itemId)
    if not itemId then return 0 end
    local fn = (C_Item and C_Item.GetItemCount) or GetItemCount
    if not fn then return 0 end
    local ok, n = pcall(fn, itemId)
    return ok and tonumber(plain(n)) or 0
end

local function itemName(itemId, fallback)
    if GetItemInfo then
        local ok, n = pcall(GetItemInfo, itemId)
        n = ok and txt(n)
        if n then return n end
    end
    local D = QG.Data
    local it = D and D.GetItem and D.GetItem(itemId)
    return (it and txt(it.name)) or fallback or ("Item " .. itemId)
end

-- Dungeons near your level (and your side), lowest first.
function DG.Near(lvl)
    lvl = lvl or level()
    local s = side()
    local out = {}
    for _, g in ipairs(DG.LIST) do
        if lvl >= g.min - NEAR_BELOW and lvl <= g.max and (not g.side or not s or g.side == s) then
            out[#out + 1] = g
        end
    end
    while #out > MAX_SHOWN do table.remove(out, 1) end
    return out
end

local function questName(qid)
    local D = QG.Data
    local q = D and D.GetQuest(qid)
    return (q and txt(q.name)) or ("Quest " .. qid)
end

local function fitsMe(q)
    local D = QG.Data
    local rc = tonumber(q.requiredClasses) or 0
    if rc > 0 and D.ClassMask and D.Band then
        local m = D.ClassMask(); if m > 0 and D.Band(rc, m) == 0 then return false end
    end
    local rr = tonumber(q.requiredRaces) or 0
    if rr > 0 and D.RaceMask and D.Band then
        local m = D.RaceMask(); if m > 0 and D.Band(rr, m) == 0 then return false end
    end
    if D.FactionOk and not D.FactionOk(q) then return false end
    return true
end

local function prevIds(qid, q)
    local D = QG.Data
    local out = {}
    for _, k in ipairs({ "preQuestSingle", "preQuestGroup" }) do
        for _, v in ipairs(type(q[k]) == "table" and q[k] or {}) do out[#out + 1] = tonumber(v) end
    end
    for _, v in ipairs((D.chainPrevOf and D.chainPrevOf[qid]) or {}) do out[#out + 1] = tonumber(v) end
    table.sort(out)
    return out
end

-- Walk back through prerequisites to the first step you can do now
-- (or are already doing). Returns stepId, "open"/"log" or nil.
function DG.FirstStep(qid)
    local D = QG.Data
    local seen = { [qid] = true }
    local frontier = { qid }
    for _ = 1, MAX_WALK do
        local nextFrontier = {}
        for _, id in ipairs(frontier) do
            local q = D.GetQuest(id)
            for _, p in ipairs(q and prevIds(id, q) or {}) do
                if p and not seen[p] then
                    seen[p] = true
                    local pq = D.GetQuest(p)
                    if pq and fitsMe(pq) and not D.IsQuestDone(p) then
                        if D.InLog(p) then return p, "log" end
                        if D.IsAvailable(pq) then return p, "open" end
                        nextFrontier[#nextFrontier + 1] = p
                    end
                end
            end
        end
        if #nextFrontier == 0 then return nil end
        frontier = nextFrontier
    end
    return nil
end

local function whereOf(qid)
    local D = QG.Data
    local g = D.QuestGiverSpot and D.QuestGiverSpot(qid)
    if not g then return nil end
    local name, zone = txt(g.name), txt(g.zone)
    return { mapID = g.mapID, x = g.x, y = g.y, name = name, zone = zone,
        text = (name and zone and (name .. ", " .. zone)) or name or zone }
end

------------------------------------------------------------------------
-- The checklist
------------------------------------------------------------------------
-- entry: { kind = "quest"/"chain"/"item"/"key", text, where, done, questId, itemId, spot }
local cache, dirty = {}, true

local function build(g)
    local D = QG.Data
    local lvl = level()
    local res = { dungeon = g, entries = {}, ready = 0, total = 0, knownQuestCount = 0, unknownQuantities = 0 }
    local add = function(e)
        res.entries[#res.entries + 1] = e
        res.total = res.total + 1
        if e.done then res.ready = res.ready + 1 end
    end
    local itemsWanted, itemSeen = {}, {}
    local function wantItems(q)
        for _, iid in ipairs(type(q.requiredSourceItems) == "table" and q.requiredSourceItems or {}) do
            iid = tonumber(iid)
            if iid and not itemSeen[iid] then itemSeen[iid] = true; itemsWanted[#itemsWanted + 1] = { iid, q.id } end
        end
    end
    local ids = {}
    for _, id in ipairs((D.dungeonQuests and D.dungeonQuests[g.area]) or {}) do ids[#ids + 1] = id end
    res.knownQuestCount = #ids
    table.sort(ids)
    for _, qid in ipairs(ids) do
        local q = D.GetQuest(qid)
        if q and q.name and fitsMe(q) and not (D.IsRepeatable and D.IsRepeatable(q)) and not D.IsQuestDone(qid)
            and (tonumber(q.requiredLevel) or 0) <= lvl + 2 then
            if D.InLog(qid) then
                add({ kind = "quest", questId = qid, done = true, text = questName(qid), where = "In your quest log" })
                wantItems(q)
            elseif D.IsAvailable(q) then
                local w = whereOf(qid)
                add({ kind = "quest", questId = qid, done = false, text = questName(qid),
                    where = w and w.text and ("Pick up from " .. w.text) or nil, spot = w })
                wantItems(q)
            else
                local step, how = DG.FirstStep(qid)
                if step then
                    local w = whereOf(step)
                    local wtxt = (how == "log") and ("Finish " .. questName(step) .. " first (in your log)")
                        or ("Start with " .. questName(step) .. (w and w.text and (" from " .. w.text) or ""))
                    add({ kind = "chain", questId = qid, stepId = step, done = false, text = questName(qid),
                        where = wtxt, spot = (how == "open") and w or nil })
                end
            end
        end
    end
    for _, pair in ipairs(itemsWanted) do
        local iid = pair[1]
        -- QuestieDB requiredSourceItems contains IDs only, not quantities.
        -- One in the bags is not evidence that the required amount is met.
        local owned = DG.ItemCount(iid)
        res.unknownQuantities = res.unknownQuantities + 1
        add({ kind = "item", itemId = iid, owned = owned, quantityKnown = false,
            done = false, text = itemName(iid) .. " (" .. owned .. " carried; amount needed unknown)",
            where = "For " .. questName(pair[2]) .. "; check the quest instructions for the amount needed" })
    end
    for _, k in ipairs(g.keys or {}) do
        local owned = DG.ItemCount(k[1])
        add({ kind = "key", itemId = k[1], owned = owned, required = 1, quantityKnown = true,
            done = owned >= 1, text = itemName(k[1], k[2]) .. " (" .. owned .. "/1)",
            where = "Key: " .. (k[3] or "for this dungeon") })
    end
    return res
end

function DG.Enabled() return QG:Get("dungeonPackingList") and true or false end

function DG.Get(g)
    local D = QG.Data
    if not (g and DG.Enabled() and D and D.GetQuest) then return nil end
    if D.IsReady and not D.IsReady() then return nil end
    if dirty then wipe(cache); dirty = false end
    local hit = cache[g.key]
    if hit then return hit end
    DG.builds = DG.builds + 1
    hit = build(g)
    cache[g.key] = hit
    return hit
end

function DG.List()
    local out = {}
    if not DG.Enabled() then return out end
    for _, g in ipairs(DG.Near()) do
        local r = DG.Get(g)
        if r then out[#out + 1] = r end
    end
    return out
end

function DG.SummaryText(r)
    if not r then return "" end
    if r.total == 0 then
        if (r.knownQuestCount or 0) == 0 then return "no quest preparation data found" end
        return "no matching preparation entries found"
    end
    local text = r.ready .. " of " .. r.total .. " listed entries ready"
    if (r.unknownQuantities or 0) > 0 then text = text .. "; item amounts need checking" end
    return text
end

function DG.AddToTooltip(tt, g)
    local r = DG.Get(g)
    if not (tt and r) then return false end
    local G = (QG.COLORS and QG.COLORS.goldText) or { 1, 0.82, 0 }
    QG.SafeTooltipSetText(tt, g.name, G[1], G[2], G[3])
    QG.SafeAddLine(tt, "Levels " .. g.min .. "-" .. g.max .. "   Packing list: " .. DG.SummaryText(r), 0.82, 0.90, 1.00)
    local shown = 0
    for _, e in ipairs(r.entries) do
        if shown >= 8 then
            QG.SafeAddLine(tt, "and " .. (#r.entries - shown) .. " more in Dungeon Packing List", 0.82, 0.90, 1.00)
            break
        end
        local c = e.done and { 0.25, 0.85, 0.35 } or { 1, 1, 1 }
        QG.SafeAddLine(tt, (e.done and "Done: " or "To do: ") .. e.text, c[1], c[2], c[3])
        if e.where and not e.done then QG.SafeAddLine(tt, "   " .. e.where, G[1], G[2], G[3], true) end
        shown = shown + 1
    end
    QG.SafeAddLine(tt, "Click to open the packing list.", 0.82, 0.90, 1.00, true)
    return true
end

------------------------------------------------------------------------
-- Map marks: dungeon entrances (Quest Log map + world map) and, when you
-- ask for it, the pickups of one dungeon.
------------------------------------------------------------------------
DG.view = nil          -- dungeon key whose pickups are shown on the map
local logPins, worldPins = {}, {}
local REF = "QuestingGateDungeons"

local function makePin(parent, size)
    local f = CreateFrame("Button", nil, parent)
    f:SetSize(size, size)
    local t = QG.SafeCreateTexture(f, nil, "ARTWORK", nil, 1)
    t:SetAllPoints()
    f.tex = t
    f:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if self.dungeon then
            DG.AddToTooltip(GameTooltip, self.dungeon)
        elseif self.entry then
            local G = (QG.COLORS and QG.COLORS.goldText) or { 1, 0.82, 0 }
            QG.SafeTooltipSetText(GameTooltip, self.entry.text, G[1], G[2], G[3])
            if self.entry.where then QG.SafeAddLine(GameTooltip, self.entry.where, 1, 1, 1, true) end
            QG.SafeAddLine(GameTooltip, "Pick up before " .. self.entryDungeon.name, 0.82, 0.90, 1.00, true)
        end
        GameTooltip:Show()
    end)
    f:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    f:SetScript("OnClick", function(self)
        if self.dungeon then
            if DG.ShowPackingList then DG.ShowPackingList(self.dungeon) else DG.OpenInLog(self.dungeon) end
        end
    end)
    return f
end

-- Marks to draw: { mapID, x, y, dungeon = g } or { ..., entry = e, entryDungeon = g }
function DG.Marks()
    local out = {}
    if not (DG.Enabled() and QG:Get("mapDungeonMarks")) then return out end
    for _, g in ipairs(DG.Near()) do
        local e = g.entrance
        if e then out[#out + 1] = { mapID = e[1], x = e[2], y = e[3], dungeon = g } end
        if DG.view == g.key then
            local r = DG.Get(g)
            for _, en in ipairs(r and r.entries or {}) do
                local s = en.spot
                if s and s.mapID and s.x and s.y and not en.done then
                    out[#out + 1] = { mapID = s.mapID, x = s.x, y = s.y, entry = en, entryDungeon = g }
                end
            end
        end
    end
    return out
end

local function dress(p, m)
    p.dungeon, p.entry, p.entryDungeon = m.dungeon, m.entry, m.entryDungeon
    if m.dungeon then
        p.tex:SetTexture(QG.MEDIA .. "dungeon_mark"); p.tex:SetTexCoord(0, 1, 0, 1)
    else
        p.tex:SetTexture(QG.MEDIA .. "qicon_available"); p.tex:SetTexCoord(0, 1, 0, 1)
    end
end

local function hideFrom(list, i) for k = i, #list do list[k]:Hide(); list[k].dungeon = nil; list[k].entry = nil end end

function DG.SyncLogPins()
    local M = QG.LogMap
    if not (M and M.GetArt) then return 0 end
    local art, layer, mapID = M:GetArt()
    if not (art and layer and mapID and art.GetWidth) then hideFrom(logPins, 1); return 0 end
    local w, h = art:GetWidth() or 0, art:GetHeight() or 0
    local n = 0
    for _, m in ipairs(DG.Marks()) do
        local x, y = m.x, m.y
        if m.mapID ~= mapID then x, y = QG.Providers.Project(m.mapID, m.x, m.y, mapID) end
        if x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
            n = n + 1
            local p = logPins[n] or makePin(layer, 24); logPins[n] = p
            if p.GetParent and p:GetParent() ~= layer then p:SetParent(layer) end
            p:SetFrameLevel((layer:GetFrameLevel() or 1) + 18)
            p:ClearAllPoints(); p:SetPoint("CENTER", layer, "TOPLEFT", x * w, -y * h)
            dress(p, m); p:Show()
        end
    end
    hideFrom(logPins, n + 1)
    DG.logPinCount = n
    return n
end

function DG.SyncWorldPins()
    local lib = QG.GetHBDPins and QG.GetHBDPins()
    if not (lib and lib.AddWorldMapIconMap) then return 0 end
    pcall(lib.RemoveAllWorldMapIcons, lib, REF)
    local show = _G.HBD_PINS_WORLDMAP_SHOW_CONTINENT or 2
    local n = 0
    for _, m in ipairs(DG.Marks()) do
        n = n + 1
        local p = worldPins[n] or makePin(UIParent, 24); worldPins[n] = p
        dress(p, m)
        if pcall(lib.AddWorldMapIconMap, lib, REF, p, m.mapID, m.x, m.y, show) then p:Show() else p:Hide(); n = n - 1 end
    end
    hideFrom(worldPins, n + 1)
    DG.worldPinCount = n
    return n
end

function DG.SyncMapPins()
    DG.SyncLogPins()
    local wmf = _G.WorldMapFrame
    if wmf and wmf.IsShown and wmf:IsShown() then DG.SyncWorldPins() end
end

function DG.SetView(key)
    DG.view = key
    DG.SyncMapPins()
    if QG.RefreshQuestLogList then QG.RefreshQuestLogList() end
end

function DG.ShowEntry(e, g, mapAlreadyOpen)
    local s = e and e.spot
    if not s then return end
    if DG.view ~= g.key then DG.SetView(g.key) end
    if not mapAlreadyOpen and QG.LogMap and QG.LogMap.SetMap and s.mapID then pcall(QG.LogMap.SetMap, QG.LogMap, s.mapID) end
    if QG.Way and QG.Way.Set and s.mapID then QG.Way.Set(s.mapID, s.x, s.y, e.text) end
end

function DG.ShowEntrance(g, mapAlreadyOpen)
    local e = g and g.entrance
    if not e then return end
    if not mapAlreadyOpen and QG.LogMap and QG.LogMap.SetMap then pcall(QG.LogMap.SetMap, QG.LogMap, e[1]) end
    if QG.Way and QG.Way.Set then QG.Way.Set(e[1], e[2], e[3], g.name) end
end

-- Open the existing quest-log checklist at this dungeon.
function DG.OpenInLog(g)
    if QG.OpenDungeonPackingList then return QG:OpenDungeonPackingList(g) end
end

-- Standalone reader shares records and actions with existing map/log tools.
local packingWindow
function DG.PackingRows(g)
    if not DG.Enabled() then return {{text="Dungeon packing lists are turned off in Settings."}} end
    local D=QG.Data
    if not D or not D.GetQuest or (D.IsReady and not D.IsReady()) then
        return {{text="Quest information is still loading. This list will update when it is ready."}}
    end
    local lists=g and {DG.Get(g)} or DG.List()
    if #lists==0 then return {{text="No dungeons in the current nearby-level list. This is not a complete list of every dungeon."}} end
    local rows={}
    for _,r in ipairs(lists) do
        local dungeon=r.dungeon
        rows[#rows+1]={heading=true,dungeon=dungeon,text=dungeon.name.." — "..DG.SummaryText(r),action=dungeon.entrance and "Entrance" or nil}
        for _,e in ipairs(r.entries) do
            rows[#rows+1]={entry=e,dungeon=dungeon,text=(e.done and "Ready: " or "Check: ")..e.text..(e.where and ("\n"..e.where) or ""),
                action=e.spot and "Show pickup" or (e.questId and "View quest" or nil)}
        end
    end
    return rows
end
function DG.PackingAction(row)
    if not row or not row.action then return false end
    local entrance = row.heading and row.dungeon and row.dungeon.entrance
    local spot = row.entry and row.entry.spot
    local questID = row.entry and (row.entry.stepId or row.entry.questId)
    local mapID = entrance and entrance[1] or spot and spot.mapID
    if mapID and QG.OpenQuestLogMap and QG:OpenQuestLogMap(mapID) then
        if entrance then DG.ShowEntrance(row.dungeon, true) else DG.ShowEntry(row.entry, row.dungeon, true) end
        if packingWindow and packingWindow:IsShown() and QG.LogMap and QG.LogMap.OfferUnavailableReturn then
            local dungeon = packingWindow.dungeon or row.dungeon
            QG.LogMap:OfferUnavailableReturn(mapID, "Back to packing list", function() DG.ShowPackingList(dungeon) end)
        end
    elseif not entrance and not spot and questID and QG.OpenQuestLog and QG:OpenQuestLog(questID) ~= false then
        -- The existing quest log returns false if its window could not build.
    else
        if QG.Print then QG:Print("Couldn't open that checklist destination.") end
        return false
    end
    if packingWindow then packingWindow:Hide() end
    return true
end
local PACK_W, PACK_H = 948, 640
local GOLD = {1, 0.82, 0.15}
local MUTED = {0.78, 0.75, 0.68}
local WHITE = {0.96, 0.94, 0.89}
local ZONE_ART = {
    [1413] = "zone_barrens", [1420] = "zone_tirisfal", [1436] = "zone_westfall",
}
local function label(parent, message, font, color)
    local t = QG:Label(parent, message, font, color[1], color[2], color[3])
    t:SetJustifyH("LEFT")
    return t
end
local function setPackingScroll(f, offset)
    if f.scroll.ScrollBar then f.scroll.ScrollBar:SetValue(offset) else f.scroll:SetVerticalScroll(offset) end
end

local function makePackingWindow()
    if packingWindow then return packingWindow end
    local f = CreateFrame("Frame", "QuestingGateDungeonPackingList", UIParent)
    f:SetSize(PACK_W, PACK_H); f:SetPoint("CENTER"); f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true); f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    local deco = QG:Decorate(f, {scale = 0.3, title = "Dungeon Preparation", crest = false, titleFont = "QGLogPlaque"})
    if deco and deco.plaque and deco.title then
        deco.plaque:SetWidth(294)
        deco.title:SetWidth(252)
    end
    local fill = QG.SafeCreateTexture(f, nil, "BACKGROUND", nil, -6)
    fill:SetTexture(QG.MEDIA .. "panel_fill"); fill:SetPoint("TOPLEFT", 6, -6); fill:SetPoint("BOTTOMRIGHT", -6, 6)
    local close = QG:LitaClose(f, 20, function() f:Hide() end)
    close:SetPoint("TOPRIGHT", -10, -10)

    local sidebar = QG:LitaInset(f)
    f.sidebar = sidebar
    if sidebar.qgInsetBorder and QG.NineSlice then
        sidebar.qgInsetBorder:Hide()
        QG:NineSlice(sidebar, "atlas_band_brass", 21, 23, "BORDER", 1)
    end
    sidebar:SetPoint("TOPLEFT", 20, -53); sidebar:SetPoint("BOTTOMLEFT", 20, 76)
    sidebar:SetWidth(205)
    local sideTitle = label(sidebar, "Nearby dungeons", "QGFontHeader", GOLD)
    sideTitle:SetPoint("TOPLEFT", 16, -14)
    local sideRule = QG:GoldDivider(sidebar)
    sideRule:SetPoint("TOPLEFT", 14, -41); sideRule:SetPoint("TOPRIGHT", -14, -41)
    f.nearby = {}
    f.nearbyNote = label(sidebar, "Based on your character's level. Other dungeons can be opened from the map.", "QGFontHelp", MUTED)
    f.nearbyNote:SetPoint("TOPLEFT", 14, -221); f.nearbyNote:SetPoint("RIGHT", -14, 0)
    f.nearbyNote:SetWordWrap(true)

    local hero = QG:LitaInset(f)
    if hero.qgInsetBorder and QG.NineSlice then
        hero.qgInsetBorder:Hide()
        QG:NineSlice(hero, "atlas_hub_brass", 20, 23, "BORDER", 1)
    end
    hero:SetPoint("TOPLEFT", 238, -53); hero:SetPoint("TOPRIGHT", -20, -53); hero:SetHeight(153)
    f.heroMap = CreateFrame("Frame", nil, hero)
    f.heroMap:SetPoint("LEFT", 9, 0); f.heroMap:SetSize(318, 130)
    if QG.PassMouse then QG.PassMouse(f.heroMap) end
    f.art = QG.SafeCreateTexture(hero, nil, "ARTWORK", nil, 0)
    local caption = CreateFrame("Frame", nil, hero)
    caption:SetSize(318, 20); caption:SetPoint("BOTTOMLEFT", 9, 12)
    if QG.PassMouse then QG.PassMouse(caption) end
    local captionBg = QG.SafeCreateTexture(caption, nil, "BACKGROUND")
    captionBg:SetAllPoints(); captionBg:SetColorTexture(0, 0, 0, 0.8)
    f.artLabel = label(caption, "", "QGFontHelp", WHITE)
    f.artLabel:SetPoint("LEFT", 7, 0)
    f.heroTitle = label(hero, "", "QGFontHeader", GOLD)
    f.heroTitle:SetPoint("TOPLEFT", 344, -17); f.heroTitle:SetPoint("RIGHT", -16, 0)
    f.heroTitle:SetWordWrap(true)
    f.heroMeta = label(hero, "", "QGFontLabel", WHITE)
    f.heroMeta:SetPoint("TOPLEFT", f.heroTitle, "BOTTOMLEFT", 0, -6); f.heroMeta:SetPoint("RIGHT", -16, 0)
    f.heroMeta:SetWordWrap(true)
    f.entrance = QG:LitaButton(hero, "Show entrance", 162, 29, function() DG.PackingAction(f.entranceRow) end, "gold")
    f.entrance:SetPoint("BOTTOMLEFT", 344, 15)

    local introduction = label(f, "Preparation from known quest data", "QGFontLabel", GOLD)
    introduction:SetPoint("TOPLEFT", 250, -217)
    local well = QG:LitaInset(f)
    well:SetPoint("TOPLEFT", 238, -241); well:SetPoint("BOTTOMRIGHT", -20, 76)
    f.scroll = CreateFrame("ScrollFrame", "QuestingGateDungeonPackingScroll", well, "UIPanelScrollFrameTemplate")
    f.scroll:SetPoint("TOPLEFT", 12, -10); f.scroll:SetPoint("BOTTOMRIGHT", -30, 10)
    f.content = CreateFrame("Frame", nil, f.scroll)
    f.content:SetSize(644, 1); f.scroll:SetScrollChild(f.content)
    QG:LitaScrollBar(f.scroll)
    f.scroll:EnableMouseWheel(true)
    f.scroll:SetScript("OnMouseWheel", function(self, delta)
        local maximum = math.max(0, f.content:GetHeight() - self:GetHeight())
        setPackingScroll(f, math.max(0, math.min(maximum, (self:GetVerticalScroll() or 0) - delta * 32)))
    end)

    local footer = QG:LitaInset(f)
    footer:SetPoint("BOTTOMLEFT", 20, 15); footer:SetPoint("BOTTOMRIGHT", -20, 15); footer:SetHeight(48)
    local help = label(footer, "Check the quest instructions when an item amount is unknown.", "QGFontHelp", WHITE)
    help:SetPoint("LEFT", 33, 0); help:SetWidth(450); help:SetWordWrap(true)
    local logLabel = label(footer, "Also show in Quest Log", "QGFontLabel", WHITE)
    logLabel:SetPoint("RIGHT", -36, 0)
    f.logToggle = QG:LitaCheck(footer, 23)
    f.logToggle:SetPoint("RIGHT", logLabel, "LEFT", -7, 0)
    f.logToggle:SetScript("OnClick", function(self)
        QG:Set("dungeonPackingLog", self:GetChecked() and true or false)
    end)
    f.rows = {}; f:Hide(); packingWindow = f
    if UISpecialFrames then table.insert(UISpecialFrames, "QuestingGateDungeonPackingList") end
    return f
end

local function showNearby(f, available, selected)
    for i, g in ipairs(available) do
        local button = f.nearby[i]
        if not button then
            button = QG:LitaButton(f.sidebar, "", 179, 33, function(self)
                DG.ShowPackingList(self.dungeon)
            end, "gold")
            button:SetPoint("TOPLEFT", 13, -52 - (i - 1) * 39)
            local icon = QG.SafeCreateTexture(button, nil, "OVERLAY")
            icon:SetTexture(QG.MEDIA .. "dungeon_mark")
            icon:SetSize(19, 19); icon:SetPoint("LEFT", 9, 0)
            -- The stock button moves its own label on press. Keep this
            -- independently anchored label clear of the entrance icon.
            button.title = label(button, "", "QGLogButton", GOLD)
            button.title:SetPoint("LEFT", 34, 1)
            button.title:SetWidth(130); button.title:SetJustifyH("LEFT")
            button.title:SetWordWrap(false)
            button.tip = function(tooltip)
                if button.dungeon then QG.SafeTooltipSetText(tooltip, button.dungeon.name, 1, 1, 1) end
            end
            f.nearby[i] = button
        end
        button.dungeon = g
        local current = selected and selected.key == g.key
        QG.SafeSetText(button.title, g.name)
        button:SetActive(current)
        button:Show()
    end
    for i = #available + 1, #f.nearby do f.nearby[i]:Hide(); f.nearby[i].dungeon = nil end
end

local function showDungeonHeader(f, g, entranceRow)
    QG.SafeSetText(f.heroTitle, g and g.name or "Choose a dungeon")
    local mapID = g and g.entrance and g.entrance[1]
    local zoneName
    if mapID and C_Map and C_Map.GetMapInfo then
        local ok, mapInfo = pcall(C_Map.GetMapInfo, mapID)
        if ok and type(mapInfo) == "table" and not (QG.IsSecretTable and QG.IsSecretTable(mapInfo)) then
            zoneName = txt(rawget(mapInfo, "name"))
        end
    end
    local levels = g and g.min and g.max and string.format("Levels %d–%d", g.min, g.max)
    QG.SafeSetText(f.heroMeta, (levels and zoneName and (levels .. "  ·  " .. zoneName)) or levels or zoneName or "")
    local entrance = g and g.entrance
    local paintedEntrance = g and g.key == "dm"
    local hasMap = not paintedEntrance and entrance and QG.PaintGuideMapPreview
        and QG:PaintGuideMapPreview(f.heroMap, mapID, 318, 130, entrance[2], entrance[3])
    if hasMap then
        f.heroMap:Show(); f.art:Hide()
        QG.SafeSetText(f.artLabel, "Entrance on the game map")
    else
        f.heroMap:Hide(); f.art:Show()
        local pictures = QG.GuideFormat and QG.GuideFormat.PICTURES
        local art = paintedEntrance and { file = QG.MEDIA .. "approved_deadmines" }
            or (pictures and ZONE_ART[mapID] and pictures[ZONE_ART[mapID]])
        f.art:SetTexture(art and art.file or QG.MEDIA .. "guides\\step_dungeon")
        f.art:ClearAllPoints()
        f.art:SetPoint("LEFT", art and 9 or 110, 0)
        f.art:SetSize(art and 318 or 110, art and 130 or 110)
        f.art:SetTexCoord(0, 1, art and not paintedEntrance and 0.09 or 0, art and not paintedEntrance and 0.91 or 1)
        QG.SafeSetText(f.artLabel, paintedEntrance and "The Deadmines entrance illustration"
            or (art and "Entrance area illustration" or ""))
    end
    f.entranceRow = entranceRow
    if entranceRow and entranceRow.heading and entranceRow.action then f.entrance:Show() else f.entrance:Hide() end
end

local function packingSections(rows)
    if not rows[1] or not rows[1].heading then return rows end
    local result = {}
    for _, done in ipairs({true, false}) do
        result[#result + 1] = {section = true, done = done, text = done and "Ready" or "Check before you go",
            detail = done and "Quests in your log and keys you have." or "Quests, pickups and items to check before entering."}
        local first = #result
        for _, row in ipairs(rows) do
            if row.entry and (row.entry.done == true) == done then
                result[#result + 1] = {
                    entry = row.entry, dungeon = row.dungeon, action = row.action,
                    text = row.entry.text, detail = row.entry.where, done = row.entry.done,
                }
            end
        end
        if #result == first then
            result[#result + 1] = {text = done and "No listed quests or items are ready yet." or "Nothing else is listed for this dungeon."}
        end
    end
    return result
end

function DG.RefreshPackingList(reset)
    local f = packingWindow
    if not f or not f:IsShown() then return end
    local available = DG.Near()
    local selected = f.dungeon or available[1]
    if f.dungeon then
        local listed = false
        for _, g in ipairs(available) do if g.key == f.dungeon.key then listed = true; break end end
        if not listed then table.insert(available, 1, f.dungeon) end
    end
    showNearby(f, available, selected)
    local records = DG.PackingRows(selected)
    showDungeonHeader(f, selected, records[1])
    f.logToggle:SetChecked(QG:Get("dungeonPackingLog") == true)
    local rows = packingSections(records)
    local width = math.max(120, f.scroll:GetWidth() - 4)
    f.content:SetWidth(width)
    local y = 0
    for i, row in ipairs(rows) do
        local view = f.rows[i]
        if not view then
            view = CreateFrame("Frame", nil, f.content)
            view.label = label(view, "", "QGFontLabel", WHITE)
            view.label:SetPoint("TOPLEFT", 31, -4); view.label:SetWordWrap(true)
            view.detail = label(view, "", "QGFontHelp", WHITE)
            view.detail:SetPoint("TOPLEFT", view.label, "BOTTOMLEFT", 0, -3); view.detail:SetWordWrap(true)
            view.flag = QG.SafeCreateTexture(view, nil, "ARTWORK", nil, 1)
            view.flag:SetTexture(QG.MEDIA .. "check")
            view.flag:SetPoint("TOPLEFT", 5, -4); view.flag:SetSize(20, 20)
            view.band = QG.SafeCreateTexture(view, nil, "BACKGROUND", nil, -2)
            view.band:SetAllPoints()
            view.band:SetColorTexture(0.39, 0.23, 0.08, 0.38)
            if view.label.SetNonSpaceWrap then view.label:SetNonSpaceWrap(true) end
            view.button = QG:LitaButton(view, "", 116, 24, function() DG.PackingAction(view.data) end, "gold")
            view.button:SetPoint("TOPRIGHT", 0, -3)
            view.rule = QG.SafeCreateTexture(view, nil, "BACKGROUND", nil, -1)
            view.rule:SetColorTexture(0.64, 0.48, 0.21, 0.28)
            view.rule:SetPoint("BOTTOMLEFT", 2, 0); view.rule:SetPoint("BOTTOMRIGHT"); view.rule:SetHeight(1)
            f.rows[i] = view
        end
        view.data = row; view:ClearAllPoints(); view:SetPoint("TOPLEFT", 0, -y); view:SetWidth(width)
        local textWidth = width - (row.action and 158 or 38)
        view.label:SetWidth(textWidth); view.label:SetHeight(0)
        view.detail:SetWidth(textWidth); view.detail:SetHeight(0)
        QG.SafeSetText(view.label, row.text)
        local color = (row.section or row.entry) and GOLD or MUTED
        view.label:SetTextColor(color[1], color[2], color[3])
        if row.section then view.band:Show() else view.band:Hide() end
        if row.section or row.entry then
            view.flag:SetTexCoord(row.done and 0.50 or 0, row.done and 0.75 or 0.25, 0, 1)
            view.flag:Show()
        else
            view.flag:Hide()
        end
        local textHeight = view.label:GetStringHeight() + 12
        if row.detail then
            QG.SafeSetText(view.detail, row.detail)
            view.detail:Show()
            textHeight = textHeight + view.detail:GetStringHeight() + 3
        else
            view.detail:Hide()
        end
        local height = math.max(row.action and 30 or 23, textHeight)
        view:SetHeight(height); view:Show()
        if row.action then view.button:SetText(row.action); view.button:Show() else view.button:Hide() end
        y = y + height + (row.section and 3 or 6)
    end
    for i = #rows + 1, #f.rows do f.rows[i]:Hide(); f.rows[i].data = nil end
    f.content:SetHeight(math.max(1, y))
    setPackingScroll(f, reset and 0 or math.min(f.scroll:GetVerticalScroll() or 0, math.max(0, y - f.scroll:GetHeight())))
end

local function fitPackingWindow(f)
    local width, height = UIParent:GetWidth(), UIParent:GetHeight()
    f:SetScale(math.min(1, math.max(0.1, (width - 30) / PACK_W), math.max(0.1, (height - 30) / PACK_H)))
end

function DG.ShowPackingList(g)
    local f = makePackingWindow()
    f.dungeon = g
    fitPackingWindow(f)
    f:Show()
    DG.RefreshPackingList(true)
    return f
end

local function resizePackingList()
    if packingWindow and packingWindow:IsShown() then
        fitPackingWindow(packingWindow)
        DG.RefreshPackingList(false)
    end
end
QG:RegisterEvent("DISPLAY_SIZE_CHANGED", resizePackingList)
QG:RegisterEvent("UI_SCALE_CHANGED", resizePackingList)
QG:On("TEXT_SCALED", function() DG.RefreshPackingList(false) end)

local hooked
function DG.HookLogMap()
    if hooked or not (QG.LogMap and QG.LogMap.RefreshPins and hooksecurefunc) then return end
    hooked = true
    hooksecurefunc(QG.LogMap, "RefreshPins", function() DG.SyncLogPins() end)
end

------------------------------------------------------------------------
-- Staleness: rebuilt only on demand after something changed.
------------------------------------------------------------------------
local function stale() dirty = true; DG.RefreshPackingList(false) end
DG.MarkDirty = stale
function DG._reset() wipe(cache); dirty = true; DG.builds = 0; DG.view = nil end
for _, ev in ipairs({ "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED", "BAG_UPDATE_DELAYED", "PLAYER_LEVEL_UP" }) do
    QG:RegisterEvent(ev, stale)
end
QG:On("DATA_READY", stale)
local worldHooked = false
local function hookWorld()
    local wmf = _G.WorldMapFrame
    if worldHooked or not (wmf and wmf.HookScript) then return end
    worldHooked = pcall(wmf.HookScript, wmf, "OnShow", function() DG.SyncWorldPins() end)
end
QG:On("LOGIN", function() DG.HookLogMap(); hookWorld() end)
QG:RegisterEvent("ADDON_LOADED", function(name) if name == "Blizzard_WorldMap" then hookWorld() end end)
QG:On("SETTING_CHANGED", function(key)
    if key == "dungeonPackingLog" then DG.RefreshPackingList(false); return end
    if key == "dungeonPackingList" or key == "mapDungeonMarks" or key == "*" then
        stale(); DG.SyncMapPins()
        if QG.RefreshQuestLogList then QG.RefreshQuestLogList() end
    end
end)
