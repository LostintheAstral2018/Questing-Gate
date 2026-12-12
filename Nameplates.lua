-- Questing Gate - Quest icons on needed enemies' nameplates and the target portrait.
-- Own LITA art. We NEVER parent to a nameplate or to TargetFrame: those frames
-- are protected in combat, and SetParent / SetPoint / Show / Hide on a child
-- of a protected frame is forbidden (the 1.6.0 blocked-action error). Every
-- icon lives on UIParent and is placed by reading the plate's screen position.
--
-- 2.0.0-beta.8: every widget method is type-checked and called with a real
-- self (colon-style, never a dotted GetName()). Per-plate work is pcall'd
-- so a single bad plate cannot throw through QUEST_LOG_UPDATE, NAME_PLATE_*
-- or the file-scope ticker and be reported as "failed to start".
local _, QG = ...

local pool, used = {}, 0
local assignments = {}   -- { f, region, from, ox, oy }
local targetIcon, targetRegion, targetFrom, targetOx, targetOy

-- Call a widget method with `obj` as self. Returns nil on a missing
-- method, a non-widget, or an error — never throws.
local function call(obj, method, ...)
    if obj == nil or type(method) ~= "string" then return nil end
    -- Strings and numbers are not frames; indexing them for GetName
    -- is never the right move (and a dotted call on a real frame is
    -- what produced "Usage: local name = self:GetName()" on Forever).
    local t = type(obj)
    if t ~= "table" and t ~= "userdata" then return nil end
    local fn
    local okGet, got = pcall(function() return obj[method] end)
    if okGet then fn = got end
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c, d, e = pcall(fn, obj, ...)
    if ok then return a, b, c, d, e end
    return nil
end

local function npcId(unit)
    if not unit or type(unit) ~= "string" or not UnitGUID then return nil end
    local ok, guid = QG.SV(pcall(UnitGUID, unit))
    if not ok or not guid then return nil end
    return QG.Providers and QG.Providers.NpcIdFromGuid and QG.Providers.NpcIdFromGuid(guid)
end

-- What mark to show: "available", "turnin", "objective", or nil.
local function markFor(id)
    if not id or not QG.Data then return nil, nil end
    local D = QG.Data
    for _, qid in ipairs(D.npcEnds and D.npcEnds[id] or {}) do
        if QG.QuestIsComplete and QG.QuestIsComplete(qid) then
            return "turnin", qid
        end
    end
    for _, ref in ipairs(D.npcObjectives and D.npcObjectives[id] or {}) do
        local idx = QG.QuestLogIndex and QG.QuestLogIndex(ref.questId)
        if idx then
            local finished
            if QG.QuestObjectives then
                local objs = QG.QuestObjectives(ref.questId) or {}
                for _, o in ipairs(objs) do
                    if ref.text and o.text and o.text:find(ref.text, 1, true) then finished = o.finished end
                end
            end
            if not finished then return "objective", ref.questId end
        end
    end
    for _, qid in ipairs(D.npcStarts and D.npcStarts[id] or {}) do
        if D.IsAvailable and D.IsAvailable(qid) then return "available", qid end
    end
    return nil, nil
end

local function applyIcon(tex, kind)
    if not tex then return end
    if tex.SetTexture then pcall(tex.SetTexture, tex, QG.MEDIA .. "qpins") end
    if kind == "available" then
        if tex.SetTexCoord then pcall(tex.SetTexCoord, tex, 0.25, 0.50, 0, 1) end
    elseif kind == "turnin" then
        if tex.SetTexCoord then pcall(tex.SetTexCoord, tex, 0, 0.25, 0, 1) end
    else
        if tex.SetTexture then pcall(tex.SetTexture, tex, QG.MEDIA .. "qdot") end
        if tex.SetTexCoord then pcall(tex.SetTexCoord, tex, 0, 1, 0, 1) end
    end
    if tex.Show then pcall(tex.Show, tex) end
end

-- Screen-space rect of a region, in UIParent coordinates. Read-only: safe in combat.
local function rectOf(region)
    if not region then return end
    local l, b, w, h = call(region, "GetRect")
    if l then return l, b, w, h end
    l = call(region, "GetLeft")
    local t = call(region, "GetTop")
    if not l or not t then return end
    w = call(region, "GetWidth") or 0
    h = call(region, "GetHeight") or 0
    local rs = call(region, "GetEffectiveScale") or 1
    local ps = (UIParent and call(UIParent, "GetEffectiveScale")) or 1
    if ps == 0 then ps = 1 end
    local s = rs / ps
    return l * s, (t - h) * s, w * s, h * s
