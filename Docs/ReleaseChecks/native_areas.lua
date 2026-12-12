local root=...
local count=0
local function check(ok,label) count=count+1;assert(ok,label) end
local callbacks,events,listeners,gameEvents={},{},{},{}
local QG={Data={QuestReadyToTurnIn=function() return false end,GetQuest=function(id) return {name="Quest "..id} end},
    Plain=function(v) return v end,Fire=function(_,event) events[#events+1]=event end,
    On=function(_,event,fn) listeners[event]=fn end,RegisterEvent=function(_,event,fn) gameEvents[event]=fn end}
C_Timer={After=function(_,fn) callbacks[#callbacks+1]=fn end}
InCombatLockdown=function() return false end
local geometry,fail=false,false
local probeCount,shown,draws=0,false,0
CreateFrame=function(kind,name,parent)
    check(name==nil,"probe never takes over a named native frame")
    local f={}
    for _,key in ipairs({"SetParent","ClearAllPoints","SetAllPoints","SetSize","EnableMouse","EnableMouseClicks","SetAlpha","EnableMerging","EnableSmoothing","SetMapID"}) do f[key]=function() end end
    f.DrawNone=function() end
    f.DrawBlob=function() draws=draws+1 end
    f.Show=function() shown=true end
    f.Hide=function() shown=false end
    f.UpdateMouseOverTooltip=function(_,x,y)
        probeCount=probeCount+1
        if fail then error("unavailable") end
        return geometry(x,y)
    end
    return f
end
assert(loadfile(root.."/NativeAreas.lua"))("QuestingGate",QG)
local N=QG.NativeAreas
local ticks=0
local function tick() ticks=ticks+1 end
local function rects(x,y)
    if x>.1 and x<.3 and y>.2 and y<.4 then return 11 end
    if x>.6 and x<.8 and y>.65 and y<.9 then return 22 end
end
local regions=N.Sample(rects,128,tick)
check(#regions==2,"separate native regions stay separate")
check(math.abs(regions[1].x-.2)<1/128 and math.abs(regions[1].y-.3)<1/128,"first marker is at the native area center")
check(math.abs(regions[2].x-.7)<1/128 and math.abs(regions[2].y-.775)<1/128,"second marker is at the native area center")
check(ticks>128*128,"sampling and segmentation both count toward slice budget")
local function crescent(x,y)
    if x>.15 and x<.65 and y>.15 and y<.65 and not (x>.28 and y>.28) then return 11 end
end
local concave=N.Sample(crescent,128,function() end)
check(#concave==1 and crescent(concave[1].x,concave[1].y)==11,"concave area marker stays inside its actual native coverage")
local function overlap(x,y)
    if x>.2 and x<.5 and y>.2 and y<.6 then return 11 end
    if x>.4 and x<.7 and y>.3 and y<.5 then return 22 end
end
check(#N.Sample(overlap,128,function() end)==1,"overlapping native coverage has one marker")
check(#N.Sample(function() return nil end,128,function() end)==0,"empty coverage creates no invented area")
local host={IsVisible=function() return true end}
local art={GetSize=function() return 768,512 end}
local pins={{kind="spawn",questId=11,x=.2,y=.3,iconKind="slay"},
    {kind="spawn",questId=22,x=.7,y=.8,iconKind="loot"},
    {kind="available",questId=33,x=.4,y=.3}, {kind="turnin",questId=44,x=.4,y=.5},
    {kind="waypoint",questId=11,x=.9,y=.4}}
geometry=rects
local first=N:Apply(host,art,1,{11,22},pins,"one",11)
check(first==pins and #callbacks==1,"first paint remains responsive and schedules work")
local before=probeCount
table.remove(callbacks,1)()
check(probeCount-before<=N.SLICE,"one callback obeys native query cap")
local guard=0
while #callbacks>0 do guard=guard+1;assert(guard<5000);table.remove(callbacks,1)() end
local ready=N:Apply(host,art,1,{11,22},pins,"one",11)
check(#ready==5 and ready[1].nativeArea and ready[2].nativeArea,"native area markers replace database spawn clusters")
check(ready[3]==pins[3] and ready[4]==pins[4] and ready[5]==pins[5],"quest givers, turn-ins and explicit waypoints survive")
check(#events==1 and N.status=="ready" and not shown,"completion refreshes once and hides probe")
local at=probeCount
N:Apply(host,art,1,{11,22},pins,"one",22)
check(probeCount==at and #callbacks==0,"selection and cached repaint do not repeat native queries")
N:Apply(host,art,2,{11},pins,"two",11)
N:Cancel()
while #callbacks>0 do table.remove(callbacks,1)() end
check(probeCount==at,"cancelled canvas job cannot query a stale map")
fail=true
N:Apply(host,art,3,{11},pins,"three",11)
while #callbacks>0 do table.remove(callbacks,1)() end
check(N.status=="unavailable" and N:Apply(host,art,3,{11},pins,"three",11)==pins,"unsupported native query keeps existing markers")
fail=false
N:Apply(host,art,4,{11},pins,"four",11)
InCombatLockdown=function() return true end
while #callbacks>0 do table.remove(callbacks,1)() end
check(N.status=="paused" and not shown,"map sampling pauses in combat")
InCombatLockdown=function() return false end
N:Apply(host,art,5,{11},pins,"five",11)
host.IsVisible=function() return false end
local closedCount=probeCount
while #callbacks>0 do table.remove(callbacks,1)() end
check(probeCount==closedCount,"hidden canvas stops native queries")
check(N.status=='idle','closed canvas reports idle, not a running job')
host.IsVisible=function() return true end
local refreshes=0
QG.MapIcons={RefreshLog=function() refreshes=refreshes+1 end}
gameEvents.QUEST_POI_UPDATE();gameEvents.QUEST_POI_UPDATE();gameEvents.QUEST_POI_UPDATE()
check(#callbacks==1,'repeated native area events are coalesced')
while #callbacks>0 do table.remove(callbacks,1)() end
check(refreshes==1,'coalesced area event refreshes once')
local outsider={kind="spawn",questId=77,x=.21,y=.31,iconKind="loot"}
local inside={kind="spawn",questId=11,x=.2,y=.3,iconKind="slay"}
local cluster={kind="spawn",questId=11,x=.2,y=.3,members={inside,outsider}}
N:Apply(host,art,6,{11},{cluster},"six",77)
while #callbacks>0 do table.remove(callbacks,1)() end
local mixed=N:Apply(host,art,6,{11},{cluster},"six",77)
check(#mixed==2 and mixed[1].questId==11 and mixed[2].questId==77,
    "an unrelated objective at the same coordinates keeps its own icon")
check(#mixed[1].members==1 and mixed[1].members[1].questId==11,
    "area marker does not open an unrelated nearby quest")
local beforeLog=probeCount
if listeners.DATA_PINS_DIRTY then listeners.DATA_PINS_DIRTY() end
N:Apply(host,art,6,{11},{inside},"new-log-progress",11)
check(#callbacks==0 and probeCount==beforeLog,"unrelated log changes keep the sampled native area")
N:Apply(host,art,7,{11},pins,"seven",11)
N:Invalidate()
local dirtyCount=probeCount
while #callbacks>0 do table.remove(callbacks,1)() end
check(probeCount==dirtyCount,"native invalidation cancels pending native work")
print(count.." native-area assertions passed (native point-query boundary simulated)")
