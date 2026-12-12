-- Questing Gate - Map mark controls, legend and party marks (2.0.0-beta.37).
-- The "Map marks" panel (the existing button on our maps) gets one switch
-- per kind of mark (quest givers, turn-ins, objectives, RareScanner,
-- route numbers, party, dungeon entrances) and a legend that shows each
-- mark the way it looks on the map, with a plain line saying what it means.
-- Party marks: small frameless marks where your party members are, on the
-- Quest Log map only (the game's own map already shows them). Updated at
-- most once a second, and only while that map is on screen.
-- Copyright (c) 2026 Lost in the Astral LLC. All rights reserved. See LICENSE.txt.
local _, QG = ...

local MM = {}
QG.MapMarks = MM

local function plain(v)
    if v == nil or (QG.IsSecret and QG.IsSecret(v)) then return nil end
    return v
end

------------------------------------------------------------------------
-- Switches (shown at the top of the Map marks panel)
------------------------------------------------------------------------
MM.TOGGLES = {
    { key = "mapAvailableIcons",  label = "Quest givers" },
    { key = "mapTurnInIcons",     label = "Turn-ins" },
    { key = "mapObjectiveSpawns", label = "Objectives" },
    { key = "rareScannerLogMap",  label = "RareScanner" },
    { key = "routeNumbers",       label = "Route numbers",
        get = function() return QG.Route and QG.Route.Enabled() and QG.Route.view or false end,
        set = function(v) if QG.Route and QG.Route.SetView then QG.Route.SetView(v) end end },
    { key = "mapPartyMarks",      label = "Party" },
    { key = "mapDungeonMarks",    label = "Dungeon entrances" },
    { key = "mapShowTrivial",     label = "Low-level quests" },
}

------------------------------------------------------------------------
-- Legend: what each mark looks like and means
------------------------------------------------------------------------
-- draw(tex, fs) paints the mark into a frameless 20px texture (fs is a
-- font string on top, used by the route number).
MM.LEGEND = {
    { text = "Quest to pick up", draw = function(t) return QG.NativeArt and QG.NativeArt.Set(t, "available", "available") end },
    { text = "Low-level quest", draw = function(t) return QG.NativeArt and QG.NativeArt.Set(t, "available", "available_trivial") end },
    { text = "Turn in here", draw = function(t) return QG.NativeArt and QG.NativeArt.Set(t, "turnin", "complete") end },
    { text = "Objective: defeat", draw = function(t) return QG.NativeArt and QG.NativeArt.Set(t, "spawn", nil, "slay") end },
    { text = "Objective: collect", draw = function(t) return QG.NativeArt and QG.NativeArt.Set(t, "spawn", nil, "loot") end },
    { text = "Objective: use or click", draw = function(t) return QG.NativeArt and QG.NativeArt.Set(t, "spawn", nil, "interact") end },
    { text = "Objective: talk to", draw = function(t) return QG.NativeArt and QG.NativeArt.Set(t, "spawn", nil, "talk") end },
    { text = "Route stop, in order", draw = function(t, fs)
        t:SetTexture(QG.MEDIA .. "glow_round"); t:SetTexCoord(0, 1, 0, 1); t:SetVertexColor(0, 0, 0, 0.9)
        if fs then QG.SafeSetText(fs, "1"); fs:Show() end
        return "route"
    end },
    { text = "Party member", draw = function(t)
        t:SetTexture(QG.MEDIA .. "party_mark"); t:SetTexCoord(0, 1, 0, 1); return "party"
    end },
    { text = "Dungeon entrance", draw = function(t)
        t:SetTexture(QG.MEDIA .. "dungeon_mark"); t:SetTexCoord(0, 1, 0, 1); return "dungeon"
    end },
    { text = "RareScanner rare or treasure", draw = function(t)
        -- RareScanner's own icon by path when it has drawn one (never copied).
        local C = QG.Compat
        local path = C and C.lastRareIcon
        if type(path) ~= "string" or path == "" then path = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull" end
        t:SetTexture(path); t:SetTexCoord(0, 1, 0, 1); return "rare"
    end },
}

local ICON, ROW = 20, 26
-- Builds the legend into `parent`, top-left at (x, -y); returns its height.
function MM.BuildLegend(parent, x, y, width)
    local GT = (QG.COLORS and QG.COLORS.goldText) or { 1, 0.82, 0 }
    local h = QG.CreateFontString(parent, "OVERLAY", "QGSetHeader")
    h:SetPoint("TOPLEFT", x, -y)
    QG.SafeSetText(h, "What the marks mean")
    h:SetTextColor(GT[1], GT[2], GT[3])
    local rows = {}
    local yy = y + 24
    for i, e in ipairs(MM.LEGEND) do
        local t = QG.SafeCreateTexture(parent, nil, "ARTWORK", nil, 2)
        t:SetSize(ICON, ICON)
        t:SetPoint("TOPLEFT", x, -yy)
        local num = QG.CreateFontString(parent, "OVERLAY", "QGFontPin")
        num:SetPoint("CENTER", t, "CENTER", 0, 0)
        num:SetTextColor(GT[1], GT[2], GT[3])
        num:Hide()
        local fs = QG.CreateFontString(parent, "OVERLAY", "QGSetHelp")
        fs:SetPoint("LEFT", t, "RIGHT", 8, 0)
        fs:SetWidth(width - ICON - 8)
        fs:SetJustifyH("LEFT")
        if fs.SetWordWrap then fs:SetWordWrap(false) end
        QG.SafeSetText(fs, e.text)
        fs:SetTextColor(1, 1, 1)
        local src = e.draw(t, num)
        if not src and t.Hide then t:Hide() end
        rows[i] = { tex = t, fs = fs, num = num, entry = e }
        yy = yy + ROW
    end
    MM.legendRows = rows
    return yy - y
end

function MM.RefreshLegend()
    for _, r in ipairs(MM.legendRows or {}) do
        if r.tex.Show then r.tex:Show() end
        local src = r.entry.draw(r.tex, r.num)
        if not src and r.tex.Hide then r.tex:Hide() end
    end
end

------------------------------------------------------------------------
-- Party marks on the Quest Log map
------------------------------------------------------------------------
local pins, ticker = {}, nil
MM.partyPinCount = 0
MM.partySyncs = 0

local function partyPin(layer)
    local f = CreateFrame("Frame", nil, layer)
    f:SetSize(18, 18)
    local t = QG.SafeCreateTexture(f, nil, "ARTWORK", nil, 2)
    t:SetAllPoints(); t:SetTexture(QG.MEDIA .. "party_mark")
    f.tex = t
    f:EnableMouse(true)
    f:SetScript("OnEnter", function(self)
        if not (GameTooltip and self.who) then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        local c = (QG.Party and QG.Party.COLOR) or { 0.67, 0.75, 1.00 }
        QG.SafeTooltipSetText(GameTooltip, self.who, c[1], c[2], c[3])
        QG.SafeAddLine(GameTooltip, "Party member", 1, 1, 1)
        GameTooltip:Show()
    end)
    f:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    return f
end

local function unitPos(mapID, unit)
    if not (C_Map and C_Map.GetPlayerMapPosition) then return nil end
    local ok, pos = QG.SV(pcall(C_Map.GetPlayerMapPosition, mapID, unit))
    if not ok or not pos then return nil end
    local x, y
    if type(pos) == "table" and pos.GetXY then
        local ok2, a, b = pcall(pos.GetXY, pos); if ok2 then x, y = a, b end
    elseif type(pos) == "table" then
        x, y = pos.x, pos.y
    end
    x, y = tonumber(plain(x)), tonumber(plain(y))
    if not x or not y or (x == 0 and y == 0) then return nil end
    return x, y
end

function MM.SyncParty()
    local M = QG.LogMap
    local art, layer, mapID
    if M and M.GetArt then art, layer, mapID = M:GetArt() end
    local n = 0
    if QG:Get("mapPartyMarks") and art and layer and mapID and art.GetWidth
        and art.IsVisible and art:IsVisible() and (not IsInRaid or not IsInRaid()) then
        MM.partySyncs = MM.partySyncs + 1
        local w, h = art:GetWidth() or 0, art:GetHeight() or 0
        for i = 1, 4 do
            local unit = "party" .. i
            if UnitExists and QG.SV(UnitExists(unit)) then
                local x, y = unitPos(mapID, unit)
                if x and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
                    n = n + 1
                    local p = pins[n] or partyPin(layer); pins[n] = p
                    if p.GetParent and p:GetParent() ~= layer then p:SetParent(layer) end
                    p:SetFrameLevel((layer:GetFrameLevel() or 1) + 22)
                    p:ClearAllPoints(); p:SetPoint("CENTER", layer, "TOPLEFT", x * w, -y * h)
                    local nm = UnitName and plain(QG.SV(UnitName(unit)))
                    p.who = (type(nm) == "string" and nm ~= "") and nm or "Party member"
                    p:Show()
                end
            end
        end
    end
    for k = n + 1, #pins do pins[k]:Hide(); pins[k].who = nil end
    MM.partyPinCount = n
    return n
end

-- A small frame on the map layer: its OnUpdate only runs while the map
-- is on screen, so nothing happens while the Quest Log is closed.
local function ensureTicker(layer)
    if ticker or not layer then return end
    ticker = CreateFrame("Frame", nil, layer)
    ticker:SetSize(1, 1); ticker:SetPoint("TOPLEFT")
    local acc = 0
    ticker:SetScript("OnUpdate", QG.GuardOnUpdate("MapMarks.lua:190", function(_, el)
        acc = acc + (el or 0)
        if acc < 1 then return end
        acc = 0
        local grouped = (GetNumGroupMembers and QG.SV(GetNumGroupMembers()) or 0) > 0
        if (QG:Get("mapPartyMarks") and grouped) or MM.partyPinCount > 0 then MM.SyncParty() end
    end))
end
MM._ensureTicker = ensureTicker

local hooked = false
function MM.HookLogMap()
    local M = QG.LogMap
    if hooked or not (M and M.RefreshPins and hooksecurefunc) then return hooked end
    hooked = true
    hooksecurefunc(M, "RefreshPins", function()
        local _, layer = M:GetArt()
        ensureTicker(layer)
        MM.SyncParty()
    end)
    return true
end
function MM._reset() MM.partySyncs = 0 end

QG:On("LOGIN", function() MM.HookLogMap() end)
QG:RegisterEvent("GROUP_ROSTER_UPDATE", function() MM.SyncParty() end)
QG:On("SETTING_CHANGED", function(key)
    if key == "mapPartyMarks" or key == "*" then MM.SyncParty() end
end)
