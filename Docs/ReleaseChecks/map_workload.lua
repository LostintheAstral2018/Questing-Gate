-- Production pin renderers and provider. Only game globals and map data are simulated.
local root = ...
local listeners, handlers, timers, tickers = {}, {}, {}, {}
local nextTime = 100
local function after(delay, fn) timers[#timers + 1] = { delay = delay, fn = fn } end
local function flush()
    local iterations = 0
    while #timers > 0 do
        iterations = iterations + 1
        assert(iterations < 3000, "unbounded timer loop")
        local batch = timers
        timers = {}
        for _, item in ipairs(batch) do
            nextTime = nextTime + item.delay
            item.fn()
        end
    end
end
GetTime = function() return nextTime end
C_Timer = { After = after, NewTicker = function(_, fn) tickers[#tickers + 1] = fn end }
local settings = {
    useOwnDataOnly = true, mapShowAllQuests = true, mapMinimapIcons = true,
    mapWorldMapIcons = true, mapObjectiveSpawns = true, mapAreaPolygons = true,
}
local opened = true
local qg = { COLORS = {}, MEDIA = "", _perf = {}, _trackerTopQuest = 11 }
function qg:Get(key) return settings[key] end
function qg:On(event, fn)
    listeners[event] = listeners[event] or {}
    table.insert(listeners[event], fn)
end
function qg:RegisterEvent(event, fn)
    handlers[event] = handlers[event] or {}
    table.insert(handlers[event], fn)
end
function qg:Fire(event, ...)
    for _, fn in ipairs(listeners[event] or {}) do fn(...) end
end
local function gameEvent(event, ...)
    for _, fn in ipairs(handlers[event] or {}) do fn(...) end
end
qg.Plain = function(value) return value end
qg.SV = function(...) return ... end
qg.MapCanvasShown = function() return opened end
qg.GuardTicker = function(_, fn) return fn end
qg.GuardOnUpdate = qg.GuardTicker
qg.SafeAfter = after
local nilMethod = function() end
local buttons = {}
local geometry = function(x, y) return x > .1 and x < .3 and y > .2 and y < .4 and 11 or nil end
local methods = {
    GetSize = function() return 768, 512 end,
    GetWidth = function(self) return self.width or 768 end,
    GetHeight = function(self) return self.height or 512 end,
    SetSize = function(self, width, height) self.width, self.height = width, height end,
    GetFrameLevel = function() return 10 end,
    GetFrameStrata = function() return "MEDIUM" end,
    GetEffectiveScale = function() return 1 end,
    ClearAllPoints = function(self) self.point = nil end,
    SetPoint = function(self, ...) self.point = { ... } end,
    SetScript = function(self, script, fn) self[script] = fn end,
    UpdateMouseOverTooltip = function(_, x, y) return geometry(x, y) end,
    Show = function(self) self.visible = true end,
    Hide = function(self) self.visible = false end,
    IsVisible = function(self) return self.visible end,
}
for _, name in ipairs({
    "SetParent","SetAllPoints","SetFrameLevel","SetFrameStrata","SetAlpha",
    "EnableMouse","EnableMouseClicks","EnableMerging","EnableSmoothing","SetMapID","DrawNone","DrawBlob",
    "SetBlendMode","SetTexture","SetTexCoord","SetVertexColor","SetTextColor","RegisterForClicks",
}) do methods[name] = nilMethod end
CreateFrame = function(kind, _, parent)
    local frame = setmetatable({ visible = true, parent = parent }, { __index = methods })
    if kind == "Button" then buttons[#buttons + 1] = frame end
    return frame
end
qg.SafeCreateTexture = function() return CreateFrame("Texture") end
qg.CreateFontString = function() return CreateFrame("FontString") end
qg.SafeSetText = nilMethod
UIParent = CreateFrame("Frame")
Minimap = CreateFrame("Frame")
local art, layer, mapID = CreateFrame("Frame"), CreateFrame("Frame"), 1
local legacySync, legacyCovered
qg.LogMap = {
    GetArt = function() return art, layer end, GetArtRect = function() return art, 768, 512 end,
    GetMapID = function() return mapID end,
    RefreshPins = function(_, silent)
        if silent then
            legacySync = (legacySync or 0) + 1
            local icons = qg.MapIcons
            legacyCovered = icons.nativeAreaMapID == mapID and icons.nativeAreaQuestIDs and icons.nativeAreaQuestIDs[11]
        else
            qg:Fire("LOG_PINS_REFRESHED", mapID)
        end
    end,
}
local objectiveQueries, objectiveProgress, watched = 0, 0, true
C_QuestLog = {
    GetQuestObjectives = function()
        objectiveQueries = objectiveQueries + 1
        return {{ numFulfilled = objectiveProgress, finished = false }}
    end,
    GetQuestWatchType = function() if watched then return 1 end end,
    GetLogIndexForQuestID = function(id) return id == 11 and 1 or nil end,
}
qg.QuestLogIds = function() return { 11 } end
C_Map = {
    GetBestMapForUnit = function() return mapID end,
    GetMapInfo = function() return { mapType = 3 } end,
    GetPlayerMapPosition = function() return { GetXY = function() return .6, .7 end } end,
    GetMapWorldSize = function() return 1000, 1000 end,
}
assert(loadfile(root .. "/Provider.lua"))("QuestingGate", qg)
local d = qg.Data
d.AvailablePins, d.TurnInPins = function() return {} end, function() return {} end
local minimapHasPin = false
d.ObjectivePins = function(id, minimap)
    if (minimap and not minimapHasPin) or (settings.mapHideUntracked and not d.IsQuestTracked(11)) then return {} end
    return {{ kind = "spawn", questId = 11, x = .6, y = .7, mapID = id }}
end
QuestingGate = qg
assert(loadfile(root .. "/QuestBlob.lua"))("QuestingGate", qg)
assert(loadfile(root .. "/NativeAreas.lua"))("QuestingGate", qg)
assert(loadfile(root .. "/MapIcons.lua"))("QuestingGate", qg)

local passed, failed = 0, 0
local function check(ok, label, observed)
    if ok then passed = passed + 1; return end
    failed = failed + 1
    print("FAIL: " .. label .. (observed == nil and "" or " (observed " .. tostring(observed) .. ")"))
end

qg.MapIcons:RefreshLog()
local firstLogQueries = objectiveQueries
check(firstLogQueries == 2, "canvas reads each objective once for pin collection and once to test native area eligibility", firstLogQueries)
check(buttons[1].qgEntry.questId == 11 and not buttons[1].qgEntry.nativeArea, "initial database marks stay visible while sampling")
flush()
check(buttons[1].qgEntry.nativeArea and math.abs(buttons[1].qgEntry.x - .2) < .02,
    "native completion replaces drawn fallback with a marker centered on the sampled area")

check(legacySync == 1 and legacyCovered, "native area repaint informs the legacy point layer of covered quests")
local detailOptions
qg.OpenQuestLog = function(_, _, options) detailOptions = options end
buttons[1]:OnClick("LeftButton")
check(detailOptions and detailOptions.keepMap, "L marker opens quest details without changing the map area")
settings.mapObjectiveSpawns = false
qg:Fire("SETTING_CHANGED", "mapObjectiveSpawns")
check(legacySync == 2 and not legacyCovered, "removing the native areas tells the legacy layer to recompute its pins")
settings.mapObjectiveSpawns = true
qg:Fire("SETTING_CHANGED", "mapObjectiveSpawns")
flush()
Minimap:Hide()
qg.MapIcons:RefreshMinimap()
Minimap:Show()

objectiveQueries = 0
qg.MapIcons:RefreshMinimap()
local firstMinimapQueries = objectiveQueries
check(firstMinimapQueries == 1, "one minimap rebuild reads each quest's objective state once", firstMinimapQueries)
local previousBuilds = qg._perf.mm
qg.MapIcons:RefreshMinimap()
check(qg._perf.mm == previousBuilds, "stationary unchanged minimap does not rebuild")
minimapHasPin = true
qg:Fire("SETTING_CHANGED", "mapMinimapIcons")
local minimapPin = buttons[#buttons]
assert(minimapPin._qgMinimap and minimapPin.visible, "expected a visible minimap pin")
previousBuilds = qg._perf.mm
Minimap:Hide()
qg.MapIcons.MinimapMoverTick(nil, .02)
assert(not minimapPin.visible, "expected the pin to hide with the minimap")
Minimap:Show()
qg.MapIcons:RefreshMinimap()
check(minimapPin.visible and qg._perf.mm == previousBuilds + 1, "minimap pins return after a brief hide between full refreshes")
previousBuilds = qg._perf.mm
objectiveProgress = 1
qg.MapIcons:RefreshMinimap()
check(qg._perf.mm == previousBuilds + 1, "a change in objective progress still rebuilds markers")
mapID = 2
gameEvent("ZONE_CHANGED_NEW_AREA")
qg.MapIcons:RefreshMinimap()
check(qg._perf.mm == previousBuilds + 2, "zone change still rebuilds minimap markers")
flush()

settings.mapHideUntracked = true
qg:Fire("SETTING_CHANGED", "mapHideUntracked")
flush()
check(qg.MapIcons.logCount == 1, "tracked objective is still drawn with the watch filter")
watched = false
gameEvent("QUEST_WATCH_LIST_CHANGED")
flush()
check(qg.MapIcons.logCount == 0, "watch-only change drops the untracked objective")

gameEvent("QUEST_ACCEPTED", 2, 19)
gameEvent("QUEST_LOG_UPDATE")
local pendingCount = d.LogStamp()
check(d.InLog(19) and pendingCount == 2, "confirmed pickup reaches marker data before the log supplies the new row")
gameEvent("QUEST_REMOVED", 19)
check(not d.InLog(19) and d.LogStamp() == 1, "removing a pending pickup clears it from marker data")
gameEvent("QUEST_TURNED_IN", 11)
check(d.LogStamp() == 0, "confirmed turn-in drops a stale quest row from marker data")
gameEvent("QUEST_ACCEPTED", 1, 11)
check(d.LogStamp() == 1, "picking up a repeatable quest restores it without duplicating the log row")

-- The native world map uses a separate draw path and must refresh on reopen.
opened = false
settings.mapMinimapIcons = false
WorldMapFrame = CreateFrame("Frame")
WorldMapFrame.GetMapID = function() return mapID end
WorldMapFrame.IsShown = WorldMapFrame.IsVisible
local draws = 0
local lib = {
    RemoveAllWorldMapIcons = function() draws = draws + 1 end,
    AddWorldMapIconMap = function() end,
}
qg.GetHBDPins = function() return lib end
assert(loadfile(root .. "/MapWorld.lua"))("QuestingGate", qg)
qg:Fire("READY")
flush()
tickers[#tickers]()
check(draws == 1, "opening the world map paints it")
WorldMapFrame:Hide()
qg.MapWorld:Queue()
local hiddenTimers = #timers
check(hiddenTimers == 0, "hidden world map needs no repaint timer", hiddenTimers)
flush()
check(draws == 1, "hidden world map stays suspended")
WorldMapFrame:Show()
tickers[#tickers]()
flush()
check(draws == 2, "reopening the same map consumes updates that arrived while hidden", draws)

mapID = 3
qg.MapWorld:Queue()
local previousDraws = draws
tickers[#tickers]()
flush()
check(draws == previousDraws + 1, "queued and polled world map refreshes do not paint twice", draws - previousDraws)
print(string.format("map workload checks: %d passed, %d failed", passed, failed))
assert(failed == 0)
