-- Questing Gate - Settings: luxury standalone window (/qg) plus a page in the
-- game's Options > AddOns list.
local _, QG = ...

-- { title, rows, column }. 1.2.0: Vendor and Social groups; native option sizes.
-- One task-based row inventory shared by the standalone and game-options views.
local LAYOUT = {
    { "General", {
        { "welcome", "Welcome message", "A short hello in chat when you log in." },
    }, 1 },
    { "Questing", {
        { "enabled", "Automatic quest actions", "Turns on the automatic quest actions you choose below, including cutscene skipping." },
        { "autoAccept", "Pick up quests automatically", "Accepts eligible quests when you talk to the quest giver." },
        { "autoAcceptDungeon", "Include dungeon and raid quests", "Allows automatic pickup for dungeon and raid quests." },
        { "autoAcceptPvP", "Include PvP quests", "Allows automatic pickup for PvP quests, including quests that can flag you for PvP." },
        { "autoAcceptEvent", "Include event and holiday quests", "Allows automatic pickup for event and holiday quests." },
        { "skipRepeatable", "Pick up repeatable quests yourself", "Leaves daily and other repeatable quests for you to accept." },
        { "skipTrivial", "Pick up low-level quests yourself", "Leaves quests far below your level for you to accept." },
        { "autoTurnIn", "Hand in quests automatically", "Hands in finished quests. If there are several rewards, you choose unless Pick the best quest reward is on." },
        { "stopForCost", "Ask before a quest takes gold or items", "Pauses an automatic turn-in if it asks for gold, another currency, or items other than quest items." },
        { "shiftPause", "Hold Shift to pause quest actions", "Hold Shift while talking to a quest giver to handle the quest yourself." },
        { "skipDialog", "Go straight to a single quest", "Opens the quest directly when the person you're talking to has only one quest." },
        { "autoContinue", "Choose a single chat option for me", "Chooses the only reply when it's safe to do so. Leaves shops, trainers, flight masters, and bankers alone." },
        { "skipSeenCutscenes", "Skip cutscenes you've seen", "Skips a cutscene after you've watched it once." },
    }, 2 },
    { "Rewards and equipment", {
        { "smartRewardPick", "Pick the best quest reward", "Highlights a suggested reward for your character. With automatic turn-ins on, it can choose the reward for you." },
        { "rewardSellFallback", "Suggest the reward that sells for most", "Uses the vendor price when none of the rewards improves your gear." },
        { "autoEquip", "Equip better gear automatically", "Puts on a recommended upgrade outside combat. Type /qg undo to switch back." },
        { "autoEquipBoE", "Include gear that binds when worn", "Allows automatic upgrades that become yours when equipped. The game still asks before binding." },
    }, 1 },
    { "Tracker", {
        { "tracker", "Show the quest tracker", "Drag to move it. Click a quest to open it, Shift-click to stop tracking it, or right-click for options." },
        { "questItems", "Show buttons for usable quest items", "Use quest items from the tracker. You can also set a key under Key Bindings → AddOns." },
        { "hideBlizzTracker", "Hide the game's quest tracker", "Hides the game's own tracker while ours is showing." },
        { "trackerLocked", "Lock the tracker", "Stops the tracker from being dragged." },
        { "foldInCombat", "Hide the tracker in combat", "Hides the tracker while you're fighting." },
        { "foldInInstance", "Collapse the tracker in dungeons", "Shows only the tracker heading in a dungeon. Click the plus button to open it." },
        { "foldFinished", "Keep finished quests short", "Shows Ready to turn in and hides the extra completion text." },
        { "questTimers", "Timed-quest countdown", "Shows a countdown on timed quests." },
        { "trackerTooltip", "Show quest details on hover", "Point at a tracked quest to see more about it." },
        { "hideInRaid", "Hide addon windows during raids", "Hides the tracker and addon windows inside a raid or while fighting in a raid group." },
        { "trackerNextHub", "Suggest the next questing area", "Shows a suggested area below your tracked quests." },
        { "trackerRouteLine", "Show your next route stop", "Shows the next stop in the Quest Log's turn-in route below your tracked quests." },
        { "trackerTownLine", "Remind me about bags and repairs", "Shows a reminder under your quests when bags are nearly full or gear is worn." },
        { "trackerProfLine", "Remind me to train professions", "Shows a reminder under your quests when you can train the next profession rank." },
        { "trackerSellerLine", "Show the nearest seller", "Shows the closest seller for the item you're looking up." },
        { "trackerPartyProgress", "Party members on your quests", "Shows who in your party has each quest, with their progress when known." },
        { "trackerGameFonts", "Use the game's font on the tracker", "Gives the tracker the standard game font." },
    }, 2 },
    { "Quest log and map", {
        { "mapWindowEnabled", "Use Questing Gate's World Map (M)", "Turn off to open WoW's World Map with M and the minimap's map button. L still opens the Questing Gate Quest Log." },
        { "nameplateIcons", "Mark quest targets above their heads", "Adds a quest mark beside the name of someone or something you need." },
        { "targetPortraitIcon", "Quest icon on the target portrait", "The same mark on your target's portrait." },
        { "gossipQuestIcons", "Quest icons in NPC chat", "Shows ! and ? next to quest names when you talk to an NPC." },
        { "npcGiveTakeTooltip", "Show who starts or ends quests", "Point at a character to see the quests they give or take." },
        { "exploreSearch", "Search for quests, characters, or items", "Use the Browse window or type /qg browse to look up quests, characters, and items." },
        { "zoneQuestBrowser", "Browse quests by zone", "See which quests you can pick up, are working on, or have finished in a zone." },
        { "chatQuestLinks", "Clickable quest links in chat", "Click a quest link in chat to show it on the quest log map." },
        { "zoneLevels", "Zone level ranges on the map", "Shows the zone's level range on the map, like Westfall (10-20)." },
        { "revealUnexplored", "Show the whole map", "Turn this off to dim places you haven't explored." },
        { "fadeMapMoving", "Make the Quest Log see-through while moving", "Lets you see the world through the Quest Log while your character moves." },
        { "questObjectSparkle", "Highlight needed quest objects", "Highlights quest objects and adds quest details when you point at a target." },
    }, 1 },
    { "Map icons", {
        { "mapAvailableIcons", "Show where to pick up quests", "Marks quest givers with a gold exclamation point." },
        { "mapShowTrivial", "Show low-level quests you can pick up", "Marks quests far below your level with a silver exclamation point." },
        { "mapObjectiveSpawns", "Show where to do tracked quests", "Marks areas where you can find the targets for tracked quests." },
        { "mapMinimapIcons", "Quest icons on the minimap", "Shows the same marks on the minimap." },
        { "mapTurnInIcons", "Show where to hand in quests", "Adds turn-in marks where Questing Gate knows the location." },
        { "mapClusterIcons", "Group marks that are close together", "Combines nearby marks so they take up less space on the map." },
        { "mapShowAllQuests", "Show marks for all quests", "Turn this off to show the selected quest, or the top tracked quest if none is selected." },
        { "mapAreaPolygons", "Outline quest areas", "Draws a line around each known quest area." },
        { "mapEdgeIcons", "Point to targets off the map", "Shows a mark at the edge in the direction of a nearby target." },
        { "mapTooltips", "Show quest details on hover", "Point at a creature, item, or object to see its quest and your progress." },
        { "recordOwnData", "Remember places you find while playing", "Saves locations for quest givers, turn-ins, and targets you find." },
        { "useOwnDataOnly", "Use only places I've found", "Shows your recorded quest locations instead of using QuestieDB." },
        { "mapHideUntracked", "Hide marks for quests I don't track", "Hides objective marks for untracked quests." },
        { "mapHideOnContinent", "Hide marks on continent maps", "Hides quest and service marks on the Kalimdor and Eastern Kingdoms maps." },
        { "mapFadeNearPlayer", "Fade marks near you", "Fades marks under your arrow so you can see what's there." },
        { "mapPinPerQuestColor", "Color marks by quest", "Gives each quest's objective marks a slightly different tint." },
        { "mapHideUnexplored", "Hide marks in unexplored areas", "Hides marks in parts of the zone you haven't explored." },
        { "mapTypeIcons", "Label special quests on the map", "Adds symbols for daily, holiday, PvP, and dungeon quests." },
        { "mapLevelFilter", "Show new quests near my level", "Filters pickup marks by level. Quests already in your log still show." },
        { "mapWorldMapIcons", "Show marks on the game's own map", "Adds Questing Gate marks when the game's original world map is open." },
        { "mapChainTooltip", "Show the next quest on hover", "Point at a quest mark to see which quest comes next." },
        { "mapDropRates", "Show how often quest items drop", "Shows the drop chance when known." },
        { "mapRoutes", "Show where wandering characters walk", "Draws a dotted line along a known walking route." },
    }, 2 },
    { "Map services", {
        { "mapServices", "Show service marks and the Map marks button", "Turns on location marks for shops and other services you choose below. Adds a button to change the marks." },
        { "mapSvcRepair", "Repair on the map", "Shows repair vendors on the maps and minimap." },
        { "mapSvcInn", "Innkeepers on the map", "Shows innkeepers on the maps and minimap." },
        { "mapSvcMailbox", "Mailboxes on the map", "Shows mailboxes on the maps and minimap." },
        { "mapSvcClassTrainer", "Class trainers on the map", "Shows class trainers on the maps and minimap." },
        { "mapSvcWeaponMaster", "Weapon masters on the map", "Shows weapon masters on the maps and minimap." },
        { "mapSvcAuctioneer", "Auctioneers on the map", "Shows auctioneers on the maps and minimap." },
        { "mapSvcBanker", "Bankers on the map", "Shows bankers on the maps and minimap." },
        { "mapSvcFlight", "Flight masters on the map", "Shows flight masters on the maps and minimap." },
        { "mapSvcBattlemaster", "Battlemasters on the map", "Shows battlemasters on the maps and minimap." },
        { "mapSvcBarber", "Barbers on the map", "Shows barbers on the maps and minimap, where there are any." },
        { "mapSvcTransmog", "Gear appearance shops on the map", "Marks places to change how your gear looks, where available." },
        { "mapSvcSpirit", "Spirit healers on the map", "Shows spirit healers on the maps and minimap." },
        { "mapSvcProfession", "Profession trainers on the map", "Shows profession trainers on the maps and minimap." },
        { "mapSvcVendor", "Vendors on the map", "Shows general vendors on the maps and minimap." },
        { "mapSvcStable", "Stable masters on the map", "Shows stable masters on the maps and minimap." },
        { "mapSvcMeeting", "Meeting stones on the map", "Shows meeting stones on the maps and minimap." },
        { "mapSvcFood", "Food vendors on the map", "Shows food and drink vendors on the maps and minimap." },
        { "mapSvcReagent", "Spell supply vendors on the map", "Marks vendors who sell spell ingredients." },
        { "mapSvcAmmo", "Ammo vendors on the map", "Shows ammunition vendors on the maps and minimap." },
        { "mapSvcTrainer", "All trainers on the map", "Shows class and profession trainers together." },
    }, 1 },
    { "Minimap", {
        { "minimapSkin", "Gold minimap ring", "A gold and black ring around the minimap, with matching zoom buttons." },
        { "minimapButton", "Show the Questing Gate minimap button", "Click to open the Quest Log. Right-click for settings. Drag to move it around the minimap." },
    }, 2 },
    { "Leveling guides", {
        { "guideOn", "Turn on the text-only leveling guide", "Turns on the older guide opened with /qg guide. Open the guide with pictures using /qg book." },
        { "guidePanel", "Show the text guide window", "Shows the older guide in its own window while it is on." },
        { "guideTracker", "Show the current guide step in the tracker", "Shows one step from the active guide below your tracked quests. Click it to open that guide." },
        { "guideQuestLog", "Show illustrated route in Quest Log", "Shows your current step and next four below the Quest Log's own suggestions. Open /qg book first. Click the heading for the full guide." },
        { "guideArrow", "Show the text guide arrow", "The guide with pictures has its own Arrow button. A waypoint you place takes priority." },
        { "guideAdvice", "Show tips in the text guide", "Shows tips for training, professions, gear, bags, and talents." },
        { "guideHearthButton", "Show the Hearthstone button in the text guide", "Lets you click to use your Hearthstone when the guide calls for it." },
        { "guideAcceptOnly", "Only pick up quests from my active guide", "Limits automatic quest pickup to your current guide. Turn on automatic quest pickup in Questing to use it." },
        { "guideAutoFly", "Take the flight my guide suggests", "When you open the flight map, takes the guide's flight if one available destination matches." },
        { "guideAutoBind", "Set my Hearthstone at the guide's inn", "Talking to the innkeeper named in the current step sets that inn as your home." },
        { "guideFull", "Continue the text guide to level 60", "Keeps the older text guide going after the starting zones. The illustrated guide has its own full route." },
        { "guideDungeons", "Include optional dungeon steps", "Shows dungeon stops in the active guide." },
        { "guideHardcore", "Choose safer guide steps", "Skips some marked group or elite steps and suggests safer spots where known." },
        { "adventureRecap", "Record my adventure recap", "Keeps the latest 120 quest turn-ins, levels and personal goals for this character on your computer. Type /qg recap to view or clear them." },
        { "levelReport", "Track leveling time and experience", "Type /qg report for time played, experience per hour, and time per level." },
        { "guideHelpButton", "Show Ask for help in the text guide", "Prepares a message for group, elite, and dungeon steps. You choose whether to send it." },
    }, 1 },
    { "Quest planning", {
        { "showQuestXP", "Show quest experience", "Shows the experience each quest gives in the quest log and tracker." },
        { "xpWarnings", "Level-up and low-level notes", "Notes when a turn-in will level you up, or a quest has gone low-level." },
        { "nextHub", "Where to quest next", "Suggests areas with quests your character can pick up and ranks them by estimated experience." },
        { "levelEstimate", "Estimate time to my next level", "Uses your recent experience gains to estimate time to the next level." },
        { "turnInRoute", "Suggest an order for quest stops", "Orders your quest stops and turn-ins in the Quest Log and estimates travel time." },
        { "routeArrow", "Point to the next turn-in route stop", "Shows an arrow to the next stop. Your own waypoint takes priority." },
        { "routeFlights", "Suggest flights for the turn-in route", "Suggests a flight when it's faster and tells you when you may need to learn the flight path." },
        { "questChain", "Show quests before and after this one", "Shows related steps and a clickable quest chain map in quest details." },
        { "questChainTooltip", "Show related quests on hover", "Point at a quest in the Quest Log or tracker to see its chain." },
        { "chainRewardHint", "Show the final reward in a quest chain", "Shows a weapon or armor reward at the end of the chain when known." },
        { "markForeverQuests", "Mark quests new to Forever", "Tags quests that were not in the original game: \"New in Forever\" in the log, tracker and map." },
        { "dungeonPackingList", "Enable Dungeon Packing List", "Open the separate screen with /qg dungeons for quests, items, and keys near your level." },
        { "dungeonPackingLog", "Show packing lists in the Quest Log", "Adds links to the separate Dungeon Packing List screen. The packing list must also be enabled." },
        { "escortWarning", "Warn me about escort quests", "Reminds you to stay near the person you're escorting and keep them alive." },
        { "mapDungeonMarks", "Dungeon entrance marks", "Marks entrances of dungeons near your level; hover for the packing list." },
    }, 2 },
    { "Character training", {
        { "trainerReminder", "Remind me about class training", "Names the nearest trainer once per level when new class skills are ready." },
        { "classQuestReminder", "Tell me when a class quest opens", "Shows a reminder and where to start the quest." },
        { "talentReminder", "Unspent talent reminder", "Reminds you when you have talent points to spend." },
        { "professionReminder", "Profession reminder", "When the next profession rank is ready: the nearest trainer who teaches it, plus profession quests." },
        { "talentAdvisor", "Suggest where to spend talent points", "Suggests a talent to choose. You spend the points yourself." },
        { "trainAll", "Buy available training automatically", "Buys all available skills when you open a trainer. This can spend gold." },
    }, 1 },
    { "Travel", {
        { "flightTimes", "Show flight times", "Shows estimated flight times and a countdown while you fly." },
        { "boatTimes", "Show boat and zeppelin times", "Shows estimated departures and travel times at docks and towers." },
        { "waypointArrow", "Show a direction arrow for waypoints", "Right-click a map mark or type /qg way to set a destination." },
        { "townReminders", "Town and bag reminders", "Notes when bags are nearly full or repairs are due, and what to do on reaching a town." },
    }, 2 },
    { "Party and chat", {
        { "mapPartyMarks", "Show my party on the map", "Shows your party members on the Quest Log map." },
        { "partyChat", "Post quest progress in party chat", "Posts when you accept, make progress on, or finish a quest while in a party." },
        { "partyShareStep", "Share my guide step with my party", "Other Questing Gate users in your party can see your step without a chat message." },
        { "partyShowSteps", "Show my party's guide steps", "Shows party members' steps under your guide step in the tracker. Type /qg party to list them." },
        { "partyAnnounceLevel", "Say my level-ups in party chat", "\"Reached level N!\" in party chat when you level up. Only in a party." },
        { "chatTimestamps", "Chat timestamps", "Adds the time to each chat line." },
        { "dailyQuestShare", "Share daily quests with the party", "Shares a daily quest with your party when you accept it." },
        { "perfPartySync", "Share quest progress with my party", "Other Questing Gate users in your party can see your progress without a chat message." },
    }, 1 },
    { "Invitations and trades", {
        { "blockDuels", "Block duel requests", "Declines duel requests." },
        { "blockInvites", "Decline group invites from strangers", "Declines group invites from anyone outside your friends list and guild." },
        { "acceptFriendInvites", "Join groups from friends automatically", "Accepts group invites from in-game and Battle.net friends." },
        { "acceptGuildInvites", "Join groups from guildmates automatically", "Accepts group invites from members of your guild." },
        { "declineSharedStrangers", "Decline quests shared by strangers", "Declines quests shared by anyone who isn't a friend or guildmate." },
        { "declineSharedBG", "Decline quests shared in battlegrounds", "Declines shared quests while you're in a battleground." },
        { "blockTrades", "Block trade requests", "Declines trade requests." },
        { "blockGuildInvites", "Block guild invites", "Declines guild invitations." },
        { "acceptSummon", "Accept summons automatically", "Accepts a summon when it is offered." },
    }, 2 },
    { "Vendors and bags", {
        { "vendorSellJunk", "Sell junk automatically", "Sells grey items and items you marked as junk when you open a shop. Items you marked to keep stay in your bags." },
        { "vendorRepair", "Repair automatically", "Repairs all your gear at vendors who can repair." },
        { "vendorRepairGuild", "Pay for repairs from the guild bank first", "Uses guild funds when your rank allows it." },
        { "vendorSkipConfirm", "Skip some shop confirmations", "Skips some prompts when selling, buying with tokens, or returning items." },
        { "leftoverMarks", "Mark items from quests you've finished", "Marks bag items left over from quests you finished or dropped." },
        { "junkMarks", "Choose which items count as junk", "Alt+Ctrl-click an item to mark it as junk or remove that mark. Automatic junk sales also sell marked items." },
        { "junkSymbols", "Junk symbol in bags", "A small gold coin on junk in your bag windows." },
        { "junkTooltip", "Show why an item is marked as junk", "Point at an item to see whether you marked it as junk or chose to keep it." },
        { "junkDeleteWhenFull", "Offer to delete junk when bags are full", "Asks to delete your cheapest junk. Nothing goes until you click Delete." },
        { "stockWatch", "Watch items that sell out", "Tells you when a vendor has an item on your list. Add one with /qg stock watch." },
        { "stockWatchAuto", "Watch limited recipes and bags too", "Shows limited recipes, patterns, and bags even if they aren't on your list." },
        { "stockMapMarks", "Mark shops with limited items I watch", "Shows those shops with silver marks on the map. You buy items yourself." },
        { "easyDelete", "Fill in DELETE for item destruction", "Types DELETE when the game asks. You still click to confirm." },
        { "enhancedMail", "Collect mail automatically", "Collects gold and attachments when you open the mailbox. Skips mail that asks you to pay." },
    }, 1 },
    { "Targets and sellers", {
        { "targetHelper", "Give me a button to target quest enemies", "Shows a Target button and a keybind. You choose when to click or press it." },
        { "targetCard", "Show the quest target card", "Shows what the target looks like, where it's been found, and what it can drop." },
        { "targetCardLocked", "Lock the target card", "Stops the target card from being dragged." },
        { "whoSells", "Find vendors for an item", "Mark known vendors on the map with /qg sells or Alt-click an item." },
        { "whoSellsTooltip", "Show the nearest seller on hover", "Point at an item to see the nearest known vendor who sells it." },
        { "whoSellsAltClick", "Alt-click an item to find sellers", "Alt-click an item in bags, chat or loot to mark its sellers." },
        { "whoSellsOpenMap", "Open the map on the nearest seller", "Opens the quest-log map on the zone of the nearest seller." },
    }, 2 },
    { "Health and survival", {
        { "lowHealthWarn", "Low-health warning", "Warns when your health is low (25% by default; /qg lowhp <percent>)." },
        { "lowHealthFlash", "Flash the screen edges at low health", "Shows a red glow until your health recovers." },
        { "lowHealthSound", "Play a warning sound", "One alert sound when your health drops to the warning level." },
        { "autoRes", "Accept a resurrection automatically", "Accepts a resurrection when someone offers one." },
        { "bgRelease", "Auto-release in battlegrounds", "Releases your spirit automatically when you die in a battleground." },
        { "soulShardCap", "Warn me if I carry too many soul shards", "Warlocks get a reminder when they carry more shards than their limit." },
        { "soulShardDelete", "Show the Delete extra soul shards button", "Lets you delete shards over your limit after you confirm." },
    }, 1 },
    { "Game conveniences", {
        { "hideErrorSpam", "Hide red error messages", "Hides red messages like \"Not enough mana\"." },
        { "fasterLoot", "Pick up auto-loot faster", "Takes everything together when the game's auto-loot setting is on." },
        { "maxCameraZoom", "Let the camera zoom farther out", "Lets you zoom out as far as the game allows." },
        { "skipTutorials", "Skip tutorials and tip pop-ups", "Hides tutorial boxes and tip pop-ups. Important confirmations still show." },
        { "hideGryphons", "Hide action-bar gryphons", "Hides the gryphons at the ends of the main action bar." },
        { "instantQuestText", "Instant quest text", "Shows quest text all at once instead of typing it out." },
        { "leadInWarnings", "Tell me when an earlier quest is available", "Shows a chat note when you can still take a quest that leads into this one." },
        { "developerIds", "Show quest and NPC IDs", "Adds quest and NPC ID numbers to tooltips." },
        { "sodRunes", "Season of Discovery runes", "Shows rune spots you've found. Season of Discovery realms only." },
    }, 2 },
    { "Sounds", {
        { "muteAnnoyances", "Mute error voices", "Mutes spoken errors such as I can't do that yet." },
        { "muteMoreSounds", "Mute more game alert sounds", "Also mutes some small interface sounds. Music and weather still play." },
    }, 1 },
    { "Compatibility", {
        { "suppressQuestieUI", "Hide Questie's marks and tracker", "Hides those parts of Questie when both addons are installed." },
        { "rareScannerLogMap", "Show RareScanner finds on the Quest Log map", "Shows RareScanner's rare creatures and treasures if RareScanner is installed." },
        { "exportSocialDiary", "Share quest milestones with Social Diary", "Keeps up to 128 recent quest turn-ins on this character for the optional Social Diary adapter." },
        { "compatHandBackSocial", "Let another addon handle invites and trades", "Hands duel, group invite, and trade responses back to the other addon." },
        { "dbmMapDisplay", "Show Deadly Boss Mods marks", "Shows Deadly Boss Mods marks on the Quest Log map when available." },
        { "muteQuestieMessages", "Mute other players' Questie chat", "Hides Questie's chat messages from other players." },
    }, 2 },
    { "Performance", {
        { "perfMinimapMoving", "Update minimap marks while I move", "Turn this off to update the marks only when you stop moving." },
        { "perfBackgroundDB", "Load quest information after signing in", "Turn this off to wait until you first open the Quest Log or a map." },
    }, 1 },
}

