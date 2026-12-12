-- Questing Gate - Flight-path times (learned from your own flights, with
-- estimates when a route is still unknown) and a countdown while you fly.
-- Boat and zeppelin times: a dock panel when you are nearby, learned from
-- your own trips, with a typical-interval estimate when we have samples.
-- Our own dock list and logic — not Questie data or art.
local _, QG = ...

QG.FlightTimes = QG.FlightTimes or {}
local F = QG.FlightTimes

local GOLD = (QG.COLORS and QG.COLORS.gold) or { 0.90, 0.75, 0.32 }

local function dbFlight()
    QuestingGateDB = QuestingGateDB or {}
    QuestingGateDB.flightTimes = QuestingGateDB.flightTimes or {}
    return QuestingGateDB.flightTimes
end

local function dbBoat()
    QuestingGateDB = QuestingGateDB or {}
    if type(QuestingGateDB.boatTimes) ~= "table" then
        QuestingGateDB.boatTimes = {}
    end
    return QuestingGateDB.boatTimes
end

local function routeKey(a, b)
    return tostring(a or "?") .. "::" .. tostring(b or "?")
end

function F.Format(sec)
    sec = tonumber(sec)
    if not sec or sec < 0 then return nil end
    sec = math.floor(sec + 0.5)
    if sec < 60 then return sec .. " sec" end
    local m, s = math.floor(sec / 60), sec % 60
    if s == 0 then return m .. " min" end
    return string.format("%d:%02d", m, s)
end

function F.Record(from, to, dur, hops, dist)
    dur = tonumber(dur)
    if not from or not to or not dur then return nil end
    if dur < 3 or dur > 1800 then return nil end
    local t = dbFlight()
    local k = routeKey(from, to)
    local e = t[k] or { samples = {}, n = 0 }
    e.samples = e.samples or {}
    e.samples[#e.samples + 1] = dur
    while #e.samples > 8 do table.remove(e.samples, 1) end
    local s = 0
    for _, v in ipairs(e.samples) do s = s + v end
    e.avg = s / #e.samples
    e.n = #e.samples
    if hops then e.hops = hops end
    if dist then e.dist = dist end
    e.last = (time and time()) or 0
    t[k] = e
    return e
end

function F.Learned(from, to)
    if not from or not to then return nil end
    local e = dbFlight()[routeKey(from, to)]
    if e and e.avg then return e.avg, "learned", e end
    return nil
end

local function avgSpeed()
    local t, n = 0, 0
    for _, e in pairs(dbFlight()) do
        if type(e) == "table" and e.dist and e.avg and e.dist > 0 and e.avg > 0 then
            t = t + (e.dist / e.avg)
            n = n + 1
        end
    end
    if n > 0 then return t / n end
    return nil
end

local function avgHop()
    local t, n = 0, 0
    for _, e in pairs(dbFlight()) do
        if type(e) == "table" and e.hops and e.hops > 0 and e.avg then
            t = t + (e.avg / e.hops)
            n = n + 1
        end
    end
    if n > 0 then return t / n end
    return 25 -- a typical classic hop when we have no samples yet
end

function F.Estimate(from, to, hops, dist)
    local v = F.Learned(from, to)
    if v then return v, "learned" end
    v = F.Learned(to, from)
    if v then return v, "estimate" end
    hops, dist = tonumber(hops), tonumber(dist)
    local spd = avgSpeed()
    if spd and dist and dist > 0 then
        return dist / spd, "estimate"
    end
    if hops and hops > 0 then
        return avgHop() * hops, "estimate"
    end
    if dist and dist > 0 then
        -- map-space (0-1) fallback: a long zone-crossing is a few minutes
        return math.max(15, dist * 400), "estimate"
    end
    return nil, nil
end

------------------------------------------------------------------------
-- Taxi map labels and in-flight countdown
------------------------------------------------------------------------
local labels, labelUsed = {}, 0
local inFlight -- { from, to, start, hops, dist, estimate, source }
local wasOnTaxi, sawTaxi = false, false

local function hideLabels()
    for i = 1, #labels do
        if labels[i] then labels[i]:Hide() end
    end
    labelUsed = 0
end

-- Place a frame using UIParent and screen coordinates only. Never
-- SetParent or SetPoint relative to a Blizzard / protected frame
-- (TaxiButton can be protected; that errors in combat).
local function placeOnScreen(frame, region, ox, oy)
    if not frame or not region then return false end
    if frame.SetParent and UIParent then frame:SetParent(UIParent) end
    if frame.SetFrameStrata then frame:SetFrameStrata("DIALOG") end
    local l, b, w, h
    if region.GetRect then
        local ok, a, bb, c, d = pcall(region.GetRect, region)
        if ok then l, b, w, h = a, bb, c, d end
    end
    if not l and region.GetLeft then
        local ok, a = pcall(region.GetLeft, region)
        local ok2, bb = pcall(region.GetBottom, region)
        local ok3, c = pcall(region.GetWidth, region)
        local ok4, d = pcall(region.GetHeight, region)
        if ok and ok2 then l, b, w, h = a, bb, c or 0, d or 0 end
    end
    if not l then return false end
    ox, oy = ox or 0, oy or 0
    frame:ClearAllPoints()
    -- ox, oy are offsets from the region's centre (or from its bottom
    -- centre when oy is used as a "below" offset).
    frame:SetPoint("TOP", UIParent, "BOTTOMLEFT", l + (w or 0) / 2 + ox, b + oy)
    frame:Show()
    return true
