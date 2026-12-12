# Questing Gate 2.1.27 release

WoW Forever 1.60.1. Promoted from 2.1.27-rc.4 with the same gameplay changes. Offline evidence is in `Docs/ReleaseChecks/CHECK-RESULTS.txt`. Scott owns in-game verification. Check minimap clicks, L and M marker clicks and placement, and NPC interaction through confirmed pickup and hand-in. Use `/qg diag` before leaving a stalled NPC.

# Previous hotfix — Questing Gate 2.1.26

Prepared 24 November 2026 (Pacific). Scott reports silent quest-pickup stalls that usually clear after breaking line of sight and retrying. Scott clarifies that the quest page never opens while the NPC appears to talk. Exact NPC, quest and installed version are not yet supplied. No claim of in-game reproduction or resolution.

The pickup path now defers native dialog selection and acceptance by 0.10 seconds, coalesces pending work and checks NPC/quest/phase identity before acting. Native windows are not replaced or hooked. Stale actions are canceled on close, confirmed acceptance, combat, world departure and quest progress/reward pages. Shared-quest blocking retains its previous independent behavior. No blind retry loop is added. Filters remain in effect.

See PICKUP-HOTFIX-NOTES.md and Docs/ReleaseChecks/quest_pickup.lua for the exact scope and game-check plan. Source and focused offline checks cover the timing repair; Scott's case stays open for in-game verification.

# Current development — Questing Gate 2.1.25

23 November 2026. Implemented native-area marker placement for the shared L/M canvas. The addon reads the Forever QuestPOIFrame point-containment API on a separate invisible widget, labels connected coverage, and chooses a covered point nearest the sampled area centroid. It does not use a database spawn average as a native-area center and does not hook or take over the game's own map frame.

The 128×128 sample is an approximation: regions thinner than one grid cell can be missed. A slice permits at most 512 work steps, checks the elapsed budget every eight steps when the client timer is available, and yields between slices. Results and decorated marks are reused until their context changes. Work cancels on a hidden canvas and pauses in combat. Native coverage and the actual client cost are not verified in game. Blue-area centering must not be described as fixed.

Offline evidence: native-area geometry and lifecycle assertions use the production module with the point-query boundary simulated. Scott owns every in-game check, including one centered icon per actual native blue area, visibility, unintended movement and performance. The tracker report remains open until reproduction details arrive.

Earlier entries below retain their stage when written. The release queue records current packaging and CurseForge status.

# Copy review — 2.1.24

Player-facing help and release notes updated on 22 November 2026. This is a wording update; gameplay logic and saved data are unchanged. Existing release ZIPs remain frozen. Scott owns in-game verification.

# Questing Gate — source-of-truth handbook

## Questing Gate 2.1.4

- Added an opt-in Social Diary bridge under Compatibility. It makes the active character's last 128 game-confirmed quest turn-ins available to a local adapter.
- The separate Social Diary 4.2.2 adapter fills missing quest-chain finales recognized by Social Diary, preserving the recorded time and available map location. Social Diary keeps its own entry if it already captured the finale.
- The bridge starts recording after it is enabled. Older Questing Gate saves have no supported quest-turn-in timestamps for this import.
- Automatic import requires the separate Social Diary 4.2.2 adapter. Stock Social Diary remains optional and can still run alongside Questing Gate.

## Questing Gate 2.1.3

- The minimap spaces controls using the real clock width and leaves room for the zone banner, north marker and native coordinates. It keeps the native zoom buttons together when space permits. Protected minimap controls remain at their native positions.
- Ordinary quest objective updates check current-step progress without searching the full guide. Level-ups, quest membership changes and eligibility changes still re-evaluate the route.

## Questing Gate 2.1.2 review candidate, revision 2

- Open Where to quest next from the Quest Log for illustrated zone cards with matching available art, quest lists, XP estimates and map shortcuts.
- Choose Plan a short session for a 15-, 30- or 60-minute plan based on current quests with known locations. Estimates use straight-line ground travel plus suggested time at each stop. It does not change the active guide, map settings or tracked route. Refresh rebuilds the current plan.
- The tracker keeps the next stop below the scrolling list. Guide progress, Dungeon Preparation, Browse, minimap and settings include the previous screenshot-review fixes.
- NPC quest buttons show a muted mark for unfinished quests and a bright mark for turn-ins confirmed by the game.

Offline checks cover budget boundaries, calculator independence from flight settings, window navigation, asset paths, and quest mark reuse. Live rendering, combat behavior, stutter and Skyborne Windshaper availability remain open. This candidate has not been submitted.

## Questing Gate 2.1.0 full release candidate

- Cartographer’s Atlas keeps the live Quest Log map and quest tools, then adds a foldable panel for real planner recommendations and direct map links.
- The M-key World Map retains the real map, size, navigation and controls, with clearer framing and status information. The minimap keeps the game’s own map and controls in a more readable layout.
- The tracker and target helper keep quests, objectives and actions readable in a compact panel.
- The illustrated leveling guide has a refreshed reader and picker for all playable races. The Quest Log guide preview remains optional.
- Dungeon Packing List remains a separate screen. Type /qg dungeons to open it. Its Quest Log links have their own switch, off by default.
- Both the game settings and Questing Gate’s own settings retain their existing controls and share your choices.
- The Grand Skyseer and Confront Lorthuna have been recorded in WoW Forever. Windshaper availability is still unconfirmed. The guide holds your place until confirmed progress and offers a manual skip.

## Questing Gate 2.1.0

- Added illustrated leveling paths for Dwarf, Gnome, Night Elf, Tauren, Troll, Undead, and both Skyborne factions. The existing Human and Orc guides are preserved.
- The Quest Log can show the active illustrated guide below its own recommendations and turn-in order. The switch lives under Leveling guides and starts off. The heading opens the full guide.
- Made settings descriptions clearer, especially for automatic actions, gold costs, shop confirmations, and map marks.

## Questing Gate 2.1.0-beta.1

The same Guide window now has ten paths for the nine playable races. Both Skyborne factions start on Zephras Isle and have separate quest and travel steps. The original Human and Orc guide texts and saved keys are retained. Authoritative quest availability still comes from the game and QuestieDB. Two Windshaper quest records have conflicting race labels and require a live check.

Quest Log guide preview is off by default. The Leveling guides setting shows the active illustrated guide beneath the Quest Log’s own recommendations and turn-in order. The preview shows the current and next four steps, with a heading that opens the full book.

Settings use plain player language and describe costs and automatic actions more clearly. The settings and pages work the same way.

Focused loader, route, choice, waypoint, and eligibility checks passed. Live runs and screenshots remain open. Prepared as a separate beta for in-game checks. Questing Gate 2.0.9.6 remains the stable hotfix.

## Next consolidated repairs

- Map marks closes when the button that opened it disappears. Closing another map leaves your current Map marks panel open.
- Nearby class and profession suggestions refresh when you enter a new area. Direction buttons only appear for quests with a known starting point.
- Turning off the leveling guide arrow or stopping the guide clears directions from a quest suggestion and keeps separately placed waypoints.

Working source. Focused checks passed. This change is not in the held build or the latest submitted file.

## Questing Gate 2.0.9.5

- The leveling guide now updates its arrow when the quest location changes, even if the same numbered spot stays selected.

Prepared for upload. Focused checks passed. In-game verification remains open.

## Questing Gate 2.0.9.4

- Minimap zoom buttons now stay in sync even if the game creates one after Questing Gate starts.

Prepared for upload. Focused checks passed. In-game verification remains open.

## Questing Gate 2.0.9.3

- Wait until combat ends before changing the minimap skin or moving its buttons. Turning off the skin still restores the original minimap once combat ends.

Prepared for upload. Focused checks passed. In-game verification remains open.

## Questing Gate 2.0.9.2

- Refit Where to quest next and Dungeon packing list when display size or UI scale changes while the windows are open. Checklist rows also reflow when text size changes.

Prepared for upload. Focused simulated checks passed. Live verification remains open.

## Questing Gate 2.0.9.1

- Keep the recommendation or dungeon packing window open if the selected map or quest cannot open. A message explains the failure.

CurseForge approved file 9701460. Focused failure and success checks passed. In-game confirmation remains open.

## Questing Gate 2.0.9.0

- Open Where to quest next and Dungeon packing list from the Quest Log. Supported dungeon categories and entrance markers open their own checklist.
- Use the existing quest data, XP estimates and map actions. Unavailable data and unknown item quantities are shown explicitly.
- Save the minimap crest position once when a drag ends. Includes the approved minimap and checklist hotfixes.

Reconstructed from the approved 2.0.8.23 build. Focused simulated checks passed. CurseForge approved file 9701354. Live testing remains open.

## Questing Gate 2.0.8.23

- Hide the Questing Gate crest when the minimap hides, and put it back when the minimap returns.
- Keep automatic minimap layout from moving the crest during a drag.
- Includes the button discovery and checklist refresh fixes from 2.0.8.22.

Prepared for upload. Focused visibility and drag placement checks passed. Live minimap appearance and clicking remain unverified.

## Questing Gate 2.0.8.22

- Find minimap buttons attached to the cluster even when the backdrop is missing. Count native zoom buttons only once.
- Refresh the open dungeon packing list when bags, level, quest turn-ins or quest data change.

CurseForge approved file 9690980. Focused checks passed with simulated interfaces. In-game confirmation remains open.

## Questing Gate 2.0.8.21

Clicking a dungeon map mark unfolds the existing packing list and scrolls to that dungeon, including when the quest pane is collapsed or search is active.

Submitted as CurseForge file 9688506. Last observed Processing. Focused simulated checks passed. In-game verification remains open.
## Questing Gate 2.0.8.20 — quest log startup repair

The quest log and its shared map open only after the log finishes building. If it fails midway, the incomplete window stays hidden and its diagnostic is retained. Reloading the interface clears the incomplete named frame for another attempt.

CurseForge approved file 9686451 and downloads are available. Focused checks covered normal startup and failures before and after creating the quest log. The WoW client check remains open.

## Questing Gate 2.0.8.19

- Keep dungeon names and readiness summaries readable in narrow quest lists. Empty checklists explain whether preparation data is unavailable or no entries match the character.
- Cancel queued repeat skips when a different movie starts, a cutscene ends or restarts, or the player pauses automation or turns repeat skipping off.

CurseForge approved file 9686260 and downloads are available. Focused checks covered narrow checklist layout, both empty states and late cutscene callbacks. In-game rendering and cutscene timing remain unverified.

## Questing Gate 2.0.8.18

