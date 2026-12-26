# The Handicap project

Lets drivers of different speed race each other: each one's usual pace gives an offset, the time a lap they are given, and the race is ranked with it, live and at the end. Whoever drives best against their own pace wins.

## Running
- LfsUI Studio: open `handicap.lfsproj` and press F9 (*Run in LFS*).
- LfsUI Runner: `LfsUIRunner.exe .projects\handicap.lfsproj`, then *Run in LFS*.

It needs no host: LFS's own result stays as it is, the adjusted one is shown beside it on this computer's screen.

## Rules
| | Rule |
|---|---|
| Pace | the mean of a driver's best 5 of their newest 20 laps, in that car on that track configuration. With under 3 laps a driver is *new* |
| Laps kept | every car's, in practice, qualifying and races, but for laps out of or into the pits, a race's first lap, and laps over 30% slower than the pace |
| Offset | the pace's difference to the fastest driver in the race, at most 10% of that pace. A new driver gets none |
| When it is set | at the race start, for the whole race. One who joins later gets an offset against the same fastest pace |
| Adjusted time | the race time less the offset for each lap done. Between cars on different laps, the one behind is taken on at its own pace |
| Result | LFS's confirmed times, penalties and all; a disqualified driver is out |

`HANDICAP_PART` in the script gives back only a part of the difference (0.9 leaves the faster driver a small advantage).

The *Pace* menu's *Start* column is for the other way to run a handicap: how many seconds after the first car each one would start, so that all reach the finish together if they drive their pace.

| Command | Does |
|---|---|
| `/i handicap` | the race with the handicaps |
| `/i handicap pace` | the drivers' paces and offsets |

## Screens
| Screen | Kind | Opens with | Shows |
|---|---|---|---|
| HandicapHud | overlay | at start | your adjusted place, the gap to the first (or to the second), your place on the track, your offset |
| Handicap | menu | `/i handicap`, the HUD's button | the race by adjusted time; it stays until the next race starts |
| Pace | menu | *Pace*, `/i handicap pace` | pace, laps known, offset a lap and over the race, start delay. *Forget laps* deletes this track's |

## Data
`handicap.data\<server>\data.db` beside the project: `laps`, each lap kept with its driver, car and track. Drivers are known by their player names, as LFS tells no more of other computers' drivers.

## The script
- **Pace and offsets**: `paceOf`, `makeGrid`, `addToGrid`.
- **The race**: `adjusted`, `ranking`, `enter`, `keepLap`.
- **Screens** and **Events**. The rules' numbers are the settings at the top.

## Test
The test (23 checks) gives three drivers laps of a known pace, then a race: the offsets and their limit, the order after a lap and with cars on different laps, the adjusted result, a disqualification, a driver who joins during the race, and what is kept between runs.