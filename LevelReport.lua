-- Questing Gate - Leveling report (2.0.6, Week 20).
--
-- Time played, XP per hour, time per level, and how this run compares to
-- your last one (another of your characters on this account). Everything
-- stays in your own saved variables; nothing is sent anywhere.
--
-- Time played: the game tells addons your total only when someone asks
-- (/played). We never ask on our own (that would print in your chat); we
-- keep our own clock while you play, and the Sync button (or typing
-- /played) sets the true total.
--
-- The window is an ordinary frame in Questing Gate window art: gold rails
-- and corners, header plaque, textured #000000 interior, recessed wells,
-- a LITA button. It is placed once and never resized or moved; the bars
-- inside only change width out of combat.
--
-- Performance: events only add or subtract a number. The window redraws
-- when it opens, on level-up and XP (at most once a second), and every
-- 5 seconds while it is shown. Nothing ticks while it is hidden.
-- Copyright (c) 2026 Lost in the Astral LLC. All rights reserved. See LICENSE.txt.
local _, QG = ...

local LR = {}
QG.LevelReport = LR

LR.W, LR.H = 360, 352
LR.POS = { "TOPLEFT", "TOPLEFT", 380, -150 }
LR.ROWS = 8

local GOLD = QG.COLORS.goldText or { 1.00, 0.82, 0.00 }
local ICE = QG.COLORS.trivial or { 0.82, 0.90, 1.00 }
local GOLD_HEX, ICE_HEX = "|cffFFD100", "|cffD1E6FF"

local function plain(v)
    if v == nil or (QG.IsSecret and QG.IsSecret(v)) then return nil end
    if QG.Plain then v = QG.Plain(v) end
    return v
end
local function plainNum(v) return tonumber(plain(v)) end
local function plainStr(v) v = plain(v); return type(v) == "string" and v ~= "" and v or nil end
local function now() return plainNum(time and time()) or 0 end
local function level() return plainNum(UnitLevel and QG.SV(UnitLevel("player"))) or 1 end
local function inCombat() return InCombatLockdown and InCombatLockdown() and true or false end
local function on() return QG:Get("levelReport") and true or false end

local function dur(sec)
    local PL = QG.Planner
    if PL and PL.FormatDuration then return PL.FormatDuration(sec) or "-" end
    return tostring(math.floor((sec or 0) / 60)) .. "m"
end
local function commas(n)
    if QG.QuestXP and QG.QuestXP.Commas then return QG.QuestXP.Commas(n) end
    return tostring(math.floor(n + 0.5))
end

------------------------------------------------------------------------
-- Saved data
------------------------------------------------------------------------
local function me()
    local name = plainStr(UnitName and QG.SV(UnitName("player"))) or "?"
    local realm = plainStr(GetRealmName and GetRealmName()) or ""
    return realm .. "-" .. name, name
end

local function rec()
    local db = rawget(_G, "QuestingGateCharDB")
    if type(db) ~= "table" then return nil end
    local r = db.levelReport
    if type(r) ~= "table" then r = { played = 0, levels = {} }; db.levelReport = r end
    if type(r.levels) ~= "table" then r.levels = {} end
    r.played = plainNum(r.played) or 0
    return r
end

local function runs()
    local db = rawget(_G, "QuestingGateDB")
    if type(db) ~= "table" then return nil end
    if type(db.levelRuns) ~= "table" then db.levelRuns = {} end
    return db.levelRuns
end

-- Our played clock: the last known total plus the time since, while you play.
local session -- epoch when this session's clock started
function LR.Played()
    local r = rec(); if not r then return 0 end
    return r.played + (session and math.max(0, now() - session) or 0)
end

local function bank()
    local r = rec(); if not (r and session) then return end
    r.played = LR.Played(); session = now()
end

local function publish(top)
    local r, R = rec(), runs()
    if not (r and R) then return end
    local key, name = me()
    local cls = plainStr(UnitClass and select(1, QG.SV(UnitClass("player"))))
    local race = plainStr(UnitRace and select(1, QG.SV(UnitRace("player"))))
    local copy = {}
    for L, v in pairs(r.levels) do copy[L] = v end
    R[key] = { name = name, class = cls, race = race, levels = copy, updated = now(), top = math.max(level(), top or 0) }
