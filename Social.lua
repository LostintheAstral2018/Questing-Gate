-- Questing Gate - Social (1.2.0): duel / invite filters and auto-accept for friends.
-- Plays nicely with other social addons (e.g. Social Diary): we never unregister the
-- game's events or replace its functions; we only answer the request and hide its
-- pop-up, every call guarded and wrapped so a missing API can't raise an error.
-- 2.0.0-beta: Social Diary captures duels from the DUEL_REQUESTED event
-- itself (and trades from TRADE_SHOW), not from the popup, so a delayed
-- hide is not needed and is not used. We still never UnregisterEvent,
-- never replace game functions, never hook or hide Social Diary frames,
-- and never read or write SocialDiaryDB.
local _, QG = ...

local function short(name) return type(name) == "string" and (name:match("^[^%-]+") or name) or "" end
local function same(a, b)
    if not a or not b then return false end
    if QG.IsSecret and (QG.IsSecret(a) or QG.IsSecret(b)) then return false end
    local la = (QG.SafeLower and QG.SafeLower(short(a))) or (type(a) == "string" and short(a):lower()) or ""
    local lb = (QG.SafeLower and QG.SafeLower(short(b))) or (type(b) == "string" and short(b):lower()) or ""
    return la ~= "" and la == lb
end

local function hidePopup(which)
    if not which or not StaticPopup_Hide then return end
    pcall(StaticPopup_Hide, which)
end

-- character friends list
local function isFriend(name, guid)
    if guid and C_FriendList and C_FriendList.IsFriend then
        local ok, r = pcall(C_FriendList and C_FriendList.IsFriend, guid); if ok and r then return true end
    end
    local n = (C_FriendList and C_FriendList.GetNumFriends and C_FriendList.GetNumFriends()) or (GetNumFriends and GetNumFriends()) or 0
    for i = 1, n do
        local fname
        if C_FriendList and C_FriendList.GetFriendInfoByIndex then
            local info = C_FriendList.GetFriendInfoByIndex(i); fname = info and info.name
        elseif GetFriendInfo then
            fname = GetFriendInfo(i)
        end
        if same(fname, name) then return true end
    end
    return false
end

-- Battle.net friends playing WoW
local function isBNetFriend(name, guid)
    if guid and C_BattleNet and C_BattleNet.GetGameAccountInfoByGUID then
        local ok, info = pcall(C_BattleNet and C_BattleNet.GetGameAccountInfoByGUID, guid); if ok and info then return true end
    end
    if guid and BNGetGameAccountInfoByGUID then
        local ok, id = pcall(BNGetGameAccountInfoByGUID, guid); if ok and id then return true end
    end
    if not BNGetNumFriends then return false end
    local n = BNGetNumFriends() or 0
    for i = 1, n do
        local accounts = (C_BattleNet and C_BattleNet.GetFriendNumGameAccounts and C_BattleNet.GetFriendNumGameAccounts(i)) or 0
        for j = 1, accounts do
            local info = C_BattleNet.GetFriendGameAccountInfo and C_BattleNet.GetFriendGameAccountInfo(i, j)
            if info and same(info.characterName, name) then return true end
        end
    end
    return false
end

local function isGuildmate(name, guid)
    if not (IsInGuild and IsInGuild()) then return false end
    if guid and IsGuildMember then
        local ok, r = pcall(IsGuildMember, guid); if ok and r then return true end
    end
    local n = GetNumGuildMembers and GetNumGuildMembers() or 0
    for i = 1, n do
        local gname = GetGuildRosterInfo and GetGuildRosterInfo(i)
        if same(gname, name) then return true end
    end
    return false
end
QG.SocialChecks = { isFriend = isFriend, isBNetFriend = isBNetFriend, isGuildmate = isGuildmate }

-- keep the guild roster fresh so name checks work
QG:RegisterEvent("PLAYER_LOGIN", function()
    if C_GuildInfo and C_GuildInfo.GuildRoster then pcall(C_GuildInfo and C_GuildInfo.GuildRoster) elseif GuildRoster then pcall(GuildRoster) end
end)

