-- A bounded character journal of events observed while recording is enabled.
local _, QG = ...
local Recap = {}
QG.AdventureRecap = Recap

local LIMIT = 120
local kinds = {quest = true, level = true, goal_quest = true, goal_level = true}
local function integer(value)
    local n = tonumber(QG.Plain(value))
    if n and n > 0 and n < 9007199254740992 and n % 1 == 0 then return n end
end

local function owner()
    if type(QuestingGateCharDB) == "table" then return QuestingGateCharDB end
end

local function cursor(rec)
    if type(rec) ~= "table" or type(rec.rows) ~= "table" then return end
    local nextIndex = integer(rec.nextIndex)
    if nextIndex and nextIndex <= LIMIT then return nextIndex end
end

local function record(kind, value)
    if QG:Get("adventureRecap") ~= true then return end
    local id = integer(value)
    local at = time and integer(time())
    local char = owner()
    if not (id and at and char) then return end
    local rec = char.adventureRecap
    local nextIndex = cursor(rec)
    if not nextIndex then
        rec, nextIndex = {rows = {}}, 1
        char.adventureRecap = rec
    end
    rec.rows[nextIndex] = {kind = kind, id = id, at = at}
    rec.nextIndex = nextIndex % LIMIT + 1
end

QG:RegisterEvent("QUEST_TURNED_IN", function(id) record("quest", id) end)
QG:RegisterEvent("PLAYER_LEVEL_UP", function(level) record("level", level) end)
QG:On("ADVENTURE_GOAL_COMPLETED", function(kind, id)
    if kind == "level" or kind == "quest" then record("goal_" .. kind, id) end
end)

