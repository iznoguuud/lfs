# The Shifter project

A shift light that learns the car: it reads the engine's torque and the gears' ratios from LFS's physics while you drive, works out the rpm from which the next gear pushes harder, and lights up in time for it, with a beep. It judges every shift up, and tells of each lap how the shifts and the pedals were.

## Running
- LfsUI Studio: open `shifter.lfsproj` and press F9 (*Run in LFS*).
- LfsUI Runner: `LfsUIRunner.exe .projects\shifter.lfsproj`, then *Run in LFS*.

It needs no host, and is for one driver. It needs OutSim on in LFS's `cfg.txt`:
- `OutSim Mode 1`, `OutSim Port 30000`, `OutSim Opts 1ff`. LFS sends it only while you look from the driver's seat or a custom view.
- With OutGauge on as well (`OutGauge Mode 1`, `OutGauge Port 30001`) it also learns the rpm LFS's own shift light comes on at.

## How it works
- **Learning**: drive each gear out at full throttle once, up to near the limit. The torque is kept in steps of 100 rpm; a gear's ratio is the rpm for each km/h, taken only while the wheels grip and it stays steady.
- **The shift point**: at one speed a gear pushes the car as torque times ratio. The point is the rpm from which the next gear pushes at least as hard. Where it never does, the gear is held to the rpm of LFS's own light, else to 100 rpm before the limit, which is the latest for every gear. The limit is the highest rpm that three of the newest ten pulls ended near; after that only three higher ones change it. *Forget car* begins anew.
- **The light**: two stages and `SHIFT`, 0.6, 0.35 and 0.15 s before the point as the rpm rise now. With `SHIFT` comes a beep, once for each gear.
- **A shift** is good within 200 rpm of the point, else early or late.
- **An over-rev** is more than 200 rpm above the limit, as after a shift down too early.
- **Another setup**: the ratios are measured anew each time the car leaves the garage. An intake restriction makes another engine.

| Setting | At first | Does |
|---|---|---|
| `BEEP_VOLUME` | 50 | How loud the beep is, in %; 0: none |
| `BEEP_TONE` | 1200 | Its pitch in Hz, 200 to 4000 |

*Settings* in LfsUI Runner changes them ([more](../LfsUIRunner.md#settings-of-a-project)).

| Command | Does |
|---|---|
| `/i shift` | the shift points |
| `/i shift laps` | the laps |

## Screens
| Screen | Kind | Opens with | Shows |
|---|---|---|---|
| ShiftHud | overlay | at start | the gear's shift point or what is missing for it, the last shift, the last lap, and the light |
| Shifts | menu | `/i shift`, *Shifts* | each gear: the point in rpm and km/h, the rpm after it, and since the car last left the garage your mean, your shifts and how many were good of those made since the point was known. *Forget car* deletes what is known of the engine |
| Laps | menu | `/i shift laps`, *Laps* | the laps of this run: good shifts of all, early, late, full throttle in %, seconds on no pedal, on both and with spinning wheels, over-revs. A star marks a lap not seen whole. A lap begins with the first movement, not with the wait on the grid |

## Data
`shifter.data\<server>\engines.json` beside the project: each engine's torque, ratios, newest pulls and the rpm of LFS's light, by the car's code. The laps and shifts last only while the script runs.

## The script
- **Saved engines**: `readSaved`, `saveEngines`.
- **The cars**: `isMyPlid` keeps out the physics and the dashboard of another car viewed.
- **The engine**: `torqueAt`, `learnLimit`, `findPoint`.
- **Shifts and pedals**: `followGears`, `judgeShift`, `isGripping`, `learnEngine`, `measurePedals`, `lightStage`, `beepAt`.
- **Screens** and **Events**.

## Test
The test (44 checks) drives an engine with a known torque curve through four gears and compares the shift points with those worked out apart, the stages of the light, the beep, good, early and late shifts, the pedals of a lap, LFS's own light, and what is kept for a second run in single player. Tried in LFS 0.8D too, on an AI car.
