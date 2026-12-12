-- Questing Gate - Our own waypoint and arrival arrow.
-- Click a map pin (right-click or Shift-click) or type /qg way to set a
-- point. An on-screen arrow shows facing and distance, and clears when
-- you arrive. Works without TomTom. When TomTom is installed we hand
-- the point off to it (and hide our arrow so you are not looking at two).
-- Uses our player_arrow art, never Questie's.
local _, QG = ...

QG.Way = QG.Way or {}
local W = QG.Way

local GOLD = (QG.COLORS and QG.COLORS.gold) or { 0.90, 0.75, 0.32 }
local ARRIVE = 20 -- yards
local current -- { mapID, x, y, title, handedOff }
local frame, arrow, titleFS, distFS
local lastDist
local ticker, wayOnUpdate

local function normXY(x, y)
    x, y = tonumber(x), tonumber(y)
    if not x or not y or x ~= x or y ~= y then return nil end
    if x > 1 or y > 1 then x, y = x / 100, y / 100 end
    if x < 0 or y < 0 or x > 1 or y > 1 then return nil end
    return x, y
end

local function hbd()
    return QG.GetHBD and QG.GetHBD()
end

function W.WorldPos(mapID, x, y)
    if not mapID or not x or not y then return nil end
    local H = hbd()
    if H and H.GetWorldCoordinatesFromZone then
        local wx, wy, inst = H:GetWorldCoordinatesFromZone(x, y, mapID)
        if wx and wy then return wx, wy, inst end
    end
    if C_Map and C_Map.GetWorldPosFromMapPos then
        local ok, continent, pos = pcall(C_Map and C_Map.GetWorldPosFromMapPos, mapID, { x = x, y = y, GetXY = function(s) return s.x, s.y end })
        if ok and pos then
            local px, py = pos.x, pos.y
            if pos.GetXY then px, py = pos:GetXY() end
            return px, py, continent
        end
    end
    return nil
end

function W.PlayerWorld()
    local H = hbd()
    if H and H.GetPlayerWorldPosition then
        local x, y, inst = H:GetPlayerWorldPosition()
        if x then return x, y, inst end
    end
    if C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition then
        local map = QG.SV(C_Map.GetBestMapForUnit("player"))
        local pos = map and QG.SV(C_Map.GetPlayerMapPosition(map, "player"))
        if pos then
            local x, y
            if pos.GetXY then x, y = pos:GetXY() else x, y = pos.x, pos.y end
            if x then return W.WorldPos(map, x, y) end
        end
    end
    return nil
end

function W.Distance()
    local destination = W.Get()
    if not destination then return nil end
    local px, py, pi = W.PlayerWorld()
    local dx, dy, di = W.WorldPos(destination.mapID, destination.x, destination.y)
    if not px or not dx then return nil end
    if pi and di and pi ~= di then return nil, "other continent" end
    local H = hbd()
    if H and H.GetWorldDistance and pi then
        local d = H:GetWorldDistance(pi, px, py, dx, dy)
        if d then return d end
    end
    -- Fallback: raw world-unit distance (HBD yards if those coords are yards).
    local ddx, ddy = (dx - px), (dy - py)
    return math.sqrt(ddx * ddx + ddy * ddy)
end

function W.Bearing()
    -- Radians, 0 = north, clockwise, compatible with GetPlayerFacing
    -- after subtracting facing for the arrow texture (which points up).
    local destination = W.Get()
    if not destination then return nil end
    local px, py, pi = W.PlayerWorld()
    local dx, dy, di = W.WorldPos(destination.mapID, destination.x, destination.y)
    if not px or not dx then return nil end
    if pi and di and pi ~= di then return nil end
    local H = hbd()
    if H and H.GetWorldVector and pi then
        local angle, dist = H:GetWorldVector(pi, px, py, dx, dy)
        if angle then return angle, dist end
    end
    local atan2 = math.atan2
    -- HBD's GetWorldVector uses atan2(-deltaX, deltaY) then normalises.
    local angle = atan2(-(dx - px), (dy - py))
    local PI2 = math.pi * 2
    if angle > 0 then angle = PI2 - angle else angle = -angle end
    return angle
end