end

local function nextLabel()
    labelUsed = labelUsed + 1
    local l = labels[labelUsed]
    if not l then
        l = CreateFrame("Frame", "QuestingGateTaxiTime" .. labelUsed, UIParent)
        l:SetSize(64, 16)
        l:EnableMouse(false)
        if l.SetFrameStrata then l:SetFrameStrata("DIALOG") end
        local fs = (QG.CreateFontString and QG.CreateFontString(l, "OVERLAY", "GameFontNormalSmall"))
            or l:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        if fs and fs.SetFontObject then pcall(fs.SetFontObject, fs, "GameFontNormalSmall") end
        if fs then
            fs:SetPoint("CENTER")
            fs:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
        end
        l.text = fs
        labels[labelUsed] = l
    end
    l:Show()
    return l
end

local function currentTaxi()
    local n = (NumTaxiNodes and NumTaxiNodes()) or 0
    for i = 1, n do
        local t = TaxiNodeGetType and TaxiNodeGetType(i)
        if t == "CURRENT" then
            return i, TaxiNodeName and TaxiNodeName(i)
        end
    end
    return nil, nil
end

local function taxiDist(i, j)
    if not TaxiNodePosition or not i or not j then return nil end
    local ok1, x1, y1 = pcall(TaxiNodePosition, i)
    local ok2, x2, y2 = pcall(TaxiNodePosition, j)
    if not ok1 or not ok2 or not x1 or not x2 then return nil end
    local dx, dy = (x1 - x2), (y1 - y2)
    return math.sqrt(dx * dx + dy * dy)
end

function F.DecorateTaxiMap()
    hideLabels()
    if not QG:Get("flightTimes") then return 0 end
    if not NumTaxiNodes then return 0 end
    local n = NumTaxiNodes() or 0
    local ci, cname = currentTaxi()
    local shown = 0
    for i = 1, n do
        local typ = TaxiNodeGetType and TaxiNodeGetType(i)
        if typ == "REACHABLE" or typ == "CURRENT" then
            local name = TaxiNodeName and TaxiNodeName(i)
            local hops = GetNumRoutes and GetNumRoutes(i) or nil
            local dist = ci and taxiDist(ci, i) or nil
            local sec, src = F.Estimate(cname, name, hops, dist)
            local btn = _G and (_G["TaxiButton" .. i] or _G["TaxiNode" .. i])
            if sec and btn and btn.IsShown and btn:IsShown() then
                local l = nextLabel()
                if not placeOnScreen(l, btn, 0, 0) then
                    l:Hide()
                else
                    local text = F.Format(sec) or ""
                    if src == "estimate" then text = "~" .. text end
                    if l.text and QG.SafeSetText then QG.SafeSetText(l.text, text)
                    elseif l.text then l.text:SetText(text) end
                    shown = shown + 1
                end
            end
        end
    end
    return shown
