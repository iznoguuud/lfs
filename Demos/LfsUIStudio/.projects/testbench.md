# The Testbench project

Tells whether a setup is better: name the setup you drive, and its laps, top speed, standing starts and stops from 100 km/h are measured and kept under that name. Two setups are compared measure by measure, and a difference counts only when it is larger than chance explains.

## Running
- LfsUI Studio: open `testbench.lfsproj` and press F9 (*Run in LFS*).
- LfsUI Runner: `LfsUIRunner.exe .projects\testbench.lfsproj`, then *Run in LFS*.

It needs no host, and is for one driver. With OutSim on in LFS's `cfg.txt` (`OutSim Mode 1`, `OutSim Port 30000`, `OutSim Opts 1ff`) the runs are timed by LFS's own clock; without it by the car positions, some hundredths of a second less exactly.

## Naming a setup
LFS does not tell a setup's name or when one is loaded: type the name with *Name* or `/i bench NAME` whenever you change it. Two things help:
- When LFS tells your setup, the project knows it again later and takes its name by itself. LFS tells it to the host of a server alone, for a guest who has switched on *SS* in its list of connections: not in single player. An unknown one asks for a name, and belongs to the next name you type, in the garage or on the track after it; until then the runs go on under the name in use.
- When the car leaves the garage with other tyres, added mass, restriction, traction control or ABS, the project asks whether it is still the same setup.

## What it measures
| Measure | A run is | Kept for |
|---|---|---|
| Lap | a whole lap without the pits, a reset, a contact, a hit or leaving the track; the first lap of a race does not count | the track |
| Top speed | the highest speed of such a lap | the track |
| 0-100 km/h | from 1 to 100 km/h after standing | every track |
| 400 m | the first 400 m of the same start | every track |
| 100-0 km/h | the metres from 100 km/h to a stop, with 5 m/s² or more on the average | every track |

- A start is given up when the car loses 5 km/h, braking when it gains 2. Starts and stops are best driven on the same flat piece of road.
- Laps over 5% slower than the setup's best are left out of its figures.
- **The verdict** needs three runs of both setups. It is Welch's t-test at 95%: *A is better* or *B is better* when chance would show such a difference in fewer than one of 20 comparisons, else *too close*. More runs find smaller differences.
- Five measures are compared at once, so with nothing changed one of them still looks better in about one comparison of five to ten. Trust a difference that comes again.
- Fuel, tyres and a driver who is still learning the track change the laps too, and make the setup driven last look better: drive them in turns, A, B, A, B.

| Command | Does |
|---|---|
| `/i bench` | the setups |
| `/i bench NAME` | names the setup you drive |

## Screens
| Screen | Kind | Opens with | Shows |
|---|---|---|---|
| BenchHud | overlay | at start | the setup's name, and the last run with the mean so far |
| Bench | menu | `/i bench`, *Bench* | the car's setups: laps, their mean and spread, 0-100 and 100-0 km/h. A click on a name takes that setup, *A* and *B* choose two to compare, *Forget* deletes the runs of the one driven |
| Compare | menu | *Compare* | each measure of both, their runs, the difference and the verdict |

## Data
`testbench.data\<server>` beside the project: `active.json`, the setup each car was driven with last, and `data.db` with `runs` (every run with its car, setup, track and value) and `prints` (the setups LFS sent, with their names).

## The script
- **Saved names** and **The cars**: `setupNow`, `useSetup`; `isMyPlid` keeps out the physics of another car viewed.
- **Runs**: `follow` takes each reading of the speed to `followStart` and `followBraking`; `record`.
- **Comparing**: `runsOf`, `differ`, `verdict`.
- **Screens** and **Events**: `checkDetails`, `spoil`.

## Test
The test (50 checks) drives starts, stops and laps of known times with two setups and compares each measure and verdict, what must not count, setups LFS sends, forgetting, and a second run in single player from the car positions alone. Starts and stops were tried in LFS 0.8D too, on an AI car.
