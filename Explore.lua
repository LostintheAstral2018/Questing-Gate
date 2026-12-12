-- Questing Gate - Search any quest/NPC/item, zone quest browser, clickable
-- quest links in chat (1.5.0). Own LITA window; uses QG.Data only.
local _, QG = ...

QG.Explore = QG.Explore or {}
local E = QG.Explore
local GOLD = QG.COLORS.gold
local GOLD_TEXT = QG.COLORS.goldText or { 1.00, 0.82, 0.00 }
local ICE = QG.COLORS.trivial or { 0.82, 0.90, 1.00 }

local window, searchBox, results, status, mode, lastQuery
local MAX_ROWS = 40
local classPage, readyOnly = 1, false
local rows = {}

local function showOnMap(mapID, x, y, questId)
    if QG.OpenQuestLog then QG:OpenQuestLog(questId) end
    if QG.LogMap and QG.LogMap.SetMap and mapID then
        QG.LogMap:SetMap(mapID)
    end
end

local function firstSpot(kind, id)
    if kind == "quest" then
        local q = QG.Data.GetQuest(id)
        if not q then return end
        local function try(list)
            for _, s in ipairs(list or {}) do
                local e = s.kind == "npc" and QG.Data.GetNpc(s.id)
                    or s.kind == "object" and QG.Data.GetObject(s.id)
                local sp = e and e.spawns and e.spawns[1]
                if sp then return sp.mapID, sp.x, sp.y end
            end
        end
        local m, x, y = try(q.starters)
        if m then return m, x, y end
        return try(q.finishers)
    elseif kind == "npc" then
        local n = QG.Data.GetNpc(id)
        local sp = n and n.spawns and n.spawns[1]
        if sp then return sp.mapID, sp.x, sp.y end
    elseif kind == "item" then
        local it = QG.Data.GetItem(id)
        for _, nid in ipairs((it and it.npcDrops) or {}) do
            local n = QG.Data.GetNpc(nid)
            local sp = n and n.spawns and n.spawns[1]
            if sp then return sp.mapID, sp.x, sp.y end
        end
    end
end

local function rowClick(self)
    local e = self.entry
    if not e then return end
    if e.classStatus then
        if QG.Data.InLog(e.id) then
            if QG:OpenQuestLog(e.id) ~= false then window:Hide() end
        elseif e.mapID then
            if QG:OpenQuestLog(e.id) ~= false and QG.LogMap and QG.LogMap.SetMap then
                QG.LogMap:SetMap(e.mapID)
                window:Hide()
            end
        elseif QG.ChainMap and QG.ChainMap.Show(e.id, e.name) then
            window:Hide()
        end
        return
    end
    -- 2.0.3: an item somebody sells: mark its sellers
    if e.kind == "item" and QG.Sellers and QG.Sellers.On() then
        local it = QG.Data.GetItem(e.id)
        if it and #(it.vendors or {}) > 0 and QG.Sellers.Show(e.id) then return end
    end
    local mapID, x, y = firstSpot(e.kind, e.id or e.questId)
    if e.x and e.y and e.mapID then mapID, x, y = e.mapID, e.x, e.y end
    showOnMap(mapID, x, y, e.questId or (e.kind == "quest" and e.id) or nil)
end

