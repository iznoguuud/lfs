# The Marshal project

Race control for the host and admins: a menu for the lights of the track and of a layout, lights that flash by themselves before a car in trouble, and a pit lane built in LFS's layout editor, with its speed limit and an exit that can be closed.

## Running
- LfsUI Runner: with *Host mode* on, add `marshal.lfsproj` and press *Run in LFS*.
- LfsUI Runner Console: `LfsUIRunnerCon.exe .projects\marshal.lfsproj`.
- LfsUI Studio: open `marshal.lfsproj` and press F9 (*Run in LFS*).

It is for host mode, on the LFS that hosts the server or for [a rented host](../LfsUIRunner.md#a-rented-host). In single player the lights work too, and the pit lane only tells you when you were too fast. It needs LFS 0.8 or later.

## The lights
`/i lights` lists the track's own start lights and those of the layout, in the order of the lap. LFS tells which there are and where: nothing has to be set up. Lights with the same identifier in the layout editor are switched together.

| Button | Shows |
|---|---|
| *Red*, *Green*, *Off* | that |
| *Flash* | amber on and off; the track's own lights, which have no amber, red |
| *LFS* | what LFS shows there itself |

- **All lights**: the buttons in the first line.
- **A car in trouble**: when a car brings out LFS's yellow flag, the last lights before it flash until it drives on. Then they are green for 5 seconds, and after that as before. A light an admin has set to red stays red. This needs a track with a path; an open layout has none.
- **A race start** gives the track's own lights back to LFS. Those of the layout stay as they are.
- **Read layout** is for lights that were placed or moved in the editor meanwhile. A layout that is loaded is read by itself.

## The pit lane of a layout
LFS watches the speed in the pit lanes of its own tracks. For one you built, put two InSim checkpoints across it in the layout editor, both to be crossed in the direction of driving:

1. *1st checkpoint* at the entry, *2nd checkpoint* at the exit (`PIT_IN`, `PIT_OUT`).
2. Make them as wide as the lane, and not across the track beside it. Who passes beside one has not crossed it.

- **In the lane** a driver sees the limit, in the units they chose, and whether the exit is open.
- **Too fast** brings the penalty once for each stay.
- **The exit** is closed and opened in the menu, or by `/i pit close` and `/i pit open`. Who leaves at red gets the same penalty. With lights at the exit give their identifier as `EXIT_LIGHTS`: they are red while it is closed, else green.
- **Penalties** are given in a race, to spectate at any time; outside of a race, and after the finish, the driver is only told. In the last lap 30 seconds take the place of a drive-through. AI drivers get none.
- **LFS keeps one penalty at a time**: a second drive-through before the first one is driven, as for speeding and then leaving at red, adds nothing.
- **A car that joins inside the lane**, out of the garage, is not watched until it crosses the entry.

| Setting | At first | Does |
|---|---|---|
| `PIT_LIMIT` | 80 | Speed limit in km/h; 0 is none |
| `PIT_MORE` | 1 | km/h over it that are let pass |
| `PIT_IN`, `PIT_OUT` | 1, 2 | The numbers of the InSim checkpoints, as the editor shows them; 0 is the finish line |
| `PENALTY` | drive-through | `warning`, `drive-through`, `30 seconds` or `spectate` |
| `EXIT_LIGHTS` | -1 | The identifier of the lights at the exit; -1 is none |
| `YELLOW` | on | Lights before a car in trouble flash by themselves |
| `SOUNDS` | on | LFS's sound for an error with a penalty |

| Command | For | Does |
|---|---|---|
| `/i lights`, `/i pit` | the host and admins | the menu |
| `/i pit close`, `/i pit open` | the host and admins | the exit |

## Screens
| Screen | Kind | Opens with | Shows |
|---|---|---|---|
| Lights | menu | `/i lights` | the lights and what they show, who is in the pit lane, the exit |
| PitLane | overlay | by itself | to a driver in the pit lane: the limit, and whether the exit is open |

## Data
None but the settings. What the lights show is given back to LFS as the project ends.

## The script
- **The lights of the layout**: `readLayout` asks LFS for its objects (the packet `AXM`), `takeObjects` finds the lights among them, `useFound` puts them into the order of the lap.
- **What they show**: `stateOf` (the exit, an admin's red, trouble, the rest), `switchLights`, `flash`.
- **Trouble**: `lightBefore`, `stepTrouble`, from `onCarFlag`.
- **The pit lane**: `crossed` takes LFS's packet `UCO`; `enterPits`, `leavePits`; `fine` and `wayFor` for the penalty.
- **The menu**: `fillLights`, `lightClick`.

## Test
The test (104 checks) loads layouts with lights, switches them one by one and all at once, stops cars before and behind them, and drives through a pit lane too fast, just fast enough, forwards and backwards, in the last lap, after the finish and in practice, with the exit open and closed, with every penalty, as a guest, an admin and in single player. At its end a car drives through a lane made of real checkpoints and is sent away, as LFS does it.

Tried in LFS 0.8D: the lights of a layout found, switched and flashing, those before a stopped car, the exit red and green; as a guest of a rented host, too fast in the lane and out at red, with every penalty, and 30 seconds in the last lap.
