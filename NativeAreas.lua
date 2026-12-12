-- Native quest-area markers. Blizzard's Forever FrameAPIQuestPOI exposes
-- point containment (UpdateMouseOverTooltip), not polygon vertices/centers.
-- Sample that exact native coverage, then find its connected regions. Never
-- describe database spawn averages as native blob centers.
-- Source: Gethe/wow-ui-source forever, FrameAPIQuestPOIDocumentation.lua
-- c4a2d9fb965a1c5367039d01319251c03488f97b, inspected 2026-11-23.
local _, QG = ...
local NA = {GRID=128, SLICE=512}
QG.NativeAreas = NA
local probe, pending, cache, epoch = nil, nil, nil, 0
local scanRevision, scanPOIs = 0, nil

local function plain(v)
    if QG.Plain then return QG.Plain(v) end
    return v
end
local function later(fn)
    if C_Timer and C_Timer.After then C_Timer.After(0,fn);return true end
    return false
end
local function clearProbe()
    if probe then
        pcall(probe.DrawNone,probe)
        if probe.Hide then probe:Hide() end
    end
end
function NA:Cancel()
    epoch=epoch+1;pending=nil;clearProbe();self.status="idle"
end
function NA:Invalidate()
    cache=nil;self:Cancel()
end
local function acquire(host,art,mapID,ids)
    if not probe then
        for _,kind in ipairs({"QuestPOIFrame","Blob"}) do
            local ok,f=pcall(CreateFrame,kind,nil,host)
            if ok and f and f.SetMapID and f.DrawNone and f.DrawBlob and f.UpdateMouseOverTooltip then
                probe=f;break
            elseif ok and f and f.Hide then f:Hide() end
        end
    end
    if not probe then return false end
    local ok,bound=pcall(function()
        probe:SetParent(host)
        probe:ClearAllPoints();probe:SetAllPoints(art)
        local w,h=art:GetSize();probe:SetSize(w,h)
        if probe.EnableMouse then probe:EnableMouse(false) end
        if probe.EnableMouseClicks then probe:EnableMouseClicks(false) end
        if probe.SetAlpha then probe:SetAlpha(0) end
        if probe.EnableMerging then probe:EnableMerging(true) end
        if probe.EnableSmoothing then probe:EnableSmoothing(true) end
        probe:SetMapID(mapID)
        if probe.GetMapID then
            local actual=tonumber(plain(probe:GetMapID()))
            if actual and actual~=mapID then return false end
        end
        probe:DrawNone()
        for _,id in ipairs(ids) do probe:DrawBlob(id,true) end
        probe:Show()
        return true
    end)
    if not ok or not bound then clearProbe();return false end
    return true
end