local function ensureRow(i)
    local r = rows[i]
    if not r then
        r = CreateFrame("Button", nil, results)
        r:SetHeight(22)
        r:SetPoint("TOPLEFT", 0, -((i - 1) * 24))
        r:SetPoint("RIGHT", -2, 0)
        r.label = QG.CreateFontString(r, "OVERLAY", "QGFontObjective")
        r.resultArt = QG.SafeCreateTexture(r, nil, "BACKGROUND")
        r.resultArt:SetPoint("TOPLEFT", 1, 0)
        r.resultArt:SetPoint("BOTTOMRIGHT", -1, 0)
        r.resultArt:SetTexture(QG.MEDIA .. "atlas_quest_card")
        r.resultArt:SetAlpha(0.73)
        r.label:SetPoint("LEFT", 6, 0)
        r.label:SetPoint("RIGHT", -6, 0)
        r.label:SetJustifyH("LEFT")
        r.label:SetWordWrap(false)
        if r.label.SetMaxLines then pcall(r.label.SetMaxLines, r.label, 1) end
        r.label:SetTextColor(1, 1, 1)
        local hl = QG.SafeCreateTexture(r, nil, "HIGHLIGHT")
        hl:SetAllPoints()
        QG.NativeHighlight(hl, 0.55)
        r:SetScript("OnClick", rowClick)
        r:SetScript("OnEnter", function(self)
            if not self.entry or not GameTooltip then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            local name = self.entry.name or self._fullText or ""
            local col = self._color or GOLD_TEXT
            QG.SafeTooltipSetText(GameTooltip, name, col[1], col[2], col[3])
            local k = self.entry.kind or self.entry.section
            if k == "quest" or k == "ready" or k == "progress" or k == "available" then
                QG.SafeAddLine(GameTooltip, "Quest", ICE[1], ICE[2], ICE[3])
            elseif k == "npc" then
                QG.SafeAddLine(GameTooltip, "NPC", ICE[1], ICE[2], ICE[3])
            elseif k == "item" then
                QG.SafeAddLine(GameTooltip, "Item", ICE[1], ICE[2], ICE[3])
            elseif k then
                QG.SafeAddLine(GameTooltip, tostring(k), ICE[1], ICE[2], ICE[3])
            end
            local e = self.entry
            if e.classStatus then
                if e.unlock then QG.SafeAddLine(GameTooltip, e.unlock, GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3], true) end
                QG.SafeAddLine(GameTooltip, e.classStatus, 1, 1, 1)
                if e.starter then QG.SafeAddLine(GameTooltip, "Start: " .. e.starter, 1, 1, 1, true) end
                local action = QG.Data.InLog(e.id) and "Click to open your quest."
                    or e.mapID and "Click to show the starter on the map."
                    or (QG.ChainMap and QG:Get("questChain")) and "Click to explore the quest chain."
                    or "No starter location recorded."
                QG.SafeAddLine(GameTooltip, action, 1, 1, 1)
            else
                QG.SafeAddLine(GameTooltip, "Click to show on the quest-log map.", 1, 1, 1)
            end
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        rows[i] = r
    end
    return r
end

local function clearRows()
    for _, r in ipairs(rows) do r:Hide(); r.entry = nil end
end

local function questColor(e)
    local dc = QG.QU and QG.QU.difficultyColor
    if e and (e.kind == "quest" or e.questId or e.section) and dc and e.level then
        local r, g, b = dc(e.level)
        return { r, g, b }
    end
    return nil
end

local function addRow(i, text, entry, color)
    local r = ensureRow(i)
    r.entry = entry
    r.resultArt:SetShown(entry ~= nil)
    r._fullText = text
    r._color = color
    local rw = (results and results.GetWidth and results:GetWidth()) or 0
    local w = math.max(40, rw - 16)
    if QG.Ellipsize and r.label then
        QG.Ellipsize(r.label, text, w)
    else
        QG.SafeSetText(r.label, text)
    end
    if color then r.label:SetTextColor(color[1], color[2], color[3])
    else r.label:SetTextColor(1, 1, 1) end
    -- Headers (no entry) are not clickable and have no tooltip.
    if r.EnableMouse then r:EnableMouse(entry and true or false) end
    r:Show()
    return i + 1
end

local function setStatus(msg)
    if status then QG.SafeSetText(status, msg or "") end
end

