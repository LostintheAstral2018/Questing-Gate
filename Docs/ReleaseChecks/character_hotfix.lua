local root=...
local function loadModule(name,q)
    assert(loadfile(root.."/"..name..".lua"))("QuestingGate",q)
end
local count=0
local function check(ok,msg) assert(ok,msg);count=count+1 end
local function noop() end
local widgets={}
local methods={SetScript=function(s,k,v)s[k]=v end,HookScript=function(s,k,v)s[k]=v end,
    Show=function(s)s.visible=true end,Hide=function(s)s.visible=false end,
    IsShown=function(s)return s.visible end, SetShown=function(s,v)s.visible=v end,
    SetSize=function(s,w,h)s.w=w;s.h=h end,SetWidth=function(s,w)s.w=w end,
    SetHeight=function(s,h)s.h=h end,GetWidth=function(s)return s.w or 300 end,
    GetHeight=function(s)return s.h or 500 end,GetStringHeight=function()return 14 end,
    GetStringWidth=function()return 60 end, GetEffectiveScale=function()return 1 end,
    GetRight=function()return 1200 end,GetLeft=function()return 400 end,
    GetVerticalScroll=function()return 0 end,SetText=function(s,t)s.text=t end,
    SetChecked=function(s,v)s.checked=v end,GetChecked=function(s)return s.checked end,
    SetTexture=function(s,t)s.tex=t end,GetTexture=function(s)return s.tex end,
    SetAtlas=function(s,t)s.atlas=t end,GetAtlas=function(s)return s.atlas end,
    SetTexCoord=function(s,...)s.uv={...} end,GetFrameLevel=function()return 1 end,
    GetFrameStrata=function()return "HIGH" end, SetPoint=function(s,...)s.point={...} end}