-- Testable production geometry path. visit(x,y) returns the native quest ID
-- covering this point; tick yields work and checks cancellation.
function NA.Sample(visit,n,tick)
    local cells,seen,regions,lookup={},{},{},{}
    for y=1,n do
        for x=1,n do
            local id=visit((x-.5)/n,(y-.5)/n)
            if id then cells[(y-1)*n+x]=id end
            tick()
        end
    end
    for start=1,n*n do
        if cells[start] and not seen[start] then
            local queue,head={start},1
            seen[start]=true
            local sx,sy,total,quests=0,0,0,{}
            while head<=#queue do
                local k=queue[head];head=head+1
                local x=(k-1)%n+1
                local y=math.floor((k-1)/n)+1
                sx,sy,total=sx+x-.5,sy+y-.5,total+1
                quests[cells[k]]=true
                local function add(nextK)
                    if cells[nextK] and not seen[nextK] then seen[nextK]=true;queue[#queue+1]=nextK end
                end
                if x>1 then add(k-1) end
                if x<n then add(k+1) end
                if y>1 then add(k-n) end
                if y<n then add(k+n) end
                tick()
            end
            -- Nearest covered sample to the area centroid. A crescent's
            -- mathematical centroid may be outside its filled area.
            local cx,cy=sx/total,sy/total
            local best,bestD=nil,math.huge
            for _,k in ipairs(queue) do
                lookup[k]=#regions+1
                local x=(k-1)%n+.5
                local y=math.floor((k-1)/n)+.5
                local d=(x-cx)^2+(y-cy)^2
                if d<bestD then best,bestD=k,d end
                tick()
            end
            regions[#regions+1]={x=((best-1)%n+.5)/n,
                y=(math.floor((best-1)/n)+.5)/n,quests=quests,samples=total}
            if #regions>128 then return nil,"fragmented" end
        end
        tick()
    end
    regions.lookup,regions.grid=lookup,n
    return regions
end

local function membersOf(pins)
    local out={}
    for _,p in ipairs(pins) do
        if p.kind=="spawn" then
            if p.members and #p.members>0 then
                for _,m in ipairs(p.members) do out[#out+1]=m end
            else out[#out+1]=p end
        end
    end
    return out
end
local function replacement(pins,regions,mapID,selected)
    local sources=membersOf(pins)
    local covered,out,firstByQuest,states={},{},{},{}
    for index,region in ipairs(regions) do
        states[index]={region=region,members={},seen={},bestD=math.huge}
        for id in pairs(region.quests) do covered[id]=true end
    end
    local function add(state,s)
        local key=tostring(s.questId)..":"..tostring(s.text or s.entityId or "")
        if not state.seen[key] and #state.members<200 then
            state.seen[key]=true;state.members[#state.members+1]=s
        end
        local region=state.region
        local d=((s.x or region.x)-region.x)^2+((s.y or region.y)-region.y)^2
        if s.questId==selected then d=d-3 end
        if d<state.bestD then state.best,state.bestD=s,d end
    end
    -- One pass over database references. Native raster labels supply the
    -- region at a coordinate; no region-by-spawn quadratic comparison.
    for _,s in ipairs(sources) do
        if not firstByQuest[s.questId] then firstByQuest[s.questId]=s end
        if type(s.x)=="number" and type(s.y)=="number" and s.x>=0 and s.x<=1 and s.y>=0 and s.y<=1 then
            local n=regions.grid
            local x=math.min(n,math.floor(s.x*n)+1)
            local y=math.min(n,math.floor(s.y*n)+1)
            local index=regions.lookup[(y-1)*n+x]
            local state=index and states[index]
            if state and state.region.quests[s.questId] then add(state,s) end
        end
    end
    for _,state in ipairs(states) do
        local region=state.region
        for id in pairs(region.quests) do
            if firstByQuest[id] then add(state,firstByQuest[id]) end
        end
        local best=state.best
        if not best then
            local id=region.quests[selected] and selected
            if not id then
                for qid in pairs(region.quests) do
                    if not id or qid<id then id=qid end
                end
            end
            local q=QG.Data and QG.Data.GetQuest and QG.Data.GetQuest(id)
            best={questId=id,name=q and q.name,iconKind="event"}
        end
        local entry={}
        for k,v in pairs(best) do entry[k]=v end
        entry.x,entry.y,entry.mapID=region.x,region.y,mapID
        entry.kind,entry.nativeArea,entry.count="spawn",true,nil
        entry.nativeAreaQuestIDs=region.quests
        entry.members={best}
        for _,member in ipairs(state.members) do
            if member~=best then entry.members[#entry.members+1]=member end
        end
        out[#out+1]=entry
    end
    for _,p in ipairs(pins) do
        local replace=p.kind=="spawn" and covered[p.questId]
        if p.kind=="spawn" and p.members then
            for _,member in ipairs(p.members) do
                if covered[member.questId] then replace=true;break end
            end
        end
        if not replace then
            out[#out+1]=p
        elseif p.members then
            -- A cluster may contain quests the native region did not cover.
            -- Preserve those objectives at their original coordinates.
            for _,member in ipairs(p.members) do
                if not covered[member.questId] then
                    local entry={}
                    for key,value in pairs(member) do entry[key]=value end
                    entry.kind,entry.mapID="spawn",entry.mapID or p.mapID or mapID
                    out[#out+1]=entry
                end
            end
        end
    end
    return out
end

-- The Atlas already paints the game's active POI while the area sampler runs.
-- Avoid drawing a second, conflicting position for that same quest meanwhile.
local function provisionalPins(pins,point)
    if not point then return pins end
    local kept={}
    for _,pin in ipairs(pins) do
        local onlyActive=pin.kind=="spawn" and not pin.edge and pin.questId==point.q
        for _,member in ipairs(pin.members or {}) do
            if member.questId~=point.q then onlyActive=false;break end
        end
        local x,y=pin.trueX or pin.x,pin.trueY or pin.y
        local differs=type(x)=="number" and type(y)=="number"
            and (math.abs(x-point.x)>=0.00001 or math.abs(y-point.y)>=0.00001)
        if onlyActive and differs then
            pending.reconcile=true
        else
            kept[#kept+1]=pin
        end
    end
    if #kept==#pins then return pins end
    return kept
end

function NA:Apply(host,art,mapID,questIDs,pins,_signature,selected,nativePOIStamp,point)
    local ids,allowed={},{}
    for _,id in ipairs(questIDs) do
        local ready=QG.Data and QG.Data.QuestReadyToTurnIn and QG.Data.QuestReadyToTurnIn(id)
        if not ready then ids[#ids+1]=id;allowed[id]=true end
    end
    table.sort(ids)
    local w,h=art:GetSize()
    local poiKey=tostring(mapID)..":"..(nativePOIStamp or "")
    local key=table.concat(ids,",")..":"..tostring(w)..":"..tostring(h)..":"..poiKey
    if cache and cache.key==key then
        if pending and pending.key~=key then self:Cancel() end
        if cache.regions and #cache.regions>0 then
            if cache.source~=pins or cache.selected~=selected then
                cache.decorated=replacement(pins,cache.regions,mapID,selected)
                cache.source,cache.selected=pins,selected
            end
            return cache.decorated
        end
        return pins
    end
    if point and not allowed[point.q] then point=nil end
    if pending and pending.key==key then return provisionalPins(pins,point) end
    self:Cancel()
    if #ids==0 or not C_Timer or not C_Timer.After or not acquire(host,art,mapID,ids) then
        self.status="unavailable";cache={key=key};return pins
    end
    local token=epoch
    scanRevision,scanPOIs=scanRevision+1,poiKey
    pending={key=key};self.status="sampling"
    local count,started=0,0
    local function clock()
        if debugprofilestop then
            local ok,value=pcall(debugprofilestop)
            value=plain(value)
            if ok and type(value)=="number" then return value end
        end
        return 0
    end
    local thread=coroutine.create(function()
        local function tick()
            count=count+1
            if count>=NA.SLICE or (count%8==0 and clock()-started>=1) then
                count=0;coroutine.yield()
            end
        end
        local function visit(x,y)
            local ok,id=pcall(probe.UpdateMouseOverTooltip,probe,x,y)
            if not ok then error("native point query unavailable") end
            id=plain(id)
            return type(id)=="number" and allowed[id] and id or nil
        end
        local regions,why=NA.Sample(visit,NA.GRID,tick)
        return regions,why
    end)
    local resume
    resume=function()
        if token~=epoch then return end
        if host.IsVisible and not host:IsVisible() then self:Cancel();return end
        if InCombatLockdown and InCombatLockdown() then
            -- Don't spend map-query work while fighting. The regular map
            -- refresh will restart after combat if this canvas is still open.
            self:Cancel();self.status="paused";return
        end
        started=clock()
        local ok,regions,why=coroutine.resume(thread)
        if not ok or coroutine.status(thread)=="dead" then
            local reconcile=pending and pending.reconcile
            pending=nil;clearProbe()
            cache={key=key,regions=ok and regions or nil}
            self.status=ok and (why or "ready") or "unavailable"
            if reconcile or (ok and regions and #regions>0) then QG:Fire("NATIVE_AREAS_READY") end
        else later(resume) end
    end
    later(resume)
    return provisionalPins(pins,point)
end

-- A native notification also covers changes to the blob shape when
-- the quest IDs and point coordinates are identical.
local refreshQueued, requestedRevision, requestedPOIs=false,nil,nil
local function changed()
    requestedRevision,requestedPOIs=scanRevision,scanPOIs
    if refreshQueued then return end
    refreshQueued=true
    local function apply()
        refreshQueued=false
        -- A scan of newer POI rows supersedes this notification. A new
        -- scan of the same rows (for example after zoom) still needs it.
        if requestedRevision~=scanRevision and requestedPOIs and requestedPOIs~=scanPOIs then return end
        NA:Invalidate()
        local map=QG.LogMap
        if map and map.RefreshPins and QG.MapCanvasShown and QG.MapCanvasShown() then
            map:RefreshPins(true)
        end
        if QG.MapIcons then QG.MapIcons:RefreshLog(true) end
    end
    if C_Timer and C_Timer.After then C_Timer.After(.15,apply) else apply() end
end
if QG.RegisterEvent then
    QG:RegisterEvent("QUEST_POI_UPDATE",changed)
    QG:RegisterEvent("PLAYER_REGEN_ENABLED",function() if NA.status=="paused" then changed() end end)
end
