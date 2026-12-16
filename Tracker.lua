-- Questing Gate - Luxury tracker: tracked quests grouped by zone, with the game's
-- own quest icons, difficulty colours, type tags and turn-in text.
local _, QG = ...

local PAD, MAX_SHOWN = 24, 100
local function trackerWidth()
    local w = tonumber(QG:Get("trackerWidth")) or 360
    return math.max(260, math.min(460, w))
end
local GUTTER = 26          -- 2.0.0-beta.30: 20px frameless icon, centred on the title
local TRACK_ICON = 20
local OBJ_INDENT = 42      -- beta.33: objectives sit clearly under the title (was 34)
local MARK_X = OBJ_INDENT - 19  -- one 14px column for the dash and the done tick
local QUEST_GAP, OBJ_SPACING, TITLE_GAP = 10, 3, 4
local TOP_OFFSET = 34      -- content starts below the title plaque
local BODY_EDGE, BODY_BOTTOM = 15, 16
local tracker, content, pending = nil, nil, false
local positionPending, dragStopPending = false, false

-- Keep the frame on screen; scroll only its contents. Secure item buttons
-- remain on their existing holder and are laid out only outside combat.
local function scrollLocked()
    return QG._inCombat or (InCombatLockdown and InCombatLockdown())
end
local function layoutVisibleItems()
    if not tracker or not tracker.scroll or scrollLocked() then return end
    local sf = tracker.scroll
    local offset, height = sf:GetVerticalScroll(), sf:GetHeight()
    local visible = {}
    if not (QG.ShouldRaidHide and QG.ShouldRaidHide(false)) then
        for _, e in ipairs(tracker.scrollItems or {}) do
            local y = e.top - offset
            if y >= 0 and y + QG:ItemButtonSize() <= height then
                visible[#visible + 1] = {questID=e.questID, logIndex=e.logIndex, top=y}
            end
        end
    end
    QG:LayoutItemButtons(visible)
end
function QG.TrackerScrollTarget(stops, offset, delta, height)
    local target
    for _, y in ipairs(stops or {}) do
        if delta < 0 and y > offset + 1 then target = y; break end
        if delta > 0 and y < offset - 1 then target = y end
    end
    local step = math.max(42, height - 24)
    if delta < 0 then return math.min(target or offset + 42, offset + step) end
    return math.max(target or 0, offset - step)
end
local function setTrackerScroll(value)
    if not tracker or not tracker.scroll or scrollLocked() then return end
    local sf = tracker.scroll
    local maximum = math.max(0, content:GetHeight() - sf:GetHeight())
    sf.qgLastScroll = math.max(0, math.min(maximum, value))
    sf:SetVerticalScroll(sf.qgLastScroll)
    layoutVisibleItems()
end

local GOLD = QG.COLORS.gold
local GOLD_TEXT = QG.COLORS.goldText or { 1.00, 0.82, 0.00 }
local SILVER = QG.COLORS.silver
local ICE = QG.COLORS.trivial or { 0.82, 0.90, 1.00 }
local DONE_GREEN = { 0.40, 0.88, 0.40 }

-- Small pools so refreshes don't create new objects every time.
local pools = { fs = {}, tex = {}, btn = {}, progress = {} }
local used = { fs = 0, tex = 0, btn = 0, progress = 0 }

local function FS(font)
    used.fs = used.fs + 1
    local f = pools.fs[used.fs]
    if not f then
        f = QG.CreateFontString(content, "OVERLAY", font)
        f:SetJustifyH("LEFT"); f:SetJustifyV("TOP"); f:SetWordWrap(true)
        pools.fs[used.fs] = f
    end
    -- Only apply a named font that actually loaded; a faceless SetFontObject
    -- would clear the stock inherit and the next SetText would throw.
    if font and _G[font] and QG.FontHasFace and QG.FontHasFace(_G[font]) then
        f:SetFontObject(font)
    end
    QG.EnsureFont(f, font)
    f:ClearAllPoints()
    f:SetWidth(0)
    QG.SafeSetText(f, "")
    f:SetJustifyH("LEFT"); f:SetTextColor(1, 1, 1, 1); f:SetAlpha(1)
    if f.SetWordWrap then f:SetWordWrap(true) end
    f:Show()
    return f
end

local function TEX(size)
    used.tex = used.tex + 1
    local t = pools.tex[used.tex]
    if not t then
        t = QG.SafeCreateTexture(content, nil, "OVERLAY")
        pools.tex[used.tex] = t
    end
    -- Forever rejects SetTexture(nil). Clear with a transparent color.
    if QG.SafeSetColorTexture then QG.SafeSetColorTexture(t, 0, 0, 0, 0) elseif t.SetColorTexture then t:SetColorTexture(0, 0, 0, 0) end; t:SetTexCoord(0, 1, 0, 1); t:SetVertexColor(1, 1, 1, 1); t:SetAlpha(1)
    QG.SafeSetDrawLayer(t, "OVERLAY", 0)
    t:SetSize(size, size); t:ClearAllPoints(); t:Show()
    return t
end

-- Numeric objectives get a compact meter on the focused quest only.
-- Read counts from the game's objective, never from estimated drop rates.
local function objectiveProgress(obj)
    local value, total = obj.numFulfilled, obj.numRequired
    if QG.IsSecret and (QG.IsSecret(value) or QG.IsSecret(total)) then value, total = nil, nil end
    if type(value) ~= "number" or type(total) ~= "number" then
        local line = obj.text
        if type(line) ~= "string" or (QG.IsSecret and QG.IsSecret(line)) then return end
        value, total = line:match("^%s*(%d+)%s*/%s*(%d+)")
        if not value then value, total = line:match(":%s*(%d+)%s*/%s*(%d+)%s*$") end
        value, total = tonumber(value), tonumber(total)
    end
    if not value or not total or total <= 1 then return end
    return math.max(0, math.min(value, total)), total
end

local function meterQuest(groups, focused, getObjectives, isComplete)
    local first, count = nil, 0
    for _, group in ipairs(groups) do
        for _, id in ipairs(group.quests) do
            count = count + 1
            if count > MAX_SHOWN then return first end
            if (not first or id == focused) and not isComplete(id) then
                for _, objective in ipairs(getObjectives(id)) do
                    if not objective.finished and objectiveProgress(objective) then
                        if id == focused or not focused then return id end
                        first = id
                        break
                    end
                end
            end
            if id == focused and first then return first end
        end
    end
    return first
end

local function updateProgress(bar, value, total)
    if not value or not total then
        bar:SetValue(0)
        QG.SafeSetText(bar.label, "")
        return
    end
    bar:SetValue(value / total)
    QG.SafeSetText(bar.label, value .. " / " .. total)
end

local function PROGRESS(width)
    used.progress = used.progress + 1
    local bar = pools.progress[used.progress]
    if not bar then
        bar = CreateFrame("StatusBar", nil, content)
        bar:SetMinMaxValues(0, 1)
        bar:SetStatusBarTexture(QG.MEDIA .. "bar_fill")
        local well = QG.SafeCreateTexture(bar, nil, "BACKGROUND")
        QG.SafeSetColorTexture(well, 0.055, 0.039, 0.022, 1)
        well:SetAllPoints(bar)
        local rim = QG:NineSlice(bar, "panel_well", 8, QG.INSET.WELL_CAP, "OVERLAY", 0)
        for _, piece in ipairs(rim) do piece:SetVertexColor(1, 0.86, 0.6) end
        bar.label = QG.CreateFontString(bar, "OVERLAY", "QGFontObjective")
        bar.label:SetPoint("CENTER", 0, 0)
        bar.label:SetTextColor(1, 1, 1)
        pools.progress[used.progress] = bar
    end
    bar:ClearAllPoints()
    bar:SetSize(width, 18)
    bar:Show()
    return bar
end

local function foldedZones()
    local state = QuestingGateCharDB.tracker
    if type(state.zones) ~= "table" then state.zones = {} end
    return state.zones
end
function QG.ToggleTrackerZone(zone)
    if type(zone) ~= "string" or zone == "" then return end
    local folds = foldedZones()
    folds[zone] = not folds[zone] or nil
    QG:RefreshTracker()
end

local function BTN()
    used.btn = used.btn + 1
    local b = pools.btn[used.btn]
    if not b then
        b = CreateFrame("Button", nil, content)
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b:RegisterForDrag("LeftButton")
        local hl = QG.SafeCreateTexture(b, nil, "HIGHLIGHT")
        hl:SetAllPoints()
        QG.NativeHighlight(hl, 0.45)
        b:SetScript("OnDragStart", function() tracker:GetScript("OnDragStart")(tracker) end)
        b:SetScript("OnDragStop", function() tracker:GetScript("OnDragStop")(tracker) end)
        b:SetScript("OnClick", function(self, button)
            if self.zoneKey then
                if button == "LeftButton" then QG.ToggleTrackerZone(self.zoneKey) end
                return
            end
            if button == "RightButton" then
                if IsShiftKeyDown() and self.questID and QG.TomTom and QG.TomTom.Send then
                    QG.TomTom.Send(self.questID)
                    return
                end
                -- beta.33: a quest's own menu; Settings only from the header
                if self.questID and QG.TrackerMenu then return QG.TrackerMenu.Open(self.questID, self) end
                return
            end
            local id = self.questID
            if not id then return end
            -- beta.33: the clicked quest becomes the map's active quest
            if QG.SetActiveQuest and not IsShiftKeyDown() then QG.SetActiveQuest(id) end
            if IsShiftKeyDown() then
                if QG.TrackerMenu then QG.TrackerMenu.StopTracking(id) end
                return
            end
            if QG.OpenQuestLog then return QG:OpenQuestLog(id) end
        end)
        b:SetScript("OnEnter", function(self)
            if not self.questID or not (QG:Get("trackerTooltip") or QG:Get("trackerPartyProgress")) then return end
            local id = self.questID
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            local title = (QG.QuestTitle and QG.QuestTitle(id)) or ("Quest " .. id)
            QG.SafeTooltipSetText(GameTooltip, title, GOLD[1], GOLD[2], GOLD[3])
            if self.qgLevel and self.qgLevel > 0 then
                QG.SafeAddLine(GameTooltip, "Level " .. self.qgLevel, 1, 1, 1)
            end
            if QG.QuestIsComplete and QG.QuestIsComplete(id) then
                QG.SafeAddLine(GameTooltip, READY_TO_TURN_IN or "Ready to turn in", GOLD[1], GOLD[2], GOLD[3])
            else
                local objectives = (QG.QuestObjectives and QG.QuestObjectives(id)) or {}
                for _, obj in ipairs(objectives) do
                    local txt = obj.text or ""
                    if obj.finished then
                        QG.SafeAddLine(GameTooltip, txt, DONE_GREEN[1], DONE_GREEN[2], DONE_GREEN[3])
                    else
                        QG.SafeAddLine(GameTooltip, txt, 1, 1, 1)
                    end
                end
            end
            if self.qgTime and self.qgTime > 0 then
                local sec = math.floor(self.qgTime)
                local m, s = math.floor(sec / 60), sec % 60
                QG.SafeAddLine(GameTooltip, "Time left: " .. string.format("%d:%02d", m, s), GOLD[1], GOLD[2], GOLD[3])
            end
            if QG.Party and QG.Party.AddTooltip then QG.Party.AddTooltip(GameTooltip,id) end
            if QG.Chain then QG.Chain.AddToTooltip(GameTooltip, id) end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        pools.btn[used.btn] = b
    end
    b.questID, b.zoneKey = nil, nil
    b:ClearAllPoints(); b:Show()
    return b
end

local function releaseUnused()
    for k, list in pairs(pools) do
        for i = used[k] + 1, #list do
            local e = list[i]
            e:Hide(); e:ClearAllPoints()
            if e.SetText then QG.SafeSetText(e, "") end
            if k == "btn" then e.questID = nil end
        end
    end
end

-- Use the first atlas that exists on this client, else a classic texture file.
local function setIcon(tex, atlases, fallback)
    for _, a in ipairs(atlases) do
        if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(a) then
            tex:SetAtlas(a)
            return true
        end
    end
    if fallback then tex:SetTexture(fallback); return true end
    return false
end

local ICON_TURNIN = { "QuestTurnin", "Quest-Turnin-Icon" }
local ICON_TURNIN_REPEAT = { "QuestRepeatableTurnin", "QuestTurnin" }
local ICON_PROGRESS = {} -- LITA silver "?" (media\\q_progress) instead of the game's grey one
-- Only map-pin atlases confirmed by C_Texture.GetAtlasInfo at runtime; otherwise
-- no icon is drawn and the (Dungeon)/(Raid) text tag does the job.
local TAG_ICONS = {
    [81] = { "Dungeon" },  -- Dungeon
    [62] = { "Raid" },     -- Raid
    [88] = { "Raid" },
    [89] = { "Raid" },
}

-- Low-level (trivial) quests: metallic ice-silver, never grey. The
-- game's GetQuestDifficultyColor returns a flat grey; we remap it.
local SILVER_TRIVIAL = { 0.82, 0.90, 1.00 }
local function silverIfGrey(r, g, b)
    if r and g and b and math.abs(r - g) < 0.08 and math.abs(g - b) < 0.08 and r < 0.92 then
        return SILVER_TRIVIAL[1], SILVER_TRIVIAL[2], SILVER_TRIVIAL[3]
    end
    return r, g, b
end
local function difficultyColor(level)
    if GetQuestDifficultyColor then
        local ok, c = pcall(GetQuestDifficultyColor, level)
        if ok and type(c) == "table" and c.r then return silverIfGrey(c.r, c.g, c.b) end
    end
    local diff = (level or 0) - QG.SV(UnitLevel("player"))
    if diff >= 5 then return 1, 0.1, 0.1 end
    if diff >= 3 then return 1, 0.5, 0.25 end
    if diff >= -2 then return 1, 0.82, 0 end
    local green = GetQuestGreenRange and GetQuestGreenRange() or 8
    if -diff <= green then return 0.25, 0.75, 0.25 end
    return SILVER_TRIVIAL[1], SILVER_TRIVIAL[2], SILVER_TRIVIAL[3]
end

local function isRepeat(freq)
    local F = Enum.QuestFrequency
    if not freq or freq == 0 then return false end
    if F then return freq == F.Daily or freq == F.Weekly end
    return true
end

local function tagsFor(questID, info)
    local tags, tagIcon = {}, nil
    local ok, ti = pcall(C_QuestLog and C_QuestLog.GetQuestTagInfo, questID)
    if ok and ti then
        if ti.tagName and ti.tagName ~= "" then table.insert(tags, ti.tagName) end
        if ti.isElite then
            local elite = ELITE or "Elite"
            if not (ti.tagName and ti.tagName:find(elite, 1, true)) then table.insert(tags, elite) end
        end
        tagIcon = TAG_ICONS[ti.tagID]
    elseif info and info.suggestedGroup and info.suggestedGroup > 1 then
        table.insert(tags, GROUP or "Group")
        tagIcon = TAG_ICONS[1]
    end
    if info and info.frequency then
        local F = Enum.QuestFrequency
        if F and info.frequency == F.Daily then table.insert(tags, DAILY or "Daily")
        elseif F and info.frequency == F.Weekly then table.insert(tags, WEEKLY or "Weekly") end
    end
    -- 2.0.1: quests that are new in WoW Forever (not in the classic database)
    if QG:Get("markForeverQuests") and QG.Data and QG.Data.IsNewToForever and QG.Data.IsNewToForever(questID) then
        table.insert(tags, QG.FOREVER_TAG or "New in Forever")
    end
    return tags, tagIcon
end

-- Tracked quests (or the whole log if nothing is tracked), grouped by log zone header.
local function gatherQuests()
    local zoneOf, order, infoOf = {}, {}, {}
    local header = ""
    local nEntries = (QG.QuestLogEntryCount and QG.QuestLogEntryCount()) or 0
    for i = 1, nEntries do
        local info = (QG.QuestLogInfo and QG.QuestLogInfo(i)) or nil
        if info then
            if info.isHeader then
                header = info.title or ""
            elseif info.questID and not info.isHidden then
                zoneOf[info.questID] = header
                infoOf[info.questID] = info
                infoOf[info.questID].logIndex = i
                table.insert(order, info.questID)
            end
        end
    end
    -- 1.1.8: tracked quests in quest-log order (same order as the luxury quest log),
    -- not in the order they were tracked.
    local watched, ids = {}, {}
    local nWatch = 0
    if C_QuestLog and C_QuestLog.GetNumQuestWatches then
        nWatch = C_QuestLog.GetNumQuestWatches() or 0
    elseif GetNumQuestWatches then
        nWatch = GetNumQuestWatches() or 0
    end
    nWatch = tonumber(nWatch) or 0
    for i = 1, nWatch do
        local id
        if C_QuestLog and C_QuestLog.GetQuestIDForQuestWatchIndex then
            id = C_QuestLog.GetQuestIDForQuestWatchIndex(i)
        elseif GetQuestIndexForWatch and GetQuestLogQuestID then
            -- Classic: watch index -> log index -> quest ID.
            local qi = GetQuestIndexForWatch(i)
            id = qi and GetQuestLogQuestID(qi)
        end
        if id and infoOf[id] then watched[id] = true end
    end
    if next(watched) then
        for _, id in ipairs(order) do if watched[id] then table.insert(ids, id) end end
    else ids = order end
    local function questDist(id)
        if C_QuestLog and C_QuestLog.GetDistanceSqToQuest then
            local ok, d = pcall(C_QuestLog and C_QuestLog.GetDistanceSqToQuest, id)
            if ok and type(d) == "number" then return d end
        end
        if GetDistanceSqToQuest then
            local info = infoOf[id]
            local idx = info and info.logIndex
            if idx then
                local ok, d = pcall(GetDistanceSqToQuest, idx)
                if ok and type(d) == "number" then return d end
            end
        end
        return 1e12
    end
    local sortMode = QG:Get("trackerSort") or "zone"
    if sortMode == "level" or sortMode == "distance" or sortMode == "complete" then
        table.sort(ids, function(a, b)
            local Less = QG.SafeLess or function(x, y) return x < y end
            local Eq = QG.SafeEqual or function(x, y) return x == y end
            if sortMode == "level" then
                local la = (infoOf[a] and infoOf[a].level) or 0
                local lb = (infoOf[b] and infoOf[b].level) or 0
                if not Eq(la, lb) then return Less(la, lb) end
            elseif sortMode == "distance" then
                local da, db = questDist(a), questDist(b)
                if not Eq(da, db) then return Less(da, db) end
            elseif sortMode == "complete" then
                local ca = QG.QuestIsComplete and QG.QuestIsComplete(a)
                local cb = QG.QuestIsComplete and QG.QuestIsComplete(b)
                if ca and not cb then return true end
                if cb and not ca then return false end
            end
            local ta = (infoOf[a] and infoOf[a].title) or ""
            local tb = (infoOf[b] and infoOf[b].title) or ""
            return Less(ta, tb)
        end)
        return { { zone = "", quests = ids } }, infoOf
    end
    local groups, groupIndex = {}, {}
    for _, id in ipairs(ids) do
        -- Zone text from the client may be secret; never use a secret
        -- as a table key and never compare it raw.
        local z = (QG.Plain and QG.Plain(zoneOf[id])) or (not (QG.IsSecret and QG.IsSecret(zoneOf[id])) and zoneOf[id]) or ""
        if type(z) ~= "string" then z = "" end
        if not groupIndex[z] then
            table.insert(groups, { zone = z, quests = {} })
            groupIndex[z] = #groups
        end
        table.insert(groups[groupIndex[z]].quests, id)
    end
    local here = ""
    if GetRealZoneText then
        local ok, z = QG.SV(pcall(GetRealZoneText))
        if ok then here = (QG.Plain and QG.Plain(z)) or "" end
    end
    table.sort(groups, function(a, b)
        local Eq = QG.SafeEqual or function(x, y) return x == y end
        local Less = QG.SafeLess or function(x, y) return x < y end
        local aHere = Eq(a.zone, here)
        local bHere = Eq(b.zone, here)
        if aHere and not bHere then return true end
        if bHere and not aHere then return false end
        return Less(a.zone, b.zone)
    end)
    return groups, infoOf
end

local function questCount()
    local numQuests = (QG.QuestLogEntryCount and QG.QuestLogEntryCount()) or 0
    -- GetNumQuestLogEntries returns (numEntries, numQuests) when both
    -- exist; QuestLogEntryCount is the entry count. Prefer the second
    -- return when the raw API is present.
    if C_QuestLog and C_QuestLog.GetNumQuestLogEntries then
        local n1, n2 = C_QuestLog.GetNumQuestLogEntries()
        if type(n2) == "number" then numQuests = n2
        elseif type(n1) == "number" then numQuests = n1 end
    end
    local max = (C_QuestLog and C_QuestLog.GetMaxNumQuestsCanAccept and C_QuestLog.GetMaxNumQuestsCanAccept()) or 25
    return numQuests or 0, max or 25
end

local objLines, combatDirty = {}, false
local ZONE_INDENT = 28

-- In combat we never move, hide or resize anything (the secure item buttons live
-- inside the tracker). Only the text and colours of existing lines are updated.
local function lightUpdate()
    combatDirty = true
    for _, e in ipairs(objLines) do
        local objs = (QG.QuestObjectives and QG.QuestObjectives(e.questID)) or {}
        local obj = objs[e.index]
        if obj and e.fs and e.fs.IsShown and e.fs:IsShown() then
            local pre, rest = QG.SplitObjectiveCount(obj.text or "")
            if e.pre and pre then
                QG.SafeSetText(e.pre, pre)
                QG.SafeSetText(e.fs, rest)
            else
                QG.SafeSetText(e.fs, obj.text or "")
            end
            if e.progress then updateProgress(e.progress, objectiveProgress(obj)) end
            if obj.finished then
                e.fs:SetTextColor(DONE_GREEN[1], DONE_GREEN[2], DONE_GREEN[3])
                if e.pre then e.pre:SetTextColor(DONE_GREEN[1], DONE_GREEN[2], DONE_GREEN[3]) end
            end
        end
    end
    QG:CheckItemButtonsInCombat()
end

local sessionUnfold, lastInDungeon = false, false

local function inDungeon()
    if not IsInInstance then return false end
    local inst, kind = IsInInstance()
    return inst and (kind == "party" or kind == "raid") or false
end

local function wantTempFold()
    return QG:Get("foldInInstance") and inDungeon()
end

local function isCollapsed()
    if QuestingGateCharDB.tracker and QuestingGateCharDB.tracker.collapsed then return true end
    if sessionUnfold then return false end
    return wantTempFold()
end

local function questTimeLeft(questID, logIndex, existingTimer)
    local reportedZero
    if C_QuestLog then
        if C_QuestLog.GetTimeLeftSeconds then
            local ok, sec = pcall(C_QuestLog and C_QuestLog.GetTimeLeftSeconds, questID)
            if ok and type(sec) == "number" and sec > 0 then return sec end
            if ok and type(sec) == "number" and sec == 0 then reportedZero = true end
        end
        if C_QuestLog.GetQuestTimeLeftSeconds then
            local ok, sec = pcall(C_QuestLog and C_QuestLog.GetQuestTimeLeftSeconds, questID)
            if ok and type(sec) == "number" and sec > 0 then return sec end
            if ok and type(sec) == "number" and sec == 0 then reportedZero = true end
        end
    end
    -- Some clients accept a log index. We never SelectQuestLogEntry (it has side effects).
    if GetQuestLogTimeLeft and logIndex then
        local ok, sec = pcall(GetQuestLogTimeLeft, logIndex)
        if ok and type(sec) == "number" and sec > 0 then return sec end
        if ok and type(sec) == "number" and sec == 0 then reportedZero = true end
    end
    -- Only a row already known to be timed can display an expired sample.
    if existingTimer and reportedZero then return 0 end
end

local function fmtTime(sec)
    sec = math.max(0, math.floor(sec + 0.5))
    local m, s = math.floor(sec / 60), sec % 60
    if m >= 60 then
        return string.format("%d:%02d:%02d", math.floor(m / 60), m % 60, s)
    end
    return string.format("%d:%02d", m, s)
end

local timerLines = {}

-- Secure item buttons use an independent holder but anchor to tracker rows.
-- Combat changes are visual alpha only. Mouse interaction, frame geometry
-- and Blizzard tracker changes wait until lockdown ends.
local combatFaded = false
local combatDriverDirty = false

local function applyTrackerTransparency()
    if not tracker then return end
    local transparency = tonumber(QG:Get("trackerTransparency")) or 0
    local alpha = combatFaded and 0 or (1 - math.max(0, math.min(80, transparency)) / 100)
    if tracker:GetAlpha() ~= alpha then tracker:SetAlpha(alpha) end
end

local function applyCombatFade(hide)
    if not tracker then return end
    local changed = hide ~= combatFaded
    combatFaded = hide
    applyTrackerTransparency()
    -- Secure item buttons live on a separate holder and keep their existing
    -- visibility and click-safety rules regardless of tracker transparency.
    if changed and QG.SetItemButtonsAlpha then QG:SetItemButtonsAlpha(hide and 0 or 1) end
    -- Anchored secure item buttons can make frame interactions protected.
    -- Fade visually in combat; reconcile mouse state only after lockdown.
    if not scrollLocked() then
        if tracker.EnableMouse then tracker:EnableMouse(not combatFaded) end
        if content and content.EnableMouse then content:EnableMouse(not combatFaded) end
        if tracker.hdrHit then tracker.hdrHit:EnableMouse(not combatFaded) end
    end
end

local function applyCombatHide()
    if not tracker then return end
    -- PLAYER_REGEN_DISABLED fires before InCombatLockdown() turns true,
    -- so the handlers keep QG._inCombat as well.
    local inCombat = QG._inCombat or (InCombatLockdown and InCombatLockdown()) or false
    local on = QG:Get("tracker")
    local fade = on and ((inCombat and QG:Get("foldInCombat")) or (QG.ShouldRaidHide and QG.ShouldRaidHide(inCombat)))
    -- 1.6.2: never call UnregisterStateDriver / RegisterStateDriver.
    -- Those are protected and can fire ADDON_ACTION_FORBIDDEN even out
    -- of combat (and at login) on some clients. Hiding is fade-only.
    combatDriverDirty = inCombat and true or false
    applyCombatFade(fade and true or false)
end
QG.ApplyTrackerFade = function() applyCombatHide() end

local function layoutPlaque(frame, width)
    local d, count, toggle = frame.qgDeco, frame.count, frame.collapse
    if not (d and d.plaque and d.title and count and toggle) then return end
    local plaqueWidth = width - 24
    local plaqueInset = math.ceil(plaqueWidth * 54 / 552)
    local countWidth = math.ceil(count:GetStringWidth() or 0)
    local left = plaqueInset + 14
    local right = plaqueInset + math.max(14, math.ceil(countWidth / 2)) + 4
    local titleLeft, titleRight = left + 17, right + math.ceil(countWidth / 2) + 7
    d.plaque:SetWidth(plaqueWidth)
    d.title:ClearAllPoints()
    d.title:SetPoint("CENTER", d.plaque, "CENTER", (titleLeft - titleRight) / 2, 0)
    d.title:SetWidth(math.max(40, plaqueWidth - titleLeft - titleRight))
    if QG.FitText and QG.FontHasFace and _G.QGFontTitle and QG.FontHasFace(_G.QGFontTitle) then
        d.title:SetFontObject(_G.QGFontTitle)
        d.title._qgBaseSize = nil
        QG.FitText(d.title, d.title:GetWidth(), 13)
    end
    toggle:ClearAllPoints(); toggle:SetPoint("CENTER", d.plaque, "LEFT", left, 0)
    count:ClearAllPoints(); count:SetPoint("CENTER", d.plaque, "RIGHT", -right, 0)
end

local function updateRouteFooter(frame, line)
    local footer, scroll = frame.routeFooter, frame.scroll
    local height = 0
    if line then
        QG.SafeSetText(footer.text, line)
        height = math.max(18, footer.text:GetStringHeight()) + 14
        footer:SetHeight(height)
        footer:Show()
    else
        footer:Hide()
    end
    if frame.routeFooterHeight ~= height then
        frame.routeFooterHeight = height
        scroll:ClearAllPoints()
        scroll:SetPoint("TOPLEFT", frame.qgBody, "TOPLEFT", 14, -12)
        scroll:SetPoint("BOTTOMRIGHT", frame.qgBody, "BOTTOMRIGHT", -29, 12 + height)
    end
    return height
end

local function refresh()
    pending = false
    if not tracker then return end
    if scrollLocked() then lightUpdate(); return end
    combatDirty = false
    wipe(objLines)
    wipe(timerLines)
    if not QG:Get("tracker") then QG:LayoutItemButtons({}); tracker:Hide(); return end
    used.fs, used.tex, used.btn, used.progress = 0, 0, 0, 0

    local n, max = questCount()
    -- build() may have aborted before count/collapse were created
    -- (e.g. a FontString:SetText error on the plaque). Never assume they exist.
    if tracker.count then
        QG.SafeSetText(tracker.count, n .. "/" .. max)
    end
    local collapsed = isCollapsed()
    if tracker.collapse and tracker.collapse.SetState then
        tracker.collapse:SetState(collapsed)
    end
    QG:SetDecoCompact(tracker, collapsed)
    local w = trackerWidth()
    tracker:SetWidth(w)
    layoutPlaque(tracker, w)
    -- beta.33: the inner panel (with its corner knots) is not part of the
    -- collapsed bar; it sat over the title row. Alpha only (fade rule).
    if tracker.qgBody and tracker.qgBody.SetAlpha then tracker.qgBody:SetAlpha(collapsed and 0 or 1) end
    if collapsed then
        QG:LayoutItemButtons({})
        if content then content:Hide() end
        if tracker.scroll then tracker.scroll:Hide() end
        if tracker.routeFooter then tracker.routeFooter:Hide() end
        releaseUnused()
        local d0 = tracker.qgDeco
        if d0 and d0.scale then
            tracker:SetHeight(QG.CompactHeight(d0))
        end
        tracker:Show()
        return
    end
    if not content then
        tracker:Show()
        return
    end
    content:Show()
    tracker.scroll:Show()

    local inner = math.max(1, tracker.scroll:GetWidth())
    local groups, infoOf = gatherQuests()
    local topQuest
    local objectivesByQuest = {}
    local function objectivesFor(id)
        if not objectivesByQuest[id] then
            objectivesByQuest[id] = (QG.QuestObjectives and QG.QuestObjectives(id)) or {}
        end
        return objectivesByQuest[id]
    end
    local progressQuest = meterQuest(groups, QG._activeQuest, objectivesFor, QG.QuestIsComplete)
    local itemList = {}
    local y, shown, headers = 0, 0, 0
    local folds = foldedZones()
    local stops = {0}
    tracker.scrollStops = stops
    for gi, group in ipairs(groups) do
        if shown >= MAX_SHOWN then break end
        if group.zone ~= "" then
            if gi > 1 then y = y + 4 end
            stops[#stops+1] = y
            headers = headers + 1
            local zoneX = math.max(ZONE_INDENT, 45)
            local heading = FS("QGFontSection")
            heading:SetTextColor(GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])
            heading:SetPoint("TOPLEFT", zoneX, -y - 4)
            local zoneTextWidth = math.max(1, inner - zoneX - 25)
            if QG.Ellipsize then QG.Ellipsize(heading, group.zone, zoneTextWidth)
            else QG.SafeSetText(heading, group.zone); heading:SetWidth(zoneTextWidth); heading:SetWordWrap(false) end
            local zoneH = math.max(20, heading:GetStringHeight()) + 8
            local toggle = BTN()
            toggle.zoneKey = group.zone
            toggle:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
            toggle:SetSize(inner, zoneH)
            local sign = FS("QGFontSection")
            sign:SetTextColor(GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])
            sign:SetPoint("CENTER", toggle, "LEFT", 32, 0)
            QG.SafeSetText(sign, folds[group.zone] and "+" or "-")
            local plate = TEX(1)
            plate:SetTexture(QG.MEDIA .. "tracker_zone_plate")
            QG.SafeSetDrawLayer(plate, "BACKGROUND", 0)
            plate:SetPoint("TOPLEFT", 0, -y)
            plate:SetSize(inner, zoneH)
            local left = TEX(1)
            left:SetTexture(QG.MEDIA .. "approved_tracker_zone_left")
            QG.SafeSetDrawLayer(left, "BACKGROUND", 1)
            left:SetPoint("TOPLEFT", 0, -y)
            left:SetSize(23, zoneH)
            local right = TEX(1)
            right:SetTexture(QG.MEDIA .. "approved_tracker_zone_right")
            QG.SafeSetDrawLayer(right, "BACKGROUND", 1)
            right:SetPoint("TOPLEFT", inner - 23, -y)
            right:SetSize(23, zoneH)
            local rule = TEX(1)
            rule:SetTexture(QG.MEDIA .. "gold_divider")
            rule:SetSize(inner, 5)
            rule:SetPoint("TOPLEFT", 0, -y - zoneH + 3)
            y = y + zoneH + 6
        end
        for _, questID in ipairs(folds[group.zone] and {} or group.quests) do
            if shown >= MAX_SHOWN then break end
            shown = shown + 1
            if shown == 1 then topQuest = questID end
            local info = infoOf[questID]
            local logIndex = info.logIndex
            local complete = QG.QuestIsComplete(questID)
            local top = y
            stops[#stops+1] = top

            -- status icon in the gutter (frameless 20px HD glyph)
            local icon = TEX(TRACK_ICON)
            icon:SetPoint("TOPLEFT", -2, -y)
            if complete then
                if not (QG.NativeArt and QG.NativeArt.Set(icon, "turnin")) then
                    icon:SetTexture(QG.MEDIA .. "qicon_complete")
                end
            else
                icon:SetTexture(QG.MEDIA .. "q_progress")
            end

            -- quest item button reserves room at the right of the row
            local hasItem = false
            if QG:Get("questItems") and logIndex and GetQuestLogSpecialItemInfo then
                local link, _, _, showWhenComplete = GetQuestLogSpecialItemInfo(logIndex)
                hasItem = link and (not complete or showWhenComplete) and true or false
            end
            local btnSize = QG:ItemButtonSize()
            local reserve = hasItem and (btnSize + 6) or 0
            if hasItem then table.insert(itemList, { questID = questID, logIndex = logIndex, top = y }) end

            -- title: [level] Name (Tags), difficulty coloured
            local tags, tagIcon = tagsFor(questID, info)
            local title = QG.AsText(info.title or (QG.QuestTitle and QG.QuestTitle(questID)) or ("Quest " .. questID))
            if #tags > 0 then title = title .. " (" .. table.concat(tags, ", ") .. ")" end
            local level = info.level
            local t = FS("QGFontQuest")
            QG.SafeSetText(t, (level and level > 0 and ("[" .. level .. "] ") or "") .. title)
            t:SetTextColor(difficultyColor(info.difficultyLevel or level))
            local titleWidth = math.max(1, inner - GUTTER - reserve - (tagIcon and 20 or 0))
            t:SetWordWrap(true)
            t:SetPoint("TOPLEFT", GUTTER, -y); t:SetWidth(titleWidth)
            if tagIcon then
                local ti = TEX(16)
                if setIcon(ti, tagIcon) then ti:SetPoint("TOPRIGHT", content, "TOPRIGHT", -reserve, -y + 1) else ti:Hide() end
            end
            -- Align with the first line, including wrapped titles.
            local th = (t.GetStringHeight and t:GetStringHeight()) or 14
            icon:ClearAllPoints(); icon:SetPoint("TOPLEFT", 0, -y)
            y = y + math.max(th, TRACK_ICON) + TITLE_GAP

            -- 2.0.0-beta.32: quest experience and level-up / low-level note.
            local xpText, xpCol = nil, nil
            if QG.QuestXP then xpText, xpCol = QG.QuestXP.Line(questID, level) end
            if xpText then
                local xf = FS("QGFontObjective")
                xf:SetTextColor(xpCol[1], xpCol[2], xpCol[3])
                QG.SafeSetText(xf, xpText)
                xf:SetPoint("TOPLEFT", GUTTER, -y); xf:SetWidth(inner - GUTTER - reserve)
                y = y + xf:GetStringHeight() + 2
            end
            -- 2.0.0-beta.37: escort / protect quests (only when known).
            if QG.Escort and QG.Escort.IsEscort(questID) then
                local ef = FS("QGFontObjective")
                ef:SetTextColor(GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])
                QG.SafeSetText(ef, QG.Escort.SHORT)
                ef:SetPoint("TOPLEFT", GUTTER, -y); ef:SetWidth(inner - GUTTER - reserve)
                y = y + ef:GetStringHeight() + 2
            end
            -- 2.0.0-beta.33: party members on this quest ("Also on: Amy 2/5")
            local partyText = QG.Party and QG.Party.Line and QG.Party.Line(questID)
            if partyText then
                local pf = FS("QGFontObjective")
                local pc = QG.Party.COLOR
                pf:SetTextColor(pc[1], pc[2], pc[3])
                QG.SafeSetText(pf, partyText)
                pf:SetPoint("TOPLEFT", GUTTER, -y); pf:SetWidth(inner - GUTTER - reserve)
                y = y + pf:GetStringHeight() + 2
            end

            local timeLeft = QG:Get("questTimers") and questTimeLeft(questID, logIndex) or nil
            if timeLeft then
                local tf = FS("QGFontObjective")
                QG.SafeSetText(tf, fmtTime(timeLeft))
                if timeLeft < 60 then
                    tf:SetTextColor(1, 0.25, 0.22)
                else
                    tf:SetTextColor(GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])
                end
                tf:SetPoint("TOPLEFT", GUTTER, -y); tf:SetWidth(inner - GUTTER - reserve)
                y = y + tf:GetStringHeight() + 2
                table.insert(timerLines, { fs = tf, questID = questID, logIndex = logIndex })
            end

            if complete then
                local r = FS("QGFontObjective")
                r:SetTextColor(GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])
                QG.SafeSetText(r, READY_TO_TURN_IN or "Ready to turn in")
                r:SetPoint("TOPLEFT", GUTTER, -y); r:SetWidth(inner - GUTTER - reserve)
                y = y + r:GetStringHeight() + 2
                local text = logIndex and GetQuestLogCompletionText and GetQuestLogCompletionText(logIndex)
                if text and text ~= "" and not QG:Get("foldFinished") then
                    local c = FS("QGFontObjective")
                    c:SetTextColor(SILVER[1], SILVER[2], SILVER[3])
                    QG.SafeSetText(c, text)
                    c:SetPoint("TOPLEFT", GUTTER, -y); c:SetWidth(inner - GUTTER - reserve)
                    y = y + c:GetStringHeight() + 2
                end
            else
                local objectives = objectivesFor(questID)
                if #objectives == 0 and logIndex and GetQuestLogQuestText then
                    local ok, _, objText = pcall(GetQuestLogQuestText, logIndex)
                    if ok and objText and objText ~= "" then
                        local c = FS("QGFontObjective")
                        c:SetTextColor(SILVER[1], SILVER[2], SILVER[3])
                        QG.SafeSetText(c, objText)
                        c:SetPoint("TOPLEFT", GUTTER, -y); c:SetWidth(inner - GUTTER - reserve)
                        y = y + c:GetStringHeight() + 2
                    end
                end
                local meterAdded
                for oi, obj in ipairs(objectives) do
                    -- "0/15 Name": the count prefix ("0/") is its own string so
                    -- the game font's wide-set "1" can be pulled in (no "0/ 15").
                    local pre, rest, kern = QG.SplitObjectiveCount(obj.text or "")
                    local o = FS("QGFontObjective")
                    local p
                    if pre then
                        p = FS("QGFontObjective")
                        p:SetWordWrap(false); p:SetWidth(0)
                        QG.SafeSetText(p, pre)
                        p:SetPoint("TOPLEFT", OBJ_INDENT, -y)
                        local pw = math.ceil(p:GetStringWidth() or 0)
                        p:SetWidth(pw + 2)
                        QG.SafeSetText(o, rest)
                        o:SetPoint("TOPLEFT", OBJ_INDENT + pw + kern, -y)
                        o:SetWidth(inner - OBJ_INDENT - pw - kern - reserve)
                    else
                        QG.SafeSetText(o, obj.text or "")
                        o:SetPoint("TOPLEFT", OBJ_INDENT, -y); o:SetWidth(inner - OBJ_INDENT - reserve)
                    end
                    local line = { fs = o, pre = p, questID = questID, index = oi }
                    table.insert(objLines, line)
                    if obj.finished then
                        o:SetTextColor(DONE_GREEN[1], DONE_GREEN[2], DONE_GREEN[3])
                        if p then p:SetTextColor(DONE_GREEN[1], DONE_GREEN[2], DONE_GREEN[3]) end
                        local chk = TEX(14)
                        chk:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
                        chk:SetPoint("TOPLEFT", content, "TOPLEFT", MARK_X, -y)
                    else
                        o:SetTextColor(SILVER[1], SILVER[2], SILVER[3])
                        if p then p:SetTextColor(SILVER[1], SILVER[2], SILVER[3]) end
                        local kind = obj.type
                        if QG.IsSecret and QG.IsSecret(kind) then kind = nil end
                        if kind == "item" then
                            local icon = TEX(14)
                            if not (QG.NativeArt and QG.NativeArt.Set(icon,"spawn",nil,"loot")) then
                                icon:SetTexture(QG.MEDIA .. "qicon_loot")
                            end
                            icon:SetPoint("TOPLEFT", content, "TOPLEFT", MARK_X, -y)
                        else
                            local dash = FS("QGFontObjective")
                            dash:SetTextColor(SILVER[1], SILVER[2], SILVER[3])
                            dash:SetJustifyH("CENTER")
                            dash:SetWidth(14)
                            QG.SafeSetText(dash, "-")
                            dash:SetPoint("TOPLEFT", content, "TOPLEFT", MARK_X, -y)
                        end
                    end
                    y = y + math.max(14, o:GetStringHeight()) + OBJ_SPACING
                    if not meterAdded and not obj.finished and questID == progressQuest then
                        local value, total = objectiveProgress(obj)
                        local width = inner - OBJ_INDENT - reserve - 4
                        if value and width >= 45 then
                            local meter = PROGRESS(width)
                            meter:SetPoint("TOPLEFT", OBJ_INDENT, -y - 2)
                            updateProgress(meter, value, total)
                            line.progress, meterAdded = meter, true
                            y = y + 23
                        end
                    end
                end
            end

            if hasItem and (y - top) < btnSize + 2 then y = top + btnSize + 2 end
            local b = BTN()
            b.questID = questID
            b.qgLevel = level or 0
            b.qgTime = timeLeft or 0
            b:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -top)
            b:SetSize(math.max(1, inner - reserve), y - top)
            y = y + QUEST_GAP
        end
    end
    -- 2.0.0-beta.34: optional "Next zone" line under the quests (off by default)
    if shown > 0 and QG:Get("trackerNextHub") and QG.Planner then
        local hub
        for _, h in ipairs(QG.Planner.Hubs()) do if not h.here then hub = h; break end end
        if hub then
            local nf = FS("QGFontObjective")
            nf:SetTextColor(GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])
            QG.SafeSetText(nf, "Next zone: " .. hub.name .. " (" .. hub.count .. (hub.count == 1 and " quest)" or " quests)"))
            nf:SetPoint("TOPLEFT", GUTTER, -y); nf:SetWidth(inner - GUTTER)
            if nf.SetWordWrap then nf:SetWordWrap(false) end
            tracker.nextHub = hub
            y = y + nf:GetStringHeight() + QUEST_GAP
        else
            tracker.nextHub = nil
        end
    else
        tracker.nextHub = nil
    end
    stops[#stops+1] = y
    -- 2.0.5: leveling route step (click: show the route panel)
    local guideLine, guideNote
    if QG.Guide and QG.Guide.TrackerLine then
        guideLine, guideNote = QG.Guide.TrackerLine()
    end
    if not tracker.guideBtn then
        local gb = CreateFrame("Button", nil, content)
        gb:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        local hl = QG.SafeCreateTexture(gb, nil, "HIGHLIGHT"); hl:SetAllPoints()
        if QG.NativeHighlight then QG.NativeHighlight(hl, 0.45) end
        -- 2.0.6: right-click opens the leveling report
        gb:SetScript("OnClick", function(_, button)
            if button == "RightButton" and QG.LevelReport then QG.LevelReport.Toggle()
            elseif QG.ActiveGuide then QG.ActiveGuide.Show() end
        end)
        gb:SetScript("OnEnter", function(self)
            if not GameTooltip or not self.guideNote then return end
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            QG.SafeTooltipSetText(GameTooltip, "Guide note", GOLD[1], GOLD[2], GOLD[3])
            QG.SafeAddLine(GameTooltip, self.guideNote, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        gb:SetScript("OnLeave", function(self)
            if GameTooltip and self.guideNote and
                (not GameTooltip.IsOwned or GameTooltip:IsOwned(self)) then GameTooltip:Hide() end
        end)
        tracker.guideBtn = gb
    end
    tracker.guideBtn.guideNote = guideNote
    if guideLine then
        local book = TEX(18)
        book:SetTexture(QG.MEDIA .. "qicon_note")
        book:SetPoint("TOPLEFT", 1, -y)
        local gf = FS("QGFontObjective")
        gf:SetTextColor(GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])
        QG.SafeSetText(gf, guideNote and "Read guide note" or guideLine)
        gf:SetPoint("TOPLEFT", GUTTER, -y); gf:SetWidth(inner - GUTTER)
        local gh = math.max(18, gf:GetStringHeight())
        if guideNote then
            local underline = TEX(1)
            QG.SafeSetColorTexture(underline, 0.94, 0.72, 0.22, 0.8)
            underline:SetSize(math.min(inner - GUTTER, gf:GetStringWidth()), 1)
            underline:SetPoint("TOPLEFT", GUTTER, -y - gh)
        end
        local gb = tracker.guideBtn
        gb:ClearAllPoints(); gb:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y + 2)
        gb:SetSize(inner, gh + 6); gb:Show()
        y = y + gh + QUEST_GAP
    else
        tracker.guideBtn:Hide()
    end
    tracker.guideLine = guideLine or nil
    -- 2.0.7: what your party members' guides say (they run Questing Gate and share it)
    local PGd = QG.PartyGuide
    local plines = (PGd and PGd.TrackerLines and PGd.TrackerLines()) or {}
    for _, pl in ipairs(plines) do
        local pf = FS("QGFontObjective")
        pf:SetTextColor(0.67, 0.75, 1.00)
        QG.SafeSetText(pf, pl)
        pf:SetPoint("TOPLEFT", GUTTER, -y); pf:SetWidth(inner - GUTTER)
        y = y + pf:GetStringHeight() + 2
    end
    if #plines > 0 then y = y + QUEST_GAP end
    tracker.partyLines = plines
    -- 2.0.0-beta.35: next stop on the turn-in route
    local routeLine = shown > 0 and QG.Route and QG.Route.TrackerLine and QG.Route.TrackerLine()
    tracker.routeLine = routeLine or nil
    local footerHeight = updateRouteFooter(tracker, routeLine)
    -- 2.0.0-beta.35: trainer reminder (left-click: arrow there, right-click: dismiss)
    local trainerLine = QG.Trainer and QG.Trainer.TrackerLine and QG.Trainer.TrackerLine()
    if not tracker.trainerBtn then
        local tb = CreateFrame("Button", nil, content)
        tb:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        local hl = QG.SafeCreateTexture(tb, nil, "HIGHLIGHT"); hl:SetAllPoints()
        if QG.NativeHighlight then QG.NativeHighlight(hl, 0.45) end
        tb:SetScript("OnClick", function(_, button)
            if button == "RightButton" then QG.Trainer.Dismiss(); return end
            local t = QG.Trainer.Nearest()
            if t and t.mapID and QG.Way and QG.Way.Set then QG.Way.Set(t.mapID, t.x, t.y, t.name) end
        end)
        tb:SetScript("OnEnter", function(self)
            if not GameTooltip then return end
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            QG.SafeTooltipSetText(GameTooltip, "New class skills", GOLD[1], GOLD[2], GOLD[3])
            local t = QG.Trainer.Nearest()
            if t then QG.SafeAddLine(GameTooltip, t.name .. (t.zone and (", " .. t.zone) or ""), 1, 1, 1, true) end
            QG.SafeAddLine(GameTooltip, "Click for an arrow there. Right-click to dismiss.", 0.82, 0.90, 1.00, true)
            GameTooltip:Show()
        end)
        tb:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        tracker.trainerBtn = tb
    end
    if shown > 0 and trainerLine then
        local tf = FS("QGFontObjective")
        tf:SetTextColor(GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])
        QG.SafeSetText(tf, trainerLine)
        tf:SetPoint("TOPLEFT", GUTTER, -y); tf:SetWidth(inner - GUTTER)
        local th = tf:GetStringHeight()
        local tb = tracker.trainerBtn
        tb:ClearAllPoints(); tb:SetPoint("TOPLEFT", content, "TOPLEFT", GUTTER - 4, -y + 2)
        tb:SetSize(inner - GUTTER + 8, th + 4); tb:Show()
        y = y + th + QUEST_GAP
    else
        tracker.trainerBtn:Hide()
    end
    tracker.trainerLine = trainerLine or nil
    -- 2.0.0-beta.36: class-quest reminder line (left-click: arrow, right-click: dismiss)
    local classLine = QG.ClassQuests and QG.ClassQuests.TrackerLine and QG.ClassQuests.TrackerLine()
    if not tracker.classBtn then
        local cb = CreateFrame("Button", nil, content)
        cb:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        local hl = QG.SafeCreateTexture(cb, nil, "HIGHLIGHT"); hl:SetAllPoints()
        if QG.NativeHighlight then QG.NativeHighlight(hl, 0.45) end
        cb:SetScript("OnClick", function(_, button)
            if button == "RightButton" then QG.ClassQuests.Dismiss(); return end
            QG.ClassQuests.PointArrow()
        end)
        cb:SetScript("OnEnter", function(self)
            if not GameTooltip then return end
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            QG.SafeTooltipSetText(GameTooltip, "Class quest", GOLD[1], GOLD[2], GOLD[3])
            local qid = QG.ClassQuests.Pending()
            local w = qid and QG.ClassQuests.Where(qid)
            if w and w.text then QG.SafeAddLine(GameTooltip, "Start it with " .. w.text, 1, 1, 1, true) end
            QG.SafeAddLine(GameTooltip, "Click for an arrow there. Right-click to dismiss.", 0.82, 0.90, 1.00, true)
            GameTooltip:Show()
        end)
        cb:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        tracker.classBtn = cb
    end
    if shown > 0 and classLine then
        local cf = FS("QGFontObjective")
        cf:SetTextColor(GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])
        QG.SafeSetText(cf, classLine)
        cf:SetPoint("TOPLEFT", GUTTER, -y); cf:SetWidth(inner - GUTTER)
        local ch = cf:GetStringHeight()
        local cb = tracker.classBtn
        cb:ClearAllPoints(); cb:SetPoint("TOPLEFT", content, "TOPLEFT", GUTTER - 4, -y + 2)
        cb:SetSize(inner - GUTTER + 8, ch + 4); cb:Show()
        y = y + ch + QUEST_GAP
    else
        tracker.classBtn:Hide()
    end
    tracker.classLine = classLine or nil
    -- 2.0.0: soul-shard limit line (warlocks only; nothing deleted without a click + confirm)
    local shardLine = QG.SoulShards and QG.SoulShards.TrackerLine and QG.SoulShards.TrackerLine()
    if not tracker.shardBtn then
        local sb = CreateFrame("Button", nil, content)
        sb:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        local hl = QG.SafeCreateTexture(sb, nil, "HIGHLIGHT"); hl:SetAllPoints()
        if QG.NativeHighlight then QG.NativeHighlight(hl, 0.45) end
        sb:SetScript("OnClick", function(_, button)
            if button == "RightButton" then QG.SoulShards.Dismiss(); return end
            QG.SoulShards.ConfirmDelete()
        end)
        sb:SetScript("OnEnter", function(self)
            if not GameTooltip then return end
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            QG.SafeTooltipSetText(GameTooltip, "Soul shards", GOLD[1], GOLD[2], GOLD[3])
            if QG:Get("soulShardDelete") then
                QG.SafeAddLine(GameTooltip, "Click to delete the extra shards (you will be asked first). Right-click to hide this line.", 0.82, 0.90, 1.00, true)
            else
                QG.SafeAddLine(GameTooltip, "You can delete a few from your bags, or raise the limit in Settings. Right-click to hide this line.", 0.82, 0.90, 1.00, true)
            end
            GameTooltip:Show()
        end)
        sb:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        tracker.shardBtn = sb
    end
    if shown > 0 and shardLine then
        local sf = FS("QGFontObjective")
        sf:SetTextColor(GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])
        QG.SafeSetText(sf, shardLine)
        sf:SetPoint("TOPLEFT", GUTTER, -y); sf:SetWidth(inner - GUTTER)
        local sh = sf:GetStringHeight()
        local sb = tracker.shardBtn
        sb:ClearAllPoints(); sb:SetPoint("TOPLEFT", content, "TOPLEFT", GUTTER - 4, -y + 2)
        sb:SetSize(inner - GUTTER + 8, sh + 4); sb:Show()
        y = y + sh + QUEST_GAP
    else
        tracker.shardBtn:Hide()
    end
    tracker.shardLine = shardLine or nil
    -- 2.0.1: town line while bags are nearly full or repairs are due.
    -- Left-click: arrow to the nearest repair / general goods NPC.
    -- Right-click: hide until the state changes.
    local townLine = QG.Town and QG.Town.TrackerLine and QG.Town.TrackerLine()
    if not tracker.townBtn then
        local tb = CreateFrame("Button", nil, content)
        tb:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        local hl = QG.SafeCreateTexture(tb, nil, "HIGHLIGHT"); hl:SetAllPoints()
        if QG.NativeHighlight then QG.NativeHighlight(hl, 0.45) end
        tb:SetScript("OnClick", function(_, button)
            if button == "RightButton" then QG.Town.Dismiss(); return end
            QG.Town.Arrow()
        end)
        tb:SetScript("OnEnter", function(self)
            if not GameTooltip then return end
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            QG.SafeTooltipSetText(GameTooltip, "Time for town", GOLD[1], GOLD[2], GOLD[3])
            local t = QG.Town.Target and QG.Town.Target()
            if t then QG.SafeAddLine(GameTooltip, "Nearest: " .. t.name .. (t.zone and (", " .. t.zone) or ""), 1, 1, 1) end
            QG.SafeAddLine(GameTooltip, "Click for an arrow there. Right-click to hide this line.", 0.82, 0.90, 1.00, true)
            GameTooltip:Show()
        end)
        tb:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        tracker.townBtn = tb
    end
    if shown > 0 and townLine then
        local tf = FS("QGFontObjective")
        tf:SetTextColor(GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])
        QG.SafeSetText(tf, townLine)
        tf:SetPoint("TOPLEFT", GUTTER, -y); tf:SetWidth(inner - GUTTER)
        local th = tf:GetStringHeight()
        local tb = tracker.townBtn
        tb:ClearAllPoints(); tb:SetPoint("TOPLEFT", content, "TOPLEFT", GUTTER - 4, -y + 2)
        tb:SetSize(inner - GUTTER + 8, th + 4); tb:Show()
        y = y + th + QUEST_GAP
    else
        tracker.townBtn:Hide()
    end
    tracker.townLine = townLine or nil
    -- 2.0.2: profession line while the next rank is ready to train.
    -- Left-click: arrow to the trainer. Right-click: hide until the next rank.
    local profLine = QG.Prof and QG.Prof.TrackerLine and QG.Prof.TrackerLine()
    if not tracker.profBtn then
        local pb = CreateFrame("Button", nil, content)
        pb:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        local hl = QG.SafeCreateTexture(pb, nil, "HIGHLIGHT"); hl:SetAllPoints()
        if QG.NativeHighlight then QG.NativeHighlight(hl, 0.45) end
        pb:SetScript("OnClick", function(_, button)
            if button == "RightButton" then QG.Prof.Dismiss(); return end
            QG.Prof.Arrow()
        end)
        pb:SetScript("OnEnter", function(self)
            if not GameTooltip then return end
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            QG.SafeTooltipSetText(GameTooltip, "Professions", GOLD[1], GOLD[2], GOLD[3])
            for _, l in ipairs(QG.Prof.TooltipLines and QG.Prof.TooltipLines() or {}) do
                QG.SafeAddLine(GameTooltip, l, 1, 1, 1, true)
            end
            QG.SafeAddLine(GameTooltip, "Click for an arrow to the trainer. Right-click to hide this line.", 0.82, 0.90, 1.00, true)
            GameTooltip:Show()
        end)
        pb:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        tracker.profBtn = pb
    end
    if shown > 0 and profLine then
        local pf = FS("QGFontObjective")
        pf:SetTextColor(GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])
        QG.SafeSetText(pf, profLine)
        pf:SetPoint("TOPLEFT", GUTTER, -y); pf:SetWidth(inner - GUTTER)
        local ph = pf:GetStringHeight()
        local pb = tracker.profBtn
        pb:ClearAllPoints(); pb:SetPoint("TOPLEFT", content, "TOPLEFT", GUTTER - 4, -y + 2)
        pb:SetSize(inner - GUTTER + 8, ph + 4); pb:Show()
        y = y + ph + QUEST_GAP
    else
        tracker.profBtn:Hide()
    end
    tracker.profLine = profLine or nil
    -- 2.0.3: "Sold by:" line while you are looking for an item's sellers.
    -- Left-click: arrow to the nearest seller. Right-click: clear the marks.
    local sellLine = QG.Sellers and QG.Sellers.TrackerLine and QG.Sellers.TrackerLine()
    if not tracker.sellBtn then
        local sb2 = CreateFrame("Button", nil, content)
        sb2:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        local hl = QG.SafeCreateTexture(sb2, nil, "HIGHLIGHT"); hl:SetAllPoints()
        if QG.NativeHighlight then QG.NativeHighlight(hl, 0.45) end
        sb2:SetScript("OnClick", function(_, button)
            if button == "RightButton" then QG.Sellers.Clear(); return end
            QG.Sellers.Arrow()
        end)
        sb2:SetScript("OnEnter", function(self)
            if not GameTooltip then return end
            local cur = QG.Sellers.current
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            QG.SafeTooltipSetText(GameTooltip, "Sellers of " .. tostring(cur and cur.name or "it"), GOLD[1], GOLD[2], GOLD[3])
            for i, e in ipairs((cur and cur.list) or {}) do
                if i > 8 then QG.SafeAddLine(GameTooltip, "+" .. (#cur.list - 8) .. " more on the map", 1, 1, 1); break end
                QG.SafeAddLine(GameTooltip, (QG.Sellers.Where(e)), 1, 1, 1)
            end
            QG.SafeAddLine(GameTooltip, "Click for an arrow to the nearest. Right-click to clear the marks.", 0.82, 0.90, 1.00, true)
            GameTooltip:Show()
        end)
        sb2:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        tracker.sellBtn = sb2
    end
    if shown > 0 and sellLine then
        local sf = FS("QGFontObjective")
        sf:SetTextColor(GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])
        QG.SafeSetText(sf, sellLine)
        sf:SetPoint("TOPLEFT", GUTTER, -y); sf:SetWidth(inner - GUTTER)
        local sh2 = sf:GetStringHeight()
        local sb2 = tracker.sellBtn
        sb2:ClearAllPoints(); sb2:SetPoint("TOPLEFT", content, "TOPLEFT", GUTTER - 4, -y + 2)
        sb2:SetSize(inner - GUTTER + 8, sh2 + 4); sb2:Show()
        y = y + sh2 + QUEST_GAP
    else
        tracker.sellBtn:Hide()
    end
    tracker.sellLine = sellLine or nil
    releaseUnused()
    -- beta.33: the top tracked quest is the map's default active quest
    if QG._trackerTopQuest ~= topQuest then
        QG._trackerTopQuest = topQuest
        if not QG._activeQuest then QG:Fire("ACTIVE_QUEST_CHANGED", topQuest) end
    end
    if shown == 0 and headers == 0 then QG:LayoutItemButtons({}); tracker:Hide(); return end
    content:SetHeight(math.max(y, 1))
    local scale = tracker:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local limit = math.max(150, math.min(680, UIParent:GetHeight() * 0.72 / scale))
    local bodySpace = PAD + TOP_OFFSET + (tracker.qgDeco.drop or 0) + BODY_BOTTOM + 20
    tracker:SetHeight(math.min(limit, math.max(150, y + bodySpace + footerHeight)))
    content:SetWidth(math.max(1, tracker.scroll:GetWidth()))
    tracker.scrollItems = itemList
    setTrackerScroll(tracker.scroll:GetVerticalScroll())
    tracker:Show()
    -- Out of combat in a raid (hide-in-raids), park the secure quest-item
    -- buttons properly instead of leaving invisible clickable ones.
    layoutVisibleItems()
end

local lastTrackerRefresh
function QG:RefreshTracker()
    -- When the tracker is switched off and already hidden, skip the
    -- rebuild entirely. QUEST_LOG_UPDATE / BAG_UPDATE_DELAYED used
    -- to queue a 0.15s refresh even with the window gone.
    if tracker and not QG:Get("tracker") and tracker.IsShown and not tracker:IsShown() then
        return
    end
    if pending then return end
    pending = true
    if QG._perf then QG._perf.tracker = (QG._perf.tracker or 0) + 1 end
    -- 2.0.0-beta.31: 0.40s coalesce (was 0.15). QUEST_LOG_UPDATE /
    -- BAG_UPDATE_DELAYED storms used to rebuild the tracker ~6 times
    -- a second; now at most ~2.5, and never while the tracker is off.
    local now = GetTime and GetTime()
    local delay = now and (lastTrackerRefresh and math.max(0, 0.40 - (now - lastTrackerRefresh)) or 0) or 0.40
    QG.SafeAfter(delay, function()
        lastTrackerRefresh = GetTime and GetTime() or nil
        refresh()
    end)
end

-- Always anchor by the top edge so folding/unfolding never moves the header.
local function saveTopLeft()
    local left, top = tracker:GetLeft(), tracker:GetTop()
    if not (left and top) then return end
    tracker:ClearAllPoints()
    tracker:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
    QuestingGateCharDB.tracker.pos = { "TOPLEFT", "BOTTOMLEFT", left, top }
end

-- 2.0.0-beta.33.1: the default spot sits left of the right-side action
-- bars (MultiBarRight / MultiBarLeft) instead of on top of them.
-- Returns the right inset in the tracker's own units.
local function plainNum(v)
    if v == nil or (QG.IsSecret and QG.IsSecret(v)) or type(v) ~= "number" then return nil end
    return v
end
function QG.TrackerDefaultInset()
    local us = plainNum(UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
    local right = plainNum(UIParent and UIParent.GetRight and UIParent:GetRight())
    local px = 90 * us                               -- screen pixels from the right edge
    if right then
        for _, name in ipairs({ "MultiBarRight", "MultiBarLeft" }) do
            local b = _G[name]
            if b and b.IsShown and b:IsShown() and b.GetLeft then
                local ok, l = pcall(b.GetLeft, b)
                l = ok and plainNum(l)
                local bs = plainNum(b.GetEffectiveScale and b:GetEffectiveScale()) or us
                if l then
                    local need = right * us - l * bs + 16 * us
                    if need > px then px = need end
                end
            end
        end
    end
    local ts = plainNum(tracker and tracker.GetEffectiveScale and tracker:GetEffectiveScale()) or us
    return math.floor(px / ts + 0.5)
end

local function applyPosition()
    if scrollLocked() then positionPending = true; return end
    positionPending = false
    tracker:ClearAllPoints()
    local pos = QuestingGateCharDB.tracker.pos
    if pos then
        tracker:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
        if not (pos[1] == "TOPLEFT" and pos[2] == "BOTTOMLEFT") then saveTopLeft() end -- convert old saves
    else
        tracker:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -QG.TrackerDefaultInset(), -260)
    end
end
QG._TrackerApplyPosition = function() if tracker then applyPosition() end end

-- Re-fit the default spot when the right bars are turned on or off.
local barsHooked = false
local function hookRightBars()
    if barsHooked then return end
    barsHooked = true
    local function refit()
        if not tracker or QuestingGateCharDB.tracker.pos then return end
        if scrollLocked() then positionPending = true; return end
        applyPosition()
    end
    for _, name in ipairs({ "MultiBarRight", "MultiBarLeft" }) do
        local b = _G[name]
        if b and b.HookScript then
            pcall(b.HookScript, b, "OnShow", refit)
            pcall(b.HookScript, b, "OnHide", refit)
        end
    end
    QG:RegisterEvent("PLAYER_ENTERING_WORLD", refit)
    QG:RegisterEvent("DISPLAY_SIZE_CHANGED", refit)
end

function QG:ResetTrackerPosition()
    QuestingGateCharDB.tracker.pos = nil
    if tracker then applyPosition(); QG:RefreshTracker() end
    self:Print(scrollLocked() and "tracker position will reset after combat." or "tracker moved back to its default spot.")
end

local function build()
    tracker = CreateFrame("Frame", "QuestingGateTracker", UIParent)
    tracker:SetSize(trackerWidth(), 150)
    tracker:SetFrameStrata("LOW") -- same layer as the game's own tracker
    tracker:SetClampedToScreen(true)
    tracker:SetMovable(true)
    tracker:EnableMouse(true)
    tracker:RegisterForDrag("LeftButton")
    tracker:SetScript("OnDragStart", function(self)
        if not QG:Get("trackerLocked") and not scrollLocked() then self:StartMoving() end
    end)
    tracker:SetScript("OnDragStop", function(self)
        if scrollLocked() then dragStopPending = true; return end
        self:StopMovingOrSizing()
        if QG:Get("trackerLocked") then return end
        saveTopLeft()
        if QG.QuestLogClearOfTracker then QG.QuestLogClearOfTracker() end
        QG:RefreshTracker() -- moves the quest item buttons along
    end)
    tracker:SetScale(QG:Get("trackerScale") or 1)
    applyPosition()
    hookRightBars()
    QG:Decorate(tracker, { scale = 0.38, title = QG.NAME, titleFont = "QGFontTitle", crestSize = 88, alpha = 0.97 })

    local plaque = tracker.qgDeco.plaque
    -- 2.0.0-beta.34: hovering the title bar shows the quest count and,
    -- once there is enough play to tell, the time to the next level.
    -- Passes drags through; right-click keeps opening Settings.
    local hdr = CreateFrame("Frame", nil, tracker)
    hdr:SetPoint("TOPLEFT", plaque, "TOPLEFT", 0, 0)
    hdr:SetPoint("BOTTOMRIGHT", plaque, "BOTTOMRIGHT", 0, 0)
    hdr:SetFrameLevel(tracker:GetFrameLevel() + 3)
    hdr:EnableMouse(true)
    if hdr.RegisterForDrag then hdr:RegisterForDrag("LeftButton") end
    hdr:SetScript("OnDragStart", function() tracker:GetScript("OnDragStart")(tracker) end)
    hdr:SetScript("OnDragStop", function() tracker:GetScript("OnDragStop")(tracker) end)
    hdr:SetScript("OnMouseUp", function(_, button) if button == "RightButton" then QG:ToggleWindow() end end)
    hdr:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        QG.SafeTooltipSetText(GameTooltip, QG.NAME, GOLD[1], GOLD[2], GOLD[3])
        local n, max = questCount()
        QG.SafeAddLine(GameTooltip, n .. " of " .. max .. " quests in your log", 1, 1, 1)
        for _, ln in ipairs((QG.Planner and QG.Planner.LevelLines()) or {}) do
            QG.SafeAddLine(GameTooltip, ln[1], ln[2], ln[3], ln[4], true)
        end
        local hub = tracker.nextHub
        if hub then QG.SafeAddLine(GameTooltip, "Next zone: " .. hub.name, GOLD[1], GOLD[2], GOLD[3], true) end
        QG.SafeAddLine(GameTooltip, "Drag to move. Right-click for settings.", 0.82, 0.90, 1.00, true)
        GameTooltip:Show()
    end)
    hdr:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    tracker.hdrHit = hdr
    tracker.count = QG.CreateFontString(tracker, "OVERLAY", "QGFontSection")
    tracker.count:SetTextColor(GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])
    -- 1.1.8: the +/- and the count sit inside the plaque's box, mirrored left and right,
    -- on the box's own centre line (the box sits 1 unit below the texture centre).
    tracker.count:SetJustifyH("CENTER")

    -- 1.1.5: the LITA gold +/- toggle (same art as the quest log), no stock grey +/- art.
    local col = QG:LitaToggle(tracker, 20)
    col:SetFrameLevel(tracker:GetFrameLevel() + 5)

    col.SetState = function(self, collapsed) self:SetFolded(collapsed) end
    col:SetScript("OnClick", function()
        if InCombatLockdown() then QG:Print("you can fold the tracker after combat."); return end
        -- In a dungeon the tracker is temp-folded; +/- unfolds (or re-folds) for this visit only.
        if wantTempFold() and not (QuestingGateCharDB.tracker and QuestingGateCharDB.tracker.collapsed) then
            sessionUnfold = not sessionUnfold
            QG:RefreshTracker()
            return
        end
        QuestingGateCharDB.tracker.collapsed = not QuestingGateCharDB.tracker.collapsed
        QG:RefreshTracker()
    end)
    tracker.collapse = col

    local drop = tracker.qgDeco.drop or 0
    local body = (QG.LitaInset and QG:LitaInset(tracker, nil, {cw = 25})) or CreateFrame("Frame", nil, tracker)
    body:SetPoint("TOPLEFT", BODY_EDGE, -PAD - TOP_OFFSET - drop + 4)
    body:SetPoint("BOTTOMRIGHT", -BODY_EDGE, BODY_BOTTOM)
    if body.stone then body.stone:SetAlpha(0.35) end
    tracker.qgBody = body
    local route = CreateFrame("Frame", nil, body)
    route:SetPoint("BOTTOMLEFT", body, "BOTTOMLEFT", 14, 12)
    route:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", -29, 12)
    route:SetHeight(32)
    local rule = QG.SafeCreateTexture(route, nil, "ARTWORK")
    rule:SetTexture(QG.MEDIA .. "gold_divider")
    rule:SetPoint("TOPLEFT"); rule:SetPoint("TOPRIGHT"); rule:SetHeight(4)
    local pin = QG.SafeCreateTexture(route, nil, "ARTWORK")
    pin:SetTexture(QG.MEDIA .. "tracker_route_pin")
    pin:SetSize(17, 17); pin:SetPoint("TOPLEFT", 1, -8)
    route.text = QG.CreateFontString(route, "OVERLAY", "QGFontObjective")
    route.text:SetPoint("TOPLEFT", GUTTER, -8); route.text:SetPoint("TOPRIGHT", -2, -8)
    route.text:SetJustifyH("LEFT")
    route.text:SetTextColor(1, 1, 1)
    route.text:SetWordWrap(true)
    if route.text.SetMaxLines then route.text:SetMaxLines(2) end
    route:Hide()
    tracker.routeFooter = route
    local sf = CreateFrame("ScrollFrame", "QuestingGateTrackerScroll", body, "UIPanelScrollFrameTemplate")
    sf:SetPoint("TOPLEFT", 14, -12)
    sf:SetPoint("BOTTOMRIGHT", -29, 12)
    tracker.scroll = sf
    if QG.LitaScrollBar then QG:LitaScrollBar(sf) end
    QG.trackerItemAnchor = sf
    content = CreateFrame("Frame", nil, sf)
    QG.trackerContent = content
    content:SetSize(math.max(1, sf:GetWidth()), 1)
    sf:SetScrollChild(content)
    sf:EnableMouseWheel(true)
    sf:SetScript("OnMouseWheel", function(self, delta)
        local offset = self:GetVerticalScroll()
        local nextRow = QG.TrackerScrollTarget(tracker.scrollStops, offset, delta, self:GetHeight())
        setTrackerScroll(nextRow)
    end)
    local templateVerticalScroll = sf:GetScript("OnVerticalScroll")
    sf:SetScript("OnVerticalScroll", function(self, offset)
        -- Never try to undo a scroll by moving an anchored secure button in
        -- combat. Wheel/scrollbar input is gated; reconcile after combat.
        if scrollLocked() or self.qgHandlingScroll then return end
        self.qgHandlingScroll = true
        local ok, err = true, nil
        if templateVerticalScroll then ok, err = pcall(templateVerticalScroll, self, offset) end
        self.qgHandlingScroll = nil
        if not ok then error(err) end
        self.qgLastScroll = offset
        layoutVisibleItems()
    end)
    -- The item buttons cannot move in combat; keep the list aligned with them.
    QG:RegisterEvent("PLAYER_REGEN_DISABLED", function()
        if sf.ScrollBar then sf.ScrollBar:Disable() end
    end)
    QG:RegisterEvent("PLAYER_REGEN_ENABLED", function()
        if sf.ScrollBar then sf.ScrollBar:Enable() end
        setTrackerScroll(sf.qgLastScroll or sf:GetVerticalScroll())
    end)
    tracker:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" then QG:ToggleWindow() end
    end)
    tracker:Hide()
