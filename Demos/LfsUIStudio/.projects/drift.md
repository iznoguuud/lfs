# The Drift project

Scores drifts by their angle, speed and duration, chains them into combos with a growing multiplier, and keeps everyone's best combos, single drifts and laps on each track.

## Running
- LfsUI Studio: open `drift.lfsproj` and press F9 (*Run in LFS*).
- LfsUI Runner: `LfsUIRunner.exe .projects\drift.lfsproj`, then *Run in LFS*.

It scores every car in the race, with and without host mode:
- **Without**: the HUD shows your score, on this computer. It needs no host.
- **In host mode**, on the LFS that hosts the server: every player has the HUD with their own score, and their own board to look through, in the language of their LFS: English, Dutch, French, German, Greek, Norwegian, Spanish or Turkish. The bests are everybody's.

| Setting | At first | Does |
|---|---|---|
| `TELL_NEWS` | on | Tell the Discord channel the best combo of a track. It needs the project [discord](discord.md) |
| `LANGUAGE` | en | The language where LFS does not tell a player's: without host mode always. The news is written in it too |

*Settings* in LfsUI Runner changes them ([more](../LfsUIRunner.md#settings-of-a-project)).

## Scoring
| | Rule |
|---|---|
| Drift | 12 degrees or more between where the car points and where it moves, at 35 km/h or more, for at least half a second |
| Points | angle x speed / 20 a second: 40 degrees at 80 km/h give 160. The longer a drift lasts the more it gives, a tenth more for each second, up to twice as much |
| Combo | drifts with less than two seconds between them. Changing the side begins the next drift |
| Multiplier | 1 for one drift, 0.5 more for each further one, up to 5, on all of the combo's points |
| Counted | when two seconds pass without drifting |
| Lost | on a contact, a hit object, a wall, a car reset, or a spin (110 degrees and more). Leaving the track costs nothing |
| Lap | the combos counted from one crossing of the line to the next |

A combo is on the HUD in yellow while you drift, in white while it waits. `/i drift` opens the bests.

## Screens
| Screen | Kind | Opens with | Shows |
|---|---|---|---|
| DriftHud | overlay | at start | the running combo with its multiplier, angle and time; how the last one ended; else your best on this track |
| Drift | menu | `/i drift`, the HUD's button | the best *Combos*, *Drifts* and *Laps* on this track, one for each driver and car. *Forget* deletes the track's, for the host and admins |

## Data
`drift.data\<server>\data.db` beside the project: `bests`, one row for each track configuration, kind (`combo`, `drift`, `lap`), driver and car, with points, drifts, largest angle and time. Its columns `who` (the LFS user name in small letters, else `?` and the player name), `driver` (the player name) and `own` tell whose it is.

- **A driver** is their LFS user name: with another player name their bests stay, and who takes a good driver's name gets none of theirs.
- **Where LFS does not tell the user name** the player name stands for it. In single player the program remembers yours from the last time online. Bests of a player name from before its user was known, those of older versions too, go to the first user who comes with it.
- **AI drivers** and, without host mode, the drivers of other computers have bests of their own, whatever their names.
- **Mods** have their names when [mods](mods.md) runs too, else their codes.

## With other projects
A new best combo of a track, over all players and cars, is told as the message `news`, `{ kind: "record", text }`, which [discord](discord.md) writes to a channel; none of an AI driver. Off with the setting `TELL_NEWS`.

## The script
- **Texts**: `TEXTS`, each with its languages. For another one add its code (`fr`, `it`...) to each text and to the setting's list.
- **Drifts and combos**: `follow` (each update of a car), `drift`, `endDrift`, `bankCombo`, `loseCombo`, `addUp`, `keepBest`.
- **Whose bests they are**: `driverKey` and `playerKey` of the program; `onPlayerKnown` moves what a player name has to its user.
- **Screens** and **Events**. What each player sees is in `sessions`, by their ucid; `driverOf` finds the player of a car. The scoring is the constants at the top.

## Test
The test (317 checks) slides cars at a known angle and speed and compares the points with what the rules give for the time shown: a drift, a change of side, the multiplier, a combo counted and combos lost, laps, the bests of two drivers, what is kept between runs, and a server in host mode: a host and two guests with a score and a board each, an AI driver, and who may forget the bests; another player name and that of somebody else, single player before and after a server, a mod, the news, everything shown in each language, and the table of an older version.