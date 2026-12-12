local _, QG = ...
local G = {}
QG.Gathering = G

-- Object IDs are references into the installed QuestieDB. No coordinates
-- are bundled or inferred. Source: Questie/QuestieDB/data/Forever/foreverObjectDB.lua.
local IDS = {
    herbs = {1617, 1618, 1619, 1620, 1621, 1622, 1623, 1624, 1628, 2041, 2042, 2043, 2044, 2045, 2046,
        2866, 3724, 3725, 3726, 3727, 3729, 3730, 142140, 142141, 142142, 142143, 142144, 142145,
        176583, 176584, 176586, 176587, 176588, 176589, 176636, 176637, 176638, 176639, 176640, 176641,
        176642, 180164, 180165, 180166, 180167, 180168, 183046},
    ore = {324, 1731, 1732, 1733, 1734, 1735, 2040, 2047, 2054, 2055, 3763, 3764, 73939, 73940, 73941,
        103711, 103713, 105569, 123309, 123310, 123848, 150079, 150080, 150081, 150082, 165658, 175404,
        176643, 176645, 177388, 181108, 181109, 181248, 181249},
}
local LIMIT, W, H = 12, 530, 530
local GOLD = QG.COLORS.goldText
local frame, circuit, selected
local mode, useViewedMap = "herbs", false

local function coord(v)
    return type(v) == "number" and v >= 0 and v <= 1
end

local function validMap(v)
    return type(v) == "number" and v > 0 and v % 1 == 0
end

local function playerMap()
    if C_Map and C_Map.GetBestMapForUnit then
        return QG.Plain(C_Map.GetBestMapForUnit("player"))
    end
end

local function playerXY(mapID)
    if not C_Map or not C_Map.GetPlayerMapPosition then return nil end
    local p = QG.Plain(C_Map.GetPlayerMapPosition(mapID, "player"))
    if p and p.GetXY then
        local x, y = p:GetXY()
        return QG.Plain(x), QG.Plain(y)
    end
end

