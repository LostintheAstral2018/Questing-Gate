-- Questing Gate - Who sells this item (2.0.3, Week 15).
-- Alt-click an item (bags, chat link, quest reward, loot) or type
-- "/qg sells <item name or link>": every vendor the quest database knows
-- for it is marked on the quest-log map (L), our World Map (M), the game
-- map and the minimap, with a gold "Sold by" line under your quests (click:
-- arrow to the nearest seller; right-click: clear). Item tooltips name the
-- nearest seller. Nothing is bought; no merchant window is opened.
-- Copyright (c) 2026 Lost in the Astral LLC. All rights reserved. See LICENSE.txt.
local _, QG = ...

local SL = {}
QG.Sellers = SL

SL.MAX_SELLERS = 250   -- safety cap; all are sorted by distance first

local function plain(v)
    if v == nil or (QG.IsSecret and QG.IsSecret(v)) then return nil end
    return v
end
local function text(v)
    v = plain(v)
    if v ~= nil and QG.AsText then v = QG.AsText(v) end
    return type(v) == "string" and v ~= "" and v or nil
end
local function inCombat() return InCombatLockdown and InCombatLockdown() and true or false end

function SL.On() return QG:Get("whoSells") and true or false end

------------------------------------------------------------------------
-- Which item
------------------------------------------------------------------------
function SL.ItemId(v)
    v = plain(v)
    if type(v) == "number" then return v > 0 and v or nil end
    if type(v) ~= "string" then return nil end
    local id = v:match("item:(%d+)") or v:match("^%s*(%d+)%s*$")
    return tonumber(id)
end

-- id from an id, a link, or an exact / partial name (database first).
function SL.Resolve(input)
    local id = SL.ItemId(input)
    if id then return id end
    if type(input) ~= "string" then return nil end
    local name = input:gsub("^%s+", ""):gsub("%s+$", "")
    if name == "" then return nil end
    local D, P = QG.Data, QG.Providers
    local prov = P and P.Active and P.Active()
    if prov and prov.IdsByName then
        local ok, ids = pcall(prov.IdsByName, prov, "Item", name)
        if ok and type(ids) == "table" then
            -- prefer one somebody sells
            for _, i in ipairs(ids) do local it = D.GetItem(i); if it and #(it.vendors or {}) > 0 then return i end end
            if ids[1] then return ids[1] end
        end
    end
    if GetItemInfoInstant then
        local ok, i = pcall(GetItemInfoInstant, name)
        i = ok and tonumber(plain(i)) or nil
        if i then return i end
    end
    -- Partial-name resolution must finish before synchronous callers use the result.
    if prov and prov.EachItem then
        local low, found = name:lower(), nil
        local priorSync = QG._syncIndex
        QG._syncIndex = true
        local ok = pcall(prov.EachItem, prov, function(i)
            if found then return end
            local it = D.GetItem(i)
            local n = it and text(it.name)
            if n and n:lower():find(low, 1, true) and #(it.vendors or {}) > 0 then found = i end
        end)
        QG._syncIndex = priorSync
        return ok and found or nil
    end
    return nil
end

------------------------------------------------------------------------
-- Who sells it
------------------------------------------------------------------------
function SL.Vendors(id)
    local D = QG.Data
    local it = id and D and D.GetItem and D.GetItem(id)
    if not it then return {}, nil end
    local needs = {}
    for _, nid in ipairs(it.vendors or {}) do
        if (not D.FactionOk or D.FactionOk(nil, "npc", nid)) then
            local n = D.GetNpc(nid)
            if n and n.spawns and n.spawns[1] then
                needs[#needs + 1] = { kind = "npc", id = nid, name = text(n.name) or ("NPC " .. nid), spawns = n.spawns,
                    sub = text(n.subName) }
            end
        end
        if #needs >= SL.MAX_SELLERS then break end
    end
    local list = (QG.Target and QG.Target.Nearby) and QG.Target.Nearby(needs) or needs
    return list, text(it.name) or ("Item " .. id)
end

local function where(e)
    if not e then return nil end
    local d = QG.Target and QG.Target.Distance and QG.Target.Distance(e)
    local s = e.name .. ((e.zone and (", " .. e.zone)) or "")
    if e.yards then s = s .. " (" .. e.yards .. " yd)" end
    return s, d
end
SL.Where = where

SL.current = nil

local function refreshMaps()
    if QG.Services and QG.Services.Refresh then pcall(QG.Services.Refresh) end
    if QG.RefreshTracker then QG:RefreshTracker() end
end

