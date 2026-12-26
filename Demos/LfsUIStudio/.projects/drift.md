# The Drift project

Scores drifts by their angle, speed and duration, chains them into combos with a growing multiplier, and keeps everyone's best combos, single drifts and laps on each track.

## Running
- LfsUI Studio: open `drift.lfsproj` and press F9 (*Run in LFS*).
- LfsUI Runner: `LfsUIRunner.exe .projects\drift.lfsproj`, then *Run in LFS*.

It scores every car in the race, with and without host mode:
- **Without**: the HUD shows your score, on this computer. It needs no host.
- **In host mode**, on the LFS that hosts the server: every player has the HUD with their own score, and their own board to look through. The bests are everybody's.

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
`drift.data\<server>\data.db` beside the project: `bests`, one row for each track configuration, kind (`combo`, `drift`, `lap`), driver and car, with points, drifts, largest angle and time. Drivers are known by their player names, as LFS tells no more of other computers' drivers.

## The script
- **Drifts and combos**: `follow` (each update of a car), `drift`, `endDrift`, `bankCombo`, `loseCombo`, `addUp`, `keepBest`.
- **Screens** and **Events**. What each player sees is in `sessions`, by their ucid; `driverOf` finds the player of a car. The scoring is the settings at the top.

## Test
The test (47 checks) slides cars at a known angle and speed and compares the points with what the rules give for the time shown: a drift, a change of side, the multiplier, a combo counted and combos lost, laps, the bests of two drivers, what is kept between runs, and a server in host mode: a host and two guests with a score and a board each, an AI driver, and who may forget the bests.