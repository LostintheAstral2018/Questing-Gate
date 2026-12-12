local root=...
local passed, failures=0, {}
local function check(ok, msg)
    if ok then passed=passed+1 else failures[#failures+1]=msg end
end
local methods=setmetatable({
    SetScript=function(self, key, fn) self[key]=fn end,
    GetFrameLevel=function() return 1 end,
    Show=function(self) self.visible=true end,
    Hide=function(self) self.visible=false end,
},
    {__index=function() return function() end end})
CreateFrame=function() return setmetatable({}, {__index=methods}) end
local qg={COLORS={},MEDIA="",SafeCreateTexture=CreateFrame,CreateFontString=CreateFrame}
function qg:Get() return true end
function qg:On() end
function qg:RegisterEvent() end
function qg:Fire() end
function qg.SafeSetText() end
assert(loadfile(root.."/QuestLogMap.lua"))("QuestingGate",qg)
local map=qg.LogMap
local function upvalue(fn, key)
    for i=1, debug.getinfo(fn,"u").nups do
        local name, value=debug.getupvalue(fn,i)
        if name==key then return i,value end
    end
end
debug.setupvalue(map.GetMapID,assert(upvalue(map.GetMapID,"mapID")),1433)
local _,makePin=upvalue(map.RefreshPins,"pin")
local marker=makePin(1)
marker.qgQuest=42
marker.qgMapPoint={questId=42,mapID=1433,x=.2,y=.4}
local waypoint, opened, selected
qg.Way={SetFromEntry=function(point) waypoint=point end}
map.onSelect=function(id) opened=id end
map.Select=function(_,id) selected=id end
local shifted=false
IsShiftKeyDown=function() return shifted end
marker:OnClick("LeftButton")
check(opened==42 and not waypoint,"plain L click opens the quest")
opened=nil
shifted=true
marker:OnClick("LeftButton")
check(waypoint and waypoint.mapID==1433 and waypoint.x==.2 and not opened,
    "fallback Shift-click sets the marker waypoint without opening the quest")
map.host="map"
opened=nil
shifted=false
waypoint=nil
marker:OnClick("LeftButton")
check(selected==42 and not opened and not waypoint,"plain M click selects the quest in M")
selected=nil
marker:OnClick("RightButton")
check(waypoint and waypoint.questId==42 and not selected,"fallback right-click sets a waypoint without selecting the quest")
debug.setupvalue(map.RefreshPins,assert(upvalue(map.RefreshPins,"art")),CreateFrame())
debug.setupvalue(map.RefreshPins,assert(upvalue(map.RefreshPins,"artReady")),true)
debug.setupvalue(makePin,assert(upvalue(makePin,"pinLayer")),CreateFrame())
debug.setupvalue(map.RefreshPins,assert(upvalue(map.RefreshPins,"pinLayer")),CreateFrame())
map.GetArtRect=function() return nil,100,100 end
C_QuestLog={ GetQuestsOnMap=function() return {{questID=42,x=.2,y=.4}} end,
    IsComplete=function() return true end }
map:RefreshPins(true)
check(marker.visible and map.legacyPinCount==1,"native fallback shows a ready turn-in marker")
qg.QuestTurnInConfirmed=function(id) return id==42 end
map:RefreshPins(true)
check(not marker.visible and map.legacyPinCount==0,"native fallback clears the turn-in marker while the client still lists it")
local changed, refreshed
GetQuestUiMapID=function() return 1429 end
map.SetMap=function(_, id) changed=id end
map.RefreshPins=function() refreshed=true end
map:ShowQuest(42,true)
check(refreshed and not changed,"selecting an L map marker preserves the currently browsed zone")
map:ShowQuest(42)
check(changed==1429,"normal quest detail navigation can still visit the quest zone")
for _,msg in ipairs(failures) do print("FAIL: "..msg) end
print(string.format("Fallback marker checks: %d passed, %d failed",passed,#failures))
assert(#failures==0)
