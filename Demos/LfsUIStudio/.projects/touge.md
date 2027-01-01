# The Touge project

A 1v1 cat-and-mouse duel with a live gap bar along the track. One car leads and the other chases: the leader wins a round by pulling out past the escape gap or defending past the attack zone to the round finish, while the chaser wins by overtaking or staying on the leader's bumper at the finish. Roles swap after each round, and completed matches are saved in SQLite for standings, win streaks, head-to-head records and match history.

## Running

- **LfsUI Studio**: open `touge.lfsproj` and choose Run > Run in LFS.
- **LfsUI Runner**: `LfsUIRunner.exe .projects\touge.lfsproj`, then *Run in LFS*.
- **Track**: any circuit with a path (`trackPath`), and open configurations too (falls back to longitudinal distance along the chaser's heading when the track has no path).
- **Single player**: add one or more AI drivers, open *Touge* (or type `/i duel <name>`) and start a duel. You can lead or chase against any AI driver on track.
- **Host mode**: made for it too. Every player gets the HUD, the live gap bar, banners and menus. Non-admin drivers can challenge another player (who accepts with `/i accept` or the *Accept* button); only the host or an admin changes the match rules or starts duels between other cars.

It sends no commands to the server: duels run alongside normal driving.

## Rules

| Rule | Effect |
|---|---|
| Pairing | Pick Lead and Chase in the *Touge* menu, or type `/i duel <name>`. In host mode a non-admin challenge waits up to 30 s for `/i accept` or `/i decline` |
| Staging | Both cars must drive at 20 km/h or more with the leader ahead within 50 m. A 3 s rolling countdown (`3..2..1..GO!`) starts the round |
| Escape | Leader wins the round by pulling out to the escape gap (50 m by default; 30 m or 80 m in the menu) and holding it for 1.5 s |
| Overtake | Chaser wins the round by passing the leader by 3 m or more and holding the lead for 1.5 s |
| Round finish | When the leader covers the round distance (1 lap by default; 500 m or 1 km in the menu), the chaser wins if within the 15 m attack zone; otherwise the leader defends |
| Role swap | After a 5 s break, Lead and Chase swap roles for the next round. First to 2 round wins (Best of 3; configurable to 1 round or Best of 5) wins the match |
| Ramming fouls | A rear-end contact by the chaser at 6 m/s or more (with at least 70% of the closing speed) gives a warning; a second ram in the round, or a single ram at 12 m/s or more, awards the round to the leader |
| Reset & leaving | Resetting the car during a live round awards the round to the opponent. Leaving the race cancels in Round 1 staging, or forfeits the match once live or past Round 1 |

A race restart, the end of a race or a track change cancels the duel in progress. Round timers pause when LFS stops sending car updates for 1 s.

## Languages
In host mode each player reads the screens and messages in the language of their LFS: English, Dutch, French, German, Greek, Norwegian, Spanish or Turkish. Without host mode LFS does not tell it, and the setting `LANGUAGE` counts; the news for other projects is written in it too. The speed to drive while staging is in km/h or mph, as [each player chose](../LfsUIRunner.md#commands-in-lfs).

## Screens

| Screen | Kind | Opens | Shows |
|---|---|---|---|
| TougeHud | overlay | at start (`/i hud` toggles) | Round number, Lead vs Chase and match score. Below: your role (`LEAD`/`CHASE`), live gap, distance covered and current zone |
| GapBar | overlay | during a duel | Live visual gap meter from `PASS` through the attack zone to the escape gap, with hold countdowns |
| Banner | overlay | by itself | Countdown (`3`, `2`, `1`, `GO!`), round outcomes (`LEAD ESCAPED!`, `CHASE OVERTAKE!`, `ON THE BUMPER!`, `RAM FOUL!`) and match winner |
| Touge | menu | `/i touge` or *Touge* on the HUD | Cars on track with *Lead*/*Chase* pickers, head-to-head record, rule toggles (*Best of 3*, *Gap 50m*, *1 lap*), *Swap*, *Start*/*Accept*/*Cancel*, and links to *Standings* and *History* |
| Standings | menu | *Standings* or `/i standings` | All-time or per-track leaderboard with wins, losses, win % and current win streak |
| History | menu | *History* or `/i history` | Completed duels newest first with track, winner, score and loser |

## With other projects

Who won a match is told as the message `news`, `{ kind: "win", text }`, which [discord](discord.md) writes to a channel; nothing of two AI drivers. Off with the setting `TELL_NEWS`.

## Data

Kept in `touge.data\<server>`, beside the project:

- `data.db` (SQLite): table `matches` (`played_at`, `track`, `winner_key`, `winner_name`, `winner_car`, `loser_key`, `loser_name`, `loser_car`, `winner_score`, `loser_score`, `escape_gap`, `round_dist`), indexed by track, winner and loser.
- `settings.json`: match length, escape gap and round distance choices.

A driver's duels go by the LFS user name, else the player name. In single player the program remembers yours from the last time online.

## The script
- **Texts**: `TEXTS`, each with its languages. For another one add its code (`fr`, `it`...) to each text and to the setting's list.

- **Database and saved data**: creates the `matches` table and indexes; `readSaved`, `writeSaved`, `saveSettings`.
- **State**: `sessions` by ucid, `cars` by plid, cached `trackPath`, active `match` and `pending` challenge.
- **Helpers**: `ensureSession`, `shortName`, `ucidKey` and `carKey` (whose duels they are), `ensureTrack`, `setBanner`, `setGapBarVisible`.
- **Track geometry and gap calculation**: `measureGap` uses wrapped `trackPosition` along `trackPath()` with `aheadOf` as fallback on open tracks.
- **Statistics (SQLite)**: `recordMatch`, `getH2H`, `loadStandings`, `loadHistory`.
- **Duel engine**: `startMatch`, `cancelMatch`, `winRound`, `finishMatch`, `advanceMatch`.
- **Rendering**: `formatGapBar`, `updateGapBar`, `hudTextFor`, `refreshTougeMenu`, `refreshStandingsMenu`, `refreshHistoryMenu`.
- **Actions and challenges**: `requestDuel`, `acceptChallenge`, role/rule click handlers, `requireRights`.
- **Events**: `onCommand`, `onPlayerJoin`, `onPlayerLeave`, `onCarUpdate`, `onContact`, `onCarReset`, `onRaceStart`, `onRaceEnd`, `onTimer`.

## Test

`LfsUIRunnerCon.exe .projects\touge.lfsproj test=1`: 364 checks. Idle HUD, menu navigation and text fit (`checkFit`), role picking and rule cycling, staging preconditions, escape and overtake wins with hold timers, role swapping with AI sharing `ucid 0`, defend vs on-the-bumper finish wins, contact blame and ramming fouls, car resets, pause detection, leaving during staging vs live forfeit, SQLite and settings persistence across restarts, track filter and track change cancellation, host-mode challenges/declines/accepts and admin rights, AI racing, `reload()`, and a duel in each language.
