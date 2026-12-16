-- Questing Gate - Core: names, saved settings, messages, slash commands.
-- Copyright (c) 2026 Lost in the Astral LLC. All rights reserved. See LICENSE.txt.
local ADDON, QG = ...
QuestingGate = QG

-- Change these two lines to rename the addon's display name/colour.
QG.NAME = "Questing Gate"
QG.VERSION = "2.1.27-beta.29"
-- Cheap session counters for /qg perf. Modules increment these.
QG._perf = {
    dirty = 0, tracker = 0, log = 0, logSkip = 0,
    rare = 0, rareSkip = 0, diag = 0,
    mm = 0, mmPos = 0, mmSkip = 0,
    collectHit = 0, collectMiss = 0, lastRare = 0,
}
QG.MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\media\\"

-- 1.7.1 look rule (Scott, Nov 11 8:36 PM PT): the LITA look applies only
-- to our quest log (with its map and details), the on-screen tracker, the
-- minimap, and our own settings window. The vendor-window reskin is kept
-- behind this flag — default off, not shown in Settings — so it can
-- return later. Auto-sell and auto-repair are unchanged and have no
-- visual effect on MerchantFrame. Classic demon-trainer grimoires use
-- MerchantFrame, so they stay stock too while this is off.
QG.VENDOR_SKIN_ALLOWED = false


QG.COLORS = {
    gold     = { 0.831, 0.686, 0.216 },  -- metallic gold #D4AF37 for rails, gems, trim
    -- Bright polished gold for titles and labels — the same shine as
    -- GameFontNormal, so text reads as real metal rather than dull brass.
    goldText = { 1.00, 0.82, 0.00 },     -- #FFD100
    -- 1.1.8: no flat silver text any more (it read as grey in-game). Body text is pure white;
    -- "silver" stays only as an alias of white so older code paths can never draw grey.
    silver   = { 1, 1, 1 },
    -- Metallic ice-silver with a real cool sheen, clearly not grey.
    -- Mid-grey (0.5–0.75, near-neutral) is forbidden in this beta.
    trivial  = { 0.82, 0.90, 1.00 },
    white    = { 1, 1, 1 },
    black    = { 0, 0, 0 },
    sapphire = { 0.098, 0.153, 0.518 },  -- midnight royal blue
    ruby     = { 0.467, 0.047, 0.106 },  -- dark crimson
    amethyst = { 0.333, 0.110, 0.490 },  -- dark royal purple
}
QG.GOLD_HEX = "|cffD4AF37"
QG.GOLD_TEXT_HEX = "|cffFFD100"  -- polished GameFontNormal gold
QG.SILVER_HEX = "|cffFFFFFF"   -- 1.1.8: white (see COLORS.silver)
QG.WHITE_HEX = "|cffFFFFFF"
QG.TRIVIAL_HEX = "|cffD1E6FF"   -- metallic ice-silver, never grey

-- Polished gold for FontStrings. Rails and gem art keep COLORS.gold.
function QG.TextGold()
    local c = QG.COLORS and QG.COLORS.goldText
    if c then return c[1], c[2], c[3] end
    return 1, 0.82, 0
end
function QG.IceSilver()
    local c = QG.COLORS and QG.COLORS.trivial
    if c then return c[1], c[2], c[3] end
    return 0.82, 0.90, 1
end

