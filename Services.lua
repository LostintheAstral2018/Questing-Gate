-- Questing Gate - Map marks: service NPCs and the map-button dropdown.
-- One LITA panel of per-category toggles, attached to the luxury quest-log
-- map, the game WorldMapFrame (L / Map & Quest Log), and the minimap.
-- Town NPC locations come from the active data provider (QuestieDB when
-- it is present, plus places the player has recorded). Icons are our
-- own qtown art. We never copy Questie code or textures.
--
-- The "My Journey" entry is intentionally absent (removed earlier).
-- "Advanced Search", "Quests by Zone" and "Quests by Faction" open our
-- Browse window. "Options" opens our settings. "Cancel" closes the menu.

local _, QG = ...
QG.Services = QG.Services or {}
local S = QG.Services

local GOLD = QG.COLORS.gold
local GOLD_TEXT = QG.COLORS.goldText or { 1.00, 0.82, 0.00 }

------------------------------------------------------------------------
-- Categories. Service rows match the requested dropdown; extras we
-- already shipped (stable, meeting stone, food, reagents, ammo) follow.
------------------------------------------------------------------------
local ROLES = {
    { key = "mapSvcRepair",        role = "repair",        label = "Repair" },
    { key = "mapSvcInn",           role = "inn",           label = "Innkeeper" },
    { key = "mapSvcMailbox",       role = "mailbox",       label = "Mailbox" },
    { key = "mapSvcClassTrainer",  role = "classtrainer",  label = "Class Trainer" },
    { key = "mapSvcWeaponMaster",  role = "weaponmaster",  label = "Weapon Master" },
    { key = "mapSvcAuctioneer",    role = "auctioneer",    label = "Auctioneer" },
    { key = "mapSvcBanker",        role = "banker",        label = "Banker" },
    { key = "mapSvcFlight",        role = "flight",        label = "Flight Master" },
    { key = "mapSvcBattlemaster",  role = "battlemaster",  label = "Battlemaster" },
    { key = "mapSvcBarber",        role = "barber",        label = "Barber" },
    { key = "mapSvcTransmog",      role = "transmog",      label = "Transmogrifier" },
    { key = "mapSvcSpirit",        role = "spirit",        label = "Spirit Healer" },
    { key = "mapSvcProfession",    role = "profession",    label = "Profession Trainers" },
    { key = "mapSvcVendor",        role = "vendor",        label = "Vendor" },
    { key = "mapSvcStable",        role = "stable",        label = "Stable Master" },
    { key = "mapSvcMeeting",       role = "meeting",       label = "Meeting Stone" },
    { key = "mapSvcFood",          role = "food",          label = "Food Vendor" },
    { key = "mapSvcReagent",       role = "reagent",       label = "Reagent Vendor" },
    { key = "mapSvcAmmo",          role = "ammo",          label = "Ammo Vendor" },
}

-- Quest-mark categories: same keys as the Map Marks settings page.
local QUEST_TOGGLES = {
    { key = "mapAvailableIcons",  label = "Available Quest" },
    { key = "mapShowTrivial",     label = "Trivial Quest" },
    { key = "mapObjectiveSpawns", label = "Objective" },
}

local ROLE_LABEL = {
    flight = "Flight master", inn = "Innkeeper", mailbox = "Mailbox",
    trainer = "Trainer", classtrainer = "Class trainer",
    profession = "Profession trainer", vendor = "Vendor",
    meeting = "Meeting stone", banker = "Banker", auctioneer = "Auctioneer",
    stable = "Stable master", spirit = "Spirit healer",
    battlemaster = "Battlemaster", repair = "Repair",
    food = "Food vendor", reagent = "Reagent vendor", ammo = "Ammo vendor",
    weaponmaster = "Weapon master", barber = "Barber",
    transmog = "Transmogrifier",
    seller = "Sells it",
    stock = "Limited stock",
}

-- TexCoords into qtown.tga (1024x64, sixteen 64-wide cells). First six
-- cells are the original flight / inn / mailbox / trainer / vendor /
-- meeting glyphs, pixel-identical. New categories use our own art in
-- cells 6-15 — never the game's tracking icons, never Questie's.
local CELL = {
    flight = 0, inn = 1, mailbox = 2, trainer = 3, classtrainer = 3,
    vendor = 4, meeting = 5, repair = 6, banker = 7, auctioneer = 8,
    spirit = 9, battlemaster = 10, barber = 11, transmog = 12,
    weaponmaster = 13, profession = 14, stable = 15,
    food = 4, reagent = 4, ammo = 4,
    seller = 4,   -- 2.0.3: "who sells this item" (vendor glyph, gold)
    stock = 4,    -- 2.0.4: limited-stock vendor watch (vendor glyph, silver)
}
local SHEET_CELLS = 16
local function cellCoord(role)
    local i = CELL[role] or 0
    local u = 1 / SHEET_CELLS
    return i * u, (i + 1) * u, 0, 1
end

function S.RoleCoord(role)
    return cellCoord(role)
end

