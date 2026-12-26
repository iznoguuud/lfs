# The Recorder project

Records races into its database: the events of the race (joins, laps, splits, pit stops, penalties, contacts, hits, results...) and every car's position five times a second. A recording is exported in parts, and `recorder.replay.js` plays the export back in the LFS Emulator, so that any project can be run and tested on a race that was driven in LFS.

## Running
- LfsUI Studio: open `recorder.lfsproj` and press F9 (*Run in LFS*).
- LfsUI Runner: `LfsUIRunner.exe .projects\recorder.lfsproj`, then *Run in LFS*.

It needs no host: it sends LFS nothing. A guest records what LFS sends a guest, which is every car in the race.

## Recording
- With *Auto on* (the start setting, kept between runs) a race start or restart begins a new recording and the return to the race setup screen ends it.
- *Record* / *Stop* in the menu, or `/i rec start` and `/i rec stop`, do it by hand at any time.
- A recording begins with its race's settings and the cars already in the race, so it can be played from its first item.
- What is recorded is written once a second: when the program stops, the last second is lost at most.

| Command | Does |
|---|---|
| `/i rec` | opens the menu |
| `/i rec start`, `/i rec stop` | starts and ends a recording |
| `/i rec export [number]` | exports a recording, without a number the newest |

## Exporting and replaying
*Export* writes `rec_<number>_1.json`, `rec_<number>_2.json`... into `recorder.data\<server>`, a part a second, 500 events and position frames each, and then the index `rec_<number>.json`: when the index is there, the export is whole.

```
LfsUIRunnerCon.exe .projects\recorder.replay.js server=Local project=.projects\coach.lfsproj number=3 speed=4
```

runs a project on recording 3, four times faster than driven, and prints the project's messages, the buttons on the screen at the end and its script errors. The project's saved data is not touched.

| Parameter | Is | Without it |
|---|---|---|
| `server=` | the server of `insim.ini` it was recorded on | `data=` is needed |
| `project=` | the project to run | the recorder itself |
| `number=` | the recording's number | the newest one exported |
| `speed=` | how many times faster than driven | 1. A script that measures time by `Date.now()` sees the faster time: use 1 for those |
| `data=` | the folder of the exported files | `recorder.data\<server>` beside the tool, of `server=` |

A test can play a recording too: `include("recording.js")` gives it `readRecording` and `playRecording`.

What a replay cannot give back:
- the gauges and the physics (`onGauges`, `onPhysics`), LFS's flags for a car (`onCarFlag`), what it tells of AI cars and setups, and which drivers are AI: they are not recorded;
- which car was whose among the other computers' drivers: their cars all come from one remote connection, which a script sees as -1 either way;
- fractions of the speeds in contacts, hits and violations, which LFS's packets round as well.

## Screens
| Screen | Kind | Opens with | Shows |
|---|---|---|---|
| RecHud | overlay | at start | whether it records, the recording's length, events and positions; the button to the menu |
| Recordings | menu | `/i rec`, the HUD's button | the recordings; a click on a number chooses the one *Export* and *Delete* act on (*Delete* asks for a second click) |

## Data
In `recorder.data\<server>` beside the project:
- `data.db`: `sessions` (a recording: when, track, race settings, totals), `events` (`seq` its order, `t` ms from the start, `type`, `data` as JSON) and `positions` (a row for each car and update; the cars of one update share a `seq`).
- `rec_*.json`: the exports.
- `settings.json`: whether *Auto* is on.

## The script
- **Database**: the tables and the SQL.
- **The cars**: the cars in the race (`addCar`, `moveCar`).
- **Recording**: `startRecording`, `stopRecording`, `note` (an event), `notePosition`, `writeWaiting` (a transaction a second).
- **Export**: `startExport`, `exportPart` (a part each `onTimer`, as a call may run a second at most).
- **Screens**: `refreshHud`, `refreshList` and the buttons' functions.
- **Events**: each event of LFS handed to `note`.

## Test
The test (39 checks) records a race with every kind of event, exports it in small parts and checks them, plays the export at double speed into a second run and compares that run's own recording with the first, item for item; then recording by hand, deleting, and what is kept between runs.