- Clear a flight countdown if takeoff never starts, without saving a false flight time. Only the game’s taxi state confirms takeoff.
- Show the full guide note on hover and open the guide on click.
- Shorten profession reminders and exclude dismissed reminders from the remaining count. Full details remain available on hover.

CurseForge approved file 9686049. Focused checks passed with simulated game events. Live gameplay remains unverified.

## Latest shipped hotfix

Questing Gate 2.0.8.17 — remaining safety and minimap repairs

- Preserve explicit account and character settings when updating. Old default-reset routines no longer overwrite choices; missing settings use current defaults.
- Keep quest-item buttons visible while combat prevents changing their actions. Stale buttons warn that they still use the original item until combat ends, rather than leaving an invisible click area. Buttons can stay visible when the tracker fades during combat.
- Stop stale quest-item buttons from reading another quest's item details.
- Keep minimap buttons usable-sized. Controls that do not fit on the ring use available space beside it; screen-edge positions are checked. If the screen cannot hold every control, excess controls retain their original placement rather than being hidden or shrunk.
- Includes all 2.0.8.16 fixes. Saved progress and native button actions are preserved.

18 new settings-lifecycle checks,11 quest-item scenarios and14 minimap checks passed using simulated game interfaces. Independent source review completed. Real game combat, item use, visuals and screenshots remain unverified. Duplicate Map marks behavior has not been reproduced from current handlers and is not claimed fixed. Historical settings already overwritten cannot be reconstructed. Extreme overflow may still overlap at original positions.

CurseForge approved 2.0.8.17 (file 9684976). Older release-state notes below remain historical.



## Questing Gate 2.0.8.16 — readable controls and safer quest actions

- Quest-log Share and Abandon use the existing selected-quest and combat safeguards. Abandon still requires two clicks.
- Target-card text wraps and scrolls while the model and Target button keep their positions.
- Dungeon preparation shows carried counts and explicitly identifies unknown required quantities. Missing entries no longer mean nothing is needed.
- Leftover-item advice no longer promises an item is safe to delete; abandoned quests receive a specific caution.
- Settings are grouped by task in both settings views. All 193 existing switches and saved values are preserved; guide controls explain which guide they affect.
- The minimap Map marks button uses shared placement, and the lower decoration clears coordinates. Existing button sizes and native click handlers are preserved.

New focused simulated checks and independent source reviews passed. Actual game appearance, combat behavior and before/after screenshots remain unverified. Duplicate Map marks behavior, crowded/overflow minimap layouts and other listed live checks remain open. Full map size is unchanged. Includes 2.0.8.15; this release does not claim every finding is resolved.

Prepared for upload; not submitted. Historical submission notes below retain their recorded dates/status.

Reviewed against the current cloud source on November 16, 2026. Version **2.0.8.16**, WoW Forever interface **16001** / release game version **1.60.1**.

## What this addon is

Questing Gate combines a quest tracker, quest log and maps, illustrated leveling guides, character-specific quest suggestions, travel help, quest automation, bag/vendor assistance, and small party-coordination tools. It already does considerably more than track quests. Before proposing an addition, check the feature inventory below and extend what exists.

This document describes **code that exists**, not a promise that every feature has been played through successfully. It is the working reference for future changes; update it when behavior changes. Keep existing saved progress and integrations unless a deliberately documented migration is required.

## Current repair batch

## Questing Gate 2.0.8.15 — recorded combat error and travel-banner fixes

- Fix the shared mouse-handling code identified in all 50 blocked-action records in the supplied client log. Mouse-control changes now wait until combat ends, with repeated requests combined and the latest requested settings preserved.
- Covers the shared helper used by quest markers, RareScanner markers, map canvas and decorations. Existing settings and integrations remain intact.
- Flight and dock banners use the visible portion of the existing artwork, with measured wrapping and enough space beneath the remaining-time text.
- Includes the earlier 2.0.8.14 repairs.

Ten focused mouse-handling checks and eight banner geometry assertions passed. The uploaded log records version 2.0.8.12; its failing helper was also unchanged in 2.0.8.14. Live combat confirmation and an actual in-game after screenshot are still outstanding. The reported duplicate Map marks buttons remain under review; this release does not claim to change their routing.

Submitted to CurseForge as file **9667193**, last confirmed **Processing**. Required QuestieDB and automatic publication after approval were verified. No duplicate submission. Approval/public availability and in-game confirmation remain separate open checks.



## Questing Gate 2.0.8.14 — map and quest-log combat safeguards

- Opening or closing the quest log no longer changes the tracker's display layer during combat. It restores the appropriate arrangement afterward.
- Map and quest-log handling leaves the game's original windows and mouse controls untouched during combat. Any pending cleanup waits until combat ends; the original game window may remain visible during the fight.
- RareScanner's live game-map refresh waits until combat ends. Other supported collection methods and cached markers remain available.
- Includes the previous tracker-combat, waypoint-chat, mail and settings-page repairs.

Ten focused map/log checks and nine RareScanner integration assertions passed. Existing saved settings, integrations and full map size are preserved. Normal QG map/log opening remains available during combat. Current code routes the crest to the quest log and the standard map button to the map; the reported identical behavior still needs in-game confirmation. These repairs remove confirmed unguarded actions, but the exact UNKNOWN() error and live combat result are not yet verified.

Submitted to CurseForge as file 9658482; last observed Processing. Automatic publication after approval is selected. Previous 2.0.8.12 and 2.0.8.13 are now confirmed Approved. Live in-game click verification remains outstanding.


## Questing Gate 2.0.8.13 — combat safeguards

- Tracker position changes and resets now wait until combat ends.
- Tracker mouse-control changes and updates to the game’s original tracker wait until combat ends, including delayed updates.
- Changes requested during combat are applied afterward using the latest settings.
- Includes the previous waypoint-chat, mail and settings-page fixes.

Eight focused checks passed for the affected combat paths. Saved settings, integrations and the full map size are preserved. This addresses confirmed unguarded actions found while investigating reported combat errors; the screenshot alone did not identify the exact failing action. Live WoW Forever combat confirmation is still needed. The existing hide-during-combat preference is unchanged.

Submitted as CurseForge file 9658319; last observed Uploading. Automatic publication is selected after approval. No approval or live combat pass claimed. Previous 2.0.8.12 is now Post Processing (file 9658107).


## Questing Gate 2.0.8.12 — waypoint spam and reliability fixes

- Stop repeated automatic guide messages saying a waypoint was sent to TomTom. Automatic updates honor silent mode; unchanged destinations reuse their existing marker. Manual sends still announce. Changed destinations, new steps and retries remain supported.
- Collect Mail sends one request at a time, skips COD mail, and stops on closure, failure or timeout. It reports requests sent rather than claiming mail was collected before confirmation.
- The main game-options page shows addon information and useful commands instead of an empty page.
- Safer tracker/quest-item handling around combat transitions. Preserve the normal scroll callback and prevent stale item art from reappearing during a fade.

New focused checks passed for these changes; no old passing suites were repeated. Saved settings and integrations remain. Actual in-game appearance and protected item-button clicks still need live confirmation; the invisible-button risk is not claimed fixed. The user-approved full map size was not changed.

Submitted as file9658107; last observed Uploading, with changelog and QuestieDB dependency verified saved. Approval not yet observed. Previous2.0.8.11 is verified Approved on CurseForge (file9656946).

## Previous repair batch

## Questing Gate 2.0.8.11 — audit bug-fix release

- Guides now respect Hardcore and dungeon preferences, choose eligible faction routes correctly, and retain more details when copied. Editing personal guides preserves illustrated progress for each character.
- The quest list can scroll to its final partial row; tracker text uses the actual available width.
- Minimap markers respect hidden/performance settings, refresh changed appearance settings and keep service locations positioned while moving. Questie profile restoration and native map-art fallback handling are corrected.
- Party quest and guide sharing refresh before they expire. Failed sends remain retryable; failed quest batches are not finished as if complete.
- Newly received gear waits for missing item information. Equip/undo and confirmed junk/shard removal only report success after the resulting item state is observed. Previously worn gear is remembered per character.
- Learned loot information uses each item's own source and counts different creatures of the same type separately.
- Vendor recording, quest-chain completion labels, class-quest reminders, dismissed profession reminders, repeated completion sounds, searches, seller lookup, tutorial restoration and leveling-time records are corrected.
- Blank settings-profile names are rejected; reused NPC dialogue buttons lose obsolete quest marks.

Saved records and integrations are retained. Focused checks exercise the changed code with simulated game interfaces; live Forever rendering and multiplayer confirmation remain outstanding. This release repairs confirmed findings from the audit, not every open issue. Legacy clients without loot-source information have limited attribution. A delayed bind confirmation may equip gear after the automatic success/undo tracking window; failed removal can leave the item on the cursor for manual recovery. No automatic deletion or new purchase behavior is added.

Submitted as CurseForge file **9656946**, last observed **Uploading** after a file record was assigned. Approval remains unverified; do not retry submission blindly. Prior 2.0.8.10 was submitted as file 9656628.

## Release and verification truth

- Previous source: **2.0.8.10**, item and reward safety hotfix. Prepared package; no upload receipt yet at packaging time. See CHANGELOG-2.0.8.10.txt. Previous 2.0.8.9 receipt: file 9656432, last observed Processing. Submission is not proof of public approval or live gameplay.
- Later version sections below are historical preparation/submission notes. Current behavior and this release header take precedence over older notes.
- The 2.0.8.3 recovery record preserves prior simulated checks: guide layout 10 assertions, owned-waypoint lifecycle 162, trainer/RareScanner 9. They were not rerun for this inventory.
- The 2.0.8.4 changelog records 103 focused assertions for changed quest, guide and minimap paths. The 2.0.8.5 and 2.0.8.6 changelogs describe further focused simulated checks; consult their evidence rather than inventing an overall pass percentage.
- A simulated check proves the scenario it exercised, not complete live gameplay. Actual Forever rendering, protected game actions, automatic flights/inn binding and real party behavior still need in-game confirmation. No full playthrough is claimed.
- `../../RECOVERY-STATUS.md` is an older recovery snapshot. Its uncertain 2.0.8.3 upload is historical, not the latest 2.0.8.6 submission status.

## How the player opens it

- `/qg` or `/questinggate`: settings window. `/qg options`: the game's addon-options pages.
- Minimap button: left-click opens the quest log; right-click settings; dragging moves the button around the ring.
- `/qg log`: custom quest log. The addon also supplies its own map/log opening behavior through the game's normal bindings. Do not assume turning off a stored `questLog` option restores the original log: current slash handling explicitly declines that restoration.
- `/qg book`: illustrated guide. `/qg book next`, `back`, `resume` (or `sync`), `list`, `stop` (or `off`) control it. Back is review mode; Resume returns to automatic character matching.
- `/qg guide`: older route-guide controls. `/qg guides`: personal guide manager. These are related but distinct interfaces, sharing an active-guide bridge so the selected guide drives relevant helpers.
- `/qg browse` and `/qg search`: database browser. Type the search in its window.
- Tracker: click a quest to open it, Shift-click to untrack, right-click for actions. Abandoning through the quest-log button requires a second confirmation click.