function S.EnabledRoles()
    local r = {}
    if not QG:Get("mapServices") then return r end
    for _, row in ipairs(ROLES) do
        if QG:Get(row.key) then r[row.role] = true end
    end
    -- Legacy "Trainers" master (older saved variables).
    if QG:Get("mapSvcTrainer") then
        r.classtrainer = true
        r.profession = true
        r.trainer = true
    end
    return r
end

function S.Roles()
    return ROLES
end

------------------------------------------------------------------------
-- Shared icon + tooltip on a pin button.
------------------------------------------------------------------------
local function styleService(p, e)
    if not p or not p.icon then return end
    p.qgEntry = e
    p.icon:SetTexture(QG.MEDIA .. "qtown")
    p.icon:SetTexCoord(cellCoord(e and e.role))
    if e and e.role == "seller" then
        p.icon:SetVertexColor(GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])   -- gold: what you searched for
    elseif e and e.role == "stock" then
        p.icon:SetVertexColor(0.82, 0.90, 1.00)                            -- ice silver: limited stock you watch
    else
        p.icon:SetVertexColor(1, 1, 1)
    end
    p.icon:SetAlpha(1)
end

-- 2.0.3: the seller marks get our own small tooltip panel with the same
-- recessed gold inset as the other Questing Gate panels (the game's own
-- GameTooltip is never reskinned). Fixed text rows, sized to fit.
local sellerTip
local function getSellerTip()
    if sellerTip then return sellerTip end
    local f = CreateFrame("Frame", "QuestingGateSellerTip", UIParent)
    if f.SetFrameStrata then f:SetFrameStrata("TOOLTIP") end
    f:SetSize(200, 84)
    if QG.PaintInset then QG:PaintInset(f, { cw = 20 }) end
    if f.EnableMouse then f:EnableMouse(false) end
    local function line(style, c)
        local t = QG.CreateFontString(f, "OVERLAY", style)
        t:SetJustifyH("LEFT"); if t.SetWordWrap then t:SetWordWrap(false) end
        t:SetTextColor(c[1], c[2], c[3])
        return t
    end
    f.title = line("QGLogQuest", GOLD_TEXT)
    f.sub = line("QGSetHelp", { 1, 1, 1 })
    f.sells = line("QGSetLabel", GOLD_TEXT)
    f.more = {}
    for i = 1, 3 do f.more[i] = line("QGSetLabel", GOLD_TEXT) end
    f.hint = line("QGSetHelp", { 0.82, 0.90, 1.00 })
    f.rows = { f.title, f.sub, f.sells, f.more[1], f.more[2], f.more[3], f.hint }
    f:Hide()
    sellerTip = f
    return f
end
S._sellerTip = getSellerTip

function S.ShowSellerTip(owner, e)
    if not owner or not e then return nil end
    local f = getSellerTip()
    QG.SafeSetText(f.title, e.name or "")
    QG.SafeSetText(f.sub, e.sub and ("<" .. e.sub .. ">") or "")
    if e.role == "stock" then
        -- 2.0.4: limited-stock lines ("Pattern: X  ·  1 left (2 h ago)")
        local L = e.lines or {}
        QG.SafeSetText(f.sells, L[1] or "Limited stock")
        for i = 1, 3 do QG.SafeSetText(f.more[i], L[i + 1] or "") end
    else
        QG.SafeSetText(f.sells, "Sells " .. tostring(e.item or "it"))
        for i = 1, 3 do QG.SafeSetText(f.more[i], "") end
    end
    QG.SafeSetText(f.hint, "Click for an arrow here.")
    local pad = (QG.InsetTitleX and QG.InsetTitleX(f)) or 26
    local y, w = -12, 0
    for _, r in ipairs(f.rows) do
        local t = r.GetText and r:GetText() or ""
        r:ClearAllPoints()
        if t ~= "" then
            r:SetPoint("TOPLEFT", f, "TOPLEFT", pad - 8, y)
            r:Show()
            y = y - ((r == f.title) and 18 or 15)
            local sw = (r.GetStringWidth and r:GetStringWidth()) or 0
            if sw > w then w = sw end
        else
            r:Hide()
        end
    end
    f:SetSize(math.max(150, math.ceil(w + 2 * (pad - 8))), math.ceil(-y + 12))
    f:ClearAllPoints()
    f:SetPoint("BOTTOMLEFT", owner, "TOPRIGHT", 4, 2)
    f:Show()
    return f
end
function S.HideSellerTip() if sellerTip then sellerTip:Hide() end end

local function tipService(self)
    if not self.qgEntry then return end
    local e = self.qgEntry
    if e.role == "seller" or e.role == "stock" then S.ShowSellerTip(self, e); return end
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    QG.SafeTooltipSetText(GameTooltip, e.name or e.role, GOLD[1], GOLD[2], GOLD[3])
    QG.SafeAddLine(GameTooltip, ROLE_LABEL[e.role] or e.role, 1, 1, 1)
    GameTooltip:Show()
end

