-- Questing Gate - our own full-size world map window (2.0.0).
-- M, the minimap's map button, OpenWorldMap and anything else that opens
-- the game's world map open THIS window instead, the same way L opens our
-- Quest Log while the Questing Gate World Map is enabled. The native
-- map is available through the option in Settings.
--
-- The window borrows the one map canvas the Quest Log already draws
-- (QG.LogMap: zone art tiles and explored overlays straight from
-- C_Map / C_MapExplorationInfo). Because it is the same canvas, every mark
-- we draw comes along with the same rules: "!" and "?" always, objective
-- areas and icons for the active quest only, party marks, dungeon
-- entrances, the route, and RareScanner icons (always on by default). The
-- L window and the M window take turns: opening one closes the other, and
-- the canvas moves back to the Quest Log when this window closes.
-- Copyright (c) 2026 Lost in the Astral LLC. All rights reserved. See LICENSE.txt.
local _, QG = ...

local MW = {}
QG.MapWindow = MW

local GOLD_TEXT = QG.COLORS.goldText or { 1.00, 0.82, 0.00 }
local ICE = QG.COLORS.trivial or { 0.82, 0.90, 1.00 }
local SILVER = QG.COLORS.silver or { 1, 1, 1 }
local HINT = "Scroll to zoom  ·  Drag to move  ·  Right-click to zoom out"

-- Geometry. beta.33.3: like the game's own M map, the window is sized
-- from the screen (nearly full height at Size 100%) and the map area keeps
-- the standard 1002 x 668 world-map aspect, so the art fills it exactly.
-- The chrome is slim: gold frame, gems and crest stay; one toolbar row
-- (buttons left, clickable crumb right); the hovered area's name sits
-- centred at the top of the map; a thin footer.
local ASPECT = 1002 / 668
local MARGIN = 14
local TOP_BAR = 82           -- crest and "World Map" plaque (smaller crest: slim top)
local TOOL_H = 28            -- Zoom Out / My Zone / Map marks + crumb
local AREA_H = 28
local PLAQUE_WIDTH = 276   -- the existing outer art is drawn at half scale
local TITLE_ROW = 43
local HELP_MARGIN = 86
local PAD = 6                -- slim trim between the gold inset and the art
local FOOTER = 28            -- coordinates, size, opacity
local SCREEN_H, SCREEN_W = 0.94, 0.98
local MAP_W, MAP_H = 1002, 668
local MAP_TOP = TOP_BAR + TOOL_H + 6
local W = MARGIN + MAP_W + 2 * PAD + MARGIN
local H = MAP_TOP + MAP_H + 2 * PAD + FOOTER + MARGIN

-- Fit the window to the screen (UIParent units, before the Size setting).
local function computeGeometry()
    local sw = (UIParent and UIParent.GetWidth and UIParent:GetWidth()) or 1920
    local sh = (UIParent and UIParent.GetHeight and UIParent:GetHeight()) or 1080
    sw, sh = tonumber(sw) or 1920, tonumber(sh) or 1080
    local chromeH = MAP_TOP + 2 * PAD + FOOTER + MARGIN
    local chromeW = 2 * MARGIN + 2 * PAD
    local mh = math.floor(sh * SCREEN_H - chromeH)
    local mw = math.floor(mh * ASPECT)
    if mw + chromeW > sw * SCREEN_W then
        mw = math.floor(sw * SCREEN_W - chromeW)
        mh = math.floor(mw / ASPECT)
    end
    MAP_W, MAP_H = math.max(600, mw), math.max(400, mh)
    W = MARGIN + MAP_W + 2 * PAD + MARGIN
    H = MAP_TOP + MAP_H + 2 * PAD + FOOTER + MARGIN
    MW.W, MW.H, MW.MAP_TOP, MW.MAP_W, MW.MAP_H, MW.PAD = W, H, MAP_TOP, MAP_W, MAP_H, PAD
end
computeGeometry()

local SIZES = { 0.6, 0.7, 0.8, 0.9, 1.0 }
local ALPHAS = { 1.0, 0.85, 0.7, 0.55 }

local win, mapInset, areaRow, crumbBtns, areaName, coordFS, sizeBtn, alphaBtn
local currentArea
local titleRow, navInset = TOP_BAR, MARGIN
local headerRule
MW.crumbSegments = {}

local function charDB()
    local c = rawget(_G, "QuestingGateCharDB")
    if type(c) ~= "table" then return {} end
    c.mapWindow = type(c.mapWindow) == "table" and c.mapWindow or {}
    return c.mapWindow