## Feature inventory

### Quest tracking and quest information

**Present:** movable/lockable/scalable tracker, quest objectives and progress, sorting and grouping, folded sections, completed-objective folding, combat/instance folding, raid hiding, timed quests, quest XP and level-up warnings, party progress, quest-item buttons and tooltips. Tracker rows can also surface the active guide, next route stop, class/trainer reminder, town needs, profession advice and seller destination. Several of these lines have their own switches.

The custom quest log includes search, filtering/sorting, a quest list and detail view, objectives, rewards, quest text, track/untrack, sharing and confirmed abandonment. It integrates map browsing, route stops, chains, dungeon preparation and database search. Reward advice uses class/spec scoring; this is advice rather than a guarantee of the best build item.

**Defaults:** tracker, usable quest items, tooltips, quest timers, party progress, XP display, warnings and folding are on. Tracker is unlocked, width 360, scale 1, sort by zone. The game's tracker is hidden while the custom tracker is active. Next-hub tracker line and route arrow are off; route line is on.

**Where:** Tracker and Quest Log & Map settings; `/qg tracker`, `/qg log`, `/qg resetpos`.

### Maps, navigation and searching

**Present:** quest-log map and separate map window; zone/world navigation and breadcrumbs; map art and explored overlays; player/party positions; available quest, objective and turn-in marks; minimap and native-world-map support; clustering, quest coloring, area outlines, edge markers, hover details, drop-rate information and next-in-chain hints. Filters include level, low-level quests, tracking, selected quest, unexplored areas and continent maps. Relevant older guide prerequisites remain available even when ordinary low-level map quests are hidden.

The database browser searches quests, NPCs and items, browses zone quests grouped by state, and has faction/reputation browsing. Locations open on the addon map when data exists. Service overlays include repair, inn, mailbox, class/profession trainers, weapon masters, flight masters, vendors, bank, auction house, meeting stones and other client-supported services.

**Defaults:** normal quest marks, minimap marks, native-world-map marks, clustering, outlines, edge marks, tooltips and level filtering are on. All-quest objective display is off: focus is the selected/top tracked quest. Low-level available marks, continent hiding, unexplored hiding, wandering-NPC paths and fade-near-player are off. Service controls exist, but individual service categories start off. Zone level labels and unexplored reveal are on. Pin size/fade are 1, glow 0, available-pin cap 30 and objective cap 4.

**Limits:** a database coordinate is not a live spawn detector. Missing locations are not grounds to invent coordinates. Native quest-area outlines depend on a supported game widget. Revealing map art does not award exploration or discover flight paths. Maps do not provide collision-aware walking or automatic movement.

### Leveling guides and character matching

**Present:** illustrated built-in Human and Orc 1–60 guides, older race/faction route guides and route chains, custom guides, current-step pictures/text/checklists, previous/next/skip controls, saved per-character progress, map destinations and an optional arrow. Quest accept/completion/turn-in events update steps. The illustrated guide checks character level and completed quests, keeps unfinished quests and required earlier chains, and filters steps/suggestions by class, race/faction and learned professions. Suggestions use available quest records and known starter locations.

Both guide styles can feed guide-only acceptance, tracker instructions and party step sharing through the active-guide bridge. Optional automatic flight selection and inn binding operate for the selected guide only; missing or ambiguous destinations remain manual. Changing the step or closing the interaction cancels pending actions. Illustrated travel steps still use manual Next afterward.

**Defaults:** older route `guideOn` is off. Guide panel/tracker/arrow/advice/hearth button, full route and dungeon options are on when applicable. Guide-only accepting, automatic flights, automatic binding and hardcore filtering are off. The illustrated guide's active state is separately saved; it is not equivalent to `guideOn`.

**Personal guides:** create/edit/delete guides, copy/import/export supported text format, add/reorder steps, record accepted/completed/turned-in quests and hearth binding. Shared guide text is parsed through the supported format, not executed as Lua. A guide can be selected for use. Deleting a personal guide is not abandoning its quests.

**Limits:** two named illustrated 1–60 guides are not evidence of bespoke illustrated coverage for every race. Dynamic suggestions cannot compensate for missing database content or promise the mathematically fastest route. Imported guides without explicit travel destinations do not gain automatic travel by guessing.

### Route planning, progression and reminders

**Present:** route planner collects current quest objectives and ready turn-ins, chooses nearby known stops, combines co-located stops, orders them and estimates travel time. It can consider recorded/known flight-master options. It offers numbered map stops, a tracker line and optional arrow.

XP planning records gains, estimates XP/hour and time/quests to next level, and suggests suitable quest hubs. Chain tools find prerequisites/follow-ups, show quest state and known reward hints. Class-quest reminders identify newly eligible class quests and point to starters; trainer reminders indicate likely new training. Profession advice reads learned skills, rank caps and next training requirements, suggests trainers and related quests. Talent advice reads current talents and prerequisites and suggests point placement; it does not automatically spend talent points.

Town reminders check free bag slots, repair durability and junk and point to useful services; default thresholds are 4 free slots and 25% durability. Flight timing learns actual trips and supplies estimates; boat/dock helpers use observed timing and supported docks. These are estimates, not live transport guarantees.

**Defaults:** routing, flight consideration, class/trainer reminders, profession advice, town reminders, talent reminder/advisor, flight/boat timing and waypoint arrow are on. Automatic character movement is not implemented.

### Dungeon and group help

**Present:** dungeon lists near the player's level, entrance map marks, quest preparation with prerequisite starters and needed items; escort detection/warnings; party quest objective progress and guide-step sharing; party member map marks; manually requested report sharing; a prepared group-help message.

The help button or `/qg ask` chooses a relevant group/elite/dungeon need and fills the player's chat box. The player sends it. Hidden addon messages share bounded quest-progress/guide-step data with party members; this is separate from public party-chat announcements.

**Defaults:** dungeon preparation, escort warnings, party map marks, party progress and guide-step sharing/display are on. Public level announcements and quest party-chat announcements are off. Automatic raid-target marking was retired in 2.0.8.9; native manual marking remains available.

**Limits:** there is no general guild-management system, raid planner, automated recruiting, guaranteed party quest optimizer or matchmaking service here. Party data requires compatible addon messages or game fallback data and is not proof that a remote player finished something.

### Quest interaction automation

**Present:** accept quests, turn in completed quests, skip simple quest chatter, select a recommended reward, and stop for configured costs. Filters cover dungeon/event/PvP quests, repeatables and low-level quests. Hold Shift pauses supported automation. Seen cinematics are tracked so first view is retained and later repeats can be skipped.

**Defaults:** automation, accept, turn-in, smart reward choice, highest-sale-value fallback when no upgrade, cost stop and Shift pause are on. Dungeon/event acceptance is on; PvP acceptance off; repeatables skipped; trivial quests are not skipped by default.

This is NPC interaction assistance, not unattended leveling or combat automation. The master quest-automation switch does not necessarily disable every independent map/vendor/social helper.

### Items, rewards, vendors and survival

**Present:** class/spec reward comparisons; optional automatic equipping of newly obtained upgrades with undo; quest item use buttons; leftover quest-item hints; item-to-quest tooltips; target helper with known objective candidates, drop information, model/card and user-click target macro; native manual raid icons outside this addon; vendor lookup from item ID/link and Alt-click; limited-stock vendor observations/watch list; manually marked junk and bag overlays; full-bag cheapest-junk assistance; protected sell-exception list; Warlock shard cap assistance; low-health sound and edge flash.

Vendors automatically sell qualifying junk and repair, using available guild funds first if enabled. Train All and mail collection are additional opt-in helpers; their success depends on the game's normal availability, money, bag and protected-action rules. A protected-click helper is not authority to bypass the game.

**Defaults:** junk selling/repair/guild repair, item target assistance, seller lookup, stock observations/watch, leftover markers and low-health warning at 25% are on. Auto-equip, bind-on-equip equipping, full-bag junk deletion, automatic shard deletion, Train All and mail collection are off. Shard cap is 20. The vendor reskin is forcibly disabled, not a supported enabled feature.

**Limits:** leftover flags use known quest relationships and recorded abandonment; they cannot guarantee future usefulness of every custom-server item. Talent/item scores are heuristic. Stock is last observed, not a server-wide inventory feed. The addon does not run an auction-price service or auto-buy every watched item.

### Reports, social conveniences and configuration

**Present:** leveling report with recorded per-level time, comparison to a previous stored run and optional party share; configurable duel/group/trade/guild-invite handling; optional recent-chat copying/timestamps; sound choices; error-speech/tutorial/loot/camera conveniences; account settings and named saved profiles; per-character settings storage support; diagnostic and error capture.

**Defaults:** leveling report, faster loot, tutorial skipping, extended camera, error suppression, quest sounds and friend invite acceptance are on. Stranger blocking, guildmate autoaccept, duel/trade/guild invitation blocking, resurrect/release/summon helpers, chat copy/history/timestamps and most optional extras start off. Shared quests in battlegrounds are declined by default; stranger-shared quests are not declined by default.

Profile save/load/delete affects settings, not the quest database or all character progress. Existing saved settings and migrations can differ from new-install defaults below.

## Existing code versus proposed additions

These are scope comparisons, not fresh gameplay passes.

