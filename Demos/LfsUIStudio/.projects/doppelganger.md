# The Doppelgänger project

An AI car that drives your own best lap: along your line, at a share of your speeds. It is a real car, to follow, pass and defend against. The project records your laps while you drive and keeps the best clean one of each track and car.

## Running
1. Open `doppelganger.lfsproj` in LfsUI Studio and choose Run > Run in LFS, or run it with LfsUI Runner (`LfsUIRunner.exe .projects\doppelganger.lfsproj`).
2. Drive a clean lap from line to line. A message tells that it is learned.
3. Add an AI driver **in the same car**, with a setup like yours: the project cannot give it one.
4. LFS's own AI driver leaves the pits or makes the start. The script takes the car once it rolls at 30 km/h near your line.

It is for one driver, without host mode, and only for AI cars of this computer. No server is needed.

## Rules
- **A clean lap** starts and ends at the line, without leaving the track, a wall, an object, a contact, a car reset or the pit lane. Only a faster one replaces the lap kept.
- **The twin** is an AI car in a car you have a lap in: of several the one with the lowest number in LFS, until it leaves or its lap is forgotten while another car has one. The others stay LFS's.
- **Out of the pits**: LFS's driver keeps the car until it has left the pit lane, passed a split or started a race.
- **The pace** is a share of your speed, 60 to 103%, 90% at first. Above 100% it asks for more than you did, which the tyres may not give.
- **Sparring**: instead of the fixed pace the twin stays just ahead of you or just behind (below).
- **Steering is learned**: how much each speed needs more or less steer than the path asks, for each car.
- **Cars ahead**: it brakes for a car in its way in time to stop behind it, and follows a slow one 7 m from middle to middle. It does not go round it, nor make room for a car alongside.
- **Stuck** for 3 s it drives backwards for 2 s and tries again.
- **A race start** gives the car back to LFS's driver until it rolls again. When the race starts while the script drives, its last control may reach LFS after the start and take the car again: it then stands on the grid, and the script drives it off once another car has left, or 15 s after the start.
- **Without its lap** (*Forget lap*, another track) the car is stopped. With a new lap it drives on from where it stands.

Once taken, LFS's driver does not get the car back before the next race start. The twin does not stop for fuel or tyres, and drives on after the finish. When the script stops, LFS's driver stops the car; when the program crashes, the pedals are let go within half a second.

**Reload** while the twin drives (programs of 23 December 2026, 17:02, or later; before them the AI cars did not obey a script loaded again): the script takes the same car again from where it stands, when it held it less than 5 s before and no race started since. A race started while no script is loaded is not known to it: it may then drive off before the green light.

## Commands
| Command | Does |
|---|---|
| `/i twin` | opens the menu |
| `/i twin 95` | sets the pace to 95%, which ends sparring |
| `/i twin ahead`, `/i twin behind` | has the twin stay ahead of you, or behind |
| `/i twin fixed` | back to the fixed pace |

## Sparring
Only the twin's pace changes, never its line: it brakes and accelerates where your recorded lap does.
- **The gap** is 0.4 s of the lap, and more before a slow corner, so that some 8 m from middle to middle are left there.
- **Its pace** follows yours, between 60 and 103% of the lap. Yours is measured over some 2 s, apart where the lap gains speed and elsewhere: a driver slow in corners accelerates as well as any. When you are as fast as your best lap, the twin is at its limit and cannot always hold the gap.
- **Close before you** (up to 1.5 s) it does not take you for slower than you were, as it may be what holds you up. It lets you close up by driving 5% slower at most, and slows gently, by 5% a second.
- **More than that before you** it waits for you. So ahead of you the gap wanders between some 0.4 and 1.5 s.
- **Behind you** it brakes when you brake, also where the lap does not.
- **Ahead, but you are in front**: it cannot overtake. It follows you until you leave the line.
- **Behind, but it is in front**: on straights it drives 15% slower than you until you are by; in corners it keeps your pace. While you are close behind it slows gently, which takes some 3 s: a short straight may not be enough.
- **Beside you** on its way to the line it lifts and lets you go first.
- **In the pits, in the garage or more than 20 m off the line** you are left alone: it drives at the fixed pace.