local function ensure()
    if frame then return frame end
    frame = CreateFrame("Frame", "QuestingGateWayArrow", UIParent)
    frame:SetSize(96, 110)
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 140)
    frame:SetFrameStrata("MEDIUM")
    frame:EnableMouse(true)
    frame:SetMovable(true)
    if frame.RegisterForDrag then
        frame:RegisterForDrag("LeftButton")
        frame:SetScript("OnDragStart", function(self)
            if not (InCombatLockdown and InCombatLockdown()) then self:StartMoving() end
        end)
        frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    end
    arrow = QG.SafeCreateTexture(frame, nil, "ARTWORK")
    if QG.MEDIA then
        arrow:SetTexture(QG.MEDIA .. "player_arrow")
    end
    arrow:SetSize(56, 56)
    arrow:SetPoint("TOP", 0, 0)
    titleFS = (QG.CreateFontString and QG.CreateFontString(frame, "OVERLAY", "GameFontNormal"))
        or frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    if titleFS and titleFS.SetFontObject then pcall(titleFS.SetFontObject, titleFS, "GameFontNormal") end
    titleFS:SetPoint("TOP", arrow, "BOTTOM", 0, -2)
    titleFS:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    distFS = (QG.CreateFontString and QG.CreateFontString(frame, "OVERLAY", "GameFontNormalSmall"))
        or frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    if distFS and distFS.SetFontObject then pcall(distFS.SetFontObject, distFS, "GameFontNormalSmall") end
    distFS:SetPoint("TOP", titleFS, "BOTTOM", 0, -1)
    distFS:SetTextColor(1, 1, 1)
    -- Right-click the arrow to clear.
    frame:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" then W.Clear("cancelled") end
    end)
    frame:Hide()
    return frame
end

local function fmtDist(d)
    if not d then return "— " end
    d = math.floor(d + 0.5)
    if d >= 1000 then
        return string.format("%.1f km", d / 1000)
    end
    return d .. " yd"
end

function W.Get()
    local T = QG.TomTom
    if current and current.tomtomUID and T and T.Owns then
        local owned, valid = T.Owns(current.tomtomUID)
        if not owned then return nil end
        return current, valid
    end
    return current
end

local function discardCurrent()
    current, lastDist = nil, nil
    if frame then frame:Hide() end
    if ticker and ticker.SetScript then ticker:SetScript("OnUpdate", nil) end
end

-- Direct sends still let TomTom handle navigation and arrival. Store
-- their destination here so status and cancel address the same point.
function W.AdoptTomTom(questID, mapID, x, y, title, uid)
    discardCurrent()
    current = { mapID = mapID, x = x, y = y, title = title, handedOff = true,
        tomtomUID = uid, directTomTom = true, pinQuests = questID and { [questID] = true } or nil }
end

function W.ArrivalYards()
    return ARRIVE
end

function W.Clear(reason)
    local had = current
    if reason == "arrived" and (not W.Get() or had.directTomTom) then return nil, false end
    local clearedTomTom, reasonBlocked = false, nil
    local clearTomTom = QG.TomTom and QG.TomTom.Clear
    if clearTomTom then
        if reason == "cancelled" then
            -- Explicit cancellation also covers points sent from the tracker.
            clearedTomTom, reasonBlocked = clearTomTom()
        elseif had and had.tomtomUID then
            clearedTomTom, reasonBlocked = clearTomTom(had.tomtomUID)
        end
    end
    if reasonBlocked then
        if reason == "cancelled" and QG.Print then QG:Print(reasonBlocked) end
        return had, false, reasonBlocked
    end
    discardCurrent()
    if (had or clearedTomTom) and QG.Print then
        if reason == "arrived" then
            QG:Print("you have arrived" .. (had.title and (": " .. had.title) or ".") )
        elseif reason == "cancelled" then
            QG:Print("waypoint cleared.")
        end
    end
    return had, clearedTomTom
end

