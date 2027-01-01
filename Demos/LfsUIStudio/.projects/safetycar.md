# The Safety Car project

Brings out a safety car after a heavy crash, or when the host calls for one. An AI driver leads the field round with its lights on, the HUD tells every driver what to do, and speeding and overtaking are noted until the green flag. Without an AI driver it is a virtual safety car: the same rules for some time, with no car.

## Running
- LfsUI Studio: open `safetycar.lfsproj` and press F9 (*Run in LFS*).
- LfsUI Runner: `LfsUIRunner.exe .projects\safetycar.lfsproj`, then *Run in LFS*.

It runs with and without host mode:
- **Without**: against AI drivers, or on a server for your own screen.
- **In host mode**, on the LFS that hosts the server: every player has the HUD and the banners. Only the host and admins change anything.

For a real safety car add an AI driver on this computer. It drives along LFS's path of the track; without a path it is a virtual one.

## When it comes out

| By itself (*Auto: on*) | At least |
|---|---|
| Two cars touch | 14 m/s |
| A car hits a wall or an object | 18 m/s |
| Two lighter incidents within 8 seconds | 7 m/s each |
| A car holds a yellow flag | 5 seconds |

For 15 seconds after a green flag nothing brings it out by itself.

The safety car is the AI driver chosen with *Pick AI*, else one with *SC* or *Safety* in its name, else the one farthest back.

## Rules while it is out
- **Speed**: 6 seconds after it comes out, more than 10 km/h over the limit for 4 seconds is a violation. Farther than 120 m behind the safety car 30 km/h more are allowed, to catch up.
- **Overtaking**: a place gained has to be given back within 8 seconds. Cars slower than 25 km/h may be passed. Passing the safety car is a violation at once.
- **Penalties**: when they are on, in host mode a violation costs a drive-through (`/p_dt`). AI drivers get none.
- **The end**: after its laps it is called in, and the race is green when it crosses the line. It then pulls off the road and stops. A virtual one ends after 30 seconds for each lap set.
- If the safety car leaves the race, a virtual one takes over for 30 seconds, and other projects are told so.

| Setting | Values | At first |
|---|---|---|
| Auto | on, off | on |
| Mode | Full SC, VSC (always virtual) | Full SC |
| Pace | 60 to 150 km/h | 90 |
| SC laps | 1 to 5 | 2 |
| Penalties | on, off | off |

| Command | Does |
|---|---|
| `/i sc` | the menu |
| `/i sc deploy`, `/i sc vsc` | brings out the safety car, or a virtual one |
| `/i sc in` | calls it in at the end of this lap; ends a virtual one |
| `/i sc green` | green flag at once |
| `/i sc auto` | *Auto* on or off |
| `/i sc pace 100` | the limit, in the units you chose: km/h or [mph](../LfsUIRunner.md#commands-in-lfs) |
| `/i sc hud`, `/i sc log` | the HUD on or off; the log |

## Screens
| Screen | Kind | Opens with | Shows |
|---|---|---|---|
| Hud | overlay | at start | the state of the race; your speed against the limit, the way to the safety car, or whom to give a place back |
| Alert | overlay | by itself | a banner when something changes, and warnings to one driver |
| Main | menu | `/i sc`, *SC* | the state, the safety car, what brought it out, the violations; the settings |
| History | menu | `/i sc log`, *Log* | every time it was out, newest first: track, kind, reason, violations. *Clear*, clicked twice, deletes them all |

## Data
`data.db` in `safetycar.data\<server>` beside the project: `settings`, `deployments` (each time it was out) and `violations` (driver, kind and detail). The settings are kept from run to run.

## With other projects
It shares `safetyCar` while the race is neutralised: `"sc"` for a car, `"vsc"` for a virtual one. With the green flag it is gone. [admin](admin.md) counts no slow laps meanwhile. Its setting `AI_DRIVERS` has to stay on for a safety car that an AI driver drives.

## The script
- **The track**: `buildCourse` makes the line and the speed for each bend from `trackPath`; `locateOnCourse`.
- **Driving the safety car**: `pickScCar`, `startAiSc`, `stepAiSc` with `scSteer`, `scPedals` and `scWantedSpeed` (it waits for the leader and keeps clear of cars ahead), `stopAiSc`.
- **In and out**: `neutralise`, `deploySafetyCar`, `callSafetyCarIn`, `resumeGreen`, `handleScLapCompleted`.
- **What brings it out**: `autoArmed`, `recordMinorIncident`, and the events `onContact`, `onObjectHit`, `onHotlapViolation`, `onCarFlag`.
- **Judging**: `speedLimitFor`, `policeSpeed`, `policeOvertaking`, `recordViolation`.
- **Screens and rights**: `flagText`, `driverText`, `updateBannerFor`, `fillHistory`, `canControl`.

## Test
The test (79 checks) lets an AI driver lead a race for its laps until the green flag, then plays each thing that brings the safety car out, the virtual one, speeding, overtaking and passing a slow car, the menus and settings kept for the next run, and host mode with a guest, an admin and a drive-through.
