-- Questing Gate - Data helpers for 1.5.0 (quest kinds, chains, drop rates,
-- townsfolk, routes, search, zone lists). Talks only to QG.Data / QG.Providers.
-- QuestieDB is read at runtime through the provider; nothing is copied.
local _, QG = ...

local D = QG.Data
local P = QG.Providers

local function okp(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c, d = pcall(fn, ...)
    if ok then return a, b, c, d end
end

local function band(a, b)
    -- Always a 53-bit-safe AND. LuaBitOp / bit32 truncate at 32 bits and
    -- would drop Forever race-mask bits 32 and 33 (QuestieDB's own comment
    -- calls this out). The math loop is exact for every integer the
    -- double can hold.
    a, b = math.floor(tonumber(a) or 0), math.floor(tonumber(b) or 0)
    if a < 0 then a = a % 2^53 end
    if b < 0 then b = b % 2^53 end
    local r, p = 0, 1
    while a > 0 and b > 0 do
        if a % 2 == 1 and b % 2 == 1 then r = r + p end
        a, b, p = math.floor(a / 2), math.floor(b / 2), p * 2
    end
    return r
end

local function asQuest(q)
    if type(q) == "number" then return D.GetQuest(q), q end
    if type(q) == "table" then return q, q.id end
    return nil, nil
end

------------------------------------------------------------------------
-- Quest kind (daily / holiday / PvP / dungeon / item-started / normal)
-- Flags: public WoW questFlags and QuestSort.dbc IDs (negative zoneOrSort).
-- We do not copy anyone's quest lists.
------------------------------------------------------------------------
-- Holiday / world-event sort IDs from the public QuestSort table.
local HOLIDAY_SORT = {
    [-22] = true, [-81] = true, [-82] = true, [-141] = true,
    [-161] = true, [-162] = true, [-181] = true, [-201] = true,
    [-221] = true, [-241] = true, [-261] = true, [-262] = true,
    [-263] = true, [-264] = true, [-283] = true, [-284] = true,
    [-285] = true, [-301] = true, [-341] = true, [-372] = true,
    [-373] = true, [-374] = true, [-375] = true, [-376] = true,
}
-- Game quest-tag IDs (public): 81 dungeon, 82 raid, 62 raid (classic), 88/89 used as instance in our log.
local DUNGEON_TAGS = { [81] = true, [82] = true, [62] = true, [88] = true, [89] = true, [85] = true }
local PVP_TAGS = { [41] = true, [1] = false }
-- questFlags bit 12 (0x1000) is Daily in TBC+; bit 6 (0x40) is Raid.
local FLAG_DAILY, FLAG_RAID, FLAG_PVP = 0x1000, 0x40, 0x20000

local function gameTag(questId)
    if not questId or not C_QuestLog or not C_QuestLog.GetQuestTagInfo then return nil end
    local ok, ti = pcall(C_QuestLog and C_QuestLog.GetQuestTagInfo, questId)
    if ok and type(ti) == "table" then return ti.tagID, ti.tagName end
    if ok and type(ti) == "number" then return ti end
    return nil
end

function D.QuestFlags(q)
    local Q, id = asQuest(q)
    local f = { daily = false, holiday = false, pvp = false, dungeon = false, item = false, repeatable = false }
    if Q then
        local z = tonumber(Q.zoneOrSort)
        local qf = tonumber(Q.questFlags) or 0
        local sf = tonumber(Q.specialFlags) or 0
        if z == -21 or band(qf, FLAG_DAILY) ~= 0 then f.daily = true end
        if z and HOLIDAY_SORT[z] then f.holiday = true end
        if z == -25 or band(qf, FLAG_PVP) ~= 0 then f.pvp = true end
        if band(qf, FLAG_RAID) ~= 0 then f.dungeon = true end
        if (Q.sourceItemId and Q.sourceItemId > 0) or (Q.requiredSourceItems and Q.requiredSourceItems[1]) then
            f.item = true
        end
        if Q.starters then
            for _, s in ipairs(Q.starters) do if s.kind == "item" then f.item = true end end
        end
        -- specialFlags bit 1 is the usual "repeatable" mark
        if band(sf, 1) ~= 0 then f.repeatable = true end
    end
    local tag = gameTag(id)
    if tag then
        if DUNGEON_TAGS[tag] then f.dungeon = true end
        if tag == 41 then f.pvp = true end
        if tag == 64 or tag == 62 and not f.dungeon then
            -- some clients use 64 for daily; 62 is raid in our log table (already dungeon)
        end
    end
    if QuestFlagsPVP and id and GetQuestID and GetQuestID() == id then
        local ok, r = pcall(QuestFlagsPVP)
        if ok and r then f.pvp = true end
    end
    return f
end

function D.QuestKind(q)
    local f = D.QuestFlags(q)
    if f.daily then return "daily", f end
    if f.holiday then return "holiday", f end
    if f.pvp then return "pvp", f end
    if f.dungeon then return "dungeon", f end
    if f.item then return "item", f end
    if f.repeatable then return "repeatable", f end
    return "normal", f
end

-- Auto-accept type gates (item 38). Defaults keep 1.4.0 behaviour:
-- dungeon and event ON, PvP OFF (never auto-accept a PvP-flagging quest
-- unless the player turns that switch on).
function D.AllowAutoType(q)
    local f = D.QuestFlags(q)
    if f.pvp and not QG:Get("autoAcceptPvP") then return false end
    if f.dungeon and not QG:Get("autoAcceptDungeon") then return false end
    if f.holiday and not QG:Get("autoAcceptEvent") then return false end
    return true
end

function D.InLevelRange(q)
    if not QG:Get("mapLevelFilter") then return true end
    local Q = asQuest(q)
    if not Q then return true end
    local player = (UnitLevel and QG.SV(UnitLevel("player"))) or 1
    local req = tonumber(Q.requiredLevel) or 1
    local maxL = tonumber(Q.requiredMaxLevel) or 0
    if player < req then return false end
    if maxL > 0 and player > maxL then return false end
    local level = tonumber(Q.level) or req
    local green = (GetQuestGreenRange and GetQuestGreenRange()) or 8
    -- Around the player's level: hide trivial (below green) and red
    -- (typically 5+ above). A setting (mapLevelFilter off, or
    -- mapShowTrivial on for the low end) brings them back.
    -- 2.0.1 fix: the comment above promised it, but the low end was
    -- still hidden with mapShowTrivial on. Now it is honoured.
    if level > 0 and level < player - green and not QG:Get("mapShowTrivial") then return false end
    if level > player + 5 then return false end
    return true
end

------------------------------------------------------------------------
-- Next-in-chain
------------------------------------------------------------------------
function D.NextQuests(q)
    local Q, id = asQuest(q)
    local out = {}
    if not Q then return out end
    local function add(qid)
        qid = tonumber(qid)
        if not qid or qid <= 0 then return end
        local n = D.GetQuest(qid)
        out[#out + 1] = { id = qid, name = (n and n.name) or ("Quest " .. qid) }
    end
    if Q.nextQuest and Q.nextQuest > 0 then add(Q.nextQuest) end
    if type(Q.childQuests) == "table" then
        for _, c in ipairs(Q.childQuests) do add(c) end
    end
    if Q.breadcrumbFor and Q.breadcrumbFor > 0 then add(Q.breadcrumbFor) end
    -- de-dupe
    local seen, uniq = {}, {}
    for _, r in ipairs(out) do
        if not seen[r.id] then seen[r.id] = true; uniq[#uniq + 1] = r end
    end
    return uniq
end

------------------------------------------------------------------------
-- Drop rates: our own recorded rate first; then a runtime read of
-- LibQuestieDB Support.Get("DropDB") if that module is present. We never
-- copy those tables into the addon.
------------------------------------------------------------------------
local function supportDrop(itemId, npcId)
    local L = _G.LibQuestieDB
    local get = L and L.Support and L.Support.Get
    if type(get) ~= "function" then return nil end
    local db = okp(get, "DropDB")
    if type(db) ~= "table" then return nil end
    if type(db.GetItemDroprate) == "function" then
        local r = okp(db.GetItemDroprate, itemId, npcId)
        if type(r) == "table" and type(r[1]) == "number" and r[1] >= 0 then return r[1] end
        if type(r) == "number" and r >= 0 then return r end
    end
    for _, key in ipairs({ "tableCorrections", "tablePserver", "tableWowhead" }) do
        local t = db[key]
        local v = type(t) == "table" and t[itemId] and t[itemId][npcId]
        if type(v) == "number" and v >= 0 then return v end
    end
    return nil
end

function D.DropRate(itemId, npcId)
    if not itemId or not npcId then return nil, nil end
    local ours = P.OwnDropRate and P.OwnDropRate(itemId, npcId)
    if type(ours) == "number" then return ours, "recorded" end
    local theirs = supportDrop(itemId, npcId)
    if type(theirs) == "number" then return theirs, "database" end
    return nil, nil
end

function D.FormatDropRate(itemId, npcId)
    local r, src = D.DropRate(itemId, npcId)
    if not r then return nil end
    local s
    if r >= 10 then s = string.format("%.0f%%", r)
    elseif r >= 1 then s = string.format("%.1f%%", r)
    else s = string.format("%.2f%%", r) end
    if src == "recorded" then s = s .. " (yours)" end
    return s
end

------------------------------------------------------------------------
-- Townsfolk index (runtime, from npcFlags + object names + our recorder)
------------------------------------------------------------------------
-- Public UNIT_NPC_FLAG bits (Classic).
local F_TRAINER      = 0x00000010 + 0x00000020 + 0x00000040
local F_VENDOR_BASE  = 0x00000080
local F_VENDOR_AMMO  = 0x00000100
local F_VENDOR_FOOD  = 0x00000200
local F_VENDOR_POISON = 0x00000400
local F_VENDOR_REAGENT = 0x00000800
local F_REPAIR       = 0x00001000
local F_VENDOR       = F_VENDOR_BASE + F_VENDOR_AMMO + F_VENDOR_FOOD + F_VENDOR_POISON + F_VENDOR_REAGENT + F_REPAIR
local F_FLIGHT       = 0x00002000
local F_SPIRIT       = 0x00004000 + 0x00008000
local F_INN          = 0x00010000
local F_BANKER       = 0x00020000
local F_BATTLEMASTER = 0x00100000
local F_AUCTIONEER   = 0x00200000
local F_STABLE       = 0x00400000
local F_MAIL         = 0x04000000

local TOWN_ROLES = { "flight", "inn", "mailbox", "trainer", "classtrainer", "profession",
    "vendor", "meeting", "banker", "auctioneer", "stable", "spirit", "battlemaster",
    "repair", "food", "reagent", "ammo", "weaponmaster", "barber", "transmog" }
D.townsfolk = { flight = {}, inn = {}, mailbox = {}, trainer = {}, classtrainer = {}, profession = {},
    vendor = {}, meeting = {}, banker = {}, auctioneer = {}, stable = {}, spirit = {},
    battlemaster = {}, repair = {}, food = {}, reagent = {}, ammo = {},
    weaponmaster = {}, barber = {}, transmog = {} }
D.townsfolkReady = false
D.townsfolkBuilding = false

local function classifyFlags(flags, sub)
    local roles = {}
    flags = tonumber(flags) or 0
    sub = type(sub) == "string" and sub:lower() or ""
    if band(flags, F_FLIGHT) ~= 0 or sub:find("flight", 1, true) then roles[#roles + 1] = "flight" end
    if band(flags, F_INN) ~= 0 or sub:find("innkeeper", 1, true) then roles[#roles + 1] = "inn" end
    if band(flags, F_TRAINER) ~= 0 or sub:find("trainer", 1, true) then roles[#roles + 1] = "trainer" end
    if band(flags, F_VENDOR) ~= 0 or sub:find("vendor", 1, true) or sub:find("merchant", 1, true) then
        roles[#roles + 1] = "vendor"
    end
    if band(flags, F_MAIL) ~= 0 or sub:find("mailbox", 1, true) then roles[#roles + 1] = "mailbox" end
    if band(flags, F_BANKER) ~= 0 or sub:find("banker", 1, true) then roles[#roles + 1] = "banker" end
    if band(flags, F_AUCTIONEER) ~= 0 or sub:find("auctioneer", 1, true) then roles[#roles + 1] = "auctioneer" end
    if band(flags, F_STABLE) ~= 0 or sub:find("stable", 1, true) then roles[#roles + 1] = "stable" end
    if band(flags, F_SPIRIT) ~= 0 or sub:find("spirit healer", 1, true) or sub:find("spirit guide", 1, true) then
        roles[#roles + 1] = "spirit"
    end
    if band(flags, F_BATTLEMASTER) ~= 0 or sub:find("battlemaster", 1, true) then roles[#roles + 1] = "battlemaster" end
    if band(flags, F_REPAIR) ~= 0 or sub:find("repair", 1, true) then roles[#roles + 1] = "repair" end
    if band(flags, F_VENDOR_FOOD) ~= 0 or sub:find("food", 1, true) or sub:find("drink", 1, true) then
        roles[#roles + 1] = "food"
    end
    if band(flags, F_VENDOR_REAGENT) ~= 0 or sub:find("reagent", 1, true) then roles[#roles + 1] = "reagent" end
    if band(flags, F_VENDOR_AMMO) ~= 0 or sub:find("ammo", 1, true) or sub:find("ammunition", 1, true) then
        roles[#roles + 1] = "ammo"
    end
    -- Class vs profession trainers, plus roles that have no dedicated
    -- npcFlag in Classic (weapon master, barber, transmogrifier).
    if sub:find("weapon master", 1, true) or sub:find("weaponmaster", 1, true) then
        roles[#roles + 1] = "weaponmaster"
    end
    if sub:find("barber", 1, true) then
        roles[#roles + 1] = "barber"
    end
    if sub:find("transmog", 1, true) then
        roles[#roles + 1] = "transmog"
    end
    local isTrainer = false
    for _, r in ipairs(roles) do if r == "trainer" then isTrainer = true end end
    if isTrainer or sub:find("trainer", 1, true) then
        local CLASS_HINTS = {
            "warrior", "paladin", "hunter", "rogue", "priest", "shaman",
            "mage", "warlock", "druid", "monk", "death knight", "deathknight",
            "demon hunter", "demonhunter", "evoker", "portal trainer", "pet trainer",
        }
        local classed = false
        for _, hint in ipairs(CLASS_HINTS) do
            if sub:find(hint, 1, true) then classed = true; break end
        end
        if classed then
            roles[#roles + 1] = "classtrainer"
        elseif not (sub:find("weapon master", 1, true) or sub:find("weaponmaster", 1, true)) then
            roles[#roles + 1] = "profession"
        end
    end
    return roles
end

local function objectRole(name)
    if type(name) ~= "string" then return nil end
    local n = name:lower()
    if n:find("mailbox", 1, true) then return "mailbox" end
    if n:find("meeting stone", 1, true) or n:find("meetingstone", 1, true) then return "meeting" end
    return nil
end

local function addTown(role, kind, id)
    local list = D.townsfolk[role]
    if not list then return end
    list[#list + 1] = { kind = kind, id = id }
end

local ownTownsfolkDirty = false
function D.BuildTownsfolkIndex()
    if D.townsfolkBuilding then return end
    local prov = P.Active()
    if not prov or not prov.IsReady or not prov:IsReady() then return end
    D.townsfolkBuilding = true
    ownTownsfolkDirty = false
    D.townsfolk = { flight = {}, inn = {}, mailbox = {}, trainer = {}, classtrainer = {}, profession = {},
        vendor = {}, meeting = {}, banker = {}, auctioneer = {}, stable = {}, spirit = {},
        battlemaster = {}, repair = {}, food = {}, reagent = {}, ammo = {},
        weaponmaster = {}, barber = {}, transmog = {} }

    -- Recorded townsfolk first (ours).
    local own = QuestingGateDB and QuestingGateDB.ownData and QuestingGateDB.ownData.townsfolk
    if type(own) == "table" then
        for id, row in pairs(own) do
            if type(id) == "number" then
                local roles = {}
                if row.role then roles[1] = row.role
                else roles = classifyFlags(row.flags, nil) end
                for _, r in ipairs(roles) do addTown(r, "npc", id) end
            end
        end
    end

    local function finish()
        D.townsfolkReady = true
        D.townsfolkBuilding = false
        QG:Fire("DATA_PINS_DIRTY")
    end

    local function afterNpcs()
        if prov.EachObject then
            prov:EachObject(function(id)
                local o = D.GetObject(id)
                local role = o and objectRole(o.name)
                if role then addTown(role, "object", id) end
            end, finish)
        else
            finish()
        end
    end

    if prov.EachNpc then
        prov:EachNpc(function(id)
            local n = D.GetNpc(id)
            if not n then return end
            local roles = classifyFlags(n.npcFlags, n.subName)
            for _, r in ipairs(roles) do addTown(r, "npc", id) end
        end, afterNpcs)
    else
        afterNpcs()
    end
end

function D.TownsfolkPins(mapID, roles, minimapRoots)
    local out = {}
    if not mapID then return out end
    roles = roles or {}
    local function canProject(from)
        return not minimapRoots or D.MapsShareMinimapZone(from, mapID, minimapRoots)
    end
    local function spotsOf(kind, id)
        if kind == "npc" then
            local n = D.GetNpc(id)
            return n and n.spawns or {}
        end
        local o = D.GetObject(id)
        return o and o.spawns or {}
    end
    local function onMap(spawns)
        local pts = {}
        for _, s in ipairs(spawns or {}) do
            if s.mapID == mapID then
                pts[#pts + 1] = s
            elseif s.mapID and s.x and canProject(s.mapID) then
                local x, y = P.Project(s.mapID, s.x, s.y, mapID)
                if x then pts[#pts + 1] = { mapID = mapID, x = x, y = y } end
            end
        end
        return pts
    end
    -- also recorded locations
    local recorded = QuestingGateDB and QuestingGateDB.ownData and QuestingGateDB.ownData.townsfolk
    for role, on in pairs(roles) do
        if on then
            for _, e in ipairs(D.townsfolk[role] or {}) do
                local pts = onMap(spotsOf(e.kind, e.id))
                if recorded and recorded[e.id] and recorded[e.id].mapID then
                    local r = recorded[e.id]
                    if r.mapID == mapID and r.x then
                        pts[#pts + 1] = { mapID = mapID, x = r.x, y = r.y }
                    elseif r.mapID and canProject(r.mapID) then
                        local x, y = P.Project(r.mapID, r.x, r.y, mapID)
                        if x then pts[#pts + 1] = { mapID = mapID, x = x, y = y } end
                    end
                end
                local name
                if e.kind == "npc" then
                    local n = D.GetNpc(e.id); name = n and n.name
                else
                    local o = D.GetObject(e.id); name = o and o.name
                end
                -- one pin per entity (first spot is enough)
                local sp = pts[1]
                if sp then
                    out[#out + 1] = {
                        kind = "service", role = role, name = name or role,
                        entityKind = e.kind, entityId = e.id,
                        x = sp.x, y = sp.y, mapID = mapID,
                    }
                end
            end
        end
    end
    return out
end

------------------------------------------------------------------------
-- Walking routes
------------------------------------------------------------------------
function D.RoutesForNpc(npcId, mapID)
    local out = {}
    local n = D.GetNpc(npcId)
    if n and type(n.waypoints) == "table" then
        for _, path in ipairs(n.waypoints) do
            local pts = {}
            for _, c in ipairs(path.points or {}) do
                local x, y = c.x, c.y
                if path.mapID and path.mapID ~= mapID then
                    x, y = P.Project(path.mapID, x, y, mapID)
                elseif path.mapID == mapID or not mapID then
                    -- same map
                end
                if x and y then
                    if not mapID or path.mapID == mapID or true then
                        if (not mapID) or (path.mapID == mapID) or (x and y) then
                            -- if projected off-map Project returns nil, so x,y are on-map
                            if not mapID or path.mapID == mapID or (P.Project and path.mapID ~= mapID) then
                                pts[#pts + 1] = { x = x, y = y }
                            end
                        end
                    end
                end
            end
            -- simplify: if path is on another map and Project worked, keep; if same map, keep
            if path.mapID == mapID or not path.mapID then
                if #(path.points or {}) >= 2 then
                    local clean = {}
                    for _, c in ipairs(path.points) do
                        if not mapID or path.mapID == mapID then clean[#clean + 1] = { x = c.x, y = c.y } end
                    end
                    if #clean >= 2 then out[#out + 1] = { npcId = npcId, name = n.name, points = clean } end
                end
            elseif mapID then
                local clean = {}
                for _, c in ipairs(path.points or {}) do
                    local x, y = P.Project(path.mapID, c.x, c.y, mapID)
                    if x then clean[#clean + 1] = { x = x, y = y } end
                end
                if #clean >= 2 then out[#out + 1] = { npcId = npcId, name = n.name, points = clean } end
            end
        end
    end
    -- our recorded path
    local rec = QuestingGateDB and QuestingGateDB.ownData and QuestingGateDB.ownData.routes
    local path = rec and rec[npcId]
    if type(path) == "table" and #path >= 2 then
        local clean = {}
        for _, c in ipairs(path) do
            local x, y = c.x, c.y
            if mapID and c.mapID and c.mapID ~= mapID then
                x, y = P.Project(c.mapID, x, y, mapID)
            elseif mapID and c.mapID ~= mapID then
                x = nil
            end
            if x then clean[#clean + 1] = { x = x, y = y } end
        end
        if #clean >= 2 then out[#out + 1] = { npcId = npcId, name = n and n.name, points = clean, recorded = true } end
    end
    return out
end

-- Routes for wandering NPCs that a tracked (or in-log) quest needs.
function D.TrackedRoutes(mapID)
    local out, seen = {}, {}
    if not QG:Get("mapRoutes") then return out end
    local function consider(npcId)
        if not npcId or seen[npcId] then return end
        seen[npcId] = true
        local routes = D.RoutesForNpc(npcId, mapID)
        for _, r in ipairs(routes) do out[#out + 1] = r end
    end
    -- objective NPCs of log quests
    if D.npcObjectives then
        for nid, refs in pairs(D.npcObjectives) do
            for _, ref in ipairs(refs) do
                local inLog = QG.QuestLogIndex and QG.QuestLogIndex(ref.questId)
                if inLog then consider(nid) break end
            end
        end
    end
    return out
end

------------------------------------------------------------------------
-- Search (batched substring match) and zone available-quest list
------------------------------------------------------------------------
function D.Search(query, kinds, cb, done)
    query = type(query) == "string" and query:lower():gsub("^%s+", ""):gsub("%s+$", "") or ""
    if query == "" then if done then done() end return end
    kinds = kinds or { quest = true, npc = true, item = true }
    local prov = P.Active()
    if not prov or not prov.IsReady or not prov:IsReady() then if done then done() end return end

    local function scan(kind, getter, each, after)
        if not kinds[kind] or not each then after(); return end
        -- exact name first
        if prov.IdsByName then
            local ids = okp(prov.IdsByName, prov, kind == "quest" and "Quest" or kind == "npc" and "Npc" or "Item", query)
            -- exact is case-sensitive in the DB; we still scan for substring
        end
        local found = 0
        each(prov, function(id)
            if found >= 60 then return end
            local e = getter(id)
            local name = e and e.name
            if type(name) == "string" and name:lower():find(query, 1, true) then
                found = found + 1
                cb({ kind = kind, id = id, name = name, entity = e })
            end
        end, after)
    end

    local function afterItems() if done then done() end end
    local function afterNpcs()
        if kinds.item and prov.EachItem then
            scan("item", function(id) return D.GetItem(id) end, prov.EachItem, afterItems)
        else afterItems() end
    end
    local function afterQuests()
        if kinds.npc and prov.EachNpc then
            scan("npc", function(id) return D.GetNpc(id) end, prov.EachNpc, afterNpcs)
        else afterNpcs() end
    end
    if kinds.quest and prov.EachQuest then
        scan("quest", function(id) return D.GetQuest(id) end, prov.EachQuest, afterQuests)
    else afterQuests() end
end

function D.ZoneQuests(mapID)
    local avail, progress, ready = {}, {}, {}
    if not mapID then return avail, progress, ready end
    for _, p in ipairs(D.AvailablePins(mapID) or {}) do
        avail[#avail + 1] = { questId = p.questId, name = p.name, level = p.level, qkind = p.qkind, x = p.x, y = p.y }
    end
    -- de-dupe available by quest
    local seen, uniq = {}, {}
    for _, r in ipairs(avail) do
        if not seen[r.questId] then seen[r.questId] = true; uniq[#uniq + 1] = r end
    end
    avail = uniq
    -- in-log quests that have a pin (objective or turn-in) on this map, or whose header zone matches
    local function inLog(id)
        return QG.QuestLogIndex and QG.QuestLogIndex(id)
    end
    for _, p in ipairs(D.ObjectivePins(mapID) or {}) do
        if p.questId and inLog(p.questId) then
            progress[#progress + 1] = { questId = p.questId, name = p.name, text = p.text, x = p.x, y = p.y }
        end
    end
    local pseen = {}
    local pup = {}
    for _, r in ipairs(progress) do
        if not pseen[r.questId] then pseen[r.questId] = true; pup[#pup + 1] = r end
    end
    progress = pup
    for _, p in ipairs(D.TurnInPins(mapID) or {}) do
        if p.questId then
            ready[#ready + 1] = { questId = p.questId, name = p.name, x = p.x, y = p.y }
        end
    end
    local rseen, runiq = {}, {}
    for _, r in ipairs(ready) do
        if not rseen[r.questId] then rseen[r.questId] = true; runiq[#runiq + 1] = r end
    end
    return avail, progress, runiq
end

------------------------------------------------------------------------
-- Kick the townsfolk index when a provider becomes ready; record drops
-- and service NPCs we actually meet.
------------------------------------------------------------------------
QG:On("DATA_READY", function(_, reason)
    -- Quest eligibility and bag ownership invalidate quest pins, not service
    -- categories. Keep our existing index unless a service role was recorded.
    if D.townsfolkReady and not ownTownsfolkDirty and (reason == "inventory" or reason == "eligibility") then return end
    D.BuildTownsfolkIndex()
end)

-- If DATA_READY already fired before this file loaded, try now on LOGIN.
QG:On("LOGIN", function()
    if D.IsReady and D.IsReady() and not D.townsfolkReady and not D.townsfolkBuilding then
        D.BuildTownsfolkIndex()
    end
end)

-- 1.6.4: Record kills and objective/spawn positions without the combat
-- log. COMBAT_LOG_EVENT_UNFILTERED is forbidden for addons on this
-- client (Midnight-era / Interface 16001) and was the login popup:
-- ADDON_ACTION_FORBIDDEN  func=Frame:RegisterEvent(). We never register
-- it. Kill counts come from LOOT_READY (GetLootSourceInfo + target /
-- mouseover GUID) and from QUEST_WATCH_UPDATE when the target is dead.
-- Spawn positions come from NAME_PLATE_UNIT_ADDED, UPDATE_MOUSEOVER_UNIT,
-- and the existing PLAYER_TARGET_CHANGED handler in Provider.lua.
-- Bounded session cache: the corpse GUID identifies a kill, not its NPC type.
-- Keep item observations with that corpse so reopening it cannot inflate rates.
local recentKills, recentLoots, killOrder = {}, {}, {}
local killNext, MAX_RECENT_CORPSES = 1, 2048
local recentUnknownKills = {}

local function npcIdFromUnit(unit)
    if not unit or not UnitExists or not QG.SV(UnitExists(unit)) then return end
    if UnitIsPlayer and QG.SV(UnitIsPlayer(unit)) then return end
    local guid = (QG.SafeUnitGUID and QG.SafeUnitGUID(unit)) or nil
    return guid and P.NpcIdFromGuid and P.NpcIdFromGuid(guid), guid
end

local function nowTime()
    if GetTime then return GetTime() end
    if time then return time() end
    return 0
end

local function recordKill(id, guid)
    if not id then return false end
    if guid then
        if recentKills[guid] then return false end
        local expired = killOrder[killNext]
        if expired then recentKills[expired], recentLoots[expired] = nil, nil end
        killOrder[killNext] = guid
        killNext = (killNext % MAX_RECENT_CORPSES) + 1
        recentKills[guid], recentLoots[guid] = true, {}
    else
        -- Legacy callers without an identity retain only a short debounce.
        local t = nowTime()
        if recentUnknownKills[id] and t - recentUnknownKills[id] < 2 then return false end
        recentUnknownKills[id] = t
    end
    if P.RecordDropKill then P.RecordDropKill(id) end
    return true
end

local function inLog(qid)
    return qid and QG.QuestLogIndex and QG.QuestLogIndex(qid)
end

-- Cheap: only write a spawn for an NPC a log quest actually needs.
local function recordObjectiveFromUnit(unit, questHint)
    if not QG:Get("recordOwnData") then return end
    local id, guid = npcIdFromUnit(unit)
    if not id then return end
    local name = (QG.SafeUnitName and QG.SafeUnitName(unit)) or nil
    local needed = D.npcObjectives and D.npcObjectives[id]
    if needed then
        for _, ref in ipairs(needed) do
            if (questHint and ref.questId == questHint) or inLog(ref.questId) then
                if P.RecordObjective then P.RecordObjective(ref.questId, "npc", id, name) end
            end
        end
        return
    end
    if questHint and name and P.RecordObjective then
        P.RecordObjective(questHint, "npc", id, name)
    end
end

local function lootSources(slot)
    if not GetLootSourceInfo then return nil end -- nil means a legacy missing API
    local ok, ret = pcall(function() return { GetLootSourceInfo(slot) } end)
    if not ok or type(ret) ~= "table" then return {} end
    local out, seen = {}, {}
    for _, guid in ipairs(ret) do
        if type(guid) == "string" and not (QG.IsSecret and QG.IsSecret(guid)) and not seen[guid] then
            local id = P.NpcIdFromGuid and P.NpcIdFromGuid(guid)
            if id then seen[guid] = true; out[#out + 1] = {id=id, guid=guid} end
        end
    end
    return out
end

local function legacyLootSource()
    -- Without per-slot sources, accept only one observed dead creature.
    -- Never reuse the previous loot window's NPC or choose between two corpses.
    local found
    for _, unit in ipairs({"target", "mouseover"}) do
        if UnitIsDead and QG.SV(UnitIsDead(unit)) then
            local id, guid = npcIdFromUnit(unit)
            if id and guid then
                if found and found.guid ~= guid then return nil end
                found = {id=id, guid=guid}
            end
        end
    end
    return found
end

QG:RegisterEvent("LOOT_READY", function()
    if not QG:Get("recordOwnData") then return end
    local n = GetNumLootItems and GetNumLootItems() or 0
    local fallback = not GetLootSourceInfo and legacyLootSource() or nil
    for slot = 1, n do
        local sources = lootSources(slot)
        if sources == nil then sources = fallback and {fallback} or {} end
        for _, source in ipairs(sources) do recordKill(source.id, source.guid) end
        -- GameObject loot has no creature to attribute to; do not inspect
        -- its links or query the item DB just to record nothing.
        if #sources > 0 and P.RecordDropLoot then
            local link = GetLootSlotLink and GetLootSlotLink(slot)
            local itemId = type(link) == "string" and tonumber(link:match("item:(%d+)"))
            if itemId then
                local needed = D.itemObjectives and D.itemObjectives[itemId] ~= nil
                if not needed then
                    local it = D.GetItem and D.GetItem(itemId)
                    needed = it and it.startQuest
                end
                if needed then
                    for _, source in ipairs(sources) do
                        local seen = recentLoots[source.guid]
                        if seen and not seen[itemId] then
                            seen[itemId] = true
                            P.RecordDropLoot(itemId, source.id)
                        end
                    end
                end
            end
        end
    end
end)

-- Objective progress (a kill, a gather, a talk) without the combat log.
QG:RegisterEvent("QUEST_WATCH_UPDATE", function(a, b)
    if not QG:Get("recordOwnData") then return end
    local qid = (type(a) == "number" and a > 0 and a < 1000000 and a) or (type(b) == "number" and b) or nil
    recordObjectiveFromUnit("target", qid)
    recordObjectiveFromUnit("mouseover", qid)
    if UnitExists and QG.SV(UnitExists("target")) and UnitIsDead and QG.SV(UnitIsDead("target")) then
        local id, guid = npcIdFromUnit("target")
        if id then recordKill(id, guid) end
    end
end)
QG:RegisterEvent("UNIT_QUEST_LOG_CHANGED", function(unit)
    if unit and unit ~= "player" then return end
    if not QG:Get("recordOwnData") then return end
    recordObjectiveFromUnit("target")
    recordObjectiveFromUnit("mouseover")
    if UnitExists and QG.SV(UnitExists("target")) and UnitIsDead and QG.SV(UnitIsDead("target")) then
        local id, guid = npcIdFromUnit("target")
        if id then recordKill(id, guid) end
    end
end)

-- Spawn positions: a nameplate appeared, or the cursor landed on an NPC.
QG:RegisterEvent("NAME_PLATE_UNIT_ADDED", function(unit)
    if not unit or not QG:Get("recordOwnData") then return end
    -- Cheap early out: only NPCs a log quest needs.
    local id = npcIdFromUnit(unit)
    if not id or not (D.npcObjectives and D.npcObjectives[id]) then return end
    recordObjectiveFromUnit(unit)
end)
QG:RegisterEvent("UPDATE_MOUSEOVER_UNIT", function()
    if not QG:Get("recordOwnData") then return end
    local id = npcIdFromUnit("mouseover")
    if not id or not (D.npcObjectives and D.npcObjectives[id]) then return end
    recordObjectiveFromUnit("mouseover")
end)

-- Talking to a service NPC: remember them for the map menu (our data).
local function recordServiceFromUnit(unit)
    if not QG:Get("recordOwnData") then return end
    if not UnitExists or not QG.SV(UnitExists(unit)) then return end
    local id = P.NpcIdFromGuid and P.NpcIdFromGuid((QG.SafeUnitGUID and QG.SafeUnitGUID(unit)) or nil)
    if not id then return end
    -- Infer a role from the open interaction if we can.
    local role
    if MerchantFrame and MerchantFrame.IsShown and MerchantFrame:IsShown() then role = "vendor" end
    if ClassTrainerFrame and ClassTrainerFrame.IsShown and ClassTrainerFrame:IsShown() then role = "trainer" end
    if TaxiFrame and TaxiFrame.IsShown and TaxiFrame:IsShown() then role = "flight" end
    if GossipFrame and GossipFrame.IsShown and GossipFrame:IsShown() then
        -- leave role nil; flags from a later visit may fill it
    end
    local map = C_Map and C_Map.GetBestMapForUnit and QG.SV(C_Map.GetBestMapForUnit("player"))
    local x, y
    if map and C_Map.GetPlayerMapPosition then
        local pos = QG.SV(C_Map.GetPlayerMapPosition(map, "player"))
        if pos and pos.GetXY then x, y = pos:GetXY() end
    end
    if P.RecordTownsfolk then
        local own = QuestingGateDB and QuestingGateDB.ownData and QuestingGateDB.ownData.townsfolk
        local previous = own and own[id]
        if role and (not previous or previous.role ~= role) then ownTownsfolkDirty = true end
        P.RecordTownsfolk(id, nil, role, map, x, y)
    end
end

QG:RegisterEvent("MERCHANT_SHOW", function() recordServiceFromUnit("npc"); recordServiceFromUnit("target") end)
QG:RegisterEvent("TAXIMAP_OPENED", function() recordServiceFromUnit("npc"); recordServiceFromUnit("target") end)
QG:RegisterEvent("TRAINER_SHOW", function() recordServiceFromUnit("npc"); recordServiceFromUnit("target") end)
QG:RegisterEvent("GOSSIP_SHOW", function() recordServiceFromUnit("npc"); recordServiceFromUnit("target") end)

-- Record a wandering NPC's path when you have one targeted and it moves.
local routeAcc, lastRoutePos = 0, {}
local function recordRouteTick()
    if not QG:Get("recordOwnData") or not QG:Get("mapRoutes") then return end
    if not UnitExists or not QG.SV(UnitExists("target")) then return end
    if UnitIsPlayer and QG.SV(UnitIsPlayer("target")) then return end
    local id = P.NpcIdFromGuid and P.NpcIdFromGuid((QG.SafeUnitGUID and QG.SafeUnitGUID("target")) or nil)
    if not id then return end
    -- only if a log quest needs this npc, or they have known waypoints
    local needed = D.npcObjectives and D.npcObjectives[id]
    local n = D.GetNpc and D.GetNpc(id)
    if not needed and not (n and n.waypoints and n.waypoints[1]) then return end
    local map = C_Map and C_Map.GetBestMapForUnit and QG.SV(C_Map.GetBestMapForUnit("target"))
    if not map then map = C_Map and C_Map.GetBestMapForUnit and QG.SV(C_Map.GetBestMapForUnit("player")) end
    if not map or not C_Map.GetPlayerMapPosition then return end
    -- Unit position: GetPlayerMapPosition only works for "player" and party.
    -- For a target we approximate with the player's map and, if available,
    -- UnitPosition / C_Map.GetMapPosFromWorldPos — otherwise skip.
    local x, y
    if C_Map.GetPlayerMapPosition and QG.SV(UnitExists("target")) then
        -- some clients accept "target"
        local pos = QG.SV(okp(C_Map.GetPlayerMapPosition, map, "target"))
        if pos and pos.GetXY then x, y = pos:GetXY() end
    end
    if (not x) and UnitPosition then
        local uy, ux = QG.SV(okp(UnitPosition, "target"))  -- returns y, x in world? actually posY, posX
        -- skip if messy
    end
    if x and y and P.RecordRoutePoint then P.RecordRoutePoint(id, map, x, y) end
end

-- 2.0.0-beta.31: a 1.5s ticker instead of an always-on OnUpdate.
-- The work only runs with a needed target and both settings on.
if C_Timer and C_Timer.NewTicker then
    C_Timer.NewTicker(1.5, QG.GuardTicker("DataExtras.lua:824", function()
        pcall(recordRouteTick)
    end))
else
    local routeTicker = CreateFrame("Frame")
    local routeAcc = 0
    routeTicker:SetScript("OnUpdate", QG.GuardOnUpdate("DataExtras.lua:830", function(_, el)
        if not QG:Get("recordOwnData") or not QG:Get("mapRoutes") then return end
        routeAcc = routeAcc + (el or 0)
        if routeAcc < 1.5 then return end
        routeAcc = 0
        pcall(recordRouteTick)
    end))
end