local function history(filter)
    local char = owner()
    local rec = char and char.adventureRecap
    local nextIndex = cursor(rec)
    local rows, quests, levels, goals = {}, 0, 0, 0
    if not nextIndex then return rows, quests, levels, goals end
    for offset = 1, LIMIT do
        local entry = rec.rows[(nextIndex - offset - 1) % LIMIT + 1]
        if type(entry) == "table" and kinds[entry.kind] and integer(entry.id) and integer(entry.at) then
            local quest = entry.kind == "quest"
            if quest then quests = quests + 1
            elseif entry.kind == "level" then levels = levels + 1
            else goals = goals + 1 end
            if filter == "all" or (filter == "quests" and quest) or (filter == "milestones" and not quest) then
                rows[#rows + 1] = entry
            end
        end
    end
    return rows, quests, levels, goals
end

local function questTitle(id)
    local data = QG.Data and QG.Data.GetQuest and QG.Data.GetQuest(id)
    local name = QG.Plain(data and data.name)
    if type(name) ~= "string" or name == "" then name = QG.Plain(QG.QuestTitle(id)) end
    if type(name) == "string" and name ~= "" then return name end
    return "Quest " .. id
end

local function describe(entry)
    if entry.kind == "quest" then return "Turned in " .. questTitle(entry.id) end
    if entry.kind == "level" then return "Reached level " .. entry.id end
    if entry.kind == "goal_level" then return "Goal reached · Level " .. entry.id end
    return "Goal reached · " .. questTitle(entry.id)
end

local function stamp(at)
    if date then
        local ok, value = pcall(date, "%b %d, %Y · %H:%M", tonumber(at))
        if ok and type(value) == "string" then return value end
    end
    return ""
end

local window, repaint
local function build()
    local W, H, PAGE_SIZE = 616, 509, 6
    local f = CreateFrame("Frame", "QuestingGateAdventureRecap", UIParent)
    f:SetSize(W, H)
    f:SetPoint("CENTER")
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    QG:Decorate(f, {scale = 0.32, title = "Adventure recap", crest = false,
        titleFont = "QGLogPlaque", titleColor = QG.COLORS.goldText})
    local close = QG:LitaClose(f, 20, function() f:Hide() end)
    close:SetPoint("TOPRIGHT", -12, -10)

    local function text(parent, value, font, width)
        local fs = QG:Label(parent, value or "", font)
        fs:SetWidth(width)
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(false)
        return fs
    end
    local summary = QG:LitaWell(f)
    summary:SetPoint("TOPLEFT", 24, -44)
    summary:SetSize(W - 48, 59)
    local emblem = QG.SafeCreateTexture(summary, nil, "ARTWORK")
    emblem:SetTexture(QG.MEDIA .. "atlas_compass")
    emblem:SetSize(36, 36)
    emblem:SetPoint("LEFT", 12, 0)
    local counts = text(summary, nil, "QGSetLabel", 390)
    counts:SetPoint("TOPLEFT", 57, -10)
    local status = text(summary, nil, "QGSetHelp", 390)
    status:SetPoint("TOPLEFT", 57, -30)

    local filter, page, confirm = "all", 1, false
    local tabs = {}
    for i, entry in ipairs({{"all", "All entries"}, {"quests", "Quests"}, {"milestones", "Milestones"}}) do
        local tab = QG:LitaTab(f, entry[2], 112, 25, function()
            filter, page, confirm = entry[1], 1, false
            repaint()
        end, "QGSetButton")
        tab:SetPoint("TOPLEFT", 24 + (i - 1) * 119, -111)
        tabs[i] = {key = entry[1], widget = tab}
    end
    local refresh = QG:LitaButton(f, "Refresh", 96, 25, function() confirm = false; repaint() end)
    refresh:SetPoint("TOPRIGHT", -24, -111)
    local body = QG:LitaWell(f)
    body:SetPoint("TOPLEFT", 24, -145)
    body:SetPoint("BOTTOMRIGHT", -24, 73)
    local empty = text(body, nil, "QGSetLabel", W - 82)
    empty:SetPoint("TOPLEFT", 16, -20)
    empty:SetWordWrap(true)
    local rows = {}
    for i = 1, PAGE_SIZE do
        local strip = QG:HeaderStrip(body, 39)
        strip:SetPoint("TOPLEFT", 10, -8 - (i - 1) * 45)
        strip:SetPoint("TOPRIGHT", -10, -8 - (i - 1) * 45)
        local title = text(strip, nil, "QGSetLabel", W - 88)
        title:SetPoint("TOPLEFT", 9, -4)
        local detail = text(strip, nil, "QGSetHelp", W - 88)
        detail:SetPoint("TOPLEFT", 9, -21)
        rows[i] = {strip = strip, title = title, time = detail}
    end

    local pager = text(f, nil, "QGSetHelp", 110)
    pager:SetPoint("BOTTOM", 0, 52)
    pager:SetJustifyH("CENTER")
    local previous = QG:LitaButton(f, "Newer", 89, 24, function() page = page - 1; repaint() end)
    previous:SetPoint("RIGHT", pager, "LEFT", -5, 0)
    local nextPage = QG:LitaButton(f, "Older", 89, 24, function() page = page + 1; repaint() end)
    nextPage:SetPoint("LEFT", pager, "RIGHT", 5, 0)

    local toggle = QG:LitaButton(f, "Stop recording", 143, 24, function()
        confirm = false
        QG:Set("adventureRecap", QG:Get("adventureRecap") ~= true)
    end, "purple")
    toggle:SetPoint("BOTTOMLEFT", 24, 15)
    local report = QG:LitaButton(f, "Leveling report", 132, 24, function()
        if QG.LevelReport.Show() then f:Hide() end
    end)
    report:SetPoint("BOTTOM", 0, 15)
    local clear = QG:LitaButton(f, "Clear history", 132, 24, function()
        if confirm then
            local char = owner()
            if char then char.adventureRecap = nil end
            page, confirm = 1, false
        else
            confirm = true
        end
        repaint()
    end, "crimson")
    clear:SetPoint("BOTTOMRIGHT", -24, 15)

    repaint = function()
        local list, quests, levels, goals = history(filter)
        local recording = QG:Get("adventureRecap") == true
        local total = quests + levels + goals
        local last = math.max(1, math.ceil(#list / PAGE_SIZE))
        page = math.min(last, math.max(1, page))
        QG.SafeSetText(counts, string.format("%d quests turned in   ·   %d levels   ·   %d goals", quests, levels, goals))
        QG.SafeSetText(status, recording and "Recording · Last 120 entries on this character"
            or "Recording off · History stays on this character")
        toggle:SetText(recording and "Stop recording" or "Start recording")
        clear:SetText(confirm and "Confirm clear" or "Clear history")
        clear:SetEnabled(total > 0)
        for _, tab in ipairs(tabs) do tab.widget:SetActive(tab.key == filter) end
        empty:SetShown(#list == 0)
        QG.SafeSetText(empty, total > 0 and "No entries match this filter."
            or recording and "New quest turn-ins, levels and personal goals will appear here."
            or "Start recording to keep a private journal of new quest turn-ins, levels and personal goals.")
        for i, row in ipairs(rows) do
            local entry = list[(page - 1) * PAGE_SIZE + i]
            row.strip:SetShown(entry ~= nil)
            if entry then
                QG.SafeSetText(row.title, describe(entry))
                QG.SafeSetText(row.time, stamp(entry.at))
            end
        end
        QG.SafeSetText(pager, page .. " / " .. last)
        previous:SetEnabled(page > 1)
        nextPage:SetEnabled(page < last)
    end

    f:SetScript("OnShow", function(self)
        self:SetScale(math.max(0.1, math.min(1, (UIParent:GetWidth() - 36) / W, (UIParent:GetHeight() - 36) / H)))
        repaint()
    end)
    f:SetScript("OnHide", function() confirm = false end)
    if UISpecialFrames then table.insert(UISpecialFrames, "QuestingGateAdventureRecap") end
    f:Hide()
    return f
end

function Recap.Open()
    if not window then window = build() end
    if window:IsShown() then repaint() else window:Show() end
    if window.Raise then window:Raise() end
    return window
end

QG:On("SETTING_CHANGED", function(key)
    if (key == "adventureRecap" or key == "*") and window and window:IsShown() then repaint() end
end)
