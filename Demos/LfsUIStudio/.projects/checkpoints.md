# The Checkpoints project

Time trials on courses you make yourself: place gates while driving, then drive through them against the clock. Every finished run is saved, courses have gold, silver and bronze times, and during a run the HUD shows how far ahead or behind your best run you are, all the way and not only at the gates.

## Running
- LfsUI Studio: open `checkpoints.lfsproj` and press F9 (*Run in LFS*).
- LfsUI Runner: `LfsUIRunner.exe .projects\checkpoints.lfsproj`, then *Run in LFS*.

It needs no host. It times this computer's driver only; other cars are ignored.

## Making a course
1. `/i cp new Hill climb`, or *New course...* in the menu.
2. Drive the course and press *Gate* on the HUD (or `/i cp gate`) at the start, at each checkpoint and at the finish. A gate is 16 m wide, across the way you drive. *Undo* takes the last one back.
3. *Done* saves a course from the first gate to the last; *Loop* saves one that ends where it starts.

**Things on the course**: make them in LFS's layout editor (Shift+U in LFS) and save the layout under the course's name, `Hill climb` on `BL1`: LFS keeps it as `BL1_Hill climb`. They stand there while the course is chosen, and go with another one. It needs LFS 0.8, in single player or as the host.

A course belongs to all configurations of its track (`BL1`, `BL2R`: the same places).

## Rules
| Rule | |
|---|---|
| Start | driving through the first gate, in its direction; doing it again starts again |
| Gates | in order and in their direction; a missed one leaves the run waiting for it |
| Time | worked out between two car updates (50 ms), so finer than one |
| A run ends without a time | on a car reset, a race start, leaving the race, or a jump of over 60 m |
| Best run | one for each course and car |
| Medals | gold within 2% of the author's time, silver 7%, bronze 15%. The first finished run is the author's time; *Set medals* takes your best in the car you drive |

| Command | Does |
|---|---|
| `/i cp` | the courses of this track |
| `/i cp new name`, `gate`, `undo`, `done`, `loop`, `cancel` | placing a course |
| `/i cp runs` | the best runs on the course |

## Screens
| Screen | Kind | Opens with | Shows |
|---|---|---|---|
| CpHud | overlay | at start | the course, the next gate, the time and the live difference; below, the last gate's time, else the best and the next medal's time |
| Placing | overlay | while a course is placed | *Gate*, *Undo*, *Done*, *Loop*, *Cancel* |
| Courses | menu | `/i cp`, the HUD's button | the track's courses with your best in this car; a click chooses the one to drive |
| Runs | menu | *Runs*, `/i cp runs` | the eight best runs, in any car |

## Data
`checkpoints.data\<server>\data.db` beside the project: `courses` (the gates as JSON, the author's time) and `runs` (time, gate times, and for the best run of each car its path, which the live difference is measured on).

## The script
- **Driven paths**: `extendPath`, `locate` (where a place is along a path), `pathValue`.
- **Gates**: `beside`, `crossing`.
- **Placing a course**: `startPlacing`, `gateClick`, `savePlacing`.
- **Courses**: `loadCourses`, `loadBest`, `medalOf`, `dress` (`loadLayout`, `placeObject`).
- **Runs**: `startRun`, `passGate`, `finishRun`, `liveGap`, and `drive`, which follows the car from one update to the next.
- **Screens** and **Events**.

## Test
The test (35 checks) places a course on a test circuit and drives it: the time against the speed driven, a slower and a faster run with their gaps and medals, a missed gate, a reset, a loop, the menus, a layout on the course chosen, and what is kept between runs. It takes about a minute, as the runs are driven in real time.