local allToggles, layouts, controlsByKey = {}, {}, {}

local function keepControl(control, ...)
    allToggles[#allToggles + 1] = control
    for index = 1, select("#", ...) do
        local key = select(index, ...)
        local controls = controlsByKey[key] or {}
        controls[#controls + 1] = control
        controlsByKey[key] = controls
    end
end

-- 2.0.0-beta.32: the quest-sound picker. One gold button that cycles
-- Game quest sound / Chime / Bell / Soft click / Coins / Off and plays a
-- sample, plus a one-line explanation under it.
local function soundRow(parent)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(48)
    local btn = QG:Button(row, "Quest sound: Game quest sound", 260, function()
        if QG.Sounds and QG.Sounds.Cycle then QG.Sounds.Cycle() end
        row:Refresh()
    end)
    btn:SetPoint("TOPLEFT")
    local help = QG:Label(row, "Click to try the next sound. It plays when you finish a quest objective. Choose Off for silence.", "QGSetHelp", 1, 1, 1)
    help:SetPoint("TOPLEFT", btn, "BOTTOMLEFT", 2, -4)
    help:SetJustifyH("LEFT")
    row.btn, row.help = btn, help
    function row:SetRowWidth(w)
        self:SetWidth(w)
        if btn.FitLabel then btn:FitLabel(math.min(260, w)) else btn:SetWidth(math.min(280, w)) end
        help:SetWidth(w)
        if help.SetWordWrap then help:SetWordWrap(true) end
    end
    function row:FitHeight()
        local h = (btn:GetHeight() or 22) + 6 + ((help.GetStringHeight and help:GetStringHeight()) or 12) + 4
        self:SetHeight(h)
        return h
    end
    function row:Refresh()
        local lab = (QG.Sounds and QG.Sounds.Label and QG.Sounds.Label()) or "Game quest sound"
        QG.SafeSetText(btn, "Quest sound: " .. lab)
        if btn.FitLabel then btn:FitLabel() end
    end
    row:Refresh()
    return row
end

-- 2.0.0: Performance preset and map mark density cycle buttons.
local function cycleRow(parent, width, label, cycle, helpText)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(48)
    local btn = QG:Button(row, label(), width, function() cycle(); row:Refresh() end)
    btn:SetPoint("TOPLEFT")
    local help = QG:Label(row, helpText(), "QGSetHelp", 1, 1, 1)
    help:SetPoint("TOPLEFT", btn, "BOTTOMLEFT", 2, -4)
    help:SetJustifyH("LEFT")
    row.btn, row.help = btn, help
    function row:SetRowWidth(w)
        self:SetWidth(w)
        if btn.FitLabel then btn:FitLabel(math.min(width, w)) else btn:SetWidth(math.min(width, w)) end
        help:SetWidth(w)
        if help.SetWordWrap then help:SetWordWrap(true) end
    end
    function row:FitHeight()
        local h = (btn:GetHeight() or 22) + 6 + ((help.GetStringHeight and help:GetStringHeight()) or 12) + 4
        self:SetHeight(h)
        return h
    end
    function row:Refresh()
        QG.SafeSetText(btn, label())
        if btn.FitLabel then btn:FitLabel() end
        QG.SafeSetText(help, helpText())
    end
    row:Refresh()
    return row
end
local function perfPresetRow(parent)
    local PF = QG.Perf
    local r = cycleRow(parent, 240,
        function() return "Performance setting: " .. ((PF and PF.LABEL[PF.Preset()]) or "Balanced") end,
        function() if PF then PF.CyclePreset() end end,
        function() return (PF and PF.HELP[PF.Preset()]) or "" end)
    r.qgKind = "perfPreset"
    return r
end
local function perfDensityRow(parent)
    local PF = QG.Perf
    local r = cycleRow(parent, 260,
        function() return "Number of map marks: " .. ((PF and PF.DENSITY_LABEL[PF.Density()]) or "Normal") end,
        function() if PF then PF.CycleDensity() end end,
        function() return "Fewer keeps the map less crowded. More shows extra places to do quests." end)
    r.qgKind = "perfDensity"
    return r
end
-- 2.0.1: when "bags nearly full" and "repairs due" kick in
local function townSliders(parent, list)
    local a = QG:Slider(parent, "townBagSlots", 0, 12, 1, function(v)
        local n = math.floor((v or 4) + 0.5)
        return "Bag reminder at " .. n .. " free slot" .. (n == 1 and "" or "s")
    end)
    local b = QG:Slider(parent, "townRepairAt", 10, 50, 5, function(v)
        return "Repair reminder at " .. math.floor((v or 25) + 0.5) .. "% durability"
    end)
    keepControl(a, "townBagSlots")
    keepControl(b, "townRepairAt")
    list[#list + 1] = a; list[#list + 1] = b
    return a, b
end
local function shardSliderAndButton(parent, list)
    local sl = QG:Slider(parent, "soulShardMax", 5, 40, 1, function(v) return "Soul shard limit: " .. math.floor((v or 20) + 0.5) end)
    keepControl(sl, "soulShardMax")
    list[#list + 1] = sl
    local del = QG:Button(parent, "Delete extra soul shards", 220, function()
        if QG.SoulShards then QG.SoulShards.ConfirmDelete() end
    end)
    del.FitHeight = function(self) return self:GetHeight() end
    if del.FitLabel then del:FitLabel() end
    list[#list + 1] = del
    return sl, del
end

local function refreshAll()
    for _, t in ipairs(allToggles) do t:Refresh() end
end
QG:On("SETTING_CHANGED", function(key)
    if key == "*" or (type(key) == "string" and key:find("^perf")) then
        refreshAll()
    elseif controlsByKey[key] then
        for _, control in ipairs(controlsByKey[key]) do control:Refresh() end
    end
    if key == "*" or key == "textScale" then QG:ApplyTextScale() end
end)
QG:On("TEXT_SCALED", function() for _, fn in ipairs(layouts) do fn() end end)   -- same width, new text heights
QG:On("READY", function() QG:ApplyTextScale() end)

-- Both windows build their pages from the same settings inventory.
local window

local ROW_BY_KEY = {}
for _, group in ipairs(LAYOUT) do
    for _, row in ipairs(group[2]) do
        ROW_BY_KEY[row[1]] = row
    end
end

-- Slider factory used by individual Options pages. Same widgets as the
-- luxury window, so values stay in sync through allToggles / refreshAll.
local function makeSlider(parent, key, lo, hi, step, fmt)
    return QG:Slider(parent, key, lo, hi, step, fmt)
end

-- Rows that only make sense on some realms (beta.33: no Season of
-- Discovery rune option on WoW Forever / Era realms).
local function rowApplies(key)
    if key == "sodRunes" then
        return QG.IsSeasonOfDiscovery and QG.IsSeasonOfDiscovery() or false
    end
    -- 2.0.0: soul-shard options are for warlocks only
    if key == "soulShardCap" or key == "soulShardDelete" or key == "soulShardMax" then
        return QG.SoulShards and QG.SoulShards.IsWarlock() or false
    end
    -- 2.0.0: no Barber / Transmogrifier toggles on realms that lack them
    local role = QG.Services and QG.Services.RoleForKey and QG.Services.RoleForKey(key)
    if role and QG.Services.RoleAvailable then
        return QG.Services.RoleAvailable(role)
    end
    return true
end
QG.SettingsRowApplies = rowApplies

-- Derive each page from the same inventory: a setting has one home in
-- either view, and future changes cannot silently duplicate a second list.
local PAGE_EXTRAS = {
    ["General"] = {luxury=true, hint=true},
    ["Leveling guides"] = {adventureRecap=true},
    ["Tracker"] = {trackerExtras=true},
    ["Quest log and map"] = {logMapExtras=true},
    ["Map icons"] = {mapMarks=true},
    ["Minimap"] = {minimap=true},
    ["Travel"] = {townExtras=true},
    ["Health and survival"] = {shardExtras=true},
    ["Vendors and bags"] = {itemAssistant=true},
    ["Sounds"] = {soundExtras=true},
    ["Performance"] = {perfExtras=true},
}
local QUICK_TRACKER = {"tracker", "trackerLocked", "foldInCombat", "trackerRouteLine"}
local LANDING = {name="General", keys=QUICK_TRACKER, luxury=true, hint=true, landing=true}
local PAGE_BY_NAME = {}
for _, group in ipairs(LAYOUT) do
    local page = {name=group[1], keys={}}
    for _, row in ipairs(group[2]) do page.keys[#page.keys+1] = row[1] end
    for key, value in pairs(PAGE_EXTRAS[group[1]] or {}) do page[key] = value end
    PAGE_BY_NAME[page.name] = page
end

-- Put the pages shown in the approved navigation first in both settings views.
-- Keep every other page in its existing relative order.
local PAGES, pinned = {}, {}
for _, name in ipairs({"General", "Tracker", "Quest log and map", "Map icons", "Minimap", "Leveling guides", "Sounds"}) do
    PAGES[#PAGES+1] = PAGE_BY_NAME[name]
    pinned[name] = true
end
for _, group in ipairs(LAYOUT) do
    if not pinned[group[1]] then PAGES[#PAGES+1] = PAGE_BY_NAME[group[1]] end
end
PAGES[#PAGES+1] = {name="Exclusions", keys={}, exclusions=true}
PAGES[#PAGES+1] = {name="Profiles", keys={}, profiles=true}

-- Use the existing preferences for these shortcuts. The full Quest planning
-- page still contains the same dungeon options.
local GUIDE_SHORTCUTS = {"guideOn", "dungeonPackingList", "dungeonPackingLog"}
local GUIDE_PAGE = PAGE_BY_NAME["Leveling guides"]
local LUXURY_GUIDE = {name="Guides", keys={}, shortcuts=GUIDE_SHORTCUTS}
for _, key in ipairs(GUIDE_PAGE.keys) do
    if key ~= "guideOn" then LUXURY_GUIDE.keys[#LUXURY_GUIDE.keys+1] = key end
end

local function appendSlider(parent, list, key, lo, hi, step, fmt)
    local sl = makeSlider(parent, key, lo, hi, step, fmt)
    keepControl(sl, key)
    list[#list + 1] = sl
    return sl
end

-- Both settings windows show the same per-character list. Use the
-- vendor's existing exception store so slash and bag changes appear here.
local function saleExceptionEditor(parent)
    local holder = CreateFrame("Frame", nil, parent)
    local page, perPage = 1, 5
    local intro = QG:Label(holder, "This character's keep list protects items from automatic junk selling and junk-deletion prompts. Enter an item ID or paste an item link.", "QGSetHelp", 1, 1, 1)
    intro:SetPoint("TOPLEFT")
    intro:SetWordWrap(true)
    local input = CreateFrame("EditBox", nil, holder, "InputBoxTemplate")
    input:SetAutoFocus(false)
    input:SetFontObject("QGSetLabel")
    input:SetHeight(24)
    input:SetMaxLetters(512)
    input:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", 4, -10)
    local status = QG:Label(holder, "", "QGSetHelp", 1, 1, 1)
    local function add()
        local id = QG.Junk.SetSaleException(QG.SafeGetText(input), true)
        QG.SafeSetText(status, id and ("Protected item " .. id .. ".") or "Enter a positive item ID or paste an item link.")
        if id then input:SetText(""); input:ClearFocus() end
    end
    local protect = QG:Button(holder, "Keep item", 92, add)
    protect:SetPoint("LEFT", input, "RIGHT", 8, 0)
    input:SetScript("OnEnterPressed", add)
    input:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    status:SetPoint("TOPLEFT", input, "BOTTOMLEFT", -4, -5)
    status:SetWordWrap(true)
    status:SetHeight(34)
    status:SetJustifyV("TOP")
    local summary = QG:Label(holder, "", "QGSetLabel", unpack(QG.COLORS.goldText or QG.COLORS.gold))
    summary:SetPoint("TOPLEFT", status, "BOTTOMLEFT", 0, -8)
    local rows = {}
    for i = 1, perPage do
        local row = CreateFrame("Frame", nil, holder)
        row:SetHeight(27)
        local y = -(i - 1) * 27 - 5
        row:SetPoint("TOPLEFT", summary, "BOTTOMLEFT", 0, y)
        row:SetPoint("TOPRIGHT", summary, "BOTTOMRIGHT", 0, y)
        local label = QG:Label(row, "", "QGSetLabel", 1, 1, 1)
        local remove = QG:Button(row, "Remove", 82, function()
            if row.itemID then
                QG.Junk.SetSaleException(row.itemID, false)
                QG.SafeSetText(status, "Item removed from the keep list.")
            end
        end)
        remove:SetPoint("RIGHT")
        label:SetPoint("LEFT")
        label:SetPoint("RIGHT", remove, "LEFT", -8, 0)
        if label.SetWordWrap then label:SetWordWrap(false) end
        row.label = label
        rows[i] = row
    end
    local back = QG:Button(holder, "Back", 72, function() page = page - 1; holder:Refresh() end)
    local forward = QG:Button(holder, "Next", 72, function() page = page + 1; holder:Refresh() end)
    back:SetPoint("TOPLEFT", summary, "BOTTOMLEFT", 0, -perPage * 27 - 8)
    forward:SetPoint("LEFT", back, "RIGHT", 8, 0)
    function holder:SetRowWidth(width)
        self:SetWidth(width)
        intro:SetWidth(width)
        input:SetWidth(width - protect:GetWidth() - 16)
        status:SetWidth(width)
        summary:SetWidth(width)
    end
    function holder:FitHeight()
        return intro:GetStringHeight() + status:GetHeight() + summary:GetStringHeight() + perPage * 27 + 83
    end
    function holder:Refresh()
        local entries = QG.Junk.SaleExceptions()
        local pages = math.max(1, math.ceil(#entries / perPage))
        page = math.max(1, math.min(pages, page))
        QG.SafeSetText(summary, #entries > 0
            and string.format("%d protected · Page %d of %d", #entries, page, pages)
            or "No protected items")
        for i, row in ipairs(rows) do
            local entry = entries[(page - 1) * perPage + i]
            row.itemID = entry and entry.id
            row:SetShown(entry ~= nil)
            if entry then
                QG.SafeSetText(row.label, entry.name and (entry.id .. " · " .. entry.name) or ("Item " .. entry.id))
            end
        end
        back:SetEnabled(page > 1)
        forward:SetEnabled(page < pages)
        back:SetShown(pages > 1)
        forward:SetShown(pages > 1)
    end
    holder:Refresh()
    QG:On("VENDOR_EXCLUSIONS_CHANGED", function() holder:Refresh() end)
    return holder
end

local function buildPageContent(parent, x0, y0, onHeight, page, action)
    local ROW_GAP = page.landing and 5 or 7
    local items = {}

    local function addHeader(text)
        local header = QG:Label(parent, text, "QGSetHeader", unpack(QG.COLORS.goldText or QG.COLORS.gold))
        local rule = QG:GoldDivider(parent, 6)
        rule:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -2)
        rule:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", 0, -2)
        items[#items + 1] = { header = header, rule = rule }
    end

    local function addToggle(key, compact)
        local row = ROW_BY_KEY[key]
        if not row or not rowApplies(key) then return end

        local item = QG:Toggle(parent, row[2], compact and "" or row[3], key)
        if compact and item.box and item.fs then
            item.box:SetSize(24, 24)
            item.fs:ClearAllPoints()
            item.fs:SetPoint("TOPLEFT", 33, -3)
            if item.fs.SetWordWrap then item.fs:SetWordWrap(true) end
            function item:SetRowWidth(width)
                self:SetWidth(width)
                self.fs:SetWidth(width - 34)
            end
            function item:FitHeight()
                self:SetHeight(math.max(26, self.fs:GetStringHeight() + 7))
                return self:GetHeight()
            end
            item:HookScript("OnEnter", function(self)
                if not GameTooltip then return end
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                QG.SafeTooltipSetText(GameTooltip, row[2], 1, 1, 1)
                QG.SafeAddLine(GameTooltip, row[3], 1, 1, 1, true)
                GameTooltip:Show()
            end)
            item:HookScript("OnLeave", function(self)
                if GameTooltip and (not GameTooltip.IsOwned or GameTooltip:IsOwned(self)) then
                    GameTooltip:Hide()
                end
            end)
        end
        keepControl(item, key)
        items[#items + 1] = item
    end

    if not page.landing and #page.keys > 0 then addHeader(page.name) end
    if page.shortcuts then
        for _, key in ipairs(page.shortcuts) do addToggle(key) end
        addHeader("More guide options")
    end
    if page.adventureRecap and QG.AdventureRecap then
        items[#items + 1] = QG:Button(parent, "Open adventure recap", 170, QG.AdventureRecap.Open)
    end
    if page.itemAssistant and QG.ItemAssistant then
        items[#items + 1] = QG:Button(parent, "Open item assistant", 170, function() QG.ItemAssistant.Open() end)
    end
    for _, key in ipairs(page.keys) do addToggle(key, page.landing) end

    if page.perfExtras then
        local pr, dr = perfPresetRow(parent), perfDensityRow(parent)
        table.insert(allToggles, pr); table.insert(allToggles, dr)
        table.insert(items, 2, dr)
        table.insert(items, 2, pr) -- right under the Performance header
    end

    if page.exclusions then
        addHeader("Keep items when selling junk")
        local editor = saleExceptionEditor(parent)
        keepControl(editor)
        items[#items + 1] = editor
        addHeader("Automatic quest pickup")
        for _, key in ipairs({"skipRepeatable", "skipTrivial", "autoAcceptDungeon", "autoAcceptPvP", "autoAcceptEvent", "guideAcceptOnly"}) do
            addToggle(key)
        end
        addHeader("Map visibility")
        for _, key in ipairs({"mapShowTrivial", "mapHideUntracked", "mapHideOnContinent", "mapHideUnexplored", "mapLevelFilter"}) do
            addToggle(key)
        end
    end

    if page.townExtras then townSliders(parent, items) end

    if page.shardExtras and rowApplies("soulShardMax") then
        shardSliderAndButton(parent, items)
    end

    if page.soundExtras then
        local sr = soundRow(parent)
        keepControl(sr, "questSoundSet", "questSounds")
        table.insert(items, 2, sr) -- right under the Sounds header
    end

    if page.trackerExtras then
        addHeader("Appearance")
        appendSlider(parent, items, "trackerTransparency", 0, 80, 5, function(v)
            return "Tracker transparency: " .. math.floor(v + 0.5) .. "%"
        end)
        appendSlider(parent, items, "trackerScale", 0.7, 1.5, 0.05, function(v) return "Tracker size: " .. math.floor(v * 100 + 0.5) .. "%" end)
        appendSlider(parent, items, "textScale", 0.8, 1.5, 0.05, function(v) return "Text size: " .. math.floor(v * 100 + 0.5) .. "%" end)
        appendSlider(parent, items, "trackerWidth", 260, 460, 10, function(v) return "Tracker width: " .. math.floor(v + 0.5) end)
        local SORT_ORDER = { "zone", "level", "distance", "complete" }
        local SORT_LABEL = { zone = "zone", level = "level", distance = "distance", complete = "finished first" }
        local sortRow = CreateFrame("Frame", nil, parent)
        sortRow:SetHeight(24)
        local sortBtn = QG:Button(sortRow, "Sort tracker: zone", 220, function()
            local cur = QG:Get("trackerSort") or "zone"
            local idx = 1
            for i, k in ipairs(SORT_ORDER) do if k == cur then idx = i end end
            QG:Set("trackerSort", SORT_ORDER[(idx % #SORT_ORDER) + 1])
            sortRow:Refresh()
        end)
        sortBtn:SetPoint("TOPLEFT")
        function sortRow:SetRowWidth(w)
            self:SetWidth(w)
            sortBtn:SetWidth(math.min(260, w))
        end
        function sortRow:FitHeight() return 24 end
        function sortRow:Refresh()
            local k = QG:Get("trackerSort") or "zone"
            QG.SafeSetText(sortBtn, "Sort tracker: " .. (SORT_LABEL[k] or k))
        end
        sortRow:Refresh()
        keepControl(sortRow, "trackerSort")
        items[#items + 1] = sortRow
        local resetPos = QG:Button(parent, "Reset position", 130, function() QG:ResetTrackerPosition() end)
        resetPos.FitHeight = function(self) return self:GetHeight() end
        items[#items + 1] = resetPos
    end

    if page.logMapExtras then
        addHeader("Size")
        appendSlider(parent, items, "questLogScale", 0.6, 1.2, 0.05, function(v) return "Quest log size: " .. math.floor(v * 100 + 0.5) .. "%" end)
        -- 2.0.0: our M world map window
        appendSlider(parent, items, "mapWindowScale", 0.5, 1.2, 0.05, function(v) return "World map size: " .. math.floor(v * 100 + 0.5) .. "%" end)
        appendSlider(parent, items, "mapWindowAlpha", 0.4, 1, 0.05, function(v) return "World map visibility: " .. math.floor(v * 100 + 0.5) .. "%" end)
    end

    if page.mapMarks then
        -- Data source readout and cycle, same as the luxury Map icons group.
        local read = CreateFrame("Frame", nil, parent)
        local lab = QG:Label(read, "Using: --", "QGSetHelp", 1, 1, 1)
        lab:SetPoint("TOPLEFT")
        lab:SetJustifyH("LEFT")
        function read:SetRowWidth(w)
            self:SetWidth(w)
            lab:SetWidth(w)
            if lab.SetWordWrap then lab:SetWordWrap(true) end
        end
        function read:FitHeight()
            return math.max(32, (lab.GetStringHeight and lab:GetStringHeight() or 16) + 10)
        end
        function read:Refresh()
            local src = (QG.Data and QG.Data.StatusText and QG.Data.StatusText()) or "none"
            QG.SafeSetText(lab, "Using: " .. src)
        end
        read:Refresh()
        keepControl(read, "dataSource", "useOwnDataOnly")
        items[#items + 1] = read
        local SRC_LABEL = { auto = "Automatic", own = "Only places I've visited", questiedb = "Use QuestieDB first" }
        local srcRow = CreateFrame("Frame", nil, parent)
        srcRow:SetHeight(24)
        local srcBtn = QG:Button(srcRow, "Quest information: Automatic", 280, function()
            if QG.CycleDataSource then QG.CycleDataSource() end
            srcRow:Refresh()
            if read.Refresh then read:Refresh() end
        end)
        srcBtn:SetPoint("TOPLEFT")
        function srcRow:SetRowWidth(w)
            self:SetWidth(w)
            srcBtn:SetWidth(math.min(320, w))
        end
        function srcRow:FitHeight() return 24 end
        function srcRow:Refresh()
            local k = (QG.DataSourcePref and QG.DataSourcePref()) or "auto"
            QG.SafeSetText(srcBtn, "Quest information: " .. (SRC_LABEL[k] or k))
        end
        srcRow:Refresh()
        keepControl(srcRow, "dataSource", "useOwnDataOnly")
        items[#items + 1] = srcRow

        addHeader("Icon sizes")
        appendSlider(parent, items, "mapPinSize", 0.7, 1.5, 0.05, function(v) return "Map icon size: " .. math.floor(v * 100 + 0.5) .. "%" end)
        appendSlider(parent, items, "mapPinGlow", 0, 1, 0.05, function(v) return "Map icon glow: " .. math.floor(v * 100 + 0.5) .. "%" end)
        appendSlider(parent, items, "mapPinFade", 0.15, 1, 0.05, function(v) return "Map icon visibility: " .. math.floor(v * 100 + 0.5) .. "%" end)
        appendSlider(parent, items, "mapPinSizeAvailable", 0.5, 2.0, 0.05, function(v) return "Available '!' size: " .. math.floor(v * 100 + 0.5) .. "%" end)
        appendSlider(parent, items, "mapPinSizeTurnin", 0.5, 2.0, 0.05, function(v) return "Turn-in '?' size: " .. math.floor(v * 100 + 0.5) .. "%" end)
        appendSlider(parent, items, "mapPinSizeSpawn", 0.5, 2.0, 0.05, function(v) return "Quest target icon size: " .. math.floor(v * 100 + 0.5) .. "%" end)
        appendSlider(parent, items, "mapPinSizeSlay", 0.5, 2.0, 0.05, function(v) return "Defeat target icon size: " .. math.floor(v * 100 + 0.5) .. "%" end)
        appendSlider(parent, items, "mapPinSizeLoot", 0.5, 2.0, 0.05, function(v) return "Collect item icon size: " .. math.floor(v * 100 + 0.5) .. "%" end)
        appendSlider(parent, items, "mapPinSizeObject", 0.5, 2.0, 0.05, function(v) return "Quest object icon size: " .. math.floor(v * 100 + 0.5) .. "%" end)
        appendSlider(parent, items, "mapPinSizeEvent", 0.5, 2.0, 0.05, function(v) return "Event icon size: " .. math.floor(v * 100 + 0.5) .. "%" end)
        appendSlider(parent, items, "mapPinSizeTalk", 0.5, 2.0, 0.05, function(v) return "Talk icon size: " .. math.floor(v * 100 + 0.5) .. "%" end)
        appendSlider(parent, items, "mapPinSizeInteract", 0.5, 2.0, 0.05, function(v) return "Interact icon size: " .. math.floor(v * 100 + 0.5) .. "%" end)
        appendSlider(parent, items, "mapIconCap", 0, 200, 10, function(v)
            v = math.floor((v or 0) + 0.5)
            if v <= 0 then return "Map mark limit: No limit" end
            return "Map mark limit: " .. tostring(v)
        end)
        appendSlider(parent, items, "mapObjectivePerQuest", 1, 8, 1, function(v)
            v = math.floor((v or 0) + 0.5)
            return "Places shown per quest: " .. tostring(v)
        end)
    end

    if page.minimap then
        addHeader("Size")
        appendSlider(parent, items, "mapPinSizeMinimap", 0.5, 2.0, 0.05, function(v) return "Minimap icon size: " .. math.floor(v * 100 + 0.5) .. "%" end)
    end

    if page.profiles then
        addHeader("Profiles")
        local perChar = QG:Toggle(parent, "Use settings for this character only",
            "Turn this off to share settings across your characters.", "__char",
            function() return QuestingGateCharDB and QuestingGateCharDB.useCharacter end,
            function(v) QG:SetUseCharacter(v) end)
        table.insert(allToggles, perChar)
        items[#items + 1] = perChar
        local resetRow = CreateFrame("Frame", nil, parent)
        resetRow:SetHeight(30)
        local reset = QG:Button(resetRow, "Reset to defaults", 160, function() QG:ResetSettings() end, true)
        reset:SetPoint("TOPLEFT")
        if reset.FitLabel then reset:FitLabel(160) end
        local note = QG:Label(resetRow, "Resets the settings for the account or character you are using.", "QGSetHelp", 1, 1, 1)
        note:SetPoint("TOPLEFT", reset, "BOTTOMLEFT", 0, -6)
        note:SetWordWrap(true)
        function resetRow:SetRowWidth(w)
            self:SetWidth(w)
            note:SetWidth(w)
        end
        function resetRow:FitHeight()
            return reset:GetHeight() + 6 + (note:GetStringHeight() or 16)
        end
        items[#items + 1] = resetRow
    end

    if page.hint and QG.AdventureGoals then
        items[#items + 1] = QG:Button(parent, "Adventure goals", 170, function() QG.AdventureGoals.Open() end)
    end

    if page.hint and QG.Feedback then
        local feedback = QG:Button(parent, "Compose feedback", 170, QG.Feedback.Open)
        items[#items + 1] = feedback
    end

    local hint, overview
    if page.hint then
        overview = QG:Label(parent, "Track quests, find places on the map, and follow leveling guides. QuestieDB supplies quest information.", "QGSetHelp", 1, 1, 1)
        overview:SetWordWrap(true)
        hint = QG:Label(parent, "Open the Quest Log with /qg log, the leveling guide with /qg book, or quest search with /qg browse. Type /qg for settings or /qg status to see what's on.", "QGSetHelp", 1, 1, 1)
    end

    local width = 560
    local function relayout(w)
        width = w or width
        local colW = math.max(200, width - (x0 or 12) - 8)
        local y = y0
        local function placeOverview()
            overview:SetWidth(colW - 6)
            overview:ClearAllPoints()
            overview:SetPoint("TOPLEFT", x0, y)
            y = y - overview:GetStringHeight() - 10
        end
        for i, item in ipairs(items) do
            if item.header then
                if y ~= y0 then y = y - 10 end
                item.header:ClearAllPoints(); item.header:SetPoint("TOPLEFT", x0, y)
                item.header:SetWidth(colW - 6)
                item.rule:ClearAllPoints()
                    item.rule:SetPoint("TOPLEFT", item.header, "BOTTOMLEFT", 0, -2)
                    item.rule:SetPoint("TOPRIGHT", item.header, "BOTTOMRIGHT", 0, -2)
                    if item.rule.SetHeight then item.rule:SetHeight(6) end
                y = y - (item.header.GetStringHeight and item.header:GetStringHeight() or 16) - 14
            else
                if item.SetRowWidth then item:SetRowWidth(colW - 6) end
                item:ClearAllPoints(); item:SetPoint("TOPLEFT", x0, y)
                local h = (item.FitHeight and item:FitHeight()) or (item.GetHeight and item:GetHeight()) or 24
                y = y - h - ROW_GAP
            end
        end
        if action then
            y = y - 12
            action.rule:ClearAllPoints()
            action.rule:SetPoint("TOPLEFT", x0, y)
            action.rule:SetWidth(colW - 6)
            y = y - 15
            action.button:ClearAllPoints()
            action.button:SetPoint("TOPLEFT", x0, y)
            y = y - action.button:GetHeight() - 8
        end
        if overview then
            y = y - 12
            placeOverview()
        end
        if hint then
            hint:SetWidth(colW - 6)
            hint:SetWordWrap(true)
            hint:ClearAllPoints(); hint:SetPoint("TOPLEFT", x0, y - 4)
            y = y - (hint.GetStringHeight and hint:GetStringHeight() or 28) - 8
        end
        if onHeight then onHeight(-y) end
    end
    table.insert(layouts, relayout)
    return relayout
end

-- Keep the scrollbars on the outer edges, away from the settings labels.
local function settingsScroll(parent, name)
    local scroll = CreateFrame("ScrollFrame", name, parent, "UIPanelScrollFrameTemplate")
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(1, 1)
    scroll:SetScrollChild(child)
    if not name:find("^QuestingGateOptions_") and QG.LitaScrollBar then QG:LitaScrollBar(scroll) end
    if scroll.EnableMouseWheel then scroll:EnableMouseWheel(true) end
    return scroll, child
end

local function setScrollHeight(scroll, child, height)
    child:SetHeight(math.max(height, scroll:GetHeight() or 0, 1))
    if scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect() end
    local offset = scroll:GetVerticalScroll()
    local limit = scroll:GetVerticalScrollRange()
    if offset > limit then scroll:SetVerticalScroll(limit) end
end

local NAV_ICONS = {
    General="interact", Tracker="note", ["Quest log and map"]="explore", Exclusions="loot",
    ["Map icons"]="complete", Minimap="travel", ["Leveling guides"]="levelup", Sounds="talk",
    Questing="available", ["Rewards and equipment"]="loot", ["Map services"]="talk",
    ["Quest planning"]="dungeon", ["Character training"]="levelup", Travel="flight",
    ["Party and chat"]="talk", ["Invitations and trades"]="interact", ["Vendors and bags"]="loot",
    ["Targets and sellers"]="slay", ["Health and survival"]="hearth", ["Game conveniences"]="repeatable",
    Compatibility="interact", Performance="complete", Profiles="note",
}

local function buildWindow()
    window = CreateFrame("Frame", "QuestingGateWindow", UIParent)
    local screenWidth, screenHeight = UIParent:GetWidth(), UIParent:GetHeight()
    window:SetSize(math.max(550, math.min(860, screenWidth * 0.93)),
        math.max(390, math.min(500, screenHeight * 0.88)))
    window:SetPoint("CENTER")
    -- Leave the game's own confirmation dialogs above the settings window.
    window:SetFrameStrata("HIGH")
    window:SetClampedToScreen(true)
    window:SetMovable(true)
    window:EnableMouse(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", window.StopMovingOrSizing)
    local deco = QG:Decorate(window, { scale = 0.5, title = "Questing Gate settings", crestSize = 100 })
    local drop = deco.drop or 0

    local nav = QG:LitaInset(window)
    nav:SetWidth(math.min(192, math.floor(window:GetWidth() * 0.32)))
    nav:SetPoint("TOPLEFT", 24, -63 - drop)
    nav:SetPoint("BOTTOMLEFT", 24, 68)
    local panel = QG:LitaInset(window)
    panel:SetPoint("TOPLEFT", nav, "TOPRIGHT", 9, 0)
    panel:SetPoint("BOTTOMRIGHT", -24, 68)

    local navScroll, navContent = settingsScroll(nav, "QuestingGateSettingsCategoryScroll")
    navScroll:SetPoint("TOPLEFT", 19, -20)
    navScroll:SetPoint("BOTTOMRIGHT", -24, 18)
    local scroll, content = settingsScroll(panel, "QuestingGateSettingsScroll")
    scroll:SetPoint("TOPLEFT", 17, -19)
    scroll:SetPoint("BOTTOMRIGHT", -29, 18)

    -- The dark inset stays readable while the existing Loch Modan artwork
    -- fades into the right edge. Crop to fit instead of stretching the dam.
    local backdrop = CreateFrame("Frame", nil, panel)
    backdrop:SetPoint("TOPLEFT", 11, -11)
    backdrop:SetPoint("BOTTOMRIGHT", -11, 11)
    backdrop:SetFrameLevel(panel:GetFrameLevel() + 1)
    scroll:SetFrameLevel(backdrop:GetFrameLevel() + 1)
    local wash = QG.SafeCreateTexture(backdrop, nil, "BACKGROUND", nil, -2)
    wash:SetAllPoints()
    wash:SetColorTexture(0.032, 0.045, 0.085, 0.72)
    local art = QG.SafeCreateTexture(backdrop, nil, "BACKGROUND", nil, -1)
    art:SetPoint("TOPRIGHT")
    art:SetPoint("BOTTOMRIGHT")
    art:SetWidth(340)
    art:SetTexture(QG.MEDIA .. "approved_settings_panorama")
    local function fitBack()
        local w, h = backdrop:GetWidth(), backdrop:GetHeight()
        if w < 20 or h < 20 then return end
        local width = math.min(w * 0.58, h * 1.25)
        art:SetWidth(width)
        art:SetTexCoord(0, 1, 0, 1)
    end
    backdrop:HookScript("OnSizeChanged", fitBack)

    local pages, buttons, selected = {}, {}, nil
    local function fitPage()
        local width = scroll:GetWidth()
        if not selected or not width or width < 50 then return end
        content:SetWidth(width)
        pages[selected].fit(width)
    end
    local function selectPage(index)
        if index == selected then return end
        if selected then pages[selected]:Hide() end
        selected = index
        local body = pages[index]
        if not body then
            body = CreateFrame("Frame", nil, content)
            body:SetAllPoints(content)
            local page = PAGES[index] == GUIDE_PAGE and LUXURY_GUIDE or PAGES[index]
            body.fit = buildPageContent(body, 17, -6, function(height)
                if selected == index then setScrollHeight(scroll, content, height + 12) end
            end, page)
            pages[index] = body
        end
        for i, button in ipairs(buttons) do
            local file = QG.MEDIA .. (index == i and "btn_purple" or "btn_black")
            for _, part in ipairs(button.normal) do part:SetTexture(file) end
            for _, part in ipairs(button.pushed) do part:SetTexture(file) end
        end
        art:SetAlpha(PAGES[index] == GUIDE_PAGE and 0.78 or 0.41)
        body:Show()
        scroll:SetVerticalScroll(0)
        fitPage()
    end

    for index, page in ipairs(PAGES) do
        local button = QG:LitaButton(navContent, "", 144, 34, function() selectPage(index) end, "black")
        local icon = QG.SafeCreateTexture(button, nil, "ARTWORK")
        icon:SetSize(18, 18)
        icon:SetPoint("LEFT", 8, 0)
        icon:SetTexture(QG.MEDIA .. "qicon_" .. NAV_ICONS[page.name])
        local label = QG:Label(button, page == GUIDE_PAGE and "Guides" or page.name, "QGSetLabel", unpack(QG.COLORS.goldText or QG.COLORS.gold))
        label:SetPoint("LEFT", icon, "RIGHT", 7, 0)
        label:SetPoint("RIGHT", -8, 0)
        label:SetWordWrap(true)
        button.categoryLabel = label
        buttons[index] = button
    end
    local function fitNav()
        local width = navScroll:GetWidth()
        if not width or width < 50 then return end
        local rowHeight = math.floor(34 * QG:Get("textScale") + 0.5)
        navContent:SetWidth(width)
        local y = 0
        for _, button in ipairs(buttons) do
            button:ClearAllPoints()
            button:SetPoint("TOPLEFT", 0, -y)
            button:SetWidth(width)
            local h = math.max(rowHeight, button.categoryLabel:GetStringHeight() + 10)
            button:SetHeight(h)
            y = y + h + 4
        end
        setScrollHeight(navScroll, navContent, y)
    end
    scroll:HookScript("OnSizeChanged", fitPage)
    navScroll:HookScript("OnSizeChanged", fitNav)
    layouts[#layouts + 1] = fitNav

    local close = QG:Button(window, "Close", 80, function() window:Hide() end)
    close:SetPoint("BOTTOMRIGHT", -33, 20)
    local reset = QG:Button(window, "Reset to defaults", 136, function() QG:ResetSettings() end, true)
    reset:SetPoint("RIGHT", close, "LEFT", -8, 0)
    local footer = QG:Label(window, "Both settings screens change the same preferences.", "QGSetHelp", unpack(QG.COLORS.goldText or QG.COLORS.gold))
    footer:SetPoint("BOTTOM", 0, 44)
    local leftRule, rightRule = QG:GoldDivider(window, 5), QG:GoldDivider(window, 5)
    leftRule:SetPoint("LEFT", window, "BOTTOMLEFT", 42, 51)
    leftRule:SetPoint("RIGHT", footer, "LEFT", -10, 0)
    rightRule:SetPoint("RIGHT", window, "BOTTOMRIGHT", -42, 51)
    rightRule:SetPoint("LEFT", footer, "RIGHT", 10, 0)
    local x = (QG.LitaClose and QG:LitaClose(window, 24, function() window:Hide() end))
        or QG:Button(window, "X", 24, function() window:Hide() end)
    x:SetPoint("TOPRIGHT", -28, -28)
    if QG.LitaHelp then
        local help = QG:LitaHelp(window, 24)
        help:SetPoint("RIGHT", x, "LEFT", -4, 0)
        help.tip = function(tt)
            QG.SafeTooltipSetText(tt, "Settings", 1, 1, 1)
            QG.SafeAddLine(tt, "Choose a page on the left. Type /qg perf to see how the addon is running or /qg errors to see saved errors.", 1, 1, 1, true)
        end
    end
    window:SetScript("OnShow", function()
        refreshAll()
        fitBack()
        fitNav()
        if selected then fitPage() else selectPage(1) end
    end)
    window.scroll, window.child = scroll, content
    table.insert(UISpecialFrames, "QuestingGateWindow")
    window:Hide()
end

local function showWindow()
    if not window then buildWindow() end
    window:Show()
end

function QG:ToggleWindow()
    if window and window:IsShown() then window:Hide() else showWindow() end
end

function QG:OpenGameOptions()
    if self.category and Settings and Settings.OpenToCategory then
        Settings.OpenToCategory(self.category:GetID())
    else
        self:ToggleWindow()
    end
end

-- Keep the original Blizzard options sidebar and registration APIs.
local function makeCanvas(page, nameSuffix)
    local panel = CreateFrame("Frame", "QuestingGateOptions_" .. (nameSuffix or page.name):gsub("[^%w]", ""))
    panel:SetSize(680, 560)
    panel.name = page.name
    local bg = QG.SafeCreateTexture(panel, nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.052, 0.052, 0.055, 0.94)
    local title = QG:Label(panel, page.landing and QG.NAME or page.name,
        page.landing and "QGLogTitle" or "QGSetHeader", unpack(QG.COLORS.goldText or QG.COLORS.gold))
    title:SetPoint("TOPLEFT", 18, -14)
    local version = QG:Label(panel, "v" .. QG.VERSION, "QGSetHelp", 0.85, 0.81, 0.73)
    version:SetPoint("TOPRIGHT", -18, -16)
    local rule = QG.SafeCreateTexture(panel, nil, "ARTWORK")
    rule:SetColorTexture(0.68, 0.63, 0.52, 0.45)
    rule:SetHeight(1)
    rule:SetPoint("TOPLEFT", 20, -39)
    rule:SetPoint("TOPRIGHT", -20, -39)
    local scroll, child = settingsScroll(panel, panel:GetName() .. "Scroll")
    scroll:SetPoint("TOPLEFT", 7, -49)
    scroll:SetPoint("BOTTOMRIGHT", -26, page.luxury and not page.landing and 57 or 8)
    local action
    if page.luxury then
        local button = QG:LitaButton(page.landing and child or panel, "Open Questing Gate settings", 245, 32, showWindow, "crimson", nil, "QGSetButton")
        if page.landing then
            local actionRule = QG.SafeCreateTexture(child, nil, "ARTWORK")
            actionRule:SetColorTexture(0.68, 0.63, 0.52, 0.35)
            actionRule:SetHeight(1)
            action = {rule=actionRule, button=button}
        else
            button:SetPoint("BOTTOMLEFT", 20, 11)
        end
        panel.luxuryBtn = button
    end
    local nativeBar = scroll.ScrollBar or _G[scroll:GetName() .. "ScrollBar"]
    local relayout = buildPageContent(child, 12, -4, function(height)
        setScrollHeight(scroll, child, height + 12)
        if nativeBar and nativeBar.SetShown then
            nativeBar:SetShown(scroll:GetVerticalScrollRange() > 1)
        end
    end, page, action)
    local function fit()
        local width = scroll:GetWidth()
        if width and width > 50 then
            child:SetWidth(width)
            relayout(width)
        end
    end
    scroll:HookScript("OnSizeChanged", fit)
    panel:SetScript("OnShow", function() refreshAll(); fit() end)
    panel.fit, panel.scroll, panel.child = fit, scroll, child
    fit()
    return panel
end

local function trySettingsAPI()
    if not Settings then return false end
    local parent
    -- A real landing canvas keeps the addon overview visible when the player
    -- selects Questing Gate itself, while still supporting its child pages.
    if Settings.RegisterCanvasLayoutCategory then
        local landing = makeCanvas(LANDING, "Landing")
        local ok, cat = pcall(Settings.RegisterCanvasLayoutCategory, landing, QG.NAME)
        if ok and cat then parent = cat; QG.optionsPanel = landing end
    end
    if not parent and Settings.RegisterVerticalLayoutCategory then
        local ok, cat = pcall(Settings.RegisterVerticalLayoutCategory, QG.NAME)
        if ok and cat then parent = cat end
    end
    if not parent then return false end

    local subFn = Settings.RegisterCanvasLayoutSubcategory or Settings.RegisterVerticalLayoutSubcategory
    local registeredSubs = 0
    if subFn then
        for i, page in ipairs(PAGES) do
            local panel = makeCanvas(page, page.name)
            local ok = pcall(subFn, parent, panel, page.name)
            if ok then
                registeredSubs = registeredSubs + 1
                if page.name == "General" then QG.optionsPanel = panel end
            end
        end
    end
    -- If subcategory APIs are missing, register each page as its own
    -- top-level canvas category so the left list is still split.
    if registeredSubs == 0 and Settings.RegisterCanvasLayoutCategory then
        for _, page in ipairs(PAGES) do
            local panel = makeCanvas(page, page.name)
            local label = QG.NAME .. "  ·  " .. page.name
            local ok, cat = pcall(Settings.RegisterCanvasLayoutCategory, panel, label)
            if ok and Settings.RegisterAddOnCategory then
                pcall(Settings.RegisterAddOnCategory, cat)
            end
            if page.name == "General" then
                QG.optionsPanel = panel
                -- Keep a handle so OpenGameOptions can jump to General.
                if not QG.category then QG.category = cat end
            end
        end
    end
    if Settings.RegisterAddOnCategory then
        pcall(Settings.RegisterAddOnCategory, parent)
    end
    QG.category = QG.category or parent
    return true
end

local function tryClassicAPI()
    if not InterfaceOptions_AddCategory then return false end
    local parent = CreateFrame("Frame", "QuestingGateOptionsParent")
    parent.name = QG.NAME
    parent:SetSize(680, 400)
    local intro = makeCanvas(LANDING, "ClassicRoot")
    intro:SetParent(parent)
    intro:SetAllPoints()
    local ok = pcall(InterfaceOptions_AddCategory, parent)
    if not ok then return false end
    QG.optionsPanel = intro
    for _, page in ipairs(PAGES) do
        local panel = makeCanvas(page, "Classic_" .. page.name)
        panel.name = page.name
        panel.parent = QG.NAME
        pcall(InterfaceOptions_AddCategory, panel)
    end
    return true
end

QG:On("READY", function()
    if QG._optionsRegistered then return end
    local ok = trySettingsAPI()
    if not ok then ok = tryClassicAPI() end
    QG._optionsRegistered = ok and true or false
end)
