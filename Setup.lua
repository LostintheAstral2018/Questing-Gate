-- Per-character setup. Keep the draft separate until Save.
local _, QG = ...
local S, frame, draft = {}, nil, nil
QG.Setup = S
local pages = {
    {"Quest windows", "Choose which parts of the game interface to replace.",
        {"Quest log (L)", "questLog"}, {"World map (M)", "mapWindowEnabled"},
        {"Quest tracker and item buttons", "tracker", "hideBlizzTracker", "questItems", "trackerTooltip"},
        {"Gold minimap frame", "minimapSkin"}},
    {"Map markers", "Choose the markers you want to see. RareScanner must be installed for its pins.",
        {"Quest givers and turn-ins", "mapAvailableIcons", "mapTurnInIcons", "mapTooltips"},
        {"Objectives and quest areas", "mapObjectiveSpawns", "mapAreaPolygons"},
        {"Minimap quest markers", "mapMinimapIcons"}, {"RareScanner on L and M", "rareScannerLogMap"}},
    {"Leveling", "Open the illustrated guide with /qg book. These options control how it helps you.",
        {"Optimize nearby guide stops", "turnInRoute"}, {"Preview guide steps on L", "guideQuestLog"},
        {"Guide step on the tracker", "guideTracker"}, {"Waypoint arrow", "waypointArrow", "guideArrow"}},
    {"Quest interactions", "Automatic actions require the master switch. Hold Shift to pause. Reward selection stays separate.",
        {"Enable automatic quest actions", "enabled"}, {"Accept quests", "autoAccept"},
        {"Turn in completed quests", "autoTurnIn"}, {"Continue quest dialogue", "skipDialog", "autoContinue"}},
    {"Party quests", "Share only with your current party. Hover a quest in L or the tracker to compare progress.",
        {"Quest tooltips on the tracker", "trackerTooltip"},
        {"Show party progress", "trackerPartyProgress"},
        {"Sync active quests with the party", "perfPartySync"},
        {"Share completion for party quests", "partyQuestHistory"}},
    {"Character history", "Save applies only to this character. You can revisit these choices with /qg setup.",
        {"Recent turn-ins beside Social Diary", "exportSocialDiary"}, {"Adventure recap", "adventureRecap"},
        {"Leveling time and experience", "levelReport"}, {"Questing Gate minimap button", "minimapButton"}},
}
function S.Save(state)
    local db = QuestingGateCharDB
    if not db.useCharacter then
        local copy = {}
        for key in pairs(QG.DEFAULTS) do copy[key] = QG:Get(key) end
        for key, value in pairs(QG:Store()) do copy[key] = value end
        db.settings, db.useCharacter = copy, true
    end
    for key, value in pairs(state.choices) do
        if type(QG.DEFAULTS[key]) == "boolean" then db.settings[key] = value == true end
    end
    db.setupV1 = {done=true, quiet=state.quiet}
    QG:Fire("SETTING_CHANGED", "*")
end
local function paint()
    local page = pages[draft.page]
    local name = UnitName("player") or "Character"
    frame.title:SetText(name .. "    " .. draft.page .. " / " .. #pages .. "    " .. page[1])
    frame.copy:SetText(page[2])
    for i, row in ipairs(frame.rows) do
        local entry = page[i+2]
        local v = draft.choices[entry[2]]
        if v == nil then v = QG:Get(entry[2]) end
        row:SetChecked(v == true)
        row.label:SetText(entry[1])
    end
    frame.back:SetShown(draft.page > 1)
    frame.next:SetText(draft.page == #pages and "Save" or "Continue")
end
local function build()
    local f = CreateFrame("Frame", "QuestingGateSetup", UIParent)
    f:SetSize(492, 416)
    f:SetPoint("CENTER")
    f:SetScale(math.min(1, UIParent:GetWidth()/530, UIParent:GetHeight()/460))
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    QG:Decorate(f, {scale=0.5, title="Questing Gate  •  Character setup", crestSize=78})
    local function label(parent, font, x, y, w)
        local t = parent:CreateFontString(nil, "OVERLAY", font)
        t:SetPoint("TOPLEFT", x, y)
        t:SetWidth(w)
        t:SetJustifyH("LEFT")
        return t
    end
    f.title = label(f,"GameFontNormalLarge",44,-86,408)
    f.copy = label(f,"GameFontHighlight",44,-116,407)
    f.rows = {}
    for i=1,4 do
        local row = QG:LitaCheck(f, 28)
        row:SetPoint("TOPLEFT", 41, -165-(i-1)*39)
        row:SetSize(28,28)
        row:SetHitRectInsets(0,-362,0,0)
        row.label = label(row,"GameFontHighlight",36,-7,355)
        row:SetScript("OnClick", function(self)
            local entry = pages[draft.page][i+2]
            for j=2,#entry do draft.choices[entry[j]] = self:GetChecked() and true or false end
        end)
        f.rows[i] = row
    end
    f.back = QG:LitaButton(f,"Back",105,32,function() draft.page=draft.page-1; paint() end,"black")
    f.back:SetPoint("BOTTOMLEFT",40,44)
    local later = QG:LitaButton(f,"Later",105,32,function() f:Hide() end,"black")
    later:SetPoint("BOTTOM",0,44)
    f.next = QG:LitaButton(f,"Continue",124,32,function()
        if draft.page < #pages then draft.page=draft.page+1; paint()
        else S.Save(draft); f:Hide(); QG:Print("Character settings saved. Type /qg for all options.") end
    end,"gold")
    f.next:SetPoint("BOTTOMRIGHT",-40,44)
    return f
end
function S.Open()
    if InCombatLockdown and InCombatLockdown() then S.waiting=true; return end
    S.waiting=nil
    local state = QuestingGateCharDB.setupV1
    draft = state and not state.done and state or {page=1, choices={}, quiet=state and state.quiet}
    draft.page = math.max(1,math.min(#pages,tonumber(draft.page) or 1))
    draft.choices = type(draft.choices) == "table" and draft.choices or {}
    frame = frame or build()
    paint()
    frame:Show()
end
QG:On("LOGIN",function()
    local state = QuestingGateCharDB.setupV1
    if state and not state.done then S.Open() end
end)
QG:RegisterEvent("PLAYER_REGEN_ENABLED",function() if S.waiting then S.Open() end end)
