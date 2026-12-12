local __QGNS = select(2, ...) -- Questing Gate secret-value hotfix (see THIRD_PARTY.txt)
--[[
    Questing Gate — pins on the real Map & Quest Log (WorldMapFrame).

    Uses upstream HereBeDragons-Pins (BSD, Nevcairiel) to attach our
    marks to WorldMapFrame the same way a map-pin library is meant to:
    AddDataProvider + AddWorldMapIconMap. RareScanner has its own
    provider; we never hook, hide, or reparent its pins.

    Luxury-log canvas marks stay in MapIcons.lua and use the same
    coordinate math (P.Project / HereBeDragons). Native questPOI blobs
    already paint on WorldMapFrame; we do not turn that CVar off and
    we do not add a second blob here.
]]

local QG = QuestingGate
local MW = {}
QG.MapWorld = MW

local REF = "QuestingGate"
local pool = {}
local lastMap, queued, dirty

local function pinsLib()
    return QG.GetHBDPins and QG.GetHBDPins()
end

local function currentMap()
    local W = _G.WorldMapFrame
    if W and W.GetMapID then
        local ok, id = pcall(W.GetMapID, W)
        if ok and id then return id end
    end
    if C_Map and C_Map.GetBestMapForUnit then
        local ok, id = __QGNS.SV(pcall(C_Map.GetBestMapForUnit, "player"))
        if ok then return id end
    end
    return nil
end

local function worldMapShown()
    local W = _G.WorldMapFrame
    if W and W.IsVisible then return W:IsVisible() end
    return W and W.IsShown and W:IsShown()
end

local function paint(p, e)
    local MI = QG.MapIcons
    if not MI then return end
    p.qgEntry, p.qgQuest, p.qgDB = e, e.questId, true
    p._qgKind, p._qgMinimap = e.kind, false
    local nf = 1
    -- beta.33.1: "!" and "?" are never dimmed
    if e._dimmed and e.kind ~= "available" and e.kind ~= "turnin" then
        nf = 0.82
    end
    local emp = e._emphasized and 1.15 or 1
    if e.kind == "available" then
        if MI.StyleAvailable then MI.StyleAvailable(p, e.trivial, e.pinStyle) end
        if MI.StyleBadge then MI.StyleBadge(p, e.qkind) end
        if e.count and e.count > 1 and p.num and QG.SafeSetText then
            QG.SafeSetText(p.num, tostring(e.count))
        elseif p.num and QG.SafeSetText then
            QG.SafeSetText(p.num, "")
        end
        -- World map: the game's own (slightly larger) POI sizes.
        local sa = (QG.NativeArt and QG.NativeArt.Size and QG.NativeArt.Size("available", "world")) or 36
        if MI.ApplyLook then MI.ApplyLook(p, sa * emp, sa * emp, nf) end
    elseif e.kind == "turnin" then
        if MI.StyleTurnin then MI.StyleTurnin(p, e.pinStyle) end
        if MI.StyleBadge then MI.StyleBadge(p, nil) end
        if e.count and e.count > 1 and p.num and QG.SafeSetText then
            QG.SafeSetText(p.num, tostring(e.count))
        elseif p.num and QG.SafeSetText then
            QG.SafeSetText(p.num, "")
        end
        local st = (QG.NativeArt and QG.NativeArt.Size and QG.NativeArt.Size("turnin", "world")) or 36
        if MI.ApplyLook then MI.ApplyLook(p, st * emp, st * emp, nf) end
    else
        if MI.StyleSpawn then MI.StyleSpawn(p, e.iconKind or e.entityKind) end
        if MI.StyleBadge then MI.StyleBadge(p, nil) end
        if e.count and e.count > 1 and p.num and QG.SafeSetText then
            if QG.EnsureFont then QG.EnsureFont(p.num) end
            QG.SafeSetText(p.num, tostring(e.count))
            if p.num.SetTextColor then p.num:SetTextColor(0, 0, 0, 1) end
        elseif p.num and QG.SafeSetText then
            QG.SafeSetText(p.num, "")
        end
        local ss = (QG.NativeArt and QG.NativeArt.Size and QG.NativeArt.Size("spawn", "world")) or 32
        if MI.ApplyLook then MI.ApplyLook(p, ss * emp, ss * emp, nf) end
    end
end

local function hidePool(from)
    for i = from, #pool do
        if pool[i] then pool[i]:Hide() end
    end
end