The time of a sparring lap is shown with the average gap instead of the time wanted.

## Screens
| Screen | Kind | Opens with | Shows |
|---|---|---|---|
| Hud | overlay | at start, *HUD* in the menu | who is ahead and by how much, the pace (a click opens the menu), what the twin does |
| Twin | menu | `/i twin`, the HUD's button | your lap, the twin's last lap and the one wanted, how far it was off your line, the pace, what it does (*Fixed pace*, *Stays ahead*, *Stays behind*; a click changes it), *Forget lap* (click twice within 5 s) |

The gap is the time your recorded lap takes between the two cars.

## Data
`data.db` in `doppelganger.data\<server>` beside the project:

| Table | Holds |
|---|---|
| `laps` | `track`, `car`, `ms` and `line`, the lap as JSON: a point every 2 m with its place, speed and time |
| `steering` | `car` and `bends`, the learned steering factor of each band of 10 m/s |
| `settings` | `pace`, `mode` (`fixed`, `ahead`, `behind`), and `held`: the AI cars the script holds and when they were last noted, each second |

## Tuning
After each lap of the twin the log tells its time, the time wanted, how far it was off the line on average and at most, and where. The settings are at the top of the script:

| It does | Change |
|---|---|
| weaves on straights | `STEER_LAG` or `LOOK_TIME` up |
| cuts chicanes and tight corners | `LOOK_TIME` down |
| brakes too late | `PREVIEW` up, `FULL_BRAKE` down |
| is slow out of corners | `FULL_THROTTLE` down |
| spars too near or too far | `SPAR_TIME` and `SPAR_METRES` |

The log also keeps what LFS tells of the pits, in lines that begin with `Pits:`: a car joining, or already there, and whether LFS marks it as in the pits, entering and leaving the pit lane, going to the garage, and whether its positions go on there. LFS's documentation leaves these open, and the twin is taken out of the pits by them.

## The script
- **Lines**: `buildLine` makes a lap's updates into points, `valueAt` reads them, `locate` finds a car on them.
- **Kept laps**: `lineOf`, `keepLine`, `forgetLine`, `setting`, `keepSetting`, `setMode`, `setPace`.
- **Cars**: `addCar`, `carAt`, `moveCar`, `isMine`, `isDriving`.
- **Recording my lap**: `record`, `spoilLap`, `endMyLap`.
- **The twin**: `pickTwin`, `takeTwin`, `stopTwin`, `noteHeld`, `driveTwin` (each update: `changePace` with `wantedPace`, `measureMe` and `wantedGap`, `steerAlong`, `wantedSpeed`, `speedBehind`, `pedals`, `drive`, `learnBend`), `backTwin`, `endTwinLap`.
- **Screens**, **Events** and **The garage** (`onPacket`).

## Test
Its checks (178) cover what makes a lap a clean one, when the AI car is taken and when it is left to LFS, what the controls do about a place, a speed and a drift, its lap time and line at 90%, the menu and pace, standing and slow cars ahead, getting free, race starts, reloads, a lap forgotten while it is driven, what the log keeps of the pits, sparring in both modes with its special cases, and the data kept for the next run. Two cars drive: the LFS Emulator's own, through a race start and three laps, and one of the test, with a control delay of 0.1 s, on courses the emulator does not have: turns to the right, and one three times as large. The delay and the large course show a steering that weaves at speed. Both cars are models: they do not show how a car of LFS behaves.

## In LFS
Driven in LFS 0.8D (single player, Blackwood GP, XF GTI, the lap learned from an AI driver of LFS, 1:40.88): at 90% the twin took 1:52.37 for a lap of 1:52.09 wanted, 0.3 m off the line on average and 1.1 m at most; at 100% 1:43.84, 0.5 m and 3.9 m, in the hardest braking. Three reloads while it drove: each time it drove on after about a second, 29 to 36 km/h slower, as LFS's driver brakes the car meanwhile. Sparring, with a slower AI driver of LFS as the player: behind, a whole lap 0.76 s back on average, with the other at 97% of the recorded lap; ahead, nearly a lap without being passed, 0.9 s on average and 0.2 s at the least. Not tried: sparring with a human driver, other cars and tracks, a lap of a human driver, and a driver going to the garage.