local mt={__index=function(_,k)return methods[k] or (k:match('^[A-Z]') and noop or nil) end}
function CreateFrame(kind,name,parent)
    local s=setmetatable({kind=kind,parent=parent},mt)
    widgets[#widgets+1]=s
    if name then _G[name]=s end
    return s
end
methods.CreateFontString=CreateFrame;methods.CreateTexture=CreateFrame
UIParent=CreateFrame("Frame");UIParent:SetSize(1920,1080)
SlashCmdList={};wipe=function(t) for k in pairs(t) do t[k]=nil end end
UnitName=function()return "Test" end
UnitLevel=function()return 13 end
local q={}
loadModule("Core",q)
local function emit(event,...)
    for _,fn in ipairs(q.handlers[event] or {}) do fn(...) end
end
QuestingGateDB={settings={tracker=true,autoAccept=true}}
emit("ADDON_LOADED","QuestingGate")
check(not q:Get("tracker") and not q:Get("autoAccept") and not q:Get("questLog") and not q:Get("minimapSkin"),"opt-in defaults")
check(q:Get("shiftPause") and q:Get("stopForCost"),"safeguards")
q.Decorate=noop;q.Print=noop;q.LitaCheck=function()return CreateFrame("CheckButton") end
q.LitaButton=function(_,parent,text,w,h,fn)local b=CreateFrame("Button");b.OnClick=fn;return b end
loadModule("Setup",q)
q.Setup.Open()
local f=QuestingGateSetup
f.rows[3]:SetChecked(true);f.rows[3]:OnClick();f.next:OnClick()
check(QuestingGateCharDB.setupV1.page==2 and not q:Get('tracker'),"draft inactive")
q.Setup.Open()
for i=1,5 do f.next:OnClick() end
check(q:Get("tracker") and q:Get("hideBlizzTracker") and not q:Get("autoAccept") and not f.visible,"setup saved")
local db=QuestingGateCharDB
emit("ADDON_LOADED","QuestingGate")
check(db.setupV1.done and q:Get("tracker"),"reload retained choices")
QuestingGateCharDB={}
emit("ADDON_LOADED","QuestingGate")
check(not q:Get("tracker") and not QuestingGateCharDB.setupV1.done,"new toon isolated")
QuestingGateCharDB={settings={},tracker={}}
emit("ADDON_LOADED","QuestingGate")
check(q:Get("autoAccept") and not QuestingGateCharDB.setupV1,"old shared profile preserved")
QuestingGateCharDB=db
q.SafeCreateTexture=CreateFrame;q.CreateFontString=CreateFrame;q.NativeHighlight=noop
q.SetDecoCompact=noop;q.LayoutItemButtons=noop;q.SafeSetDrawLayer=noop;q.EnsureFont=noop
q.SafeSetText=methods.SetText;q.AsText=tostring;q.GetHBDPins=noop
q.QuestLogEntryCount=function()return 4 end
local entries={{isHeader=true,title="Cooking"},{questID=1,title="Easy Strider Living"},
    {isHeader=true,title="Stormwind City"},{questID=2,title="Expanding Horizons"}}
q.QuestLogInfo=function(i)return entries[i] end
q.QuestIsComplete=function()return false end
q.QuestObjectives=function()return {} end
q.ItemButtonSize=function()return 22 end
q.SafeAfter=function(_,fn)fn()end
q.SV=function(...)return ... end
q.QuestCount=function()return 2,40 end
loadModule("Tracker",q)
local function up(fn,k,v)
    for i=1,100 do local name,x=debug.getupvalue(fn,i)
        if name==k then if v then debug.setupvalue(fn,i,v) end;return x end
    end
    error("missing "..k)
end
local refresh=up(q.RefreshTracker,"refresh")
local tr=CreateFrame("Frame");tr.scroll=CreateFrame("ScrollFrame");tr.qgDeco={drop=0};tr.routeFooter=CreateFrame("Frame")
up(refresh,"tracker",tr);up(refresh,"content",CreateFrame("Frame"))
local function row(zone,id)
    for _,w in ipairs(widgets) do
        if w.visible and w.kind=="Button" and w.zoneKey==zone and w.questID==id then return w end
    end
end
refresh()
check(row("Cooking") and row("Stormwind City") and row(nil,1) and row(nil,2),"both headers and rows visible")
row("Cooking"):OnClick("LeftButton")
check(not row(nil,1) and row(nil,2) and row("Cooking"),"fold only Cooking")
row("Stormwind City"):OnClick("LeftButton")
check(tr.visible and row("Stormwind City") and row("Cooking") and not row(nil,2),"all folded still expandable")
row("Cooking"):OnClick("LeftButton")
check(row(nil,1) and not row(nil,2) and db.tracker.zones["Stormwind City"],"recycled headers isolated")
check(q.TrackerScrollTarget({0,36,130},36,-1,300)==130,"scroll to next quest")
loadModule("Route",q)
q.Way={PlayerWorld=function()return 0,0,1 end,WorldPos=function(m,x,y)return x*1000,y*1000,m end}
local candidates={}
for i,x in ipairs({.9,.1,.8,.2}) do candidates[i]={index=i,points={{m=1,x=x,y=0}}} end
check(not q.Route.GuideOrder(candidates),"opt out")
db.settings.turnInRoute=true
local order,before,after=q.Route.GuideOrder(candidates)
check(order[1]==2 and after==900 and before==3000 and not q.Route.Enabled(),"guide distance and no standalone route")
candidates[2].points[1].m=2
check(not q.Route.GuideOrder(candidates),"no cross instance sort")
loadModule("SocialDiaryBridge",q)
GetServerTime=function()return 12345 end;date=os.date
emit("QUEST_TURNED_IN",77)
check(not db.socialDiaryExportV1,"diary disabled")
SocialDiaryJournalFrame=CreateFrame("Frame");SocialDiaryJournalFrame:Show()
q:Set("exportSocialDiary",true)
emit("QUEST_TURNED_IN",77);emit("QUEST_TURNED_IN",77)
local _,serial,rows=QuestingGateJournalV1.Read()
check(serial==1 and #rows==1 and QuestingGateDiaryCompanion.lines[1].text:find("77"),"journal display and dedupe")
q:Set("exportSocialDiary",false)
check(not QuestingGateDiaryCompanion.visible and not QuestingGateJournalV1.Read(),"diary opt out")

loadModule("Party",q)
local lines,out={},{}
q.SafeAddLine=function(_,text)lines[#lines+1]=text end
q.SafeTooltipSetText=noop
GameTooltip=CreateFrame("Tooltip")
q.SafeUnitName=function(u)return u=="party1" and "Amy" or "Bo" end
UnitName=q.SafeUnitName
GetNormalizedRealmName=function()return "Realm" end
IsInGroup=function()return true end
UnitExists=function(u)return u=="party1" or u=="party2" end
q.QuestLogIds=function()return {1,2,3,4,5} end
q.QuestLogIndex=function(id)return id end
GetTime=function()return 20 end
C_QuestLog={IsOnQuest=function(id)return id<=5 end,IsQuestFlaggedCompleted=function(id)return id==6 end}
C_ChatInfo={RegisterAddonMessagePrefix=function() return true end,
    SendAddonMessage=function(_,msg,channel)assert(channel=="PARTY" and #msg<=240);out[#out+1]=msg;return true end}
db.settings.trackerPartyProgress=true;db.settings.perfPartySync=true
local function receive(msg,sender)q.Party.OnMessage("QGPQ1",msg,"PARTY",sender or "Amy-Realm")end
receive("B");receive("Q1:2/5;2:c;6:;7:-");receive("E")
check(#out==0,"no history without opt in")
receive("HC3;N4;")
local member=q.Party.PlanRoster()[1]
check(q.Party.Status(member,1)=="In progress · 2/5","in progress")
check(q.Party.Status(member,2)=="Ready to turn in","ready")
check(q.Party.Status(member,3)=="Completed","completed")
check(q.Party.Status(member,4)=="Not started","not started")
check(q.Party.Status(member,5)=="Unknown","no false negatives")
receive("HN5;!");receive("HN5;","Stranger-Realm")
check(q.Party.Status(q.Party.PlanRoster()[1],5)=="Unknown","ignore malformed or outsider")
row(nil,1):OnEnter()
check(table.concat(lines," "):find("Amy  ·  In progress") and table.concat(lines," "):find("Bo  ·  Unknown"),"tracker hover lists both players")
q.QuestIsFlaggedCompleted=function()return false end
q.QuestTitle=function(id)return "Quest "..id end
q.Plain=function(v)return v end
loadModule("PartyPlan",q)
local model=q.PartyPlan.Build()
local byID={}
for _,r in ipairs(model.rows) do byID[r.id]=r end
check(byID[6] and not byID[6].inLog,"peer-only quest retained without DB")
check(byID[3].details[2].text=="Completed" and byID[4].details[2].text=="Not started","party plan states")
db.settings.partyQuestHistory=true
receive("B");receive("Q6:;7:-");receive("E")
check(#out==1 and out[1]:find("C6;") and out[1]:find("N7;"),"scoped history reply")
check(q.Party.Status(q.Party.PlanRoster()[1],3)=="Unknown","discard stale completion")
GetTime=function()return 670 end
check(not q.Party.PlanRoster()[1].quests,"expiry")
loadModule("QuestLogMap",q)
q.MapCanvasShown=function()return true end
local m=q.LogMap
q.MapIcons={ActiveMapQuest=function()return 42 end}
GetQuestUiMapID=function(id,ignore)assert(id==42 and ignore);return 1439 end
m.SetMap=function(self,id)self.zone=id;self.mapRevision=(self.mapRevision or 0)+1 end
m:OpenLogZone()
check(m.zone==1439,"open L at actual quest zone")
local timers={}
C_Timer={After=function(_,fn)timers[#timers+1]=fn end}
m.Here=function(self)self:SetMap(1429)end
local zone
GetQuestUiMapID=function()return zone end
m:OpenLogZone();zone=1439;timers[1]()
check(m.zone==1439,"zone arrives without a click")
zone=nil;m:OpenLogZone();m:SetMap(1411);zone=1439;timers[#timers]()
check(m.zone==1411,"do not steal manual navigation")
loadModule("NativeArt",q)
C_Texture={GetAtlasInfo=function(name)if name=="QuestNormal" then return {width=22} end end}
check(q.NativeArt.Set(CreateFrame("Texture"),"available")=="atlas:QuestNormal","client atlas preferred")
C_Texture=nil
check(q.NativeArt.Set(CreateFrame("Texture"),"available"):find("ours:"),"painted fallback")
C_Timer=nil
unpack=unpack or table.unpack
loadModule("Compat",q)
local art=CreateFrame("Frame");art:SetSize(500,400)
m.GetArtRect=function()return art,500,400,art end
m.GetMapID=function()return 1439 end
RareScannerDataProviderMixin={RefreshAllData=function(self)
    local host=self:GetMap()
    if host:GetMapID()==1439 then
        host:AcquirePin("RSEntityPinTemplate",{x=90,y=5000,Texture="RareIcon",TexCoords={.1,.4,.2,.6},entityID=1})
    end
end}
db.settings.rareScannerLogMap=true
for _,host in ipairs({"log","map"}) do
    m.host=host
    q.Compat:RequestRareRefresh(true)
    local _,shown=q.Compat._RarePoolStats()
    check(shown==1,"RareScanner on "..host)
    local found
    for _,w in ipairs(widgets) do if w.qgRare then found=w end end
    check(found.icon.tex=="RareIcon" and found.icon.uv[2]==.4 and found.point[4]==4.5,"texture crop and coordinates")
end
q.MapCanvasShown=function()return false end
q.Compat:RequestRareRefresh(true)
check(select(2,q.Compat._RarePoolStats())==0,"hide on close")
GetFileIDFromPath=function()return 123 end
SetPortraitToTexture=function(tex,path)tex:SetTexture(path)end
check(q.NativeArt.Set(CreateFrame("Texture"),"spawn",nil,"loot")=="portrait:INV_Misc_Bag_10","client loot portrait")
q.Plain=function(v)return v end
q.Data={GetQuest=function()return {} end,IsAvailable=function()return true end,
    InLog=function()return true end,QuestReadyToTurnIn=function()return false end}
loadModule("GuideFormat",q)
loadModule("GuideViewer",q)
local gv=q.GuideViewer
local guide={key="test",steps={{k="C",q=1,m=1,x=.9,y=.1},{k="C",q=2,m=1,x=.1,y=.1}}}
gv.Guide=function()return guide end
gv.Visible=function()return {1,2} end
gv.Refresh=noop
gv.PlayerLevel=function()return 13 end
db.guideBook={pos={test=1},active=true}
gv.Adapt()
check(db.guideBook.pos.test==2,"illustrated guide chooses closer objective")
db.guideBook.manual={test=true};db.guideBook.pos.test=1
gv.Adapt()
check(db.guideBook.pos.test==1,"manual book position retained")
loadModule("Guide",q)
check(q.Guide.Current(guide)==2,"text guide chooses closer objective")
check(db.guide.progress.test.cursor==1,"earlier objective preserved")
guide.steps[1].k="G"
check(q.Guide.Current(guide)==1,"do not jump a travel step")
print(count.." combined character, tracker, routing, diary, party and map checks passed")
