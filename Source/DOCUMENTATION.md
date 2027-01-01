# LFS Interface System Documentation

How the components and programs of this repository work, for developers.

To use the programs, read [LfsUIStudio.md](../Demos/LfsUIStudio/LfsUIStudio.md), [LfsUIRunner.md](../Demos/LfsUIStudio/LfsUIRunner.md), [LfsUIRunnerCon.md](../Demos/LfsUIStudio/LfsUIRunnerCon.md), [LfsUIPlayer.md](../Demos/LfsUIStudio/LfsUIPlayer.md) and [assistant.md](../Demos/LfsUIStudio/assistant.md).
To write projects, read [AGENTS.md](../Demos/LfsUIStudio/AGENTS.md) and the JavaScript API, [LfsJsApi.md](LfsJsApi.md).

## The documents

| Document | What is in it | Units |
|---|---|---|
| [The game](Docs/game.md) | The connection to LFS: sockets, the game, its settings and commands, OutSim and OutGauge | `LfsSocket`, `LfsQueue`, `LfsConfig`, `LfsGame`, `LfsCommands`, `LfsOutSim`, `InSim` |
| [The race and its views](Docs/race.md) | The race, the race map, the track, the canvases, the radar, the 3D view | `LfsRace`, `LfsRaceMap`, `LfsTrack`, `LfsPath`, `LfsCanvas`, `LfsGdiPlusCanvas`, `LfsD2DCanvas`, `LfsGLCanvas`, `LfsGdiP`, `LfsD2D`, `LfsOpenGL`, `LfsRadar`, `LfsRace3D`, `LfsRace3DRender`, `LfsRace3DD3D`, `LfsRace3DGL`, `LfsRace3DModels`, `LfsD3D9`, `LfsMath3D` |
| [Buttons and screens](Docs/screens.md) | LFS's buttons, layouts and their designer, the project | `LfsUI`, `LfsUILayout`, `LfsUIDesigner`, `LfsUIInspector`, `LfsUITreeView`, `LfsUIDraw`, `LfsUILetters`, `LfsUIProject` |
| [Running projects](Docs/running.md) | Projects and their scripts as they run | `LfsUIProjectRunner`, `LfsUISessions`, `LfsUIScript` and those with its name, `LfsUIRaceWatch`, `LfsUIPacketFields`, `LfsUIObjects`, `LfsUIFiles`, `LfsUIPlayers`, `LfsUISettings`, `LfsUISettingsMenu`, `LfsWeb`, `LfsSound`, `LfsUIDrawing`, `LfsOverlay`, `LfsLogView` |
| [Recordings](Docs/recordings.md) | A run recorded and shown again | `LfsGameRecorder`, `LfsGamePlayer`, `LfsTimeline`, `LfsScreenView`, `LfsUIRecording`, `LfsUIIncident` |
| [Scripts and databases](Docs/scripts.md) | The JavaScript engine, its debugger, the checks, the script editor, databases | `LfsJs`, `LfsJsDebugger`, `LfsJsFormat`, `LfsCInterop`, `LfsUILint`, `LfsUILapper`, `LfsUIScriptEdit`, `LfsSqlite` |
| [Panes](Docs/panes.md) | The panel split by bars that all forms have | `LfsSplitPanel` |
| [The programs](Docs/programs.md) | LfsUI Studio, the AI assistant's tools, LfsUI Runner, its console, LfsUI Player | Those of `Demos\LfsUIStudio` |
| [Themes](Docs/themes.md) | The looks of the programs' windows | `ThemeUi` |
| [Projects and their tests](Docs/tests.md) | The tests, the LFS Emulator, its drivers and clock | `LfsGameEmulator`, `LfsAiCar`, `LfsClock`, `LfsUIProjectTester` |
| [Demos and building](Docs/building.md) | The demos; building the programs, the help and the DLLs |  |

