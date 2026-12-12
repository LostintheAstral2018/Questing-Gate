-- Questing Gate - Limited-stock vendor watch (2.0.4, Week 17).
-- Some vendor items come in small numbers and restock slowly (recipes,
-- patterns, bags). When you open a vendor, Questing Gate notes which
-- limited items are there and how many are left. Items you watch
-- ("/qg stock watch <item>") and, if you like, limited recipes and bags
-- are called out in chat, on the item's tooltip and as silver marks on
-- your maps. Nothing is ever bought for you.
-- Copyright (c) 2026 Lost in the Astral LLC. All rights reserved. See LICENSE.txt.
local _, QG = ...

local ST = {}
QG.Stock = ST

ST.CLASS_RECIPE, ST.CLASS_BAG = 9, 1
ST.MAX_PINS = 40
ST.SCAN_GAP = 0.5

local function plain(v)
    if v == nil or (QG.IsSecret and QG.IsSecret(v)) then return nil end
    return v
end
local function plainNum(v) return tonumber(plain(v)) end
local function text(v)
    v = plain(v)
    if v ~= nil and QG.AsText then v = QG.AsText(v) end
    return type(v) == "string" and v ~= "" and v or nil
end
local function clock()
    local t = rawget(_G, "time")
    local v = t and plainNum(t()) or (os and os.time and os.time())
    return v or 0
end
local function gameTime() return (GetTime and plainNum(GetTime())) or 0 end

function ST.On() return QG:Get("stockWatch") and true or false end

local function db()
    local d = rawget(_G, "QuestingGateDB")
    if type(d) ~= "table" then d = {}; _G.QuestingGateDB = d end
    d.stockSeen = type(d.stockSeen) == "table" and d.stockSeen or {}
    return d.stockSeen
end
local function watch()
    local c = rawget(_G, "QuestingGateCharDB")
    if type(c) ~= "table" then c = {}; _G.QuestingGateCharDB = c end
    c.stockWatch = type(c.stockWatch) == "table" and c.stockWatch or {}
    return c.stockWatch
end
ST._db, ST._watch = db, watch

local function itemInfo(id)
    local getInfo = rawget(_G, "GetItemInfo") or (C_Item and C_Item.GetItemInfo)
    if not getInfo or not id then return nil end
    local ok, name, _, _, _, _, _, _, _, _, _, _, classID = pcall(getInfo, id)
    if not ok then return nil end
    return text(name), plainNum(classID)
end

local function itemName(id)
    local n = itemInfo(id)
    if n then return n end
    local it = QG.Data and QG.Data.GetItem and QG.Data.GetItem(id)
    return (it and it.name) or ("item " .. id)
end

-- Is this item worth watching? (yours, or a limited recipe / bag)
function ST.Useful(id, classID)
    if not id then return false end
    if watch()[id] then return true, "watch" end
    if QG:Get("stockWatchAuto") then
        if classID == nil then local _, c = itemInfo(id); classID = c end
        if classID == ST.CLASS_RECIPE then return true, "recipe" end
        if classID == ST.CLASS_BAG then return true, "bag" end
    end
    return false
end