end

function LR.Start()
    if not on() then return end
    local r = rec(); if not r then return end
    session = now()
    if not r.levelStart and not r.started then
        -- recording starts mid-level: this level's time is unknown until /played
        r.started, r.startLevel = now(), level()
    end
end

function LR.OnLevelUp(newLevel)
    if not on() then return end
    local r = rec(); if not r then return end
    newLevel = plainNum(newLevel) or level()
    local played = LR.Played()
    if r.levelStart then
        local spent = played - r.levelStart
        if spent > 0 then r.levels[newLevel - 1] = math.floor(spent + 0.5) end
    end
    r.levelStart = played
    bank()
    publish(newLevel)
    LR.Redraw()
end

-- TIME_PLAYED_MSG: the game's true totals (you typed /played or pressed Sync).
function LR.OnTimePlayed(total, thisLevel)
    if not on() then return end
    local r = rec(); if not r then return end
    total, thisLevel = plainNum(total), plainNum(thisLevel)
    if not total then return end
    r.played = total; session = now(); r.synced = true
    if thisLevel then r.levelStart = total - thisLevel end
    LR.Redraw()
end

function LR.Sync()
    if inCombat() then return false end
    if RequestTimePlayed then pcall(RequestTimePlayed); return true end
    return false
end

------------------------------------------------------------------------
-- Numbers for the window (pure where it helps the tests)
------------------------------------------------------------------------
-- The most recent other character with times for some of the same levels.
function LR.LastRun(levels, R, selfKey)
    local best
    for key, run in pairs(R or {}) do
        if key ~= selfKey and type(run) == "table" and type(run.levels) == "table" then
            local shared = 0
            for L in pairs(run.levels) do if levels[L] then shared = shared + 1 end end
            if shared > 0 and (not best or (run.updated or 0) > (best.updated or 0)) then best = run end
        end
    end
    return best
end

-- "Levels 10-17: 6h 05m, Kaelith 7h 20m (1h 15m quicker)." or nil
function LR.CompareText(levels, run)
    if not run then return nil end
    local lo, hi, mine, theirs = nil, nil, 0, 0
    for L, v in pairs(levels) do
        local t = run.levels[L]
        if t then
            lo = (lo and math.min(lo, L)) or L; hi = (hi and math.max(hi, L)) or L
            mine, theirs = mine + v, theirs + t
        end
    end
    if not lo then return nil end
    local diff = theirs - mine
    local how = (math.abs(diff) < 60) and "about the same" or (dur(math.abs(diff)) .. (diff > 0 and " quicker" or " slower"))
    local span = (lo == hi) and ("Level " .. lo) or ("Levels " .. lo .. "-" .. (hi + 1))
    return span .. ": you " .. dur(mine) .. ", " .. (run.name or "your last run") .. " " .. dur(theirs) .. " (" .. how .. ")."
end

function LR.Lines()
    local r = rec() or { levels = {}, played = 0 }
    local out = {}
    local played = LR.Played()
    local here = r.levelStart and (played - r.levelStart) or nil
    out[1] = GOLD_HEX .. "Time played|r " .. dur(played) .. (r.synced and "" or " (recorded here; update for your full total)")
        .. (here and ("  ·  " .. GOLD_HEX .. "this level|r " .. dur(here)) or "")
    local PL = QG.Planner
    local rate = PL and PL.Rate and PL.Rate()
    local ttl = PL and PL.TimeToLevelText and PL.TimeToLevelText()
    if rate and rate > 0 then
        out[2] = GOLD_HEX .. "This hour|r " .. commas(math.floor(rate / 50 + 0.5) * 50) .. " XP an hour" .. (ttl and ("  ·  " .. ttl:gsub("^About", "about")) or "")
    else
        out[2] = GOLD_HEX .. "This hour|r " .. "XP an hour shows after a few minutes of play."
    end
    local n, sum = 0, 0
    for _, v in pairs(r.levels) do n = n + 1; sum = sum + v end
    out[3] = (n > 0) and (GOLD_HEX .. "Average|r " .. dur(sum / n) .. " a level over " .. n .. (n == 1 and " level" or " levels"))
        or (GOLD_HEX .. "Average|r " .. "after your next level-up.")
    return out