local function showResults(list, heading)
    clearRows()
    local i = 1
    if heading then
        i = addRow(i, heading, nil, GOLD_TEXT)
    end
    local groups = { quest = {}, npc = {}, item = {}, other = {} }
    local order = { "quest", "npc", "item", "other" }
    local titles = { quest = "Quests", npc = "NPCs", item = "Items", other = "Other" }
    for _, e in ipairs(list) do
        local k = (e.kind == "quest" or e.kind == "npc" or e.kind == "item") and e.kind or "other"
        groups[k][#groups[k] + 1] = e
    end
    local multi = 0
    for _, k in ipairs(order) do if #groups[k] > 0 then multi = multi + 1 end end
    for _, k in ipairs(order) do
        local gl = groups[k]
        if #gl > 0 then
            if multi > 1 or heading then
                i = addRow(i, titles[k], nil, GOLD_TEXT)
            end
            for _, e in ipairs(gl) do
                if i > MAX_ROWS then break end
                local level = e.level and ("[" .. e.level .. "] ") or ""
                i = addRow(i, level .. (e.name or ("#" .. tostring(e.id))), e, questColor(e))
            end
        end
    end
    results:SetHeight(math.max(1, (i - 1) * 24))
end

local searchGen = 0
local function runSearch(query)
    searchGen = searchGen + 1
    if not QG:Get("exploreSearch") then return end
    query = (QG.Plain and QG.Plain(query)) or (not (QG.IsSecret and QG.IsSecret(query)) and query) or ""
    if type(query) ~= "string" then query = "" end
    query = query:gsub("^%s+", ""):gsub("%s+$", "")
    lastQuery = query
    if query == "" then
        clearRows(); setStatus("Type a name to search the database.")
        return
    end
    if not QG.Data or not QG.Data.IsReady or not QG.Data.IsReady() then
        setStatus("No database is ready yet.")
        return
    end
    local gen, acc = searchGen, {}
    setStatus("Searching…")
    QG.Data.Search(query, { quest = true, npc = true, item = true }, function(e)
        if gen ~= searchGen then return end
        acc[#acc + 1] = e
    end, function()
        if gen ~= searchGen then return end
        table.sort(acc, function(a, b)
            local Less = QG.SafeLess or function(x, y) return x < y end
            local Eq = QG.SafeEqual or function(x, y) return x == y end
            if not Eq(a.kind, b.kind) then
                local o = { quest = 1, npc = 2, item = 3 }
                -- kind is our own literal; Plain it if a secret ever lands here
                local ka = (QG.Plain and QG.Plain(a.kind)) or a.kind
                local kb = (QG.Plain and QG.Plain(b.kind)) or b.kind
                return (o[ka] or 9) < (o[kb] or 9)
            end
            return Less(a.name, b.name)
        end)
        showResults(acc)
        setStatus(#acc == 0 and "No matches." or (#acc .. " match" .. (#acc == 1 and "" or "es") .. "."))
    end)
end

local function runZone()
    if not QG:Get("zoneQuestBrowser") then return end
    if not QG.Data or not QG.Data.ZoneQuests then return end
    local mapID = QG.LogMap and QG.LogMap.GetMapID and QG.LogMap:GetMapID()
    if not mapID and C_Map and C_Map.GetBestMapForUnit then
        mapID = QG.SV(C_Map.GetBestMapForUnit("player"))
    end
    local name = ""
    if mapID and C_Map and C_Map.GetMapInfo then
        local i = C_Map.GetMapInfo(mapID)
        name = i and i.name or ""
    end
    local avail, progress, ready = QG.Data.ZoneQuests(mapID)
    clearRows()
    local i = 1
    local function section(title, list, kind)
        if #list == 0 then return end
        i = addRow(i, title, nil, GOLD_TEXT)
        for _, e in ipairs(list) do
            if i > MAX_ROWS then return end
            e.kind = "quest"
            e.id = e.questId
            e.section = kind
            e.mapID = mapID
            local level = e.level and ("[" .. e.level .. "] ") or ""
            i = addRow(i, level .. (e.name or ("Quest " .. tostring(e.questId))), e, questColor(e))
        end
    end
    section("Ready to turn in", ready, "ready")
    section("In progress", progress, "progress")
    section("Available", avail, "available")
    results:SetHeight(math.max(1, (i - 1) * 24))
    local n = #avail + #progress + #ready
    setStatus((name ~= "" and (name .. "  ·  ") or "") .. n .. " quest" .. (n == 1 and "" or "s") .. " in this zone.")
end

local function runFaction()
    if not QG:Get("exploreSearch") and not QG:Get("zoneQuestBrowser") then return end
    local mapID = QG.LogMap and QG.LogMap.GetMapID and QG.LogMap:GetMapID()
    if not mapID and C_Map and C_Map.GetBestMapForUnit then
        mapID = QG.SV(C_Map.GetBestMapForUnit("player"))
    end
    local name = ""
    if mapID and C_Map and C_Map.GetMapInfo then
        local i = C_Map.GetMapInfo(mapID)
        name = i and i.name or ""
    end
    clearRows()
    local A, H, N = {}, {}, {}
    if QG.Data and QG.Data.QuestsByFaction then
        A, H, N = QG.Data.QuestsByFaction(mapID)
    end
    local i = 1
    local function section(title, list)
        if not list or #list == 0 then return end
        i = addRow(i, title, nil, GOLD_TEXT)
        for _, e in ipairs(list) do
            if i > MAX_ROWS then return end
            e.kind = "quest"
            e.id = e.questId
            e.mapID = mapID
            local level = e.level and ("[" .. e.level .. "] ") or ""
            i = addRow(i, level .. (e.name or ("Quest " .. tostring(e.questId))), e, questColor(e))
        end
    end
    section("Alliance", A)
    section("Horde", H)
    section("Neutral", N)
    results:SetHeight(math.max(1, (i - 1) * 24))
    local n = #A + #H + #N
    setStatus((name ~= "" and (name .. "  ·  ") or "") .. n .. " quest" .. (n == 1 and "" or "s") .. " by faction.")
end

local function runClasses(keepScroll)
    clearRows()
    local cq = QG.ClassQuests
    local unlocks = mode == "unlocks"
    local entries = cq and cq.Reference(readyOnly, unlocks)
    local heading = unlocks and "curated unlock quests" or "class quests"
    local count = entries and #entries or 0
    local pages = math.max(1, math.ceil(count / MAX_ROWS))
    classPage = math.min(classPage, pages)
    window.classPrev:SetEnabled(classPage > 1)
    window.classNext:SetEnabled(classPage < pages)
    window.classFilter:SetText(readyOnly and "Ready / in log" or "All statuses")
    window.classUnlocks:SetText(unlocks and "All quests" or "Unlocks")
    if not entries then
        setStatus("Waiting for QuestieDB’s class quest index.")
    elseif count == 0 then
        setStatus(readyOnly and "Nothing ready or active in this view." or ("No " .. heading .. " for this character."))
    else
        setStatus(string.format("%d %s  ·  Page %d of %d", count, heading, classPage, pages))
    end
    local i = 1
    for n = (classPage - 1) * MAX_ROWS + 1, math.min(count, classPage * MAX_ROWS) do
        local entry = entries[n]
        entry.name = cq.Title(entry.id)
        local starter = cq.Where(entry.id)
        if starter then
            entry.starter = starter.text
            entry.mapID, entry.x, entry.y = starter.mapID, starter.x, starter.y
        end
        i = addRow(i, entry.classStatus .. "  ·  " .. (entry.unlock and (entry.unlock .. " — ") or "") .. entry.name, entry,
            entry.classStatus == "Available" and GOLD_TEXT or ICE)
    end
    results:SetHeight(math.max(1, (i - 1) * 24))
    if window.scroll.UpdateScrollChildRect then window.scroll:UpdateScrollChildRect() end
    if not keepScroll then window.scroll:SetVerticalScroll(0) end
end

local function setMode(m)
    searchGen = searchGen + 1
    mode = m
    if window and window.tabSearch and window.tabZone then
        window.tabSearch:SetActive(m == "search")
        window.tabZone:SetActive(m == "zone")
        if window.tabFaction and window.tabFaction.SetActive then
            window.tabFaction:SetActive(m == "faction")
        end
    end
    local classes = m == "classes" or m == "unlocks"
    window.tabClasses:SetActive(classes)
    searchBox:SetShown(not classes)
    if classes then searchBox:ClearFocus() end
    for _, button in ipairs({window.classFilter, window.classUnlocks, window.classPrev, window.classNext}) do
        button:SetShown(classes)
    end
    if classes then
        classPage = 1
        runClasses()
        local data = QG.Data
        if data and data.deferred and data.Rebuild then data.Rebuild() end
    elseif m == "zone" then runZone()
    elseif m == "faction" then runFaction()
    else runSearch(searchBox and ((QG.SafeGetText and QG.SafeGetText(searchBox)) or "") or "") end
end

local function build()
    if window then return window end
    window = CreateFrame("Frame", "QuestingGateExplore", UIParent)
    window:SetSize(460, 500)
    window:SetPoint("CENTER", 200, 0)
    window:SetFrameStrata("DIALOG")
    window:SetClampedToScreen(true)
    window:SetMovable(true)
    window:EnableMouse(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", window.StopMovingOrSizing)
    window:Hide()
    local deco = QG:Decorate(window, { scale = 0.42, title = "Browse", crestSize = 80 })
    local drop = deco.drop or 0
    local engraving = QG.SafeCreateTexture(window, nil, "BACKGROUND", nil, 0)
    engraving:SetTexture(QG.MEDIA .. "atlas_engraved_header")
    engraving:SetPoint("TOPLEFT", 12, -12)
    engraving:SetPoint("TOPRIGHT", -12, -12)
    engraving:SetHeight(110 + drop)
    engraving:SetVertexColor(0.64, 0.63, 0.66)
    window.close = QG:LitaClose(window, 24, function() window:Hide() end)
    window.close:SetPoint("CENTER", window, "TOPRIGHT", -32, -34)
    if QG.LitaHelp then
        window.help = QG:LitaHelp(window, 24)
        window.help:SetPoint("RIGHT", window.close, "LEFT", -4, 0)
        window.help.tip = function(tt)
            QG.SafeTooltipSetText(tt, "Browse", 1, 1, 1)
            QG.SafeAddLine(tt, "Search any quest, NPC or item, list this zone's quests, browse by faction, or see your class quests. Type a name and press Enter. Click a result to show it on the quest-log map.", 1, 1, 1, true)
        end
    end

    local mkTab = QG.LitaTab and function(parent, text, w, h, fn, font)
        return QG:LitaTab(parent, text, w, h, fn, font)
    end or function(parent, text, w, h, fn, font)
        return QG:LitaButton(parent, text, w, h, fn, "black", nil, font)
    end
    window.tabSearch = mkTab(window, "Search", 94, 26, function() setMode("search") end, "QGSetButton")
    window.tabSearch:SetPoint("TOPLEFT", 28, -72 - drop)
    window.tabZone = mkTab(window, "This zone", 94, 26, function() setMode("zone") end, "QGSetButton")
    window.tabZone:SetPoint("LEFT", window.tabSearch, "RIGHT", 8, 0)
    window.tabFaction = mkTab(window, "By faction", 94, 26, function() setMode("faction") end, "QGSetButton")
    window.tabFaction:SetPoint("LEFT", window.tabZone, "RIGHT", 8, 0)

    window.tabClasses = mkTab(window, "Class quests", 94, 26, function() setMode("classes") end, "QGSetButton")
    window.tabClasses:SetPoint("LEFT", window.tabFaction, "RIGHT", 8, 0)
    window.classFilter = QG:LitaButton(window, "All class quests", 151, 26, function()
        readyOnly, classPage = not readyOnly, 1
        runClasses()
    end)
    window.classFilter:SetPoint("TOPLEFT", 28, -108 - drop)
    window.classUnlocks = QG:LitaButton(window, "Unlocks", 88, 26, function()
        setMode(mode == "unlocks" and "classes" or "unlocks")
    end, "purple")
    window.classUnlocks:SetPoint("LEFT", window.classFilter, "RIGHT", 7, 0)
    window.classNext = QG:LitaButton(window, "Next", 64, 26, function()
        classPage = classPage + 1
        runClasses()
    end)
    window.classNext:SetPoint("TOPRIGHT", -32, -108 - drop)
    window.classPrev = QG:LitaButton(window, "Back", 64, 26, function()
        classPage = math.max(1, classPage - 1)
        runClasses()
    end)
    window.classPrev:SetPoint("RIGHT", window.classNext, "LEFT", -8, 0)

    local sok, sb = pcall(CreateFrame, "EditBox", "QuestingGateExploreSearch", window, "SearchBoxTemplate")
    if not sok or not sb then
        sok, sb = pcall(CreateFrame, "EditBox", "QuestingGateExploreSearch", window, "InputBoxTemplate")
    end
    if not sok or not sb then
        sb = CreateFrame("EditBox", "QuestingGateExploreSearch", window)
    end
    searchBox = sb
    if searchBox.SetAutoFocus then searchBox:SetAutoFocus(false) end
    searchBox:SetHeight(27)
    searchBox:SetPoint("TOPLEFT", 32, -108 - drop)
    searchBox:SetPoint("TOPRIGHT", -32, -108 - drop)
    if QG.SafeSetFontObject then QG.SafeSetFontObject(searchBox, "QGSetLabel")
    elseif searchBox.SetFontObject then searchBox:SetFontObject("QGSetLabel") end
    searchBox:SetTextColor(1, 1, 1)
    if QG.LitaInputSkin then QG:LitaInputSkin(searchBox, 8, 4) end
    searchBox:SetScript("OnEnterPressed", function(self) runSearch((QG.SafeGetText and QG.SafeGetText(self)) or "") end)
    searchBox:SetScript("OnTextChanged", function(self, user)
        if not user then return end
        if C_Timer and C_Timer.After then
            local q = (QG.SafeGetText and QG.SafeGetText(self)) or ""
            C_Timer.After(0.35, function()
                local now = (QG.SafeGetText and QG.SafeGetText(searchBox)) or ""
                if searchBox and now == q and mode == "search" then runSearch(q) end
            end)
        end
    end)

    status = QG.CreateFontString(window, "OVERLAY", "QGFontObjective")
    status:SetPoint("TOPLEFT", searchBox, "BOTTOMLEFT", 0, -10)
    status:SetPoint("TOPRIGHT", searchBox, "BOTTOMRIGHT", 0, -10)
    status:SetJustifyH("LEFT")
    status:SetTextColor(ICE[1], ICE[2], ICE[3])
    if status.SetWordWrap then status:SetWordWrap(false) end
    QG.SafeSetText(status, "Type a name, or open This zone.")

    local inset
    if QG.LitaInset then
        inset = QG:LitaInset(window)
    else
        inset = CreateFrame("Frame", nil, window)
    end
    inset:SetPoint("TOPLEFT", 28, -171 - drop)
    inset:SetPoint("BOTTOMRIGHT", -28, 28)

    local sf = CreateFrame("ScrollFrame", "QuestingGateExploreScroll", inset, "UIPanelScrollFrameTemplate")
    sf:SetPoint("TOPLEFT", 22, -22)
    sf:SetPoint("BOTTOMRIGHT", -28, 22)   -- room for the 3D scrollbar, clear of the lip
    if QG.LitaScrollBar then QG:LitaScrollBar(sf) end
    results = CreateFrame("Frame", nil, sf)
    results:SetSize(320, 1)
    sf:SetScrollChild(results)
    if sf.SetVerticalScroll then sf:SetVerticalScroll(0) end
    if sf.EnableMouseWheel then sf:EnableMouseWheel(true) end
    local function fitResults()
        local w = sf:GetWidth() or 0
        if w > 20 then results:SetWidth(w - 2) end
        if sf.UpdateScrollChildRect then sf:UpdateScrollChildRect() end
    end
    if sf.HookScript then sf:HookScript("OnSizeChanged", fitResults) end
    window.scroll, window.results, window.fitResults = sf, results, fitResults
    fitResults()
    return window
end

function E.Toggle(openMode)
    if openMode ~= "classes" and openMode ~= "unlocks" and not QG:Get("exploreSearch") and not QG:Get("zoneQuestBrowser") then
        QG:Print("database search is off in Settings.")
        return
    end
    build()
    if window:IsShown() and (not openMode or mode == openMode) then
        window:Hide(); return
    end
    window:Show()
    setMode(openMode or (QG:Get("exploreSearch") and "search" or "zone"))
    if mode == "search" and searchBox then searchBox:SetFocus() end
end

function E.ShowQuest(questId)
    if not questId then return end
    local mapID, x, y = firstSpot("quest", questId)
    if QG.OpenQuestLog then QG:OpenQuestLog(questId) end
    if QG.LogMap and QG.LogMap.SetMap and mapID then QG.LogMap:SetMap(mapID) end
    if not mapID then
        -- still open browse so the name is visible
        if QG.Data and QG.Data.GetQuest then
            local q = QG.Data.GetQuest(questId)
            QG:Print((q and q.name or ("Quest " .. questId)) .. " — no map location known.")
        end
    end
end

function E.IsShown() return window and window:IsShown() end

-- Clickable quest links in chat: |Hquest:id:level|h[Name]|h
local function onQuestLink(link)
    if not QG:Get("chatQuestLinks") then return end
    local qid = type(link) == "string" and tonumber(link:match("quest:(%d+)"))
    if qid then E.ShowQuest(qid); return true end
end

if hooksecurefunc then
    pcall(hooksecurefunc, "SetItemRef", function(link)
        onQuestLink(link)
    end)
    pcall(hooksecurefunc, "ChatFrame_OnHyperlinkShow", function(_, link)
        onQuestLink(link)
    end)
end

-- ItemRef maybe already opens the default quest box; we also show it on our map.
QG:On("LOGIN", function()
    -- nothing to build until opened
end)

local function classesVisible()
    return window and window:IsShown() and (mode == "classes" or mode == "unlocks")
end

QG:On("DATA_READY", function(_, reason)
    if reason ~= "inventory" and classesVisible() then runClasses(true) end
end)
QG:RegisterEvent("QUEST_LOG_UPDATE", function()
    if not classesVisible() or window.classRefreshQueued then return end
    window.classRefreshQueued = true
    QG.SafeAfter(0.4, function()
        window.classRefreshQueued = nil
        if classesVisible() then runClasses(true) end
    end)
end)

QG:On("LOG_MAP_CHANGED", function()
    if not (window and window:IsShown()) then return end
    if mode == "zone" then runZone()
    elseif mode == "faction" then runFaction() end
end)