end

-- Same visible plaque rectangle used by Art.lua; the rest of the file is
-- transparent atlas padding, not additional space for the caption.
local function bannerBackground(frame)
    local bg = QG.SafeCreateTexture(frame, nil, "BACKGROUND")
    if QG.MEDIA then
        bg:SetTexture(QG.MEDIA .. "plaque")
        bg:SetTexCoord(0, 552 / 1024, 0, 88 / 128)
    else
        bg:SetColorTexture(0, 0, 0, 0.75)
    end
    bg:SetAllPoints()
end
local function layoutBanner(frame, title, sub, minimumWidth)
    local function naturalWidth(fs)
        fs:SetHeight(0)
        fs:SetWidth(0)
        if fs.SetWordWrap then fs:SetWordWrap(false) end
        local w = fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth()
            or (fs.GetStringWidth and fs:GetStringWidth()) or 0
        return tonumber(w) or 0
    end
    local screen = UIParent and UIParent.GetWidth and UIParent:GetWidth() or 800
    local limit = math.max(80, math.min(420, (tonumber(screen) or 800) - 32))
    local wanted = math.max(naturalWidth(title), naturalWidth(sub)) + 48
    local width = math.min(limit, math.max(minimumWidth, wanted))
    local textWidth = math.max(32, width - 48)
    local function fit(fs, fallback)
        fs:SetWidth(textWidth)
        if fs.SetWordWrap then fs:SetWordWrap(true) end
        if fs.SetNonSpaceWrap then fs:SetNonSpaceWrap(true) end
        if fs.SetJustifyH then fs:SetJustifyH("CENTER") end
        if fs.SetJustifyV then fs:SetJustifyV("TOP") end
        local height = fs.GetStringHeight and fs:GetStringHeight() or fallback
        height = math.max(fallback, tonumber(height) or fallback)
        fs:SetHeight(height)
        return height
    end
    local titleHeight, subHeight = fit(title, 14), fit(sub, 12)
    frame:SetSize(width, math.max(52, 10 + titleHeight + 3 + subHeight + 12))
    title:ClearAllPoints(); title:SetPoint("TOPLEFT", frame, "TOPLEFT", 24, -10)
    sub:ClearAllPoints(); sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -3)
end

-- In-flight countdown (ordinary frame; safe in combat).
local flyFrame, flyText, flySub

local function ensureFlyFrame()
    if flyFrame then return flyFrame end
    flyFrame = CreateFrame("Frame", "QuestingGateFlightCountdown", UIParent)
    flyFrame:SetSize(260, 52)
    flyFrame:SetClampedToScreen(true)
    flyFrame:SetPoint("TOP", UIParent, "TOP", 0, -80)
    flyFrame:SetFrameStrata("MEDIUM")
    flyFrame:EnableMouse(true)
    flyFrame:SetMovable(true)
    if flyFrame.RegisterForDrag then
        flyFrame:RegisterForDrag("LeftButton")
        flyFrame:SetScript("OnDragStart", function(self)
            if not (InCombatLockdown and InCombatLockdown()) then self:StartMoving() end
        end)
        flyFrame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    end
    bannerBackground(flyFrame)
    flyText = (QG.CreateFontString and QG.CreateFontString(flyFrame, "OVERLAY", "GameFontNormal"))
        or flyFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    if flyText and flyText.SetFontObject then pcall(flyText.SetFontObject, flyText, "GameFontNormal") end
    flyText:SetPoint("TOP", 0, -8)
    flyText:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    flySub = (QG.CreateFontString and QG.CreateFontString(flyFrame, "OVERLAY", "GameFontNormalSmall"))
        or flyFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    if flySub and flySub.SetFontObject then pcall(flySub.SetFontObject, flySub, "GameFontNormalSmall") end
    flySub:SetPoint("TOP", flyText, "BOTTOM", 0, -2)
    flySub:SetTextColor(1, 1, 1)
    flyFrame:Hide()
    return flyFrame
end

local function setFlyText(title, sub)
    ensureFlyFrame()
    if QG.SafeSetText then
        QG.SafeSetText(flyText, title or "")
        QG.SafeSetText(flySub, sub or "")
    else
        if flyText then flyText:SetText(title or "") end
        if flySub then flySub:SetText(sub or "") end
    end
    layoutBanner(flyFrame, flyText, flySub, 260)