| Proposed idea | Actual status | Existing foundation / remaining distinction |
|---|---|---|
| Party planner | Partial | Party.lua and PartyGuide.lua share progress and steps; Dungeons.lua and HelpMessage.lua aid grouping. A full shared plan balancing every member's quests is not established. |
| Session plan | Partial | Route.lua orders active work; Planner.lua offers next hubs/XP estimates; guides offer steps. A user-selected time-budget session scheduler is not established. |
| Chain map | Already has chain information; visual graph uncertain | Chain.lua and quest-log/tooltip integration show prerequisite/follow-up paths and rewards. Do not sell this as absent; a dedicated interactive branching graph needs separate scope. |
| Class unlocks | Partial | ClassQuests.lua, Trainer.lua, TalentAdvisor.lua and character-matched suggestions cover class quests/training. A complete curated unlock encyclopedia is not established. |
| Dungeon prep | Already exists | Dungeons.lua builds quest/prerequisite/item/entrance preparation and renders it in the log/map. |
| Log cleanup | Partial | Quest log search/filter/sort/abandon plus Leftover.lua item hints and junk tools exist. No evidence of a comprehensive safe quest-abandonment recommendation engine. |
| Return trips | Already has route help | Route.lua combines turn-ins/objectives; town/flight/hearth helpers support travel. No promise of perfect global path optimization. |
| Gathering | Partial | Profession progression, item sources, vendor stock and recorded objective locations exist. Dedicated ore/herb circuit generation is not established. |
| Stuck help | Partial | TargetHelper.lua, drop-rate hints, quest chains, escort warnings and prepared help requests exist. A diagnostic solver for every stuck quest is not established. |
| Group catch-up | Partial: individual guide matching exists | GuideViewer.lua Adapt/Resume checks the individual character level, completed quests, prerequisites and eligibility in 2.0.8.6. A coordinated catch-up plan for several party members is not established. Never mark unfinished quests done simply to catch up. |
| Item assistant | Already exists in several forms | Rewards/auto-equip/leftovers/junk/seller/stock/quest-item tools already implement this broad category. A new unified screen would be an expansion. |
| Recap | Already has leveling recap | LevelReport.lua records level time and previous-run comparison. A narrative recap of everything played is a different addition. |
| Exclusions | Partial | Sale exceptions, guide skips, quest-type/level/class/profession filters, map filters and watch choices exist. No single global exclusion manager is established. |
| Feedback | New structured feature, with existing diagnostics | Errors/diag and help-message drafts exist. No complete user feedback inbox, submission endpoint or report lifecycle found. |
| Adventure goals | New broad feature, with existing guide building | Personal guides and routes can hold chosen steps. A separate goal/milestone/reward system is not established. |

## Integrations and dependencies

| Integration | What current code does | Boundary |
|---|---|---|
| QuestieDB | Reads public quest/NPC/object/item database fields and indexes them for maps, chains, eligibility, drops, sellers and suggestions. | Release instructions require the appropriate Forever quest data. The TOC lists QuestieDB under OptionalDeps so the addon can load without it; that does not make full database-backed functionality available without data. |
| Own recorded data | Learns visited quest givers, turn-ins, objective locations, drops, services and paths; source preferences auto/own/questiedb. | Visited data is incomplete by nature; no internet research or remote database download occurs in normal addon execution. |
| Questie | Optional suppression of its tracker/marks; optional message suppression. | Does not mean full Questie feature parity or permission to overwrite its database. |
| TomTom | Sets navigation points and removes only its own previous markers. Built-in waypoint support remains available. | Other addons' waypoints must be preserved. |
| HereBeDragons / Pins | Bundled libraries for coordinate conversion and pins, with LibStub/CallbackHandler. | Client map coverage limits results. |
| RareScanner | Displays compatible rare/treasure data on the addon log map with guarded fallback and cache cleanup. | Does not become a new rare scanner or guarantee every RareScanner version. |
| Social Diary (`social_diary`) | Optional social handling handback; `/qg journey` directs to `/sd`. | No replacement Social Diary journal; do not describe its features as Questing Gate's own. |
| Bagnon / Baganator / native bags | Bag overlays/tooltips where supported; Baganator corner-widget path for leftovers. | Integration differs by bag addon; not a blanket compatibility claim. |
| DBM | Off-by-default adapter probes public map-pin methods when present. | Conditional compatibility only; no evidence all DBM versions expose those methods. |

No paid service, external account, AI service or online telemetry endpoint is required by the reviewed addon implementation. Sharing a diagnostic file or guide export is a separate user action.

## Saved information and sharing

The game saves **QuestingGateDB** account-wide and **QuestingGateCharDB** per character. Account data includes settings/profiles, recorded world/quest data, personal guides, seen cinematics, observed rewards, flight/boat timings, vendor stock observations, run comparisons and diagnostics/errors. Character data includes tracker/log layout, guide progress and active illustrated guide, abandoned-quest knowledge, reminders/dismissals, known travel information, junk/sell exceptions, stock watches and leveling records. This is not a reason to wipe either table during an update.

Party quest and guide progress can be sent through WoW's addon-message channel when enabled. Optional announcements and report shares use game chat. Help drafts await the player sending them. Recent-chat capture is off by default and uses a bounded runtime buffer. Diagnostics may include game/addon details and player-related information; inspect before posting publicly. Imports/exports of personal guides are explicit text operations. No independent external upload mechanism was identified.

## Explicit boundaries and disabled remnants

- Actual gameplay still depends on the client, game protections and the quality of the supplied quest data; source presence is not live certification.
- No auto-walking, auto-combat, full guild-management backend, internet browsing, AI-generated quests or guaranteed fastest-path solver.
- No complete native 3D glow attached to world objects: Sparkle.lua uses tooltip/nameplate assistance; its cursor-following effect is disabled.
- Vendor reskin is gated off. Do not offer it as an available theme option.
- Optional.lua deliberately leaves `hookVendorPrice`, `applyClassPortraits`, `applyWorldMapUnlock` and `applyBattlefieldMap` without implementation. Stored keys do not mean those features work.
- SoD rune pins are conditional on the client season and recorded rune-marked objects, not a complete Forever rune database.
- Locale helpers and an `auto` locale setting are not proof of complete translated content. Custom/localized quests remain database-dependent.
- Do not promote concepts listed as partial/new above to implemented without actual code and an accessible player path.

## Command reference

| Command after `/qg` | Action |
|---|---|
| settings / config / options | Open addon window or game options |
| on / off / toggle / status | Quest automation control/status |
| tracker / log / minimap [on/off] / resetpos | Display controls / tracker position reset |
| reset | Reset settings; not a universal saved-data wipe |
| data / source / data source | Data status or source selection |
| book [next/back/resume/sync/list/off/stop] | Illustrated guide |
| guide | Legacy route guide command interface |
| guides | Personal guide manager command interface |
| browse / search | Database browser |
| way / waypoint | Set/control destination through waypoint helper |
| town / prof / professions / talents / talent | Reminder/advice reports |
| target | Toggle target assistance card |
| sells ITEM / sells clear | Item seller search / clear selection |
| stock watch ITEM / stock unwatch ITEM / stock remove ITEM / stock | Manage stock watch / report |
| junk ITEM / junk clear / junk | Mark item / clear marks / summary |
| nosell ITEM / keep ITEM / sellagain ITEM / unkeep ITEM | Sale-protection exceptions |
| undo | Undo addon auto-equip where recorded |
| report [share] / party / ask | Leveling report, party steps or prepared help text |
| lowhp on/off/PERCENT / marks on/off/ICON / shards | Health threshold, raid-target marks, Warlock shard helper |
| profile save/load/delete NAME / profiles | Named settings profiles |
| trainall / mail / copychat / wowhead QUESTID | Optional helpers invoked directly; game rules still apply |
| errors / diag / diagnostics / perf / perf details / perf raw | Debug/performance records |
| resetcutscenes / journey | Reset seen-cinematic history / redirect to Social Diary |

## Implementation appendix: every loaded module

The map below follows the Forever TOC load order. Function references identify implementation entry points, not standalone proof of successful gameplay. Files shared with other client TOCs must not silently become Forever-only incompatibilities.

