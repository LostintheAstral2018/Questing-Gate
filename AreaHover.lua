-- Questing Gate - Quest area tooltips (2.0.0-beta.33).
-- Hover a quest objective area on the Quest Log map, the world map or the
-- minimap and a game-style tooltip lists the quest(s) and what is needed
-- there, with progress: "Redridge Goulash: Tough Condor Meat 0/5".
-- Overlapping areas list every quest. The areas are the same ones our
-- objective icons come from (spawn spots, padded), so the active-quest
-- rule applies: only the shown quest's areas answer.
--
-- Cost: the hover check runs only while the Quest Log or world map is
-- open, or while the cursor is over the minimap, 10 times a second.
-- Copyright (c) 2026 Lost in the Astral LLC. All rights reserved. See LICENSE.txt.
local _, QG = ...

local AH = {}
QG.AreaHover = AH

local PAD, MIN_R, DOT_R = 0.012, 0.022, 0.028
local TICK = 0.1
local GOLD_HEX = "|cffffd100"
local WHITE = { 1, 1, 1 }
local GREEN = { 0.25, 1.00, 0.25 }

local function isSecret(v) return QG.IsSecret and QG.IsSecret(v) end

------------------------------------------------------------------------
-- Geometry
------------------------------------------------------------------------
local function inflate(pts)
    local cx, cy, n = 0, 0, #pts
    for i = 1, n do cx, cy = cx + pts[i].x, cy + pts[i].y end
    cx, cy = cx / n, cy / n
    local out = {}
    for i = 1, n do
        local dx, dy = pts[i].x - cx, pts[i].y - cy
        local r = math.sqrt(dx * dx + dy * dy)
        if r < 1e-6 then
            local a = (i / n) * 6.283185307179586
            out[i] = { x = cx + MIN_R * math.cos(a), y = cy + MIN_R * math.sin(a) }
        else
            local want = math.max(MIN_R, r + PAD)
            out[i] = { x = cx + dx / r * want, y = cy + dy / r * want }
        end
    end
    return out
end

local function inPoly(pts, x, y)
    local inside, n = false, #pts
    local j = n
    for i = 1, n do
        local a, b = pts[i], pts[j]
        if ((a.y > y) ~= (b.y > y)) and (x < (b.x - a.x) * (y - a.y) / ((b.y - a.y) ~= 0 and (b.y - a.y) or 1e-9) + a.x) then
            inside = not inside
        end
        j = i
    end
    return inside
end

