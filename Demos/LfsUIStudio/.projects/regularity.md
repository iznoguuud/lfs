# The Regularity project

A regularity rally, as classic cars drive them. Not the fastest wins but who holds a set average speed most exactly. Secret controls along the way time the car against the ideal time, and the target speed changes as you go. The fewest points win.

## Running

- **LfsUI Studio**: open `regularity.lfsproj` and choose Run > Run in LFS.
- **LfsUI Runner**: `LfsUIRunner.exe .projects\regularity.lfsproj`, then *Run in LFS*.
- **Track**: any with a lap. On an open configuration or a drag strip the HUD says that it needs one.
- **Host mode**: made for it too. Every player has their own runs, menus and options, and the board compares them all. Without host mode it is for this computer's driver alone.

It sends no commands to the server, and needs neither OutSim nor OutGauge.

To drive: choose the speed and the laps in the menu, press *Start*, and cross the finish line. A run needs no race start; practice will do.

Speeds show in km/h or mph, as each player chooses: `/i run units mph`. The target goes up and down by 10 km/h in both.

The speed and the laps at first, the start, the controls, the sections, the points and the medals are settings: *Settings* in LfsUI Runner changes them ([more](../LfsUIRunner.md#settings-of-a-project)). The rules below are those it comes with.

## Rules

| Rule | Effect |
|---|---|
| Target speed | 40 to 200 km/h, 90 at first. Choose one the car can average here, corners included |
| Laps | 1 to 10, 3 at first |
| Start | The clock starts as the car crosses the finish line, at half the target speed or more. Slower, as from the grid, the run waits for the next time |
| Sections | Two a lap. The first has the speed chosen, each other one 80, 90, 100 or 110% of it, never the same twice in a row. The HUD tells a new one 8 s ahead |
| Controls | One for about 600 m of road, 3 to 8 a lap, each at a random place of its part of the lap. New ones for each run |
| Points | One for every full 0.1 s late, two for every full 0.1 s early, 50 at most at one control |
| Errors add up | The ideal time runs from the start: time lost has to be made up before the next control |
| Medals | By the average a control: 2 gold, 5 silver, 10 bronze. Expert: 5, 12, 25 |
| Level | *Normal*: the HUD tells how early or late you are, and each control its error. *Expert*: neither, all is told at the end |

A run is stopped, and counts for nothing, when you leave the race or go to the garage, when the race starts again or ends, when the track changes, when the car leaves the route for 2 s, and when it is 2 minutes late. The clock stands while LFS is paused.

## Screens

| Screen | Kind | Opens | Shows |
|---|---|---|---|
| Hud | overlay | at start; `/i rallyhud` hides and shows it | The target speed, the next one and the lap. Below: early or late, the average so far and the points; for an expert the controls passed |
| Rally | menu | `/i rally` or *Rally* on the HUD | The speed, the laps, the level, your best with this car; *Start* or *Stop* |
| Results | menu | *Results* in Rally | The last run control by control: where it was, the target, the error, the points |
| Board | menu | *Board* in Rally | The best run of each driver and car on this track, at the level chosen, by the average a control |

`/i rally start` and `/i rally stop` do it without the menu.

## Data

In `regularity.data\<server>`, beside the project:

- `data.db`, table `runs`: every finished run with its track, car, level, driver, speed, laps, controls, points and average.
- `options.json`: the speed, the laps and the level, by driver.

Both go by the LFS user name. What was kept under a player name, where LFS told no user name, becomes the user's once LFS tells who it is.

## The script

- **Settings**: every number of the rules above, those a user may change first.
- **Saved data**: the table and its queries, `optionsOf`, `changeOption`. `onPlayerKnown` gives a user what was kept under the player name.
- **The road**: `loadRoad` measures the lap with `trackPath`.
- **The plan of a run**: `planSections` and `planControls` draw it, `idealTime` gives the time due at a place.
- **A run**: `startRun`, `tryStart` at the line, `drive` with the controls, `finishRun`, `stopRun`. The moments at the line and the controls are worked out between two car updates.
- **The HUD**: `targetText`, `progressText`; speeds go through `speedText`.
- **The menus**: `fillRally`, `fillResults`, `fillBoard` and the buttons.
- **Events**: `onCarUpdate` follows the car along the lap with `trackPosition`; `timeStep` leaves out pauses.

## Test

`LfsUIRunnerCon.exe .projects\regularity.lfsproj test=1`: 86 checks. The start, runs driven exactly, too fast, too slow and by the HUD's targets, a pause, all that stops a run, the results, an expert's run, the board, options and bests kept, host mode with a guest, who reads miles, a reload, the settings, and a user LFS tells later.

The test runs in the LFS Emulator, on a flat circuit at steady speeds. Whether the medals suit real driving is for LFS to show: the settings `MEDALS` and `EXPERT_MEDALS` change them.
