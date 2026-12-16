-- Questing Gate exports its own observed quest turn-ins through a local,
-- read-only contract. The receiving addon decides which are diary moments.
local _, QG = ...
local LIMIT = 128

local function number(value)
    if QG.IsSecret and QG.IsSecret(value) then return nil end
    if type(value) == "number" and value == value and math.abs(value) < math.huge then return value end
end

local function positiveInteger(value)
    value = number(value)
    if value and value > 0 and value % 1 == 0 then return value end
end

local function character()
    local db = rawget(_G, "QuestingGateCharDB")
    if type(db) == "table" and QG:Get("exportSocialDiary") then return db end
end

local function getLocation(row)
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return end
    local ok, map = pcall(C_Map.GetBestMapForUnit, "player")
    map = ok and positiveInteger(map)
    if not map then return end
    local success, pos = pcall(C_Map.GetPlayerMapPosition, map, "player")
    if not success or (QG.IsSecret and QG.IsSecret(pos)) or not pos or not pos.GetXY then return end
    local valid, x, y = pcall(pos.GetXY, pos)
    x, y = number(x), number(y)
    if valid and x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
        row.mapID, row.x, row.y = map, x, y
    end
end

QG:RegisterEvent("QUEST_TURNED_IN", function(questID)
    local db = character()
    questID = positiveInteger(questID)
    local now = db and questID and GetServerTime and positiveInteger(GetServerTime())
    if not now then return end
    local store = db.socialDiaryExportV1
    if type(store) ~= "table" or type(store.rows) ~= "table" then
        store = { rows = {}, serial = 0, started = now }
        db.socialDiaryExportV1 = store
    end
    local rows = store.rows
    local previous = rows[#rows]
    if previous and previous.questID == questID and previous.t == now then return end
    store.serial = (positiveInteger(store.serial) or 0) + 1
    local row = { serial = store.serial, questID = questID, t = now, level = UnitLevel and positiveInteger(UnitLevel("player")) }
    local title = QG.QuestTitle and QG.QuestTitle(questID)
    if type(title) == "string" and #(title) <= 240 and not title:find("[%c|]") then row.title = title end
    getLocation(row)
    rows[#rows + 1] = row
    while #rows > LIMIT do table.remove(rows, 1) end
    QG:Fire("DIARY_TURN_IN")
end)

-- Caller gets fresh values, never a reference into account or character data.
_G.QuestingGateJournalV1 = {
    Read = function(started, after)
        local db = character()
        local store = db and db.socialDiaryExportV1
        if type(store) ~= "table" or type(store.rows) ~= "table" then return nil end
        after = (started == store.started and positiveInteger(after) and after <= store.serial) and after or 0
        local out = {}
        for _, row in ipairs(store.rows) do
            if row.serial > after then
                out[#out + 1] = {
                    serial = row.serial, questID = row.questID, t = row.t, level = row.level,
                    title = row.title, mapID = row.mapID, x = row.x, y = row.y,
                }
            end
        end
        return store.started, store.serial, out
    end,
}

-- Social Diary 5.2 creates its journal lazily. Our companion belongs to
-- Questing Gate, never writes to the other addon's saves or simulates events.
local journal, panel, watcher
local function repaint()
    local db = character()
    local store = db and db.socialDiaryExportV1
    local rows = store and store.rows
    if not journal or not journal:IsShown() or not rows or #rows == 0 then
        if panel then panel:Hide() end
        return
    end
    if not panel then
        panel = CreateFrame("Frame", "QuestingGateDiaryCompanion", journal)
        panel:SetSize(246, 212)
        panel:SetClampedToScreen(true)
        local bg = panel:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0.055, 0.042, 0.035, 0.97)
        local edge = panel:CreateTexture(nil, "BORDER")
        edge:SetPoint("TOPLEFT"); edge:SetPoint("TOPRIGHT"); edge:SetHeight(2)
        edge:SetColorTexture(0.86,0.64,0.27,1)
        local label = panel:CreateFontString(nil,"OVERLAY","GameFontNormal")
        label:SetPoint("TOPLEFT",12,-14)
        label:SetText("Questing Gate  •  Turn-ins")
        panel.lines = {}
        for i=1,6 do
            local line = panel:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
            line:SetPoint("TOPLEFT",12,-42-(i-1)*27)
            line:SetWidth(222); line:SetJustifyH("LEFT"); line:SetWordWrap(false)
            panel.lines[i] = line
        end
    end
    panel:ClearAllPoints()
    panel:SetSize(246,212)
    local scale = journal:GetEffectiveScale()/UIParent:GetEffectiveScale()
    local right = UIParent:GetWidth()/scale - (journal:GetRight() or 0)
    local left = journal:GetLeft() or 0
    if math.max(left,right) >= 254 then
        if right >= left then panel:SetPoint("TOPLEFT",journal,"TOPRIGHT",8,-30)
        else panel:SetPoint("TOPRIGHT",journal,"TOPLEFT",-8,-30) end
    else
        local bottom = journal:GetBottom() or 0
        local top = UIParent:GetHeight()/scale - (journal:GetTop() or 0)
        panel:SetWidth(math.min(720,journal:GetWidth()-20)); panel:SetHeight(62)
        if top > bottom then panel:SetPoint("BOTTOM",journal,"TOP",0,3)
        else panel:SetPoint("TOP",journal,"BOTTOM",0,-3) end
    end
    local compact = panel:GetHeight()==62
    for i,line in ipairs(panel.lines) do
        local row = rows[#rows+1-i]
        line:SetWidth(panel:GetWidth()-24)
        line:SetText(row and (date("%m/%d  ", row.t)..(row.title or ("Quest "..row.questID))) or "")
        line:SetShown(not compact or i==1)
    end
    panel:Show()
end
local function attach()
    if not QG:Get("exportSocialDiary") then
        if watcher then watcher:Cancel(); watcher=nil end
        if panel then panel:Hide() end
        return
    end
    if not journal and _G.SocialDiaryJournalFrame then
        journal = _G.SocialDiaryJournalFrame
        journal:HookScript("OnShow", repaint)
        if watcher then watcher:Cancel(); watcher=nil end
    elseif not journal and not watcher and _G.SocialDiary_ToggleJournal and C_Timer and C_Timer.NewTicker then
        watcher = C_Timer.NewTicker(1, function()
            if _G.SocialDiaryJournalFrame then attach() end
        end)
    end
    repaint()
end
QG:On("LOGIN", attach)
QG:On("SETTING_CHANGED", function(k) if k=="*" or k=="exportSocialDiary" then attach() end end)
QG:RegisterEvent("ADDON_LOADED", function(name)
    if name=="social_diary" and QuestingGateCharDB then attach() end
end)
QG:On("DIARY_TURN_IN", function() if journal and journal:IsShown() then repaint() end end)