- **`TaintDebug.lua`** — Bounded error collection and protected callback diagnostic support. Entry points: `QG.IsEventAllowed` (TaintDebug.lua:34), `QG.SafeRegisterEvent` (TaintDebug.lua:46), `QG.FlushDebugErrors` (TaintDebug.lua:190).
- **`SafeAPI.lua`** — Guards client API differences, restricted values, frame creation and safe callbacks. Entry points: `QG.IsSecret` (SafeAPI.lua:19), `QG.IsSecretTable` (SafeAPI.lua:40), `QG.Plain` (SafeAPI.lua:52).
- **`libs/LibStub/LibStub.lua`** — Bundled shared library: LibStub; library registration, callbacks or map-coordinate/pin support. Data/local helper module; see file contents and consumer modules above.
- **`libs/CallbackHandler-1.0/CallbackHandler-1.0.lua`** — Bundled shared library: CallbackHandler-1.0; library registration, callbacks or map-coordinate/pin support. Entry points: `CallbackHandler:New` (libs/CallbackHandler-1.0/CallbackHandler-1.0.lua:42).
- **`libs/HereBeDragons/HereBeDragons-2.0.lua`** — Bundled shared library: HereBeDragons-2.0; library registration, callbacks or map-coordinate/pin support. Entry points: `StartUpdateTimer` (libs/HereBeDragons/HereBeDragons-2.0.lua:380), `HereBeDragons:GetLocalizedMap` (libs/HereBeDragons/HereBeDragons-2.0.lua:414), `HereBeDragons:GetZoneSize` (libs/HereBeDragons/HereBeDragons-2.0.lua:421).
- **`libs/HereBeDragons/HereBeDragons-Pins-2.0.lua`** — Bundled shared library: HereBeDragons-Pins-2.0; library registration, callbacks or map-coordinate/pin support. Entry points: `worldmapProvider:RemoveAllData` (libs/HereBeDragons/HereBeDragons-Pins-2.0.lua:374), `worldmapProvider:RemovePinByIcon` (libs/HereBeDragons/HereBeDragons-Pins-2.0.lua:378), `worldmapProvider:RemovePinsByRef` (libs/HereBeDragons/HereBeDragons-Pins-2.0.lua:386).
- **`Core.lua`** — Addon initialization, event/message bus, defaults, settings store/migrations and slash commands. Entry points: `QG.TextGold` (Core.lua:52), `QG.IceSilver` (Core.lua:57), `QG.Ellipsize` (Core.lua:66).
- **`Art.lua`** — Shared artwork, fonts and UI building helpers. Entry points: `QG:Decorate` (Art.lua:48), `QG:ApplyTextScale` (Art.lua:279), `QG.CompactHeight` (Art.lua:296).
- **`Provider.lua`** — Quest database adapters, normalized records, eligibility/profession checks, objective states and spawn indexes. Entry points: `QG.GetHBD` (Provider.lua:61), `QG.GetHBDPins` (Provider.lua:77), `P.Project` (Provider.lua:93).
- **`QuestXP.lua`** — Quest XP lookup/estimation and warning support. Entry points: `X.Note` (QuestXP.lua:40), `X.Get` (QuestXP.lua:52), `X.IsLowLevel` (QuestXP.lua:70).
- **`Planner.lua`** — XP rate, time/quests-to-level estimates and next quest hubs. Entry points: `PL.EstimateQuestXP` (Planner.lua:58), `PL.ComputeRate` (Planner.lua:90), `PL.ResetSession` (Planner.lua:114).
- **`Route.lua`** — Objective/turn-in stop collection, route ordering, estimates, flights, map stops and arrow. Entry points: `RT.Dist` (Route.lua:47), `RT.Order` (Route.lua:55), `RT.PathLength` (Route.lua:96).
- **`Trainer.lua`** — Class-training reminder and nearest known trainer. Entry points: `TR.HasNewSkills` (Trainer.lua:35), `TR.Nearest` (Trainer.lua:47), `TR.Pending` (Trainer.lua:82).
- **`Chain.lua`** — Prerequisite/follow-up chain and known reward information. Entry points: `CH.RewardHint` (Chain.lua:112), `CH.Build` (Chain.lua:126), `CH.Lines` (Chain.lua:178).
- **`Leftover.lua`** — Known finished/abandoned quest-item bag and tooltip hints; does not delete items. Entry points: `LO.IsLeftover` (Leftover.lua:45), `LO.UpdateFrame` (Leftover.lua:122), `LO.UpdateAll` (Leftover.lua:148).
- **`ClassQuests.lua`** — Eligible class quest reminders and starter directions. Entry points: `CQ.Opened` (ClassQuests.lua:29), `CQ.Where` (ClassQuests.lua:45), `CQ.Pending` (ClassQuests.lua:74).
- **`Dungeons.lua`** — Nearby dungeon list, prerequisite/item packing list, entrances and map/log integration. Entry points: `DG.ItemCount` (Dungeons.lua:81), `DG.Near` (Dungeons.lua:101), `DG.FirstStep` (Dungeons.lua:147).
- **`Escort.lua`** — Quest text/type-based escort detection and warnings. Entry points: `ES.TextSaysEscort` (Escort.lua:40), `ES.IsEscort` (Escort.lua:75), `ES.Clear` (Escort.lua:98).
- **`MapMarks.lua`** — Map icon legend and explanation UI. Entry points: `MM.BuildLegend` (MapMarks.lua:71), `MM.RefreshLegend` (MapMarks.lua:103), `MM.SyncParty` (MapMarks.lua:152).
- **`Perf.lua`** — Performance presets, intervals/density and runtime counters. Entry points: `PF.Preset` (Perf.lua:46), `PF.Match` (Perf.lua:53), `PF.SetPreset` (Perf.lua:65).
- **`SoulShards.lua`** — Warlock shard count/cap and optional deletion assistance. Entry points: `SS.IsWarlock` (SoulShards.lua:21), `SS.Limit` (SoulShards.lua:28), `SS.Count` (SoulShards.lua:34).
- **`TownReminders.lua`** — Bag-space, junk and repair needs with service destinations. Entry points: `TW.On` (TownReminders.lua:36), `TW.BagLimit` (TownReminders.lua:38), `TW.RepairLimit` (TownReminders.lua:44).
- **`Professions.lua`** — Known professions, next rank requirements, trainers and related quest reminders. Entry points: `P.On` (Professions.lua:69), `P.Known` (Professions.lua:80), `P.NextRank` (Professions.lua:136).
- **`TalentAdvisor.lua`** — Reads talents and suggests legal point choices; no automatic point spending. Entry points: `TA.On` (TalentAdvisor.lua:55), `TA.Read` (TalentAdvisor.lua:66), `TA.Suggest` (TalentAdvisor.lua:126).
- **`TargetHelper.lua`** — Quest target/source details, model/card, direction and click target macro. Entry points: `TG.On` (TargetHelper.lua:45), `TG.GameLine` (TargetHelper.lua:52), `TG.Needs` (TargetHelper.lua:70).
- **`Sellers.lua`** — Item seller search, tooltips, selection and destinations. Entry points: `SL.On` (Sellers.lua:27), `SL.ItemId` (Sellers.lua:32), `SL.Resolve` (Sellers.lua:41).
- **`RaidMarks.lua`** — Optional raid-target icon assignment for relevant quest units. Entry points: `RM.On` (RaidMarks.lua:33), `RM.Icon` (RaidMarks.lua:34), `RM.Allowed` (RaidMarks.lua:41).
- **`Junk.lua`** — Manual junk marks, bag overlays, cheapest-item/full-bag assistance and sale exceptions. Entry points: `JK.On` (Junk.lua:31), `JK.ItemId` (Junk.lua:45), `JK.IsJunk` (Junk.lua:62).
- **`Stock.lua`** — Limited-stock vendor observations, watch list, tooltips and map markers. Entry points: `ST.On` (Stock.lua:35), `ST.Useful` (Stock.lua:67), `ST.NpcId` (Stock.lua:81).
- **`LowHealth.lua`** — Health threshold, visual edge warning and sound. Entry points: `LH.On` (LowHealth.lua:29), `LH.Level` (LowHealth.lua:30), `LH.Percent` (LowHealth.lua:36).
- **`GuideRoutes.lua`** — Authored legacy starting-zone routes. Data/local helper module; see file contents and consumer modules above.
- **`GuideRoutes60.lua`** — Authored continuation route chains to higher levels. Data/local helper module; see file contents and consumer modules above.
- **`Guide.lua`** — Legacy route execution, progress, advice, hearth/travel helpers and shared active-guide bridge. Entry points: `GD.Routes` (Guide.lua:84), `GD.Steps` (Guide.lua:125), `GD.Levels` (Guide.lua:142).
- **`LevelReport.lua`** — Recorded leveling times, comparison/report window and optional share. Entry points: `LR.Played` (LevelReport.lua:84), `LR.Start` (LevelReport.lua:105), `LR.OnLevelUp` (LevelReport.lua:115).
- **`GuideBook.lua`** — Personal guide create/edit/record/import/export/delete and manager UI. Entry points: `MG.Clean` (GuideBook.lua:46), `MG.Sum` (GuideBook.lua:62), `MG.CleanStep` (GuideBook.lua:148).
- **`HelpMessage.lua`** — Builds group-help request from relevant quest/step; fills chat without sending. Entry points: `HM.StepNeedsHelp` (HelpMessage.lua:51), `HM.Text` (HelpMessage.lua:78), `HM.Open` (HelpMessage.lua:107).
- **`Party.lua`** — Party objective progress messages, bounded assembly and game-data fallback. Entry points: `PQ.SendNow` (Party.lua:141), `PQ.Queue` (Party.lua:159), `PQ.OnMessage` (Party.lua:198).
- **`PartyGuide.lua`** — Guide step messages, party tracker/report lines and optional level announcements. Entry points: `PG.Message` (PartyGuide.lua:74), `PG.SendNow` (PartyGuide.lua:84), `PG.Queue` (PartyGuide.lua:93).
- **`OwnData.lua`** — Records visited quest/NPC/object/item information from game events. Entry points: `OD.StripCount` (OwnData.lua:92), `OD.OnDetail` (OwnData.lua:104), `OD.OnAccepted` (OwnData.lua:131).
- **`AutoEquip.lua`** — Optional scored upgrade equipping, combat deferral and undo. Entry points: `AE.Check` (AutoEquip.lua:118), `AE.TryEquip` (AutoEquip.lua:183), `AE.Scan` (AutoEquip.lua:197).
- **`DataExtras.lua`** — Additional database lookups for services, vendors and wandering routes. Entry points: `D.QuestFlags` (DataExtras.lua:65), `D.QuestKind` (DataExtras.lua:100), `D.AllowAutoType` (DataExtras.lua:114).
- **`ZoneLevels.lua`** — Zone level labels and map overlays. Entry points: `QG.ZoneLevels.ForName` (ZoneLevels.lua:123), `QG.ZoneLevels.ForMap` (ZoneLevels.lua:128), `QG.ZoneLevels.Text` (ZoneLevels.lua:135).
- **`QoL.lua`** — Loot, camera, tutorials, error display and selected interface conveniences. Data/local helper module; see file contents and consumer modules above.
- **`Automation.lua`** — NPC quest acceptance, completion, rewards, dialogue and filtering. Entry points: `QG.ClearQuestRewardHighlight` (Automation.lua:232), `QG.HighlightBestQuestReward` (Automation.lua:332), `QG.HandleQuestComplete` (Automation.lua:361).
- **`Vendor.lua`** — Junk sale and automatic repair with exceptions and guild-fund fallback. Data/local helper module; see file contents and consumer modules above.
- **`Social.lua`** — Friend/guild/group/duel/trade invitation choices and shared-quest filtering. Data/local helper module; see file contents and consumer modules above.
- **`Cinematics.lua`** — Seen movie/cinematic tracking and repeat skipping. Data/local helper module; see file contents and consumer modules above.
- **`Tracker.lua`** — Custom tracker rendering, progress, sorting, folding, helper lines and positioning. Entry points: `QG:RefreshTracker` (Tracker.lua:1051), `QG.TrackerDefaultInset` (Tracker.lua:1083), `QG:ResetTrackerPosition` (Tracker.lua:1138).
- **`TrackerMenu.lua`** — Quest right-click operations, guarded selection and confirmation actions. Entry points: `TM.Abandon` (TrackerMenu.lua:62), `TM.Share` (TrackerMenu.lua:77), `TM.Hide` (TrackerMenu.lua:172).
- **`QuestItems.lua`** — Secure usable quest-item buttons/bindings and updates. Entry points: `QG:ItemButtonSize` (QuestItems.lua:38), `QG:LayoutItemButtons` (QuestItems.lua:135), `QG:CheckItemButtonsInCombat` (QuestItems.lua:183).
- **`QuestLog.lua`** — Custom quest list/details, rewards, search/filter/sort and quest operations. Entry points: `QG.GearProfile` (QuestLog.lua:246), `QG.GearStatScore` (QuestLog.lua:353), `QG:BestRewardChoice` (QuestLog.lua:364).
- **`QuestLogMap.lua`** — Custom map canvas, map art, navigation, player and quest placement. Entry points: `M:RefreshPins` (QuestLogMap.lua:132), `M:SetMap` (QuestLogMap.lua:301), `M:Back` (QuestLogMap.lua:372).
- **`QuestBlob.lua`** — Native quest-area outline rendering when supported; no invented fallback areas. Entry points: `QB:Hide` (QuestBlob.lua:135), `QB:Refresh` (QuestBlob.lua:145), `QB:UsedNative` (QuestBlob.lua:222).
- **`Minimap.lua`** — Decorative skin and compatible button/layout restoration. Entry points: `MM.RaiseButton` (Minimap.lua:67), `MM.ApplyMask` (Minimap.lua:290), `MM.IsActive` (Minimap.lua:634).
- **`NativeArt.lua`** — Original quest marker art with supported native fallback. Entry points: `NA.Set` (NativeArt.lua:379), `NA.Size` (NativeArt.lua:409), `NA.Catalogue` (NativeArt.lua:424).
- **`MapIcons.lua`** — Quest/service marker rendering, filtering, clustering, minimap geometry and interactions. Entry points: `MI:SyncLogHost` (MapIcons.lua:45), `MI.ScanlineSpans` (MapIcons.lua:1009), `QG.SetActiveQuest` (MapIcons.lua:1132).
- **`MapWorld.lua`** — Native-world-map overlay integration. Entry points: `MW:Clear` (MapWorld.lua:99), `MW:Refresh` (MapWorld.lua:108), `MW:Queue` (MapWorld.lua:171).
- **`AreaHover.lua`** — Quest area hover/selection assistance. Entry points: `AH.Areas` (AreaHover.lua:89), `AH.LinesAt` (AreaHover.lua:134), `AH.LogTick` (AreaHover.lua:275).
- **`MapWindow.lua`** — Separate map window, sizing/navigation and map page handling. Entry points: `MW.UpdateCrumb` (MapWindow.lua:114), `MW.SetAreaName` (MapWindow.lua:187), `MW.ApplyLook` (MapWindow.lua:200).
- **`Diagnostics.lua`** — Captures current addon/provider/integration state for diagnosis. Entry points: `QG.DiagDump` (Diagnostics.lua:197).
- **`Tooltips.lua`** — Quest-related NPC/object/item tooltip information. Entry points: `T.AnnotateUnit` (Tooltips.lua:43), `T.SellerLine` (Tooltips.lua:65), `T.JunkStockLines` (Tooltips.lua:88).
- **`Nameplates.lua`** — Quest markers on supported nameplates and target portrait. Data/local helper module; see file contents and consumer modules above.
- **`GossipIcons.lua`** — Quest-state icons in supported NPC conversation displays. Data/local helper module; see file contents and consumer modules above.
- **`Explore.lua`** — Search/zone/faction database browser and quest-link handling. Entry points: `E.Toggle` (Explore.lua:405), `E.ShowQuest` (Explore.lua:419), `E.IsShown` (Explore.lua:433).
- **`Services.lua`** — Service map pins and on-map marker-category controls. Entry points: `S.RoleCoord` (Services.lua:86), `S.EnabledRoles` (Services.lua:90), `S.Roles` (Services.lua:105).
- **`Compat.lua`** — Optional addon coexistence, Questie suppression, RareScanner map adapter/cache. Entry points: `C.QuestieUILoaded` (Compat.lua:22), `C:RaiseForeignMapPins` (Compat.lua:33), `C:RaiseForeignMinimap` (Compat.lua:37).
- **`Sounds.lua`** — Quest sounds and optional quest-progress chat announcements. Data/local helper module; see file contents and consumer modules above.
- **`TomTom.lua`** — Owned external waypoint lifecycle; preserves other addons markers. Entry points: `T.Clear` (TomTom.lua:11), `T.Available` (TomTom.lua:18), `T.Send` (TomTom.lua:61).
- **`FlightTimes.lua`** — Recorded/estimated flights, taxi labels/countdown and supported dock/boat timing. Entry points: `F.Format` (FlightTimes.lua:31), `F.Record` (FlightTimes.lua:41), `F.Learned` (FlightTimes.lua:62).
- **`Waypoints.lua`** — Built-in destination state/arrow with optional TomTom handoff. Entry points: `W.WorldPos` (Waypoints.lua:31), `W.PlayerWorld` (Waypoints.lua:49), `W.Distance` (Waypoints.lua:67).
- **`TalentReminder.lua`** — Unspent talent reminder. Entry points: `T.Unspent` (TalentReminder.lua:13), `T.TalentsAvailable` (TalentReminder.lua:34), `T.HideToast` (TalentReminder.lua:68).
- **`Sparkle.lua`** — Quest-needed tooltip/nameplate highlight; no world-object 3D attachment. Entry points: `S.IsNeeded` (Sparkle.lua:50), `S.Hide` (Sparkle.lua:59), `S.ShowAtCursor` (Sparkle.lua:68).
- **`MinimapBtn.lua`** — Addon launcher button and drag positioning. Entry points: `QG:ApplyMinimapButton` (MinimapBtn.lua:156).
- **`MerchantSkin.lua`** — Dormant/gated vendor reskin implementation; not enabled capability. Entry points: `QG:ApplyVendorSkin` (MerchantSkin.lua:401).
- **`Optional.lua`** — Profiles, source selection, opt-in helpers and conditional adapters; includes explicit no-op remnants. Entry points: `QG.SaveProfile` (Optional.lua:52), `QG.LoadProfile` (Optional.lua:67), `QG.ListProfiles` (Optional.lua:79).
- **`Settings.lua`** — Standalone settings and game addon pages, sliders, profiles and controls. Entry points: `QG:ToggleWindow` (Settings.lua:619), `QG:OpenGameOptions` (Settings.lua:625).
- **`GuideFormat.lua`** — Structured guide format validation, decoding/encoding and waypoint parsing. Entry points: `GF.Clean` (GuideFormat.lua:79), `GF.Sum` (GuideFormat.lua:110), `GF.CleanStep` (GuideFormat.lua:265).
- **`GuideData.lua`** — Encoded illustrated built-in guide content. Data/local helper module; see file contents and consumer modules above.
- **`GuideViewer.lua`** — Illustrated guide UI, character matching, suggestions, progress, pins and active guide integration. Entry points: `GV.PlayerClass` (GuideViewer.lua:58), `GV.PlayerRace` (GuideViewer.lua:63), `GV.PlayerSide` (GuideViewer.lua:67).

