-- Questing Gate - The map page of the luxury quest log.
-- Our own map canvas built from the game's map data, drawn the same way the
-- stock world map does it: base art tiles + explored-area overlays
-- (C_MapExplorationInfo), the game's own quest POI buttons and player arrow.
-- The stock WorldMapFrame is never touched.
local _, QG = ...

local GOLD, SILVER = QG.COLORS.gold, QG.COLORS.silver
local GOLD_TEXT = QG.COLORS.goldText or { 1.00, 0.82, 0.00 }
local ICE = QG.COLORS.trivial or { 0.82, 0.90, 1.00 }
local M = {}
QG.LogMap = M
local box, art, pinLayer, foreignHost, arrow, arrowLayer, nav, crumb, statusText, fog
local mapID, selectedQuest, logSelection
local artReady = false
local artUnavailable, unavailableReturn, unavailableButton
local tiles, overlays, pins = {}, {}, {}
local history = {}

local function info(id) return id and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(id) end
local function bestPlayerMap()
    local id = C_Map and C_Map.GetBestMapForUnit and QG.SV(C_Map.GetBestMapForUnit("player"))
    if type(id) == "number" and id > 0 then return id end
end

-- 2.0.0: the crumb runs all the way up: World > Eastern Kingdoms > Redridge.
-- M.crumbIds holds the map id of each part (for the clickable M-window crumb).
local function isWorld(i)
    return Enum and Enum.UIMapType and i and i.mapType and i.mapType <= (Enum.UIMapType.World or 1)
end
local function crumbParts(id)
    local parts, ids, i = {}, {}, info(id)
    local guard = 0
    while i and guard < 12 do
        guard = guard + 1
        table.insert(parts, 1, isWorld(i) and "World" or (i.name or ""))
        table.insert(ids, 1, i.mapID or id)
        if isWorld(i) or not i.parentMapID or i.parentMapID == 0 then break end
        local up = info(i.parentMapID)
        if not up then break end
        i = up
    end
    return parts, ids
end
M.CrumbParts = crumbParts
local function crumbText(id) return table.concat(crumbParts(id), "  >  ") end
-- Breadcrumb: white parents and current map, gold ">" (1.1.8: parents were silver, read as grey).
local function crumbRich(id)
    local parts = crumbParts(id)
    local out = {}
    for k, name in ipairs(parts) do
        if k == #parts then table.insert(out, "|cffffffff" .. name .. "|r")
        else table.insert(out, "|cffffffff" .. name .. "|r") end
    end
    return table.concat(out, "  " .. QG.GOLD_HEX .. ">|r  ")
end

------------------------------------------------------------------------
-- Quest markers: our own LITA pins (media\\qpins), never the game's POI buttons.
-- 1.1.9: in 1.1.8 every Westfall pin was an objective pin (none of those quests was
-- ready to turn in there), and the objective art was a plain ring with a blue dot, so
-- all pins looked the same. Now:
--   ready to turn in  -> gold "?" pin (bigger glyph)
--   objectives to do  -> gold target pin with a white NUMBER; the same numbered badge
--                        sits beside the quest in the list, so each pin names its quest
--   available ("!")   -> art ready (cell 1), no data source yet
------------------------------------------------------------------------
-- 1.7.3: never use qpins cell 2 (the empty gold target ring). Turn-in is
-- a yellow "?", available a yellow "!", in-progress is the solid silver
-- "?" (q_progress) with the quest-list number in the middle.
local PIN_CELL = { turnin = 0, available = 1, objective = 0 }
M.pinNumber = {}
local function stylePin(p, kind, sel, num)
    if QG.NativeArt and QG.NativeArt.Set and QG.NativeArt.Set(p.icon, kind == "objective" and "numbered" or kind) then
        -- Use the same client art while QuestieDB is still loading.
    elseif kind == "objective" then
        p.icon:SetTexture(QG.MEDIA .. "q_progress")
        p.icon:SetTexCoord(0, 1, 0, 1)
    else
        p.icon:SetTexture(QG.MEDIA .. "qpins")
        local o = (PIN_CELL[kind] or 0) * 0.25
        p.icon:SetTexCoord(o, o + 0.25, 0, 1)
    end
    -- Glow only on the selected quest, and only when these legacy pins
    -- are actually shown (data source not ready).
    if p.glow then p.glow:SetShown(sel and true or false) end
    QG.SafeSetText(p.num, (kind == "objective" and num) and tostring(num) or "")
end

