QUESTING GATE 2.0.8.6 (for World of Warcraft: Forever)

Source-of-truth feature reference: BIBLE.md (check before proposing or rebuilding features).
=====================================================

Questing and guide tools for WoW Forever. See CHANGELOG-2.0.8.6.txt for this release and its verification limits.

Everyday features:

- Auto-accept: picks up quests as soon as you talk to the quest giver.
  Options: skip daily and repeatable quests, skip low-level quests.
- Auto-turn-in: hands in finished quests. If you get to choose a reward,
  we suggest the best item for your class and talent tree, highlight it
  on the reward panel, and (with "Pick the best quest reward" on, which
  is the default) select it for you. You can still choose another, or
  turn that setting off to always pick yourself.
- Safety: never pays gold or hands over items that aren't quest items for you.
  Hold Shift while talking to an NPC to do everything yourself.
- Dialog skip: goes straight to the quest, and clicks through simple chats.
  Ordinary dialog skip does not select vendors, trainers, flight masters, bankers or innkeepers.
  Optional guide travel help separately selects the named flight or inn binding when enabled.
- Cutscenes: each movie or cutscene plays once, then skips after that (experimental).
- Luxury tracker: your quests grouped by zone, with the game's own quest icons,
  difficulty colours, (Dungeon)/(Elite)/(Group) tags and turn-in hints, in a
  black marble and gold frame. It replaces the game's own tracker (you can
  switch that off). Drag it to move it, or lock it. Click a quest to open it,
  Shift-click to stop tracking it, right-click for settings. The +/- button
  folds it up. /qg log        Open or close the luxury quest log.
  /qg log off    Turn the luxury quest log off (/qg log on to turn it back on).
  /qg resetpos puts it back in its default spot.
- Quest item buttons: quests that give you a usable item get a gold-framed
  button on its row inside the tracker. Click it to use the item, no bag hunting. It shows
  the cooldown, the count, turns red when out of range, and you can bind a key
  ("Use first quest item") in Options > Key Bindings > AddOns.
- Settings: every feature has its own switch, plus "Tracker size" and
  "Text size" sliders that change things instantly.