On this page: [how the components fit together](#how-the-components-fit-together), [the units](#the-units), [how data flows](#how-data-flows) and [the rule about threads](#the-rule-about-threads).

## How the components fit together

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".diagrams/components-dark-v1.svg">
  <img src=".diagrams/components-light-v1.svg" alt="Three games, TLfsGame which is LFS, TLfsGameEmulator and TLfsGamePlayer with a recording, feed the race and the buttons; the first two feed the runner and the recorder too; the race feeds the runner too, and the test and the recorder work on these">
</picture>

An arrow goes from what gives to what uses it. One to or from a group stands for each component in it. What each component is, and why they are linked so, is in the [README.md](../README.md#how-they-fit-together).

## The units

| Unit | What it is |
|---|---|
| `LfsSocket` | The connection inside a component: TCP or UDP, a receive thread |
| `LfsQueue` | `TLfsPacketQueue`: packets that wait for the main thread, a socket's, or those of a game inside the program |
| `LfsGame` | `TLfsBaseGame`, what gives LFS's packets and takes the program's; `TLfsGame`, LFS itself: InSim over TCP, OutGauge and OutSim over UDP; `ILfsGameFollower`, what follows a game |
| `LfsCommands` | `TLfsCommands`, what a program can have LFS do: a part of each game |
| `LfsOutSim` | OutSim's packet, read and made |
| `LfsRace` | The race's state: players, connections, positions, traces |
| `LfsTrack` | The track's path, or its roads learned from the cars |
| `LfsPath` | Outlines of lines and curves, SVG's path data too, and transforms, for Direct2D's canvas and a script's drawings |
| `LfsRaceMap`, `LfsCanvas` | The race map, and the canvas it draws on: `LfsGdiPlusCanvas`, `LfsD2DCanvas` or `LfsGLCanvas` |
| `LfsRadar` | The cars around the viewed one |
| `LfsRace3D` | The 3D view: its engines (`LfsRace3DRender`: `LfsRace3DD3D` Direct3D 9, `LfsRace3DGL` OpenGL) and its shapes (`LfsRace3DModels`) |
| `LfsUI` | In-game buttons |
| `LfsUIProject` | A project: in-game screens made of button layouts, their script and its test; `TLfsUIProjectGroup`, a list of projects ([its section](Docs/running.md#groups-of-projects-tlfsuiprojectgroup)) |
| `LfsUISessions` | A project's screens shown to each connection on its own ([Sessions](Docs/running.md#sessions-lfsuisessions)) |
| `LfsUIProjectRunner` | `TLfsUIProjectRunner`: runs projects with their JavaScript scripts, one or several at once, over one connection ([Running projects](Docs/running.md)) |
| `LfsUIScript` | What a script can call and be told, by names, parameters and help; a new project's script |
| `LfsUIScriptRun` | A script as it runs: loaded, called, its timers, its debugger; what the projects that run at once share |
| `LfsUIScriptCars`, `LfsUIScriptLayout`, `LfsUIScriptFiles`, `LfsUIScriptData`, `LfsUIScriptSounds`, `LfsUIScriptWeb` | A script's functions by their subject ([How a script is run](Docs/running.md#how-a-script-is-run)) |
| `LfsUIScriptValues` | What LFS tells as a script gets it: the names of its values, its packets' parts as JavaScript has them |
| `LfsWeb` | Requests to addresses on the web, for a project's script ([Web requests](Docs/running.md#web-requests-lfsweb)) |
| `LfsSound` | WAV files, tones and a voice at this computer, for a project's script ([Sounds](Docs/running.md#sounds-lfssound)) |
| `LfsUISettings` | The settings of a project: constants its script marks, and the values chosen for them |
| `LfsUISettingsMenu` | The runner's menu in LFS that changes them ([Settings](Docs/running.md#settings-lfsuisettingspas)) |
| `LfsUIPlayers` | Who the players of a run are, and what they chose for themselves: `players.ini` ([Players](Docs/running.md#players-lfsuiplayers)) |
| `LfsUIRaceWatch` | What happens in a race that LFS sends no packet for: gaps, bests, cars that stand or spin, or come into a place ([its events](Docs/running.md#race-events)) |
| `LfsUIPacketFields` | A packet for a script: its bytes, or its fields by LFS's names, both ways; the values of a setup ([Packets](Docs/running.md#packets-lfsuipacketfields)) |
| `LfsUIObjects` | The kinds and colours of a layout's objects by names (`LfsUIObjectKinds`), and LFS's layout files |
| `LfsUIFiles` | LFS's files for a script, from their bytes to JSON: layouts, setups, replays, laps (RAF), cars of the garage (`_info.bin`), shapes of tracks (SMX) |
| `LfsUIDrawing` | What a script draws: its shapes read from JSON, and painted on a canvas |
| `LfsOverlay` | A see-through window over LFS's, drawn on with Direct2D |
| `LfsClock` | The time a project's run goes by, which a test can simulate ([The clock](Docs/tests.md#the-clock-lfsclock)) |
| `LfsAiCar` | A car of the LFS Emulator driven by LFS's AI controls |
| `LfsGameEmulator` | An LFS played inside the program, to test it without the game, with AI drivers for its cars ([The LFS Emulator](Docs/tests.md#the-lfs-emulator-tlfsgameemulator)) |
| `LfsGameRecorder`, `LfsGamePlayer`, `LfsTimeline`, `LfsScreenView` | A run recorded, any moment of it shown again without LFS, and the views for it ([Recordings](Docs/recordings.md)) |
| `LfsUIRecording` | The recording's file ([Recordings](Docs/recordings.md)) |
| `LfsLogView` | `TLfsLogView`: a log's lines as a list, in colours ([A log shown](Docs/running.md#a-log-shown-tlfslogview)) |
| `LfsUIProjectTester` | Runs the tests of projects, in JavaScript, in the LFS Emulator |
| `LfsUILint` | The static checks of a project ([its section](Docs/scripts.md#static-checks-lfsuilint)) |
| `LfsUILapper` | A server's LFSLapper, taken over for LfsUI Runner ([its section](Docs/scripts.md#lfslapper-taken-over-lfsuilapper)) |
| `LfsUILayout` | A screen's button layout: its elements, groups, selection and undo |
| `LfsUIDesigner`, `LfsUIInspector`, `LfsUITreeView` | The views that edit a project's layouts |
| `LfsUIDraw` | Draws a button as LFS shows it (`LfsDrawButton`, `LfsDrawText`), a whole screen into a bitmap (`LfsDrawButtons`), and has the base of the controls that show one (`TLfsScreenControl`) |
| `LfsJs`, `LfsJsDebugger`, `LfsJsFormat` | The JavaScript engine (quickjs-ng, `LfsJs.dll`), its debugger for a program with windows, and the formatter (Prettier) |
| `LfsUIScriptEdit` | The script editor (Scintilla, `LfsScriptEdit.dll`) |
| `LfsSqlite` | SQLite databases (`LfsSqlite.dll`) |
| `LfsTypes`, `LfsConfig`, `LfsMath3D`, `LfsCInterop` | Shared types and texts, LFS's own settings, 3D maths, calls into the DLLs |
| `LfsControls` | `TLfsPanel`, the base of what paints its whole window (race map, radar, 3D view, timeline, the layout's views): a `TCustomPanel` for its `BorderStyle`, in `clWindow`, which takes the focus at a click. With `Ctl3D` the border is sunken, without it a line as the theme has it round lists (`LfsPaintFrame`), on a dark ground `LfsFaintLine` |
| `LfsDialogs` | The dialogs the components make in code, the folder file dialogs open in (`LfsDialogFolder`), Windows' dialogs in the middle of their window (`LfsExecute`, `LfsCenterDialog`), and a list sorted by a click on a heading, with its arrow (`SortByColumn`, `ShowSortArrow`) |
| `LfsRegister` | Puts the components, their icons (`LfsComponents.dcr` in Delphi 7, `LfsComponentsRad.dcr` in RAD Studio) and their editors in the IDE |
| `LfsSplitPanel` | `TLfsSplitPanel`: a panel split into panes, with bars for the mouse ([Panes](Docs/panes.md)) |
| `LfsGdiP`, `LfsD2D`, `LfsD3D9`, `LfsOpenGL` | The project's own import units, in Delphi 7 syntax |

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".diagrams/units-dark-v1.svg">
  <img src=".diagrams/units-light-v1.svg" alt="LfsSocket carries LfsGame; LfsRace and LfsUI build on LfsGame, the race's views on LfsRace, LfsUIProject on LfsUI, and the runner, tests and recordings on that; LfsGamePlayer on LfsGame; LfsUIDraw on the layouts, the designer and LfsScreenView on it">
</picture>

An arrow goes from a unit to one that is built on it. Only the nearest links are drawn: `LfsGamePlayer` is built on `LfsRace` too. Not drawn: the shared units, those only a script's functions need, and `LfsLogView` and `LfsSplitPanel`, which are built on `LfsTypes` and `LfsClock` alone.

## How data flows

1. LFS sends packets; the socket's thread puts them into a queue (`TLfsPacketQueue`), which the main thread empties.
2. `ProcessPacket` of the game handles each packet and hands it to its followers (`GamePacket`). Setting a follower's `Game` property makes it one.
3. After each batch they are told `gnBatchDone`. `TLfsRace` updates there, once per batch.
4. The race then tells its views (`Views`): every `TLfsRaceMap`, `TLfsRadar` and `TLfsRace3D` whose `Race` it is. They implement `ILfsRaceView` and link themselves (`TLfsRace.Link`).

`TLfsGameEmulator` and `TLfsGamePlayer` are games in the place of `TLfsGame` ([Games and followers](Docs/game.md#games-and-followers-tlfsbasegame-ilfsgamefollower)): what follows is the same.

## The rule about threads

Every event runs on the main thread, in console programs too. A console program must dispatch its main thread's messages (`LfsDispatchMessages`), as LfsUI Runner Console's wait loop does, or it gets no packets and no timers.

The windows that take these messages (the sockets', the timers', the frame thread's, the studio's pipe's) are made by `LfsNewWindow` (`LfsTypes`): message-only ones, never `AllocateHWnd`'s or a `TTimer`'s, which are windows of the screen. Wine makes none of those without a display. It raises an error when there is no window, as without one nothing would arrive. A window class left by an earlier load of the package (Windows keeps it, with that build's address) is registered again.
