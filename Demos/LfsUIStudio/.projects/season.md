# The Season project

A championship: a calendar of races, points for the places, a point for the fastest lap, and standings kept from race to race. Every driver in LFS's results counts, the AI drivers too, so a season can be driven alone against them or by a whole server.

## Running
- LfsUI Studio: open `season.lfsproj` and press F9 (*Run in LFS*).
- LfsUI Runner: `LfsUIRunner.exe .projects\season.lfsproj`, then *Run in LFS*.

It runs with and without host mode:
- **Without**: on this computer's screen, alone or on somebody's server. It needs no host.
- **In host mode**, on the LFS that hosts the server: every player has the HUD with their own place, and menus of their own to look through. The host and admins make the season; the others can look at everything and change nothing.

It only listens to the races: choosing the track and the laps is up to you, or to [admin](admin.md) with its tracks in turn.

## A season
1. `/i season new Winter cup`
2. `/i season add BL1 5 SO1R 4 KY3 10`: the rounds, each a track and its laps (laps may be left out).
3. Start a race on the track of a round: the first round to come on that track is driven by it, and a message tells which. Any other race, and qualifying, is left alone.

| Command | For | Does |
|---|---|---|
| `/i season` | everybody | the standings |
| `/i season calendar` | everybody | the calendar |
| `/i season new name` | the host and admins | a new season; the old ones are kept (*Other season*) |
| `/i season add BL1 5 SO1 4` | the host and admins | adds rounds at the end of the calendar |

## Rules
| Rule | |
|---|---|
| Points | 25, 18, 15, 12, 10, 8, 6, 4, 2, 1 for the first ten |
| Fastest lap | 1 point, to a driver who scored in that race |
| Disqualified, or not in the results table | no points |
| Equal points | more wins, then more second places, and so on |
| When a round counts | when the race ends or is started again with a result for at least half of its cars; else it stays to be driven |
| Laps | the calendar's laps are what was planned: a race of other laps counts, with a message |

| Setting | At first | Does |
|---|---|---|
| `PLACE_POINTS` | 25, 18, 15, 12, 10, 8, 6, 4, 2, 1 | The points for the places, the winner's first; as many as you like |
| `FASTEST_LAP_POINTS` | 1 | The points for the fastest lap |
| `FINISHED_PART` | 0.5 | The part of the cars that must have a result for a round to count. 0: one result is enough |

*Settings* in LfsUI Runner changes them ([more](../LfsUIRunner.md#settings-of-a-project)). The points of rounds driven before stay as they were.

## Whose results they are
- **A driver** is their LFS user name: with another player name their points go on, shown under the name they had last, and who takes a good driver's name gets none of them.
- **Where LFS does not tell the user name** the player name stands for it. In single player the program remembers yours from the last time online. Results of a player name from before its user was known, those of older versions too, go to the first user who comes with it.
- **AI drivers** and, without host mode, the drivers of other computers are drivers of their own by their names. AI drivers are marked *AI*, another computer's too.

## Languages
In host mode each player reads the screens and messages in the language of their LFS: English, Dutch, French, German, Greek, Norwegian, Spanish or Turkish. Without host mode LFS does not tell it, and the setting `LANGUAGE` counts; the news for other projects is written in it too.

## Screens
| Screen | Kind | Opens with | Shows |
|---|---|---|---|
| SeasonHud | overlay | at start | the next round; during one, your place in the standings if the race ended now |
| Standings | menu | `/i season`, the HUD's button | points, gap to the leader, wins, podiums and races of every driver, you in yellow |
| Calendar | menu | *Calendar* | the rounds with their winners; a click on a number opens the round. *Add rounds...*, *New season...* |
| Round | menu | a round of the calendar | its results. *Drive again* drops them, *Remove* takes the round off the calendar (both ask for a second click) |

## With other projects
After each round the standings are told as the message `news`, `{ kind: "standings", title, rows, notes, text }`: [discord](discord.md) makes a table of them in a channel. A season of AI drivers alone is not told, and none with the setting `TELL_NEWS` off. The names of mods come from [mods](mods.md).

## Data
In `season.data\<server>` beside the project: `data.db` with `seasons`, `rounds` (a season's calendar, `done` the day it was driven) and `results` (a row for each driver and round: `who` is the LFS user name in small letters, else `?` and the player name; `driver` the player name), and `settings.json` with the season being driven.

## The script
- **Texts**: `TEXTS`, each with its languages. For another one add its code (`fr`, `it`...) to each text and to the setting's list.
- **Whose results they are**: `driverKey` and `playerKey` of the program; `onPlayerKnown` moves what a player name has to its user.
- **Season and calendar**: `loadSeason`, `loadRounds`, `newSeason`, `addRounds`.
- **Points**: `setPoints`, `rank` (the standings from results).
- **The race**: `startRound`, `endRound`, `liveStandings`, `tellNews`.
- **Screens** and **Events**. What each player looks at is in `sessions`; `mayChange` keeps guests from changing the season.

## Test
The test (209 checks) drives a season of three rounds with an AI driver and a driver of another computer: points, fastest laps, a disqualification, a race on a track with no round, one left early, the live standings, the champion, equal points, an AI driver of another computer, and what is kept between runs. Then a server in host mode: guests and an admin, everybody's own places and menus, other names in the middle of a race, a driver who has left, a round taken off meanwhile, the news, the settings, everything shown in each language, and the table of an older version. Tried in LFS 0.8D too, against AI drivers and on a rented server in host mode.
