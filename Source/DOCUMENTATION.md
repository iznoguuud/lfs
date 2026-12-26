# LFS Interface System Documentation

How the components and programs of this repository work, for developers. To use the programs, read [LfsUIStudio.md](../Demos/LfsUIStudio/LfsUIStudio.md), [LfsUIRunner.md](../Demos/LfsUIStudio/LfsUIRunner.md) and [LfsUIRunnerCon.md](../Demos/LfsUIStudio/LfsUIRunnerCon.md); to write projects, [AGENT.md](../Demos/LfsUIStudio/AGENT.md) and the script API, [LfsJsApi.md](LfsJsApi.md).

## Table of Contents

**The components**
1. [Overview](#1-overview)
2. [Sockets (LfsSocket)](#2-sockets-lfssocket)
3. [InSim (LfsInSim)](#3-insim-lfsinsim)
4. [OutSim and OutGauge (LfsOut)](#4-outsim-and-outgauge-lfsout)
5. [Race (LfsRace)](#5-race-lfsrace)
6. [Race map (LfsRaceMap)](#6-race-map-lfsracemap)
7. [Track (LfsTrack)](#7-track-lfstrack)
8. [Canvases](#8-canvases)
9. [Radar (LfsRadar)](#9-radar-lfsradar)
10. [3D view (LfsRace3D)](#10-3d-view-lfsrace3d)
11. [Buttons (LfsUI)](#11-buttons-lfsui)
12. [Designing layouts](#12-designing-layouts)
13. [Project (TLfsUIProject)](#13-project-tlfsuiproject)
14. [Project runner (TLfsUIProjectRunner)](#14-project-runner-tlfsuiprojectrunner)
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
| `LfsSocket` | The base of every connection: TCP and UDP, a receive thread |
| `LfsInSim` | InSim over TCP, and `TLfsInSimSubscriber`, the base of what follows its packets |
| `LfsOut`, `LfsOutSim`, `LfsOutGauge` | The telemetry LFS sends over UDP |
| `LfsRace` | The race's state: players, connections, positions, traces |
| `LfsTrack` | The track's path, or its roads learned from the cars |
| `LfsRaceMap`, `LfsCanvas` | The race map, and the canvases it draws on (GDI+, Direct2D, OpenGL) |
| `LfsRadar` | The cars around the viewed one |
| `LfsRace3D` | The 3D view: its engines (`LfsRace3DRender`: `LfsRace3DD3D` Direct3D 9, `LfsRace3DGL` OpenGL) and its shapes (`LfsRace3DModels`) |
| `LfsUI` | In-game buttons |
| `LfsUIProject` | In-game screens from button layouts, a session per connection |
| `LfsUIProjectRunner` | Runs a project's screens with its JavaScript script |
| `LfsWeb` | Requests to addresses on the web, for a project's script ([Web requests](#web-requests-lfsweb)) |
| `LfsUISettings` | The settings of a project: constants its script marks, and the values chosen for them |
| `LfsUIObjects` | The kinds and colours of a layout's objects by names (`LfsUIObjectKinds`), and LFS's layout files |
| `LfsUIDrawing` | What a script draws: its shapes read from JSON, and painted on a canvas |
| `LfsOverlay` | A see-through window over LFS's, drawn on with Direct2D |
| `LfsClock` | The time a project's run goes by, which a test can simulate ([section 20](#the-clock-lfsclock)) |
| `LfsAiCar` | A car of the LFS Emulator driven by LFS's AI controls |
| `LfsEmulator` | An LFS played inside the program, to test it without the game, with AI drivers for its cars ([section 20](#the-lfs-emulator-tlfsemulator)) |
| `LfsUIMultiProjectRunner` | Runs several projects at once over one connection ([section 14](#several-projects-tlfsuimultiprojectrunner)) |
| `LfsUIProjectTest` | Runs a project's test, in JavaScript, in the LFS Emulator |
| `LfsUILint` | The static checks of a project ([its section](#static-checks-lfsuilint)) |
| `LfsUILayout` | A screen's button layout: its elements, groups, selection and undo |
| `LfsUIDesigner`, `LfsUIInspector`, `LfsUITreeView` | The views that edit a project's layouts |
| `LfsUIDraw` | Draws a button as LFS shows it (`LfsDrawButton`, `LfsDrawText`), for the designer, and a whole screen into a bitmap (`LfsDrawButtons`) |
| `LfsJs`, `LfsJsDebugger`, `LfsJsFormat` | The JavaScript engine (quickjs-ng, `LfsJs.dll`), its debugger for a program with windows, and the formatter (Prettier) |
| `LfsUIScriptEdit` | The script editor (Scintilla, `LfsScriptEdit.dll`) |
| `LfsSqlite` | SQLite databases (`LfsSqlite.dll`) |
| `LfsTypes`, `LfsConfig`, `LfsMath3D`, `LfsCInterop` | Shared types and texts, LFS's own settings, 3D maths, calls into the DLLs |
| `LfsDialogs` | The dialogs the components make in code, and the folder file dialogs open in |
| `LfsRegister` | Puts the components and their editors in the IDE |
| `LfsGdiP`, `LfsD2D`, `LfsD3D9`, `LfsOpenGL` | The project's own import units, in Delphi 7 syntax |

```mermaid
graph TD
    A[LfsSocket] --> B[LfsInSim]
    B --> C[LfsRace]
    B --> D[LfsUI]
    D --> P[LfsUIProject]
    P --> Q[LfsUIProjectRunner]
    Q --> R[LfsJs: JavaScript]
    Q --> X[LfsUIMultiProjectRunner]
    Q --> T[LfsSqlite: SQLite databases]
    P --> S[Layout views: LfsUIDesigner, inspector, tree]
    A -.-> V[LfsEmulator: in place of LFS]
    Q --> W[LfsUIProjectTest]
    V --> W
    C --> E[LfsRaceMap]
    E --> F[LfsCanvas]
    F --> H[GDI+ Canvas]
    F --> I[Direct2D Canvas]
    F --> J[OpenGL Canvas]
    C --> O[LfsRace3D: Direct3D 9 / OpenGL]
    A --> K[LfsOut]
    K --> L[LfsOutSim]
    K --> M[LfsOutGauge]
    N[TLfsInSimSubscriber] --> C
    N --> D
```

### How data flows

1. LFS sends packets; the socket's thread queues them and the main thread takes the queue.
2. `TLfsInSim.ProcessPacket` handles each packet and hands it to its subscribers (`Subscribers`). Setting a subscriber's `InSim` property adds it.
3. After each batch the subscribers' `BatchDone` is called. `TLfsRace` updates there, once per batch.
4. The race then tells its views (`Views`): every `TLfsRaceMap`, `TLfsRadar` and `TLfsRace3D` whose `Race` it is. They implement `ILfsRaceView` and link themselves (`TLfsRace.Link`).

### The rule about threads

Every event runs on the main thread, in console programs too. A console program must dispatch its main thread's messages (`LfsDispatchMessages`), as LfsUI Runner Console's wait loop does, or it gets no packets and no timers.

The windows that take these messages (the sockets', the timers', the frame thread's, the studio's pipe's) are made by `LfsNewWindow` (`LfsTypes`): message-only ones, never `AllocateHWnd`'s or a `TTimer`'s, which are windows of the screen. Wine makes none of those without a display. It raises an error when there is no window, as without one nothing would arrive.

## 2. Sockets (LfsSocket)

`TLfsSocket` is the base class of `TLfsInSim` (TCP) and `TLfsOut` (UDP). `TLfsSocketThread` is its receive thread.

### Connecting
- `Active` connects and disconnects. `SetActive` holds a critical section, so an activation and a deactivation never overlap, and a change to the state it already has does nothing.
- `OpenConnection` makes the socket, then connects (TCP) or binds (UDP). The receive buffer is 256 KB, so a burst survives a busy main thread. InSim has `TCP_NODELAY`: small packets go out at once.
- `CloseSocket` stops the thread, closes the socket (which ends its blocking `recv`), waits for the thread, frees it and drops the data left.
- `Send` uses `send` on TCP and `sendto` on UDP; without a socket it sends nothing.
- `WSACheck` finds Winsock errors; they come through `OnError`.

### `Active` in the form file
The component connects once the form is created and the message loop runs: `Loaded` posts the streamed `Active` to the socket's window (`WM_LFS_ACTIVATE`), so events find what the form's `OnCreate` set up. Setting `Active` in code before then cancels the streamed one. It never connects at design time.

### Receiving
- The thread never waits for the main thread. It appends each read to a queue and posts one message to a message-only window (`LfsNewWindow`), unless one is on its way.
- The main thread takes the whole queue at once, so a burst of packets is one pass. `BatchDone` follows each batch.
- A post that fails (full message queue) is tried again with the next data; the end of the connection until it gets through.
- A TCP packet is put together from the reads it came in (`NextPacket`, at most 1020 bytes); an incomplete last one waits for the next read. A packet size below 4 bytes is reported and drops the connection.
- An event may run a message loop (a script paused in the debugger, a dialog). The packets that come then are processed inside it, after what was left of the batch before: none is lost and they stay in order. Each packet handed on is a copy.
- UDP has one packet per datagram. `FPacketSize` is the size of the packet being processed.

### Looking for the other side (`Reach`)
- `Reach(Told)` connects in a thread (`TLfsReachThread`) and tells the main thread. A computer that does not answer holds a connect up for some 20 s.
- The connection it made is the one used when the component is activated next. `GiveUpReach` drops it.

### In place of LFS (`Peer`)
- With a `Peer` (a `TLfsPeer`) a socket connects to it instead of LFS: no Winsock socket, no thread, and neither the settings file nor the running LFS is looked at.
- What the socket sends goes to the peer's `Received`. What the peer gives (`Deliver`) goes into the receive queue, so it is put together and processed in batches as from LFS.
- The message loop processes it; `Flush` does at once. A length of -1 is the end of the connection.
- `TLfsEmulator` is LFS itself for them ([section 20](#the-lfs-emulator-tlfsemulator)), `TLfsUIMultiProjectRunner` a hub before it ([section 14](#several-projects-tlfsuimultiprojectrunner)).

### Settings of the running LFS
A `TLfsInSim` without an `Address` takes its connection from the LFS running on this computer when it activates (`LfsConfig`), and with it the `TLfsOutSim` and `TLfsOutGauge` that go with it (`InSim`, `Follow`). `FromLfs` tells whether it does:

| Component | Takes |
|---|---|
| `TLfsInSim` | The InSim port: `/insim=<port>` on LFS's command line (read through WMI) or `/insim <port>` in `data\script\autoexec.lfs` |
| `TLfsOutSim` | `OutSim Port` and `OutSim Opts` of its `cfg.txt` |
| `TLfsOutGauge` | `OutGauge Port` of its `cfg.txt` |

- Without a running LFS or an InSim port `TLfsInSim` reports it (`OnError`) and does not activate.
- `TLfsOutSim` and `TLfsOutGauge` keep their properties then. They report when LFS has them off (`Mode 0`) or sends them to another computer (`LfsIsLocalAddress`: true for 127.x.x.x, 0.0.0.0 and this computer's own addresses).
- With an address the properties are used as they are, on this computer (`127.0.0.1`) too.
- `LfsConfig` also gives `LfsRunningFolder`, which `TLfsInSim.FindLfsFolder` uses, and `LfsInstalledExe` after it.

An LFS that does not run can be started:

- `LfsInstalledExe` finds `LFS.exe` by what LFS registers in Windows for its links (`lfs://`) and replays.
- `LfsStart` starts it with `/insim=<port>`, the port of its `autoexec.lfs` or the one given. LFS opens the port some seconds later.
- `LfsPortOpen` tells when: it looks into Windows' table of open ports, so LFS sees no connection.
- `TLfsInSim.LfsToStart` gives the `LFS.exe` to start before activating, that of `LfsFolder` first. It is empty when LFS runs or another address is set. The component starts nothing by itself.

## 3. InSim (LfsInSim)

`TLfsInSim` implements InSim over TCP.

### Main members
| Member | What it does |
|---|---|
| `Address`, `Port` | Where LFS runs. The port is 29999 by default (`LFS_INSIM_PORT`) |
| `AdminPassword`, `IName`, `Flags`, `Version` | Sent in `IS_ISI` on connecting |
| `Prefix` | A character LFS keeps for this program: a line starting with it is hidden from the other players and comes as `IS_MSO` with `MSO_PREFIX`. #0, the default, for none |
| `UpdateRate` | The time between car packets (`IS_NLP`, `IS_MCI`): `urRealtime` 10 ms, `urNormal` 30 ms (default), `urLow` 100 ms. Sent as `SMALL_NLI` on `IS_VER`, at once when it changes, and the interval in force (`SendNLI`) again at every race start: asked for in LFS's race setup screen it was seen to bring no car packets in the race after it |
| `LfsFolder`, `FindLfsFolder` | LFS's installation folder as set, and the one to use: `LfsFolder`, else that of the LFS running on this computer, else of the one installed (none at design time), with a trailing backslash. So it is there for a server elsewhere too. `TLfsRace` and the LFS Emulator's drivers read track paths from it |
| `LfsToStart` | The `LFS.exe` to start first when none runs (section 2) |
| `ConfigFile` | An ini file that replaces these settings (below) |
| `Server`, `RestoreServer`, `KeptServerKey` | The server of `ConfigFile` to connect to (at run time only); one kept from an earlier run, the first one when it is gone; the key a program keeps it under, with the file's path for one of `UseConfigFile` |
| `DataName` | The name programs keep a server's data under: that of `Server`, `''` without a `ConfigFile` |
| `SendTiny`, `SendSmall`, `SendMTC`, `Send` | Send packets |
| `SendSCC(PLID, InGameCam)` | Views a car, with a camera (`VIEW_FOLLOW` to `VIEW_CUSTOM`) or as it is (`VIEW_ANOTHER`) |
| `SendFreeCamera(X, Y, Z, Heading, Pitch, FOV, Ms)`, `SendCarCamera` | The free view without its buttons (`IS_CPP` with `ISS_SHIFTU`, `IS_SFP`), and the way out of it, which `SendSCC` is not |
| `SendLights(Action, Index, ID, Data)` | The start lights (`IS_OCO`), the track's or a layout's |
| `SendMoveCar(PLID, X, Y, Heading, Repair)` | Puts a car elsewhere (`IS_JRR`): metres, degrees as LFS tells a car's heading, on the highest ground there |
| `SendJoinAnswer(UCID, Allow)` | The answer to a join request, an `IS_NPL` with `NumP` 0 that comes with `AF_ISF_REQ_JOIN` |
| `ButtonIDs` | The IDs LFS sees, `120-239`: each button of the program gets one of them as it is first sent (`IS_BTN`), and `IS_BFN`, `IS_BTC` and `IS_BTT` are translated, so nothing above the InSim knows. Empty, the default: the program's own. Not a key of `ConfigFile`, which programs side by side share. Set it before connecting |
| `IDs` | The IDs themselves (`TLfsButtonIDs`), which several `TLfsInSim` can share. A deleted button keeps its ID until no unused one is left for a new button, so only those on the screen together count |
| `AskedFlags` | What LFS was asked for on connecting: `Flags` and the `NeededFlags` of the subscribers |
| `SendNLI(Value)` | Another interval of car packets: 10 to 8000 ms in steps of 10, 0 stops them |
| `Console`, `Command` | A message or a command for LFS |
| `Deliver(PacketType, Packet, Size)` | Hands a packet to `OnPacket` and the subscribers as if LFS had sent it |
| `OnConnect`, `OnDisconnect`, `OnPacket`, `OnConsole`, `OnError` | The events |

Deactivating processes an `ISP_NONE` packet, so subscribers see the end, then sends `TINY_CLOSE` and closes the socket.

### Settings file (`ConfigFile`)
Several programs can share an ini file, and a built program's settings change without building it again.

- It has a section `[Server <name>]` for each server, with all its settings (`LfsServerKeys`): `Address`, `Port`, `AdminPassword`, `IName`, `Flags`, `Host`, `Prefix`, `Version`, `UpdateRate`, `LfsFolder`, each a property with its value as a form file writes it. Nothing is common to all.
- It is read each time the component activates (`ReadConfigFile`): the section of the `Server` chosen. `WriteConfigKey` writes a key into it. Nothing else reads or writes the file: a program asks the InSim.
- A key left out has the value the program itself gave (`FOwn`, kept before the first reading), so nothing of one server, its password least, goes to the next.
- Without an `Address` it is the LFS running on this computer. `Flags` do not decide on `Host`: without that key it is what the program gave.
- A name without a folder is the file beside the program (`ConfigFileName` gives the full name). Without the file it is as one without servers; writing a key makes it.
- `GetServers` lists them. `Server` chooses one, the first without a choice; a name that is not there, or that no folder can have, is an exception. A file without servers has *Local*, the LFS running on this computer.
- `ChangeServers` renames, adds and takes out servers at once; comments, the order, other sections and servers it is not told of stay. `LfsServerNameFits` tells which names it takes.
- A server whose section is gone meanwhile keeps its last settings: never another one instead. `WriteConfigKey` is an exception then: no section comes back by it.
- A value that does not fit is reported through `OnError`, and the property keeps its value. So is a section `[InSim]` of older versions, once.
- `Assign` copies the settings: Options of LfsUI Studio has an InSim of its own to read and write every server's keys.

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

LfsUI Studio and LfsUI Runner both name `insim.ini`, or the file of `insim=<file>` on their command line (`UseConfigFile`: an exception when it is not there); [Demos/LfsUIStudio/insim.ini](../Demos/LfsUIStudio/insim.ini) explains every key.

### Protocol version
`InSim.pas` follows the [InSim documentation](https://www.lfs.net/programmer/insim) of LFS 0.8D: `INSIM_VERSION = 10` (LFS 0.8B and later), which `Version` asks for by default. To a program asking for an older version LFS does not send `IS_CON`, `IS_OBH`, `IS_HLV`, `IS_RIP`, `IS_REO` and `IS_PLH`. New in version 10:

- **LFS 0.7** answers with InSim 9, whose `IS_CON`, `IS_OBH` and `IS_HLV` are 4 bytes shorter: `Widen` gives them on as those of 10. `IS_AIC` came with 0.7F5, still InSim 9: for an older version the runner does not send it and logs it once (`TLfsUIProjectRunner.AiCar`).
- **Times in ms**: `IS_CON`, `IS_OBH` and `IS_HLV` have a spare word and a 4 byte `Time` (44, 28 and 20 bytes); `IS_UCO`, `IS_CSC`, `IS_RIP` and `SMALL_RTP` give ms. `TINY_GTH` is now `TINY_GTM`; the old name stays as an alias.
- **48 players**: `IS_REO` (`REO_MAX_PLAYERS`), `IS_PLH` (`PLH_MAX_PLAYERS`), `NLP_MAX_CARS`.
- **AI control**: `IS_AIC` (`CS_x` inputs), `IS_AII` and `SMALL_AII` (AI car info).
- **Setups and lights**: `IS_SET` with `ISF_SET` (`AF_ISF_SET` in `Flags`), the setup a player sends; `TINY_LCL`, the local car lights as `SMALL_LCL`.
- **Flags and fields**: `CCI_OOB` and `CCI_RETIRED`, `PIF_FLEXIBLE_STEER`, `RIFlags` in `IS_NPL` (`RIF_x`), the code page of a message in `MSOData` of `IS_MSO` (`LID_x`, `LID_CODE_PAGES`), `RaceLaps` 255 for no lap timing.

### Several connections
- A form can hold several `TLfsInSim` and `TLfsRace` (LFS accepts up to 8 InSim programs). Each has its own socket, thread and state.
- Their buttons are not apart: local programs share the 240 ClickIDs, and the same ID is the same button (seen in LFS 0.8D). `ButtonIDs` gives each its own.
- A race turns on `AF_ISF_MCI` of its InSim, and turns it off when it leaves, unless another race still uses that InSim.
- Two races on one track without a path share its learned roads file: the last to save wins.

### Writing a subscriber
A component that follows InSim descends from `TLfsInSimSubscriber` (as `TLfsRace` and `TLfsUI` do) and overrides:

- `ProcessPacket(packet)`: every packet, in the order it came;
- `BatchDone`: the end of a batch, the place for work that should run once per burst;
- `Update`: when needed.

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
| `LfsStr`, `LfsFromBytes`, `LfsBytes`, `LfsSetStr` | Between packet bytes and strings |

- The escapes: `^v` `|`, `^a` `*`, `^c` `:`, `^d` `\`, `^s` `/`, `^q` `?`, `^t` `"`, `^l` `<`, `^r` `>`, `^h` `#`, `^^` `^`.
- Never use Delphi 7's own `WideString` to `string` conversion: it uses the user's locale, not the process code page (`CP_ACP`) that the controls use.
- In Unicode Delphi an LFS text is one character per byte, so no byte is lost whatever the process code page. A letter above U+00FF there goes in an LFS code page.
- `LfsCharIn(C, Chars)` is `C in Chars` in Delphi 7 and `CharInSet` in Unicode Delphi, which would warn.

## 4. OutSim and OutGauge (LfsOut)

`TLfsOut` is the base of `TLfsOutSim` (motion, port 30000) and `TLfsOutGauge` (dashboard, port 30001). They bind a UDP port and LFS sends to it.

- `LocalAddress` is the interface they receive on, not where LFS runs: `0.0.0.0` (default) every one, `127.0.0.1` this computer only (no firewall prompt), a network card's address that card only.
- `InSim` links one to an InSim (its `Outs`): it activates and deactivates with it, so one *Connect* starts them all. Either side freed clears the link.
- Old form files still load: `Address` is read as `LocalAddress`, `Version` passed over, and links kept on the InSim (`OutSim = ...`, `OutGauge = ...`) move to these components.

### OutSim packets
- `Opts` must equal `OutSim Opts` in LFS's `cfg.txt` (hexadecimal there); it is read from it when the InSim has no `Address`.
- `Opts = 0` is the plain `OutSimPack`. Any other value picks the blocks of LFS's `docs\OutSimPack.txt`: `OSO_HEADER`, `OSO_ID`, `OSO_TIME`, `OSO_MAIN`, `OSO_INPUTS`, `OSO_DRIVE`, `OSO_DISTANCE`, `OSO_WHEELS`, `OSO_EXTRA_1` (`1ff` is all of them, 280 bytes).
- `OnPacket2` (`TLfsOutSimData`) gives every block that came, in either format; `Data.Opts` tells which. `OnPacket` (`OutSimPack`) gives time, main data and ID, also built from the blocks.
- A packet whose size does not fit `Opts` is not delivered; `OnError` tells it once, until packets fit again.
- LFS sends OutSim only for the user's own car in multiplayer (the viewed car in single player and its replays), in `VIEW_DRIVER` or `VIEW_CUSTOM`.

### OutGauge packets
`OnPacket` gives speed, RPM, gear, pedals and the rest of the dashboard.

### Followers
`Follow(Event, InSim)` hands the packets of a `TLfsOut` to other objects as well, ahead of its own events; several can share one. The first one activates it for the LFS that InSim is set for, and it is off as the last one leaves (`Unfollow`).

## 5. Race (LfsRace)

`TLfsRace` follows an InSim (`Race.InSim := InSim`) and keeps the race's state.

### Main members
| Member | What it does |
|---|---|
| `Player(ID, IsUCID)` | A player by PLID or UCID; `nil` for 0 and for a connection without a player |
| `NextReady(Slot, Player)` | Goes through the players whose position is known |
| `ViewPLID` | The car viewed in LFS |
| `Refresh`, `Reset` | Asks LFS for the state again; empties it |
| `Traces`, `UnitsPerTrace` | How many points of each car's trace are kept (a circular buffer), and the metres between them |
| `UpdateInterval` | The least ms between two updates (default 50; 0 after every batch) |
| `Track`, `TrackPath`, `TrackRoads`, `TrackBounds` | The track, see [Track](#7-track-lfstrack) |
| `RoadsFolder` | Where learned roads go. Paths come from the InSim's `FindLfsFolder` |
| `OnUpdate`, `OnViewerChange`, `OnPlayerAdd`, `OnPlayerRemove` | The events |

### Updates
- Every packet is applied as it comes. The update (player events, the views, `OnUpdate`) runs once per batch, and only after packets that change the race: `VER`, `NONE`, `RST`, `STA`, `NCN`, `NPL`, `PLL`, `CPR`, `TINY_REN`, `MCI`.
- `UpdateInterval` slows it down while packets keep coming; a timer runs the update after the last change.
- Without an InSim (packets given to `ProcessPacket`) it updates at once.
- Names and plates are stored with one extra byte, so they always end with a zero (LFS sends plates without one).

### Cars around a car
- `Radar(Info1, Info2, Radar)` adds the direction of car 2 seen from car 1: left or right up to 20 m sideways within 3 m along the car, front or back up to 20 m within 6 m sideways.
- The zones overlap, so four flags give eight directions (`right` and `front`: ahead on the right). A car within 3 m along the car is only beside it; one in front or behind is also left or right when more than 2 m sideways.
- Flags collected over several cars merge and cannot tell "front" from "front-left". For display use one direction per car: `Directions(Player)`, `Distances(Player)`, `DirectionsToStr`.

## 6. Race map (LfsRaceMap)

`TLfsRaceMap` shows a race (`Race`), and with `CanvasType` chooses its canvas: GDI+ (default), Direct2D or OpenGL. `BeginUpdate` and `EndUpdate` batch changes.

### The world on the control
- `FitToWindow` fits everything, `BoundsMargin` pixels (10) from the edges; `Zoom` is pixels per metre, `ZoomUnit` (1.1) a wheel step's factor; `TranslatePoint` puts a world position (metres) on the control, `TranslatePoint3D(Point, Z)` one at a height.
- The world holds the track, grown by `TrackPadding` percent (default 10), and the cars with `ExtendPadding` metres (250) around them. It only grows.
- `OnBuildWorld` adds the application's own positions, each with `ExtendWorldTo(P)`.

### Mouse
| Action | Does |
|---|---|
| Wheel | Zooms |
| Left drag | Pans |
| Right drag | Turns the map (a degree per 2 pixels) and tilts it (up: toward the horizon) |
| Double click | Back to tilt 0 and `Rotation`; zoom and pan kept |

Without `ZoomEnabled` the map stays fitted: no zoom and no panning.

`MouseActions` (default none) adds:

- `rmaViewOnClick`: a click on a car makes LFS view it (`SendSCC`);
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
`BackgroundColor`, `BoundsBackgroundColor`, `BoundsColor`, `BorderColor`, `BorderSize`, `BorderSides`; `TitleVisible`, `TitleFont`; `ScaleVisible`, `ScaleFont`, `ScaleLineColor`, `ScaleLineSize`; `PointRadius`, `PointFont`, `PointLineColor`, `PointColorTracking`, `PointColorMoving`, `PointColorStationary`; `ShowTraces`, `TraceLineColor`; `ShowTrack`, `TrackColor`.

## 7. Track (LfsTrack)

A track configuration has a path file, or, when it is open (such as SO7 or AU1X), its roads are learned from where cars drive.

### Track and path

- The race reads the track name from the state packet (`IS_STA.Track`, e.g. `BL1`, `AU1X`) into
  `TLfsRace.Track`.
- The path is loaded from `<folder>\data\smx\<Track>.pth` (`LoadTrack`) into `TLfsRace.TrackPath` (`TLfsTrackPath`)
  when the track comes up. The folder is `TLfsInSim.FindLfsFolder`: `LfsFolder` of the race's InSim or, when
  that is empty, the folder of the `LFS.exe` running on this computer
  (the first one found, through `QueryFullProcessImageName`, so a 64-bit LFS works from a
  32-bit program), else that of the LFS installed (`LfsInstalledExe`); nothing at design time.
- Path file formats:
  - `SRPATH` (LFS 0.8): 56 byte header (at 24 the node of the finish line, at 28, 32 and 36 those
    of the splits, -1 for none), then 44 byte nodes: `Section: Integer`,
    `X, Y, Z: Integer` (1/65536 m), `DirX, DirY, DirZ`, `OuterLeft, OuterRight`,
    `RoadLeft, RoadRight` (`Single`).
  - `LFSPTH` (older): 16 byte header (at 12 the finish line), then 40 byte nodes (the same without
    `Section`).
- `Finish`, `Splits`, and `LapCount` and `LapNodes[i]`: the nodes of a lap in driving order, from the finish
  line. A file holds other
  roads too (the pits), before or after the lap's nodes and sometimes without a gap: the lap is the
  nodes round the finish line whose last one leads straight to the first. Drag strips, skid pads and
  open configurations have none. `LapLength` is its length, `Locate(X, Y, Place)` tells where a place is
  beside it (`TLfsTrackPlace`: metres along and to the right).
- `MakeCircuit` makes a built-in circuit of 588 m instead of a file's, for an LFS whose `Peer` drives on it
  (`TLfsPeer.BuiltInCircuit`: the LFS Emulator in a test).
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
  - when leaving: track change, `RoadsFolder` change, InSim disconnect, the race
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
  polyline in one piece; Direct2D draws it segment by segment.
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

What the race map and the window over LFS ([section 14](#drawings-lfsuidrawingpas-lfsoverlaypas)) draw on. `TLfsCanvas` is the abstract base, for any `TCustomControl`; a new backend descends from it.

| Canvas | Draws with |
|---|---|
| `TLfsGdiPlusCanvas` | GDI+ into a DIB section, copied with `BitBlt` (about 3.5 times faster than `DrawImage`) |
| `TLfsD2DCanvas` | Direct2D and DirectWrite |
| `TLfsGLCanvas` | OpenGL 1.1 |

### Shared by all
- Shapes: `DrawLine`, `DrawEllipse` and `DrawRectangle` (with a pixel snap), `DrawPolyline`, `DrawRoad`, `FillStrip`, `FillPolygon` (not on OpenGL), `DrawPicture` (Direct2D only), `Clear`. Fills take an opacity, and `Opacity` is that of all that is drawn.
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
- Frames are presented at once: waiting for the display's refresh held the main thread up to 16 ms a paint.

### OpenGL (`LfsOpenGL.pas`)
- Declares the OpenGL 1.1 functions used by the canvas and the 3D view, and links `opengl32.dll` statically.
- `TLfsGLContext` is a window's context: 4x multisampled where it can, with a depth buffer of `DepthBits`. `MakeCurrent` switches only when needed, so several windows take turns.
- The unit masks floating point exceptions (x87, and SSE on Win64), as drivers raise them in their own code.
- Lines and ellipses are smoothed with a one pixel alpha ramp along their edges, whatever the driver does.
- `TLfsGLFont` keeps smoothed glyphs in textures: characters 32 to 255 in one atlas, others on first use. With `PixelSnap` a text sits on whole pixels (still labels), without it at its exact place (moving ones).

## 9. Radar (LfsRadar)

`TLfsRadar` shows the viewed car inside a ring of eight sectors, front at the top. A sector lights up while a car is in that direction.

- The colour goes by the distance of the nearest car there: `ActiveColor` right beside, fading toward `ZoneColor` at the reach (`RadarReach`, 20 m).
- Set `Race` and it updates itself. Without one, set `Distances` (metres, `RadarNoCar` for none) or `Directions`.
- Sizes: `CarWidth`, `CarLength`, `ZoneSize` (the ring), `Gap` and `SectorGap` (degrees). With `AutoFit` the drawing scales with the control, these giving the proportions of a 120 x 120 radar. `CarColor` is the car's.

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
- `FrameRate` (default 60) draws in step with the screen (`TLfsFrameTimer`) and moves the cars between LFS's packets by their speed, direction and turn rate, at most 0.3 s on from when each came (`TLfsPlayer.InfoTime`). 0 draws only with each update.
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
`Color` (the horizon and the haze), `SkyColor`, `GroundColor`, `RoadColor`, `VergeColor`, `LineColor`, `ShowNames`, `ShowTitle`, `Font`. The grass's texture holds only fine grain, as larger patches would repeat; its light and dark patches come from a noise over the world, in the vertex colours.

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

UCID 0 is the local computer, 255 every connection. A program that is no host control system should set `AF_ISF_LOCAL`: its buttons are local, and SHIFT+B hides them instead of SHIFT+I. `TLfsInSim.Host` is that flag turned round: `True` for a host control program.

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
- `TLfsUILink` follows a `TLfsUI`'s InSim and hands every packet to `OnPacket`, leaving the program's own events alone. `OnFlags` gives what its component needs of LFS (`NeededFlags`).
- `LfsExpandPlaceholders`, `LfsOwnerMethod`, `LfsFindValue`, `LfsAttr`, `LfsNewXMLDocument`, `LfsXMLBytes`, `LfsSaveXMLDocument`, `LfsFreeClickID`, `LfsFileTitle`, `LfsTempFolder` and `LfsProgramFile` are shared by the LfsUI units.

## 12. Designing layouts

Three palette components edit a `TLfsUIProject`: `TLfsUIDesigner`, `TLfsUIInspector` and `TLfsUITreeView`. Each links to it by `Project`, as data controls do to a dataset. They show the layout of its `Edited` screen, share its selection and follow every change, with no code on the form. With the project's `ReadOnly` they show and select, but change nothing; the program's own code still can.

```pascal
// Views over a project on a form (or set at design time)
LfsUIDesigner1.Project := LfsUIProject1;
LfsUIInspector1.Project := LfsUIProject1;
LfsUITreeView1.Project := LfsUIProject1;
LfsUIProject1.LfsUI := LfsUI1;  // runs the screens in LFS while LfsUI1's InSim is connected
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
- **Border**: `LfsPaintFrame` (`LfsUILayout`) draws the designer's, the inspector's and the script editor's line as the theme has it round lists and trees.
- **Colours**: `SurfaceColor`, `ScreenColor`, `ScreenBorderColor`, `GridColor`, `SelectionColor`, `GroupColor`, `GuideColor`.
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

- `Capture(UI)` takes them again from the LFS on this computer: it shows every character in a sheet of buttons for about a second and copies the window with and without them. What covers the sheet is missing, so capture in the car or spectating, not in a menu.
- `OnCaptured(Sender, Error, Accept)` tells the result; `Accept` false brings the old letters back.
- `SaveToFile` writes `LfsLetters.dat`, `SaveToResFile` `LfsLetters.res`. Programs built afterwards have them.
- `LfsTextAdvances` holds LFS's advance of each character. Without the letters the surface uses Bahnschrift or bold Arial.
- Each letter is resampled once per size it is drawn at, up to 64 sizes.

## 13. Project (TLfsUIProject)

`TLfsUIProject` shows layouts as in-game screens, to each connection on its own, through a `TLfsUI`: menus that lead to one another, and overlays such as a HUD. The program, or a script, fills in the values.

### Screens (`TLfsUIScreen`)
- `Kind`: `skMenu` (one at a time; another goes over it, and `Back` returns) or `skOverlay` (stays on with the menus).
- `Command` is the chat command that shows it. `AutoShow` shows it on connecting and to everyone who joins.
- `OverlayMove`, `0,8`, shows the overlays that far to the right and down, up to the screen's edges (`Render`): for projects that run at once and have their HUDs at the same place. It is not saved.
- Its layout is the project's own, or a `.lfsui` file (`FileName`, `Reload`); `Source` gives it.
- `Screens.Find`, `FindCommand`, `AddNamed(Base)` (a free name), `AddLayoutFile(FileName)`; `CommandText(Command)` is the command as typed in LFS.

### Sessions (`TLfsUISession`)
One per connection: `Session(UCID)`, `Find(UCID)`, `Sessions[]`; `OnSessionStart`, `OnSessionEnd`, and `OnShow`, `OnHide` for its screens.

- `Show(Name)`, `Hide(Name)`, `Back`, `Close` (every menu), `Showing(Name)`, `Menu`, `UserName`, `PlayerName`, `Data`, `Tag`.
- The component's own `Show(UCID, Name)`, `Hide` and `Close` take 255 for every session.

### Values
- A `{name}` is looked up in the session's `Values`, then the component's, then `{user}` and `{player}`, then `OnPlaceholder`. One that nobody gives stays as written.
- A changed value sends only the texts it changed. Between a session's `BeginUpdate` and `EndUpdate` changes go out once.
- `Update` sends what changed, `Refresh` everything.

### Actions
`onclick` and `ontype` hold actions separated by `;`, run in order:

| Action | Does |
|---|---|
| `goto:Name`, `back`, `close` | Shows a screen, goes back, closes the menus |
| `overlay:Name` | Switches an overlay |
| `set:name=value`, `set:name` | Sets a value, or the text typed |
| any other name | A published method of the owner, or a script's function |

Then `OnClick(Session, Button, CFlags)` or `OnType(Session, Button, Text)` runs. What the actions change is sent once, at the end.

### Commands
A chat line starting with the InSim's `Prefix`, or `/i` in LFS, then a screen's `Command`, shows it to the connection that typed it. `OnCommand(Session, Command, Params, Handled)` comes first, for other commands too.

### Connections
- On connecting the sessions show everything again. A connection that leaves ends its session.
- SHIFT+B or SHIFT+I takes a session's buttons away, and nothing is sent to it until it asks for them.
- A disconnect ends every session, this computer's too, so a reconnect starts as the first time: the `AutoShow` screens, `OnSessionStart`.
- With `AF_ISF_LOCAL` there is one session, 0: this computer's screen. Without it (`TLfsInSim.Host`) every connection has one.
- With `Host` the runner asks for the server (`TINY_ISM`): it logs whose host this LFS is, or an error when it is only a guest, as other players cannot be reached then.
- On a server this computer is one connection among the others. Which one is learned from a `/i` command or a prefix line, which LFS gives only to programs of the computer they were typed on, or from a connection that is not remote: the host (0) counts only while there is no other. Until then ucid 0 has no names.
- `SessionUCID(UCID)` is the session of a connection as LFS numbers it: 0 for this computer's, -1 for one that cannot be reached (`Reaches`).

### Checks
- `Check(Screen)` runs when a screen is shown: every action must resolve, else `ELfsUIProject` (`ELfsUI` for a method).
- Screens shown together need ClickIDs of their own; showing one that clashes raises `ELfsUIProject` and changes nothing. Menus replace each other and may share theirs.
- An error while handling a packet goes to the application's handler, and the next packets are still handled.

### The project file (`.lfsproj`)
- `<project>` with a `<value name="" value=""/>` per value, a `<screen name="" kind="menu|overlay" command="" autoshow="1">` per screen holding its `<ui>` layout, a `<script>` and a `<test>` (CDATA), then `<debug>`.
- `<debug>` holds a `<script>` and a `<test>`, each with a `<breakpoint line="" enabled="0" condition=""/>` per breakpoint (`enabled` only when off, `condition` only when it has one) and a `<watch expression=""/>` per watch. None: no `<debug>`.
- A file is written by `LfsWriteFile` (`LfsTypes`): beside the old one first, then in its place, so it is whole at any moment. `SaveToFile` keeps the old one as its `Backup`, when that is given.
- `SaveCopy`, `LoadCopy`: a copy that leaves `FileName` and `Modified` alone, read again as the project of its file. `AsXML` is the file's text.
- `LoadFromFile`, `SaveToFile`, `LoadFromXML`, `Clear`; `FileName` is the file last loaded or saved; `ProjectFile` names one to read at run time.
- `ScriptMarks` and `TestMarks` (`TLfsUIDebugMarks`) are the breakpoints and watches of the two, for an editor.
- `Script` and `Test` are only kept here; `TLfsUIProjectRunner` runs the one, `TLfsUIProjectTest` the other.
- `GetPlaceholders(Names)` and `GetActionSuggestions(Typed, Items)` list what an editor offers; `ActionMethod(Actions)` is the function an element's actions call; `RenameReferences(Kind, Name, NewName, Count)` renames or counts what elements name.
- At design time a double click on the component opens its list of screens.

### Taking part (`TLfsUIProjectHook`)
A component that is called ahead of the project's events: `ProjectConnected`, `ProjectDisconnected`, `SessionStart`, `SessionEnd`, `Renamed`, `ScreenShown`, `Pressed`, `Command`, `Placeholder`, and `Method` for names that are no action (`TakesMethods`). A project has one at most.

## 14. Project runner (TLfsUIProjectRunner)

`TLfsUIProjectRunner` runs a project's screens with its JavaScript script. LfsUI Studio and LfsUI Runner use it. The script's API is [LfsJsApi.md](LfsJsApi.md); this is how the runner gives it.

### Main members
| Member | What it does |
|---|---|
| `Project` | The `TLfsUIProject` it runs, through its `TLfsUI` and InSim |
| `Race` | The form's `TLfsRace` that answers the script's race functions; without one they throw |
| `Database` | The form's `TLfsDatabase` for `dbQuery` and `dbExec`; without one they throw |
| `OutGauge`, `OutSim` | The form's `TLfsOutGauge` for `onGauges` and `TLfsOutSim` for `onPhysics`, each active only while a script that has the event runs; their `OnPacket` stay the form's (`Follow`). Several runners can share them |
| `Connect`, `Disconnect`, `Connected`, `Running` | The run. `Connect` tells where it connects to when that is not this computer's LFS, and what to look at when nothing answers |
| `OpenProject(FileName)` | Reads the project from its file, and while connected runs it again; a file that cannot be read is logged |
| `Reload` | Loads the script again after the project changed, and shows the `AutoShow` screens again |
| `ScriptChanged` | The project's script is another than the one loaded; not before LFS answered the connection, when none is |
| `Shared` | The `TLfsUIShared` the script meets other projects' in: one of its own, or the one several runners are given |
| `DataPath` | The folder of the script's data instead of the one named as the InSim's `DataName` in `<project>.data`; `''`, the default, for that one. Images and layouts that one has not come from `<project>.data` (`GivenFolder`) |
| `AddFunctions(Engine)`, `HostCall` | The script's functions for another script than the project's (a test's) |
| `OnLog(Sender, Text, Kind)` | Every event of the run. `Kind` (`TLfsLogKind`): `lkPlain`, `lkError`, or `lkPassed`, the total of a test that passed |
| `OnScriptLog` | Only the script's own lines: its `log`, its loading, its errors, its pauses |
| `OnChange` | Connected or not, a script loaded or not, paused or going on |

### When the script runs
- It loads when the project connects, whoever activated the InSim, and unloads after a disconnect ended the sessions, so `onSessionEnd` comes for each.
- Names in the actions call the script's functions. Events call their `on` functions, when the script has them.
- A call running longer than a second is stopped, as it runs on the main thread.
- An error in an `async` function, or a rejected promise nobody handles, is logged as that of the event it ran in: the call gives its result, and `FExec.Error` is set all the same.

### `setTimeout` and `setInterval`
- The functions stay in the script, by their number: `ScriptTimersCode`, JavaScript of the program's own, makes the four functions and `__timerDue`, which runs one.
- The runner keeps when each is due (`FScriptTimers`, the next one first; at the same time as they were started) by `LfsClockTicks`, so a test's `fastClock` holds for them.
- One `TLfsTimer` (`FDueTimer`) waits for the first of them. `ScriptTimersDue` runs all that are due, each a call of its own.
- During a call of the script, one paused in the debugger too, none runs: `AfterCalls` waits for them anew.
- An interval keeps its times. One it has missed is left out: the next is a whole one from now.
- `UnloadScript` forgets them all. In a test's own engine the functions are errors.

### Race events
| Event | From |
|---|---|
| `onPlayerJoin` | `IS_NPL`, not a join request. `inRace` when it answers the race's `TINY_NPL` at connect or that of `Reload`; the answers after a race start are told only for a car the script does not know. The same packet again while no race runs is not told: LFS sends the AI cars twice as single player opens |
| `onPlayerLeave`, `onLap`, `onSplit`, `onPenalty`, `onCarReset` | `IS_PLL`, `IS_LAP`, `IS_SPX`, `IS_PEN`, `IS_CRS`; `onPlayerLeave` for every car at `TINY_CLR` (`/clear`), for which LFS sends no `IS_PLL` |
| `onTrack` | `IS_STA`, when its track is another than the script was told; as the script loads `TLfsRace.TrackNow`, `''` until LFS has told it in this connection |
| `onPlayerRename` | `IS_CPR` with another name than before (`TLfsUIProjectHook.Renamed`); LFS sends it for a number plate too |
| `onPitLane`, `onPit`, `onPitEnd` | `IS_PLA`, `IS_PIT`, `IS_PSF` |
| `onFinish`, `onResult`, `onRaceEnd` | `IS_FIN`, `IS_RES` (not an answer to a request), `TINY_REN` |
| `onPhysics` | OutSim with every block (`OSO_ALL`), in degrees and km/h (`PhysicsJson`), and the race's `ViewPLID`, as OutSim does not tell the car; a block LFS does not send is left out |
| `onAiInfo`, `aiControl` | `IS_AII`, asked for by `CS_REPEAT_AI_INFO`; `IS_AIC` with one input a call (`LfsUIAiControls`), or with those of an object; for the AI cars of `FCars` |
| `trackPath`, `trackPosition` | `TLfsRace.TrackPath`: its nodes, and `Locate` |
| `onJoinRequest` | `IS_NPL` with `NumP` 0. `NeededFlags` asks for `AF_ISF_REQ_JOIN` when the script's text names the event. `JoinRequested` answers every request, and lets in when no script says `false` |
| `viewCar`, `viewedCar` | `SendSCC` with a camera of `LfsUIViewNames`; the race's `ViewPLID` |
| `setCamera` | `SendFreeCamera`; `viewCar` and the end of the script send `SendCarCamera` after it (`FFreeCamera`) |
| `moveCar` | `SendMoveCar`, for a car of `FPlayers` |
| `setLights` | `SendLights` with the bulbs of `LfsUIBulbs`; a layout's for its three kinds of lights. `OCO_LIGHTS_RESET` when the script ends, which LFS takes with a known `Index` only |
| `placeObject`, `removeObject` | `SendObjects` (`IS_AXM`), those of one call of the script together (`SendPutting`), of a kind of `LfsUIObjectKinds`. LFS takes an object away for the bytes it was put with, which `FObjects` keeps; all go as the script unloads, and are forgotten at `TINY_AXC`. The InSim waits a moment before it disconnects, as LFS drops the packets of them it has not come to |
| `loadLayout` | `LfsUILayoutRead` of a `.lyt` in the data folder, else in `data\layout` of LFS's folder, but on the built-in circuit of a test. The kinds of a file before 0.8 (small revision under 9) are turned into those of today (`OldKinds`) |
| `dbQueryFile` | A `TLfsDatabase` in memory for the call, which attaches the file (`query_only`): not `Database`, so the script's SQL still reaches no file |
| `draw`, `removeDrawing` | `TLfsUIDrawings` ([below](#drawings-lfsuidrawingpas-lfsoverlaypas)) |
| `onSetup` | `IS_SET` (`AF_ISF_SET`), its bytes in hexadecimal |
| `onChat` | `IS_MSO` of a user (`MSO_USER`), its text by `LfsChatText`, unless it is a command (`TLfsUIProject.IsCommandLine`); the name from `ConnectionName`, as LFS numbers it |
| `onProjectMessage`, `onShared` | `TLfsUIShared` (below) |
| `webRequest`, `onWebAnswer` | `TLfsWeb` ([below](#web-requests-lfsweb)); in a test `OnWebRequest` and `WebAnswer` of the runner |
| `onPacket` | Every packet but `UntoldPackets`, by `ISP_NAMES`, ahead of its event (`TellPacket`). Nothing is worked out for a script without it |
| `sendPacket` | `TLfsInSim.Send`, after a look at `TakenPackets`: what LFS takes, and in which size. `IS_ISI` and `TINY_CLOSE` are refused. `OnSent` gives a test what was sent; `LfsUIPacketBytes` reads the bytes, a test's `packet` too |
| `onGauges` | OutGauge, not InSim: asked for over InSim (`SMALL_SSG`) LFS would send the car positions over UDP too |
| `onContact` | `IS_CON` (`AF_ISF_CON`), with each car's approach speed (`LfsContactApproach`) |
| `onObjectHit`, `onHotlapViolation` | `IS_OBH` (`AF_ISF_OBH`), `IS_HLV` (`AF_ISF_HLV`); the hit object's number is the one of `FObjects` with its place and kind |
| `onRaceStart` | `IS_RST`, not an answer to a request; its length through `LfsRaceLength` |
| `carDetails`, `ai` | The last `IS_NPL` of the car (`FCars`) |
| `playerName`, `userName` | `IS_NCN`; a new player name `IS_CPR`, which the session and its buttons take at once (`TLfsUIProject.NewNames`), `TLfsRace` for the connection's own car, not its AI drivers (`TLfsPlayer.AI`) |
| `isAdmin` | `IS_NCN`'s `Admin`. LFS sends no word of a change: once a script asks, `TINY_NCN` goes out every `AdminSeconds` |
| `playerLanguage` | `IS_NCI`, asked for as LFS tells that it hosts a server (`TINY_NCI`; an error on its screen else) and sent by LFS after each new `IS_NCN`; its number by `LfsLanguages` (`LfsInSim`), kept in the project (`TLfsUISession.Language`) |
| `isHost` | `TLfsInSim.Host`, and no `IS_ISM` that told of a guest (`TLfsUIServer`) |
| `onCarFlag` | The bits of `CompCar.Info` that changed (`LfsUICarFlags`), ahead of `onCarUpdate`; `lights` are `ShowLights` by `LfsUILightNames` |
| `onCarUpdate` | Each car of an `IS_MCI` (`AF_ISF_MCI`), its angles through `LfsHeadingDegrees`, and its `Node` |

- Car updates come at the InSim's `UpdateRate`, or as the script asks with `setCarUpdateInterval`. The whole program then gets them at that rate; the runner sets it back when the script unloads.
- `Reload` asks for the players (`TINY_NPL`) after it: the script gets each car as at connect, and knows it (`FPlayers`).
- The AI cars a script took from their drivers (`FAiTaken`) are let go when it unloads (`ReleaseAiCars`: `CS_STOP_CONTROL`, no more `IS_AII`). While the InSim disconnects LFS still takes that.
- Every ucid a script sees is a session's (`SessionUCID`): with `AF_ISF_LOCAL` this computer is 0, any other connection -1, which the functions ignore.
- `sendMessage` is `IS_MTC` in host mode while LFS hosts a server, else `IS_MSL`: LFS refuses `IS_MTC` in single player and from guests.

### Data
- `saveData` and `loadData` keep texts in UTF-8 in `<name>.json` of that folder (`LfsFileText` also reads the LFS text of older files), written by `LfsWriteFile`, so a program that ends meanwhile keeps the last one.
- The database is `data.db` in the same folder when the `TLfsDatabase` has no `FileName`; it follows the project. Its SQL is restricted, and a transaction left open is rolled back when the script unloads. `ScriptDatabase` gives it to the program.
- Texts reach the script in Unicode, with LFS's colour codes and escapes, and go back in LFS's code pages.

### Settings (`LfsUISettings.pas`)
- `TLfsUISettings` finds the constants a script marks (`// setting:`), each a `TLfsUISetting` with its `Title`, `Kind`, `Choices`, `Range` and `Own` value; what is written wrong is in `Problems`, with its line.
- `// web: discord.com` behind a constant that is `false` makes it a switch with a `Host`: the address that it allows. `true` in the project is a problem, but for a test's (`MayAllow`), which gives the constants its own values.
- `Load` and `Save` have the values chosen in `settings.ini` of the data folder (`LfsUISettingsFile`, `LfsUIDataFolder`), only those that are not the script's own.
- `Applied` is the script with them, line for line the same (`LfsUISetConstant`, which a test's `settings` uses too). The runner loads that (`ScriptAsSet`); `Project.Script` stays as it is.
- LfsUI Studio and LfsUI Runner have one dialog for them (`EditSettings` of `LfsUIStudio_Settings`): the studio for the script in its editor, the runner for `TLfsUIProjectRun.Settings`. The script is loaded again after it.
- `TLfsUIProjectRun.SettingCount` and `ChosenCount` (those with another value than the script's) are kept, and counted again after its file was read again (`Reload`, `Connect`, another `FileName`).

### Web requests (`LfsWeb`)
- `TLfsWeb.Send` makes a request over WinHTTP, loaded when first used. Each runs on a thread of its own, 4 at a time (`AtOnce`); the next ones wait, up to `LfsWebWaitingMax`.
- A thread only posts a message when it is done; `OnAnswer` comes on the main thread, in the window of `LfsNewWindow`.
- `Forget` (the script unloads) lets go of what is on its way: its thread frees it when it is done, so nothing is waited for.
- `LfsWebHost` takes an address apart itself, and takes none with a name before an `@`, a `\`, a space or letters beyond ASCII: what looks like the host allowed is the host asked.
- No cookies, no Windows logon, redirects not followed (`OPTION_DISABLE_FEATURE`); a certificate that is not trusted ends the request.
- `TLfsUIProjectRunner.ScriptWebRequest` compares the host with `FWebHosts`, the addresses of the settings. Its log and `TLfsUISettings.Chosen` tell the host of an address alone, as the rest can be a secret.

### Drawings (`LfsUIDrawing.pas`, `LfsOverlay.pas`)
- `TLfsUIDrawings` holds a project's drawings (`TLfsUIProjectRunner.Drawings`), read and checked as `draw` is called, and paints them on any `TLfsCanvas` as large as LFS's picture. `Json` gives them to a test's `drawings`.
- An image's file is read as it is painted first (`Picture`), so a test needs none; `OnProblem` tells of one that cannot be.
- `TLfsUIDrawingsOverlay` paints every project's drawings, and while `Moving` (`/i run move`, `TLfsUIShared.MoveCommand`) takes the mouse (`TakesMouse`) and draws a frame round each group: the names up to a dot.
- A group's `TLfsUIDrawingPlace` is what the user changed, `DX`, `DY` and `Size`, a line `dial=12.5,-3,1.25` in `drawings.ini` of the data folder. Not in `settings.ini`, which `TLfsUISettings.Save` writes whole.
- `TLfsOverlay` is one window for all projects of a `TLfsUIShared`, made at the first `draw` over an LFS on this computer. It is there until the last script that drew ends, and hidden (`Empty`) while there is nothing to draw: a script can take its drawings away and draw them anew each time. With the LFS Emulator, or LFS on another computer, there is none.
- Every 15 ms it takes the place and size of LFS's window (class `LFS`) and lies right above it, not topmost. Changes since the last time are drawn once.
- It is layered, transparent for the mouse and never active; Windows' frame is extended over all of it, so what Direct2D leaves out is see-through. One unit is a pixel (96 dpi) whatever Windows' scale is.
- `Allowed` follows `IS_STA` (in the game, 2D display and buttons shown), asked for when the window comes; `Hidden` Shift+B (`BFN_USER_CLEAR`; without buttons `BFN_REQUEST` each time). Every project gets both packets: the first one that drew passes them on (`TellsOverlay`).

### Other projects (`TLfsUIShared`)
- It keeps the values projects share and what they tell each other, as JSON (`TLfsJs.HostJson`): every project has an engine of its own.
- The others are told by a timer (`Deliver`), when the call that said it has ended. So no script runs inside another's, and two that answer each other for ever leave the program running.
- The camera and the start lights are given back to LFS by the script that had them last (`FCameraBy`, `FLightsBy`).
- A value goes with the project that set it (`DropValues`), as its InSim disconnects; not as its script is loaded again.
- `OnTold` gives a test what its project tells; a test's own messages have no runner (`From` nil).

### Implementation
- The tables `HostFunctions` and `ScriptEvents` hold every function's and event's name and parameters. `HostCall` runs the host functions by id (`THostId`).
- `LfsUIScriptNames`, `LfsUIScriptSignatures` and `LfsUIScriptHelp` give those tables to an editor, `LfsUIScriptEvents` and `LfsUIEventCode` an event's code; `LfsUIScriptCheck(Source)` compiles a script and returns its error.
- `LfsUIProjectTemplate` is a new project's text: a demo menu, an About menu, a Hud overlay with a clock, `LfsUIScriptTemplate` (a script with every event) and a test of them.

### Several projects (`TLfsUIMultiProjectRunner`)
Runs several projects over one `TLfsInSim`. Its `InSim`, `Race`, `OutGauge` and `OutSim` are the program's, one each, which it shares with all of them. Each project has its own `TLfsUIProject`, `TLfsUIProjectRunner` and `TLfsDatabase`.

| Member | What it does |
|---|---|
| `Projects` | The projects, a collection for the Object Inspector and for code: `FileName` (from the program's folder), `OverlayMove`, and `Enabled`: off it does not run. In code `Title`, `Project` and `Runner` too, `nil` until it is read; `Find(FileName)`, `Running` |
| `Add(FileName, OverlayMove)` | Adds a project and reads it; one that cannot be read is logged and not added |
| `AddLine(Line)`, `AddList(FileName)`, `SaveList(FileName)` | A line of a list, the projects of a `.lfsrun` file, read by `ReadProjects` or `Connect`; the list written |
| `InSim.DataName` | Goes to every project's InSim as it is read, and to `Settings`. Choose the server before the projects |
| `Waiting`, `RetryInterval` | Connect was called and there is no LFS, or its connection was lost: it looks for one every so many ms (5000), until `Disconnect` |
| `Command(Text, UCID)` | What stands behind `/i run`: lists the projects, switches one, or begins and ends the moving of the drawings |
| `OnChange` | Other projects, one begins or ends to run, or the connection |
| `Connect`, `Disconnect`, `Connected`, `Reload` | As the runner's, for all of them. `Connect` reads those that are not read yet, and connects with none switched on too. Until `Connect` it takes no part in what others, such as a runner of one project, do with the InSim |
| `OnLog`, `OnScriptLog` | As the runner's, each line after its project's name |

It is a `TLfsPeer`: every project has a `TLfsInSim` that connects to it instead of LFS, and it stands between them and `InSim`.

- **Buttons**: the projects' InSims share one `TLfsButtonIDs`. `IS_BTC` and `IS_BTT` go to the project whose button it is.
- **Car updates**: `SMALL_NLI` is kept for each project and the shortest interval sent on. An `IS_MCI` goes to a project when its own interval has passed.
- **Join requests** go to the projects that asked for them. LFS is answered when one says no, or when all said yes (`JoinAnswered`).
- **Requests** get a `ReqI` of its own (`FRequests`), so that an answer goes only to the project that asked. Answers to others, such as `Race`, go to all.
- **Everything else** goes to all, one packet at a time, after `Race` had it.
- A project added or switched on while connected, or given another file, runs at once (`IS_VER` is kept for it); while it waits for LFS it is read, and runs with the others. One that is freed ends, and its buttons are deleted (`Closed`).
- When `InSim` is freed the run ends, and no longer waits for LFS.
- **Working together**: the runners have one `TLfsUIShared`.
- One of a kind in LFS (the camera, the start lights) follows the project that set it last; an AI car stays with the first one that drives it (`TLfsUIShared.FAiDrivers`). A player has one menu open (`TLfsUIShared.MenuShown`).
- **`/i run move`** is `TLfsUIShared.MoveCommand`, its answers too. A `TLfsUIProjectRunner` that runs alone (LfsUI Studio's) takes it itself, before the script, also while that is paused; any other `/i run` is the script's there.
- **`/i run`** (`CommandTyped`) does not reach the projects. Without host mode the one who typed it is 0, also as a guest of a server. On a server LFS is asked for the connections first (`AdminRequest`): it sends no word when one becomes an admin.
- **HUDs over each other** (`TellOverlaps`) are found from the overlays shown at start (`TLfsUIProject.StartOverlays`), once a run and as one is switched on.
- **Trying again** (`Lost`, `Retry`): `TLfsInSim.LookForLfs` tells whether there is an LFS, without an error. A connection that LFS ended before its `IS_VER` is tried again after a minute.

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
- `RunFile(Source, FileName)` runs a file's code so. An error in one of its functions names the file too: `message (kit.js line 42) (line 3)`, the last line the script's.
- Debugging: `StartDebugging`, `SetBreakpoints`, `OnPause`, and while paused `FrameCount`, `FrameName`, `FrameLine`, `GetVariables`, `GetGlobals`, `Evaluate`, `GetMembers`. A call while paused fails.

### The debugger (`TLfsJsDebugger`, `LfsJsDebugger.pas`)
What a program with windows debugs a script with. It keeps its settings while the engines (`Engine`) come and go. The runner has one for the project's script, `TLfsUIProjectTest` one for the test.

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

### Static checks (`LfsUILint`)
`LfsUILintProject(Source, Findings)` checks a project's text without running it, for *Check* of LfsUI Studio and `check=1` of LfsUI Runner Console. [AGENT.md](../Demos/LfsUIStudio/AGENT.md#static-checks) lists what it looks at.

- The checks are `lintProject` in `LfsUILint.js`, there only. `LfsUILint.rc` makes the resource `LfsUILint.res` of it, linked by the unit; an engine of its own runs it, made at the first check.
- After a change to `LfsUILint.js` run `Demos\LfsUIStudio\build.ps1`: it compiles the resource first. The `.res` is in git.
- It gets the names of a script's events from the runner (`LfsUIScriptEvents`), so a new event needs nothing here.
- A `TLfsUIFinding` has the line in the file, and the place to go to: a line of the script or the test, or a screen and its element.
- A check of one project costs 15 to 60 ms.

### Calling DLLs (`LfsCInterop`)
What `LfsJs` and `LfsSqlite` share: `LfsDllBind` loads a DLL beside the program and binds its functions by name, `LfsMaskFloats` handles the floating point setting, and `TLfsCValue` with `LfsToCValue` and `LfsFromCValue` the values.

## 16. Script editor (TLfsUIScriptEdit)

A JavaScript editor on Scintilla, from `LfsScriptEdit.dll`. Without the DLL, and at design time, it is an empty box (`Available`, `LoadError`).

- **Text**: `Text`, `Lines`, `Modified`, `SelStart`, `SelLength`, `SelText`, `ReadOnly`, `OnChange`. `ReplaceText` changes it all as one undo step, `AppendText` adds at its end. `GetDeclarations` lists what the script's top level declares, with the lines.
- **Editing**: `ReplaceAll`, `ReplaceSelText`, `ToggleComment`, each one undo step.
- **Renaming**: `NameAtCaret`, `RenameName` (by the scopes *Go to a definition* knows, in `${...}` too; `{ lap }` becomes `{ lap: newName }`); `LiteralAtCaret`, `RenameLiterals` for strings that are arguments of given calls (`show/1`).
- **Problems**: `AddProblem`, `ClearProblems` underline lines (two indicators, which move with the text); their texts are the mouse's tip when there is no value.
- **Marks over the scroll bar**: the problems and `ErrorLine`, at their place in the whole text (`UpdateScrollMarks`). They are a window of their own beside the editor's, cut to their shape (`TLfsUIScrollMarks`): Windows draws the bar around it, and the mouse goes through.
- **Help**: `Help` (`name=text`) is shown beside the completion list (`WMListTip`, posted: Scintilla tells the choice before the list is on the screen). Not while a call tip is shown, which has the signature only. It goes when the list is no longer there, which Scintilla does not always tell.
- **Commands**: `EditCommand` and `CanEditCommand` (undo, redo, clipboard, delete, select all), `ClearUndo`, `FindText`, `GotoLine`, `FoldAll(Expand)`. Editing keys stay the editor's, not the form's shortcuts.
- **Colours**: `SyntaxHighlight` per kind (`Keyword`, `Strings`, `Comment`, `Number`, `Name`); `Names` are the words of the host.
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
Ctrl+click goes to a name's declaration; with Ctrl held it shows as a link. `ScriptTokens` splits the text and `JsDefinition` resolves the name by the blocks around it. After a dot it is the first key, method or property set of that name.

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

### The C API (`External\Sqlite\LfsSqlite.c`)
`lfs_db_open`, `lfs_db_close`, `lfs_db_run`, `lfs_db_rows` (JSON), `lfs_db_each` (a callback per row), `lfs_db_changes`, `lfs_db_last_id`, `lfs_db_in_transaction`, `lfs_db_restrict`, `lfs_db_error`. It uses nothing of the JavaScript engine, so a program with databases and no scripts ships `LfsSqlite.dll` alone.

## 18. LfsUI Studio

In `Demos\LfsUIStudio`. Its form files link the components above; the studio adds windows, files and settings.

| Unit | Holds |
|---|---|
| `LfsUIStudio_frmMain` | The main window: script editor, debug panes, messages, files, the run; `TfrmPart`, the base of the designer and the side windows, and `TfrmSide`, of the side windows |
| `LfsUIStudio_frmDesigner` | The screen designer, a form inside the main window |
| `LfsUIStudio_frmRaceMap` | The race map, on the race the script asks |
| `LfsUIStudio_frmValues`, `LfsUIStudio_frmOptions`, `LfsUIStudio_frmAlign`, `LfsUIStudio_frmAbout` | The Values, Options, Align and About dialogs. About is LfsUI Runner's too: each `.dpr` creates it. `FormCreate` fills the places `{program}`, `{version}` and `{copyright}` in its captions (the last two from the version resource). Its logo is a JPEG in the form file (`imgLogo`, read by `jpeg`) |
| `LfsUIStudio_StartPage` | The page shown without a project, in three looks; their logos are `LfsUIStudioStripe.bmp`, `LfsUIStudioBand.bmp` and `LfsUIStudioLight.bmp`, resources (`LfsUIStudioStart.rc`, by `build.ps1`) |
| `LfsUIStudio_Events` | `ChooseEvent`: the dialog of *Insert event* |
| `LfsUIStudio_Assistant` | *AI assistant*: the assistants known, those installed, the one chosen started on the project |
| `LfsUIStudio_Tools` | The studio's functions as tools of an AI assistant: an MCP server on a named pipe, and the bridge to it |
| `LfsUIStudio_Recovery` | `TRecovery`: the changes not saved, kept for a studio that ends without a word |
| `LfsUIStudio_Update` | `TUpdater`: GitHub's latest release (`TLfsWeb`) compared with the program's version, its setup downloaded into `%TEMP%` (its size checked), and started as the main window is freed |
| `LfsUIStudio_Common` | What the studio's units, or its window and LfsUI Runner's, share: captions, a value of the program's version info, an address opened (`OpenLink`), questions, another name asked for, the log list, the rows of a list view (`SetRow`), the folder of new projects, the help file opened at a page or a section of it (`OpenHelp`) |
| `LfsUIStudio_Navigator` | The list of sections and functions on the script's tool bar: a `TComboBox` of its own class, by the unit's place after `StdCtrls` in the form's `uses` |
| `FlatLook_Ui` | The flat look of menus, tool bars, lists, status bars and panels' borders |

### Main window
- Every command is an action; `ActionList1Update` decides them all.
- Without a project the start page replaces the editor: the logo, the actions, the recent projects with the date of their files, examples (`MakeStartPage` names them; only those that are there) and links to the help.
- It has three looks (`TStartPage.Look`, chosen in Options): `slStripe`, a dark stripe at the left with the actions as buttons, the rest centred beside it; `slBand`, a dark band across the top with the actions as cards over its edge; `slLight`, the same without a dark part.
- `ArrangeStripe` and `ArrangeCards` place the items, the latter by the measures of the look (`CardLooks`); the rest is shared.
- `PaintGround` calculates the dark part's shades for its size (`Grounds`); the logo is blended over them. A low window has fewer examples or none, the stripe then no title; a narrow one has no images on the cards. A file on another computer has no date: one that is off would hold the page up.
- The project's test has an editor of its own, `edTest`, in the script editor's place. `actViewTest` switches by `ShowTest`, `FTestShown` holds which it is. `Editor` is the one shown: Find, Format, the zoom, the breakpoints and the watches go to it (`ShowTest` takes the zoom along). `ToolBar2` over them has the commands on their text, which are not in the main menu: their keys are the actions'. `pmEditor`, the editors' popup menu, has those for the caret's line or word; Scintilla moves the caret to a right click outside the selection.
- `cbNavigator` lists the `// ---- Name` comments and `GetDeclarations`' functions of its `Editor` (`ListNow`, `ListSoon` after a change), follows `OnCaretChange` and goes by `GotoLine(Line, true)`. `ToolBar2` has `Wrapable` off: as it wraps, the VCL puts a control before the buttons.
- A `TCode` holds what belongs to the script or to the test: its editor, text, breakpoints and watches, debugger. `FCodes` has the two, `Shown` is the one shown, `CodeOf` an editor's. While one is debugged the other cannot be shown (`MayShow`), so the editor shown is always the one that can be paused. *Run test* leaves what is shown, also when something does not compile (`Show` of `Compiles`).
- A script message's line brings its editor; an error that ended a test (`TestError`) brings the test.
- Before a project is closed the script is checked. With errors: discard the changes, ignore, or continue editing. Then comes the question to save.
- The messages list (`MakeLogList`, `AddLogLine`) follows its end unless scrolled away. Errors are red, a passed test's total is green.
- Its popup menu copies a message (`CopyLogLine`) and clears the list; LfsUI Runner's log has the same. In LfsUI Studio a double click on an error goes to the line it names (`lbMessagesDblClick`): in the test for its own code (`LfsUITestEndsCheck`, or it does not compile), else in the script.

- *Check* (`actCheck`) compiles the script and the test (`CheckText`) and logs each finding of the linter with its number as the line's `Tag` (`LogLineTag`); `GotoFinding` goes to its line, or to its screen and element. It is on when the project's content (`CheckedContent`) is another than at the last check or as it was opened.

- After a change `FCheckTimer` (1 s without another) has the linter look too (`CheckTimer`, `Lint`): marks in both editors and `FProblems` for the status bar, nothing in the messages and no change to *Check*. It costs 15 to 60 ms. Not in a test nor in a drag.
- Renaming goes through `RenameUses`: the elements, and the strings of `ScreenCalls` and `ValueCalls` in the script and the test. A screen's in the inspector is asked about by a posted message (`WMRenamed`), a value's comes from the Values dialog.
- *Find* and *Replace* are two dialogs of the VCL, one open at a time (`FSearch`, `OpenSearch`).

### The project's file
- `Save` keeps the file before it as `.bak`. `NoteDisk` keeps the bytes read or written, `ChangedOnDisk` compares them: at the program's activation (`WMCheckDisk`, posted, not over a dialog or in a test) and before a save.
- A change starts `FRecoveryTimer` (10 s), which has `TRecovery` keep a copy of the project and its file's name in `%LOCALAPPDATA%\LfsUI Studio\Recovery`. Saving, closing or giving up the changes removes it.
- Each studio holds a mutex named after its copy, so a copy without one is lost: `RecoverLost` offers those at start, once the window is there.

### The screen designer
- A handler's drop-down has the script's functions first (`GetHandlers`: no events, those ending in `Click` or `Typed` ahead). Its double click goes to the function, or makes it (`InspectorHandler`, `OpenHandler`).
- `TfrmDesigner` is a borderless form whose parent is the main form's `Panel1`. `ShowDesigner` shows it or `pnlScript` (the editors and the debug panes); F12, `actDesigner`, switches. The messages stay.
- It has a tool bar of its own and two popup menus, nothing in the main menu. `UpdateMessage` puts its `Status` into the main status bar, in the script message's place.
- Its keys go through `TfrmMain.IsShortCut`: a control's keys go to the top form, not to a form inside it. They count only with the focus in the designer, so Del in the messages deletes no element. For the same reason it has no `ActiveControl`.
- An action on the script or the test (`OfScript`) brings the editor back before it is executed (`ActionList1Execute`). So do a pause (`DebuggerPause`) and `GotoCodeLine`. *Run in LFS*, *Run test* and *Stop* do not. The main editing actions (`IsEditCommand`: *Undo* to *Select all*) execute the designer's while it is shown (`DesignersOwn`).
- While the project runs in LFS, the edited screen is shown there only while the designer is (`ShowEdited`); an `AutoShow` screen always is.

### Side windows (`TfrmSide`)
- Owned by the main form, hidden by their close box and without a project.
- The race map comes back with a project when it was open.

### AI assistant (`LfsUIStudio_Assistant`)
- `Assistants` is the table of those known: name, program, and the command line, which gives it the studio's tools. `{start}` in it is a new session with the instruction (`Start`) or the last one (`Continue`). A new one is an entry there.
- Every assistant works with the studio's tools: its command line gives them (`{tools}`, `{pipe}`), its rules allow them, and it is told to check and test only with them (`CheckPrompt`). There is no mode with the console runner.
- `FindAssistants` looks for their programs (`.exe`, `.cmd`, `.bat`) beside the studio, in `PATH` and in the folders of the usual installers. VS Code's `copilot-shim` folder is left out: its `copilot` is there without Copilot.
- `ChosenAssistant` gives the one chosen in Options, else the first one installed; `AssistantCommand` its command line. Another one than the one chosen is started only after a question, and is the choice from then on.
- `MissingProgram` looks for an own command's program in the same folders: not found, the studio asks before it closes a project or starts it. A line of several commands is not looked at.
- *AI assistant* continues the folder's last session when that is on this project (`IsLastSession`): `FSessions` has the project of each session, which `NoteSession` writes as the assistant starts and as it opens another.
- *New project with AI* (`actNewWithAssistant`, which closes the project first) never does. Without a session to continue some end with an error, others begin without the instruction.
- A session continued, or begun in the assistant's window (`/new`), gets no instruction. So the server tells every session the rules (`TStudioTools.Rules`, the same text as the instruction's): the tools, the checks, the guide. They come as it connects (`initialize`) and with each answer to `project`.
- `StartAssistant` fills in the placeholders and starts `cmd.exe /s /k` in the project's folder, in a new console. `cmd.exe` runs npm's `.cmd` files too, and stays open so that an error can be read.
- For *New project with AI* it starts in `NewProjectFolder`, with an instruction to make one. *AI assistant* is off without a project. The dialogs *Open* and *Save* begin there too when the project has no file (`DialogFile`): `.projects`, or `Documents\LfsUI Projects` where that cannot be written to.
- The new process has the program's folder first in its `PATH`, where the bridge `LfsUIStudio.exe` is found. `NoDefaultCurrentDirectoryInExePath` keeps `cmd.exe` from running a program out of the project's folder.
- `EndWithStudio` puts the process into a job that Windows closes with the studio, a crash of it too (`JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE`): the assistant and all it started end then. It is made suspended, so that it starts nothing before.
- One at a time: `StartAssistant` ends the one before (`EndAssistant` closes its job). `AssistantRuns` looks for a program in its console besides `conhost.exe`, as the window stays when the assistant has ended. *AI assistant* then shows it (`ShowAssistant`) when it is on the project open; else, and for *New project with AI*, it asks.
- In Claude Code's command line the instruction, or `--continue`, comes first: `--add-dir` and `--allowedTools` take any number of values and would take it too.
- Codex is started with `--ask-for-approval never`: with `on-request` it ran a command outside its sandbox. OpenCode takes a whole git repository for the project's folder, so `OPENCODE_PERMISSION` makes it ask.
- Antigravity has no option for an MCP server. So its command line enters it with `mcp add` when the user's settings have none (`findstr`), its pipe the variable `LFSUI_PIPE`, which `ToolsBridge` reads itself when it comes unfilled.
- Antigravity gets its rules by `--settings`, for the session only: its sandbox, *request review*, `mcp(lfsui/*)` allowed. `--no-server`, or a server it shares would outlive the studio.
- Codex refuses `--add-dir` for a session continued: it gets the program's folder as the setting `sandbox_workspace_write.writable_roots`.
- What the assistant changes without telling the studio is noticed as any other program's change (`WMCheckDisk`), but read without a question while the project here is not modified.

### The assistant's tools (`LfsUIStudio_Tools`)
- `TStudioTools` is made for a project when an assistant is started on it, one for all of the project's. `Open`, for an assistant with the studio's tools, makes a named pipe that refuses other computers, and a settings file in `%TEMP%` (`ConfigFile`), deleted as the studio closes (a killed one leaves it).
- The assistant starts `LfsUIStudio.exe mcp=<pipe>`. `ToolsBridge`, first in the `.dpr`, then passes lines between standard input / output and the pipe, without a window. Every line has a line for answer, empty for a notification.
- `Protocol`, a script in an engine of its own, answers JSON-RPC and has the list of the tools with their descriptions.
- The pipe's threads post each request to the main thread. `TfrmMain.AssistantTool` does the work with the commands' own code; an exception is the tool's error. It is called in the message loop of a dialog or a test too, so it looks what goes on first.
- `ProjectFile` is the project the tools are for. Started without one it is the first that is open, by `open_project` or by the user; `open_project` changes it.
- `show_screen` (`TfrmMain.ToolScreen`) draws the buttons of a screen, the project's values in their texts, with `LfsDrawButtons` into a bitmap of 1280 x 720. `LfsGPSavePng` makes a PNG of it, `TStudioTools.GivePicture` puts it into the answer.
- `reload_project` and `open_project` read the file apart first: one that cannot be read would leave the studio without a project. `reload_project` answers with the error of a script or test that does not compile.
- While an assistant is connected (`OnConnection`) the project is read only for the user (`TfrmMain.SetHolder`: the editors' `ReadOnly`, the project's `ReadOnly` for its views, the bar `pnlAssistant`, `ChangesProject` for the commands). `TakeOver` asks the user and makes it theirs: for a click on the bar, and before they open, make or close a project (`MayLeave`).
- Without a project the bar is there too, for an assistant that makes one. The first project opened is the assistant's, unless the user has taken over.
- `GiveToAssistant` makes it so when it connects, its project is opened or it calls, unless the user has taken it over (`TakenOver`, until `resume_work` or a new connection). `Notice` tells the assistant with its next answer. Taken over it opens no project until `resume_work`, which works with another project open too.
- A new tool: a line in `Protocol`, a branch in `AssistantTool`, the list in `AGENT.md`.

### Without LFS
- *Run test* is `TLfsUIProjectTest.RunProject` (`LfsUIProjectTest1`, on `LfsEmulator1`). Its `OnChange` updates the actions: the program is not idle in a test.
- While a test runs what would change the project is off, saving too (`settings` may have changed the script), and what asks to save the project stops the test instead. Closing the window stops it too, then closes (`FCloseAsked`), with the question to save.

### Debugging
LfsUI Studio debugs a project's script in LFS, or its test, one at a time. *Run test* and LfsUI Runner run without the debugger.

- The panes: Variables, Call stack, Watches and Breakpoints, of the editor shown. `UpdateStatus` disables them in *Run test*. Keys: F9 continue or run, F8 over, F7 into, Shift+F8 out, Ctrl+F2 stop, F5 a breakpoint.
- *Run in LFS*, *Debug test*, *Run test* and *Apply* compile the script first (`Compiles`, the test's code too): with an error nothing starts and its line is shown, but for *Run test*, which only marks it. An error in a run marks its line (`ErrorLine`), with *Pause on errors* or without, until the next run or an edit.
- `Connect` starts LFS first when it does not run (`StartLfs`): the user is asked, for an assistant in the question of `run_in_lfs`. A box with *Cancel* (`WaitUntil`) stays until LFS has its port open.
- F9 is one action, `actRun`: *Run in LFS* or *Debug test* by the editor shown, off while that runs, and *Continue* (caption and image too) while it is paused. Delphi gives a key to the first action that has it, enabled or not.
- *Stop* (`actStop`) disconnects the run in LFS, its script paused or not. In a test it ends the test (`TLfsUIProjectTest.Stop`); *Run test* and *Check* are off, *Pause* is on when it is debugged.
- The lists are a `TListView` declared in the form's unit whose `CN_KEYDOWN` gives a key to `OnKeyDown` first. Otherwise Del, Ins and Enter would be the main form's shortcuts.
- Breakpoints are the editor's markers. `KeepBreakpoints` puts them into the project's marks at each change of them or of the text, `SendBreakpoints` gives those that are on to the debugger, `LoadBreakpoints` sets them from the marks. While the project is read only a click in the margin is taken back by it.

### Settings
| File and section | Holds |
|---|---|
| `LfsUIStudio.ini` `[frmMain]` | The window, the panes, the editor's font, `CompletionChars`, `RightMargin`, `NavigatorByName`, `PauseOnErrors`, `OpenLastProject`, `StartPage` (0 the stripe, 1 the band, 2 the light page), `RecentProjects`, `Assistant`, `AssistantCommand` |
| `LfsUIStudio.ini` `[Assistants]` | Where an assistant has a session: its name and the folder, the latest first (`FSessions`) |
| `LfsUIStudio.ini` `[Format]` | The formatter's options, by Prettier's names |
| `LfsUIStudio.ini` `[frmDesigner]` | The designer's panes, view options and screen shape |
| `insim.ini` | The servers and their connection. Options writes only the keys that changed; the server chosen is in `LfsUIStudio.ini`, for each file of `insim=` its own (`KeptServerKey`) |

### The flat look (`FlatLook_Ui`)
- It uses no unit of this project, so it can be used alone.
- A form unit names `FlatLook_Ui` after `Forms` in its interface `uses`: the unit's `TForm` hooks the form's controls just before `OnCreate`. Named elsewhere it does nothing, without a word.
- Each kind of control has a `TFlatHook` class in the table `Hooks`; a new kind is a class and a line there.
- A `TPanel` with `BorderStyle` `bsSingle` has a 1 px border in the theme's colour of a list's (`ListEdge`), with `Ctl3D` or without. One with a `BevelKind` is left alone.
- A list box's `OnDrawItem` draws only the text; the row's ground and selection are the hook's.
- A disabled list is grey, with no row marked selected.
- A tool bar's buttons are drawn through Windows' own buffer, its border (`PaintEdges`) by the hook alone, in one piece: drawn over the VCL's it would blink.
- A tool bar's drop-down arrow is Windows' own, hovered and pressed too; only a disabled button's is drawn here (`DropDownArrow`), as the theme's looks enabled.
- A tool bar's separator with an even width is made 1 px narrower (the default 8 is 7 at run time): its 1 px line then has a middle. One at which the bar wraps is a line between the two rows (`TBSTATE_WRAP`).
- A menu's `Default` item is bold (`ItemFont`, for its measuring and its drawing).
- The menu bar is drawn again only when its menu has not the white ground yet (`ShowBar`): `CM_MENUCHANGED` comes twice for each change of any item, one in a closed submenu too.

## 19. LfsUI Runner

Two programs on one data module, `LfsUIRunner_dmMain`. It holds the InSim, race, OutGauge, OutSim and the `LfsUIMultiProjectRunner1` that runs the projects, one or several. It reads the command line, keeps the list, and gives each log line to `OnLine`, else to the console.

The LFS Emulator and the test are on it too (`RunTest`), with a project and a runner of their own (`LfsUIProject1`, `LfsUIProjectRunner1`): the console runs a project's test with `test=1`, or a tool (a `.js`). `LfsUIProject1` is put on the InSim for a test only.

| | `LfsUIRunner.exe` | `LfsUIRunnerCon.exe` |
|---|---|---|
| What it is | A window (`LfsUIRunner_frmMain`) | A console program |
| Parameters | `[project [move=0,8]] ... [insim=<file>] [server=<name>] [admin=0\|1] [debug=0\|1] [ids=120-239] [autoconnect=1]` | The same without `autoconnect`; `<project> test=1 [debug=1]` for its test, `<tool>.js [project=...] [debug=1]` for a tool, `/?` for help |
| Connects | With *Run in LFS*, or `autoconnect=1` | At once |
| Log | A list, 5000 lines at most | The console, or its redirected output in UTF-8 |
| Projects of a server | `LfsUIRunner.<server>.lfsrun`; those of the command line are not kept | `LfsUIRunnerCon.<server>.lfsrun`, those of the command line too |
| Server | `server=`, else the one chosen last (`LfsUIRunner.ini`), but the first for projects on the command line | `server=`, else the first |
| Settings | `LfsUIRunner.ini` | `LfsUIRunnerCon.ini` |

A project on the command line can be a list (`.lfsrun`); without one both take what they had last.

`ServerAdmin` (*Server admin* of the window, `admin=0|1` of both) is `.projects\admin.lfsproj` in the list and on: the rules of a server are that project's script, none are in the programs.

`TdmMain.ChooseServer` (*Server* of the window) ends the run, keeps the list and reads the other server's. One program runs one server: a fault stops that one alone, and every ucid and plid is of one LFS. A `server=` or an `insim=` that is not there runs nothing, rather than another server.

The window keeps the server chosen in `LfsUIRunner.ini` (`Name`), for each file of servers its own (`TLfsInSim.KeptServerKey`).

### The window
- `lvProjects` is `LfsUIMultiProjectRunner1.Projects`, brought up to date by its `OnChange` (`ShowProjects`). A box sets `Enabled`. A double click beside the box is *Settings* (`lvProjectsMouseDown`); a row dragged sets its project's `Index` at each row it passes, with the cursor `crDrag` (`lvProjectsMouseMove`). The column *Settings* has how many a project has and how many were changed (`SettingsCell`); without any `actSettings` is off.
- It runs no tests: the studio and the console do.

### The console program
- Keys: R reloads the projects, L lists them, 1 to 9 switch one, D switches the debug log, Q quits. They are read from `CONIN$` by virtual key code, whatever the standard input and the keyboard layout are.
- The main thread waits for keys, Ctrl+C and messages at once, so packets, timers and keys all run there.
- Ctrl+C, closing the console, logging off and shutting down disconnect first (a console control handler).
- With no project to run it writes its help and ends with exit code 1.
- It calls `CoInitialize` for the project's XML, as it has no `Application.Initialize`.
- A test keeps nothing in its settings and prints only the run's errors besides its checks, without `debug=1`.

## 20. Projects and their tests

The example projects are in `Demos\LfsUIStudio\.projects`, each with its readme, and its test inside. [README.md](../Demos/LfsUIStudio/.projects/README.md) there is their index; `Tests\linter.test.js` fails when it and the folder differ.

`include` looks beside the project, then in the program's `.projects` (`LfsProjectsFolder`), so a project elsewhere finds what is shared (`recording.js`). The tests that wait begin with `fastClock`.

### Running the tests
Build LfsUI Runner Console first, with the DLLs beside it. No LFS is needed, and the one running on the computer is never touched. Tests can run at the same time.

| Test | Run it | Tests |
|---|---|---|
| `.projects\<name>.lfsproj` | `LfsUIRunnerCon.exe .projects\<name>.lfsproj test=1` | The project. [AGENT.md](../Demos/LfsUIStudio/AGENT.md), section 8, has a test's functions |
| `Tests\events.test.js` | `LfsUIRunnerCon.exe events.test.js` | Every race event a script gets, the track and a new player name, the script loaded again, names in other alphabets, this computer's names on a server and in single player, the camera, a car put elsewhere, messages and shared values of other projects, packets the script sends, a test's own errors |
| `Tests\functions.test.js` | `LfsUIRunnerCon.exe functions.test.js` | A test's own functions: buttons by their text, `settings`, the checks, the test circuit, `include`, files and parameters |
| `Tests\host.test.js` | `LfsUIRunnerCon.exe host.test.js` | Host mode: each player's own screen, values, commands and user name, who may join; the same project without it; button IDs of a range (`ButtonIDs`); overlays elsewhere (`OverlayMove`) |
| `Tests\drivers.test.js` | `LfsUIRunnerCon.exe drivers.test.js` | The LFS Emulator's drivers: laps, splits, order and results of a race, the same race twice, a lapped car's blue flag |
| `Tests\driving.test.js` | `LfsUIRunnerCon.exe driving.test.js` | `trackPath` and `trackPosition`, `fastClock`, an AI car the script drives: by single controls, and round the circuit after the path, twice the same |
| `Tests\timers.test.js` | `LfsUIRunnerCon.exe timers.test.js` | `setTimeout`, `setInterval`, clearing them and `await`, to the ms by the fast clock (`timers.lfsproj`) |
| `Tests\timers.real.js` | `LfsUIRunnerCon.exe timers.real.js` | The same by Windows' clock: how late they are, times missed |
| `Tests\web.test.js` | `LfsUIRunnerCon.exe web.test.js` | `webRequest` and `onWebAnswer`, nothing sent: who allows an address, those that only look like it, bodies, methods and headers |
| `Tests\linter.test.js` | `LfsUIRunnerCon.exe linter.test.js` | The static checks, from `LfsUILint.js` itself: every example project and their index, a project with 27 known faults, others with faults in the XML, the script and the file |
| `Tests\lfscheck.lfsproj` | LfsUI Studio, *Run in LFS* | What only the real LFS can tell: `/i gears` (an AI car's gears by number), `/i admin` |
| `Tests\LfsSocketTest.dpr` | `dcc32 -U..\Source LfsSocketTest.dpr` | A real connection, which the LFS Emulator goes past: TCP, packets cut in pieces, UDP, both ends of a connection, one made in a thread |
| `Tests\LfsMultiTest.dpr` | `dcc32 -U..\Source -E<folder of the DLLs> LfsMultiTest.dpr` | Projects with the same button IDs at once: clicks, car updates, join requests, gauges and data to the right one; messages, shared values, `setTimeout`; one added, removed, all read again; a list; `/i run`; LFS gone and back; menus, camera, lights and AI cars; HUDs over each other; settings; `TLfsButtonIDs` |
| `External\Js\LfsJsTest.dpr` | `dcc32 -U..\..\Source -E<folder of the DLLs> LfsJsTest.dpr` | The engine, the debugger and the database |

### The LFS Emulator (`TLfsEmulator`)
Link its `InSim` (and `OutGauge` and `OutSim`) and set `Active`: they connect to it instead of LFS, as the `Peer` of each. Everything above the connection runs as with LFS.

- **It hosts the server** when connection 0 is not remote, else it is a guest (`IS_ISM`, sent with connection 0 and for `TINY_ISM`).
- **It answers as LFS does**: `IS_VER` to `IS_ISI`, and the requests for connections, players and state (`TINY_NCN`, `TINY_NPL`, `TINY_SST`), with their `ReqI`. Contacts, object hits, hotlap violations and car updates come only when `Flags` ask for them.
- **A race start ends its car updates** until the program asks for them again (`SMALL_NLI`), harsher than LFS, which was seen to do so only after a connection in its race setup screen.
- **Its methods are what happens in LFS**: `AddConnection`, `AddPlayer`, `StartRace`, `Lap`, `Split`, `Pit`, `PitLane`, `Contact`, `CarUpdate`, `RaceResult`, `View` (the car viewed), `Gauges`, `Physics`, `TypeLine`, `Click`, `TypeIn` and the others. `Send` sends any record of `InSim.pas`.
- **The message loop processes what they send**, as from LFS; `Process` does at once. `Close` ends the connection from LFS's side, `Reset` starts afresh.
- **An older LFS**: `LfsVersion` is what it says it is (`0.8B` at first); its packets stay those of today.
- **What the program did**: `Button(ClickID)` and `Buttons` (`TLfsEmulatorButton`, a `TLfsButton` with the connection it is shown on), `Messages` (messages, and commands as typed), `CarUpdateInterval`.
- `AiInput` gives what the program set of an AI car's controls; a car of its `Drivers` drives by them.
- `Viewed`, `Camera` and `IsFreeCamera` are the car and the camera the program chose (`IS_SCC`, `IS_CPP`), `Moved(PLID)` where it put a car (`IS_JRR`): an update tells the new place, and a driver goes on from there.
- `Lights` are the bulbs the program switched (`IS_OCO`), the track's or a layout's by their number.
- **Join requests**: with `ISF_REQ_JOIN` a car of `AddPlayer` is in the race only when the program lets it in or gives no answer, as in LFS (after 3 s there). `InRace` ones are not asked about.
- Commands are noted, not carried out: `/spec` moves nobody.
- `TLfsRace` learns no roads from it: its cars drive where no road is.
- It moves no car by itself: the program gives each update (`CarUpdate`), or its `Drivers` do.

```pascal
LfsEmulator1.InSim := LfsInSim1;
LfsEmulator1.Active := True;
LfsInSim1.Active := True; // connects to LfsEmulator1
LfsEmulator1.AddConnection(0, 'me', 'Me');
LfsEmulator1.AddPlayer(1, 0, 'Me', 'XFG');
LfsEmulator1.Lap(1, 85000, 85000, 1);
```

### Its drivers (`TLfsEmulator.Drivers`)
A `TLfsEmulatorDrivers` that each `TLfsEmulator` makes for itself, no component. They drive its cars: `Drive(PLID, Skill)` one that is in the race, `AddDriver(Skill)` an AI driver who joins. `Leave` hands a car back.

- **The way** is LFS's path of the track (from the InSim's `FindLfsFolder`). Without a lap in it, or with `OwnCircuit`, it is the built-in circuit (`TLfsTrackPath.MakeCircuit`), which a test knows as `ovalPlace`.
- **The speed** of each place comes from its bend, then from what can be braked down to for the next ones: that of an XF GTI, within a few percent of LFS's AI. A step of skill (1 to 5) is 3 %.
- **What they tell** is what LFS would: car updates as often as asked for, with the race positions and blue flags, splits, laps, the finish and the results.
- **The cars know nothing of each other**: each keeps to its half of the road, and passes through one before it there. They do not pit, refuel, make mistakes or touch.
- `StartRace` puts them on the grid; they start 4 s later. The first over the line at the race's end ends it for every one with their lap.
- **An AI car the program gives an input** (`IS_AIC`) goes by those from then on (`Controlled`, `MoveByHand`), from where it is, and `IS_AII` tells of it as often as asked for. `Drive` and a race start give it back.
- That car is a `TLfsAiCar`: two axles with tyres that slide past their grip, an engine with five gears, brakes, a flat road; 60 % of the grip beside it. Its figures are an XF GTI's, not taken from LFS.
- They move in steps of 20 ms of their own time, so the same `Seed` gives the same race to the thousandth. `TimesFaster` lets it run ahead of the clock; `Advance(Ms)` moves them on at once.
- `OnMove` can hold them, as `TLfsUIProjectTest` does while the test is paused. In a test they drive the built-in circuit always: another computer may not have LFS.

### The clock (`LfsClock`)
- `LfsClockTime`, `LfsClockNow` and `TLfsTimer` are Windows' time and timer, until `LfsClockSimulate(true)`. Then the time stands still but for `LfsClockMove`, which goes to the next timer due and runs it.
- `TLfsFrameTimer` is for what moves on the screen: `OnFrame` with each refresh of it (`DwmFlush`, waited for by one thread for all of them, which only posts a message), on a faster screen every second, third ... one. `Time` is the frame's (`LfsSeconds`).
- `LfsNewTimer` makes a `TLfsTimer` that goes by Windows' time in any case (`RealTime`), switched off. The VCL's `TTimer` is not used by the components: its window is one of the screen.
- `LfsClockTicks` are ms of a clock that does not jump when Windows' time is set, for what is due in some ms; the simulated time while there is one.
- By it go the script's `onTimer`, `setTimeout` and `formatDateTime`, the emulator's drivers, a test's `wait`, and, after `TLfsJs.UseClock`, a script's `Date` and `performance.now()`.
- What is drawn or logged goes by Windows' time. So does the limit of a script's call.

### Testing a project (`TLfsUIProjectTest`)
Link its `Runner` (the project's `TLfsUIProjectRunner`) and its `Emulator` (a `TLfsEmulator`). `RunProject` runs the project's own test (its `Test`) and gives whether every check passed, `RunFile(TestFile)` one in a file, `Run(Source)` one from a text. `ProjectFile(TestFile)` names the project of a file: `<project>.<what>.js`.

- `OnLine` gets a line for each check, for what the test prints and for the total; `Passed` and `Failed` count them, `TestError` tells why its code ended early. `Stop`, or `StopEvent` for a console program, ends a test at its next call or wait, `Stop` also one paused in the debugger, which does not pause at that error; `Running` tells of one.
- The test has an engine of its own, with the functions of `TestFunctions` and the script's (`TLfsUIProjectRunner.AddFunctions`). `LfsUITestFunctions` lists them all, for an editor.
- `Prelude`, in JavaScript, adds parameters by name and the functions of `PreludeFunctions`: `check` and `waitFor`, buttons by their text, `settings`, the checks of what is shown and said, a table's rows, `joinMe`, and the test circuit, whose size it gets from `LfsTrack` (`LfsCircuitStraight`, `LfsCircuitRadius`).
- `fastClock` simulates the time until the test ends. `Wait` then goes from timer to timer, with the program's messages between them, so a test can still be stopped.
- A run is without host mode, or with it by `startLfs({host: true})`, whatever the program has; the InSim's own `Host` is back after the test.
- `settings` changes constants in the project's `Script` while a run lasts (`ScriptWithSettings`); `StopLfs` puts the script back, unless the program changed it meanwhile.
- A test in a file is a tool too: `RunTest` runs it on any project (`project=`), `param`, `fullPath`, `readFile` and `listFiles` give it parameters and files.
- After each function that plays LFS it calls `Process`, so the project has taken the packets when the function returns.
- The project's data goes into a temporary folder (`DataPath`), deleted at the end. Its `Values` are set back at each `startLfs` and at the end.
- `OnLog` of the runner is taken during a test and still reaches the program.
- The program's messages go on during a test (`Application.ProcessMessages`), so the test can be debugged in it (`Debugger`); the runner's debugger is off meanwhile. `OnChange` tells of the test's begin, end and pauses: actions are not updated by themselves, as the program is not idle.
- While the test is paused the cars of `Drivers` wait, but the project's script runs on (its `onTimer` and `setTimeout`).
- `Prelude` and what a test includes (`RunFile`) are the program's own code to the debugger: no breakpoint or step stops in them. `LfsUITestInclude` gives the file an `include` means.

## 21. Demos

Each demo is in a folder of its own in `Demos`. They share the roads they learn (their race's `RoadsFolder`).

Every demo connects to the LFS running on the same computer; another one is set on its form (`Address`, `Port`). Their headers have *Connect*, *Disconnect* and, with a map, *Fit to window* and the car style. `Demos\DemoCommon.pas` holds the code they share.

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
- `TLfsOutSim` and `TLfsOutGauge` are on the main form, linked to its InSim; the form hands their packets to the window.
- The window is owned by the Dashboard's (`CreateParams`), so it stays above it and not above other programs. `fsStayOnTop` would put it above all.
- Windows minimizes only windows owned by the application's, so the main form passes that on with `ShowOwnedPopups`.

## 22. Building

### Building LfsUI Studio and LfsUI Runner
Delphi 7 with the modernized RTL and VCL of [D7 Studio](https://github.com/iznoguuud/d7studio), or RAD Studio from XE2 on (`UITypes`, `StyleServices`), in `Demos\LfsUIStudio`; the unit path of the `.cfg` files is the repository's `Source`.

```
dcc32 LfsUIStudio.dpr
dcc32 LfsUIRunner.dpr
dcc32 LfsUIRunnerCon.dpr
```

**Version.** The three programs share the product version in `LfsUIVersion.rc`: four numbers, `LFSUI_MAJOR` to `LFSUI_BUILD`. After changing them run `build.ps1`:

- It makes the version's text of the numbers and gives it to `brcc32` (`-dLFSUI_VERSION_TEXT`), so the `.rc` does not compile without it.
- It compiles the three version resources (`-dRUNNER` and `-dRUNNERCON` for the runner's and its console's) and builds the programs.
- The three version `.res` are in git and are committed with the version. `build.ps1 -VersionOnly` only gives the version back.

**Help file.** `Help.chm`, beside the programs. Its first page is the `README.md` of `Demos\LfsUIStudio`, with its pictures; every document its links lead to follows, the example projects' readmes too. `build-help.ps1` makes it with md2chm, whose program and styles are in `.md2chm`:

- It first copies `Source\LfsJsApi.md` into the folder, where the documents link to it.
- The readme is *Overview* in the contents, by a copy with that heading, `Overview.md`, there only meanwhile: its own is the manual's too.
- A document outside the folder gets into the help when one of its documents links to it: none does.
- `Help.chm` is in git. md2chm writes the time into it: one that differs by nothing else is not replaced, so it changes only with the documents.

The studio's *Help* and the runner's open it with Windows' `hh.exe` at a page (`OpenHelp`): `Overview.htm`, `LfsUIStudio.htm` and `LfsJsApi.htm` the studio, `LfsUIRunner.htm` the runner. Without an AI assistant installed the studio offers the section `#ai-assistant` of its page.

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