end

------------------------------------------------------------------------
-- Hiding the game's own objective tracker while ours is on.
------------------------------------------------------------------------
local hiddenParent = CreateFrame("Frame")
hiddenParent:Hide()
local blizzHidden, hooked, waitingForCombat = false, false, false

local function shouldHide()
    return QG:Get("tracker") and QG:Get("hideBlizzTracker")
end

-- 1.6.2: never SetParent / Show / Hide Blizzard tracker frames — that
-- is a protected action on some clients, including at login. Fade them
-- with SetAlpha and mouse state outside combat. During combat defer both.
local function fadeBlizz(frame, hide)
    if not frame then return end
    if scrollLocked() then waitingForCombat = true; return end
    if frame.SetAlpha then frame:SetAlpha(hide and 0 or 1) end
    if hide and frame.EnableMouse then frame:EnableMouse(false) end
    if not hide and frame.EnableMouse then frame:EnableMouse(true) end
end

function QG:ApplyBlizzardTracker()
    if scrollLocked() then waitingForCombat = true; return end
    local hide = shouldHide() and true or false
    blizzHidden = hide
    local names = { "ObjectiveTrackerFrame", "QuestWatchFrame", "WatchFrame", "QuestTimerFrame", "QuestObjectiveTracker" }
    for _, name in ipairs(names) do
        local f = _G[name]
        if f then
            fadeBlizz(f, hide)
            if not f._qgFadeHooked and f.HookScript then
                f._qgFadeHooked = true
                f:HookScript("OnShow", function(self)
                    if blizzHidden then fadeBlizz(self, true) end
                end)
            end
        end
    end
