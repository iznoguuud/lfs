# The Season project

A championship: a calendar of races, points for the places, a point for the fastest lap, and standings kept from race to race. Every driver in LFS's results counts, the AI drivers too, so a season can be driven alone against them or on a server.

## Running
- LfsUI Studio: open `season.lfsproj` and press F9 (*Run in LFS*).
- LfsUI Runner: `LfsUIRunner.exe .projects\season.lfsproj`, then *Run in LFS*.

It needs no host: it only listens to the races. Choosing the track and the laps in LFS is up to you (or the host).

## A season
1. `/i season new Winter cup`
2. `/i season add BL1 5 SO1R 4 KY3 10`: the rounds, each a track and its laps (laps may be left out).
3. Start a race on the track of a round: the first round to come on that track is driven by it, and a message tells which. Any other race, and qualifying, is left alone.

| Command | Does |
|---|---|
| `/i season` | the standings |
| `/i season calendar` | the calendar |
| `/i season new name` | a new season; the old ones are kept (*Other season*) |
| `/i season add BL1 5 SO1 4` | adds rounds at the end of the calendar |

## Rules
| Rule | |
|---|---|
| Points | 25, 18, 15, 12, 10, 8, 6, 4, 2, 1 for the first ten |
| Fastest lap | 1 point, to a driver who scored in that race |
| Disqualified, or not in the results table | no points |
| Equal points | more wins, then more second places, and so on |
| When a round counts | when the race ends or is started again with a result for at least half of its cars; else it stays to be driven |
| Laps | the calendar's laps are what was planned: a race of other laps counts, with a message |

A driver is known by the player name, colours and all, as LFS tells no more of other computers' drivers: one who changes it is a new driver. AI drivers are marked *AI*, another computer's too.

## Screens
| Screen | Kind | Opens with | Shows |
|---|---|---|---|
| SeasonHud | overlay | at start | the next round; during one, your place in the standings if the race ended now |
| Standings | menu | `/i season`, the HUD's button | points, gap to the leader, wins, podiums and races of every driver |
| Calendar | menu | *Calendar* | the rounds with their winners; a click on a number opens the round. *Add rounds...*, *New season...* |
| Round | menu | a round of the calendar | its results. *Drive again* drops them, *Remove* takes the round off the calendar (both ask for a second click) |

## Data
In `season.data\<server>` beside the project: `data.db` with `seasons`, `rounds` (a season's calendar, `done` the day it was driven) and `results` (a row for each driver and round), and `settings.json` with the season being driven.

## The script
- **Season and calendar**: `loadSeason`, `loadRounds`, `newSeason`, `addRounds`.
- **Points**: `setPoints`, `rank` (the standings from results).
- **The race**: `startRound`, `endRound`, `liveStandings`.
- **Screens** and **Events**. The points are the settings at the top.

## Test
The test (34 checks) drives a season of three rounds with an AI driver and a driver of another computer: points, fastest laps, a disqualification, a race on a track with no round, one left early, the live standings, the champion, equal points, an AI driver of another computer, and what is kept between runs.