# Quest pickup timing — 2.1.26

Scott reports no visible errors; breaking line of sight and retrying usually works. Scott clarifies that the quest page never opens even though the NPC appears to be talking. The affected NPC/quest and installed version remain unspecified. Exact in-game cause is unconfirmed.

## Implemented

Automatic gossip selection, legacy quest greeting selection and offer acceptance run 0.10 seconds after event dispatch. A single pending ticket is tied to the current phase, NPC identity and quest ID. Re-checks happen before acting. Closing the interaction, accepting, combat, leaving the world and changing pages cancel stale work. A continuing gossip-close event preserves a newly opened offer. No timer means manual controls are left to the game; no inline fallback and no blind retry loop. Existing shared-quest blocking remains independent of automation pause.

## Evidence and limits

The exact 2.1.25 public ZIP was used as the baseline. Simulated native handler timing reproduces an early-accept failure without a Lua error. The new production module passes 41 focused checks and the unchanged area-marker module passes its 22 checks. Native UI boundaries, network timing and line of sight are simulated, not measured in game. This is evidence for the timing repair, not proof that Scott's exact case is fixed.

Blizzard UI source mirror inspected on branch `forever`:
- Interface/AddOns/Blizzard_UIPanels_Game/Mainline/QuestFrame.lua, blob a8d6d67a8a060af5451e75df26e708e8d158c642: QUEST_DETAIL prepares the native detail panel during event dispatch.
- Interface/AddOns/Blizzard_UIPanels_Game/Shared/GossipFrameShared.lua, blob a8d28c8a9d0b1b29b4dbee5df66513066099f838: showing/hiding native gossip changes the active interaction; continuing transitions are distinct from closing it.
- Interface/AddOns/Blizzard_APIDocumentationGenerated/GossipInfoDocumentation.lua, blob 16929e1ed1539cc6b574d49992ba89de3165951b: GOSSIP_CLOSED carries interactionIsContinuing.
These source reads do not prove Scott's installed game build or actual event ordering.

## Scott's game check

1. Install 2.1.26 with the Forever QuestieDB, keeping saved settings.
2. Retry the same quest/NPC at the same position and repeat several pickups, including an NPC offering more than one quest.
3. Try ordinary pickup, then Shift pause or /qg off for manual pickup. /qg on restores automation.
4. Close the dialog quickly or switch NPCs; no old quest should be accepted afterward. Check repeatable, PvP and guide-only settings you use.
5. Record the quest/NPC, visible window, version and whether moving changes the result if it still sticks. /qg errors can be empty even when the interaction fails.

Do not close the reported issue until Scott confirms the result. Blue-area centering, minimap/pin movement and performance attribution remain separately open.