local function onPinEnter(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    local n = self.qgKind == "objective" and M.pinNumber[self.qgQuest]
    QG.SafeTooltipSetText(GameTooltip, (n and (n .. ". ") or "") .. ((QG.QuestTitle and QG.QuestTitle(self.qgQuest)) or (C_QuestLog and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(self.qgQuest)) or ""), GOLD[1], GOLD[2], GOLD[3])
    if self.qgKind == "turnin" then
        QG.SafeAddLine(GameTooltip, READY_TO_TURN_IN or "Ready to turn in", GOLD[1], GOLD[2], GOLD[3])
    end
    for _, o in ipairs((QG.QuestObjectives and QG.QuestObjectives(self.qgQuest)) or (C_QuestLog and C_QuestLog.GetQuestObjectives and C_QuestLog.GetQuestObjectives(self.qgQuest)) or {}) do
        if o.finished then QG.SafeAddLine(GameTooltip, " - " .. QG.AsText(o.text), 0.4, 0.88, 0.4)
        else QG.SafeAddLine(GameTooltip, " - " .. QG.AsText(o.text), 1, 1, 1) end
    end
    QG.SafeAddLine(GameTooltip, M.host == "map" and "Click to select this quest on the map." or "Click to open this quest.", 1, 1, 1)
    QG.SafeAddLine(GameTooltip, "Right-click or Shift-click to set a waypoint.", 1, 1, 1)
    GameTooltip:Show()
end

local function pin(i)
    local p = pins[i]
    if not p then
        p = CreateFrame("Button", nil, pinLayer)
        p.glow = QG.SafeCreateTexture(p, nil, "BACKGROUND"); p.glow:SetTexture(QG.MEDIA .. "qpins")
        p.glow:SetTexCoord(0.75, 1, 0, 1); p.glow:SetBlendMode("ADD")
        -- 1.6.2: tight ring, not a 9px halo
        p.glow:SetPoint("TOPLEFT", -2, 2); p.glow:SetPoint("BOTTOMRIGHT", 2, -2)
        p.glow:SetAlpha(0.45)
        p.icon = QG.SafeCreateTexture(p, nil, "ARTWORK"); p.icon:SetAllPoints(); p.icon:SetTexture(QG.MEDIA .. "qpins")
        p.num = QG.CreateFontString(p, "OVERLAY", "QGFontPin"); p.num:SetPoint("CENTER", 0, 0); p.num:SetTextColor(1, 1, 1)
        local hl = QG.SafeCreateTexture(p, nil, "HIGHLIGHT"); hl:SetTexture(QG.MEDIA .. "qpins"); hl:SetTexCoord(0.75, 1, 0, 1)
        hl:SetBlendMode("ADD"); hl:SetPoint("TOPLEFT", -2, 2); hl:SetPoint("BOTTOMRIGHT", 2, -2)
        hl:SetAlpha(0.5)
        p:SetSize(22, 22)
        p:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        p:SetScript("OnClick", function(self, button)
            if button == "RightButton" or (button == "LeftButton" and IsShiftKeyDown and IsShiftKeyDown()) then
                if QG.Way and QG.Way.SetFromEntry and self.qgMapPoint then
                    QG.Way.SetFromEntry(self.qgMapPoint)
                end
                return
            end
            local id = self.qgQuest
            if id and not M:SelectQuestInMap(id) and M.onSelect then M.onSelect(id) end
        end)
        p:SetScript("OnEnter", onPinEnter)
        p:SetScript("OnLeave", function() GameTooltip:Hide() end)
        pins[i] = p
    end
    p:Show()
    return p
end

local function logIndex(q)
    if QG.QuestLogIndex then
        local i = QG.QuestLogIndex(q)
        if i then return i end
    end
    local ok, i = pcall(C_QuestLog and C_QuestLog.GetLogIndexForQuestID, q)
    return (ok and i) or 9999
end

local function mapCoordinate(value)
    return type(value) == "number" and value >= 0 and value <= 1
end

function M:RefreshPins(silent)
    if not artReady then return end
    local entries, seen = {}, {}
    local function add(questID, x, y)
        if type(questID) ~= "number" or not (questID > 0) or seen[questID]
            or not mapCoordinate(x) or not mapCoordinate(y) then return end
        if QG.QuestTurnInConfirmed and QG.QuestTurnInConfirmed(questID) then return end
        local entry = { q = questID, x = x, y = y, li = logIndex(questID),
            kind = (QG.QuestIsComplete and QG.QuestIsComplete(questID) or (C_QuestLog and C_QuestLog.IsComplete and C_QuestLog.IsComplete(questID))) and "turnin" or "objective" }
        seen[questID] = entry
        entries[#entries + 1] = entry
    end
    local ok, list = pcall(C_QuestLog and C_QuestLog.GetQuestsOnMap, mapID)
    local nativeRows, nativeSeen = {}, {}
    local grid = QG.NativeAreas and QG.NativeAreas.GRID or 128
    if ok and type(list) == "table" then
        for _, q in ipairs(list) do
            if type(q) == "table" then
                local id, x, y = q.questID or q.questId or q.QuestID, q.x, q.y
                if QG.Plain then id, x, y = QG.Plain(id), QG.Plain(x), QG.Plain(y) end
                if type(id) == "number" and id > 0 then
                    add(id, x, y)
                    -- Use native sampling resolution for cache identity.
                    -- Keep the original coordinates for point placement.
                    local row = tostring(id) .. ":?"
                    if mapCoordinate(x) and mapCoordinate(y) then
                        row = id .. ":" .. math.floor(x * grid + 0.5) .. ":" .. math.floor(y * grid + 0.5)
                    end
                    if not nativeSeen[row] then
                        nativeSeen[row] = true
                        nativeRows[#nativeRows + 1] = row
                    end
                end
            end
        end
    end
    table.sort(nativeRows)
    M.nativePOIStamp = table.concat(nativeRows, ",")
    local active = QG.MapIcons and QG.MapIcons.ActiveMapQuest and QG.MapIcons.ActiveMapQuest()
    local activePoint = seen[active]
    local tracked = QG.Data and QG.Data.IsQuestTracked
    M.nativeActiveObjective = nil
    -- Only a usable native POI can stand in for an indexed marker.
    if activePoint and activePoint.kind == "objective" and QG:Get("mapObjectiveSpawns")
        and (not QG:Get("mapHideUntracked") or not tracked or tracked(active))
        and not (QG.MapIcons.HideOnContinent and QG.MapIcons.HideOnContinent(mapID))
        and not (QG:Get("mapHideUnexplored") and not QG:Get("revealUnexplored")) then
        activePoint.mapID = mapID
        M.nativeActiveObjective = activePoint
    end
    local function addWaypoint(id)
        if id and not seen[id] and C_QuestLog and C_QuestLog.GetNextWaypoint then
            local ok2, wm, wx, wy = pcall(C_QuestLog.GetNextWaypoint, id)
            if ok2 and QG.Plain then
                wm, wx, wy = QG.Plain(wm), QG.Plain(wx), QG.Plain(wy)
            end
            if ok2 and wm == mapID and type(wx) == "number" and type(wy) == "number"
                and wx >= 0 and wy >= 0 and wx <= 1 and wy <= 1 then
                add(id, wx, wy)
            end
        end
    end
    addWaypoint(active)
    if selectedQuest ~= active then addWaypoint(selectedQuest) end
    -- numbers follow the quest log order, so pin 1 is the first of these quests in the list
    table.sort(entries, function(a, b)
        local Less = QG.SafeLess or function(x, y) return x < y end
        local Eq = QG.SafeEqual or function(x, y) return x == y end
        if not Eq(a.li, b.li) then return Less(a.li, b.li) end
        return Less(a.q, b.q)
    end)
    local numbers, k, sig = {}, 0, {}
    for _, e in ipairs(entries) do
        if e.kind == "objective" then k = k + 1; numbers[e.q] = k; sig[#sig + 1] = e.q .. "=" .. k end
    end
    local _, w, h = M:GetArtRect()
    -- Always keep C_QuestLog.GetQuestsOnMap results (pin numbers, and
    -- quest IDs for the native QuestPOI blob). When our database is
    -- ready we still draw a native pin for any quest we have no DB
    -- mark for, instead of hiding the whole set. Quests we already
    -- draw (our "!" / "?" / slay / loot) are skipped so they don't
    -- get a second gold ring.
    local have, haveExact = {}, {}
    local function record(candidate, questID)
        if not questID then return end
        have[questID] = true
        local x, y = candidate.trueX or candidate.x, candidate.trueY or candidate.y
        local e = seen[questID]
        if e and type(x) == "number" and type(y) == "number"
            and ((e.kind == "objective" and candidate.kind == "spawn")
                or (e.kind == "turnin" and candidate.kind == "turnin"))
            and math.abs(x - e.x) < 0.00001 and math.abs(y - e.y) < 0.00001 then
            haveExact[questID] = true
        end
    end
    if QG.Data and QG.Data.IsReady and QG.Data.IsReady() and QG.MapIcons and QG.MapIcons.CollectForCanvas then
        local ok, ours = pcall(function() return QG.MapIcons:CollectForCanvas(mapID, active) end)
        if ok and type(ours) == "table" then
            for _, e in ipairs(ours) do
                record(e, e.questId)
                if type(e.members) == "table" then
                    for _, m in ipairs(e.members) do record(m, m.questId) end
                end
            end
        end
    end
    local markers = QG.MapIcons
    local hideContinent = markers and markers.HideOnContinent and markers.HideOnContinent(mapID)
    local pinScale, pinAlpha, objectiveScale, turnInScale = 1, 1, 1, 1
    if markers and markers.BasePinLook then pinScale, pinAlpha = markers.BasePinLook() end
    if markers and markers.TypeSizeMul then
        objectiveScale, turnInScale = markers.TypeSizeMul("spawn"), markers.TypeSizeMul("turnin")
    end
    local centered = markers and markers.nativeAreaMapID == mapID and markers.nativeAreaQuestIDs
    local drawn = 0
    local px, py
    for _, e in ipairs(entries) do
        local show
        if e.kind == "turnin" then
            show = QG:Get("mapTurnInIcons")
        else
            local filterWatch = QG:Get("mapHideUntracked")
            local isTracked = QG.Data and QG.Data.IsQuestTracked
            show = QG:Get("mapObjectiveSpawns") and not (centered and centered[e.q])
                and (QG:Get("mapShowAllQuests") or e.q == active)
                and (not filterWatch or not isTracked or isTracked(e.q))
        end
        -- Prefer the active quest's game-provided point until a matching
        -- indexed objective or a measured native area can represent it.
        if show and not hideContinent and ((e.q == active and not haveExact[e.q]) or not have[e.q]) then
            drawn = drawn + 1
            if drawn == 1 and markers and markers.PinFadePlayerPosition then
                px, py = markers.PinFadePlayerPosition(mapID)
            end
            local p = pin(drawn)
            local sel = e.q == selectedQuest
            p.qgQuest, p.qgKind = e.q, e.kind
            p.qgMapPoint = { questId = e.q, mapID = mapID, x = e.x, y = e.y }
            stylePin(p, e.kind, sel, numbers[e.q])
            p:SetFrameLevel(pinLayer:GetFrameLevel() + (sel and 6 or 2))
            local sz = (e.kind == "turnin" and 22 or 20) + (sel and 2 or 0)
            local kindScale = e.kind == "turnin" and turnInScale or objectiveScale
            sz = math.floor(sz * pinScale * kindScale + 0.5)
            p:SetSize(sz, sz)
            local alpha = pinAlpha
            if px and py then alpha = alpha * markers.FadeAtPlayerPosition(e.x, e.y, px, py) end
            p.icon:SetAlpha(alpha)
            p.num:SetAlpha(alpha)
            p.glow:SetAlpha(0.45 * alpha)
            p:ClearAllPoints(); p:SetPoint("CENTER", art, "TOPLEFT", e.x * w, -e.y * h)
        end
    end
    for i = drawn + 1, #pins do if pins[i] then pins[i]:Hide() end end
    M.legacyPinCount = drawn
    M.pinNumber = numbers
    sig = table.concat(sig, ",")
    if sig ~= M.pinSig then M.pinSig = sig; if M.onPinsChanged then M.onPinsChanged() end end
    if not silent then QG:Fire("LOG_PINS_REFRESHED", mapID) end
end

local function cursorXY()
    if not art or not art.GetEffectiveScale then return 0, 0 end
    local x, y = GetCursorPosition()
    local s = art:GetEffectiveScale()
    if not s or s == 0 then return 0, 0 end
    local left, top = art:GetLeft(), art:GetTop()
    local w, h = M.artWidth, M.artHeight
    if not w or not h or w == 0 or h == 0 then
        w, h = art:GetWidth(), art:GetHeight()
    end
    if not left or not top or not w or not h or w == 0 or h == 0 then return 0, 0 end
    x, y = x / s - left, top - y / s
    return x / w, y / h
end

-- 2.0.0-beta.13: the quest-log map no longer draws a coordinate
-- footer. Forever already shows coordinates under the minimap.
-- Call sites still invoke this; it is a no-op.
-- 2.0.0: the M window shows player and cursor coordinates (callback).
local function updateCoords(px, py)
    if M.onCoords then pcall(M.onCoords, px, py) end
end

local function updateArrow()
    if not mapID or not arrow then return end
    local pos = C_Map and C_Map.GetPlayerMapPosition and QG.SV(C_Map.GetPlayerMapPosition(mapID, "player"))
    local x, y
    if pos and pos.GetXY then x, y = pos:GetXY() end
    if not x or x <= 0 or y <= 0 or x >= 1 or y >= 1 then
        arrow:Hide()
        updateCoords(nil, nil)
        return
    end
    updateCoords(x, y)
    local _, w, h = M:GetArtRect()
    if not w or not h or w == 0 then arrow:Hide() return end
    arrow:ClearAllPoints()
    arrow:SetPoint("CENTER", art, "TOPLEFT", x * w, -y * h)
    local f = GetPlayerFacing and QG.SV(GetPlayerFacing())
    if f and arrow.SetRotation then pcall(arrow.SetRotation, arrow, f) end
    arrow:Show()
end

------------------------------------------------------------------------
-- Drawing a map: base tiles, then explored overlays (as the stock map does)
------------------------------------------------------------------------
local function pow2(n) local f = 16; while f < n do f = f * 2 end; return f end

local function drawOverlays(id, L1, scale)
    local n = 0
    local ok, list = pcall(C_MapExplorationInfo and C_MapExplorationInfo.GetExploredMapTextures, id)
    if ok and type(list) == "table" then
        local TW, TH = L1.tileWidth, L1.tileHeight
        for _, e in ipairs(list) do
            local wide = math.ceil(e.textureWidth / TW)
            local tall = math.ceil(e.textureHeight / TH)
            for j = 1, tall do
                local ph, fh
                if j < tall then ph, fh = TH, TH else ph = e.textureHeight % TH; if ph == 0 then ph = TH end; fh = pow2(ph) end
                for k = 1, wide do
                    local pw, fw
                    if k < wide then pw, fw = TW, TW else pw = e.textureWidth % TW; if pw == 0 then pw = TW end; fw = pow2(pw) end
                    local file = e.fileDataIDs and e.fileDataIDs[(j - 1) * wide + k]
                    if file then
                        n = n + 1
                        local t = overlays[n]
                        if not t then t = QG.SafeCreateTexture(art, nil, "ARTWORK", nil, 2); overlays[n] = t end
                        t:SetTexture(file)
                        t:SetTexCoord(0, pw / fw, 0, ph / fh)
                        t:SetSize(pw * scale, ph * scale)
                        t:ClearAllPoints()
                        t:SetPoint("TOPLEFT", art, "TOPLEFT", (e.offsetX + TW * (k - 1)) * scale, -(e.offsetY + TH * (j - 1)) * scale)
                        t:Show()
                    end
                end
            end
        end
    end
    for i = n + 1, #overlays do overlays[i]:Hide() end
    -- Reveal-unexplored is ours: when OFF, a black fog sits under the explored
    -- overlay tiles (ARTWORK sublevel 1; overlays are sublevel 2). When ON (the
    -- default) there is no fog, which is the same look as 1.3.0. We use the
    -- game's GetExploredMapTextures, never a copied overlay table.
    if art then
        if not fog then
            fog = QG.SafeCreateTexture(art, nil, "ARTWORK", nil, 1)
            fog:SetColorTexture(0, 0, 0, 0.78)
            fog:SetAllPoints(art)
            fog.qgFog = true
        end
        -- beta.33.1: never a fog over a map that has no explored overlays
        if QG:Get("revealUnexplored") or n == 0 then fog:Hide() else fog:Show() end
    end
end

local artRetryDelays = { 0.25, 1, 3 }
local pendingArtRetry, pendingPlayerMap

local function retryMissingArt(id, attempt)
    local delay = artRetryDelays[attempt]
    if pendingArtRetry then return true end
    if not delay or not box:IsVisible() or not (C_Timer and C_Timer.After) then return false end
    local function retry()
        if pendingArtRetry ~= retry then return end
        pendingArtRetry = nil
        if mapID == id and box:IsVisible() then M:SetMap(id, true, attempt + 1) end
    end
    pendingArtRetry = retry
    C_Timer.After(delay, retry)
    return true
end

local function clearUnavailableReturn()
    unavailableReturn = nil
    if unavailableButton then unavailableButton:Hide() end
end

function M:OfferUnavailableReturn(id, label, action)
    if self.host ~= "log" or id ~= mapID or artReady or not box:IsVisible() then return end
    unavailableReturn = action
    unavailableButton:SetText(label)
    unavailableButton:SetShown(artUnavailable)
    return function()
        if unavailableReturn == action then clearUnavailableReturn() end
    end
end

function M:SetMap(id, fromHistory, retryAttempt)
    if not box or not id then return end
    self.mapRevision = (self.mapRevision or 0) + 1
    local changedMap = id ~= mapID
    if not fromHistory or changedMap then
        pendingPlayerMap = nil
        clearUnavailableReturn()
    end
    if mapID and changedMap and not fromHistory then
        table.insert(history, mapID)
        if #history > 30 then table.remove(history, 1) end
    end
    if changedMap then
        pendingArtRetry = nil
        M.zoom, M.panX, M.panY = 1, 0, 0
    end
    mapID = id
    if nav.back then nav.back:SetEnabled(#history > 0) end
    local layers = C_Map and C_Map.GetMapArtLayers and C_Map.GetMapArtLayers(id)
    local L1 = layers and layers[1]
    local textures = L1 and C_Map and C_Map.GetMapArtLayerTextures and C_Map.GetMapArtLayerTextures(id, 1)
    local missingArt = not L1 or not textures or #textures == 0
    if (changedMap or missingArt and artReady) and M.onCursor then pcall(M.onCursor) end
    if missingArt then
        local wasReady = artReady
        artReady = false
        art:Hide()
        arrow:Hide()
        updateCoords(nil, nil)
        if wasReady then
            if QG.QuestBlob then QG.QuestBlob:Hide() end
            if QG.MapIcons then QG.MapIcons:RefreshLog() end
        end
    end
    for _, t in ipairs(tiles) do t:Hide() end
    local crumbStr = crumbRich(id)
    if QG:Get("zoneLevels") and QG.ZoneLevels and QG.ZoneLevels.ForMap then
        local range = QG.ZoneLevels.ForMap(id)
        local rs = range and QG.ZoneLevels.Text(range)
        if rs then
            crumbStr = crumbStr .. "  " .. QG.GOLD_HEX .. "(" .. rs .. ")|r"
        end
    end
    QG.SafeSetText(crumb, crumbStr)
    if M.onMapChanged then pcall(M.onMapChanged, id) end
    local i = info(id)
    if nav.up then nav.up:SetEnabled(i and i.parentMapID and i.parentMapID > 0 or false) end
    if missingArt then
        -- Layout can discover late art without restarting an expired request.
        local keepUnavailable = fromHistory and not changedMap and not retryAttempt and artUnavailable
        local retrying = not keepUnavailable and retryMissingArt(id, retryAttempt or 1)
        artUnavailable = not retrying
        unavailableButton:SetShown(artUnavailable and unavailableReturn ~= nil)
        QG.SafeSetText(statusText, retrying and "Loading map…" or "No map for this area.")
        statusText:Show()
        return
    end
    pendingArtRetry = nil
    -- fill the frame: size to the map's own aspect, crop the rare odd one
    local bw, bh = box:GetWidth(), box:GetHeight()
    -- 1.6.2: the stock map tiles include a parchment frame around the
    -- painted world. Scale past that border (~6% a side) and clip so the
    -- art fills our gold frame edge-to-edge, with no empty strip and no
    -- second "frame inside the frame".
    -- beta.33.3: no crop. The 1.14 crop pushed every mark in the outer
    -- ~6% of a zone (edge-of-zone givers, coastline camps) outside the
    -- visible map. The whole map is shown at its own aspect, exactly as
    -- the game's map does; the M window's map area has that same aspect,
    -- so the art fills it edge to edge.
    local CROP = 1
    local scale = math.min(bw / L1.layerWidth, bh / L1.layerHeight) * CROP
    -- 2.0.0: mouse-wheel zoom in the M window (1x = the fitted view)
    scale = scale * (M.zoomEnabled and (M.zoom or 1) or 1)
    -- Remember the EXACT size used to place tiles, and use that same
    -- rect for pins, the player arrow, and cursor-to-map conversion.
    -- art:GetSize() on some clients returns the clipped (box) size,
    -- which is smaller than this after CROP and shifts every pin
    -- toward the top-left (Moonbrook floats inland / off the coast).
    M.artWidth = L1.layerWidth * scale
    M.artHeight = L1.layerHeight * scale
    M.artScale = scale
    art:SetSize(M.artWidth, M.artHeight)
    M:ApplyPan()
    if art.SetClipsChildren then art:SetClipsChildren(true) end
    if M.SyncPinLayers then M:SyncPinLayers() end
    local cols = math.ceil(L1.layerWidth / L1.tileWidth)
    for idx, file in ipairs(textures) do
        local t = tiles[idx]
        if not t then t = QG.SafeCreateTexture(art, nil, "ARTWORK", nil, 0); tiles[idx] = t end
        local r, c = math.floor((idx - 1) / cols), (idx - 1) % cols
        t:SetTexture(file)
        t:SetSize(L1.tileWidth * scale, L1.tileHeight * scale)
        t:ClearAllPoints(); t:SetPoint("TOPLEFT", art, "TOPLEFT", c * L1.tileWidth * scale, -r * L1.tileHeight * scale)
        t:Show()
    end
    drawOverlays(id, L1, scale)
    artReady = true
    artUnavailable = false
    clearUnavailableReturn()
    statusText:Hide()
    art:Show()
    self:RefreshPins(); updateArrow()
    QG:Fire("LOG_MAP_CHANGED", mapID)
    if C_Timer and C_Timer.After then
        local rev, host, focus = self.mapRevision, self.host, selectedQuest
        C_Timer.After(0, function()
            if rev ~= self.mapRevision or host ~= self.host or focus ~= selectedQuest
                or not artReady or not QG.MapCanvasShown() then return end
            self:SyncPinLayers()
            self:RefreshPins(true)
            if QG.MapIcons and QG.MapIcons.RefreshLog then QG.MapIcons:RefreshLog(true) end
            if QG.Compat and QG.Compat.RequestRareRefresh then QG.Compat:RequestRareRefresh(true) end
        end)
    end
end

function M:Back()
    clearUnavailableReturn()
    pendingPlayerMap = nil
    local prev = table.remove(history)
    if prev then self:SetMap(prev, true) end
end

function M:QuestZone(id)
    if not id then return end
    local ok, zone = pcall(GetQuestUiMapID, id, true)
    if not ok and GetQuestUiMapID then ok, zone = pcall(GetQuestUiMapID, id) end
    if QG.Plain then zone = QG.Plain(zone) end
    if ok and type(zone) == "number" and zone > 0 then return zone end
    if C_QuestLog and C_QuestLog.GetNextWaypoint then
        ok, zone = pcall(C_QuestLog.GetNextWaypoint, id)
        if QG.Plain then zone = QG.Plain(zone) end
        if ok and type(zone) == "number" and zone > 0 then return zone end
    end
end

-- Ignore stale first-open work after navigation, rehosting or closure.
function M:OpenLogZone()
    local id = QG.MapIcons and QG.MapIcons.ActiveMapQuest and QG.MapIcons.ActiveMapQuest()
        or QG._activeQuest
    selectedQuest = id
    local zone = self:QuestZone(id)
    if zone then self:SetMap(zone) else self:Here() end
    if not zone and id and C_Timer and C_Timer.After then
        local rev = self.mapRevision
        for _, delay in ipairs({0.15, 0.65}) do
            C_Timer.After(delay, function()
                if self.host == "map" or selectedQuest ~= id or self.mapRevision ~= rev or not QG.MapCanvasShown() then return end
                local ready = self:QuestZone(id)
                if ready then self:SetMap(ready) end
            end)
        end
    end
end

function M:ShowQuest(questID, keepMap)
    if questID then clearUnavailableReturn() end
    selectedQuest = questID
    if keepMap and mapID then self:RefreshPins(); return end
    -- In-log quests: the game knows the map. Available quests (not in the
    -- log) have no GetQuestUiMapID; use the giver's spawn from our DB.
    local m = self:QuestZone(questID)
    if (type(m) ~= "number" or m <= 0) and questID and QG.Data and QG.Data.QuestGiverSpot
        and QG.Data.IsAvailable and QG.Data.IsAvailable(questID, true) then
        local g = QG.Data.QuestGiverSpot(questID)
        if g and type(g.mapID) == "number" and g.mapID > 0 then m = g.mapID end
    end
    if type(m) == "number" and m > 0 then self:SetMap(m) else self:RefreshPins() end
end
function M:Select(questID) selectedQuest = questID; self:RefreshPins() end
-- M borrows the canvas and parks L's selection until it returns.
local function questLeftLog(id)
    if selectedQuest == id then selectedQuest = nil end
    if logSelection == id then logSelection = nil end
end
QG:RegisterEvent("QUEST_REMOVED", questLeftLog)
QG:RegisterEvent("QUEST_TURNED_IN", questLeftLog)

function M:GetSelectedQuestInMap()
    if self.host == "map" then return selectedQuest end
end
function M:SelectQuestInMap(questID)
    if self.host ~= "map" or not questID then return false end
    -- Consume the map click locally; never open the L window, which
    -- would take this canvas away. Keep the current map, zoom and pan.
    self:Select(questID)
    return true
end
function M:Here()
    local id = bestPlayerMap()
    if id then self:SetMap(id); return end

    local fallback = mapID
    self:SetMap(fallback or 947)
    if not (box and box:IsVisible() and C_Timer and C_Timer.After
        and C_Map and C_Map.GetBestMapForUnit) then return end

    -- A first open or a zone transition can precede the player's map ID.
    -- Keep the fallback usable while checking only this My Zone request.
    local attempt = 1
    local function retry()
        if pendingPlayerMap ~= retry then return end
        if not box:IsVisible() then pendingPlayerMap = nil; return end
        local playerMap = bestPlayerMap()
        if playerMap then
            pendingPlayerMap = nil
            -- Do not add the synthetic first-open world map to Back history.
            if playerMap ~= mapID then M:SetMap(playerMap, not fallback) end
            return
        end
        attempt = attempt + 1
        local delay = artRetryDelays[attempt]
        if delay then C_Timer.After(delay, retry) else pendingPlayerMap = nil end
    end
    pendingPlayerMap = retry
    C_Timer.After(artRetryDelays[attempt], retry)
end
function M:GetMapID() return mapID end
function M:IsArtReady() return artReady end
function M:GetArt() return art, pinLayer, mapID end
function M:GetForeignHost() return foreignHost end

-- The rect the map tiles were drawn into. Pins MUST use this, not a
-- later art:GetSize(), so marks line up with the painted world (and
-- with the game's world map, which uses the same 0-1 coordinates).
function M:GetArtRect()
    local w, h = M.artWidth, M.artHeight
    if (not w or w == 0 or not h or h == 0) and art then
        if art.GetWidth then w = art:GetWidth() end
        if art.GetHeight then h = art:GetHeight() end
    end
    return art, w, h, pinLayer
end

function M:SyncPinLayers()
    local w, h = M.artWidth, M.artHeight
    if not art or not w or not h or w == 0 then return end
    for _, f in ipairs({ pinLayer, foreignHost }) do
        if f then
            if f.SetSize then f:SetSize(w, h) end
            if f.ClearAllPoints then f:ClearAllPoints() end
            if f.SetAllPoints then f:SetAllPoints(art) end
            if QG.PassMouse then QG.PassMouse(f) end
        end
    end
    arrowLayer:SetFrameLevel(pinLayer:GetFrameLevel() + 75)
    if QG.MapIcons and QG.MapIcons.SyncLogHost then
        QG.MapIcons:SyncLogHost(art, w, h)
    end
end

-- 2.0.0-beta.11: the quest-log window can grow the map into the list
-- column. Resize the toolbar to the new width and re-fit the art.
function M:Relayout(w)
    if nav and w and tonumber(w) and tonumber(w) > 0 then
        nav:SetWidth(tonumber(w))
    end
    if mapID and box then
        -- beta.33.3: keep the clip box in step with its inset before re-fitting
        local pi = box.GetParent and box:GetParent()
        local pad = (M.host == "map") and (M.MAP_PAD or 6) or 24
        if pi and pi.GetWidth and pi:GetWidth() > 2 * pad then box:SetSize(pi:GetWidth() - 2 * pad, pi:GetHeight() - 2 * pad) end
        self:SetMap(mapID, true)
    end
end


------------------------------------------------------------------------
-- 2.0.0: zoom and pan (M window only), and moving the one map canvas
-- between the L window and the M window. There is only ever one map, so
-- every mark module (our icons, party, dungeons, route, RareScanner)
-- keeps drawing onto it whichever window shows it.
------------------------------------------------------------------------
M.zoom, M.panX, M.panY = 1, 0, 0
M.MAX_ZOOM = 4
function M:ApplyPan()
    if not art or not box then return end
    local bw, bh = box:GetWidth() or 0, box:GetHeight() or 0
    local w, h = M.artWidth or bw, M.artHeight or bh
    local mx, my = math.max(0, (w - bw) / 2), math.max(0, (h - bh) / 2)
    M.panX = math.max(-mx, math.min(mx, M.panX or 0))
    M.panY = math.max(-my, math.min(my, M.panY or 0))
    art:ClearAllPoints()
    art:SetPoint("CENTER", box, "CENTER", M.panX, M.panY)
end

-- Zoom by `steps` wheel notches, keeping the map point under the cursor still.
function M:ZoomBy(steps, nx, ny)
    if not M.zoomEnabled or not mapID or type(steps) ~= "number" or steps == 0 then return false end
    local old = M.zoom or 1
    local new = math.max(1, math.min(M.MAX_ZOOM, old * 1.12 ^ steps))
    if math.abs(new - old) < 0.001 then return false end
    nx, ny = nx or 0.5, ny or 0.5
    local w0, h0 = M.artWidth or 0, M.artHeight or 0
    local cx = (M.panX or 0) + (nx - 0.5) * w0
    local cy = (M.panY or 0) - (ny - 0.5) * h0
    M.zoom = new
    local w1, h1 = w0 * new / old, h0 * new / old
    M.panX = cx - (nx - 0.5) * w1
    M.panY = cy + (ny - 0.5) * h1
    if new <= 1.0001 then M.panX, M.panY = 0, 0 end
    self:SetMap(mapID, true)
    return true
end

function M:PanBy(dx, dy)
    M.panX, M.panY = (M.panX or 0) + dx, (M.panY or 0) + dy
    self:ApplyPan()
end

function M:ResetZoom()
    M.zoom, M.panX, M.panY = 1, 0, 0
    if mapID then self:SetMap(mapID, true) end
end

M.host = "log"
function M:Rehost(kind, parent, mapInset, x, y, w, hostWin, deferMap)
    if not box or not nav then return false end
    if M.host ~= kind then
        clearUnavailableReturn()
        pendingArtRetry, pendingPlayerMap = nil, nil
        if kind == "map" then
            logSelection, selectedQuest = selectedQuest, nil
        elseif M.host == "map" then
            selectedQuest, logSelection = logSelection, nil
        end
    end
    M.host = kind
    M.hostWin = hostWin
    M.zoomEnabled = (kind == "map")
    QG.SetMouseWheel(box, M.zoomEnabled)
    QG.SetMouseWheel(art, M.zoomEnabled)
    if kind ~= "map" then M.zoom, M.panX, M.panY = 1, 0, 0 end
    nav:SetParent(parent)
    nav:ClearAllPoints(); nav:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    if w then nav:SetWidth(w) end
    -- On M open the caller selects its destination immediately after
    -- reparenting. Keep the previous L canvas hidden until that draw.
    if deferMap then art:Hide() end
    box:SetParent(mapInset)
    -- beta.33.3: the M window uses a slim trim so the map fills the window
    local pad = (kind == "map") and (M.MAP_PAD or 6) or 24
    box:ClearAllPoints(); box:SetPoint("TOPLEFT", pad, -pad); box:SetPoint("BOTTOMRIGHT", -pad, pad)
    if box.SetSize and mapInset.GetWidth then
        local iw, ih = mapInset:GetWidth(), mapInset:GetHeight()
        if iw and ih and iw > 2 * pad then box:SetSize(iw - 2 * pad, ih - 2 * pad) end
    end
    if M.menu and M.menu.Hide then M.menu:Hide() end
    -- the M window has its own clickable crumb row; the L window keeps this one
    if nav.crumbBtn then nav.crumbBtn:SetShown(kind ~= "map") end
    if nav.SetFrameLevel and parent.GetFrameLevel then pcall(nav.SetFrameLevel, nav, (parent:GetFrameLevel() or 1) + 5) end
    if mapID and not deferMap then self:SetMap(mapID, true) end
    return true
end
function M:HostWindow()
    return M.hostWin or QG.QuestLogFrame or _G.QuestingGateQuestLog
end
function QG.MapCanvasShown()
    local w = M:HostWindow()
    if w and w.IsShown then
        local ok, shown = pcall(w.IsShown, w)
        if ok then return shown and true or false end
    end
    return false
end
function M:CursorMapXY()
    if not artReady or not art:IsShown() then return nil end
    local nx, ny = cursorXY()
    if not nx or nx <= 0 or ny <= 0 or nx >= 1 or ny >= 1 then return nil end
    return nx, ny
end

local function childAt(nx, ny)
    if not C_Map.GetMapInfoAtPosition then return nil end
    local ok, i = pcall(C_Map and C_Map.GetMapInfoAtPosition, mapID, nx, ny)
    if not ok or not i or i.mapID == mapID then return nil end
    while i and i.parentMapID and i.parentMapID ~= mapID do i = info(i.parentMapID) end
    return i
end

local function zoneMenu()
    local menu = M.menu
    if not menu then
        menu = CreateFrame("Frame", nil, box)
        menu:SetFrameLevel(box:GetFrameLevel() + 40)
        -- Our own menu: recessed game inset, not a stock tooltip border.
        -- The menu itself stays clickable; the decorative lip PassMouse's.
        if QG.PaintInset then QG:PaintInset(menu, { cw = 20 }) end
        menu:EnableMouse(true)
        menu.items = {}
        M.menu = menu
    end
    if menu:IsShown() then menu:Hide(); return end
    local parent = info(mapID)
    while parent and Enum.UIMapType and parent.mapType > Enum.UIMapType.Continent and parent.parentMapID do parent = info(parent.parentMapID) end
    local kids = parent and C_Map.GetMapChildrenInfo and C_Map.GetMapChildrenInfo(parent.mapID, Enum.UIMapType and Enum.UIMapType.Zone, false) or {}
    table.sort(kids, function(a, b)
        local Less = QG.SafeLess or function(x, y) return x < y end
        return Less(a.name, b.name)
    end)
    local perCol = math.max(1, math.ceil(#kids / 3))
    local x0 = (QG.InsetTitleX and QG.InsetTitleX(menu)) or 26   -- 2.0.0: clear of the corner knots
    local colW = (box:GetWidth() - 8 - x0 * 2) / 3
    for i, k in ipairs(kids) do
        local b = menu.items[i]
        if not b then
            b = CreateFrame("Button", nil, menu)
            b:SetHeight(18)
            b:SetNormalFontObject("GameFontHighlightSmall"); b:SetHighlightFontObject("GameFontNormalSmall")
            b:SetScript("OnClick", function(self) menu:Hide(); M:SetMap(self.mapID) end)
            menu.items[i] = b
        end
        b.mapID = k.mapID
        QG.SafeSetText(b, k.name); b:GetFontString():ClearAllPoints(); b:GetFontString():SetPoint("LEFT")
        b:SetWidth(colW - 8); b:ClearAllPoints()
        b:SetPoint("TOPLEFT", menu, "TOPLEFT", x0 + math.floor((i - 1) / perCol) * colW, -10 - ((i - 1) % perCol) * 18)
        b:Show()
    end
    for i = #kids + 1, #menu.items do menu.items[i]:Hide() end
    menu:SetSize(box:GetWidth() - 8, perCol * 18 + 20)
    menu:ClearAllPoints(); menu:SetPoint("TOP", box, "TOP", 0, -4)
    menu:Show()
end

M.ZoneMenu = function() zoneMenu() end

local HELP = "Click a zone to zoom in. Right-click to zoom out.\nClick the zone name above the map to pick another zone."

-- Toolbar (approved v2 mockup): back arrow, Zoom Out, My Zone on the left and the
-- breadcrumb right-aligned. The breadcrumb doubles as the zone picker. No world-map
-- button: this window is the map screen.
function M:Build(parent, mapInset, x, y, w, onSelect, th)
    M.onSelect = onSelect
    th = th or 28                                   -- 2.0.0-beta.31: roomier map toolbar
    nav = CreateFrame("Frame", nil, parent)
    nav:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y); nav:SetSize(w, th)
    M.nav = nav
    M.logHost = { parent = parent, inset = mapInset, x = x, y = y, w = w }
    -- 1.1.8: the small arrow-only "previous map" button is gone. Zoom Out (and right-click
    -- on the map) goes up a level and My Zone jumps home, which covers every case it did.
    nav.up = QG:LitaButton(nav, "Zoom Out", 126, th, function() local i = info(mapID); if i and i.parentMapID and i.parentMapID > 0 then M:SetMap(i.parentMapID) end end, "black", nil, "QGLogButton")
    nav.up:SetPoint("LEFT"); nav.up:SetWidth(QG.LogButtonWidth(nav.up))
    nav.up.tip = function(t) QG.SafeTooltipSetText(t, "Zoom out", 1, 1, 1); QG.SafeAddLine(t, "Right-clicking the map also zooms out.", SILVER[1], SILVER[2], SILVER[3], true) end
    nav.here = QG:LitaButton(nav, "My Zone", 117, th, function()
        clearUnavailableReturn()
        M:Here()
    end, "black", nil, "QGLogButton")
    nav.here:SetPoint("LEFT", nav.up, "RIGHT", 12, 0); nav.here:SetWidth(QG.LogButtonWidth(nav.here))
    nav.here.tip = function(t) QG.SafeTooltipSetText(t, "Back to where you are", 1, 1, 1) end
    local crumbAfter = nav.here
    if QG.Services and QG.Services.AttachButton then
        local svc = QG.Services.AttachButton(nav, nav.here, th)
        if svc then crumbAfter = svc end
    end
    QG:On("TEXT_SCALED", function()
        nav.up:SetWidth(QG.LogButtonWidth(nav.up))
        nav.here:SetWidth(QG.LogButtonWidth(nav.here))
        if nav.services and QG.LogButtonWidth then nav.services:SetWidth(QG.LogButtonWidth(nav.services)) end
    end)
    nav.crumbBtn = CreateFrame("Button", nil, nav)
    nav.crumbBtn:SetPoint("TOPRIGHT", nav, "TOPRIGHT", -6, 0); nav.crumbBtn:SetPoint("BOTTOMLEFT", crumbAfter, "BOTTOMRIGHT", 12, 0)
    crumb = QG.CreateFontString(nav.crumbBtn, "OVERLAY", "QGLogQuest")
    crumb:SetPoint("RIGHT"); crumb:SetPoint("LEFT")
    crumb:SetJustifyH("RIGHT"); crumb:SetWordWrap(false); crumb:SetTextColor(GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])
    nav.crumbBtn:SetScript("OnClick", function() zoneMenu() end)
    nav.crumbBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        QG.SafeTooltipSetText(GameTooltip, crumbText(mapID), GOLD[1], GOLD[2], GOLD[3])
        QG.SafeAddLine(GameTooltip, HELP, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    nav.crumbBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- the map fills the stock inset exactly (inset sized to the 1002 x 668 map aspect)
    box = CreateFrame("Frame", nil, mapInset)
    box:HookScript("OnHide", function()
        pendingArtRetry = nil
        clearUnavailableReturn()
    end)
    -- Sit inside the 16px displayed gold lip and corner gems.
    box:SetPoint("TOPLEFT", 24, -24); box:SetPoint("BOTTOMRIGHT", -24, 24)
    if mapInset.GetWidth and mapInset:GetWidth() > 48 then box:SetSize(mapInset:GetWidth() - 48, mapInset:GetHeight() - 48) end
    if box.SetClipsChildren then box:SetClipsChildren(true) end
    local bg = QG.SafeCreateTexture(box, nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(0, 0, 0, 1)
    art = CreateFrame("Button", nil, box)
    art:SetPoint("CENTER")
    art:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    art:SetScript("OnClick", function(_, button)
        if button == "RightButton" then local i = info(mapID); if i and i.parentMapID and i.parentMapID > 0 then M:SetMap(i.parentMapID) end; return end
        if M.dragMoved then M.dragMoved = false; return end
        local child = childAt(cursorXY())
        if child then M:SetMap(child.mapID) end
    end)
    -- 2.0.0: wheel zoom + drag pan (only while the M window hosts the map)
    -- The clip box covers the full viewport, even where map art is letterboxed.
    local function wheelZoom(_, delta)
        if not M.zoomEnabled or not art:IsShown() then return end
        local nx, ny = cursorXY()
        M:ZoomBy(delta, math.max(0, math.min(1, nx)), math.max(0, math.min(1, ny)))
    end
    box:SetScript("OnMouseWheel", wheelZoom)
    art:SetScript("OnMouseWheel", wheelZoom)
    art:SetScript("OnMouseDown", function(_, button)
        if button ~= "LeftButton" then return end
        M.dragMoved = false
        if not M.zoomEnabled or (M.zoom or 1) <= 1 then return end
        local x, y = GetCursorPosition()
        M.dragging = { x = x or 0, y = y or 0, px = M.panX or 0, py = M.panY or 0 }
    end)
    art:SetScript("OnMouseUp", function() M.dragging = nil end)
    art:HookScript("OnHide", function() M.dragging = nil end)
    pinLayer = CreateFrame("Frame", nil, art); pinLayer:SetAllPoints(); pinLayer:SetFrameLevel(art:GetFrameLevel() + 5)
    if QG.PassMouse then QG.PassMouse(pinLayer) end
    -- Foreign pins (RareScanner etc.) sit above ours if they ever parent here. We never
    -- parent anyone else's pins ourselves, and clustering never looks at this frame.
    foreignHost = CreateFrame("Frame", "QuestingGateMapForeign", art)
    foreignHost:SetAllPoints()
    foreignHost:SetFrameLevel(art:GetFrameLevel() + 16)
    if QG.PassMouse then QG.PassMouse(foreignHost) end
    -- Let pin children receive OnEnter / OnClick on the modern engine.
    if QG.PropagateMouseToChildren then QG.PropagateMouseToChildren(art) end
    if QG.ReceiveMouse then QG.ReceiveMouse(art) end
    -- Draw above the quest icon frames. Texture sublevels only sort
    -- regions on the same frame and could leave the player underneath.
    arrowLayer = CreateFrame("Frame", nil, pinLayer)
    arrowLayer:SetAllPoints(art)
    arrowLayer:EnableMouse(false)
    if QG.PassMouse then QG.PassMouse(arrowLayer) end
    arrow = QG.SafeCreateTexture(arrowLayer, nil, "OVERLAY")
    arrow:SetTexture(QG.MEDIA .. "player_arrow_visible")
    arrow:SetSize(28, 28)
    arrow:Hide()
    local rim = CreateFrame("Frame", nil, box)
    rim:SetAllPoints(); rim:SetFrameLevel(art:GetFrameLevel() + 20)
    if QG.PassMouse then QG.PassMouse(rim); QG.PassMouse(box) end
    statusText = QG.CreateFontString(rim, "OVERLAY", "QGLogQuest")
    statusText:SetPoint("CENTER")
    statusText:SetTextColor(ICE[1], ICE[2], ICE[3])
    statusText:Hide()
    unavailableButton = QG:LitaButton(rim, "", 256, 60, function()
        if not unavailableButton:IsVisible() or not unavailableReturn then return end
        local action = unavailableReturn
        clearUnavailableReturn()
        action()
    end, "black", nil, "QGFontTitle")
    unavailableButton:SetPoint("TOP", statusText, "BOTTOM", 0, -16)
    unavailableButton:Hide()
    art:Hide()

    local tick, lastName = 0, false
    art:SetScript("OnLeave", function()
        -- Moving onto a pin child fires the parent's OnLeave. Do not
        -- hide the pin's tooltip, and do not reset lastName so the
        -- OnUpdate below will not immediately hide it either.
        if QG.MouseFocusIsOurPin and QG.MouseFocusIsOurPin() then return end
        if M.onCursor then pcall(M.onCursor) end
        GameTooltip:Hide(); lastName = false
    end)
    art:SetScript("OnUpdate", QG.GuardOnUpdate("QuestLogMap.lua:692", function(self, el)
        -- Hidden frames normally do not receive OnUpdate; this is a
        -- belt-and-braces skip if the L window is closed.
        if self.IsVisible and not self:IsVisible() then return end
        local win = M:HostWindow()
        if win and win.IsShown and not win:IsShown() then return end
        if M.dragging then
            local x, y = GetCursorPosition()
            local sc = (self.GetEffectiveScale and self:GetEffectiveScale()) or 1
            if x and sc and sc > 0 then
                local dx, dy = (x - M.dragging.x) / sc, (y - M.dragging.y) / sc
                if math.abs(dx) + math.abs(dy) > 3 then M.dragMoved = true end
                M.panX, M.panY = M.dragging.px + dx, M.dragging.py + dy
                M:ApplyPan()
            end
        end
        tick = tick + el
        if tick < 0.15 then return end
        tick = 0
        updateArrow()
        -- Fade the map canvas while moving (default on). Coords sit outside
        -- the inset, so they stay readable.
        -- 2.0.0-beta.33.1: the map art is always at full brightness.
        -- With "Fade the Quest Log while moving" on, the whole window
        -- turns see-through (the world shows through); never a dim layer.
        if box then
            if box.GetAlpha and box:GetAlpha() ~= 1 then box:SetAlpha(1) end
            local moving = false
            if QG:Get("fadeMapMoving") and GetUnitSpeed then
                local ok, s = QG.SV(pcall(GetUnitSpeed, "player"))
                if ok and s ~= nil and not (QG.IsSecret and QG.IsSecret(s)) and type(s) == "number" and s > 0 then moving = true end
            end
            local w = QG.QuestLogFrame or _G.QuestingGateQuestLog
            if M.host == "map" then w = nil end   -- the M window has its own opacity setting
            if w and w.SetAlpha then
                local want = moving and 0.45 or 1
                if not w.GetAlpha or math.abs((w:GetAlpha() or 1) - want) > 0.01 then w:SetAlpha(want) end
            end
        end
        if self:IsMouseOver() then
            -- Never steal a pin tooltip. Zone-name tips only apply to
            -- empty map (click-to-zoom-in on a child zone).
            if QG.MouseFocusIsOurPin and QG.MouseFocusIsOurPin() then
                lastName = false
                return
            end
            local cnx, cny = cursorXY()
            local c = childAt(cnx, cny)
            local name = c and c.name or ""
            if M.onCursor then pcall(M.onCursor, cnx, cny, name) end
            if name ~= lastName then
                lastName = name
                GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
                if name ~= "" then
                    QG.SafeTooltipSetText(GameTooltip, name, GOLD[1], GOLD[2], GOLD[3]); QG.SafeAddLine(GameTooltip, "Click to zoom in.", 1, 1, 1)
                    GameTooltip:Show()
                else
                    -- 1.6.2: the "Eastern Kingdoms > Stormwind / Click a zone"
                    -- hint is on the zone-name crumb, not mid-map over pins.
                    GameTooltip:Hide()
                end
            end
        end
    end))
end

QG:On("SETTING_CHANGED", function(key)
    if not box then return end
    if key == "revealUnexplored" or key == "zoneLevels" or key == "*" then
        if mapID then M:SetMap(mapID, true) end
    end
end)