end

-- Place our UIParent-owned frame next to a (possibly protected) region.
-- SetPoint is on OUR frame, relative to UIParent only — never to the region.
local function place(f, region, from, ox, oy)
    if not f then return end
    local l, b, w, h = rectOf(region)
    if not l then
        call(f, "Hide")
        return
    end
    ox, oy = ox or 0, oy or 0
    local x, y
    -- "to" is implied by 'from': LEFT sits on the region's right edge, TOPRIGHT on its top-right, etc.
    if from == "LEFT" then
        x, y = l + w + ox, b + h / 2 + oy
    elseif from == "RIGHT" then
        x, y = l + ox, b + h / 2 + oy
    elseif from == "TOPRIGHT" then
        x, y = l + w + ox, b + h + oy
    elseif from == "TOP" then
        x, y = l + w / 2 + ox, b + h + oy
    else
        x, y = l + w / 2 + ox, b + h / 2 + oy
    end
    call(f, "ClearAllPoints")
    call(f, "SetPoint", from, UIParent, "BOTTOMLEFT", x, y)
    call(f, "Show")
end

local function acquire()
    used = used + 1
    local f = pool[used]
    if not f then
        f = CreateFrame("Frame", nil, UIParent)
        f:SetSize(18, 18)
        f:SetFrameStrata("HIGH")
        f:SetFrameLevel((UIParent and call(UIParent, "GetFrameLevel") or 0) + 50)
        f.icon = QG.SafeCreateTexture(f, nil, "OVERLAY")
        f.icon:SetAllPoints()
        -- Never reparent. This frame stays on UIParent for its whole life.
        pool[used] = f
    end
    return f
end

local function releaseAll()
    for i = 1, #pool do
        local f = pool[i]
        if f then
            call(f, "Hide")
            call(f, "ClearAllPoints")
            -- parent stays UIParent; never SetParent here
        end
    end
    used = 0
    wipe(assignments)
end

local function plateFor(unit)
    if type(unit) ~= "string" or unit == "" then return nil end
    if C_NamePlate and C_NamePlate.GetNamePlateForUnit then
        local ok, p = pcall(C_NamePlate and C_NamePlate.GetNamePlateForUnit, unit)
        if ok and p ~= nil then
            local t = type(p)
            if t == "table" or t == "userdata" then return p end
        end
    end
    local n = unit:match("^nameplate(%d+)$") or unit:match("^NamePlate(%d+)$")
    if n then return _G["NamePlate" .. n] or _G["NamePlate" .. tonumber(n)] end
    return nil
end

-- The unit token for a nameplate frame ("nameplate3"), never the
-- frame's GetName() ("NamePlate3") used as if it were a unit.
-- Forever may omit namePlateUnitToken; we still must not call GetName
-- with a dotted call (that was the beta.7 chat error).
local function unitOf(plate)
    if type(plate) == "string" then
        if plate ~= "" then return plate end
        return nil
    end
    if plate == nil then return nil end
    local t = type(plate)
    if t ~= "table" and t ~= "userdata" then return nil end
    local unit = plate.namePlateUnitToken or plate.unitToken or plate.unit
    if type(unit) == "string" and unit ~= "" then return unit end
    local uf = plate.UnitFrame
    if type(uf) == "table" or type(uf) == "userdata" then
        if type(uf.unit) == "string" and uf.unit ~= "" then return uf.unit end
        local u = call(uf, "GetAttribute", "unit") or call(uf, "GetUnit")
        if type(u) == "string" and u ~= "" then return u end
    end
    local u = call(plate, "GetNamePlateUnitToken") or call(plate, "GetUnit")
        or call(plate, "GetAttribute", "unit")
    if type(u) == "string" and u ~= "" then return u end
    -- Last resort: frame name "NamePlate3" -> unit "nameplate3".
    -- Called WITH self, inside pcall (see `call`).
    local fname = call(plate, "GetName")
    if type(fname) == "string" then
        local n = fname:match("^[Nn]ame[Pp]late(%d+)$")
        if n then return "nameplate" .. tostring(tonumber(n)) end
    end
    return nil
end

