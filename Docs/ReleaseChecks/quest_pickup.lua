-- Production Automation.lua, simulated event order/timers only; no WoW client.
local root = ...
local passed, failed = 0, {}
local function check(ok, label)
    if ok then passed = passed + 1 else failed[#failed+1] = label end
end
local function fixture()
    local s = {quest=101, npc="Creature-1", ready=false, sent=0, accepted=0,
        selected=0, optionsSelected=0, gossip=false, detail=false, active={}, offers={}, options={}, timers={},
        settings={autoAccept=true, autoTurnIn=true, skipRepeatable=true, skipDialog=true, autoContinue=true}}
    local events={}
    local q={}
    function q:RegisterEvent(e,fn) events[e]=fn end
    function q:Get(k) return s.settings[k] end
    function q:Paused() return s.paused or false end
    function q.SafeUnitGUID() return s.npc end
    function q.SafeUnitName() return "Test NPC" end
    function q.SV(v) return v end
    function q.SafeCall(fn,...) return fn(...) end
    function q.SafeAfter(delay,fn) C_Timer.After(delay,fn) end
    q.Data={AllowAutoType=function() return not s.blockType end}
    q.Guide={AllowsAuto=function() return not s.blockGuide end,
        ConsumeTravelGossip=function() local v=s.travel;s.travel=false;return v end}
    q.ShouldDeclineShare=function() return s.decline end
    q.DeclineShare=function() s.declined=true end
    _G.Enum={GossipOptionRecFlags={QuestLabelPrepend=1},QuestFrequency={Daily=2,Weekly=3}}
    _G.bit={band=function(a,b) local result,place=0,1
        while a>0 and b>0 do
            if a%2==1 and b%2==1 then result=result+place end
            a,b,place=math.floor(a/2),math.floor(b/2),place*2
        end
        return result end}
    _G.C_Timer={After=function(d,fn) s.timers[#s.timers+1]=fn end}
    _G.C_QuestLog={IsOnQuest=function() return s.onQuest end,IsRepeatableQuest=function() return s.repeatable end,
        IsQuestTrivial=function() return s.trivial end}
    _G.QuestIsDaily=function() return s.daily end
    _G.QuestIsWeekly=function() return false end
    _G.QuestFlagsPVP=function() return s.pvp end
    _G.QuestGetAutoAccept=function() return s.autoAccepted end
    _G.AcknowledgeAutoAcceptQuest=function() s.ack=(s.ack or 0)+1 end
    _G.UnitIsPlayer=function() return s.shared end
    _G.GetQuestID=function() return s.quest end
    _G.QuestFrame={IsShown=function() return s.detail end}
    _G.QuestFrameDetailPanel={IsShown=function() return s.detail end}
    _G.QuestFrameGreetingPanel={IsShown=function() return s.greeting end}
    _G.QuestFrameProgressPanel={IsShown=function() return s.progress end}
    _G.QuestFrameRewardPanel={IsShown=function() return s.reward end}
    _G.IsQuestCompletable=function() return s.completable end
    _G.CompleteQuest=function()
        s.completeRequests=(s.completeRequests or 0)+1
        if s.progress then s.completed=true end
    end
    _G.GetQuestMoneyToGet=function() return s.cost or 0 end
    _G.GetNumQuestItems=function() return 0 end
    _G.GetNumQuestChoices=function() return s.choices or 0 end
    _G.GetQuestReward=function(index) s.rewardRequested=index end
    q.Print=function() end
    _G.GossipFrame={IsShown=function() return s.gossip end}
    _G.InCombatLockdown=function() return s.combat or false end
    _G.AcceptQuest=function()
        s.sent=s.sent+1
        if s.ready and s.detail then s.accepted=s.accepted+1 end
    end
    _G.SelectAvailableQuest=function(i) s.selected=s.selected+1;s.selection=i end
    _G.GetNumActiveQuests=function() return #s.active end
    _G.GetActiveTitle=function(i) return 'Quest',s.active[i].isComplete end
    _G.SelectActiveQuest=function(id) s.activeSelected=id end
    _G.GetNumAvailableQuests=function() return #s.offers end
    _G.GetAvailableQuestInfo=function(i) local x=s.offers[i];return x.isTrivial,x.frequency,x.repeatable end
    _G.GetAvailableQuestID=function(i) return s.offers[i].questID end
    _G.C_GossipInfo={GetActiveQuests=function() return s.active end,
        GetAvailableQuests=function() return s.offers end,GetOptions=function() return s.options end,
        SelectAvailableQuest=function(id)
            s.selected=s.selected+1;s.selection=id
            if s.openOnSelect then s:open(id) end
        end,
        SelectActiveQuest=function(id) s.activeSelected=id end,
        SelectOption=function(id) s.optionsSelected=s.optionsSelected+1 end}
    function s:fire(e,...) if events[e] then events[e](...) end end
    function s:flush()
        local n=0
        while #self.timers>0 do
            n=n+1;assert(n<30,'unbounded timer loop')
            local list=self.timers;self.timers={}
            for _,fn in ipairs(list) do fn() end
        end
    end
    function s:open(id)
        self.quest=id or 101;self.ready=false;self.detail=false
        self:fire('QUEST_DETAIL',0)
        -- Native handlers finish setting up the offer after addon event dispatch.
        self.detail=true;self.ready=true
    end
    assert(loadfile(root..'/Automation.lua'))('QuestingGate',q)
    return s, q
end

local s=fixture()
s:fire('QUEST_DETAIL',0)
for i=1,5 do local fn=table.remove(s.timers,1); if fn then fn() end end
s.detail=true;s.ready=true;s:flush()
check(s.accepted==1 and s.sent==1,'late offer succeeds once after five unready reads')
s=fixture();s:open();check(s.sent==0,'accept waits for native quest window setup');s:flush();check(s.accepted==1,'ordinary offer accepted after native setup')
s=fixture();s.offers={{questID=101}};s.openOnSelect=true;s:fire('GOSSIP_SHOW');check(s.selected==0,'gossip selection waits for native gossip setup');s.gossip=true;s:flush();check(s.selected==1 and s.accepted==1,'gossip-to-offer transition completes without nested premature accept')
s=fixture();s.offers={{questID=101}};s.openOnSelect=true;s:fire('GOSSIP_SHOW')
-- The original GOSSIP_SHOW native handler is still running. Opening its
-- window after a nested selection can displace/close a premature quest page.
if s.detail then s.detail=false;s:fire('QUEST_FINISHED') end
s.gossip=true;s:flush();check(s.accepted==1,'native gossip setup cannot displace a prematurely opened quest page')
s=fixture();s.offers={{questID=101}};s:fire('GOSSIP_SHOW');s.npc='Creature-2';s.gossip=true;s:flush();check(s.selected==0,'NPC change cancels pending selection')
s=fixture();s:open();s.quest=202;s:flush();check(s.sent==0,'quest change cancels old offer acceptance')
s=fixture();s:open();s:fire('QUEST_FINISHED');s:flush();check(s.sent==0,'closed offer cancels pending acceptance')
s=fixture();s.offers={{questID=101}};s.gossip=true;s:fire('GOSSIP_SHOW');s:fire('GOSSIP_CLOSED',false);s.gossip=false;s:flush();check(s.selected==0,'closed gossip cancels pending selection')
s=fixture();s:open();s:fire('GOSSIP_CLOSED',true);s:flush();check(s.accepted==1,'continuing gossip close does not cancel the new quest offer')
s=fixture();s:open();s:fire('GOSSIP_CLOSED',false);s:flush();check(s.sent==0,'ended NPC interaction cancels pending offer')
s=fixture();s:open();s:open();s:open();s:flush();check(s.accepted==1,'duplicate offer events coalesce into one action')
s=fixture();s:open();s.settings.autoAccept=false;s:flush();check(s.sent==0,'turning pickup off before timer prevents acceptance')
s=fixture();s:open();s.paused=true;s:flush();check(s.sent==0,'Shift pause before timer prevents acceptance')
s=fixture();s:open();s.detail=false;s:flush();check(s.sent==0,'hidden native offer is not accepted')
s=fixture();s:open();s:fire('QUEST_ACCEPTED',7,101);s:flush();check(s.sent==0,'manual acceptance event cancels pending automatic acceptance')
s=fixture();s:open();s.combat=true;s:fire('PLAYER_REGEN_DISABLED');s:flush();check(s.sent==0,'combat cancels pending action')
s=fixture();s:open();s:fire('PLAYER_LEAVING_WORLD');s:flush();check(s.sent==0,'leaving world cancels pending action')
s=fixture();s.blockGuide=true;s:open();s:flush();check(s.sent==0,'guide-only filtering preserved')
s=fixture();s.blockType=true;s:open();s:flush();check(s.sent==0,'quest-type filtering preserved')
s=fixture();s.daily=true;s:open();s:flush();check(s.sent==0,'repeatable filtering preserved')
s=fixture();s.trivial=true;s.settings.skipTrivial=true;s:open();s:flush();check(s.sent==0,'trivial filtering preserved')
s=fixture();s.pvp=true;s:open();s:flush();check(s.sent==0,'PvP opt-in filtering preserved')
s=fixture();s.ready=true;s.detail=true;s:fire('QUEST_DETAIL',123);s:flush();check(s.sent==0,'item-start offer remains a native popup')
s=fixture();s.autoAccepted=true;s:open();s:flush();check(s.ack==1 and s.sent==0,'native auto-accepted quest acknowledged rather than accepted again')
s=fixture();s.shared=true;s.decline=true;s:open();s:flush();check(s.declined and s.sent==0,'shared quest decline excludes automatic accept')
s=fixture();s.shared=true;s.decline=true;s.paused=true;s:open();s:flush();check(s.declined and s.sent==0,'shared quest blocking stays independent of automation pause')
s=fixture();s.greeting=true;s.offers={{questID=101}};s:fire('QUEST_GREETING');check(s.selected==0,'legacy greeting selection is deferred');s:flush();check(s.selected==1,'legacy greeting still selects an eligible offer')
s=fixture();s.offers={{questID=101,repeatable=true},{questID=202}};s.gossip=true;s:fire('GOSSIP_SHOW');s:flush();check(s.selection==202,'filtered first gossip offer does not block next eligible offer')
s=fixture();s.travel=true;s.offers={{questID=101}};s.gossip=true;s:fire('GOSSIP_SHOW');s:flush();check(s.selected==0,'guide travel retains priority')
s=fixture();s.ready=true;s.detail=true;C_Timer=nil;s:fire('QUEST_DETAIL',0);check(s.sent==0,'missing asynchronous timer leaves offer manual instead of acting inline')
s=fixture();s:open();s:flush();s:flush();check(s.sent==1,'no repeated acceptance without another offer event')
s=fixture();s:open();s.onQuest=true;s:flush();check(s.sent==0,'quest already in log is not accepted again')
s=fixture();s:open();s.settings.autoTurnIn=false;s:fire('QUEST_PROGRESS');s:flush();check(s.sent==0,'moving to progress page cancels offer action')
s=fixture();s:open();s.settings.autoTurnIn=false;s:fire('QUEST_COMPLETE');s:flush();check(s.sent==0,'moving to reward page cancels offer action')
s=fixture();s.gossip=true;s.offers={{questID=101}};s:fire('GOSSIP_SHOW');s.settings.autoAccept=false;s.settings.skipDialog=false;s:flush();check(s.selected==0,'gossip rechecks changed pickup and dialog settings')
s=fixture();s.gossip=true;s.offers={{questID=101}};s:fire('GOSSIP_SHOW');s.offers={{questID=202}};s:flush();check(s.selection==202,'gossip reads the current offer list after native setup')
s=fixture();s.gossip=true;s.active={{questID=303,isComplete=true}};s:fire('GOSSIP_SHOW');s:flush();check(s.activeSelected==303,'completed turn-in selection remains available')
s=fixture();s.gossip=true;s.options={{gossipOptionID=1,icon=132060,flags=0,status=0}};s:fire('GOSSIP_SHOW');s:flush();check(s.optionsSelected==0,'vendor gossip is not followed automatically')
s=fixture();s.gossip=true;s.options={{gossipOptionID=1,icon=132053,flags=0,status=0}};s:fire('GOSSIP_SHOW');s:flush();check(s.optionsSelected==1,'enabled safe plain-dialog continuation preserved')
-- Client state can be populated after the addon's event handler runs.
s=fixture();s.npc=nil;s.gossip=true;s.offers={{questID=101}};s:fire('GOSSIP_SHOW')
s.npc='Creature-1';s:flush()
check(s.selected==1,'late NPC identity is not treated as a different NPC')
s=fixture();s.quest=0;s:fire('QUEST_DETAIL',0);s.quest=101;s.detail=true;s.ready=true;s:flush()
check(s.accepted==1,'visible offer with a late quest ID is accepted')
s=fixture();s.completable=true;s:fire('QUEST_PROGRESS')
check(not s.completeRequests,'no turn-in request before the native progress panel opens')
s.progress=true;s:flush()
check(s.completed,'turn-in continues after the progress panel opens')
s=fixture();s:fire('QUEST_PROGRESS');s.progress=true;s.completable=true;s:flush()
check(s.completed,'completable item state is read after the native progress panel opens')
s=fixture();s.progress=true;s.completable=true;s:fire('QUEST_PROGRESS');s:fire('QUEST_FINISHED');s:flush()
check(not s.completeRequests,'closing turn-in prevents stale progress action')
s=fixture();s.progress=true;s.completable=true;s:fire('QUEST_PROGRESS');s.quest=202;s:flush()
check(not s.completeRequests,'a different quest cannot inherit a progress action')
s=fixture();s.progress=true;s.completable=true;s.settings.stopForCost=true;s.cost=60
s:fire('QUEST_PROGRESS');s:flush()
check(not s.completeRequests,'cost guard stays in force after deferring the progress action')
s=fixture();s:fire('QUEST_COMPLETE');s.reward=true;s.choices=1;s:flush()
check(s.rewardRequested==1,'reward choice count is read after the native reward panel opens')
s=fixture();s.reward=true;s:fire('QUEST_COMPLETE');s.reward=false;s:flush()
check(s.rewardRequested==nil,'a hidden reward panel cannot trigger a reward claim')
s=fixture();s.reward=true;QuestFrameRewardPanel.IsVisible=function() return false end
s:fire('QUEST_COMPLETE');s:flush()
check(s.rewardRequested==nil,'reward pane shown inside a hidden window cannot trigger a reward claim')
s=fixture();s.reward=true;s:fire('QUEST_COMPLETE');s.npc='Creature-2';s:flush()
check(s.rewardRequested==nil,'a different NPC cannot inherit a reward claim')

local function advanceOneCheck(state)
    local callback = table.remove(state.timers, 1)
    assert(callback, "expected the first readiness check")
    callback()
end
s=fixture();s.detail=false;s.quest=101;s:fire("QUEST_DETAIL",0);advanceOneCheck(s)
check(s.sent==0,"late offer is never accepted while the panel is hidden")
s.detail=true;s.ready=true;s:flush()
check(s.accepted==1 and s.sent==1,"offer that becomes ready after the first check is accepted once")
s=fixture();s.progress=true;s.quest=0;s.completable=true;s:fire("QUEST_PROGRESS");advanceOneCheck(s)
s.quest=101;s:flush()
check(s.completed and s.completeRequests==1,"turn-in with a late quest ID continues once")
s=fixture();s.detail=false;s:fire("QUEST_DETAIL",0);advanceOneCheck(s)
s:fire("QUEST_FINISHED");s.detail=true;s.ready=true;s:flush()
check(s.sent==0,"closing an offer cancels readiness checks")
s=fixture();s.detail=false;s:fire("QUEST_DETAIL",0);advanceOneCheck(s)
s.npc="Creature-2";s.detail=true;s.ready=true;s:flush()
check(s.sent==0,"readiness checks cannot act on a different NPC")
s=fixture();s.offers={{questID=101}};s.gossip=false;s:fire("GOSSIP_SHOW");advanceOneCheck(s)
s.gossip=true;s:flush()
check(s.selected==1,"gossip that opens after the first check is handled once")
s=fixture();s.reward=false;s:fire("QUEST_COMPLETE");advanceOneCheck(s)
s.reward=true;s.choices=1;s:flush()
check(s.rewardRequested==1,"reward that opens after the first check is claimed once")
s=fixture();s.reward=false;s:fire("QUEST_COMPLETE");advanceOneCheck(s)
s:fire("QUEST_TURNED_IN",101);s.reward=true;s:flush()
check(s.rewardRequested==nil,"a confirmed manual turn-in cancels a waiting reward claim")
s=fixture();s.quest=0;s:fire("QUEST_DETAIL",0);advanceOneCheck(s)
s.quest=101;s:fire("QUEST_ACCEPTED",1,101);s.detail=true;s.ready=true;s:flush()
check(s.sent==0,"manual acceptance cancels a waiting offer whose quest ID arrived late")
s=fixture();s.progress=true;s.completable=true;s:fire("QUEST_PROGRESS")
s:fire("QUEST_TURNED_IN",101);s:flush()
check(not s.completeRequests,"confirmed manual turn-in cancels pending progress even if the panel is still visible")
s=fixture();s.detail=false;s:fire("QUEST_DETAIL",0)
local checks=0
while #s.timers>0 and checks<8 do advanceOneCheck(s);checks=checks+1 end
check(checks==8 and #s.timers==0 and s.sent==0,"a window that never opens stops the readiness checks")

local q
s, q = fixture()
q.On = function() end
q._perf = { log = 4, tracker = 2 }
s.settings.perfPreset = "full"
assert(loadfile(root .. "/Diagnostics.lua"))("QuestingGate", q)
s:open(201)
s:flush()
s:fire("QUEST_ACCEPTED", 1, 201)
local report = q.DiagDump("slash")
local steps = report.questInteractions
check(#steps == 3 and steps[1].step == "QUEST_DETAIL" and steps[2].step == "Accept quest"
    and steps[3].step == "QUEST_ACCEPTED" and steps[3].questID == 201,
    "manual report retains event sequence and distinguishes acceptance request from confirmation")
check(report.performance.preset == "full" and report.performance.log == 4,
    "manual report includes the chosen preset and live map counters")
for _ = 1, 30 do s:fire("QUEST_FINISHED") end
check(#q.QuestInteractionTrace() == 24 and #steps == 3, "trace is bounded and earlier snapshots stay intact")
check(q.DiagDump("login").questInteractions == nil, "automatic reports omit the interaction trace")

for _,label in ipairs(failed) do print('FAIL: '..label) end
print(string.format('quest pickup: %d passed, %d failed (simulated native event order; no client verification)',passed,#failed))
assert(#failed==0,'quest pickup checks failed')
