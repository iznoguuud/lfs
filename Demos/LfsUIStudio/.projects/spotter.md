# The Spotter project

A spotter on the HUD: the time gaps to the cars ahead and behind, a sign while a car is alongside on the left or right, a warning of a slow or stopped car ahead, and the blue flag. A voice says the warnings too, so you need not look.

## Running
- LfsUI Studio: open `spotter.lfsproj` and press F9 (*Run in LFS*).
- LfsUI Runner: `LfsUIRunner.exe .projects\spotter.lfsproj`, then *Run in LFS*.

It needs no host. It spots for this computer's driver, and sees every car in the race.

## What it tells
| | When | How |
|---|---|---|
| Gaps | while you drive, from 10 km/h | the nearest car ahead and behind on the track, whatever its lap, with its place: how long ago it was where you are, or you where it is, in seconds of driving. Green: the gap changed to your good over the last three seconds; red: to your bad |
| Alongside | a car overlaps yours, up to 5 m ahead or behind and 1.5 to 6 m beside, so not one straight in front | `<< CAR` or `CAR >>` at that side of the screen |
| Slow car | above 60 km/h, a car within 250 m ahead at under half your speed, reached in under 6 s; or one within 250 m that LFS itself says stands or crawls in a dangerous place | `SLOW CAR 120 m` |
| Blue flag | LFS says you are in the way of a car a lap ahead | `BLUE FLAG`, until you no longer are |

- **The voice** says *Car left*, *Car right*, *Slow car ahead* and *Blue flag* as each begins, at once, and *Clear* when nobody is beside you any more.
- The gaps come from the cars' trails of the last 60 seconds they drove, not from the splits: they are right anywhere on the track, and need no lap of learning.
- Time a car stands, on the grid or after a spin (below 10 km/h), is no part of a gap.
- A script is told no track map: a slow car is looked for in the direction the car points, wider with the distance. One hidden behind a sharp corner is seen only when you point at it.
- Cars in the pit lane and in the garage are left out.

`/i spotter` opens the settings; `/i spotter gaps`, `sides`, `slow`, `blue` or `messages` switches one of them. What is switched off is not said either.

| Setting | At first | Does |
|---|---|---|
| `VOICE_VOLUME` | 100 | How loud the voice is, in %; 0: it is silent |

*Settings* in LfsUI Runner changes it ([more](../LfsUIRunner.md#settings-of-a-project)). The voice is Windows' own for English; the voices Windows has are in its settings, *Time & language*, *Speech*.

## Screens
| Screen | Kind | Opens with | Shows |
|---|---|---|---|
| Gaps | overlay | at start | the cars ahead and behind; *Spotter* opens the settings |
| Left, Right | overlays | a car alongside | the sign at its side |
| Slow | overlay | a slow car ahead | the warning, with the metres to it |
| Blue | overlay | a blue flag for you | the flag |
| Spotter | menu | `/i spotter`, the HUD's button | switches for the gaps, the sides, the slow cars, the blue flag, and the warnings as messages too |

## Data
`spotter.data\<server>\settings.json` beside the project: the five switches.

## The script
- **Trails and time gaps**: `extendTrail`, `timeSincePass`.
- **Warnings**: `warn`, `endWarnings` (each an overlay, held half a second longer than its reason), `speak`.
- **Looking around**: `beside`, `isSlow`, `lookAround`, on each update of the driver's car.
- **Gaps**: `nearest`, `gapText`, twice a second.
- **Screens** and **Events**. All distances and times are the settings at the top.

## Test
The test (49 checks) drives three cars round a test circuit at known gaps and compares the times shown, then a shrinking gap, the gaps after a standing start, cars left and right in a corner, slow cars in and out of the way, one LFS flags, the blue flag, what the voice says of all that, and the settings.