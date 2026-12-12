-- Questing Gate - Safe API wrappers for the Forever client (Interface 16001).
-- Midnight-era restrictions: secret values in combat, C_* namespaces that
-- may be missing or behave differently, and APIs the simulator accepted
-- that the real client forbids. Each feature fails soft with one red
-- chat note and must never leave a blank screen.
local _, QG = ...

-- Secret values (Forever 1.60.1 / Midnight): tainted addon code may
-- store them and pass them to allowed widgets, but must not compare
-- (==, ~=, <, >), boolean-test a secret boolean, do arithmetic, take
-- #, use them as table keys, index them, or call them. The client
-- API is issecretvalue (and canaccessvalue). The older name issecret
-- is not present here; checking only that name was a no-op and let
-- compares throw "attempt to compare local '?' (a secret string
-- value, while execution tainted by QuestingGate)".
-- When a value is secret we skip it (or pass it straight to a widget
-- via pcall) instead of erroring.

function QG.IsSecret(v)
    if v == nil then return false end
    local fn = rawget(_G, "issecretvalue")
    if type(fn) ~= "function" then fn = rawget(_G, "issecret") end
    if type(fn) == "function" then
        local ok, r = pcall(fn, v)
        if ok then return r and true or false end
    end
    local can = rawget(_G, "canaccessvalue")
    if type(can) == "function" then
        local ok, r = pcall(can, v)
        -- false means the caller may not operate on the value (a
        -- secret, when tainted). true means it is safe to inspect.
        if ok and r == false then return true end
        if ok and r == true then return false end
    end
    -- Last resort: a compare that throws is treated as secret.
    local ok = pcall(function() local _ = (v == v) end)
    return not ok
end

function QG.IsSecretTable(v)
    if type(v) ~= "table" then return false end
    local fn = rawget(_G, "issecrettable")
    if type(fn) == "function" then
        local ok, r = pcall(fn, v)
        if ok then return r and true or false end
    end
    return QG.IsSecret(v)
end

-- A value we may compare, match, concat, or use as a table key.
-- Secrets become nil.
function QG.Plain(v)
    if v == nil or QG.IsSecret(v) then return nil end
    return v
end

-- Safe == / < that never throw on secrets. Secrets do not equal
-- anything (including each other) and sort after plain values.
function QG.SafeEqual(a, b)
    if QG.IsSecret(a) or QG.IsSecret(b) then return false end
    local ok, r = pcall(function() return a == b end)
    return ok and r and true or false
end

function QG.SafeLess(a, b)
    local sa, sb = QG.IsSecret(a), QG.IsSecret(b)
    if sa and sb then return false end
    if sa then return false end
    if sb then return true end
    if a == nil then a = "" end
    if b == nil then b = "" end
    local ok, r = pcall(function() return a < b end)
    return ok and r and true or false
end

function QG.SafeNum(v, default)
    if v == nil or QG.IsSecret(v) then return default or 0 end
    local n = tonumber(v)
    if not n then return default or 0 end
    return n
end

function QG.SafeLower(s)
    s = QG.Plain(s)
    if type(s) ~= "string" then return "" end
    if strlower then
        local ok, r = pcall(strlower, s)
        if ok and type(r) == "string" then return r end
    end
    local ok, r = pcall(function() return s:lower() end)
    if ok and type(r) == "string" then return r end
    return ""
end

function QG.SafeFind(s, pat, init, plain)
    s = QG.Plain(s)
    if type(s) ~= "string" or s == "" then return nil end
    if pat ~= nil and QG.IsSecret(pat) then return nil end
    local ok, a, b, c = pcall(string.find, s, pat, init, plain)
    if not ok then return nil end
    return a, b, c
end

function QG.SafeGetText(fs)
    if not fs or not fs.GetText then return nil end
    local ok, t = pcall(fs.GetText, fs)
    if not ok then return nil end
    return QG.Plain(t)
end

-- Lua 5.1 xpcall does not take extra arguments; wrap them in a closure.
-- Errors are recorded for /qg errors and never re-thrown.
function QG.SafeCall(fn, ...)
    if type(fn) ~= "function" then return false end
    local n = select("#", ...)
    local a = { ... }
    local function thunk()
        return fn(unpack(a, 1, n))
    end
    local function onerr(err)
        local stack = ""
        if type(debugstack) == "function" then
            local ok, s = pcall(debugstack, 3, 20, 20)
            if ok and type(s) == "string" then stack = s end
        elseif debug and debug.traceback then
            local ok, s = pcall(debug.traceback)
            if ok and type(s) == "string" then stack = s end
        end
        if QG.RecordDebugError then
            local first = QG.RecordDebugError(err, stack, "lua")
            if first and QG.NoteUncaughtOnce then QG.NoteUncaughtOnce() end
        end
        return err
    end
    return xpcall(thunk, onerr)
end

