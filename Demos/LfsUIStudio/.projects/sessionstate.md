# The Session State project

It keeps track of which cars are stopped, in the pit lane, under a blue flag (and who is behind them) or causing a yellow flag, and offers this to other projects that run at the same time. It has no screens: a driver sees nothing of it.

It is converted from the *Session State* module of [GIS Hub](https://gitlab.com/godot-insim/gis-hub), by an AI assistant from [FromGodot.md](../FromGodot.md) alone.

## Running
- LfsUI Studio: open `sessionstate.lfsproj` and press F9 (*Run in LFS*).
- LfsUI Runner: add it to the list together with the projects that use it, and press *Run in LFS*. To run several at once from the console: `LfsUIRunnerCon.exe .projects\sessionstate.lfsproj <other>.lfsproj`.

It works the same with and without host mode, and needs no host: it only listens to LFS. On its own it does nothing visible. To see it work, turn on the setting *Write every change to the log*.

## The rules
| State | Added | Removed |
|---|---|---|
| Pit lane | a car enters it | it leaves it |
| Stopped | LFS says the car stopped | LFS says it started again |
| Blue flag | a car is shown one; the car behind is kept | the flag goes |
| Yellow flag | a car causes one | the flag goes |

A car that goes to the garage or leaves the race is taken off every list. A race start or restart empties them. LFS tells only of a change: a car waiting on the grid is not in the stopped list, and one that stood before this project ran is not either.

| Setting | Default |
|---|---|
| Track blue flags, Track yellow flags, Track drivers in the pit lane, Track stopped drivers | on |
| Write every change to the log | off |

## For other projects
The state is the shared value `sessionState`:

```js
const state = getShared("sessionState"); // null when this project does not run
// { pitlane: [plid, ...], stopped: [plid, ...], blueFlags: { "plid": plidBehind }, yellowFlags: [plid, ...] }
```

Changes LFS tells of are sent as messages, after the shared value was updated. Check that `project` is `"sessionstate"` in `onProjectMessage`.

| Message | Data |
|---|---|
| `blue_flag_added` | `{ plid, carBehind }` |
| `blue_flag_removed`, `yellow_flag_added`, `yellow_flag_removed` | `{ plid }` |
| `pitlane_driver_added`, `pitlane_driver_removed` | `{ plid }` |
| `driver_stopped_moving`, `driver_started_moving` | `{ plid }` |

Another project can change the state, for example the pit lane of a layout, which LFS does not tell:

```js
tellProjects("sessionState:add_pitlane_driver", { plid });
tellProjects("sessionState:add_blue_flag", { plid, carBehind });
```

The names after `sessionState:` are `add_` or `remove_` followed by `pitlane_driver`, `stopped_driver`, `blue_flag` or `yellow_flag`. These change the shared value only; no message follows. `add_pitlane_driver` takes only a car that is in the race. They work even when the list's setting is off.

## Data
None. The state lasts as long as the script runs. *Reload* empties it, and it fills again as LFS tells of changes.

## The script
- **What other projects see**: `publish`, `tell`, `forget`.
- **What LFS tells**: `onPlayerJoin`, `onPlayerLeave`, `onRaceStart`, `onPitLane`, `onPacket` with `flagChanged` and `carStateChanged`.
- **What other projects ask**: `CHANGES`, `onProjectMessage`.

## Changed from the module
| In GIS Hub | Here |
|---|---|
| Module functions that give the lists (`get_...`) | The shared value `sessionState` |
| Module functions that change them (`add_...`, `remove_...`) | Messages `sessionState:...` |
| Signals | Messages of the same names |
| Four checkboxes on the module's page | Four settings, read when the script loads |
| Only the pit lane checkbox had an effect | Each of the four turns its list off |
| A car gone to the garage or out of the race stayed in the stopped list | It is taken off that list too |
| Texts with translations (French) | English |
| | A setting that writes the changes to the log |

## Test
The test (39 checks) fills and empties each list with what LFS tells, checks the messages and the shared value, sends cars to the garage and out of the race, restarts the race, asks for changes as another project does (wrong ones too), loads with a car already driving, and runs with the settings off and with the log on.

The flag, car state and garage packets are played by their bytes, as LFS's `docs\InSim.txt` has them. Seen in LFS 0.8D, with two AI drivers: stopped cars, yellow flags, the pit lane, a car gone to the garage, and what another project asks. A blue flag did not come up there.

## Licence
The script follows the module, which comes with GIS Hub and is under its licence:

> MIT License
>
> Copyright (c) 2025 Cyril Bissey
>
> Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:
>
> The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.
>
> THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