## Complete settings-default appendix

Automatically transcribed from `Core.lua`'s `QG.DEFAULTS` and the player-facing labels in `Settings.lua`. This preserves every declared scalar default instead of silently leaving out less visible options. Raw names are implementation reference only. A declared option can be legacy, conditional or intentionally disabled as noted above; this table alone does not certify that an option is active. Saved values/migrations take precedence for existing players.

| Setting / player label where available | New-install default | Source |
|---|---|---|
| autoAccept (`enabled`) | `true` | Core.lua:149 |
| Welcome message (`welcome`) | `true` | Core.lua:150 |
| Auto-accept quests (`autoAccept`) | `true` | Core.lua:151 |
| Skip daily and repeatable quests (`skipRepeatable`) | `true` | Core.lua:152 |
| Skip low-level quests (`skipTrivial`) | `false` | Core.lua:153 |
| Auto-turn-in quests (`autoTurnIn`) | `true` | Core.lua:154 |
| Pick the best quest reward (`smartRewardPick`) | `true` | Core.lua:157 |
| Stop if a quest wants gold or items (`stopForCost`) | `true` | Core.lua:158 |
| Hold Shift to pause (`shiftPause`) | `true` | Core.lua:159 |
| autoContinue (`skipDialog`) | `true` | Core.lua:160 |
| Click through simple chats (`autoContinue`) | `true` | Core.lua:161 |
| Skip cutscenes you've seen (`skipSeenCutscenes`) | `true` | Core.lua:162 |
| questItems (`tracker`) | `true` | Core.lua:163 |
| Hide the game's quest tracker (`hideBlizzTracker`) | `true` | Core.lua:164 |
| Quest item buttons (`questItems`) | `true` | Core.lua:165 |
| Lock the tracker (`trackerLocked`) | `false` | Core.lua:166 |
| Implementation setting (`trackerScale`) | `1.0` | Core.lua:167 |
| Implementation setting (`trackerWidth`) | `360` | Core.lua:168 |
| Implementation setting (`questLog`) | `true` | Core.lua:169 |
| Implementation setting (`questLogScale`) | `1.0` | Core.lua:170 |
| Implementation setting (`textScale`) | `1.0` | Core.lua:171 |
| minimapButton (`minimapSkin`) | `true` | Core.lua:172 |
| Implementation setting (`minimapCoords`) | `false` | Core.lua:176 |
| vendorRepair (`vendorSellJunk`) | `true` | Core.lua:178 |
| Repair automatically (`vendorRepair`) | `true` | Core.lua:179 |
| Use guild funds first (`vendorRepairGuild`) | `true` | Core.lua:180 |
| Skip vendor confirmations (`vendorSkipConfirm`) | `true` | Core.lua:181 |
| Block duel requests (`blockDuels`) | `false` | Core.lua:183 |
| Block invites from strangers (`blockInvites`) | `false` | Core.lua:184 |
| Accept invites from friends (`acceptFriendInvites`) | `true` | Core.lua:185 |
| Accept invites from guildmates (`acceptGuildInvites`) | `false` | Core.lua:186 |
| Available quest marks (`mapAvailableIcons`) | `true` | Core.lua:188 |
| Show low-level available quests (`mapShowTrivial`) | `false` | Core.lua:189 |
| Objective area marks (`mapObjectiveSpawns`) | `true` | Core.lua:190 |
| Quest icons on the minimap (`mapMinimapIcons`) | `true` | Core.lua:191 |
| Turn-in marks for every quest (`mapTurnInIcons`) | `true` | Core.lua:192 |
| Merge crowded marks (`mapClusterIcons`) | `true` | Core.lua:193 |
| Quest info on mouse-over (`mapTooltips`) | `true` | Core.lua:194 |
| muteQuestieMessages (`suppressQuestieUI`) | `true` | Core.lua:195 |
| Remember places you visit (`recordOwnData`) | `true` | Core.lua:197 |
| Use only places I've visited (`useOwnDataOnly`) | `false` | Core.lua:200 |
| Block trade requests (`blockTrades`) | `false` | Core.lua:202 |
| Block guild invites (`blockGuildInvites`) | `false` | Core.lua:203 |
| Implementation setting (`compatRareScannerMap`) | `false` | Core.lua:204 |
| Show RareScanner icons on the quest log map (`rareScannerLogMap`) | `true` | Core.lua:209 |
| Let other addons handle duels and invites (`compatHandBackSocial`) | `false` | Core.lua:210 |
| Hide untracked quest marks (`mapHideUntracked`) | `false` | Core.lua:211 |
| Bankers on the map (`mapSvcBanker`) | `false` | Core.lua:212 |
| Auctioneers on the map (`mapSvcAuctioneer`) | `false` | Core.lua:213 |
| Stable masters on the map (`mapSvcStable`) | `false` | Core.lua:214 |
| Spirit healers on the map (`mapSvcSpirit`) | `false` | Core.lua:215 |
| Battlemasters on the map (`mapSvcBattlemaster`) | `false` | Core.lua:216 |
| Repair on the map (`mapSvcRepair`) | `false` | Core.lua:217 |
| Food vendors on the map (`mapSvcFood`) | `false` | Core.lua:218 |
| Reagent vendors on the map (`mapSvcReagent`) | `false` | Core.lua:219 |
| Ammo vendors on the map (`mapSvcAmmo`) | `false` | Core.lua:220 |
| Hide red error messages (`hideErrorSpam`) | `true` | Core.lua:222 |
| Faster auto-loot (`fasterLoot`) | `true` | Core.lua:223 |
| Max camera zoom-out (`maxCameraZoom`) | `true` | Core.lua:224 |
| Skip tutorials and tip pop-ups (`skipTutorials`) | `true` | Core.lua:225 |
| Hide action-bar gryphons (`hideGryphons`) | `false` | Core.lua:226 |
| Mute annoying sounds (`muteAnnoyances`) | `false` | Core.lua:227 |
| Zone level ranges on the map (`zoneLevels`) | `true` | Core.lua:232 |
| Reveal unexplored map areas (`revealUnexplored`) | `true` | Core.lua:233 |
| Fade the Quest Log while moving (`fadeMapMoving`) | `false` | Core.lua:234 |
| Hide the tracker in combat (`foldInCombat`) | `true` | Core.lua:236 |
| Fold the tracker in dungeons (`foldInInstance`) | `true` | Core.lua:237 |
| Fold finished quests (`foldFinished`) | `true` | Core.lua:240 |
| Timed-quest countdown (`questTimers`) | `true` | Core.lua:241 |
| Tracker hover tooltip (`trackerTooltip`) | `true` | Core.lua:242 |
| Implementation setting (`trackerSort`) | `"zone"` | Core.lua:243 |
| Decline quests shared by strangers (`declineSharedStrangers`) | `false` | Core.lua:245 |
| Decline quests shared in battlegrounds (`declineSharedBG`) | `true` | Core.lua:246 |
| Quest icons on nameplates (`nameplateIcons`) | `true` | Core.lua:249 |
| Quest icon on the target portrait (`targetPortraitIcon`) | `true` | Core.lua:250 |
| NPC mouse-over: quests they give or take (`npcGiveTakeTooltip`) | `true` | Core.lua:251 |
| Quest-type badges (`mapTypeIcons`) | `false` | Core.lua:252 |
| Only quests around my level (`mapLevelFilter`) | `true` | Core.lua:253 |
| Implementation setting (`mapNativePOI`) | `false` | Core.lua:254 |
| Marks on the game's world map (`mapWorldMapIcons`) | `true` | Core.lua:255 |
| Implementation setting (`mapAvailablePerQuest`) | `30` | Core.lua:256 |
| Implementation setting (`mapObjectivePerQuest`) | `4` | Core.lua:257 |
| Map marks button (`mapServices`) | `true` | Core.lua:259 |
| Flight masters on the map (`mapSvcFlight`) | `false` | Core.lua:260 |
| Innkeepers on the map (`mapSvcInn`) | `false` | Core.lua:261 |
| Mailboxes on the map (`mapSvcMailbox`) | `false` | Core.lua:262 |
| All trainers on the map (`mapSvcTrainer`) | `false` | Core.lua:263 |
| Vendors on the map (`mapSvcVendor`) | `false` | Core.lua:264 |
| Meeting stones on the map (`mapSvcMeeting`) | `false` | Core.lua:265 |
| Next-in-chain on hover (`mapChainTooltip`) | `true` | Core.lua:266 |
| Quest item drop rates (`mapDropRates`) | `true` | Core.lua:267 |
| Quest icons in NPC chat (`gossipQuestIcons`) | `true` | Core.lua:268 |
| Search any quest, NPC or item (`exploreSearch`) | `true` | Core.lua:269 |
| Zone quest browser (`zoneQuestBrowser`) | `true` | Core.lua:270 |
| Clickable quest links in chat (`chatQuestLinks`) | `true` | Core.lua:271 |
| Auto-accept dungeon quests (`autoAcceptDungeon`) | `true` | Core.lua:272 |
| Auto-accept PvP quests (`autoAcceptPvP`) | `false` | Core.lua:273 |
| Auto-accept event and holiday quests (`autoAcceptEvent`) | `true` | Core.lua:274 |
| Walking routes for wandering NPCs (`mapRoutes`) | `false` | Core.lua:275 |
| Implementation setting (`questSounds`) | `true` | Core.lua:277 |
| Implementation setting (`questSoundSet`) | `"quest"` | Core.lua:280 |
| Hide in raids (`hideInRaid`) | `true` | Core.lua:282 |
| xpWarnings (`showQuestXP`) | `true` | Core.lua:284 |
| Level-up and low-level notes (`xpWarnings`) | `true` | Core.lua:285 |
| Where to quest next (`nextHub`) | `true` | Core.lua:287 |
| Next zone in the tracker (`trackerNextHub`) | `false` | Core.lua:288 |
| Time to next level (`levelEstimate`) | `true` | Core.lua:289 |
| Turn-in route (`turnInRoute`) | `true` | Core.lua:291 |
| Next stop in the tracker (`trackerRouteLine`) | `true` | Core.lua:292 |
| Arrow to the next stop (`routeArrow`) | `false` | Core.lua:293 |
| Use flight paths (`routeFlights`) | `true` | Core.lua:294 |
| Trainer reminder (`trainerReminder`) | `true` | Core.lua:295 |
| Quest chain steps (`questChain`) | `true` | Core.lua:296 |
| Quest chain on hover (`questChainTooltip`) | `true` | Core.lua:297 |
| Chain reward hint (`chainRewardHint`) | `true` | Core.lua:298 |
| Leftover quest items (`leftoverMarks`) | `true` | Core.lua:299 |
| Class quest reminder (`classQuestReminder`) | `true` | Core.lua:300 |
| Implementation setting (`mapWindowScale`) | `1.0` | Core.lua:302 |
| Implementation setting (`mapWindowAlpha`) | `1` | Core.lua:303 |
| Implementation setting (`perfPreset`) | `"balanced"` | Core.lua:304 |
| perfBackgroundDB (`perfMinimapMoving`) | `true` | Core.lua:305 |
| Implementation setting (`perfMarkDensity`) | `"normal"` | Core.lua:306 |
| Build the quest database in the background (`perfBackgroundDB`) | `true` | Core.lua:307 |
| Share quest progress with your party (`perfPartySync`) | `true` | Core.lua:308 |
| Soul shard limit warning (`soulShardCap`) | `true` | Core.lua:309 |
| Implementation setting (`soulShardMax`) | `20` | Core.lua:310 |
| Delete extra soul shards button (`soulShardDelete`) | `false` | Core.lua:311 |
| Dungeon packing list (`dungeonPackingList`) | `true` | Core.lua:313 |
| Dungeon entrance marks (`mapDungeonMarks`) | `true` | Core.lua:314 |
| Escort quest warning (`escortWarning`) | `true` | Core.lua:315 |
| Party marks (`mapPartyMarks`) | `true` | Core.lua:316 |
| Town and bag reminders (`townReminders`) | `true` | Core.lua:318 |
| Town line in the tracker (`trackerTownLine`) | `true` | Core.lua:319 |
| Profession reminder (`professionReminder`) | `true` | Core.lua:320 |
| Profession line in the tracker (`trackerProfLine`) | `true` | Core.lua:321 |
| targetCard (`targetHelper`) | `true` | Core.lua:323 |
| Target card (`targetCard`) | `true` | Core.lua:324 |
| Lock the target card (`targetCardLocked`) | `false` | Core.lua:325 |
| Who sells this item (`whoSells`) | `true` | Core.lua:326 |
| Sellers on item tooltips (`whoSellsTooltip`) | `true` | Core.lua:327 |
| Alt-click an item to find sellers (`whoSellsAltClick`) | `true` | Core.lua:328 |
| Open the map on the nearest seller (`whoSellsOpenMap`) | `true` | Core.lua:329 |
| Seller line in the tracker (`trackerSellerLine`) | `true` | Core.lua:330 |
| Raid marks on quest targets (`questRaidMarks`) | `true` | Core.lua:331 |
| Mark in parties I do not lead (`raidMarksInParty`) | `false` | Core.lua:332 |
| Implementation setting (`raidMarkIcon`) | `1` | Core.lua:333 |
| junkSymbols (`junkMarks`) | `true` | Core.lua:335 |
| Junk symbol in bags (`junkSymbols`) | `true` | Core.lua:336 |
| Junk note on tooltips (`junkTooltip`) | `true` | Core.lua:337 |
| Offer to delete junk when bags are full (`junkDeleteWhenFull`) | `false` | Core.lua:338 |
| Limited-stock vendor watch (`stockWatch`) | `true` | Core.lua:339 |
| Also watch recipes and bags (`stockWatchAuto`) | `true` | Core.lua:340 |
| Stock marks on maps (`stockMapMarks`) | `true` | Core.lua:341 |
| Low-health warning (`lowHealthWarn`) | `true` | Core.lua:342 |
| Implementation setting (`lowHealthAt`) | `25` | Core.lua:343 |
| Flash the screen edges (`lowHealthFlash`) | `true` | Core.lua:344 |
| Play a warning sound (`lowHealthSound`) | `true` | Core.lua:345 |
| guidePanel (`guideOn`) | `false` | Core.lua:347 |
| Route panel (`guidePanel`) | `true` | Core.lua:348 |
| Route step in the tracker (`guideTracker`) | `true` | Core.lua:349 |
| Arrow to the route step (`guideArrow`) | `true` | Core.lua:350 |
| Advice along the route (`guideAdvice`) | `true` | Core.lua:351 |
| Hearth button on hearth steps (`guideHearthButton`) | `true` | Core.lua:352 |
| Auto-accept only the route's quests (`guideAcceptOnly`) | `false` | Core.lua:353 |
| Take the selected guide's flight for me (`guideAutoFly`) | `false` | Core.lua:354 |
| Set my hearthstone at the selected guide's inn (`guideAutoBind`) | `false` | Core.lua:355 |
| Carry on to level 60 (`guideFull`) | `true` | Core.lua:357 |
| Dungeon stops on the route (`guideDungeons`) | `true` | Core.lua:358 |
| Hardcore-safe route (`guideHardcore`) | `false` | Core.lua:359 |
| Leveling report (`levelReport`) | `true` | Core.lua:360 |
| partyShowSteps (`partyShareStep`) | `true` | Core.lua:362 |
| Show my party's guide steps (`partyShowSteps`) | `true` | Core.lua:363 |
| Say my level-ups in party chat (`partyAnnounceLevel`) | `false` | Core.lua:364 |
| Ask for help button (`guideHelpButton`) | `true` | Core.lua:365 |
| Put on upgrades (`autoEquip`) | `false` | Core.lua:367 |
| Also bind-on-equip upgrades (`autoEquipBoE`) | `false` | Core.lua:368 |
| Implementation setting (`townBagSlots`) | `4` | Core.lua:369 |
| Implementation setting (`townRepairAt`) | `25` | Core.lua:370 |
| Most gold when no upgrade (`rewardSellFallback`) | `true` | Core.lua:371 |
| Mark quests new to Forever (`markForeverQuests`) | `true` | Core.lua:372 |
| muteAnnoyances (`partyChat`) | `false` | Core.lua:373 |
| Implementation setting (`mapPinSize`) | `1.0` | Core.lua:374 |
| Implementation setting (`mapPinGlow`) | `0` | Core.lua:377 |
| Implementation setting (`mapPinFade`) | `1.0` | Core.lua:378 |
| Implementation setting (`mapPinSizeAvailable`) | `1.0` | Core.lua:382 |
| Implementation setting (`mapPinSizeTurnin`) | `1.0` | Core.lua:383 |
| Implementation setting (`mapPinSizeSpawn`) | `1.0` | Core.lua:384 |
| Implementation setting (`mapPinSizeMinimap`) | `1.0` | Core.lua:385 |
| Implementation setting (`mapPinSizeSlay`) | `1.25` | Core.lua:390 |
| Implementation setting (`mapPinSizeLoot`) | `1.37` | Core.lua:391 |
| Implementation setting (`mapPinSizeObject`) | `1.37` | Core.lua:392 |
| Implementation setting (`mapPinSizeEvent`) | `1.44` | Core.lua:393 |
| Implementation setting (`mapPinSizeTalk`) | `1.35` | Core.lua:394 |
| Implementation setting (`mapPinSizeInteract`) | `1.37` | Core.lua:395 |
| Quest area outlines (`mapAreaPolygons`) | `true` | Core.lua:399 |
| mapAvailableIcons (`mapShowAllQuests`) | `false` | Core.lua:401 |
| Marks on the map edge (`mapEdgeIcons`) | `true` | Core.lua:402 |
| Implementation setting (`mapIconCap`) | `0` | Core.lua:403 |
| Hide marks on continent maps (`mapHideOnContinent`) | `false` | Core.lua:404 |
| Fade marks near you (`mapFadeNearPlayer`) | `false` | Core.lua:405 |
| Hide marks in unexplored areas (`mapHideUnexplored`) | `false` | Core.lua:406 |
| Minimap button (`minimapButton`) | `true` | Core.lua:407 |
| Implementation setting (`minimapButtonAngle`) | `45` | Core.lua:408 |
| Implementation setting (`vendorSkin`) | `false` | Core.lua:412 |
| Implementation setting (`dataSource`) | `"auto"` | Core.lua:416 |
| Color marks by quest (`mapPinPerQuestColor`) | `true` | Core.lua:421 |
| Instant quest text (`instantQuestText`) | `false` | Core.lua:423 |
| Auto-accept resurrect (`autoRes`) | `false` | Core.lua:424 |
| Auto-release in battlegrounds (`bgRelease`) | `false` | Core.lua:425 |
| Auto-accept summons (`acceptSummon`) | `false` | Core.lua:426 |
| Easy item delete (`easyDelete`) | `false` | Core.lua:427 |
| Train all available skills (`trainAll`) | `false` | Core.lua:428 |
| Chat timestamps (`chatTimestamps`) | `false` | Core.lua:429 |
| Implementation setting (`chatCopy`) | `false` | Core.lua:430 |
| Implementation setting (`recentChat`) | `false` | Core.lua:431 |
| Auto-collect mail (`enhancedMail`) | `false` | Core.lua:432 |
| Implementation setting (`sellJunkExceptions`) | `true` | Core.lua:433 |
| Implementation setting (`classPortraits`) | `false` | Core.lua:434 |
| Implementation setting (`vendorPriceTooltip`) | `false` | Core.lua:435 |
| Implementation setting (`wowheadLinks`) | `false` | Core.lua:436 |
| Party members on your quests (`trackerPartyProgress`) | `true` | Core.lua:437 |
| Share daily quests with the party (`dailyQuestShare`) | `false` | Core.lua:438 |
| Lead-in quest warnings (`leadInWarnings`) | `false` | Core.lua:439 |
| Show quest and NPC IDs (`developerIds`) | `false` | Core.lua:440 |
| Mute other players' Questie chat (`muteQuestieMessages`) | `false` | Core.lua:441 |
| Mute more annoying sounds (`muteMoreSounds`) | `false` | Core.lua:442 |
| Implementation setting (`uiLocale`) | `"auto"` | Core.lua:443 |
| Implementation setting (`settingsProfiles`) | `true` | Core.lua:444 |
| boatTimes (`flightTimes`) | `true` | Core.lua:447 |
| Boat and zeppelin times (`boatTimes`) | `true` | Core.lua:448 |
| Unspent talent reminder (`talentReminder`) | `true` | Core.lua:449 |
| Talent advisor (`talentAdvisor`) | `true` | Core.lua:450 |
| Quest objects in tooltips (`questObjectSparkle`) | `true` | Core.lua:451 |
| Waypoint arrow (`waypointArrow`) | `true` | Core.lua:452 |
| Implementation setting (`worldMapUnlock`) | `false` | Core.lua:453 |
| Implementation setting (`worldMapScale`) | `1.0` | Core.lua:454 |
| Implementation setting (`unexploredTint`) | `false` | Core.lua:455 |
| Implementation setting (`battlefieldMap`) | `false` | Core.lua:456 |
| Weapon masters on the map (`mapSvcWeaponMaster`) | `false` | Core.lua:457 |
| Class trainers on the map (`mapSvcClassTrainer`) | `false` | Core.lua:458 |
| Profession trainers on the map (`mapSvcProfession`) | `false` | Core.lua:459 |
| Barbers on the map (`mapSvcBarber`) | `false` | Core.lua:460 |
| Transmogrifiers on the map (`mapSvcTransmog`) | `false` | Core.lua:461 |
| Game fonts on the tracker (`trackerGameFonts`) | `false` | Core.lua:462 |
| Season of Discovery runes (`sodRunes`) | `false` | Core.lua:463 |
| Show DBM marks on our map (`dbmMapDisplay`) | `false` | Core.lua:464 |

