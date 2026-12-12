-- Questing Gate - Optional extras (2.0.0-beta).
-- Every feature in this file is behind its own on/off switch and defaults
-- OFF, unless a comment says otherwise. These are the P3 / previously
-- deferred items Scott asked us to finish for the beta. Each READY/LOGIN
-- hook is isolated by QG:Fire (one failure cannot stop the rest).
-- We never restyle Blizzard or other-addon windows (look rule). The
-- vendor reskin is NOT here; it stays gated off by QG.VENDOR_SKIN_ALLOWED.
--
-- 2.0.0-beta standing rule (Scott): do not build or retexture anything
-- WoW already does natively, or that RareScanner or Social Diary already
-- does, unless it is a clear improvement. We improve, not replace.
-- SKIPPED for that reason (code paths are no-ops; no Settings row):
--   vendorPriceTooltip — Classic already shows vendor sell price on tooltips.
--   classPortraits     — would retexture native unit portraits, no clear gain.
--   unexploredTint     — the game already has fog of war; we already have
--                        "Reveal unexplored map areas" using the game API.
--   worldMapUnlock     — would replace native WorldMapFrame behaviour; with
--                        our luxury log on (default), M opens OUR map anyway.
--   battlefieldMap     — would replace the native battleground minimap.
-- Instant quest text is a thin switch over the game's own CVar, not a
-- reimplementation. RareScanner pins on our L map are our own mirrors
-- (Compat.lua), not a redraw of RS frames. We never hook, hide,
-- reparent, restyle or move RareScanner's frames, alerts, or minimap
-- icons. Social Diary is not duplicated: we never
-- hook or delay its frames, and never read or write SocialDiaryDB.
-- My Journey was removed in 2.0.0-beta.4 (SD already journals people,
-- quests, levels and the road). Our duel/invite answers never
-- UnregisterEvent, so SD still logs from those game events.
local ADDON, QG = ...

local function on(key)
    return QG:Get(key) and true or false
end

local function safe(fn, ...)
    if type(fn) == "function" then
        local ok, a, b, c = pcall(fn, ...)
        if ok then return a, b, c end
    end
end

------------------------------------------------------------------------
-- Settings profiles. /qg profile save NAME, /qg profile load NAME,
-- /qg profile list, /qg profile delete NAME.
------------------------------------------------------------------------
local function profileStore()
    QuestingGateDB = QuestingGateDB or {}
    QuestingGateDB.profiles = QuestingGateDB.profiles or {}
    return QuestingGateDB.profiles
end

function QG.SaveProfile(name)
    if type(name) ~= "string" or name == "" then return false, "need a name" end
    name = name:gsub("^%s+", ""):gsub("%s+$", "")
    if name == "" then return false, "need a name" end
    -- Snapshot effective settings (defaults merged with overrides) so a
    -- later load restores keys that were still at default when we saved.
    local src = QG:Store()
    local copy = {}
    for k, v in pairs(QG.DEFAULTS or {}) do copy[k] = v end
    for k, v in pairs(src or {}) do copy[k] = v end
    -- Never persist a vendor-skin "on" while the look rule gates it off.
    if not QG.VENDOR_SKIN_ALLOWED then copy.vendorSkin = false end
    profileStore()[name] = { settings = copy, saved = time and time() or 0 }
    return true
end

function QG.LoadProfile(name)
    local p = profileStore()[name]
    if not p or type(p.settings) ~= "table" then return false, "no such profile" end
    local dest = QG:Store()
    -- Replace the store's known keys so we don't leave post-save changes behind.
    for k in pairs(QG.DEFAULTS or {}) do dest[k] = nil end
    for k, v in pairs(p.settings) do dest[k] = v end
    if not QG.VENDOR_SKIN_ALLOWED then dest.vendorSkin = false end
    if QG.Fire then QG:Fire("SETTING_CHANGED", "*") end
    return true
end

