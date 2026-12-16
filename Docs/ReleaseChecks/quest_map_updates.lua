-- Exercise the registered Provider events and the rendered pin's actual click handler.
local root = ...
local handlers, timers, notices = {}, {}, {}
local now = 100
GetTime = function() return now end
local qg = { COLORS = {}, MEDIA = "", _perf = {} }
function qg:Get(key) return key == "useOwnDataOnly" end
function qg:RegisterEvent(event, handler) handlers[event] = handler end
function qg:On() end
function qg:Fire(event) notices[#notices + 1] = event end
function qg.SafeAfter(delay, callback) timers[#timers + 1] = { delay = delay, callback = callback } end
assert(loadfile(root .. "/Provider.lua"))("QuestingGate", qg)
local function flush()
    local pending = timers
    timers = {}
    for _, timer in ipairs(pending) do
        now = now + timer.delay
        timer.callback()
    end
end
local failures, passed = 0, 0
local function check(value, message)
    if value then passed = passed + 1; return end
    failures = failures + 1
    print("FAIL: " .. message)
end

handlers.QUEST_ACCEPTED(1, 123)
handlers.QUEST_LOG_UPDATE()
handlers.QUEST_TURNED_IN(124)
handlers.QUEST_REMOVED(124)
handlers.ZONE_CHANGED_NEW_AREA()
check(#notices == 0, "a quest update must not redraw pins inside native event dispatch")
check(#timers == 1, "a quest event burst should schedule one flush")
check(timers[1].delay>=.12 and timers[1].delay<=.40, "defer heavy redraw past initial NPC setup")
flush()
check(#notices == 1 and notices[1] == "DATA_PINS_DIRTY", "a quest event burst should deliver one redraw")
notices = {}
handlers.QUEST_TURNED_IN(125)
check(#timers == 1 and #notices == 0, "a standalone turn-in must still schedule a redraw")
flush()
check(#notices == 1 and notices[1] == "DATA_PINS_DIRTY", "a standalone turn-in should refresh marks")
notices = {}
handlers.QUEST_ACCEPTED(126)
flush()
check(#notices == 1 and notices[1] == "DATA_PINS_DIRTY", "a standalone pickup should refresh marks")
notices = {}
handlers.QUEST_LOG_UPDATE()
handlers.UPDATE_FACTION()
flush()
check(#notices == 1 and notices[1] == "DATA_READY", "eligibility changes should include the queued pin refresh")

local nilMethod = function() end
local frameMethods = setmetatable({ SetScript = function(self, key, fn) self[key] = fn end },
    { __index = function() return nilMethod end })
CreateFrame = function() return setmetatable({}, { __index = frameMethods }) end
qg.SafeCreateTexture = CreateFrame
qg.CreateFontString = CreateFrame
local shift = false
IsShiftKeyDown = function() return shift end
assert(loadfile(root .. "/MapIcons.lua"))("QuestingGate", qg)
local function findLocal(fn, name)
    for index = 1, debug.getinfo(fn, "u").nups do
        local key, value = debug.getupvalue(fn, index)
        if key == name then return value end
    end
end
local acquire = assert(findLocal(qg.MapIcons.RefreshLog, "acquire"), "pin constructor")
local pin = acquire({}, 1, CreateFrame(), false)
local waypoint, logQuest, mapQuest, group
qg.Way = { SetFromEntry = function(entry) waypoint = entry.questId end }
qg.OpenQuestLog = function(_, id, extra) logQuest = id; group = extra.members end
qg.LogMap = { SelectQuestInMap = function(_, id) mapQuest = id; return true end }
pin.qgEntry = { questId = 123, quests = { 123, 124 } }
pin._qgStandaloneMap = false
pin:OnClick("LeftButton")
check(logQuest == 123 and waypoint == nil and #group == 2 and group[2] == 124, "plain L marker click shows the matching quest and group")
logQuest = nil
shift = true
pin:OnClick("LeftButton")
check(waypoint == 123 and logQuest == nil, "Shift-click on L should set a waypoint without selecting a quest")
pin._qgStandaloneMap = true
logQuest = nil
waypoint = nil
pin:OnClick("LeftButton")
check(waypoint == 123 and mapQuest == nil and logQuest == nil, "Shift-click on M should only set a waypoint")
shift = false
waypoint = nil
pin:OnClick("LeftButton")
check(mapQuest == 123 and waypoint == nil and logQuest == nil, "plain M marker click stays inside M")
mapQuest = nil
pin:OnClick("RightButton")
check(waypoint == 123 and mapQuest == nil and logQuest == nil, "right-click only sets a waypoint")
print(string.format("Quest map checks: %d passed, %d failed", passed, failures))
assert(failures == 0)