INSTALL ON WINDOWS
1. Close the game.
2. Unzip QuestingGate-2.0.8.6-forever.zip. You get a folder called "QuestingGate".
3. Open the Battle.net app, pick WoW Forever, click the cog next to Play,
   choose "Show in Explorer". Open the "_forever_" folder, then Interface, then AddOns.
   (If Interface or AddOns doesn't exist yet, create it.)
4. Drag the "QuestingGate" folder into AddOns.
   You should end up with ...\_forever_\Interface\AddOns\QuestingGate\QuestingGate.toc
5. Start the game. On the character screen, click AddOns and make sure
   Questing Gate is ticked.

INSTALL ON MAC
1. Quit the game.
2. Double-click the zip to unzip it. You get a folder called "QuestingGate".
3. In the Battle.net app, pick WoW Forever, click the cog next to Play,
   choose "Show in Finder". Open "_forever_", then Interface, then AddOns
   (create them if they don't exist).
4. Drag the "QuestingGate" folder into AddOns.
5. Start the game, click AddOns on the character screen, tick Questing Gate.

OPENING SETTINGS
- Type /qg (or /questinggate) in chat to open the luxury settings window.
- Or press Escape > Options > AddOns > Questing Gate.

HANDY COMMANDS
/qg              open settings
/qg on, /qg off  turn all automation on or off
/qg status       see what's switched on
/qg tracker      show or hide the tracker
/qg resetpos     move the tracker back to its default spot
/qg data          which map database is in use, and whether recording is on
/qg browse        search any quest, NPC or item, or browse this zone
/qg search        same window, opened on the Search tab
/qg source        cycle the map data source (auto / our data / QuestieDB)
/qg profile save|load|list|delete  settings profiles
/qg trainall      train every available skill (when that switch is on)
/qg mail          collect mail waiting at the mailbox (when that switch is on)
/qg copychat      copy recent chat (when that switch is on)
/qg wowhead <id>  print a Wowhead link for a quest
/qg nosell <id>   do not auto-sell this item; /qg sellagain <id> to undo
/qg reset        put every setting back to default
/qg resetcutscenes  let all cutscenes play once more
/qg book         illustrated Human / Orc 1-60 guide (next|back|list|stop)
/qg errors        print any Lua or start-up errors this addon saved
/qg diag          write QuestingGateDB.diag now (read it after /reload)
/qg perf          how much work Questing Gate is doing, in plain words
/qg perf details  the raw session counters (pin refreshes, RareScanner status)
/qg shards        warlocks: your soul shards and your limit
/qg junk <item>   mark or unmark an item as junk (/qg junk clear drops your marks)
/qg stock         your stock watch list; /qg stock watch|unwatch <item>
/qg lowhp         low-health warning: on, off, or a level such as /qg lowhp 30
/qg guide on      turn the leveling route on (it is optional); /qg guide off turns it off
/qg guide list    the starting routes; /qg guide <name> picks one (e.g. /qg guide elwynn)
/qg guide next    skip the current step; /qg guide back goes one step back
/qg report        open or close the leveling report (or right-click the tracker's Guide line)
/qg report share  say a one-line summary of your leveling report in party chat
/qg guides        your guides: choose ours, yours, a friend's or none; make, edit, share, import
/qg party         your party members' guide steps (when they run Questing Gate)
/qg ask           put a ready-made "looking for help" message in your chat box (you send it)

License: Copyright (c) 2026 Lost in the Astral LLC. All rights reserved. See LICENSE.txt. Players may download and use the addon for personal play; copying, modifying, redistributing or re-uploading the code or art without written permission is not allowed.
Art: custom LITA frames and original painted map icons (slay, loot, interact, explore, talk, gold/silver/blue "!" and gold "?"). Not Questie art. Native GossipFrame / QuestPOI art is a fallback only.

WHAT'S NEW IN 2.0.8.2  (illustrated guide book)
- New guide book: /qg book (or /qgbook). Built-in Human and Orc 1-60
  guides walk you step by step in one tidy window: a painted picture of
  each new zone at the top, the step with its objectives in the middle,
  and Back / Skip / Arrow / Guides buttons at the bottom.
- Objectives tick themselves as your quest progresses.
- Class tips: lines meant for one class only show for that class.
- Steps with more than one place put a pin on each, and the arrow points
  to the nearest one, moving on as you reach them.
- New guide text QGG2 (still reads every QGG1 guide). /qg book stop
  turns the arrow back over to you; /qg book next | back | list.
- Fixed: the backup zone table put map marks in the wrong zone for
  Swamp of Sorrows and Wetlands (swapped) and Un'Goro Crater (shown on
  Azshara), and had no entry for Azshara. Only used when the quest
  database is missing a zone.
- Art: new painted zone pictures and faction seals (our own art).
  Nothing else about how the addon looks or plays has changed from 2.0.8.1.

WHAT'S NEW IN 2.0.8  (Week 23, Friday Apr 23, 2027)
---------------------------------------------------

Our own quest data, grown as you play (/qg data)
- Questing Gate already remembers quest givers, turn-ins and objective
  places as you play. It now also remembers:
  - quests offered or taken by an object (a wanted poster, a chest, a
    book), not only by people;
  - quests started from an item;
  - each quest's title, objective text and objectives (what to do and
    how many), as the game shows them to you;
  - which races, classes and faction were offered it, and the lowest
    level it was offered at;
  - quest chains: the quest someone offers right after you hand one in.
- The "Your quest data" window (/qg data) shows how far it has come:
  quests recorded and complete, and, zone by zone, how many of the
  quests there your own data covers. The bar fills as you play.
  "Recording: on / off" is the same setting as "Remember places you
  visit" (Settings, Map Marks).
- Nothing is copied from Questie's database. It is only counted, to show
  the coverage. Everything stays on your computer.

Put on upgrades (off until you turn it on)
- Settings, Questing: "Put on upgrades". When a new item lands in your
  bags and it is better for your class and talent tree (the same measure
  as "Pick the best quest reward"), Questing Gate puts it on and tells
  you in chat. Type /qg undo to swap back.
- Never in combat (it waits until the fight is over), never while dead,
  never an item you have worn before (so taking something off sticks),
  only your armour type, and a weapon only in place of the same kind you
  already hold.
- Bind-on-equip items are left alone unless you also turn on "Also
  bind-on-equip upgrades", and even then the game asks you before the
  item binds. Questing Gate never answers that for you.

A Questing Gate diary
- Not in this version. First comes a side-by-side comparison with Social
  Diary for approval. Until then Questing Gate stays friends with Social
  Diary and never touches its windows or saved data.

WHAT'S NEW IN 2.0.7  (Week 21, Friday Apr 9, 2027)
---------------------------------------------------

Build and share your own guides (/qg guides)
- The "Your guides" window: follow our route, your own, one a friend
  shared, or none. Pick one and press Use.
- Make a guide by pressing Record and playing: quests you accept, finish
  and hand in, and where you set your hearthstone, become steps (a new
  zone adds a travel step). Or press Copy to start from ours, carried on
  to 60.
- Edit it: move steps up or down, remove them, add your own notes
  (a gold scroll step), rename it.
- Share: copies your guide as text (it starts with QGG1:) to send any way
  you like. Import: paste someone's text. A shared guide holds only step
  kinds, quest / NPC / map ids, places and short notes; importing never
  runs anything, every part is checked (a guide that does not check out
  is refused with the reason), and notes lose any colour or link codes.
  Quest and NPC names come from your own quest data.
- Quests another race or class can't take are skipped on your guides too.

Party guide sharing and announcements
- Party members who also run Questing Gate see your current guide step,
  and you see theirs under your Guide line in the tracker ("Kaelith: Do:
  ..."), or with /qg party. Sent over the hidden addon channel, in a
  party only, and only when your step changes. Settings: "Share my guide
  step with my party" and "Show my party's guide steps".
- "Say my level-ups in party chat" (off until you turn it on):
  "Reached level N!" in party chat.
- The leveling report has a Share button: one line in party chat with
  your level, time played, XP an hour and average time a level.

Looking for help message
- On a dungeon stop or an elite or group quest, the route window shows
  an "Ask for help" button (or type /qg ask). It puts a ready-made
  message in your chat box ("Looking for help with ... Whisper me if
  you'd like to team up."). Questing Gate never sends it: pick a channel
  and press Enter, or Escape to drop it. Not a group finder.

Fixes
- Black buttons: a small gold streak in the button art sat just above
  and left of the label. It is gone, so labels read clean.

WHAT'S NEW IN 2.0.6  (Week 20, Friday Apr 2, 2027)
---------------------------------------------------

Full 1 to 60 routes
- "Carry on to level 60" (on): after your starting area the leveling
  route goes on zone by zone to level 60, for both sides. Each zone opens
  with "Travel to <zone>: <town>" and its level range, then quests in
  order, with home, hearth and training steps along the way. Your
  progress on the first zones carries over.
- Race and class: quests for another race or class are skipped quietly,
  and a quest your character can no longer get (a chain you skipped, a
  quest for another race) is passed over on its own. If a quest needs a
  higher level, the step waits and says "Needs level N".
- Dungeons: optional dungeon stops at the right levels, at the entrance
  ("Optional dungeon: The Deadmines. Needs a group. Skip it to keep
  questing."). They clear themselves once you outlevel the dungeon, or
  turn "Dungeon stops on the route" off.
- Quests new in Forever are marked "new in Forever" (when "Mark quests
  new to Forever" is on).
- Advice along the way: the flight path in each town, boats and
  zeppelins between continents, talent points to spend, auction house
  upgrades, and riding at level 40.
- Written by us from the quest facts in your quest data: the zone order,
  level targets and stops are ours. Never copied from any guide, paid or
  free. Level and time estimates are rough.

Hardcore-safe routes (off until you turn it on)
- "Hardcore-safe route": leaves out elite and group quests, points the
  arrow at a quieter part of each camp (enemies standing alone, not in
  packs), and adds a gold "Careful:" line before danger: enemies above
  your level ("Wait for level N"), enemies in groups, very few spawns,
  escorts, dungeons and grinding.
- It cannot make anything safe. It only steers around what our quest
  facts can see.

Leveling report (/qg report, or right-click the Guide line)
- Time played, XP an hour and time to level, your average time per
  level, and a bar for each recent level.
- Compared with your last run: your most recent other character on this
  account with times for the same levels (a thin ice bar beside yours).
- Kept in your own saved variables; nothing is sent anywhere. We keep
  our own clock while you play. Press "Sync time" (or type /played) for
  the game's full total; the report never asks the game on its own.
- Game-UI window: gold rails, corners and header plaque, black interior,
  recessed wells and a LITA button. It never moves or resizes in combat;
  the bars wait for the end of combat.

WHAT'S NEW IN 2.0.5  (Week 18, Friday Mar 19, 2027)
---------------------------------------------------

Gentle leveling route, first zones (optional, off until you turn it on)
- A do-this-next path for each starting area, levels 1 to about 10:
  Northshire and Elwynn Forest, Coldridge Valley and Dun Morogh,
  Shadowglen and Teldrassil, Valley of Trials and Durotar, Camp Narache
  and Mulgore, Deathknell and Tirisfal Glades. Your race's route is
  picked for you; /qg guide list shows them all.
- Written by us from the quest facts in your quest data (who gives what,
  and where). Never copied from any guide, paid or free.
- One step at a time in a small "Leveling route" window: accept a quest,
  do it, hand it in, set your hearthstone, hearth, take a flight or
  travel on. Steps tick themselves off as you play. Back and Skip are
  always there. A gold "Guide:" line sits in the tracker (click it to
  open the window), and the arrow points to the step unless you set a
  waypoint yourself.
- Quests for another race or class are skipped quietly.

Advice along the route
- Class training, professions, gear and bag tips at the right steps,
  and your first talent point at level 10 (with the talent advisor's
  suggestion).
- On a hearth step, a Hearth button for your hearthstone. You click it;
  the guide never uses it for you, and it says when it is cooling down.

Guide-only automation and opt-in travel help (all off by default)
- "Auto-accept only the route's quests": while the route is on,
  auto-accept takes only the quests in the route.
- "Take the route's flight for me": on a flight step, opening the flight
  map flies you to the step's place.
- "Set my hearthstone at the route's inn": on a home step, talking to
  that innkeeper sets your hearthstone there.
- None of these act in combat. The window and the Hearth button never
  move or resize in combat; the Hearth button only appears or hides out
  of combat.

Window art
- Every step glyph is frameless, like the quest marks: a gold house for
  hearth and home steps, wings for flights, a signpost for travel and a
  chevron for level-ups. The "do" swords are polished silver.
- The window is sized to its text (three tip lines at most), with the
  Back, Skip and purple Hearth LITA buttons in one row at the bottom.

WHAT'S NEW IN 2.0.4  (Week 17, Friday Mar 12, 2027)

Smarter junk handling (Settings > Bags, stock and health)
- Mark anything as junk yourself: Alt+Ctrl-click it in your bags (or
  /qg junk <item>). Marked items are sold with the grey junk when you
  open a vendor. Alt+Ctrl-click a grey item to keep it instead; it is no
  longer sold. Quest items can never be marked. /qg junk clear drops
  every mark.
- Junk in the game's bag windows shows a small gold coin in the corner of
  its slot. The bag windows themselves are not changed.
- Item tooltips say "Junk (you marked it)" or "Kept: not sold as junk".
- Optional, off by default: "Offer to delete junk when bags are full".
  When your bags fill up, a small Questing Gate panel names your cheapest
  junk and what it sells for, with Delete and Not now buttons. Nothing is
  deleted until you click Delete. It never appears in combat (it waits
  until the fight is over), never offers quest items, and "Not now" keeps
  it quiet for ten minutes.

Limited-stock vendor watch
- When you open a vendor, Questing Gate notes the items it only has a few
  of and how many are left. Items on your watch list (/qg stock watch
  <item>) and, if you like, limited recipes, patterns and bags get a chat
  note: "limited stock here: <item> (1 left)".
- Vendors with limited stock you watch get silver marks on the quest-log
  map (L), our World Map (M), the game map and the minimap. Their
  tooltip says how many were left and when you saw it. For items on your
  list that you have not checked yet, every vendor the quest database
  knows for them is marked as "stock not seen yet".
- The item's tooltip says where it was last in stock. /qg stock lists
  your watch list. Questing Gate never buys anything for you.

Low-health warning
- When your health drops to 25% (change it with /qg lowhp 30, for
  example), a deep ruby glow pulses at the edges of the screen and one
  alert sound plays. It stops when you heal back up and re-arms once you
  are 10 points above the level. Flash and sound each have their own
  switch; /qg lowhp off turns it off. It never covers or changes your
  unit frames and never takes clicks.

WHAT'S NEW IN 2.0.3  (Week 15, Friday Feb 26, 2027)

Target helper and target card (Settings > Targets and sellers)
- A small card in the Questing Gate window style (gold rails with corner
  pieces, a title plaque, the same 3D buttons) for the quest you are on:
  the model of the mob or NPC it needs, set in a beveled frame, the objective and your progress, how far away the
  nearest one is (yards and direction), other needed targets nearby, and
  for loot: the item, how often it drops and from whom (and whether a
  vendor sells it). It shows when something your quest needs is in your
  zone. Drag it to move it; "x" hides it until you switch quests;
  /qg target brings it back.
- The card's "Target" button targets the closest needed mob or NPC in
  sight when you click it. You can also bind a key: Key Bindings >
  Questing Gate > "Target quest mob". Questing Gate never targets
  anything by itself. The game does not let addons change the button in
  combat, so in a fight it keeps the names it had, and the card waits
  until the fight is over before it appears, hides or moves.

Who sells this item
- Alt-click an item (bags, a chat link, loot, a quest reward), or type
  /qg sells <item name or link>, and every vendor the quest database
  knows for it is marked in gold on the quest-log map (L), our World Map
  (M), the game map and the minimap. The quest-log map opens on the
  nearest seller's zone. Click a mark for an arrow.
- A gold "Sold by:" line under your quests names the nearest seller.
  Click it for an arrow; right-click to clear the marks (or /qg sells clear).
- Item tooltips say "Sold by <vendor>, <zone>". Items in the search
  window that a vendor sells show their sellers when clicked.
- Nothing is bought and no merchant window is opened for you.

Raid marks on quest targets
- When you mouse over or target a mob your quests still need, it gets a
  raid mark (a star; /qg marks circle, skull ... to change it) so your
  group can see it. Only when your group allows it: solo; in a party you
  lead (or any party, if you switch on "Mark in parties I do not lead");
  in a raid when you are leader or assistant. Never in battlegrounds or
  arenas, never on rares (RareScanner still handles rares), players, dead
  or already-marked units, and never in combat. /qg marks shows whether
  marking is allowed right now. /qg marks off turns it off.

WHAT'S NEW IN 2.0.2  (Week 13, Friday Feb 12, 2027)

- Profession reminder: when you can train the next rank of a profession
  (Journeyman, Expert, Artisan), one chat note names the nearest trainer
  who teaches that rank. If your skill is ready but your level is not, it
  tells you the level (10, 20 or 35). First Aid, Fishing and Cooking ranks
  that come from a book or a quest say which book or quest, and where.
  Profession quests from the quest database that you can take now are
  named once, with where to start them.
- A gold "Profession:" line under your quests while a rank is ready to
  train. Click it for an arrow to the trainer; right-click to hide it
  until the next rank. Hover it to see every profession at once.
  /qg prof lists your professions, the next rank and any quests.
- Talent advisor: the unspent-talent reminder now adds a suggestion of
  where a point might go, from a well-trodden leveling path for your
  class. It follows the tree you already put the most points in.
  /qg talents lists a suggestion for every unspent point. It is a guide
  only: Questing Gate never spends a talent point or opens the talent
  window for you.
- New switches (all on): "Profession reminder", "Profession line in the
  tracker" and "Talent advisor", under Travel and reminders.

WHAT'S NEW IN 2.0.1  (Week 11, Friday Jan 29, 2027)

Town and bag reminders (Settings > Travel and reminders)
- When your bags are nearly full (4 free slots or fewer, you can change
  it), one note in chat says so, with how much grey junk you could sell
  and the nearest vendor.
- When any piece of gear drops to 25% durability or lower (you can
  change it), one note names it and the nearest place to repair.
- When you reach a town or an inn, one short list of what is worth
  doing there: sell junk, repair, train new skills.
- A gold "Town:" line under your quests while bags or repairs need you.
  Click it for an arrow to the nearest repair or vendor; right-click to
  hide it until things change. /qg town shows the list any time.
- Nothing is ever sold, repaired or moved for you by these reminders.

Quest rewards: most gold when nothing is an upgrade
- Rewards are now checked against the gear you wear. When none of them
  is an upgrade, the reward that sells to a vendor for the most gold is
  starred, marked "Sells for most", and shown in the quest details as
  "Most gold". A real upgrade is always suggested first. Switch:
  "Most gold when no upgrade" (Settings > Questing).

Quests new to Forever
- Quests that were not in the original game are tagged "New in Forever"
  in the quest log, the tracker and the map's "!" tooltips (for example
  Bewitchments and Glamours and My First Alchemy Set in Moonbrook).
  Works with or without the quest database. Switch: "Mark quests new
  to Forever".

Maps (includes the 2.0.0.1 map fix)
- "Only quests around my level" stays on by default and only decides
  which new quests ("!") are shown. Quests already in your log always
  show their "?" and their objective marks, whatever your level.
- Fixed: the Quest Log map (L) and the World Map (M) could show no "!"
  at all. When the game listed even one quest for the zone, we only
  kept the database quests the game also listed, which on Forever is
  almost none (Moonbrook's 4 quests were all dropped). Every quest giver
  in the database that you can take now shows, on both maps.
- Fixed: zooming the World Map, or moving between L and M, could leave
  marks at their old spots (or off the map) until something else
  changed. Marks and RareScanner icons now redraw on every zoom, resize
  and window change.
- Fixed: sub-zones (Moonbrook, Sentinel Hill and 89 others) are now
  placed through their parent zone using the database's own zone
  tables, and areas the database hides stay hidden.
- Fixed: "!" marks that sit close together are only nudged apart a
  hair from their own spot (before, a cluster could be pushed several
  percent away from its quest giver). The map edges are no longer
  cropped, so marks near the edge show.
- The World Map now opens nearly full screen (like the game's own M),
  with the map filling the window at the game's map shape, a slimmer
  top and footer (gold frame, gems and crest kept), and the area under
  your mouse named in the centre at the top of the map. Your saved 80%
  size is moved to 100% once; Size still lets you pick 60-100%.
- The "Match the game's quest list" map setting (on by default) is
  gone: it was what hid the database quests. The database decides
  every "!" again.

Fixed
- "Show low-level available quests" now really shows quests far below
  your level on the maps when the level filter is on.

WHAT'S NEW IN 2.0.0  (Week 10, Friday Jan 22, 2027: first full release)

Questing Gate 2.0.0 is the first full (non-test) release. It replaces
the game's questing screens with our own: the M world map, the L quest
log, the quest tracker, the minimap marks and the settings window.

New in this release
- Performance (Settings > Performance): pick Light, Balanced or Full.
  Balanced is the default and works exactly like the last update.
  Light does the least work; Full shows the most detail. Four switches
  if you want your own mix (the preset then reads "Custom"): minimap
  marks follow you while moving, map mark density (Fewer / Normal /
  More), build the quest database in the background, and share quest
  progress with your party.
- /qg perf tells you, in plain words, what Questing Gate is doing right
  now and which preset you are on. /qg perf details shows the raw counts.
- Soul shard limit (warlocks only; hidden for every other class): a
  gentle note when you carry more soul shards than your limit (20 by
  default, 5 to 40). Optional "Delete extra soul shards" button: it only
  acts when you press it and confirm, never on its own, never in a fight,
  and always keeps your limit. /qg shards shows your count.
- Our own World Map on M (also shipped as a quick update to the
  earlier builds): the full-size map window in our frame, with the
  breadcrumb bar, hovered area name, coordinates, zoom and drag, Size and
  Opacity, and every mark we draw: "!" and "?", the active quest's areas,
  party members, dungeon entrances and RareScanner icons.
- Polish: panel titles (Map marks, the zone picker and the rest) sit
  clear of the gold corner knots. Service switches for things this realm
  doesn't have (for example Barber or Transmogrifier) are hidden unless
  the game really has them. No test-build wording left in the game.

The road to 2.0.0, week by week
- Week 1 (Nov 20): Experience on every quest, plus fixes from in-game
  screenshots (clearer settings text, fitted buttons).
- Week 2 (Nov 27), Week 3 (Dec 4), Week 5 (Dec 18) and Week 9 (Jan 15):
  Guild Gate weeks, no Questing Gate update. Fixes in between: a
  brighter map with "!" and "?" never dimmed, the Quest Log beside the
  tracker, the tracker clear of the right action bars, and our World Map
  on M.
- Week 4 (Dec 11): Where to quest next.
- Week 6 (Dec 25): Turn-in route.
- Week 7 (Jan 1): Quest chains.
- Week 8 (Jan 8): Dungeon packing list, escort-quest warning, and the
  Map marks panel with a switch and legend for each kind of mark.
- Week 10 (Jan 22): Performance controls and the soul shard limit.

WHAT'S NEW IN 2.0.0-beta.37.1  (our own World Map on M)
- M now opens Questing Gate's own World Map window, the same way L opens
  our Quest Log. The minimap's map button, and anything else that would
  open the game's world map, open ours too. The game's world map never
  stays open (it is closed the moment it appears, never reskinned).
- A big map-only window in our frame: gold rails, corner gems and crest,
  a recessed bevelled map well, black #000000 behind the map.
- It draws the zone map itself from the game's map data (art tiles and
  the parts you've explored). Top row: World > Eastern Kingdoms >
  Redridge Mountains. Click any name to go there; click the last one to
  pick another zone. The area under your mouse is named on the right.
- Scroll to zoom in (up to 4x), drag to move around a zoomed map,
  click a zone to go in, right-click to go out. Zoom Out and My Zone
  buttons as in the Quest Log.
- Player and cursor coordinates under the map. Size and Opacity buttons
  under the map (also in Settings > Quest Log & Map as sliders).
- Every mark the Quest Log map shows is on it with the same rules: "!"
  and "?" always, objective areas and icons for the active quest only,
  RareScanner icons (on by default), and the Map marks panel and legend.
- Party members and dungeon entrances show on it too, exactly as on the
  Quest Log map (each with its own switch in the Map marks panel).
  Hover a dungeon entrance for its packing list; click it to open it.
- The Quest Log and the World Map take turns with the one map: opening
  one closes the other, and the Quest Log's map works exactly as before.
- Optional key bind: Key Bindings > AddOns > Toggle Questing Gate world map.
- Shift+M no longer opens the game's own map.

WHAT'S NEW IN 2.0.0-beta.37  (Week 8 update, Friday Jan 8, 2027)

Dungeon packing list
- The Quest Log has a "Dungeon packing list" section for the dungeons
  near your level (your side only, up to three). Click a dungeon to open
  its list; it shows "3 of 5 ready" while closed.
- The list has the dungeon's quests to pick up before you go in, with
  who gives them and where ("Pick up from Wiley the Black, Westfall").
  If a quest needs an earlier quest first, it says where the chain
  starts ("Start with Report to Gryan from Gryan Stoutmantle, Westfall").
- Quest items you need to bring ("Bring: ...") and keys the dungeon uses
  ("Key: The Scarlet Key", "Key: Key to the City" and so on).
- Ticks fill in by themselves: a quest in your log, an item or key in
  your bags.
- Click a pickup to see it on the map with an arrow. "Show pickups on
  the map" marks all of them; "Show the entrance on the map" points you
  at the door.
- The entrance gets a small gold doorway mark on the Quest Log map and
  the world map. Point at it to see the packing list; click it to open
  the list in the Quest Log.
- Options "Dungeon packing list" (Quest Log & Map page) and "Dungeon
  entrance marks" (Map Marks page).

Escort quest warning
- Escort and protect quests get a gold note: "Escort quest: stay close,
  it fails if the NPC dies; bring a group if needed". It shows once in
  chat when you accept the quest, in the quest details, and as a short
  gold line under the quest in the tracker.
- Only shown when the quest database or the game's own objective text
  says it is an escort. Other quests show nothing. Option "Escort quest
  warning".

Map marks panel and legend
- The Map marks button now opens a panel with one switch for each kind
  of mark: Quest givers, Turn-ins, Objectives, RareScanner, Route
  numbers, Party, Dungeon entrances, Low-level quests. The service NPC
  switches are below them, as before.
- A legend on the right shows every mark as it looks on the map, with
  what it means ("Quest to pick up", "Turn in here", "Objective:
  defeat", "Route stop, in order", "Party member", "Dungeon entrance",
  ...). RareScanner's own icon is shown when RareScanner is installed.
- New "Party" marks: small blue marks where your party members are, on
  the Quest Log map. Updated once a second, only while the map is open.
- RareScanner icons stay on by default.

WHAT'S NEW IN 2.0.0-beta.36  (Week 7 update, Friday Jan 1, 2027)

Includes the beta.33.1 fixes (bright map, "!" and "?" never dimmed,
Quest Log beside the tracker, tracker clear of the right action bars).

Quest chains
- A quest's details show the chain it belongs to, as steps:
  "Quest chain: step 3 of 6", then "Done: ...", "Now: ...", "Next: ...",
  "Later: ...". Only quest names are shown, never their text, so
  nothing is spoiled. Long chains show the steps around where you are.
- Point at a quest in the Quest Log or the tracker to see the same
  steps in the tooltip ("Quest chain on hover").
- When it is known, a hint says "Chain ends with a weapon reward" (or
  armor). It comes from the quest database, or from rewards you have
  already seen offered. Option "Chain reward hint".
- Quests that are not part of a chain show nothing extra. Options
  "Quest chain steps" and "Quest chain on hover" (Quest Log & Map page).

Leftover quest items
- Quest items still in your bags after their quest is handed in, or
  after you dropped the quest, get a small bin mark in the slot's
  corner and the tooltip line "Leftover quest item — safe to delete".
- Only items of the "Quest" type are marked, and only when no quest
  you can still do needs them. Repeatable quests and items that start
  a quest you have not done are left alone.
- Nothing is ever deleted or moved for you. Bags are not restyled; the
  mark is added on top. Works with the default bags and with
  Baganator; with other bag add-ons you still get the tooltip line.
- Option "Leftover quest items" (Quest Log & Map page).

Class quest reminder
- When you reach the level where a quest for your class opens up, you
  get one chat line and a gold tracker line, e.g. "Class quest: Tome
  of Divinity (Brother Wilhelm, Elwynn Forest)". Left-click it for an
  arrow, right-click to dismiss. Picking the quest up clears it.
- Each class quest is announced once, ever. Option "Class quest
  reminder" (Tracker page).

WHAT'S NEW IN 2.0.0-beta.35.1  (beta.35 + the beta.33.1 hotfix)

- Quest Log map: full brightness again, edge to edge. The old "fade
  the map while moving" laid the map over a dark backing, which looked
  brown and muddy with a dark band along the top and left. It is now
  off by default (turned off once for everyone). If you turn it back
  on, the whole Quest Log becomes see-through while you move instead.
- "!" and "?" marks on the maps are never dimmed any more when a quest
  is open in the details pane; only other quests' objective marks step
  back a little. Sizes are the same as beta.32.
- The Quest Log no longer covers the tracker. When it would, the
  window slides to the side for that opening (your saved spot is kept).
  On a screen too narrow for both, the tracker draws on top instead.
- The tracker's default spot now sits left of the right-side action
  bars, and follows when you turn those bars on or off (until you drag
  the tracker somewhere yourself).

WHAT'S NEW IN 2.0.0-beta.35  (Week 6 update, Friday Dec 25, 2026)

Turn-in route
- The Quest Log list has a "Turn-in route" section: a short visiting
  order for your quest spots and turn-ins on this continent, e.g.
  "1. Turn in Redridge Goulash (+1 more quest)" then "Chef Breanna -
  about 2 min". Quests ready to hand in go to their turn-in NPC; quests
  still in progress go to the nearest place for what you still need.
  Several quests at the same NPC share one stop.
- The order is worked out nearest-first and then tidied so the path
  does not cross itself. It is only recalculated after your quests
  change or you have moved a fair way, never while nothing is shown.
- "Show the route on the map" puts numbered stops (1, 2, 3...) on the
  Quest Log map and the world map. They only show while you have the
  route view on, so the normal "active quest only" pins are unchanged.
  Click a stop to open its map and point the arrow at it.
- Tracker line "Next stop: Turn in Redridge Goulash (about 2 min)".
  Option "Next stop in the tracker" (Tracker page).
- Optional arrow to the next stop ("Arrow to the next stop", off by
  default). A waypoint you set yourself always wins.
- Turn it all off with "Turn-in route" (Quest Log & Map page).

Smarter travel
- Arrival times use your current speed, so they shorten when you
  mount up.
- When a flight is clearly faster, the stop says so first, e.g. "Fly
  Lakeshire to Sentinel Hill". Flight points are learned each time you
  open a flight map. Until then, known flight masters for your faction
  are suggested with "(if you have it)". Option "Use flight paths".

Trainer reminder
- When you reach a level with new class skills, you get one short chat
  line and a gold tracker line naming the nearest trainer for your
  class, e.g. "New skills at your trainer: Wu Shen, Redridge
  Mountains". Left-click it for an arrow, right-click to dismiss.
  Visiting any trainer clears it. Never repeated for the same level.
  Option "Trainer reminder" (Tracker page).

WHAT'S NEW IN 2.0.0-beta.34  (Week 4 update, Friday Dec 11, 2026)

Where to quest next
- The top of the Quest Log list suggests up to three zones with the
  most quests you can pick up right now, for your level and faction,
  leaving out quests you have already done, grey ones and ones still
  too hard. Each shows the level range, how many quests and a rough
  XP total, e.g. "Redridge Mountains (15-25)  9 quests, about 12,400
  XP". The zone you are in is marked "(you are here)".
- Point at a zone to see the names of those quests (nothing more, no
  spoilers). Click it to open that zone on the Quest Log map.
- Optional tracker line "Next zone: Duskwood (6 quests)" (Tracker page,
  "Next zone in the tracker", off by default).
- Turn the suggestions off with "Where to quest next" (Quest Log & Map
  page). The section folds with its +/- like a zone header.

Time to next level
- After a few minutes of play, the Quest Log and the tracker's title
  bar (hover it) say "About 1h 20m to level 19". It uses your last hour
  of play this session; time spent away is not counted against you.
- "Turn in 3 of your quests to reach level 19", or how much of the way
  your current quests get you, using the XP of the quests in your log.
- Nothing is shown until there is enough to go on, and nothing at max
  level. Option: "Time to next level".

Experience on every quest (polish)
- New "Experience" sort in the Quest Log filter: most XP first.
- A protected XP value from the game can no longer cause an error in
  the quest details.

WHAT'S NEW IN 2.0.0-beta.33  (polish from in-game screenshots)

Settings
- Every option now has a short, plain description (one line). No more
  developer notes or technical names in the text.
- Buttons (Open Settings, Data source, Sort tracker, Reset position,
  Reset to defaults) are full height with the label centred and fitted.
- Data source reads "Automatic", "Only places I've visited" or
  "Quest database first"; the line under it says what is in use now.
- The Season of Discovery runes option only shows on Season of
  Discovery realms.
- The Minimap page also has "Quest icons on the minimap".
- "Size sliders" is now "Icon sizes"; Profiles explains what Reset does.

Tracker
- A little wider by default (360; a width you picked yourself is kept).
- Zone names start clear of the corner knots ("Redridge Mountains", not
  "ridge Mountains").
- More room between quests, a little air between objective lines, and
  objectives indented under their quest.
- Counts read "0/15" and "0/1" with no stray gap; the dash and the green
  tick share one column so finished lines line up.

Minimap (gold ring)
- Every minimap button, ours, the game's and other addons', sits on the
  ring at one size, evenly spaced, clear of the north marker, the zoom
  pair and the medallion. Drag our button to change its place in line.
- Boxes and border rings around minimap icons are removed.
- The + and - zoom buttons match and sit together at 4-5 o'clock.
- The coordinates sit just under the 6 o'clock medallion, not behind it.
- The zone bar no longer covers the zone name, and the game's calendar
  is left as the game draws it (no second date).
- The four coloured gem dots on the ring are gone.
- Switching the ring off puts every button back where it was.
- The map inside the ring is now round, cut to the ring's inner edge.
- Quest icons on the minimap glide smoothly while you walk or turn
  (no more stutter), and they stay inside the ring instead of drawing
  over the gold.

Tracker (more)
- Folding the tracker (the - button) now gives a neat bar: "Questing
  Gate 18/40" is fully visible and centred, nothing covers the + button,
  and the bottom edge no longer cuts through the title.
- Right-clicking a quest opens a menu for that quest: Set as active
  quest, Open in Quest Log, Show on map, Share with party, Stop tracking,
  Abandon quest (asks first). Right-clicking the title bar or empty
  space still opens Settings.

Maps: one quest at a time
- Blue quest areas and objective icons (Quest Log map, world map,
  minimap) now show only for your active quest: the one you picked in
  the Quest Log or clicked in the tracker, or else the top tracked quest.
  Quest givers, turn-ins and RareScanner icons always show.
- New option "Show all quest areas and icons" (Map Marks page, off) to
  see every quest at once, like before.
- Point at a blue quest area to see which quest it is for and what you
  still need there, e.g. "Redridge Goulash: Tough Condor Meat 0/5".
  Overlapping areas list every quest.

Party
- The Quest Log and tracker show which party members are on the same
  quest and how far they are, e.g. "Also on: Amy 2/5". Party members
  with Questing Gate share their progress; for others the game only says
  whether they have the quest. Option: "Party members on your quests".

Other
- The orange glowing ring that followed the mouse around the world is
  gone. Hovering something you need for a quest still adds a line to
  its tooltip. (It was ours, not a game setting, so nothing to reset.)

WHAT'S NEW IN 2.0.0-beta.32  (Week 1 update, Friday Nov 20, 2026)

Experience on every quest
- Each quest in the Quest Log and the tracker now shows how much
  experience it gives, for example "1,450 XP". The number appears
  once the game has told us (it learns quietly in the background,
  a few quests at a time, never during a fight).
- "Turn-in levels you up!" (bright gold) shows when handing that
  quest in would take you to the next level.
- "Low level: reduced XP" (metallic silver) shows when a quest has
  gone low-level for you.
- Two switches, both on: "Show quest experience" and "Level-up and
  low-level notes". Find them under Tracker, Quest Log & Map, or
  Experience in the settings.

Pick your quest sound
- New "Quest sound" button on the Sounds page. Click it to step
  through Game quest sound, Chime, Bell, Soft click, Coins and Off.
  You hear each one as you pick it. It plays when you finish a quest
  objective. Off silences all quest sounds. All are the game's own
  sounds.

Hide in raids (on by default)
- Inside a raid, or in combat while you're in a raid group, the
  tracker fades away and the Quest Log, Browse and Settings windows
  close. Everything comes back when you leave or the fight ends,
  and you can still open the windows yourself any time. Turn it off
  with "Hide in raids" under Tracker extras.

Clearer text
- Small text in the Quest Log and Settings (objectives, help lines,
  hints, reward details) is a little bigger, so it is easier to read.
- Text is drawn at whole-pixel sizes with a crisp black edge, so it
  looks sharp instead of soft. Button labels still fit inside their
  buttons and stay centred.

More Blizzard-like look
- The selected quest in the Quest Log now glows like the game's own
  quest log, between two gold rules, instead of a flat coloured box.
- Hovering a row in the Quest Log, tracker, Browse window or a
  settings switch uses the same soft game-style glow.
- The underline on the active tab is the raised gold rule used across
  our windows, not a flat line.
- The best reward pick keeps its dark slot and lights up with the
  gold glow, instead of a flat gold fill.
- We still don't restyle any of the game's own windows (the vendor
  window stays stock).

Under the hood
- Nothing new runs while the windows are closed. The experience
  learning only starts when your quest log actually changes, when
  you level up or when you log in.
- All the beta.31 speed fixes are unchanged.

WHAT'S NEW IN 2.0.0-beta.31

The L window's quest-list column was cramped: "Search quests"
truncated to "Searc...", the Ready / Progress / Dungeon / Low
pills overflowed the panel edge, "Redridge Mountains" was cut
off next to a jammed "Track all", and quest descriptions sat
tight against the next row. The map toolbar felt small and tight.

- The list is 440 wide (was 310). The map keeps its 900 art
  width; the window is 1412 x 800 plus the crest, which still
  fits 1920x1080 and 2560x1440 at default UI scale. Hiding the
  list still gives that width to the map.
- The search box now has room for the full "Search quests"
  placeholder beside Browse and Filter.
- Filter pills keep the width their label needs inside the 3D
  cap and wrap onto a second row if they cannot fit, so nothing
  is clipped at the inset edge. The Quests bar and the list
  follow the pill block.
- Zone headers show the full name. "Track all" / "Untrack all"
  is a frameless gold check (the tick from check.tga), 22px,
  with a tooltip — no 3D button box stealing the title.
- More air between a quest title and its objectives (6px),
  between objective lines (5px), and between quests (14px).
- Zoom Out, My Zone and Map marks are 28px tall with 12px
  gaps, so the map toolbar is no longer tight.

Performance (the other half of this build). The game was still
lagging badly minutes after launch: WoW at 3.7 GB RAM with QG,
GG, RareScanner, QuestieDB, TomTom and Bagnon all loaded. A
full audit of QG's OnUpdate handlers, high-frequency events,
pin refreshes, tracker rebuilds and timers found these hotspots
and fixed them. /qg perf reports the new counters. The harness
(gadqg/qa/perf_audit.py) measures calls per simulated second.

- Minimap pins: RefreshMinimap ran a full collect() (AvailablePins
  + Cluster + Merge + restyle of every pin) every 0.50s forever,
  even while standing still. It now skips completely when the
  pin list and player position are unchanged, and only re-places
  existing pooled pins when you walk. A collect() cache shared
  with the L-map and the world map avoids walking the database
  twice. With the window closed and the player idle, the 0.50s
  ticker does zero collect work (4/4 ticks skipped in the
  harness).
- Log pins: QUEST_LOG_UPDATE storms rebuilt the L-map pins
  several times a second while the log was open. RefreshLog now
  skips when the map, the quest-log stamp (ids, turn-in state,
  objective progress) and the focused quest are unchanged.
  Closed windows never rebuild (and no longer call
  RequestRareRefresh, which used to walk RareScanner on every
  dirty tick with the window shut — HideRarePins is used
  instead). Provider's dirty queue is 0.40s (was 0.25s).
- Tracker: QUEST_LOG_UPDATE and BAG_UPDATE_DELAYED coalesced at
  0.15s, so a storm rebuilt the tracker ~6–7 times a second.
  The debounce is now 0.40s (~2.5/s max), and a hidden /
  disabled tracker still skips entirely.
- The list itself already skipped a closed window; its queue is
  now 0.40s (was 0.2s). World-map pin Queue is 0.35s and still
  no-ops when the world map is hidden.
- FlightTimes had an OnUpdate running every frame from login,
  ticking taxis at 0.2s and docks at 1s even when you were
  nowhere near a flight path. Taxi work is now a 0.2s ticker
  that starts on takeoff and cancels itself after landing.
  Dock captions refresh every 2s, only when boatTimes is on.
- Nameplates: OnUpdate follows at 10 Hz (was 20) and polls at
  0.75s (was 0.4). The script is dropped entirely when both
  settings are off and no icon is shown. QUEST_LOG_UPDATE is
  debounced to 0.50s.
- Waypoint OnUpdate is attached only while a waypoint is set,
  and detaches on Clear. Route recording is a 1.5s ticker
  instead of an always-on OnUpdate.
- Questie UI suppress walks 400 QuestieFrameN globals at 8s
  (was 2s); it is a cheap early-out when Questie is not
  installed. The minimap-button follow ticker is 1.0s (was
  0.25s). The L-map art OnUpdate is a no-op if the window is
  hidden, at 0.15s (was 0.1s).
- Pins, tracker rows and list rows were already pooled. No
  new frames or textures are created in these refresh paths.
  RareScanner provider-host pins, the 3s gated RS ticker, the
  existing dirty-queue guards and the COMBAT_LOG block are
  unchanged.

Measured (2s idle, log closed): 0 full minimap rebuilds, 0
collects, 0 tracker rebuilds, 0 dirty fires, 4/4 ticker ticks
skipped. A 30 Hz QUEST_LOG_UPDATE storm for 2s: 2 dirty/s and
2 tracker/s (was ~6.7/s), 0 log-pin rebuilds with the window
closed, and 0 actual log-pin rebuilds with the window open
when the log stamp is unchanged (10/10 skipped). 20 identical
RefreshMinimap calls: 20 skips, 0 collects. Walking 10 steps
with the same log: 10 position-only updates, 0 collects.

The 3.7 GB is the combined addons (QuestieDB alone can be
hundreds of MB). QG no longer spends CPU walking the pin
database or rebuilding hidden windows after login settles.

Frameless HD icons, crisp 12/10pt button labels, 3D frames,
gems, crest, secret-value guards, no global error handler,
RareScanner pins, and qpins.tga are unchanged.

WHAT'S NEW IN 2.0.0-beta.30

The beta.29 HD icons sat in a beveled bronze frame, so the L map
looked like a grid of tiles and the quest-list marks were tiny
glyphs trapped in a box, with the number badge colliding on the
corner. Every QG quest icon is now a frameless HD glyph — no boxes
anywhere (map, list, tracker, details, buttons). Button and pill
labels that crowded the 3D bevel are also fixed. Secret-value
guards, the reward-choice grid, RareScanner provider-host pins
and the beta.26/27 perf work are unchanged. qpins.tga is untouched.

- qicon_* and q_progress are rebuilt as frameless painted glyphs:
  the subject is punched and sharpened, given a crisp 2px #000000
  outline, a soft #000000 drop shadow and a subtle gold glow so
  the mark holds on gold Westfall terrain. There is no beveled
  rim and no opaque well. TGA encoding is unchanged (65554-byte
  uncompressed BGRA). Silver treatment is kept for unavailable
  and in-progress marks.
- List and tracker icons are 20px, vertically centred on the
  title line (gutter 28 / 26). The pin-number badge sits in the
  centre of the "?" with an outline, not on a frame corner.
  Details title icons match. Map pins keep their NativeArt sizes
  (30–36) and the original hover / stack behaviour.
- Button, pill, tab and header-plaque labels use a native-sized
  12pt (pills 10pt) gold face with a thin #000000 outline — no
  blurry double-emboss from a copied GameFontNormal shadow.
  Each control grows to fit its label inside the 3D cap (inner
  padding, glyph width included) and never shrinks below that,
  so "Browse", "Filter", "Untrack all" and the Ready / Progress
  / Dungeon / Low pills no longer crowd or overflow the bevel.
  Text is optically centred on the face, with the usual (1, -1)
  pressed offset.

WHAT'S NEW IN 2.0.0-beta.29

A login error on Forever ("attempt to compare local '?' (a secret
string value, while execution tainted by QuestingGate)"), a reward
choice grid that overflowed long item names, and HD icons that
collapsed to empty dark squares at 16-24px — all fixed. The beta.28
3D art and the RareScanner provider-host pins are kept.

- Forever marks some Blizzard strings (unit names, zone text, chat,
  tooltip and quest text) as secret. Tainted addon code cannot
  compare them, take their length, or use them as table keys. Our
  existing guard checked issecret, which this client does not have;
  the real API is issecretvalue. QG.IsSecret / QG.Plain / QG.SafeEqual
  / QG.SafeLess / QG.SafeLower now use that (or canaccessvalue, or a
  pcall) and skip secret values instead of erroring. Sorts, search,
  chat filters, gossip titles, MapIcons name keys, Ellipsize, and
  raw UnitName / GetText / GetRealZoneText sites are guarded.
- The global seterrorhandler hook in TaintDebug.lua is gone. It put
  our taint on every error path in the game (including Blizzard's)
  and put TaintDebug.lua itself on the stack of the secret-value
  error. Our own handlers are captured with xpcall/pcall
  (QG.SafeCall, Core OnEvent and Fire). /qg errors still works from
  those.
- Reward choice cards: item names cap at two lines with an ellipsis
  (the full name is on the native item tooltip — we do not restyle
  GameTooltip). The type label sits on its own line inside a fixed-
  height box (icon + two name lines + type) and is never truncated
  to "Two-Han...". If the pane is too narrow for a full type in two
  columns, the grid is one column per row. The "Suggested:" note is
  anchored below the tallest row with padding.
- HD qicon_* and q_progress icons are rebuilt the same way Guild
  Gate alpha.29 rebuilt its nav icons: the opaque black well is
  gone (it collapsed at 16-24px), the subject fills more of the
  128, a thinner bright gold rim, and lifted gold (or cool silver)
  highlights. TGA encoding is unchanged. qpins.tga is untouched.
- Title FontStrings on engraved header plaques ("Description",
  "Rewards", "Quest Objectives") are parented to the plaque frame
  on OVERLAY, so a child plaque cannot paint over a title that
  lived on the parent (the bug Guild Gate hit).
- The QA harness no longer asserts the stale 2.0.0-beta.3 version
  string, or ShowGameWorldMap (the Game map button was removed in
  beta.22). A secret-value mock flows through each guarded path,
  and the reward grid is tested with 2-6 long names.

2.0.0-beta.28 and every earlier zip are left untouched.


WHAT'S NEW IN 2.0.0-beta.28

Guild Gate alpha.28's approved 3D inner-frame and widget art,
under the same QG.INSET contract, plus HD 3D icons for our
own windows.

- Inner frames use the 256x256 inset sheets (cap 96, displayed
  at 32px, or 20px on short frames) so corners no longer clip.
  Panel fill, the 256x32 header (cap 48, display 20), the gold
  divider and the 128x128 well (cap 16, display 8) come from
  the same set.
- Buttons, the close and new help controls, filter pills,
  Browse tabs (Search / This zone / By faction), input boxes,
  scrollbars and dividers use the matching Guild Gate sheets
  (btn_black/blue/crimson/purple, btn_glow_*, close, help,
  pill, tab_plate, input, sb_track, sb_thumb, scroll).
- The quest-list, details and tracker marks are our own HD
  128x128 3D icons — a small beveled dark-bronze frame, metallic
  gold or silver, never grey — covering every icon our windows
  show. The map-pin sheet qpins.tga is unchanged.
- The outer gem frame, crest and rails are unchanged. Native
  WoW windows are never reskinned or opened. The beta.26/27
  performance guards and the RareScanner provider-host pins
  are untouched.

2.0.0-beta.27 and every earlier zip are left untouched.


WHAT'S NEW IN 2.0.0-beta.27

RareScanner pins on the L-window map no longer need the world map
to have been opened on that zone.

- On RareScanner Forever 1.60.1.x, GetMapPOIs is not a public
  function (it is only exported when debug mode is on). We now
  call RareScanner's own global data-provider mixin
  (RareScannerDataProviderMixin:RefreshAllData) against a silent,
  off-screen host of our own. That method already calls GetMapPOIs
  inside RareScanner, with every filter RareScanner itself uses
  (killed, looted, completed, zone and option filters). We never
  set the world map's map ID, never add a provider to the world
  map, and never create RareScanner frames. We record the POI
  data and paint our own pooled pins, using RareScanner's icon
  files by path.
- The beta.26 rules still apply: this only runs while the L
  window is shown, when the map changes, and at most every
  3 seconds. A missing API is still silent, never an error.

2.0.0-beta.26 and every earlier zip are left untouched.


WHAT'S NEW IN 2.0.0-beta.26

A performance and error-flood fix. The inner frames and 3D widgets
from beta.25 are unchanged.

- RareScanner: if GetMapPOIs cannot be found on this RareScanner
  build (Forever 1.60.1.x does not export it unless debug is on,
  and the client may not have debug.getupvalue), we try a few
  times at login and then quietly give up for the session. There
  is no per-entity error, no retry on a hot path, and
  "no GetMapPOIs" is never written to debugErrors. Pins still
  show from a live canvas or a cache when the world map has been
  opened on that zone (we never change the world map ourselves).
- RareScanner mirrors on the L-window map refresh only while
  that window is shown, when the map changes, and at most every
  3 seconds. Pins are still pooled.
- debugErrors and lastErrors are capped at about 20 unique
  entries and de-duplicated. Diagnostics are no longer written
  on every quest-log update or map change.
- Other rebuilds (quest pins, tracker, nameplates, minimap,
  world-map icons) are throttled and skipped when their window
  is hidden.
- Type /qg perf for a cheap snapshot of these counters and
  whether RareScanner's API was found.

2.0.0-beta.25 and every earlier zip are left untouched.


WHAT'S NEW IN 2.0.0-beta.25

Inner frames that look like game UI, not a website, and 3D widgets
to match. The outer gem frame is unchanged.

- The flat 1-pixel gold inner borders (the ones that looked like a
  website frame) are gone. Map, list, details, Browse, the tracker,
  Settings, and our own menus now sit in a recessed panel: a dark
  leather interior, a beveled metallic gold lip, and sculpted
  corner pieces with tiny gems. Section titles such as Quest
  Objectives, Description and Rewards sit on an engraved dark-metal
  plaque with fading gold ends. Smaller rules are fading gold
  dividers, not hairlines. Reward slots and similar trays use a
  quieter recessed well so there is not a gold frame inside a gold
  frame.
- These inner-frame sheets (inset, inset_silver, panel_fill,
  panel_header, gold_divider, panel_well) are our own art, shared
  with Guild Gate, and are built so a later heavier set can drop
  in under the same file names and sizes. They are not the final
  frame art.
- Buttons, Browse tabs, checkboxes, fold +/- , search fields and
  our scrollbars use our own 3D sheets: raised gold bevels and a
  pressed state on buttons, a carved-in well on inputs, a grooved
  track and a raised thumb on scrollbars. We did not reskin any
  of the game's own windows, and GameTooltip is left native.
- RareScanner pins, the outer gem frame, and every function from
  beta.24 are unchanged.

2.0.0-beta.24 and every earlier zip are left untouched.


WHAT'S NEW IN 2.0.0-beta.24

A second design pass, on the parts beta.23 looked at less.

- Browse: the active tab is highlighted; quests use the same
  difficulty colours as the log and tracker; section headers
  are polished gold; results are grouped (Quests / NPCs /
  Items) instead of a crude "Quest  " prefix; long names
  truncate with a "..." and the full name is on the tooltip;
  the results panel is solid #000000 with a gold trim and a
  real scrollbar (the same metallic-silver thumb as the log).
- Quest list: long titles truncate with a "..." (full title
  and "Click to open details" on hover). Low-level quests
  still mention that on the same tooltip.
- List and details share the same toolbar-row spacing and a
  matching gold rule. The details page puts the zone name in
  gold next to Back, and "Quest N of M" in icy silver on the
  right.
- Tracker: "Ready to turn in" and quest timers use the same
  polished gold as other headers. Long zone names truncate.
- Buttons use GameFontNormal's polished gold. The L-map
  player arrow is a little larger (28, still smaller than a
  "!" / "?"). Map and minimap tooltips use that gold for
  titles. The minimap button has a gold hover sheen and a
  slight press, and its tooltip title is gold.
- RareScanner pins, the gem frame, and every function from
  beta.23 are unchanged.

2.0.0-beta.23 and every earlier zip are left untouched.

WHAT'S NEW IN 2.0.0-beta.23

A design pass so every Questing Gate window feels like it belongs
in the game, while staying clearly ours.

- Titles and headers use the same polished gold as the game's
  own GameFontNormal text (#FFD100), with a one-pixel engraved
  shadow. Rails, gems and trim keep the deeper metallic gold
  (#D4AF37). The "Quest Log" plaque is gold now, not white, so
  it matches Settings, the tracker, and Browse.
- Details-page section headers ("Quest Objectives",
  "Description", "Rewards") are the game's regular gold header
  size, smaller than the quest title — the same hierarchy as
  the native quest log. A little more air sits above each one.
- The breadcrumb above the map is gold, like the game's world
  map path. The hint under the map is icy metallic silver, and
  it lines up vertically with the Hide list button.
- In the game's Interface Options, "Open luxury window" is now
  "Open Settings", the hint talks about Settings instead of a
  "luxury window", and the page background is solid #000000.
- Map marks menu title is the same polished gold, on a solid
  black panel. RareScanner pins, the gem-set frame, and every
  function from beta.22 are unchanged.

2.0.0-beta.22 and every earlier zip are left untouched.

WHAT'S NEW IN 2.0.0-beta.22

RareScanner's rares, treasures and events now show on our L
window map, in the same spots as on the game's world map, with
hover tooltips and a click that sets our waypoint. We use
RareScanner's own icon files from its folder (by path, at
runtime — we do not copy its art) and we only show what
RareScanner would show, including its filters. If RareScanner
is not installed, nothing is drawn and nothing errors.

The "Game map" button at the bottom-left of the L window is
gone, along with the code that opened the native world map
from that button. Our L window is the quest log; it does not
open a native Blizzard window. Hide list is still there. The
hint no longer mentions Shift+M. We audited the rest of the L
window (Zoom Out, My Zone, Map marks, Browse, Filter, Back,
Track, Share, Abandon, close) — none of them open a native
window. Shift+M is the game's own key and is unchanged.

2.0.0-beta.21 and every earlier zip are left untouched.

WHAT'S NEW IN 2.0.0-beta.21

Three fixes for the L window, from Scott's Westfall test of beta.20.
The gem-set frame and native widgets are unchanged. The game's world
map (M / Shift+M) was already placing pins correctly and showing
hover tooltips; we did not change that.

The details page on the right is no longer a narrow ivory parchment
strip with text running off it onto the black. There is no parchment
(ivory breaks the look rule, and on Forever the texture stayed at
its native width). The page uses the same dark-stone inset as the
quest list, full panel width. Body text is pure white, section
headers are gold, and every line wraps to the panel width and
scrolls. Back, Untrack, Share and Abandon still fit along the
bottom.

Mousing over a quest mark on the L window map now shows its tooltip
(quest name, objectives, NPC) and the click still opens details or
sets a waypoint, the same as on the game's world map. The gold trim
around the map, and the map canvas itself, no longer swallow the
mouse; on Forever's modern engine we also propagate motion to the
pin buttons. The map's own zone-name tip no longer hides a pin
tooltip.

Quest marks on the L map now use the exact same rectangle the map
tiles were drawn into. After we crop the tile border to fill the
gold frame, some clients report a smaller (clipped) size for the
art, which shifted every pin toward the top-left — into the
Moonbrook / south area and off the west coast. The stored tile
size is used for pins, the player arrow, and click-to-zoom, so
marks line up with the painted world the way they already do on
the game's map.

2.0.0-beta.20 and every earlier zip are left untouched.

WHAT'S NEW IN 2.0.0-beta.20

A crash fix, a bindings-header fix, and a diagnostics dump you can
read from SavedVariables after a reload. The look is unchanged from
beta.19 (gem-set frame, native widgets, our L window still replaces
the game's quest log).

The beta.19 chrome put a black underlay under the stone dialog
background at draw-layer sublevel -9. Forever only allows -8 to 7.
That throw aborted the tracker at login ("QuestingGateTracker:
CreateTexture(): Sublevel must be between -8 and 7") and aborted
our quest-log window — including its map — the first time you
pressed L or M, which is why quest marks were missing or wrong
on the map. The underlay is now at -8 and the stone at -7 (same
stacking, legal values). Every CreateTexture and SetDrawLayer in
the addon clamps its sublevel to -8..7, so this cannot abort
login again.

The "Lua Taint: QuestingGate" line that followed is Forever's
default error text for a Lua error from our frames (the same
CreateTexture throw, when opening the log, was not inside a
pcall). Hiding the game's quest log is unchanged and already
combat-safe (HideUIPanel only out of combat; hooksecurefunc, no
SetOverrideBinding, we never replace _G.ToggleQuestLog). Opening
our log is now xpcall-guarded, so a future chrome error is
captured instead of printing as taint.

Bindings.xml declared the QUESTINGGATE header on both key
bindings, which is why FrameXML.log said "Binding header
QUESTINGGATE was attempted to be loaded more than once." The
header is now only on the first binding. Bindings.xml is not
listed in any TOC (the client loads it automatically).

QuestingGateDB.diag is written after login, when map data is
ready, when the log map changes, and after any captured error.
Every write is behind xpcall. It holds the last errors with
stacks, the current map id, and pin counts by source (our log
map, the game's world map, the minimap, and available / turn-in
/ objective counts from the database). Type /qg diag to write
a dump now, then /reload, and the file
WTF/Account/ACCOUNT/SavedVariables/QuestingGate.lua can be read.
/qg errors still lists captured Lua errors.

2.0.0-beta.19 and every earlier zip are left untouched.

WHAT'S NEW IN 2.0.0-beta.19

A visual pass so Questing Gate looks like Blizzard built it into
WoW Forever, plus a firm rule that our L window is the only
quest log that can open. Functionality is otherwise unchanged.
The painted HD map icons you approved are unchanged.

Our gem-set frame stays: gold filigree rails, corner gems, the
bottom gem, the gold plaque, and the LITA rosette crest. Inside
that frame the windows now use the game's own art and fonts —
dark-stone dialog backgrounds, quest-dialog parchment on the
details page, UI-Panel buttons with gold GameFont labels, the
red-gold close X, native checkboxes, sliders, input boxes and
scrollbars. LITA colour is only a quiet accent (a gold wash on
the selected row and on the suggested reward). We do not reskin
any of the game's own windows. The vendor reskin stays off.

The game's quest log can no longer open, by any route: the L
key, the micro-menu, OpenQuestLog, ShowQuestLog, a slash, the
map's "open details", or any leftover button. There is no
"open original" control, and the old "Luxury quest log" off
switch (which restored the game's log) is gone. /qg log opens
ours. The Game map button and Shift+M still open the game's
world map so RareScanner's pins stay visible; the native
quest-log side of that window is closed. Hiding the game's
log is combat-safe (HideUIPanel only out of combat; in combat
we fade it and finish when combat ends). We never replace
_G.ToggleQuestLog and we never use SetOverrideBinding.

2.0.0-beta.18 and every earlier zip are left untouched.

WHAT'S NEW IN 2.0.0-beta.18

A completeness pass on the core, including the new beta.17 travel
and reminder modules. The look is unchanged.

The flight-time hook now installs only once. LOGIN and READY both
run every session, and hooksecurefunc cannot be undone — a second
install would record every flight twice and reset the start time
as you took off, so the saved duration would be too short.

The quest-object glow and the flight-map time labels no longer
anchor to nameplates or taxi buttons. Those frames can be
protected; pointing our frames at them can error in combat. We
read their screen position (safe) and anchor only to UIParent,
the same way our nameplate quest icons already work.

No new features. 2.0.0-beta.17 and every earlier zip are left
untouched.

WHAT'S NEW IN 2.0.0-beta.17

Core features Scott confirmed Forever does not provide (checked with
no addons). The look is unchanged.

Flight-path times on the flight master's map: we learn each route
from your own flights and save the average. Unknown routes get an
estimate from similar flights (or hop count). A countdown sits on
screen while you fly, and we print the actual time when you land.

Boat and zeppelin times: when you stand at a dock or tower, a small
panel shows what we know. Departures and crossing times are learned
from your trips. Until we have samples, we say so and show a typical
interval. We do not ship a copied timetable.

Unspent-talent reminder: a gentle chat line and a short toast at
login and on level-up when you have points to spend. It never opens
the talent window. There is a setting, on by default.

Quest-object highlight: Forever has no supported way to attach a
sparkle to a 3-D world object. We highlight what the client does
allow — a gold "Needed for" tooltip line, a pulsing gold glow at
the cursor (or on the mouse-over nameplate) for objects, items and
NPCs you still need, and the same glow around our nameplate quest
icons. Our own glow art, not Questie's.

Our own waypoint and arrival arrow: right-click or Shift-click a
map pin, or type /qg way (on an open map, or /qg way 44.2 65.1).
An on-screen arrow shows facing and distance, and clears when you
arrive (about 20 yards). /qg way clear or a right-click on the
arrow drops it. This works without TomTom. When TomTom is installed
we hand the point off to it so you are not looking at two arrows.

Each of these has a setting under "Travel and reminders", on by
default. 2.0.0-beta.16 and every earlier zip are left untouched.

WHAT'S NEW IN 2.0.0-beta.16

Core and functional work only. The look is unchanged.

The luxury minimap coordinate plaque is gone. It was covering
Forever's own coordinates under the minimap. Those native numbers
stay visible exactly as the game shows them. We no longer hide,
move, or restyle them. The "Minimap coordinates" setting is
removed; a leftover saved value is ignored. The luxury minimap
ring itself is unchanged.

Smart reward pick now works. On the quest-complete panel, and in
our quest log, the best choice for your class and talent tree is
starred and labelled "Suggested". If auto-turn-in and "Pick the
best quest reward" are both on (both default on), we select that
item after a short pause so you can see the star. If you turn the
pick setting off, auto-turn-in stops on a choice and tells you.
The pick uses usable gear of your armour type, stats that match
your talent tree, weapons you can use, then sell value. It works
on Forever through the standard GetQuestReward API.

Map-edge marks are actually wired. The "off-map targets" setting
was advertised and on by default, but the marks were never drawn.
A quest target that sits just off the open map now gets a type
icon on the edge, with a "Just off this map" tooltip. They are
not drawn on the minimap or on continent maps.

A next-in-chain line was added to the quest-log details (the same
chain already shown on map-pin tooltips). Leftover nil-guards
were tightened on quest-log map APIs (a pcall of a missing
C_QuestLog method can no longer throw before pcall runs).

Flight-path times, boat schedules, an unspent-talent reminder,
and quest-object sparkle are not in this build: they are still
parked, and Forever may already do some of them. We did not add
a second waypoint or arrival arrow; Forever already has those,
and TomTom remains an optional handoff. The quest-data approach
is unchanged (QuestieDB as the data source, never bundled).

Quest-item buttons, nameplate quest icons, turn-in "?", map
icons, and RareScanner mirrors were rechecked; they were already
wired and are unchanged except for the guards and edge marks
above. 2.0.0-beta.15 and every earlier zip are left untouched.

WHAT'S NEW IN 2.0.0-beta.15

A hardening pass. The look is unchanged.

When several quest objectives of different types share the same
area on the map, the icon is no longer whoever happened to be
listed first. We pick by majority, and on a tie we prefer the
more distinctive type (talk, then interact, then explore, then
loot, then slay). The tooltip lists every objective, and names
each type when the area is mixed.

Turn-in "?" marks for a completed quest are confirmed against a
load-check fixture (a finished People's Militia in Westfall).

RareScanner mirrors on the quest-log map hide cleanly when the
window closes, when the setting is off, and when the list is
empty, and they can refresh in combat (they are ordinary buttons,
not secure frames).

Nil-guards were added around Forever 16001 APIs that the load
harness always stubs, so a missing C_QuestLog, C_Map, C_GossipInfo,
C_Timer, C_Item, or Settings method is a clean no-op instead of a
Lua error. Nameplate events go through a pcall-safe register.
Quest-item buttons still never call SetAttribute or Show/Hide in
combat. A world-map services hook that listened for ADDON_LOADED
with the wrong argument order is fixed.

Smart reward selection is still not ready (automatic picking of
a chosen reward is not in this build, by design). 2.0.0-beta.14
and every earlier zip are left untouched.

WHAT'S NEW IN 2.0.0-beta.14

Scott tested 2.0.0-beta.13 and found RareScanner's rare, treasure
and event marks on the game's world map, but not on our quest-log
map (the L window).

This build draws those marks on our quest-log map. We read the same
list RareScanner uses for the world map (RSMap.GetMapPOIs), with
RareScanner's own filters, then place our own pins that use
RareScanner's icon files by path and, when we can, RareScanner's
own tooltip. We do not copy RareScanner's art into this addon, and
we never hook, hide, reparent, restyle or move RareScanner's
frames, alerts or minimap icons.

A Compatibility setting, "Show RareScanner icons on the quest log
map", is on by default. If RareScanner is not installed, the
setting does nothing.

The look, the painted quest icons, and the beta.13 functional
cuts (no map-footer coordinates, no auto-track) are unchanged.
2.0.0-beta.13 and every earlier zip are left untouched.

WHAT'S NEW IN 2.0.0-beta.13

Scott tested 2.0.0-beta.12 in the game. The look can wait; this
build is about the guts working.

The quest-log map no longer shows a coordinate readout in the
footer. Forever already shows your coordinates under the minimap.
The Game map and Hide list buttons stay in that footer.

Auto-track is gone. Forever already puts a newly accepted quest
on the game's tracker. Our tracker follows those watches (and
shows your whole log if nothing is watched). You can still Track
or Untrack a quest yourself from the quest log.

The look, the painted map icons, and the beta.12 / beta.11 map
layout are unchanged. 2.0.0-beta.12 and every earlier zip are
left untouched.

WHAT'S NEW IN 2.0.0-beta.12

Scott approved the concept-v1 painted map icons and asked for three
fixes, then for those icons to ship in the addon.

Every mark now has a crisp black (#000000) outline and a subtle soft
dark halo, so the gold "!" and "?" stay visible on gold terrain (and
the rest pop on any map colour). The talk-bubble well is a deep
Midnight Royal Blue / purple jewel fill with the gold rim, not a
black fill that sank on dark coasts. Objective marks sit at 30 px
on the quest-log map and 32 on the world map (28-32 range); givers
and turn-ins sit at 34 / 36 (32-36 range). The minimap is a step
smaller (20 / 22). The size sliders in Settings still scale them.

Objective marks use our painted art per type: slay (crossed swords),
loot (leather sack), interact / object (jeweled lever), explore /
event (campaign banner), talk (gold-rimmed jewel bubble). Givers
use the gold "!", low-level givers the metallic-silver "!",
repeatable givers the midnight-blue "!". Turn-ins use the gold "?".
The art is original. It is not Questie art and it is not a trace of
Questie's Icons folder. If a painted file cannot be applied, NativeArt
falls back to the beta.11 GossipFrame / QuestPOI paths, with the same
existence checks; we never SetTexture("") or SetTexture(nil).

Beta.11's larger map pane (900), Hide list button, blob fill off,
and one-icon-per-area merge are unchanged.

Still our own code, All Rights Reserved. No Questie art or code.
2.0.0-beta.11 and every earlier zip are left untouched.

WHAT'S NEW IN 2.0.0-beta.11

Scott tested 2.0.0-beta.10 in Westfall. The quest-log map still wasn't
to snuff: dozens of tiny yellow dots sat inside a translucent blue
blob near the Defias area, instead of the game's own quest icons;
only a couple of "!" / "?" showed; and the map pane was small and
cramped beside a wide quest list, with wasted frame space.

Objective marks are now one native icon per objective area — the
game's gold QuestPOI circle (Interface\WorldMap\UI-QuestPoi-NumberIcons,
confirmed at runtime and falling back to UI-WorldMap-QuestIcon), at
a readable size (26 on the log map, 28 on the world map). A town or
hillside is one icon, not a cluster of dots. At most a few icons
per quest. The tooltip lists every quest and target in that area.
The padded "objective dot" atlases and ObjectIconsAtlas pips that
painted those tiny yellow dots are no longer used for objectives.

Quest areas: the native QuestPOI blob fill is turned all the way
down (SetFillAlpha 0). If an area is shown, you only get a subtle
outline. If this client has no blob widget, no invented fill is
drawn.

Givers ("!") and turn-ins ("?") are the game's own GossipFrame /
QuestNormal / QuestTurnin art, at proper native POI size (28 / 30
on the log map, 32 / 34 on the world map) and drawn above the
objective icons so they stay clearly visible.

The map pane is larger (900 px wide, up from 760) and takes more
of the quest log window; the list is narrower (310, down from 410).
A "Hide list" button under the map collapses the list so the map
can use the rest of the window. Opening a quest from the map brings
the list back.

Still our own code, All Rights Reserved. No Questie art or code.
2.0.0-beta.10 and every earlier zip are left untouched.

WHAT'S NEW IN 2.0.0-beta.10

Scott asked, after the Westfall L-map still showed thick coloured
blobs, "doesn't WoW already have icons for this kind of thing?"
Yes. Map marks now use the game's own built-in quest art, resolved
at runtime: the GossipFrame gold "!" and "?" (and the QuestNormal /
QuestTurnin / QuestDaily atlases when this client has them), the
ObjectIconsAtlas quest-objective dots via GetObjectIconTextureCoords,
and the native QuestPOI blob for areas. Atlases are confirmed with
C_Texture.GetAtlasInfo and fall back to file paths; a missing
texture is hidden, never shown as a green box. We do not ship
extracted Blizzard files, and we do not use Questie's own Icons
folder (those slay.blp / loot.blp / available.blp files are
Questie's art; its "Blizzard" theme just turns the game's questPOI
on).

There are no coloured glow rings. Per-quest colour is at most a
slight tint on the small objective dot. Icon size matches the
game's own POI size on that map. The beta.9 thinning (1.5% of map
width), the 25-per-quest cap, and the combined tooltip when several
quests share an NPC type and area are unchanged. Trivial stays
ice-silver, never grey. Still our own code, All Rights Reserved.

2.0.0-beta.9 and every earlier zip are left untouched.

WHAT'S NEW IN 2.0.0-beta.9

Scott tested 2.0.0-beta.8 in Westfall. The nameplate errors are
gone. The quest-log map still looked nothing like Questie: each
quest was a solid blob of dozens of overlapping round marks with
thick coloured rings (pink over Moonbrook for the Defias
Pathstalker, Highwayman and Knuckleduster; blue and yellow rings
in the Dagger Hills that merged into one mass).

Objective marks now use a thin 1-pixel coloured outline instead
of a thick glow ring, and they render at about 12–14 screen
pixels on the quest-log map at default scale (the smaller log
map is scaled down from the world map). Nearby spawns closer
than about 1.5% of the map width are merged into one icon, and
each quest is capped at around 25 marks per zone. When several
quests share the same NPC type and area, you see one icon with
a combined tooltip, not three overlapping sets. Per-quest
colours stay distinct (pink and blue already showed up in
beta.8; trivial is still ice-silver, never grey). Still our
own art and code, never Questie's.

2.0.0-beta.8 and every earlier zip are left untouched.

WHAT'S NEW IN 2.0.0-beta.8

Scott tested 2.0.0-beta.7 in game. The chat showed captured
errors from Nameplates.lua:172: a nameplate frame's GetName
was called with a dotted call (plate.GetName()), so the widget
never received itself as "self". Forever reported
"Usage: local name = self:GetName()". That ran during
NAME_PLATE_UNIT_ADDED and QUEST_LOG_UPDATE.

Nameplate work is now defensive: every widget method is
type-checked and called with a real self, each plate is
wrapped in pcall, and a nameplate failure can no longer
throw through QUEST_LOG_UPDATE or init or be reported as
"failed to start". The same dotted-GetName pattern was
searched for in the other modules; they already used colon
calls.

Also from the beta.7 Redridge harness: per-quest glow rings
all looked green, because a gold glow texture was multiplied
by the quest colour. Rings now use a white glow so each quest
gets a true, well-separated colour (trivial stays ice-silver,
never grey). Objective icons are smaller, closer to Questie's
on-map size. Still our own art and code.

2.0.0-beta.7 and every earlier zip are left untouched.

WHAT'S NEW IN 2.0.0-beta.7

This follows 2.0.0-beta.6 (native quest-area blobs, HereBeDragons
pins on the game map, fewer "!" marks, and slay/loot sitting
above them). Two things Scott asked for after looking at Questie
in Redridge:

- Objective marks are now small, one per spawn, with a distinct
  slay, loot, object, event, talk or interact glyph from our own
  art. Each quest gets its own tint and a colored glow ring so
  neighbouring packs are easy to tell apart. Low-level marks stay
  metallic silver, never grey. Hovering a mark shows
  "[21] Selling Fish / 0/10 Spotted Sunfish". Available "!" marks
  stay few, around your level.

- A Map marks button on all three maps (the luxury quest-log map,
  the game Map & Quest Log, and the minimap) opens a dropdown of
  per-category toggles: Repair, Innkeeper, Mailbox, Class Trainer,
  Weapon Master, Auctioneer, Banker, Flight Master, Battlemaster,
  Barber, Transmogrifier, Spirit Healer, Available Quest, Trivial
  Quest, Objective, Profession Trainers, Vendor, plus the extra
  categories we already had. Service NPCs use our own icons;
  locations come from the Questie database when it is present.
  Each switch is also on the Map Marks settings page. Advanced
  Search, Quests by Zone and Quests by Faction open our Browse
  window. Options opens settings. Cancel closes the menu. There
  is no My Journey entry — Social Diary already journals that.

2.0.0-beta.6 and every earlier zip are left untouched.

WHAT'S NEW IN 2.0.0-beta.6

This follows 2.0.0-beta.5, which Scott tested in game. The three
map problems he reported — stray blue line "areas", missing slay
and loot marks, and a spray of "!" — are the focus of this build.

- Quest areas. We no longer draw convex hulls (those were the thin
  blue line segments). The shaded blue shape is the game's own quest
  area, from the same QuestPOIFrame / questPOI blob the built-in
  Map & Quest Log uses (SetMapID and DrawBlob), plus
  C_QuestLog.GetQuestsOnMap. On the luxury-log map we parent our own
  blob to our canvas. On the real L-screen those areas were always
  there; we no longer hide GetQuestsOnMap pins for quests we don't
  already have a mark for, and we never turn the questPOI setting off.

- Kill marks. Objective spots are now translated through world
  coordinates, so a spawn recorded in a Westfall subzone appears on
  Westfall (and on the continent, unless you hide continent marks).
  In-log slay and loot icons sit clearly above available "!" marks,
  at the same size, and stay readable when another quest is selected.

- "!" clutter. By default we only show available quests around your
  level (green-and-up; turn on "Show low-level available quests" to
  see the rest), that you can actually do (race, class, faction,
  prequests), at most 30 marks per quest, thinned so two of the same
  quest are at least 2% of the map apart. Different givers on a zone
  are no longer merged into one numbered "!".

- Marks on the real Map & Quest Log. We embed upstream HereBeDragons
  and HereBeDragons-Pins (BSD, Hendrik "Nevcairiel" Leppkes — see
  THIRD_PARTY.txt), and use them for coordinate math and to pin our
  marks onto WorldMapFrame, next to RareScanner, without touching
  RareScanner. The same math drives the luxury-log canvas. Upstream
  already supports Forever (Interface 16001); we only add a fallback
  if a build forgets the Camelot project ID, and we wait for the
  world map to exist before registering the pin provider.

Previous zips and the 2.0.0-beta.5 backup are unchanged.

WHAT'S NEW IN 2.0.0-beta.5

This follows 2.0.0-beta.4, which Scott tested in game.
Previous zips and backups (including both 2.0.0-beta.4
seals: the All Rights Reserved zip and the earlier
.pre-license zip) are kept for rollback. Close the
game completely and restart it after installing (not
just /reload). License is still All Rights Reserved.

- Objective marks: they were missing, or looked like
  speech bubbles, because QuestieDB stores kill
  objectives as {npcId, nothing, 0} and we treated a
  zero count with no text as a "talk" objective. That
  also skipped the shaded kill areas (those only draw
  for slay packs). Zero is a placeholder, not "no
  kill count". NPC objectives now default to slay
  unless the wording is clearly talk, event, or
  interact; we also read the game's objective text
  ("0/15 Defias Highwayman slain") when the database
  left it empty. Item objectives stay loot. Objective
  marks for every quest in your log stay on the map
  at all times; selecting a quest highlights its
  marks and dims the others, and no longer hides
  them.

- Tooltips: hovering a mark shows the NPC (or object)
  name, each quest's title with its level, objective
  progress on spawn marks, and "Ready to turn in" on
  turn-in marks. Hub marks list the quests (after
  faction filtering).

- Left-click: opens that quest in our quest log
  (database details for an available quest, or
  selects it if it is already in your log). Works
  for available, turn-in, objective, and hub marks.
  Shift-click (and right-click) still sends one
  TomTom waypoint when TomTom is installed.

- Overlapping marks: same-NPC marks were already
  one numbered "!". Same-spot piles of different
  NPCs (Sentinel Hill) now merge into one mark with
  a count, and leftover near-overlaps are nudged
  apart. On the continent view, each town is one
  hub mark with a count, not a pile.

- Cross-faction: Horde quests at Grom'gol (and
  anywhere else) no longer appear for an Alliance
  player, on the continent, on a zone, or inside a
  hub tooltip. Filtering uses the quest's race mask
  and, when that is empty, the starter NPC's
  faction. The same rule runs the other way for a
  Horde player.

- Trivial "!" marks are metallic ice-silver with a
  real sheen, never grey. The same colour is used
  for low-level titles in the quest log and tracker
  (the game's difficulty colour, which is a flat
  grey, is remapped). Textures were re-checked.

- Services dropdown: it is a normal click-to-open,
  click-elsewhere-to-close menu. It stays open
  while you move onto the items. It is parented to
  the quest-log window (not the short nav bar) so
  it is not clipped or closed by a map refresh.

- Quest details rewards: laid out like Blizzard's.
  A heading on its own line, then reward items in
  a clean two-column grid with taller boxes, then
  "You will also receive:" on its own line, then
  money and experience below that. Nothing overlaps
  at a normal UI scale.

- Settings: in Options > AddOns, "Questing Gate" is
  the parent and each category is its own sub-page
  in the left list (General, Questing, Dialog &
  Display, Tracker, Quest Log & Map, Map Marks with
  the size sliders, Minimap, Automation/Helpers,
  Sounds, Compatibility, Profiles). There is no
  giant two-column scroll. "Open luxury window"
  stays on the General page. The luxury /qg window
  still shows everything together. Both the modern
  Settings API and the classic
  InterfaceOptions_AddCategory (with a parent) are
  guarded.

WHAT'S NEW IN 2.0.0-beta.4

This follows 2.0.0-beta.3. Previous zips and backups
(2.0.0-beta.3, 2.0.0-beta.2, 2.0.0-beta, and 1.7.4) are
kept for rollback. Close the game completely and restart
it after installing (not just /reload).

- Quest details crash: QuestieDB description and objectives
  text can be a table of lines. Forever's SetText only
  accepts a string, a number, or nothing, and throws
  "bad argument #1 to 'SetText'" otherwise. We flatten
  those tables (join the lines) through QG.AsText and
  QG.SafeSetText everywhere a database, API, or saved
  value is written to a FontString or tooltip. The
  "quest details failed to start" message was from opening
  the details page (a quest click or "!" after login),
  not from module init at login.

- Map marks work like Questie's display (which marks, when
  they hide, clustering, area polygons, sizes), with our
  own LITA art — never Questie's code or textures. '!' for
  available givers, '?' at the finisher when a quest is
  ready to turn in, speech-bubble talk objectives, shaded
  kill-area polygons with a blue glow outline, item/loot
  and object icons, and quest-type icons on the map edge.
  Nearby spawns of the same objective cluster into one
  mark (no spray of tiny dots). Completed objectives and
  quests ready to turn in do not show their spawn dots.
  The full icon set is there: slay, loot, object, event,
  talk, interact; available, complete, trivial (metallic
  silver, never grey), repeatable, event-quest, and PvP,
  each with its own size slider. Defaults match Questie's
  Icon Options relative sizes (loot 137%, slay 125%,
  event 144%, object 137%; talk 135%, interact 137%).
  Selecting a quest in the list emphasizes that quest's
  marks. Until our own database is compiled, the data
  source is QuestieDB when it is present (the default
  "auto" setting). "Standalone" means our marks and UI
  do not depend on Questie's map display, not that we
  drop QuestieDB.

- RareScanner: there is no taint-safe way to show
  RareScanner's own pins on our custom quest-log canvas.
  RareScanner only parents to WorldMapFrame and ignores
  every other canvas. Hosting our own MapCanvas does not
  make it attach; calling its AddDataProvider or reading
  its tables would be us driving it, which we will not
  do; reparenting WorldMapFrame's canvas is not taint-safe
  on Forever's combined "Map & Quest Log." The "Game map"
  button and Shift+M still open the game's world map,
  where RareScanner's own pins already appear. We never
  hook, hide, reparent, restyle, or move its frames,
  alerts, or minimap icons. Skull and chest icons on a
  Questie + RareScanner screenshot are RareScanner's,
  not something we redraw.

- My Journey is removed. Social Diary already records
  the journey (people, quests, levels, and the road).
  We never write SocialDiaryDB and never hook Social
  Diary's windows or events. /qg journey tells you this
  and points you to /sd if Social Diary is installed.

- TomTom handoff only reports "waypoint sent" when
  TomTom actually returns a waypoint. Otherwise it says
  the send failed. This is one point, not a multi-quest
  route planner.

- Questie UI suppression remembers each Questie setting
  exactly as it was found, including settings that were
  unset, and restores each one exactly (including clearing
  a key that had not been set). It still writes nothing
  lasting to Questie's saved variables, and is a no-op
  when Questie's screens are not loaded.

- Shared quests: decline and auto-accept share one
  QUEST_DETAIL handler, so they can never both act on
  the same offer. Decline still wins when the share
  filters say so.

- Smart reward selection is not ready. Auto-turn-in
  stops when there is a reward choice, says so clearly,
  and lets you pick. The details page may suggest a
  choice (armor type, usable item) — that is a hint
  only; we do not pick it for you.

WHAT'S NEW IN 2.0.0-beta.3

This is a follow-up seal after Scott's real-client run of
2.0.0-beta.2. The previous zips and backups (2.0.0-beta.2,
2.0.0-beta, and 1.7.4) are kept for rollback. Close the
game completely and restart it after installing (not just
/reload), so this version's files and the saved-error
cleanup both take effect.

On Forever, FontString:SetText() errors with "Font not set"
if the string has no font face. Our custom QG fonts (and
FontStrings created with no inherit) could come up faceless
when SetFont failed — a missing file, a nil path from
GameFontNormal:GetFont() at load, or a fractional size —
and the first SetText then aborted Tracker LOGIN, Settings
READY, and the quest-log plaque. That left an empty marble
panel and an empty tracker, and later OnUpdate hit
Tracker.lua:415 ("attempt to index field 'count'", a child
that was never created). The mock did not throw on SetText
without a font, so this slipped through.

What changed:

- Every product FontString is created through QG.CreateFontString,
  which always inherits a stock Blizzard font (GameFontNormal or
  another Game/Quest/Number face — never a custom QG* name that
  may have failed SetFont). Our QG font is applied only when it
  actually has a face. QG.SafeSetFont checks the return value
  and GetFont(), tries STANDARD_TEXT_FONT, Fonts\FRIZQT__.TTF,
  Fonts\ARIALN.TTF, and a rounded size, and falls back to
  GameFontNormal. QG.SafeSetText refuses to SetText if a face
  still cannot be assigned, so a remaining failure cannot take
  down OnUpdate.
- Tracker update paths (refresh, lightUpdate, the timer) are
  nil-safe: a missing count, collapse, or plaque no longer
  errors. Init is also fixed, so those children are created.
- Core OnEvent and Vendor no longer re-throw a caught error
  through geterrorhandler. That is what printed
  "Lua Taint: Questing Gate" (Forever's default handler label)
  on every event, with TaintDebug.lua:244 in the stack. Our
  seterrorhandler records our errors to debugErrors, prints at
  most one short "something went wrong. Type /qg errors"
  summary, and does not call the previous handler for our own
  errors. Repeats are counted, not reprinted. Other addons'
  errors still go to the previous handler.
- Saved debugErrors from a previous addon version are cleared
  at load (a 1.7.4 SetHighlightTexture line was being reprinted
  from SavedVariables). /qg errors still shows the full current-
  version log.
- The mock now throws "FontString:SetText(): Font not set" and
  returns false from SetFont on an invalid path, like Forever.
  A harness test runs every OnUpdate and event handler after a
  failed module init (nil tracker.count) so a cascade cannot
  slip through again.

The 2.0.0-beta.2 buddy rules, eligibility fixes, and general
QuestieDB behaviour are unchanged.

Verified again against Scott's local QuestieDB 1.0.15 (Forever
baked, 5,768 quests), same general sweep as 2.0.0-beta.2:
startup clean (0 Lua errors, 0 failed-to-start); eligibility
0 mismatches / 6,229,440 (1,080 profiles); 0 unconverted area
ids and 0 out-of-range coordinates on 53,983 spots across
53 maps; Available "!" marks 0 mismatches / 102,634;
turn-ins 0 missing / 152, objectives 0 missing / 21.

QA (official pass, 2026-11-12, America/Los_Angeles):
luacheck 31/31; luacolors 196 checked, 0 grey; tgacheck
0 failures, all 32-bit pow2 (50 textures); quest-log
smoke 29/29; db_smoke qdb / nodb / questie-ui all 0 fails
(includes font, purge, quiet-handler, and cascade tests);
combat_smoke 13/13; qol_smoke 24/24; group6_smoke 17/17;
extras_smoke 42/42 (five new 2.0.0-beta.3 tests);
e2e_beta 21/21; vs_smoke modern 22/22, legacy 22/22,
bare 5/5; mm_smoke classic 23/23, modern 23/23, bare 6/6,
none 6/6. Real-QuestieDB general sweep as above, all rates
at 0. Zip: `/workspace/wow-addon/dist/QuestingGate-2.0.0-beta.3-forever.zip`, 87 files, 1,238,865 bytes, SHA256 `a2333881b9b806889804f764c3b0e29bde148511c75666310071905cfa667973`. Backup: `/workspace/wow-addon/backups/QuestingGate-2.0.0-beta.3/` (87 files, same tree). The 2.0.0-beta.2 zip (SHA256
`a7742a89ef0c3f88e9bfaa7ca8c1b2ca51ea2581698cd74659aa944ccf926945`),
the 2.0.0-beta zip (SHA256
`2827deef1fbf12ca12942e878681ccc9fbc79d5b2c46c0b484dfb2e58430a324`),
and 1.7.4 remain for rollback. QuestieDB, RareScanner,
Social Diary, and `ref-questie` are not in the zip.

WHAT'S NEW IN 2.0.0-beta.2

This is a follow-up seal of the 2.0.0-beta product. The
previous zip and backup are kept for rollback. Close the
game completely and restart it after installing (not just
/reload).

Buddies, not replacements:

- RareScanner: we no longer draw rares or treasures with
  our own art, and we never read RareScanner's internal
  tables to redraw them. We never hook, hide, restyle, or
  move RareScanner's frames, pins, alerts, or minimap
  icons. Our quest-log map is a custom canvas, not a
  MapCanvas, so we cannot safely register RareScanner's
  own pin template on it. A "Game map" button (next to
  the coordinates) and Shift+M open the game's world map,
  where RareScanner's own pins show as usual. Shift+M
  uses the existing toggle hook and never takes over the
  key binding. RareScanner's alerts and minimap icons
  work as they do without us.

- Social Diary: we never hook, hide, delay, or alter its
  frames or events, and we never read or write
  SocialDiaryDB. The delayed decline-popup hide was
  removed. Social Diary logs duels from the DUEL_REQUESTED
  event itself (and trades from TRADE_SHOW), not from the
  popup, so a delay was not needed for it to record them.
  We still never UnregisterEvent, so Social Diary records
  everything it normally records. "My Journey" defaults
  OFF, because Social Diary already journals people met,
  quests turned in, level-ups, and the road. What stayed,
  and why: optional notes (Social Diary does not offer
  our free-form notes), and "Open Social Diary", which
  only runs Social Diary's public /sd slash. Journey
  recording is still there if you turn the switch on and
  do not use Social Diary.

Eligibility is general, for whoever is playing, not for
one character or a named list of quests:

- Race and class checks now use the game's file token
  (the second value from UnitRace and UnitClass). A Lua
  "and" had been dropping that token, so every Alliance
  character was shown every Alliance-race quest, and
  every class-restricted quest was hidden from everyone,
  including that class.
- Forever race masks that use bits 32 and 33 go through
  a 53-bit-safe AND, never the client's 32-bit bit library.
- A quest is hidden once its next-in-chain quest is in
  the log or complete. That comes from the database field
  and applies generally, not to named quests.

Verified against Scott's local QuestieDB 1.0.15 (Forever
baked, 5,768 quests). The sweep is general: 40 race and
class combinations, both factions, levels 1, 5, 10, 15,
20, 30, 40, 50 and 60, and three completed-quest histories
(none, typical for that level and closed under
prerequisites, and a random prerequisite-consistent
subset). No SavedVariables for a live character were on
the machine; histories are synthetic. Named zones appear
only as sample map ids, never as special cases.

- Startup with the real database: zero Lua errors, zero
  "failed to start".
- Eligibility: 0 mismatches / 6,229,440 (1,080 profiles).
- Every spawn converted to the correct uiMap (Classic
  zones, battlegrounds, dungeons, and Forever's additional
  zones) and stayed inside 0-1. 0 unconverted area ids,
  0 out-of-range coordinates (53,983 spots across 53 maps).
- Available "!" marks: 0 mismatches / 102,634 across 100
  profiles.
- Turn-in and objective marks on 30 random generated
  logs: 0 missing / 152 turn-ins, 0 missing / 21 objectives.

QA (official pass, 2026-11-12, America/Los_Angeles):
luacheck 31/31; luacolors 196 checked, 0 grey; tgacheck
0 failures, all 32-bit pow2 (50 textures); quest-log
smoke 29/29; db_smoke qdb / nodb / questie-ui all 0 fails
(includes a race-and-class token test); combat_smoke
13/13; qol_smoke 24/24; group6_smoke 17/17; extras_smoke
37/37; e2e_beta 21/21; vs_smoke modern 22/22, legacy 22/22,
bare 5/5; mm_smoke classic 23/23, modern 23/23, bare 6/6,
none 6/6. Real-QuestieDB general sweep as above, all rates
at 0. Zip: `/workspace/wow-addon/dist/QuestingGate-2.0.0-beta.2-forever.zip`, 87 files, 1,233,663 bytes, SHA256 `a7742a89ef0c3f88e9bfaa7ca8c1b2ca51ea2581698cd74659aa944ccf926945`. Backup: `/workspace/wow-addon/backups/QuestingGate-2.0.0-beta.2/` (87 files, same tree). The 2.0.0-beta zip (SHA256 `2827deef1fbf12ca12942e878681ccc9fbc79d5b2c46c0b484dfb2e58430a324`) and `/workspace/wow-addon/backups/QuestingGate-2.0.0-beta/` are unchanged. Earlier 1.7.x zips and backups are unchanged. QuestieDB, RareScanner, Social Diary, and `ref-questie` are not in the zip.

The first 2.0.0-beta zip and backup are unchanged for
rollback: /workspace/wow-addon/dist/QuestingGate-2.0.0-beta-forever.zip
(SHA256 2827deef1fbf12ca12942e878681ccc9fbc79d5b2c46c0b484dfb2e58430a324)
and /workspace/wow-addon/backups/QuestingGate-2.0.0-beta/.
QuestieDB, RareScanner, and Social Diary are not in this zip.

WHAT'S NEW IN 2.0.0-beta

(The 2.0.0-beta.2 seal above supersedes the RareScanner
redraw, the Social Diary popup delay, and the My Journey
default described here. The first zip is kept for rollback.)

This is a complete beta of the whole product, not a one-or-two-
feature patch. Close the game completely and restart it after
installing (not just /reload). Intermediate 1.7.5 / 1.7.6
checkpoints were not released; everything from those passes is
in this beta.

What's new:

- L and M both open our quest log and map. A second press of
  either key closes ours and leaves nothing of the game's
  "Map & Quest Log" open. In combat we fade the window and
  ignore clicks, then close for real when combat ends. We
  still never take over the key bindings, never replace the
  game's toggle functions, and never hide windows during
  combat.

- If one part of the addon fails to start, the rest still
  come up, and the red chat line names the part that failed.
  Texture and font calls are guarded so a missing picture
  cannot stop the login.

- RareScanner marks on our map (the one L and M open) use
  the correct coordinates, look different from our quest
  marks, and show the rare's name on hover. RareScanner's
  own filters are honoured. We never move or restyle
  RareScanner's icons on the minimap or on the game's
  world map.

- Data source (Settings, or /qg source): Auto (the default)
  uses the Questie database when it is installed and fills
  gaps from what you have recorded; "Our data only" never
  touches that database; "Questie database" prefers it and
  still falls back to your recordings. The addon starts
  cleanly with no Questie database at all. We still never
  copy Questie data. Coverage grows as you play. /qg data
  shows the current choice.

- Optional extras, each with its own switch, all off by
  default unless noted: instant quest text (turns the game's
  own setting on or off, it does not replace it); auto-
  resurrect; battleground release; accept a summon; easier
  deleting of items; train-all (/qg trainall); collect mail
  (/qg mail); Wowhead links (/qg wowhead); chat timestamps,
  copy, and recent chat (/qg copychat); mute other players'
  Questie chat; party-member quest progress; daily-quest
  sharing; lead-in warnings; developer IDs; a language
  picker; Season of Discovery marks from your own recordings
  only; DBM marks when that addon offers a public list;
  a longer mute list that never touches music or weather;
  weapon-master helpers; tracker text using the game's
  fonts; per-quest map-pin colors (low-level quests stay
  the usual grey); sell-junk exceptions (/qg nosell, the
  list starts empty); and settings profiles (/qg profile,
  the command is always there, it does not change how
  anything looks until you save and load a profile).

- Child-zone projection on the map only applies to zones
  that actually sit inside the map you are looking at,
  so Stormwind marks no longer appear on Westfall.

What we did not build, and why (we improve, we don't
replace what the game or your other addons already do):

- Vendor sell prices on tooltips — Classic already shows them.
- Class-colored portraits — would restyle the game's unit frames.
- Unlocking or moving the game's world map — M already opens ours.
- A second unexplored-area tint — the game has fog of war, and
  we already have "Reveal unexplored map areas."
- Battleground minimap extras — the game already has that map.
- The vendor window stays the game's own (as of 1.7.1).
- We do not copy Questie's QuestieTrace collector; we already
  record what you play, without the combat log.
- We do not add Questie's quest-count emote.

The LITA look still applies only to the quest log (with its
map and details), the on-screen tracker, and the minimap,
plus our own Settings and Browse windows.

Beta test checklist (grouped; a full restart, not /reload):

Login and safety
- No blocked-action popup, no gold debug lines. If a red
  Questing Gate line appears, /qg errors and a screenshot
  are enough.
- After a forced error in one module, the rest of the addon
  still comes up.

Quest log and map (L and M)
- L opens only ours; a second L closes everything, with
  nothing of Blizzard left open. Same for M.
- In combat: the window fades and ignores clicks, then
  closes for real when combat ends.
- One gold frame, tight marks, our player arrow, no leftover
  rings.
- Click a single "!" and a numbered "!" in Stormwind: details
  filled; Back returns to the list.
- Stormwind and Westfall: one "!" per giver, at the right
  place; no Stormwind marks on the Westfall map.
- Optional size sliders and look switches default so the
  map looks as it did in 1.7.3. Per-quest colors default off.

RareScanner and Social Diary
- With RareScanner on: its alerts and minimap icons look
  and sit as they always did. We do not draw RareScanner
  marks on our quest-log map. Use the "Game map" button
  or Shift+M to open the game's world map, where
  RareScanner's own pins appear.
- A declined duel or invite still appears in Social Diary
  (it logs from the event itself; we no longer delay the
  popup). We never write SocialDiaryDB.
- My Journey was removed in 2.0.0-beta.4. Social Diary
  is the journal, if you have it (/sd). We never write
  SocialDiaryDB.
- Compatibility: "Let other addons handle duels and
  invites" still hands those answers back if you want.

Data
- With the Questie database off or missing: the addon starts,
  recorded marks still show, no red errors. /qg source cycles
  the three modes. /qg data names the current one. A giver
  you recorded that the Questie database lacks still appears
  when that database is installed.

Tracker, vendor, social, services
- Tracker hides in combat and comes back; TomTom right-click
  still works; minimap button still opens the log / settings.
- Vendor window is the game's own. Auto-sell and auto-repair
  still work; /qg nosell holds an item back.
- Block duels and invites still work (already confirmed).
- Services: turn one category on, confirm it is not mixed
  into the "!" marks.

Optional extras
- Leave them off for a first pass, then turn on only the
  ones you want. Instant quest text should flip the game's
  own setting. Profiles: /qg profile save test, change a
  switch, /qg profile load test, confirm it restored.

Settings
- The window scrolls at your scale; native option font sizes;
  the last row is reachable.

- QA (one official pass, 2026-11-12 7:51 AM PT): luacheck
  31/31; luacolors 199 checked, 0 grey; tgacheck 0 failures,
  all 32-bit pow2 (50 textures); quest-log smoke 29/29;
  db_smoke qdb / nodb / questie-ui all 0 fails; combat_smoke
  13/13; qol_smoke 24/24; group6_smoke 17/17; extras_smoke
  37/37; e2e_beta 21/21; vs_smoke modern 22/22, legacy 22/22,
  bare 5/5; mm_smoke classic 23/23, modern 23/23, bare 6/6,
  none 6/6.
- Zip and SHA256 are recorded in the art-direction log and
  the 2.0.0-beta seal notes after packaging. Backup:
  /workspace/wow-addon/backups/QuestingGate-2.0.0-beta/.
  Earlier 1.7.x zips and backups are unchanged.

WHAT'S NEW IN 1.7.4

A feature pass after 1.7.3, which is already installed. Close the
game completely and restart it after installing (not just /reload).

This build finishes every remaining item from the requirements list
that can be done without an in-game test. A few things were already
built in 1.7.0-1.7.3 and are just marked done; the new work is below.
Items we were told not to build unless you ask (and the final
switch-off of the Questie database) were left alone.

What's new:

- Map icon look, per type (in Settings, under Size). You can change
  the size of available "!" marks, turn-in "?" marks, objective
  spawn dots, and minimap icons separately. There is also an optional
  cap on how many marks a map can show (off by default). Three more
  switches, all off by default so the map looks the same as 1.7.3:
  hide marks on a continent map (Eastern Kingdoms, Kalimdor);
  fade marks that sit on top of your player arrow; and hide marks
  in unexplored areas (does nothing if "Reveal unexplored areas" is
  on, or if the game does not tell us what is explored). The global
  size, glow, and fade sliders are still there. There are no
  per-quest colors.

- RareScanner marks on our quest-log map: we now also read a few
  more of RareScanner's public lists, and we can copy the position
  of its pins on the game's world map without moving those pins
  off it. Our art, never theirs. The Compatibility switch is still
  there; off means they stay on the M map and our minimap.

- If Social Diary is installed, we wait a moment before hiding a
  declined duel or invite popup, so Social Diary can log it. We
  still never cancel the game event. "Let other addons handle
  duels and invites" is still the switch that hands the whole
  piece back.

- A finished Forever API pass: remaining quest-log calls that
  could throw a red error if a method was missing now go through
  the same safe helpers as 1.7.3. A short note of what differs
  and what we fall back to is in the review folder.

- Recorded item drops are now used as a second source (a drop you
  recorded that the Questie database lacks will show). We still
  never copy Questie data, and we still do not claim independence
  from that database.

- Settings still scrolls. The new sliders are in that scroll, so
  they cannot hang off the bottom. Native option font sizes.

The LITA look still applies only to the quest log (with its map
and details), the on-screen tracker, and the minimap. The vendor
window stays the game's own.

What still needs you in game (a full restart, not /reload):

- Login: no blocked-action popup; if a red line appears, /qg errors
  and a screenshot are enough.
- Click a single "!" and a numbered "!" in Stormwind: details filled.
- Stormwind / Westfall marks next to Questie's, if you briefly
  turn Questie's UI back on for a compare.
- The map looks right (one frame, tight marks, no leftover rings).
- A giver or spawn you recorded that Questie lacks appears.
- RareScanner icons on our quest-log map and on the minimap, with
  Social Diary still logging a declined duel, both addons on.
- Settings at your scale: the last slider (map icon cap) is
  reachable by scrolling.
- L opens only our log; M is the game's map.
- Services: turn one category on, confirm it is not mixed into
  the "!" marks.

- QA (one official pass, 2026-11-12 6:59 AM PT, log
  `/tmp/qa_174_official.txt`): luacheck 30/30; luacolors 195
  checked, 0 grey; tgacheck 0 failures, all 32-bit pow2 (50
  textures); quest-log smoke 29/29; db_smoke qdb / nodb /
  questie-ui all 0 fails; combat_smoke 13/13; qol_smoke 24/24;
  group6_smoke 17/17; extras_smoke 30/30; vs_smoke modern 22/22,
  legacy 22/22, bare 5/5; mm_smoke classic 23/23, modern 23/23,
  bare 6/6, none 6/6.
- Zip: `/workspace/wow-addon/dist/QuestingGate-1.7.4-forever.zip`, 86 files, 1,216,587 bytes, SHA256 `740b63254f655d4cf4fd6717e1e83879a81f1d8ff4a0c1977797926148f298d8`. Backup: `/workspace/wow-addon/backups/QuestingGate-1.7.4/`. The 1.7.3 zip and backup are unchanged.

WHAT'S NEW IN 1.7.3

A fix after 1.7.2. Close the game completely and restart it after
installing (not just /reload).

Scott reported that the icons on the map were wonky, that it was
"like the database isn't syncing right," and that there were red
errors at load. There were no new screenshots (he had gone to
sleep), so this is a code and data audit against the last
Stormwind quest-log map we have, plus tests for known Stormwind
and Westfall quest givers.

What was wonky, and what changed:

- Two sets of marks were drawing on the same spots. Our map icons
  drew the "!" and "?", and a second layer also drew the game's
  marks as empty gold target rings (and a second "?"). When the
  quest database is ready, only our marks are drawn.

- A gold glow around every pin was still on at the old 70%
  default (and on any saved 70% from an earlier build). Glow is
  now off by default. A one-time migration turns that exact old
  70% default off, and also turns walking-route rings off if they
  were left on from an earlier build. The glow slider is still
  there if you want it.

- Spawn dots were a blue center inside a thick gold hollow ring.
  They are now a tight gold bead with a dark rim.

- The player arrow used a game texture that is often missing,
  padded, or off-center on Forever, and that showed a red
  "texture not found" at load. It is now our own gold chevron.

- Pin sizes are consistent (20 px "!", 22 px "?", 10 px spawn,
  16 px on the minimap), always square, and snapped to the pixel.
  Nearby different quest givers are nudged a few pixels apart
  so they don't sit on top of each other; different NPCs are
  still never merged. A leftover cluster-blob path now uses a
  numbered "!" instead.

- Database: Questie coordinates in 0-100, already 0-1, and
  named {x=, y=} tables all convert correctly. If the Questie
  zone table misses a zone, a public Classic area-to-map
  fallback is used (Stormwind 1519 to 1453, Westfall 40 to 1436,
  and the other vanilla zones), so pins land on the right map.
  Recorded places still fill gaps and do not duplicate a
  Questie spawn at the same spot. Tests assert Farmer Saldean,
  Gryan Stoutmantle and Scout Galiaan in Westfall, and Baros
  Alexston, Grimand Elmore and Woo Ping in Stormwind, land at
  their correct coordinates, and that Stormwind givers never
  appear on the Westfall map.

- Accepting a quest drops its "!" once it is in the log;
  turning it in caches completion immediately so it does not
  come back. Level-up, zone change, and a quest leaving the
  log also refresh the marks.

- In-log, complete, and flagged-complete checks go through
  Forever-safe helpers (the modern API, then the Classic
  functions), so a missing C_QuestLog.IsComplete no longer
  throws a red error at load.

- Lua errors from this addon's files, and our own "failed
  to start" notes, are now saved (message, stack, version,
  time) and can be listed with /qg errors. Other addons'
  errors are never saved and never swallowed — we always
  call the previous error handler.

The LITA look still applies only to the quest log (with its
map and details), the on-screen tracker, and the minimap.

- QA (one official pass, 2026-11-11 11:50 PM PT, log
  `/tmp/qa_173_official.txt`): luacheck 30/30; luacolors 194
  checked, 0 grey; tgacheck 0 failures, all 32-bit pow2 (50
  textures, including the new player_arrow); quest-log smoke
  29/29; db_smoke qdb / nodb / questie-ui all 0 fails (includes
  Stormwind and Westfall coordinate tests, and error-capture
  tests); combat_smoke 13/13; qol_smoke 24/24; group6_smoke
  17/17; extras_smoke 23/23; vs_smoke modern 22/22, legacy
  22/22, bare 5/5; mm_smoke classic 23/23, modern 23/23, bare
  6/6, none 6/6.
- Zip: `/workspace/wow-addon/dist/QuestingGate-1.7.3-forever.zip`, 86 files, 1,211,631 bytes, SHA256 `b177787ebdc7359fb7e1c7902254ec6b609562a0705c246a8d0f8fa1a8806055`. Backup: `/workspace/wow-addon/backups/QuestingGate-1.7.3/`. The 1.7.2 zip and backup are unchanged.

WHAT'S NEW IN 1.7.2

A fix after 1.7.1. Close the game completely and restart it after
installing (not just /reload).

Scott reported that pressing L opened both our Quest Log and
Blizzard's "Map & Quest Log" window behind it. Previously that
Blizzard window only flashed briefly; on Forever it stayed open.

On Forever (and modern retail), the L key does not open a separate
quest-log frame. It opens the combined Map & Quest Log — the same
WorldMapFrame the game uses for the map, with the quest log as a
side panel. We were only fading the side panel, so the window itself
stayed on screen behind ours.

Pressing L now closes that Blizzard window (out of combat; in combat
it fades until combat ends) and shows only our Quest Log. Pressing
L again closes ours and does not leave Blizzard's window behind.
The M key still opens the game's world map normally and does not
open our log. We still do not replace the game's L-key function,
and we still do not steal the key with a binding override.

- QA (one official pass): luacheck 30/30; luacolors 190 checked, 0 grey; tgacheck 0 failures, all 32-bit pow2 (49 textures); quest-log smoke 29/29 (includes Forever combined Map & Quest Log: L shows only ours, second L closes ours without leaving Blizzard open, M shows only Blizzard's map and does not open ours); db_smoke qdb / nodb / questie-ui all 0 fails; combat_smoke 13/13 (ToggleQuestLog is still the original; no SetOverrideBindingClick); qol_smoke 24/24; group6_smoke 17/17; extras_smoke 23/23; vs_smoke modern 22/22, legacy 22/22, bare 5/5; mm_smoke classic 23/23, modern 23/23, bare 6/6, none 6/6.
- Zip: `/workspace/wow-addon/dist/QuestingGate-1.7.2-forever.zip`, 85 files, 1,204,279 bytes, SHA256 `11738485919107d2faf5deb9402492f470936cfd8503565cb52595ec5ab24992`. Backup: `/workspace/wow-addon/backups/QuestingGate-1.7.2/`.

WHAT'S NEW IN 1.7.1

A focused look-scope fix after 1.7.0. Close the game completely and
restart it after installing (not just /reload).

Scott reported that our gold-and-black frame was showing on more than
the intended screens: in Stormwind, the warlock demon trainer Spackle
Thornberry's grimoire used our vendor look, and a bag window (Bagnon)
also appeared gold-and-black.

The grimoire is the game's merchant window (MerchantFrame). In Classic,
demon trainers sell spells through that same window, so our vendor
reskin — which was on by default since 1.6.0 — was drawing around it
on purpose. That is more than Scott wants for now.

The rule, for now: our look applies only to the quest log (with its
map and details), the on-screen quest tracker, and the minimap. Our
own settings window may keep the look, because it is our frame. The
vendor window is 100% stock. Auto-sell and auto-repair still work;
they just do not change how the window looks. The vendor reskin code
is still in the addon, behind an internal switch that is off and is
not shown in Settings, so it can come back later. Anyone who had
"LITA vendor window" on in 1.6 or 1.7.0 will have it turned off
automatically.

An audit of every reskin hook found no code that styles Bagnon, bag
frames, trainers, gossip windows, tooltips, popups, or other addons'
windows. We do not hook a shared Blizzard template or change shared
fonts. The only window we were restyling besides our own (and the
minimap) was MerchantFrame, which includes those Classic grimoires.

- QA (one official pass): luacheck 30/30; luacolors 190 checked, 0 grey; tgacheck 0 failures, all 32-bit pow2 (49 textures); quest-log smoke 28/28; db_smoke qdb / nodb / questie-ui all 0 fails; combat_smoke 13/13; qol_smoke 24/24; group6_smoke 17/17 (merchant window stays stock by default; the reskin still works if the internal flag is turned back on, and restores; Settings does not offer "LITA vendor window"); extras_smoke 23/23; vs_smoke modern 22/22, legacy 22/22, bare 5/5; mm_smoke classic 23/23, modern 23/23, bare 6/6, none 6/6.
- Zip: `/workspace/wow-addon/dist/QuestingGate-1.7.1-forever.zip`, 85 files, 1,202,827 bytes, SHA256 `03bc9a3cf5bd0e7afd30b35c7bf57db20c9110a1d36a35d7cc01730adee63a19`. Backup: `/workspace/wow-addon/backups/QuestingGate-1.7.1/`. The 1.7.0 backup is unchanged.

WHAT'S NEW IN 1.7.0

A feature build after 1.6.4, covering the requirements audit. Close the
game completely and restart it after installing (not just /reload),
especially if you have not fully restarted since before 1.6.4.

- Numbered "!" marks. When one quest giver has several available quests,
  the number on the mark is how many distinct quests that giver offers
  (not how many spawn points). Click the mark to open details, which
  lists every quest so you can read each one. The tooltip lists the
  quest names and says "Click to see all of them." It no longer says
  "Click to open this quest, if you have it."

- Nearby NPCs stay separate. Two different quest givers standing close
  together are two marks, never merged into one. The same quest offered
  by two nearby givers is two marks, each numbered 1.

- Who can take the quest. Available "!" marks now honor required
  reputation (minimum and maximum standing), profession skill, required
  source items, hidden and breadcrumb quests, and whether the NPC is
  friendly to your faction, when the database has that information. If
  your reputation standing cannot be read, the quest stays visible. If
  we listed your professions and the required skill is missing, the
  quest is hidden.

- Your recorded places are a real second source. A quest the Questie
  database does not have still gets a pin and details if you have
  recorded it (accepting a quest stores the name and level, and the
  giver). The two sources are merged; we never copy Questie data into
  our store, and we never write our data into Questie. Settings has a
  "Data source" line that says which is in use and how many quests each
  has, and a "Use our own data only (test)" switch that is off by
  default. Turning that on hides Questie-only quests and keeps yours;
  turning it off does not delete anything you recorded. /qg data also
  reports this.

- Available-quest details are never a blank page. If the database has
  no full text, you still see the title (or "Quest <id>"), "Available,
  not in your log.", and "Full text isn't in the database." The Back
  button still returns to the list. If the modern quest-log API is
  empty, the list falls back to the classic title API so your in-log
  quests still appear.

- RareScanner marks on our quest-log map. Rares from the game and from
  RareScanner (when it is installed) appear on our quest-log map as
  our own marks — we never take over RareScanner's frames. A
  Compatibility setting, "RareScanner marks on our quest-log map",
  turns this off if you would rather see them only on the M map and
  the minimap.

- Clash fallbacks. Compatibility also has "Let other addons handle
  duels and invites": that turns off our duel, invite, trade and
  guild-invite answers so Social Diary or another addon can take them.
  We never unregister those game events, so Social Diary can still
  log them even when we are the one answering.

- Block trade requests and block guild invites: optional, both off
  by default.

- Services menu. Alongside flight masters, innkeepers, mailboxes,
  trainers, vendors and meeting stones, you can now turn on Bankers,
  Auctioneers, Stable masters, Spirit healers, Battlemasters, Repair,
  Food, Reagents and Ammo. All of those new categories are off by
  default. They use the game's own tracking icons.

- Hide untracked quest marks: optional, off by default. Hides
  objective marks for quests you are not tracking; available and
  turn-in marks still show.

- Settings window scrolls if the list is longer than your screen, so
  new rows are not cut off.

- Forever client guard. A safety layer probes client APIs and wraps
  features that might be restricted. If something the client forbids
  cannot start, that feature fails softly with one red chat note and
  the rest of the addon keeps going — never a blank screen. Please
  send any red line you see.

- QA (one official pass): luacheck 30/30; luacolors 190 checked, 0 grey; tgacheck 0 failures, all 32-bit pow2 (49 textures); quest-log smoke 28/28 (in-log list and "[12] Testing the Wells" details still render; list is not emptied by a GetNumQuestLogEntries count that returns two values); db_smoke qdb / nodb / questie-ui all 0 fails (qdb includes: eligibility hides unqualified "!" marks; a recorded quest QuestieDB lacks still gets a pin while QuestieDB is installed; "Use our own data only" hides QuestieDB-only quests and keeps recorded ones; numbered available details list "Pies for Saldean" and "A Scout's Report"; unknown id 99999 is a stub, never a blank page; RareScanner-style pins on the quest-log map; Use("none") then back; different nearby NPCs stay two marks); combat_smoke 13/13; qol_smoke 24/24; group6_smoke 15/15; extras_smoke 23/23; vs_smoke modern 22/22, legacy 22/22, bare 5/5; mm_smoke classic 23/23, modern 23/23, bare 6/6, none 6/6.
- Zip: `/workspace/wow-addon/dist/QuestingGate-1.7.0-forever.zip`, 85 files, 1,201,452 bytes, SHA256 `11dc46a9c9c88020fafaa12c070e5096fe0cb142a31f592b9f3f14958189d1f3`. Backup: `/workspace/wow-addon/backups/QuestingGate-1.7.0/`.

WHAT'S NEW IN 1.6.4

Fixes after 1.6.3 went in-game. The blocked-action popup was still appearing
immediately on login. The 1.6.3 debug line finally named it:

    Questing Gate blocked action: ADDON_ACTION_FORBIDDEN
      (func=Frame:RegisterEvent()) addon=QuestingGate
      InCombatLockdown=false

The Forever client (Interface 16001) forbids addons from registering
COMBAT_LOG_EVENT_UNFILTERED — even out of combat, and even though the event
name is "valid". Wrapping RegisterEvent in pcall does not stop the popup;
the only fix is never to call RegisterEvent for that event at all.

- Combat log removed. The recorder no longer registers
  COMBAT_LOG_EVENT_UNFILTERED (or any COMBAT_LOG* event). Kill tracking
  now uses LOOT_READY plus GetLootSourceInfo (the loot window's source
  GUID), with QUEST_WATCH_UPDATE / UNIT_QUEST_LOG_CHANGED when your
  target is already dead, and cheap NAME_PLATE_UNIT_ADDED /
  UPDATE_MOUSEOVER_UNIT / PLAYER_TARGET_CHANGED notes for spawn
  positions. A two-second debounce plus a per-loot-window GUID set
  stops the same kill being counted twice.

- Safe event helper. Every RegisterEvent in the addon goes through one
  helper: it skips any event on a hard denylist (COMBAT_LOG_EVENT_UNFILTERED,
  COMBAT_LOG_EVENT, and any name starting with COMBAT_LOG) and, when the
  API exists, any event C_EventUtils.IsEventValid reports as invalid.
  The helper never calls RegisterEvent for a denied event.

- Debug is quiet unless something is actually blocked. The gold
  "debug: InCombatLockdown=..." chat lines at login are gone; that
  value is still stored silently. You only see a red chat line if
  the client blocks or forbids an action again. If that happens,
  the line names the function — please send it.

- Available-quest details. Clicking a "!" pin on the map correctly
  opened the Details page (the Back button was there) but the page
  itself was blank — only the "Pick a quest from the list or the map."
  placeholder — because details only knew how to render quests already
  in your log. Details now render available quests from the database:
  title and level, required level, the quest giver's name and location
  (click the giver line to mark them on the map), objectives and
  description when the database has them, and a gold "Available, not
  in your log." note. Back still returns to the list. Quests already
  in your log open the same details as before (Track / Share / Abandon
  stay on those).

- Isolated failures. A forbidden action mid-file can abort the rest of
  that file, but it must not leave a blank screen. Event handlers are
  now wrapped so one failure prints a single red chat note and the
  rest of the addon keeps going.

- QA (one official pass): luacheck 29/29; luacolors 186 checked, 0 grey; tgacheck 0 failures, all 32-bit pow2; quest-log smoke 28/28 (in-log details for "[12] Testing the Wells" still render); db_smoke qdb / nodb / questie-ui all 0 fails (qdb includes available-quest details for "Pies for Saldean": title, "Available, not in your log.", giver Farmer Saldean, required level 8; empty placeholder hidden); combat_smoke 13/13; qol_smoke 24/24; group6_smoke 15/15; extras_smoke 23/23 (denylist: COMBAT_LOG* is never registered; IsEventAllowed is false for those and true for QUEST_LOG_UPDATE; LOOT_READY + GetLootSourceInfo records a kill); vs_smoke modern 22/22, legacy 22/22, bare 5/5; mm_smoke classic 23/23, modern 23/23, bare 6/6, none 6/6.
- Zip: `/workspace/wow-addon/dist/QuestingGate-1.6.4-forever.zip`, 84 files, 1,189,530 bytes, SHA256 `aa93d261f10c06e0a11bfe013648049c9427b8d4c408beae929f03882d6329bf`. Backup: `/workspace/wow-addon/backups/QuestingGate-1.6.4/`.

WHAT'S NEW IN 1.6.3

Fixes after 1.6.2 went in-game. The blocked-action popup still appeared
immediately on login. This build removes every remaining way we could
touch Blizzard-only or protected behaviour at load.

- The L key. We no longer replace the global ToggleQuestLog function
  (that taints Blizzard's secure L-key binding, and was the leading
  suspect for the login popup). We now use hooksecurefunc so the
  original always runs, then visually hide Blizzard's quest log
  (fade it out; we never call HideUIPanel) and open ours. You will
  still see Blizzard's log flash briefly. For a completely clean key,
  bind "Toggle Questing Gate log" in Options > Key Bindings > AddOns,
  or use /qg log.

- Quest item buttons. The secure-click buttons now live on their own
  holder attached to the main UI, not on the tracker (which we move
  and fade). They are not created during the login loading screen.
  Any change to them waits until you are in the world and out of
  combat.

- The luxury minimap ring (and the minimap medallion button) sit on
  the main UI and follow the minimap by position. They are no longer
  children of the game's Minimap.

- Camera zoom, tutorial and sound settings are applied one second
  after you enter the world, and only out of combat. We no longer
  unregister events on the game's error-message frame; we just fade
  it.

- If a blocked-action popup still appears, a red "Questing Gate
  blocked action: ..." line is printed in chat immediately, including
  at login, and saved in QuestingGateDB.debugBlocked. Chat will also
  show "debug: PLAYER_LOGIN  InCombatLockdown=true/false" (and the
  same at ADDON_LOADED and PLAYER_ENTERING_WORLD). After a /reload
  or logout, those are in
  WTF/Account/<your account>/SavedVariables/QuestingGate.lua
  under debugBlocked and debugLoginLockdown.

Everything from 1.6.2 is still here. Drop this folder on top of 1.6.2
(or replace it) and reload the UI.

WHAT'S NEW IN 1.6.2

Fixes after 1.6.1 went in-game.

- The Blizzard blocked-action popup could still appear, including right
  at login (not only in combat). The most likely cause was our quest-log
  keybind: we called SetOverrideBindingClick at login, which some
  clients (Forever included) treat as an action only the Blizzard UI may
  take. This build never calls SetOverrideBindingClick or
  ClearOverrideBindings. The L key is hooked through ToggleQuestLog
  instead. We also never RegisterStateDriver / UnregisterStateDriver,
  never SetParent the game's quest tracker, and never SetPoint the
  game's minimap-coordinate text. Minimap quest pins stay on our own
  frames. CVar writes wait until combat ends.

  Temporary debug: if the popup still appears, the blocked function
  name is printed to chat with a "Questing Gate" prefix and saved in
  WTF/Account/<your account>/SavedVariables/QuestingGate.lua under
  QuestingGateDB.debugBlocked (a list of {t, event, addon, func}).
  After a /reload or logout, open that file and look for debugBlocked.

- Vendor window: the NPC name is no longer printed twice (we hide the
  game's title when our plaque is up). The frame has proper margins so
  the ten item slots, page buttons, repair, buyback and money sit inside
  the gold edge. The leftover empty footer box is hidden. Merchant and
  Buyback tabs are drawn in our gold-and-black style and sit on the
  bottom rail. Item buttons are still the game's own, and still work.

- The settings window sits on the HIGH layer, below Blizzard pop-ups,
  so it cannot steal clicks from the blocked-action dialog. The
  Services menu is the same.

- Quest list: opening the log (and opening it again after a /reload)
  shows your quests. The Back button only appears when you are looking
  at a quest's details, never on the list itself.

- Map: the painted world fills our gold frame edge to edge (the game's
  own parchment border is cropped, and there is no empty strip at the
  bottom). Pin glow is a tight, quiet ring and the marks are a little
  smaller. Available-quest "!" marks are still there, and they behave
  like Questie: one "!" per quest giver, only for quests you qualify
  for (level, faction, race, class, prerequisites, not completed, not
  already in your log). A grey "!" for a low-level quest appears only
  if that setting is on. A number on a mark is the count of distinct
  available quests at that same giver or genuinely overlapping spot,
  never a count of spawn points. The "Eastern Kingdoms > Stormwind /
  Click a zone" hint is only on the zone name above the map, not mid-
  map over the pins. Walking-route dots (the small rings along roads)
  are off by default; turn "Walking routes for wandering NPCs" on in
  Settings if you want them. Objective spawn marks still follow their
  own setting.

Everything from 1.6.1 is still here. Drop this folder on top of 1.6.1
(or replace it) and reload the UI.

WHAT'S NEW IN 1.6.1


Combat-safety hotfix. Scott hit a Blizzard popup on 1.6.0 in Westfall
(Alexston Farmstead, wolves nearby) that said QuestingGate had been
blocked from an action only available to the Blizzard UI. The most
likely cause was our nameplate and target-portrait quest icons
parenting themselves to the game's protected nameplates and TargetFrame
as combat started. This build:

- Keeps those icons on our own frames and just follows the plate's
  position on the screen. They are never parented to a nameplate.
- Fades the quest tracker in combat (if that setting is on) instead of
  using a secure state driver on a frame that holds quest-item buttons.
- Defers any layout of protected frames until combat ends.
- Never replaces the game's pop-up or frame functions; it only hooks
  them safely.

Everything from 1.6.0 is still here. If you already have 1.6.0, drop
this folder on top of it (or replace it) and reload the UI.

WHAT'S NEW IN 1.6.0


Extras and polish (each has its own switch).

- Quest progress and completion sounds (on): plays the game's own quest
  sounds when you accept a quest, finish an objective, or complete one.
  Off: silence. We use stock sound kits only; nothing is bundled.
- Party chat for quest progress (off): when you're in a party (not a raid),
  posts a short message on accept, when an objective actually finishes
  (not every kill), and when you turn a quest in. Throttled so it doesn't spam.
- Map icon look options: sliders for size (100%), glow (70%) and fade (100%).
  Glow is a soft gold ring behind our marks; at 0% the marks look like 1.5.0.
- Questing Gate minimap button (on): a LITA medallion that sits on our
  minimap ring (or the game's minimap if the ring is off). Left-click opens
  the quest log, right-click opens settings. Drag to move it around the
  ring. It starts at the upper-right so it doesn't cover the decorative
  crest at six o'clock. The angle is remembered.
- Send a quest to TomTom, if TomTom is installed: right-click a map mark,
  or right-click Track on a quest's details. Without TomTom, nothing is
  sent and a short chat note tells you so. Shift-right-click a tracker
  row does the same. We never bundle TomTom.
- "My Journey" diary (on): quests you've turned in, levels you've gained,
  zones you've visited, and notes you write. Opens with /qg journey.
  If Social Diary is also loaded, an Open Social Diary button appears.
  Social Diary has no public API for other addons to write to, so we do
  not post into it, and we never record the people you meet.
- LITA x Blizzard vendor window (on): our gold-and-black frame around the
  merchant window. The game's item buttons, repair, buyback, money and
  page buttons stay as they are, and automatic sell/repair still works.
  Off: the game's own vendor look.

WHAT'S NEW IN 1.5.0

Database extras (each has its own switch; all use our swappable data layer —
the Questie database now, a Questing Gate database later. Nothing is copied.)

- Quest icons on nameplates (on) and on the target portrait (on): a small
  ! / ? / objective mark next to NPCs you need. We only add a child icon;
  we never restyle anyone else's nameplates.
- NPC mouse-over: quests they give or take (on): lists the quests an NPC
  starts or finishes, on top of objective progress.
- Quest-type badges (on): a small daily, holiday, PvP, dungeon, item-started
  or repeatable badge on available quest marks. Our own art.
- Only quests in my level range (off): hides available quests outside your
  level range. Off by default, so the map looks the same as 1.4.0.
- Services button on the map (on): flight masters, inns, mailboxes, trainers,
  vendors and meeting stones. Each category starts off, so the map itself
  is unchanged until you tick one. Classified at runtime from public NPC
  flags and object names, plus places you visit (the recorder).
- Next-in-chain on hover (on): hover a quest mark to see the next quest
  in its chain.
- Quest item drop rates (on): your recorded rate first, then a rate from
  the database if that module is available at runtime. We never copy drop
  tables into the addon. Until you loot a needed item (or a rate is
  exposed), no number is shown.
- Quest icons in NPC chat (on): our ! and ? next to quest titles in gossip
  and quest-greeting windows.
- Search any quest, NPC or item (on) and a zone quest browser (on): the
  Browse window (/qg browse, or the Browse button on the quest log). Click
  a result to show it on the quest-log map.
- Clickable quest links in chat (on): click a quest link to open it on
  our map.
- Separate auto-accept switches: dungeon (on), PvP (off), event and holiday
  (on). PvP stays off so quests that flag you for PvP are still left for
  you to accept, same as 1.4.0.
- Walking routes for wandering NPCs (on): a gold dotted path on the map
  for wandering NPCs that a quest in your log needs, from the database
  and from routes you record yourself.

The recorder (on by default) now also remembers quest-item drop counts,
service NPCs you talk to, and walking points of needed targets.

WHAT'S NEW IN 1.4.0

World quality-of-life (each has its own switch in Settings)
- Hide red error messages (on): hides floating text like "Not enough mana".
- Faster auto-loot (on): when auto-loot is on, every item is taken at once.
- Max camera zoom-out (on): lets you zoom out as far as the game allows.
- Skip tutorials and tip pop-ups (on): hides tutorial boxes. Real confirmations
  still show.
- Hide action-bar gryphons (off): hides the decorative gryphons on the main
  action bar. Off by default, because it changes the game's look.
- Mute annoying sounds (off): mutes error speech ("I can't do that yet").
  Off by default. Weather and music are left alone.

Quest-log map
- Cursor coordinates (on): the coordinates under your mouse, next to your own.
- Zone level ranges (on): recommended levels, for example Westfall (10-20).
  This is our own table, not copied from anyone else. Forever-only zones
  show no range until we know them.
- Reveal unexplored map areas (on): the whole map is visible. Turn this off
  to dim places you have not visited, using the game's own exploration data.
- Fade the map while moving (on): the quest-log map goes see-through while
  you walk or ride.

Tracker
- Hide the tracker in combat (on): hides it while you fight (the game will
  not let us shrink a frame with item buttons mid-fight); it comes back
  when combat ends.
- Fold the tracker in dungeons (on): shrinks to the title bar in a dungeon
  or raid. Click +/- to unfold it for that visit.
- Auto-track new quests (on): newly accepted quests appear on the tracker.
- Fold finished quests (on): shows only "Ready to turn in", not the long text.
- Timed-quest countdown (on): a countdown on quests with a time limit.
- Tracker sorting: a Settings button cycles zone (default), level, distance
  and finished-first.
- Tracker hover tooltip (on): hover a quest for its objectives and more detail.

Social
- Decline quests shared by strangers (off): same idea as blocking invites.
- Decline quests shared in battlegrounds (on).

Also in this build
- Map pin glow: the dark square behind "!" and "?" marks is gone. The glow
  now has a clean transparent edge.
- Zone mapping: the 1.3.0 QuestieDB zone-table reader was already correct
  (including Westfall and Elwynn). This build adds a fallback parser if
  the client blocks loadstring.

WHAT'S NEW IN 1.3.0

Map marks (each has its own switch in Settings > Map icons)
- Available quest marks (on): a gold "!" on the quest-log map and the minimap
  wherever you can pick up a quest. Gray low-level ones stay hidden unless you
  turn on "Show gray low-level available quests".
- All objective locations (on): every known spot for the mobs, items and objects
  your tracked quests need, not just the single mark the game gives.
- Quest icons on the minimap (on): the same marks as you ride around.
- Turn-in marks (on): where to hand in, even when the game itself doesn't mark it.
- Merge crowded marks (on): nearby marks combine into one so the map stays
  readable. Other add-ons' marks (for example RareScanner) are never merged.
- Quest info on mouse-over (on): hover a mob, item or object to see the quest
  and your progress ("3/15").
- These marks need the Questie database add-on. If it isn't installed, every
  other Questing Gate feature still works as before, and marks appear for
  places you yourself have visited (see below).
- Hide Questie's own marks and tracker (on): only does something if Questie's
  screens are also installed. Does nothing if they aren't (the usual setup).
  Never touches the Questie database.
- Remember places you visit (on): quietly records quest givers, turn-in NPCs
  and objective spots you actually encounter, so Questing Gate can later use
  its own database. It never copies anyone else's data. /qg data shows the
  status.

License note: when the Questie database is installed, Questing Gate reads it
at runtime. It is an optional, separate add-on and is not bundled here.

WHAT'S NEW IN 1.2.0

Vendor (each has its own switch in Settings > Vendor)
- Sell junk automatically (on): grey-quality items are sold when you open a
  vendor, and chat tells you how many and the gold earned.
- Repair automatically (on): repairs all your gear at vendors who can repair.
- Use guild funds first (on): pays from the guild bank when you're allowed to,
  then your own gold if the bank can't cover it.
- Skip vendor confirmations (on): answers "are you sure?" pop-ups for things you
  just sold or bought at the vendor. Warnings for expensive purchases still show.
- Hold Shift when opening a vendor to do it all yourself.

Social (Settings > Social)
- Block duel requests (off): declines duels (and pet battle duels where the game
  has them) and says so in chat.
- Block invites from strangers (off): declines group invites from anyone who
  isn't a friend or guildmate.
- Accept invites from friends (on): joins groups from your friends and
  Battle.net friends automatically.
- Accept invites from guildmates (off): the same for your guild.
- Works alongside other social addons such as Social Diary.

Settings
- The page in Options > AddOns now fits inside the Options window: game-sized
  text, tighter rows, and everything below the title scrolls in a gold-trimmed
  scroll area. The columns re-flow to the width the Options window gives.

WHAT'S NEW IN 1.1.9

Quest log text
- All quest log text now uses the game's own quest log sizes and fonts: quest
  titles and zone names like the standard quest log, small objective lines,
  the standard quest text font for descriptions, and the standard gold quest
  title font for "Quest Objectives", "Description" and "Rewards". Buttons,
  rows and spacing were scaled down to match.
- In the details page, objectives are the same size as the description, with a
  little space between lines (green with a tick when done).
- Low-level quests still show in WoW's standard grey.

Scrolling
- No more empty gaps. The list scrolls one whole row at a time, so the top
  always starts with a complete row. A row cut by the bottom edge fades out
  softly instead of disappearing. At the end of the list, the last rows show
  in full.
- The details text fades softly at the bottom (and at the top while scrolled)
  instead of being chopped mid-line.

Map pins
- Quests ready to turn in show a big gold "?".
- Quests with objectives to do show a gold target with a white number. The same
  number appears next to that quest in the list, so you can tell which pin is
  which. Hover a pin for the quest name and objectives.

Buttons
- "Zoom Out", "My Zone", "Track all" and "Untrack all" are now exactly the same
  height and font, and sized to their text. Normal zone names like
  "Stormwind City" no longer get cut off.
- A button you can't use (like Share when you're not in a group) turns black
  with dim gold text and no hover glow. Hovering it says "Join a group to share".

Tracker and minimap
- The quest count ("6/40") sits fully inside the tracker's title plaque, mirrored
  with the "-" button on the left.
- Both ends of the coordinates plate under the minimap are now the same
  ornament (one mirrored), so they match exactly.

WHAT'S NEW IN 1.1.8

Text
- Quest descriptions, objectives (log and tracker), the map path ("Eastern Kingdoms")
  and the in-progress "?" are now pure white instead of grey.
- Low-level quests still show in WoW's standard grey, on purpose.

Quest log
- Map pins are our own gold art: a "?" for quests ready to turn in and a separate
  pin for objectives. Hover a pin to see the quest name and its objectives;
  click to open the quest.
- The marble background now has subtle gold veins on pure black.
- The small back arrow above the map is gone. Zoom Out, right-click and My Zone
  already do the same thing.
- The list never shows a row or header cut off at the bottom; a row appears only
  when it fits completely.
- "Track all" / "Untrack all" buttons are the same size and style as the toolbar buttons.
- New gold-trimmed scrollbar with a jewelled handle.

Tracker
- Tracked quests are listed in the same order as the quest log.
- The "-" collapse button and the "6/40" count now sit centred inside the
  title plaque, evenly spaced from each end.

Minimap
- The top zone/clock bar is glossy black with a gold trim. The zone name keeps
  the game's own colour (green, red, gold for PvP status).
- The calendar button has a black-and-gold skin with today's date; it still
  opens the calendar.
- The coordinates sit on a bigger gold plaque that matches the tracker title,
  in white bold numbers.
- The bottom medallion now sits on a gold clasp seated on the ring.

WHAT'S NEW IN 1.1.7
- Fixed: your coordinates showed twice under the minimap. The extra plain
  white line was the game's own built-in coordinates. While our gold
  coordinates plate is on, the game's line is now hidden. Turn "Minimap
  coordinates" off and the game's own line comes back, moved just under the
  medallion so nothing overlaps. Turn "Luxury minimap" off and it goes back
  exactly where the game put it.
- The coordinates plate now sits fully below the LITA medallion with a small
  gap, instead of tucking under it.

WHAT'S NEW IN 1.1.6
- New luxury minimap: a gold-and-black LITA ring around the game's own map,
  with sapphire, ruby and amethyst jewels, a gold "N" north marker (it turns
  with the map if you use Rotate Minimap), the LITA medallion at the bottom,
  a gold-trimmed black name plate on top with white text, gold-and-black
  zoom and tracking buttons, a gold rim round the day/night button, and a
  small plate under the map with your coordinates in white.
- Don't like it? Settings > "Luxury minimap" turns it off and puts the
  game's own minimap back instantly (or type /qg minimap off). The
  coordinates plate has its own switch too.
- Quest log: the search box now just says "Search quests", so it's never
  cut off.
- Quest log: the bottom of the quest list now fades softly into the black
  instead of a half-cut zone header poking under the gold border, and you
  can scroll the last quest fully clear of the fade.

WHAT'S NEW IN 1.1.5
- Bigger, easier-to-read quest log: the back arrow, Zoom Out and My Zone buttons, the Filter
  button, the search box and the Back / Track / Share / Abandon buttons are all larger, with
  bigger labels, so the window matches the approved design at normal UI scale.
- Quest names, objectives and zone headers in the list use larger text, with more room per row
  so nothing is cut off. Quest details text is larger too.
- The Track all / Untrack all buttons are bigger, so their gold edge shows clearly.
- The yellow warning triangles next to low-level quests are gone. Low-level quests already show
  in silver; hover a quest to see "Low-level quest".
- Larger, gold scroll arrows and grip. The arrows on the buttons are sharper and pure white.
- The tracker's fold (+/-) button now uses the same gold button as the quest log.

WHAT'S NEW IN 1.1.4
- The quest log has a new "LITA x Blizzard" look: the black marble and gold frame with your
  medallion, and every button rebuilt in the game's own button shape in gold and glossy black
  (Track in midnight blue, Share in royal purple, Abandon in crimson).
- The "Quest list" and "Details" tabs are gone. Click a quest to open it; Back (or right-click,
  or Escape) takes you back to the list.
- The "Full map" and "Zones" buttons are gone (this window is the map). Click the zone name above
  the map to pick another zone.
- Low-level quests and "in progress" markers are now silver instead of grey.

LUXURY QUEST LOG
Press your quest log key (L) or type /qg log to open Questing Gate's quest log: the LITA
black-marble and gold window with a live zone map on the left and the quest list on the right.
The game's Map & Quest Log is left completely stock (M still opens it).
Map: your arrow, the game's quest markers, explored areas, back arrow, Zoom Out and My Zone, with
the zone name on the right (click it for a zone list) and your coordinates underneath. Left-click
to zoom in, right-click to zoom out (hover for tips).
Quest list: search box, one Filter menu (filters + sort), foldable zones with Track all /
Untrack all, the quest count, and a track checkbox per quest.
Details: objectives, description, rewards (best pick starred), money and experience, with Track,
Share and Abandon (click twice). Back, right-click or Escape returns to the list where you left
it; Escape on the list closes the window. Clicking a quest in the tracker opens it here.
The game's own quest log cannot be opened; L, the micro-menu and /qg log always open this window.