end

local function fmt(v) return string.format("%.1f", (v or 0) * 100) end

------------------------------------------------------------------------
-- Clickable crumb: World > Eastern Kingdoms > Redridge Mountains
------------------------------------------------------------------------
local function crumbButton(i)
    local b = crumbBtns[i]
    if b then return b end
    b = CreateFrame("Button", nil, areaRow)
    b:SetHeight(AREA_H)
    b.fs = QG.CreateFontString(b, "OVERLAY", "QGLogQuest")
    b.fs:SetPoint("LEFT")
    b.fs:SetPoint("RIGHT", -4, 0)
    b.fs:SetJustifyH("LEFT")
    if b.fs.SetWordWrap then b.fs:SetWordWrap(false) end
    b.sep = QG.CreateFontString(areaRow, "OVERLAY", "QGLogQuest")
    b.sep:SetTextColor(GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])
    QG.SafeSetText(b.sep, ">")
    local hl = QG.SafeCreateTexture(b, nil, "HIGHLIGHT"); hl:SetAllPoints()
    if QG.NativeHighlight then QG.NativeHighlight(hl, 0.45) end
    b:SetScript("OnClick", function(self)
        if self.isLast then
            if QG.LogMap and QG.LogMap.ZoneMenu then QG.LogMap.ZoneMenu() end
        elseif self.mapID and QG.LogMap then
            QG.LogMap:SetMap(self.mapID)
        end
    end)
    b:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        QG.SafeTooltipSetText(GameTooltip, self.name or "", 1, 1, 1)
        QG.SafeAddLine(GameTooltip, self.isLast and "Click to pick another zone." or "Click to go to this map.", ICE[1], ICE[2], ICE[3], true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    crumbBtns[i] = b
    return b
end

local function navWidth()
    local nav = QG.LogMap and QG.LogMap.nav
    local leftWidth = 0
    for _, button in ipairs({ nav and nav.up, nav and nav.here, nav and nav.services }) do
        if button:IsShown() then leftWidth = leftWidth + button:GetWidth() + 12 end
    end
    return leftWidth
end

local function useTitleRow()
    local half = (W - PLAQUE_WIDTH) / 2
    return half >= navWidth() + 52 and half >= HELP_MARGIN + 190
end

function MW.UpdateCrumb(id)
    if not areaRow or not QG.LogMap or not QG.LogMap.CrumbParts then return end
    local parts, ids = QG.LogMap.CrumbParts(id)
    currentArea = parts[#parts]
    MW.SetAreaName(nil)
    local available
    if titleRow == TITLE_ROW then
        available = (W - PLAQUE_WIDTH) / 2 - HELP_MARGIN - 14
    else
        available = MAP_W + PAD - navWidth() - 20
    end
    available = math.max(0, available)
    areaRow:SetWidth(math.max(1, available))

    local sepWidth = 22
    local totalText = 0
    local widths = {}
    MW.crumbSegments = {}
    for i, name in ipairs(parts) do
        local button = crumbButton(i)
        button.mapID, button.isLast, button.name = ids[i], (i == #parts), name
        QG.SafeSetText(button.fs, name)
        local color = button.isLast and GOLD_TEXT or SILVER
        button.fs:SetTextColor(color[1], color[2], color[3])
        local measure = button.fs.GetUnboundedStringWidth or button.fs.GetStringWidth
        local textWidth = measure(button.fs)
        widths[i] = math.max(4, (textWidth and textWidth > 0 and textWidth or #name * 8) + 4)
        totalText = totalText + widths[i]
        MW.crumbSegments[i] = name
    end
    for i = #parts + 1, #crumbBtns do crumbBtns[i]:Hide(); crumbBtns[i].sep:Hide() end

    local separators = sepWidth * math.max(0, #parts - 1)
    local textScale = math.max(0, math.min(1, (available - separators) / math.max(totalText, 1)))
    local width = totalText * textScale + separators
    local x = math.max(0, available - width)
    MW.crumbWidth, MW.crumbShift = width, x
    for i = 1, #parts do
        local button = crumbBtns[i]
        local buttonWidth = math.max(1, widths[i] * textScale)
        button:SetWidth(buttonWidth)
        button:ClearAllPoints()
        button:SetPoint("LEFT", areaRow, "LEFT", x, 0)
        button:SetShown(textScale > 0)
        x = x + buttonWidth
        button.sep:ClearAllPoints()
        button.sep:SetPoint("LEFT", areaRow, "LEFT", x + 6, 0)
        button.sep:SetShown(textScale > 0 and i < #parts)
        x = x + sepWidth
    end
end

------------------------------------------------------------------------
-- Hovered area name and coordinates
------------------------------------------------------------------------
MW.playerXY, MW.cursorXY = nil, nil
local function coordText()
    local p, c = MW.playerXY, MW.cursorXY
    local s = "Player: " .. (p and (fmt(p[1]) .. ", " .. fmt(p[2])) or "--")
    s = s .. "     Cursor: " .. (c and (fmt(c[1]) .. ", " .. fmt(c[2])) or "--")
    return s
end
local function refreshCoords() if coordFS then QG.SafeSetText(coordFS, coordText()) end end
MW.CoordText = coordText

local function onCoords(px, py)
    if QG.LogMap and QG.LogMap.host ~= "map" then return end
    if px and py then MW.playerXY = { px, py } else MW.playerXY = nil end
    refreshCoords()
end
local function onCursor(nx, ny, name)
    if QG.LogMap and QG.LogMap.host ~= "map" then return end
    if nx and ny and nx > 0 and ny > 0 and nx < 1 and ny < 1 then MW.cursorXY = { nx, ny } else MW.cursorXY = nil end
    refreshCoords()
    MW.SetAreaName(MW.cursorXY and name or nil)
end
function MW.SetAreaName(name)
    MW.areaName = (type(name) == "string" and name ~= "") and name or currentArea
    if areaName then QG.SafeSetText(areaName, MW.areaName or "") end
end

------------------------------------------------------------------------
-- Size and opacity
------------------------------------------------------------------------
local function nearest(list, v)
    local best, bi = list[1], 1
    for i, x in ipairs(list) do if math.abs(x - v) < math.abs(best - v) then best, bi = x, i end end
    return best, bi
end
function MW.ApplyLook()
    if not win then return end
    local sc = tonumber(QG:Get("mapWindowScale")) or 1
    local al = tonumber(QG:Get("mapWindowAlpha")) or 1
    win:SetScale(math.max(0.5, math.min(1.2, sc)))
    win:SetAlpha(math.max(0.4, math.min(1, al)))
    if sizeBtn then QG.SafeSetText(sizeBtn, "Size: " .. math.floor(sc * 100 + 0.5) .. "%") end
    if alphaBtn then QG.SafeSetText(alphaBtn, "Opacity: " .. math.floor(al * 100 + 0.5) .. "%") end
end
function MW.CycleSize()
    local _, i = nearest(SIZES, tonumber(QG:Get("mapWindowScale")) or 1)
    QG:Set("mapWindowScale", SIZES[(i % #SIZES) + 1])
end
function MW.CycleAlpha()
    local _, i = nearest(ALPHAS, tonumber(QG:Get("mapWindowAlpha")) or 1)
    QG:Set("mapWindowAlpha", ALPHAS[(i % #ALPHAS) + 1])
end

local function savePos()
    local l, t = win:GetLeft(), win:GetTop()
    if l and t then charDB().pos = { l, t } end
end
local function applyPos()
    win:ClearAllPoints()
    local p = charDB().pos
    if p then win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", p[1], p[2])
    else win:SetPoint("CENTER", UIParent, "CENTER", 0, 20) end
end

------------------------------------------------------------------------
-- Moving the canvas in and out
------------------------------------------------------------------------
local function takeCanvas(deferMap)
    local M = QG.LogMap
    if not (M and M.Rehost) then return false end
    M.onCoords, M.onCursor = onCoords, onCursor
    M.onMapChanged = function(id) if M.host == "map" then MW.UpdateCrumb(id) end end
    M.MAP_PAD = PAD
    local ok = M:Rehost("map", win, mapInset, navInset, -titleRow, MAP_W + 2 * PAD, win, deferMap)
    return ok
end
local function giveBack()
    local M = QG.LogMap
    if not (M and M.Rehost and M.logHost) then return end
    local h = M.logHost
    M:Rehost("log", h.parent, h.inset, h.x, h.y, h.w, nil)
    MW.playerXY, MW.cursorXY = nil, nil
end

local function refreshMarks()
    if QG.MapIcons and QG.MapIcons.RefreshLog then pcall(QG.MapIcons.RefreshLog, QG.MapIcons) end
    if QG.Compat and QG.Compat.RequestRareRefresh then pcall(QG.Compat.RequestRareRefresh, QG.Compat, true) end
end

local function fitFooter()
    local footerRoom = MAP_W + 2 * PAD - sizeBtn:GetWidth() - alphaBtn:GetWidth() - 52
    QG.SafeSetText(coordFS, "Player: 100.0, 100.0     Cursor: 100.0, 100.0")
    local coordsWidth = coordFS:GetStringWidth() or 0
    refreshCoords()
    local hintWidth = MW.hint:GetStringWidth() or 0
    MW.hint:SetShown(coordsWidth + hintWidth + 24 <= footerRoom)
end

-- beta.33.3: (re)size everything from the screen. Called on show and when
-- the screen or UI scale changes; re-fits the map art if we host it.
function MW.Layout()
    if not win then return end
    computeGeometry()
    win:SetSize(W, H)
    areaRow:ClearAllPoints()
    titleRow = useTitleRow() and TITLE_ROW or TOP_BAR
    local aligned = titleRow == TITLE_ROW
    navInset = aligned and (MARGIN + 24) or MARGIN
    areaRow:SetPoint("TOPRIGHT", win, "TOPRIGHT", -(aligned and HELP_MARGIN or (MARGIN + 6)), -titleRow)
    areaRow:SetHeight(AREA_H)
    headerRule:SetShown(aligned)
    fitFooter()
    mapInset:ClearAllPoints()
    mapInset:SetPoint("TOPLEFT", MARGIN, -MAP_TOP)
    mapInset:SetSize(MAP_W + 2 * PAD, MAP_H + 2 * PAD)
    if win:IsShown() and QG.LogMap and QG.LogMap.host == "map" then
        takeCanvas()
        local M = QG.LogMap
        if M.GetMapID and M:GetMapID() then MW.UpdateCrumb(M:GetMapID()) end
    end
end

------------------------------------------------------------------------
-- Build
------------------------------------------------------------------------
local function build()
    if win then return win end
    if not QG.BuildQuestLog or not QG.BuildQuestLog() then return end
    win = CreateFrame("Frame", "QuestingGateWorldMap", UIParent)
    win:SetSize(W, H)
    win:SetFrameStrata("HIGH")
    win:SetToplevel(true)
    win:SetClampedToScreen(true)
    win:SetMovable(true)
    win:EnableMouse(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving)
    win:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); savePos() end)
    win:Hide()
    -- Same LITA frame as the Quest Log: black, gold rails, corner gems, crest, plaque.
    QG:Decorate(win, { scale = 0.5, title = "World Map", crestSize = 72, titleFont = "QGLogPlaque", titleColor = GOLD_TEXT })
    win.close = QG:LitaClose(win, 28, function() win:Hide() end)
    win.close:SetPoint("CENTER", win, "TOPRIGHT", -37, -39)
    win.close:SetFrameLevel(win:GetFrameLevel() + 20)
    if QG.LitaHelp then
        win.help = QG:LitaHelp(win, 28)
        win.help:SetPoint("RIGHT", win.close, "LEFT", -6, 0)
        win.help:SetFrameLevel(win:GetFrameLevel() + 20)
        win.help.tip = function(tt)
            QG.SafeTooltipSetText(tt, "World Map", 1, 1, 1)
            QG.SafeAddLine(tt, "Scroll to zoom, drag to move around. Click a zone to go in, right-click to go out. Click a name in the top row to jump there. Map marks picks what is shown. Press M or Escape to close.", 1, 1, 1, true)
        end
    end

    -- The approved engraved iron sits behind the live toolbar and title.
    local header = QG.Tex(win, "BACKGROUND", 1, "approved_world_header")
    header:SetPoint("TOPLEFT", MARGIN, -18)
    header:SetPoint("BOTTOMRIGHT", win, "TOPRIGHT", -MARGIN, -MAP_TOP + 2)
    header:SetVertexColor(0.70, 0.70, 0.73)
    headerRule = QG:GoldDivider(win, 3)
    headerRule:SetPoint("TOPLEFT", MARGIN, -MAP_TOP + 4)
    headerRule:SetPoint("TOPRIGHT", -MARGIN, -MAP_TOP + 4)

    -- Toolbar row: the clickable crumb, right-aligned beside the buttons.
    areaRow = CreateFrame("Frame", nil, win)
    areaRow:SetPoint("TOPRIGHT", win, "TOPRIGHT", -(MARGIN + 6), -TOP_BAR)
    areaRow:SetHeight(AREA_H)
    areaRow:SetFrameLevel(win:GetFrameLevel() + 6)
    crumbBtns = {}

    -- The map: slim bevelled inset at the map's own aspect.
    mapInset = QG:LitaInset(win, 0.55)
    mapInset:SetPoint("TOPLEFT", MARGIN, -MAP_TOP)
    mapInset:SetSize(MAP_W + 2 * PAD, MAP_H + 2 * PAD)
    MW.mapInset = mapInset

    -- Hovered area name: centred at the top of the map, above the art.
    local nameHost = CreateFrame("Frame", nil, win)
    nameHost:SetPoint("TOPLEFT", mapInset, "TOPLEFT", PAD, -PAD)
    nameHost:SetPoint("TOPRIGHT", mapInset, "TOPRIGHT", -PAD, -PAD)
    nameHost:SetHeight(AREA_H + 8)
    if nameHost.EnableMouse then nameHost:EnableMouse(false) end
    nameHost:SetFrameLevel((mapInset:GetFrameLevel() or 1) + 80)
    areaName = QG.CreateFontString(nameHost, "OVERLAY", "QGSetHeader")
    areaName:SetPoint("TOPLEFT", nameHost, "TOPLEFT", 24, -6)
    areaName:SetPoint("TOPRIGHT", nameHost, "TOPRIGHT", -24, -6)
    areaName:SetJustifyH("CENTER")
    if areaName.SetWordWrap then areaName:SetWordWrap(false) end
    if areaName.SetShadowOffset then areaName:SetShadowOffset(1, -1) end
    if areaName.SetShadowColor then areaName:SetShadowColor(0, 0, 0, 1) end
    areaName:SetTextColor(GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])
    MW.areaRow, MW.areaFS, MW.nameHost = areaRow, areaName, nameHost

    -- Footer: coordinates (left), size and opacity (right).
    local footer = CreateFrame("Frame", nil, win)
    footer:SetFrameLevel(win:GetFrameLevel())
    footer:SetSize(1, FOOTER)
    footer:SetPoint("TOPLEFT", mapInset, "BOTTOMLEFT", 0, -2)
    footer:SetPoint("TOPRIGHT", mapInset, "BOTTOMRIGHT", 0, -2)
    local footerStone = QG.Tex(footer, "BACKGROUND", 0, "approved_world_footer")
    footerStone:SetAllPoints()
    local footerText = CreateFrame("Frame", nil, win)
    footerText:SetAllPoints(footer)
    footerText:SetFrameLevel(win:GetFrameLevel() + 1)
    if QG.PassMouse then QG.PassMouse(footerText) end
    coordFS = QG.CreateFontString(footerText, "OVERLAY", "QGLogQuest")
    coordFS:SetPoint("TOPLEFT", mapInset, "BOTTOMLEFT", 16, -8)
    coordFS:SetTextColor(SILVER[1], SILVER[2], SILVER[3])
    MW.coordFS = coordFS
    alphaBtn = QG:LitaButton(win, "Opacity: 100%", 130, 24, function() MW.CycleAlpha() end, "black", nil, "QGLogButton")
    alphaBtn:SetPoint("TOPRIGHT", mapInset, "BOTTOMRIGHT", -12, -4)
    alphaBtn.tip = function(tt) QG.SafeTooltipSetText(tt, "Opacity", 1, 1, 1); QG.SafeAddLine(tt, "Click to make the map window more see-through.", 1, 1, 1, true) end
    sizeBtn = QG:LitaButton(win, "Size: 100%", 110, 24, function() MW.CycleSize() end, "black", nil, "QGLogButton")
    sizeBtn:SetPoint("RIGHT", alphaBtn, "LEFT", -10, 0)
    sizeBtn.tip = function(tt) QG.SafeTooltipSetText(tt, "Size", 1, 1, 1); QG.SafeAddLine(tt, "Click for the next window size.", 1, 1, 1, true) end
    local hint = QG.CreateFontString(footerText, "OVERLAY", "QGLogHelp")
    hint:SetPoint("RIGHT", sizeBtn, "LEFT", -14, 0)
    hint:SetTextColor(ICE[1], ICE[2], ICE[3])
    QG.SafeSetText(hint, HINT)
    refreshCoords()
    QG:On("TEXT_SCALED", function()
        if not win:IsShown() then return end
        if useTitleRow() ~= (titleRow == TITLE_ROW) then MW.Layout(); return end
        fitFooter()
        local M = QG.LogMap
        if M and M.GetMapID then MW.UpdateCrumb(M:GetMapID()) end
    end)
    MW.sizeBtn, MW.alphaBtn, MW.hint = sizeBtn, alphaBtn, hint
    if QG.LogButtonWidth then
        sizeBtn:SetWidth(math.max(110, QG.LogButtonWidth(sizeBtn)))
        alphaBtn:SetWidth(math.max(130, QG.LogButtonWidth(alphaBtn)))
    end

    -- Escape closes it.
    if UISpecialFrames then tinsert(UISpecialFrames, "QuestingGateWorldMap") end

    win:SetScript("OnShow", function(self)
        -- The Quest Log and this window take turns with the one map.
        local log = rawget(_G, "QuestingGateQuestLog")
        if log and log.IsShown and log:IsShown() then log:Hide() end
        MW.ApplyLook()
        MW.Layout()
        -- beta.33.3: the window is now screen-sized; a spot saved for the
        -- smaller window could push it off screen, so centre it once.
        local cdb = charDB()
        if not cdb.v333 then cdb.v333 = true; cdb.pos = nil end
        if not (self.IsDragging and self:IsDragging()) then pcall(applyPos) end
        takeCanvas(true)
        local M = QG.LogMap
        local target = self.openTo
        self.openTo = nil
        if M then
            if target then pcall(M.SetMap, M, target) else pcall(M.Here, M) end
            if M.GetMapID and M:GetMapID() then MW.UpdateCrumb(M:GetMapID()) end
        end
        MW.SetAreaName(nil)
        refreshCoords()
        if QG.Perf and QG.Perf.EnsureIndexed then QG.Perf.EnsureIndexed() end
        refreshMarks()
        if PlaySound and SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPEN then pcall(PlaySound, SOUNDKIT.IG_MAINMENU_OPEN) end
        QG:Fire("MAP_WINDOW_SHOWN")
    end)
    win:SetScript("OnHide", function()
        if GameTooltip then GameTooltip:Hide() end
        giveBack()
        if QG.Compat and QG.Compat.RequestRareRefresh then pcall(QG.Compat.RequestRareRefresh, QG.Compat, true) end
        if PlaySound and SOUNDKIT and SOUNDKIT.IG_MAINMENU_CLOSE then pcall(PlaySound, SOUNDKIT.IG_MAINMENU_CLOSE) end
        QG:Fire("MAP_WINDOW_HIDDEN")
    end)

    -- When the Quest Log opens, this window steps aside (the log takes the map back).
    local log = rawget(_G, "QuestingGateQuestLog")
    if log and log.HookScript then
        log:HookScript("OnShow", function()
            if win and win:IsShown() then win:Hide() end
        end)
    end
    if QG.AreaHover and QG.AreaHover.AttachMapWindow then QG.AreaHover.AttachMapWindow(win) end
    MW.frame = win
    return win
end
MW.Build = build

function QG:OpenMapWindow(mapID)
    if not QG:Get("mapWindowEnabled") then return false end
    if not build() then return false end
    if win:IsShown() then
        if mapID and QG.LogMap then QG.LogMap:SetMap(mapID) end
        return
    end
    win.openTo = mapID
    win:Show()
end

function QG:ToggleMapWindow()
    if not QG:Get("mapWindowEnabled") then
        if ToggleWorldMap then ToggleWorldMap() end
        return
    end
    if win and win:IsShown() then win:Hide() else self:OpenMapWindow() end
end

function QG:CloseMapWindow()
    if win and win:IsShown() then win:Hide() end
end

QG:RegisterEvent("DISPLAY_SIZE_CHANGED", function() if win and win:IsShown() then MW.Layout() end end)
QG:RegisterEvent("UI_SCALE_CHANGED", function() if win and win:IsShown() then MW.Layout() end end)
QG:On("SETTING_CHANGED", function(key)
    if (key == "mapWindowEnabled" or key == "*") and not QG:Get("mapWindowEnabled") then
        QG:CloseMapWindow()
    end
    if key == "mapWindowScale" or key == "mapWindowAlpha" or key == "*" then MW.ApplyLook() end
end)

-- Optional key bind (Key Bindings > AddOns), same idea as the log bind.
BINDING_NAME_QUESTINGGATE_TOGGLEMAP = "Toggle Questing Gate world map"
function QuestingGate_ToggleMapBinding()
    if QG.ToggleMapWindow then QG:ToggleMapWindow() end
end