end

QG:RegisterEvent("PLAYER_REGEN_DISABLED", function()
    QG._inCombat = true
    applyCombatHide()
end)
QG:RegisterEvent("PLAYER_REGEN_ENABLED", function()
    QG._inCombat = false
    if tracker and dragStopPending then
        dragStopPending = false
        tracker:StopMovingOrSizing()
        if not positionPending and not QG:Get("trackerLocked") then saveTopLeft() end
        combatDirty = true
    end
    if tracker and positionPending then applyPosition(); combatDirty = true end
    local was = combatFaded
    applyCombatHide()
    if was ~= combatFaded then combatDirty = true end
    if combatDirty and tracker then
        tracker:SetScale(QG:Get("trackerScale") or 1)
        QG:RefreshTracker()
    end
    if waitingForCombat then
        waitingForCombat = false
        QG:ApplyBlizzardTracker()
    end
end)
for _, ev in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "EDIT_MODE_LAYOUTS_UPDATED" }) do
    QG:RegisterEvent(ev, function() QG.SafeAfter(0.5, function() QG:ApplyBlizzardTracker() end) end)
end
QG:RegisterEvent("ADDON_LOADED", function(name)
    if name == "Blizzard_ObjectiveTracker" then QG:ApplyBlizzardTracker() end
end)