local function assign(f, region, from, ox, oy, kind)
    assignments[#assignments + 1] = { f = f, region = region, from = from, ox = ox, oy = oy }
    applyIcon(f and f.icon, kind)
    place(f, region, from, ox, oy)
    if f and QG.Sparkle and QG.Sparkle.SetNameplateGlow then
        QG.Sparkle.SetNameplateGlow(f, kind == "objective" or kind == "turnin" or kind == "available")
    end
end

local function consider(plate, unit)
    if not plate then return end
    if not unit then unit = unitOf(plate) end
    if type(unit) ~= "string" or unit == "" then return end
    if UnitExists then
        local ok, exists = QG.SV(pcall(UnitExists, unit))
        if ok and not exists then return end
    end
    local id = npcId(unit)
    local kind = markFor(id)
    if not kind then return end
    local f = acquire()
    local anchor = plate.UnitFrame or plate
    assign(f, anchor, "LEFT", 2, 0, kind)
end

local function eachPlate(plates, fn)
    if type(plates) ~= "table" then return end
    local n = 0
    for _, plate in ipairs(plates) do
        n = n + 1
        fn(plate)
    end
    -- Some clients return a map, not an array; ipairs would skip them.
    if n == 0 then
        for _, plate in pairs(plates) do
            fn(plate)
        end
    end
end

local function refreshPlatesInner()
    releaseAll()
    if not QG:Get("nameplateIcons") then return end
    if not C_NamePlate or not C_NamePlate.GetNamePlates then
        for i = 1, 40 do
            local plate = _G["NamePlate" .. i]
            if plate and call(plate, "IsShown") then
                local unit = unitOf(plate) or ("nameplate" .. i)
                consider(plate, unit)
            end
        end
        return
    end
    local ok, plates = pcall(C_NamePlate and C_NamePlate.GetNamePlates)
    if not ok or plates == nil then return end
    -- A single unit token string, a frame, or a list.
    if type(plates) == "string" then
        consider(plateFor(plates), plates)
        return
    end
    local pt = type(plates)
    if pt ~= "table" then
        -- Unexpected object (Forever may change the return). Do not throw.
        return
    end
    eachPlate(plates, function(plate)
        if type(plate) == "string" then
            consider(plateFor(plate), plate)
        else
            consider(plate, unitOf(plate))
        end
    end)
end

local function refreshPlates()
    -- Outer pcall: a nameplate failure must never escape into
    -- QUEST_LOG_UPDATE / NAME_PLATE_* / the ticker / DATA_READY.
    local ok, err = pcall(refreshPlatesInner)
    if not ok and QG.RecordDebugError then
        -- Record quietly; do not NoteInitError (that is the "failed
        -- to start" chat line Scott saw in beta.7).
        pcall(QG.RecordDebugError, "nameplates refresh: " .. tostring(err), nil, "nameplates")
    end
    return ok
end

local function follow()
    for _, a in ipairs(assignments) do
        place(a.f, a.region, a.from, a.ox, a.oy)
    end
    if targetIcon and call(targetIcon, "IsShown") and targetRegion then
        place(targetIcon, targetRegion, targetFrom, targetOx, targetOy)
    end
end

local function refreshTargetInner()
    if not targetIcon then
        -- Always UIParent. Never TargetFrame (protected in combat).
        targetIcon = CreateFrame("Frame", "QuestingGateTargetIcon", UIParent)
        targetIcon:SetSize(22, 22)
        targetIcon:SetFrameStrata("HIGH")
        targetIcon:SetFrameLevel((UIParent and call(UIParent, "GetFrameLevel") or 0) + 50)
        targetIcon.icon = QG.SafeCreateTexture(targetIcon, nil, "OVERLAY")
        targetIcon.icon:SetAllPoints()
        targetIcon:Hide()
    end
    if not QG:Get("targetPortraitIcon") then
        call(targetIcon, "Hide"); targetRegion = nil; return
    end
    if not UnitExists then
        call(targetIcon, "Hide"); targetRegion = nil; return
    end
    local okEx, exists = QG.SV(pcall(UnitExists, "target"))
    if not okEx or not exists then
        call(targetIcon, "Hide"); targetRegion = nil; return
    end
    if UnitIsPlayer then
        local okP, isP = QG.SV(pcall(UnitIsPlayer, "target"))
        if okP and isP then
            call(targetIcon, "Hide"); targetRegion = nil; return
        end
    end
    local kind = markFor(npcId("target"))
    if not kind then call(targetIcon, "Hide"); targetRegion = nil; return end
    applyIcon(targetIcon.icon, kind)
    if _G.TargetFramePortrait then
        targetRegion, targetFrom, targetOx, targetOy = TargetFramePortrait, "TOPRIGHT", 6, 6
    elseif _G.TargetFrame then
        targetRegion, targetFrom, targetOx, targetOy = TargetFrame, "TOP", -88, -8
    else
        call(targetIcon, "Hide"); targetRegion = nil; return
    end
    place(targetIcon, targetRegion, targetFrom, targetOx, targetOy)
end

local function refreshTarget()
    local ok, err = pcall(refreshTargetInner)
    if not ok and QG.RecordDebugError then
        pcall(QG.RecordDebugError, "target icon refresh: " .. tostring(err), nil, "nameplates")
    end
    return ok
end

local acc, followAcc = 0, 0
local ticker = CreateFrame("Frame")

local function nameplatesWanted()
    return QG:Get("nameplateIcons") or QG:Get("targetPortraitIcon")
end

local function nameplatesOnUpdate(_, el)
    local ok, err = pcall(function()
        local shown = used > 0 or (targetIcon and call(targetIcon, "IsShown"))
        if not nameplatesWanted() and not shown then
            -- Drop the script so this frame costs nothing while unused.
            ticker:SetScript("OnUpdate", nil)
            return
        end
        -- Follow nameplate movement when an icon is up (read-only + SetPoint on us).
        followAcc = followAcc + (el or 0)
        if followAcc >= 0.10 then
            followAcc = 0
            if shown then follow() end
        end
        acc = acc + (el or 0)
        if acc < 0.75 then return end
        acc = 0
        if QG:Get("nameplateIcons") then refreshPlates() end
        if QG:Get("targetPortraitIcon") then refreshTarget() end
    end)
    if not ok and QG.RecordDebugError then
        pcall(QG.RecordDebugError, "nameplates ticker: " .. tostring(err), nil, "nameplates")
    end
end

local function ensureNameplateTicker()
    if nameplatesWanted() or used > 0 then
        if not ticker:GetScript("OnUpdate") then
            ticker:SetScript("OnUpdate", QG.GuardOnUpdate("Nameplates.lua:383", nameplatesOnUpdate))
        end
    end
end

ticker:SetScript("OnUpdate", QG.GuardOnUpdate("Nameplates.lua:388", nameplatesOnUpdate))

-- Several units can appear or disappear together. Scan the current set once.
local plateRefreshPending = false
local function queuePlateRefresh()
    if plateRefreshPending or not QG:Get("nameplateIcons") then return end
    plateRefreshPending = true
    local function go()
        plateRefreshPending = false
        if QG:Get("nameplateIcons") then refreshPlates() end
    end
    if QG.SafeAfter then
        QG.SafeAfter(0.05, go)
    elseif C_Timer and C_Timer.After then
        C_Timer.After(0.05, go)
    else
        go()
    end
end

QG:RegisterEvent("NAME_PLATE_UNIT_ADDED", function() ensureNameplateTicker(); queuePlateRefresh() end)
QG:RegisterEvent("NAME_PLATE_UNIT_REMOVED", queuePlateRefresh)
QG:RegisterEvent("PLAYER_TARGET_CHANGED", function() ensureNameplateTicker(); refreshTarget() end)
local npLogPending = false
QG:RegisterEvent("QUEST_LOG_UPDATE", function()
    if npLogPending then return end
    npLogPending = true
    local function go()
        npLogPending = false
        if QG:Get("nameplateIcons") then refreshPlates() end
        if QG:Get("targetPortraitIcon") then refreshTarget() end
    end
    if QG.SafeAfter then
        QG.SafeAfter(0.50, go)
    elseif C_Timer and C_Timer.After then
        C_Timer.After(0.50, go)
    else
        go()
    end
end)
QG:On("SETTING_CHANGED", function(key)
    if key == "*" or key == "nameplateIcons" or key == "targetPortraitIcon" or key == "questObjectSparkle" then
        if not QG:Get("nameplateIcons") then releaseAll() end
        ensureNameplateTicker()
        refreshPlates(); refreshTarget()
    end
end)
QG:On("DATA_READY", function() refreshPlates(); refreshTarget() end)

QG.Nameplates = {
    Refresh = function() refreshPlates(); refreshTarget() end,
    -- Exported for the beta.8 harness (unit-token resolution, no throw).
    UnitOf = unitOf,
    Call = call,
}
