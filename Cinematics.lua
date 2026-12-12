-- Questing Gate - Cutscenes: let each movie/cutscene play once, then skip repeats.
-- Experimental: the game may require a real key press to cancel some scenes.
local _, QG = ...

local function sceneKey()
    local mapID = 0
    if C_Map and C_Map.GetBestMapForUnit then
        mapID = QG.SV(C_Map.GetBestMapForUnit("player")) or 0
    end
    local pos
    if mapID ~= 0 and C_Map and C_Map.GetPlayerMapPosition then
        pos = QG.SV(C_Map.GetPlayerMapPosition(mapID, "player"))
    end
    local x, y = 0, 0
    if pos then
        if pos.GetXY then x, y = pos:GetXY()
        else x, y = pos.x or 0, pos.y or 0 end
    end
    local sub = (GetSubZoneText and QG.SV(GetSubZoneText())) or ""
    return string.format("%d:%s:%d:%d", mapID, sub, math.floor((x or 0) * 50), math.floor((y or 0) * 50))
end

local movieGeneration, cinematicGeneration = 0, 0

QG:RegisterEvent("PLAY_MOVIE", function(movieID)
    movieGeneration = movieGeneration + 1
    local generation = movieGeneration
    if not movieID or not QG:Get("skipSeenCutscenes") then return end
    if QuestingGateDB.seenMovies[movieID] and not QG:Paused() then
        local function skipMovie()
            if generation ~= movieGeneration or not QG:Get("skipSeenCutscenes") or QG:Paused() then return end
            if MovieFrame and MovieFrame:IsShown() then
                local ok = pcall(function()
                    if MovieFrame.FinishMovie then MovieFrame:FinishMovie() else MovieFrame:StopMovie(); MovieFrame:Hide() end
                end)
                QG:Print(ok and "skipped a movie you've already seen." or "couldn't skip this movie; press Escape to skip it.")
            end
        end
        if QG.SafeAfter then QG.SafeAfter(0, skipMovie) else skipMovie() end
    else
        QuestingGateDB.seenMovies[movieID] = time()
    end
end)

QG:RegisterEvent("CINEMATIC_STOP", function()
    cinematicGeneration = cinematicGeneration + 1
end)

QG:RegisterEvent("CINEMATIC_START", function()
    cinematicGeneration = cinematicGeneration + 1
    local generation = cinematicGeneration
    if not QG:Get("skipSeenCutscenes") then return end
    local key = sceneKey()
    if QuestingGateDB.seenCinematics[key] and not QG:Paused() then
        local function skipCinematic()
            if generation ~= cinematicGeneration or not QG:Get("skipSeenCutscenes") or QG:Paused() then return end
            local ok = CinematicFrame_CancelCinematic and pcall(CinematicFrame_CancelCinematic)
            if not ok then QG:Print("press Escape to skip this cutscene you've seen.") end
        end
        if QG.SafeAfter then QG.SafeAfter(0.2, skipCinematic) else skipCinematic() end
    else
        QuestingGateDB.seenCinematics[key] = time()
    end
end)