local function makeServiceButton(parent)
    local p = CreateFrame("Button", nil, parent or UIParent)
    p:SetSize(20, 20)
    p.icon = QG.SafeCreateTexture(p, nil, "ARTWORK")
    p.icon:SetAllPoints()
    p.icon:SetTexture(QG.MEDIA .. "qtown")
    p:EnableMouse(true)
    p:SetScript("OnEnter", tipService)
    if p.RegisterForClicks then p:RegisterForClicks("LeftButtonUp") end
    p:SetScript("OnClick", function(self)
        local e = self.qgEntry
        if e and (e.role == "seller" or e.role == "stock") and QG.Way and QG.Way.Set then QG.Way.Set(e.mapID, e.x, e.y, e.name) end
    end)
    p:SetScript("OnLeave", function() S.HideSellerTip(); if GameTooltip then GameTooltip:Hide() end end)
    return p
end

------------------------------------------------------------------------
-- Pins on the quest-log map, the game WorldMapFrame, and the minimap.
------------------------------------------------------------------------
local pins, routeTex = {}, {}
local worldPins, worldUsed = {}, 0
local mmPins = {}

local function host()
    local M = QG.LogMap
    if not M or not M.GetArt then return nil end
    local art, layer = M:GetArt()
    return layer or art, art, M.GetMapID and M:GetMapID()
end

local function acquire(i)
    local p = pins[i]
    if not p then
        p = makeServiceButton(UIParent)
        p:SetSize(22, 22)
        pins[i] = p
    end
    p:Show()
    return p
end

local function hidePinsFrom(n)
    for i = n, #pins do if pins[i] then pins[i]:Hide() end end
end

local function acquireDot(i)
    local t = routeTex[i]
    if not t then
        local layer = host()
        if not layer then return nil end
        t = QG.SafeCreateTexture(layer, nil, "ARTWORK", nil, 3)
        t:SetTexture(QG.MEDIA .. "qdot")
        t:SetSize(7, 7)
        t:SetAlpha(0.85)
        routeTex[i] = t
    end
    t:Show()
    return t
end

local function hideRoutesFrom(n)
    for i = n, #routeTex do if routeTex[i] then routeTex[i]:Hide() end end
end

local function townsfolkOnBase(mapID, minimapRoots)
    if not mapID or not QG.Data or not QG.Data.TownsfolkPins then return {} end
    local hideC = QG:Get("mapHideOnContinent") and QG.MapIcons and QG.MapIcons.IsContinentMap
        and QG.MapIcons.IsContinentMap(mapID)
    if hideC then return {} end
    if not QG:Get("mapServices") then return {} end
    return QG.Data.TownsfolkPins(mapID, S.EnabledRoles(), minimapRoots) or {}
end

