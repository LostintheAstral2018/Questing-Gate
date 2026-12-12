-- Conservative, read-only review for making room in the quest log.
local _, QG = ...
local Review = {}
QG.CleanupReview = Review

local function plain(value)
    if QG.IsSecret and QG.IsSecret(value) then return nil end
    return value
end

local function hasLink(value)
    if type(value) == "table" then return next(value) ~= nil end
    return value ~= nil and value ~= false and value ~= 0
end

function Review.GuideQuests()
    local set = {}
    local active = QG.ActiveGuide and QG.ActiveGuide.State()
    local route = active and active.route
    if type(route) == "table" then
        if active.source == "legacy" and QG.Guide and QG.Guide.QuestSet then
            return QG.Guide.QuestSet(route)
        end
        for _, step in ipairs(route.steps or {}) do
            local id = tonumber(step.q)
            if id then set[id] = true end
        end
    end
    return set
end

function Review.Candidate(info, guideQuests, lowLevel)
    local d = QG.Data
    local id = tonumber(plain(info.questID))
    if not (lowLevel and id and d and d.indexed and d.chainNextOf and d.chainPrevOf
        and d.chainMapAdditionalNextOf and QG.QuestIsComplete and QG.QuestObjectives) then return false end
    if guideQuests[id] or QG.QuestIsComplete(id) then return false end
    if not (C_QuestLog and C_QuestLog.GetQuestWatchType) then return false end
    local ok, watched = pcall(C_QuestLog.GetQuestWatchType, id)
    if not ok or (QG.IsSecret and QG.IsSecret(watched)) or watched ~= nil then return false end
    local quest = d.GetQuest(id)
    if not quest or d.IsRepeatable(quest) or hasLink(quest.requiredClasses)
        or hasLink(quest.requiredSkill) or hasLink(quest.requiredSpecialization)
        or hasLink(quest.sourceItemId) or hasLink(quest.requiredSourceItems)
        or hasLink(quest.nextQuest) or hasLink(quest.parentQuest)
        or hasLink(quest.preQuestSingle) or hasLink(quest.preQuestGroup)
        or hasLink(quest.childQuests) or hasLink(quest.breadcrumbFor)
        or hasLink(quest.breadcrumbs) or hasLink(d.chainNextOf[id])
        or hasLink(d.chainPrevOf[id]) or hasLink(d.chainMapAdditionalNextOf[id]) then return false end
    local objectives = QG.QuestObjectives(id)
    if type(objectives) ~= "table" or #objectives == 0 then return false end
    for _, objective in ipairs(objectives) do
        local text = plain(objective.text)
        local count = tonumber(plain(objective.numFulfilled))
            or (type(text) == "string" and tonumber((text:match("^(%d+)%s*/%s*[1-9]%d*%s+"))) or nil)
        if plain(objective.finished) ~= false or count ~= 0 then return false end
    end
    return true
end
