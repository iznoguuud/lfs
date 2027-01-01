# The Slalom project

A slalom on any road. It puts cones on the road ahead of your car, times you through them and takes them away again. Pass them left and right in turn; a cone you hit and one you pass on the wrong side cost seconds.

## Running
- LfsUI Studio: open `slalom.lfsproj` and press F9 (*Run in LFS*).
- LfsUI Runner: `LfsUIRunner.exe .projects\slalom.lfsproj`, then *Run in LFS*.

It runs with and without host mode:
- **Without**: for your own car, in single player or on a server you host.
- **In host mode**, on the LFS that hosts the server: every player can drive one, one after the other.

It needs LFS 0.8 or later, which places the cones in single player and for the host of a server and its admins. The track needs a lap: on an open layout there is no road to put them on. Choose a straight and wide piece of it, in practice best: the cones stand there for everybody.

The number of cones, their distance and colour, and the seconds of a fault are settings: *Settings* in LfsUI Runner changes them ([more](../LfsUIRunner.md#settings-of-a-project)).

## How it goes
1. Stop on the road and press *Start* (or `/i slalom start`). No other car may stand on the course.
2. The start, two green posts, is 30 metres before you. The cones follow, 8 of them 18 metres apart, then the finish, two red posts.
3. The time runs from the green posts to the red ones. Pass the first cone on either side, the next one on the other, and so on.
4. A cone you hit costs 1 second, once. One you pass on the same side as the one before costs 3.
5. The cones go 4 seconds after the finish.

A reset of the car, a race start, leaving the race, `/i slalom off` and two minutes without finishing end the run.

| Command | Does |
|---|---|
| `/i slalom` | the board |
| `/i slalom start` | puts the cones |
| `/i slalom off` | ends your run |

## Screens
| Screen | Kind | Opens with | Shows |
|---|---|---|---|
| Hud | overlay | at start | what to do, the time and the faults of the run; *Start*, *Board* |
| Board | menu | `/i slalom`, *Board* | who drives or drove last, your own best, and the best run of each of six drivers |

## Data
`data.db` in `slalom.data\<server>` beside the project: `runs`, each finished one with the driver, the car, the course (cones and distance, `8x18`) and the time in ms, faults included. The board compares runs of the same course only.

## The script
- **The road**: `pathNow`, `roadAt` (a place so many metres along the lap), `ahead`.
- **The course**: `placeGate`, `placeCones` (`placeObject`), `clearCones` (`removeObject`).
- **A run**: `begin`, `drive`, `crossed` (where and when a line was crossed, between two car updates), `finish`, `callOff`.
- **Events**: `onObjectHit` knows a cone by its number.

## Test
The test (33 checks) looks at where the cones are and in which colour, drives a clean run and one with a cone hit and cones on the wrong side, and checks what ends a run, a car on the course, the cones gone with the script, the times of the next run, and a guest in host mode.