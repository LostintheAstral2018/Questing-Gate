local _, QG = ...
local Map = {}
QG.ChainMap = Map

local BRANCH_LIMIT, HISTORY_LIMIT = 24, 32
local GOLD = QG.COLORS.goldText
local LIGHT = {0.86, 0.88, 0.94}
local COMPLETE = {0.55, 0.9, 0.59}

local function questID(value)
    if QG.IsSecret and QG.IsSecret(value) then return end
    local id = tonumber(value)
    if id and id > 0 and id % 1 == 0 then return id end
end

local function questName(id, quest, fallback)
    local name = quest and quest.name
    if (QG.IsSecret and QG.IsSecret(name)) or type(name) ~= "string" or name == "" then
        return fallback or ("Quest " .. id)
    end
    return name
end

local function progress(data, id)
    if data.InLog and data.InLog(id) then return "In your log", GOLD end
    if data.IsQuestDone and data.IsQuestDone(id) then return "Completed", COMPLETE end
end

local function relationList(id, known)
    local list, seen = {}, {}
    local function add(raw, relation)
        local other = questID(raw)
        if not other or other == id then return end
        local entry = seen[other]
        if not entry then
            entry = {id = other, relations = {}, seen = {}}
            list[#list + 1], seen[other] = entry, entry
        end
        if not entry.seen[relation] and (known or #entry.relations == 0) then
            entry.relations[#entry.relations + 1], entry.seen[relation] = relation, true
        end
    end
    return list, add
end

local function readPrerequisites(quest, add)
    if not quest then return end
    add(quest.parentQuest, "Must be in your log")
    if type(quest.preQuestSingle) == "table" then
        for _, id in ipairs(quest.preQuestSingle) do
            add(id, #quest.preQuestSingle == 1 and "Complete this quest" or "Complete one of these quests")
        end
    end
    for _, id in ipairs(type(quest.preQuestGroup) == "table" and quest.preQuestGroup or {}) do
        local n = tonumber(id)
        if n and n < 0 then
            add(-n, "Required group · exact quest")
        else
            add(n, "Required group · an alternative may count")
        end
    end
end

local function finishBranch(data, branch)
    table.sort(branch, function(a, b) return a.id < b.id end)
    local hidden = math.max(0, #branch - BRANCH_LIMIT)
    for i = #branch, BRANCH_LIMIT + 1, -1 do branch[i] = nil end
    for _, entry in ipairs(branch) do
        entry.name = questName(entry.id, data.GetQuest and data.GetQuest(entry.id))
        entry.status, entry.color = progress(data, entry.id)
        entry.relation = table.concat(entry.relations, "\n")
        entry.shortRelation = #entry.relations == 1 and entry.relations[1] or "Multiple links · hover for details"
        entry.relations, entry.seen = nil, nil
    end
    return hidden
end

function Map.Build(rawID, fallback)
    local id, data = questID(rawID), QG.Data or {}
    if not id then return end
    local quest = data.GetQuest and data.GetQuest(id)
    local earlier, addEarlier = relationList(id, true)
    local later, addLater = relationList(id)
    readPrerequisites(quest, addEarlier)
    local explicit = {}
    for _, row in ipairs(earlier) do explicit[row.id] = true end
    for _, other in ipairs(data.chainPrevOf and data.chainPrevOf[id] or {}) do
        if not explicit[other] then addEarlier(other, "Earlier in the chain") end
    end
    if quest then addLater(quest.nextQuest, "Next in the chain") end
    for _, other in ipairs(data.chainNextOf and data.chainNextOf[id] or {}) do
        addLater(other, "Linked follow-up")
    end
    for _, other in ipairs(data.chainMapAdditionalNextOf and data.chainMapAdditionalNextOf[id] or {}) do
        addLater(other, "This quest is a prerequisite")
    end
    local hiddenEarlier, hiddenLater = finishBranch(data, earlier), finishBranch(data, later)
    local status, color = progress(data, id)
    return {
        id = id, name = questName(id, quest, fallback), status = status, color = color,
        earlier = earlier, later = later, hiddenEarlier = hiddenEarlier, hiddenLater = hiddenLater,
        indexing = data.deferred or (data.indexed == false and data.IsReady and data.IsReady()),
    }
end

local window, current, initial, history
local render

local function navigate(id)
    if id == current.id then return end
    if #history == HISTORY_LIMIT then table.remove(history, 1) end
    history[#history + 1] = current
    current = {id = id}
    render(true)
end

local function back()
    if #history == 0 then return end
    current = table.remove(history)
    render(true)
end

local function reset()
    current, history = initial, {}
    render(true)
end

local function openQuest()
    local data = QG.Data
    if QG.OpenQuestLog and data and data.InLog and data.InLog(current.id) and QG:OpenQuestLog(current.id) ~= false then
        window:Hide()
    end
end

local function text(parent, font, color)
    local fs = QG:Label(parent, "", font, unpack(color or LIGHT))
    fs:SetWordWrap(true)
    fs:SetJustifyH("LEFT")
    fs:SetJustifyV("TOP")
    return fs
end

local function art(parent, name, alpha)
    local image = QG.SafeCreateTexture(parent, nil, "BACKGROUND")
    image:SetTexture(QG.MEDIA .. name)
    image:SetAllPoints()
    if alpha then image:SetAlpha(alpha) end
    return image
end

local function makeCard(parent, focused)
    local card = CreateFrame("Button", nil, parent)
    card.focused = focused == true
    card:RegisterForClicks("LeftButtonUp")
    local fill = QG.SafeCreateTexture(card, nil, "BACKGROUND")
    fill:SetPoint("TOPLEFT", 3, -3)
    fill:SetPoint("BOTTOMRIGHT", -3, 3)
    if focused then
        fill:SetTexture(QG.MEDIA .. "atlas_engraved_header")
    else
        QG.SafeSetColorTexture(fill, .083, .061, .116, .98)
    end
    QG:NineSlice(card, focused and "atlas_hub_brass" or "atlas_quest_card",
        focused and 18 or 12, focused and 23 or 18, "BORDER", 1)
    local hover = QG.SafeCreateTexture(card, nil, "HIGHLIGHT")
    hover:SetAllPoints()
    QG.NativeHighlight(hover, 0.46)
    card.name = text(card, "QGLogTitle", GOLD)
    card.name:SetPoint("TOPLEFT", 11, -10)
    card.name:SetPoint("RIGHT", -11, 0)
    if card.name.SetMaxLines then card.name:SetMaxLines(2) end
    card.meta = text(card, "QGLogObjective")
    card.meta:SetPoint("TOPLEFT", card.name, "BOTTOMLEFT", 0, -4)
    card.meta:SetPoint("RIGHT", -11, 0)
    if card.meta.SetMaxLines then card.meta:SetMaxLines(2) end
    card:SetScript("OnClick", function(self)
        if self.node and not self.focused then navigate(self.node.id) end
    end)
    card:SetScript("OnEnter", function(self)
        local node = self.node
        if not node or not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        QG.SafeTooltipSetText(GameTooltip, node.name, unpack(GOLD))
        if node.relation then QG.SafeAddLine(GameTooltip, node.relation, 1, 1, 1, true) end
        if node.status then QG.SafeAddLine(GameTooltip, node.status, unpack(node.color)) end
        if not self.focused then QG.SafeAddLine(GameTooltip, "Click to explore this quest.", 0.84, 0.85, 0.94) end
        GameTooltip:Show()
    end)
    card:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    return card
end

local function displayCard(card, node, x, y, width)
    card:ClearAllPoints()
    card:SetPoint("TOPLEFT", x, -y)
    card:SetWidth(width)
    card.node = node
    QG.SafeSetText(card.name, node.name)
    local message = node.shortRelation or node.status or "Selected quest"
    if node.shortRelation and node.status then message = node.status .. " · " .. message end
    QG.SafeSetText(card.meta, message)
    card.meta:SetTextColor(unpack(node.color or LIGHT))
    local h = math.max(54, math.ceil((card.name:GetStringHeight() or 16) + (card.meta:GetStringHeight() or 14)) + 24)
    card:SetHeight(h)
    card:Show()
    return h
end

local function position(frame, x, y, width)
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", x, -y)
    frame:SetWidth(width)
end

local function line(canvas, pool, index, x, y, w, h)
    local tex = pool[index]
    if not tex then
        tex = QG.SafeCreateTexture(canvas, nil, "ARTWORK")
        QG.SafeSetColorTexture(tex, .80, .56, .24, .82)
        pool[index] = tex
    end
    tex:ClearAllPoints()
    tex:SetPoint("TOPLEFT", x, -y)
    tex:SetSize(math.max(w, 1.5), math.max(h, 1.5))
    tex:Show()
end

local function renderBranch(branch, entries, omitted, x, y, width, empty, center, incoming, horizontal)
    position(branch.heading, x, y, width)
    y = y + math.max(22, branch.heading:GetStringHeight() or 16) + 4
    for _, card in ipairs(branch.cards) do card:Hide() end
    for _, tex in ipairs(branch.lines) do tex:Hide() end
    branch.note:Hide()
    local firstMid, lastMid
    local spine = incoming and (x + width + 11) or (x - 11)
    for i, node in ipairs(entries) do
        local card = branch.cards[i]
        if not card then card = makeCard(window.canvas); branch.cards[i] = card end
        local height = displayCard(card, node, x, y, width)
        local mid = y + height / 2
        if horizontal then
            line(window.canvas, branch.lines, i, incoming and (x + width) or spine, mid, 12, 1.5)
        end
        firstMid, lastMid = firstMid or mid, mid
        y = y + height + 8
    end
    if horizontal and firstMid then
        local low, high = math.min(center, firstMid), math.max(center, lastMid)
        line(window.canvas, branch.lines, #entries + 1, spine, low, 1.5, high - low)
        line(window.canvas, branch.lines, #entries + 2, incoming and spine or spine - 13, center, 13, 1.5)
    end
    if #entries == 0 or omitted > 0 then
        position(branch.note, x, y + 3, width)
        QG.SafeSetText(branch.note, #entries == 0 and empty or ("Showing " .. #entries .. " links · " .. omitted .. " more recorded"))
        branch.note:Show()
        y = y + (branch.note:GetStringHeight() or 16) + 6
    end
    return y
end

local function fit(f)
    local width = math.min(848, math.max(315, (UIParent:GetWidth() or 900) - 34))
    local height = math.min(516, math.max(330, (UIParent:GetHeight() or 570) - 32))
    local scale = math.min(1, (UIParent:GetWidth() - 14) / width, (UIParent:GetHeight() - 14) / height)
    f:SetScale(math.max(0.1, scale))
    f:SetSize(width, height)
    return width - 60
end

local function makeWindow()
    local f = CreateFrame("Frame", "QuestingGateChainMap", UIParent)
    f:Hide()
    f:SetFrameStrata("DIALOG")
    f:SetPoint("CENTER", UIParent, "CENTER")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    local deco = QG:Decorate(f, {scale = 0.3, title = "Quest chain map", crest = false, titleFont = "QGLogPlaque", titleColor = GOLD})
    deco.plaque:SetWidth(242)
    deco.title:SetWidth(208)
    local base = QG.SafeCreateTexture(f, nil, "BACKGROUND")
    QG.SafeSetColorTexture(base, .025, .018, .047, .99)
    base:SetPoint("TOPLEFT", 6, -6)
    base:SetPoint("BOTTOMRIGHT", -6, 6)
    local banner = CreateFrame("Frame", nil, f)
    banner:SetPoint("TOPLEFT", 17, -44)
    banner:SetPoint("TOPRIGHT", -17, -44)
    banner:SetHeight(63)
    art(banner, "atlas_engraved_header", .9)
    QG:NineSlice(banner, "atlas_hub_brass", 18, 23, "BORDER", 1)
    local compass = QG.SafeCreateTexture(banner, nil, "ARTWORK")
    compass:SetTexture(QG.MEDIA .. "atlas_compass")
    compass:SetSize(38, 38)
    compass:SetPoint("LEFT", 10, 0)
    f.help = text(banner, "QGLogObjective")
    f.help:SetPoint("TOPLEFT", compass, "TOPRIGHT", 9, -1)
    f.help:SetPoint("RIGHT", -10, 0)
    QG.SafeSetText(f.help, "Click a quest to follow its links. Other requirements may still apply.")
    local close = QG:LitaClose(f, 20, function() f:Hide() end)
    close:SetPoint("TOPRIGHT", -10, -10)
    f.back = QG:LitaButton(f, "Back", 70, 26, back, nil, "left")
    f.back:SetPoint("BOTTOMLEFT", 16, 13)
    f.home = QG:LitaButton(f, "Go to start", 100, 26, reset)
    f.home:SetPoint("LEFT", f.back, "RIGHT", 5, 0)
    f.open = QG:LitaButton(f, "Open quest", 100, 26, openQuest, "purple")
    f.open:SetPoint("BOTTOMRIGHT", -16, 13)
    local rule = QG:GoldDivider(f, 4)
    rule:SetPoint("BOTTOMLEFT", 16, 43)
    rule:SetPoint("BOTTOMRIGHT", -16, 43)
    f.scroll = CreateFrame("ScrollFrame", "QuestingGateChainMapScroll", f, "UIPanelScrollFrameTemplate")
    f.scroll:SetPoint("TOPLEFT", 21, -118)
    f.scroll:SetPoint("BOTTOMRIGHT", -39, 49)
    f.canvas = CreateFrame("Frame", nil, f.scroll)
    f.canvas:SetSize(1, 1)
    f.scroll:SetScrollChild(f.canvas)
    if QG.LitaScrollBar then QG:LitaScrollBar(f.scroll) end
    f.focus = makeCard(f.canvas, true)
    f.title = text(f.canvas, "QGLogSection", GOLD)
    QG.SafeSetText(f.title, "Selected quest")
    local function branch(name)
        local column = {heading = text(f.canvas, "QGLogSection", GOLD), cards = {}, lines = {}, note = text(f.canvas, "QGLogObjective")}
        QG.SafeSetText(column.heading, name)
        return column
    end
    f.earlier, f.later = branch("Before this quest"), branch("After this quest")
    tinsert(UISpecialFrames, f:GetName())
    return f
end

render = function(resetScroll)
    local f, model = window, Map.Build(current.id, current.name)
    local w = fit(f)
    f.canvas:SetWidth(w)
    local wide = w >= 645
    local left, middle = 6, 6
    local col = w - 12
    if wide then
        col = math.floor((w - 60) / 3)
        middle = left + col + 24
    end
    position(f.title, middle, 4, col)
    local focusY = math.max(22, f.title:GetStringHeight() or 16) + 8
    local focusH = displayCard(f.focus, model, middle, focusY, col)
    local center = focusY + focusH / 2
    local y = wide and 4 or focusY + focusH + 14
    local earlier = renderBranch(f.earlier, model.earlier, model.hiddenEarlier, left, y, col,
        "No earlier links recorded.", center, true, wide)
    local afterX = wide and (middle + col + 24) or left
    local afterY = wide and y or earlier + 10
    local later = renderBranch(f.later, model.later, model.hiddenLater, afterX, afterY, col,
        model.indexing and "Still loading quest links…" or "No follow-ups recorded.", center, false, wide)
    f.canvas:SetHeight(math.max(1, focusY + focusH, earlier, later) + 8)
    f.back:SetEnabled(#history > 0)
    f.home:SetEnabled(current.id ~= initial.id)
    f.open:SetShown(QG.OpenQuestLog ~= nil and model.status == "In your log")
    if f.scroll.UpdateScrollChildRect then f.scroll:UpdateScrollChildRect() end
    if resetScroll then f.scroll:SetVerticalScroll(0) end
end

function Map.Show(id, fallback)
    id = questID(id)
    if not id or not QG:Get("questChain") then return false end
    if not window then window = makeWindow() end
    initial = {id = id, name = fallback}
    current, history = initial, {}
    window:Show()
    render(true)
    if QG.Perf and QG.Perf.EnsureIndexed then QG.Perf.EnsureIndexed() end
    return true
end

local function refresh()
    if window and window:IsShown() then render(false) end
end

QG:On("DATA_READY", function(_, reason)
    -- Eligibility and bag changes do not change the recorded graph.
    if not reason then refresh() end
end)
QG:On("TEXT_SCALED", refresh)
for _, event in ipairs({"QUEST_TURNED_IN", "QUEST_ACCEPTED", "QUEST_REMOVED", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED"}) do
    QG:RegisterEvent(event, refresh)
end
QG:On("SETTING_CHANGED", function(key)
    if (key == "questChain" or key == "*") and window and not QG:Get("questChain") then window:Hide() end
end)
