# Projects and their tests

How projects and components are tested, and the LFS Emulator the tests run in. Part of the [documentation](../DOCUMENTATION.md).

- [Running the tests](#running-the-tests)
- [The LFS Emulator](#the-lfs-emulator-tlfsgameemulator)
- [Its drivers](#its-drivers-tlfsgameemulatordrivers)
- [The clock](#the-clock-lfsclock)
- [Testing projects](#testing-projects-tlfsuiprojecttester)

The example projects are in `Demos\LfsUIStudio\.projects`, each with its readme, and its test inside. [README.md](../../Demos/LfsUIStudio/.projects/README.md) there is their index; `Tests\linter.test.js` fails when it and the folder differ.

`include` looks beside the project, then in the program's `.projects` (`LfsProjectsFolder`), so a project elsewhere finds what is shared. The tests that wait begin with `fastClock`.

## Running the tests
Build LfsUI Runner Console first, with the DLLs beside it. No LFS is needed, and the one running on the computer is never touched. Tests can run at the same time.

| Test | Run it | Tests |
|---|---|---|
| `.projects\<name>.lfsproj` | `LfsUIRunnerCon.exe .projects\<name>.lfsproj test=1` | The project. [AGENTS.md](../../Demos/LfsUIStudio/AGENTS.md), section 8, has a test's functions |
| `Tests\events.test.js` | `LfsUIRunnerCon.exe events.test.js` | Every race event a script gets, the track and a new player name, the script loaded again, names in other alphabets, this computer's names on a server and in single player, the camera, a car put elsewhere, other projects' messages and values, packets sent, drawings and their moves, a picture, a test's own errors |
| `Tests\functions.test.js` | `LfsUIRunnerCon.exe functions.test.js` | A test's own functions: buttons by their text, `settings`, the checks, the test circuit, `include`, files (LFS's own too) and parameters |
| `Tests\host.test.js` | `LfsUIRunnerCon.exe host.test.js` | Host mode: each player's own screen, values, commands and user name, who may join; the same project without it; button IDs of a range (`ButtonIDs`); overlays elsewhere (`OverlayMove`) |
| `Tests\drivers.test.js` | `LfsUIRunnerCon.exe drivers.test.js` | The LFS Emulator's drivers: laps, splits, order and results of a race, the same race twice, a lapped car's blue flag; ten who overtake and touch, one who joins them |
| `Tests\driving.test.js` | `LfsUIRunnerCon.exe driving.test.js` | `trackPath` and `trackPosition`, `fastClock`, an AI car the script drives: by single controls, round the circuit after the path, twice the same, and in the way of the others |
| `Tests\timers.test.js` | `LfsUIRunnerCon.exe timers.test.js` | `setTimeout`, `setInterval`, `everyDay`, clearing them and `await`, to the ms by the fast clock (`timers.lfsproj`) |
| `Tests\timers.days.js` | `LfsUIRunnerCon.exe timers.days.js` | The days of `everyDay` against a calendar of the test's own, over a year and the nights the clocks are changed, on a made up clock |
| `Tests\timers.real.js` | `LfsUIRunnerCon.exe timers.real.js` | The same by Windows' clock: how late they are, times missed |
| `Tests\web.test.js` | `LfsUIRunnerCon.exe web.test.js` | `webRequest` and `onWebAnswer`, nothing sent: who allows an address, those that only look like it, bodies, methods and headers |
| `Tests\players.test.js` | `LfsUIRunnerCon.exe players.test.js` | Who the players are (`driverKey`, `playerKey`, `onPlayerKnown`), texts by language, units, and `onGap`, `onBestLap`, `onBestSplit`, `onIdle`, `onSpin` (`players.lfsproj`) |
| `Tests\packets.emulator.js` | `LfsUIRunnerCon.exe packets.emulator.js` | What the LFS Emulator does by itself, against what LFS sent: people, races, votes, the grid, results and a qualifying in the order of their packets, every request, commands obeyed, cars and mods allowed, lines, flags, setups sent by *SS*, the layout, another track, checkpoints and circles crossed (`packets.lfsproj`) |
| `Tests\packets.test.js` | `LfsUIRunnerCon.exe packets.test.js` | Packets by their fields' names, told, sent and refused, and the values of a setup of LFS's (`packets.lfsproj`) |
| `Tests\files.test.js` | `LfsUIRunnerCon.exe files.test.js` | LFS's own files read by a script: a setup, both kinds of replays, a lap, a track's shape, a car of the garage, each made byte by byte; what is cut short, damaged or newer; `lfsFiles` (`files.lfsproj`) |
| `Tests\places.test.js` | `LfsUIRunnerCon.exe places.test.js` | `watchPlace` and `onPlace`: circles, lines, parts of the lap, cars too fast to be seen there, another track (`places.lfsproj`) |
| `Tests\about.test.js` | `LfsUIRunnerCon.exe about.test.js` | A project held to its `<about>`: `sendCommand` and `sendPacket` refused without `commands` and `packets` (`about.lfsproj`) |
| `Tests\linter.lapper.js` | `LfsUIRunnerCon.exe linter.lapper.js` | What is read out of LFSLapper, from `LfsUILapper.js` itself: its language, each rule and the settings it becomes, which `admin` and `laptimes` must have, and that `FromLapper.md` names them all |
| `Tests\linter.test.js` | `LfsUIRunnerCon.exe linter.test.js` | The static checks, from `LfsUILint.js` itself: every example project and their index, a test's functions against `AGENTS.md`, a project with 27 known faults, others with faults in the XML, the script and the file |
| `Tests\lfscheck.lfsproj` | LfsUI Studio, *Run in LFS* | What only the real LFS can tell: `/i gears` (an AI car's gears by number), `/i admin` |
| `Tests\LfsUIHubTest.dpr` | As `LfsSocketTest.dpr`, with `Demos\LfsUIStudio` in the unit path too | The hub's list and what is installed from it, without the web: versions, hashes, what a project says of itself (`ReadAbout`), one changed here, one of the same name, a wrong file. `LfsJs.dll` beside it |
| `Tests\LfsUIAlertTest.dpr` | As the one before | When errors are told at an address, in one message or later, not twice; addresses, what Discord gets, answers that refuse. Nothing is sent: the time is the test's |
| `Tests\LfsSocketTest.dpr` | `dcc32 -U..\Source LfsSocketTest.dpr` | A real connection, which the LFS Emulator goes past: TCP, packets cut in pieces, UDP, both ends of a connection, one made in a thread, `Active` in a form file |
| `Tests\LfsMultiTest.dpr` | `dcc32 -U..\Source -E<folder of the DLLs> LfsMultiTest.dpr` | Projects at once, each with its own; *Watch only*; messages, shared values, `setTimeout`; LFS's files; one added, removed, read again; `/i run`; LFS gone and back; menus, camera, lights, AI cars, HUDs; settings and their menu; button IDs; lines typed; every packet's fields; a run recorded and shown; other alphabets |
| `External\Js\LfsJsTest.dpr` | `dcc32 -U..\..\Source -E<folder of the DLLs> LfsJsTest.dpr` | The engine, the debugger and the database |

## The LFS Emulator (`TLfsGameEmulator`)
It is a game: set it as the `Game` of a runner, a race or `TLfsUI`, in the place of a `TLfsGame`, with `Flags`, `Prefix` and `UpdateRate` as that one has them (`Assign`). `Active`: the program is connected to it. Everything above the connection runs as with LFS.

- **It hosts the server** when connection 0 is not remote, else it is a guest (`IS_ISM`, sent with connection 0 and for `TINY_ISM`). It is in single player (`OnServer` false) while connection 0 is alone, has no user name and the program is no host program: no name in `IS_ISM`, a server's commands unknown.
- **What it does is LFS 0.8D's**, captured packet by packet: which packets come of something, in which order and when, and LFS's lines on its screen. `Tests\packets.emulator.js` has the captures as its expected values.
- **It answers as LFS does**, with the `ReqI`: `IS_VER` to `IS_ISI`, and every request, a `TINY_x` (`Requested`) or `SMALL_AII`, by what there is: `TINY_IPB` with no bans, `TINY_RIP` with no replay.
- **What `Flags` ask for** alone comes: contacts, object hits, hotlap violations, car updates (`GiveCars`, `GiveNodes`), join requests, setups, the changes of the layout, the colours of messages.
- **`IS_STA` comes at each change** of what is in it (`StateChanged` compares it with the last one told), and always as a race starts and ends.
- **LFS's lines** (`Say`): who connects, joins, leaves, penalties, results, a track loaded. What a program writes to the chat, to all or to this computer comes back too, as from LFS.
- **A server is slow to tell** its switches and allowed cars after a change: for `ServerLag` those of before (`TLfsEmulatorSetting`, `Told`).
- **A race start ends its car updates** until the program asks for them again (`SMALL_NLI`), harsher than LFS, which was seen to do so only after a connection in its race setup screen.
- **Its methods are what happens in LFS**: `AddConnection`, `AddPlayer`, `StartRace`, `Lap`, `Split`, `Pit`, `PitLane`, `Contact`, `CarUpdate`, `RaceResult`, `View` (the car viewed), `Gauges`, `Physics`, `TypeLine`, `Click`, `TypeIn` and the others. `Give` gives any record of `InSim.pas`.
- **The message loop processes what they send**, as from LFS; `Process` does at once. `Close` ends the connection from LFS's side, `Reset` starts afresh.
- **An older LFS**: `LfsVersion` is what it says it is (`0.8D` at first); its packets stay those of today.
- **What the program did**: `Button(ClickID)` and `Buttons` (`TLfsShownButtons`, each a `TLfsButton` with the connection it is shown on), `Messages` (messages, and commands as typed), `CarUpdateInterval`.
- `AiInput` gives what the program set of an AI car's controls; a car of its `Drivers` drives by them.
- `Viewed`, `Camera` and `IsFreeCamera` are the car and the camera the program chose (`IS_SCC`, `IS_CPP`), `Moved(PLID)` where it put a car (`IS_JRR`): an update tells the new place, and a driver goes on from there.
- `Lights` are the bulbs the program switched (`IS_OCO`), the track's or a layout's by their number.
- **Join requests**: with `ISF_REQ_JOIN` a car of `AddPlayer` is in the race only when the program lets it in or gives no answer, as in LFS (after 3 s there). `InRace` ones are not asked about.
- **Commands** are noted. With `ObeyCommands` those of `CommandNames` are done (`Obey`), sent by the program or typed by the host or an admin (`TypeLine`), and answered by `IS_ACR`, LFS's own words before it. A command it does not know is only noted.
- **Those about a driver** take a user name or a player name (`FindDriver`). A car has one penalty (`FStates`), the last one given; on the grid none is given (`StartsIn`).
- **Those that set the race** (`SetRace`) bring `IS_STA`, a switch (`HOSTF_x`) nothing. A new length counts for the race that runs, for the `Drivers` as well.
- **`/restart`, `/qualify` and `/end`** are decided at once (`Vote`: `IS_VTN`, `SMALL_VTA`) and done by a timer, 3 s later on a server, 1 s in single player (`VoteDone`); `/cv` and `TINY_VTC` take them back, another start or end too.
- **The grid** (`FGrid`, `IS_REO`): as the cars joined, after a race by its results and `/start` (`GridByResults`), or as the program gives it (`OrderGiven`): in the setup screen, or between `SMALL_VTA` and the start. The `Drivers` stand in it.
- **Setups**: `SetSetup` is a guest with *SS* on. `IS_SET` goes out behind each `IS_NPL` and at a race start, only to the host and only of another computer's player.
- **Another track** has an empty layout: on a server before the state tells the track, in single player once more when it is loaded (`TrackLoaded`, `TINY_AXC`), with what was placed meanwhile.
- **The layout** is what the program put on the track (`Objects`), told for `TINY_AXM`, and at each change with `ISF_AXM_EDIT`. `CarUpdate` reports the InSim checkpoints and circles a car crossed since its last update (`CrossObjects`, `IS_UCO`), by its centre; LFS goes by its nose.
- `TLfsRace` learns no roads from it: its cars drive where no road is.
- It moves no car by itself: the program gives each update (`CarUpdate`), or its `Drivers` do. From two updates come the flags (`IS_FLG`) and that a car started or stopped (`IS_CSC`, `ToldOfCar`).
- Not in it: `IS_CCH`, `IS_CIM` and `IS_PLP` (`Give` sends them), the pedals and the steering of a contact, plates, skins, replays and screenshots.

```pascal
LfsRace1.Game := LfsGameEmulator1;
LfsGameEmulator1.Active := True;
LfsGameEmulator1.Active := True; // the program is connected
LfsGameEmulator1.AddConnection(0, 'me', 'Me');
LfsGameEmulator1.AddPlayer(1, 0, 'Me', 'XFG');
LfsGameEmulator1.Lap(1, 85000, 85000, 1);
```

## Its drivers (`TLfsGameEmulator.Drivers`)
A `TLfsEmulatorDrivers` that each `TLfsGameEmulator` makes for itself, no component. They drive its cars: `Drive(PLID, Skill)` one that is in the race, `AddDriver(Skill)` an AI driver who joins. `Leave` hands a car back.

- **The way** is LFS's path of the track (from the game's `FindLfsFolder`). Without a lap in it, or with `OwnCircuit`, it is the built-in circuit (`TLfsTrackPath.MakeCircuit`), which a test knows as `ovalPlace`.
- **The speed** of each place comes from its bend, then from what can be braked down to for the next ones: that of an XF GTI, within a few percent of LFS's AI. A step of skill (1 to 5) is 3 %.
- **What they tell** is what LFS would: car updates as often as asked for, with the race positions (0 in the first second), the height (the path's, `LfsPathAboveCar` lower) and blue flags, splits, laps, the finish, and the results 1 s after the last car over the line.
- **`IS_RST`** has the path they drive (`TellPath`): with LFS's files the nodes, the finish and the splits LFS tells.
- **A qualifying**: a first lap has no time (`NoTime`), a better one brings a result ahead of it, positions go by the best laps, and a car is told of up to its first time over the line after the minutes.
- **They react to each other** (`ChooseLane`, `HoldBack`, `KeepClear`): each drives in the right half of the road, brakes for a car before it as it still can, overtakes a slower one (`FGoes`) on the left once there is room, 2 % faster meanwhile, and steers toward nobody beside it. One that joins while others drive comes from beside the road.
- **Some touch**: in each lap a driver pushes more or less (`FPush`). One that does misjudges distances, up to 6 m, and speeds, up to 3 m/s. Cars that come into each other (`FindTouches`, 4.2 x 2 m) are told as `IS_CON` where they are (`Hit`, `CarsTouch`), part as two of the same weight, and their drivers are careful for the rest of the lap.
- **What a driver does** as they touch (`TellControls`, of a `CarsTouch` of the program's too): the inputs of a car the program drives, else those that go with how it moves (`TLfsAiCar.Follow`): throttle and brake by its acceleration, the wheel by the bend, the gear by its speed.
- They see the cars the program's inputs drive too, one the wrong way as well, not those of `CarUpdate`. They do not pit or refuel.
- `StartRace` puts them on the grid; the green light, from which the times of laps count, is 10 s later, 3 s in a qualifying. The first over the line at the race's end ends it for every one with their lap.
- **An AI car the program gives an input** (`IS_AIC`) goes by those from then on (`Controlled`, `MoveByHand`), from where it is, and `IS_AII` tells of it as often as asked for, once for any AI car (`Info`). `Drive` and a race start give it back.
- That car is a `TLfsAiCar`: two axles with tyres that slide past their grip, an engine with five gears, brakes, a flat road; 60 % of the grip beside it. Its figures are an XF GTI's, not taken from LFS.
- They move in steps of 20 ms of their own time, so the same `Seed` gives the same race to the thousandth. `TimesFaster` lets it run ahead of the clock; `Advance(Ms)` moves them on at once.
- `OnMove` can hold them, as `TLfsUIProjectTester` does while the test is paused. In a test they drive the built-in circuit always: another computer may not have LFS.

## The clock (`LfsClock`)
- `LfsClockTime`, `LfsClockNow` and `TLfsTimer` are Windows' time and timer, until `LfsClockSimulate(true)`. Then the time stands still but for `LfsClockMove`, which goes to the next timer due and runs it.
- `TLfsFrameTimer` is for what moves on the screen: `OnFrame` with each refresh of it (`DwmFlush`, waited for by one thread for all of them, which only posts a message), on a faster screen every second, third ... one. `Time` is the frame's (`LfsSeconds`).
- `LfsNewTimer` makes a `TLfsTimer` that goes by Windows' time in any case (`RealTime`), switched off. The VCL's `TTimer` is not used by the components: its window is one of the screen.
- `LfsClockTicks` are ms of a clock that does not jump when Windows' time is set, for what is due in some ms; the simulated time while there is one.
- `TLfsRepeats` tells whether a text came within the last so many ms: what goes on and on is told once, or with `FromFirst` again after that time (`TLfsUIAlerts`).
- By it go the script's `onTimer`, `setTimeout` and `formatDateTime`, the emulator's drivers, a test's `wait`, and, after `TLfsJs.UseClock`, a script's `Date` and `performance.now()`. SQL's time too.
- `LfsClockMoment` is the time for a recording: the ticks in hundredths of a ms, and what makes the date of them (`LfsClockDate`). Windows' time set meanwhile is seen within a second.
- What is drawn or logged goes by Windows' time. So does the limit of a script's call.

## Testing projects (`TLfsUIProjectTester`)
Link its `Testable`, its `Runner` (a `TLfsUIProjectRunner`) and its `Emulator` (a `TLfsGameEmulator`). `Run` runs the tests one after the other and gives whether every check passed.

- **What is testable** has `ILfsUITestable`: a `TLfsUIProject` (its `Test`), a `TLfsUIProjectGroup` (those of its projects, each read from its file), a `TLfsUITestFile` (a script in a file of its own, for a project; `ProjectFile` names it: `<project>.<what>.js`).
- **The project of a test runs alone** on the `Runner`, in the place of its own `Runnable` until the test ends (`TakeRunner`, `GiveRunnerBack`). One that cannot be read counts as a check that failed, and the next ones run.
- **Buttons** have the project's own numbers in a test (`ShownID`, `LfsID`), but for a `startLfs` with `ids`: then LFS's.
- `OnLine` gets a line for each check, for what the test prints and for the total; `Passed` and `Failed` count them, `TestError` tells why its code ended early. `Stop`, or `StopEvent` for a console program, ends a test at its next call or wait, `Stop` also one paused in the debugger, which does not pause at that error; `Running` tells of one.
- The test has an engine of its own, with the functions of `TestFunctions` and the script's (`TLfsUIProjectRun.AddFunctions`). `LfsUITestFunctions` lists them all, for an editor.
- `Prelude`, in JavaScript, adds parameters by name and the functions of `PreludeFunctions`: `check` and `waitFor`, buttons by their text, `settings`, the checks of what is shown and said, a table's rows, `joinMe`, and the test circuit, whose size it gets from `LfsTrack` (`LfsCircuitStraight`, `LfsCircuitRadius`).
- `LfsUITestFiles.js` has the files a test makes as LFS writes them (`setupFile`, `replayFile`, `lapFile`, `binaryFile`), run ahead of `Prelude`. `LfsUITestFiles.rc` makes the resource `LfsUITestFiles.res` of it, linked by the unit: after a change run `Demos\LfsUIStudio\build.ps1`. The `.res` is in git.
- `fastClock` simulates the time until the test ends. `Wait` then goes from timer to timer, with the program's messages between them, so a test can still be stopped.
- A run is without host mode, or with it by `startLfs({host: true})`, whatever the program has; the game's own `Host` is back after the test.
- `settings` changes constants in the project's `Script` while a run lasts (`ScriptWithSettings`); `StopLfs` puts the script back, unless the program changed it meanwhile.
- A test in a file is a tool too: `RunTest` runs it on any project (`project=`), `param`, `fullPath`, `readFile` and `listFiles` give it parameters and files.
- After each function that plays LFS it calls `Process`, so the project has taken the packets when the function returns.
- The project's data goes into a temporary folder (`DataPath`), deleted at the end. Its `Values` are set back at each `startLfs` and at the end.
- `OnLog` of the runner is taken during a test and still reaches the program.
- The program's messages go on during a test (`Application.ProcessMessages`), so the test can be debugged in it (`Debugger`); the runner's debugger is off meanwhile. `OnChange` tells of the test's begin, end and pauses: actions are not updated by themselves, as the program is not idle.
- While the test is paused the cars of `Drivers` wait, but the project's script runs on (its `onTimer` and `setTimeout`).
- `Prelude`, `LfsUITestFiles.js` and what a test includes are the program's own code to the debugger: no breakpoint or step stops in them. `LfsUITestInclude` gives the file an `include` means.