end

-- 2.0.7: one plain line for party chat (the Share button; you press it)
function LR.ShareText()
    local r = rec() or { levels = {} }
    local parts = { "My leveling report: level " .. level(), dur(LR.Played()) .. " played" }
    local PL = QG.Planner
    local rate = PL and PL.Rate and PL.Rate()
    if rate and rate > 0 then parts[#parts + 1] = commas(math.floor(rate / 50 + 0.5) * 50) .. " XP an hour" end
    local n, sum = 0, 0
    for _, v in pairs(r.levels) do n = n + 1; sum = sum + v end
    if n > 0 then parts[#parts + 1] = dur(sum / n) .. " a level on average (" .. n .. (n == 1 and " level" or " levels") .. ")" end
    return ((table.concat(parts, ", ") .. "."):gsub("|", ""))
end

function LR.Share()
    local PG = QG.PartyGuide
    if not PG then return false end
    return PG.SayInParty(LR.ShareText())
end

-- Last LR.ROWS finished levels, newest first: { level, mine, theirs }
function LR.Rows(levels, run)
    local list = {}
    for L, v in pairs(levels) do list[#list + 1] = { L, v, run and run.levels[L] or nil } end
    table.sort(list, function(a, b) return a[1] > b[1] end)
    while #list > LR.ROWS do table.remove(list) end
    return list
end

------------------------------------------------------------------------
-- The window
------------------------------------------------------------------------
local win
local function well(parent, x, y, w, h)
    local f = QG:LitaWell(parent)
    f:SetPoint("TOPLEFT", x, y); f:SetSize(w, h)
    return f
end

local function build()
    if win then return win end
    local W, H = LR.W, LR.H
    local f = CreateFrame("Frame", "QuestingGateLevelReport", UIParent)
    f:SetSize(W, H)
    f:SetPoint(LR.POS[1], UIParent, LR.POS[2], LR.POS[3], LR.POS[4])
    if f.SetFrameStrata then f:SetFrameStrata("MEDIUM") end
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f.deco = QG:Decorate(f, { scale = 0.3, title = "Leveling report", crest = false, titleFont = "QGLogPlaque",
                              titleColor = QG.COLORS.goldText })
    local fill = QG.SafeCreateTexture(f, nil, "BACKGROUND", nil, -6)
    fill:SetTexture(QG.MEDIA .. ((QG.INSET and QG.INSET.FILL) or "panel_fill"))
    fill:SetPoint("TOPLEFT", 6, -6); fill:SetPoint("BOTTOMRIGHT", -6, 6)
    f.fill = fill
    f.close = QG:LitaClose(f, 20, function() LR.Hide() end)
    f.close:SetPoint("TOPRIGHT", -10, -10)
    -- well 1: totals
    f.top = well(f, 16, -42, W - 32, 62)
    f.lines = {}
    for i = 1, 3 do
        local fs = QG.CreateFontString(f.top, "OVERLAY", "QGSetHelp")
        fs:SetPoint("TOPLEFT", 10, -8 - (i - 1) * 16); fs:SetWidth(W - 52); fs:SetJustifyH("LEFT")
        fs:SetTextColor(1, 1, 1)
        if fs.SetWordWrap then fs:SetWordWrap(false) end
        f.lines[i] = fs
    end
    -- well 2: time per level
    f.mid = well(f, 16, -110, W - 32, 26 + LR.ROWS * 16)
    f.head = QG.CreateFontString(f.mid, "OVERLAY", "QGSetHelp")
    f.head:SetPoint("TOPLEFT", 10, -7); f.head:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    QG.SafeSetText(f.head, "Time per level")
    f.legend = QG.CreateFontString(f.mid, "OVERLAY", "QGSetHelp")
    f.legend:SetPoint("TOPRIGHT", -10, -7); f.legend:SetJustifyH("RIGHT")
    f.legend:SetTextColor(ICE[1], ICE[2], ICE[3])
    f.rows = {}
    local BAR_X, BAR_W = 64, W - 32 - 64 - 100
    f.barW = BAR_W
    for i = 1, LR.ROWS do
        local y = -24 - (i - 1) * 16
        local row = {}
        row.lvl = QG.CreateFontString(f.mid, "OVERLAY", "QGSetHelp")
        row.lvl:SetPoint("TOPLEFT", 10, y); row.lvl:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
        row.mine = QG.SafeCreateTexture(f.mid, nil, "ARTWORK")
        row.mine:SetTexture(QG.MEDIA .. "bar_fill"); row.mine:SetPoint("TOPLEFT", BAR_X, y - 1); row.mine:SetHeight(7)
        row.theirs = QG.SafeCreateTexture(f.mid, nil, "ARTWORK")
        -- your last run: a thin ice line under your gold bar (solid ice, not tinted gold)
        if row.theirs.SetColorTexture then row.theirs:SetColorTexture(ICE[1], ICE[2], ICE[3], 0.9)
        else row.theirs:SetTexture(QG.MEDIA .. "bar_fill"); row.theirs:SetVertexColor(ICE[1], ICE[2], ICE[3]) end
        row.theirs._ice = true
        row.theirs:SetPoint("TOPLEFT", BAR_X, y - 9); row.theirs:SetHeight(3)
        row.val = QG.CreateFontString(f.mid, "OVERLAY", "QGSetHelp")
        row.val:SetPoint("TOPRIGHT", -10, y); row.val:SetJustifyH("RIGHT"); row.val:SetTextColor(1, 1, 1)
        f.rows[i] = row
    end
    -- well 3: compared with your last run
    f.cmp = well(f, 16, -(110 + 26 + LR.ROWS * 16 + 6), W - 32, 36)
    f.cmpText = QG.CreateFontString(f.cmp, "OVERLAY", "QGSetHelp")
    f.cmpText:SetPoint("TOPLEFT", 10, -7); f.cmpText:SetWidth(W - 52); f.cmpText:SetJustifyH("LEFT")
    f.cmpText:SetTextColor(ICE[1], ICE[2], ICE[3])
    if f.cmpText.SetWordWrap then f.cmpText:SetWordWrap(true) end
    if f.cmpText.SetMaxLines then pcall(f.cmpText.SetMaxLines, f.cmpText, 2) end
    -- Sync (asks the game for /played; never automatic)
    f.sync = QG:LitaButton(f, "Update time", 96, 24, function() LR.Sync() end)
    f.sync:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 18, 16)
    f.sync.tip = function(tt)
        QG.SafeTooltipSetText(tt, "Get total time played", GOLD[1], GOLD[2], GOLD[3])
        QG.SafeAddLine(tt, "Asks the game for your /played total (it prints in chat, as /played does).", ICE[1], ICE[2], ICE[3], true)
    end
    -- 2.0.7: share a one-line summary in party chat (only when you press it)
    f.share = QG:LitaButton(f, "Share", 96, 24, function() LR.Share() end)
    f.share:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 18 + 96 + 8, 16)
    f.share.tip = function(tt)
        QG.SafeTooltipSetText(tt, "Share with your party", GOLD[1], GOLD[2], GOLD[3])
        QG.SafeAddLine(tt, "Says one line in party chat: your level, time played, XP an hour and average time a level.", ICE[1], ICE[2], ICE[3], true)
    end
    f.ticker = 0
    f:SetScript("OnUpdate", QG.GuardOnUpdate("LevelReport.lua:318", function(self, el)
        self.ticker = self.ticker + (el or 0)
        if self.ticker < 5 then return end
        self.ticker = 0
        QG.SafeCall(LR.Redraw)
    end))
    f:Hide()
    win = f
    return f
end
LR._get = function() return win end

local pendingBars = false
local function setBars(f, rows)
    if inCombat() then pendingBars = true; return end
    pendingBars = false
    local most = 1
    for _, r in ipairs(rows) do most = math.max(most, r[2] or 0, r[3] or 0) end
    for i = 1, LR.ROWS do
        local row, r = f.rows[i], rows[i]
        if r then
            row.mine:SetWidth(math.max(1, f.barW * (r[2] / most))); row.mine:Show()
            if r[3] then row.theirs:SetWidth(math.max(1, f.barW * (r[3] / most))); row.theirs:Show() else row.theirs:Hide() end
        else
            row.mine:Hide(); row.theirs:Hide()
        end
    end
end

function LR.Redraw()
    if not (win and win:IsShown()) then return end
    if QG._perf then QG._perf.levelReport = (QG._perf.levelReport or 0) + 1 end
    local f = win
    local r = rec() or { levels = {} }
    local lines = LR.Lines()
    for i = 1, 3 do QG.SafeSetText(f.lines[i], lines[i] or ""); if QG.FitText then QG.FitText(f.lines[i], LR.W - 52, 9) end end
    local key = me()
    local run = LR.LastRun(r.levels, runs(), key)
    QG.SafeSetText(f.legend, run and (GOLD_HEX .. "you|r  ·  " .. (run.name or "last run")) or "")
    local rows = LR.Rows(r.levels, run)
    for i = 1, LR.ROWS do
        local row, x = f.rows[i], rows[i]
        if x then
            QG.SafeSetText(row.lvl, "Level " .. x[1])
            QG.SafeSetText(row.val, dur(x[2]) .. (x[3] and (ICE_HEX .. " / " .. dur(x[3]) .. "|r") or ""))
        else
            QG.SafeSetText(row.lvl, ""); QG.SafeSetText(row.val, "")
        end
    end
    if #rows == 0 then QG.SafeSetText(f.rows[1].val, ""); QG.SafeSetText(f.rows[1].lvl, "Your first level-up fills this in.") end
    setBars(f, rows)
    QG.SafeSetText(f.cmpText, LR.CompareText(r.levels, run)
        or "Compared with your last run: shows once another of your characters has level times.")
end

function LR.Show()
    if not on() then QG:Print("the leveling report is off (Settings, Leveling route)."); return nil end
    local f = build()
    f:Show()
    LR.Redraw()
    return f
end
function LR.Hide() if win then win:Hide() end end
function LR.Toggle() if win and win:IsShown() then LR.Hide() else LR.Show() end end

------------------------------------------------------------------------
-- Events (cheap)
------------------------------------------------------------------------
local xpQueued = false
QG:RegisterEvent("PLAYER_ENTERING_WORLD", function() if not session then LR.Start() end end)
QG:RegisterEvent("PLAYER_LEVEL_UP", function(newLevel) QG.SafeCall(LR.OnLevelUp, newLevel) end)
QG:RegisterEvent("TIME_PLAYED_MSG", function(total, thisLevel) QG.SafeCall(LR.OnTimePlayed, total, thisLevel) end)
QG:RegisterEvent("PLAYER_LOGOUT", function() bank(); publish() end)
QG:RegisterEvent("PLAYER_XP_UPDATE", function()
    if xpQueued or not (win and win:IsShown()) then return end
    xpQueued = true
    QG.SafeAfter(1, function() xpQueued = false; QG.SafeCall(LR.Redraw) end)
end)
QG:RegisterEvent("PLAYER_REGEN_ENABLED", function() if pendingBars then QG.SafeCall(LR.Redraw) end end)
QG:On("SETTING_CHANGED", function(key)
    if key == "levelReport" or key == "*" then
        if on() then
            if not session then LR.Start() end
        else
            bank()
            session = nil
            local r = rec()
            if r then r.levelStart = nil end -- disabled intervals cannot be assigned to a level
            LR.Hide()
        end
    end
end)

function LR._reset() session = nil; pendingBars = false; xpQueued = false; if win then win:Hide() end end
function LR._session(v) if v ~= nil then session = v end; return session end