-- Approximate circuit: start near the player, take the nearest unvisited
-- point, and loop back after the last listed stop. No terrain simulation.
function G.Build(kind, mapID, sx, sy)
    if not validMap(mapID) or not IDS[kind] then return nil, "map" end
    local data = QG.Data
    local points = data and data.GatheringSpawns and data.GatheringSpawns(IDS[kind], mapID)
    if not points then return nil, "source" end

    local candidates, grid = {}, {}
    for _, p in ipairs(points) do
        if p.mapID == mapID and coord(p.x) and coord(p.y) then
            -- Merge coordinates equal to 0.1% of the map, including variant
            -- object IDs sharing a potential spawn.
            local key = math.floor(p.x * 1000 + 0.5) * 1001 + math.floor(p.y * 1000 + 0.5)
            if not grid[key] then
                grid[key] = true
                candidates[#candidates + 1] = p
            end
        end
    end
    local count = #candidates
    if count < 2 then return nil, "few", count end

    table.sort(candidates, function(a, b)
        if a.x ~= b.x then return a.x < b.x end
        return a.y < b.y
    end)
    if not (coord(sx) and coord(sy)) then sx, sy = 0.5, 0.5 end
    local hbd = QG.GetHBD and QG.GetHBD()
    local width, height
    if hbd and hbd.GetZoneSize then width, height = hbd:GetZoneSize(mapID) end
    local ratio = (width and height and width > 0 and height > 0) and (width / height) or 1
    local stops = {}
    for i = 1, math.min(count, LIMIT) do
        local nextStop, distance
        for j, p in ipairs(candidates) do
            local d = ((sx - p.x) * ratio)^2 + (sy - p.y)^2
            if not distance or d < distance then nextStop, distance = j, d end
        end
        local p = table.remove(candidates, nextStop)
        stops[i] = p
        sx, sy = p.x, p.y
    end
    return { mapID = mapID, stops = stops, count = count }
end

local function viewMapID()
    if not (QG.MapCanvasShown and QG.MapCanvasShown() and QG.LogMap and QG.LogMap.GetMapID) then return end
    return QG.Plain(QG.LogMap:GetMapID())
end

local function paintSelection()
    local count = circuit and #circuit.stops or 0
    for i, row in ipairs(frame.rows) do
        local p = circuit and circuit.stops[i]
        row:SetShown(p ~= nil)
        if p then
            row:SetText(string.format("%s %d. %s   (%0.1f, %0.1f)", i == selected and "▶" or " ", i, p.name, p.x * 100, p.y * 100))
        end
    end
    frame.previous:SetEnabled(count > 1)
    frame.next:SetEnabled(count > 1)
    frame.mark:SetEnabled(count > 0 and QG.Way ~= nil and type(QG.Way.Set) == "function")
end

local function refresh()
    local mapID
    if useViewedMap then mapID = viewMapID() else mapID = playerMap() end
    local x, y
    if validMap(mapID) then x, y = playerXY(mapID) end
    local why, count
    circuit, why, count = G.Build(mode, mapID, x, y)
    selected = 1

    local mapInfo = validMap(mapID) and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
    local zone = mapInfo and QG.Plain(mapInfo.name)
    QG.SafeSetText(frame.zone, type(zone) == "string" and zone or (mapID and "Selected map" or "No map selected"))
    frame.herbs:SetActive(mode == "herbs")
    frame.ore:SetActive(mode == "ore")
    frame.current:SetActive(not useViewedMap)
    frame.viewed:SetActive(useViewedMap)
    if circuit then
        QG.SafeSetText(frame.status, string.format("%d stops from %d QuestieDB locations · potential spawns.",
            #circuit.stops, circuit.count))
    elseif why == "source" then
        QG.SafeSetText(frame.status, "Enable QuestieDB as a data source to plan a circuit.")
    elseif why == "few" then
        QG.SafeSetText(frame.status, count == 1 and "Only one location is recorded here. A circuit needs two."
            or "No locations are recorded for this resource on this map.")
    else
        QG.SafeSetText(frame.status, useViewedMap and "Open an Atlas zone map, then select Open map."
            or "The game has no map for your current location.")
    end
    paintSelection()
end

local function changeStop(step)
    if not circuit then return end
    selected = (selected - 1 + step) % #circuit.stops + 1
    paintSelection()
end

local function create()
    local f = CreateFrame("Frame", "QuestingGateGathering", UIParent)
    f:SetSize(W, H)
    f:SetFrameStrata("DIALOG")
    f:SetPoint("CENTER")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:Hide()
    local decoration = QG:Decorate(f, {scale = 0.34, title = "Gathering circuits", crest = false, titleFont = "QGLogPlaque"})
    decoration.plaque:SetWidth(242)
    decoration.title:SetWidth(212)
    local close = QG:LitaClose(f, 22, function() f:Hide() end)
    close:SetPoint("TOPRIGHT", -10, -10)
    local intro = QG:LitaInset(f)
    intro:SetPoint("TOPLEFT", 16, -48)
    intro:SetPoint("TOPRIGHT", -16, -48)
    intro:SetHeight(78)
    local compass = QG.SafeCreateTexture(intro, nil, "ARTWORK")
    compass:SetTexture(QG.MEDIA .. "atlas_compass")
    compass:SetSize(41, 41)
    compass:SetPoint("LEFT", 16, 0)
    f.zone = QG:Label(intro, "", "QGLogTitle", unpack(GOLD))
    f.zone:SetPoint("TOPLEFT", 68, -17)
    f.zone:SetWidth(W - 121)
    f.zone:SetWordWrap(false)
    f.status = QG:Label(intro, "", "QGLogObjective")
    f.status:SetPoint("TOPLEFT", f.zone, "BOTTOMLEFT", 0, -4)
    f.status:SetWidth(W - 121)
    f.status:SetWordWrap(true)

    f.herbs = QG:LitaTab(f, "Herbs", 80, 24, function() mode = "herbs"; refresh() end)
    f.herbs:SetPoint("TOPLEFT", 22, -139)
    f.ore = QG:LitaTab(f, "Ore", 80, 24, function() mode = "ore"; refresh() end)
    f.ore:SetPoint("LEFT", f.herbs, "RIGHT", 7, 0)
    f.current = QG:LitaTab(f, "My zone", 101, 24, function() useViewedMap = false; refresh() end)
    f.current:SetPoint("TOPRIGHT", -135, -139)
    f.viewed = QG:LitaTab(f, "Open map", 106, 24, function() useViewedMap = true; refresh() end)
    f.viewed:SetPoint("TOPRIGHT", -22, -139)

    f.rows = {}
    local inset = QG:LitaInset(f)
    inset:SetPoint("TOPLEFT", 16, -174)
    inset:SetPoint("BOTTOMRIGHT", -16, 61)
    for i = 1, LIMIT do
        local index = i
        local row = QG:LitaButton(inset, "", W - 58, 22, function()
            if circuit and circuit.stops[index] then
                selected = index
                paintSelection()
            end
        end)
        row:SetPoint("TOP", 0, -9 - (i - 1) * 23)
        f.rows[i] = row
    end

    f.previous = QG:LitaButton(f, "Previous", 102, 26, function() changeStop(-1) end)
    f.previous:SetPoint("BOTTOMLEFT", 29, 22)
    f.next = QG:LitaButton(f, "Next", 83, 26, function() changeStop(1) end)
    f.next:SetPoint("LEFT", f.previous, "RIGHT", 8, 0)
    f.mark = QG:LitaButton(f, "Set waypoint", 145, 26, function()
        local p = circuit and circuit.stops[selected]
        if p and QG.Way and QG.Way.Set then QG.Way.Set(p.mapID, p.x, p.y, p.name) end
    end, "purple")
    f.mark:SetPoint("BOTTOMRIGHT", -29, 22)
    if UISpecialFrames then tinsert(UISpecialFrames, f:GetName()) end
    return f
end

function G.Toggle()
    if not frame then frame = create() end
    if frame:IsShown() then frame:Hide(); return end
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    frame:SetScale(math.max(0.1, math.min(1, (w - 24) / W, (h - 24) / H)))
    refresh()
    frame:Show()
end

QG:On("DATA_SOURCE", function()
    if frame and frame:IsShown() then refresh() end
end)
QG:RegisterEvent("ZONE_CHANGED_NEW_AREA", function()
    if frame and frame:IsShown() and not useViewedMap then refresh() end
end)
