# The game

The connection to LFS: the sockets, the game with its settings and commands, and what follows it. Part of the [documentation](../DOCUMENTATION.md).

- [Sockets](#sockets-lfssocket)
  - [Connecting](#connecting)
  - [Active in the form file](#active-in-the-form-file)
  - [Receiving](#receiving)
  - [Looking for the other side](#looking-for-the-other-side-reach)
  - [The queue](#the-queue-tlfspacketqueue)
  - [Settings of the running LFS](#settings-of-the-running-lfs)
- [The game](#the-game-lfsgame)
  - [Games and followers](#games-and-followers-tlfsbasegame-ilfsgamefollower)
  - [Main members of TLfsGame](#main-members-of-tlfsgame)
  - [Commands](#commands-tlfscommands)
  - [Settings file](#settings-file-configfile)
  - [Protocol version](#protocol-version)
  - [Several connections](#several-connections)
  - [Writing a follower](#writing-a-follower)
  - [Text](#text)
- [OutSim and OutGauge](#outsim-and-outgauge)
  - [OutSim packets](#outsim-packets)
  - [OutGauge packets](#outgauge-packets)

## Sockets (LfsSocket)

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

## The game (LfsGame)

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
| `OutGaugePort`, `OutSimPort`, `OutSimOpts`, `UseInSim`, `OnGauges`, `OnPhysics`, `NeedsChanged` | OutGauge and OutSim ([OutSim and OutGauge](#outsim-and-outgauge)) |
| `AdminPassword`, `IName`, `Flags`, `Version` | Sent in `IS_ISI` on connecting |
| `Prefix` | A character LFS keeps for this program: a line starting with it is hidden from the other players and comes as `IS_MSO` with `MSO_PREFIX`. #0, the default, for none |
| `UpdateRate` | The time between car packets (`IS_NLP`, `IS_MCI`): `urRealtime` 10 ms, `urNormal` 30 ms (default), `urLow` 100 ms. Sent as `SMALL_NLI` on `IS_VER`, at once when it changes, and the interval in force (`SendNLI`) again at every race start: asked for in LFS's race setup screen it was seen to bring no car packets in the race after it |
| `LfsFolder`, `FindLfsFolder` | LFS's installation folder as set, and the one to use: `LfsFolder`, else that of the LFS running on this computer, else of the one installed (none at design time), with a trailing backslash. So it is there for a server elsewhere too. `TLfsRace` and the LFS Emulator's drivers read track paths from it |
| `LfsToStart` | The `LFS.exe` to start first when none runs ([Settings of the running LFS](#settings-of-the-running-lfs)) |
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

LfsUI Studio and LfsUI Runner both name `server.ini`, or the file of `insim=<file>` on their command line (`UseConfigFile`: an exception when it is not there); [Demos/LfsUIStudio/server.ini](../../Demos/LfsUIStudio/server.ini) explains every key.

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

## OutSim and OutGauge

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