QG:On("LOGIN", function()
    build()
    applyCombatHide()
    QG:RefreshTracker()
    QG:ApplyBlizzardTracker()
    -- Timed-quest countdown: update the numbers once a second without a full rebuild.
    local acc = 0
    local ticker = CreateFrame("Frame", nil, tracker)
    ticker:SetScript("OnUpdate", QG.GuardOnUpdate("Tracker.lua:1308", function(_, el)
        if not QG:Get("questTimers") or #timerLines == 0 then return end
        acc = acc + el
        if acc < 1 then return end
        acc = 0
        for _, e in ipairs(timerLines) do
            local sec = questTimeLeft(e.questID, e.logIndex, true)
            if sec and e.fs and e.fs.SetText then
                QG.SafeSetText(e.fs, fmtTime(sec))
                if sec < 60 then e.fs:SetTextColor(1, 0.25, 0.22)
                else e.fs:SetTextColor(GOLD[1], GOLD[2], GOLD[3]) end
            end
        end
    end))
end)
QG:On("TEXT_SCALED", function() QG:RefreshTracker() end)
QG:On("ACTIVE_QUEST_CHANGED", function() if tracker then QG:RefreshTracker() end end)
QG:On("SETTING_CHANGED", function(key)
    if not tracker then return end
    if key == "trackerTransparency" then
        applyTrackerTransparency()
        return
    end
    applyCombatHide()
    if key == "tracker" or key == "hideBlizzTracker" or key == "*" then QG:ApplyBlizzardTracker() end
    if scrollLocked() then combatDirty = true; return end
    if key == "trackerScale" or key == "trackerWidth" or key == "*" then
        -- keep the top-left corner where it is on screen while resizing
        local l, t, e = tracker:GetLeft(), tracker:GetTop(), tracker:GetEffectiveScale()
        tracker:SetScale(QG:Get("trackerScale") or 1)
        if l and t and QuestingGateCharDB.tracker.pos then
            local ne = tracker:GetEffectiveScale()
            tracker:ClearAllPoints()
            tracker:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l * e / ne, t * e / ne)
            QuestingGateCharDB.tracker.pos = { "TOPLEFT", "BOTTOMLEFT", l * e / ne, t * e / ne }
        end
    end
    QG:RefreshTracker()
