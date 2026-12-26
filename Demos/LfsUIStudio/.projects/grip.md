# The Grip project

Tells what the car does at the limit: understeer, oversteer, locked wheels and wheelspin, read from the wheels in LFS's physics. A sign shows each as it happens; after a few laps a menu lists the places where it keeps happening, what they have in common and what helps against it.

## Running
- LfsUI Studio: open `grip.lfsproj` and press F9 (*Run in LFS*).
- LfsUI Runner: `LfsUIRunner.exe .projects\grip.lfsproj`, then *Run in LFS*.

It needs no host, and is for one driver. It needs OutSim on in LFS's `cfg.txt`: `OutSim Mode 1`, `OutSim Port 30000`, `OutSim Opts 1ff`. LFS sends it only while you look from the driver's seat or a custom view.

## Rules
Nothing is judged under 30 km/h. An axle's slip angle is the mean of its wheels', by the load on them.

| | Rule |
|---|---|
| Understeer | the front slips 8 degrees or more, and at least 3 more than the rear, for 0.2 s |
| Oversteer | the same with the rear |
| Front lock, rear lock | on the brake or the handbrake, a wheel that holds the car back has a slip ratio of 0.25 or more for 0.1 s |
| Wheelspin | on the throttle, a wheel that pushes the car has a slip ratio of 0.25 or more for 0.1 s |
| One slide | breaks under 0.2 s do not end it |
| Balance | the degrees the front slips more than the rear, the mean over the lap's corners: above 0 it understeers |
| Place | slides of one kind within 60 m of each other, by the metres driven since the line |
| Habit | the kind and pedals that cost the most time, of the places that come up in half of the laps or more |

- **Whole laps only**: the places come from laps driven from the line to the line. A lap out of the garage and the first of a race are in the list of laps, with a star, but give no places.
- **Another setup**: leaving the garage begins the places anew.
- **The thresholds** are constants at the top of the script, chosen for road tyres on tarmac. On grass and gravel, and on knobbly tyres, the car slips more, and more is shown.

| Command | Does |
|---|---|
| `/i grip` | the places |
| `/i grip laps` | the laps |

## Screens
| Screen | Kind | Opens with | Shows |
|---|---|---|---|
| GripHud | overlay | at start | this lap's balance, the last slide, the last lap, and the sign of a slide going on |
| Places | menu | `/i grip`, *Places* | each place, by its time in all laps: metres from the line, what happens, on which pedal, in how many of the laps, its seconds a lap and the speed. Below them the habit and what to try |
| Laps | menu | `/i grip laps`, *Laps* | the laps of this run: seconds of understeer, oversteer, front lock, rear lock, wheelspin and with a wheel in the air, and the balance |

## Data
None: the laps and places last only while the script runs.

## The script
- **The cars**: `isMyPlid` keeps out the physics of another car viewed.
- **Slides**: `axleSlip`, `slidesNow` (what a moment shows), `measure` (begins, joins and ends slides), `balance`.
- **Places**: `addSlide`, `findHabit`.
- **Screens** and **Events**. The kinds, their signs and tips are in `KINDS`.

## Test
The test (47 checks) drives slides of known kinds, places and lengths in the LFS Emulator and compares the signs, the places, the habit, the laps and the balance with them, also what must not count: laps not begun at the line, walking pace, another car viewed, short slides. Its slides are made up: the thresholds have not been tried in LFS.
