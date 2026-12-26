# The Career project

`career.lfsproj` gives every driver a career. Driving earns XP: points for each lap, more for a clean lap and a growing bonus for a streak of clean laps, more again for beating your own best clean lap in the same car on the same track. A contact you caused or a penalty costs XP, and any incident spoils the lap and ends the streak. XP gives levels, levels give titles from Rookie up to Legend; a level-up and a personal best are told to the driver. A HUD at the top of the screen shows your title, level, XP towards the next level and streak; menus show your own figures and the ranks of every driver. Careers are kept between runs in the project's database.

## Running

- **LfsUI Studio**: open `career.lfsproj`, then Run > Run in LFS. The project must be saved to a file: the careers are kept beside it.
- **LfsUI Runner**: `LfsUIRunner.exe C:\path\career.lfsproj` next to LFS with InSim open (`/insim=29999`).
- The screens and messages are for the driver at the computer the runner runs on. The race logic covers every car it sees: the other drivers get careers too, keyed by their player name, and appear in the ranks, but they get no messages. In LfsUI Runner's host mode, when this LFS hosts the server, every player has their own screens and messages. Nothing else here needs a host: the project sends no LFS commands.

Its points are settings: *Settings* in LfsUI Runner changes them ([more](../LfsUIRunner.md#settings-of-a-project)).

## Rules

| What | XP |
|---|---|
| Each lap completed | +10 |
| A clean lap | +15 more |
| Streak: each clean lap in a row before this one | +5 more, up to +50 |
| A clean lap beating your best in that car on that track | +25 more |
| A contact you caused | -20 |
| A penalty (drive-through, stop-go, 30 s, 45 s) | -30 |

- **Spoiled laps**: a contact (caused or not), an object hit, a car reset, a penalty or a hotlap violation spoils the lap in progress: it earns only the lap's 10 XP, sets no best, and the streak ends at once.
- **Who caused a contact**: the car whose speed towards the other is at least 70% of both cars' together, at a closing speed of 2 m/s or more. A shared contact costs nobody XP. The same pair touching again within 3 seconds is one contact.
- **Bests**: kept per driver, track (the full name: `BL1` and `BL2` are separate) and car. The first clean lap in a car on a track sets the mark without a bonus.
- **Cars already driving** when the script loads: their lap in progress was not seen whole, so it earns only the lap's 10 XP ("partly seen"). Joining the race starts a new streak.
- **Race starts and restarts**: the lap begun before one is gone, with whatever spoiled it; the streak goes on.
- **Levels**: level 2 takes 100 XP, and each next level takes 50 XP more than the one before (level 3 at 250, level 4 at 450, ...), up to level 50. Losing XP never takes you below the start of the level you reached.
- **Titles**: Rookie (level 1), Novice (3), Amateur (6), Club racer (10), Semi-pro (15), Pro (20), Expert (26), Master (33), Champion (41), Legend (50).
- **AI drivers** of this computer get no career; drivers on other computers are counted as they are named.
- The points are settings, the other numbers constants at the top of the script.

## Screens

| Screen | Kind | Opens with | Shows |
|---|---|---|---|
| Hud | overlay, shown at start | `/i hud` (on and off), its *Hide* button | title, level, XP within the level and the level's span, streak, the last lap's or incident's XP; buttons Career, Ranks, Help, Hide |
| Career | menu | `/i career`, `!career`, the HUD's *Career*, the Ranks menu's *Career* | your title and level, XP and what the next level needs, laps and clean laps, streak and best streak, personal bests, contacts caused and penalties, your rank, your best clean laps on this track |
| Ranks | menu | `/i ranks`, `!ranks`, the HUD's *Ranks*, the Career menu's *Ranks* | the top 10 drivers by XP (title, level, XP), the number of drivers, and where you stand |
| Help | menu | `/i help`, `!help`, the HUD's *Help* | how XP is earned and lost, the titles, the commands |

## Data

The careers are in the project's SQLite database, `career.data\<server>\data.db` beside the project file:

- `careers`: one row per driver (`driver` is `u:` and the LFS user name, or `p:` and the player name for other computers' drivers and one never online): name, XP, laps, clean laps, streak, best streak, personal bests, contacts caused, penalties, last change.
- `bests`: the best clean lap of each driver, track and car, in milliseconds.

`career.data\<server>\user.json` keeps this computer's LFS user name: single player has none, so the career of the last time online goes on there. Never online, the player name is taken.

Each change is written at once. Delete the folder to start every career again.

## The script

- **Settings**: the XP of each rule, the blame share, the level curve, the titles, the menus' row counts.
- **State**: `sessions` by ucid, `cars` by plid (career key, car, whether the lap is partial or spoiled), `careers` cached by key.
- **Database**: the `SQL` texts; `careerOf` (cache, else database, else a new career), `saveCareer`.
- **Levels and titles**: `levelStart`, `levelOf`, `titleOf`; `addXp` (the floor of the level reached, the level-up message).
- **Helpers**: `tell`, `repeated`, `setRow`, `lapText`, `userOf` (the user name, in single player the one kept), `sessionKey` and `driverKey` (user name, player name, or none for AI), `refreshDriver`.
- **HUD**: `updateHud`, `toggleHud`.
- **Menus**: `openCareer` / `fillCareer`, `openRanks` / `fillRanks` (global values) / `fillOwnRank`.
- **Laps**: `onLap` (the lap's XP and message), `checkBest`, `spoil`, `charge` (XP taken for a contact or a penalty).
- **Race events**: `onPlayerJoin`, `onPlayerLeave`, `onRaceStart`, `onContact` (blame), `onPenalty`, `onObjectHit`, `onCarReset`, `onHotlapViolation`.
- **Connections, commands and buttons**: `onSessionStart`, `onSessionEnd`, `onTimer` (the ranks rebuilt once a second after a change; a HUD whose user name came late), `onCommand` (`career`, `ranks`, `hud`), `careerClick`, `ranksClick`, `hudClick`.
- **Help values**: the help text's numbers set from the settings at load.

## Test

The test checks laps, spoiled laps, contacts, penalties, levels, the menus and commands, then the careers kept in a second run, a race restarted, and single player: 78 checks.