------------------------------------------------------------------------
-- The vendor you are talking to
------------------------------------------------------------------------
function ST.NpcId(guid)
    guid = plain(guid)
    if type(guid) ~= "string" then return nil end
    local kind, id
    if strsplit then
        local parts = { strsplit("-", guid) }
        kind, id = parts[1], parts[6]
    else
        local parts = {}
        for p in guid:gmatch("[^-]+") do parts[#parts + 1] = p end
        kind, id = parts[1], parts[6]
    end
    if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
    return tonumber(id)
end

local function playerSpot()
    local mapID = C_Map and C_Map.GetBestMapForUnit and plainNum(QG.SV(C_Map.GetBestMapForUnit("player")))
    if not mapID then return nil end
    local pos = C_Map.GetPlayerMapPosition and QG.SV(C_Map.GetPlayerMapPosition(mapID, "player"))
    local x, y
    if pos and pos.GetXY then x, y = pos:GetXY() end
    return mapID, plainNum(x), plainNum(y)
end

local function vendorSpot(npcID)
    local mapID, px, py = playerSpot()
    local n = npcID and QG.Data and QG.Data.GetNpc and QG.Data.GetNpc(npcID)
    if n and type(n.spawns) == "table" then
        local best, bd
        for _, s in ipairs(n.spawns) do
            if s.mapID == mapID and px and s.x then
                local d = (s.x - px) ^ 2 + (s.y - py) ^ 2
                if not bd or d < bd then best, bd = s, d end
            end
        end
        best = best or n.spawns[1]
        if best then return best.mapID, best.x, best.y, n.subName end
    end
    return mapID, px, py, nil
end

-- Read the open merchant: every limited item and how many are left.
function ST.Scan()
    if not ST.On() then return nil end
    local num = rawget(_G, "GetMerchantNumItems")
    local info = rawget(_G, "GetMerchantItemInfo")
    local linkOf = rawget(_G, "GetMerchantItemLink")
    if not (num and info) then return nil end
    local npcID = ST.NpcId(UnitGUID and QG.SV(UnitGUID("npc")))
    if not npcID then return nil end
    local name = text(UnitName and QG.SV(UnitName("npc"))) or ("vendor " .. npcID)
    local seen = db()
    local v = seen[npcID] or {}
    local mapID, x, y, sub = vendorSpot(npcID)
    v.name, v.mapID, v.x, v.y, v.sub = name, mapID or v.mapID, x or v.x, y or v.y, sub or v.sub
    v.items = type(v.items) == "table" and v.items or {}
    local t = clock()
    local found = {}
    for i = 1, plainNum(num()) or 0 do
        local iname, _, _, _, avail = info(i)
        avail = plainNum(avail)
        local link = linkOf and plain(linkOf(i))
        local id = link and tonumber(tostring(link):match("item:(%d+)"))
        if id and avail and avail >= 0 then
            local _, classID = itemInfo(id)
            v.items[id] = { n = avail, t = t, name = text(iname) or itemName(id), c = classID }
            found[#found + 1] = { id = id, n = avail, name = v.items[id].name, c = classID }
        end
    end
    v.t = t
    seen[npcID] = v
    ST.current = { npcID = npcID, name = name, found = found }
    return found, npcID
end

-- Chat notes for useful limited items (once per item per visit).
local told = {}
function ST.Visit()
    local found, npcID = ST.Scan()
    if not found then return 0 end
    local n = 0
    for _, e in ipairs(found) do
        local useful, why = ST.Useful(e.id, e.c)
        local key = npcID .. ":" .. e.id
        if useful and not told[key] then
            told[key] = true
            n = n + 1
            if e.n > 0 then
                QG:Print("limited stock here: " .. e.name .. " (" .. e.n .. " left" .. (why == "watch" and ", on your watch list" or "") .. "). Questing Gate never buys for you.")
            elseif why == "watch" then
                QG:Print(e.name .. " is sold out here for now. It restocks over time; the vendor is marked on your maps.")
            end
        end
    end
    return n
end
function ST.EndVisit() told = {}; ST.current = nil end

------------------------------------------------------------------------
-- What we know
------------------------------------------------------------------------
function ST.Ago(t)
    local d = math.max(0, clock() - (t or 0))
    if d < 90 then return "just now" end
    if d < 3600 then return math.floor(d / 60 + 0.5) .. " min ago" end
    if d < 86400 * 2 then return math.floor(d / 3600 + 0.5) .. " h ago" end
    return math.floor(d / 86400 + 0.5) .. " days ago"
end

-- Records of useful limited items: { npcID, vendor, sub, mapID, x, y, id, item, n, t }
function ST.Records(filterId)
    local out = {}
    for npcID, v in pairs(db()) do
        for id, r in pairs(v.items or {}) do
            if (not filterId or filterId == id) and ST.Useful(id, r.c) then
                out[#out + 1] = { npcID = npcID, vendor = v.name, sub = v.sub, mapID = v.mapID, x = v.x, y = v.y,
                                  id = id, item = r.name or itemName(id), n = r.n, t = r.t }
            end
        end
    end
    table.sort(out, function(a, b) if a.n ~= b.n then return a.n > b.n end return (a.t or 0) > (b.t or 0) end)
    return out
end

local function stockLine(r)
    if r.n == nil then return r.item .. "  ·  stock not seen yet" end
    if r.n <= 0 then return r.item .. "  ·  sold out (" .. ST.Ago(r.t) .. ")" end
    return r.item .. "  ·  " .. r.n .. " left (" .. ST.Ago(r.t) .. ")"
end
ST.StockLine = stockLine

local function zoneName(mapID)
    if not (mapID and C_Map and C_Map.GetMapInfo) then return nil end
    local ok, info = pcall(C_Map.GetMapInfo, mapID)
    return ok and type(info) == "table" and text(info.name) or nil
end
ST.ZoneName = zoneName

-- Map marks: vendors with a useful limited item, plus the known sellers
-- (quest database) of items you watch that you have not checked yet.
function ST.Pins(mapID)
    local out = {}
    if not ST.On() or not QG:Get("stockMapMarks") or not mapID then return out end
    local byNpc = {}
    local function add(npcID, name, sub, x, y, line)
        local p = byNpc[npcID]
        if not p then
            p = { kind = "service", role = "stock", name = name, sub = sub, mapID = mapID, x = x, y = y,
                  entityKind = "npc", entityId = npcID, lines = {} }
            byNpc[npcID] = p; out[#out + 1] = p
        end
        if #p.lines < 4 then p.lines[#p.lines + 1] = line end
        return p
    end
    for _, r in ipairs(ST.Records()) do
        if #out >= ST.MAX_PINS then break end
        if r.mapID == mapID and r.x and r.y then add(r.npcID, r.vendor, r.sub, r.x, r.y, stockLine(r)) end
    end
    local D = QG.Data
    for id, wname in pairs(watch()) do
        local it = D and D.GetItem and D.GetItem(id)
        for _, nid in ipairs((it and it.vendors) or {}) do
            if #out >= ST.MAX_PINS then break end
            local seen = db()[nid]
            local known = seen and seen.items and seen.items[id]
            if not known and (not D.FactionOk or D.FactionOk(nil, "npc", nid)) then
                local n = D.GetNpc and D.GetNpc(nid)
                for _, sp in ipairs((n and n.spawns) or {}) do
                    if sp.mapID == mapID then
                        local item = (type(wname) == "string" and wname) or itemName(id)
                        add(nid, text(n.name) or ("NPC " .. nid), text(n.subName), sp.x, sp.y, stockLine({ item = item }))
                        break
                    end
                end
            end
        end
    end
    return out
end

function ST.IsWatched(id)
    return id ~= nil and watch()[id] ~= nil
end

function ST.TooltipLine(id)
    if not ST.On() or not id or not watch()[id] then return nil end
    local r = ST.Records(id)[1]
    if not r then return "Stock watch: on your list, not seen at a vendor yet" end
    local zone = zoneName(r.mapID)
    if r.n and r.n > 0 then
        return "Stock watch: " .. r.n .. " left at " .. r.vendor .. (zone and (", " .. zone) or "") .. " (" .. ST.Ago(r.t) .. ")"
    end
    return "Stock watch: sold out at " .. r.vendor .. " (" .. ST.Ago(r.t) .. ")"
end

------------------------------------------------------------------------
-- Watch list
------------------------------------------------------------------------
local function resolve(input)
    local id = tonumber(input) or (type(input) == "string" and tonumber(input:match("item:(%d+)")))
    if not id and QG.Sellers and QG.Sellers.Resolve then id = QG.Sellers.Resolve(input) end
    return id
end

function ST.Watch(input)
    local id = resolve(input)
    if not id then QG:Print("no item called \"" .. tostring(input) .. "\"."); return nil end
    local name = itemName(id)
    watch()[id] = name
    QG:Print("watching " .. name .. ". You will hear about it whenever a vendor has it in limited stock.")
    if QG.Services and QG.Services.Refresh then QG.SafeCall(QG.Services.Refresh) end
    return id
end

function ST.Unwatch(input)
    local id = resolve(input)
    if not id or not watch()[id] then QG:Print("that item is not on your stock watch list."); return nil end
    watch()[id] = nil
    QG:Print("stopped watching " .. itemName(id) .. ".")
    if QG.Services and QG.Services.Refresh then QG.SafeCall(QG.Services.Refresh) end
    return id
end

function ST.Report()
    local w = watch()
    local any = false
    for id in pairs(w) do
        any = true
        local r = ST.Records(id)[1]
        QG:Print(r and (stockLine(r) .. " at " .. r.vendor) or (itemName(id) .. ": not seen at a vendor yet"))
    end
    if not any then QG:Print("your stock watch list is empty. /qg stock watch <item> adds one.") end
    return any
end

function ST._reset() told = {}; ST.current = nil end

------------------------------------------------------------------------
-- Events
------------------------------------------------------------------------
local lastScan = -1e9
QG:RegisterEvent("MERCHANT_SHOW", function()
    lastScan = gameTime()
    QG.SafeCall(ST.Visit)
end)
QG:RegisterEvent("MERCHANT_UPDATE", function()
    local t = gameTime()
    if t - lastScan < ST.SCAN_GAP then return end
    lastScan = t
    QG.SafeCall(ST.Scan)
end)
QG:RegisterEvent("MERCHANT_CLOSED", function()
    ST.EndVisit()
    if QG.Services and QG.Services.Refresh then QG.SafeCall(QG.Services.Refresh) end
end)
