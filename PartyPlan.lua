local _, QG = ...
local Plan = {}
QG.PartyPlan = Plan

local W, H, PAGE, LIMIT = 660, 560, 6, 200
local GOLD = QG.COLORS.goldText
local CATEGORY = { "Together", "Catch-up", "Turn in", "Check progress", "Guide step" }
local frame, model, chosen, page, pending

local function number(value)
    return tonumber(QG.Plain(value))
end

local function questID(value)
    local id = number(value)
    if id and id > 0 and id <= 2147483647 and id % 1 == 0 then return id end
end

local function plainText(value)
    local s = QG.Plain(value)
    if type(s) == "string" and s ~= "" then return s:gsub("[|%c]", "") end
end

local function progress(objs)
    if not objs then return "unknown", "Progress unknown" end
    if objs.complete then return "ready", "Ready to turn in" end
    local bits, finished, hasObjective = {}, true, false
    for _, o in ipairs(objs) do
        hasObjective = true
        if QG.Plain(o.done) ~= true then finished = false end
        local have, needed = number(o.h), number(o.n)
        if have and needed and have >= 0 and needed > 0 and have % 1 == 0 and needed % 1 == 0 and #bits < 2 then
            bits[#bits + 1] = math.min(have, needed) .. "/" .. needed
        end
    end
    if finished and hasObjective then return "check", "Objectives met · check turn-in" end
    return "active", #bits > 0 and ("In log · " .. table.concat(bits, ", ")) or "In log · progress unknown"
end

local function localProgress(id)
    if QG.QuestIsComplete(id) then return "ready", "Ready to turn in" end
    local objs = {}
    for _, objective in ipairs(QG.QuestObjectives(id) or {}) do
        local h, n = QG.Party.Counts(objective.text)
        objs[#objs + 1] = {h = h, n = n, done = QG.Plain(objective.finished)}
    end
    return progress(objs)
end

local function memberNames(members)
    local seen = {}
    for _, member in ipairs(members) do seen[member.name] = (seen[member.name] or 0) + 1 end
    for i, member in ipairs(members) do
        member.label = plainText(member.name) or ("Party member " .. i)
        if seen[member.name] > 1 then
            local realm = member.key and member.key:match("^.-%-(.+)$")
            member.label = member.label .. (realm and ("-" .. realm) or (" (" .. i .. ")"))
        end
    end
end

local function priority(a, b)
    if a.kind ~= b.kind then return a.kind < b.kind end
    if a.active ~= b.active then return a.active > b.active end
    if a.ready ~= b.ready then return a.ready > b.ready end
    if a.guides ~= b.guides then return a.guides > b.guides end
    if a.distance ~= b.distance then return (a.distance or math.huge) < (b.distance or math.huge) end
    return a.id < b.id
end

local function setStop(row, spot, label)
    local x, y = number(spot.x), number(spot.y)
    local mapID = questID(spot.mapID)
    if not mapID or not x or not y or x < 0 or x > 1 or y < 0 or y > 1 then return end
    row.stop = { mapID = mapID, x = x, y = y, label = label }
end

function Plan.Build()
    local party = QG.Party
    local members = party.PlanRoster()
    if #members == 0 then return { rows = {}, members = members } end
    memberNames(members)

    local localLog, candidateIDs = {}, {}
    for _, rawID in ipairs(QG.QuestLogIds() or {}) do
        local id = questID(rawID)
        if id then
            localLog[id] = number(QG.QuestLogIndex(id)) or true
            candidateIDs[id] = true
        end
    end
    for _, member in ipairs(members) do
        for rawID in pairs(member.quests or {}) do
            local id = questID(rawID)
            if id then candidateIDs[id] = true end
        end
        if QG.PartyGuide and QG.PartyGuide.PlanStep then
            member.guideQuest, member.guideKind = QG.PartyGuide.PlanStep(member)
            member.guideQuest = questID(member.guideQuest)
            if member.guideQuest then candidateIDs[member.guideQuest] = true end
        end
    end

    local rows = {}
    for id in pairs(candidateIDs) do
        local peerActive, peerReady, checked, guides = 0, 0, 0, 0
        local details = {}
        local index = type(localLog[id]) == "number" and localLog[id] or nil
        for _, member in ipairs(members) do
            local reported = member.quests and member.quests[id]
            local status, text = progress(reported)
            if not reported and party.PlanNativeProgress(member, index) then
                status, text = "active", "In log · progress unknown"
            end
            if status == "unknown" and party.Status then text = party.Status(member,id,index) end
            if status == "active" then peerActive = peerActive + 1 end
            if status == "ready" then peerReady = peerReady + 1 end
            if status == "check" then checked = checked + 1 end
            if member.guideQuest == id then
                guides = guides + 1
                local verb = member.guideKind == "A" and "pick up" or member.guideKind == "T" and "turn in" or "work on"
                if status == "unknown" then text = "Guide: " .. verb .. " · log progress unknown"
                else text = text .. " · guide: " .. verb end
            end
            details[#details + 1] = { name = member.label, text = text }
        end
        if localLog[id] or peerActive + peerReady + checked + guides > 0 then
            local own, text
            if localLog[id] then own, text = localProgress(id)
            elseif QG.QuestIsFlaggedCompleted(id) then own, text = "completed", "Past completion recorded"
            else own, text = "unknown", party.AbsentState and party.AbsentState(id) == "N" and "Not started" or "Unknown" end
            local active = peerActive + (own == "active" and 1 or 0)
            local ready = peerReady + (own == "ready" and 1 or 0)
            local hasPeerProgress = peerActive + peerReady + checked > 0
            local kind = not hasPeerProgress and (guides > 0 and 5 or 4) or active >= 2 and 1 or active > 0 and 2 or ready > 0 and 3 or 4
            table.insert(details, 1, { name = "You", text = text })
            rows[#rows + 1] = { id = id, kind = kind, active = active, ready = ready, guides = guides,
                inLog = localLog[id] ~= nil, details = details, peerActive = peerActive, peerReady = peerReady }
        end
    end

    table.sort(rows, priority)
    local count = #rows
    local retained = {}
    local data = QG.Data
    for i = 1, math.min(count, LIMIT) do
        local row = rows[i]
        local quest = data and data.GetQuest and data.GetQuest(row.id)
        row.name = plainText(quest and quest.name) or (row.inLog and plainText(QG.QuestTitle(row.id))) or nil
        do
            row.name = row.name or ("Quest " .. row.id)
            local me = row.details[1]
            if not row.inLog and data and quest and data.IsAvailable and data.IsAvailable(quest, true) then
                me.text = me.text .. " · Available to pick up"
                if row.kind > 2 then row.kind = 2 end
                local starter = data.QuestGiverSpot and data.QuestGiverSpot(row.id)
                if starter then
                    setStop(row, starter, "Your pickup")
                end
            end
            retained[#retained + 1] = row
        end
    end
    local route = QG.Route
    local from = #retained > 0 and route and route.Player and route.Player()
    if from then
        local localStops = {}
        for _, row in ipairs(retained) do
            if row.inLog and route.CollectStops then
                for _, stop in ipairs(route.CollectStops(from)) do
                    for _, id in ipairs(stop.quests or {}) do localStops[id] = stop end
                end
                break
            end
        end
        for _, row in ipairs(retained) do
            local stop = localStops[row.id]
            -- A personal turn-in is not the same destination as another
            -- member's unfinished objective. Only use it for turn-in rows.
            if stop and (stop.kind ~= "turnin" or row.kind == 3) then
                setStop(row, stop, stop.kind == "turnin" and "Your turn-in" or "Your objective")
            end
            if row.stop and route.WorldOf and route.Dist then
                local world = route.WorldOf(row.stop.mapID, row.stop.x, row.stop.y)
                if world and (not from.inst or not world.inst or from.inst == world.inst) then
                    row.distance = route.Dist(from, world)
                end
            end
        end
    end
    table.sort(retained, priority)
    return { rows = retained, members = members, hidden = count - #retained }
end

-- Discover a recorded destination for the selected shared quest when
-- there is no personal route stop. Location is a general quest hint, not
-- a diagnosis of which objective a peer needs.
local function locatePeerStop(row)
    if not row or row.stop or row.located then return end
    row.located = true
    local data, route = QG.Data, QG.Route
    if not (data and data.GetQuest) then return end
    local quest = data.GetQuest(row.id)
    local objective = row.peerActive > 0 and data.ObjectiveSpawns
    local turnin = row.peerReady > 0 and row.kind == 3 and data.EntitySpawns
    if not quest or not (objective or turnin) then return end
    local from = route and route.Player and route.Player()
    local bestDistance
    local function choose(spots, label)
        for i, spot in ipairs(spots or {}) do
            if i > 24 then break end
            local candidate = {}
            setStop(candidate, spot, label)
            if candidate.stop then
                local s = candidate.stop
                local world = from and route.WorldOf and route.WorldOf(s.mapID, s.x, s.y)
                local samePlace = world and (not from.inst or not world.inst or from.inst == world.inst)
                local distance = samePlace and route.Dist and route.Dist(from, world) or math.huge
                if not bestDistance or distance < bestDistance then
                    row.stop, bestDistance = s, distance
                end
            end
        end
    end
    if objective then
        for i, step in ipairs(quest.objectives or {}) do
            if i > 12 then break end
            choose(data.ObjectiveSpawns(step), "Quest area")
        end
    elseif turnin then
        for i, finisher in ipairs(quest.finishers or {}) do
            if i > 12 then break end
            choose(data.EntitySpawns(finisher.kind, finisher.id), "Quest turn-in")
        end
    end
end

local function marked(row)
    return row and row.stop and QG.Way and type(QG.Way.Set) == "function"
end

local function setText(label, text) QG.SafeSetText(label, text) end

local function paint()
    local rows = model.rows
    local pages = math.max(1, math.ceil(#rows / PAGE))
    page = math.min(page, pages)
    local offset, selected = (page - 1) * PAGE, nil
    for i, button in ipairs(frame.rows) do
        local row = rows[offset + i]
        button:SetShown(row ~= nil)
        if row then
            if row.id == chosen then selected = row end
            button:SetText((row.id == chosen and "▶  " or "") .. CATEGORY[row.kind] .. "  ·  " .. row.name)
        end
    end
    frame.back:SetEnabled(page > 1)
    frame.next:SetEnabled(page < pages)
    frame.open:SetEnabled(selected ~= nil)
    locatePeerStop(selected)
    frame.way:SetEnabled(marked(selected) and true or false)
    frame.selected = selected
    frame.way:SetText(marked(selected) and selected.stop.label .. " waypoint" or "Set waypoint")
    if #model.members == 0 then
        setText(frame.summary, "Join a party to compare quests and plan together.")
    elseif #rows == 0 then
        setText(frame.summary, "No shared quests or guide steps are known for this party.")
    else
        local summary = string.format("%d quests · page %d of %d", #rows, page, pages)
        if model.hidden > 0 then summary = summary .. " · " .. model.hidden .. " omitted" end
        setText(frame.summary, summary)
    end
    for i, line in ipairs(frame.details) do
        local d = selected and selected.details[i]
        line:SetShown(d ~= nil)
        if d then setText(line, d.name .. "  ·  " .. d.text) end
    end
end

local function refresh(resetPage)
    model = Plan.Build()
    if resetPage then page, chosen = 1, nil end
    if chosen then
        local found
        for i, row in ipairs(model.rows) do
            if row.id == chosen then page, found = math.ceil(i / PAGE), true; break end
        end
        if not found then chosen = nil end
    end
    if not chosen then
        local row = model.rows[(page - 1) * PAGE + 1] or model.rows[1]
        if row then chosen = row.id else page = 1 end
    end
    paint()
end

local function pageBy(delta)
    page = page + delta
    local row = model.rows[(page - 1) * PAGE + 1]
    chosen = row and row.id or nil
    paint()
end

local function build()
    local f = CreateFrame("Frame", "QuestingGatePartyPlan", UIParent)
    f:SetSize(W, H)
    f:SetFrameStrata("DIALOG")
    f:SetPoint("CENTER")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:Hide()
    local deco = QG:Decorate(f, {scale = .34, title = "Party plan", crest = false, titleFont = "QGLogPlaque"})
    deco.plaque:SetWidth(204)
    deco.title:SetWidth(176)
    local close = QG:LitaClose(f, 22, function() f:Hide() end)
    close:SetPoint("TOPRIGHT", -10, -10)

    local header = QG:LitaInset(f)
    header:SetPoint("TOPLEFT", 16, -48)
    header:SetPoint("TOPRIGHT", -16, -48)
    header:SetHeight(75)
    local compass = QG.SafeCreateTexture(header, nil, "ARTWORK")
    compass:SetTexture(QG.MEDIA .. "atlas_compass")
    compass:SetSize(39, 39)
    compass:SetPoint("LEFT", 16, 0)
    f.summary = QG:Label(header, "", "QGLogSection", unpack(GOLD))
    f.summary:SetPoint("TOPLEFT", 67, -17)
    f.summary:SetWidth(W - 116)
    local note = QG:Label(header, "Suggestions use each player’s latest visible progress. Ask when progress is unknown.", "QGLogObjective")
    note:SetPoint("TOPLEFT", f.summary, "BOTTOMLEFT", 0, -5)
    note:SetWidth(W - 115)
    note:SetWordWrap(true)

    local list = QG:LitaInset(f)
    list:SetPoint("TOPLEFT", 16, -135)
    list:SetPoint("TOPRIGHT", -16, -135)
    list:SetHeight(182)
    f.rows = {}
    for i=1, PAGE do
        local index = i
        local b = QG:LitaButton(list, "", W - 66, 24, function()
            local row = model.rows[(page - 1) * PAGE + index]
            if row then chosen = row.id; paint() end
        end)
        b:SetPoint("TOP", 0, -9 - (i - 1) * 27)
        f.rows[i] = b
    end

    local details = QG:LitaInset(f)
    details:SetPoint("TOPLEFT", 16, -327)
    details:SetPoint("TOPRIGHT", -16, -327)
    details:SetHeight(146)
    local title = QG:Label(details, "Quest progress by player", "QGLogSection", unpack(GOLD))
    title:SetPoint("TOPLEFT", 15, -13)
    f.details = {}
    for i=1,5 do
        local l = QG:Label(details, "", "QGLogObjective")
        l:SetPoint("TOPLEFT", 15, -38 - (i - 1) * 18)
        l:SetWidth(W - 96)
        l:SetWordWrap(false)
        f.details[i] = l
    end

    f.back = QG:LitaButton(f, "Back", 75, 25, function() pageBy(-1) end)
    f.back:SetPoint("BOTTOMLEFT", 28, 24)
    f.next = QG:LitaButton(f, "Next", 75, 25, function() pageBy(1) end)
    f.next:SetPoint("LEFT", f.back, "RIGHT", 7, 0)
    local retry = QG:LitaButton(f, "Refresh", 84, 25, function() refresh(false) end)
    retry:SetPoint("LEFT", f.next, "RIGHT", 7, 0)
    f.way = QG:LitaButton(f, "Set waypoint", 174, 25, function()
        local row = frame.selected
        if marked(row) and QG.Way and QG.Way.Set then
            local stop = row.stop
            QG.Way.Set(stop.mapID, stop.x, stop.y, row.name)
        end
    end, "purple")
    f.way:SetPoint("BOTTOMRIGHT", -26, 24)
    f.open = QG:LitaButton(f, "Open quest", 115, 25, function()
        if frame.selected then QG:OpenQuestLog(frame.selected.id) end
    end)
    f.open:SetPoint("RIGHT", f.way, "LEFT", -7, 0)
    if UISpecialFrames then tinsert(UISpecialFrames, f:GetName()) end
    return f
end

function Plan.Toggle()
    if not frame then frame = build() end
    if frame:IsShown() then frame:Hide(); return end
    frame:SetScale(math.max(.1, math.min(1, (UIParent:GetWidth() - 24) / W, (UIParent:GetHeight() - 24) / H)))
    refresh(true)
    frame:Show()
end

local function queueRefresh()
    if pending or not frame or not frame:IsShown() then return end
    pending = true
    QG.SafeAfter(.35, function()
        pending = nil
        if frame:IsShown() then refresh(false) end
    end)
end

QG:On("PARTY_STATUS_CHANGED", queueRefresh)
QG:On("PARTY_QUESTS_CHANGED", queueRefresh)
QG:On("PARTY_GUIDE_CHANGED", queueRefresh)
QG:RegisterEvent("QUEST_LOG_UPDATE", queueRefresh)
QG:RegisterEvent("GROUP_ROSTER_UPDATE", queueRefresh)
QG:On("SETTING_CHANGED", function(key)
    if key == "trackerPartyProgress" or key == "perfPartySync" or key == "partyShowSteps" or key == "*" then queueRefresh() end
end)