end

function F.CurrentFlight()
    return inFlight
end

function F.OnTaxiTaken(index)
    if not QG:Get("flightTimes") then return nil end
    index = tonumber(index)
    if not index or not TaxiNodeName then return nil end
    local _, cname = currentTaxi()
    local name = TaxiNodeName(index)
    if not name then return nil end
    local hops = GetNumRoutes and GetNumRoutes(index) or nil
    local ci = currentTaxi()
    local dist = ci and taxiDist(ci, index) or nil
    local est, src = F.Estimate(cname, name, hops, dist)
    inFlight = {
        from = cname, to = name, start = (GetTime and GetTime()) or 0,
        hops = hops, dist = dist, estimate = est, source = src,
    }
    wasOnTaxi = true
    sawTaxi = false
    if F.EnsureTaxiTicker then F.EnsureTaxiTicker() end
    if est then
        ensureFlyFrame():Show()
        setFlyText("Flying to " .. name, (src == "learned" and "" or "~") .. (F.Format(est) or ""))
    else
        ensureFlyFrame():Show()
        setFlyText("Flying to " .. name, "timing this route")
    end
    return inFlight
end

function F.OnTaxiEnded()
    if not inFlight then
        wasOnTaxi = false
        if flyFrame then flyFrame:Hide() end
        return nil
    end
    local dur = ((GetTime and GetTime()) or 0) - (inFlight.start or 0)
    local rec = F.Record(inFlight.from, inFlight.to, dur, inFlight.hops, inFlight.dist)
    local dest = inFlight.to
    inFlight = nil
    wasOnTaxi, sawTaxi = false, false
    if flyFrame then flyFrame:Hide() end
    if rec and dest and QG.Print then
        QG:Print("flight to " .. dest .. " took " .. (F.Format(dur) or "?") .. ".")
    end
    return dur
end

function F.TickFlight(now)
    if not inFlight or not QG:Get("flightTimes") then
        if flyFrame and (not inFlight) then flyFrame:Hide() end
        return
    end
    now = now or (GetTime and GetTime()) or 0
    local elapsed = now - (inFlight.start or 0)
    local est = inFlight.estimate
    ensureFlyFrame():Show()
    local dest = inFlight.to or "your destination"
    if est and est > 0 then
        local left = est - elapsed
        if left > 1 then
            local prefix = (inFlight.source == "learned") and "" or "~"
            setFlyText("Flying to " .. dest, prefix .. (F.Format(left) or "") .. " remaining")
        else
            setFlyText("Flying to " .. dest, "landing soon")
        end
    else
        setFlyText("Flying to " .. dest, F.Format(elapsed) or "")
    end
end