end)
for _, ev in ipairs({ "QUEST_LOG_UPDATE", "QUEST_WATCH_LIST_CHANGED", "QUEST_ACCEPTED", "QUEST_REMOVED", "PLAYER_ENTERING_WORLD", "PLAYER_LEVEL_UP", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED", "BAG_UPDATE_DELAYED" }) do
    QG:RegisterEvent(ev, function() QG:RefreshTracker() end)
end

-- 2.0.0-beta.13: auto-track removed. Forever already puts a newly
-- accepted quest on the game's tracker (C_QuestLog watches). Our
-- tracker follows those watches (and shows the whole log if none
-- are watched). The manual Track / Untrack buttons in the quest
-- log still call AddQuestWatch / RemoveQuestWatch.

-- 2.0.0-beta.32: hide-in-raids follows zone and group changes.
for _, ev in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "GROUP_ROSTER_UPDATE" }) do
    QG:RegisterEvent(ev, function()
        local was = combatFaded
        applyCombatHide()
        if was ~= combatFaded and not (InCombatLockdown and InCombatLockdown()) then QG:RefreshTracker() end
    end)
end

-- Leaving a dungeon clears the "unfolded for this visit" flag.
QG:RegisterEvent("PLAYER_ENTERING_WORLD", function()
    local now = inDungeon()
    if lastInDungeon and not now then sessionUnfold = false end
    lastInDungeon = now
end)

-- Shared with the quest log.
QG.QU = {
    setIcon = setIcon, difficultyColor = difficultyColor, isRepeat = isRepeat,
    tagsFor = tagsFor, questCount = questCount,
    ICON_TURNIN = ICON_TURNIN, ICON_TURNIN_REPEAT = ICON_TURNIN_REPEAT, ICON_PROGRESS = ICON_PROGRESS,
}