function QG.ListProfiles()
    local n = {}
    for k in pairs(profileStore()) do n[#n + 1] = k end
    table.sort(n)
    return n
end

function QG.DeleteProfile(name)
    local s = profileStore()
    if not s[name] then return false end
    s[name] = nil
    return true
end

------------------------------------------------------------------------
-- Data source preference (item 47). "auto" | "own" | "questiedb".
-- auto (default): QuestieDB if present, merged with our recorded data;
--                 otherwise our recorded data; otherwise none. Never errors
--                 when QuestieDB is missing.
-- own: recorded data only.
-- questiedb: QuestieDB if ready, otherwise fall back to own (no error).
-- useOwnDataOnly remains an alias for "own" so older settings still work.
------------------------------------------------------------------------
function QG.DataSourcePref()
    if QG:Get("useOwnDataOnly") then return "own" end
    local s = QG:Get("dataSource")
    if s == "own" or s == "questiedb" then return s end
    return "auto"
end

function QG.CycleDataSource()
    local cur = QG.DataSourcePref()
    local nxt = (cur == "auto" and "own") or (cur == "own" and "questiedb") or "auto"
    -- Clearing the alias so the cycle is the only source of truth.
    if QG.Store then
        local st = QG:Store()
        if st then st.useOwnDataOnly = false end
    end
    QG:Set("dataSource", nxt)
    if QG.Data and QG.Data.AutoSelect then QG.Data.AutoSelect() end
    return nxt
end

------------------------------------------------------------------------
-- Instant quest text. Uses the game CVar when present; otherwise a
-- hook that jumps gossip/quest text to the end. Default OFF.
------------------------------------------------------------------------
local savedInstant
local function applyInstantQuestText()
    if savedInstant == nil and GetCVar then
        local ok, v = pcall(GetCVar, "instantQuestText")
        if ok then savedInstant = v end
    end
    if not SetCVar then return end
    if InCombatLockdown and InCombatLockdown() then return end
    if on("instantQuestText") then
        pcall(SetCVar, "instantQuestText", "1")
    elseif savedInstant ~= nil then
        pcall(SetCVar, "instantQuestText", savedInstant)
    end
end

------------------------------------------------------------------------
-- Auto-resurrect, battleground release, accept summon. Default OFF.
-- Never in combat for protected calls; all pcall'd.
------------------------------------------------------------------------
QG:RegisterEvent("RESURRECT_REQUEST", function()
    if not on("autoRes") then return end
    if AcceptResurrect then pcall(AcceptResurrect) end
end)

QG:RegisterEvent("PLAYER_DEAD", function()
    if not on("bgRelease") then return end
    local inBG
    if C_PvP and C_PvP.IsBattleground then
        local ok, v = pcall(C_PvP and C_PvP.IsBattleground)
        inBG = ok and v
    end
    if not inBG and GetInstanceInfo then
        local ok, _, itype = pcall(GetInstanceInfo)
        inBG = ok and (itype == "pvp" or itype == "arena")
    end
    if inBG and RepopMe then pcall(RepopMe) end
end)

QG:RegisterEvent("CONFIRM_SUMMON", function()
    if not on("acceptSummon") then return end
    if ConfirmSummon then pcall(ConfirmSummon) end
end)

------------------------------------------------------------------------
-- Easy-delete: fill the confirmation box with the required DELETE
-- text so one click confirms. Default OFF. Never auto-clicks for you.
------------------------------------------------------------------------
local function hookEasyDelete()
    if QG._easyDeleteHooked then return end
    if not hooksecurefunc or not StaticPopup_Show then return end
    QG._easyDeleteHooked = true
    hooksecurefunc("StaticPopup_Show", function(which)
        if not on("easyDelete") then return end
        if type(which) ~= "string" then return end
        if which ~= "DELETE_ITEM" and which ~= "DELETE_GOOD_ITEM"
            and which ~= "DELETE_QUEST_ITEM" and which ~= "DELETE_GOOD_QUEST_ITEM" then
            return
        end
        local text = (DELETE_ITEM_CONFIRM_STRING or "DELETE")
        for i = 1, (STATICPOPUP_NUMDIALOGS or 4) do
            local f = _G["StaticPopup" .. i]
            if f and f.which == which and f.editBox and f.editBox.SetText then
                pcall(f.editBox.SetText, f.editBox, text)
            end
        end
    end)
end

------------------------------------------------------------------------
-- Train-all: learn every available trainer service. Default OFF.
-- A /qg trainall command also runs it once. We do not restyle the
-- trainer frame (look rule).
------------------------------------------------------------------------
function QG.TrainAllAvailable()
    if not GetNumTrainerServices or not BuyTrainerService then return 0 end
    if InCombatLockdown and InCombatLockdown() then return 0 end
    local n, bought = GetNumTrainerServices() or 0, 0
    for i = 1, n do
        local available
        if GetTrainerServiceInfo then
            local ok, _, _, category = pcall(GetTrainerServiceInfo, i)
            if ok then available = category end
        end
        -- Classic: GetTrainerServiceInfo returns name, rank, category, expanded
        -- where category is "available" / "unavailable" / "used".
        if available == "available" or available == true then
            if pcall(BuyTrainerService, i) then bought = bought + 1 end
        end
    end
    return bought
end

QG:RegisterEvent("TRAINER_SHOW", function()
    if not on("trainAll") then return end
    if C_Timer and C_Timer.After then
        C_Timer.After(0.15, function()
            if on("trainAll") then QG.TrainAllAvailable() end
        end)
    else
        QG.TrainAllAvailable()
    end
end)

------------------------------------------------------------------------
-- Chat timestamps, copy, and a recent-chat buffer. Default OFF.
-- Timestamps prefix our own hook only; we never rewrite other addons.
------------------------------------------------------------------------
local recentChat = {}
local RECENT_MAX = 200

local function hookChat()
    if QG._chatHooked then return end
    if not ChatFrame_AddMessageEventFilter and not hooksecurefunc then
        -- fallback: wrap default chat AddMessage
    end
    QG._chatHooked = true
    local function remember(text)
        if QG.IsSecret and QG.IsSecret(text) then return end
        recentChat[#recentChat + 1] = { t = (time and time()) or 0, text = tostring(text or "") }
        if #recentChat > RECENT_MAX then table.remove(recentChat, 1) end
    end
    if ChatFrame1 and ChatFrame1.AddMessage and hooksecurefunc then
        pcall(hooksecurefunc, ChatFrame1, "AddMessage", function(_, msg)
            remember(msg)
        end)
    end
    if ChatFrame_AddMessageEventFilter then
        local evs = { "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_WHISPER",
            "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_GUILD",
            "CHAT_MSG_RAID", "CHAT_MSG_CHANNEL", "CHAT_MSG_EMOTE" }
        local function stamp(_, _, msg, ...)
            -- Secret chat text cannot be compared, matched, or concatenated.
            if QG.IsSecret and QG.IsSecret(msg) then
                return false, msg, ...
            end
            if on("chatTimestamps") and type(msg) == "string" and not msg:find("^%[%d%d:%d%d") then
                local h, m
                if date then
                    h, m = date("%H"), date("%M")
                else
                    h, m = "00", "00"
                end
                msg = "[" .. tostring(h) .. ":" .. tostring(m) .. "] " .. msg
            end
            return false, msg, ...
        end
        for _, ev in ipairs(evs) do
            pcall(ChatFrame_AddMessageEventFilter, ev, stamp)
        end
    end
end

function QG.RecentChat()
    return recentChat
end

function QG.CopyRecentChat()
    local lines = {}
    for _, e in ipairs(recentChat) do lines[#lines + 1] = e.text end
    local blob = table.concat(lines, "\n")
    if ChatEdit_GetActiveWindow then
        local box = ChatEdit_GetActiveWindow()
        if box and box.SetText then pcall(box.SetText, box, blob) end
    end
    return blob
end

------------------------------------------------------------------------
-- Mute other players' Questie (or similar) chat messages. Default OFF.
-- Filters addon-channel / say-prefix lines that look like Questie output.
-- We never mute our own messages.
------------------------------------------------------------------------
local function hookQuestieMute()
    if QG._questieMuteHooked or not ChatFrame_AddMessageEventFilter then return end
    QG._questieMuteHooked = true
    local function filt(_, ev, msg, author, ...)
        if not on("muteQuestieMessages") then return false, msg, author, ... end
        if (QG.IsSecret and (QG.IsSecret(msg) or QG.IsSecret(author))) then
            return false, msg, author, ...
        end
        if type(msg) ~= "string" then return false, msg, author, ... end
        local me = (QG.SafeUnitName and QG.SafeUnitName("player")) or nil
        local authorP = (QG.Plain and QG.Plain(author)) or author
        if authorP and me and (QG.SafeEqual and QG.SafeEqual(authorP, me) or authorP == me) then
            return false, msg, author, ...
        end
        local l = (QG.SafeLower and QG.SafeLower(msg)) or ""
        if l ~= "" and (l:find("questie", 1, true) or l:find("|cff[0-9a-f]+%[questie%]")) then
            return true
        end
        return false, msg, author, ...
    end
    for _, ev in ipairs({ "CHAT_MSG_ADDON", "CHAT_MSG_SAY", "CHAT_MSG_PARTY",
        "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_CHANNEL",
        "CHAT_MSG_WHISPER", "CHAT_MSG_GUILD" }) do
        pcall(ChatFrame_AddMessageEventFilter, ev, filt)
    end
end

------------------------------------------------------------------------
-- Enhanced mail: a /qg mail command that collects gold and items from
-- the inbox when the mailbox is open. Default OFF for auto-collect;
-- the slash is always available when the mailbox is open.
------------------------------------------------------------------------
local mailboxOpen, mailboxSession = false, 0
local mailRun
local MAIL_INTERVAL, MAIL_WAIT_STEPS = 0.4, 20
local function mailNumber(v)
    if QG.IsSecret and QG.IsSecret(v) then return nil end
    return tonumber(v)
end
local function mailStop(reason)
    local r = mailRun
    mailRun = nil
    if r and QG.Print then
        QG:Print("mail: " .. reason .. " (" .. r.requests .. " collection request" .. (r.requests == 1 and "" or "s") .. " sent).")
    end
end
-- Read current indices afresh for every request. Never keep an inbox index
-- across waits: receiving/removing another message can shift all the indices.
local function mailSnapshot()
    local ok, n = pcall(GetInboxNumItems)
    n = ok and mailNumber(n)
    if not n or n < 0 or n > 1000 then return nil, "the inbox could not be read" end
    local state = { money = 0, items = 0 }
    for i = math.floor(n), 1, -1 do
        local read, _, _, sender, subject, money, cod, _, hasItem = pcall(GetInboxHeaderInfo, i)
        if not read then return nil, "a mail entry could not be read" end
        money, cod = mailNumber(money), mailNumber(cod)
        -- Unknown payment information is not permission to collect a package.
        if cod == 0 and money then
            state.money = state.money + math.max(0, money)
            if money > 0 and not state.next and TakeInboxMoney then
                state.next = { kind = "money", index = i }
            end
            if hasItem and hasItem ~= 0 then
                if not GetInboxItemLink then return nil, "attachment information is unavailable" end
                for attachment = 1, math.min(tonumber(ATTACHMENTS_MAX_RECEIVE) or 16, 32) do
                    local got, link = pcall(GetInboxItemLink, i, attachment)
                    if not got then return nil, "an attachment could not be read" end
                    if QG.IsSecret and QG.IsSecret(link) then return nil, "an attachment could not be checked" end
                    if type(link) == "string" and link:find("item:", 1, true) then
                        state.items = state.items + 1
                        if not state.next and TakeInboxItem then
                            state.next = { kind = "item", index = i, attachment = attachment }
                        end
                    end
                end
            end
        end
    end
    return state
end
local mailStep
local function mailLater(r)
    C_Timer.After(MAIL_INTERVAL, function()
        if mailRun == r then mailStep() end
    end)
end
mailStep = function()
    local r = mailRun
    if not r then return end
    if not mailboxOpen or mailboxSession ~= r.session then mailStop("mailbox closed; collection stopped"); return end
    if InCombatLockdown and InCombatLockdown() then mailStop("collection stopped during combat"); return end
    if r.automatic and not on("enhancedMail") then mailStop("automatic collection turned off"); return end
    local state, err = mailSnapshot()
    if not state then mailStop(err .. "; collection stopped"); return end
    if r.waiting then
        local p = r.waiting
        local changed = p.kind == "money" and state.money < p.money or p.kind == "item" and state.items < p.items
        if not changed then
            p.waits = p.waits + 1
            if p.waits >= MAIL_WAIT_STEPS then
                mailStop("the last request was not confirmed; check your bags and inbox before trying again")
            else mailLater(r) end
            return
        end
        r.waiting = nil
    end
    local nextRequest = state.next
    if not nextRequest then mailStop("no more available money or attachments to request; COD mail was skipped"); return end
    -- One in-flight operation only. A pcall succeeding is not proof of collection.
    r.waiting = { kind = nextRequest.kind, money = state.money, items = state.items, waits = 0 }
    r.requests = r.requests + 1
    local sent, result
    if nextRequest.kind == "money" then sent, result = pcall(TakeInboxMoney, nextRequest.index)
    else sent, result = pcall(TakeInboxItem, nextRequest.index, nextRequest.attachment) end
    if mailRun ~= r then return end -- synchronous MAIL_FAILED / MAIL_CLOSED
    if not sent or result == false then mailStop("the game refused a request; collection stopped"); return end
    mailLater(r)
end
QG:RegisterEvent("MAIL_SHOW", function()
    mailboxSession = mailboxSession + 1
    mailboxOpen = true
    if mailRun then mailStop("mailbox changed; collection stopped") end
end)
QG:RegisterEvent("MAIL_CLOSED", function()
    mailboxOpen = false
    mailboxSession = mailboxSession + 1
    mailStop("mailbox closed; collection stopped")
end)
QG:RegisterEvent("MAIL_FAILED", function()
    mailStop("the game reported a mail failure; collection stopped")
end)
QG:RegisterEvent("UI_ERROR_MESSAGE", function(_, message)
    if not mailRun then return end
    -- Stop conservatively rather than sending more attachments into full bags
    -- or repeating an operation after a client/server error.
    mailStop("the game reported an error; collection stopped; check your bags and inbox")
end)

-- Return value is never a collected count: processing is asynchronous.
-- The second return is the immediate status; completion/stop prints separately.
function QG.CollectMail(automatic)
    if not mailboxOpen then return 0, "mailbox is closed" end
    if mailRun then return 0, "mail collection is already running" end
    if not GetInboxNumItems or not GetInboxHeaderInfo or not (TakeInboxMoney or TakeInboxItem) then return 0, "mail information is unavailable" end
    if not (C_Timer and C_Timer.After) then return 0, "paced mail collection is unavailable" end
    if InCombatLockdown and InCombatLockdown() then return 0, "mail collection is unavailable during combat" end
    mailRun = { session = mailboxSession, automatic = automatic == true, requests = 0 }
    mailLater(mailRun)
    return 0, "mail collection started; waiting for the game to confirm each request; COD mail will be skipped"
end

QG:RegisterEvent("MAIL_SHOW", function()
    if not on("enhancedMail") or not (C_Timer and C_Timer.After) then return end
    local session = mailboxSession
    C_Timer.After(0.4, function()
        if on("enhancedMail") and mailboxOpen and mailboxSession == session then QG.CollectMail(true) end
    end)
end)

------------------------------------------------------------------------
-- Vendor price on tooltips, and a Wowhead link helper. Default OFF.
-- Look rule: we only ADD a line to the game tooltip, we do not restyle it.
------------------------------------------------------------------------
local function hookVendorPrice()
    -- Skipped: Classic already shows vendor sell prices on item tooltips.
end

function QG.WowheadURL(questID)
    if not questID then return nil end
    -- Classic Wowhead. Forever is a Classic-era realm.
    return "https://www.wowhead.com/classic/quest=" .. tostring(questID)
end

------------------------------------------------------------------------
-- Class-colored portraits. Default OFF. This DOES change a Blizzard
-- frame, so it is off unless the player turns it on.
------------------------------------------------------------------------
local function applyClassPortraits()
    -- Skipped: would retexture native unit portraits without a clear improvement.
end

-- QG.PartyQuestProgress now lives in Party.lua (beta.33).

------------------------------------------------------------------------
-- Daily-quest sharing: when you accept a daily and are in a party,
-- offer to share it. Default OFF. Uses QuestLogPushQuest, pcall'd.
------------------------------------------------------------------------
QG:RegisterEvent("QUEST_ACCEPTED", function(idx, questID)
    if not on("dailyQuestShare") then return end
    if InCombatLockdown and InCombatLockdown() then return end
    local inParty = (GetNumPartyMembers and (GetNumPartyMembers() or 0) > 0)
        or (IsInGroup and IsInGroup() and not (IsInRaid and IsInRaid()))
    if not inParty then return end
    local isDaily
    if QuestIsDaily then
        local ok, v = pcall(QuestIsDaily)
        isDaily = ok and v
    end
    if C_QuestLog and C_QuestLog.GetQuestTagInfo and questID then
        local ok, tag = pcall(C_QuestLog and C_QuestLog.GetQuestTagInfo, questID)
        if ok and tag and (tag.tagID == 81 or tag.tagName == "Daily") then isDaily = true end
    end
    if isDaily and QuestLogPushQuest then
        if idx and SelectQuestLogEntry then pcall(SelectQuestLogEntry, idx) end
        pcall(QuestLogPushQuest)
    end
end)

------------------------------------------------------------------------
-- Lead-in (breadcrumb) warnings: if an available breadcrumb exists
-- for a quest you are about to take, print a chat note. Default OFF.
------------------------------------------------------------------------
function QG.LeadInWarning(questID)
    if not on("leadInWarnings") or not questID or not QG.Data then return nil end
    local q = QG.Data.GetQuest and QG.Data.GetQuest(questID)
    if not q then return nil end
    local crumbs = q.breadcrumbs or q.breadcrumb
    if type(crumbs) == "number" then crumbs = { crumbs } end
    if type(crumbs) ~= "table" then return nil end
    local names = {}
    for _, id in ipairs(crumbs) do
        local ok = QG.Data.IsAvailable and QG.Data.IsAvailable(id)
        if ok then
            local cq = QG.Data.GetQuest(id)
            names[#names + 1] = (cq and cq.name) or ("quest " .. tostring(id))
        end
    end
    if #names > 0 then
        QG:Print("a lead-in quest is still available: " .. table.concat(names, ", "))
        return names
    end
    return nil
end

------------------------------------------------------------------------
-- Developer IDs: append quest / NPC ids on our tooltips and tracker
-- when this is on. Default OFF. We only add text on OUR frames.
------------------------------------------------------------------------
function QG.DevIdText(kind, id)
    if not on("developerIds") or not id then return "" end
    return "  [" .. tostring(kind or "id") .. " " .. tostring(id) .. "]"
end

------------------------------------------------------------------------
-- Language picker: a stored locale override for our own strings.
-- Default is the game locale. Translations live in QG.L; missing
-- keys fall back to enUS / the raw English we already ship.
------------------------------------------------------------------------
QG.L = QG.L or {}
QG.L.enUS = QG.L.enUS or {}
function QG.UILocale()
    local o = QG:Get("uiLocale")
    if type(o) == "string" and o ~= "" and o ~= "auto" then return o end
    return (GetLocale and GetLocale()) or "enUS"
end
function QG.T(key, fallback)
    local loc = QG.UILocale()
    local pack = QG.L[loc] or QG.L.enUS
    if pack and pack[key] then return pack[key] end
    if QG.L.enUS and QG.L.enUS[key] then return QG.L.enUS[key] end
    return fallback or key
end

------------------------------------------------------------------------
-- World-map unlock / scale / move, unexplored tint, battlefield map.
-- Default OFF. Our quest log already replaces M (and L). These apply
-- to the game's world map when it is opened with Shift+M, and to the
-- battlefield minimap. We do not restyle those
-- windows — only unlock.
------------------------------------------------------------------------
local function applyWorldMapUnlock()
    -- Skipped: would replace native WorldMapFrame move/scale behaviour.
    -- With the luxury log on (default), M already opens OUR map.
end

local function applyBattlefieldMap()
    -- Skipped: would replace the native battleground minimap.
end

function QG.IsSeasonOfDiscovery()
    if C_Seasons and C_Seasons.GetActiveSeason then
        local ok, s = pcall(C_Seasons and C_Seasons.GetActiveSeason)
        if ok and s == (C_Seasons.Enum and C_Seasons.Enum.SeasonOfDiscovery or 2) then
            return true
        end
    end
    return false
end

function QG.SoDPins(mapID)
    if not on("sodRunes") or not mapID then return {} end
    if not QG.IsSeasonOfDiscovery() then return {} end
    -- Only our own recorded points, never a copied Questie table.
    local out = {}
    local db = QuestingGateDB and QuestingGateDB.ownData
    if not db or not db.objects then return out end
    for id, o in pairs(db.objects) do
        if o and o.sodRune and o.spawns then
            for _, s in ipairs(o.spawns) do
                if s.mapID == mapID then
                    out[#out + 1] = { kind = "rune", entityId = id, name = o.name or "Rune",
                        x = s.x, y = s.y, mapID = mapID }
                end
            end
        end
    end
    return out
end

------------------------------------------------------------------------
-- DBM map display: if Deadly Boss Mods is loaded and exposes a public
-- map-pin list, we can show those on our log map. Default OFF. We
-- never hook DBM's own frames and never copy its data into ours.
------------------------------------------------------------------------
function QG.CollectDBMPins(mapID)
    if not on("dbmMapDisplay") or not mapID then return {} end
    local DBM = _G.DBM
    if type(DBM) ~= "table" then return {} end
    local out = {}
    local fn = DBM.GetMapIcons or DBM.GetMapPins or DBM.GetPinsForMap
    if type(fn) == "function" then
        local ok, pins = pcall(fn, DBM, mapID)
        if ok and type(pins) == "table" then
            for _, p in ipairs(pins) do
                if type(p) == "table" and p.x and p.y then
                    out[#out + 1] = {
                        kind = "dbm", name = p.name or p.label or "DBM",
                        x = p.x, y = p.y, mapID = mapID,
                    }
                end
            end
        end
    end
    return out
end

------------------------------------------------------------------------
-- Expanded mute list (beyond error speech). Default OFF. We only mute
-- well-known Classic error / UI tick files, never music or weather.
-- File IDs are the public SoundKit / file IDs documented by Blizzard
-- for "igQuestFailed", "igPlayerInvite", etc. Missing IDs are skipped.
------------------------------------------------------------------------
-- Public, well-known Classic sound-kit or file IDs for "annoying" UI
-- ticks. These are Blizzard's, not copied from Leatrix. If a client
-- does not know an ID, MuteSoundFile is pcall'd and ignored.
local EXTRA_MUTE = {
    -- Quest failed / error ticks (SoundKit-style numeric IDs vary by
    -- client; MuteSoundFile no-ops unknown IDs under our pcall).
    847,    -- igQuestFailed (Classic)
    846,    -- igQuestLogAbandonQuest
    880,    -- igPlayerInvite (the "invite" sting; only when this switch is on)
}

local mutedFiles = {}
local function applyMuteMore(enable)
    if not MuteSoundFile and not MuteSoundKitID then return end
    if enable then
        for _, id in ipairs(EXTRA_MUTE) do
            if not mutedFiles[id] then
                if MuteSoundFile then
                    local ok = pcall(MuteSoundFile, id)
                    if ok then mutedFiles[id] = "file" end
                end
                if not mutedFiles[id] and MuteSoundKitID then
                    local ok = pcall(MuteSoundKitID, id)
                    if ok then mutedFiles[id] = "kit" end
                end
            end
        end
    else
        for id, how in pairs(mutedFiles) do
            if how == "file" and UnmuteSoundFile then pcall(UnmuteSoundFile, id) end
            if how == "kit" and UnmuteSoundKitID then pcall(UnmuteSoundKitID, id) end
            mutedFiles[id] = nil
        end
    end
end

------------------------------------------------------------------------
-- Unexplored tint on OUR quest-log map (not Blizzard's). Default OFF.
-- The existing "Reveal unexplored" switch stays; this only tints.
------------------------------------------------------------------------
function QG.UnexploredTintEnabled()
    -- Skipped: the game already has fog of war; "Reveal unexplored" remains.
    return false
end

function QG.WantWeaponMasters()
    return on("mapSvcWeaponMaster")
end

------------------------------------------------------------------------
-- Tracker "use game fonts" — optional departure from the LITA plaque
-- fonts. Default OFF (keep the LITA look).
------------------------------------------------------------------------
function QG.TrackerUsesGameFonts()
    return on("trackerGameFonts")
end

------------------------------------------------------------------------
-- Per-quest pin colors. On by default as of 2.0.0-beta.7. A stable hue
-- from the quest ID; never grey. Trivial (far below the player) stays
-- metallic ice-silver with a sheen, the same treatment as the "!" .
------------------------------------------------------------------------
function QG.PinColorForQuest(questID)
    if not on("mapPinPerQuestColor") or not questID then return nil end
    local n = tonumber(questID) or 0
    -- Trivial in-log objectives keep the ice-silver, never a grey hue
    -- and never a grey desaturation of the quest color.
    local q = QG.Data and QG.Data.GetQuest and QG.Data.GetQuest(n)
    local level = q and tonumber(q.level)
    local pl = UnitLevel and QG.SV(UnitLevel("player"))
    local greenRange = (GetQuestGreenRange and GetQuestGreenRange()) or 8
    if level and pl and greenRange and level < (pl - greenRange) then
        return 0.82, 0.88, 0.95
    end
    -- Sixteen fully-saturated hues, listed so neighbouring indices
    -- sit opposite each other on the wheel (0°, 180°, 22°, 202°, …).
    -- Index is (questID * 5) mod 16; 5 is coprime with 16, so
    -- neighbouring IDs jump a long way around the list. Saturation
    -- and value are 1, so nothing is grey. The glow ring uses a
    -- white texture, so these RGB values are the colour you see
    -- (beta.7's gold glow pulled every ring toward yellow-green).
    local HUES = { 0, 180, 22, 202, 45, 225, 67, 247, 90, 270, 112, 292, 135, 315, 157, 337 }
    local h = (HUES[((n * 5) % 16) + 1] or 0) / 360
    local s, v = 1.0, 1.0
    local i = math.floor(h * 6)
    local f = h * 6 - i
    i = i % 6
    local p, qq, tt = v * (1 - s), v * (1 - f * s), v * (1 - (1 - f) * s)
    local r, g, b = v, tt, p
    if i == 1 then r, g, b = qq, v, p
    elseif i == 2 then r, g, b = p, v, tt
    elseif i == 3 then r, g, b = p, qq, v
    elseif i == 4 then r, g, b = tt, p, v
    elseif i == 5 then r, g, b = v, p, qq
    end
    return r, g, b
end

------------------------------------------------------------------------
-- Wire READY / LOGIN / SETTING_CHANGED. Isolated by QG:Fire.
------------------------------------------------------------------------
local function applyOptional()
    applyInstantQuestText()
    hookEasyDelete()
    hookChat()
    hookQuestieMute()
    hookVendorPrice()
    applyClassPortraits()
    applyWorldMapUnlock()
    applyBattlefieldMap()
    applyMuteMore(on("muteMoreSounds"))
end

QG:On("READY", applyOptional)
QG:On("LOGIN", applyOptional)
QG:On("SETTING_CHANGED", function(key)
    if key == "*" or key == "instantQuestText" or key == "easyDelete"
        or key == "chatTimestamps" or key == "chatCopy" or key == "recentChat"
        or key == "vendorPriceTooltip" or key == "classPortraits"
        or key == "worldMapUnlock" or key == "worldMapScale"
        or key == "battlefieldMap" or key == "muteMoreSounds"
        or key == "enhancedMail" or key == "dataSource" or key == "useOwnDataOnly" then
        applyOptional()
        if (key == "dataSource" or key == "useOwnDataOnly" or key == "*")
            and QG.Data and QG.Data.AutoSelect then
            QG.Data.AutoSelect()
        end
    end
end)

-- Export a small surface for the settings page and tests.
QG.Optional = {
    Apply = applyOptional,
    SaveProfile = QG.SaveProfile,
    LoadProfile = QG.LoadProfile,
    ListProfiles = QG.ListProfiles,
    DeleteProfile = QG.DeleteProfile,
    TrainAll = QG.TrainAllAvailable,
    CollectMail = QG.CollectMail,
    CopyRecentChat = QG.CopyRecentChat,
    RecentChat = QG.RecentChat,
    WowheadURL = QG.WowheadURL,
    PartyQuestProgress = function(id) return QG.PartyQuestProgress and QG.PartyQuestProgress(id) or {} end,
    LeadInWarning = QG.LeadInWarning,
    SoDPins = QG.SoDPins,
    CollectDBMPins = QG.CollectDBMPins,
    PinColorForQuest = QG.PinColorForQuest,
    DataSourcePref = QG.DataSourcePref,
    CycleDataSource = QG.CycleDataSource,
}
