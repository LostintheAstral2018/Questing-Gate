local _, QG = ...
local Goals = {}
QG.AdventureGoals = Goals

local LIMIT = 32
local function integer(value)
    local n = tonumber(QG.Plain(value))
    if n and n > 0 and n < 2147483648 and n % 1 == 0 then return n end
end

local function safeNumber(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, value = pcall(fn, ...)
    if ok then return integer(value) end
end

local function level()
    return safeNumber(UnitLevel, "player")
end

local store, owner
local function state(create)
    local char = QuestingGateCharDB
    if type(char) ~= "table" then return nil end
    local saved = char.adventureGoals
    if store and owner == char and saved == store then return store end
    if type(saved) ~= "table" and not create then return nil end
    local clean, seen = {}, {}
    if type(saved) == "table" then
        for i = 1, 2 * LIMIT do
            local entry = saved[i]
            if type(entry) == "table" and (entry.kind == "quest" or entry.kind == "level") then
                local n = integer(entry.target)
                local key = n and (entry.kind .. n)
                if key and not seen[key] then
                    seen[key] = true
                    clean[#clean + 1] = { kind = entry.kind, target = n, done = entry.done == true }
                    if #clean >= LIMIT then break end
                end
            end
        end
    end
    store, owner, char.adventureGoals = clean, char, clean
    return clean
end

local function indexOf(list, kind, target)
    for i, goal in ipairs(list or {}) do
        if goal.kind == kind and goal.target == target then return i end
    end
end

local function questRecord(id)
    return QG.Data and QG.Data.GetQuest and QG.Data.GetQuest(id)
end

local function questTitle(id, record)
    local title = QG.Plain(QG.QuestTitle(id))
    if type(title) == "string" and title ~= "" then return title end
    title = record and QG.Plain(record.name)
    if type(title) == "string" and title ~= "" then return title end
end

local function verifiedTurnIn(id, record)
    -- Repeatable or unknown quest types require a fresh turn-in event.
    return record and QG.Data.IsRepeatable and not QG.Data.IsRepeatable(record)
        and QG.QuestIsFlaggedCompleted(id)
end

local window, paint
local function changed()
    if window and window:IsShown() then paint() end
end

function Goals.Add(kind, value)
    if kind ~= "quest" and kind ~= "level" then return false, "Choose a goal type." end
    if kind == "quest" and type(QG.Plain(value)) == "string" then
        value = value:match("|Hquest:(%d+)") or value
    end
    local id = integer(value)
    if not id then
        return false, kind == "quest" and "Enter a quest ID or paste a quest link." or "Enter a whole level number."
    end
    local existing = state(false)
    local index = indexOf(existing, kind, id)
    if index then return false, "This goal is already on your list." end
    if existing and #existing >= LIMIT then return false, "Remove a goal before adding another. The list holds 32." end
    local done
    if kind == "level" then
        local current = level()
        local maxLevel = safeNumber(GetMaxPlayerLevel) or integer(MAX_PLAYER_LEVEL) or 60
        if not current then return false, "Wait until your character level is available." end
        if id > maxLevel then return false, "Choose a level no higher than " .. maxLevel .. "." end
        if id <= current then return false, "Choose a target above your current level." end
    else
        local record = questRecord(id)
        if not record and not questTitle(id) and not QG.QuestIsOnQuest(id) and not QG.QuestIsFlaggedCompleted(id) then
            return false, "Quest details aren't available for that ID. Open the quest details or try another ID."
        end
        done = verifiedTurnIn(id, record)
    end
    local list = state(true)
    if not list then return false, "Wait until your character data is available." end
    list[#list + 1] = { kind = kind, target = id, done = done == true }
    changed()
    return true, nil, done == true
end

function Goals.Remove(kind, id)
    local list = state(false)
    local index = indexOf(list, kind, id)
    if not index then return false end
    table.remove(list, index)
    changed()
    return true
end

local function updateGoals(kind, evidence)
    local list = state(false)
    if not list or not evidence then return end
    local updated
    for _, goal in ipairs(list) do
        if not goal.done and goal.kind == kind
            and (kind == "level" and goal.target <= evidence or kind == "quest" and goal.target == evidence) then
            goal.done, updated = true, true
            QG:Fire("ADVENTURE_GOAL_COMPLETED", goal.kind, goal.target)
        end
    end
    if updated or (kind == "level" and window and window:IsShown()) then changed() end
end

QG:RegisterEvent("PLAYER_LEVEL_UP", function(newLevel) updateGoals("level", integer(newLevel) or level()) end)
QG:RegisterEvent("QUEST_TURNED_IN", function(id) updateGoals("quest", integer(id)) end)

local function reconcile()
    local list = state(false)
    if not list then return end
    local current = level()
    for _, goal in ipairs(list) do
        if not goal.done then
            if goal.kind == "level" then
                goal.done = current ~= nil and current >= goal.target
            else
                goal.done = verifiedTurnIn(goal.target, questRecord(goal.target)) == true
            end
        end
    end
end

local kind, view, page = "quest", "active", 1
local function build()
    local W, H, pageSize = 570, 455, 6
    local f = CreateFrame("Frame", "QuestingGateAdventureGoals", UIParent)
    f:SetSize(W, H)
    f:SetPoint("CENTER")
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    QG:Decorate(f, {
        scale = 0.3, title = "Adventure goals", crest = false,
        titleFont = "QGLogPlaque", titleColor = QG.COLORS.goldText,
    })
    local close = QG:LitaClose(f, 20, function() f:Hide() end)
    close:SetPoint("TOPRIGHT", -12, -10)
    local function label(parent, text, font)
        local fs = QG:Label(parent, text, font)
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(false)
        return fs
    end
    local intro = label(f, "Goals and milestones are private to this character.", "QGSetHelp")
    intro:SetPoint("TOPLEFT", 24, -46)
    intro:SetPoint("TOPRIGHT", -24, -46)
    local prompt = label(f, "", "QGSetHelp")
    prompt:SetPoint("TOPLEFT", 24, -108)
    prompt:SetPoint("TOPRIGHT", -24, -108)
    local input = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
    input:SetAutoFocus(false)
    QG.SafeSetFontObject(input, "QGSetLabel")
    input:SetMaxLetters(512)
    input:SetSize(W - 205, 24)
    input:SetPoint("TOPLEFT", 28, -129)
    input:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    local questTab, levelTab
    local function form(nextKind)
        if kind ~= nextKind then input:SetText("") end
        kind = nextKind
        questTab:SetActive(kind == "quest")
        levelTab:SetActive(kind == "level")
        QG.SafeSetText(prompt, kind == "quest" and "Quest ID or quest link" or "Target level")
    end
    questTab = QG:LitaTab(f, "Quest goal", 126, 26, function() form("quest") end, "QGSetButton")
    questTab:SetPoint("TOPLEFT", 24, -71)
    levelTab = QG:LitaTab(f, "Level goal", 126, 26, function() form("level") end, "QGSetButton")
    levelTab:SetPoint("LEFT", questTab, "RIGHT", 9, 0)
    local status = label(f, "", "QGSetHelp")
    status:SetPoint("TOPLEFT", 24, -157)
    status:SetPoint("TOPRIGHT", -24, -157)
    status:SetWordWrap(true)
    local function add()
        local ok, message, complete = Goals.Add(kind, QG.SafeGetText(input))
        if ok then
            input:SetText("")
            input:ClearFocus()
            page, view = 1, complete and "completed" or "active"
            paint()
        end
        QG.SafeSetText(status, ok and "Goal added." or message)
    end
    local addButton = QG:LitaButton(f, "Add goal", 126, 26, add, "purple")
    addButton:SetPoint("LEFT", input, "RIGHT", 10, 0)
    input:SetScript("OnEnterPressed", add)

    local activeTab, completedTab
    activeTab = QG:LitaTab(f, "Active goals", 134, 26, function() view, page = "active", 1; paint() end, "QGSetButton")
    activeTab:SetPoint("TOPLEFT", 24, -183)
    completedTab = QG:LitaTab(f, "Milestones", 134, 26, function() view, page = "completed", 1; paint() end, "QGSetButton")
    completedTab:SetPoint("LEFT", activeTab, "RIGHT", 9, 0)
    local well = QG:LitaWell(f)
    well:SetPoint("TOPLEFT", 22, -217)
    well:SetPoint("BOTTOMRIGHT", -22, 52)
    local empty = label(well, "", "QGSetHelp")
    empty:SetPoint("TOPLEFT", 12, -12)
    empty:SetPoint("TOPRIGHT", -12, -12)
    local rows = {}
    for i = 1, pageSize do
        local row = CreateFrame("Frame", nil, well)
        row:SetPoint("TOPLEFT", 10, -8 - (i - 1) * 29)
        row:SetPoint("TOPRIGHT", -10, -8 - (i - 1) * 29)
        row:SetHeight(27)
        local remove = QG:LitaButton(row, "Remove", 74, 22, function()
            local goal = row.goal
            if goal and Goals.Remove(goal.kind, goal.target) then
                QG.SafeSetText(status, goal.done and "Milestone removed." or "Goal removed.")
            end
        end, "black")
        remove:SetPoint("RIGHT")
        local progress = label(row, "", "QGSetHelp")
        progress:SetWidth(137)
        progress:SetPoint("RIGHT", remove, "LEFT", -10, 0)
        local title = label(row, "", "QGSetLabel")
        title:SetPoint("LEFT")
        title:SetPoint("RIGHT", progress, "LEFT", -8, 0)
        row.title, row.progress = title, progress
        rows[i] = row
    end
    local back = QG:LitaButton(f, "Back", 72, 23, function() page = page - 1; paint() end)
    back:SetPoint("BOTTOMLEFT", 24, 16)
    local forward = QG:LitaButton(f, "Next", 72, 23, function() page = page + 1; paint() end)
    forward:SetPoint("LEFT", back, "RIGHT", 8, 0)
    local counter = label(f, "", "QGSetHelp")
    counter:SetPoint("LEFT", forward, "RIGHT", 12, 0)

    paint = function()
        local list, count, current = {}, 0, level()
        for _, goal in ipairs(state(false) or {}) do
            count = count + 1
            if goal.done == (view == "completed") then list[#list + 1] = goal end
        end
        local pages = math.max(1, math.ceil(#list / pageSize))
        page = math.max(1, math.min(page, pages))
        activeTab:SetActive(view == "active")
        completedTab:SetActive(view == "completed")
        QG.SafeSetText(empty, view == "completed" and "No milestones yet." or "No active goals.")
        empty:SetShown(#list == 0)
        for i, row in ipairs(rows) do
            local goal = list[(page - 1) * pageSize + i]
            row.goal = goal
            row:SetShown(goal ~= nil)
            if goal then
                local title, progress
                if goal.kind == "level" then
                    title = "Reach level " .. goal.target
                    progress = current and ("Level " .. current .. " of " .. goal.target) or "Waiting for level"
                else
                    title = questTitle(goal.target, questRecord(goal.target)) or ("Quest " .. goal.target)
                    progress = "Waiting for turn-in"
                end
                QG.SafeSetText(row.title, title)
                QG.SafeSetText(row.progress, goal.done and "Completed" or progress)
            end
        end
        back:SetEnabled(page > 1)
        forward:SetEnabled(page < pages)
        QG.SafeSetText(counter, string.format("%d / %d saved · Page %d of %d", count, LIMIT, page, pages))
    end

    f:SetScript("OnShow", function(self)
        self:SetScale(math.max(0.1, math.min(1, (UIParent:GetWidth() - 38) / W, (UIParent:GetHeight() - 38) / H)))
        reconcile()
        paint()
    end)
    f:SetScript("OnHide", function() input:ClearFocus() end)
    if UISpecialFrames then table.insert(UISpecialFrames, "QuestingGateAdventureGoals") end
    form("quest")
    f.PrefillQuest = function(id)
        form("quest")
        input:SetText(tostring(id))
        QG.SafeSetText(status, "")
    end
    f:Hide()
    return f
end

function Goals.Open(questID)
    if not window then window = build() end
    local id = integer(questID)
    if id then window.PrefillQuest(id) end
    window:Show()
    if window.Raise then window:Raise() end
    return window
end
