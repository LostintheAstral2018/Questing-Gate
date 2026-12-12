-- Questing Gate - Looking for help message (2.0.7, Week 21).
--
-- An optional, ready-made message for when a step needs a group: a dungeon
-- stop, an elite or group quest. Pressing "Ask for help" (guide window) or
-- typing /qg ask puts the message in your chat box. Nothing is sent: you
-- pick the channel (/1, /p, /g ...) and press Enter, or Escape to drop it.
-- Not a group finder.
-- Copyright (c) 2026 Lost in the Astral LLC. All rights reserved. See LICENSE.txt.
local _, QG = ...

local HM = {}
QG.HelpMsg = HM
HM.MAX = 250

local function plain(v)
    if v == nil or (QG.IsSecret and QG.IsSecret(v)) then return nil end
    if QG.Plain then v = QG.Plain(v) end
    return v
end
local function plainNum(v) return tonumber(plain(v)) end
local function plainStr(v) v = plain(v); return type(v) == "string" and v ~= "" and v or nil end

local function D() return QG.Data end
local function quest(id) local d = D(); return d and d.GetQuest and d.GetQuest(id) or nil end
local function questName(id)
    local q = quest(id)
    return (q and plainStr(q.name)) or (QG.QuestTitle and QG.QuestTitle(id)) or nil
end

-- The game's own tags for a quest in your log: elite, group, dungeon.
local function tagged(id)
    if C_QuestLog and C_QuestLog.GetQuestTagInfo then
        local ok, ti = pcall(C_QuestLog.GetQuestTagInfo, id)
        if ok and type(ti) == "table" then
            if ti.isElite then return "elite" end
            local name = plainStr(ti.tagName)
            local tag = tonumber(ti.tagID)
            if tag == 1 then return "group" end
            if tag == 81 then return "dungeon" end
            if tag == 62 or tag == 88 then return "raid" end
            if name then
                local kind = name:lower()
                if kind == "elite" or kind == "group" or kind == "dungeon" or kind == "raid" then return kind end
            end
        end
    end
    local q = quest(id)
    if q then
        if (tonumber(q.suggestedGroup) or 0) > 1 then return "group" end
        local t = tonumber(q.questTag or q.tag)
        if t == 1 then return "group" elseif t == 81 then return "dungeon" elseif t == 41 then return "pvp" end
    end
    return nil
end
HM.Tag = tagged

-- Does this guide step want a group?
function HM.StepNeedsHelp(s)
    if type(s) ~= "table" then return false end
    if s.k == "D" then return true end
    if s.u and (s.k == "A" or s.k == "C") then return true end
    if s.q and (s.k == "A" or s.k == "C") and tagged(s.q) then return true end
    return false
end

local function zoneOf(s)
    local GD = QG.Guide
    local t = GD and GD.Target and GD.Target(s)
    local m = (s and s.m) or (t and t.mapID)
    if m and C_Map and C_Map.GetMapInfo then
        local ok, info = pcall(C_Map.GetMapInfo, m)
        if ok and type(info) == "table" then return plainStr(info.name) end
    end
    return nil
end

local function whoAmI()
    local lv = plainNum(UnitLevel and QG.SV(UnitLevel("player")))
    local cls = UnitClass and plainStr((QG.SV(UnitClass("player"))))
    if lv and cls then return "level " .. lv .. " " .. cls end
    return lv and ("level " .. lv) or nil
end

-- The message for a step (or a quest id). Our words; names from your quest data.
function HM.Text(s)
    if type(s) == "number" then s = { k = "C", q = s } end
    if type(s) ~= "table" then return nil end
    local me = whoAmI()
    local tail = (me and (" I'm a " .. me .. ".") or "") .. " Whisper me if you'd like to team up."
    local msg
    if s.k == "D" then
        local GD = QG.Guide
        local g = GD and GD._dungeon and GD._dungeon(s)
        if not g then return nil end
        msg = "Looking for a group for " .. g.name .. " (levels " .. g.min .. "-" .. g.max .. ")." .. tail
    elseif s.q then
        local name = questName(s.q)
        if not name then return nil end
        local q = quest(s.q)
        local lvl = q and tonumber(q.level)
        local tag = tagged(s.q) or (s.u and "elite") or nil
        local zone = zoneOf(s)
        msg = "Looking for help with " .. name .. (lvl and (" (level " .. lvl .. (tag and (", " .. tag) or "") .. ")") or (tag and (" (" .. tag .. ")") or ""))
            .. (zone and (" in " .. zone) or "") .. "." .. tail
    else
        return nil
    end
    msg = msg:gsub("|", "")
    if #msg > HM.MAX then msg = msg:sub(1, HM.MAX) end
    return msg
end

-- Put the message in the chat box. Never sends.
function HM.Open(text)
    if type(text) ~= "string" or text == "" then return false end
    if ChatFrame_OpenChat then
        local ok = pcall(ChatFrame_OpenChat, text)
        if ok then return true end
    end
    local eb = ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow() or (DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.editBox)
    if eb and eb.SetText then
        if ChatEdit_ActivateChat then pcall(ChatEdit_ActivateChat, eb) end
        eb:SetText(text)
        return true
    end
    QG:Print(text)
    return false
end

-- The step you are on, else the first group / elite / dungeon quest in your log.
function HM.Pick()
    local GD = QG.Guide
    if GD and GD.On and GD.On() then
        local r = GD.Active()
        local s
        if r then local _; _, s = GD.Shown(r) end
        if s and HM.StepNeedsHelp(s) then return s end
    end
    for _, id in ipairs((QG.QuestLogIds and QG.QuestLogIds()) or {}) do
        if tagged(id) and not (QG.QuestIsComplete and QG.QuestIsComplete(id)) then return { k = "C", q = id } end
    end
    return nil
end

function HM.Ask(s)
    s = s or HM.Pick()
    local text = s and HM.Text(s)
    if not text then
        QG:Print("nothing here needs a group: /qg ask works on a dungeon stop or an elite or group quest.")
        return nil
    end
    HM.Open(text)
    return text
end
