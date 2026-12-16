-- Questing Gate - Living alongside RareScanner, Bagnon and (if present) Questie.
-- QuestieDB is only ever read; this file never touches it.
-- Questie UI suppression is a complete no-op when Questie is not loaded
-- (Scott's usual setup: QuestieDB only).
local _, QG = ...

QG.Compat = QG.Compat or {}
local C = QG.Compat

local function addonLoaded(name)
    if C_AddOns and C_AddOns.IsAddOnLoaded then
        local ok, v = pcall(C_AddOns and C_AddOns.IsAddOnLoaded, name)
        if ok and v then return true end
    end
    if IsAddOnLoaded then
        local ok, v = pcall(IsAddOnLoaded, name)
        if ok and v then return true end
    end
    return false
end

function C.QuestieUILoaded()
    -- QuestieTrace is a collector, not the UI. QuestieDB is the database.
    if _G.Questie == nil and not addonLoaded("Questie") then return false end
    if addonLoaded("Questie") then return true end
    return type(_G.Questie) == "table"
end

-- 2.0.0-beta: we are buddies with RareScanner and Social Diary, not a
-- replacement. We never hook, hide, reparent, restyle, raise, or move
-- their frames, pins, alerts, or minimap icons. These stay as no-ops
-- so older call sites compile and do nothing.
function C:RaiseForeignMapPins()
    return
end

function C:RaiseForeignMinimap()
    return
end

------------------------------------------------------------------------
-- Questie UI suppression (non-destructive, no-op if Questie isn't loaded)
-- Hides Questie's map/minimap icons, tracker and tooltips by hiding frames
-- and by a memory-only profile override that is always restored on logout,
-- so we never write a lasting change to their saved settings. QuestieDB is
-- not mentioned, loaded, disabled or altered.
------------------------------------------------------------------------
local savedProfileTarget
local savedProfile  -- { key = original value or UNSET }, nil if we haven't overridden
local UNSET = {}  -- sentinel: Lua tables cannot hold nil, so "was unset" must be explicit
local KEYS = { "enableMapIcons", "enableMiniMapIcons", "enableTooltips",
               "trackerEnabled", "nameplateEnabled", "nameplateTargetFrameEnabled",
               "enableObjectives", "enableTurnins", "enableAvailable" }

local function questieProfile()
    local Q = _G.Questie
    return Q and Q.db and Q.db.profile
end

local function restoreProfile()
    local prof = savedProfileTarget
    if not (prof and savedProfile) then savedProfile, savedProfileTarget = nil, nil; return end
    -- Restore each key exactly as found, including keys that were unset.
    for k, v in pairs(savedProfile) do
        if v == UNSET then
            prof[k] = nil
        else
            prof[k] = v
        end
    end
    savedProfile, savedProfileTarget = nil, nil
end

local function hideQuestieFrames()
    -- Walk likely named frames and hide them. Recreated frames are caught
    -- by the periodic apply. We never Hide QuestieDB's frames (it has none).
    local names = {
        "Questie_BaseFrame", "Questie_TrackerFrame", "QuestieTrackerBaseFrame",
        "QuestieTrackerHeaderFrame", "QuestieJourneyFrame",
    }
    for _, n in ipairs(names) do
        local f = _G[n]
        if f and f.Hide then pcall(f.Hide, f) end
    end
    -- Icon pool frames are typically named QuestieFrameN
    if type(_G) == "table" then
        -- limited scan: 1..400 is plenty and cheap
        for i = 1, 400 do
            local f = _G["QuestieFrame" .. i]
            if f and f.Hide then pcall(f.Hide, f) end
        end
    end
end

function C:ApplyQuestieSuppress()
    if not C.QuestieUILoaded() then
        -- Primary path: Questie is not installed (or is disabled). Do nothing.
        return
    end
    if not QG:Get("suppressQuestieUI") then
        restoreProfile()
        return
    end
    local prof = questieProfile()
    if savedProfile and savedProfileTarget ~= prof then restoreProfile() end
    if prof and not savedProfile then
        savedProfileTarget = prof
        savedProfile = {}
        for _, k in ipairs(KEYS) do
            local v = prof[k]
            savedProfile[k] = (v == nil) and UNSET or v
            prof[k] = false
        end
    end
    hideQuestieFrames()
end

function C:ReleaseQuestieSuppress()
    restoreProfile()
end

QG:On("LOGIN", function()
    C:ApplyQuestieSuppress()
    if C_Timer and C_Timer.NewTicker then
        -- 2.0.0-beta.31: 8s (was 2s). ApplyQuestieSuppress walks up to
        -- 400 QuestieFrameN globals; once hidden they stay hidden.
        -- QuestieUILoaded() is a cheap early-out when Questie is absent.
        C_Timer.NewTicker(8, QG.GuardTicker("Compat.lua:125", function()
            if QG:Get("suppressQuestieUI") then C:ApplyQuestieSuppress() end
        end))
    end
end)
QG:On("SETTING_CHANGED", function(key)
    if key == "suppressQuestieUI" or key == "*" then
        if QG:Get("suppressQuestieUI") then C:ApplyQuestieSuppress() else C:ReleaseQuestieSuppress() end
    end
end)
QG:RegisterEvent("PLAYER_LOGOUT", function()
    C:ReleaseQuestieSuppress()
end)

------------------------------------------------------------------------
-- RareScanner pins on our quest-log map (2.0.0-beta.14, rewritten in
-- 2.0.0-beta.22)
--
-- RareScanner's world-map provider calls RSMap.GetMapPOIs(mapID, true,
-- false) and draws rares, treasures and events with that filtered list.
-- We want the same list on our L-window map.
--
-- On Forever 1.60.1.6, RareScanner.private is only assigned when
-- RSConstants.DEBUG_MODE is true (it is false in the shipped addon).
-- The beta.14 path looked up GetMapPOIs through that export, so in a
-- real session it never found the library, fell back to walking
-- WorldMapFrame pin templates (on Forever the pins live on RS's own
-- canvas, and our L window has already dismissed the world map), and
-- drew nothing. The load-check stub set .private, which is why those
-- tests passed.
--
-- We now find the live libraries without that export: the official
-- .private table when it exists, ImportLib on it, and — when it does
-- not — the upvalues of RareScanner's global XML mixins
-- (RareScannerDataProviderMixin.RefreshAllData closes over RSMap;
-- RSEntityPinMixin.OnMouseEnter closes over RSTooltip). Calling
-- GetMapPOIs is a read of the same public data the world map uses.
-- We also snapshot pins after RS refreshes its provider, and walk
-- RS's canvas (RareScannerDataProviderMixin:GetMap()) as a fallback.
--
-- We draw OUR OWN buttons on our quest-log canvas, using the Texture
-- path RareScanner already computed
-- (Interface\AddOns\RareScanner\Media\Icons\....blp). We never copy
-- RareScanner's art into this addon. We never hook, hide, reparent,
-- restyle or move RareScanner's frames, alerts, or minimap icons.
-- We do not AddDataProvider, we do not parent to WorldMapFrame, and
-- clicks on our mirrors do not change RareScanner's filters. If
-- RareScanner is not installed, every path is a no-op.
------------------------------------------------------------------------

-- Last collect, for QuestingGateDB.diag and the load check.
C._LastRS = { available = false, source = "none", err = nil, count = 0, mapID = nil }

local libs = {}
local discovered = false

local LIB_NAMES = {
    "RareScannerMap", "RareScannerUtils", "RareScannerTooltip",
    "RareScannerConfigDB", "RareScannerWorldMap", "RareScannerWaypoints",
    "RareScannerConstants",
}

local function consider(v, into)
    if type(v) ~= "table" then return end
    if type(v.GetMapPOIs) == "function" then into.RareScannerMap = v end
    if type(v.ShowSimpleTooltip) == "function" then into.RareScannerTooltip = v end
    if type(v.FixCoord) == "function" then into.RareScannerUtils = v end
    if type(v.GetIconsWorldMapScale) == "function" then into.RareScannerConfigDB = v end
    if type(v.AddWorldMapWaypoint) == "function" then into.RareScannerWaypoints = v end
    if type(v.EnumeratePinsByTemplate) == "function" and type(v.AcquirePin) == "function" then
        into.RareScannerWorldMap = v
    end
    if type(v.ImportLib) == "function" then into._private = v end
    if type(v.libs) == "table" then
        for name, lib in pairs(v.libs) do
            if type(name) == "string" and type(lib) == "table" then
                into[name] = into[name] or lib
            end
        end
    end
end

local function importKnown(priv, into)
    if not (priv and type(priv.ImportLib) == "function") then return end
    for _, name in ipairs(LIB_NAMES) do
        local ok, lib = pcall(priv.ImportLib, name)
        -- Overwrite: tests (and a /reload) can swap the stub.
        if ok and type(lib) == "table" then into[name] = lib end
    end
end

local function scanUpvalues(fn, into)
    if type(fn) ~= "function" then return end
    local getup = debug and debug.getupvalue
    if type(getup) ~= "function" then return end
    local i = 1
    while i <= 64 do
        local ok, n, v = pcall(getup, fn, i)
        if not ok or not n then break end
        if type(v) == "table" then
            consider(v, into)
            if type(v.ImportLib) == "function" then importKnown(v, into) end
        end
        i = i + 1
    end
end

-- Session flags for GetMapPOIs discovery. On Forever, RareScanner.private
-- is only exported when DEBUG_MODE is on (it is off in the shipped 1.60.1.x
-- builds), and debug.getupvalue may be missing. We try a handful of times
-- (first call, ADDON_LOADED, one delayed pass) and then give up for the
-- session. A missing API is not an error and is never retried per entity
-- or per refresh.
local rsAPIMissing = false
local rsDiscoverTries = 0
local RS_DISCOVER_MAX = 3

local function rareScannerPresent()
    -- The AceAddon object and the provider mixin exist only when
    -- RareScanner is actually loaded. Do not treat IsAddOnLoaded
    -- alone as enough (the load-check mock can return true), and
    -- do not treat a leftover library cache as "still installed."
    if type(_G.RareScanner) == "table" then return true end
    if type(_G.RareScannerDataProviderMixin) == "table" then return true end
    return false
end

local function discover(force)
    -- After we have given up, do no further work (no upvalue walks).
    if rsAPIMissing and not force then
        return libs
    end
    -- If the official private table is available, always re-import from
    -- it so a swapped stub (or a late-loading RareScanner) is picked up.
    local RS = _G.RareScanner
    if type(RS) == "table" and type(RS.private) == "table" then
        consider(RS, libs)
        consider(RS.private, libs)
        importKnown(RS.private, libs)
        if libs.RareScannerMap and type(libs.RareScannerMap.GetMapPOIs) == "function" then
            rsAPIMissing = false
            discovered = true
            return libs
        end
    end
    -- Cache a successful find. Do not keep rescanning when the API is
    -- still missing: that was the hot path (once per refresh / entity).
    if discovered and not force and libs.RareScannerMap then return libs end
    if discovered and not force and rsAPIMissing then return libs end
    local into = {}
    -- 1) Official export (DEBUG_MODE or older RareScanner).
    if type(RS) == "table" then
        consider(RS, into)
    end
    if _G.LibStub then
        pcall(function()
            local a = LibStub("AceAddon-3.0"):GetAddon("RareScanner", true)
            if type(a) == "table" then
                consider(a, into)
                if type(a.private) == "table" then
                    consider(a.private, into)
                    importKnown(a.private, into)
                end
            end
        end)
    end
    -- 2) Forever's provider mixin: GetMap() returns RS's own canvas.
    local mix = _G.RareScannerDataProviderMixin
    if type(mix) == "table" and type(mix.GetMap) == "function" then
        local ok, m = pcall(mix.GetMap, mix)
        if ok then consider(m, into) end
    end
    -- 3) Upvalues of global XML mixins. RefreshAllData closes over
    -- RSMap.GetMapPOIs; OnMouseEnter closes over RSTooltip.
    local names = {
        "RareScannerDataProviderMixin", "RSEntityPinMixin", "RSGroupPinMixin",
        "RSWorldMapButtonMixin", "RSWorldMapProviderMixin", "RSPinMixin",
        "RSOverlayMixin", "RSGuideMixin", "RSMinimapPinMixin",
        "RSSearchMixin", "RSSearchBoxMixin", "RSNavigationMixin",
    }
    for _, name in ipairs(names) do
        local m = _G[name]
        if type(m) == "table" then
            consider(m, into)
            for _, fn in pairs(m) do
                if type(fn) == "function" then scanUpvalues(fn, into) end
            end
        end
    end
    -- 4) Methods on the AceAddon object itself (file-locals such as
    -- RSMap are closed over by RareScanner:OnEnable and friends).
    -- Do not walk .db — that table is huge.
    local function scanMethods(obj)
        if type(obj) ~= "table" then return end
        for _, fn in pairs(obj) do
            if type(fn) == "function" then
                scanUpvalues(fn, into)
                if into.RareScannerMap then return end
            end
        end
        local mt = getmetatable(obj)
        if mt and type(mt.__index) == "table" then
            for _, fn in pairs(mt.__index) do
                if type(fn) == "function" then
                    scanUpvalues(fn, into)
                    if into.RareScannerMap then return end
                end
            end
        end
    end
    scanMethods(RS)
    scanMethods(_G.RareScanner)
    libs = into
    discovered = true
    rsDiscoverTries = rsDiscoverTries + 1
    if libs.RareScannerMap and type(libs.RareScannerMap.GetMapPOIs) == "function" then
        rsAPIMissing = false
    elseif rsDiscoverTries >= RS_DISCOVER_MAX and rareScannerPresent() then
        -- Give up for this session only after RareScanner itself has
        -- been present for a full scan. Canvas / cache fallback only.
        rsAPIMissing = true
    end
    return into