function MW:Clear()
    local lib = pinsLib()
    if lib and lib.RemoveAllWorldMapIcons then
        pcall(lib.RemoveAllWorldMapIcons, lib, REF)
    end
    hidePool(1)
    MW.count = 0
end

function MW:Refresh()
    if not worldMapShown() then return end
    dirty = false
    local mapID = currentMap()
    lastMap = mapID
    if not QG:Get("mapWorldMapIcons") then
        self:Clear()
        return
    end
    if not (QG.Data and QG.Data.IsReady and QG.Data.IsReady()) then
        self:Clear()
        return
    end
    local lib = pinsLib()
    if not lib or not lib.AddWorldMapIconMap then
        self:Clear()
        return
    end
    -- Always start clean so a map change doesn't leave stale icons.
    pcall(lib.RemoveAllWorldMapIcons, lib, REF)

    if not mapID then hidePool(1); MW.count = 0; return end

    local MI = QG.MapIcons
    if not MI or not MI.CollectForMap or not MI.AcquirePin then
        hidePool(1); MW.count = 0; return
    end
    local selected = QG.GetSelectedQuest and QG.GetSelectedQuest()
    local list = MI:CollectForMap(mapID, selected)
    -- "!" and "?" sit above the few objective POI (same ranks as the luxury canvas).
    local rank = (MI.PIN_RANK) or { spawn = 6, available = 14, turnin = 16 }
    table.sort(list, function(a, b)
        return (rank[a.kind] or 2) < (rank[b.kind] or 2)
    end)

    -- SHOW_CURRENT: coordinates are already projected onto this map by
    -- CollectForMap. We re-add when the shown map changes.
    local show = _G.HBD_PINS_WORLDMAP_SHOW_CURRENT or -1
    local parent = _G.UIParent
    local n = 0
    for i, e in ipairs(list) do
        local x, y = tonumber(e.x), tonumber(e.y)
        if x and y then
            n = n + 1
            local p = MI.AcquirePin(pool, n, parent, false)
            paint(p, e)
            -- HBD reparents the button onto its MapCanvas pin.
            local ok = pcall(lib.AddWorldMapIconMap, lib, REF, p, mapID, x, y, show)
            if ok then
                p:Show()
            else
                p:Hide()
                n = n - 1
            end
        end
    end
    hidePool(n + 1)
    MW.count = n
    MW.mapID = mapID
end

function MW:Queue()
    -- Keep the update pending if the world map is closed. The next open
    -- must repaint even when it returns to the same map ID.
    dirty = true
    if queued or not worldMapShown() then return end
    queued = true
    local function finish()
        queued = false
        if dirty then MW:Refresh() end
    end
    if C_Timer and C_Timer.After then C_Timer.After(0.35, finish) else finish() end
end

QG:On("READY", function()
    MW:Queue()
    if C_Timer and C_Timer.NewTicker then
        C_Timer.NewTicker(0.25, __QGNS.GuardTicker("MapWorld:refresh", function()
            if queued or not worldMapShown() then return end
            local id = currentMap()
            if dirty or (id and id ~= lastMap and QG:Get("mapWorldMapIcons")) then MW:Refresh() end
        end))
    end
end)
QG:On("LOGIN", function() MW:Queue() end)
QG:On("LOG_PINS_REFRESHED", function() MW:Queue() end)
QG:On("DATA_READY", function() MW:Queue() end)
QG:On("SETTING_CHANGED", function(key)
    if key == "*" or key == "mapWorldMapIcons" or key == "mapAvailableIcons"
        or key == "mapObjectiveSpawns" or key == "mapTurnInIcons"
        or key == "mapLevelFilter" or key == "mapShowTrivial"
        or key == "mapNativePOI" or key == "mapHideOnContinent"
        or key == "mapClusterIcons" or key == "mapAvailablePerQuest"
        or key == "mapObjectivePerQuest" or key == "perfMarkDensity"
        or key == "mapHideUntracked" then
        MW:Queue()
    end
end)

-- Quest log changes: same marks as the luxury canvas.
if QG.RegisterEvent then
    QG:RegisterEvent("QUEST_LOG_UPDATE", function() MW:Queue() end)
    QG:RegisterEvent("QUEST_WATCH_LIST_CHANGED", function()
        if QG:Get("mapHideUntracked") then MW:Queue() end
    end)
    QG:RegisterEvent("QUEST_ACCEPTED", function() MW:Queue() end)
    QG:RegisterEvent("QUEST_REMOVED", function() MW:Queue() end)
    QG:RegisterEvent("QUEST_TURNED_IN", function() MW:Queue() end)
end
