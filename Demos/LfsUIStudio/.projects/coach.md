# The Coach project

Tells where a lap was lost: each corner of each lap is compared with your best lap in the same car on the same track, with the time lost there, the braking point and the lowest speed.

## Running
- LfsUI Studio: open `coach.lfsproj` and press F9 (*Run in LFS*).
- LfsUI Runner: `LfsUIRunner.exe .projects\coach.lfsproj`, then *Run in LFS*.

It needs no host. It watches this computer's driver only.

## How it works
1. The first clean lap seen from its start becomes the best lap; its corners are found from its line and numbered `T1`, `T2`... from the finish line. These are the coach's own numbers, not the track's names.
2. On the following laps the HUD judges each corner as soon as you are through its section: `T3 left  +0.42: braked 14 m early, 6 km/h slower`.
3. At the end of the lap a message names the corner that cost most, and the menu lists them all.
4. A faster clean lap becomes the best one, and the averages begin again.

| Figure | Means |
|---|---|
| Lost | seconds against the best lap over the corner's section: from its approach (up to 150 m before it) to the next one's, so that a slow exit counts at the corner that made it. The corners add up to the lap's whole difference |
| Average | the same over all laps since the best one, in this run |
| Braking | metres you braked later (+) or earlier (-), measured from the corner; `-` where one of the laps did not brake |
| km/h (or mph), Lowest, Best lap | the lowest speed against the best lap's, yours, and the best lap's |

- **Not compared**: a lap with a car reset or a visit to the pit lane, one in which the race started, and a corner more than 40 m off the best lap's line.
- **Not a best lap**: one with a hotlap violation (off the track, a wall...).
- The braking point is where the speed starts to fall from the approach's highest, as LFS tells no other car data: lifting early counts as braking early.

`/i coach` opens the menu.

## Screens
| Screen | Kind | Opens with | Shows |
|---|---|---|---|
| CoachHud | overlay | at start | the best lap, the last one's difference, the last corner's judgement |
| Coach | menu | `/i coach`, the HUD's button | every corner of the last lap. *Forget best* starts anew |

## Data
`coach.data\<server>\data.db` beside the project: `bests`, one best lap for each track configuration and car, with its path (metres, place, time and speed every 3 m).

## The script
- **Driven paths** and **Corners of a path**: the lap's line and the corners in it.
- **The best lap**: `loadBest`, `useBest`, `cornerSections`.
- **Comparing**: `measure` (braking and lowest speed), `judge` (a corner of two laps), `reasons`.
- **The lap being driven**: `startLap`, `followLap`, `endLap`, `reportLap`.
- **Screens** and **Events**.

## Test
The test (25 checks) drives laps of a test circuit with braking points and corner speeds it knows, and compares what the coach tells: an early and slow corner, a late braking point, a lap off the track, and the best lap kept between runs. It takes under a minute, as the laps are driven in real time.