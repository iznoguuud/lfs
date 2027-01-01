# The Archive project

Keeps the results of every multiplayer replay LFS has saved: a menu lists the races, a click shows the results of one, and a page tells what you did in all of them: wins, podiums, your best lap for each track and car. A replay you delete later leaves its race in the archive.

## Running
- LfsUI Studio: open `archive.lfsproj` and press F9 (*Run in LFS*).
- LfsUI Runner: `LfsUIRunner.exe .projects\archive.lfsproj`, then *Run in LFS*.

It needs no host, and is for one driver, at this computer. It reads the replays in LFS's `data\mpr`, so have LFS save them: its options have a choice for that.

`/i archive` opens the menu.

## What it keeps
- **Every finished race of a multiplayer replay**, with all its results. LFS writes these into the replay as the race ends, so a replay that ends earlier has none and is left out.
- **Each race once**, however many replays there are of it: LFS writes when a race began.
- **Not from replays**: how the cars drove, which only LFS can show, and whether it was a qualifying, which a replay does not tell. Replays of single player have no results.
- **When it looks**: as it starts, after each race, and as the menu opens. Only replays that are new or were written again are read, 20 in one go, so a folder with hundreds takes some seconds the first time and the game goes on meanwhile.
- **Your races** are those of your LFS user name. In single player LFS tells none: the last one it told counts.

| Setting | Does |
|---|---|
| LFS user name whose places and bests are shown | for another driver's statistics; empty: yours |
| Tell how many new races were found | the message after a race |

*Settings* in LfsUI Runner changes them ([more](../LfsUIRunner.md#settings-of-a-project)).

## Screens
| Screen | Kind | Opens with | Shows |
|---|---|---|---|
| Races | menu | `/i archive` | eight races a page, the newest first: when, where, how many cars, the winner, your place |
| Race | menu | a click on a race's date | its results, ten a page: the time behind the winner or the laps, the best lap, the pit stops; you in yellow |
| Statistics | menu | *Statistics* | races, laps, wins, podiums, average place; the best lap for each of the eight tracks and cars you raced most. A disqualification counts for none but the best laps |

## Data
`archive.data\<server>\data.db` beside the project: `races` (when, track, length), `results` (a row for each driver) and `files` (the replays read, and when LFS wrote them).

## The script
- **Reading the replays**: `look` (which ones are new, by `lfsFiles`), `readSome` (a portion, then `setTimeout` for the next), `keep` (`loadReplay`, and its results into the database).
- **Texts**: dates, times, what somebody was behind.
- **Screens**: `fillRaces`, `fillRace`, `fillStatistics`, `setArrows` for a list longer than its menu.
- **Buttons** and **Events**.

## Test
The test (38 checks) makes replays with `replayFile`, as LFS writes them: races, one saved twice, one still running, a damaged one, one by hours, laps behind and a disqualification. It looks at the three menus, scrolls them, has 45 replays read in portions, and starts anew for another driver.
