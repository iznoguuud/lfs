# The TV Director project

Directs the camera while you watch a race: it looks for what is worth seeing, an incident, the finish or the closest battle, and shows it. When nothing happens everybody gets a turn.

## Running
- LfsUI Studio: open `director.lfsproj` and press F9 (*Run in LFS*).
- LfsUI Runner: `LfsUIRunner.exe .projects\director.lfsproj`, then *Run in LFS*.

It moves the camera of this computer only, so it needs no host and is not for host mode. Watch a race of AI drivers, a server as a spectator, or a replay. It suits a broadcast too: hide its line with `/i director hud`.

## What it shows

| Shot | When | Camera, the first one that is on |
|---|---|---|
| Incident | a hit of 8 m/s or more, for 8 seconds | Heli, TV |
| Finish | the leader in the last part of the last lap | TV, Heli |
| Battle | two cars within 1.5 seconds, the one behind at 18 km/h or more; the closer, and the nearer to the front, the better | TV and Side in turn |
| Tour | nothing of these: the car not seen for the longest time | Follow and Side in turn |

- **Side** is a camera of its own beside the road: it waits 70 metres ahead of the car, turns with it, and takes the next place once the car has passed. It needs LFS's path of the track.
- **How long**: at the normal pace a shot lasts 6 to 25 seconds, at the calm one 12 to 40, at the fast one 4 to 12. Only an incident cuts in earlier, after 2 seconds.
- **You choose a car yourself** (Tab, or a click in LFS's list): it leaves the camera to you for 30 seconds. *Next* or *Auto* ends that.
- **You drive**: it stands by until your car has left the race.

| Command | Does |
|---|---|
| `/i director` | the menu |
| `/i director next` | another car now |
| `/i director auto` | the director on or off |
| `/i director hud` | its line on the screen on or off |

## Screens
| Screen | Kind | Opens with | Shows |
|---|---|---|---|
| OnAir | overlay | at start | what is shown and why, or why the director waits; *Next*, *Director* |
| Director | menu | `/i director`, *Director* | the last six shots, the cameras it may use, *Auto*, *Pace*, *Next* |

## Data
`options.json` in `director.data\<server>` beside the project: auto, the pace and the cameras.

## The script
- **What is worth seeing**: `gapBetween` (seconds along the track), `battles`, `finishing`, `candidates`, which gives every shot its points.
- **The camera**: `cameraFor`, `take` (`viewCar`), the trackside one with `sidePlace`, `aimSide` and `stepSide` (`setCamera`), `nextShot` (when a shot may end), `youChose` (`viewedCar` tells another car than the one shown).
- **Every second**: `direct`.
- **Buttons and commands**: `autoClick`, `paceClick`, `cameraClick`, `nextClick`, `onCommand`.

## Test
The test (46 checks) moves four cars by hand: battles, a touch and a crash, the tour, the finish; then your own choice, the menu, driving yourself, the settings of the next run, and a race of AI drivers.