function QG.SafeSetScript(frame, handler, fn)
    if not frame or not frame.SetScript then return false end
    if fn == nil then
        return pcall(frame.SetScript, frame, handler, nil) and true or false
    end
    if type(fn) ~= "function" then return false end
    return pcall(frame.SetScript, frame, handler, function(...)
        QG.SafeCall(fn, ...)
    end) and true or false
end

function QG.SafeUnitGUID(unit)
    if not UnitGUID then return nil end
    local ok, g = QG.SV(pcall(UnitGUID, unit))
    if not ok then return nil end
    return QG.Plain(g)
end

function QG.SafeUnitName(unit)
    if not UnitName then return nil end
    local ok, n = QG.SV(pcall(UnitName, unit))
    if not ok then return nil end
    return QG.Plain(n)
end

function QG.HasAPI(a, b)
    local t = _G[a]
    if t == nil then return false end
    if b == nil then return t ~= nil end
    return type(t) == "table" and t[b] ~= nil
end

function QG.Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, r1, r2, r3, r4, r5 = pcall(fn, ...)
    if not ok then return nil end
    return r1, r2, r3, r4, r5
end

-- Run fn in pcall; one red note per feature name on failure.
function QG.GuardFeature(name, fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, r1, r2, r3, r4, r5 = pcall(fn, ...)
    if not ok then
        if QG.NoteInitError then QG.NoteInitError(name, r1) end
        return nil
    end
    return r1, r2, r3, r4, r5
end

-- Probe APIs we rely on. Silent unless a critical one is missing.
QG.Caps = QG.Caps or {}
function QG.ProbeForever()
    local c = QG.Caps
    c.C_QuestLog = not not (C_QuestLog and C_QuestLog.GetInfo)
    c.GetQuestLogTitle = not not GetQuestLogTitle
    c.C_Map = not not (C_Map and C_Map.GetBestMapForUnit)
    c.C_Container = not not (C_Container and C_Container.GetContainerNumSlots)
    c.C_GossipInfo = not not (C_GossipInfo and C_GossipInfo.GetAvailableQuests)
    c.C_EventUtils = not not (C_EventUtils and C_EventUtils.IsEventValid)
    c.C_VignetteInfo = not not (C_VignetteInfo and C_VignetteInfo.GetVignettes)
    c.secrets = not not (rawget(_G, "issecretvalue") or rawget(_G, "canaccessvalue") or rawget(_G, "issecret"))
    c.GetLootSourceInfo = not not GetLootSourceInfo
    c.C_MapExplorationInfo = not not (C_MapExplorationInfo and C_MapExplorationInfo.GetExploredMapTextures)
    c.C_Reputation = not not (C_Reputation and C_Reputation.GetFactionDataByID)
    c.C_Timer = not not (C_Timer and C_Timer.After)
    c.GetQuestsCompleted = not not GetQuestsCompleted
    c.SetShown = true  -- Frame:SetShown is probed per-frame, never assumed
    if not c.C_QuestLog and not c.GetQuestLogTitle then
        if QG.NoteInitError then
            QG.NoteInitError("quest log", "This version of the game does not provide the quest information Questing Gate needs.")
        end
    end
    return c
end


------------------------------------------------------------------------
-- 1.7.3: Forever / Classic quest-log helpers. Individual C_QuestLog
-- methods may be missing (Interface 16001, Classic 1.15-era with modern
-- C_ namespaces). These never error; they try C_QuestLog, then the
-- legacy globals, then return a safe default.
------------------------------------------------------------------------
local function okp(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c, d, e = pcall(fn, ...)
    if ok then return a, b, c, d, e end
end

local function titleFromIndex(i)
    if GetQuestLogTitle then
        local ok, title, level, suggested, isHeader, isCollapsed, isComplete, frequency, questID = pcall(GetQuestLogTitle, i)
        if not ok then return nil end
        if questID then
            return {
                title = title, level = level, isHeader = isHeader, isCollapsed = isCollapsed,
                isComplete = isComplete, frequency = frequency, questID = questID,
                suggestedGroup = suggested,
            }
        end
        -- Some Classic builds return questID later in the list; if we only
        -- got a title, we still return a header-like row without an id.
        if title then
            return { title = title, level = level, isHeader = isHeader, isComplete = isComplete, questID = questID }
        end
    end
    return nil
end

function QG.QuestLogEntryCount()
    if C_QuestLog and C_QuestLog.GetNumQuestLogEntries then
        local n = okp(C_QuestLog.GetNumQuestLogEntries)
        n = tonumber(n)
        if n then return n end
    end
    if GetNumQuestLogEntries then
        local n = okp(GetNumQuestLogEntries)
        n = tonumber(n)
        if n then return n end
    end
    return 0
end

function QG.QuestLogInfo(i)
    if not i then return nil end
    local info
    if C_QuestLog and C_QuestLog.GetInfo then
        info = okp(C_QuestLog.GetInfo, i)
    end
    if type(info) ~= "table" then
        info = titleFromIndex(i)
    end
    if type(info) == "table" then
        -- Forever / Classic builds sometimes use questId. Objective
        -- marks look up the log by questID, so normalise here.
        local id = info.questID or info.questId or info.QuestID
        if id then info.questID = tonumber(id) or id end
        return info
    end
    return nil
end

function QG.QuestIsOnQuest(id)
    if not id then return false end
    if C_QuestLog and C_QuestLog.IsOnQuest then
        local v = okp(C_QuestLog.IsOnQuest, id)
        if v ~= nil then return v and true or false end
    end
    if C_QuestLog and C_QuestLog.GetLogIndexForQuestID then
        local i = okp(C_QuestLog.GetLogIndexForQuestID, id)
        if i and tonumber(i) and tonumber(i) > 0 then return true end
    end
    if GetQuestLogIndexByID then
        local i = okp(GetQuestLogIndexByID, id)
        if i and tonumber(i) and tonumber(i) > 0 then return true end
    end
    local n = QG.QuestLogEntryCount()
    for i = 1, n do
        local info = QG.QuestLogInfo(i)
        if info and not info.isHeader and info.questID == id then return true end
    end
    return false
end

function QG.QuestIsFlaggedCompleted(id)
    if not id then return false end
    if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then
        local v = okp(C_QuestLog.IsQuestFlaggedCompleted, id)
        if v ~= nil then return v and true or false end
    end
    if IsQuestFlaggedCompleted then
        local v = okp(IsQuestFlaggedCompleted, id)
        if v ~= nil then return v and true or false end
    end
    return false
end

function QG.QuestIsComplete(id)
    if not id then return false end
    if C_QuestLog and C_QuestLog.IsComplete then
        local v = okp(C_QuestLog.IsComplete, id)
        if v ~= nil then return v and true or false end
    end
    if IsQuestComplete then
        local v = okp(IsQuestComplete, id)
        if v ~= nil then return v and true or false end
    end
    -- Classic GetQuestLogTitle: isComplete is 1 (done), -1 (failed), or nil.
    local n = QG.QuestLogEntryCount()
    for i = 1, n do
        local info = QG.QuestLogInfo(i)
        if info and info.questID == id then
            local c = info.isComplete
            if c == true or c == 1 then return true end
            return false
        end
    end
    return false
end

function QG.QuestTitle(id)
    if not id then return nil end
    if C_QuestLog and C_QuestLog.GetTitleForQuestID then
        local t = okp(C_QuestLog.GetTitleForQuestID, id)
        if t then return QG.Plain and QG.Plain(t) or t end
    end
    local n = QG.QuestLogEntryCount()
    for i = 1, n do
        local info = QG.QuestLogInfo(i)
        if info and info.questID == id and info.title then return info.title end
    end
    return nil
end

-- "0/15 Defias Highwayman slain" -> "0/", "15 Defias Highwayman slain", kern.
-- The game font sets "1" in a full-width digit cell, which reads as "0/ 15";
-- the tracker draws the two parts separately and pulls a leading "1" left.
-- Secret or non-matching text returns nil (draw it whole).
function QG.SplitObjectiveCount(text)
    if type(text) ~= "string" then return nil end
    if QG.IsSecret and QG.IsSecret(text) then return nil end
    local a, b, rest = text:match("^(%d+)%s*/%s*(%d+)(.*)$")
    if not a then return nil end
    local kern = (b:sub(1, 1) == "1") and -3 or 0
    return a .. "/", b .. rest, kern
end

function QG.QuestObjectives(id)
    if not id then return {} end
    if C_QuestLog and C_QuestLog.GetQuestObjectives then
        local v = okp(C_QuestLog.GetQuestObjectives, id)
        if type(v) == "table" then return v end
    end
    -- Classic: GetQuestLogLeaderBoard at the quest's log index.
    local idx
    if C_QuestLog and C_QuestLog.GetLogIndexForQuestID then
        idx = okp(C_QuestLog.GetLogIndexForQuestID, id)
    end
    if not idx and GetQuestLogIndexByID then
        idx = okp(GetQuestLogIndexByID, id)
    end
    if not idx or not GetNumQuestLeaderBoards or not GetQuestLogLeaderBoard then return {} end
    local n = okp(GetNumQuestLeaderBoards, idx) or 0
    local out = {}
    for i = 1, n do
        local text, objectiveType, finished = okp(GetQuestLogLeaderBoard, i, idx)
        out[#out + 1] = { text = text, type = objectiveType, finished = finished and true or false }
    end
    return out
end

function QG.QuestLogIds()
    local ids, n = {}, QG.QuestLogEntryCount()
    for i = 1, n do
        local info = QG.QuestLogInfo(i)
        if info and info.questID and not info.isHeader then
            ids[#ids + 1] = info.questID
        end
    end
    return ids
end

function QG.QuestLogIndex(id)
    if not id then return nil end
    if C_QuestLog and C_QuestLog.GetLogIndexForQuestID then
        local i = okp(C_QuestLog.GetLogIndexForQuestID, id)
        if i then return i end
    end
    if GetQuestLogIndexByID then
        local i = okp(GetQuestLogIndexByID, id)
        if i then return i end
    end
    local n = QG.QuestLogEntryCount and QG.QuestLogEntryCount() or 0
    for i = 1, n do
        local info = QG.QuestLogInfo and QG.QuestLogInfo(i)
        if info and info.questID == id then return i end
    end
    return nil
end



------------------------------------------------------------------------
-- 2.0.0-beta: Forever rejects nil or empty assets on Set*Texture,
-- a nil flags argument to SetFont, SetBackdrop on frames without
-- BackdropTemplate, SetColorTexture with a nil channel, and
-- SetSize / SetPoint with nil values. These helpers never pass a
-- bad argument; they no-op instead of throwing.
------------------------------------------------------------------------

local function isAsset(v)
    return (type(v) == "string" and v ~= "") or type(v) == "number"
end

function QG.SafeSetTexture(tex, asset, ...)
    if not tex or not tex.SetTexture then return false end
    if not isAsset(asset) then
        if tex.Hide then tex:Hide() end
        return false
    end
    local ok = pcall(tex.SetTexture, tex, asset, ...)
    return ok and true or false
end

local function safeBtnTex(method)
    return function(btn, asset, blend)
        if not btn or not btn[method] then return false end
        if not isAsset(asset) then return false end
        if blend == nil then
            return pcall(btn[method], btn, asset) and true or false
        end
        return pcall(btn[method], btn, asset, blend) and true or false
    end
end

QG.SafeSetHighlightTexture = safeBtnTex("SetHighlightTexture")
QG.SafeSetNormalTexture    = safeBtnTex("SetNormalTexture")
QG.SafeSetPushedTexture    = safeBtnTex("SetPushedTexture")
QG.SafeSetDisabledTexture  = safeBtnTex("SetDisabledTexture")

-- A font file the client can actually load. GameFontNormal is preferred;
-- STANDARD_TEXT_FONT and the Classic Friz/Arial faces are fallbacks.
-- We never cache a path that failed SetFont.
local fontFileCache

function QG.DefaultFontFile()
    if fontFileCache then return fontFileCache end
    local function ok(s) return type(s) == "string" and s ~= "" end
    local list = {}
    local function add(s)
        if ok(s) then
            for i = 1, #list do if list[i] == s then return end end
            list[#list + 1] = s
        end
    end
    if GameFontNormal and GameFontNormal.GetFont then
        local gf = GameFontNormal:GetFont()
        add(gf)
    end
    add(STANDARD_TEXT_FONT)
    add("Fonts\\FRIZQT__.TTF")
    add("Fonts\\FRIZQT__.ttf")
    add("Fonts\\ARIALN.TTF")
    -- First candidate is used as the default path; SafeSetFont will
    -- walk the rest if this one fails on a given FontString.
    fontFileCache = list[1] or "Fonts\\FRIZQT__.TTF"
    QG._fontFileFallbacks = list
    return fontFileCache
end

function QG.FontHasFace(fs)
    if not fs or not fs.GetFont then return false end
    local ok, file, size = pcall(fs.GetFont, fs)
    if not ok then return false end
    return type(file) == "string" and file ~= "" and (size == nil or (type(size) == "number" and size > 0))
end

function QG.SafeSetFont(fs, face, size, flags)
    if not fs or not fs.SetFont then return false end
    size = tonumber(size)
    if not size or size <= 0 then size = 12 end
    local function attempt(f, sz, fl)
        if type(f) ~= "string" or f == "" then return false end
        local ok, ret
        if fl ~= nil and fl ~= "" then
            ok, ret = pcall(fs.SetFont, fs, f, sz, fl)
        else
            ok, ret = pcall(fs.SetFont, fs, f, sz)
        end
        if not ok then return false end
        -- The real client returns 1 on success and nil/false when the
        -- file does not load. Some clients return nil on success too;
        -- trust GetFont when it reports a face.
        if QG.FontHasFace(fs) then return true end
        if ret == false then return false end
        -- No GetFont (or empty) and a truthy return: treat as success.
        return ret and true or false
    end
    local files, seen = {}, {}
    local function add(s)
        if type(s) == "string" and s ~= "" and not seen[s] then
            seen[s] = true
            files[#files + 1] = s
        end
    end
    add(face)
    add(QG.DefaultFontFile())
    if type(QG._fontFileFallbacks) == "table" then
        for i = 1, #QG._fontFileFallbacks do add(QG._fontFileFallbacks[i]) end
    end
    add(STANDARD_TEXT_FONT)
    add("Fonts\\FRIZQT__.TTF")
    add("Fonts\\ARIALN.TTF")
    local sizes = { size }
    local rounded = math.floor(size + 0.5)
    if rounded > 0 and rounded ~= size then sizes[#sizes + 1] = rounded end
    for i = 1, #files do
        for s = 1, #sizes do
            if attempt(files[i], sizes[s], flags) then return true end
        end
    end
    -- Last resort: copy a stock font object. The FontString can then
    -- take SetText even if our face path is unusable on this client.
    if fs.SetFontObject and GameFontNormal then
        local ok = pcall(fs.SetFontObject, fs, GameFontNormal)
        if ok and QG.FontHasFace(fs) then return true end
    end
    return QG.FontHasFace(fs)
end

-- Guarantee a FontString (or Font object) has a loaded face, so SetText
-- cannot throw "Font not set" on Forever. preferred is an optional Font
-- object or global name (our QGFont* or a stock GameFont*).
function QG.EnsureFont(fs, preferred)
    if not fs then return false end
    if QG.FontHasFace(fs) then return true end
    local fo = preferred
    if type(preferred) == "string" then fo = _G[preferred] end
    if fo and fo ~= fs and QG.FontHasFace(fo) and fs.SetFontObject then
        pcall(fs.SetFontObject, fs, fo)
        if QG.FontHasFace(fs) then return true end
    end
    if QG.SafeSetFont(fs, QG.DefaultFontFile(), 12) then return true end
    return QG.FontHasFace(fs)
end

-- Flatten a value the game, a database, or SavedVariables might hand us
-- into a single string Forever's SetText / AddLine will accept.
-- Tables of lines are joined with newlines (QuestieDB description and
-- objectivesText are arrays of paragraphs). Numbers are coerced.
-- Functions, userdata, and circular tables become "" — never
-- tostring(table), which is not valid SetText input and is useless on
-- screen.
function QG.AsText(v)
    -- Secret values cannot be inspected, compared, or concatenated.
    -- Callers that display text should prefer SafeSetText, which may
    -- pass a secret straight to the widget.
    if QG.IsSecret(v) then return "" end
    local seen = {}
    local function walk(x)
        if x == nil then return "" end
        if QG.IsSecret(x) then return "" end
        local ty = type(x)
        if ty == "string" then return x end
        if ty == "number" or ty == "boolean" then return tostring(x) end
        if ty ~= "table" then return "" end
        if QG.IsSecretTable(x) then return "" end
        if seen[x] then return "" end
        seen[x] = true
        local parts = {}
        local n = 0
        do
            local ok, len = pcall(function() return #x end)
            if ok and type(len) == "number" then n = len end
        end
        if n > 0 then
            for i = 1, n do
                local s = walk(x[i])
                if s ~= "" then parts[#parts + 1] = s end
            end
        else
            -- Keyed table: prefer a .text / .name string, then other values.
            for _, key in ipairs({ "text", "name", "title", "description", "objectivesText" }) do
                if x[key] ~= nil then
                    local s = walk(x[key])
                    if s ~= "" then parts[#parts + 1] = s; break end
                end
            end
            if #parts == 0 then
                for _, val in pairs(x) do
                    local s = walk(val)
                    if s ~= "" then parts[#parts + 1] = s end
                end
            end
        end
        return table.concat(parts, "\n")
    end
    return walk(v)
end

-- SetText only after a face is confirmed (FontStrings) and the value
-- has been flattened to a string. Returns false instead of throwing.
function QG.SafeSetText(fs, text)
    if not fs or not fs.SetText then return false end
    -- Widgets may accept secret values; we must not inspect them first.
    if QG.IsSecret(text) then
        return pcall(fs.SetText, fs, text) and true or false
    end
    local s = QG.AsText(text)
    -- FontStrings need a face. GameTooltip, EditBox and Button SetText
    -- do not: refusing those for a missing face would silently drop
    -- tooltip titles.
    local kind = fs._kind or (fs.GetObjectType and fs:GetObjectType())
    if kind == "FontString" then
        if not QG.EnsureFont(fs) then return false end
    end
    return pcall(fs.SetText, fs, s) and true or false
end

-- GameTooltip:SetText(text[, r, g, b, wrap]). Flatten text; pass colours
-- through. Does not EnsureFont (a tooltip is not a FontString).
function QG.SafeTooltipSetText(tip, text, r, g, b, wrap)
    if not tip or not tip.SetText then return false end
    if QG.IsSecret(text) then
        if r ~= nil then
            return pcall(tip.SetText, tip, text, r, g, b, wrap) and true or false
        end
        return pcall(tip.SetText, tip, text) and true or false
    end
    local s = QG.AsText(text)
    if r ~= nil then
        return pcall(tip.SetText, tip, s, r, g, b, wrap) and true or false
    end
    return pcall(tip.SetText, tip, s) and true or false
end

function QG.SafeAddLine(tip, text, r, g, b, wrap)
    if not tip or not tip.AddLine then return false end
    if QG.IsSecret(text) then
        if r ~= nil then
            return pcall(tip.AddLine, tip, text, r, g, b, wrap) and true or false
        end
        return pcall(tip.AddLine, tip, text) and true or false
    end
    local s = QG.AsText(text)
    if r ~= nil then
        return pcall(tip.AddLine, tip, s, r, g, b, wrap) and true or false
    end
    return pcall(tip.AddLine, tip, s) and true or false
end

function QG.SafeAddDoubleLine(tip, a, b, r1, g1, b1, r2, g2, b2)
    if not tip or not tip.AddDoubleLine then return false end
    return pcall(tip.AddDoubleLine, tip, QG.AsText(a), QG.AsText(b), r1, g1, b1, r2, g2, b2) and true or false
end

-- Every FontString we create starts with a stock inherit (GameFontNormal
-- or a named Blizzard font), so the client assigns a face immediately.
-- Our QGFont* / QGLog* objects are applied afterwards only when they
-- themselves have a loaded face. Never inherit a custom font name
-- that may have failed SetFont — Forever then hands back a faceless
-- string and the next SetText errors.
-- Apply a named Font object only when it has a loaded face, otherwise
-- keep the widget's existing face and fall back through EnsureFont.
function QG.SafeSetFontObject(widget, nameOrObj)
    if not widget then return false end
    local fo = nameOrObj
    if type(fo) == "string" then fo = _G[fo] end
    if fo and QG.FontHasFace(fo) and widget.SetFontObject then
        local ok = pcall(widget.SetFontObject, widget, fo)
        if ok then
            if QG.EnsureFont then QG.EnsureFont(widget, nameOrObj) end
            return QG.FontHasFace(widget)
        end
    end
    if QG.EnsureFont then return QG.EnsureFont(widget, nameOrObj) end
    return QG.FontHasFace(widget)
end

function QG.CreateFontString(parent, layer, style)
    if not parent or not parent.CreateFontString then return nil end
    layer = layer or "OVERLAY"
    local inherit = "GameFontNormal"
    local map = QG.FONT_INHERIT
    if type(style) == "string" and map and map[style] then
        inherit = map[style]
    elseif type(style) == "string" and style:sub(1, 2) ~= "QG" and _G[style] then
        inherit = style
    end
    if not _G[inherit] then
        inherit = (GameFontNormal and "GameFontNormal") or nil
    end
    local fs
    -- Native widget method, not QG.CreateFontString (that would recurse).
    if inherit then
        fs = parent:CreateFontString(nil, layer, inherit)
    else
        fs = parent:CreateFontString(nil, layer)
    end
    if type(style) == "string" and _G[style] and QG.FontHasFace(_G[style]) and fs.SetFontObject then
        pcall(fs.SetFontObject, fs, _G[style])
    end
    QG.EnsureFont(fs, style)
    return fs
end

function QG.SafeSetColorTexture(tex, r, g, b, a)
    if not tex or not tex.SetColorTexture then return false end
    if type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" then
        return false
    end
    if a == nil then
        return pcall(tex.SetColorTexture, tex, r, g, b) and true or false
    end
    if type(a) ~= "number" then return false end
    return pcall(tex.SetColorTexture, tex, r, g, b, a) and true or false
end

function QG.SafeSetBackdrop(frame, info)
    if not frame or not frame.SetBackdrop then return false end
    if type(info) ~= "table" then return false end
    local tmpl = frame._template or frame.GetObjectType and nil
    return pcall(frame.SetBackdrop, frame, info) and true or false
end

function QG.SafeSetSize(frame, w, h)
    if not frame or not frame.SetSize then return false end
    if type(w) ~= "number" then return false end
    if h == nil then h = w end
    if type(h) ~= "number" then return false end
    return pcall(frame.SetSize, frame, w, h) and true or false
end

function QG.SafeSetPoint(frame, point, ...)
    if not frame or not frame.SetPoint then return false end
    if type(point) ~= "string" or point == "" then return false end
    return pcall(frame.SetPoint, frame, point, ...) and true or false
end

-- Timer helper: C_Timer.After when the client has it, otherwise run
-- now so the work is not dropped. Never throws if C_Timer is missing.
function QG.SafeAfter(delay, fn)
    if type(fn) ~= "function" then return end
    delay = tonumber(delay) or 0
    local wrapped = function() QG.SafeCall(fn) end
    if C_Timer and C_Timer.After then
        pcall(C_Timer and C_Timer.After, delay, wrapped)
    else
        wrapped()
    end
end


-- Draw-layer sublevels on Forever (and every modern WoW client) must
-- be between -8 and 7. A value outside that range throws
-- "CreateTexture(): Sublevel must be between -8 and 7" and aborts
-- the calling LOGIN handler. beta.19's black underlay in QG:Decorate
-- used BACKGROUND -9, which is how the tracker (and the quest-log
-- window, on first open) failed to start.
QG.DRAW_SUBLEVEL_MIN = -8
QG.DRAW_SUBLEVEL_MAX = 7

function QG.ClampDrawSublevel(n)
    if n == nil then return nil end
    n = tonumber(n)
    if not n then return nil end
    if n < -8 then return -8 end
    if n > 7 then return 7 end
    return n
end

-- CreateTexture with the sublevel clamped. inherit may be nil.
function QG.SafeCreateTexture(parent, name, layer, inherit, sub)
    if not parent or type(parent.CreateTexture) ~= "function" then return nil end
    local csub = QG.ClampDrawSublevel(sub)
    if csub ~= nil then
        local ok, tex = pcall(parent.CreateTexture, parent, name, layer, inherit, csub)
        if ok then return tex end
    end
    if inherit then
        local ok, tex = pcall(parent.CreateTexture, parent, name, layer, inherit)
        if ok then return tex end
    end
    local ok, tex = pcall(parent.CreateTexture, parent, name, layer)
    if ok then return tex end
    return nil
end

function QG.SafeSetDrawLayer(region, layer, sub)
    if not region or type(region.SetDrawLayer) ~= "function" then return false end
    local csub = QG.ClampDrawSublevel(sub)
    if csub ~= nil then
        return pcall(region.SetDrawLayer, region, layer, csub) and true or false
    end
    return pcall(region.SetDrawLayer, region, layer) and true or false
end


-- Decorative frames that sit above the map (inset gold trim, rim, pin
-- host) must never eat the mouse. On Forever's modern engine, EnableMouse
-- is split into click/motion flags, and a parent Button can swallow
-- OnEnter unless it propagates motion to its children.
-- Forever blocks propagation changes in combat even on our decorative
-- frames. pcall does not prevent ADDON_ACTION_BLOCKED. Keep the latest
-- desired value per property, shared across all three mouse helpers.
local pendingMouse = setmetatable({}, {__mode = "k"})
local mouseMethods = {"EnableMouse", "EnableMouseWheel", "SetMouseClickEnabled",
    "SetMouseMotionEnabled", "SetPropagateMouseClicks", "SetPropagateMouseMotion"}
local function mouseLocked()
    return QG._inCombat or (InCombatLockdown and InCombatLockdown())
end
local function applyMouse(frame, desired)
    if mouseLocked() then return end
    for _, method in ipairs(mouseMethods) do
        if desired[method] ~= nil then
            local fn = frame[method]
            -- Unsupported methods need no retry on older clients.
            if not fn or pcall(fn, frame, desired[method]) then desired[method] = nil end
        end
    end
    if not next(desired) then pendingMouse[frame] = nil end
end
local function requestMouse(frame, changes)
    if not frame then return end
    local desired = pendingMouse[frame] or {}
    pendingMouse[frame] = desired
    for method, value in pairs(changes) do desired[method] = value end
    applyMouse(frame, desired)
end

function QG.PassMouse(frame)
    requestMouse(frame, {EnableMouse=false, EnableMouseWheel=false,
        SetMouseClickEnabled=false, SetMouseMotionEnabled=false,
        SetPropagateMouseClicks=true, SetPropagateMouseMotion=true})
end

function QG.SetMouseWheel(frame, enabled)
    requestMouse(frame, {EnableMouseWheel=enabled})
end

function QG.ReceiveMouse(frame)
    requestMouse(frame, {EnableMouse=true, SetMouseClickEnabled=true, SetMouseMotionEnabled=true})
end

function QG.PropagateMouseToChildren(frame)
    requestMouse(frame, {SetPropagateMouseClicks=true, SetPropagateMouseMotion=true})
end

-- SafeAPI loads before Core, so use a small dedicated event frame rather
-- than QG:RegisterEvent. A next-frame flush lets Core clear its combat flag.
local mouseEvents = CreateFrame("Frame")
mouseEvents:RegisterEvent("PLAYER_REGEN_ENABLED")
mouseEvents:SetScript("OnEvent", function()
    local function flush()
        if mouseLocked() then return end
        for frame, desired in pairs(pendingMouse) do applyMouse(frame, desired) end
    end
    if C_Timer and C_Timer.After then C_Timer.After(0, flush) else flush() end
end)

function QG.IsOurMapPin(frame)
    if type(frame) ~= "table" then return false end
    if frame.qgEntry or frame.qgQuest or frame._qgKind or frame.qgRare or frame.qgRarePin then return true end
    return false
end

function QG.MouseFocusIsOurPin()
    local focus
    if GetMouseFocus then
        local ok, f = pcall(GetMouseFocus)
        if ok then focus = f end
    end
    if not focus and GetMouseFoci then
        local ok, t = pcall(GetMouseFoci)
        if ok and type(t) == "table" then focus = t[1] end
    end
    local guard = 0
    while focus and guard < 8 do
        if QG.IsOurMapPin(focus) then return true end
        focus = focus.GetParent and focus:GetParent()
        guard = guard + 1
    end
    return false
end


------------------------------------------------------------------------
-- Secret-value hotfix (beta.33.5, Nov 14, 2026)
-- The client can hand tainted addon code "secret" values (GetUnitSpeed,
-- GetPlayerFacing, UnitHealth, map positions, Minimap:GetZoom, the combat
-- log ...). type() still says "number", pcall around the read does not
-- help: comparing or doing arithmetic on the value throws. Every such read
-- in Questing Gate goes through QG.SV, which turns a secret into nil
-- (unknown). And no per-frame handler may ever flood errors again: the
-- first error turns that handler off and is logged once.
------------------------------------------------------------------------
local function svSecret(v)
    if v == nil then return false end
    -- looked up on every call: cheap, and right even if the client adds them late
    local is = rawget(_G, "issecretvalue")
    if is then
        local ok, r = pcall(is, v)
        if ok and r then return true end
    end
    local can = rawget(_G, "canaccessvalue")
    if can then
        local ok, r = pcall(can, v)
        if ok and r == false then return true end
    end
    if type(v) == "table" then
        local tab = rawget(_G, "issecrettable")
        if tab then
            local ok, r = pcall(tab, v)
            if ok and r then return true end
        end
    end
    return false
end
QG.SVIsSecret = svSecret
local function svClean(v)
    if v == nil then return nil end
    if svSecret(v) then return nil end
    -- a position vector whose x / y are secret is an unknown position
    if type(v) == "table" then
        local x, y = rawget(v, "x"), rawget(v, "y")
        if (x ~= nil and svSecret(x)) or (y ~= nil and svSecret(y)) then return nil end
    end
    return v
end
function QG.SV(...)
    local n = select("#", ...)
    if n == 1 then return svClean((...)) end
    if n == 0 then return end
    if n == 2 then local a, b = ...; return svClean(a), svClean(b) end
    if n == 3 then local a, b, c = ...; return svClean(a), svClean(b), svClean(c) end
    if n == 4 then local a, b, c, d = ...; return svClean(a), svClean(b), svClean(c), svClean(d) end
    local t = { ... }
    for i = 1, n do t[i] = svClean(t[i]) end
    return unpack(t, 1, n)
end

QG.GuardErrors = QG.GuardErrors or {}
local guardPrinted = false
local function guardNote(tag, err)
    local msg = tostring(err)
    QG.GuardErrors[#QG.GuardErrors + 1] = { tag = tag, err = msg }
    if QG.RecordDebugError then pcall(QG.RecordDebugError, "[" .. tag .. "] " .. msg, "", "lua") end
    if not guardPrinted then
        guardPrinted = true
        local p = rawget(_G, "print")
        if p then pcall(p, "|cffD4AF37Questing Gate|r |cffff4040a background update stopped after an error (" .. tag .. "). Type /qg errors for details; /reload turns it back on.|r") end
    end
end
QG.GuardNote = guardNote

-- OnUpdate: the first error switches this handler off (no error floods).
-- One guard per handler function, so setting the same handler again
-- after an error does not switch it back on (only /reload does).
QG._guardOf = QG._guardOf or setmetatable({}, { __mode = "k" })
QG._guarded = QG._guarded or setmetatable({}, { __mode = "k" })
function QG.GuardOnUpdate(tag, fn)
    if type(fn) ~= "function" then return fn end
    if QG._guarded[fn] then return fn end
    local have = QG._guardOf[fn]
    if have then return have end
    local dead = false
    local g
    g = function(self, ...)
        if dead then return end
        local ok, err = pcall(fn, self, ...)
        if not ok then
            dead = true
            if type(self) == "table" and self.GetScript and self.SetScript then
                local okg, cur = pcall(self.GetScript, self, "OnUpdate")
                if okg and cur == g then pcall(self.SetScript, self, "OnUpdate", nil) end
            end
            guardNote(tag, err)
        end
    end
    QG._guardOf[fn] = g
    QG._guarded[g] = tag
    return g
end

-- C_Timer.NewTicker: the first error cancels the ticker.
function QG.GuardTicker(tag, fn)
    if type(fn) ~= "function" then return fn end
    local dead = false
    local g = function(ticker, ...)
        if dead then return end
        local ok, err = pcall(fn, ticker, ...)
        if not ok then
            dead = true
            if type(ticker) == "table" and ticker.Cancel then pcall(ticker.Cancel, ticker) end
            guardNote(tag, err)
        end
    end
    QG._guarded[g] = tag
    return g
end