-- Mark every seller of an item. Returns the seller list (nil when nobody sells it).
function SL.Show(input, quiet)
    if not SL.On() then return nil end
    local id = SL.Resolve(input)
    if not id then
        if not quiet then QG:Print("no item called \"" .. tostring(input) .. "\" in the quest database.") end
        return nil
    end
    local list, name = SL.Vendors(id)
    if #list == 0 then
        if not quiet then QG:Print((name or "that item") .. ": no vendor sells it, as far as the quest database knows.") end
        SL.current = nil; refreshMaps()
        return nil
    end
    SL.current = { id = id, name = name, list = list, hidden = false }
    if not quiet then
        local w = where(list[1])
        QG:Print(name .. " is sold by " .. #list .. " vendor" .. (#list == 1 and "" or "s")
            .. ". Nearest: " .. w .. ". Marked in gold on your maps.")
    end
    -- open the luxury map on the nearest seller's zone (our own window; never in combat)
    if not quiet and QG:Get("whoSellsOpenMap") and not inCombat() and list[1].near and QG.LogMap and QG.LogMap.SetMap then
        if QG.OpenQuestLog then pcall(QG.OpenQuestLog, QG) end
        pcall(QG.LogMap.SetMap, QG.LogMap, list[1].near.mapID)
    end
    refreshMaps()
    return list
end

function SL.Clear()
    SL.current = nil
    refreshMaps()
end

-- Map pins for the current item on one map (projected from other maps).
function SL.Pins(mapID, minimapRoots)
    local out = {}
    local cur = SL.current
    if not cur or not mapID or not SL.On() then return out end
    local P = QG.Providers
    for _, e in ipairs(cur.list) do
        local n = QG.Data.GetNpc(e.id)
        local sp
        for _, s in ipairs((n and n.spawns) or {}) do
            if s.mapID == mapID then sp = s; break end
        end
        if not sp and n and n.spawns and n.spawns[1] and P and P.Project then
            for _, s in ipairs(n.spawns) do
                if not minimapRoots or QG.Data.MapsShareMinimapZone(s.mapID, mapID, minimapRoots) then
                    local x, y = P.Project(s.mapID, s.x, s.y, mapID)
                    if x then sp = { mapID = mapID, x = x, y = y }; break end
                end
                if not minimapRoots then break end
            end
        end
        if sp then
            out[#out + 1] = { kind = "service", role = "seller", name = e.name, item = cur.name, itemId = cur.id,
                entityKind = "npc", entityId = e.id, x = sp.x, y = sp.y, mapID = mapID, sub = e.sub,
                spot = e.near }
        end
    end
    return out
end

------------------------------------------------------------------------
-- Tracker line, tooltip line
------------------------------------------------------------------------
function SL.TrackerLine()
    local cur = SL.current
    if not cur or not SL.On() or not QG:Get("trackerSellerLine") then return nil end
    local w = where(cur.list[1])
    return "Sold by: " .. w .. "  ·  " .. cur.name .. ((#cur.list > 1) and ("  +" .. (#cur.list - 1) .. " more") or "")
end

function SL.Arrow(e)
    local cur = SL.current
    e = e or (cur and cur.list[1])
    local sp = e and (e.near or e.spot)
    if sp and QG.Way and QG.Way.Set then
        QG.Way.Set(sp.mapID, sp.x, sp.y, e.name)
        return e
    end
    return nil
end

-- One line for item tooltips: "Sold by Name, Zone +2 more  ·  Alt-click: show on map".
SL.tipCache = {}
function SL.TooltipLine(id)
    if not SL.On() or not QG:Get("whoSellsTooltip") or not id then return nil end
    local c = SL.tipCache[id]
    local now = (GetTime and tonumber(plain(GetTime()))) or 0
    if c and now - c.t < 10 then return c.s end
    local list = SL.Vendors(id)
    local s
    if #list > 0 then
        local e = list[1]
        s = "Sold by " .. e.name .. (e.zone and (", " .. e.zone) or "")
            .. (#list > 1 and (" +" .. (#list - 1) .. " more") or "")
            .. (QG:Get("whoSellsAltClick") and "  ·  Alt-click: show on map" or "")
    end
    SL.tipCache[id] = { t = now, s = s }
    return s
end

------------------------------------------------------------------------
-- Alt-click any item (a post-hook: never changes what the click does)
------------------------------------------------------------------------
local function modifiers()
    local a = IsAltKeyDown and IsAltKeyDown()
    local s = IsShiftKeyDown and IsShiftKeyDown()
    local c = IsControlKeyDown and IsControlKeyDown()
    return a and not s and not c
end

function SL.OnModifiedClick(link)
    if not (SL.On() and QG:Get("whoSellsAltClick")) then return false end
    if not modifiers() then return false end
    local id = SL.ItemId(link)
    if not id then return false end
    local list = SL.Vendors(id)
    if #list == 0 then return false end
    SL.Show(id)
    return true
end

local hooked = false
function SL.Hook()
    if hooked then return end
    if type(rawget(_G, "HandleModifiedItemClick")) == "function" and hooksecurefunc then
        hooksecurefunc("HandleModifiedItemClick", function(link) QG.SafeCall(SL.OnModifiedClick, link) end)
        hooked = true
    end
end

QG:On("LOGIN", SL.Hook)
QG:On("READY", SL.Hook)
QG:On("SETTING_CHANGED", function(key)
    if key == "whoSells" or key == "trackerSellerLine" or key == "*" then
        SL.tipCache = {}
        if not SL.On() then SL.current = nil end
        refreshMaps()
    end
end)

function SL._reset() SL.current, SL.tipCache = nil, {} end