-- Duels (and pet battle duels where the client has them)
QG:RegisterEvent("DUEL_REQUESTED", function(name)
    if QG:Get("compatHandBackSocial") then return end
    if not QG:Get("blockDuels") then return end
    if CancelDuel then CancelDuel() end
    hidePopup("DUEL_REQUESTED")
    QG:Print("declined a duel from " .. short(name) .. ".")
end)
if C_PetBattles then
    pcall(QG.RegisterEvent, QG, "PET_BATTLE_PVP_DUEL_REQUESTED", function(name)
        if QG:Get("compatHandBackSocial") then return end
        if not QG:Get("blockDuels") then return end
        if C_PetBattles.CancelPVPDuel then pcall(C_PetBattles and C_PetBattles.CancelPVPDuel) end
        hidePopup("PET_BATTLE_PVP_DUEL_REQUESTED")
        QG:Print("declined a pet battle duel from " .. short(name) .. ".")
    end)
end

-- Party invites
local accepted = false
QG:RegisterEvent("PARTY_INVITE_REQUEST", function(name, _, _, _, _, _, guid)
    if QG:Get("compatHandBackSocial") then return end
    if type(guid) ~= "string" then guid = nil end
    local friend = isFriend(name, guid) or isBNetFriend(name, guid)
    local guildie = not friend and isGuildmate(name, guid)
    if (friend and QG:Get("acceptFriendInvites")) or (guildie and QG:Get("acceptGuildInvites")) then
        if AcceptGroup then AcceptGroup() end
        accepted = true
        hidePopup("PARTY_INVITE")
        QG:Print("joined " .. short(name) .. "'s group (" .. (friend and "friend" or "guild") .. ").")
    elseif QG:Get("blockInvites") and not friend and not guildie then
        if DeclineGroup then DeclineGroup() end
        hidePopup("PARTY_INVITE")
        QG:Print("declined a group invite from " .. short(name) .. " (not a friend or guildmate).")
    end
end)
-- the game can re-show the invite box a moment after we accept; close it once more
QG:RegisterEvent("GROUP_ROSTER_UPDATE", function()
    if accepted then accepted = false; hidePopup("PARTY_INVITE") end
end)

-- 1.4.0: auto-decline quests shared by strangers or in battlegrounds.
local function isKnown(name, guid)
    return isFriend(name, guid) or isBNetFriend(name, guid) or isGuildmate(name, guid)
end

local function inBattleground()
    if not IsInInstance then return false end
    local inst, kind = IsInInstance()
    return inst and (kind == "pvp" or kind == "arena") or false
end

local function shouldDeclineShare(name, guid)
    if QG:Get("declineSharedBG") and inBattleground() then return true, "battleground" end
    if QG:Get("declineSharedStrangers") and not isKnown(name, guid) then return true, "stranger" end
    return false
end

local function declineShare(name, why)
    if DeclineQuest then pcall(DeclineQuest) end
    hidePopup("QUEST_ACCEPT")
    hidePopup("QUEST_ACCEPT_CONFIRM")
    if QuestFrame and QuestFrame.Hide then pcall(QuestFrame.Hide, QuestFrame) end
    QG:Print("declined a shared quest from " .. short(name) .. " (" .. why .. ").")
end

-- Exported so Automation.lua's single QUEST_DETAIL handler can decline
-- a shared quest and auto-accept in one place (they must never conflict).
QG.ShouldDeclineShare = shouldDeclineShare
QG.DeclineShare = declineShare

QG:RegisterEvent("QUEST_ACCEPT_CONFIRM", function(name, questTitle)
    local yes, why = shouldDeclineShare(name)
    if not yes then return end
    declineShare(name, why)
end)

-- 1.7.0: optional "other spam" blocks, default OFF. We answer the request
-- and may hide its pop-up; we never unregister the game event, so Social
-- Diary still sees it.
QG:RegisterEvent("TRADE_SHOW", function()
    if QG:Get("compatHandBackSocial") then return end
    if not QG:Get("blockTrades") then return end
    local name = (QG.SafeUnitName and (QG.SafeUnitName("npc") or QG.SafeUnitName("target"))) or "someone"
    if QG.Plain then name = QG.Plain(name) or "someone" end
    if CancelTrade then pcall(CancelTrade) end
    hidePopup("TRADE")
    QG:Print("declined a trade from " .. short(name) .. ".")
end)
QG:RegisterEvent("GUILD_INVITE_REQUEST", function(name)
    if QG:Get("compatHandBackSocial") then return end
    if not QG:Get("blockGuildInvites") then return end
    if DeclineGuild then pcall(DeclineGuild) end
    hidePopup("GUILD_INVITE")
    QG:Print("declined a guild invite from " .. short(name) .. ".")
end)