## Evidence and maintenance

Primary evidence is the loaded source and call paths listed above, not file names alone. Especially useful entry points are Core defaults/slash handlers, Settings pages, Provider normalization/eligibility/objective methods, Guide/GuideViewer active-guide methods, QuestLog rendering/actions, Optional helper bodies and explicit no-ops. Release evidence: CHANGELOG-2.0.8.3.txt through CHANGELOG-2.0.8.6.txt; historical recovery and deep-review reports are under `../../` and must be read with their version dates.

Before any feature suggestion: identify its existing module, player entry point and setting; distinguish missing feature from missing polish or broken wiring. Before a change: use current code and preserve saved data. After a change: update this handbook, changelog and the relevant evidence. Before claiming shipped: record the uploaded file/version and actual observed approval state. Before claiming works in-game: record a real client observation. Do not rerun already-passed unchanged scenarios just to produce activity.

## 2.0.8.7 visibility hotfix

Prepared: brighter outlined player marker at 34 pixels, above map pins. Both custom maps share this rendering. No full-map size or waypoint changes. New media: player_arrow_visible.tga. Publication tracked separately.

### Target card spacing repair — prepared, not released

The target card now uses a 420 × 416 layout, a short “Quest target” plaque and a separate wrapped quest name. Target names, objective progress, drop details and nearby entries have larger wrapped text areas. A thin separator replaces the overlapping nearby heading strip. Saved positions, targeting macros and combat restrictions are unchanged. Local layout checks only; in-game appearance remains unverified. This repair belongs to the upcoming UI release, not the arrow-only hotfix.

