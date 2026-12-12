-- Read-only next steps based on this quest's game state and recorded data.
local _, QG = ...
local Help = {}
QG.QuestHelp = Help

local function number(v)
    return tonumber(QG.Plain(v))
end

local function hasEntries(v)
    return type(v) == "table" and next(v) ~= nil
end

local function turnInHint(data, quest)
    local names, seen = {}, {}
    for _, entry in ipairs(quest and quest.finishers or {}) do
        local getter = entry.kind == "npc" and data.GetNpc
            or entry.kind == "object" and data.GetObject
        local record = getter and getter(entry.id)
        local name = record and QG.AsText(record.name)
        if name and name ~= "" and not seen[name] then
            names[#names + 1], seen[name] = name, true
            if #names >= 3 then break end
        end
    end
    if #names > 0 then return "Recorded turn-in: " .. table.concat(names, ", ") .. "." end
    return "Use the turn-in marker, when shown, or check the quest's completion text for where to go."
end

function Help.Check(id, inLog)
    local data = QG.Data
    local quest = data and data.GetQuest and data.GetQuest(id)
    if not inLog then
        if QG.QuestIsFlaggedCompleted(id) and not (quest and data.IsRepeatable and data.IsRepeatable(quest)) then
            return "The game records this quest as completed."
        end
        if not quest then return "No quest database entry is available. Check the quest giver in-game." end
        local minimum = number(quest.requiredLevel)
        local maximum = number(quest.requiredMaxLevel)
        local level = number(UnitLevel and UnitLevel("player"))
        if minimum and level and level < minimum then return "Reach level " .. minimum .. " to meet the recorded minimum level." end
        if maximum and maximum > 0 and level and level > maximum then return "This character is past the recorded level limit of " .. maximum .. "." end
        if data.GuideQuestEligible and data.GuideQuestEligible(quest, true) == false then
            return "The recorded class, race, or faction requirements do not match this character."
        end
        if data.IsAvailable and data.IsAvailable(quest, true) then
            local starter = data.QuestGiverSpot and data.QuestGiverSpot(id)
            local name = starter and QG.AsText(starter.name)
            return name and name ~= "" and ("Check the offer with " .. name .. ".")
                or "The database lists this quest as available. Check its starter in-game."
        end
        if hasEntries(quest.preQuestSingle) or hasEntries(quest.preQuestGroup) or number(quest.parentQuest) and number(quest.parentQuest) > 0 then
            return "This quest has recorded prerequisite links. Check the quest chain for earlier quests and their status."
        end
        return "The database cannot tell why this quest is unavailable. Check the giver and the quest instructions in-game."
    end
    if QG.QuestIsComplete(id) then return "Ready to turn in. " .. turnInHint(data, quest) end
    local nextObjective
    for _, objective in ipairs(QG.QuestObjectives(id)) do
        if QG.Plain(objective.finished) == false then
            nextObjective = QG.AsText(objective.text)
            if nextObjective and nextObjective ~= "" then break end
        end
    end
    local step = nextObjective and nextObjective ~= "" and ("First unfinished objective: " .. nextObjective .. ". ") or ""
    if QG.Escort and QG.Escort.IsEscort(id) then
        return step .. "If the escort stopped, check whether the NPC is still alive and nearby. Read the quest instructions before restarting."
    end
    if nextObjective and nextObjective ~= "" then
        return step .. "Use the quest's objective marks when shown, and check the instructions for any quest item or special location."
    end
    return "The game hasn't reported this quest ready to turn in. Check its instructions for a final interaction or quest item."
end
