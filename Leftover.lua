-- Questing Gate - Leftover quest-item marks (2.0.0-beta.36).
-- Quest items (item class "Quest") still in your bags after every quest
-- that uses them is turned in, or was dropped by you, get a small
-- frameless mark on the bag slot and a tooltip line:
--     "Quest item: no active use found in known quest data"
-- Nothing is ever deleted or moved. Bag frames are not reskinned: we only
-- add one small texture on the slot. Default bags, plus Baganator's
-- corner-widget API when it is loaded; any bag add-on that uses the game's
-- item tooltip gets the tooltip line. Work happens only while a bag is
-- open, coalesced after bag / quest changes.
-- Copyright (c) 2026 Lost in the Astral LLC. All rights reserved. See LICENSE.txt.
local _, QG = ...

local LO = {}
QG.Leftover = LO

LO.TEXT = "Quest item: no active use found in known quest data."
LO.COLOR = { 0.82, 0.90, 1.00 }   -- metallic silver-blue
local MARK = 15
local QUEST_CLASS = 12           -- Enum.ItemClass.Questitem

local cache = {}
LO.scans = 0

local function plain(v)
    if v == nil or (QG.IsSecret and QG.IsSecret(v)) then return nil end
    return v
end

local function charDB()
    local c = rawget(_G, "QuestingGateCharDB")
    if type(c) ~= "table" then return nil end
    c.abandoned = type(c.abandoned) == "table" and c.abandoned or {}
    return c
end

local function isQuestClass(itemId)
    if Enum and Enum.ItemClass and Enum.ItemClass.Questitem then QUEST_CLASS = Enum.ItemClass.Questitem end
    if not GetItemInfoInstant then return false end
    local ok, _, _, _, _, _, classID = pcall(GetItemInfoInstant, itemId)
    return ok and tonumber(plain(classID)) == QUEST_CLASS
end