------------------------------------------------------------------------
-- Boat / zeppelin docks. Our own positions (public knowledge, approximate)
-- with a generous radius. Times are learned from your trips; a typical
-- interval is estimated once we have a few departures.
------------------------------------------------------------------------
-- mapID, x, y are 0-1. radius is a fraction of the map.
F.DOCKS = {
    { id = "menethil_theramore", name = "Menethil Harbor", dest = "Theramore", destMap = 1445, mapID = 1437, x = 0.07, y = 0.63, kind = "boat", typical = 180 },
    { id = "theramore_menethil", name = "Theramore", dest = "Menethil Harbor", destMap = 1437, mapID = 1445, x = 0.71, y = 0.56, kind = "boat", typical = 180 },
    { id = "menethil_auberdine", name = "Menethil Harbor", dest = "Auberdine", destMap = 1439, mapID = 1437, x = 0.05, y = 0.60, kind = "boat", typical = 180 },
    { id = "auberdine_menethil", name = "Auberdine", dest = "Menethil Harbor", destMap = 1437, mapID = 1439, x = 0.32, y = 0.41, kind = "boat", typical = 180 },
    { id = "auberdine_ruttheran", name = "Auberdine", dest = "Rut'theran Village", destMap = 1438, mapID = 1439, x = 0.33, y = 0.40, kind = "boat", typical = 300 },
    { id = "ruttheran_auberdine", name = "Rut'theran Village", dest = "Auberdine", destMap = 1439, mapID = 1438, x = 0.55, y = 0.89, kind = "boat", typical = 300 },
    { id = "ratchet_booty", name = "Ratchet", dest = "Booty Bay", destMap = 1434, mapID = 1413, x = 0.635, y = 0.387, kind = "boat", typical = 300 },
    { id = "booty_ratchet", name = "Booty Bay", dest = "Ratchet", destMap = 1413, mapID = 1434, x = 0.257, y = 0.731, kind = "boat", typical = 300 },
    { id = "org_uc", name = "Orgrimmar", dest = "Undercity", destMap = 1420, mapID = 1454, x = 0.507, y = 0.131, kind = "zeppelin", typical = 300 },
    { id = "uc_org", name = "Undercity", dest = "Orgrimmar", destMap = 1454, mapID = 1420, x = 0.606, y = 0.587, kind = "zeppelin", typical = 300 },
    -- Zeppelin tower sits on the Tirisfal / Durotar edge for some clients.
    { id = "org_uc_durotar", name = "Durotar tower", dest = "Undercity", destMap = 1420, mapID = 1411, x = 0.50, y = 0.13, kind = "zeppelin", typical = 300 },
    { id = "org_grom", name = "Orgrimmar", dest = "Grom'gol", destMap = 1434, mapID = 1454, x = 0.521, y = 0.111, kind = "zeppelin", typical = 300 },
    { id = "grom_org", name = "Grom'gol", dest = "Orgrimmar", destMap = 1454, mapID = 1434, x = 0.315, y = 0.294, kind = "zeppelin", typical = 300 },
    { id = "uc_grom", name = "Undercity", dest = "Grom'gol", destMap = 1434, mapID = 1420, x = 0.619, y = 0.591, kind = "zeppelin", typical = 300 },
    { id = "grom_uc", name = "Grom'gol", dest = "Undercity", destMap = 1420, mapID = 1434, x = 0.317, y = 0.285, kind = "zeppelin", typical = 300 },
    { id = "org_tb", name = "Orgrimmar", dest = "Thunder Bluff", destMap = 1456, mapID = 1454, x = 0.451, y = 0.137, kind = "zeppelin", typical = 300 },
    { id = "tb_org", name = "Thunder Bluff", dest = "Orgrimmar", destMap = 1454, mapID = 1456, x = 0.154, y = 0.257, kind = "zeppelin", typical = 300 },
}

local SEA = {
    ["the great sea"] = true, ["the veiled sea"] = true, ["the frozen sea"] = true,
    ["the south seas"] = true, ["the raging chasm"] = true,
}

local nearDock, lastDock, leftDockAt, inTransit
local dockFrame, dockText, dockSub

local function ensureDockFrame()
    if dockFrame then return dockFrame end
    dockFrame = CreateFrame("Frame", "QuestingGateDockTimes", UIParent)
    dockFrame:SetSize(280, 52)
    dockFrame:SetClampedToScreen(true)
    dockFrame:SetPoint("TOP", UIParent, "TOP", 0, -80)
    dockFrame:SetFrameStrata("MEDIUM")
    dockFrame:EnableMouse(true)
    dockFrame:SetMovable(true)
    if dockFrame.RegisterForDrag then
        dockFrame:RegisterForDrag("LeftButton")
        dockFrame:SetScript("OnDragStart", function(self)
            if not (InCombatLockdown and InCombatLockdown()) then self:StartMoving() end
        end)
        dockFrame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    end
    bannerBackground(dockFrame)
    dockText = (QG.CreateFontString and QG.CreateFontString(dockFrame, "OVERLAY", "GameFontNormal"))
        or dockFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    if dockText and dockText.SetFontObject then pcall(dockText.SetFontObject, dockText, "GameFontNormal") end
    dockText:SetPoint("TOP", 0, -8)
    dockText:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    dockSub = (QG.CreateFontString and QG.CreateFontString(dockFrame, "OVERLAY", "GameFontNormalSmall"))
        or dockFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    if dockSub and dockSub.SetFontObject then pcall(dockSub.SetFontObject, dockSub, "GameFontNormalSmall") end
    dockSub:SetPoint("TOP", dockText, "BOTTOM", 0, -2)
    dockSub:SetTextColor(1, 1, 1)
    dockFrame:Hide()
    return dockFrame
