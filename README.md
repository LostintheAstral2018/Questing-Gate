# Questing Gate

**Less digging through menus. More time adventuring.**

Questing Gate brings your quests, maps, tracker, and leveling guides together in a black-and-gold interface made for **WoW Forever 1.60.1**.

## Pick your next adventure

- **Keep your quests close.** Open the Quest Log with **L**, read a quest, check its rewards, and choose what to track.
- **Find your way.** Use the World Map and minimap for known quest locations, turn-ins, and useful town services. Set a waypoint when you want directions.
- **Plan your next stop.** Check **Turn-in route** for quests already in your log, or **Where to quest next** for suggested questing areas.
- **Get ready for a dungeon.** Open **Dungeon Packing List** to check known quests and what you may need before you go.
- **Follow a leveling guide.** Open the illustrated guide with `/qg book`, or use the guide tools to make and share your own route.
- **Check your bags.** Use **Item Assistant** to look up known quest uses and sellers, protect an item from junk selling, or watch limited vendor stock.
- **Quest with friends.** **Party Plan** uses available party progress to show quests you can work on together.
- **Keep your own journal.** Turn on **Adventure Recap** to save new quest turn-ins and milestones on your character.

Quest locations and suggestions depend on the information available to the addon. Some quests or locations may be missing, and travel times are estimates.

## Check this build in WoW Forever

With WoW closed, replace the **QuestingGate** folder in `Interface\AddOns` with the folder inside the ZIP. Keep QuestieDB enabled and leave your `WTF` folder in place. Check that the AddOns list says **2.1.27**.

1. Talk to an NPC that previously stalled. Watch for the dialogue, the quest window, acceptance, the reward page, and the turn-in confirmation. Check that the pickup marker clears and that the turn-in marker clears on each map after completion. Note any pause at the moment you accept or hand in the quest.
2. Loot a quest item, turn in a quest, and cross into another zone. Note which action stutters and whether **L** or **M** was open.
3. Click the minimap face, then its tracking and zoom buttons. The gold trim and compass should stay visible, and the buttons should still work.
4. Click a quest marker in **L** and **M**. Try Shift-click and right-click as well. Zoom in on blue quest areas to check for one icon in each visible area and no extra icon for that same objective.
5. Open the tracker, `/qg book`, Dungeon Preparation, and settings. Note any panel that still looks out of place.

If a quest stalls, type `/qg diag`, then `/reload` once. Send `WTF\Account\<your account>\SavedVariables\QuestingGate.lua` with the quest name. You can capture the stall even if there was no error popup.

## Quest pickup in 2.1.26

Automatic pickup now gives the NPC and quest windows a moment to open. It checks that you are still on the same quest before acting. If pickup gets stuck, try `/qg off` for manual pickup and report the quest/NPC and what stayed on screen. This timing change still needs an in-game check against the reported problem.

## Quest-area markers in 2.1.25

The Quest Log and World Map can read the game’s quest areas and place marks inside them. Existing marks stay visible while this happens. Very small or narrow areas may be missed, and placement still needs an in-game check. Quest givers, turn-ins and your own waypoints keep their separate marks.

## Set it up your way

Choose the helpers you want: quest pickup and turn-in, quest item buttons, reward suggestions, repairs, junk selling, sounds, and more. Review each setting before turning it on. Type `/qg off` to switch off quest automation.

Type `/qg` for settings, or use **Esc → Options → AddOns → Questing Gate**. Adjust the tracker’s size, text, and transparency to suit your screen.

## Get started

1. Install **Questing Gate** and the **WoW Forever version of [QuestieDB](https://www.curseforge.com/wow/addons/questiedb)**.
2. Enable both addons on the character screen.
3. Press **L** for the Quest Log, **M** for the map, or type `/qg` for settings.

**QuestieDB is required.** Other addons are optional. Keep your saved settings and progress when updating.

## Need a hand?

Leave a comment on this page with your addon version, quest name, what you clicked, and what happened. `/qg feedback` helps you write and copy a report; you choose where to post it.

Check the **Files** tab for downloads and each version’s changes. In **2.1.22 and later**, try numbered route stops, distinct objective markers, and `/qg unlocks` for selected class quest chains.

Looking after a guild too? Try **[Guild Gate](https://www.curseforge.com/wow/addons/guild-gate)**.
