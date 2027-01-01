# Clean Sweep [Forever]

**Finish every quest in a zone before you move on.** A questing guide for World of Warcraft: Forever, in English and German.

Most leveling guides take you to the next zone as fast as they can and leave quests behind. Clean Sweep does the opposite: it leads you through all the quests of a zone, one after the other, and only then on to the next one. No daily or weekly quests, no race to the top level.

> **Early version.** So far it covers humans in Northshire, Elwynn Forest with Stormwind, Westfall and Loch Modan. Westfall and Loch Modan have not been played through in the game yet. More zones and races will follow.

## What it does

- **One step at a time.** The window shows what to do right now, who to see and what happens there. Nothing about what comes later.
- **A fixed order, written by hand.** The next step depends only on what you have done, never on where you stand. If you die, visit a vendor or log out, you carry on where you were.
- **What to get in this area.** All your quests around you in one list, with the numbers on the right: red below half, yellow from half on, green when complete.
- **Zones one by one.** Choose the zone you want to do; your place in every zone is remembered.
- **Quests instead of grinding.** Goals with enemies that are too strong for you wait, other quests come first.
- **Direction arrow** and a round icon on the world map for the current target.
- **Class quests** as soon as your level is high enough. The way to your class trainer is shown for your first spells and once in Stormwind.
- **Flight points:** the way to the flight master, and a hint to fly when it is clearly shorter.
- **Talents:** from level 10 a suggestion for leveling right in the talent window, so far for warlocks.
- **Notes:** write down what helps you at a person or a goal. Some hints come with the addon.
- **Professions.** Choose two main professions at the start. Clean Sweep leads you to the trainers, and the quests of these professions belong to your way.
- **Group quests** are taken along and suggested once you have a real chance. If you join a group, they come sooner.
- **Nothing gets lost.** The list of the whole zone shows what is done, what is open and what you have missed so far, and you can go through everything again from the start.
- **Takes and hands in quests** by itself if you like. If there is a choice of rewards, you always choose yourself.

Needs [NexusDB](https://github.com/AndreasWagner-ux/NexusDB), the shared database. It is a separate download, see Installation.

## Commands

| Command | What it does |
|---|---|
| `/sweep` or the minimap button | shows or hides the window |
| `/sweep zone` | all quests of the zone |
| `/sweep zones` | choose the zone |
| `/sweep note` | writes a note for the current step |
| `/sweep setup` or right-click on the minimap button | opens the setup |
| `/sweep restart` | goes through the list again from the start; what is done stays done |
| `/sweep reset` | puts all windows back in their place |

Arrow: right-click switches it off, Shift + drag moves it.

## Installation

1. Download `CleanSweep-x.y.z.zip` from the [releases](https://github.com/AndreasWagner-ux/CleanSweep/releases) and copy the folder `CleanSweep` to `World of Warcraft\_forever_\Interface\AddOns\`.
2. **Clean Sweep also needs NexusDB.** It is not in this zip: get `NexusDB-x.y.z.zip` from the [NexusDB releases](https://github.com/AndreasWagner-ux/NexusDB/releases) and copy all its folders to the same AddOns folder. Without NexusDB, Clean Sweep does not load.
3. Restart the game.

## Something wrong?

Quest data for a new game is never perfect. If a step sends you to the wrong place, please [open an issue](https://github.com/AndreasWagner-ux/CleanSweep/issues) with the name of the quest, your class and your level.

## Credits

- Quest data from [QuestieDB](https://github.com/Questie/QuestieDB) (GPLv3). Clean Sweep is not made or supported by the Questie team.
- Spells, professions and trainers from [NexusDB](https://github.com/AndreasWagner-ux/NexusDB), see its credits.

## License

GPL-3.0-or-later, see [LICENSE](LICENSE).