end

local function rsLib(name)
    discover()
    if libs[name] then return libs[name] end
    if libs._private then importKnown(libs._private, libs) end
    return libs[name]
end

local function fixCoord(v)
    local utils = rsLib("RareScannerUtils")
    if utils and type(utils.FixCoord) == "function" then
        local ok, n = pcall(utils.FixCoord, v)
        if ok and type(n) == "number" then return n end
    end
    if type(v) == "string" then v = tonumber(v) end
    if type(v) ~= "number" then return nil end
    if v > 1 then return v / 10000 end
    return v
end

local function kindLabel(poi)
    if not poi then return "RareScanner" end
    if poi.isGroup then return "RareScanner group" end
    if poi.isContainer then return "Treasure (RareScanner)" end
    if poi.isEvent then return "Event (RareScanner)" end
    return "Rare (RareScanner)"
end

local function groupNames(poi)
    local names, seen = {}, {}
    local function add(p)
        if not p then return end
        local n = p.name
        if type(n) == "string" and n ~= "" and not seen[n] then
            seen[n] = true
            names[#names + 1] = n
        end
    end
    add(poi)
    if poi and type(poi.POIs) == "table" then
        for _, c in ipairs(poi.POIs) do add(c) end
    end
    return names
end

-- Copy only the fields we need to draw a mirror. We do not keep a
-- live reference that we write into; RareScanner owns the original.
local function snapshot(poi, mapID)
    if type(poi) ~= "table" then return nil end
    local x = fixCoord(poi.x or poi.xCoord)
    local y = fixCoord(poi.y or poi.yCoord)
    if x and y and (x < 0 or y < 0 or x > 1 or y > 1) then return nil end
    if not x or not y then return nil end
    -- Same skip RareScanner itself applies in RefreshAllData:
    -- "worldmap" entities only appear as a live vignette, not as a
    -- standing icon.
    if poi.worldmap then return nil end
    local tex = poi.Texture or poi.TopTexture or poi.texture or poi.iconFileID
    if (not tex or tex == "") and poi.isGroup and type(poi.POIs) == "table" and poi.POIs[1] then
        tex = poi.POIs[1].Texture
    end
    if type(tex) == "string" and tex == "" then tex = nil end
    return {
        source = "rarescanner",
        x = x, y = y,
        mapID = poi.mapID or mapID,
        name = poi.name,
        entityID = poi.entityID,
        isNpc = poi.isNpc and true or nil,
        isContainer = poi.isContainer and true or nil,
        isEvent = poi.isEvent and true or nil,
        isGroup = poi.isGroup and true or nil,
        Texture = tex,
        TopTexture = poi.TopTexture,
        LeftTexture = poi.LeftTexture,
        RightTexture = poi.RightTexture,
        iconAtlas = poi.iconAtlas,
        POI = poi,
        names = groupNames(poi),
    }
end

-- Injected by the load-check stub or by a unit test. Never filled in game.
C._testRarePins = C._testRarePins or {}

-- Pins snapped the last time RareScanner refreshed its world-map
-- provider, keyed by mapID. Used when GetMapPOIs cannot be reached
-- and the world map is currently closed (our L window dismisses it).
local pinCache = {}

local function collectFromGetMapPOIs(mapID)
    -- Once we know this RareScanner build does not expose GetMapPOIs,
    -- never look it up again and never surface an error string.
    if rsAPIMissing then
        local rs = _G.RareScanner
        local map = type(rs) == "table" and type(rs.private) == "table" and rs.private.RareScannerMap
        if type(map) ~= "table" or type(map.GetMapPOIs) ~= "function" then return nil end
        libs.RareScannerMap, rsAPIMissing = map, false
    end
    local RSMap = rsLib("RareScannerMap")
    if not (RSMap and type(RSMap.GetMapPOIs) == "function") then return nil end
    local ok, pois = pcall(RSMap.GetMapPOIs, mapID, true, false)
    if not ok then return nil end  -- real call failure: fall back quietly
    if pois == nil then
        pinCache[mapID] = nil  -- filtered zones must invalidate an older snapshot
        return {}
    end
    if type(pois) ~= "table" then return nil end  -- malformed response: try another source
    local out = {}
    for _, poi in pairs(pois) do
        local e = snapshot(poi, mapID)
        if e then out[#out + 1] = e end
    end
    pinCache[mapID] = (#out > 0) and out or nil
    return out
end

local function walkPinIter(mapObj, template, mapID, out)
    if not (mapObj and mapObj.EnumeratePinsByTemplate) then return end
    local ok, iter, state, key = pcall(mapObj.EnumeratePinsByTemplate, mapObj, template)
    if not ok or not iter then return end
    pcall(function()
        for pin in iter, state, key do
            if type(pin) == "table" then
                local poi = pin.POI
                local e = snapshot(poi, mapID)
                if e then out[#out + 1] = e end
            end
        end
    end)
end

-- Read-only walk of pins already sitting on a map canvas. Never
-- touches the pins. Used for RS's own canvas and, as a generic
-- fallback, WorldMapFrame (any third-party pin with a .POI).
local function collectFromCanvas(mapObj, mapID)
    if not mapObj then return {} end
    local out = {}
    walkPinIter(mapObj, "RSEntityPinTemplate", mapID, out)
    walkPinIter(mapObj, "RSGroupPinTemplate", mapID, out)
    -- Generic: any remaining pin that looks like a third-party POI.
    if mapObj.EnumerateAllPins then
        local ok, iter, state, key = pcall(mapObj.EnumerateAllPins, mapObj)
        if ok and iter then
            pcall(function()
                local seen = {}
                for i = 1, #out do seen[out[i].entityID or out[i]] = true end
                for pin in iter, state, key do
                    if type(pin) == "table" and type(pin.POI) == "table" then
                        local e = snapshot(pin.POI, mapID)
                        if e and not seen[e.entityID or e] then
                            seen[e.entityID or e] = true
                            out[#out + 1] = e
                        end
                    end
                end
            end)
        end
    end
    return out
end

local function collectFromWorldMapPins(mapID)
    local out = {}
    -- Forever RS draws on its own canvas, reached via the mixin.
    discover()
    local rsMap = libs.RareScannerWorldMap
    if not rsMap then
        local mix = _G.RareScannerDataProviderMixin
        if type(mix) == "table" and type(mix.GetMap) == "function" then
            local ok, m = pcall(mix.GetMap, mix)
            if ok then rsMap = m end
        end
    end
    if rsMap then
        local okID, id = true, mapID
        if rsMap.GetMapID then okID, id = pcall(rsMap.GetMapID, rsMap) end
        if okID and (not id or id == mapID) then
            for _, e in ipairs(collectFromCanvas(rsMap, mapID)) do out[#out + 1] = e end
        end
    end
    local WM = _G.WorldMapFrame
    if WM then
        local same = true
        if WM.GetMapID then
            local ok, id = pcall(WM.GetMapID, WM)
            if ok and type(id) == "number" and id ~= mapID then same = false end
        end
        if same then
            for _, e in ipairs(collectFromCanvas(WM, mapID)) do out[#out + 1] = e end
        end
    end
    return out
end

local providerHooked = false
-- Live RareScanner data-provider instance, captured when RS itself
-- refreshes. Used as a GetMapPOIs-free path: we may ask it to refresh
-- when WorldMapFrame is already on the same map (never SetMapID).
local lastProvider

local function hookProviderOnce()
    if providerHooked then return end
    local mix = _G.RareScannerDataProviderMixin
    if not (mix and hooksecurefunc and type(mix.RefreshAllData) == "function") then return end
    local ok = pcall(function()
        hooksecurefunc(mix, "RefreshAllData", function(self)
            -- Ignore our silent host instance (used to collect POIs
            -- without touching WorldMapFrame).
            if type(self) == "table" and self._qgSilent then return end
            if type(self) == "table" then lastProvider = self end
            local ok2, map = pcall(function()
                return self and self.GetMap and self:GetMap()
            end)
            if not ok2 or not map then return end
            local mapID
            if map.GetMapID then
                local ok3, id = pcall(map.GetMapID, map)
                if ok3 then mapID = id end
            end
            local snapped = collectFromCanvas(map, mapID)
            if mapID and #snapped > 0 then pinCache[mapID] = snapped end
        end)
    end)
    if ok then providerHooked = true end
end

-- Find a live RS provider on WorldMapFrame without adding our own.
-- Identity: same RefreshAllData function as the mixin (hooksecurefunc
-- leaves the original in place).
local function findLiveRSProvider()
    if type(lastProvider) == "table" and not lastProvider._qgSilent then
        return lastProvider
    end
    local WMF = _G.WorldMapFrame
    local mix = _G.RareScannerDataProviderMixin
    if not (WMF and type(WMF.dataProviders) == "table" and mix) then return nil end
    for provider in pairs(WMF.dataProviders) do
        if type(provider) == "table" and mix.RefreshAllData
           and provider.RefreshAllData == mix.RefreshAllData then
            lastProvider = provider
            return provider
        end
    end
    return nil
end

-- When WorldMapFrame is already on the requested map, ask the live
-- RS provider to refresh so our hook can snapshot pins. Never SetMapID.
local liveProviderRefreshDeferred = false
local function tryProviderSnapshot(mapID)
    if not mapID then return end
    local WMF = _G.WorldMapFrame
    if not WMF then return end
    local wid
    if WMF.GetMapID then
        local ok, id = pcall(WMF.GetMapID, WMF)
        if ok then wid = id end
    end
    if wid ~= mapID then return end
    local prov = findLiveRSProvider()
    if prov and type(prov.RefreshAllData) == "function" then
        -- This provider belongs to the native WorldMapFrame. RefreshAllData
        -- can rebuild its pins; unlike the private host below it is not read-only.
        if InCombatLockdown and InCombatLockdown() then
            liveProviderRefreshDeferred = true
            return
        end
        liveProviderRefreshDeferred = false
        pcall(prov.RefreshAllData, prov)
    end
end

QG:RegisterEvent("PLAYER_REGEN_ENABLED", function()
    if not liveProviderRefreshDeferred then return end
    liveProviderRefreshDeferred = false
    local function refreshAfterCombat()
        if InCombatLockdown and InCombatLockdown() then
            liveProviderRefreshDeferred = true
            return
        end
        -- Normal visibility/settings checks still apply. Do not open native UI.
        if C.RequestRareRefresh then C:RequestRareRefresh(true) end
    end
    if C_Timer and C_Timer.After then C_Timer.After(0, refreshAfterCombat)
    else refreshAfterCombat() end
end)

-- Silent off-screen host for RareScannerDataProviderMixin.
-- RareScanner 1.60.1.x (DEBUG_MODE off) does not export RSMap.GetMapPOIs,
-- and Forever may lack debug.getupvalue. The mixin itself is a global,
-- and RefreshAllData calls GetMapPOIs through a file-local — so if we
-- give a private instance our own GetMap() (never WorldMapFrame, never
-- SetMapID) we get the same filtered POI list RS would paint on the
-- world map. AcquirePin is stubbed: we record the POI and return a
-- dummy pin (no RareScanner frames, no art copied, no overlay/minimap
-- side effects).
local silentHost, silentProv

local function nop() end

local function stubAnim()
    return {
        Play = nop,
        Stop = nop,
        SetLooping = nop,
        SetScript = nop,
        IsPlaying = function() return false end,
        SetPlayback = nop,
    }
end

local function stubPin(POI)
    return {
        POI = POI,
        ShowSearchAnim = stubAnim(),
        ShowPingAnim = stubAnim(),
        HighlightRingAnim = stubAnim(),
        HighlightRing = { Hide = nop, Show = nop },
        ShowOverlay = nop,
        ShowGuide = nop,
        UpdateHighlight = nop,
        UpdateScale = nop,
        OnLoad = nop,
        OnAcquired = nop,
        OnReleased = nop,
        IsShown = function() return false end,
        GetEntityID = function()
            return POI and POI.entityID
        end,
        GetMap = function()
            return silentHost
        end,
    }
end

local function emptyIter()
    return function() return nil end
end

local function ensureSilentProvider()
    if silentProv and silentHost then
        return silentHost, silentProv
    end
    local mix = _G.RareScannerDataProviderMixin
    if not (mix and type(mix.RefreshAllData) == "function") then
        return nil, nil
    end
    local host = {
        _qgSilent = true,
        _mapID = nil,
        _pins = { entity = {}, group = {}, other = {} },
        _acquired = {},
    }
    function host:GetMapID()
        return self._mapID
    end
    function host:IsShown()
        return false
    end
    function host:GetMapFrame()
        return self
    end
    function host:RemoveAllPinsByTemplate(template)
        if template == "RSEntityPinTemplate" then
            wipe(self._pins.entity)
        elseif template == "RSGroupPinTemplate" then
            wipe(self._pins.group)
        end
        -- Overlay / guide templates: we never keep those.
    end
    function host:RemovePin(pin)
        -- no-op: we do not keep overlay/guide pins
    end
    function host:AcquirePin(template, a, b, ...)
        -- Entity / group: first arg after template is the POI.
        -- Overlay / guide: different signatures; return a dummy only.
        local POI = type(a) == "table" and a or b
        if type(POI) == "table" and (template == "RSEntityPinTemplate" or template == "RSGroupPinTemplate") then
            local bucket = (template == "RSGroupPinTemplate") and self._pins.group or self._pins.entity
            bucket[#bucket + 1] = POI
            self._acquired[#self._acquired + 1] = POI
            return stubPin(POI)
        end
        return stubPin(type(POI) == "table" and POI or nil)
    end
    function host:EnumeratePinsByTemplate(template)
        local bucket
        if template == "RSEntityPinTemplate" then
            bucket = self._pins.entity
        elseif template == "RSGroupPinTemplate" then
            bucket = self._pins.group
        end
        if not bucket or #bucket == 0 then
            return emptyIter()
        end
        -- RefreshAllData does not enumerate our entity pins for
        -- collection (it already has them from GetMapPOIs); ShowAnimations
        -- is skipped because GetMapFrame():IsShown() is false. Return
        -- an empty iterator so we never run RS pin methods.
        return emptyIter()
    end
    function host:GetNumActivePinsByTemplate(template)
        return 0
    end
    function host:TriggerEvent()
    end
    function host:AddDataProvider()
    end
    function host:RemoveDataProvider()
    end

    local inst
    if CreateFromMixins then
        local ok, made = pcall(CreateFromMixins, mix)
        if ok and type(made) == "table" then inst = made end
    end
    if not inst then
        inst = {}
        for k, v in pairs(mix) do inst[k] = v end
    end
    inst._qgSilent = true
    function inst:GetMap()
        return host
    end
    -- Never OnAdded (would also Refresh, and RS's OnAdded ignores
    -- the host argument and would bind GetMap to RSWorldMap).
    silentHost, silentProv = host, inst
    return host, inst
end

-- Run RareScanner's own RefreshAllData against our silent host.
-- Returns a list (possibly empty) on success, or nil if the mixin
-- is missing or the call failed with no POIs collected.
local function collectFromProviderHost(mapID)
    if not mapID then return nil end
    if not rareScannerPresent() then return nil end
    local host, prov = ensureSilentProvider()
    if not (host and prov and type(prov.RefreshAllData) == "function") then
        return nil
    end
    host._mapID = mapID
    wipe(host._pins.entity)
    wipe(host._pins.group)
    wipe(host._acquired)
    local ok = pcall(prov.RefreshAllData, prov)
    local raw = host._acquired
    if type(raw) ~= "table" then raw = {} end
    local out = {}
    for i = 1, #raw do
        local e = snapshot(raw[i], mapID)
        if e then out[#out + 1] = e end
    end
    if #out > 0 then
        pinCache[mapID] = out
        return out
    end
    -- Success with zero pins is authoritative (zone filtered, or
    -- nothing to show). A failed call with zero pins is not.
    if ok then
        pinCache[mapID] = nil
        return out
    end
    return nil
end

function C.RareScannerAvailable()
    discover()
    local mix = _G.RareScannerDataProviderMixin
    local hasHost = type(mix) == "table" and type(mix.RefreshAllData) == "function"
    return rareScannerPresent() and (rsLib("RareScannerMap") ~= nil or hasHost or next(pinCache) ~= nil)
end

function C.RareScannerStatus()
    local last = C._LastRS or {}
    local mix = _G.RareScannerDataProviderMixin
    local hasHost = type(mix) == "table" and type(mix.RefreshAllData) == "function"
    return {
        present = rareScannerPresent() and true or false,
        hasAPI = (libs.RareScannerMap and type(libs.RareScannerMap.GetMapPOIs) == "function") and true or false,
        hasHost = hasHost and true or false,
        gaveUp = rsAPIMissing and true or false,
        tries = rsDiscoverTries,
        source = last.source or "none",
        count = last.count or 0,
        mapID = last.mapID,
        -- err is only a real call failure, never "no GetMapPOIs"
        err = last.err,
    }
end

function C:CollectRareScannerPins(mapID)
    if not mapID then return {} end
    if not QG:Get("rareScannerLogMap") then
        C._LastRS = { available = rareScannerPresent(), source = "off", err = nil, count = 0, mapID = mapID }
        return {}
    end
    discover()
    hookProviderOnce()
    local out, source = {}, "none"
    -- Test feed first (load check).
    for _, p in ipairs(C._testRarePins) do
        if type(p) == "table" and (p.mapID == mapID or p.uiMapID == mapID or not p.mapID) then
            local e = snapshot(p, mapID)
            if e then
                e.name = e.name or p.name
                out[#out + 1] = e
            end
        end
    end
    if #out > 0 then source = "test" end
    if not rareScannerPresent() then
        C._LastRS = { available = false, source = source, err = nil, count = #out, mapID = mapID }
        return out
    end
    local fromAPI = collectFromGetMapPOIs(mapID)
    if type(fromAPI) == "table" then
        for _, e in ipairs(fromAPI) do out[#out + 1] = e end
        source = "GetMapPOIs"
        C._LastRS = { available = true, source = source, err = nil, count = #out, mapID = mapID }
        return out
    end
    -- GetMapPOIs is not a public function on this RareScanner build.
    -- Preferred path: run RS's own RefreshAllData on a silent host so
    -- their file-local GetMapPOIs (and every filter) runs for our map
    -- ID without touching WorldMapFrame.
    -- Never record this as a Lua error and never set err to "no GetMapPOIs".
    local fromHost = collectFromProviderHost(mapID)
    if type(fromHost) == "table" then
        for _, e in ipairs(fromHost) do out[#out + 1] = e end
        source = "provider-host"
        C._LastRS = { available = true, source = source, err = nil, count = #out, mapID = mapID }
        return out
    end
    -- Last resorts: live WorldMapFrame provider (same map only, no
    -- SetMapID), then canvases, then a previous cache.
    tryProviderSnapshot(mapID)
    local live = collectFromWorldMapPins(mapID)
    if #live > 0 then
        for _, e in ipairs(live) do out[#out + 1] = e end
        source = "canvas"
        C._LastRS = { available = true, source = source, err = nil, count = #out, mapID = mapID }
        return out
    end
    if pinCache[mapID] then
        for _, e in ipairs(pinCache[mapID]) do out[#out + 1] = e end
        source = "cache"
        C._LastRS = { available = true, source = source, err = nil, count = #out, mapID = mapID }
        return out
    end
    C._LastRS = { available = true, source = "empty", err = nil, count = #out, mapID = mapID }
    return out
end

function C:CollectRarePins(mapID)
    -- DBM (optional, default off) plus RareScanner (default on).
    if not mapID then return {} end
    local out = {}
    if QG.CollectDBMPins and QG:Get("dbmMapDisplay") then
        local ok, pins = pcall(QG.CollectDBMPins, mapID)
        if ok and type(pins) == "table" then
            for _, pin in ipairs(pins) do
                local e = type(pin) == "table" and pin or nil
                if e then
                    e = {
                        source = "dbm",
                        x = fixCoord(e.x) or e.x, y = fixCoord(e.y) or e.y,
                        name = e.name, Texture = e.Texture,
                        mapID = e.mapID or mapID,
                    }
                    if e.x and e.y then out[#out + 1] = e end
                end
            end
        end
    end
    for _, e in ipairs(self:CollectRareScannerPins(mapID)) do out[#out + 1] = e end
    return out
end

-- Our own pool. Never a RareScanner frame.
local rarePool = {}

local function hideTooltip(self)
    if GameTooltip and GameTooltip.IsOwned and not GameTooltip:IsOwned(self) then return end
    local ttLib = rsLib("RareScannerTooltip")
    if ttLib then
        if self and self.tooltip and type(ttLib.HideTooltip) == "function" then
            pcall(ttLib.HideTooltip, self.tooltip)
        end
        if type(ttLib.HideTooltip) == "function" then
            pcall(ttLib.HideTooltip, self)
        end
        if type(ttLib.Hide) == "function" then
            pcall(ttLib.Hide, ttLib)
        end
    end
    if self then self.tooltip = nil end
    if GameTooltip and GameTooltip.Hide then pcall(GameTooltip.Hide, GameTooltip) end
end

local function showTooltip(self)
    if not self.qgRare then return end
    local e = self.qgRare
    local ttLib = rsLib("RareScannerTooltip")
    self.POI = e.POI or e
    if ttLib and e.POI then
        local fn = e.isGroup and ttLib.ShowGroupTooltip or ttLib.ShowSimpleTooltip
        if type(fn) == "function" then
            local ok = pcall(fn, self)
            if ok then return end
        end
    end
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    local title = e.name or kindLabel(e)
    QG.SafeTooltipSetText(GameTooltip, title, QG.COLORS.gold[1], QG.COLORS.gold[2], QG.COLORS.gold[3])
    if e.names and #e.names > 1 then
        for _, n in ipairs(e.names) do
            if n ~= title then QG.SafeAddLine(GameTooltip, n, 1, 1, 1) end
        end
    end
    QG.SafeAddLine(GameTooltip, kindLabel(e), 1, 1, 1)
    GameTooltip:Show()
end

local function setTex(tex, path)
    if not tex or not tex.SetTexture then return end
    if type(path) == "string" and path ~= "" then
        pcall(tex.SetTexture, tex, path)
    elseif type(path) == "number" and path > 0 then
        pcall(tex.SetTexture, tex, path)
    end
end

local function rsIconScale()
    local cfg = rsLib("RareScannerConfigDB")
    if cfg and type(cfg.GetIconsWorldMapScale) == "function" then
        local ok, s = pcall(cfg.GetIconsWorldMapScale)
        if ok and type(s) == "number" and s > 0 then return s end
    end
    return 1
end

local function setOurWaypoint(e)
    if not e or not QG.Waypoints then return end
    local mapID = e.mapID
    if not mapID and QG.LogMap and QG.LogMap.GetMapID then
        mapID = QG.LogMap:GetMapID()
    end
    if QG.Waypoints.SetFromEntry then
        pcall(QG.Waypoints.SetFromEntry, e)
    elseif QG.Waypoints.Set then
        pcall(QG.Waypoints.Set, mapID, e.x, e.y, e.name)
    end
end

local function acquireRare(i, parent)
    local p = rarePool[i]
    if not p then
        p = CreateFrame("Button", nil, parent)
        -- RareScanner's own entity pin is 18x18 at scale 1.
        p:SetSize(18, 18)
        p.icon = QG.SafeCreateTexture(p, nil, "ARTWORK")
        p.icon:SetAllPoints()
        p.atlas = QG.SafeCreateTexture(p, nil, "OVERLAY")
        p.atlas:SetPoint("TOPLEFT", p.icon, "CENTER", -2, -2)
        p.atlas:SetPoint("BOTTOMRIGHT", p.icon, "BOTTOMRIGHT", 0, -2)
        p.atlas:Hide()
        if QG.ReceiveMouse then QG.ReceiveMouse(p) else p:EnableMouse(true) end
        p:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        p:SetScript("OnEnter", showTooltip)
        p:SetScript("OnLeave", hideTooltip)
        -- Click sets OUR waypoint. We never toggle RareScanner filters,
        -- overlays or guides (those would write into RareScanner).
        p:SetScript("OnClick", function(self, button)
            if self.qgRare then setOurWaypoint(self.qgRare) end
        end)
        p.qgRarePin = true
        rarePool[i] = p
    end
    if p.SetParent and parent then pcall(p.SetParent, p, parent) end
    p:Show()
    return p
end

local function hideAllRare()
    for i = 1, #rarePool do
        local p = rarePool[i]
        if p then
            hideTooltip(p)
            p.qgRare = nil
            p.POI = nil
            if p.Hide then p:Hide() end
        end
    end
end

function C:HideRarePins()
    hideAllRare()
end

function C._RarePoolStats()
    local n, shown = #rarePool, 0
    for i = 1, n do
        local p = rarePool[i]
        if p and p.IsShown and p:IsShown() then shown = shown + 1 end
    end
    return n, shown
end

local logHideHooked = false
local function hookLogHide()
    if logHideHooked then return end
    local w = _G.QuestingGateQuestLog or (QG.QuestLogFrame)
    if w and w.HookScript then
        local ok = pcall(w.HookScript, w, "OnHide", function()
            if QG.MapCanvasShown and QG.MapCanvasShown() then return end
            hideAllRare()
        end)
        if ok then logHideHooked = true end
    end
end

local function logWindowShown()
    -- 2.0.0: the one map canvas may sit in the L window or the M window
    if QG.MapCanvasShown then return QG.MapCanvasShown() end
    local w = QG.QuestLogFrame or _G.QuestingGateQuestLog or _G.QuestingGateLog
    if w and w.IsShown then
        local ok, shown = pcall(w.IsShown, w)
        if ok then return shown and true or false end
    end
    return false
end

local lastRareAt, lastRareMapID, lastRareGeo = 0, nil, nil
local RARE_REFRESH_SEC = 3

-- Throttled entry: only while the L map is shown, when the mapID
-- changes, or at most every 3 seconds. MapIcons and the ticker call
-- this instead of RefreshRarePins directly.
function C:RequestRareRefresh(force)
    if not logWindowShown() then
        hideAllRare()
        if QG._perf then QG._perf.rareSkip = (QG._perf.rareSkip or 0) + 1 end
        return
    end
    local now = (GetTime and GetTime()) or 0
    local mapID
    local M = QG.LogMap
    if M and M.GetMapID then
        local ok, id = pcall(M.GetMapID, M)
        if ok then mapID = id end
    end
    -- beta.33.3: a zoom or a move to the M window changes where every
    -- icon belongs; never keep the old spots for 3 seconds.
    local geo = (M and M.artWidth and string.format("%d:%d:%s", math.floor(M.artWidth + 0.5), math.floor((M.artHeight or 0) + 0.5), tostring(M.host))) or ""
    if geo ~= lastRareGeo then force = true end
    lastRareGeo = geo
    if not force and lastRareMapID == mapID and (now - lastRareAt) < RARE_REFRESH_SEC then
        if QG._perf then QG._perf.rareSkip = (QG._perf.rareSkip or 0) + 1 end
        return
    end
    lastRareAt, lastRareMapID = now, mapID
    self:RefreshRarePins()
end

function C:RefreshRarePins()
    hookLogHide()
    hookProviderOnce()
    -- Only paint mirrors on the open L-window map.
    if not logWindowShown() then hideAllRare(); return end
    discover()
    if QG._perf then
        QG._perf.rare = (QG._perf.rare or 0) + 1
        QG._perf.lastRare = (GetTime and GetTime()) or 0
    end
    -- Our mirrors are ordinary Buttons (not secure). Updating them
    -- in combat is safe and avoids leaving pins from a previous zone.
    local M = QG.LogMap
    if not M or not M.GetArt or not M.GetMapID then hideAllRare(); return end
    local art, w, h, layer
    if M.GetArtRect then
        art, w, h, layer = M:GetArtRect()
    else
        art, layer = M:GetArt()
        if art and art.GetSize then w, h = art:GetSize() end
    end
    layer = layer or art
    local mapID = M:GetMapID()
    if not art or not layer or not mapID then hideAllRare(); return end
    local list = self:CollectRarePins(mapID)
    if #list == 0 then hideAllRare(); return end
    if (not w or w == 0 or not h or h == 0) and art.GetSize then
        w, h = art:GetSize()
    end
    if (not w or w == 0) and art.GetWidth then w = art:GetWidth() end
    if (not h or h == 0) and art.GetHeight then h = art:GetHeight() end
    w, h = tonumber(w) or 0, tonumber(h) or (tonumber(w) or 0)
    if w == 0 or h == 0 then hideAllRare(); return end
    -- Sit on the foreign host (sized to the same art rect as the
    -- tiles), above the inset gold trim (+30) and our quest marks.
    local host = layer
    if M.GetForeignHost then
        local okH, fh = pcall(M.GetForeignHost, M)
        if okH and fh then host = fh end
    end
    if host and host.SetSize then
        pcall(host.SetSize, host, w, h)
        if host.SetAllPoints then pcall(host.SetAllPoints, host, art) end
        if QG.PassMouse then QG.PassMouse(host) end
    end
    host = host or layer
    local base = (art.GetFrameLevel and art:GetFrameLevel()) or (host.GetFrameLevel and host:GetFrameLevel()) or 1
    local above = base + 60
    if art.GetFrameStrata and host.SetFrameStrata then
        pcall(host.SetFrameStrata, host, art:GetFrameStrata() or "HIGH")
    end
    local scale = rsIconScale()
    local side = math.max(12, math.floor(18 * scale + 0.5))
    for i, e in ipairs(list) do
        local p = acquireRare(i, host)
        p.qgRare = e
        p.qgRarePin = true
        p.POI = e.POI or e
        p:SetSize(side, side)
        -- RareScanner's own icon, by path, at runtime. Never our art,
        -- and never a copied file. Empty path is skipped (never SetTexture("")).
        local path = e.Texture or e.TopTexture
        if e.source == "dbm" and (not path or path == "") then
            path = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8"
        end
        if not path or path == "" then
            path = e.isContainer and "Interface\\Icons\\INV_Chest_03" or "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8"
        end
        setTex(p.icon, path)
        local uv = e.POI and e.POI.TexCoords
        if type(uv) == "table" and (#uv == 4 or #uv == 8) then
            p.icon:SetTexCoord(unpack(uv))
        else
            p.icon:SetTexCoord(0, 1, 0, 1)
        end
        if e.source ~= "dbm" and type(path) == "string" and path ~= "" then C.lastRareIcon = path end
        if p.atlas then p.atlas:Hide() end
        if e.iconAtlas and type(e.iconAtlas) == "string" and e.iconAtlas ~= "" and p.atlas and p.atlas.SetAtlas then
            local ok = pcall(p.atlas.SetAtlas, p.atlas, e.iconAtlas)
            if ok and p.atlas.Show then p.atlas:Show() end
        elseif p.atlas and p.atlas.Hide then
            p.atlas:Hide()
        end
        p:ClearAllPoints()
        p:SetPoint("CENTER", art, "TOPLEFT", (e.x or 0) * w, -(e.y or 0) * h)
        if p.SetFrameLevel then p:SetFrameLevel(above) end
        if art.GetFrameStrata and p.SetFrameStrata then
            pcall(p.SetFrameStrata, p, art:GetFrameStrata() or "HIGH")
        end
        if QG.ReceiveMouse then QG.ReceiveMouse(p) end
        if p.Show then p:Show() end
    end
    for i = #list + 1, #rarePool do
        if rarePool[i] then
            hideTooltip(rarePool[i])
            rarePool[i]:Hide()
        end
    end
end

QG:On("SETTING_CHANGED", function(key)
    if key == "*" or key == "rareScannerLogMap" or key == "dbmMapDisplay" then
        if QG.Compat and QG.Compat.RequestRareRefresh then
            pcall(QG.Compat.RequestRareRefresh, QG.Compat, true)
        end
    end
end)

-- When RareScanner finishes loading after us, rediscover and refresh.
QG:RegisterEvent("ADDON_LOADED", function(name)
    if name == "RareScanner" and QG.Compat then
        discovered = false
        rsAPIMissing = false
        rsDiscoverTries = 0
        -- This forced pass counts toward the session budget, starting
        -- fresh now that RareScanner is actually loaded.
        pcall(discover, true)
        hookProviderOnce()
        if QG.Compat.RequestRareRefresh then
            pcall(QG.Compat.RequestRareRefresh, QG.Compat, true)
        end
    end
end)

-- Pick up RareScanner filter / kill-state changes while the log is open.
-- At most every 3s, and only while the L window is shown (RequestRareRefresh).
if C_Timer and C_Timer.NewTicker then
    C_Timer.NewTicker(3, QG.GuardTicker("Compat.lua:1200", function()
        if not QG:Get("rareScannerLogMap") then return end
        if logWindowShown() then
            pcall(C.RequestRareRefresh, C)
        else
            hideAllRare()
        end
    end))
end

-- One delayed discover after login, in case RareScanner finishes loading
-- after our first pass. After this, if GetMapPOIs is still missing we
-- give up for the session (RS_DISCOVER_MAX).
QG:On("LOGIN", function()
    if C_Timer and C_Timer.After then
        C_Timer.After(3, function()
            if libs.RareScannerMap and type(libs.RareScannerMap.GetMapPOIs) == "function" then
                return
            end
            -- One last forced pass after other addons have settled, even
            -- if an earlier pass already gave up (RareScanner may load late).
            rsAPIMissing = false
            pcall(discover, true)
            if not (libs.RareScannerMap and type(libs.RareScannerMap.GetMapPOIs) == "function") then
                rsAPIMissing = true
            end
            if logWindowShown() and C.RequestRareRefresh then
                pcall(C.RequestRareRefresh, C, true)
            end
        end)
    end
end)