-- true, "finished"/"abandoned" when every quest using the item is over.
function LO.IsLeftover(itemId)
    itemId = tonumber(plain(itemId))
    if not itemId or not QG:Get("leftoverMarks") then return false end
    local D = QG.Data
    if not D or not D.indexed or not D.itemUses then return false end
    local hit = cache[itemId]
    if hit ~= nil then return hit ~= false, hit or nil end
    local res = false
    if isQuestClass(itemId) then
        local uses = {}
        for _, q in ipairs(D.itemUses[itemId] or {}) do uses[#uses + 1] = q end
        local it = D.GetItem and D.GetItem(itemId)
        if it and tonumber(it.startQuest) then uses[#uses + 1] = tonumber(it.startQuest) end
        if #uses > 0 then
            local c = charDB()
            local why = "finished"
            for _, qid in ipairs(uses) do
                local q = D.GetQuest and D.GetQuest(qid)
                if D.InLog(qid) then res = nil; break end
                if D.IsQuestDone(qid) and not (D.IsRepeatable and D.IsRepeatable(q)) then
                    -- over
                elseif c and c.abandoned[qid] then
                    why = "abandoned"
                else
                    res = nil; break
                end
            end
            if res ~= nil then res = why end
        end
    end
    cache[itemId] = res or false
    return res and true or false, res or nil
end

------------------------------------------------------------------------
-- Bag slots (default bags)
------------------------------------------------------------------------
local function itemAt(bag, slot)
    if C_Container and C_Container.GetContainerItemID then
        local ok, id = pcall(C_Container.GetContainerItemID, bag, slot)
        if ok then return tonumber(plain(id)) end
    end
    if GetContainerItemID then
        local ok, id = pcall(GetContainerItemID, bag, slot)
        if ok then return tonumber(plain(id)) end
    end
    return nil
end

local function markOn(btn, on)
    local m = btn.qgLeftoverMark
    if not on then if m then m:Hide() end return end
    if not m then
        m = QG.SafeCreateTexture and QG.SafeCreateTexture(btn, nil, "OVERLAY", nil, 7) or btn:CreateTexture(nil, "OVERLAY", nil, 7)
        m:SetTexture(QG.MEDIA .. "leftover_mark")
        m:SetSize(MARK, MARK)
        m:SetPoint("TOPLEFT", btn, "TOPLEFT", 1, -1)
        btn.qgLeftoverMark = m
    end
    m:Show()
end

local function buttonsOf(frame)
    local list = {}
    if type(frame.Items) == "table" then
        for _, b in ipairs(frame.Items) do list[#list + 1] = b end
    else
        local name = frame.GetName and frame:GetName()
        local n = tonumber(frame.size) or 36
        for j = 1, n do
            local b = name and _G[name .. "Item" .. j]
            if b then list[#list + 1] = b end
        end
    end
    return list
end

function LO.UpdateFrame(frame)
    if not frame or not (frame.IsShown and frame:IsShown()) then return 0 end
    local marked = 0
    local fbag = frame.GetID and frame:GetID()
    for _, b in ipairs(buttonsOf(frame)) do
        local bag = (b.GetBagID and b:GetBagID()) or (b.GetParent and b:GetParent() and b:GetParent().GetID and b:GetParent():GetID()) or fbag
        local slot = b.GetID and b:GetID()
        local id = bag and slot and b.IsShown and b:IsShown() and itemAt(bag, slot)
        local on = id and LO.IsLeftover(id) or false
        markOn(b, on)
        if on then marked = marked + 1 end
    end
    return marked
end

local function bagFrames()
    local out = {}
    local n = tonumber(rawget(_G, "NUM_CONTAINER_FRAMES")) or 13
    for i = 1, n do
        local f = _G["ContainerFrame" .. i]
        if f then out[#out + 1] = f end
    end
    if _G.ContainerFrameCombinedBags then out[#out + 1] = _G.ContainerFrameCombinedBags end
    return out
end

function LO.UpdateAll()
    if not QG:Get("leftoverMarks") then
        for _, f in ipairs(bagFrames()) do for _, b in ipairs(buttonsOf(f)) do markOn(b, false) end end
        return 0
    end
    local total, any = 0, false
    for _, f in ipairs(bagFrames()) do
        if f.IsShown and f:IsShown() then any = true; total = total + LO.UpdateFrame(f) end
    end
    if any then LO.scans = LO.scans + 1 end
    return total
end

local pending = false
function LO.Queue()
    if pending then return end
    -- Nothing to do while every bag is closed.
    local open = false
    for _, f in ipairs(bagFrames()) do if f.IsShown and f:IsShown() then open = true; break end end
    if not open then return end
    pending = true
    local function run() pending = false; LO.UpdateAll() end
    if QG.SafeAfter then QG.SafeAfter(0.3, run) else run() end
end

------------------------------------------------------------------------
-- Tooltip line (any bag add-on that uses the game's item tooltip)
------------------------------------------------------------------------
function LO.AnnotateTooltip(tt, link)
    if not tt or not QG:Get("leftoverMarks") then return false end
    if not link and tt.GetItem then
        local ok, _, l = pcall(tt.GetItem, tt)
        link = ok and l or nil
    end
    link = plain(link)
    local id = type(link) == "string" and tonumber(link:match("item:(%d+)"))
    if not id or tt.qgLeftoverFor == id then return false end
    local leftover, why = LO.IsLeftover(id)
    if not leftover then return false end
    tt.qgLeftoverFor = id
    QG.SafeAddLine(tt, LO.TEXT, LO.COLOR[1], LO.COLOR[2], LO.COLOR[3], true)
    local caution = why == "abandoned"
        and "Keep it if you plan to retake an abandoned quest. Other quests may still need it."
        or "Check before deleting: other or future quests may still need this item."
    QG.SafeAddLine(tt, caution, LO.COLOR[1], LO.COLOR[2], LO.COLOR[3], true)
    if tt.Show then tt:Show() end
    return true
end

local hooked = false
local function hookTooltips()
    if hooked or not GameTooltip then return end
    hooked = true
    local function clear(tt) tt.qgLeftoverFor = nil end
    if GameTooltip.HookScript then
        pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipCleared", clear)
        pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetItem", function(tt) LO.AnnotateTooltip(tt) end)
    end
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Item, function(tt) LO.AnnotateTooltip(tt) end)
    end
end

------------------------------------------------------------------------
-- Hooks: default bag updates, Baganator corner widget
------------------------------------------------------------------------
local bagsHooked, baganator = false, false
local function hookBags()
    if bagsHooked then return end
    bagsHooked = true
    if type(rawget(_G, "ContainerFrame_Update")) == "function" and hooksecurefunc then
        pcall(hooksecurefunc, "ContainerFrame_Update", function(frame) if QG:Get("leftoverMarks") then LO.UpdateFrame(frame) end end)
    end
    for _, f in ipairs(bagFrames()) do
        if f.UpdateItems and hooksecurefunc then
            pcall(hooksecurefunc, f, "UpdateItems", function(self) if QG:Get("leftoverMarks") then LO.UpdateFrame(self) end end)
        end
        if f.HookScript then pcall(f.HookScript, f, "OnShow", function() LO.Queue() end) end
    end
end

function LO.HookBaganator()
    local B = rawget(_G, "Baganator")
    local api = type(B) == "table" and B.API
    if baganator or type(api) ~= "table" or type(api.RegisterCornerWidget) ~= "function" then return false end
    baganator = pcall(api.RegisterCornerWidget, "Questing Gate: leftover quest item", "questinggate_leftover",
        function(_, details)
            return details and LO.IsLeftover(details.itemID or (details.itemLink and tonumber(tostring(details.itemLink):match("item:(%d+)")))) or false
        end,
        function(itemButton)
            local t = itemButton:CreateTexture(nil, "OVERLAY")
            t:SetTexture(QG.MEDIA .. "leftover_mark")
            t:SetSize(MARK, MARK)
            return t
        end,
        { corner = "top_left", priority = 1 })
    return baganator
end

local function stale()
    wipe(cache)
    LO.Queue()
end
LO.Stale = stale
function LO._reset() wipe(cache); LO.scans = 0; pending = false end

-- Abandoned quests: removed from the log without a hand-in.
local turnedIn = {}
QG:RegisterEvent("QUEST_TURNED_IN", function(qid) qid = tonumber(plain(qid)); if qid then turnedIn[qid] = true end; stale() end)
QG:RegisterEvent("QUEST_ACCEPTED", function(a, b)
    local qid = tonumber(plain(b)) or tonumber(plain(a))
    local c = charDB()
    if c and qid then c.abandoned[qid] = nil end
    stale()
end)
function LO.OnRemoved(qid)
    qid = tonumber(plain(qid))
    if not qid then return end
    local function decide()
        local c = charDB()
        local D = QG.Data
        if c and not turnedIn[qid] and not (D and D.IsQuestDone and D.IsQuestDone(qid)) then
            c.abandoned[qid] = true
        end
        stale()
    end
    if QG.SafeAfter then QG.SafeAfter(1.0, decide) else decide() end
end
QG:RegisterEvent("QUEST_REMOVED", LO.OnRemoved)
QG:RegisterEvent("BAG_UPDATE_DELAYED", function() LO.Queue() end)
QG:On("DATA_READY", stale)
QG:On("LOGIN", function() hookTooltips(); hookBags(); LO.HookBaganator() end)
QG:RegisterEvent("ADDON_LOADED", function(name) if name == "Baganator" then LO.HookBaganator() end end)
QG:On("SETTING_CHANGED", function(key)
    if key == "leftoverMarks" or key == "*" then wipe(cache); LO.UpdateAll() end
end)