function W.Set(mapID, x, y, title, opts)
    opts = opts or {}
    x, y = normXY(x, y)
    mapID = tonumber(mapID)
    if not mapID or not x then return nil, "need a map and coordinates" end
    if QG:Get("waypointArrow") == false and not opts.force then
        -- Setting is off: still allow an explicit /qg way to set, but
        -- tell the player. We honour the setting for the arrow display.
    end
    local previous = current
    local canHandoff = not opts.noHandoff and QG.TomTom and QG.TomTom.Available and QG.TomTom.Available()
    -- Refreshes of an unchanged automatic destination keep the same owner
    -- object and marker. Manual sends still acknowledge the player's action.
    -- A failed/missing handoff must remain retryable.
    if opts.silent and previous and not previous.pinQuests and previous.mapID == mapID and previous.x == x and previous.y == y
        and previous.title == (title or "Waypoint") and previous.noHandoff == (opts.noHandoff and true or false) then
        local stillOwned = previous.handedOff and canHandoff and QG.TomTom.Owns and QG.TomTom.Owns(previous.tomtomUID)
        if stillOwned or (not previous.handedOff and not canHandoff) then
            return previous, previous.handedOff
        end
    end
    -- Keep the existing destination if TomTom rejects its removal.
    -- Drawing a local fallback in that case would leave two arrows.
    local handed, uid, reason
    if canHandoff then
        handed, uid, reason = QG.TomTom.Send(nil, mapID, x, y, title or "Waypoint",
            {silent = opts.silent, managedByWay = true})
    elseif previous and previous.tomtomUID and QG.TomTom and QG.TomTom.Clear then
        local cleared
        cleared, reason = QG.TomTom.Clear(previous.tomtomUID)
    end
    if reason then return nil, reason end
    handed = handed and true or false
    current = { mapID = mapID, x = x, y = y, title = title or "Waypoint",
        handedOff = handed, tomtomUID = uid, noHandoff = opts.noHandoff and true or false }
    lastDist = nil
    if ticker and wayOnUpdate then ticker:SetScript("OnUpdate", QG.GuardOnUpdate("Waypoints.lua:186", wayOnUpdate)) end
    local showOurs = QG:Get("waypointArrow") ~= false and not handed
    if showOurs then
        ensure():Show()
        if QG.SafeSetText then
            QG.SafeSetText(titleFS, current.title)
            QG.SafeSetText(distFS, "")
        end
        W.Tick()
    elseif frame then
        frame:Hide()
    end
    if current and QG.Print and not opts.silent and not handed then
        QG:Print("waypoint set" .. (current.title and (": " .. current.title) or "") .. ". Right-click the arrow or /qg way clear to drop it.")
    end
    return current, handed
end

function W.SetFromEntry(e)
    if not e then return nil end
    local mapID = e.mapID
    local x, y = e.x, e.y
    local title = e.name or (e.questId and QG.QuestTitle and QG.QuestTitle(e.questId)) or "Waypoint"
    -- Clustered pins: use the displayed coordinate.
    if (not x or not y) and e.members and e.members[1] then
        x = x or e.members[1].x
        y = y or e.members[1].y
        mapID = mapID or e.members[1].mapID
    end
    if not mapID and QG.LogMap and QG.LogMap.GetMapID then
        mapID = QG.LogMap:GetMapID()
    end
    if not mapID and C_Map and C_Map.GetBestMapForUnit then
        mapID = QG.SV(C_Map.GetBestMapForUnit("player"))
    end
    local waypoint, handed = W.Set(mapID, x, y, title)
    if not waypoint and type(handed) == "string" and QG.Print then QG:Print(handed) end
    if waypoint and e.questId then
        local quests = { [e.questId] = true }
        for _, member in ipairs(e.members or {}) do
            if member.questId then quests[member.questId] = true end
        end
        waypoint.pinQuests = quests
    end
    return waypoint, handed
end

QG:RegisterEvent("QUEST_REMOVED", function(id)
    local quests = current and current.pinQuests
    if quests and quests[id] then
        quests[id] = nil
        if not next(quests) then W.Clear() end
    end
end)

function W.Tick()
    if not W.Get() then discardCurrent(); return end
    if current.directTomTom then return end
    if current.handedOff then
        -- TomTom owns the arrow. We still watch arrival so we can clear.
        local d = W.Distance()
        if d and d <= ARRIVE then W.Clear("arrived") end
        return
    end
    if QG:Get("waypointArrow") == false then
        if frame then frame:Hide() end
        return
    end
    ensure():Show()
    local d, reason = W.Distance()
    local angle = d and W.Bearing()
    if angle then
        local facing = GetPlayerFacing and QG.SV(GetPlayerFacing()) or 0
        if arrow.SetRotation then pcall(arrow.SetRotation, arrow, angle - facing) end
        arrow:Show()
    else
        arrow:Hide()
    end
    if QG.SafeSetText then
        QG.SafeSetText(titleFS, current.title or "Waypoint")
        local status = reason == "other continent" and "another continent" or "Position unavailable"
        QG.SafeSetText(distFS, d and fmtDist(d) or status)
    end
    if d and d <= ARRIVE then
        -- Require that we actually approached (not a set-on-top-of-yourself).
        if lastDist and lastDist > ARRIVE then
            W.Clear("arrived")
            return
        end
        if not lastDist then
            -- Set while already standing there: clear immediately.
            W.Clear("arrived")
            return
        end
    end
    lastDist = d
end