### Tracker scrolling — prepared, not released

The tracker height is capped to fit the screen. Its quest list and reminders scroll with the wheel or a scrollbar, while its heading stays in place. Quest-item buttons are shown only for fully visible rows. Scrolling pauses during combat so protected item buttons remain aligned. The former 25-quest display cap is raised to accommodate the full log. Saved position and collapse settings are preserved. In-game verification remains outstanding.

### Release 2.0.8.8 prepared
Tracker scrolling and target-card spacing are included. The rejected arrow replacement has been reverted to the previous map implementation. UNKNOWN blocked-action reports now capture a bounded call trace where available; the cause is not yet established or claimed fixed. Release receipt and live validation remain pending.

CurseForge confirmed “File uploaded successfully” for 2.0.8.8. Release / 1.60.1 / automatic publication after approval. Approval and live installation not yet observed. Blocked-action cause remains unresolved.

### 2.0.8.9 safety correction
Automatic raid marking is retired because SetRaidTarget is restricted. RM.Try never invokes it; mouseover/target auto-mark listeners and settings switches are removed. Native manual markers and QG quest icons remain. GuideViewer suppresses re-sending a waypoint inside its arrival radius, without completing the quest. This supersedes earlier automatic-marking descriptions. Prepared; focused checks and release receipt follow.

2.0.8.9: 16 focused assertions passed, including 300 repeated guide updates. CurseForge file 9656432 observed Processing, Release / 1.60.1, automatic publication after approval. Not yet confirmed installed or working in-game.

## 2.0.8.10 item and reward safety

Questing Gate 2.0.8.10 — Item and reward safety hotfix

- Junk selling rechecks the exact item, keep exceptions, junk status and lock state before each queued sale. Sorting or moving bag items will no longer make an old queued slot sell its replacement.
- Closing a merchant cancels that visit's delayed sales and repairs. Holding Shift or disabling the helper also stops pending work.
- Multiple-choice quest rewards are checked again immediately before selection. Missing item/equipment information leaves the choice to you instead of guessing.
- If the recommendation changes while loading, the new suggestion is shown before selection. Changing quests, closing the interaction or switching automation off cancels stale work.
- Reward success is reported only after the game confirms the quest turn-in. Vendor sale text describes requests rather than claiming unconfirmed proceeds.

Saved settings, quest progress and addon integrations are preserved. Includes earlier 2.0.8.9 raid-mark restriction and guide-arrival corrections, plus 2.0.8.8 tracker scrolling and target-card spacing.

Checked with 29 focused simulated scenarios using the actual changed code. These are not a full in-game certification. The broader review and remaining display/integration repairs continue separately.
WoW Forever 1.60.1. QuestieDB remains the quest database dependency; existing optional integrations are unchanged.

Automatic reward selection now requires complete cached choice/comparison information. Advice can remain visible while information loads; if automatic selection cannot be justified, the player chooses manually. No saved-data reset is needed.
