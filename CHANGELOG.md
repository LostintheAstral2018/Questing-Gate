# Questing Gate 2.1.27-beta.29

- Click a full tracker heading such as Cooking or Stormwind City to fold just that section. Each character remembers the folded headings. Mouse-wheel scrolling follows rows. Dragging and saved placement are unchanged.
- Hover a quest on the tracker or in L to compare your party. Open Party quests in L or type /qg party quests for the combined list. Enable party progress and sync on both clients. Completion sharing is a separate opt-in for quests in current party logs. Not started means the reporting character has neither an active entry nor a completion flag. Abandoned or reset quests can also meet that definition. Missing reports show Unknown.
- New characters start with optional features off. Use /qg setup to select a character profile, or Later to resume after login. Existing settings remain in place until you choose to save. Use /qg for individual controls.
- L resolves the focused zone on opening and refreshes after layout. Both maps refresh RareScanner markers and use their texture coordinates. Client quest art and objective portraits have local fallbacks. The minimap skin follows native compass and mask changes.
- Optimize guide travel now lives under Leveling guides. It compares up to 12 actionable stops using world distance. Terrain and combat time are outside that estimate. The separate turn-in route is retired.
- Quest updates share a delayed redraw. NPC windows have more time to become ready without repeating a command.
- Enable the Social Diary option to show local turn-ins alongside its journal. The companion reads Questing Gate records only and does not import into Social Diary history.

Offline checks cover simulated behavior. Please verify the changes on WoW Forever 1.60.1 with QuestieDB, including first opens, party sharing, and repeated NPC interactions.

# Questing Gate 2.1.27

- Minimap quest pins return after the map briefly hides. The gold trim follows the minimap if the game changes how controls are stacked.
- Click a marker in **L** to open its quest while keeping your current zone. Click a marker in **M** to highlight it on the map. Shift-click or right-click to set a waypoint.
- When the game confirms a pickup or turn-in, quest markers update on the minimap and both maps. Centered objective markers replace extra points for the same objective when the blue area is ready.
- Automatic pickup and turn-in give the quest window time to open. A manual pickup or turn-in cancels a matching automatic action that is still waiting.
- Quest updates and zone changes trigger fewer repeated map checks.

For **WoW Forever 1.60.1**. **QuestieDB is required.** Offline checks passed. The reported NPC stalls, minimap switching, blue-area placement, and in-game stutter remain open for verification.

# Questing Gate 2.1.26

- **Give the quest window time to open.** Automatic quest pickup now waits briefly for the NPC and quest windows to finish opening before choosing or accepting a quest.
- **Keep each click on the right quest.** Pending pickup stops if you close the window, switch NPCs or quests, enter combat, or accept the quest yourself. Repeated offer updates share one pending action.
- Your repeatable, low-level, PvP and guide-only pickup settings still apply. Item-start quests keep the game's own popup.

This addresses a pickup timing problem found in offline checks. Scott's reported case—the NPC appears to talk but the quest page does not open, with moving out of line of sight and trying again usually helping—still needs an in-game check. It is not yet confirmed resolved.

Includes 2.1.25's map updates. Blue-area centering remains unverified; very small or narrow areas may be missed. The earlier tracker, minimap and performance reports remain open.

For **WoW Forever 1.60.1**. **QuestieDB is required.**

# Questing Gate 2.1.25

- **Quest-area markers.** The Quest Log and World Map can now use the game's quest areas to place a marker inside each area they find, near the middle.
- **Keep the map usable while it reads.** Existing marks stay visible while the map reads the areas a little at a time. That work stops when the map closes or combat starts.
- **Keep your other marks.** Quest givers, turn-ins and waypoints stay separate from area markers.
- Includes the quest, map and plain-language updates from 2.1.24.

**Still needs an in-game check:** this is a new way of placing area markers, not a confirmed fix for blue-area centering. Very small or narrow areas may be missed. Minimap visibility, unexpected pin movement, stuttering and the cause of reported disconnects remain open.

For **WoW Forever 1.60.1**. **QuestieDB is required.**

# Questing Gate 2.1.24

- Clearer addon notes and troubleshooting messages.
- The leveling report now says **Update time** when getting your total time played.
- Includes the map changes from 2.1.23.

Map appearance and any effect on stuttering still need an in-game check. One centered icon in every blue quest area remains unfinished. The cause of reported disconnects is still unknown.

# Questing Gate 2.1.23

- **Less repeated work while updating map marks.** The map checks each quest’s progress once per refresh and reuses the result when choosing markers and off-map arrows.
- **Progress still updates.** The next refresh picks up new quest progress.
- Includes the Class Unlocks, map controls, and objective markers from **2.1.22**.

Map appearance and any effect on stuttering still need an in-game check. One centered icon in every blue quest area remains unfinished. The cause of reported disconnects is still unknown.

# Questing Gate 2.1.22

- **Find class quests.** Open `/qg unlocks` or **Browse → Class quests → Unlocks** for 29 selected quest chains across nine classes. The full class quest list is still available.
- **Read your map at a glance.** Suggested Order stops have numbered markers. Quest objectives use different icons for things such as fighting, looting, talking, and escorting. A small × count means several quests share a marker.
- **Keep your place on the map.** The Quest Log and World Map open on your active quest. Selecting a quest or numbered stop on the custom World Map keeps you on that map.
- **Keep quest marks up to date.** Tracking changes refresh objective marks. Crossing into a new zone clears the old zone’s minimap marks.
- **Cut down repeated checks.** Leveling, looting quest items, and making quest progress do less repeated work.

**Still being checked in game:** missing or moving minimap marks, stuttering, and icon placement inside blue quest areas. One centered icon in every blue area is still unfinished. The cause of reported disconnects is still unknown.