-- Cursor on our quest-log map, or the game's world map, for /qg way.
function W.CursorOnOpenMap()
    if QG.LogMap and QG.LogMap.GetArt and QG.LogMap.GetMapID then
        local art, _, mapID = QG.LogMap:GetArt()
        mapID = mapID or (QG.LogMap.GetMapID and QG.LogMap:GetMapID())
        if art and art.IsShown and art:IsShown() and art.GetLeft and GetCursorPosition then
            local s = art.GetEffectiveScale and art:GetEffectiveScale() or 1
            if s and s ~= 0 then
                local cx, cy = GetCursorPosition()
                local left, top = art:GetLeft(), art:GetTop()
                local w, h = art:GetWidth(), art:GetHeight()
                if left and top and w and w > 0 and h and h > 0 then
                    local x, y = (cx / s - left) / w, (top - cy / s) / h
                    if x >= 0 and x <= 1 and y >= 0 and y <= 1 then
                        return mapID, x, y
                    end
                end
            end
        end
    end
    local wm = _G.WorldMapFrame
    if wm and wm.IsShown and wm:IsShown() then
        local mapID = wm.GetMapID and wm:GetMapID()
        if not mapID and C_Map and C_Map.GetBestMapForUnit then
            mapID = QG.SV(C_Map.GetBestMapForUnit("player"))
        end
        local canvas = (wm.GetCanvas and wm:GetCanvas()) or wm.ScrollContainer or wm
        if canvas and canvas.GetLeft and GetCursorPosition then
            local s = canvas.GetEffectiveScale and canvas:GetEffectiveScale() or 1
            if s and s ~= 0 then
                local cx, cy = GetCursorPosition()
                local left, top = canvas:GetLeft(), canvas:GetTop()
                local w, h = canvas:GetWidth(), canvas:GetHeight()
                if left and top and w and w > 0 and h and h > 0 then
                    local x, y = (cx / s - left) / w, (top - cy / s) / h
                    if x >= 0 and x <= 1 and y >= 0 and y <= 1 then
                        return mapID, x, y
                    end
                end
            end
        end
    end
    return nil
end

function W.Slash(input)
    local rest = (input or ""):gsub("^%s*[Ww]ay%s*", ""):gsub("^%s+", ""):gsub("%s+$", "")
    local low = rest:lower()
    if low == "clear" or low == "off" or low == "cancel" then
        local had, clearedTomTom, reason = W.Clear("cancelled")
        if not had and not clearedTomTom and not reason and QG.Print then QG:Print("no waypoint is set.") end
        return
    end
    if low == "status" then
        local destination, valid = W.Get()
        if not destination then
            if QG.Print then QG:Print("no waypoint is set. /qg way, or right-click a map pin.") end
            return
        end
        local d = W.Distance()
        if QG.Print then
            local prefix = destination.directTomTom and valid == nil and "Last destination sent to TomTom: " or ""
            QG:Print(prefix .. (destination.title or "Waypoint") .. " — " .. (d and fmtDist(d) or "unknown distance") .. ".")
        end
        return
    end
    -- /qg way 44.2 65.1 [mapID]
    local a, b, c = rest:match("^([%d%.]+)%s+([%d%.]+)%s*(%d*)$")
    if a and b then
        local mapID = tonumber(c)
        if not mapID and C_Map and C_Map.GetBestMapForUnit then
            mapID = QG.SV(C_Map.GetBestMapForUnit("player"))
        end
        if not mapID and QG.LogMap and QG.LogMap.GetMapID then
            mapID = QG.LogMap:GetMapID()
        end
        local x, y = tonumber(a), tonumber(b)
        local ok, err = W.Set(mapID, x, y, "Waypoint")
        if not ok and QG.Print then QG:Print(err or "could not set that waypoint.") end
        return
    end
    -- /qg way  — cursor on an open map, else usage.
    if rest == "" or low == "here" or low == "cursor" then
        local mapID, x, y = W.CursorOnOpenMap()
        if mapID and x then
            W.Set(mapID, x, y, "Waypoint")
            return
        end
        if QG.Print then
            QG:Print("usage: open a map and type /qg way, or /qg way 44.2 65.1, or right-click a pin. /qg way clear to drop it.")
        end
        return
    end
    if QG.Print then
        QG:Print("usage: /qg way  [or 44.2 65.1]  [clear]  [status]")
    end
end

local acc = 0
ticker = CreateFrame("Frame")
function wayOnUpdate(_, el)
    if not current then
        ticker:SetScript("OnUpdate", nil)
        return
    end
    acc = acc + (el or 0)
    if acc < 0.20 then return end
    acc = 0
    pcall(W.Tick)
end
-- No OnUpdate until a waypoint is set (W.Set attaches wayOnUpdate).

QG:On("SETTING_CHANGED", function(key)
    if key == "waypointArrow" or key == "*" then
        if QG:Get("waypointArrow") == false and frame then frame:Hide() end
        if current and QG:Get("waypointArrow") ~= false and not current.handedOff then
            ensure():Show()
        end
    end
end)
