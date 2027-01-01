# LFS Interface System Documentation

How the components and programs of this repository work, for developers.

To use the programs, read [LfsUIStudio.md](../Demos/LfsUIStudio/LfsUIStudio.md), [LfsUIRunner.md](../Demos/LfsUIStudio/LfsUIRunner.md), [LfsUIRunnerCon.md](../Demos/LfsUIStudio/LfsUIRunnerCon.md), [LfsUIPlayer.md](../Demos/LfsUIStudio/LfsUIPlayer.md) and [assistant.md](../Demos/LfsUIStudio/assistant.md).
To write projects, read [AGENTS.md](../Demos/LfsUIStudio/AGENTS.md) and the JavaScript API, [LfsJsApi.md](LfsJsApi.md).

## Table of Contents

**The components**
1. [Overview](#1-overview)
2. [Sockets (LfsSocket)](#2-sockets-lfssocket)
3. [The game (LfsGame)](#3-the-game-lfsgame)
4. [OutSim and OutGauge](#4-outsim-and-outgauge)
5. [Race (LfsRace)](#5-race-lfsrace)
6. [Race map (LfsRaceMap)](#6-race-map-lfsracemap)
7. [Track (LfsTrack)](#7-track-lfstrack)
8. [Canvases](#8-canvases)
9. [Radar (LfsRadar)](#9-radar-lfsradar)
10. [3D view (LfsRace3D)](#10-3d-view-lfsrace3d)
11. [Buttons (LfsUI)](#11-buttons-lfsui)
12. [Designing layouts](#12-designing-layouts)
13. [Project (TLfsUIProject)](#13-project-tlfsuiproject)
14. [Running projects (TLfsUIProjectRunner)](#14-running-projects-tlfsuiprojectrunner)
15. [JavaScript scripts (LfsJs)](#15-javascript-scripts-lfsjs)
16. [Script editor (TLfsUIScriptEdit)](#16-script-editor-tlfsuiscriptedit)
17. [Databases (LfsSqlite)](#17-databases-lfssqlite)

**The programs**

18. [LfsUI Studio](#18-lfsui-studio)
19. [LfsUI Runner](#19-lfsui-runner)
20. [Projects and their tests](#20-projects-and-their-tests)
21. [Demos](#21-demos)
22. [Building](#22-building)

## 1. Overview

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
| `LfsUIProject` | A project: in-game screens made of button layouts, their script and its test; `TLfsUIProjectGroup`, a list of projects ([its section](#groups-of-projects-tlfsuiprojectgroup)) |
| `LfsUISessions` | A project's screens shown to each connection on its own ([Sessions](#sessions-lfsuisessions)) |
| `LfsUIProjectRunner` | `TLfsUIProjectRunner`: runs projects with their JavaScript scripts, one or several at once, over one connection ([section 14](#14-running-projects-tlfsuiprojectrunner)) |
| `LfsUIScript` | What a script can call and be told, by names, parameters and help; a new project's script |
| `LfsUIScriptRun` | A script as it runs: loaded, called, its timers, its debugger; what the projects that run at once share |
| `LfsUIScriptCars`, `LfsUIScriptLayout`, `LfsUIScriptFiles`, `LfsUIScriptData`, `LfsUIScriptSounds`, `LfsUIScriptWeb` | A script's functions by their subject ([How a script is run](#how-a-script-is-run)) |
| `LfsUIScriptValues` | What LFS tells as a script gets it: the names of its values, its packets' parts as JavaScript has them |
| `LfsWeb` | Requests to addresses on the web, for a project's script ([Web requests](#web-requests-lfsweb)) |
| `LfsSound` | WAV files, tones and a voice at this computer, for a project's script ([Sounds](#sounds-lfssound)) |
| `LfsUISettings` | The settings of a project: constants its script marks, and the values chosen for them |
| `LfsUISettingsMenu` | The runner's menu in LFS that changes them ([Settings](#settings-lfsuisettingspas)) |
| `LfsUIPlayers` | Who the players of a run are, and what they chose for themselves: `players.ini` ([Players](#players-lfsuiplayers)) |
| `LfsUIRaceWatch` | What happens in a race that LFS sends no packet for: gaps, bests, cars that stand or spin, or come into a place ([its events](#race-events)) |
| `LfsUIPacketFields` | A packet for a script: its bytes, or its fields by LFS's names, both ways; the values of a setup ([Packets](#packets-lfsuipacketfields)) |
| `LfsUIObjects` | The kinds and colours of a layout's objects by names (`LfsUIObjectKinds`), and LFS's layout files |
| `LfsUIFiles` | LFS's files for a script, from their bytes to JSON: layouts, setups, replays, laps (RAF), cars of the garage (`_info.bin`), shapes of tracks (SMX) |
| `LfsUIDrawing` | What a script draws: its shapes read from JSON, and painted on a canvas |
| `LfsOverlay` | A see-through window over LFS's, drawn on with Direct2D |
| `LfsClock` | The time a project's run goes by, which a test can simulate ([section 20](#the-clock-lfsclock)) |
| `LfsAiCar` | A car of the LFS Emulator driven by LFS's AI controls |
| `LfsGameEmulator` | An LFS played inside the program, to test it without the game, with AI drivers for its cars ([section 20](#the-lfs-emulator-tlfsgameemulator)) |
| `LfsGameRecorder`, `LfsGamePlayer`, `LfsTimeline`, `LfsScreenView` | A run recorded, any moment of it shown again without LFS, and the views for it ([section 14](#recordings)) |
| `LfsUIRecording` | The recording's file ([section 14](#recordings)) |
| `LfsLogView` | `TLfsLogView`: a log's lines as a list, in colours ([section 14](#a-log-shown-tlfslogview)) |
| `LfsUIProjectTester` | Runs the tests of projects, in JavaScript, in the LFS Emulator |
| `LfsUILint` | The static checks of a project ([its section](#static-checks-lfsuilint)) |
| `LfsUILapper` | A server's LFSLapper, taken over for LfsUI Runner ([its section](#lfslapper-taken-over-lfsuilapper)) |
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
| `LfsSplitPanel` | `TLfsSplitPanel`: a panel split into panes, with bars for the mouse ([its section](#panes-tlfssplitpanel)) |
| `LfsGdiP`, `LfsD2D`, `LfsD3D9`, `LfsOpenGL` | The project's own import units, in Delphi 7 syntax |

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".diagrams/units-dark-v1.svg">
  <img src=".diagrams/units-light-v1.svg" alt="LfsSocket carries LfsGame; LfsRace and LfsUI build on LfsGame, the race's views on LfsRace, LfsUIProject on LfsUI, and the runner, tests and recordings on that; LfsGamePlayer on LfsGame; LfsUIDraw on the layouts, the designer and LfsScreenView on it">
</picture>

An arrow goes from a unit to one that is built on it. Only the nearest links are drawn: `LfsGamePlayer` is built on `LfsRace` too. Not drawn: the shared units, those only a script's functions need, and `LfsLogView` and `LfsSplitPanel`, which are built on `LfsTypes` and `LfsClock` alone.

### How data flows

1. LFS sends packets; the socket's thread puts them into a queue (`TLfsPacketQueue`), which the main thread empties.
2. `ProcessPacket` of the game handles each packet and hands it to its followers (`GamePacket`). Setting a follower's `Game` property makes it one.
3. After each batch they are told `gnBatchDone`. `TLfsRace` updates there, once per batch.
4. The race then tells its views (`Views`): every `TLfsRaceMap`, `TLfsRadar` and `TLfsRace3D` whose `Race` it is. They implement `ILfsRaceView` and link themselves (`TLfsRace.Link`).

`TLfsGameEmulator` and `TLfsGamePlayer` are games in the place of `TLfsGame` ([section 3](#games-and-followers-tlfsbasegame-ilfsgamefollower)): what follows is the same. A picture of how the components are linked is in the [README.md](../README.md#how-they-fit-together).

### The rule about threads

Every event runs on the main thread, in console programs too. A console program must dispatch its main thread's messages (`LfsDispatchMessages`), as LfsUI Runner Console's wait loop does, or it gets no packets and no timers.

The windows that take these messages (the sockets', the timers', the frame thread's, the studio's pipe's) are made by `LfsNewWindow` (`LfsTypes`): message-only ones, never `AllocateHWnd`'s or a `TTimer`'s, which are windows of the screen. Wine makes none of those without a display. It raises an error when there is no window, as without one nothing would arrive. A window class left by an earlier load of the package (Windows keeps it, with that build's address) is registered again.

### Panes (`TLfsSplitPanel`)
A panel split into panes by bars the mouse drags, in the IDE too. Each pane is a `TLfsSplitPanel`, which can be split again. It is linked to nothing.

| Member | What it does |
|---|---|
| `Split` | `lsVertical`: the panes side by side; `lsHorizontal`: one under the other. Changed, all panes begin with the same size |
| `BarWidth` | Of the bars between its panes (4) |
| `BorderWidth` | The margin round them all |
| `Align` | Of a pane: `alClient` takes the room the others leave. Without such a one, or with it closed, the last open pane does |
| `MinSize` | Of a pane (30): no bar makes it smaller |
| `AutoSnap` | Of a pane, on at first: a bar dragged so far that less than its `MinSize` is left closes it, on either side of the bar. A double click on a bar closes the pane it sizes, or opens it again |
| `Closed` | Of a pane: it has no size, a strip with dots is in its place. The last one open is not closed |
| `PaneSize` | Of a pane: its width or height as it was given, also while there is less room or it is closed. In a form file only for a closed one |
| `SplitPane(Direction)` | Halves a pane and gives the new one. What was in it is in the first half. Split the way the panel it is in is split, it gets a neighbour there; a panel split already gives nil |
| `RemovePane` | Frees a pane with what is in it. The last one left gives what it has to the panel, which is split no more |
| `Panes`, `Splitter` | Its panes in their order; the panel it is a pane of |

- In the IDE its right click menu has *Split Vertically*, *Split Horizontally* and *Delete Pane* (`TLfsSplitPanelEditor` of `LfsRegister`), and the left button drags a bar.
- A pane keeps the size it was given (its `Width` or `Height`, a drag) for when there is room for it again or it is opened. With too little room the panes beside the one that takes the rest give way first.
- A bar sizes the pane on its side away from the one that takes the rest. A hidden pane has no bar, and its room goes to that one.
- `BarWidth`, `MinSize` and `PaneSize` go with the DPI of the screen.
- The strip of a closed pane (`DrawStrip`) is twice as wide as a bar: five dots, under the mouse on a lighter ground, in shades of the panel's `Color`, so it fits any theme.
- A click on the strip opens the pane at the size it had, for which the pane beside it gives back room it took (`MakeRoom`); a drag from it opens it too. All of this works in the IDE as at run time: `WndProc` takes the cursor and a double click on a bar before the form designer, which keeps both.
- A bar is no control and nothing is drawn for it: it is the panel's own ground between two panes, in its `Color`.
- Against flicker all panes move in one go (`DeferWindowPos`), only what comes into view is painted (no `CS_HREDRAW`, `CS_VREDRAW`), and a drag goes by the screen's refreshes (`TLfsFrameTimer`), not by the mouse's moves.

## 2. Sockets (LfsSocket)

`TLfsSocket` is a plain class that connects and receives, no more. `TLfsGame` has three: InSim (TCP, its `Socket`), OutGauge and OutSim (UDP). No other game has one. `TLfsSocketThread` is its receive thread.

- **The game** gives it its methods as it makes it: for a packet (a size of -1: the connection ended), for the end of a batch, for an error.
- **`Active`** is the game's own: `Activate` reads its settings and opens InSim's, `NeedsChanged` opens and closes the other two.

### Connecting
- `Active` of the game connects and disconnects. A change to the state it already has does nothing.
- `Open(Address, Port)` makes the socket, then connects (TCP) or binds (UDP). The receive buffer is 256 KB, so a burst survives a busy main thread. InSim has `TCP_NODELAY`: small packets go out at once.
- `Close` stops the thread, closes the socket (which ends its blocking `recv`), waits for the thread, frees it and drops the data left.
- `Send` uses `send` on TCP and `sendto` on UDP; without a socket it sends nothing.
- `WSACheck` finds Winsock errors; they come through the component's `OnError`.

### `Active` in the form file
The component connects once the form is created and the message loop runs: `Loaded` sets a timer for the streamed `Active`, so events find what the form's `OnCreate` set up. Setting `Active` in code before then cancels the streamed one. It never connects at design time.

### Receiving
- The thread never waits for the main thread. It appends each read to a queue and posts one message to a message-only window (`LfsNewWindow`), unless one is on its way.
- The main thread takes the whole queue at once, so a burst of packets is one pass. `BatchDone` follows each batch.
- A post that fails (full message queue) is tried again with the next data; the end of the connection until it gets through.
- A TCP packet is put together from the reads it came in (`TLfsPacketQueue.Next`, at most 1020 bytes); an incomplete last one waits for the next read. A packet size below 4 bytes is reported and drops the connection.
- An event may run a message loop (a script paused in the debugger, a dialog). The packets that come then are processed inside it, after what was left of the batch before: none is lost and they stay in order. Each packet handed on is a copy.
- UDP has one packet per datagram.

### Looking for the other side (`Reach`)
- `Reach(Address, Port, Told)` connects in a thread (`TLfsReachThread`) and tells the main thread. A computer that does not answer holds a connect up for some 20 s.
- The connection it made is the one used when the component is activated next. `GiveUpReach` drops it.

### The queue (`TLfsPacketQueue`)
- Any thread puts packets in (`Add`); one message of its window has the main thread take all of them out, or `Flush` does at once. A game inside the program has one too: it can answer while a script is still in the call that asked, and the answer must not come in the middle of that.
- An event may run a message loop (a paused script, a dialog): a processing inside another goes on where that one is, so the packets stay in order.
- A socket's TCP packets are put together there (`Stream`).
- **Followed** (`Tap`): a `TLfsTap` is told of every packet before it is processed (`Taken`), and of every packet sent (`Sent`). It is set at the game (`TLfsBaseGame.Tap`). A recording is one.

### Settings of the running LFS
A `TLfsGame` without an `Address` takes its connection from the LFS running on this computer when it activates (`LfsConfig`). `FromLfs` tells whether it does:

| For | It takes |
|---|---|
| InSim | The port: `/insim=<port>` on LFS's command line (read through WMI) or `/insim <port>` in `data\script\autoexec.lfs` |
| OutSim | `OutSim Port` and `OutSim Opts` of its `cfg.txt` |
| OutGauge | `OutGauge Port` of its `cfg.txt` |

- Without a running LFS or an InSim port `TLfsGame` reports it (`OnError`) and does not activate.
- OutSim and OutGauge use `OutSimPort`, `OutSimOpts` and `OutGaugePort` then. It is reported when LFS has them off (`Mode 0`) or sends them to another computer (`LfsIsLocalAddress`: true for 127.x.x.x, 0.0.0.0 and this computer's own addresses).
- With an address the properties are used as they are, on this computer (`127.0.0.1`) too.
- `LfsConfig` also gives `LfsRunningFolder`, which `FindLfsFolder` of a game uses, and `LfsInstalledExe` after it.

An LFS that does not run can be started:

- `LfsInstalledExe` finds `LFS.exe` by what LFS registers in Windows for its links (`lfs://`) and replays.
- `LfsStart` starts it with `/insim=<port>`, the port of its `autoexec.lfs` or the one given. LFS opens the port some seconds later.
- `LfsPortOpen` tells when: it looks into Windows' table of open ports, so LFS sees no connection.
- `LfsWindow` is the window of the LFS that runs, `LfsClose` closes it as its close box does and waits for its end.
- `TLfsGame.LfsToStart` gives the `LFS.exe` to start before activating, that of `LfsFolder` first. It is empty when LFS runs or another address is set. The component starts nothing by itself.

## 3. The game (LfsGame)

### Games and followers (`TLfsBaseGame`, `ILfsGameFollower`)
A component that gives LFS's packets is a game, a `TLfsBaseGame`: `TLfsGame` is LFS itself, over TCP; `TLfsGameEmulator` plays one; `TLfsGamePlayer` gives those of a recording. What follows packets has a property `Game`.

- **`Game` is a `TLfsBaseGame` everywhere.** `TLfsRace` and `TLfsUI` take any of them.
- **`TLfsUIProjectRunner` and `TLfsGameRecorder`** need one that can be told something, `TLfsGame` or `TLfsGameEmulator`: a `TLfsGamePlayer` is refused as it is set, with an exception (`NeedLive`), in the Object Inspector too.
- **What a follower asks for or sends** goes to LFS, or nowhere: a recording has the answers already. `IsLfs` tells whether LFS itself gives the packets. A race learns a track's roads from those only.
- **`TLfsBaseGame`** has the followers, the events, what the program is to LFS (`Flags`, `Host`, `WatchOnly`, `Prefix`, `UpdateRate`, `Version`, `ButtonIDs`), `StartAnew` and `LfsFolder`, and it widens the packets of LFS 0.7.
- **By itself it is a game inside the program**, without a connection: `OnSent` has what the program sends, `Put` gives it something, `Close` ends the connection as LFS would, `Process` has all of it processed at once. The game each project of a runner has is such; the LFS Emulator overrides `Received`.
- **A game that gets its packets otherwise** overrides `GetActive` and `SetActive`, calls `ProcessPacket` for each packet and `BatchDone` after those that belong together, and `Notify(gnChanged)` as it begins or ends. One that cannot be told anything overrides `NeedLive` too.
- `TLfsGamePlayer` has the settings of an InSim program too, as its ancestor has them, but they do nothing: `LfsRegister` hides them in the Object Inspector (`UnlistPublishedProperty`).

### Main members of `TLfsGame`
| Member | What it does |
|---|---|
| `Address`, `InSimPort` | Where LFS runs. The port is 29999 by default (`LFS_INSIM_PORT`) |
| `OutGaugePort`, `OutSimPort`, `OutSimOpts`, `UseInSim`, `OnGauges`, `OnPhysics`, `NeedsChanged` | OutGauge and OutSim ([section 4](#4-outsim-and-outgauge)) |
| `AdminPassword`, `IName`, `Flags`, `Version` | Sent in `IS_ISI` on connecting |
| `Prefix` | A character LFS keeps for this program: a line starting with it is hidden from the other players and comes as `IS_MSO` with `MSO_PREFIX`. #0, the default, for none |
| `UpdateRate` | The time between car packets (`IS_NLP`, `IS_MCI`): `urRealtime` 10 ms, `urNormal` 30 ms (default), `urLow` 100 ms. Sent as `SMALL_NLI` on `IS_VER`, at once when it changes, and the interval in force (`SendNLI`) again at every race start: asked for in LFS's race setup screen it was seen to bring no car packets in the race after it |
| `LfsFolder`, `FindLfsFolder` | LFS's installation folder as set, and the one to use: `LfsFolder`, else that of the LFS running on this computer, else of the one installed (none at design time), with a trailing backslash. So it is there for a server elsewhere too. `TLfsRace` and the LFS Emulator's drivers read track paths from it |
| `LfsToStart` | The `LFS.exe` to start first when none runs (section 2) |
| `AlertAddress` | An `https` address where the program tells what fails on this server. The game only keeps it as a key of `ConfigFile`: LfsUI Runner sends (`LfsUIAlert`) |
| `ConfigFile` | An ini file that replaces these settings (below) |
| `Server`, `RestoreServer`, `KeptServerKey` | The server of `ConfigFile` to connect to (at run time only); one kept from an earlier run, the first one when it is gone; the key a program keeps it under, with the file's path for one of `UseConfigFile` |
| `DataName` | The name programs keep a server's data under: that of `Server`, `''` without a `ConfigFile` |
| `Commands` | What LFS can be told (below) |
| `Send(PacketType, Packet, Size)` | Sends any packet |
| `ButtonIDs` | The IDs LFS sees, `120-239`: each button of the program gets one of them as it is first sent (`IS_BTN`), and `IS_BFN`, `IS_BTC` and `IS_BTT` are translated, so nothing above the game knows. Empty, the default: the program's own. Not a key of `ConfigFile`, which programs side by side share. Set it before connecting |
| `IDs` | The IDs themselves (`TLfsButtonIDs`), which several `TLfsGame` can share. A deleted button keeps its ID until no unused one is left for a new button, so only those on the screen together count |
| `AskedFlags` | What LFS was asked for on connecting: `Flags` and the `GameNeeds` of the followers |
| `WatchOnly` | LFS is asked and told nothing: `Send` keeps every packet but the greeting, requests (`IS_TINY` without `TINY_VTC`) and `SMALL_NLI`, `SMALL_AII` (`HoldsBack`). Join requests are not asked for. A `TLfsGame` copies it from another one, nothing that stands in its place does |
| `SendNLI(Value)` | Another interval of car packets: 10 to 8000 ms in steps of 10, 0 stops them |
| `Deliver(PacketType, Packet, Size)` | Hands a packet to `OnPacket` and the followers as if LFS had sent it |
| `OnConnect`, `OnDisconnect`, `OnPacket`, `OnConsole`, `OnError` | The events |

Those of `LfsFolder` and `FindLfsFolder`, `Flags`, `Version`, `Prefix`, `UpdateRate`, all from `DataName` on, and `NeedsChanged` are `TLfsBaseGame`'s.

Deactivating processes an `ISP_NONE` packet, so the followers see the end, then sends `TINY_CLOSE` and closes the socket.

### Commands (`TLfsCommands`)
`Game.Commands` has a method for each thing LFS can be told: `Race.Game.Commands.ViewCar(3)`. Each makes its packet and gives it to the game's `Send`; a recording's game sends it nowhere. LFS's buttons are `TLfsUI`'s. `LfsSentText` gives the text of a command or message on its way to LFS.

| Method | What it does |
|---|---|
| `Tiny(SubT, ReqI)`, `Small(SubT, ReqI, UVal)` | Asks LFS for something (`TINY_x`, `SMALL_x`) |
| `Line(Text)` | A line as typed in LFS: a command of its own, or for the chat (`IS_MST`) |
| `Message(Text, Sound)` | A message on this computer's screen (`IS_MSL`) |
| `Tell(ID, Text, Sound, IsPLID)` | One to a connection, 255 for all, or to a car's driver (`IS_MTC`): only on a server LFS hosts |
| `ViewCar(PLID, InGameCam)` | Views a car, with a camera (`VIEW_FOLLOW` to `VIEW_CUSTOM`) or as it is (`VIEW_ANOTHER`) |
| `FreeCamera(X, Y, Z, Heading, Pitch, FOV, Ms)`, `CarCamera` | The free view without its buttons (`IS_CPP` with `ISS_SHIFTU`, `IS_SFP`), and the way out of it, which `ViewCar` is not |
| `DriveCar(PLID, Inputs)` | The inputs of an AI car (`IS_AIC`), one or several at once |
| `SetLights(Action, Index, ID, Data)` | The start lights (`IS_OCO`), the track's or a layout's |
| `MoveCar(PLID, X, Y, Heading, Repair)` | Puts a car elsewhere (`IS_JRR`): metres, degrees as LFS tells a car's heading, on the highest ground there |
| `AnswerJoin(UCID, Allow)` | The answer to a join request, an `IS_NPL` with `NumP` 0 that comes with `AF_ISF_REQ_JOIN` |
| `PlaceObjects(Action, Objects, ReqI)` | Objects of the layout put or taken away (`IS_AXM`), as many packets as they need. With a `ReqI` they are an answer to `TINY_AXM`, which the LFS Emulator gives by it |

`SendNLI`, the interval of the car packets, is `TLfsGame`'s own: it is asked for again at every race start.

### Settings file (`ConfigFile`)
Several programs can share an ini file, and a built program's settings change without building it again.

- It has a section `[Server <name>]` for each server, with all its settings (`LfsServerKeys`): `Address`, `Port`, `AdminPassword`, `IName`, `Flags`, `Host`, `WatchOnly`, `Prefix`, `Version`, `UpdateRate`, `LfsFolder`, `AlertAddress`, each a property with its value as a form file writes it (`Port` is `InSimPort`). Nothing is common to all.
- It is read each time the component activates (`ReadConfigFile`): the section of the `Server` chosen. `WriteConfigKey` writes a key into it. Nothing else reads or writes the file: a program asks the game.
- A key left out has the value the program itself gave (`FOwn`, kept before the first reading), so nothing of one server, its password least, goes to the next.
- Without an `Address` it is the LFS running on this computer. `Flags` do not decide on `Host`: without that key it is what the program gave.
- A name without a folder is the file beside the program (`ConfigFileName` gives the full name). Without the file it is as one without servers; writing a key makes it.
- `GetServers` lists them. `Server` chooses one, the first without a choice; a name that is not there, or that no folder can have, is an exception. A file without servers has *Local*, the LFS running on this computer.
- `ChangeServers` renames, adds, moves and takes out servers at once, by two lists of names, the second in the order wanted. The comments right above a server go with it; other sections, and servers it is not told of, stay where they are.
- `GetServerKeys` gives a server's keys as the file has them, also those that do not fit. `LfsServerNameFits` tells which names it takes.
- A server whose section is gone meanwhile keeps its last settings: never another one instead. `WriteConfigKey` is an exception then: no section comes back by it.
- A value that does not fit is reported through `OnError`, and the property keeps its value. So is a section `[InSim]` of older versions, once.
- `Assign` copies the settings: the window of the servers (`LfsUIStudio_frmInsimEdit`) has a game of its own to read and write every server's keys.

```ini
[Server Local]
UpdateRate=urLow
Flags=[AF_ISF_MCI, AF_ISF_CON]

[Server Garage]
Address=192.168.1.20
Port=29999
AdminPassword=secret
Prefix=!
```

LfsUI Studio and LfsUI Runner both name `server.ini`, or the file of `insim=<file>` on their command line (`UseConfigFile`: an exception when it is not there); [Demos/LfsUIStudio/server.ini](../Demos/LfsUIStudio/server.ini) explains every key.

### Protocol version
`InSim.pas` follows the [InSim documentation](https://www.lfs.net/programmer/insim) of LFS 0.8D: `INSIM_VERSION = 10` (LFS 0.8B and later), which `Version` asks for by default. To a program asking for an older version LFS does not send `IS_CON`, `IS_OBH`, `IS_HLV`, `IS_RIP`, `IS_REO` and `IS_PLH`. New in version 10:

- **LFS 0.7** answers with InSim 9, whose `IS_CON`, `IS_OBH` and `IS_HLV` are 4 bytes shorter: `Widen` gives them on as those of 10. `IS_AIC` came with 0.7F5, still InSim 9: for an older version the runner does not send it and logs it once (`TLfsUIScriptCars.AiCar`).
- **Times in ms**: `IS_CON`, `IS_OBH` and `IS_HLV` have a spare word and a 4 byte `Time` (44, 28 and 20 bytes); `IS_UCO`, `IS_CSC`, `IS_RIP` and `SMALL_RTP` give ms. `TINY_GTH` is now `TINY_GTM`; the old name stays as an alias.
- **48 players**: `IS_REO` (`REO_MAX_PLAYERS`), `IS_PLH` (`PLH_MAX_PLAYERS`), `NLP_MAX_CARS`.
- **AI control**: `IS_AIC` (`CS_x` inputs), `IS_AII` and `SMALL_AII` (AI car info).
- **Setups and lights**: `IS_SET` with `ISF_SET` (`AF_ISF_SET` in `Flags`), a guest's setup, sent by LFS to its host alone; `TINY_LCL`, the local car lights as `SMALL_LCL`.
- **Flags and fields**: `CCI_OOB` and `CCI_RETIRED`, `PIF_FLEXIBLE_STEER`, `RIFlags` in `IS_NPL` (`RIF_x`), the code page of a message in `MSOData` of `IS_MSO` (`LID_x`, `LID_CODE_PAGES`), `RaceLaps` 255 for no lap timing.

### Several connections
- A form can hold several `TLfsGame` and `TLfsRace` (LFS accepts up to 8 InSim programs). Each has its own socket, thread and state.
- Their buttons are not apart: local programs share the 240 ClickIDs, and the same ID is the same button (seen in LFS 0.8D). `ButtonIDs` gives each its own.
- A race has its game ask for the car packets (`GameNeeds`), whatever its `Flags`.
- Two races on one track without a path share its learned roads file: the last to save wins.

### Writing a follower
A component that follows a game has the interface `ILfsGameFollower`, as `TLfsRace`, `TLfsUI` and `TLfsUIProjectRunner` do:

- `GamePacket(Packet)`: every packet, in the order it came, after the game's own `OnPacket`;
- `GameNotice(Notice, Data)`: `gnBatchDone` the end of a batch, the place for work that should run once per burst; `gnStartAnew` what LFS told so far no longer counts, as at a jump in a recording; `gnChanged` the game was activated or deactivated; `gnGauges` and `gnPhysics` the viewed car's, with `Data` an `OutGaugePack` or a `TLfsOutSimData`;
- `GameNeeds`: what it needs of LFS: `needCars` (car updates), `needJoinRequests`, `needGauges` (OutGauge), `needPhysics` (OutSim), `needColors` (colour codes in `IS_MSO`, which LFS leaves out unasked). When OutGauge and OutSim change meanwhile it calls the game's `NeedsChanged`.

Its property `Game` is a `TLfsBaseGame`. The setter calls `LfsFollowGame(Self, FGame, Value)` and keeps `Value`; one to which a recording is of no use calls `Value.NeedLive(Self)` first. As the game is freed, with the form both are on too, `Notification` sets the field to `nil`; a follower that is freed leaves the game by itself.

### Text
LFS text (names, messages) is bytes in the code page of the last `^x` switch: `^L` Latin-1 (from the start), `^G` Greek, `^C` Cyrillic, `^E` Central Europe, `^T` Turkish, `^B` Baltic, `^J` Japanese, `^S` and `^H` Chinese, `^K` Korean, `^9` back to Latin-1. In a double-byte code page a lead byte and the next one are one character, also when that is `^`.

| Routine (`LfsTypes`) | What it does |
|---|---|
| `LfsTextRuns` | Splits text at its colour codes, each run in Unicode, for drawing it in colours |
| `LfsColorlessWide` | The text in UTF-16, without colours, the escapes turned back into their characters |
| `LfsColorless` | The same in the process code page; a letter that lacks becomes its closest one, or `?` |
| `LfsEscaped` | The reverse for text sent to LFS: special characters as their codes |
| `LfsTextToWide`, `LfsWideToText` | Only the code page switches decoded, or added: colours and escapes kept. The scripts' texts go this way |
| `LfsToWide`, `LfsFromWide` | Between the process code page and UTF-16 |
| `LfsToLiteral`, `LfsFromLiteral` | A string of the program as a player sees or typed it, its `^1` as it is: a `^` is there twice in LFS |
| `LfsShortened` | The first characters of a longer text and `...`, never part of a letter |
| `LfsWrap`, `LfsFirstWord` | A text in lines, broken at its spaces; its first word and the rest |
| `LfsStr`, `LfsFromBytes`, `LfsBytes`, `LfsSetStr` | Between packet bytes and strings |

- The escapes: `^v` `|`, `^a` `*`, `^c` `:`, `^d` `\`, `^s` `/`, `^q` `?`, `^t` `"`, `^l` `<`, `^r` `>`, `^h` `#`, `^^` `^`.
- Never use Delphi 7's own `WideString` to `string` conversion: it uses the user's locale, not the process code page (`CP_ACP`) that the controls use.
- In Unicode Delphi an LFS text is one character per byte, so no byte is lost whatever the process code page. A letter above U+00FF there goes in an LFS code page.
- `LfsCharIn(C, Chars)` is `C in Chars` in Delphi 7 and `CharInSet` in Unicode Delphi, which would warn.

## 4. OutSim and OutGauge

LFS sends the viewed car's dashboard (OutGauge, port 30001) and its physics (OutSim, port 30000) over UDP to the ports of its `cfg.txt`. `TLfsGame` receives both, by a socket each; `OutPort` tells the port, 0 while it is closed.

- **Each opens by itself** while the game is active and somebody wants it: a follower that needs it (`needGauges`, `needPhysics`), or the program, by a handler of `OnGauges` or `OnPhysics` that is set before the game activates. So a port is taken only then: one program alone can receive on it.
- `NeedsChanged` looks again. The runner calls it as a script is loaded or gone.
- **A dashboard without InSim**: `UseInSim = False`. LFS needs no InSim port then.
- From an LFS on this computer they are received on `127.0.0.1` alone (no question of the firewall's), from another one on every interface.
- Other games give both without a port (`TakeOut`): the LFS Emulator, and a `TLfsGamePlayer` what was recorded. So a dashboard shows a recording with `Game = LfsGamePlayer1`. They are in a recording when a script had `onGauges` or `onPhysics`.

### OutSim packets
- `OutSimOpts` must equal `OutSim Opts` in LFS's `cfg.txt` (hexadecimal there); without an `Address` it is read from there. `OutPort` gives the one in use.
- 0 is the plain `OutSimPack`. Any other value picks the blocks of LFS's `docs\OutSimPack.txt`: `OSO_HEADER`, `OSO_ID`, `OSO_TIME`, `OSO_MAIN`, `OSO_INPUTS`, `OSO_DRIVE`, `OSO_DISTANCE`, `OSO_WHEELS`, `OSO_EXTRA_1` (`1ff`, the default, is all of them, 280 bytes).
- `OnPhysics` (`TLfsOutSimData`) gives every block that came, in either format (`LfsReadOutSim`); its `Opts` tells which.
- A packet whose size does not fit is not delivered; `OnError` tells it once, until packets fit again.
- LFS sends OutSim only for the user's own car in multiplayer (the viewed car in single player and its replays), in `VIEW_DRIVER` or `VIEW_CUSTOM`.

### OutGauge packets
`OnGauges` (`OutGaugePack`) gives speed, RPM, gear, pedals and the rest of the dashboard.

## 5. Race (LfsRace)

`TLfsRace` follows a game (`Race.Game := Game`) and keeps the race's state.

### Main members
| Member | What it does |
|---|---|
| `Player(ID, IsUCID)` | A player by PLID or UCID; `nil` for 0 and for a connection without a player |
| `NextReady(Slot, Player)` | Goes through the players whose position is known |
| `ViewPLID`, `View(PLID)` | The car viewed in LFS; another one shown as if it were, until LFS tells of one |
| `Refresh`, `Reset` | Asks LFS for the state again; empties it |
| `Traces`, `UnitsPerTrace` | How many points of each car's trace are kept (a circular buffer), and the metres between them |
| `UpdateInterval` | The least ms between two updates (default 50; 0 after every batch) |
| `Track`, `TrackPath`, `TrackRoads`, `TrackBounds` | The track, see [Track](#7-track-lfstrack) |
| `RoadsFolder` | Where learned roads go. Paths come from the game's `FindLfsFolder` |
| `OnUpdate`, `OnViewerChange`, `OnPlayerAdd`, `OnPlayerRemove` | The events |

### Updates
- Every packet is applied as it comes. The update (player events, the views, `OnUpdate`) runs once per batch, and only after packets that change the race: `VER`, `NONE`, `RST`, `STA`, `NCN`, `NPL`, `PLL`, `CPR`, `TINY_REN`, `MCI`.
- `UpdateInterval` slows it down while packets keep coming; a timer runs the update after the last change.
- Without a game (packets given to `GamePacket`) it updates at once.
- Names and plates are stored with one extra byte, so they always end with a zero (LFS sends plates without one).

### Cars around a car
- `Radar(Info1, Info2, Radar)` adds the direction of car 2 seen from car 1: left or right up to 20 m sideways within 3 m along the car, front or back up to 20 m within 6 m sideways.
- The zones overlap, so four flags give eight directions (`right` and `front`: ahead on the right). A car within 3 m along the car is only beside it; one in front or behind is also left or right when more than 2 m sideways.
- Flags collected over several cars merge and cannot tell "front" from "front-left". For display use one direction per car: `Directions(Player)`, `Distances(Player)`, `DirectionsToStr`.
- `NearCars(Player)` gives every car within 20 m, those in no direction too: metres to the right (`Side`) and ahead (`Ahead`), and the degrees it is turned clockwise (`Turn`).

## 6. Race map (LfsRaceMap)

`TLfsRaceMap` shows a race (`Race`), and with `CanvasType` chooses its canvas: GDI+ (default), Direct2D or OpenGL. `BeginUpdate` and `EndUpdate` batch changes.

### The world on the control
- `FitToWindow` fits everything, `BoundsMargin` pixels (10) from the edges; `FitTo(Area)` a part of the world, until the next `FitToWindow`. The closest is 20 pixels per metre.
- `Zoom` is pixels per metre, `ZoomUnit` (1.1) a wheel step's factor; `TranslatePoint` puts a world position (metres) on the control, `TranslatePoint3D(Point, Z)` one at a height.
- The world holds the track, grown by `TrackPadding` percent (default 10), and the cars with `ExtendPadding` metres (250) around them. It only grows; a view that was zoomed or panned keeps its place then.
- `OnBuildWorld` adds the application's own positions, each with `ExtendWorldTo(P)`.
- With `FollowView` a map that is zoomed or panned goes along with the car in view (`ViewPLID`), kept in its middle part (`FollowCar`). Not once it is dragged away or after `FitTo`, until another car is in view or the whole is fitted.
- `AddPath` shows the way a car drove, a line under the cars; the car itself has its colour then, and a name above it. `ClearPaths` takes them away.

### Mouse
| Action | Does |
|---|---|
| Wheel | Zooms |
| Left drag | Pans |
| Right drag | Turns the map (a degree per 2 pixels) and tilts it (up: toward the horizon) |
| Double click | Back to tilt 0 and `Rotation`; zoom and pan kept |

Without `ZoomEnabled` the map stays fitted: no zoom and no panning.

`MouseActions` (default none) adds:

- `rmaViewOnClick`: a click on a car makes LFS view it (`ViewCar`);
- `rmaFitOnDblClick`: a double click also fits the view;
- `rmaCarHint`: a hint with the PLID and the name over a car (turns on `ShowHint`).

Details:
- A drag starts after 2 pixels and ends when the button is released, outside the control too. A click at the end of a pan does nothing; `OnMouseUp` still sees `IsPanning`.
- `OnMouseUp` and `OnDblClick` run before the map's own actions, and `OnPointClick(Map, MapPoint)` before `rmaViewOnClick`.
- The map passes on only real moves. Windows repeats `WM_MOUSEMOVE` at the same place when windows change, which would restart the hint pause each time.

### Rotation
- `Rotation` (0 to 359 degrees clockwise) is where the map starts and returns to; `RotationAngle` is the angle now. `Rotate` turns by `RotateStep` (default 90).
- A panned map turns about the middle of the control, any other about its own middle.
- The scale's text shows the angle and, when tilted, the tilt: `106m 0° 55°`.

### Tilt
`Tilt` is degrees off straight down (0 to 89). At 0 the map is exact, to scale. Tilted it is a perspective view drawn by the same canvas.

- The road's edges, the learned roads, the traces and the cars are at their heights, raised `HeightScale` percent (default 200) to be seen. Heights not known are left out.
- Cars stand on the map as lit solids with a shadow, drawn from the farthest to the nearest, each with its label. Untilted the tracked car is last, on top.
- Sizes are in pixels. Untilted the zoom leaves them alone; tilted, nearer cars are larger, never more than 1.6 times either way (`MarkerSize`).
- Clicks, hints, `CarStyle`, `OnPaintWorld` and `FitToWindow` work at any tilt.
- Points too near the eye or behind it are left out.

### Drawing your own things
- `CarStyle`: `csPoint` (a disc with a heading line), `csTearDrop` (a drop pointing ahead) or `csCustom`, drawn by `OnCustomDraw(Map, Car, MapPoint)`.
- `OnPaintWorld(Map, MapCanvas)` draws over the track and the traces, under the cars.
- `OnObjectAt(Map, Point, Found, Hint, Area)` tells the map what of yours is under the mouse: it shows a hand and the hint. `Area` is where it stays the same object (`ScreenArea` gives the pixels round a position). A car comes first where both are, and your object's clicks are yours (`OnMouseUp`).
- `PointFromScreenPoint(Point)` finds a car; `ScreenDistance(World, Point)` the pixels between a position and the mouse.

Both drawing events use a local canvas, `LocalCanvas(World, Z, Heading, OnGround)`: coordinates in pixels about a place, X ahead and Y to the left. The map turns, tilts and places what is drawn.

| Method | Draws |
|---|---|
| `SolidDrop`, `SolidCircle`, `SolidBox` | A shape with its outline: flat untilted; tilted a ball with a cone, a ball, a cube, lit, with a shadow |
| `FillStrip`, `FillPolygon` (convex), `FillDrop`, `FillCircle` | Filled, flat on the map, with an optional opacity |
| `StrokeCircle`, `Line` | Lines, flat on the map |
| `Text`, `TextAbove`, `TextBelow` | Upright text at a point, or over or under what was drawn |
| `Place`, `Center`, `Canvas` | A point of the control, the place's, and the map's own canvas |

- `OnGround` makes the pixels the map's own (metres times `Zoom`), for an area of the ground such as a hotspot.
- `Height` (pixels above the map) lifts a solid, a line or a text. `AheadToEye` tells that what is ahead of the place is behind a solid there: draw it first.
- On a tilted map the solids of `OnPaintWorld`, and what is drawn after them at the same place, are kept and drawn among the cars by depth. What is flat and has no solid stays on the ground.
- Solids are filled strips of the canvas, so they look the same on GDI+, Direct2D and OpenGL.

### Appearance
`BackgroundColor`, `BoundsBackgroundColor`, `BoundsColor`; `BorderStyle` and `Ctl3D` (`TLfsPanel`'s: `bsNone` as it is made); `Caption`, `CaptionVisible`, `Font` (the caption's); `ScaleVisible`, `ScaleFont`, `ScaleLineColor`, `ScaleLineSize`; `PointRadius`, `PointFont`, `PointLineColor`, `PointColorTracking`, `PointColorMoving`, `PointColorStationary`; `ShowTraces`, `TraceLineColor`; `ShowTrack`, `TrackColor`.

## 7. Track (LfsTrack)

A track configuration has a path file, or, when it is open (such as SO7 or AU1X), its roads are learned from where cars drive.

### Track and path

- The race reads the track name from the state packet (`IS_STA.Track`, e.g. `BL1`, `AU1X`) into
  `TLfsRace.Track`.
- The path is loaded from `<folder>\data\smx\<Track>.pth` (`LoadTrack`) into `TLfsRace.TrackPath` (`TLfsTrackPath`)
  when the track comes up. The folder is `FindLfsFolder`: `LfsFolder` of the race's game or, when
  that is empty, the folder of the `LFS.exe` running on this computer
  (the first one found, through `QueryFullProcessImageName`, so a 64-bit LFS works from a
  32-bit program), else that of the LFS installed (`LfsInstalledExe`); nothing at design time.
- Path file formats:
  - `SRPATH` (LFS 0.8): 56 byte header (at 24 the node of the finish line, at 28, 32 and 36 those
    of the splits, -1 for none), then 44 byte nodes: `Section: Integer`,
    `X, Y, Z: Integer` (1/65536 m), the direction in x, y and z (`DirX`, `DirY`; the third is not kept), `OuterLeft, OuterRight`,
    `RoadLeft, RoadRight` (`Single`).
  - `LFSPTH` (older): 16 byte header (at 12 the finish line), then 40 byte nodes (the same without
    `Section`).
- `Finish`, `Splits`, and `LapCount` and `LapNodes[i]`: the nodes of a lap in driving order, from the finish
  line. A file holds other
  roads too (the pits), before or after the lap's nodes and sometimes without a gap: the lap is the
  nodes round the finish line whose last one leads straight to the first. Drag strips, skid pads and
  open configurations have none. `LapLength` is its length, `Locate(X, Y, Place)` tells where a place is
  beside it (`TLfsTrackPlace`: metres along and to the right), `LapSplits` the metres to each split,
  `SectorAt(Along)` the sector of a place, 0 without splits.
- The nodes of LFS's files lie `LfsPathAboveCar` (0.43 m, measured) above the position of a car on them.
- `MakeCircuit` makes a built-in circuit of 588 m with two splits instead of a file's, for a game that drives on it
  (`TLfsBaseGame.BuiltInCircuit`: the LFS Emulator in a test).
- `Connected(i)`: nodes `i - 1` and `i` belong to one continuous piece (same section, no gap
  longer than three average steps). `RoadEdge(i, Side)` is the edge of the road at node `i`.
  `Bounds(Rect)` is the rectangle of the nodes. The path never changes, so the pieces (`Joined`),
  the road edges (`Edges[Side]`) and the bounds are worked out once, on loading; painting it
  allocates and computes nothing.
- Open configurations have no nodes (an empty or missing file). Their roads are learned.

### Learned roads (`TLfsTrackRoads`)

While the track has no path, every sample of a moving car's trace (every `UnitsPerTrace`
metres, the same samples as the car traces) goes to `TLfsRace.TrackRoads.Add(PLID, A, B)`: the
car moved from `A` to `B`.

#### One line per road

Each road is one continuous centre line of points (metres), not one line per car or lane.

- Points are at most `RoadsPointSpacing` (3 m) apart. Longer steps are split.
- **Known road**: a position within `RoadsMergeDistance` (6 m) of a learned segment that it
  projects onto, or of a corner of a line that it is past both segments of (the outside of a
  bend). That covers both lanes and both directions of a road. Beyond the end of a line is
  not on it.
- **New road**: a car off every known road extends its own open line. It starts where the car
  left a known road (the point on that road), or where it was.
- **Joining**: a car reaching a known road ends its open line on that road (the point on the
  road), so a branch meets the road it joins.
- **Driving on from an end**: a car leaving the last point of a road that no car extends and
  that does not end on another road continues that road; it does not start a new one beside it.
- **Own track**: the last 12 m of a car's own open line do not count as known road (that is
  where it just came from).
- **Jumps**: a move longer than `RoadsMaxJump` (40 m: pits, reset, spectate) ends the car's
  line. So does `Forget(PLID)` when the car leaves (`IS_PLL`).

#### Corrected while learning

The first car's line is where that car drove, not the middle of the road. Each later sample on
a known road moves the line across toward the sample:

- Only across the road: the shift is from the closest point on the line to the sample.
- Points within `RoadsMergeDistance` along the line take part, the nearer the more (weight
  `1 - distance / RoadsMergeDistance`), so the line stays smooth.
- Each point is a running average of the samples (`Weights`, capped at `RoadsMaxWeight` = 30
  so it keeps following the traffic).

Two lanes in opposite directions end up as one line in the middle.

#### Width

The same weighted average of the squared distance of the samples across the road is the
spread of the cars on it (`Spread`). Cars spread evenly over a road of width `W` drive their
centres over `W - RoadsCarWidth`, which has a squared spread of `(W - RoadsCarWidth)^2 / 12`,
so `Width = Sqrt(12 * Spread) + RoadsCarWidth`, at least `RoadsLaneWidth` (4 m). A road where
cars keep to one lane is a lane wide; a two-lane road or a wide area is wider, changing along
the road.

#### Heights

LFS gives a track without a path no heights, so the roads learn them from the cars too:
`Add(PLID, A, B, Z)` takes the car's height `Z` (metres, `CompCar.Z`) at `B`.

- A new point gets the height of the car that learned it; the points between two samples rise
  or fall evenly from the height of the line's end.
- Each later sample on a known road moves the heights of the same points as the correction
  across (above), the same way: a running average (`HeightWeights`, capped at
  `RoadsMaxWeight`). A car more than `RoadsLevelGap` (3 m) higher or lower than a point is on
  another level (a bridge over the road, a road under it) and leaves it as it is.
- Smoothing resamples the heights and fits them as it does the points, where all heights in
  the reach are known.
- `Height(Line, Index, Z)`: the height of a point, false where it is not known yet: the roads
  of files of version 4 and older have none until cars drive
  over them again. The 3D view (`TLfsRace3D`) draws the road surface `CarGround` (0.4 m)
  below it.
- `StretchHeights(Line, First, Size, Z, Known)`: the heights of a stretch of points, for
  drawing it: the known ones, and between two of them across a gap of at most
  `RoadsHeightGap` (25 m), evenly; `Known` says which points have one. Longer stretches
  without heights are left out by the 3D view and the tilted map (`TLfsRaceMap.Tilt`) until
  cars drive there: they could be anywhere above or below, and the height of a point nearby
  (a bridge, a ramp) would stand them in the air.

#### Off the road and rarely used: revisits

LFS reports nothing about the surface a car drives on, so the roads show themselves through
traffic:

- `Visits[i]`: how often cars came back over point `i` after it was learned. A car's step from
  `A` to `B` on known roads (both samples on a road) visits the learned points along its way:
  within `RoadsMergeDistance` of the step and on a line running about the same way (either
  direction). A road joining or crossing there runs another way and is not visited by it.
- A car's continuous pass visits a point once: each car remembers the last
  `RoadsRecentPoints` (64) learned points it visited (about 50 to 100 m of road), and a point
  among them is the same pass, also when cars in a pack take turns over it. Another car, or the
  same car on a later lap (long gone from its recent points), visits it again.
- Learning a road (the step that joins it to a known road, or a lap closing onto its own start)
  visits nothing.
- **Road**: a run of points with at least `MinVisits` visits: `RoadsMinVisits` (2), and
  `RoadsBusyShare` (10%) of the busiest point (`FBusiest`). Quiet stretches of at most
  `RoadsMaxGap` (12 m) inside a road are bridged, so a road is one solid piece. A road is at
  least `RoadsMinLength` (12 m) long (`NextStretch`).
- Where one car went once (off the road, a spin, a cut) is never a road; spurs and short cuts
  that cars rarely take disappear as the main roads get busy. A road shows from its third pass
  on.
- Past sessions fade: on loading (`FadeVisits`) the visits are scaled down so the busiest point
  has `RoadsLoadedBusiest` (20). Without it the visits would add up over the sessions and a new
  road would need more passes every session (10% of hundreds). The roads stay roads (at least
  `RoadsMinVisits`), the other points stay below it (they had less than 10% of the busiest),
  and a new road needs `RoadsMinVisits` again, then 10% of the new traffic.

#### Smooth curves

A cleaned up road is smoothed, so it flows like a road and not like the wobbles of the
traffic (`Smooth`):

- Its points are spaced evenly, `RoadsSmoothSpacing` (2.5 m) apart along it.
- Each point, and the spread, becomes a local quadratic fit (Savitzky-Golay) over the points
  within `RoadsSmoothReach` (15 m) each way. A quadratic follows the arc of a bend, so wobbles
  shorter than the reach go while bends keep their radius, also when a road is cleaned up
  again every minute. Near the ends the reach shrinks to stay centred; the ends, where roads
  join, stay where they are.
- Every point of a kept road gets at least the visits a road needs, so the bridged quiet
  stretches stay part of it: a road is one solid piece.

#### Clean-up, saving and loading

- `CleanUp` splits every line into its roads, smoothed (above), and the pieces between them
  that are no road yet (where cars went off the road, rarely go, or drove only once so far).
  Those are kept as **pending** lines: not drawn, but known roads that cars keep visiting, so
  they can still become roads, also in a later session.
- `CleanUp` (final, the end of a session): all lines; the cars' lines end, and every pending
  piece ages a session (`Sessions`). One that is still no road after `RoadsPendingSessions` (5)
  sessions goes. Only a session in which cars drove on the track counts (`Driven`, set by
  `Add`): a program started and closed again, or connected while nobody drives there, ages
  nothing, and `TLfsRace` then leaves the file as it is.
- `CleanUp(StaleAfter)`: only the lines no car extends that got no point for `StaleAfter` ms;
  the others are still being learned and stay as they are. Pending pieces keep their age.
- `SaveToFile` writes all lines, roads and pending lines, with their weights, spread, visits
  and age; `LoadFromFile` reads them back and learning goes on from them. A short session
  (disconnected soon) therefore loses nothing: its first passes are saved pending and become
  roads when cars drive them again, in this session or a later one.
- `TLfsRace.RoadsFolder` (published): folder of the `<Track>.roads` files, a relative one
  from the program's folder. Empty: `.tracks` beside the program.
- The race keeps the learned roads of a track without a path:
  - every `RoadsSaveInterval` (60 s) while on the track (the first time at its first car
    update): stale lines (`RoadsStaleTime`, 5 minutes) are cleaned up and the file is saved, so
    a crash loses a minute at most;
  - when leaving: track change, `RoadsFolder` change, a disconnect, the race
    destroyed: the final clean-up, and the file is saved;
  - when the track comes up again, its file is loaded.

File format (`LFSROADS`, little endian):

| Field | Type |
|---|---|
| Magic | 8 chars `LFSROADS` |
| Version | `Integer` (4) |
| Line count | `Integer` |
| per line: point count | `Integer` (at least 2) |
| per line: Sessions | `Word` (0 = road, else the sessions it ended pending) |
| per point: X, Y, Weight, Spread | 4 x `Single` (metres, samples, square metres) |
| per point: Visits | `Word` |
| per point: Height, HeightWeight | 2 x `Single` (metres, samples; 0 samples = not known) |

Versions 1 to 3 held roads only: version 1 X, Y, Weight (loaded with `RoadsMinVisits` visits),
version 2 also Visits, version 3 also Spread. Version 4 had no heights (loaded as not known).
Version 5 (heights) cannot be read by programs built before it: rebuild every program that
shares a roads folder.

### Drawing

- `TLfsRaceMap.ShowTrack` (default true) and `TrackColor`.
- With a path: both road edges of every continuous piece, 1 px.
- Learned roads: every road filled as wide as it is (`TLfsTrackRoads.Width`, at least 1 px),
  one solid piece with smooth edges (`TLfsCanvas.DrawRoad`): the centre is a
  Catmull-Rom curve through the points (cubic Bezier segments), the width changes smoothly
  between them, and the edges are offset along mitred normals (`MiterNormals`). GDI+ and
  Direct2D fill the outline as a polygon (nonzero winding); OpenGL fills a triangle strip with
  an anti-aliased one-pixel edge.
- Lines (traces, path edges) use the same curve (`DrawPolyline`). GDI+
  (`DrawLines`, round joins) and OpenGL (one strip per anti-aliasing band, mitred) draw the
  polyline in one piece, as Direct2D does (`DrawLines`, one geometry with round joins).
- The track is part of the map's world (`TLfsRace.TrackBounds`: the path or the learned roads,
  loaded or learned as cars drive), grown about its centre by `TrackPadding` (published, 10 % of
  its width on the left and the right, of its height at the top and the bottom: `LfsGrowRect`), so
  the map fits it, not only the cars. The cars are in it with `ExtendPadding` (250 m) around them,
  and so are the application's own positions (`OnBuildWorld`: `ExtendWorldTo` for each). The world
  only grows: with the track as it is learned, with cars and positions outside it.

### Constants (`LfsTrack.pas`)

| Constant | Value | Meaning |
|---|---|---|
| `RoadsMergeDistance` | 6 m | closer to a learned road is that road |
| `RoadsPointSpacing` | 3 m | most between two learned points |
| `RoadsMaxJump` | 40 m | a longer move is not driving |
| `RoadsMaxWeight` | 30 | most samples a learned point averages |
| `RoadsMinLength` | 12 m | a shorter stretch is no road |
| `RoadsMaxGap` | 12 m | a road goes on over a shorter quiet stretch |
| `RoadsMinVisits` | 2 | revisits of a road at the least |
| `RoadsPendingSessions` | 5 | sessions a line may end without being a road |
| `RoadsBusyShare` | 10% | revisits of a road at the least, as a share of the busiest point |
| `RoadsLoadedBusiest` | 20 | visits of the busiest point after loading (past sessions fade) |
| `RoadsRecentPoints` | 64 | learned points a car remembers visiting (one pass) |
| `RoadsSmoothSpacing` | 2.5 m | between the points of a cleaned up road |
| `RoadsSmoothReach` | 15 m | quadratic fit of a cleaned up road, each way |
| `RoadsCarWidth` | 2 m | a car's width |
| `RoadsLaneWidth` | 4 m | a road is at least this wide |
| `RoadsLevelGap` | 3 m | a car higher or lower than a point is on another level |
| `RoadsStaleTime` | 5 min | a line no car extended for this long is learned |
| `RoadsSaveInterval` | 60 s | how often a race cleans up and saves |

### Lookups

Learned points are found through a grid of `RoadsMergeDistance + RoadsPointSpacing` (9 m)
cells: an open addressing hash table from cell to a linked list of the points in it. A
position within `RoadsMergeDistance` of a segment is within one cell of one of the segment's
ends, so the 3 x 3 cells around a position hold every segment it can be on. A point moved by a
correction is added to its new cell too.

## 8. Canvases

What the race map and the window over LFS ([section 14](#drawings-lfsuidrawingpas-lfsoverlaypas)) draw on. `TLfsCanvas` is the abstract base, for any `TCustomControl`; a new backend descends from it. `BeginKept`, `EndKept` and `DrawKept` keep what stays the same as a picture (GDI+ and Direct2D): the map's ground and track (`PaintGround`), a script's drawings.

| Canvas | Draws with |
|---|---|
| `TLfsGdiPlusCanvas` | GDI+ into a DIB section, copied with `BitBlt` (about 3.5 times faster than `DrawImage`) |
| `TLfsD2DCanvas` | Direct2D and DirectWrite |
| `TLfsGLCanvas` | OpenGL 1.1 |

### Shared by all
- Shapes: `DrawLine`, `DrawEllipse` and `DrawRectangle` (with a pixel snap), `DrawPolyline`, `DrawRoad`, `FillStrip`, `FillPolygon` (not on OpenGL), `Clear`. Fills take an opacity, and `Opacity` is that of all that is drawn.
- Text is turned into UTF-16 with the process code page first, so it is the same on every backend. Literals that are not ASCII must be in that code page.
- `TLfsCanvasFontCache` keeps each backend's fonts by their attributes, not by the font handle, which Windows may reuse.
- `FrameInterval` limits repaints while panning (30 ms on Direct2D and OpenGL).

### Canvases that draw on the window
Direct2D and OpenGL draw on the window itself (`DrawsOnWindow`).

- Such a canvas is made when the map gets its first points. Until then, and always in a designer, the map paints its title and frame with GDI+.
- It is made by a one-shot timer, not inside a paint: one made during a paint lost its first frame and left the window black.
- Once made it paints everything, the title after a disconnect too: painting in the device context between its frames left the next one black.

### GDI+ (`LfsGdiP.pas`)
- Declares only the flat functions used here, with no wrapper classes. GDI+ starts and ends with the unit.
- `TLfsGPPicture` is a picture of a file as premultiplied pixels; Direct2D's canvas keeps it as a bitmap while each paint has it.
- `LfsGPColor` (a `TColor` as opaque ARGB), `LfsGPCreateFontOf`, `LfsGPCreateFont` (falls back to the generic sans serif for a font GDI+ lacks), `LfsGPCreateTextFormat`, `TLfsGPSurface`. The radar and the 3D view's labels use them too.

### Direct2D (`LfsD2D.pas`)
- A line through many points is one shape with round joints (`DrawLines`). `TargetProperties` lets a descendant have another kind of target; `Lost` tells that a new canvas is needed.
- Declares only what the canvas uses and loads `d2d1.dll` and `dwrite.dll` on first use. Where they are missing the map uses GDI+.
- `LfsD2DFactory` and `LfsDWriteFactory` are one for all canvases, on the main thread: geometries, stroke styles and texts laid out serve every canvas and outlive a lost one.
- For a script's drawings only, not in `TLfsCanvas`: `Transform`, `PushLayer` (a mask, an opacity of all as one), `FillShape` and `StrokeShape` with a `TLfsPaint` (a colour or a gradient), `DrawLaidOut` (`TLfsD2DText`: coloured runs, an outline), `DrawPicture` with a part and an opacity.
- `LfsD2DGeometry` makes a geometry of a `TLfsPath`, `LfsD2DStroke` a stroke style (dashes, ends, corners).
- `BeginKept`, `EndKept` and `DrawKept` keep what was drawn as a bitmap of the canvas.
- `TLfsD2DBitmapCanvas` draws over what is on a `TBitmap`, through a device context (`ID2D1DCRenderTarget`).
- Frames are presented at once: waiting for the display's refresh held the main thread up to 16 ms a paint.

### OpenGL (`LfsOpenGL.pas`)
- Declares the OpenGL 1.1 functions used by the canvas and the 3D view, and links `opengl32.dll` statically.
- `TLfsGLContext` is a window's context: 4x multisampled where it can, with a depth buffer of `DepthBits`. `MakeCurrent` switches only when needed, so several windows take turns.
- The unit masks floating point exceptions (x87, and SSE on Win64), as drivers raise them in their own code.
- Lines and ellipses are smoothed with a one pixel alpha ramp along their edges, whatever the driver does.
- `TLfsGLFont` keeps smoothed glyphs in textures: characters 32 to 255 in one atlas, others on first use. With `PixelSnap` a text sits on whole pixels (still labels), without it at its exact place (moving ones).

## 9. Radar (LfsRadar)

`TLfsRadar` shows the viewed car in the middle, front at the top, and the cars around it up to `RadarReach` (20 m). `Style` tells how:

| `Style` | What it shows |
|---|---|
| `rsPlaces` (default) | A round face with rings at 5, 10 and 15 m, each car on it at its place and turned as it is, all to scale. The rim is lit in the directions that have a car |
| `rsBands` | The car in a ring of eight sectors, each of three bands: one lit for a car beyond 12 m, two within 12 m, three within 6 m |

- The colour goes by the distance too, between the middles of the cars: `FarColor`, `MiddleColor` within 12 m, `NearColor` within 6 m.
- Set `Race` and it updates itself. Without one, set `Distances` (metres, `RadarNoCar` for none) or `Directions`, for `rsPlaces` also `Cars` (`TLfsRaceNearCars`).
- In the IDE it shows three cars as a sample, whatever its `Race`.
- A car in none of the eight directions, as on another part of the track, is on the face of `rsPlaces` without its rim lit.
- Sizes: `CarLength`, `Gap` and `ZoneSize` (the ring) make the radius in both styles, `CarWidth` is the car's in proportion to its length, `SectorGap` (degrees) is between two sectors. With `AutoFit` the drawing scales with the control, these giving the proportions of a 120 x 120 radar.
- `CarColor` is the viewed car's. `ZoneColor` is the ring without cars; the face and the lines of `rsPlaces` are made of it, so a dark `Color` needs a dark `ZoneColor`.
- `Color` is the ground (`clWindow` as it is made). `BorderStyle` and `Ctl3D` are `TLfsPanel`'s: `bsNone` as it is made; the drawing is centred inside the border.
- `TLfsRadarPen` paints it: polygons from the points of half a shape, mirrored, moved, turned and scaled.

## 10. 3D view (LfsRace3D)

`TLfsRace3D` shows a race in 3D and updates itself (`Race`). Several views of one race show it from several cameras, each with its own device or context.

### Camera
| `Camera` | Where it is |
|---|---|
| `rcChase` | Behind and above the followed car |
| `rcHelicopter` | High above it, north up |
| `rcTrackside` | A TV camera beside the track ahead of the car, zooming to keep it the same size; moves on once the car is 110 m away |
| `rcOrbit` | Above the middle of the whole track |

- A left drag turns the camera round what it looks at (not the TV camera), the wheel zooms, a double click returns to its place (`ResetCamera`).
- `FollowPLID` picks the car: 0 (default) the one viewed in LFS, else the first. `OnCarClick` and `CarAt(X, Y)` find a car within 24 pixels.
- From above the cars are drawn larger the farther the camera is.
- `FrameRate` (default 60) draws in step with the screen (`TLfsFrameTimer`) and moves the cars between LFS's packets by their speed, direction and turn rate, at most 0.3 s on from when each came (`TLfsDriver.InfoTime`). 0 draws only with each update.
- A new position comes a little early or late: the car goes on from where it was drawn and gets to it in some 0.1 s (`CatchUp`), or at once when it is over 10 m off (a reset, the pits).

### The track
- **With a path**: asphalt between the road's edges, grass verges, red and white kerbs in bends tighter than 140 m, a white line elsewhere, and trees outside the outer limits (the same every time).
- **Without one**: the learned roads, as wide and as high as cars drive on them. Stretches without heights are left out. No trees.
- **The terrain** (`TLfsRace3DTerrain`) is a grid of up to 180 points each way that follows the track's heights 0.35 m under it, so it never shows through, and eases down to a plain that fades into the haze. Where several heights fall on a point the lowest counts (the road under a bridge). While roads are learned it is made again every 15 s, or with the next roads once a car is under it.
- **Learned roads** are built again every 3 s, the views in turns. The terrain takes some 75 ms: a thread makes it (`TLfsRace3DTerrainBuild`) while the view goes on with the one before. Its mesh is in 16 pieces, and the engine gets one a frame (`Prepare`).

### The cars
- Every car is one dummy car (`LfsBuildDummyCar`), the tilted race map's `csPoint`: a ball 1.8 m across in the player's colour, with a black line to where the car heads (`LfsHeadingTip`, the map's too), a small white ball at its end. LFS's car models and skins are not read.
- The nose follows the slope. The car leans out of a corner by speed times turn rate (0.01 radians per m/s², at most 0.12). That is body roll: LFS sends no banking.
- The shadow lies on the ground, drawn 0.3 m nearer the camera so that a road slightly above it does not hide it.

### Appearance
`SkyColor`, `HazeColor` (the horizon and what the distance fades into), `GroundColor`, `RoadColor`, `VergeColor`, `LineColor`, `ShowNames`, `ShowTitle`, `Font`, `BorderStyle`; `Color` is the ground while there is no picture. The grass's texture holds only fine grain, as larger patches would repeat; its light and dark patches come from a noise over the world, in the vertex colours.

### Engines
`Engine` is `reDirect3D` (default) or `reOpenGL`; changing it makes the window again. Where an engine cannot draw, the view says so.

The view decides what is drawn. An engine, a `TLfsRace3DRenderer`, only carries the states and draws, so both give the same picture:

| Method | Does |
|---|---|
| `BeginFrame`, `EndFrame`, `SetCamera`, `SetWorld` | The frame and the transforms |
| `SetFog`, `SetFogOn`, `SetDepth`, `SetBlend` | The states |
| `SetSurface`, `SetPaint` | `sfWorld` lit with vertex colours, `sfUnlit`, `sfPaint` shiny |
| `NewImage`, `UseImage` | Textures, from ARGB pixel levels |
| `Prepare`, `DrawMesh` | A mesh; one of 300 vertices or more gets a buffer of the engine, before it is drawn or on its first draw |
| `BeginOverlay`, `DrawScreenQuad`, `EndOverlay` | Labels, in pixels |

- **Direct3D 9** (`LfsRace3DD3D`, `LfsD3D9`): windowed, presents at once, keeps Delphi's floating point precision (`D3DCREATE_FPU_PRESERVE`), 24 bit depth and 4x multisampling where there are. Buffers and textures are managed, so a lost device needs nothing made again. No D3DX.
- **OpenGL** (`LfsRace3DGL`): the fixed functions of 1.1, large meshes as display lists. Several views take turns with their contexts.
- **Maths** (`LfsMath3D`): vectors, 4 x 4 matrices of row vectors and ARGB colours, for both engines. Right-handed: X east, Y north, Z up. `LfsMatPerspective` builds either engine's depth range (`TLfsClipDepth`).

## 11. Buttons (LfsUI)

`TLfsUI` covers InSim's button protocol (`IS_BTN`, `IS_BTC`, `IS_BTT`, `IS_BFN`). It can keep the buttons it shows ("managed" buttons), show them again and pass clicks to each one's own handler. The LfsUIDemo demo shows every feature.

UCID 0 is the local computer, 255 every connection. A program that is no host control system should set `AF_ISF_LOCAL`: its buttons are local, and SHIFT+B hides them instead of SHIFT+I. `TLfsGame.Host` is that flag turned round: `True` for a host control program.

`ELfsUI` is raised for a ClickID above 239, `Send` on a button that is not managed, and an XML handler the owner does not have.

### A button (`TLfsButton`)
- **Packet fields**: `ClickID` (0 to 239), `Left`, `Top`, `Width`, `Height` (0 to 200), `Style` (`ISB_` flags), `TypeIn`, `Inst`, `ReqI` (default 1, comes back in clicks), `Text`.
- **The same, one by one**: `Color` (`bcLightGrey`, `bcTitle`, `bcUnselected`, `bcSelected`, `bcOk`, `bcCancel`, `bcText`, `bcUnavailable`), `Align`, `Clickable`, `Light`, `Dark`, `MaxChars` (to type in, at most 95), `InitText` (the dialog starts with the text), `AlwaysOn` (on every screen of LFS).
- `Caption` is the type-in dialog's. Caption and text share 240 bytes.
- `Tag` and `Data` are the program's. `Assign` copies the packet fields, texts and `Tag`.
- A managed button also has `UI`, `UCID`, `OnClick`, `OnType`, `Send`, `SendText` and `Delete`.

### Sending
| Method | Does |
|---|---|
| `CreateButton(...)`, `SendBTN(Button, UCID)` | Sends a button that is not kept; with `FreeOnSend` it is freed then |
| `SendText(ClickID, Text, UCID)` | Changes only the text. Use it to answer a typed text |
| `DeleteButton`, `DeleteButtons`, `ClearButtons` | Deletes one, a run of ClickIDs, or all of this program |
| `SendBFN` | The raw packet; the managed buttons it deletes are freed too |
| `HideButtons(UCID)`, `RequestButtons(UCID)` | Takes them off the screen, as SHIFT+B does, and brings them back |

### Managed buttons
- `Add(UCID, ClickID, ...)` keeps a button and returns it unsent: set it up, then `Send`. It replaces the one with that ClickID on that connection.
- `Find(UCID, ClickID)`, `FreeClickID(UCID, First)` (-1 when all are used), `Buttons[]`, `ButtonCount`, `SendButtons(UCID)`.
- They are freed when deleted, replaced, when their connection leaves, and on a disconnect. Look them up with `Find`; do not keep references.
- `AutoRestore` (default true) shows them again after SHIFT+B or SHIFT+I, after a reconnect, and on a new connection.

### Events
- `OnClick(Sender, UCID, ClickID, CFlags, ReqI)`: a click, with `ISB_LMB`, `ISB_RMB`, `ISB_CTRL`, `ISB_SHIFT` (`LfsClickFlagsText` as text).
- `OnType(Sender, UCID, ClickID, Text, ReqI)`: Enter in a type-in dialog. Such a button sends no click.
- `OnClear`, `OnRequest`: the user hid the buttons, or asked for them again.
- `OnEvent`: clicks and texts alike.
- The managed button's own handler runs first. A handler may delete its own button.

### XML layouts
`SendUI(Xml, Args, UCID, Managed)` sends every `<element>`, at any depth. Positions and sizes are in half units (0 to 400).

- **Attributes**: `id`, `left`, `top`, `width`, `height`, `text`, `bstyle`, `typein`, `caption`, `inst`, `reqi`, `tag`.
- **Applied over them**: `color` (a name such as `title`, `ok`, `cancel`, or 0 to 7), `align` (`left`, `center`, `right`), and `click`, `light`, `dark`, `inittext`, `alwayson` (`1`, `true` or `yes`).
- **Placeholders**: `{name}` in `text` and `caption` is filled from `Args` (name, value pairs).
- **Handlers**: with `Managed`, `onclick` and `ontype` name published methods of the component's owner (`TLfsButtonClickEvent`, `TLfsButtonTypeEvent`).
- **LfsUI Studio's own**: `type`, `anchors` and a `<group>` around elements; `SendUI` passes over them and sends a group's elements as any others.
- `TLfsButton.ReadXML` and `WriteXML` read and write one button's attributes.

```xml
<layout>
  <element id="100" left="230" top="80" width="160" height="80" dark="1"/>
  <element id="101" left="236" top="84" width="148" height="16" color="title" text="{title}"/>
  <element id="103" left="236" top="118" width="148" height="14" dark="1" click="1" color="text"
    caption="A message for the log" typein="60" text="Click to type" ontype="LayoutTyped"/>
  <element id="105" left="312" top="138" width="72" height="16" dark="1" click="1" color="cancel"
    text="Close" onclick="LayoutCloseClick"/>
</layout>
```

A layout sent from Delphi:

```pascal
// {title} is replaced; with Managed the buttons call the form's CloseClick
LfsUI1.SendUI(LoadedXml, ['title', 'Hello'], 0, true);
```

The files are plain XML, readable elsewhere too. A C# example that prints the elements with their nesting:

```csharp
using System;
using System.Xml.Linq;
using System.Collections.Generic;

class Program
{
    static void Main(string[] args)
    {
        PrintElements(XElement.Load(args[0]).Elements("element"), "");
    }

    static string Attr(XElement element, string name, string missing = "")
    {
        return (string)element.Attribute(name) ?? missing;
    }

    static void PrintElements(IEnumerable<XElement> elements, string indent)
    {
        foreach (var element in elements)
        {
            // Half units: LFS units are these divided by 2
            Console.WriteLine($"{indent}{Attr(element, "type")} id: {Attr(element, "id")}, " +
                $"left: {Attr(element, "left")}, top: {Attr(element, "top")}, " +
                $"width: {Attr(element, "width")}, height: {Attr(element, "height")}, " +
                $"bstyle: {Attr(element, "bstyle")}, text: {Attr(element, "text")}, " +
                $"typein: {Attr(element, "typein", "0")}");
            PrintElements(element.Elements("element"), indent + "  ");
        }
    }
}
```

### Helpers for components
- `TLfsUIShown` keeps what LFS shows on one connection. `Show(UI, UCID, Buttons)` sends only what changed: deleted buttons, changed ones, or only a text.
- `TLfsUI.OnPacket` gives every packet of its `Game`, behind what the buttons do with it; the game's own `OnPacket` comes before.
- `LfsExpandPlaceholders`, `LfsOwnerMethod`, `LfsFindValue`, `LfsAttr`, `LfsNewXMLDocument`, `LfsXMLBytes`, `LfsSaveXMLDocument`, `LfsFreeClickID`, `LfsFileTitle`, `LfsTempFolder` and `LfsProgramFile` are shared by the LfsUI units.

## 12. Designing layouts

Three palette components edit a `TLfsUIProject`: `TLfsUIDesigner`, `TLfsUIInspector` and `TLfsUITreeView`. Each links to it by `Project`, as data controls do to a dataset. They show the layout of its `Edited` screen, share its selection and follow every change, with no code on the form. With the project's `ReadOnly` they show and select, but change nothing; the program's own code still can.

```pascal
// Views over a project on a form (or set at design time)
LfsUIDesigner1.Project := LfsUIProject1;
LfsUIInspector1.Project := LfsUIProject1;
LfsUITreeView1.Project := LfsUIProject1;
LfsUIProjectRunner1.Runnable := LfsUIProject1;  // shows the screens in LFS while the runner is connected
LfsUIProject1.LoadFromFile('menu.lfsproj');
LfsUIProject1.Edited := LfsUIProject1.Screens.Find('Main');  // the views show its layout
LfsUIDesigner1.Tool := dtButton;  // the next drag adds a button
...
LfsUI1.SendUI(LfsUIDesigner1.Layout.ToXML, [], 0);
```

A view of your own descends from `TLfsUILayoutControl` (`LayoutChanged`, `SelectionChanged`), or holds a `TLfsUILayoutLink` whose `Source` is the project.

### The layout (`TLfsUILayout`)
It works without any view: for tools, tests, or a server that makes layouts.

- **Elements** (`TLfsUIElement`, a `TLfsButton`): `Kind` (panel, button, text), `Parent`, `Children`. ClickIDs are unique: `Add` and `Paste` take free ones.
- **Reserved**: the IDs of other layouts shown with this one. New elements leave them out, `SetID` refuses them, `Clashes` counts the elements that have one, `FreeClashes` gives them free ones as one change.
- **Changes** go between `BeginUpdate` and `EndUpdate`. The outermost `EndUpdate` records the undo step, tells the views, then calls `OnChange`.
- **Selection**: `Select`, `SelectList`, `Toggle`, `SelectAll`, `GetTopSelection`; `OnSelectionChange`.
- **Commands on it**, each an undo step: `DeleteSelection`, `BringSelectionToFront`, `SendSelectionToBack`, `AlignSelection(Horizontal, Vertical)`, `MoveElements`.
- **Anchors** (`akLeft`, `akTop`, `akRight`, `akBottom`) say what happens when the panel is resized: with both edges of an axis an element stretches, with neither it keeps its place in proportion. `Resize(R)` applies them inside; `SaveBounds` and `RestoreBounds` let a drag start afresh.
- **Clipboard and files**: `CopyToClipboard`, `CutToClipboard`, `PasteFromClipboard` (its own format, and as text), `LoadFromFile`, `SaveToFile`, `ToXML`, `Paste`, `ReadXML`, `WriteXML`, `Modified`.

### The design surface (`TLfsUIDesigner`)
It draws the layout as LFS does: the 200 x 200 units on a screen of `AspectRatio`, LFS's colours and text sizes, in LFS's own letters.

- **Tools** (`Tool`): `dtSelect`, `dtPanel`, `dtButton`, `dtText`, added by a drag or a click.
- **Mouse**: click, Shift+click and band selection; a drag moves, the handles resize; an element dropped in a panel becomes its child. A click on a group's element selects the group, a double click goes into it.
- **Keys**: arrows move by a unit, Shift+arrows resize.
- **Snapping**: to the grid (`SnapToGrid`, `GridSize`) and to other elements' edges, centres and text baselines (`SnapLines`, `SnapDistance`). Alt turns it off.
- **Zoom and pan**: Ctrl+wheel, Ctrl+Plus, Ctrl+Minus, Ctrl+0; `Zoom` (1 fits, up to 8). The middle button or Shift+drag pans; the cursor is `crSizeAll` meanwhile, and while Shift is held where a drag would pan.
- **Shown**: `ShowIDs`; clashing IDs in red; `SetBackgrounds(Layouts)` draws other layouts dimmed underneath; `Preview` shows it as LFS does, nothing edited.
- **Border**: the designer's and the inspector's is a panel's (`TLfsPanel`). The script editor's is always the line of one without `Ctl3D` (`LfsPaintFrame`).
- **A program's own theme**: with `LfsRowPainter` set the inspector's selected rows are painted by it (`LfsPaintSelection`). The views' frame is a panel's, so a theme for panels has theirs too. The studio sets it in a theme with `OwnControls` (`LfsUIStudio_frmDesigner`).
- **The screen itself** is `TLfsScreenControl`'s (`LfsUIDraw`), the base it shares with `TLfsScreenView`: `AspectRatio` (`arAuto`: the control's own shape, which it fills), `ScreenPadding` (pixels left free round it, 0), `Zoom`, panning, the scroll bars, the first three colours. A descendant draws what is on it (`DrawContent`) and over it (`PaintScene`), and tells which button pans (`PanButton`).
- **Its brush** has the colour at the control's edges, for a look that goes on with it inside a frame: `Color`, or `ScreenColor` while the screen covers all of the control (`UpdateGround`).
- **The units' ends**: a line at the left and at the right end of the 200 units, always but in a `Preview`: a screen wider than 16:9 has room beside them.
- **Colours**: `Color` (round the screen), `ScreenColor`, `ScreenBorderColor`, `GridColor`, `SelectionColor`, `GroupColor`, `GuideColor`.
- **Events**: `OnEdit` (a double click), `OnPointer` (the unit under the mouse).
- **Speed**: the scene is kept in a bitmap. `Invalidate` draws it again; hover, selection and bands only draw over a copy (`InvalidateOverlay`).

### The inspector (`TLfsUIInspector`)
- Properties in categories: Element, Position, Appearance, Behaviour, Events. With several elements a shared value is shown, `(mixed)` otherwise, and a value set goes to all, as one undo step.
- With no element selected it shows the screen's: Name, Kind, Command, Shown at start. Those are not undo steps; `OnScreenChange` tells them. A name or command another screen has is refused (`TLfsUIScreenItems.CheckSettings`).
- A row applies on Enter or when left; Esc takes the typing back. Long texts open in a dialog (Ctrl+Enter, `OnEditText`).
- `OnSuggest(Sender, Prop, Items)` fills the drop-downs of the handler rows (they scroll past eight). `Collapsed` are the categories folded.
- `OnHandler(Sender, Prop, Value)`: a double click on a handler row, or Ctrl+Enter; the `Value` it gives back is set. It comes by a posted message, after the click is done with.

### The tree (`TLfsUITreeView`)
- The project's screens, each with its elements under their panels. Selecting a node makes its screen the `Edited` one, then `OnScreenSelect`.
- `ScreenPopupMenu` and `ElementPopupMenu`; a right click selects the node first.
- Texts wider than the tree end with `...` and show whole in a tip. There is no horizontal scrolling.
- `Images` with an image index per kind; `OnScreenText` gives a screen's text; `UpdateItems` shows it all again.

### LFS's letters (`LfsLetters`)
The unit `LfsUILetters` links LFS's own letters into every program that uses the design surface (`LfsLetters.res`). LFS's developers allow it.

- They are known of codes 32 to 126. Any other (`ß`, Greek, Turkish) is drawn in a similar font, Bahnschrift or Arial, letter by letter (`HasLetter`).
- `Capture(UI)` takes them again from the LFS on this computer: it shows every character in a sheet of buttons for about a second and copies the window with and without them. What covers the sheet is missing, so capture in the car or spectating, not in a menu.
- `OnCaptured(Sender, Error, Accept)` tells the result; `Accept` false brings the old letters back.
- `SaveToFile` writes `LfsLetters.dat`, `SaveToResFile` `LfsLetters.res`. Programs built afterwards have them.
- `LfsTextAdvances` holds LFS's advance of each character. Without the letters the surface uses Bahnschrift or bold Arial.
- Each letter is resampled once per size it is drawn at, up to 64 sizes.

## 13. Project (TLfsUIProject)

`TLfsUIProject` is a project as its file has it: screens made of layouts (menus that lead to one another, and overlays such as a HUD), the values they begin with, the script that drives them and its test. It runs nothing: a `TLfsUIProjectRunner` does (section 14).

### Screens (`TLfsUIScreen`)
- `Kind`: `skMenu` (one at a time; another goes over it, and `Back` returns) or `skOverlay` (stays on with the menus).
- `Command` is the chat command that shows it. `AutoShow` shows it on connecting and to everyone who joins.
- `OverlayMove`, `0,8`, shows the overlays that far to the right and down, up to the screen's edges (`MoveOverlay`): for projects that run at once and have their HUDs at the same place. It is not saved.
- Its layout is the project's own, or a `.lfsui` file (`FileName`, `Reload`); `Source` gives it.
- `Screens.Find`, `FindCommand`, `AddNamed(Base)` (a free name), `AddLayoutFile(FileName)`.

### Actions
`onclick` and `ontype` hold actions separated by `;`, which `LfsUIActions` takes apart (`TLfsUIAction`):

| Action | Does |
|---|---|
| `goto:Name`, `back`, `close` | Shows a screen, goes back, closes the menus |
| `overlay:Name` | Switches an overlay |
| `set:name=value`, `set:name` | Sets a value, or the text typed |
| any other name | A function of the script |

### Checks
- `Check(Screen)` runs when a screen is shown: every action must name what there is, else `ELfsUIProject`. A function is looked for as it is called.

### The project file (`.lfsproj`)
- `<project>` with an `<about/>` when it says something of itself, a `<value name="" value=""/>` per value, a `<screen name="" kind="menu|overlay" command="" autoshow="1">` per screen holding its `<ui>` layout, a `<script>` and a `<test>` (CDATA), then `<debug>`.
- `About` has the attributes of `<about>` as name=value, whatever they are. `Allows` tells whether the script may give LFS commands or send packets, by `commands="true"` and `packets="true"` in it; a project without an `<about>` may do all. `TLfsUIProjectRun.HostCall` asks it for `sendCommand` and `sendPacket`.
- `<debug>` holds a `<script>` and a `<test>`, each with a `<breakpoint line="" enabled="0" condition=""/>` per breakpoint (`enabled` only when off, `condition` only when it has one) and a `<watch expression=""/>` per watch. None: no `<debug>`.
- A file is written by `LfsWriteFile` (`LfsTypes`): beside the old one first, then in its place, so it is whole at any moment. `SaveToFile` keeps the old one as its `Backup`, when that is given.
- `SaveCopy`, `LoadCopy`: a copy that leaves `FileName` and `Modified` alone, read again as the project of its file. `AsXML` is the file's text.
- `LoadFromFile`, `SaveToFile`, `LoadFromXML`, `Clear`; `FileName` is the file last loaded or saved. Set, on the form or in code, it is read at run time, and again each time the project begins to run (`ReadAtRun`); one loaded by `LoadFromFile` is run as it is.
- `ReadAbout` (a class method) gives the `About` of a file alone: under 1 ms instead of 15, as only the file's beginning is parsed.
- `ScriptMarks` and `TestMarks` (`TLfsUIDebugMarks`) are the breakpoints and watches of the two, for an editor.
- `Script` and `Test` are only kept here; `TLfsUIProjectRunner` runs the one, `TLfsUIProjectTester` the other.
- `GetPlaceholders(Names)` and `GetActionSuggestions(Typed, Items)` list what an editor offers; `ActionMethod(Actions)` is the function an element's actions call; `RenameReferences(Kind, Name, NewName, Count)` renames or counts what elements name, `GetReferences(Kind, Name)` lists it (`TLfsUIPlaces`); both go by `FollowReferences`.
- At design time a double click on the component opens its list of screens.

### Who is told of a change
`Follow` adds an `ILfsUIProjectsFollower`, such as a runner. It is told as the project comes, goes, gets another file, is switched, or takes another place, before and after it; and after a value or a layout was changed (`pcShown`, `Update`) or a screen deleted (`pcScreens`), so that what is shown follows.

## 14. Running projects (TLfsUIProjectRunner)

`TLfsUIProjectRunner` runs the projects of its `Runnable`, one or several, with their JavaScript scripts, over one `TLfsGame`. Its `Game` and `Race` are the program's, one each, which it shares with all of them. The JavaScript API is [LfsJsApi.md](LfsJsApi.md); this is how the runner gives it.

| Member | What it does |
|---|---|
| `Runnable` | What it runs: a `TLfsUIProjectGroup`, or a `TLfsUIProject` alone, which it takes as it is unless it has `ReadAtRun` |
| `Race` | Answers the scripts' race functions; without one they throw |
| `Connect`, `Disconnect`, `Connected` | The run. `Connect` reads the projects not read yet, and connects with none switched on too; it tells where to when that is not this computer's LFS, and what to look at when nothing answers. Before it the runner takes no part in what others do with the game |
| `Waiting`, `RetryInterval` | Connect was called and there is no LFS, or its connection was lost: it looks for one every so many ms (5000), until `Disconnect`. 0: it does not, as in LfsUI Studio |
| `ReadProjects`, `Reload`, `RunningCount` | Those not read yet read; all read again; how many run now |
| `TakeStandIn`, `DropStandIn` | Another game in the place of `Game` and of the race's for a while, with its settings: the LFS Emulator for a test |
| `Game.DataName` | The server whose data the projects have, also for `Settings` |
| `LogNames`, `Switches` | Each line of the log after its project's name; players switch projects and change their settings by `/i run`. Both on at first, off in LfsUI Studio and in a test |
| `LogMessages` | What LFS writes on its screen in the log, the chat too, each an `lkMessage`: `OnLog`'s text keeps its colour codes (`LfsLogRuns`, `LfsLogText`); without it only for 5 s after `TypeLine`. Off at first and in a test, on in both runners (*Log console*, `Console` of their `.ini`) |
| `Command(Text, UCID, By)` | What stands behind `/i run`: lists the projects, switches one, tells or changes a setting, or begins and ends the moving of the drawings |
| `ShowSettings(UCID, Run)` | The menu of the settings on a player's screen |
| `Racing`, `SettleSettings` | A race or a qualifying runs; projects with new settings loaded again, once none does |
| `OnLog(Sender, Text, Kind)` | Every event of the runs. `Kind` (`TLfsLogKind`): `lkPlain`, `lkError`, or `lkPassed`, the total of a test that passed |
| `OnScriptLog` | Only the scripts' own lines: their `log`, their loading, errors and pauses |
| `OnChange` | Other projects, the connection, a script loaded or not, paused or going on |
| `Runs[i]`, `RunCount`, `RunFor(Project)` | The run of each project (`TLfsUIProjectRun`), at the same place |

A run is there as long as its project is among the runner's, its `Debugger` too. While it is open it has a game (a plain `TLfsBaseGame`), a `TLfsUI` and a `TLfsDatabase` of its own (`FParts`), made anew each time.

| Member of a run | What it does |
|---|---|
| `IsOpen`, `Running`, `State`, `Line` | Read and running or waiting for LFS; its script runs; what it does now, alone and as a line of the list |
| `Reload`, `Restart` | The project read again from its file; the script loaded again after the project was changed, and the `AutoShow` screens shown again |
| `ScriptChanged` | The project's script is another than the one loaded; not before LFS answered the connection, when none is |
| `Settings`, `SettingCount`, `ChosenCount`, `SettingsText` | Its settings, read from its files; how many there are and were changed |
| `SettingText`, `ChangeSetting`, `NewSettings` | One as it is told in LFS; changed as typed there; its script does not have what was changed yet |
| `ButtonOf(ID)`, `LfsButtonOf(ClickID)` | A button's number in the project for the one in LFS, and back |
| `DataPath` | The folder of the script's data instead of the one named as `DataName` in `<project>.data`; `''`, the default, for that one. Images and layouts that one has not come from `<project>.data` (`GivenFolder`), with a `DataPath` from `GivenPath` |
| `CopyDataTo(Folder)` | The project runs on a copy of its data, its settings and what the players chose, made in `Folder`: `data.db` by SQLite (`VACUUM INTO`), so whole also while another program has it open. `''`: on its own data again |
| `AddFunctions(Engine)`, `HostCall` | The script's functions for another script than the project's (a test's) |

### Sessions (`LfsUISessions`)
`TLfsUISessions` is the base of a run: a `TLfsUISession` for each connection that sees the project's screens. `Session(UCID)` makes one, `Find(UCID)` looks for it, `Sessions[]` lists them.

- **Of a session**: `Show(Name)`, `Hide(Name)`, `Back`, `Close` (every menu), `Showing(Name)`, `Menu`, `UserName`, `PlayerName`, `Data`, `Tag`. `Show(UCID, Name)`, `Hide` and `CloseMenus` of the run take 255 for every session.
- **Values**: a `{name}` is looked up in the session's `Values`, then the project's, then `{user}` and `{player}`, then the script and `OnPlaceholder` are asked. One that nobody gives stays as written.
- `Dress` is called for each button just before it is shown: a descendant can change its style or what is typed into it.
- A changed value sends only the texts it changed. Between a session's `BeginUpdate` and `EndUpdate` changes go out once; what the actions of a click change too. `Update` sends what changed, `Refresh` everything.
- **Commands**: a chat line starting with the game's `Prefix`, or `/i` in LFS, then a screen's `Command`, shows it to the connection that typed it, unless the script or `OnCommand` handled it.
- A connection that leaves ends its session. SHIFT+B or SHIFT+I takes a session's buttons away, and nothing is sent to it until it asks for them.
- A disconnect ends every session, this computer's too, so a reconnect starts as the first time.
- With `AF_ISF_LOCAL` there is one session, 0: this computer's screen. Without it (`TLfsGame.Host`) every connection has one. The run asks for the server then (`TINY_ISM`): it logs whose host this LFS is, or an error when it is only a guest.
- On a server this computer is one connection among the others. Which one is learned from a `/i` command or a prefix line, which LFS gives only to programs of the computer they were typed on, or from a connection that is not remote: the host (0) counts only while there is no other. Until then ucid 0 has no names.
- `SessionUCID(UCID)` is the session of a connection as LFS numbers it: 0 for this computer's, -1 for one that cannot be reached.
- Screens shown together need ClickIDs of their own; showing one that clashes raises `ELfsUIProject` and changes nothing. Menus replace each other and may share theirs.
- An error while handling a packet goes to the application's handler, and the next packets are still handled.

### Screens without a script
A program can drive a project's screens itself, by the runner's events, which come behind the script's when there is one: `OnSessionStart`, `OnSessionEnd`, `OnShow`, `OnHide`, `OnClick`, `OnType`, `OnPlaceholder`, `OnCommand`. `Session.Project` tells the project.

Without a script a function in the actions is a published method of the project's owner, a `TLfsButtonClickEvent` or `TLfsButtonTypeEvent`.

### How a script is run
Three classes, each built on the one before: `TLfsUISessions` has the screens, `TLfsUIScriptRun` the script's engine, `TLfsUIProjectRun` the events and the project.

- **What a script can call** is in the tables `LfsUIFunctions` and `LfsUIEvents` (`LfsUIScript`), with every name, its parameters and its help. `HostCall` runs the functions by their number (`TLfsUIFunction`).
- **What the functions do** is in a part for each subject (`TLfsUIScriptPart`), with the state that belongs to it: cars, camera and lights; objects of the layout; files and database; sounds; the web. Those of a line or two are in `HostCall` itself.
- **An event** goes to the script by `Tell(seLap, [...])`, or `Ask` when its answer counts; most of them where its packet comes (`RacePacket`).
- `LoadScript` and `UnloadScript` are the engine's. `ScriptLoads`, `ScriptLoaded` and `ScriptGone` are where the run gets ready, begins, and gives LFS back what the script had of it.

### When the script runs
- It loads when the project connects and unloads after a disconnect ended the sessions, so `onSessionEnd` comes for each.
- Names in the actions call the script's functions. Events call their `on` functions, when the script has them.
- A call running longer than a second is stopped, as it runs on the main thread.
- An error in an `async` function, or a rejected promise nobody handles, is logged as that of the event it ran in: the call gives its result, and `FExec.Error` is set all the same.

### `setTimeout` and `setInterval`
- The functions stay in the script, by their number: `LfsUITimers.js` (`LfsUITimersCode`), JavaScript of the program's own as a resource, makes the four functions and `__timerDue`, which runs one.
- The runner keeps when each is due (`FTimers`, the next one first; at the same time as they were started) by `LfsClockTicks`, so a test's `fastClock` holds for them.
- `everyDay` is such a timer too: it looks at `Date` every minute at least, as Windows' time can be set, or stand still in sleep. Those of the same time wait for each other (`dues`), so that they run in the script's order. The words before a time are looked for among `KINDS`, days of the week, of the month and months; the next day all of them fit is searched one by one, 40 years at most.
- One `TLfsTimer` (`FDueTimer`) waits for the first of them. `TimersDue` runs all that are due, each a call of its own.
- During a call of the script, one paused in the debugger too, none runs: `AfterCalls` waits for them anew.
- An interval keeps its times. One it has missed is left out: the next is a whole one from now.
- `UnloadScript` forgets them all. In a test's own engine the functions are errors.

### Race events
| Event | From |
|---|---|
| `onPlayerJoin` | `IS_NPL`, not a join request. `inRace` when it answers the race's `TINY_NPL` at connect or that of `Reload`; the answers after a race start are told only for a car the script does not know. The same packet again while no race runs is not told: LFS sends the AI cars twice as single player opens |
| `onPlayerLeave`, `onLap`, `onSplit`, `onPenalty`, `onCarReset` | `IS_PLL`, `IS_LAP`, `IS_SPX`, `IS_PEN`, `IS_CRS`; `onPlayerLeave` for every car at `TINY_CLR` (`/clear`), for which LFS sends no `IS_PLL`. `moved` of `onCarReset`: some project moved the car less than `MovedTime` ago (`TLfsUIScriptCars.WasMoved`) |
| `onTrack` | `IS_STA`, when its track is another than the script was told, which forgets the places and the objects of the track before; as the script loads `TLfsRace.TrackNow`, `''` until LFS has told it in this connection |
| `onPlayerRename` | `IS_CPR` with another name than before (`TLfsUIProjectRun.Renamed`); LFS sends it for a number plate too |
| `onPitLane`, `onPit`, `onPitEnd` | `IS_PLA`, `IS_PIT`, `IS_PSF`. `repairs` are the bits of `Work` by `LfsUIRepairNames`, those of damage alone |
| `onGap`, `onBestLap`, `onBestSplit`, `onIdle`, `onSpin` | `TLfsUIRaceWatch`, given every packet after its own events; it works out only what the script has events for (`Wanted`). A driver's bests go by `BestsOf`, the car and `DriverKey`. LFS sends every car again at a race start: those known (`FHere`) are not begun anew |
| `onPlace`, `watchPlace`, `removePlace` | `TLfsUIRaceWatch` too: the places are kept there (`TWatchedPlace`), and looked at with each `IS_MCI` for the way since the update before. `OnAlong` gives the metres along the lap. A new track (`TellTrack`) and a new script take them away |
| `onPlayerKnown` | `IS_NCN` and `IS_CPR` (`TLfsUIProjectRun.Named`), and each session as the script loads (`TellKnown`): once for a key and player name (`FKnownTold`) |
| `driverKey`, `playerKey` | `LfsUIPlayerKey` of the user name, else of the player name |
| `speedText` | The player's units (`TLfsUIPlayers.Miles`), as the screens' `{units}` (`LfsUIUnitsPlaceholder`) |
| `setTexts`, `textFor`, `textIn` | JavaScript in the script's engine ([Texts](#texts-by-language)) |
| `onFinish`, `onResult`, `onRaceEnd` | `IS_FIN`, `IS_RES` (not an answer to a request), `TINY_REN` |
| `onPhysics` | OutSim with every block (`OSO_ALL`), in degrees and km/h (`LfsUIPhysics`), and the race's `ViewPLID`, as OutSim does not tell the car; a block LFS does not send is left out |
| `onAiInfo`, `aiControl` | `IS_AII`, asked for by `CS_REPEAT_AI_INFO`; `IS_AIC` with one input a call (`LfsUIAiControls`), or with those of an object; for the AI cars of `FCars` |
| `trackPath`, `trackPosition` | `TLfsRace.TrackPath`: its nodes, and `Locate` |
| `onJoinRequest` | `IS_NPL` with `NumP` 0. `Needs` has `needJoinRequests` (`AF_ISF_REQ_JOIN`) when the script's text names the event. `JoinRequested` answers every request, and lets in when no script says `false` |
| `viewCar`, `viewedCar` | `ViewCar` with a camera of `LfsUIViewNames`; the race's `ViewPLID` |
| `setCamera` | `FreeCamera`; `viewCar` and the end of the script send `CarCamera` after it (`TLfsUIShared.FreeCamera`) |
| `moveCar` | `MoveCar`, for a car the script knows (`TLfsUIScriptCars.Known`) |
| `setLights` | `SetLights` with the bulbs of `LfsUIBulbs`; a layout's for its three kinds of lights. `OCO_LIGHTS_RESET` when the script ends, which LFS takes with a known `Index` only |
| `placeObject`, `removeObject` | `PlaceObjects` (`IS_AXM`), those of one call of the script together (`TLfsUIScriptLayout.Send`), of a kind of `LfsUIObjectKinds`. LFS takes an object away for the bytes it was put with, which `FObjects` keeps; all go as the script unloads, and are forgotten at `TINY_AXC`. The game waits a moment before it disconnects, as LFS drops those it has not come to |
| `loadLayout`, `loadSetup`, `loadReplay`, `loadLap`, `loadTrackShape`, `loadCarInfo`, `lfsFiles` | `TLfsUIScriptFiles`: a file of `LfsUIFilePlaces` in the data folder, else in LFS's own (`FindLfsFolder`, asked once a run, as it takes some ms), but on the built-in circuit of a test. `LfsUIFiles` makes it JSON |
| ... a layout | `LfsUILayoutRead`. The kinds of a file before 0.8 (small revision under 9) are turned into those of today (`OldKinds`) |
| ... a setup | Its bytes are `IS_SET`'s but for the ratios: the seventh gear and the final drive come before the first six gears. Put in order, then `LfsUISetupJson` |
| ... a replay | Its first `LfsUIReplayBytes` alone, opened while LFS may be writing it. A length is in hundredths before LFS 0.8, in ms since |
| ... a lap, a track's shape | By the sizes and offsets in the RAF's head, which LFS may enlarge. LFS 0.8 writes a point each ms and tells 10 there: `LapInterval` goes by way and speed. A wheel is an `OutSimWheel` without its last two values. LFS publishes no description of SMX: it is read as other programs do |
| `dbQueryFile` | A `TLfsDatabase` in memory for the call, which attaches the file (`query_only`): not that of `dbQuery`, so the script's SQL still reaches no file |
| `draw`, `moveDrawing`, `removeDrawing` | `TLfsUIDrawings` ([below](#drawings-lfsuidrawingpas-lfsoverlaypas)) |
| `onSetup` | `IS_SET` (`AF_ISF_SET`), of a host's guests who have *SS* on, behind each `IS_NPL` and at a race start; its bytes in hexadecimal; `setupValues` is `LfsUISetupJson` |
| `onChat` | `IS_MSO` of a user (`MSO_USER`), its text by `LfsChatText`, unless it is a command (`TLfsUISessions.IsCommandLine`); the name from `ConnectionName`, as LFS numbers it. The runner has LFS send colours for the log; projects get the text without (`PlainMessage`), unless `Flags` has `AF_ISF_MSO_COLS` |
| `onProjectMessage`, `onShared` | `TLfsUIShared` (below) |
| `webRequest`, `onWebAnswer` | `TLfsWeb` ([below](#web-requests-lfsweb)); in a test `OnRequest` and `Answered` of the run's `Web`. `TLfsUIScriptWeb.FAnswers` keeps the last status by name: the same one again is not logged |
| `say`, `playSound` | `TLfsSounds` ([below](#sounds-lfssound)); in a test `OnSound` of the runner |
| `sendMessage`'s sound | `SND_x` by `LfsUIMessageSounds`, in the `IS_MTC` or `IS_MSL` |
| `onPacket` | Every packet but `UntoldPackets`, by `ISP_NAMES`, ahead of its event (`TellPacket`). Nothing is worked out for a script without it |
| `sendPacket` | `TLfsGame.Send`, after `LfsUIPacketToSend` looked at `TakenPackets`: what LFS takes, and in which size. `IS_ISI` and `TINY_CLOSE` are refused. `OnSent` gives a test what was sent; `LfsUIPacketBytes` reads the bytes or the fields, for a test's `packet` too |
| `packetFields` | `LfsUIPacketFieldsJson` ([Packets](#packets-lfsuipacketfields)) |
| `onGauges` | OutGauge, not InSim: asked for over InSim (`SMALL_SSG`) LFS would send the car positions over UDP too |
| `onContact` | `IS_CON` (`AF_ISF_CON`), with each car's approach speed (`LfsContactApproach`) |
| `onObjectHit`, `onHotlapViolation` | `IS_OBH` (`AF_ISF_OBH`), `IS_HLV` (`AF_ISF_HLV`); the hit object's number is the one of `FObjects` with its place and kind |
| `onRaceStart` | `IS_RST`, not an answer to a request; its length through `LfsRaceLength` |
| `carDetails`, `ai` | The last `IS_NPL` of the car (`FCars`); its `controls` by `LfsUIControlNames`, brought up to date by `IS_PFL` |
| `playerName`, `userName` | `IS_NCN`; a new player name `IS_CPR`, which the session and its buttons take at once (`TLfsUISessions.NewNames`), `TLfsRace` for the connection's own car, not its AI drivers (`TLfsDriver.AI`) |
| `isAdmin` | `IS_NCN`'s `Admin`. LFS sends no word of a change: once a script asks, `TINY_NCN` goes out every `AdminSeconds` |
| `playerLanguage` | `IS_NCI`, asked for as LFS tells that it hosts a server (`TINY_NCI`; an error on its screen else) and sent by LFS after each new `IS_NCN`; its number by `LfsLanguages` (`LfsGame`), kept with the names (`TLfsUISession.Language`) |
| `isHost` | `TLfsGame.Host`, and no `IS_ISM` that told of a guest (`TLfsUIServer`) |
| `onCarFlag` | The bits of `CompCar.Info` that changed (`LfsUICarFlags`), ahead of `onCarUpdate`; `lights` are `ShowLights` by `LfsUILightNames` |
| `onCarUpdate` | Each car of an `IS_MCI` (`AF_ISF_MCI`), its angles through `LfsHeadingDegrees`, and its `Node` |

- Car updates come at the game's `UpdateRate`, or as the script asks with `setCarUpdateInterval`. The runner sets it back when the script unloads.
- `Reload` tells the script of every session (`onSessionStart`), then asks for the players (`TINY_NPL`): it gets each car as at connect, and knows it (`TLfsUIScriptCars.Known`).
- The AI cars a script took from their drivers (`FTaken`) are let go when it unloads (`TLfsUIScriptCars.Unloaded`: `CS_STOP_CONTROL`, no more `IS_AII`). While the game disconnects LFS still takes that.
- Every ucid a script sees is a session's (`SessionUCID`): with `AF_ISF_LOCAL` this computer is 0, any other connection -1, which the functions ignore.
- `sendMessage` is `IS_MTC` in host mode while LFS hosts a server, else `IS_MSL`: LFS refuses `IS_MTC` in single player and from guests.

### Texts by language
- `LfsUITextsCode`, JavaScript of the program's own, keeps the script's table in its engine, as some texts are functions.
- A text given to `setValue`, `setGlobal` or `sendMessage` as `[name, given]` goes through the program as JSON between `LfsUITextStart` and `LfsUITextEnd`. `WithTexts` asks the script for it (`LfsUITextFunction`) as a button is worked out (`TLfsUIProjectRun.TextFor`) or a message sent, so a value follows the player's language.
- A message to 255 with such a text goes to each session alone.
- A screen's `{name}` without a value is asked for by `LfsUIScreenTextFunction`, ahead of `onPlaceholder`.
- `IS_NCI` that comes late has the session's buttons worked out again (`TLfsUISessions`).
- `TextProblems` serves a test's `textProblems()`.

### Players (`LfsUIPlayers`)
- `TLfsUIPlayers` is `players.ini` beside the program, a test's in its data folder: `user=` this computer's LFS user as LFS told it last, `units:bob=mph` for one who has speeds in miles. The projects of a run share one (`TLfsUIShared.FPlayers`).
- `TakeUser` learns the user while LFS is on this computer and online, not of a server's own connection. In single player it gives that name to session 0, so `userName(0)`, `{user}` and the keys have it.
- `LfsUIPlayerKey(User, Name)`: the user name in small letters, else `?` and the player name. The units of a player without a user name are kept until the program ends.
- The file is read again before each write, as two programs can share it.

### Data
- `saveData` and `loadData` keep texts in UTF-8 in `<name>.json` of that folder (`LfsFileText` also reads the LFS text of older files), written by `LfsWriteFile`, so a program that ends meanwhile keeps the last one.
- The database is `data.db` in the same folder, a `TLfsDatabase` each run makes for itself, opened when the script first uses it and closed as the script unloads, a transaction left open rolled back. Its SQL is restricted. `Data.Database` of the run gives it to the program.
- Texts reach the script in Unicode, with LFS's colour codes and escapes, and go back in LFS's code pages.

### Settings (`LfsUISettings.pas`)
- `TLfsUISettings` finds the constants a script marks (`// setting:`, or `// secret:` for a value the log does not show), each a `TLfsUISetting` with its `Title`, `Kind`, `Choices`, `Range` and `Own` value; what is written wrong is in `Problems`, with its line.
- `// web: discord.com` behind a constant that is `false` makes it a switch with a `Host`: the address that it allows. `true` in the project is a problem, but for a test's (`MayAllow`), which gives the constants its own values.
- `Load` and `Save` have the values chosen in `settings.ini` of the data folder (`LfsUISettingsFile`, `LfsUIDataFolder`), only those that are not the script's own.
- `Save` writes what was changed since `Load`; the rest is as the file has it by then, as the window and an admin in LFS can have the same settings open.
- `Typed` is what a player means (`off`, `default`, a choice in any case, a text in quotes), `Allowed` what a value can be, `Shown` a value as others may see it, `Guarded` one that is never told or changed in LFS.
- `Applied` is the script with them, line for line the same (`LfsUISetConstant`, which a test's `settings` uses too). The runner loads that (`ScriptAsSet`); `Project.Script` stays as it is.
- LfsUI Studio and LfsUI Runner have one dialog for them (`EditSettings` of `LfsUIStudio_Settings`): the studio for the script in its editor, the runner for `TLfsUIProjectRun.Settings`. The script is loaded again after it.
- The same dialog changes what a project says of itself (`EditAbout`): its rows are the settings in `LfsUIAboutFacts`.
- `TLfsUIProjectRun.SettingCount` and `ChosenCount` (those with another value than the script's) are kept, and counted again after its file was read again (`Reload`, `Connect`, another `FileName`). `Settings` reads the script from the project's file, once for each state of the file: a large project takes some 30 ms.
- **From inside LFS** (`/i run`, `TLfsUIProjectRunner.SettingCommand`) and from the menu one routine changes a setting, `ChangeSetting`: it tells the log who changed what, and sets `NewSettings` when the script would be another than the one loaded.
- **When the script is loaded again**: a command does it at once, unless `later` stands behind it. Else `SettleSettings` does, once no race runs (`IS_STA`, `TINY_REN`) and nobody has the project's page open; by a timer, as the page can be closed in a call of a script. A race started while one runs has no `TINY_REN`: `SettleAtStart` loads before the projects hear of it, but not behind a qualifying.
- **The menu** (`TLfsUISettingsMenu`) is a `TLfsUISessions` of the runner's own, made as somebody opens it, on a game of its own with IDs of the shared ones; LFS gets its buttons alone (`MenuSent`). The projects do not know of it but by `TLfsUIShared.OwnMenu`: a player has one menu open.
- Its screens are `LfsUISettingsMenu.lfsproj`, a project without a script that LfsUI Studio's designer opens; `LfsUISettingsMenu.rc` makes the resource of it: after a change run `Demos\LfsUIStudio\build.ps1`.
- Each click that changes something goes through `AskAdmin`, as a typed command does: LFS is asked for the connections, its answer (`AdminTold`) does it (`Allowed`), or closes the menu.

### Web requests (`LfsWeb`)
- `TLfsWeb.Send` makes a request over WinHTTP, loaded when first used. Each runs on a thread of its own, 4 at a time (`AtOnce`); the next ones wait, up to `LfsWebWaitingMax`.
- A thread only posts a message when it is done; `OnAnswer` comes on the main thread, in the window of `LfsNewWindow`.
- `AnswerBytes` is, in `OnAnswer`, the answer as it came: for a file whose hash is checked.
- `Forget` (the script unloads) lets go of what is on its way: its thread frees it when it is done, so nothing is waited for.
- `LfsWebHost` takes an address apart itself, and takes none with a name before an `@`, a `\`, a space or letters beyond ASCII: what looks like the host allowed is the host asked.
- No cookies, no Windows logon, redirects not followed (`OPTION_DISABLE_FEATURE`); a certificate that is not trusted ends the request.
- `TLfsUIScriptWeb.Request` compares the host with `FHosts`, the addresses of the settings. Its log and `TLfsUISettings.Chosen` tell the host of an address alone, as the rest can be a secret.

### Sounds (`LfsSound`)
- `TLfsSounds` has the sounds that play and the voice. The projects of a run share one (`TLfsUIShared.Sounds`), made when first used, so they speak one after the other.
- `ReadWave` makes 16 bit samples of a WAV file: PCM of 8 to 32 bits, floating point, `WAVE_FORMAT_EXTENSIBLE`; one or two channels. `PlayTone` works its samples out itself.
- Each sound (`TPlayedSound`) opens a wave device of its own, and Windows mixes them. `MM_WOM_DONE` comes to the window of `LfsNewWindow` when it has ended, and frees it. Opening takes some 10 ms, the first time 50 to 90.
- The volume is worked into the samples: `waveOutSetVolume` would change it for the whole program.
- The voice is SAPI's `SpVoice`, by late binding. Volume and speed are XML round each text, as a text waits while others are said with their own.
- `VoiceOf` finds a voice by the primary language of `LocaleNameToLCID`, and keeps the answer.
- Loading the speech takes 0.1 to 0.4 s: `Prepare` does it as a script loads whose text has `say(`.
- The functions give why nothing is heard, no exception. The runner logs each such text once for a script (`NotHeard`).
- Tried with Wine 10.0 and 11.23 without a sound device: tones and files give no error, speech is not implemented there.

### Drawings (`LfsUIDrawing.pas`, `LfsOverlay.pas`)
- `TLfsUIDrawings` holds a project's drawings (`TLfsUIProjectRun.Drawings`), read and checked as `draw` is called, and paints them on a `TLfsD2DCanvas` as large as LFS's picture. `Json` gives them to a test's `drawings`.
- A `TLfsUIShape` has its outline as a `TLfsPath` in the drawing's units; `Prepare` makes the geometry, the text's layout and the bounds once, at the first paint. The transform does the rest, so a drawing that moves is not read or built again.
- `moveDrawing` is `TLfsUIDrawings.Move`: each of a drawing's five values (`TLfsUIDrawingValue`) has a way of its own, from where it is now, by `LfsClockTicks`: a test's `fastClock` moves them too.
- A drawing of four shapes or more that was at the same place at the last paint becomes a bitmap (`FKept`), as long as all of them together are no larger than four screens. Eight dial faces under a needle that moves: 6 % of a core, 30 % without.
- While one is on its way (`TLfsOverlay.Moves`) a `TLfsFrameTimer` paints 60 times a second, until a second after the last move; else the timer of 15 ms does, only after a change.
- `LfsUIScreenPicture` makes a PNG of a screen, buttons (`LfsDrawButtons`) and drawings: for a test's `savePicture` (`LfsUITestPicture`: its file, in the folder for temporary files) and the studio's `show_screen`.
- An image's file is read as it is painted first (`Picture`), so a test needs none but for `savePicture`; `OnProblem` tells of one that cannot be, in a test without an error.
- `TLfsUIDrawingsOverlay` paints every project's drawings, and while `Moving` (`/i run move`, `TLfsUIShared.MoveCommand`) takes the mouse (`TakesMouse`) and draws a frame round each group: the names up to a dot.
- A group's `TLfsUIDrawingPlace` is what the user changed, `DX`, `DY` and `Size`, a line `dial=12.5,-3,1.25` in `drawings.ini` of the data folder. Not in `settings.ini`, which `TLfsUISettings.Save` writes whole.
- `TLfsOverlay` is one window for all projects of a `TLfsUIShared`, made at the first `draw` over an LFS on this computer. It is there until the last script that drew ends, and hidden (`Empty`) while there is nothing to draw: a script can take its drawings away and draw them anew each time. With the LFS Emulator, or LFS on another computer, there is none.
- Every 15 ms it takes the place and size of LFS's window (class `LFS`) and lies right above it, not topmost. Changes since the last time are drawn once.
- It is layered, transparent for the mouse and never active; Windows' frame is extended over all of it, so what Direct2D leaves out is see-through. One unit is a pixel (96 dpi) whatever Windows' scale is.
- `Allowed` follows `IS_STA` (in the game, 2D display and buttons shown), asked for when the window comes; `Hidden` Shift+B (`BFN_USER_CLEAR`; without buttons `BFN_REQUEST` each time). Every project gets both packets: the first one that drew passes them on (`TellsOverlay`).

### Other projects (`TLfsUIShared`)
- It keeps the values projects share and what they tell each other, as JSON (`TLfsJs.HostJson`): every project has an engine of its own.
- The others are told by a timer (`Deliver`), when the call that said it has ended. So no script runs inside another's, and two that answer each other for ever leave the program running.
- The camera and the start lights are given back to LFS by the script that had them last (`CameraBy`, `LightsBy` of `TLfsUIShared`).
- A value goes with the project that set it (`DropValues`), as its game disconnects; not as its script is loaded again.
- `OnTold` gives a test what its project tells; a test's own messages have no runner (`From` nil).

### Implementation
- `LfsUIScriptNames`, `LfsUIScriptSignatures` and `LfsUIScriptHelp` give those tables to an editor, `LfsUIScriptEvents` and `LfsUIEventCode` an event's code; `LfsUIScriptCheck(Source)` compiles a script and returns its error.
- `LfsUIProjectTemplate` is a new project's text: a demo menu, an About menu, a Hud overlay with a clock, `LfsUIScriptTemplate` (a script with every event) and a test of them.

### Packets (`LfsUIPacketFields`)
- `PacketFields` tells the fields of each packet by a text: `UCID:b Action:b -2` is two bytes with a name and two that say nothing. The unit's head has the letters. A new InSim version: change it with `InSim.pas`.
- `LfsMultiTest` compares the bytes the fields take with the size of each record of `InSim.pas`.
- `LfsUIPacketFieldsJson` gives the fields as JSON, `LfsUIPacketBytes` makes a packet from them. The number of a list's items (`*#`) is the packet's fourth byte.
- `LfsUISetupJson`: the 120 bytes of `IS_SET` are a setup file's without its head, but with the gears in another order.

### Groups of projects (`TLfsUIProjectGroup`)
Projects that belong together, in an order, as a `.lfsgroup` file keeps them. It runs nothing.

| Member | What it does |
|---|---|
| `Projects` | The projects as a collection, for the Object Inspector and the form file (a double click on the group opens it): each entry has `FileName`, `Enabled` and `OverlayMove`, or stands for a `TLfsUIProject` on the form (`Project`) |
| `Group[i]` (`Items`), `ProjectCount` | The same ones in code, each a `TLfsUIProject`. `Title`, `FullName` and `ListLine` tell of its file without reading it |
| `Add(FileName, OverlayMove)`, `AddLine(Line, Folder)` | A project more; its file is read as it begins to run. Freed, it is out of the group |
| `AddList(FileName)`, `SaveList(FileName)` | The projects of a list added; the list written. What is wrong with one comes by `OnLog` |
| `ListText`, `IsList(FileName)` | The list as `SaveList` writes it, to compare with the one before; whether a file is a list, by its name |
| `Find(FileName)`, `Clear` | The project of a file, `nil` for none; the group empty |

- **A project on a form** comes in by its `Group`, or by the `Project` of an entry, which is what the form file has. The group frees only those it made itself.
- **An entry and its project go together**: one freed takes the other out, but for a project on a form, which stays.
- **In a project**: `Enabled` (off it stays and does not run), `OverlayMove`, `Index` (its place), `FileName` (another file).
- **To be run** it has `ILfsUIRunnable`: `ProjectCount`, `ProjectAt`, `Follow`. A `TLfsUIProject` has it too, as a list of one, so a runner takes either.
- **To be tested** both have `ILfsUITestable`: `TestCount`, `TestAt`.
- **Who runs them** (`ILfsUIProjectsFollower`) is told of each change twice, before and after it.

### Several projects on one connection
Every project has a game of its own (a plain `TLfsBaseGame`), and the runner stands between these and its `Game`, for one project as for several: what a script sends comes by `OnSent` to `Received`, and `Pass` gives each project what it is to have.

- **With `WatchOnly`** of the `Game` a project's packet that is held back is a line of its script's, *Not sent: ...* (`PacketNotSent`), so a recording has it. Those sent again and again are told once a run (`Once` of `NotSentKinds`).
- LFS asks another program then who may join: the runner makes a request of each car that comes, and a *no* is only told. `TypeLine` refuses what is no command of the projects, as it does with `ProjectsOnly`.
- What a script does has no effect then, and it can do it again every second: a line that comes again within 30 s is left out (`ScriptLine`, `TLfsRepeats`).
- `TypeLine` takes a line typed at the program, the console's: a command goes to `GamePacket` as the `IS_III` LFS would send (`LfsInSimCommand`), any other line to LFS as `IS_MST`. For `AnswerTime` after it (`TLfsUIShared.Typed`) messages to this computer's player and LFS's own lines are logged too, but not the message LFS sends back (`Tells`, `WasTold`).
- **Buttons**: the projects' games share one `TLfsButtonIDs`. `IS_BTC` and `IS_BTT` go to the project whose button it is.
- **Car updates**: `SMALL_NLI` is kept for each project. LFS is asked for the shortest interval, never a longer one than the game's `UpdateRate`, which the race map and a recording go by (in a test the project's alone counts). An `IS_MCI` goes to a project when its own interval has passed.
- **Join requests** go to the projects that asked for them. LFS is answered when one says no, or when all said yes (`JoinAnswered`).
- **`contactLink`**: while a script on the connection names it, `TLfsUIIncidentWatch` (`LfsUIIncident`) is given the car updates and contacts and keeps the last seconds of every car (`Take`); `Link` makes the address, of the first of several contacts within 3 s (`Again`).
- **Requests** get a `ReqI` of its own (`FRequests`), so that an answer goes only to the project that asked. Answers to others, such as `Race`, go to all.
- **Everything else** goes to all, one packet at a time, after `Race` had it.
- A project added or switched on while connected, or given another file, runs at once (`IS_VER` is kept for it, `ProjectChange`); while it waits for LFS it is read, and runs with the others. One that is freed or leaves the group ends, and its buttons are deleted (`Closed`). Named twice, a project runs once.
- When `Game` is freed the run ends, and no longer waits for LFS.
- **Working together**: the runs have one `TLfsUIShared`, a part of the runner.
- One of a kind in LFS (the camera, the start lights) follows the project that set it last; an AI car stays with the first one that drives it (`TLfsUIShared.AiDrivers`). A player has one menu open (`TLfsUIShared.MenuShown`).
- **`/i run move`** is `TLfsUIShared.MoveCommand`, its answers too. Without `Switches` a project's run takes it itself, before the script, also while that is paused; any other `/i run` is the script's then.
- **`/i run units`** is `TLfsUIShared.UnitsCommand`, in the same way, but for every player of a server: no admin is asked for.
- **`/i run`** (`CommandTyped`) does not reach the projects. Without host mode the one who typed it is 0, also as a guest of a server. On a server LFS is asked for the connections first (`AdminRequest`): it sends no word when one becomes an admin. What waits for the answer is a `TAdminAsk`: a command, or a click in the menu of the [settings](#settings-lfsuisettingspas).
- **HUDs over each other** (`TellOverlaps`) are found from the overlays shown at start (`TLfsUIProject.StartOverlays`), once a run and as one is switched on.
- **Trying again** (`Lost`, `Retry`): `TLfsBaseGame.LookForLfs` tells whether there is an LFS, without an error. A connection that LFS ended before its `IS_VER` is tried again after a minute.

### Recordings
A program links these components in the Object Inspector:

| Component | What it does | Linked by |
|---|---|---|
| `TLfsGameRecorder` | Records what LFS sends into the file of the day, from `Start` to `Stop`, at any time: `Recording`, `Finish`, `Folder`, `FlushMinutes`, `KeepDays`, `Made`; with `AutoRecord` each connection, by itself | `Runner`, a `TLfsUIProjectRunner`, or `Game` alone |
| `TLfsGamePlayer` | Shows any moment of a recording: `Open`, `MoveTo`, `Playing`, `Speed`, `GoNext`, `GoPrevious`, `ShowMoment`, `Contact` with `Paths` and `ContactLink`, `ShowRace`, `GoNextRace`, `GoPreviousRace`, `Find`, `Kinds`, and the driver looked at (`Watched`) with the buttons on their screen (`Screen`) | Nothing: it is the `Game` of a `TLfsRace` |
| `TLfsTimeline` | A ruler with the time of day and the races, under it a row of marks for each kind in `Rows` (all at first), which share its height; goes where it is clicked. A click on a name switches `Kinds`. `Zoom`, `ZoomIn`, `ZoomOut`, `ZoomToFit`: a part of the time in view, by a bar under the rows. Empty hours are a narrow break. The rows are dark on a dark `Color` | `Player` |
| `TLfsMomentList` | The moments of `Kinds`, one below the other; the last one up to the time shown is selected. A virtual list box that draws its rows (`DrawItem`): what Windows scrolls or draws by itself is held back (`Hold`, `Release`) and painted in one go | `Player` |
| `TLfsScreenView` | The buttons the player `Watched` had on the screen: fitted, zoomed and panned as in the designer (`TLfsScreenControl`); `ZoomToButtons`, which a double click does | `Player` |

`TLfsGamePlayer` is a game ([section 3](#games-and-followers-tlfsbasegame-ilfsgamefollower)), active while a recording is open: a `TLfsRace` whose `Game` it is, and a race map on that, show the recording as they show LFS. So do several races. One linked meanwhile has its cars from the next jump on.

**The recording** (`LfsUIRecording`)
- `TLfsGameRecorder` follows its `Runner`, or its `Game` alone, from when it is linked. `Start` can come at any time; `Stop` or the end of the connection (`OnEnds` of the writer) ends the recording. With `AutoRecord` it begins with the first packet of each connection, or at once when it is set in one; taken back it ends. Linked to one that is connected already it asks LFS who is there.
- **What is there** (`TLfsUIRecordingState`) is kept up all the time: the connection, the last `IS_STA`, the players, the cars, the buttons on the screens (`TLfsShownButtons`), the projects' names. A recording begins with it (`rkState`), as answers to requests, so that nobody seems to come then.
- `KeepDays` is seen to at each `Start` (`DropOld`), not only as a day's file begins.
- The recordings of every program go into the folder `.recordings` beside it (`LfsUIRecordingsFolder`), unless `Folder` names another; `LfsUIRecordingsIn(Folder)` makes either whole. There is a file for each day in a folder of the server, `2026-12-28.lfsrec`: all recordings of the day go into it, one behind the other. A program that finds it written by another one takes `2026-12-28 (2)`.
- **What is in it**, each with its moment (`LfsClockMoment`): packets of InSim, OutGauge and OutSim, lines typed at the program, projects that come, are switched or read again; what the projects do: the packets sent, the scripts' lines and errors.
- **At the real connection**, not at each project's. So a recording is of all the projects of the run.
- **How often**: cars (all packets of an update or none), OutGauge and OutSim ten times a second at most (`IsDue`), however often LFS sends them.
- `TLfsUIRecordingWriter` writes it: a `TLfsTap` of the runner's `Game`, also as that is another or gone meanwhile (`FollowGame`), which the runner tells the rest (`TLfsUIShared.Note`).
- **A project's number** (`TLfsUIProjectRun.Number`) is its own while it is in the list, wherever it stands: a recording names it so.
- **It can come from anybody**: numbers that cannot be are refused (`LfsUIRecordingDamaged`). A folder of LFS on another computer is left out (`LfsUIReadConnection`): only to look there would log in to it.
- **Not in it**: the admin password and IP addresses (`IS_NCI`).
- `LfsUIRecordingFormat` is another one when the file is written otherwise: an older recording is refused then.
- **The cars** of `IS_MCI` are nearly all of a recording. `TLfsUICarColumns` writes what each does otherwise than foretold from its last two updates, a column for each byte of a car, which zlib packs to some 40 % of the packets as they are.
- **The time** of a recording is the time of day (UTC) as it began, and goes on by the ticks: Windows' time set meanwhile does not turn it back. With the first record of another day the next file begins.
- **`OnNeedFile`** of the writer asks for a file: at the connection, on another day, and again every `FlushMinutes` while none could be made. The log tells that once.
- **`KeepDays`** has the oldest files deleted as a day's begins (`DropOld`): by the days there are, not by the calendar, and only files with a name the recorder gives (`DayOf`). 0, the component's own value, keeps all.
- **Added to a file** (`StartFile`) it begins with a head and what is there. A last block that a program could not write to its end is cut off before (`WholeSize`).
- **Each block stands alone**, so a jump reads from any of them. `TLfsUIRecording.Next` gives the packets that were taken as LFS sent them, byte for byte.
- **Blocks** packed with zlib, of four seconds or 256 KB, collect in memory (`FPending`). Every `FlushMinutes` (1) and at the end a thread of its own (`TFlush`) writes them, so that a slow disk holds nothing up; it tells a window as it is done. A program ended from outside loses what was not written yet.
- The file is made, with its head and what is there, by `Start` itself: an exception when it cannot. What cannot be written later is told once (`OnLog`), stays in memory and goes with the next flush; the file is put back to where it was before. `Finish` waits for the thread.

**The player** (`LfsGamePlayer`)
- No script runs: the recording has all that LFS sent and all that the projects did.
- `Open` reads the file once and makes `Moments` (of the kinds `TLfsMomentKind`, `LfsMomentNames`), `Races` and `Gaps`. The names of drivers and buttons are followed meanwhile.
- **A file still written** is read on every two seconds (`LookForMore`) by a reader of its own that stays at the end (`FReader`). The views are told (`pcGrown`) and stay where they are.
- **A gap** (`FindGaps`) is five minutes or more without a car on the track and without a moment. `Playing` goes over it; the timeline squeezes it (`Squeeze`): its places are At's without what the gaps lose (`PlaceOf`, `AtOf`).
- **A contact** (`ShowMoment`) is looked at from 5 s before to 3 s after it (`LfsContactBefore`, `LfsContactAfter`) at half the speed. `Paths` has where its cars were, read for it alone (`ReadPaths`).
- **When a contact was**: LFS tells of it some half a second later. All goes by `ContactAt`, when the car that drove farther was at the place LFS gives for it (`LfsContactTime`): one that stands is there all the time.
- **A contact as an address** (`ContactLink`, `LfsUIIncidentLink` of `LfsUIIncident`): what happened, the ways, heights and headings of its cars ten times a second, what the drivers did as they touched, where on the lap it was (metres, sector) and the road beside them, packed behind the `#`. The format is told at the top of that unit; the page at `LfsIncidentPage` reads it, so a change goes into both, with another `IncidentFormat`.
- A car's way in it ends where the car was away or put somewhere else (`MostApart`, `MostMoved`). The road comes from the track's path (`TLfsTrackPath`), without that of a bridge over it; an open track has none.
- **Around a contact** `GoNext` goes from the contact, not from the time shown. Any time beyond, or playing on from its end, leaves it, with the speed there was, and stands still if it did. The views are told once the new time is there (`DropContact`).
- **A race** is shown from a second after its start (`ShowRace`): LFS takes the cars away with the start and tells of those on the grid then.
- **A step on** gives the followers the packets between, as one batch. **A jump** goes to the last block of the file three seconds before (`TLfsUIRecording.Mark`, `ReturnTo`), gives the packets that stay in force (`FStanding`: connections, players since the last race start, the last track) and those from there on.
- Before a jump, and where a connection of the recording begins or ends, `StartAnew` has whatever follows the player forget who was there.
- A race start itself is not given again at a jump: the race would tell its views of no car, and a map forget its zoom. The last blocks stay unpacked (`TLfsUIRecording`).
- **Many moments** (`LfsManyMoments`): cars beside the road and resets (`mkOffTrack`: `IS_HLV`, `IS_CRS`), what the scripts wrote to the log (`mkScript`) and LFS on its own console (`mkLfs`, `MSO_SYSTEM`). `Kinds` leaves them out at first. They end no gap.
- **Who passes whom** (`mkPass`, `TLfsPlaceWatch`) is told by no packet: it comes from the places in `IS_MCI`, in a race alone (`IsRace`). Two cars that change places are a pass once that has held for a second (`PassHolds`), told at the time it began, so it goes in before moments that came meanwhile (`Add`).
- A car that is seen first, leaves, goes to the garage or has finished (`IS_FIN`) passes nobody. The first 3 s of a race are left out (`PlacesFrom`): LFS puts the cars on the grid then.
- **The same again** within 3 s, a flag, a violation, a contact of the same cars, is no moment (`IsAgain`, by `TLfsRepeats`).
- **The driver looked at** (`Watched`) has the car in view, by the connection or, an AI driver, by the car (`WatchedIn`). `Find` chooses one whose name has the text.
- `Find` and `Kinds` choose `ShownMoments`. The car in view: the followers get the last `IS_STA` again with that car in it (`ViewFound`). A view is an `ILfsPlayerView`, told of each change.
- **The screen of a player** (`Watched`, by the name; `Screen`): `Open` keeps every packet about buttons in one block of memory (`FButtonLog`), one that takes them away where a connection comes, goes or clears them. `ShowScreen` goes on in it, or from its beginning after a step back or for another player, and takes those of the one connection.
- **On a guest's computer** connection 0 is the host elsewhere, but buttons for 0 are on the guest's own screen: it is the connection LFS calls not remote (`FindGuest`, `AtScreen`).
- **Who was there**: a `TLfsPlayerStay` for each time somebody was on the server (`FStays`) or a car on the track (`FCars`), with every name they had. So one who took another name is found under both.
- `TLfsShownButtons` (`LfsUI`) knows which buttons are on whose screen by a program's packets, for the player and the LFS Emulator. `LfsDrawButtons` draws them.
- 20 minutes with 40 cars open in 0.2 s; the slowest of 41 jumps took 3 ms.
- **A drag in the timeline** goes by the screen's refreshes (`TLfsFrameTimer`, `DragOn`), not by the mouse's moves, and paints all that follows the time (`LfsPaintWindows`): Windows paints only when no message waits.
- **The timeline's view** (`FFrom`, `FLong`, set by `SetView` alone) follows the time shown: a page further while it plays, to the middle after a jump, along the edge in a drag (`Follow`). `LfsZoomStep` and `LfsZoomKey` (`LfsTypes`) are `TLfsScreenControl`'s too.
- Give a race that follows it the `UpdateInterval` 0: a step is one batch of packets.
- **Tracks** are read from the `LfsFolder` of the player, else from the one the recording names when this computer has it, else as for a `TLfsGame`.

### A log shown (`TLfsLogView`)
A `TListBox` for what the `OnLog` events of the components tell (`TLfsLogEvent`): `Add(Text, Kind)`. It is linked to nothing. LfsUI Runner's log, LfsUI Studio's messages and the log of the demo Dashboard are one each.

| Member | What it does |
|---|---|
| `Add(Line, Kind, Tag)` | A line at the end; `Tag` is a number of the program's |
| `Kinds`, `LineTags`, `Texts` | Of a line: its kind, its tag, its text without colour codes (`Items` has them) |
| `CopyLine` | The selected line, as in `Texts`, on the clipboard |
| `Colored` | On at first. An error red, a passed test's total green, LFS's messages (`lkMessage`) in LFS's colours; off: all in the `Font`'s colour |
| `MaxLines` | Past so many lines (5000 at first) the oldest tenth goes, all at once; 0: no limit |

- `Color` and `Font` are at first a dark ground and Consolas in light grey. The colours of the kinds and LFS's own are others on a light ground (`LfsIsDark`), so that each can be read on both. A `Font`'s colour that cannot be read on the ground gives way to one that can (`PlainColors`): with another `Color` the `Font` needs no change.
- LFS sends the colours of its messages only when asked: a project runner asks by itself, a program that logs `TLfsGame.OnConsole` sets `AF_ISF_MSO_COLS` in `Flags` and adds `LfsFromText(Text)` as `lkMessage`.
- It follows its end while some of its last line is in view (`FEndTop`: also when it was only made lower). A right click selects the line under the mouse, none below the last, before `PopupMenu` opens.
- It is always owner-drawn, its rows as high as the font (`FitRows`). It fills a row with the brush it is given, so a program's theme can draw the ground itself ([the themes](#the-themes-themeui)).

### Debugging
- `Debugger` is the script's [`TLfsJsDebugger`](#the-debugger-tlfsjsdebugger-lfsjsdebuggerpas), not `Enabled` at first. Its pauses go to the log.
- Events that come during a pause, and `setTimeout`'s functions, wait and run in order afterwards; `onTimer` ticks, `onGauges`, `onPhysics` and `onPacket` are dropped; `onPlaceholder` and `onCommand`, whose answer is wanted at once, are not called.
- `Reload` and the end of the run, asked for while paused, stop the script first.

## 15. JavaScript scripts (LfsJs)

Scripts run in [quickjs-ng](https://github.com/quickjs-ng/quickjs) (ES2023) through `LfsJs.dll`. They have no files and no network: quickjs-ng's libc module is not built in.

### `TLfsJs` (`LfsJs.pas`)
- `Run`, `Compile`, `Has`, `Call(Name, Args, Value)`, `AddFunction(Name, Id, ArgCount)` with `OnHost`; `Error` after a false result, as `message (line N)`; after a true one too when a promise was rejected and nothing handles it.
- The DLL is loaded when the first engine is made, so the package works in the IDE without it.
- Values are Variants: Null, Boolean, Integer or Double, string. An array or a plain object comes as its JSON text, and `LfsJsJson(Utf8)` gives the script a value from JSON (`LfsJsQuoted`, `LfsJsQuotedList` write texts as JSON).
- Strings are LFS text, decoded for the script and encoded back. In LFS text `^S` and the like switch the code page, so a text that is not for LFS goes exactly in UTF-16: to a script as a `WideString`, from it as `HostText` (an argument) or `CallText` (a result).
- The source, names and messages are in the process code page.
- Floating point exceptions are masked while a script runs (Delphi 7 unmasks them) and set back during `OnHost`. An exception in `OnHost` becomes an error in the script; none goes through the DLL.
- `Run(Source, HostCode)`: `HostCode` is JavaScript of the program's own, given to the script. The debugger goes past it, and an error in it has the line of the script that called it.
- `Load(Source, What)` runs code of the program's own, with an exception when it cannot.
- `Load(Source, What)` and `Invoke(Name, Args, What)` are `Run` and `Call` for the program's own JavaScript: an exception that names `What` when it fails.
- `RunFile(Source, FileName)` runs a file's code so. An error in one of its functions names the file too: `message (kit.js line 42) (line 3)`, the last line the script's.
- `UseClock(Seed)` gives the script the time of `LfsClock` where that is not Windows' own (`LfsClockOwn`), and a `Math.random()` that begins from the time and `Seed`: the same numbers at the same time.
- Debugging: `StartDebugging`, `SetBreakpoints`, `OnPause`, and while paused `FrameCount`, `FrameName`, `FrameLine`, `GetVariables`, `GetGlobals`, `Evaluate`, `GetMembers`. A call while paused fails.

### The debugger (`TLfsJsDebugger`, `LfsJsDebugger.pas`)
What a program with windows debugs a script with. It keeps its settings while the engines (`Engine`) come and go. The runner has one for the project's script, `TLfsUIProjectTester` one for the test.

- `Enabled` runs the script under the debugger. `SetBreakpoints(Lines, Conditions)`, `PauseOnErrors`, `RequestPause`.
- A pause calls `OnPause(Sender, Reason, Line, Text)`; `Paused` tells of it; `Engine` gives the call stack, variables and evaluations.
- `Resume(Command)`: `jcContinue`, `jcStepInto`, `jcStepOver`, `jcStepOut`, `jcStop`.
- A condition is evaluated in the frame stopped in. Not true, the script goes on without a log line; failing, it stops with the error.
- A pause holds the main thread in a nested message loop, so the program stays usable.

### The shim (`External\Js\LfsJs.c`)
QuickJS passes its values by value and keeps much of its API inline in its header, which Delphi 7 cannot call. The shim has a cdecl API with UTF-8 text.

| Functions | Do |
|---|---|
| `ljs_create`, `ljs_destroy` | An engine, with a memory limit and a time limit per call |
| `ljs_run`, `ljs_run_file`, `ljs_has`, `ljs_call`, `ljs_error` | Run code (the script's or the host's own) or only compile it, call a function |
| `ljs_add_function` | A global function that calls the host's one callback |
| `ljs_debug_...` | The debugger |

- The time limit stops an endless loop. It does not count host functions and pauses.
- Promise jobs run before a run or a call returns to the host. The first promise rejected by then without a handler gives `ljs_error`, though the call returns 1 (`ljs_take_rejection`); not one of an expression the debugger evaluates.
- Values are `LfsCValue` (`External\LfsCInterop.h`), shared with the database DLL.

### The debugger's patch
quickjs-ng has no debugger API. `External\Js\build.ps1` applies `External\Js\quickjs-debug.patch` to a copy of the sources in `%TEMP%\lfs-quickjs`; `External\Js\quickjs` stays as released.

- The patch adds a hook called before each instruction, at `debugger;` and where an exception is thrown.
- A function called while a debugger is attached goes by a second table of instructions, which calls the hook; without a debugger nothing is asked before an instruction. A function already running as one is attached is not stopped in.
- The shim finds the line by the bytecode's line table and pauses at a breakpoint, `debugger;`, the end of a step, an error or on request.
- It gives every statement, and each name of a `const`, `let` or `var` list, a line of its own in that table; quickjs-ng has one only for what can fail (calls, reads).
- A `for of` or `for in` loop takes its next value at the line of the `for`, so its body is not stopped in before the variable is set.
- A function's head, where it makes its variables and inner functions, stops only for a breakpoint on that line: a step into it goes on to its first statement.
- Stop throws an error no `catch` of the script takes. Pause on errors stops at errors the script catches too.
- Values are shown as short text, cut at 300 bytes; `ljs_debug_members` lists names without that limit.

### The engine's speed
Every event's object, and every object a script gives a function, passes as JSON, so JSON counts most. `External\Js\quickjs-speed.patch` is applied after the debugger's patch; what a script sees is the same.

- **JSON read**: a number of up to 18 digits without an exponent is made directly, a whole one as an integer (quickjs-ng: `strtod`, always a float). Objects and arrays get their values without the checks `Object.defineProperty` needs.
- **JSON written**: names, texts and numbers go straight into the result. No strings for an indent nobody asked for, no array of the objects around.
- **Numbers as text**: up to 6 decimals and 15 digits directly, others by quickjs-ng's `js_dtoa`.
- **Variables**: quickjs-ng asks at every access to a `let` or `const` whether it is set yet, and has its short and joined instructions for `var` only. `remove_loc_checks` follows every way through a function as it is compiled and drops the question where all of them have set the variable.
- **Decimals**: `+=`, `%` and the comparisons calculate them at once, as whole numbers. In Win32 a value is put together and taken apart in SSE2 registers: through memory the processor waits each time.
- **`Math`**: a function of one or two numbers (`sqrt`, `floor`, `sin`, `atan2`) is called without a frame when it gets numbers.
- **Sorting**: merges (`js_merge_slots`), which needs fewer comparisons than quicksort and few in a list nearly in order; a comparison that answers true or false sorts right too. A function that is no more than `a - b` or `a.name - b.name` (or turned round) is not called: `js_array_sort_by_key` sorts by the numbers, unless a debugger is attached.
- **Training**: `build.ps1` compiles the DLL twice (`Train` of `Build-MinGWDll`). The first has counters and runs `train.js` in `LfsJsTrain.c`; gcc compiles the second by what was counted. Work a script does often and `train.js` does not is worth adding to it.
- The Win32 build calculates with SSE2, so a script's results are those of Win64. The x87 rounded some in their last digit differently.

### Formatting (`LfsJsFormat`)
`LfsFormatJs(Source, Options, Formatted, Error)` formats JavaScript with Prettier itself, linked in as a resource and run in an engine of its own.

- `TLfsJsFormatOptions` are Prettier's options by their names; `LfsJsFormatDefaults` are its defaults. Line ends are kept.
- The first format loads Prettier (about 0.4 s); a 1000 line script then takes about 0.6 s.
- It is a unit of its own so that LfsUI Runner, which never formats, does not carry its 630 KB.
- `External\Js\prettier.ps1` makes `LfsJsFormat.res` from Prettier as released, in `External\Js\prettier_src.7z`. With `-Version` it makes that archive from npm first.

### LFSLapper taken over (`LfsUILapper`)
`LfsUIReadLapper(Folder, Servers)` reads the servers of an LFSLapper, `LfsUIImportLapper` writes one into `ConfigFile` and the data folders of `admin` and `laptimes`.

- What stands for what is `lapperServers` in `LfsUILapper.js`, there only (`RULES`), a resource as the static checks are. It has a small reader of LFSLapper's language: comments, includes, events and subs with the commands they give LFS.
- Files are read as LFSLapper does: an `include` stands for the text of its file, inside an event too (`lapperSource`).
- A rule names the settings and the events it goes by. It counts only when its event gives LFS a command that does something (`lapperCommands`, `hardest`).
- What is only known as LFSLapper runs, a setting inside an `IF` or a command put together from variables, makes nothing of its rule (`applyRule`). It is told, as is each file that is not LFSLapper's own (`SHIPPED`) and each event with a command no rule looks at (`LOOKED`).
- A rule decides on the settings of its `sets`. One it does not make is `null`, the project's own value again, so that taking a server over anew follows what was removed there.
- The JavaScript reads files by a function of the unit's (`lapperFile`) and writes nothing. Each value goes through `TLfsUISetting.Value`: one the project does not take is a problem that is told.
- A server is known again by its address and port (`LfsUILapperName`). The file is written by a `TLfsGame` of the import's own: the program's stays on its server until `TdmMain.ChooseServer`.

### Static checks (`LfsUILint`)
`LfsUILintProject(Source, Findings)` checks a project's text without running it, for *Check* of LfsUI Studio and `check=1` of LfsUI Runner Console. [AGENTS.md](../Demos/LfsUIStudio/AGENTS.md#static-checks) lists what it looks at.

- The checks are `lintProject` in `LfsUILint.js`, there only. `LfsUILint.rc` makes the resource `LfsUILint.res` of it, linked by the unit; an engine of its own runs it, made at the first check.
- After a change to `LfsUILint.js` run `Demos\LfsUIStudio\build.ps1`: it compiles the resource first. The `.res` is in git.
- What a project can say of itself is there too (`ABOUT`), written as a script's settings, with the groups and licences to choose from. The checks go by it, the studio's dialog is made of it (`LfsUIAboutFacts`), and the hub's own tool reads it.
- It gets the names of a script's events from the runner (`LfsUIScriptEvents`), so a new event needs nothing here.
- A `TLfsUIFinding` has the line in the file, and the place to go to: a line of the script or the test, or a screen and its element.
- A check of one project costs 15 to 60 ms.

### Calling DLLs (`LfsCInterop`)
What `LfsJs` and `LfsSqlite` share: `LfsDllBind` loads a DLL beside the program and binds its functions by name, `LfsMaskFloats` handles the floating point setting, and `TLfsCValue` with `LfsToCValue` and `LfsFromCValue` the values.

## 16. Script editor (TLfsUIScriptEdit)

A JavaScript editor on Scintilla, from `LfsScriptEdit.dll`. Without the DLL, and at design time, it is an empty box (`Available`, `LoadError`).

- **Text**: `Text`, `Lines`, `Modified`, `SelStart`, `SelLength`, `SelText`, `ReadOnly`, `OnChange`. `ReplaceText` changes it all as one undo step, `AppendText` adds at its end. `GetDeclarations` lists what the script's top level declares, with the lines.
- **DPI**: Scintilla draws its text for the DPI of its window by itself. The rest goes by it too (`Px`, `LfsWindowDpi`), with any VCL: the margins and the breakpoints' marks (`ApplyMarginSizes`, at `WM_DPICHANGED_AFTERPARENT`), the minimap, the fixed lines and the tips. `ChangeScale` keeps the font's points: read back from scaled pixels 10 became 11.
- `LfsVerticalBar` (`LfsTypes`) is the scroll bar as Windows has it: `GetScrollBarInfo` tells its width and its buttons for the system's DPI.
- **Editing**: `ReplaceAll`, `ToggleComment`, each one undo step.
- **Features**: `Features` (`TLfsUIEditFeatures`) has what can be switched off: `efAutoClose`, `efProblemTexts`, `efLineValues`, `efStickyLines`, `efMinimap`. `TakeSettings` copies them, the font, the indent, the margin and the completion from another editor.
- **Search**: `TLfsUISearch` (`What`, `MatchCase`, `WholeWord`, `RegExp`) for `FindText`, `ReplaceFound`, `ReplaceAll`. `MarkMatches` marks all matches, kept as the text changes, until `ClearMatches` or Esc; `MatchIndex` tells which is selected, `ValidSearch` whether an expression is one.
- **Expressions**: Scintilla's C++ ones (ECMAScript), matched in one line; `$1` in the replacement is a group. `ReplaceAll` collects the matches first and replaces from the last one: an anchor counts once a line.
- **Selected word**: its other places are marked (`FindPlaces`), not while a search has its marks.
- **Lines and carets**: `EditCommand` with `ecMoveLinesUp`, `ecSortLines`, `ecSelectNext`, `ecCaretBelow`... `ReorderLines` does what changes the lines' order and takes their breakpoints along.
- **Typing**: `WMChar` looks before Scintilla does: over a partner put in (a hidden indicator marks it), around a selection, or the partner to put in (`PartnerFor`), which `CharAdded` does. `IndentNewLine` and `AlignCloser` indent.
- **Changed lines**: Scintilla's change history in a margin of its own, begun anew by `ClearUndo`; `Modified` set to false (a save) gives them the colour of saved ones. `ReplaceText` changes only the lines that differ (`ReplaceLines`), so that a format marks no others.
- **Renaming**: `NameAtCaret`, `RenameName` (by the scopes *Go to a definition* knows, in `${...}` too; `{ lap }` becomes `{ lap: newName }`); `LiteralAtCaret`, `RenameLiterals` for strings that are arguments of given calls (`show/1`).
- **References**, as `TSciRanges`: `NamePlaces` (the name at the caret that the script declares, where it is meant), `WrittenPlaces(Name, Member)` (one it does not declare, wherever it is written), `LiteralPlaces`. `WordAtCaret` tells such a name. `SelectRange`, `LineOf` and `CaretPoint` show a place, tell its line and where a menu goes.
- **Problems**: `AddProblem`, `ClearProblems` underline lines (two indicators, which move with the text); their texts are the mouse's tip when there is no value.
- **Notes**: texts kept with a line by an invisible marker (`AddNote`, `FNotes`): a problem's, and the values of `ShowValues(Line)`. `UpdateLineNotes` shows them as Scintilla's end of line annotations, of a line's the first: a value ahead of a problem.
- **Values at the ends of lines**: `ShowValues` asks `OnEvaluate` for what the lines of the function around `Line` name, up to it: names and dots, five a line, no functions and no constants in capitals. One that changed since the last call has another colour.
- **Marks**: `GatherMarks` lists the lines changed or with a match, a place of the selected word, a problem or the error. The scroll bar's pane and the map draw them (`TLfsUIMarkRows`, `MarkRows`), the changed ones in a strip at the left. `MarkColors` has the colours, the text's too.
- **Panes** (`TLfsUIEditPane`): windows of their own beside the editor's, over a part of it, placed by the editor alone. `TLfsUIScrollMarks` over the scroll bar is cut to its marks: Windows draws the bar around it, and the mouse goes through.
- **Sticky lines** (`TLfsUIStickyLines`): the first lines of the blocks around the first line they leave in view, by the lexer's folds, at most five.
- **Map** (`TLfsUIScriptMap`): over Scintilla's right margin, made as wide as it. Its pixels are written directly, as it is painted at every key: the grounds first (lines in view, the caret's, marks, the selections), the characters over them. A text too long for it scrolls in proportion. None in an editor less than four times as wide.
- **Code in a tip**: `TLfsUIScriptTip.ShowCode` draws lines as the editor does (`DrawCode`): a fold's, and those under the mouse in the map. It stays between the gutter and the editor's right side, a longer line is cut off.
- **Help**: `Help` (`name=text`) is shown beside the completion list (`WMListTip`, posted: Scintilla tells the choice before the list is on the screen). Not while a call tip is shown, which has the signature only. It goes when the list is no longer there, which Scintilla does not always tell.
- **Commands**: `EditCommand` and `CanEditCommand` (undo, redo, clipboard, delete, select all, lines, carets), `ClearUndo`, `GotoLine`, `FoldAll(Expand)`. The usual editing keys stay the editor's, not the form's shortcuts.
- **Colours**: `SyntaxHighlight` per kind (`Keyword`, `Strings`, `Comment`, `Number`, `Name`); `Names` are the words of the host. All others are set in `ApplyColors`. On a dark ground (`OnDark`: `clWindow` is dark) each kind's default has a dark counterpart (`Shown`), as have the marks. `WM_SYSCOLORCHANGE` sets them again and is answered with 1.
- **Layout**: `TabWidth`, `UseTabs`, `RightMargin` (a line after that many columns, 0 for none).
- **Zoom**: `Zoom` is points added to the font's size (0: none, -10 to 60), `CanZoomIn`, `CanZoomOut`; Ctrl+wheel changes it too. The numbers' margin and the scroll width follow (`ZoomChanged`). The wheel goes straight to Scintilla (`WMMouseWheel`).
- **Marks**: `ExecLine` (a pause), `ErrorLine`. A marked line is unfolded.

### Breakpoints
- A click in the margin sets or removes one: a red dot, a ring when it is off.
- `ToggleBreakpoint`, `HasBreakpoint`, `BreakpointEnabled`, `BreakpointCondition`, `SetBreakpoint(Line, Enabled, Condition)`, `GetBreakpoints(Lines)`, `ClearBreakpoints`; `OnBreakpointsChange`. Lines count from 1.
- `ReplaceText` (a format) puts them back on the lines their code went to; undoing it does not.
- They are Scintilla markers, so they move with the text. A condition hangs on an invisible marker of its own.

### Completion and tips
- **Words**: Ctrl+Space, or after `CompletionChars` letters (default 3, 0 for only Ctrl+Space): JavaScript's keywords and built-ins, `Names`, `Signatures` and the script's own words.
- **Signatures that come and go**: `OnSignatures` comes before a list or a call tip looks in `Signatures` and `Help`. `LfsUIScriptFunctions` reads a source's top-level functions for them. The studio adds those of the files a test includes (`TfrmMain.TestSignatures`), read afresh each time.
- **Members** after a dot: from `OnMembers` (the real ones while paused), else the built-ins'.
- **Parameters**: `(` shows the function's signatures, the argument the caret is in in blue. They come from `Signatures`, the script (`ScriptSignature`: the declaration *Go to a definition* finds, a `function`, a method, or a function or arrow function given to a name or a key) or JavaScript. For a method name several kinds of value share, each kind's is shown.
- **Values**: the mouse resting on a name asks `OnEvaluate`. Only names and dots are asked, never a call or an index, which could run code.
- JavaScript's built-ins are one table, `JsBuiltins`.

### Go to a definition
Ctrl+click goes to a name's declaration; with Ctrl held it shows as a link. Elsewhere it is a click: Ctrl+Alt+click adds a caret. `ScriptTokens` splits the text and `JsDefinition` resolves the name by the blocks around it. In a pattern such as `{ key: name }` the name is declared, not its key. After a dot it is the first key, method or property set of that name.

### The DLL
`External\ScriptEdit\build.ps1` builds Scintilla and Lexilla into one DLL, with the JavaScript lexer only (`LfsScriptEdit.cxx`, `LfsScriptEdit.mak`). Another lexer needs its module added there.

## 17. Databases (LfsSqlite)

SQLite databases for programs and for the scripts they run, through `LfsSqlite.dll`.

### `TLfsDatabase` (`LfsSqlite.pas`)
| Member | What it does |
|---|---|
| `FileName` | Made when there is none; its folder must exist. Beside the program without a folder; `:memory:` for one in memory |
| `Active`, `Open`, `Close` | Every call opens a closed database first. Closing rolls back an open transaction |
| `Exec(SQL, Values, Options)` | The rows changed |
| `Query` | A `TLfsRows`, which the caller frees |
| `QueryValue` | The first row's first value, Null for none |
| `QueryJson` | The rows as UTF-8 JSON |
| `BeginTransaction`, `Commit`, `Rollback`, `InTransaction`, `LastInsertId` | Transactions and the last id |

- **Values** are Variants: Null, booleans (0 or 1), whole numbers and `Int64` (exact), reals, byte arrays (blobs), anything else as text.
- **Rows**: `Fields`, `Count`, `Values[Row, Field]`, `Items[Row, Name]` (default; Null for a name not there), `FieldIndex`.
- **Options**: `doLfsText`, the texts are LFS text (a `WideString`, SQL or value, always goes exactly); `doRestricted`, the SQL cannot attach a file.
- Errors are `ELfsDatabase`.

### Several statements in one text
They run one after the other, the values bound across them in order. Values left over fail before the last statement runs; statements before a failing one stay done.

### Speed
- The database runs in WAL mode with `synchronous=NORMAL`: an insert takes about 0.03 ms. A power cut may lose the last commits, not the file's consistency.
- The last 32 single statements stay prepared.
- A busy database is waited for 2 s.

### Safety of scripts' SQL
Restricted, an authorizer lets `ATTACH` take only a temporary database, which refuses `VACUUM INTO` too. Extensions are not built in, and defensive mode is always on.

### SQL's time
`datetime('now')` and `CURRENT_TIMESTAMP` go by `LfsClock` (`lfs_db_clock`, a copy of SQLite's VFS with another clock): a test's `fastClock` holds for them. `random()` is SQLite's own.

### The C API (`External\Sqlite\LfsSqlite.c`)
`lfs_db_open`, `lfs_db_close`, `lfs_db_run`, `lfs_db_rows` (JSON), `lfs_db_each` (a callback per row), `lfs_db_changes`, `lfs_db_last_id`, `lfs_db_in_transaction`, `lfs_db_restrict`, `lfs_db_error`, `lfs_db_clock`. It uses nothing of the JavaScript engine, so a program with databases and no scripts ships `LfsSqlite.dll` alone.

## 18. LfsUI Studio

In `Demos\LfsUIStudio`. Its form files link the components above; the studio adds windows, files and settings.

| Unit | Holds |
|---|---|
| `LfsUIStudio_frmMain` | The main window: script editor, debug panes, messages, files, the run; `TfrmPart`, the base of the designer and the side windows, and `TfrmSide`, of the side windows |
| `LfsUIStudio_frmDesigner` | The screen designer, a form inside the main window |
| `LfsUIStudio_frmRaceMap` | The race map, on the race the script asks |
| `LfsUIStudio_frmFind` | *Find* and *Replace*, one side window for both, on the editor shown |
| `LfsUIStudio_frmValues`, `LfsUIStudio_frmOptions`, `LfsUIStudio_frmAlign`, `LfsUIStudio_frmAbout` | The Values, Options, Align and About dialogs. About is LfsUI Runner's and LfsUI Player's too: each `.dpr` creates it. `FormCreate` fills the places `{program}`, `{version}` and `{copyright}` in its captions (the last two from the version resource) |
| `LfsUIStudio_StartPage` | The page shown without a project, in three looks; their logos are `LfsUIStudioStripe.bmp`, `LfsUIStudioBand.bmp` and `LfsUIStudioLight.bmp`, resources (`LfsUIStudioStart.rc`, by `build.ps1`) |
| `LfsUIStudio_Events` | `ChooseEvent`: the dialog of *Insert event* |
| `LfsUIStudio_Assistant` | *AI assistant*: the assistants known, those installed, the one chosen started on the project |
| `LfsUIStudio_Tools` | The studio's functions as tools of an AI assistant: an MCP server on a named pipe, and the bridge to it |
| `LfsUIStudio_Recovery` | `TRecovery`: the changes not saved, kept for a studio that ends without a word |
| `LfsUIStudio_Update` | `TUpdater`, of the studio and LfsUI Runner's window: a newer release (`TLfsUIRelease`) is offered, once a day or by the menu, its setup downloaded into `%TEMP%` (its size and SHA-256 checked, `SetupHash`), and started as the main window is freed |
| `LfsUIHub` | `TLfsUIHub`, without a window: the list of the LfsUI Hub (`list.json` of its repository) read and compared with the projects of a folder, a project's files taken, checked and written ([below](#the-hub-lfsuihub)) |
| `LfsUIStudio_frmHub` | The hub's window, one form for the studio and LfsUI Runner (`ShowHub`), and a project handed in (`HandInProject`), which opens GitHub's page for it |
| `LfsUIRelease` | `TLfsUIRelease`: GitHub's latest release and the program's version (`OwnVersion`). `SettingsFile`: a program's `.ini` beside it. `SharedSetting`: one all programs use, in `lfsui.ini` (`RecordingsFolder`). `GroupFileOf`: a runner's first group on a server. `NewProjectFolder`: for new projects and the hub's. `NewerVersion`, `GitHubProblem`, `Sha256`: for the hub and the updates |
| `LfsUIAlert` | `TLfsUIAlerts`: a run's errors told at the server's `AlertAddress`, a Discord webhook or an address that takes a text (`LfsUIAlertBody`). The first 5 s after it happened, then one message a minute at most, a text again after an hour or `Forget`; without an answer it is tried again. `TdmMain.RunLog` gives it the lines, for the window and the console; the servers' window has *Try* |
| `LfsUIStudio_frmInsimEdit` | The servers of `server.ini`, for the studio and LfsUI Runner: `TServerMenu`, the tool bar's button that chooses one, and the window that edits them (`EditServers`) |
| `LfsUI_Common` | What the windows of the studio, the runner and the player share: captions, `OpenLink`, `StartProgram`, questions (`Ask`, `MayDrop`), a list view's rows (`SetRow`, `MakeRowsMovable`), a menu of names (`FillMenu`), the recent files and their menus (`TRecentFiles`), a window's kept layout (`TWindowLayout`), the help file at a page or section (`OpenHelp`) |
| `LfsUIStudio_Navigator` | The list of sections and functions on the script's tool bar: a `TComboBox` of its own class, by the unit's place after `StdCtrls` in the form's `uses` |
| `ThemeUi` | The themes of the windows: *System*, those of Visual Studio 2026, light and dark, and the user's own; named in the `.dpr` of the studio, LfsUI Runner and LfsUI Player ([below](#the-themes-themeui)) |

### Main window
- Every command is an action; `ActionList1Update` decides them all.
- *Tools > LfsUI Runner* and *LfsUI Player*, on the tool bar too (`actProgramExecute`), start the program beside the studio, the runner with the studio's `insim=`.
- Without a project the start page replaces the editor: the logo, the actions, the recent projects with the date of their files, examples (`MakeStartPage` names them; only those that are there) and links to the help.
- It has three looks (`TStartPage.Look`, chosen in Options): `slStripe`, a dark stripe at the left with the actions as buttons, the rest centred beside it; `slBand`, a dark band across the top with the actions as cards over its edge; `slLight`, the same without a dark part.
- `ArrangeStripe` and `ArrangeCards` place the items, the latter by the measures of the look (`CardLooks`); the rest is shared.
- Its sizes are for 96 dpi and go through `Px`, by the DPI of the page's window (`ThemeUi_DpiOf`), not the form's: with Delphi 7's own VCL the form and its image list stay as they are on another monitor. `WM_DPICHANGED_AFTERPARENT` arranges it anew.
- `DrawScaled` (GDI+) makes the logos, bitmaps of twice the size (`LogoScale`), and the actions' images as large as that DPI wants; an image list that has the size already is drawn as it is.
- `PaintGround` calculates the dark part's shades for its size at 96 dpi (`Grounds`) and stretches them; the logo is blended over them. A low window has fewer examples or none, the stripe then no title; a narrow one has no images on the cards. A file on another computer has no date: one that is off would hold the page up.
- The project's test has an editor of its own, `edTest`, in the script editor's place. `actViewTest` switches by `ShowTest`, `FTestShown` holds which it is. `Editor` is the one shown: Find, Format, the zoom, the breakpoints and the watches go to it (`ShowTest` takes the zoom along).
- `ToolBar2` over the two editors has the commands on their text, which are not in the main menu: their keys are the actions'. `pmEditor`, the editors' popup menu, has those for the caret's line or word; Scintilla moves the caret to a right click outside the selection.
- `cbNavigator` lists the `// ---- Name` comments and `GetDeclarations`' functions of its `Editor` (`ListNow`, `ListSoon` after a change), follows `OnCaretChange` and goes by `GotoLine(Line, true)`. `ToolBar2` has `Wrapable` off: as it wraps, the VCL puts a control before the buttons.
- A `TCode` holds what belongs to the script or to the test: its editor, text, breakpoints and watches, debugger. `FCodes` has the two, `Shown` is the one shown, `CodeOf` an editor's. While one is debugged the other cannot be shown (`MayShow`), so the editor shown is always the one that can be paused. *Run test* leaves what is shown, also when something does not compile (`Show` of `Compiles`).
- A script message's line brings its editor; an error that ended a test (`TestError`) brings the test.
- Before a project is closed the script is checked. With errors: discard the changes, ignore, or continue editing. Then comes the question to save.
- The messages (`lbMessages`) are a [`TLfsLogView`](#a-log-shown-tlfslogview) without a limit.
- Its popup menu copies a message and clears the list; LfsUI Runner's log has the same. In LfsUI Studio a double click on an error goes to the line it names (`lbMessagesDblClick`): in the test for its own code (`LfsUITestEndsCheck`, or it does not compile), else in the script.

- *Check* (`actCheck`) compiles the script and the test (`CheckText`) and logs each finding of the linter with its number as the line's `Tag` (`LineTags`); `GotoFinding` goes to its line, or to its screen and element. It is on when the project's content (`CheckedContent`) is another than at the last check or as it was opened.

- After a change `FCheckTimer` (1 s without another) has the linter look too (`CheckTimer`, `Lint`): marks in both editors and `FProblems` for the status bar, nothing in the messages and no change to *Check*. It costs 15 to 60 ms. Not in a test nor in a drag.
- Renaming goes through `RenameUses`: the elements, and the strings of `ScreenCalls` and `ValueCalls` in the script and the test. A screen's in the inspector is asked about by a posted message (`WMRenamed`), a value's comes from the Values dialog.
- *Find references* (`actReferencesExecute`) takes what *Rename* would (`RenameTarget`), else the word at the caret, and fills `pmPlaces`, a menu under the caret, with `FPlaces` (`TPlace`, a `TLfsUIFinding` with the name's range). `GotoPlace` goes there by `GotoFinding`. Past `PlacesInMenu` the menu has an item that hands them to the messages (`actListPlaces`).
- *Find* and *Replace* are one window (`frmFind`), a `TfrmSide`; it searches the editor shown (`Editor`), and F3 goes on without it.

### The project's file
- `Save` keeps the file before it as `.bak`. `NoteDisk` keeps the bytes read or written, `ChangedOnDisk` compares them: at the program's activation (`WMCheckDisk`, posted, not over a dialog or in a test) and before a save.
- A change starts `FRecoveryTimer` (10 s), which has `TRecovery` keep a copy of the project and its file's name in `%LOCALAPPDATA%\LfsUI Studio\Recovery`. Saving, closing or giving up the changes removes it.
- Each studio holds a mutex named after its copy, so a copy without one is lost: `RecoverLost` offers those at start, once the window is there.

### The screen designer
- A handler's drop-down has the script's functions first (`GetHandlers`: no events, those ending in `Click` or `Typed` ahead). Its double click goes to the function, or makes it (`InspectorHandler`, `OpenHandler`).
- `TfrmDesigner` is a borderless form whose parent is the main form's `pnlViews`. `ShowDesigner` shows it or `pnlScript` (the editors and the debug panes); F12, `actDesigner`, switches. The messages stay.
- It has a tool bar of its own and two popup menus, nothing in the main menu. `UpdateMessage` puts its `Status` into the main status bar, in the script message's place.
- Its keys go through `TfrmMain.IsShortCut`: a control's keys go to the top form, not to a form inside it. They count only with the focus in the designer, so Del in the messages deletes no element. For the same reason it has no `ActiveControl`.
- An action on the script or the test (`OfScript`) brings the editor back before it is executed (`ActionList1Execute`). So do a pause (`DebuggerPause`) and `GotoCodeLine`. *Run in LFS*, *Run test* and *Stop* do not. The main editing actions (`IsEditCommand`: *Undo* to *Select all*) execute the designer's while it is shown (`DesignersOwn`).
- While the project runs in LFS, the edited screen is shown there only while the designer is (`ShowEdited`); an `AutoShow` screen always is.

### Side windows (`TfrmSide`)
- Owned by the main form, hidden by their close box and without a project.
- The race map comes back with a project when it was open.

### AI assistant (`LfsUIStudio_Assistant`)
- `Assistants` is the table of those known: name, program, and the command line, which gives it the studio's tools. `{start}` in it is a new session with the instruction (`Start`) or the last one (`Continue`). A new one is an entry there.
- `{mode}` in it is one of the entry's `Modes`: asking its user first, or not (*Auto mode* in Options, `AssistantAuto`, off by default). An entry without them has no choice of modes: `HasAutoMode` is false and the box is off.
- Codex has none, as it never asks. Nor has Copilot: its *assisted* mode is no option of an interactive start.
- Claude Code and Antigravity have a review of their own in auto mode. OpenCode has none: its `--auto` approves all that `OPENCODE_PERMISSION` would ask about.
- Every assistant works with the studio's tools: its command line gives them (`{tools}`, `{pipe}`), and its rules allow them. How it is to use them is in `AGENTS.md` and in their own descriptions.
- When it may use the console runner is in `AGENTS.md` alone. There is no mode with that one.
- An assistant started by hand in the program's folder has no tools of the studio. It finds `AGENTS.md` by its name. Codex loads only its first 32 KB: what matters most is at its top.
- `FindAssistants` looks for their programs (`.exe`, `.cmd`, `.bat`) beside the studio, in `PATH` and in the folders of the usual installers. VS Code's `copilot-shim` folder is left out: its `copilot` is there without Copilot.
- `ChosenAssistant` gives the one chosen in Options, else the first one installed; `AssistantCommand` its command line. Another one than the one chosen is started only after a question, and is the choice from then on.
- `MissingProgram` looks for an own command's program in the same folders: not found, the studio asks before it closes a project or starts it. A line of several commands is not looked at.
- *AI assistant* continues the folder's last session when that is on this project (`IsLastSession`): `FSessions` has the project of each session, which `NoteSession` writes as the assistant starts and as it opens another.
- *New project with AI* (`actNewWithAssistant`, which closes the project first) never does. Without a session to continue some end with an error, others begin without the instruction.
- A session continued, or begun in the assistant's window (`/new`), gets no instruction. So the server tells every session the rules (`TStudioTools.Rules`, `GuidePrompt` of the instruction): where the guide is, to be read whole. At its top is that the API is too. They come as it connects (`initialize`) and with each answer to `project`.
- `StartAssistant` fills in the placeholders and starts `cmd.exe /s /k` in the project's folder, in a new console. `cmd.exe` runs npm's `.cmd` files too, and stays open so that an error can be read.
- For *New project with AI* it starts in `NewProjectFolder`, with an instruction to make one. *AI assistant* is off without a project. The dialogs *Open* and *Save* begin there too when the project has no file (`DialogFile`): `.projects`, or `Documents\LfsUI Projects` where that cannot be written to.
- The new process has the program's folder first in its `PATH`, where the bridge `LfsUIStudio.exe` is found. `NoDefaultCurrentDirectoryInExePath` keeps `cmd.exe` from running a program out of the project's folder.
- `EndWithStudio` puts the process into a job that Windows closes with the studio, a crash of it too (`JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE`): the assistant and all it started end then. It is made suspended, so that it starts nothing before.
- One at a time: `StartAssistant` ends the one before (`EndAssistant` closes its job). `AssistantRuns` looks for a program in its console besides `conhost.exe`, as the window stays when the assistant has ended. *AI assistant* then shows it (`ShowAssistant`) when it is on the project open; else, and for *New project with AI*, it asks.
- In Claude Code's command line the instruction, or `--continue`, comes first: `--add-dir` and `--allowedTools` take any number of values and would take it too.
- Codex is started with `--ask-for-approval never`: with `on-request` it ran a command outside its sandbox. OpenCode takes a whole git repository for the project's folder, so `OPENCODE_PERMISSION` makes it ask.
- Antigravity has no option for an MCP server. So its command line enters it with `mcp add` when the user's settings have none (`findstr`), its pipe the variable `LFSUI_PIPE`, which `ToolsBridge` reads itself when it comes unfilled.
- Antigravity gets its rules by `--settings`, for the session only: its sandbox, *request review*, `mcp(lfsui/*)` allowed. An empty `agentMode` is the mode that asks (`default` is refused); without the key it would be auto. `--no-server`, or a server it shares would outlive the studio.
- Codex refuses `--add-dir` for a session continued: it gets the program's folder as the setting `sandbox_workspace_write.writable_roots`.
- What the assistant changes without telling the studio is noticed as any other program's change (`WMCheckDisk`), but read without a question while the project here is not modified.

### The assistant's tools (`LfsUIStudio_Tools`)
- `TStudioTools` is made for a project when an assistant is started on it, one for all of the project's. `Open`, for an assistant with the studio's tools, makes a named pipe that refuses other computers, and a settings file in `%TEMP%` (`ConfigFile`), deleted as the studio closes (a killed one leaves it).
- The assistant starts `LfsUIStudio.exe mcp=<pipe>`. `ToolsBridge`, first in the `.dpr`, then passes lines between standard input / output and the pipe, without a window. Every line has a line for answer, empty for a notification.
- `Protocol`, a script in an engine of its own, answers JSON-RPC and has the list of the tools with their descriptions.
- The pipe's threads post each request to the main thread. `TfrmMain.AssistantTool` does the work with the commands' own code; an exception is the tool's error. It is called in the message loop of a dialog or a test too, so it looks what goes on first.
- `ProjectFile` is the project the tools are for. Started without one it is the first that is open, by `open_project` or by the user; `open_project` changes it.
- `show_screen` (`TfrmMain.ToolScreen`) draws the buttons of a screen, the project's values in their texts, and what the script draws while it runs, with `LfsUIScreenPicture`. With `picture` it is the file of the test's `savePicture`. `TStudioTools.GivePicture` puts it into the answer.
- `reload_project` and `open_project` read the file apart first: one that cannot be read would leave the studio without a project. `reload_project` answers with the error of a script or test that does not compile.
- While an assistant is connected (`OnConnection`) the project is read only for the user (`TfrmMain.SetHolder`: the editors' `ReadOnly`, the project's `ReadOnly` for its views, the bar `pnlAssistant`, `ChangesProject` for the commands). `TakeOver` asks the user and makes it theirs: for a click on the bar, and before they open, make or close a project (`MayLeave`).
- Without a project the bar is there too, for an assistant that makes one. The first project opened is the assistant's, unless the user has taken over.
- `GiveToAssistant` makes it so when it connects, its project is opened or it calls, unless the user has taken it over (`TakenOver`, until `resume_work` or a new connection). `Notice` tells the assistant with its next answer. Taken over it opens no project until `resume_work`, which works with another project open too.
- `run_in_lfs` (`ToolRunInLfs`) chooses its `server` for the run alone: `FUsersServer` keeps the user's, which `AfterRun` sets again once the run has ended, also when that failed.
- Without `keep_data` its run is on a copy of the data (`TLfsUIProjectRun.CopyDataTo`, in a folder of `%TEMP%`: `FRunData`), which `AfterRun` deletes.
- `AskForLfs` asks the user for it and for `type_in_lfs`, once for each project and server, and for the data itself, while the assistant is connected (`TStudioTools.Allowed`). What is kept is the project's file and the server as the user was told of it (`ServerText`: name, address, host mode): one changed in `server.ini` is asked about again. Starting LFS is asked about each time.
- An LFS started for the assistant comes to the front and catches the mouse. `KeepLfsBehind` gives the front back to the window that had it, for 20 s, three times at most, or until the user goes to LFS (Alt+Tab, a click into it or on the task bar).
- `close_lfs` closes only an LFS that `run_in_lfs` started: its window is in `Allowed` (`MayCloseLfs`), which is emptied as the user takes over or the assistant is gone.
- `ToolUse` has the tools for the run, each behind `AskForLfs`. `type_in_lfs` is `TypeLine` of the runner with `ProjectsOnly`: no command of LFS's own, no chat.
- `click_button` and `type_in_button` are the runner's `Click` and `TypeIn`: the project gets the `IS_BTC` or `IS_BTT` LFS would send (`LfsButtonClick`, `LfsButtonTyped`, the emulator's too), LFS nothing.
- `show_screen` with `running` draws the buttons of the run's session 0. `screenshot_lfs` is `LfsUIWindowPicture`: the window as `LfsCopyWindow` copies it (for the letters too), the script's drawings over it, as those are a window of their own.
- A new tool: a line in `Protocol`, a branch in `AssistantTool`, the list in `AGENTS.md`.

### Without LFS
- *Run test* is `TLfsUIProjectTester.Run` (`LfsUIProjectTester1`, on `LfsGameEmulator1`). `LfsUIProjectRunner1` runs `LfsUIProject1` alone, in LFS and in a test. Its run is there from the start (`ReadProjects`, `ProjectRun`), so the script's debugger stays the same. Its `OnChange` updates the actions: the program is not idle in a test.
- While a test runs what would change the project is off, saving too (`settings` may have changed the script), and what asks to save the project stops the test instead. Closing the window stops it too, then closes (`FCloseAsked`), with the question to save.

### Debugging
LfsUI Studio debugs a project's script in LFS, or its test, one at a time. *Run test* and LfsUI Runner run without the debugger.

- The panes: Variables, Call stack, Watches and Breakpoints, of the editor shown. `UpdateStatus` disables them in *Run test*. Keys: F9 continue or run, F8 over, F7 into, Shift+F8 out, Ctrl+F2 stop, F5 a breakpoint.
- *Run in LFS*, *Debug test*, *Run test* and *Apply* compile the script first (`Compiles`, the test's code too): with an error nothing starts and its line is shown, but for *Run test*, which only marks it. An error in a run marks its line (`ErrorLine`), with *Pause on errors* or without, until the next run or an edit.
- `Connect` starts LFS first when it does not run (`StartLfs`): the user is asked, for an assistant in the question of `run_in_lfs`. A box with *Cancel* (`WaitUntil`) stays until LFS has its port open.
- F9 is one action, `actRun`: *Run in LFS* or *Debug test* by the editor shown, off while that runs, and *Continue* (caption and image too) while it is paused. Delphi gives a key to the first action that has it, enabled or not.
- *Stop* (`actStop`) disconnects the run in LFS, its script paused or not. In a test it ends the test (`TLfsUIProjectTester.Stop`); *Run test* and *Check* are off, *Pause* is on when it is debugged.
- The lists are a `TListView` declared in the form's unit whose `CN_KEYDOWN` gives a key to `OnKeyDown` first. Otherwise Del, Ins and Enter would be the main form's shortcuts.
- Breakpoints are the editor's markers. `KeepBreakpoints` puts them into the project's marks at each change of them or of the text, `SendBreakpoints` gives those that are on to the debugger, `LoadBreakpoints` sets them from the marks. While the project is read only a click in the margin is taken back by it.

### Settings
| File and section | Holds |
|---|---|
| `LfsUIStudio.ini` `[frmMain]` | The window, the panes, the editor's font, `CompletionChars`, `RightMargin`, `NavigatorByName`, `PauseOnErrors`, `OpenLastProject`, `StartPage` (0 the stripe, 1 the band, 2 the light page), `RecentProjects`, `Assistant`, `AssistantCommand`, `AssistantAuto` |
| `LfsUIStudio.ini` `[Assistants]` | Where an assistant has a session: its name and the folder, the latest first (`FSessions`) |
| `LfsUIStudio.ini` `[Format]` | The formatter's options, by Prettier's names |
| `LfsUIStudio.ini` `[frmDesigner]` | The designer's panes, view options and screen shape |
| `LfsUIRunner.ini`, `LfsUIRunnerCon.ini` `[Log]` | `Debug`, `Console`: what the log has; `Record`: the window's *Record*, never written by the console |
| The three programs' `.ini`, the section of the window | `ThemedMessageBoxes`: without a choice 0 in the studio, 1 in LfsUI Runner and LfsUI Player |
| `LfsUIPlayer.ini` `[frmPlayer]`, `[Rows]`, `[Moments]`, `[MRU]` | The player's window and panes, the timeline's rows, which kinds of moments are shown (both by `LfsMomentNames`; one that is missing as in the form), the recent recordings |
| `lfsui.ini` `[LfsUI]` | What all the programs share (`SharedSetting`): `Theme` (its name), `TintedPanes`, `TintedPanesDark`, `CheckForUpdates`, `UpdatesChecked` (the day GitHub answered last), `Recordings` (the folder of the recordings, empty: `.recordings`), set in LfsUI Runner, read by the runners and the player as they start |
| `server.ini` | The servers and their connection. Their window writes only the keys that changed; the server chosen is in `LfsUIStudio.ini`, for each file of `insim=` its own (`KeptServerKey`) |

Every window's bounds, state and panes go through `TWindowLayout` (`LfsUI_Common`), in the section of the form's name: read while the form is hidden, written as it closes. A pane is a [`TLfsSplitPanel`](#panes-tlfssplitpanel), kept by its `PaneSize` (the size its user gave it, also when the window is too small for it now). `Closed` names the closed panes, those without a key too.

- `Dpi` is the form's DPI as it was closed: sizes are read for the one it has now (`KeptSize`), so a VCL that scales the form for its monitor does not make it larger at each start.
- `Monitor` is the monitor's own ID (`ReadMonitor`), `MonitorArea` where it was. The window opens on that monitor, maximized too: at its new place when the monitors were moved, on the nearest one when it is gone. Where that or the DPI differs, all of it is brought into view (`FitIn`).
- A window put to an edge of another monitor, or maximized there, has its normal bounds where it was before: they are kept as on the monitor it is on (`WritePlacement`).

### The hub (`LfsUIHub`)
- A project's files are taken at the commit the list names, only from the author's repositories on `raw.githubusercontent.com`, and written only when their hash is the list's. A hash is of the text with LF: git gives LF, the project is written with CRLF.
- The list has the hashes of the earlier versions too (`was`). A file here that is none of them was changed by its user: it is renamed to `<name> (changed)`, and no record is kept beside the projects.
- A project here is the hub's when its author is, or, when it says nothing of itself, when the hub had it so. Any other of that name stays (`hsOther`).
- A file is given the program's own date, as the setup takes one written after it for one its user changed.
- `Look` and `Take` end by `Done`, which `WaitUntil` asks, and `OnAnswer`; `Problem` tells what went wrong.
- A project here is compared when its `State` is asked for first: only its `<about>` is read (`TLfsUIProject.ReadAbout`).

### The boxes (`LfsUI_Common`)
- `Ask` shows Windows' message box, by `MessageDlg`. That names no buttons: with `Captions` the same box comes by `TaskDialogIndirect` (`ShowBox`), centred over its owner (`LfsCenterWindow`) as the VCL does it.
- The file dialogs open there too, by `LfsExecute`, the folder dialog by `LfsCenterDialog`: a hook moves the dialog as it is about to be shown (`WM_SHOWWINDOW`), as Windows gives it its size only just before.
- `BoxCallback` opens the link of a button (`mbHelp`) without closing the box, and asks the condition of `WaitUntil` every 200 ms, not again while it is being asked.
- An exception nothing handles is told by `Ask` too (`TBoxes.ShowError`); the studio has it in its messages instead.
- They are Windows' own in every theme. In one with colours those of LfsUI Runner and LfsUI Player have its colours, those of LfsUI Studio Windows' (*The task dialogs*).

### The themes (`ThemeUi`)
- It uses no unit of this project, so it can be used alone, and is under the MIT License.
- It is named once, in the `.dpr`, before the forms' units, and then draws every form, the VCL's own dialogs and Windows' task dialogs too, but not its file dialogs. No form unit names it, but for one that calls it.
- `ThemeUi_UseTheme` chooses a theme by its name before the first form is made (`ThemeUi_GetThemes` gives all names). Without the call nothing is hooked or drawn; the programs always call it, with Cool Breeze when nothing was chosen, or the one chosen is gone.
- A theme is a row of `Palettes`: a name and four colours (`TPalette`). Visual Studio's (`StudioThemes`) are put there as the unit starts, others by `ThemeUi_AddTheme` or, from files, `ThemeUi_AddThemes`; one of a name there is takes its place. *System* is none of them.
- All else follows from the ground: whether the theme is dark (`IsDark`), the inks, tool bars and secondary texts (`Shades`, `Layers`), a pane and a menu that are not given (`AddPalette`).
- Panes and menus of a theme (`ThemeUi_CanTint`: not of System and Light) have a tint of the ground, but for those given with a theme that was added (`OwnPane`); `ThemeUi_SetTint(False)` leaves it out. The user chooses *Tinted panes*, for the light themes (`TintedPanes`, 0 without a choice) and the dark ones (`TintedPanesDark`, 1); a dark theme chosen after a light one switches it on, a light one back.
- Without the tint a dark theme is a light one (`Painter.Dark` is False) in a dark window. Its accent colour on the panes is the window's colour, in Dark a darker shade of its own.
- What lies on that window takes ink, shades and accent colour by the ground it is on (`ShadeOn`, `TextOn`, `GrayOn`, `AccentOn`), a control's text too (`FitText`). A tool bar there has turned copies of its images (`TDarkImages`), as the menus and lists keep the images they share with it.
- On white panes, in a light theme without the tint (`FWhite`), list headers and the tabs that are not chosen are white too: a line under the header, and the chosen tab's place, tell them apart. Read only fields in `clBtnFace` and a slider's channel stay grey, as in *System*.
- The programs add the files of the folder `Themes` beside them (`LfsUI_Common`). What is wrong with one is in `ThemeProblems`, which the studio logs as it starts.
- The theme is not changed while the program runs: the hooks do not take back what they did to a control.
- The user chooses on the title bar of the three programs (`AddThemeButton` of `LfsUI_Common`: a `TThemeUiCaptionButton` with the menu of `ThemeUi_FillMenu`; each form's `ApplyTheme`, `KeepTheme`): `LfsUI_Common` takes the theme kept (`ChosenTheme`) in its `initialization`, before the forms' units. `Flat` there, the name *System* had, is taken for it.
- After another choice than the one in use (`Painter.Theme`) a new start is offered (`WantsRestart`). The studio: `FRestart`, taken back when closing is cancelled; `StartAgain` at the end of `FormDestroy`, with the project and `insim=`. Not by `ThemeUi_SetTheme`, whose parameters it would take for a project.
- LfsUI Runner starts again by `ThemeUi_SetTheme`, with its own parameters: the `theme=` and the like added to them are not read. LfsUI Player closes, which writes its settings, and starts with the recording that is open.
- A hook on the thread's window creation (`CreationProc`) gives each form a `TFormHook` as its window is made. That hooks the form's controls at the first `CM_SHOWINGCHANGED` (`HookControls`), and what they own (`HookComponents`), as a frame does: after `OnCreate`, before `OnShow`. Controls made later are not hooked.
- Each kind of control has a `TThemeHook` class in the table `Hooks`; a new kind is a class and a line there.
- A tree's selected row (`TTreeViewHook` draws it whole), tab controls, push buttons and group boxes are drawn here only with `OwnControls`, which *System* has not: there they are Windows' own.
- A tab page (`TPageHook`, with `OwnControls`) is filled in one colour, and its window class loses `CS_HREDRAW` and `CS_VREDRAW`: with them, which the VCL gives it for a gradient of Windows', every control on it is painted anew at each step of a sizing.
- What is the ground of others (`TGroundHook`: a tab control, a group box) is never erased on its own window, and drawn for others in one piece: the VCL's light frame would be seen before ours.
- The hooks draw with `Painter`: colours and sizes are its fields, shapes its virtual methods (`Box`, `Row`, `MenuBarItem`, `Arrow`, `ToolBar`, `Frame`). A `TThemePainter` is *System*; a `TColorPainter`, over it, the themes with colours.
- `Adapt` is called for the form and each control after its hook is made, `TakeMessage` before each message of the form (it can keep it from the form), `FormMessage` after it: they do nothing in *System*.
- A painter can draw into the menu bar: `BarLead` keeps room before the first item, `BarRise` and `BarSink` let the items' boxes reach over and under the 19 px Windows gives them, `BarDrop` opens the menus lower (`MenuWndProc`). All are 0 in *System*.
- A panel (`TCustomPanel`: a `TPanel`, every `TLfsPanel`) with `BorderStyle` `bsSingle` has a 1 px border in the theme's colour of a list's (`TThemePainter.Frame`), with `Ctl3D` or without. Windows' own edge, 2 px wide, is kept off whole (`TFrameHook.WndProc`). One with a `BevelKind` is left alone, and one with scroll bars keeps the whole edge, as they lie beside it (`TPanelHook.FrameSize`).
- A list box that draws its rows itself, by `OnDrawItem` or as a class of its own (`TLfsLogView`), draws only the text; the row's ground and selection are the hook's. It gets a clear brush for that, so its `FillRect` does nothing.
- A disabled list is grey, with no row marked selected.
- The frame of lists, trees, grids, memos and panels is drawn here in every theme (`TFrameHook`, `TThemePainter.Frame`), with the focus inside in the accent colour, inside its line what the control beside it shows at its edge (`GroundOf`: its brush's colour, as a rule its `Color`). Windows gives a memo a field's faint edge, and has a white pixel inside a list box's line, seen on a dark list.
- A grid (`TGridHook`: the Values dialog's) has the lists' frame (`TFrameHook`). It paints itself into a bitmap; over that come its header, 20 px high (`GridHeader`) on `HeaderColor` with a line in a darker shade of it below, and all its lines in the theme's `LineColor`, in place of black and silver ones and raised edges.
- A tool bar's buttons are drawn through Windows' own buffer, its border (`PaintBorder`) by the hook alone, in one piece: drawn over the VCL's it would blink.
- Each tool bar is hooked as its window is made (`TToolSizeHook`, by `CreationProc`), before the `TToolBarHook` at the first showing: the old buttons are deleted before `TB_SETBUTTONSIZE`. With a drop-down button among them Windows adds its padding to the size, the VCL keeps that, and the bar grows at each change of the DPI.
- A tool bar's drop-down arrow is Windows' own, hovered and pressed too; only a disabled button's is drawn here (`DropDownArrow`), as the theme's looks enabled.
- A tool bar's separator with an even width is made 1 px narrower (the default 8 is 7 at run time): its 1 px line then has a middle. One at which the bar wraps is a line between the two rows (`TBSTATE_WRAP`). The one the VCL keeps under a control on the bar has no line: it would be seen through a check box.
- A tool bar with `ShowCaptions` and without `List` has buttons as wide as its widest text and 6 px beside it in the box (`CaptionPadX`, by Windows' `TB_SETPADDING`): the `ButtonWidth` of the form file does not count.
- What would take long at each drawing is kept until the program ends: the bitmaps of `BeginBuffer` (one for each drawing begun inside another, so all of its rectangle is to be drawn), brushes, the fonts of signs and captions (`KeptFont`), corners; the line colour of Windows' theme (`ListLine`) until that changes. Single pixels are set in a bitmap's memory (`PixelDC`), not on a DC.
- A menu's `Default` item is bold (`ItemFont`, for its measuring and its drawing).
- The menu bar is drawn again only when its menu has not the white ground yet (`ShowBar`): `CM_MENUCHANGED` comes twice for each change of any item, one in a closed submenu too.

### The themes with colours (`TColorPainter`)
- They are the themes of Visual Studio 2026. `Palettes` has five colours and two opacities of each, as in its theme files; nearly all others are black, white or the accent colour over them, by Visual Studio's opacities: `Shades`, one row for all light themes and one for all dark ones.
- The window: `Adapt` gives the form, and what has the colour `clBtnFace`, the theme's ground, a dialog (`IsDialog`: `bsDialog`, or shown modally) white. `PaintTitle` gives Windows 11's title bar the ground's colour, its text grey while the window is not active (the menu bar's stays: `GrayInactive`). The line round the window is Windows' own, in its colours for active and inactive ones.
- `ThemeUi_SetBorder(False)` takes that line away from windows, dialogs and message boxes, those there already too. The programs do not call it.
- Round a window without `WS_CAPTION` and `WS_THICKFRAME`, as a dialog with its caption drawn here, Windows' default line is grey, active or not: an active one is given Windows' accent colour (`ActiveBorder`), when that is chosen for borders.
- A dialog has its caption in the title bar's place (`TakeCaption`, as it is shown first), as Visual Studio's About: Tahoma 12 pt bold on the dialog's white, with the close button, and the maximize button where the form has one. Only in Windows 11, which rounds and shades a window without a frame (`DWMWCP_ROUND`); `TDialogCaption`, a component in the form, marks it.
- `ThemeUi_SetCaptions(False)`, in the `.dpr` before the forms are made, leaves dialogs Windows' title bar in the theme's ground. The programs do not call it.
- The caption (46 px) and the room beside it are no part of the client area (`WM_NCCALCSIZE`): the form keeps its `ClientHeight` and may change it. What is in a dialog begins at 16 px, under the caption's text: where the form has less, the frame has the rest at the left and the right (`FRoom`).
- The title row's code draws the buttons and follows the mouse (`DrawTitleButtons`, `TitleHit`). A dialog that can be sized has its edges by `EdgeHit`; Windows sizes a window with `WS_THICKFRAME` only, so it gets that for the moment a drag begins.
- A form with a menu has a title row in place of the title bar, 30 px high with boxes of 24, as Visual Studio's: the program's icon in 20 px, the menu bar, the document of the caption (`Document - Program`) in a box, the window's buttons. Only in Windows 11: an older one, and Wine, refuse the title's colour, and the form keeps title bar and menu bar.
- The menu bar in it is Windows' own, with its keys and menus: without `WS_CAPTION` it lies at the window's top (`CutTitle`, in the step that shows the window). The client area covers it (`WM_NCCALCSIZE`), and `TTitleRow`, a control at the form's top, has the row drawn (`DrawTitleRow`), the items by the form's own `WM_DRAWITEM`.
- What is where in the row tells `TitleHit` (`WM_NCHITTEST`): Windows moves and sizes the window by it, and has its snap layouts at the maximize button. The clicks on the buttons are handled in `TakeMessage`, a maximized window's place and the smallest width in `TitleMessage`.
- Panes: a list or a memo with a border and a panel with `bsSingle` have a rounded frame (`Frame`), in the accent colour while the focus is in it. The gaps are the form's own: the `BorderWidth` and the bars of its `TLfsSplitPanel`.
- The frame is 2 px wide, as the corners need the second. In a panel that inner pixel has the `Color` of the control beside it, or a second line shows: one that paints another ground than its `Color` needs it on its panel.
- Status bars: 24 px high, as Visual Studio's, dark with white text.
- Tool bars: one on the form is a rounded, lighter bar with 4 px at each side, one in a pane has the same colour, from edge to edge (Visual Studio's has the pane's own ground there, nearly white). A checked button has an edge in the accent colour and a tint of it (`CheckTint`), as in *System*; Visual Studio's has no fill.
- A drop-down button has one shaded box over both its parts, without an edge while its menu is open (`PressedStrong`). With the mouse over the chevron that part has the shade twice (`ArrowBox`): `TToolBarHook` follows the mouse for it (`TrackArrow`), as Windows does not draw a button again between its parts. The chevron is in the grey of the shortcuts (`ArrowColor`).
- A tool button without a caption has a box of 24 x 24 px, 2 px from the next one's (`ButtonGap`: the button is 26 wide); a separator of the default width becomes 5 px. A combo box on a bar is 24 px high too (`ComboHeight`). The forms' sizes stay for *System*.
- Over and under a tool bar's buttons are 2 px, as in Visual Studio, beside its lines (`ToolBarRoom`, in `WM_NCCALCSIZE`), and as many at the bar's ends (Visual Studio's 7 at the left hold its grip). The forms' `BorderWidth` and edges do not count: the VCL takes `BorderWidth` twice, and an edge is on one side only.
- A list's selected row has the shade of the one under the mouse and a bar of 3 px in the accent colour (`Row`), in the list's font colour on a dark ground (`IsDark`), with the focus or without; `RowIndent` keeps a list box's texts off the bar.
- A checked menu item without an image has a small check mark and no box (`CheckBoxed`, `CheckHeight`); one with an image has a square of 20 px round it, 4 px before the text (`CheckInset`).
- Menus: 4 px below the box of the menu bar's item (`BarGap`, in a title row `BarDrop`), 1 px more over the first item and under the last (`MenuPad`).
- A menu's shadow, the line round it and its round corners are drawn here (`ShowShadow`), as measured in Visual Studio: Windows 11's shadow is wider, its line darker, its corners smaller. They are in a see-through window behind the menu (`ShadowProp`), which `MenuMessage` shows, moves and destroys with it; the menu's own window is cut to its whole pixels.
- Corners and chevrons have their share of the colour in each pixel (`RoundBox`, whose corners are kept for each three colours, `CornersOf`; `Arrow`, by a table of Visual Studio's own pixels): a font's thin chevrons get coloured edges from ClearType.
- The race map's `Color` follows its `BackgroundColor`, so that the frame's inner pixel has the map's ground. The 3D view has none of one colour: its `Brush` is clear, and such a panel reaches the line itself.
- A dialog's tab controls are drawn here (`Tabs`, by the hook `TTabsHook`): the chosen tab and the page one surface, the others shaded, but on white panes. Only those with one row of tabs at the top, without images; the pages take their ground from the tab control.
- Push buttons (`Button`, by the hook `TButtonHook` through Windows' custom draw): the one with `Default` in the accent colour, the others nearly white with a faint edge, by Visual Studio's opacities for each state. `Default` alone counts, not the focus, which has a dark line round the button.
- A `TBitBtn` and a `TSpeedButton` paint themselves by Windows' style of a push button, which `DrawPart` draws with the same colours while `TOwnButtonHook` names the control (`OwnButton`). A speed button that stays down is as a checked tool button.
- The raised and sunken edges of a panel (`TPanelEdgeHook`) and a `TBevel`'s box (`TBevelHook`) are the panes' rounded frame (`EdgeFrame`). An edge is known by the two colours the VCL drew: a class that paints itself without one stays as it is.
- A check list's boxes begin 4 px from the left (`MarkLeft`), clear of the selected row's bar as a list view's; `TakeClick` has a click on their end count, as the VCL has them further left.
- Group boxes, radio groups too (`GroupBox`, by the hook `TGroupBoxHook`): a rounded frame, its line as faint as Windows' own, drawn with the caption over the VCL's painting.
- What is the ground of the controls on it, a tab control or a group box, is a `TGroundHook`: it paints itself for them too, once at a time (a `TSpeedButton` on it asks for its ground while it is painted).
- A `TTabSheet` has the white its page is painted with, in a form that is no dialog too.
- The line round panes, lists and fields is a tint of the accent colour (`FrameColor`, `FrameTint`), grey only in Light and Dark. `DressField` gives it to every control with Windows' sunken edge, an edit field too (`TFrameHook`).
- A combo box and a date field, whose edge is in their client area, are painted by Windows into a bitmap and then get that frame (`TTintedHook.Finish`, `TComboHook`).
- A combo box's open list is a window of the desktop's, taken over by a `TDropList`: its line, and the rows Windows would draw. What chooses another row or scrolls runs with drawing off (`Quietly`), or Windows' blue row would be seen for a moment. Rows a program draws come as `CN_DRAWITEM` and go by `DrawListRow`, as a list box's.
- Check marks and radio buttons are drawn by `Mark`, pixel by pixel and then kept (`MarkOf`), as Windows' own have the accent colour of its user: those of check boxes (`TCheckHook`), check lists (`DrawChecked`), list views (`DrawMarks`: images) and, by `DrawPart`, whatever the VCL draws of the class Button.
- A slider's thumb (`TTrackHook`) and a progress bar have the accent colour. The slider's channel has the ground's, on white panes Windows' own.

### The system colours, and what Windows draws
- No form and no component names a dark colour. `SysColors` stands for Windows' system colours: `Redirect` leads the program's own imports of `GetSysColor` and `GetSysColorBrush` to `ThemeSysColor` and `ThemeSysBrush` (`BeginColors`, once). A DLL has imports of its own and keeps Windows' colours. In a light theme only what is selected has another one, with a tint all have.
- So a component that draws in `clWindow`, `clWindowText`, `clBtnFace` and the like needs nothing. One with fixed colours asks `LfsIsDark(clWindow)`, or of its own `Color`, as the script editor and the timeline do: components know of no theme.
- In those with a colour (all but Dark) panes and menus have half of the window's ground in them (`PaneTint`), where Visual Studio's are nearly grey.
- `Dress` goes through a form's controls after the other hooks, once, and gives each with a window a `TDressHook`: its scroll bars, and in a dark theme Windows' dark style (`SetStyle`, by names no document tells). A form in another one is hooked as it is shown itself.
- What Windows draws is grey, blue and green in every theme, and is changed pixel by pixel (`TintPixels`): blue and green become the accent colour, greys go by a table (`Tints`), in a dark theme from the pane's colour to white, in a light one from black to the pane's colour. A light blue there counts as a grey.
- For that `DrawPart` stands for `DrawThemeBackground`, for the VCL's own calls too, and controls Windows paints whole have a `TTintedHook` (in a combo box a field the program draws itself comes after the tinting).
- `ThemeUi_DpiOf` is the DPI Windows lays a window out for, `ThemeUi_AtDpi` a size of 96 dpi at another one: the menus and the title row go by them, and the start page.
- `FitBar` makes what `GetScrollBarInfo` tells, for the system's DPI, that of the window's: the covers of the scroll bars are as large as the bars.
- `ThemeUi_Exclude` names classes that are left out of the dark and the tinted themes, in the `.dpr`. Each control of them gets `WM_SYSCOLORCHANGE` before it is shown, with the theme's colours in force. The result 1 says that it has taken them, and it is treated as any other (`TLfsUIScriptEdit`).
- Without that answer it keeps Windows' colours, with all controls in it: `LightNow` is on while it handles a message, and its `Color` and `Font.Color` are fixed as RGB, as the VCL shares one brush among all that name the same system colour. Its frame is the theme's.
- A control on a page not shown yet has no window: hooks are given all the same, and look for its edge once it is there (`TFrameHook.HasFrame`).
- Scroll bars (`TBarCovers`): Windows' own have one fixed colour for every theme. Each bar, and the corner between two, is covered by a window beside the control's, which draws track, thumb and arrows by `GetScrollBarInfo`. Windows does not paint where another window lies; the mouse goes through (`HTTRANSPARENT`), and the bar scrolls as ever.
- A combo box's list is no control but a window of the desktop's: its `TDropList` covers its bar by a topmost window. While Windows slides the list open there is no cover: the bar is painted into the picture Windows asks for (`WM_PRINT`).
- A form's own scroll bars and those of a combo box's list stay Windows'.
- List headers are drawn here (`DrawHeader`), on `HeaderColor`, and with `OwnControls` the lines between a list's columns (`DrawColumns`), down to its bottom. A date field is painted by Windows and then has its lightness turned round (`TTurnedHook`, `TurnPixels`). The calendar it opens stays light.
- `TTurnedImages` turns a list's images again when D7 Studio's VCL has made it anew for another DPI from images it had before they were turned (a form shown first at another DPI than 96).
- Images: `TurnImages` turns the lightness of each image of a form's image lists round, the hue kept. One with a light outline is for a dark ground already and stays (`IsLight`: the start page's).
- All rows of a list view are drawn here, and the ground under the last one: Windows draws blue lines between the columns.
- A form is cloaked while it is shown, until all of it is painted or a dialog comes up before it (`ShowPainted`): Windows shows a new window white until then.
- RAD Studio's VCL has Windows draw a grid's cells, light: the grid gets the classic drawing style.
- What the unit remembers of the forms' image lists goes with them (`TKnownImages`). With `Painter` gone, as the program ends, each hook passes its messages on (`TThemeHook.Take`).

### The task dialogs (`BeginTasks`)
- `MessageDlg`, `ShowMessage` and `ShowBox` open a task dialog, which `comctl32.dll` draws. In a theme with colours it keeps Windows' layout and has the theme's panels, texts, buttons and marks. `ThemeUi_SetMessageDialogs(False)` leaves it to Windows: each program does by its choice *Themed message boxes* (`ReadThemedMessages`): on at first in LfsUI Runner and LfsUI Player, off in LfsUI Studio.
- `RedirectControls` leads that DLL's calls of `uxtheme.dll`, which it loads as it needs them, to `ThemeUi`, and `Redirect` its `GetSysColor`. All of Windows' controls make these calls too: they are passed on unless a window of a task dialog handles a message (`TaskWnd`, `InTask`).
- `TaskWndProc` is the window procedure of the dialog and of each window in it. `CreationProc` tells the dialog by the `DirectUIHWND` right in it. That one and each `CtrlNotifySink` get a procedure of their own once they are made, so they are hooked with the first window in them (`TakeTask`).
- The colours of its texts are asked for before it has a window (`TaskThemeColor`, by the class `TaskDialogStyle`). That class and `TaskDialog` stay in Windows' light style: the dark one has other margins.
- `DrawPart` draws the panels and, by `TaskButtonColors`, the push buttons, with the colours of `TColorPainter.Button` (`ButtonColors`).
- The title bar is Windows', in the ground's colour where the panes have a tint, else in the upper panel's (`TaskMessage`), with a line under it.
- The program's own calls of `MessageBox`, those of `Application.MessageBox` too, open a task dialog with the same buttons, icon and result (`ShowTaskBox`). What that has not, as a help button or an icon of the program's own, is left to Windows.
- A dialog another thread opens stays Windows' own, and so does a box of a DLL's.

## 19. LfsUI Runner

Two programs on one data module, `LfsUIRunner_dmMain`. It holds the game, the race, the projects (`LfsUIProjectGroup1`) and the `LfsUIProjectRunner1` that runs them. It reads the command line, holds the group, and gives each log line to `OnLine`, else to the console.

`LookForNewer`, at the start and each day, logs the projects of the list that the hub has a newer version of. For the console it logs a newer release too, which the window offers itself.

The LFS Emulator and the tester are on it too (`RunTest`): the console runs the tests of the projects named with `test=1`, or a tool (a `.js`) on `LfsUIProject1`. `LfsUIProjectRunner1` runs them, in the place of its projects meanwhile.

| | `LfsUIRunner.exe` | `LfsUIRunnerCon.exe` |
|---|---|---|
| What it is | A window (`LfsUIRunner_frmMain`) | A console program |
| Parameters | `[project [move=0,8]] ... [insim=<file>] [server=<name>] [admin=0\|1] [debug=0\|1] [console=0\|1] [ids=120-239] [autoconnect=1]` | The same without `autoconnect`; `<project> test=1 [debug=1]` for its test, `<tool>.js [project=...] [debug=1]` for a tool, `/?` for help |
| Connects | With *Run in LFS*, or `autoconnect=1` | At once |
| Log | A list, 5000 lines at most | The console, or its redirected output in UTF-8 |
| Projects of a server | The group (`.lfsgroup`) it had last, `[Server <name>]` `Group` of `LfsUIRunner.ini`, else `LfsUIRunner.<server>.lfsgroup`; written by *Save group* alone | `LfsUIRunnerCon.<server>.lfsgroup`, those of the command line too |
| Server | `server=`, else the one chosen last (`LfsUIRunner.ini`), but the first for projects on the command line | `server=`, else the first |
| Typing | In LFS | In the console too: `TConsoleEntry` (`LfsUIRunnerCon_Entry`), below the log, whose lines make room for it (`OnBeforeLine`, `OnAfterLine`) |
| Settings | `LfsUIRunner.ini`, the window and its panes (`[frmMain]`) and the recent groups (`[MRU]`) too | `LfsUIRunnerCon.ini` |

A project on the command line can be a list (`.lfsgroup`); without one both take what they had last.

The group of the window is `TdmMain`'s: `OpenGroup`, `SaveGroup`, `GroupFile` (empty: in none), `GroupChanged` (the list's text is another one than when it was read or saved). The questions are the form's: `MayLeave` before the list goes, and `actRunExecute`, which runs only what is `InGroup`. `autoconnect=1` asks nothing.

`ServerAdmin` (*Server admin* of the window, `admin=0|1` of both) is `.projects\admin.lfsproj` in the list and on: the rules of a server are that project's script, none are in the programs.

`TdmMain.ChooseServer` (*Server* of the window) ends the run and reads the other server's group. One program runs one server: a fault stops that one alone, and every ucid and plid is of one LFS. A `server=` or an `insim=` that is not there runs nothing, rather than another server.

The window keeps the server chosen in `LfsUIRunner.ini` (`Name`), for each file of servers its own (`TLfsGame.KeptServerKey`).

### The servers' button and window
- `TServerMenu` is made in code for a button whose menu and actions are in the form: it fills the menu from the file each time it opens, above the separator, and gives the button's action the server's name.
- `TfrmInsimEdit` holds each server's keys as text, now and as the file has them (`TServer`), and writes only the differences: a value it cannot show stays as it is. An edit is named by its key (`edtPort`).
- A server on this computer has no `Address` and no `Port`: they go at *OK*, so that an address typed before is there again until then.
- *Open in Notepad* is `mrYes`: written as by *OK*, then opened. The button is hidden in the form.

### The window
- `lvProjects` shows the projects of `LfsUIProjectGroup1` with their runs, brought up to date by the `OnChange` of `LfsUIProjectRunner1` (`ShowProjects`). A box sets `Enabled`. A double click beside the box is *Settings* (`lvProjectsMouseDown`); a row dragged sets its project's `Index` at each row it passes, with the cursor `crDrag` (`MakeRowsMovable`, `MoveProject`).
- The column *Settings* has how many a project has and how many were changed (`SettingsCell`); without any `actSettings` is off.
- *Open in LfsUI Studio* (`actStudio`) starts a studio with the selected project's file and the runner's `insim=`. It does not look for a studio that has the project open already.
- Every command is in `MainMenu1`, which the look puts into the title bar, as the studio's. The captions and their letters are in the actions: the tool bar shows none.
- The caption (`ShowProjects`) has the group and the server, the server alone for a group without a name of its own (`GroupName`) or with the server's, and a `*` for `GroupChanged`.
- The log (`LfsLogView1`) is a [`TLfsLogView`](#a-log-shown-tlfslogview) as it is made. Its last line is in the status bar too.
- *Log console* is `TdmMain.LogConsole`, the runner's `LogMessages`; *Debug log* is `DebugLog`, *Record* `RecordRuns`. They are kept in `[Log]` of the `.ini`.
- *File > Import from LFSLapper* is `LfsUIRunner_frmLapper` (`ImportLapper`): the rules of each server, looked at before `LfsUILapper` writes them. `TdmMain.AddExamples` makes its group.
- The list of the servers cannot be edited while projects run: `ReadConfigFile` afterwards would take *Watch only* away from a run.
- *Tools > Options* is `LfsUIRunner_frmOptions` (`EditOptions`), with the folder of the recordings. `TdmMain.RecordIn` keeps it for all the programs; a recording that runs goes on in a file there.
- It runs no tests: the studio and the console do.

### The console program
- Keys: R reloads the projects, L lists them, 1 to 9 switch one, D switches the debug log, C LFS's messages in it (`LogConsole`), S the recording (`RecordRuns`), Q quits. They are read from `CONIN$` by virtual key code, whatever the standard input and the keyboard layout are.
- The main thread waits for keys, Ctrl+C and messages at once, so packets, timers and keys all run there.
- Ctrl+C, closing the console, logging off and shutting down disconnect first (a console control handler).
- With no project to run it writes its help and ends with exit code 1.
- It calls `CoInitialize` for the project's XML, as it has no `Application.Initialize`.
- A test keeps nothing in its settings and prints only the run's errors besides its checks, without `debug=1`.
- `LfsGameRecorder1` has `AutoRecord` from `TdmMain.Connect` on, so tests are not recorded, while `RecordRuns` is on (`record=1`, the key S, *Record* of the window, which alone keeps it).
- `flush=` sets `FlushMinutes`, `days=` `KeepDays` (3 without it). Each connection goes into `.recordings\<server>\<date>.lfsrec` ([Recordings](#recordings)), or into the folder chosen in the window's Options (`RecordingsFolder`).

### LfsUI Player
`LfsUIPlayer.dpr`, a window on the components of [Recordings](#recordings).

| Unit | What it is |
|---|---|
| `LfsUIPlayer_frmMain` | The window: a `TLfsGamePlayer`, a race that follows it, the map, the moments with a field to find some, the timeline and the screen of the driver looked at, linked to it. The box of the drivers draws its rows (`cbWatchedDrawItem`). While that field has the focus the keys of the category *Play* are off (`SwitchKeys`). *Copy link to contact* copies `ContactLink` |
| `LfsUIPlayer_frmOptions` | *Tools > Options* (`EditOptions`): the timeline's `Rows`. The `Kinds` of a row taken out go with it, as nobody could switch them any more, those of a new one are shown |

## 20. Projects and their tests

The example projects are in `Demos\LfsUIStudio\.projects`, each with its readme, and its test inside. [README.md](../Demos/LfsUIStudio/.projects/README.md) there is their index; `Tests\linter.test.js` fails when it and the folder differ.

`include` looks beside the project, then in the program's `.projects` (`LfsProjectsFolder`), so a project elsewhere finds what is shared. The tests that wait begin with `fastClock`.

### Running the tests
Build LfsUI Runner Console first, with the DLLs beside it. No LFS is needed, and the one running on the computer is never touched. Tests can run at the same time.

| Test | Run it | Tests |
|---|---|---|
| `.projects\<name>.lfsproj` | `LfsUIRunnerCon.exe .projects\<name>.lfsproj test=1` | The project. [AGENTS.md](../Demos/LfsUIStudio/AGENTS.md), section 8, has a test's functions |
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

### The LFS Emulator (`TLfsGameEmulator`)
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

### Its drivers (`TLfsGameEmulator.Drivers`)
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

### The clock (`LfsClock`)
- `LfsClockTime`, `LfsClockNow` and `TLfsTimer` are Windows' time and timer, until `LfsClockSimulate(true)`. Then the time stands still but for `LfsClockMove`, which goes to the next timer due and runs it.
- `TLfsFrameTimer` is for what moves on the screen: `OnFrame` with each refresh of it (`DwmFlush`, waited for by one thread for all of them, which only posts a message), on a faster screen every second, third ... one. `Time` is the frame's (`LfsSeconds`).
- `LfsNewTimer` makes a `TLfsTimer` that goes by Windows' time in any case (`RealTime`), switched off. The VCL's `TTimer` is not used by the components: its window is one of the screen.
- `LfsClockTicks` are ms of a clock that does not jump when Windows' time is set, for what is due in some ms; the simulated time while there is one.
- `TLfsRepeats` tells whether a text came within the last so many ms: what goes on and on is told once, or with `FromFirst` again after that time (`TLfsUIAlerts`).
- By it go the script's `onTimer`, `setTimeout` and `formatDateTime`, the emulator's drivers, a test's `wait`, and, after `TLfsJs.UseClock`, a script's `Date` and `performance.now()`. SQL's time too.
- `LfsClockMoment` is the time for a recording: the ticks in hundredths of a ms, and what makes the date of them (`LfsClockDate`). Windows' time set meanwhile is seen within a second.
- What is drawn or logged goes by Windows' time. So does the limit of a script's call.

### Testing projects (`TLfsUIProjectTester`)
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

## 21. Demos

Each demo is in a folder of its own in `Demos`. They share the roads they learn (their race's `RoadsFolder`).

Every demo connects to the LFS running on the same computer; another one is set on its form (`Address`, `InSimPort`). Their headers have *Connect*, *Disconnect* and, with a map, *Fit to window* and the car style. `Demos\DemoCommon.pas` holds the code they share.

Build one with `dcc32 <demo>.dpr` in its folder; Steward needs `LfsSqlite.dll` beside it.

| Demo | Shows |
|---|---|
| Simple | A connection, the race map and the radar |
| RaceMaps | The race map on Direct2D and OpenGL, points of its own, a custom car style |
| Dashboard | The player list, the log, the map, and a window of gauges |
| Steward | Incidents judged, in a database |
| Race3D | Four 3D views of one race |
| LfsUIDemo | In-game buttons |

### Steward
The rules are in `Steward_Model.pas` (`TSteward`, no user interface), the window in `Steward_frmMain`.

- **Contacts** by closing speed: under 2 m/s logged only, 2 to 5 m/s 1 point, 5 to 10 m/s 2, more 4. The car that made 70 % or more of the closing speed gets them; otherwise both get half.
- **Others**: a wall 2 points; off track, out of bounds, pit speeding and objects 1. The same incident within 3 s counts once.
- **Licence** by points per 10 km: A under 1, B under 2.5, C under 5, else D; Rookie under 2 km. A warning at 8 points, a final one at 15.
- **Hotspots**: 3 or more scored incidents within 30 m. Drivers heading toward one are warned.
- **Records** stay in `Steward.db` across runs (`TLfsDatabase`). *Reset* empties them. Without the database the status bar says so and they last for the run.
- **Host or guest**: it asks with `TINY_ISM`. A host reaches every driver, a guest only this computer's.
- The map shows incidents and hotspots through `OnPaintWorld`, `OnBuildWorld` and `OnObjectAt`.

### Dashboard's *Gauges* window
- OutGauge and OutSim are the main form's game's (`OnGauges`, `OnPhysics`); the form hands them to the window.
- The window is owned by the Dashboard's (`CreateParams`), so it stays above it and not above other programs. `fsStayOnTop` would put it above all.
- Windows minimizes only windows owned by the application's, so the main form passes that on with `ShowOwnedPopups`.

## 22. Building

### Building LfsUI Studio and LfsUI Runner
Delphi 7, as it is or with the modernized RTL and VCL of [D7 Studio](https://github.com/iznoguuud/d7studio), or RAD Studio from XE2 on (`UITypes`, `StyleServices`), in `Demos\LfsUIStudio`; the unit path of the `.cfg` files is the repository's `Source`.

What Delphi 7's own units lack is there for them alone, by `{$IF Declared(TTaskDialogConfig)}`, without a define of the project:

- `LfsUI_Common` declares Windows' task dialog itself.
- `LfsDialogFolder` gives a file dialog the name without its folder: the older dialog refuses a folder alone.
- The older file dialogs and the VCL's message boxes (`MessageDlg`) are shown, and no window follows the scale of a monitor, but for its menus, its title row and the start page.

```
dcc32 LfsUIStudio.dpr
dcc32 LfsUIRunner.dpr
dcc32 LfsUIRunnerCon.dpr
dcc32 LfsUIPlayer.dpr
```

**Version.** The programs share the product version in `LfsUIVersion.rc`: four numbers, `LFSUI_MAJOR` to `LFSUI_BUILD`. After changing them run `build.ps1`:

- It makes the version's text of the numbers and gives it to `brcc32` (`-dLFSUI_VERSION_TEXT`), so the `.rc` does not compile without it.
- It compiles their version resources (`-dRUNNER`, `-dRUNNERCON` and `-dPLAYER` for the runner's, its console's and the player's) and builds the programs.
- The version `.res` files are in git and are committed with the version. `build.ps1 -VersionOnly` only gives the version back.

**Help file.** `Help.chm`, beside the programs. Its first page is the `README.md` of `Demos\LfsUIStudio`, with its pictures; every document its links lead to follows, the example projects' readmes too. `build-help.ps1` makes it with md2chm, whose program and styles are in `.md2chm`:

- It first copies `Source\LfsJsApi.md` into the folder, where the documents link to it.
- The readme is *Overview* in the contents, by a copy with that heading, `Overview.md`, there only meanwhile: its own is the manual's too.
- A document outside the folder gets into the help when one of its documents links to it: none does.
- `Help.chm` is not in git: a new clone has none until `build-help.ps1` has run, and *Help* says that it is not there. md2chm writes the time into it: one that differs by nothing else is not replaced.

The programs' *Help* opens it with Windows' `hh.exe` at a page (`OpenHelp`): `Overview.htm`, `LfsUIStudio.htm` and `LfsJsApi.htm` the studio, `LfsUIRunner.htm` the runner, `LfsUIPlayer.htm` the player. Without an AI assistant installed the studio offers `assistant.htm`, its section `#quick-start`.

### Building the DLLs
The built DLLs are in the repository, in `External\bin\Win32` and `External\bin\Win64`; copy the ones a program needs beside it.

| DLL | Script | Needs | Sources |
|---|---|---|---|
| `LfsJs.dll` | `External\Js\build.ps1` | MinGW | quickjs-ng 0.18.0 in `External\Js\quickjs`, two patches |
| `LfsSqlite.dll` | `External\Sqlite\build.ps1` | MinGW, 7-Zip | SQLite 3.55.0 in `External\Sqlite\sqlite_src.7z` |
| `LfsScriptEdit.dll` | `External\ScriptEdit\build.ps1` | Visual Studio's C++ tools, 7-Zip | Scintilla 5.6.9 and Lexilla 5.5.5 in `External\ScriptEdit\scite_src.7z` |

`External\build.ps1` builds all three.

MinGW is expected in `C:\mingw32` and `C:\mingw64`. Each script puts its DLL into `External\bin\Win32` and `External\bin\Win64`, and copies it beside the programs (`External\output.ps1`); a copy in use is skipped with a warning.

The sources are as released: quickjs-ng's loose, so that git shows what an update changes in what is patched, the others' in a `.7z`. `External\unpack.ps1` puts them into `lfs-quickjs`, `lfs-sqlite`, `lfs-scintilla` and `lfs-prettier` in `%TEMP%`, kept between builds; quickjs-ng's and SQLite's again when they or the patches change (`Update-Sources`).