local function areaOf(e)
    local pts = {}
    local members = (type(e.members) == "table" and #e.members > 0) and e.members or { e }
    for _, m in ipairs(members) do
        local x, y = tonumber(m.x), tonumber(m.y)
        if x and y then pts[#pts + 1] = { x = x, y = y } end
    end
    if #pts == 0 then return nil end
    if #pts >= 3 then
        local hull = (QG.Data and QG.Data.ConvexHull and QG.Data.ConvexHull(pts)) or pts
        if #hull >= 3 then return { poly = inflate(hull), entry = e } end
    end
    return { dots = pts, entry = e }
end
AH.AreaOf = areaOf

local function hit(area, x, y)
    if area.poly then return inPoly(area.poly, x, y) end
    for _, p in ipairs(area.dots or {}) do
        local dx, dy = p.x - x, p.y - y
        if dx * dx + dy * dy <= DOT_R * DOT_R then return true end
    end
    return false
end
AH.Hit = hit

local cache = { mapID = nil, t = -1, areas = nil, active = nil }
local function now() return (GetTime and GetTime()) or 0 end

function AH.Areas(mapID)
    local MI = QG.MapIcons
    if not mapID or not MI or not MI.CollectForMap then return {} end
    local active = QG.ActiveQuest and QG.ActiveQuest()
    if cache.mapID == mapID and cache.active == active and (now() - cache.t) < 1.0 and cache.areas then
        return cache.areas
    end
    local areas = {}
    for _, e in ipairs(MI:CollectForMap(mapID, nil) or {}) do
        if e.kind == "spawn" and not e.edge then
            local a = areaOf(e)
            if a then areas[#areas + 1] = a end
        end
    end
    cache.mapID, cache.active, cache.t, cache.areas = mapID, active, now(), areas
    return areas
end

------------------------------------------------------------------------
-- Text
------------------------------------------------------------------------
-- "Tough Condor Meat: 0/5" | "0/5 Tough Condor Meat" -> name, have, need
local function splitObjective(text)
    if type(text) ~= "string" or isSecret(text) then return nil end
    local name, h, n = text:match("^(.-):%s*(%d+)%s*/%s*(%d+)%s*$")
    if name then return name, tonumber(h), tonumber(n) end
    h, n, name = text:match("^(%d+)%s*/%s*(%d+)%s+(.+)$")
    if name then return name, tonumber(h), tonumber(n) end
    return text, nil, nil
end
AH.SplitObjective = splitObjective

local function norm(s)
    if type(s) ~= "string" or isSecret(s) then return "" end
    return (s:lower():gsub("[%d/:%s]+", " "):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function questName(id)
    local t = QG.QuestTitle and QG.QuestTitle(id)
    if type(t) ~= "string" or isSecret(t) then return "Quest " .. tostring(id) end
    return t
end

-- Lines for every quest in the areas under (x, y):
-- { text = "Redridge Goulash: Tough Condor Meat 0/5", done = bool }
function AH.LinesAt(mapID, x, y)
    local byQuest, order = {}, {}
    for _, a in ipairs(AH.Areas(mapID)) do
        if hit(a, x, y) then
            local e = a.entry
            local members = (type(e.members) == "table" and #e.members > 0) and e.members or { e }
            for _, m in ipairs(members) do
                local q = tonumber(m.questId or e.questId)
                if q then
                    if not byQuest[q] then byQuest[q] = { names = {} }; order[#order + 1] = q end
                    local n = norm(m.text)
                    if n ~= "" then byQuest[q].names[n] = m.text end
                end
            end
        end
    end
    local lines = {}
    local activeOnly = QG.MapIcons and QG.MapIcons.ActiveOnly and QG.MapIcons.ActiveOnly()
    local active = activeOnly and QG.ActiveQuest and QG.ActiveQuest()
    for _, q in ipairs(order) do
        if not active or q == active then
            local title = questName(q)
            local live = (QG.QuestObjectives and QG.QuestObjectives(q)) or {}
            local matched = {}
            for _, obj in ipairs(live) do
                local name, h, n = splitObjective(obj.text)
                local nn = norm(name)
                local hitName = false
                for want in pairs(byQuest[q].names) do
                    if nn ~= "" and (nn:find(want, 1, true) or want:find(nn, 1, true)) then hitName = true; break end
                end
                if hitName then
                    matched[#matched + 1] = { name = name, h = h, n = n, done = obj.finished }
                end
            end
            if #matched == 0 then
                -- No name match: list what is still to do for the quest.
                for _, obj in ipairs(live) do
                    if not obj.finished then
                        local name, h, n = splitObjective(obj.text)
                        matched[#matched + 1] = { name = name, h = h, n = n }
                    end
                end
            end
            if #matched == 0 then
                -- Not in your log (or nothing left): the area's own label.
                for _, raw in pairs(byQuest[q].names) do
                    local name = splitObjective(raw)
                    matched[#matched + 1] = { name = name }
                end
            end
            if #matched == 0 then
                lines[#lines + 1] = { text = GOLD_HEX .. title .. "|r" }
            end
            for _, m in ipairs(matched) do
                local tail = (m.h and m.n) and (" " .. m.h .. "/" .. m.n) or ""
                lines[#lines + 1] = { text = GOLD_HEX .. title .. ":|r " .. (m.name or "") .. tail, done = m.done }
            end
        end
    end
    return lines
end

------------------------------------------------------------------------
-- Tooltip
------------------------------------------------------------------------
local owned = nil
local function show(owner, lines)
    if not GameTooltip then return end
    GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
    for i, l in ipairs(lines) do
        local c = l.done and GREEN or WHITE
        if i == 1 then QG.SafeTooltipSetText(GameTooltip, l.text, c[1], c[2], c[3])
        else QG.SafeAddLine(GameTooltip, l.text, c[1], c[2], c[3]) end
        if i >= 12 then break end
    end
    GameTooltip:Show()
    owned = owner
end
local function release(owner)
    if owned == owner and GameTooltip and GameTooltip.GetOwner and GameTooltip:GetOwner() == owner then
        GameTooltip:Hide()
    end
    if owned == owner then owned = nil end
end
AH.Show, AH.Release = show, release

local function mouseFocus()
    if GetMouseFoci then
        local ok, t = pcall(GetMouseFoci)
        if ok and type(t) == "table" then return t[1] end
    end
    if GetMouseFocus then
        local ok, f = pcall(GetMouseFocus)
        if ok then return f end
    end
end

-- Someone else's tooltip (a pin, a RareScanner icon) wins.
local function busy(owner)
    local f = mouseFocus()
    if f and (f.qgEntry or f.qgQuest) then return true end
    if GameTooltip and GameTooltip.IsShown and GameTooltip:IsShown() then
        local o = GameTooltip.GetOwner and GameTooltip:GetOwner()
        if o and o ~= owner then return true end
    end
    return false
end

local function check(owner, mapID, x, y)
    if not mapID or not x or x < 0 or x > 1 or y < 0 or y > 1 or busy(owner) then
        release(owner)
        return
    end
    local lines = AH.LinesAt(mapID, x, y)
    if #lines == 0 then release(owner) return end
    show(owner, lines)
end
AH.Check = check

local function cursor()
    if not GetCursorPosition then return nil end
    local x, y = GetCursorPosition()
    return x, y
end

local function watcher(parent, fn)
    local f = CreateFrame("Frame", nil, parent)
    if f.EnableMouse then f:EnableMouse(false) end
    local acc = 0
    f:SetScript("OnUpdate", QG.GuardOnUpdate("AreaHover.lua:264", function(_, el)
        acc = acc + (el or 0)
        if acc < TICK then return end
        acc = 0
        if QG._perf then QG._perf.areaHover = (QG._perf.areaHover or 0) + 1 end
        fn()
    end))
    return f
end

-- Quest Log map (our L window): normalized cursor over the map art.
function AH.LogTick()
    local M = QG.LogMap
    local win = (M and M.HostWindow and M:HostWindow()) or QG.QuestLogFrame or _G.QuestingGateQuestLog
    if not M or not M.GetArt or not win then return end
    local art, _, mapID = M:GetArt()
    if not art or not art.GetLeft then release(win) return end
    local cx, cy = cursor()
    local l, t = art:GetLeft(), art:GetTop()
    local w, h = art:GetWidth() or 0, art:GetHeight() or 0
    if not cx or not l or not t or w <= 0 or h <= 0 then release(win) return end
    local s = (art.GetEffectiveScale and art:GetEffectiveScale()) or 1
    local x, y = (cx / s - l) / w, (t - cy / s) / h
    check(win, mapID or (M.GetMapID and M:GetMapID()), x, y)
end

-- World map: the canvas has its own normalized cursor.
function AH.WorldTick()
    local W = _G.WorldMapFrame
    local sc = W and W.ScrollContainer
    if not W or not sc or not sc.GetNormalizedCursorPosition then return end
    if sc.IsMouseOver and not sc:IsMouseOver() then release(W) return end
    local ok, x, y = pcall(sc.GetNormalizedCursorPosition, sc)
    local mapID = W.GetMapID and W:GetMapID()
    if not ok then release(W) return end
    check(W, mapID, x, y)
end

-- Minimap: inverse of the minimap pin placement.
function AH.MinimapTick()
    local mm = _G.Minimap
    if not mm then return end
    if mm.IsMouseOver and not mm:IsMouseOver() then release(mm) return end
    local MI = QG.MapIcons
    if not MI or not MI.MinimapCursorToMap or not QG:Get("mapMinimapIcons") then release(mm) return end
    local mapID, x, y = MI.MinimapCursorToMap()
    check(mm, mapID, x, y)
end

local logW, worldW, mmW, mapW
-- 2.0.0: the M window gets the same area hover as the L window's map.
function AH.AttachMapWindow(win)
    if win and not mapW then mapW = watcher(win, AH.LogTick) end
end
function AH.Attach()
    local win = QG.QuestLogFrame or _G.QuestingGateQuestLog
    if win and not logW then logW = watcher(win, AH.LogTick) end
    local W = _G.WorldMapFrame
    if W and not worldW then worldW = watcher(W, AH.WorldTick) end
    local mm = _G.Minimap
    if mm and not mmW and mm.HookScript then
        -- On UIParent (never a child of the minimap); runs only while the
        -- cursor is over the minimap.
        mmW = watcher(UIParent, AH.MinimapTick)
        mmW:Hide()
        pcall(mm.HookScript, mm, "OnEnter", function() mmW:Show() end)
        pcall(mm.HookScript, mm, "OnLeave", function() mmW:Hide(); release(mm) end)
    end
end

QG:On("LOGIN", function() AH.Attach() end)
QG:On("LOG_MAP_CHANGED", function() AH.Attach() end)
QG:RegisterEvent("PLAYER_ENTERING_WORLD", function() AH.Attach() end)