-- Single-line truncate with a "..." so long titles never spill or
-- wrap in a narrow column (list, Browse). The full text belongs on
-- the tooltip; this only changes what's drawn.
function QG.Ellipsize(fs, text, width)
    -- Secret strings cannot be measured (#, ~=) or sliced. Pass them
    -- to the widget and skip truncation.
    if QG.IsSecret and QG.IsSecret(text) then
        if fs and fs.SetWordWrap then fs:SetWordWrap(false) end
        if fs and fs.SetMaxLines then pcall(fs.SetMaxLines, fs, 1) end
        if fs and fs.SetText then pcall(fs.SetText, fs, text) end
        return ""
    end
    text = (QG.AsText and QG.AsText(text)) or (type(text) == "string" and text) or (type(text) == "number" and tostring(text)) or ""
    if fs and fs.SetWordWrap then fs:SetWordWrap(false) end
    if fs and fs.SetMaxLines then pcall(fs.SetMaxLines, fs, 1) end
    if fs and width and width > 0 and fs.SetWidth then fs:SetWidth(width) end
    if QG.SafeSetText then QG.SafeSetText(fs, text) else if fs and fs.SetText then fs:SetText(text) end end
    if not (fs and fs.GetStringWidth and width and width > 8 and text ~= "") then return text end
    if (fs:GetStringWidth() or 0) <= width + 0.5 then return text end
    local ell, lo, hi, best = "...", 1, #text, "..."
    while lo <= hi do
        local mid = math.floor((lo + hi) / 2)
        local s = string.sub(text, 1, mid) .. ell
        if QG.SafeSetText then QG.SafeSetText(fs, s) else fs:SetText(s) end
        if (fs:GetStringWidth() or 0) <= width + 0.5 then
            best, lo = s, mid + 1
        else
            hi = mid - 1
        end
    end
    if QG.SafeSetText then QG.SafeSetText(fs, best) else fs:SetText(best) end
    return best
end

-- Cap a FontString at maxLines (default 2) and append an ellipsis when
-- the text would wrap further. Full text is left to the caller (native
-- reward tooltips already show the item name). Secret values are
-- passed through unmeasured. If GetStringHeight is 0 (headless
-- harness, unlaid-out font) we do not truncate.
function QG.EllipsizeLines(fs, text, width, maxLines)
    if QG.IsSecret and QG.IsSecret(text) then
        if fs then
            if fs.SetWordWrap then fs:SetWordWrap(true) end
            if fs.SetMaxLines then pcall(fs.SetMaxLines, fs, maxLines or 2) end
            if width and width > 0 and fs.SetWidth then fs:SetWidth(width) end
            if fs.SetText then pcall(fs.SetText, fs, text) end
        end
        return ""
    end
    text = (QG.AsText and QG.AsText(text)) or (type(text) == "string" and text) or (type(text) == "number" and tostring(text)) or ""
    maxLines = maxLines or 2
    if not fs then return text end
    if fs.SetWordWrap then fs:SetWordWrap(true) end
    if fs.SetMaxLines then pcall(fs.SetMaxLines, fs, maxLines) end
    if fs.SetJustifyV then fs:SetJustifyV("TOP") end
    if width and width > 0 and fs.SetWidth then fs:SetWidth(width) end
    if QG.SafeSetText then QG.SafeSetText(fs, text) elseif fs.SetText then fs:SetText(text) end
    if text == "" then return text end
    if not (fs.GetStringHeight and width and width > 8) then return text end
    local lineH = (fs.GetLineHeight and fs:GetLineHeight()) or 0
    if (not lineH or lineH < 1) and fs.GetFont then
        local _, sz = fs:GetFont()
        if sz and sz > 0 then lineH = sz * 1.2 end
    end
    if not lineH or lineH < 1 then lineH = 14 end
    local maxH = lineH * maxLines + 1
    local h = fs:GetStringHeight() or 0
    -- Unlaid-out or mock FontString: do not shrink the name to "...".
    if h < 1 or h <= maxH then return text end
    local ell, lo, hi, best = "...", 1, #text, "..."
    while lo <= hi do
        local mid = math.floor((lo + hi) / 2)
        local s = string.sub(text, 1, mid) .. ell
        if QG.SafeSetText then QG.SafeSetText(fs, s) else fs:SetText(s) end
        local hh = fs:GetStringHeight() or 0
        if hh <= maxH then
            best, lo = s, mid + 1
        else
            hi = mid - 1
        end
    end
    if QG.SafeSetText then QG.SafeSetText(fs, best) else fs:SetText(best) end
    return best
end

QG.DEFAULTS = {
    enabled = true,
    welcome = true,
    autoAccept = true,
    skipRepeatable = true,
    skipTrivial = false,
    autoTurnIn = true,
    -- Highlight (and, with auto-turn-in, select) the best choice reward
    -- for this character's class and talent tree. On by default.
    smartRewardPick = true,
    stopForCost = true,
    shiftPause = true,
    skipDialog = true,
    autoContinue = true,
    skipSeenCutscenes = true,
    tracker = true,
    hideBlizzTracker = true,
    questItems = true,
    trackerLocked = false,
    trackerScale = 1.0,
    trackerTransparency = 0,
    trackerWidth = 360,   -- beta.33: a little wider (was 330)
    questLog = true,
    questLogScale = 1.0,
    textScale = 1.0,
    minimapSkin = true,
    -- 2.0.0-beta.16: leftover. Our minimap coordinate plaque is gone
    -- so Forever's native readout stays visible exactly as it is.
    -- A saved minimapCoords is ignored.
    minimapCoords = false,
    -- 1.2.0 vendor
    vendorSellJunk = true,
    vendorRepair = true,
    vendorRepairGuild = true,
    vendorSkipConfirm = true,
    -- 1.2.0 social
    blockDuels = false,
    blockInvites = false,
    acceptFriendInvites = true,
    acceptGuildInvites = false,
    -- 1.3.0 map icons (need a data provider; silent when none is ready)
    mapAvailableIcons = true,
    mapShowTrivial = false,
    mapObjectiveSpawns = true,
    mapMinimapIcons = true,
    mapTurnInIcons = true,
    mapClusterIcons = true,
    mapTooltips = true,
    suppressQuestieUI = true,
    -- 1.3.0 own-data recorder: ON by default (Scott, Nov 11 2:02 PM PT)
    recordOwnData = true,
    -- 1.7.0: our recorded data is a second source alongside QuestieDB.
    -- This test switch uses only our store; default OFF. Never copies Questie.
    useOwnDataOnly = false,
    -- 1.7.0 clash fallbacks and extra social / services / map options.
    blockTrades = false,
    blockGuildInvites = false,
    compatRareScannerMap = false,  -- leftover key from 1.7–2.0-beta.13; ignored
    -- 2.0.0-beta.14: mirror RareScanner's world-map pins on our quest-log
    -- map (read-only, RS art by path at runtime). On by default. No-op
    -- if RareScanner is not installed. A leftover saved
    -- compatRareScannerMap is not this switch.
    rareScannerLogMap = true,
    compatHandBackSocial = false,
    exportSocialDiary = false,
    mapHideUntracked = false,
    mapSvcBanker = false,
    mapSvcAuctioneer = false,
    mapSvcStable = false,
    mapSvcSpirit = false,
    mapSvcBattlemaster = false,
    mapSvcRepair = false,
    mapSvcFood = false,
    mapSvcReagent = false,
    mapSvcAmmo = false,
    -- 1.4.0 world QoL (Leatrix replacements). Look-changing switches default OFF.
    hideErrorSpam = true,
    fasterLoot = true,
    maxCameraZoom = true,
    skipTutorials = true,
    hideGryphons = false,
    muteAnnoyances = false,
    -- 1.4.0 quest-log map
    -- cursorCoords removed in 2.0.0-beta.13: Forever already shows
    -- coordinates under the minimap, and our quest-log map footer
    -- readout is gone. The saved key is ignored if it is still set.
    zoneLevels = true,
    revealUnexplored = true,   -- on = same look as 1.3.0 (full base tiles, no fog)
    fadeMapMoving = false,   -- 2.0.0-beta.33.1: off; when on, the whole window fades (never a dim layer on the map)
    -- 1.4.0 tracker essentials
    foldInCombat = true,
    foldInInstance = true,
    -- autoTrackQuests removed in 2.0.0-beta.13: the game already
    -- auto-tracks accepted quests. The saved key is ignored.
    foldFinished = true,
    questTimers = true,
    trackerTooltip = true,
    trackerSort = "zone",
    -- 1.4.0 social: decline shared quests
    declineSharedStrangers = false,
    declineSharedBG = true,
    -- 1.5.0 database extras (group 5). Service categories live in the map
    -- Services menu, not here, and default OFF so the 1.4.0 map is unchanged.
    nameplateIcons = true,
    targetPortraitIcon = true,
    npcGiveTakeTooltip = true,
    mapTypeIcons = false,
    mapLevelFilter = true,    -- 2.0.0-beta.6: around the player's level by default
    mapNativePOI = false,     -- beta.33.3: off and unused; the database decides every "!"
    mapWorldMapIcons = true,  -- pin our marks on the real WorldMapFrame (L screen)
    mapAvailablePerQuest = 30, -- cap available "!" per quest, Questie-like
    mapObjectivePerQuest = 4,  -- 2.0.0-beta.11: a few area icons per quest, not 25 dots

    mapServices = true,
    mapSvcFlight = false,
    mapSvcInn = false,
    mapSvcMailbox = false,
    mapSvcTrainer = false,
    mapSvcVendor = false,
    mapSvcMeeting = false,
    mapChainTooltip = true,
    mapDropRates = true,
    gossipQuestIcons = true,
    exploreSearch = true,
    zoneQuestBrowser = true,
    chatQuestLinks = true,
    autoAcceptDungeon = true,
    autoAcceptPvP = false,
    autoAcceptEvent = true,
    mapRoutes = false,  -- 1.6.2: dotted walking-route rings off by default (cluttered the city map)
    -- 1.6.0 extras and polish (group 6)
    questSounds = true,
    -- 2.0.0-beta.32: which stock sounds play for quest progress
    -- ("quest" = the game's quest sounds, "chime", "bell", "off").
    questSoundSet = "quest",
    -- 2.0.0-beta.32: hide our windows and tracker in raids (on by default).
    hideInRaid = true,
    -- 2.0.0-beta.32: experience on every quest, and level-up / low-level notes.
    showQuestXP = true,
    xpWarnings = true,
    -- 2.0.0-beta.34: where to quest next (Quest Log) and level-up time.
    nextHub = true,
    trackerNextHub = false,
    levelEstimate = true,
    -- 2.0.0-beta.35: turn-in route, travel times, trainer reminder.
    turnInRoute = true,
    trackerRouteLine = true,
    routeArrow = false,
    routeFlights = true,
    trainerReminder = true,
    questChain = true,            -- beta.36: chain steps in quest details
    questChainTooltip = true,     -- beta.36: chain steps when hovering a quest (log / tracker)
    chainRewardHint = true,       -- beta.36: "Chain ends with a weapon reward"
    leftoverMarks = true,         -- beta.36: mark leftover quest items in your bags
    classQuestReminder = true,
    -- 2.0.0: performance (Balanced = how beta.37 behaved) and soul shards
    mapWindowEnabled = true,
    mapWindowScale = 1.0,      -- our M window: size and opacity (beta.33.3: fits the screen)
    mapWindowAlpha = 1,
    perfPreset = "balanced",
    perfMinimapMoving = true,
    perfMarkDensity = "normal",
    perfBackgroundDB = true,
    perfPartySync = true,
    soulShardCap = true,
    soulShardMax = 20,
    soulShardDelete = false,
    -- 2.0.0-beta.37
    dungeonPackingList = true,
    dungeonPackingLog = false,
    mapDungeonMarks = true,
    escortWarning = true,
    mapPartyMarks = true,
    -- 2.0.1 (Week 11): town and bag reminders, reward fallback, Forever marks
    townReminders = true,     -- notes when bags are nearly full or repairs are due
    trackerTownLine = true,   -- a "Town:" line under your quests while one is due
    professionReminder = true, -- 2.0.2: next profession rank, trainer, profession quests
    trackerProfLine = true,    -- 2.0.2: a "Profession:" line while a rank is waiting
    -- 2.0.3 (Week 15): target helper and card, who sells this item, raid marks
    targetHelper = true,       -- secure "Target" button + key binding (you click; never automatic)
    targetCard = true,         -- small card: model, nearby targets, drop preview
    targetCardLocked = false,
    whoSells = true,           -- mark every seller of an item on the maps
    whoSellsTooltip = true,    -- "Sold by ..." on item tooltips
    whoSellsAltClick = true,   -- Alt-click an item to mark its sellers
    whoSellsOpenMap = true,    -- open the quest-log map on the nearest seller
    trackerSellerLine = true,  -- a "Sold by:" line under your quests
    questRaidMarks = false,     -- raid mark on quest mobs you mouse over (only when your group allows it)
    raidMarksInParty = false,  -- also mark in a party you do not lead
    raidMarkIcon = 1,          -- 1 star ... 8 skull
    -- 2.0.4 (Week 17): smarter junk, limited-stock vendor watch, low-health warning
    junkMarks = true,          -- Alt+Ctrl-click marks / unmarks junk (sold with the greys)
    junkSymbols = true,        -- gold coin symbol on junk in the bag windows
    junkTooltip = true,        -- "Junk (you marked it)" on item tooltips
    junkDeleteWhenFull = false, -- bags full: offer to delete the cheapest junk (you click Delete)
    stockWatch = true,         -- note limited-stock items at vendors
    stockWatchAuto = true,     -- also call out limited recipes and bags (not only your list)
    stockMapMarks = true,      -- silver marks on vendors with limited stock you watch
    lowHealthWarn = true,      -- ruby screen-edge glow at low health
    lowHealthAt = 25,          -- warning level, % health
    lowHealthFlash = true,
    lowHealthSound = true,
    -- 2.0.5 (Week 18): gentle leveling route, advice, guide-only automation, travel help
    guideOn = false,           -- the leveling route is optional and off until you turn it on
    guidePanel = true,         -- the "Leveling route" panel
    guideTracker = true,       -- "Guide: ..." line in the tracker
    guideQuestLog = false,     -- optional illustrated guide preview in the Quest Log
    guideArrow = true,         -- arrow to the current step (a waypoint you set always wins)
    guideAdvice = true,        -- training, profession, gear, bag and talent tips at the right steps
    guideHearthButton = true,  -- Hearth button on hearth steps (you click it)
    guideAcceptOnly = false,   -- auto-accept only the guide's quests (while the guide is on)
    guideAutoFly = false,      -- take the guide's flight when you open the flight map
    guideAutoBind = false,     -- set your hearthstone at the guide's inn when you talk to the innkeeper
    -- 2.0.6 (Week 20): full 1 to 60 routes, hardcore-safe routes, leveling report
    guideFull = true,          -- after the first zones, carry on zone by zone to level 60
    guideDungeons = true,      -- optional dungeon stops on the 1-60 route
    guideHardcore = false,     -- hardcore-safe: no elite or group quests, quieter spots, danger warnings
    adventureRecap = false,   -- opt in to a private per-character event journal
    levelReport = true,        -- keep your level times for the leveling report (only on your computer)
    -- 2.0.7 (Week 21): your own guides, party guide sharing, looking for help message
    partyShareStep = true,     -- send your guide step to party members who run Questing Gate (hidden addon channel)
    partyShowSteps = true,     -- show their guide steps under your Guide line
    partyAnnounceLevel = false, -- say "Reached level N!" in party chat when you level up
    guideHelpButton = true,    -- "Ask for help" on group / elite / dungeon steps (fills your chat box; you send it)
    -- 2.0.8 (Week 23): auto-equip better gear (off until you turn it on)
    autoEquip = false,         -- put on a new item when it is an upgrade for you (out of combat; /qg undo swaps back)
    autoEquipBoE = false,      -- also bind-on-equip items (the game still asks you before it binds)
    townBagSlots = 4,         -- "nearly full" at this many free bag slots or fewer
    townRepairAt = 25,        -- "repairs due" when any item is at this % or lower
    rewardSellFallback = true, -- no upgrade among the rewards: suggest the most gold
    markForeverQuests = true, -- tag quests that are new in WoW Forever    -- beta.36: one note when a class quest opens up
    partyChat = false,
    mapPinSize = 1.0,
    -- 1.7.3: off by default — the pin already has a gold rim;
    -- a leftover 70% additive glow read as a ring around every mark.
    mapPinGlow = 0,
    mapPinFade = 1.0,
    -- 1.7.4: per-type map-icon look (C15). Multipliers default to 1 so
    -- the 1.7.3 sizes (20 / 22 / 10 / 16) are unchanged. New hide/fade
    -- options default OFF so the map looks as it does now.
    mapPinSizeAvailable = 1.0,
    mapPinSizeTurnin = 1.0,
    mapPinSizeSpawn = 1.0,
    mapPinSizeMinimap = 1.0,
    -- 2.0.0-beta.4: relative sizes matching Questie's Icon Options
    -- defaults Scott pointed at (loot 137%, slay 125%, event 144%,
    -- object 137%). Talk and Interact were not listed; talk is 135%
    -- so the speech bubble stays readable, interact matches object.
    mapPinSizeSlay = 1.25,
    mapPinSizeLoot = 1.37,
    mapPinSizeObject = 1.37,
    mapPinSizeEvent = 1.44,
    mapPinSizeTalk = 1.35,
    mapPinSizeInteract = 1.37,
    -- Area polygons (convex hull of a spawn cluster) and off-map edge
    -- marks: on, because they are the Questie-like display Scott asked
    -- for, not a separate optional luxury. Each still has a switch.
    mapAreaPolygons = true,
    -- 2.0.0-beta.33: objective icons and quest areas for the active quest only
    mapShowAllQuests = false,
    mapEdgeIcons = true,
    mapIconCap = 0,            -- 0 = no cap
    mapHideOnContinent = false,
    mapFadeNearPlayer = false,
    mapHideUnexplored = false,
    minimapButton = true,
    minimapButtonAngle = 45,
    -- myJourney removed in 2.0.0-beta.4: Social Diary already journals the journey.
    -- 1.7.1: gated off. Forced false on load while VENDOR_SKIN_ALLOWED
    -- is false, even if an older version saved it on.
    vendorSkin = false,
    -- 2.0.0-beta: data source preference (item 47). "auto" uses QuestieDB
    -- when present (merged with our recordings) and falls back to our
    -- own store when it is missing — never errors, never copies Questie.
    dataSource = "auto",
    -- 2.0.0-beta.7: per-quest pin colors on by default. beta.10 uses
    -- the game's own icons and applies at most a subtle tint on the
    -- objective dot — no glow ring. Trivial stays metallic silver,
    -- never grey.
    mapPinPerQuestColor = true,
    -- 2.0.0-beta: optional extras, all default OFF (P3 + deferred).
    instantQuestText = false,
    autoRes = false,
    bgRelease = false,
    acceptSummon = false,
    easyDelete = false,
    trainAll = false,
    chatTimestamps = false,
    chatCopy = false,
    recentChat = false,
    enhancedMail = false,
    sellJunkExceptions = true,  -- the *list* is used when sell-junk is on; the list itself starts empty
    classPortraits = false,
    vendorPriceTooltip = false,
    wowheadLinks = false,
    partyQuestHistory = false,
    trackerPartyProgress = true,   -- beta.33: on by default (quest log + tracker)
    dailyQuestShare = false,
    leadInWarnings = false,
    developerIds = false,
    muteQuestieMessages = false,
    muteMoreSounds = false,
    uiLocale = "auto",
    settingsProfiles = true,    -- the /qg profile command is always available; no visual change
    -- 2.0.0-beta.17: core travel and reminder features. On by default;
    -- each has a setting. Scott confirmed Forever does not provide these.
    flightTimes = true,
    boatTimes = true,
    talentReminder = true,
    talentAdvisor = true,      -- 2.0.2: suggest where a point might go (guide only)
    questObjectSparkle = true,
    waypointArrow = true,
    worldMapUnlock = false,
    worldMapScale = 1.0,
    unexploredTint = false,
    battlefieldMap = false,
    mapSvcWeaponMaster = false,
    mapSvcClassTrainer = false,
    mapSvcProfession = false,
    mapSvcBarber = false,
    mapSvcTransmog = false,
    trackerGameFonts = false,
    sodRunes = false,
    dbmMapDisplay = false,
    -- Language / developer extras already default off above.
}

-- Settings live account-wide unless the character opts into its own copy.
function QG:Store()
    if QuestingGateCharDB and QuestingGateCharDB.useCharacter then
        return QuestingGateCharDB.settings
    end
    return QuestingGateDB.settings
end

-- Safeguards and performance limits do not enable any feature on their own.
local setupGuards = {skipRepeatable=true, stopForCost=true, shiftPause=true,
    perfMinimapMoving=true, perfBackgroundDB=true}
function QG:Get(key)
    local v = self:Store()[key]
    if v == nil then
        local db = QuestingGateCharDB
        if db and db.useCharacter and db.setupV1 and db.setupV1.quiet and self.DEFAULTS[key] == true
            and not setupGuards[key] then return false end
        return self.DEFAULTS[key]
    end
    return v
end

function QG:Set(key, value)
    self:Store()[key] = value
    self:Fire("SETTING_CHANGED", key, value)
end

function QG:SetUseCharacter(on)
    QuestingGateCharDB.useCharacter = on and true or false
    if on and not next(QuestingGateCharDB.settings) then
        for k, v in pairs(QuestingGateDB.settings) do QuestingGateCharDB.settings[k] = v end
    end
    self:Fire("SETTING_CHANGED", "*")
end

function QG:ResetSettings()
    wipe(self:Store())
    self:Fire("SETTING_CHANGED", "*")
end

-- Tiny internal message bus so modules can react to setting changes.
QG.listeners = {}
function QG:On(msg, fn, name)
    self.listeners[msg] = self.listeners[msg] or {}
    if not name and debugstack then
        local s = debugstack(2, 1, 0) or ""
        name = s:match("QuestingGate[/\\]([^:%.]+)") or s:match("([^/\\:]+%.lua)")
        if name then name = name:gsub("%.lua$", "") end
    end
    table.insert(self.listeners[msg], { fn = fn, name = name or msg })
end
function QG:Print(msg)
    print(self.GOLD_HEX .. self.NAME .. "|r " .. tostring(msg))
end

-- One red chat note for a failed module, so a load or LOGIN error never
-- dies silently as a blank screen. Deduped per name so a ticker can't spam.
local initNoted = {}
function QG:PrintRed(msg)
    local line = self.GOLD_HEX .. self.NAME .. "|r |cffff2020" .. tostring(msg) .. "|r"
    local f = DEFAULT_CHAT_FRAME or _G.ChatFrame1
    if f and f.AddMessage then
        pcall(f.AddMessage, f, line)
    else
        print(line)
    end
end
function QG:NoteInitError(name, err)
    local key = tostring(name or "?")
    if initNoted[key] then return end
    initNoted[key] = true
    local line = (name or "a module") .. " failed to start: " .. tostring(err)
    self:PrintRed(line)
    -- This already told the user; TaintDebug should not print a second
    -- "something went wrong" summary for the same session.
    QG._errorSummaryPrinted = true
    -- 1.7.3: also save to debugErrors (and /qg errors). These red notes
    -- were previously only printed and not captured.
    if QG.RecordDebugError then
        local stack = (debugstack and debugstack()) or (debug and debug.traceback and debug.traceback()) or ""
        QG.RecordDebugError(line, stack, "init")
    end
end

-- 1.6.4: pcall each listener separately so one module's LOGIN/READY
-- error cannot abort the rest (a forbidden action mid-file on 1.6.3
-- could leave later init un-run).
function QG:Fire(msg, ...)
    -- 2.0.0-beta: each listener is isolated (already pcall'd since 1.6.4).
    -- Errors are named after the *module* (from debugstack at QG:On),
    -- not just "READY", so a MinimapBtn failure cannot be mistaken for
    -- the whole READY step dying, and later modules still run.
    for _, item in ipairs(self.listeners[msg] or {}) do
        local fn = type(item) == "function" and item or (item and item.fn)
        local name = (type(item) == "table" and item.name) or msg
        if fn then
            local ok, err = pcall(fn, ...)
            if not ok then
                -- "failed to start" is only for init. Later messages
                -- (SETTING_CHANGED, TEXT_SCALED, …) are recorded for
                -- /qg errors without that wording.
                if msg == "LOGIN" or msg == "READY" or msg == "ADDON_LOADED" then
                    self:NoteInitError((name and (name .. " " .. tostring(msg))) or msg, err)
                else
                    if QG.RecordDebugError then
                        local stack = (debugstack and debugstack()) or ""
                        local first = QG.RecordDebugError(err, stack, "lua")
                        if first and QG.NoteUncaughtOnce then QG.NoteUncaughtOnce() end
                    end
                end
            end
        end
    end
end

-- Automation pauses while Shift is held (if that option is on).
function QG:Paused()
    if not self:Get("enabled") then return true end
    return self:Get("shiftPause") and IsShiftKeyDown()
end

local function onoff(v) return v and "|cff40c040on|r" or "|cffc04040off|r" end

function QG:PrintStatus()
    self:Print("v" .. self.VERSION .. " - automation " .. onoff(self:Get("enabled")))
    print(self.SILVER_HEX .. "  Accept|r " .. onoff(self:Get("autoAccept")) ..
          self.SILVER_HEX .. "  Turn-in|r " .. onoff(self:Get("autoTurnIn")) ..
          self.SILVER_HEX .. "  Dialog skip|r " .. onoff(self:Get("skipDialog")) ..
          self.SILVER_HEX .. "  Cutscenes|r " .. onoff(self:Get("skipSeenCutscenes")) ..
          self.SILVER_HEX .. "  Tracker|r " .. onoff(self:Get("tracker")))
    local src = (self.Data and self.Data.StatusText and self.Data.StatusText()) or "no database"
    print(self.SILVER_HEX .. "  Map data:|r " .. src)
end

-- 2.0.0-beta.32: "Hide in raids". True when the option is on and you are
-- inside a raid instance, or in combat while in a raid group. Pass
-- inCombat when the caller knows better than InCombatLockdown (it is
-- still false inside the PLAYER_REGEN_DISABLED handler).
QG._inCombat = false
function QG.ShouldRaidHide(inCombat)
    if not QG:Get("hideInRaid") then return false end
    local plain = QG.Plain or function(v) return v end
    if IsInInstance then
        local ok, inst, kind = pcall(IsInInstance)
        if ok and plain(inst) and plain(kind) == "raid" then return true end
    end
    if inCombat == nil then inCombat = QG._inCombat or (InCombatLockdown and InCombatLockdown()) end
    if inCombat and IsInRaid then
        local ok, r = pcall(IsInRaid)
        if ok and plain(r) then return true end
    end
    return false
end

-- Event plumbing shared by all modules.
local frame = CreateFrame("Frame")
QG.eventFrame = frame
QG.handlers = {}
function QG:RegisterEvent(event, fn)
    -- 1.6.4: never call Frame:RegisterEvent on a forbidden or invalid
    -- event. pcall does not stop the forbidden popup; the denylist and
    -- C_EventUtils.IsEventValid (QG.IsEventAllowed) are what matter.
    if QG.IsEventAllowed and not QG.IsEventAllowed(event) then
        return false
    end
    self.handlers[event] = self.handlers[event] or {}
    table.insert(self.handlers[event], fn)
    if QG.SafeRegisterEvent then
        return QG.SafeRegisterEvent(frame, event)
    end
    -- Fallback if TaintDebug did not load: still skip the known
    -- combat-log events, then register.
    if type(event) == "string" and event:sub(1, 10) == "COMBAT_LOG" then
        return false
    end
    frame:RegisterEvent(event)
    return true
end
frame:SetScript("OnEvent", function(_, event, ...)
    for _, fn in ipairs(QG.handlers[event] or {}) do
        local ok, err
        if QG.SV then ok, err = pcall(fn, QG.SV(...)) else ok, err = pcall(fn, ...) end
        if not ok then
            -- Do not re-throw through geterrorhandler. Init events
            -- keep the "failed to start" note; later events are
            -- recorded for /qg errors without that wording.
            if event == "ADDON_LOADED" or event == "PLAYER_LOGIN" then
                QG:NoteInitError(event, err)
            else
                if QG.RecordDebugError then
                    local stack = (debugstack and debugstack()) or ""
                    local first = QG.RecordDebugError(err, stack, "lua")
                    if first and QG.NoteUncaughtOnce then QG.NoteUncaughtOnce() end
                end
            end
        end
    end
end)

-- 2.0.0-beta.32: combat flag first (Core registers before every module),
-- then hide-in-raids for our own windows. They are plain insecure frames,
-- so Hide is allowed in combat; you can reopen them any time.
local RAID_WINDOWS = { "QuestingGateQuestLog", "QuestingGateWorldMap", "QuestingGateExplore", "QuestingGateWindow" }
local wasRaidHidden = false
local function raidCheck(inCombat)
    local now = QG.ShouldRaidHide(inCombat)
    if now and not wasRaidHidden then
        for _, n in ipairs(RAID_WINDOWS) do
            local f = rawget(_G, n)
            if f and f.IsShown and f:IsShown() and f.Hide then pcall(f.Hide, f) end
        end
    end
    wasRaidHidden = now
end
QG.RaidCheck = raidCheck
QG:RegisterEvent("PLAYER_REGEN_DISABLED", function() QG._inCombat = true; raidCheck(true) end)
QG:RegisterEvent("PLAYER_REGEN_ENABLED", function() QG._inCombat = false; raidCheck(false) end)
for _, ev in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "GROUP_ROSTER_UPDATE" }) do
    QG:RegisterEvent(ev, function() raidCheck(nil) end)
end

-- 1.6.3: ADDON_ACTION_BLOCKED / FORBIDDEN capture lives in
-- TaintDebug.lua, the first file in the .toc, as a file-scope frame.
-- It prints in red to DEFAULT_CHAT_FRAME and stores entries in
-- QuestingGateDB.debugBlocked plus InCombatLockdown at load events
-- in QuestingGateDB.debugLoginLockdown. Not duplicated here.

QG:RegisterEvent("ADDON_LOADED", function(name)
    if name ~= ADDON then return end
    QuestingGateDB = QuestingGateDB or {}
    QuestingGateDB.settings = QuestingGateDB.settings or {}
    QuestingGateDB.seenMovies = QuestingGateDB.seenMovies or {}
    QuestingGateDB.seenCinematics = QuestingGateDB.seenCinematics or {}
    QuestingGateDB.ownData = QuestingGateDB.ownData or { version = 1, givers = {}, finishers = {}, objectives = {}, npcs = {}, objects = {}, quests = {}, drops = {}, townsfolk = {}, routes = {} }
    QuestingGateDB.flightTimes = QuestingGateDB.flightTimes or {}
    QuestingGateDB.boatTimes = QuestingGateDB.boatTimes or {}
    local fresh = not QuestingGateCharDB or not next(QuestingGateCharDB)
    QuestingGateCharDB = QuestingGateCharDB or {}
    if fresh then
        QuestingGateCharDB.useCharacter = true
        QuestingGateCharDB.setupV1 = { quiet = true, page = 1, choices = {} }
    end
    QuestingGateCharDB.settings = QuestingGateCharDB.settings or {}
    QuestingGateCharDB.tracker = QuestingGateCharDB.tracker or {}
    QuestingGateCharDB.sellJunkExcept = QuestingGateCharDB.sellJunkExcept or {}
    QuestingGateDB.profiles = QuestingGateDB.profiles or {}
    -- 1.7.1: force the vendor reskin off for anyone who had it on in 1.6–1.7.0,
    -- so MerchantFrame (vendors and Classic grimoires) is stock. Direct write,
    -- no SETTING_CHANGED, so we do not chatter at login.
    if not QG.VENDOR_SKIN_ALLOWED then
        QuestingGateDB.settings.vendorSkin = false
        QuestingGateCharDB.settings.vendorSkin = false
    end
    -- Historical default-changing migrations used account-wide flags while
    -- writing both account settings and only the currently loaded character.
    -- The saved values do not say whether they were old defaults or deliberate
    -- choices. Replaying them for another character would destroy that choice.
    -- Adopt a preserve-explicit-values policy independently for each scope.
    -- Missing keys already inherit current DEFAULTS through Get(); do not copy
    -- defaults into the stores or alter profiles. Keep old flags as history,
    -- not as authority to reset either settings table. The vendor safety gate
    -- above is intentional runtime policy, not a historical default migration.
    local function adoptSettingsPolicy(db)
        if db.settingsPolicyVersion == nil then db.settingsPolicyVersion = 1 end
    end
    adoptSettingsPolicy(QuestingGateDB)
    adoptSettingsPolicy(QuestingGateCharDB)
    -- Drop saved errors from a previous addon version (a 1.7.4
    -- SetHighlightTexture line was being reprinted from SV at login).
    if QG.PurgeOldDebugErrors then QG.PurgeOldDebugErrors() end
    if QG.FlushDebugErrors then QG.FlushDebugErrors() end
    QG:Fire("READY")
end)

QG:RegisterEvent("PLAYER_LOGIN", function()
    if QG.ProbeForever then pcall(QG.ProbeForever) end
    QG:Fire("LOGIN")
    if QG:Get("welcome") then
        QG:Print("v" .. QG.VERSION .. " is ready. Automation is " ..
            (QG:Get("enabled") and "on" or "off") .. ". Type " .. QG.GOLD_HEX .. "/qg|r for settings.")
    end
end)

SLASH_QUESTINGGATE1 = "/qg"
SLASH_QUESTINGGATE2 = "/questinggate"
SlashCmdList.QUESTINGGATE = function(input)
    local cmd = strlower(strtrim(input or ""))
    if cmd == "" or cmd == "config" or cmd == "settings" then
        QG:ToggleWindow()
    elseif cmd == "setup" and QG.Setup then
        QG.Setup.Open()
    elseif cmd == "options" then
        QG:OpenGameOptions()
    elseif cmd == "on" or cmd == "off" then
        QG:Set("enabled", cmd == "on"); QG:PrintStatus()
    elseif cmd == "toggle" then
        QG:Set("enabled", not QG:Get("enabled")); QG:PrintStatus()
    elseif cmd == "status" then
        QG:PrintStatus()
    elseif cmd == "tracker" then
        QG:Set("tracker", not QG:Get("tracker")); QG:PrintStatus()
    elseif cmd == "log" then
        QG:ToggleQuestLog()
    elseif cmd == "dungeons" then
        if QG.Dungeons and QG.Dungeons.ShowPackingList then QG.Dungeons.ShowPackingList() end
    elseif cmd == "log on" or cmd == "log off" then
        -- The game's own quest log is never restored. /qg log opens ours.
        QG:Print("the quest log is Questing Gate's. The game's own log cannot be opened. Type /qg log to open or close ours.")
    elseif cmd == "minimap" or cmd == "minimap on" or cmd == "minimap off" then
        local on = (cmd == "minimap") and not QG:Get("minimapSkin") or cmd == "minimap on"
        QG:Set("minimapSkin", on); QG:Print("luxury minimap " .. (on and "on." or "off."))
    elseif cmd == "resetpos" then
        QG:ResetTrackerPosition()
    elseif cmd == "reset" then
        QG:ResetSettings(); QG:Print("settings reset to defaults.")
    elseif cmd == "data" then
        local src = (QG.Data and QG.Data.StatusText and QG.Data.StatusText()) or "no database"
        local pref = (QG.DataSourcePref and QG.DataSourcePref()) or "auto"
        local ownonly = (pref == "own" or QG:Get("useOwnDataOnly")) and "  Preference: our own data only." or ("  Preference: " .. pref .. ".")
        QG:Print("map data: " .. src .. ". Recorder is " .. onoff(QG:Get("recordOwnData")) .. "." .. ownonly)
        -- 2.0.8: how far our own quest data has come
        if QG.OwnData then QG.OwnData.Show() end
    elseif cmd == "undo" and QG.AutoEquip then
        -- 2.0.8: swap back the last item auto-equip put on
        QG.AutoEquip.Undo()
    elseif cmd == "journey" then
        QG:Print("My Journey was removed. Social Diary already keeps that journal. Type /sd if Social Diary is installed.")
    elseif cmd == "unlocks" and QG.Explore then
        QG.Explore.Toggle("unlocks")
    elseif cmd == "classquests" and QG.Explore then
        QG.Explore.Toggle("classes")
    elseif cmd == "browse" or cmd == "search" then
        if QG.Explore and QG.Explore.Toggle then QG.Explore.Toggle(cmd == "search" and "search" or nil) end
    elseif cmd:find("^search ") then
        if QG.Explore and QG.Explore.Toggle then QG.Explore.Toggle("search") end
    elseif cmd == "resetcutscenes" then
        wipe(QuestingGateDB.seenMovies); wipe(QuestingGateDB.seenCinematics)
        QG:Print("cutscene memory cleared; they will all play again once.")
    elseif cmd == "errors" then
        if QG.PrintDebugErrors then QG.PrintDebugErrors() else QG:Print("no captured Lua errors from Questing Gate.") end
    elseif cmd == "source" or cmd == "data source" then
        local nxt = QG.CycleDataSource and QG.CycleDataSource() or QG.DataSourcePref and QG.DataSourcePref()
        QG:Print("data source: " .. tostring(nxt) .. ((QG.Data and QG.Data.StatusText and (" (" .. QG.Data.StatusText() .. ")")) or ""))
    elseif cmd:find("^profile ") or cmd == "profile" or cmd == "profiles" then
        local rest = (input or ""):gsub("^%s*[Pp]rofile%s*", "")
        local sub, name = rest:match("^(%S+)%s*(.*)$")
        sub = sub and sub:lower() or "list"
        name = (name or ""):gsub("^%s+", ""):gsub("%s+$", "")
        if sub == "save" and name ~= "" then
            local ok, err = QG.SaveProfile(name)
            QG:Print(ok and ("profile saved: " .. name) or ("could not save: " .. tostring(err)))
        elseif sub == "load" and name ~= "" then
            local ok, err = QG.LoadProfile(name)
            QG:Print(ok and ("profile loaded: " .. name) or ("could not load: " .. tostring(err)))
        elseif sub == "delete" and name ~= "" then
            QG:Print(QG.DeleteProfile(name) and ("profile deleted: " .. name) or "no such profile")
        else
            local list = QG.ListProfiles and QG.ListProfiles() or {}
            QG:Print((#list == 0) and "no saved profiles. /qg profile save NAME" or ("profiles: " .. table.concat(list, ", ")))
        end
    elseif cmd == "trainall" then
        local n = QG.TrainAllAvailable and QG.TrainAllAvailable() or 0
        QG:Print("trained " .. tostring(n) .. " available skills.")
    elseif cmd == "mail" then
        if QG.CollectMail then
            local _, status = QG.CollectMail()
            if status then QG:Print("mail: " .. tostring(status)) end
        else
            QG:Print("mail collection is not available.")
        end
    elseif cmd == "copychat" then
        if QG.CopyRecentChat then QG.CopyRecentChat(); QG:Print("recent chat copied to the chat box.") else QG:Print("recent chat is not available.") end
    elseif cmd:find("^wowhead") then
        local id = tonumber(cmd:match("wowhead%s+(%d+)")) or tonumber((input or ""):match("(%d+)"))
        local url = QG.WowheadURL and QG.WowheadURL(id)
        if url then QG:Print(url) else QG:Print("usage: /qg wowhead <questID>") end
    elseif cmd:find("^nosell") or cmd:find("^keep") then
        local value = (input or ""):match("^%s*%S+%s+(.+)$")
        local id = QG.Junk.SetSaleException(value, true)
        if id then QG:Print("will not auto-sell item " .. id .. ".")
        else QG:Print("usage: /qg nosell <item ID or link>") end
    elseif cmd:find("^sellagain") or cmd:find("^unkeep") then
        local value = (input or ""):match("^%s*%S+%s+(.+)$")
        local id = QG.Junk.SetSaleException(value, false)
        if id then QG:Print("item " .. id .. " can be auto-sold again.")
        else QG:Print("usage: /qg sellagain <item ID or link>") end
    elseif cmd == "way" or cmd:find("^way ") or cmd == "waypoint" or cmd:find("^waypoint ") then
        if QG.Way and QG.Way.Slash then
            QG.Way.Slash(input)
        else
            QG:Print("waypoints are not available.")
        end
    elseif (cmd == "perf" or cmd == "performance") and QG.Perf and QG.Perf.PrintReadout then
        QG.Perf.PrintReadout()
    elseif cmd == "town" and QG.Town then
        -- 2.0.1: what is worth doing in town right now
        if not QG.Town.TownSummary(true) then QG:Print("nothing to do in town right now: bags have room, gear is fine.") end
    elseif cmd == "gather" and QG.Gathering then
        QG.Gathering.Toggle()
    elseif (cmd == "prof" or cmd == "professions") and QG.Prof then
        -- 2.0.2: profession ranks, trainers and quests
        QG.Prof.Report()
    elseif cmd == "target" and QG.Target then
        -- 2.0.3: show or hide the target card
        QG.Target.Toggle()
    elseif (cmd == "item" or cmd:match("^item ")) and QG.ItemAssistant then
        QG.ItemAssistant.Open((input or ""):match("^%s*%S+%s+(.+)$"))
    elseif (cmd == "sells" or cmd:match("^sells ")) and QG.Sellers then
        -- 2.0.3: who sells this item
        local arg = (input or ""):match("^%s*[Ss][Ee][Ll][Ll][Ss]%s+(.+)$")
        if not arg or arg == "" then QG:Print("usage: /qg sells <item name or link>, or /qg sells clear.")
        elseif arg:lower() == "clear" then QG.Sellers.Clear(); QG:Print("seller marks cleared.")
        else QG.Sellers.Show(arg) end
    elseif (cmd == "junk" or cmd:match("^junk ")) and QG.Junk then
        -- 2.0.4: mark / unmark junk; "/qg junk clear" drops your marks
        local arg = (input or ""):match("^%s*%S+%s+(.+)$")
        if not arg then
            local n = #QG.Junk.List()
            QG:Print("junk in your bags: " .. n .. " stack" .. (n == 1 and "" or "s") .. ". Alt+Ctrl-click an item (or /qg junk <item>) to mark or unmark it.")
        elseif arg:lower() == "clear" then
            QG:Print("cleared " .. QG.Junk.ClearMarks() .. " junk mark(s).")
        else
            local r = QG.Junk.Toggle(arg)
            if r == nil then QG:Print("no item called \"" .. arg .. "\".") end
        end
    elseif (cmd == "stock" or cmd:match("^stock ")) and QG.Stock then
        -- 2.0.4: limited-stock vendor watch
        local verb, arg = (input or ""):match("^%s*%S+%s+(%S+)%s*(.*)$")
        verb = verb and verb:lower()
        if verb == "watch" and arg ~= "" then QG.Stock.Watch(arg)
        elseif (verb == "unwatch" or verb == "remove") and arg ~= "" then QG.Stock.Unwatch(arg)
        else QG.Stock.Report() end
    elseif (cmd == "guide" or cmd:match("^guide ")) and QG.Guide then
        -- 2.0.5: gentle leveling route
        QG.Guide.Slash((input or ""):match("^%s*%S+%s*(.*)$"))
    elseif cmd == "recap" and QG.AdventureRecap then
        QG.AdventureRecap.Open()
    elseif (cmd == "report" or cmd:match("^report ")) and QG.LevelReport then
        -- 2.0.6: leveling report; 2.0.7: /qg report share (one line in party chat)
        local arg = ((input or ""):match("^%s*%S+%s+(%S+)") or ""):lower()
        if arg == "share" then QG.LevelReport.Share() else QG.LevelReport.Toggle() end
    elseif (cmd == "guides" or cmd:match("^guides ")) and QG.MyGuides then
        -- 2.0.7: your own guides (make, edit, share, import, choose)
        QG.MyGuides.Slash((input or ""):match("^%s*%S+%s*(.*)$"))
    elseif (cmd == "party plan" or cmd == "party quests") and QG.PartyPlan then
        QG.PartyPlan.Toggle()
    elseif cmd == "party" and QG.PartyGuide then
        -- 2.0.7: your party's guide steps
        QG.PartyGuide.Report()
    elseif cmd == "ask" and QG.HelpMsg then
        -- 2.0.7: looking for help message (fills your chat box; you send it)
        QG.HelpMsg.Ask()
    elseif (cmd == "lowhp" or cmd:match("^lowhp ")) and QG.LowHealth then
        -- 2.0.4: low-health warning on / off / level
        QG.LowHealth.Slash((input or ""):match("^%s*%S+%s*(.*)$"))
    elseif (cmd == "marks" or cmd:match("^marks ")) and QG.RaidMarks then
        -- 2.0.3: raid marks on quest targets
        QG:Print("Automatic raid marking is unavailable on this client. Use the game's target-marker menu or key bindings. Quest icons are unchanged.")
    elseif (cmd == "talents" or cmd == "talent") and QG.TalentAdvisor then
        -- 2.0.2: guide-only talent suggestion (never spends a point)
        QG.TalentAdvisor.Report()
    elseif cmd == "shards" and QG.SoulShards then
        QG.SoulShards.Slash()
    elseif cmd == "perf details" or cmd == "perf raw" or cmd == "perf" or cmd == "performance" then
        local p = QG._perf or {}
        local now = (GetTime and GetTime()) or 0
        local ago = (p.lastRare and p.lastRare > 0) and (now - p.lastRare) or -1
        local agoStr = (ago >= 0) and (string.format("%.1fs ago", ago)) or "never"
        QG:Print(string.format(
            "perf: dirty=%s log=%s logSkip=%s tracker=%s rare=%s rareSkip=%s diag=%s lastRare=%s",
            tostring(p.dirty or 0), tostring(p.log or 0), tostring(p.logSkip or 0),
            tostring(p.tracker or 0),
            tostring(p.rare or 0), tostring(p.rareSkip or 0), tostring(p.diag or 0),
            agoStr))
        QG:Print(string.format(
            "perf pins: mm=%s mmPos=%s mmSkip=%s collectHit=%s collectMiss=%s",
            tostring(p.mm or 0), tostring(p.mmPos or 0), tostring(p.mmSkip or 0),
            tostring(p.collectHit or 0), tostring(p.collectMiss or 0)))
        local rs = (QG.Compat and QG.Compat.RareScannerStatus and QG.Compat.RareScannerStatus()) or {}
        QG:Print(string.format(
            "RareScanner: present=%s hasGetMapPOIs=%s hasHost=%s gaveUp=%s tries=%s source=%s pins=%s",
            tostring(rs.present), tostring(rs.hasAPI), tostring(rs.hasHost),
            tostring(rs.gaveUp), tostring(rs.tries or 0),
            tostring(rs.source or "none"), tostring(rs.count or 0)))
        local db = _G.QuestingGateDB
        local n = (type(db) == "table" and type(db.debugErrors) == "table" and #db.debugErrors) or 0
        QG:Print("debugErrors: " .. tostring(n))
    elseif cmd == "goals" and QG.AdventureGoals then
        QG.AdventureGoals.Open()
    elseif cmd == "feedback" and QG.Feedback then
        QG.Feedback.Open()
    elseif cmd == "diag" or cmd == "diagnostics" then
        -- Force a dump now so SavedVariables hold it after the next /reload.
        if QG.DiagDump then
            QG.DiagDump("slash")
            QG:Print("Troubleshooting report is ready. Type /reload to save it before sharing it with support.")
        else
            QG:Print("Troubleshooting report is unavailable right now.")
        end
    else
        QG:Print("commands: /qg (settings), /qg setup, /qg party quests, /qg on, /qg off, /qg status, /qg tracker, /qg log, /qg minimap on|off, /qg data, /qg source, /qg browse, /qg search, /qg way, /qg profile save|load|list|delete, /qg trainall, /qg mail, /qg copychat, /qg wowhead <id>, /qg nosell <id>, /qg resetpos, /qg options, /qg reset, /qg resetcutscenes, /qg errors, /qg goals, /qg feedback, /qg diag, /qg perf, /qg perf details, /qg town, /qg prof, /qg gather, /qg classquests, /qg unlocks, /qg talents, /qg target, /qg item [name or ID], /qg sells <item>, /qg marks, /qg junk <item>, /qg stock watch <item>, /qg lowhp on|off|<percent>, /qg guide on|off|list|next|back, /qg guides, /qg report [share], /qg recap, /qg party, /qg party plan, /qg ask, /qg undo" .. ((QG.SoulShards and QG.SoulShards.IsWarlock()) and ", /qg shards" or ""))
    end
end