end

local function playerMapPos()
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return nil end
    local map = QG.SV(C_Map.GetBestMapForUnit("player"))
    if not map then return nil end
    local pos = QG.SV(C_Map.GetPlayerMapPosition(map, "player"))
    if not pos then return nil end
    local x, y
    if pos.GetXY then x, y = pos:GetXY() else x, y = pos.x, pos.y end
    return map, x, y
end

function F.ClosestDock(mapID, x, y, radius)
    radius = radius or 0.09
    if not mapID or not x or not y then return nil end
    local best, bestD
    for _, d in ipairs(F.DOCKS) do
        if d.mapID == mapID then
            local dx, dy = (d.x or 0) - x, (d.y or 0) - y
            local dist = math.sqrt(dx * dx + dy * dy)
            if dist <= (d.radius or radius) and (not bestD or dist < bestD) then
                best, bestD = d, dist
            end
        end
    end
    return best, bestD
end

function F.BoatRecord(id, field, value)
    if not id then return end
    local t = dbBoat()
    local e = t[id] or { departures = {}, crossings = {} }
    t[id] = e
    if field == "depart" then
        e.departures = e.departures or {}
        e.departures[#e.departures + 1] = value
        while #e.departures > 12 do table.remove(e.departures, 1) end
        -- interval from consecutive departures (ignore short gaps)
        if #e.departures >= 2 then
            local gaps = {}
            for i = 2, #e.departures do
                local g = e.departures[i] - e.departures[i - 1]
                if g >= 60 and g <= 1200 then gaps[#gaps + 1] = g end
            end
            if #gaps > 0 then
                table.sort(gaps)
                e.interval = gaps[math.ceil(#gaps / 2)]
            end
        end
    elseif field == "cross" then
        e.crossings = e.crossings or {}
        if type(value) == "number" and value >= 20 and value <= 900 then
            e.crossings[#e.crossings + 1] = value
            while #e.crossings > 8 do table.remove(e.crossings, 1) end
            local s = 0
            for _, v in ipairs(e.crossings) do s = s + v end
            e.crossAvg = s / #e.crossings
        end
    end
    return e
end

function F.BoatInfo(dock)
    if not dock then return nil end
    local e = dbBoat()[dock.id] or {}
    local interval = e.interval or dock.typical
    local cross = e.crossAvg
    local last = e.departures and e.departures[#e.departures]
    local now = (GetServerTime and GetServerTime()) or (time and time()) or 0
    local nextIn
    if last and interval then
        local elapsed = now - last
        if elapsed >= 0 then
            local rem = interval - (elapsed % interval)
            nextIn = rem
        end
    end
    return { interval = interval, cross = cross, last = last, nextIn = nextIn, learned = e.interval ~= nil }
end

local function dockCaption(dock)
    local info = F.BoatInfo(dock)
    local kind = (dock.kind == "zeppelin") and "Zeppelin" or "Boat"
    local title = kind .. " to " .. (dock.dest or "destination")
    local parts = {}
    if info and info.nextIn and info.learned then
        parts[#parts + 1] = "next in " .. (F.Format(info.nextIn) or "?")
    elseif info and info.last then
        local ago = ((GetServerTime and GetServerTime()) or (time and time()) or 0) - info.last
        if ago >= 0 and ago < 1800 then
            parts[#parts + 1] = "last departure " .. (F.Format(ago) or "?") .. " ago"
        end
    else
        parts[#parts + 1] = "times are learned from your trips"
    end
    if info and info.cross then
        parts[#parts + 1] = "crossing " .. (F.Format(info.cross) or "?")
    elseif info and info.interval then
        parts[#parts + 1] = "typically every " .. (F.Format(info.interval) or "few min")
    end
    return title, table.concat(parts, " · ")
end

function F.UpdateDocks()
    if not QG:Get("boatTimes") then
        nearDock = nil
        if dockFrame then dockFrame:Hide() end
        return nil
    end
    -- Don't cover the flight countdown.
    if inFlight then
        if dockFrame then dockFrame:Hide() end
        return nil
    end
    local map, x, y = playerMapPos()
    local dock = F.ClosestDock(map, x, y)
    if dock then
        nearDock = dock
        leftDockAt = nil
        ensureDockFrame():Show()
        local title, sub = dockCaption(dock)
        if QG.SafeSetText then
            QG.SafeSetText(dockText, title)
            QG.SafeSetText(dockSub, sub)
        else
            if dockText then dockText:SetText(title) end
            if dockSub then dockSub:SetText(sub) end
        end
        layoutBanner(dockFrame, dockText, dockSub, 280)
        return dock
    else
        if nearDock then
            lastDock = nearDock
            leftDockAt = (GetTime and GetTime()) or 0
        end
        nearDock = nil
        if dockFrame then dockFrame:Hide() end
        return nil
    end
end

function F.OnZoneChanged()
    if not QG:Get("boatTimes") then return end
    local zone = ""
    if GetRealZoneText then
        local ok, z = QG.SV(pcall(GetRealZoneText))
        if ok then zone = (QG.Plain and QG.Plain(z)) or "" end
    end
    if zone == "" and GetZoneText then
        local ok, z = QG.SV(pcall(GetZoneText))
        if ok then zone = (QG.Plain and QG.Plain(z)) or "" end
    end
    if type(zone) ~= "string" then zone = "" end
    local zlow = (QG.SafeLower and QG.SafeLower(zone)) or ""
    local map = C_Map and C_Map.GetBestMapForUnit and QG.SV(C_Map.GetBestMapForUnit("player"))
    local nowT = (GetTime and GetTime()) or 0
    local recent = nearDock or (leftDockAt and (nowT - leftDockAt) < 90)
    local dock = nearDock or lastDock or (inTransit and inTransit.dock)
    if not recent and not inTransit then
        -- fall through to arrival check only
        dock = inTransit and inTransit.dock
    end
    if SEA[zlow] or (recent and dock and map and map ~= dock.mapID) then
        if dock and not inTransit then
            local now = (GetServerTime and GetServerTime()) or (time and time()) or 0
            F.BoatRecord(dock.id, "depart", now)
            inTransit = { dock = dock, start = nowT, startAbs = now }
            if QG.Print then
                QG:Print(((dock.kind == "zeppelin") and "zeppelin" or "boat") .. " to " .. (dock.dest or "destination") .. " — timing this crossing.")
            end
        end
        return
    end
    if inTransit then
        local d = inTransit.dock
        if d and map and (map == d.destMap) then
            local dur = nowT - (inTransit.start or nowT)
            F.BoatRecord(d.id, "cross", dur)
            if QG.Print then
                QG:Print("arrived at " .. (d.dest or "destination") .. " in " .. (F.Format(dur) or "?") .. ".")
            end
            inTransit = nil
        elseif map and d and map == d.mapID then
            -- back at the same dock; cancelled
            inTransit = nil
        end
    end
end

-- Exported for the load-check and for /qg status.
function F.IsOnTaxi()
    return (UnitOnTaxi and QG.SV(UnitOnTaxi("player"))) and true or false
end

------------------------------------------------------------------------
-- Events and hooks
------------------------------------------------------------------------
-- LOGIN and READY both fire every session. hooksecurefunc cannot be
-- undone, so a second call would record every flight twice (and reset
-- the start time mid-takeoff, which shortens the learned duration).
local taxiHooked = false
local function hookTaxi()
    if taxiHooked then return end
    if hooksecurefunc and TakeTaxiNode then
        taxiHooked = true
        hooksecurefunc("TakeTaxiNode", function(i)
            local ok, err = pcall(F.OnTaxiTaken, i)
            if not ok and QG.PrintRed then QG:PrintRed("flight times: " .. tostring(err)) end
        end)
    end
end
F.HookTaxi = hookTaxi
function F.TaxiIsHooked() return taxiHooked end

QG:RegisterEvent("TAXIMAP_OPENED", function()
    if QG.SafeAfter then
        QG.SafeAfter(0, function() F.DecorateTaxiMap() end)
        QG.SafeAfter(0.15, function() F.DecorateTaxiMap() end)
    else
        F.DecorateTaxiMap()
    end
end)

QG:RegisterEvent("TAXIMAP_CLOSED", function()
    hideLabels()
end)

local TAKEOFF_TIMEOUT = 10

local function taxiTick()
    local on = F.IsOnTaxi()
    if on then
        wasOnTaxi, sawTaxi = true, true
        F.TickFlight()
    elseif inFlight and sawTaxi then
        -- We were on a taxi and now we are not: the flight ended.
        F.OnTaxiEnded()
    elseif inFlight then
        local now = (GetTime and GetTime()) or 0
        if now - inFlight.start >= TAKEOFF_TIMEOUT then
            -- The request never became a flight. Discard it without learning a duration.
            inFlight = nil
            wasOnTaxi, sawTaxi = false, false
            if flyFrame then flyFrame:Hide() end
        else
            F.TickFlight(now)
        end
    else
        wasOnTaxi, sawTaxi = false, false
    end
end

-- 2.0.0-beta.31: the old OnUpdate ran every frame from login, calling
-- taxiTick at 0.2s and UpdateDocks at 1s even when the player was
-- standing still nowhere near a dock. Taxi work is now event-driven
-- (a 0.2s ticker that cancels itself after landing). Dock captions
-- refresh every 2s, and only when boatTimes is on.
local taxiTicker

local function ensureTaxiTicker()
    if taxiTicker then return end
    if not (C_Timer and C_Timer.NewTicker) then return end
    taxiTicker = C_Timer.NewTicker(0.2, QG.GuardTicker("FlightTimes.lua:670", function()
        pcall(taxiTick)
        if not inFlight and not wasOnTaxi then
            local on = F.IsOnTaxi and F.IsOnTaxi()
            if not on then
                if taxiTicker and taxiTicker.Cancel then pcall(taxiTicker.Cancel, taxiTicker) end
                taxiTicker = nil
            end
        end
    end))
end
F.EnsureTaxiTicker = ensureTaxiTicker

if C_Timer and C_Timer.NewTicker then
    C_Timer.NewTicker(2, QG.GuardTicker("FlightTimes.lua:684", function()
        if QG:Get("boatTimes") and not inFlight then
            pcall(F.UpdateDocks)
        end
    end))
else
    local acc, dockAcc = 0, 0
    local ticker = CreateFrame("Frame")
    ticker:SetScript("OnUpdate", QG.GuardOnUpdate("FlightTimes.lua:692", function(_, el)
        if inFlight or wasOnTaxi then
            acc = acc + (el or 0)
            if acc >= 0.2 then
                acc = 0
                pcall(taxiTick)
            end
        end
        if QG:Get("boatTimes") and not inFlight then
            dockAcc = dockAcc + (el or 0)
            if dockAcc >= 2 then
                dockAcc = 0
                pcall(F.UpdateDocks)
            end
        end
    end))
end

QG:RegisterEvent("PLAYER_CONTROL_LOST", function()
    -- Other game actions also take control away. Only taxi state proves takeoff.
    taxiTick()
    ensureTaxiTicker()
end)
QG:RegisterEvent("PLAYER_CONTROL_GAINED", function()
    taxiTick()
end)

QG:RegisterEvent("ZONE_CHANGED_NEW_AREA", function() F.OnZoneChanged() end)
QG:RegisterEvent("ZONE_CHANGED", function() F.OnZoneChanged() end)
QG:RegisterEvent("PLAYER_ENTERING_WORLD", function()
    if QG.SafeAfter then QG.SafeAfter(1, function() F.OnZoneChanged(); F.UpdateDocks() end)
    else F.OnZoneChanged(); F.UpdateDocks() end
end)

QG:On("LOGIN", hookTaxi)
QG:On("READY", hookTaxi)
QG:On("SETTING_CHANGED", function(key)
    if key == "flightTimes" or key == "*" then
        if not QG:Get("flightTimes") then
            hideLabels()
            if flyFrame then flyFrame:Hide() end
        end
    end
    if key == "boatTimes" or key == "*" then
        if not QG:Get("boatTimes") and dockFrame then dockFrame:Hide() end
        F.UpdateDocks()
    end
end)
