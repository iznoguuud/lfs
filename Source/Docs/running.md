# Running projects (TLfsUIProjectRunner)

How projects run in LFS with their scripts, one or several at once. Part of the [documentation](../DOCUMENTATION.md).

- [Sessions](#sessions-lfsuisessions)
- [Screens without a script](#screens-without-a-script)
- [How a script is run](#how-a-script-is-run)
- [When the script runs](#when-the-script-runs)
- [setTimeout and setInterval](#settimeout-and-setinterval)
- [Race events](#race-events)
- [Texts by language](#texts-by-language)
- [Players](#players-lfsuiplayers)
- [Data](#data)
- [Settings](#settings-lfsuisettingspas)
- [Web requests](#web-requests-lfsweb)
- [Sounds](#sounds-lfssound)
- [Drawings](#drawings-lfsuidrawingpas-lfsoverlaypas)
- [Other projects](#other-projects-tlfsuishared)
- [Implementation](#implementation)
- [Packets](#packets-lfsuipacketfields)
- [Groups of projects](#groups-of-projects-tlfsuiprojectgroup)
- [Several projects on one connection](#several-projects-on-one-connection)
- [A log shown](#a-log-shown-tlfslogview)
- [Debugging](#debugging)

`TLfsUIProjectRunner` runs the projects of its `Runnable`, one or several, with their JavaScript scripts, over one `TLfsGame`. Its `Game` and `Race` are the program's, one each, which it shares with all of them. The JavaScript API is [LfsJsApi.md](../LfsJsApi.md); this is how the runner gives it.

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

## Sessions (`LfsUISessions`)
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

## Screens without a script
A program can drive a project's screens itself, by the runner's events, which come behind the script's when there is one: `OnSessionStart`, `OnSessionEnd`, `OnShow`, `OnHide`, `OnClick`, `OnType`, `OnPlaceholder`, `OnCommand`. `Session.Project` tells the project.

Without a script a function in the actions is a published method of the project's owner, a `TLfsButtonClickEvent` or `TLfsButtonTypeEvent`.

## How a script is run
Three classes, each built on the one before: `TLfsUISessions` has the screens, `TLfsUIScriptRun` the script's engine, `TLfsUIProjectRun` the events and the project.

- **What a script can call** is in the tables `LfsUIFunctions` and `LfsUIEvents` (`LfsUIScript`), with every name, its parameters and its help. `HostCall` runs the functions by their number (`TLfsUIFunction`).
- **What the functions do** is in a part for each subject (`TLfsUIScriptPart`), with the state that belongs to it: cars, camera and lights; objects of the layout; files and database; sounds; the web. Those of a line or two are in `HostCall` itself.
- **An event** goes to the script by `Tell(seLap, [...])`, or `Ask` when its answer counts; most of them where its packet comes (`RacePacket`).
- `LoadScript` and `UnloadScript` are the engine's. `ScriptLoads`, `ScriptLoaded` and `ScriptGone` are where the run gets ready, begins, and gives LFS back what the script had of it.

## When the script runs
- It loads when the project connects and unloads after a disconnect ended the sessions, so `onSessionEnd` comes for each.
- Names in the actions call the script's functions. Events call their `on` functions, when the script has them.
- A call running longer than a second is stopped, as it runs on the main thread.
- An error in an `async` function, or a rejected promise nobody handles, is logged as that of the event it ran in: the call gives its result, and `FExec.Error` is set all the same.

## `setTimeout` and `setInterval`
- The functions stay in the script, by their number: `LfsUITimers.js` (`LfsUITimersCode`), JavaScript of the program's own as a resource, makes the four functions and `__timerDue`, which runs one.
- The runner keeps when each is due (`FTimers`, the next one first; at the same time as they were started) by `LfsClockTicks`, so a test's `fastClock` holds for them.
- `everyDay` is such a timer too: it looks at `Date` every minute at least, as Windows' time can be set, or stand still in sleep. Those of the same time wait for each other (`dues`), so that they run in the script's order. The words before a time are looked for among `KINDS`, days of the week, of the month and months; the next day all of them fit is searched one by one, 40 years at most.
- One `TLfsTimer` (`FDueTimer`) waits for the first of them. `TimersDue` runs all that are due, each a call of its own.
- During a call of the script, one paused in the debugger too, none runs: `AfterCalls` waits for them anew.
- An interval keeps its times. One it has missed is left out: the next is a whole one from now.
- `UnloadScript` forgets them all. In a test's own engine the functions are errors.

## Race events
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

## Texts by language
- `LfsUITextsCode`, JavaScript of the program's own, keeps the script's table in its engine, as some texts are functions.
- A text given to `setValue`, `setGlobal` or `sendMessage` as `[name, given]` goes through the program as JSON between `LfsUITextStart` and `LfsUITextEnd`. `WithTexts` asks the script for it (`LfsUITextFunction`) as a button is worked out (`TLfsUIProjectRun.TextFor`) or a message sent, so a value follows the player's language.
- A message to 255 with such a text goes to each session alone.
- A screen's `{name}` without a value is asked for by `LfsUIScreenTextFunction`, ahead of `onPlaceholder`.
- `IS_NCI` that comes late has the session's buttons worked out again (`TLfsUISessions`).
- `TextProblems` serves a test's `textProblems()`.

## Players (`LfsUIPlayers`)
- `TLfsUIPlayers` is `players.ini` beside the program, a test's in its data folder: `user=` this computer's LFS user as LFS told it last, `units:bob=mph` for one who has speeds in miles. The projects of a run share one (`TLfsUIShared.FPlayers`).
- `TakeUser` learns the user while LFS is on this computer and online, not of a server's own connection. In single player it gives that name to session 0, so `userName(0)`, `{user}` and the keys have it.
- `LfsUIPlayerKey(User, Name)`: the user name in small letters, else `?` and the player name. The units of a player without a user name are kept until the program ends.
- The file is read again before each write, as two programs can share it.

## Data
- `saveData` and `loadData` keep texts in UTF-8 in `<name>.json` of that folder (`LfsFileText` also reads the LFS text of older files), written by `LfsWriteFile`, so a program that ends meanwhile keeps the last one.
- The database is `data.db` in the same folder, a `TLfsDatabase` each run makes for itself, opened when the script first uses it and closed as the script unloads, a transaction left open rolled back. Its SQL is restricted. `Data.Database` of the run gives it to the program.
- Texts reach the script in Unicode, with LFS's colour codes and escapes, and go back in LFS's code pages.

## Settings (`LfsUISettings.pas`)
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

## Web requests (`LfsWeb`)
- `TLfsWeb.Send` makes a request over WinHTTP, loaded when first used. Each runs on a thread of its own, 4 at a time (`AtOnce`); the next ones wait, up to `LfsWebWaitingMax`.
- A thread only posts a message when it is done; `OnAnswer` comes on the main thread, in the window of `LfsNewWindow`.
- `AnswerBytes` is, in `OnAnswer`, the answer as it came: for a file whose hash is checked.
- `Forget` (the script unloads) lets go of what is on its way: its thread frees it when it is done, so nothing is waited for.
- `LfsWebHost` takes an address apart itself, and takes none with a name before an `@`, a `\`, a space or letters beyond ASCII: what looks like the host allowed is the host asked.
- No cookies, no Windows logon, redirects not followed (`OPTION_DISABLE_FEATURE`); a certificate that is not trusted ends the request.
- `TLfsUIScriptWeb.Request` compares the host with `FHosts`, the addresses of the settings. Its log and `TLfsUISettings.Chosen` tell the host of an address alone, as the rest can be a secret.

## Sounds (`LfsSound`)
- `TLfsSounds` has the sounds that play and the voice. The projects of a run share one (`TLfsUIShared.Sounds`), made when first used, so they speak one after the other.
- `ReadWave` makes 16 bit samples of a WAV file: PCM of 8 to 32 bits, floating point, `WAVE_FORMAT_EXTENSIBLE`; one or two channels. `PlayTone` works its samples out itself.
- Each sound (`TPlayedSound`) opens a wave device of its own, and Windows mixes them. `MM_WOM_DONE` comes to the window of `LfsNewWindow` when it has ended, and frees it. Opening takes some 10 ms, the first time 50 to 90.
- The volume is worked into the samples: `waveOutSetVolume` would change it for the whole program.
- The voice is SAPI's `SpVoice`, by late binding. Volume and speed are XML round each text, as a text waits while others are said with their own.
- `VoiceOf` finds a voice by the primary language of `LocaleNameToLCID`, and keeps the answer.
- Loading the speech takes 0.1 to 0.4 s: `Prepare` does it as a script loads whose text has `say(`.
- The functions give why nothing is heard, no exception. The runner logs each such text once for a script (`NotHeard`).
- Tried with Wine 10.0 and 11.23 without a sound device: tones and files give no error, speech is not implemented there.

## Drawings (`LfsUIDrawing.pas`, `LfsOverlay.pas`)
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

## Other projects (`TLfsUIShared`)
- It keeps the values projects share and what they tell each other, as JSON (`TLfsJs.HostJson`): every project has an engine of its own.
- The others are told by a timer (`Deliver`), when the call that said it has ended. So no script runs inside another's, and two that answer each other for ever leave the program running.
- The camera and the start lights are given back to LFS by the script that had them last (`CameraBy`, `LightsBy` of `TLfsUIShared`).
- A value goes with the project that set it (`DropValues`), as its game disconnects; not as its script is loaded again.
- `OnTold` gives a test what its project tells; a test's own messages have no runner (`From` nil).

## Implementation
- `LfsUIScriptNames`, `LfsUIScriptSignatures` and `LfsUIScriptHelp` give those tables to an editor, `LfsUIScriptEvents` and `LfsUIEventCode` an event's code; `LfsUIScriptCheck(Source)` compiles a script and returns its error.
- `LfsUIProjectTemplate` is a new project's text: a demo menu, an About menu, a Hud overlay with a clock, `LfsUIScriptTemplate` (a script with every event) and a test of them.

## Packets (`LfsUIPacketFields`)
- `PacketFields` tells the fields of each packet by a text: `UCID:b Action:b -2` is two bytes with a name and two that say nothing. The unit's head has the letters. A new InSim version: change it with `InSim.pas`.
- `LfsMultiTest` compares the bytes the fields take with the size of each record of `InSim.pas`.
- `LfsUIPacketFieldsJson` gives the fields as JSON, `LfsUIPacketBytes` makes a packet from them. The number of a list's items (`*#`) is the packet's fourth byte.
- `LfsUISetupJson`: the 120 bytes of `IS_SET` are a setup file's without its head, but with the gears in another order.

## Groups of projects (`TLfsUIProjectGroup`)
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

## Several projects on one connection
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

## A log shown (`TLfsLogView`)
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
- It is always owner-drawn, its rows as high as the font (`FitRows`). It fills a row with the brush it is given, so a program's theme can draw the ground itself ([the themes](themes.md#the-themes-themeui)).

## Debugging
- `Debugger` is the script's [`TLfsJsDebugger`](scripts.md#the-debugger-tlfsjsdebugger-lfsjsdebuggerpas), not `Enabled` at first. Its pauses go to the log.
- Events that come during a pause, and `setTimeout`'s functions, wait and run in order afterwards; `onTimer` ticks, `onGauges`, `onPhysics` and `onPacket` are dropped; `onPlaceholder` and `onCommand`, whose answer is wanted at once, are not called.
- `Reload` and the end of the run, asked for while paused, stop the script first.