-- 2.0.3: the sellers you asked for are added on top, even with services off.
-- 2.0.4: limited-stock vendors you watch are added the same way.
local function townsfolkOn(mapID, minimapRoots)
    local list = townsfolkOnBase(mapID, minimapRoots)
    if not mapID then return list end
    local out
    for _, src in ipairs({ QG.Sellers, QG.Stock }) do
        local extra = src and src.Pins and src.Pins(mapID, minimapRoots) or {}
        if #extra > 0 then
            if not out then out = {}; for _, e in ipairs(list) do out[#out + 1] = e end end
            for _, e in ipairs(extra) do out[#out + 1] = e end
        end
    end
    return out or list
end
S._townsfolkOn = townsfolkOn

------------------------------------------------------------------------
-- WorldMapFrame pins via HereBeDragons-Pins (separate ref so MapWorld's
-- "QuestingGate" clear does not wipe them).
------------------------------------------------------------------------
local WORLD_REF = "QuestingGateSvc"

local function acquireWorld(i)
    local p = worldPins[i]
    if not p then
        p = makeServiceButton(UIParent)
        p:SetSize(16, 16)
        worldPins[i] = p
    end
    return p
end

local function clearWorld()
    local pinsLib = QG.GetHBDPins and QG.GetHBDPins()
    if pinsLib and pinsLib.RemoveAllWorldMapIcons then
        pinsLib:RemoveAllWorldMapIcons(WORLD_REF)
    end
    for i = 1, #worldPins do
        if worldPins[i] then worldPins[i]:Hide() end
    end
    worldUsed = 0
end

function S.RefreshWorld()
    clearWorld()
    if not QG:Get("mapWorldMapIcons") then return end
    local wmf = _G.WorldMapFrame
    if not (wmf and wmf.IsShown and wmf:IsShown() and wmf.GetMapID) then return end
    local mapID = wmf:GetMapID()
    local list = townsfolkOn(mapID)
    local pinsLib = QG.GetHBDPins and QG.GetHBDPins()
    if not pinsLib or not pinsLib.AddWorldMapIconMap then return end
    local flag = pinsLib.HBD_PINS_WORLDMAP_SHOW_CURRENT or -1
    for i, e in ipairs(list) do
        local p = acquireWorld(i)
        styleService(p, e)
        p:Show()
        pinsLib:AddWorldMapIconMap(WORLD_REF, p, mapID, e.x or 0, e.y or 0, flag, 8)
        worldUsed = i
    end
end

------------------------------------------------------------------------
-- Minimap service pins. Parent and placement go through MapIcons so we
-- never parent to the (possibly protected) Minimap itself.
------------------------------------------------------------------------
local function acquireMM(i)
    local p = mmPins[i]
    if not p then
        local hostMM = QG.MapIcons and QG.MapIcons.MinimapHost and QG.MapIcons.MinimapHost()
        p = makeServiceButton(hostMM or UIParent)
        p:SetSize(16, 16)
        mmPins[i] = p
    end
    return p
end

local mmMapID, mmCount
local function hideMMFrom(n)
    for i = n, #mmPins do
        if mmPins[i] then mmPins[i]:Hide(); mmPins[i].qgServiceEntry = nil end
    end
end

function S.ClearMinimapZone()
    local mapID = C_Map and C_Map.GetBestMapForUnit and QG.SV(C_Map.GetBestMapForUnit("player"))
    if mapID ~= mmMapID then
        hideMMFrom(1)
        mmMapID, mmCount = nil, 0
    end
end

-- Reposition existing markers without rescanning services or rebuilding artwork.
function S.UpdateMinimapPositions()
    local MI = QG.MapIcons
    if not QG:Get("mapMinimapIcons") or not MI or not MI.MinimapVisible or not MI.MinimapVisible() then
        for _, p in ipairs(mmPins) do p:Hide() end
        return
    end
    local mapID = C_Map and C_Map.GetBestMapForUnit and QG.SV(C_Map.GetBestMapForUnit("player"))
    if mapID ~= mmMapID then S.ClearMinimapZone() end
    if QG.Perf and QG.Perf.MinimapTickAllowed and not QG.Perf.MinimapTickAllowed() then return end
    if mapID and mapID ~= mmMapID then S.RefreshMinimap(); return end
    if not mmCount or mmCount == 0 then return end
    if not MI.PlaceOnMinimap then return end
    for i = 1, mmCount do
        local p = mmPins[i]
        local e = p and p.qgServiceEntry
        if e then MI.PlaceOnMinimap(p, mapID, e.x or 0, e.y or 0) end
    end
end

function S.RefreshMinimap()
    local mapID = C_Map and C_Map.GetBestMapForUnit and QG.SV(C_Map.GetBestMapForUnit("player"))
    local selling = (QG.Sellers and QG.Sellers.current ~= nil)
        or (QG.Stock and QG.Stock.On() and QG:Get("stockMapMarks") and true or false)
    if not QG:Get("mapMinimapIcons") or not (QG:Get("mapServices") or selling) then
        hideMMFrom(1)
        mmMapID, mmCount = mapID, 0
        return
    end
    local MI = QG.MapIcons
    if MI and MI.MinimapVisible and not MI.MinimapVisible() then
        hideMMFrom(1); mmCount = 0; mmMapID = nil
        return
    end
    local list = townsfolkOn(mapID, {})
    local place = QG.MapIcons and QG.MapIcons.PlaceOnMinimap
    if not place then hideMMFrom(1) return end
    local n = 0
    for _, e in ipairs(list) do
        n = n + 1
        local p = acquireMM(n)
        p.qgServiceEntry = e
        styleService(p, e)
        if not place(p, mapID, e.x or 0, e.y or 0) then
            p:Hide()
        end
    end
    hideMMFrom(n + 1)
    mmMapID, mmCount = mapID, n
end

------------------------------------------------------------------------
-- Luxury-log canvas pins + walking routes, then the other two maps.
------------------------------------------------------------------------
function S.Refresh()
    local layer, art, mapID = host()
    if not layer or not art or not mapID or not QG.Data then
        hidePinsFrom(1); hideRoutesFrom(1)
    else
        -- beta.33.3: the same rect the tiles were drawn into (not a
        -- clipped art:GetSize()), so services sit where the map says.
        local rw, rh
        if QG.LogMap.GetArtRect then
            local _; _, rw, rh = QG.LogMap:GetArtRect()
        end
        local w, h = rw, rh
        if not w or w == 0 then w, h = art:GetSize() end
        if not w or w == 0 then
            hidePinsFrom(1); hideRoutesFrom(1)
        else
            local list = townsfolkOn(mapID)
            for i, e in ipairs(list) do
                local p = acquire(i)
                p:SetParent(layer)
                styleService(p, e)
                p:ClearAllPoints()
                p:SetPoint("CENTER", art, "TOPLEFT", (e.x or 0) * w, -(e.y or 0) * h)
                p:SetFrameLevel((layer.GetFrameLevel and layer:GetFrameLevel() or 1) + 6)
            end
            hidePinsFrom(#list + 1)

            local n = 0
            if QG:Get("mapRoutes") and QG.Data.TrackedRoutes then
                local hideC = QG:Get("mapHideOnContinent") and QG.MapIcons and QG.MapIcons.IsContinentMap
                    and QG.MapIcons.IsContinentMap(mapID)
                local routes = (not hideC and QG.Data.TrackedRoutes) and QG.Data.TrackedRoutes(mapID) or {}
                for _, route in ipairs(routes) do
                    for _, pt in ipairs(route.points or {}) do
                        n = n + 1
                        if n > 200 then break end
                        local t = acquireDot(n)
                        if t then
                            t:ClearAllPoints()
                            t:SetPoint("CENTER", art, "TOPLEFT", (pt.x or 0) * w, -(pt.y or 0) * h)
                        end
                    end
                    if n > 200 then break end
                end
            end
            hideRoutesFrom(n + 1)
        end
    end
    S.RefreshWorld()
    S.RefreshMinimap()
end

------------------------------------------------------------------------
-- The Map marks menu (LITA panel of switches + Browse / Options).
------------------------------------------------------------------------
local menu

------------------------------------------------------------------------
-- 2.0.0: services this realm does not have (Barber, Transmogrifier on
-- Classic-style realms) are hidden unless the client really has them.
------------------------------------------------------------------------
local OPTIONAL_ROLES = {
    barber = { "C_BarberShop" },
    transmog = { "C_Transmog", "C_TransmogCollection" },
}
local KEY_ROLE = {}
for _, r in ipairs(ROLES) do KEY_ROLE[r.key] = r.role end
function S.RoleForKey(key) return KEY_ROLE[key] end

function S.RoleAvailable(role)
    local apis = OPTIONAL_ROLES[role]
    if not apis then return true end
    local D = QG.Data
    if D and D.townsfolkReady and type(D.townsfolk) == "table" then
        local list = D.townsfolk[role]
        return type(list) == "table" and #list > 0
    end
    for _, name in ipairs(apis) do
        if type(rawget(_G, name)) == "table" then return true end
    end
    return false
end

local function addAction(parent, label, onClick)
    local b
    if QG.LitaButton then
        b = QG:LitaButton(parent, label, 186, 22, onClick, "black", nil, "QGSetButton")
    else
        b = CreateFrame("Button", nil, parent)
        b:SetSize(186, 22)
        b:SetScript("OnClick", onClick)
        local fs = QG.CreateFontString(b, "OVERLAY", "QGSetHelp")
        fs:SetPoint("LEFT", 6, 0)
        QG.SafeSetText(fs, label)
        fs:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    end
    return b
end

local function openBrowse(mode)
    S.HideMenu()
    if QG.Explore and QG.Explore.Toggle then
        QG.Explore.Toggle(mode)
    end
end

local function openOptions()
    S.HideMenu()
    if QG.ToggleWindow then
        local w = _G.QuestingGateSettings or (QG.settingsFrame)
        if w and w.IsShown and w:IsShown() then
            return
        end
        QG:ToggleWindow()
    end
end

local function buildMenu(parent)
    if menu then return menu end
    menu = CreateFrame("Frame", "QuestingGateServicesMenu", parent)
    -- DIALOG, not FULLSCREEN_DIALOG: must sit below Blizzard StaticPopups
    -- so we never steal their clicks.
    menu:SetFrameStrata("DIALOG")
    menu:SetFrameLevel(50)
    menu:EnableMouse(true)
    menu:Hide()
    if QG.PaintInset then QG:PaintInset(menu, { cw = 20 }) end
    -- 2.0.0: the title sits clear of the top-left corner knot.
    local X0 = (QG.InsetTitleX and QG.InsetTitleX(menu)) or 26
    local title = QG.CreateFontString(menu, "OVERLAY", "QGSetHeader")
    title:SetPoint("TOPLEFT", X0, -12)
    QG.SafeSetText(title, "Map marks")
    title:SetTextColor(GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])
    menu.title = title

    -- 2.0.0-beta.37: one switch per kind of mark, then the service NPCs,
    -- two columns each; the legend sits in a third column on the right.
    -- 2.0.0: built once, laid out on every show so missing services drop out.
    menu.toggles = {}
    local function sub(text)
        local fs = QG.CreateFontString(menu, "OVERLAY", "QGSetLabel")
        QG.SafeSetText(fs, text)
        fs:SetTextColor(GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])
        return fs
    end
    local function make(list)
        local out = {}
        for _, row in ipairs(list) do
            local t = QG:Toggle(menu, row.label, nil, row.key, row.get, row.set)
            if t.SetRowWidth then t:SetRowWidth(186) end
            t.qgRole = row.role
            menu.toggles[#menu.toggles + 1] = t
            out[#out + 1] = t
        end
        return out
    end
    local function place(list, y)
        local shownList = {}
        for _, t in ipairs(list) do
            if t.qgRole and not S.RoleAvailable(t.qgRole) then
                t:Hide()
            else
                t:Show(); shownList[#shownList + 1] = t
            end
        end
        local nRow = math.ceil(#shownList / 2)
        for i, t in ipairs(shownList) do
            local col = (i <= nRow) and 0 or 1
            local rowi = (i <= nRow) and (i - 1) or (i - 1 - nRow)
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", X0 + col * 190, -y - rowi * 24)
        end
        return y + nRow * 24
    end
    local markToggles = (QG.MapMarks and QG.MapMarks.TOGGLES) or QUEST_TOGGLES
    local subQuest, subSvc = sub("Quest marks"), sub("Services")
    local markList, svcList = make(markToggles), make(ROLES)
    menu.serviceToggles = svcList
    local legendH = 0
    if QG.MapMarks and QG.MapMarks.BuildLegend then
        legendH = QG.MapMarks.BuildLegend(menu, 404 + (X0 - 12), 34, 196) + 34
    end
    -- Action row: Browse links, Options, Cancel. No "My Journey".
    local actions = {
        { "Advanced Search",  function() openBrowse("search") end },
        { "Quests by Zone",   function() openBrowse("zone") end },
        { "Quests by Faction", function() openBrowse("faction") end },
        { "Options",          openOptions },
        { "Cancel",           function() S.HideMenu() end },
    }
    menu.actions = {}
    for _, a in ipairs(actions) do
        local b = addAction(menu, a[1], a[2])
        if b.SetWidth then b:SetWidth(186) end
        menu.actions[#menu.actions + 1] = b
    end
    function menu:Relayout()
        subQuest:ClearAllPoints(); subQuest:SetPoint("TOPLEFT", X0, -34)
        local yy = place(markList, 54) + 6
        subSvc:ClearAllPoints(); subSvc:SetPoint("TOPLEFT", X0, -yy)
        yy = place(svcList, yy + 20)
        local yAct = yy + 8
        for i, b in ipairs(self.actions) do
            local col = (i <= 3) and 0 or 1
            local rowi = (i <= 3) and (i - 1) or (i - 4)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", X0 + col * 190, -yAct - rowi * 24)
        end
        local actionRows = 3
        self:SetSize(QG.MapMarks and (612 + (X0 - 12) * 2) or 400, math.max(yAct + actionRows * 24 + 18, legendH + 18))
    end
    menu:Relayout()
    menu:SetScript("OnShow", function(self)
        self:Relayout()
        for _, t in ipairs(self.toggles) do if t.Refresh then t:Refresh() end end
        if QG.MapMarks and QG.MapMarks.RefreshLegend then QG.MapMarks.RefreshLegend() end
    end)
    return menu
end

-- Closest ancestor that is the quest-log window, so the menu is not
-- parented to the short nav bar (which clips it and fires OnLeave when
-- the mouse moves toward the items).
local function logWindow(from)
    local f = from
    for _ = 1, 16 do
        if not f then break end
        local n = f.GetName and f:GetName()
        if n == "QuestingGateQuestLog" or n == "QuestingGateWorldMap" then return f end
        if f.SetPage and f.page ~= nil then return f end
        f = f.GetParent and f:GetParent()
    end
    return _G.QuestingGateQuestLog or UIParent
end

local function mouseOver(frame)
    if not frame or not frame.IsVisible or not frame:IsVisible() then return false end
    if MouseIsOver then
        local ok, over = pcall(MouseIsOver, frame)
        if ok and over then return true end
    end
    return false
end

local clickAwayRegistered
local function registerClickAway()
    if clickAwayRegistered then return end
    clickAwayRegistered = true
    -- Click-to-open, click-elsewhere-to-close. The menu itself and the
    -- opening button are ignored so choosing a toggle does not close it.
    if QG.RegisterEvent then
        QG:RegisterEvent("GLOBAL_MOUSE_DOWN", function()
            if not menu or not menu:IsShown() then return end
            if mouseOver(menu) then return end
            if menu.anchor and mouseOver(menu.anchor) then return end
            S.HideMenu()
        end)
    end
end

function S.ToggleMenu(anchor)
    local parent
    if anchor and anchor.GetName and (anchor:GetName() == "QuestingGateQuestLog" or anchor:GetName() == "QuestingGateWorldMap") then
        parent = anchor
    elseif anchor and anchor.GetParent then
        -- Luxury log button: parent to the log so the panel is not clipped.
        -- World map / minimap buttons: parent to UIParent so we do not
        -- sit inside a protected frame.
        local n = anchor.GetName and anchor:GetName() or ""
        if n == "QuestingGateWorldMapMarks" or n == "QuestingGateMinimapMarks"
            or (anchor.qgMarksKind and anchor.qgMarksKind ~= "log") then
            parent = UIParent
        else
            parent = logWindow(anchor)
        end
    else
        parent = UIParent
    end
    buildMenu(parent)
    if menu:IsShown() and menu.anchor == anchor then
        menu:Hide()
        return
    end
    if menu.GetParent and menu:GetParent() ~= parent and not (InCombatLockdown and InCombatLockdown()) then
        menu:SetParent(parent)
    end
    menu.anchor = anchor
    menu:ClearAllPoints()
    if anchor then
        menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4)
    else
        menu:SetPoint("CENTER")
    end
    -- If the panel would fall off the bottom, flip it above the button.
    if menu.SetClampedToScreen then menu:SetClampedToScreen(true) end
    registerClickAway()
    if parent and parent.HookScript and not parent._qgSvcHideHooked then
        parent._qgSvcHideHooked = true
        parent:HookScript("OnHide", function() S.HideMenu() end)
    end
    menu:Show()
    -- Raise so it sits above the map art.
    if menu.SetFrameStrata then menu:SetFrameStrata("DIALOG") end
    if anchor and anchor.GetFrameLevel then
        menu:SetFrameLevel((anchor:GetFrameLevel() or 1) + 20)
    end
end

function S.HideMenu(anchor)
    if menu and (not anchor or menu.anchor == anchor) then menu:Hide() end
end

------------------------------------------------------------------------
-- Toolbar / compact map buttons on all three maps.
------------------------------------------------------------------------
function S.AttachButton(nav, after, th)
    if not nav or nav.services then return nav and nav.services end
    nav.services = QG:LitaButton(nav, "Map marks", 110, th or 24, function(self)
        S.ToggleMenu(self)
    end, "black", nil, "QGLogButton")
    nav.services:SetPoint("LEFT", after, "RIGHT", 12, 0)
    nav.services:SetWidth(QG.LogButtonWidth and QG.LogButtonWidth(nav.services) or 110)
    nav.services.qgMarksKind = "log"
    nav.services.tip = function(t)
        QG.SafeTooltipSetText(t, "Map marks", 1, 1, 1)
        QG.SafeAddLine(t, "Choose which service NPCs and quest marks to show on this map, the game map, and the minimap. Each switch is also in Settings, Map Marks.", 1, 1, 1, true)
    end
    QG:On("TEXT_SCALED", function()
        if QG.LogButtonWidth then nav.services:SetWidth(QG.LogButtonWidth(nav.services)) end
    end)
    return nav.services
end

local function makeCompactButton(parent, name, kind)
    local b = CreateFrame("Button", name, parent)
    b:SetSize(28, 28)
    b.qgMarksKind = kind
    -- 28x28 is too small for the 32/20px inset corners; a quiet well
    -- keeps a bronze rim without clipping.
    if QG.PaintWell then QG:PaintWell(b) end
        local icon = QG.SafeCreateTexture(b, nil, "ARTWORK")
    icon:SetPoint("CENTER")
    icon:SetSize(22, 22)
    icon:SetTexture(QG.MEDIA .. "qtown")
    -- Meeting-stone diamond: a clear "map marks" glyph that is ours.
    local u = 1 / SHEET_CELLS
    icon:SetTexCoord(5 * u, 6 * u, 0, 1)
    b.icon = icon
    b:SetScript("OnClick", function(self)
        S.ToggleMenu(self)
    end)
    b:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        QG.SafeTooltipSetText(GameTooltip, "Map marks", GOLD[1], GOLD[2], GOLD[3])
        QG.SafeAddLine(GameTooltip, "Choose which service NPCs and quest marks to show. Each switch is also in Settings, Map Marks.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    b:RegisterForClicks("LeftButtonUp")
    return b
end

local worldBtn, mmBtn

local function placeWorldButton()
    if not worldBtn then return end
    local wmf = _G.WorldMapFrame
    if not (wmf and wmf.IsShown and wmf:IsShown()) or not QG:Get("mapServices") then
        worldBtn:Hide()
        S.HideMenu(worldBtn)
        return
    end
    worldBtn:ClearAllPoints()
    -- Top-right inward, clear of the map close/border chrome.
    if wmf.BorderFrame and wmf.BorderFrame.GetName then
        worldBtn:SetPoint("TOPRIGHT", wmf.BorderFrame, "TOPRIGHT", -28, -12)
    else
        worldBtn:SetPoint("TOPRIGHT", wmf, "TOPRIGHT", -36, -20)
    end
    worldBtn:Show()
    if worldBtn.SetFrameStrata then worldBtn:SetFrameStrata("DIALOG") end
    if wmf.GetFrameLevel then
        worldBtn:SetFrameLevel((wmf:GetFrameLevel() or 1) + 20)
    end
end

function S.AttachWorldMapButton()
    if worldBtn or not _G.WorldMapFrame then return worldBtn end
    -- Parent to UIParent, never to WorldMapFrame itself (taint-safe).
    worldBtn = makeCompactButton(UIParent, "QuestingGateWorldMapMarks", "world")
    worldBtn:Hide()
    local wmf = _G.WorldMapFrame
    if wmf.HookScript then
        pcall(wmf.HookScript, wmf, "OnShow", function()
            placeWorldButton()
            S.RefreshWorld()
        end)
        pcall(wmf.HookScript, wmf, "OnHide", function()
            if worldBtn then
                worldBtn:Hide()
                S.HideMenu(worldBtn)
            end
            clearWorld()
        end)
    end
    -- Some clients fire OnMapChanged when the player pans continents.
    if wmf.HookScript then
        pcall(wmf.HookScript, wmf, "OnMapChanged", function()
            S.RefreshWorld()
        end)
    end
    if wmf.IsShown and wmf:IsShown() then placeWorldButton() end
    return worldBtn
end

local marksRingManaged = false
local function placeMinimapButton()
    if not mmBtn then return end
    local Minimap = _G.Minimap
    local skin = QG.MinimapSkin
    local ringActive = skin and skin.IsActive and skin.IsActive() and skin.QueueLayout
    local wasShown = mmBtn.IsShown and mmBtn:IsShown()
    if not (Minimap and Minimap.IsVisible and Minimap:IsVisible()) or not QG:Get("mapServices") then
        mmBtn:Hide()
        S.HideMenu(mmBtn)
        if marksRingManaged and wasShown and ringActive then skin.QueueLayout() end
        if not ringActive then marksRingManaged = false end
        return
    end
    if ringActive then
        -- Share slots with tracking and addon buttons without fighting their
        -- layout. Existing skin resize/show hooks handle geometry changes.
        local entering = not marksRingManaged
        marksRingManaged = true
        mmBtn:Show()
        if entering or not wasShown then skin.QueueLayout() end
        return
    end
    marksRingManaged = false
    -- Sit at the lower-left of the minimap, away from our orbiting
    -- addon button (which lives on the ring). Screen-relative, UIParent.
    local l, b, w, h
    if Minimap.GetRect then
        l, b, w, h = Minimap:GetRect()
    end
    mmBtn:ClearAllPoints()
    if l and w then
        local ms = (Minimap.GetEffectiveScale and Minimap:GetEffectiveScale()) or 1
        local bs = (mmBtn.GetEffectiveScale and mmBtn:GetEffectiveScale()) or 1
        mmBtn:SetPoint("CENTER", UIParent, "BOTTOMLEFT", (l + 10) * ms / bs, (b + 10) * ms / bs)
    else
        -- Fallback: a relative point only out of combat.
        if InCombatLockdown and InCombatLockdown() then mmBtn:Hide() return end
        mmBtn:SetPoint("BOTTOMLEFT", Minimap, "BOTTOMLEFT", -2, -2)
    end
    mmBtn:Show()
    if mmBtn.SetFrameStrata then mmBtn:SetFrameStrata("MEDIUM") end
    if Minimap.GetFrameLevel then
        mmBtn:SetFrameLevel((Minimap:GetFrameLevel() or 1) + 8)
    end
end

function S.AttachMinimapButton()
    if mmBtn then return mmBtn end
    mmBtn = makeCompactButton(UIParent, "QuestingGateMinimapMarks", "minimap")
    mmBtn:Hide()
    placeMinimapButton()
    return mmBtn
end

function S.LayoutButtons()
    placeWorldButton()
    placeMinimapButton()
end

QG:On("LOG_MAP_CHANGED", function() S.Refresh() end)
QG:On("LOG_PINS_REFRESHED", function() S.Refresh() end)
QG:On("DATA_READY", function() S.Refresh() end)
QG:On("DATA_PINS_DIRTY", function()
    if C_Timer and C_Timer.After then C_Timer.After(0.2, S.Refresh) else S.Refresh() end
end)
QG:On("SETTING_CHANGED", function(key)
    if key == "*" or (type(key) == "string" and (
        key:find("^mapSvc") or key == "mapServices" or key == "mapRoutes"
        or key == "mapAvailableIcons" or key == "mapShowTrivial"
        or key == "mapObjectiveSpawns" or key == "mapWorldMapIcons"
        or key == "mapMinimapIcons" or key == "mapHideOnContinent"
    )) then
        S.Refresh()
        S.LayoutButtons()
    end
end)

QG:On("LOGIN", function()
    S.AttachWorldMapButton()
    S.AttachMinimapButton()
    S.LayoutButtons()
    S.Refresh()
end)
QG:On("READY", function()
    S.AttachWorldMapButton()
    S.AttachMinimapButton()
end)

-- If the world-map UI loads after us.
if QG.RegisterEvent then
    -- QG:RegisterEvent handlers receive the event's payload only (the
    -- event name is not passed). ADDON_LOADED's first argument is the
    -- addon name.
    QG:RegisterEvent("ADDON_LOADED", function(name)
        if name == "Blizzard_WorldMap" or name == "Blizzard_MapCanvas" then
            S.AttachWorldMapButton()
            S.LayoutButtons()
        end
    end)
end

-- Keep the minimap button following the minimap. 1s is plenty — the
-- button only needs to track a moved minimap cluster, not every
-- quarter-second. World-map service pins still refresh on map change.
if C_Timer and C_Timer.NewTicker then
    local lastWorldMap
    local positionElapsed, menuElapsed = 0, 0
    local wasVisible
    C_Timer.NewTicker(0.25, QG.GuardTicker("Services:minimap-follow", function()
        positionElapsed = positionElapsed + 0.25
        menuElapsed = menuElapsed + 0.25
        local MI = QG.MapIcons
        local visible = MI and MI.MinimapVisible and MI.MinimapVisible() or false
        if visible and wasVisible == false then S.RefreshMinimap() end
        wasVisible = visible
        local interval = (QG.Perf and QG.Perf.MinimapInterval and QG.Perf.MinimapInterval()) or 0.5
        if not visible or positionElapsed >= interval then
            positionElapsed = 0
            S.UpdateMinimapPositions()
        end
        if menuElapsed < 1 then return end
        menuElapsed = 0
        if mmBtn then placeMinimapButton() end
        local wmf = _G.WorldMapFrame
        if wmf and wmf.IsShown and wmf:IsShown() and wmf.GetMapID then
            local id = wmf:GetMapID()
            if id ~= lastWorldMap then
                lastWorldMap = id
                S.RefreshWorld()
            end
        else
            lastWorldMap = nil
        end
    end))
end
