# Converting a script of LFSLapper

How a script written for LFSLapper (`.lpr`), and the settings of a server that runs it, become LfsUI projects. It is written for AI agents and for anyone who does it by hand. Compared with LFSLapper 8.0.0.2.

Read [AGENT.md](AGENT.md) and [LfsJsApi.md](LfsJsApi.md) first: this guide only tells what stands for what.

## The way to go
1. **Read all of the script** and what it includes. Its functions can be in another file: `includes\utils.lpr`, `includes\consts.lpr`, or another file named in `includes\addonsused.lpr`. Write down what it does for a player, not how.
2. **Look whether it is there already**: [what `LFSLapper.lpr` itself does](#what-lfslapper-does-by-itself) is, for the most part, a setting of one of the example projects; the [index](.projects/README.md) has the others. Set or extend that one instead of making a second.
3. **Tell the user what cannot come along** ([below](#what-has-no-counterpart)) before you write, when it is a part they would miss.
4. **Write the project anew from what it does.** Do not go through the script line by line: a large part of a `.lpr` opens and closes buttons one by one, which a screen does by itself.
5. **One project for each thing**, not one for the whole server: they run at once, and each can be switched off. Subs that several scripts call are copied into each.
6. **Write the test**, one check at least for each thing the script does, with `startLfs({ host: true })` and two players at least.
7. **Say that it needs host mode**, in the readme: LFSLapper reaches every player of the server, an LfsUI project only in [host mode](LfsUIRunner.md#host-mode).
8. **Mind the licence**: LFSLapper is under the GNU GPL, version 3, and with it the scripts it comes with: those of its folder `bin\default`, `LFSLapper.lpr` and all in `includes`. A project converted from one of them is under it too when it is passed on: say so in its readme, with who wrote the script (its first lines often tell). A script from elsewhere is its author's: ask for their leave. One the user wrote is their own.

## The biggest difference: who an event is about
LFSLapper has a *current player*: the event's, for whom `privMsg`, `openPrivButton` and `GetCurrentPlayerVar` work without a name. LfsUI has none. An event about a car gives its `plid`, one about a connection its `ucid`:

```
Event OnLap( $userName )                          function onLap(plid, lapTime) {
  privMsg( "Lap: " . NumToMSH(                      sendMessage(driverUCID(plid), "Lap: " + timeText(lapTime));
    GetCurrentPlayerVar("LapTime") ) );           }
EndEvent
```

- **From a car to its player** goes `driverUCID(plid)`, and from there `userName(ucid)`. Keep in memory by `plid` or `ucid`, in the database by the user name.
- **AI drivers** have the `ucid` of the connection they belong to: their messages would go to that player. Leave them out (`ai` of `onPlayerJoin`), as LFSLapper knows no AI drivers.
- **What an event does not give** (`GetCurrentPlayerVar("Car")`, `"Pos"`) comes from a function (`carModel(plid)`, `racePosition(plid)`) or from an earlier event: keep it in an object by `plid`, which `onPlayerJoin` fills and `onPlayerLeave` empties.
- **User names** are in small letters in LFSLapper's databases: compare them with `toLowerCase()`, or `COLLATE NOCASE` in SQL.

## The parts of a script
| In LFSLapper | In LfsUI |
|---|---|
| `Event`, `CatchEvent` | One function of the script for each event. Several `CatchEvent` of one event become one function that calls the parts |
| `CatchEvent OnLapperStart()` | The script's top-level code, with constants in the place of most `GlobalVar` |
| `Sub`, `EndSub` | `function` |
| `$MaxFloodLines = 4;` at the top, `GetConfigVar` | A constant with `// setting:` when a server's owner changes it, else a plain one |
| `include("./includes/x.lpr");` | Nothing: a project is one file |
| `Lang "EN" ... EndLang`, `langEngine("%{main_ban}%", $a)` | A table of texts, each with its languages: `ban: { en: "{name} was banned", el: "..." }`, `{name}` in place of `{0}` ([LfsJsApi.md](LfsJsApi.md), "Languages") |
| `GlobalVar $x` | `let x` at the top level |
| `SetCurrentPlayerVar("x", v)`, `SetPlayerVar(name, "x", v)` | A field of your object by `ucid` or `plid` |
| `SetStoredValue`, `GetStoredValue`, `GetStoredNum` | `saveData`, `loadData`: JSON |
| `SetUserStoredValue`, `SetUserStoredNum` and their `Get` | Look first whether the script sets the value back at a race start or in lap 1: then it is only memory, and a field of your object by `plid` is enough. Else the same, an object by user name; for many players, or a list of the best, a table with `dbExec` and `dbQuery`. `GetUserStoredNum` gives 0 for none: `?? 0` |
| `getlisttopuser(...)` | `SELECT ... ORDER BY ... LIMIT ?` |
| `UserGroupFromFile`, `MoveUserToGroup`, `UserInGroup` | A setting with a list in one text, `"bob, anna"`, or a `Set` that is saved |

**What the server has stored** can come along: its user copies `Databases\storedvalue.dbs` into the project's data folder, and `dbQueryFile("storedvalue.dbs", ...)` reads it. The tables are `fi_stored` (`key`, `value`) and `fi_user_value` (`key`, `userName`, `nickName`, `strval`, `numval`). [laptimes](.projects/laptimes.md#coming-from-lfslapper) takes over the lap records so, from `GripPB.dbs`.

## Events
| In LFSLapper | In LfsUI |
|---|---|
| `OnLapperStart` | Top-level code. The track is not known there yet: `onTrack` tells it |
| `OnConnect`, `OnDisConnect` | `onSessionStart(ucid)`, `onSessionEnd(ucid)`; the reason by `onPacket("CNL")`, byte 4. The names are not known yet as it starts: greet a player in the first `onTimer` in which `playerName(ucid)` is not `""` |
| `OnNameChange` | `onPlayerRename(ucid, name, oldName)` |
| `OnMSO` with `CASE "!cmd"` | `onCommand(ucid, name, params)`: `name` without the `!`, `params` the rest. Typed as `!cmd` too |
| `OnMSO` for what is said | `onChat(ucid, plid, name, text)` |
| `OnNewPlayerJoin`, also out of the garage | `onPlayerJoin`: a `plid` it knows already comes out of the garage |
| `OnNewJoinRequest` | `onJoinRequest`: `return false` keeps the driver out |
| `OnLeaveRace` | `onPlayerLeave` |
| `OnPit` (into the garage, Shift+P) | `onPacket("PLP")`, byte 3 the `plid`; in a test `packet("PLP", [0, 0, 0, plid])` |
| `OnBeginPit`, `OnEndPit`, `OnChangeTyres` | `onPit` (its `tyres`: `''` for one not changed), `onPitEnd` |
| `OnEnterPitLane`, `OnExitPitLane` | `onPitLane(plid, what)`, `what` `'exit'` for the second |
| `OnSplit1` to `OnSplit3`, `OnLap` | `onSplit(plid, split, ...)`, `onLap` |
| `OnRaceStart`, `OnQualStart`, `OnPracStart` | `onRaceStart(kind, ...)`, `kind` `'race'`, `'qualifying'`, `'practice'` |
| `OnRaceEnd` | `onRaceEnd` |
| `OnFinish`, `OnResult` | `onFinish`, `onResult`: it comes for a confirmed result only, `position` 0 for one that does not count |
| `OnChangePos` | `position` of `onCarUpdate`, compared with the last one. It is 0 at first |
| `OnNewGapPlayerBefore`, `...Behind` | The times of `onSplit` and `onLap` kept for each car, and compared ([reporter](.projects/reporter.md)) |
| `OnPB`, `OnSpbSplit1` ..., `OnSpbLast` | `onLap`, `onSplit`, compared with the bests you keep. A clean lap: [laptimes](.projects/laptimes.md) |
| `OnCarContact` | `onContact`. It has the speed at which they met in m/s, not each car's speed: keep that from `onCarUpdate` |
| `OnObjectHit`, `$DetectHitObject` | `onObjectHit`; the kind of object as LFS's number: `onPacket("OBH")` |
| `OnLapValidation` | `onHotlapViolation(plid, kind, ...)`: 0 `'ground'`, 1 `'wall'`, 4 `'speeding'`, 5 `'outOfBounds'` |
| `OnCarReset`, `OnMaxCarResets` | `onCarReset`, counted |
| `OnFalseStartL1`, `L2`, `OnFastDriveOnPitL1`, `L2` | `onPenalty(plid, old, new, reason)`: `reason` 3 is a false start, 4 speeding in the pit lane; `new` 1 and 5 are L1, 3 and 6 L2 |
| `OnBlueFlag`, `OnYellowFlag` | `onCarFlag(plid, 'blue' or 'yellow', raised)` |
| `OnCarStateChanged` | The speed of `onCarUpdate`, or `onPacket("CSC")` ([sessionstate](.projects/sessionstate.md)) |
| `OnVoteRestartChange` ... | `onPacket("VTN")`; [admin](.projects/admin.md) counts votes |
| `OnIdle1`, `OnIdle2`, `OnFlood`, `OnSwearWords1`, `2` | [admin](.projects/admin.md) does it; else the speed of `onCarUpdate`, `onChat` |
| `OnDriftScore`, `OnGoodDrift`, `OnAngleVelocity` | [drift](.projects/drift.md); else `heading` and `direction` of `onCarUpdate` |
| `OnAcceleration` | `Date.now()` at two speeds of `onCarUpdate`, with `setCarUpdateInterval(20)` ([testbench](.projects/testbench.md)) |
| `OnDistDone` | Metres between two `onCarUpdate`, summed |
| `OnButtonFunction` | Nothing: Shift+B and Shift+I are the program's |
| `OnInterfaceMode`, `OnTakeOverCar`, `OnCrossingChecker`, `OnREO`, `OnObjectInfo`, `OnAdminCommandReport` | `onPacket` with `CIM`, `TOC`, `UCO`, `REO`, `AXM`, `ACR`: by its bytes |
| `OnReceiveDiscordMessage` | None: a project writes to Discord, it does not read |

The bytes of packets are in LFS's own `docs\InSim.txt`. When you cannot read it, ask the user to copy it beside the project; do not write bytes from memory without saying so.

## Functions
| In LFSLapper | In LfsUI |
|---|---|
| `privMsg(text)`, `privMsg(userName, text)` | `sendMessage(ucid, text)`; the sounds have no counterpart |
| `globalMsg(text)` | `sendMessage(255, text)`; with texts by language one for each player |
| `cmdLFS("/spec " . name)` | `sendCommand`. Name a player by the **user** name (`/spec`, `/kick`, `/ban`, `/p_dt`): a player name fails with colours or spaces in it |
| `privRcm(text)`, `globalRcm(text)` | A screen with one large text; or `sendCommand("/rcm " + text)`, then `/rcm_ply <user>` or `/rcm_all`, and `/rcc_ply`, `/rcc_all` to take it off |
| `openPrivButton`, `closePrivButton`, `openGlobalButton`, `textPrivButton`, `openPrivTextButton` | A screen ([Buttons](#buttons)) |
| `GetListOfPlayerButtons` | `showing(ucid, screen)` |
| `GetListOfPlayers()`, `GetPlayerInfo(name)` | The objects you fill in `onSessionStart` and `onPlayerJoin`. With `"N"` they are sorted by player name: `sort((a, b) => a.name.localeCompare(b.name))` |
| `UserIsAdmin(name)` | `ucid === 0 \|\| isAdmin(ucid)` |
| `DelayedCommand(5, Sub)`, `PrivDelayedCommand` | `setTimeout(sub, 5000, ucid)`, in ms. `RemoveDelayedCommand` is `clearTimeout` with the number it gave; do that in `onSessionEnd` for what is a player's |
| `RegisterScheduleAction("0 0 0 * * * *", Sub)` | `formatDateTime("hh:nn")` in `onTimer`, compared with the last one so that it runs once |
| `RegisterNodeAction("BL1", 140, Enter, Leave)` | `node` of `onCarUpdate`: the numbers are the same ([below](#places-on-the-track)) |
| `RegisterZoneAction("id", "BL1", x, y, metres, Enter, Leave)` | The distance to `x`, `y` in `onCarUpdate` ([below](#places-on-the-track)) |
| `RegisterStreetAction` | The distance to the lines between its points, in `onCarUpdate` |
| `RegisterPlayerDetection`, `TrackUserDistance`, `GetAngle` | The places of two cars from `onCarUpdate`; `besides` in [LfsJsApi.md](LfsJsApi.md) tells ahead and beside |
| `JoinRequest(...)` to answer, to move a car | `onJoinRequest`; `moveCar(plid, x, y, heading, repair)` |
| `AddObject`, `RemoveObject` | `placeObject`, `removeObject` |
| `StartLightControl` | `setLights` |
| `SetPlayerHandicap`, `SetCarHandicap`, `SetAllowedMods`, `AllowedCars` | [admin](.projects/admin.md)'s settings; `sendCommand("/cars XFG+XRG")`, `/mods` |
| `Http(url)` | `webRequest`, to an `https` host whoever runs the project allows |
| `SendMessageToDiscord` | `tellProjects("news", { kind: "...", text })`, which [discord](.projects/discord.md) writes; or `webRequest` to a webhook |
| `NumToMSH`, `NumToMS` | A function of your own: `const timeText = (ms) => Math.floor(ms / 60000) + ":" + ((ms % 60000) / 1000).toFixed(3).padStart(6, "0")` |
| `ToPlayerUnit`, `ToKph`, `ToMph`, `GetCurrentPlayerVar("UnitSpeed")` | Speeds are km/h; `* 0.621371` for mph. LFS does not tell which one a player uses: a setting for all, `const UNIT = "km/h"; // setting: Speeds in [km/h, mph]`. LFSLapper shows them with two decimals |
| `StripLfsColor(text)` | `text.replace(/\^\d/g, "")` |
| `GetLengthTrack(name)` | `trackPath()?.length`, in metres, for the track that is on |
| `GetLongTrackName(name)` | A table of your own |
| `WriteLine`, `Write`, `Debug` | `log` |
| `Reload`, `TermLapper` | None: LfsUI Runner's *Reload* and *Run in LFS*, or `/i run <project> reload` |

## What an event does not tell: `GetPlayerVar`, `GetLapperVar`
| In LFSLapper | In LfsUI |
|---|---|
| `NickName`, `UserName`, `Car` | `playerName(ucid)`, `userName(ucid)`, `carModel(plid)` |
| `Pos` on the track, `CurrLap`, `InstantSpeed`, `CurrNode`, `X`, `Y`, `Heading`, `Direction` | `position`, `lap`, `speed`, `node`, `x`, `y`, `heading`, `direction` of `onCarUpdate` |
| `Z` | `trackPath().nodes[node].z`, the road's height there |
| `PosAbs`, `PBLapTime`, `Laps`, `Dist` | Your own, or those of [laptimes](.projects/laptimes.md): the message `bestLapsWanted` |
| `LapTime`, `Split1` ..., `SplitTime` | The parameters of `onLap`, `onSplit`. A sector is the difference of two splits |
| `LapsDone` | `lapsDone` of `onLap`; between two laps the last one, 0 from a race start on. Or `lap` of `onCarUpdate`, less 1 |
| `OnTrack` | A car of the player is among your objects by `plid`, and not in the garage (`PLP`) |
| `PitStops`, `PitTime`, `Fuel` | `onPit`, `onPitEnd`, `carDetails(plid)` |
| `P_Mass`, `P_Tres` | `carDetails(plid)`: `addedMass`, `restriction` |
| `FinishedPos`, `RaceTotalTime`, `PenaltyNew` | `onResult`, `onPenalty` |
| `PlayerFlags`, `NumberPlate`, `SkinName` | `onPacket("NPL")`: bytes 6 and 7, 32 to 39, 44 to 59; the plid is byte 3 |
| `LFS_Language`, `IdLang` | `playerLanguage(ucid)` |
| `UCID`, `PLID` | `ucid`, `plid` |
| `ShortTrackName` | `trackName()`; `onTrack` tells of each new one |
| `HostName` | None: a setting, or left out |
| `RaceLaps`, `RaceMins`, `RaceInProg` | Kept from `onRaceStart` and `onRaceEnd` |
| `NbPlayersOnTrack`, `NumConns` | Your objects, counted |
| `ShortTime`, `LongTime`, `ShortDate` | `formatDateTime("hh:nn")`, `"hh:nn:ss"`, `"dd/mm/yyyy"` |
| `MustPit`, `CanVote`, `Weather`, `Wind` ... | `onPacket("RST")`, `onPacket("STA")`, by their bytes |
| `WR`, `PSDistance` ..., `GetWR`, `GetListOfMods` | Nothing ready. They come from LFS World and LFS's web API, which a script can ask by `webRequest` with the user's own key (`www.lfsworld.net`, `id.lfs.net`, `api.lfs.net`) |

## Units
| | In LFSLapper | In LfsUI |
|---|---|---|
| Places | metres | The same, `x` and `y`, with their fractions |
| Directions | degrees, 0 north, anticlockwise, -180 to 180 | The same way round, 0 to 360 |
| A car's speed | km/h | km/h in `onCarUpdate`; m/s in contacts and hits |
| Times | ms | ms |
| A button's place and size | 0 to 200 | Twice that in a layout: 0 to 400 |
| A button's format | the sum of `ISB_...` | The same numbers in `bstyle`, with 8 for one to click, which LFSLapper adds by itself |

## Buttons
A script opens buttons one by one, by a name of its own, and closes them by a list of names (`"welc&pos&clos"`). Here a screen has them, and the script only gives their texts.

- **What is opened together** becomes one `<screen>`: `kind="menu"` when it is closed by a click, `kind="overlay"` when it stays while driving.
- **`openPrivButton(name, left, top, width, height, spacing, seconds, format, text, Sub)`** becomes an `<element>` with an ID you choose, `left`, `top`, `width` and `height` **doubled**, and `bstyle` the format.
- **Its text**, when it changes, is `{name}` in the layout and `setValue(ucid, name, text)` in the script; `textPrivButton` is `setValue` too. Set the values before `show(ucid, screen)`.
- **`%nl%` in a text** begins a new line. LFS's buttons have one line, so that is an element for each: the lines are as high as `height` and lie `spacing` below each other, which can be less, on a panel of `spacing * (lines - 1) + height`. Without `%nl%` the spacing has no use.
- **`%at%` between texts** shows them in turn: set the value anew in a `setInterval`.
- **`seconds`**, when it is not -1: `setTimeout(hide, 1000 * seconds, ucid, screen)`, its number kept for the `ucid`, so that `clearTimeout` takes it back when the screen is shown anew or the player leaves. When only some buttons of a screen go, set their values to `""` instead; one with a background needs a screen of its own.
- **The Sub it calls** (`$KeyFlags, $id`) is the function named in `onclick`: `function closeClick(ucid, clickId, cflags)`. The flags are the same: 1 left, 2 right, 4 Ctrl, 8 Shift. A button that only closes needs no code: `onclick="close"`.
- **`openPrivTextButton`** is an element with `ontype`: its function gets the text typed.
- **`openGlobalButton`** is a screen with `autoshow="1"`, or `show(255, name)`; the same text for all is `setGlobal(name, text)`. Who joins later sees an `autoshow` screen by itself, and any other with `show` in `onSessionStart`.
- **As many rows as a list is long**: give the screen a fixed number of rows, and an empty text to those not needed.
- **A colour or format made in the script** goes into the text (`^1`), as `bstyle` is fixed.
- **Buttons under each other only for looks** (one for the back, one for the frame, one twice for more contrast) are one `panel`. LFS has 240 buttons, for all projects together.

## Places on the track
A car is not seen everywhere: at 200 km/h it drives 5 metres between two updates. LFSLapper asks whether it is at the node or in the zone just then, and can miss it. Look at the way since the last update instead, with the car's last `node`, `x` and `y` kept in its object:

```js
let nodes = 0; // of the track's path; 0 for a track without one

// The path is long to read: once for each track
function onTrack() {
  nodes = trackPath()?.nodes.length ?? 0;
}

// Whether going from one node to another passes "at", over the finish line too
function passed(from, to, at) {
  const step = (a, b) => (nodes ? (b - a + nodes) % nodes : b - a);
  return from !== to && step(from, to) < 20 && step(from, at) > 0 && step(from, at) <= step(from, to);
}

// Whether going from one place to another comes into a zone { x, y, radius }
function through(zone, from, to) {
  const dx = to.x - from.x;
  const dy = to.y - from.y;
  const part = ((zone.x - from.x) * dx + (zone.y - from.y) * dy) / (dx * dx + dy * dy || 1);
  const near = Math.min(Math.max(part, 0), 1);
  return Math.hypot(from.x + near * dx - zone.x, from.y + near * dy - zone.y) <= zone.radius;
}
```

- **A car that was put somewhere** (`onPlayerJoin`, `onCarReset`) has not driven there: forget its last place, so that nothing is passed.
- **The list of places** (`RegisterNodeAction("AS1", 137, RadarTrap1)`, a line for each) becomes an object by track, looked up with `trackName()`. Keep what the Sub stands for: `const TRAPS = { AS1: [{ node: 137, kind: "trap", number: 1 }, ...] }`. One Sub at two nodes shares what it stores.
- **Into and out of a zone**: keep in the car's object whether it was inside, and act when that changes.
- **A speed at a place** wants more updates: `setCarUpdateInterval(50)` in the top-level code.
- **LFS changed some tracks**: numbers and places written for an older LFS are to be tried on the track. Say so to the user.

## The script's language and JavaScript
| In a `.lpr` | JavaScript | |
|---|---|---|
| `"a" . $b` | `"a" + b`, or `` `a${b}` `` | |
| `$x == "1"` | `x === 1` | Player variables are often texts there; here events give numbers |
| `IF( ... ) THEN ... ELSE ... ENDIF` | `if (...) { ... } else { ... }` | |
| `FOREACH( $p IN $list ) ... $p["value"]` | `for (const p of list)` | |
| `$list[$i,"NickName"]` | `list[i].name` | An array of objects |
| `$a & 2`, `$a \| 64` | The same | `^` is a power there: `a ** b` |
| `mod($a, $b)`, `round($x, 2)` | `a % b`, `x.toFixed(2)` | `toFixed` gives a text |
| `subStr($t, $from, $count)` | `t.slice(from, from + count)` | |
| `split($t, "_", 0)` | `t.split("_")[0]` | |
| `ToNum($x)`, `IsNum($x)` | `Number(x)`, `Number.isFinite(Number(x))` | |
| `RandomNum($a, $b)` | `a + Math.random() * (b - a)` | A fraction, there too: `Math.floor` for whole numbers |
| `const MY_CONST 12;` | `const MY_CONST = 12;` | It is put in as text there: `2 + 89` without brackets |
| `myapp()` and `MyApp()` are one Sub | They are two functions here | Names of variables have to match as well |

## What LFSLapper does by itself
Much of `LFSLapper.lpr` is settings. Most of them are settings of an example project too, chosen in *Settings* of LfsUI Runner, without a script:

| In `LFSLapper.lpr` | In LfsUI |
|---|---|
| `$OnIdleTimeout1`, `2`, `$IdleExclude` | [admin](.projects/admin.md): `IDLE_TIME`, `IDLE_SPARED`. The host and admins are spared too |
| `$MaxFloodLines`, `$SwearWordsList`, `$SwearWordsMax` | `FLOOD_LINES`, `BAD_WORDS`, `WARNINGS`, `SENT_AWAY` |
| `$VoteRestart`, `$VoteQualify`, `$VoteEnd`, `$InRaceLapsVoteMinMax` | `VOTE_RESTART`, `VOTE_QUALIFY`, `VOTE_END`; `VOTE_LAPS` for the last lap votes are taken in, there is none for the first |
| `$AutoRestartRaceSec` | `NEXT_RACE` |
| `$EnableRotation`, `$RotateTracks`, `$RotateCars`, `$RotateEveryNbRaces` | `TRACKS`, `CARS`, `MODS`, `TRACK_RACES` |
| `$HandicapCars`, `$HandicapCarsTracks`, `$HandicapUsers` | `HANDICAPS`: `XRT:50:5, XRT/AS1:20:0, @bob:30:10`. The added mass and restriction are given to the driver, not asked for |
| `$Auth1` ..., `$AuthAllowPlayer`, `$AuthMinPlayer` | `ENTRY`, `ENTRY_FROM`: one level, any one of the times is enough. It needs [laptimes](.projects/laptimes.md) |
| `$AdminFile` | LFS's own admins |
| `$GripDatabase`, `!top`, `!stats` | [laptimes](.projects/laptimes.md), its records taken over |
| `$DriftDatabase`, `!drf`, `$MinimumDriftSpeed` ... | [drift](.projects/drift.md); its scores are counted in another way, so old ones are of no use |
| Players' statistics | [career](.projects/career.md) |
| `$PitWindowStart`, `$PitWindowStop`, `!pit` | Nothing ready: `onPit` and `onLap` |
| `$SwapSide`, `$AutoGears`, `$HelpBrake` ... (controls asked for) | Nothing ready: the player's flags in `onPacket("NPL")` and `onPacket("PFL")` |

## What has no counterpart
- **Discord messages read**, FTP, mail.
- **Files anywhere**: a script has its own data only (`saveData`, the database), and reads databases its user puts there.
- **Another host or LFSLapper's own console**: `GroupCmdLfs`, `Write`.
- **Sounds with a message**, and a player's choice of km/h or mph.
- **IP addresses and bans by them.** LFS's `/ban` is there.

## Before you hand it over
- The test passes, and the check finds no error (sections 8 and 9 of [AGENT.md](AGENT.md)).
- The readme has a table of what differs from the script, who wrote that, and its licence.
- What you could not try, such as places on a track or what LFS does with a command, is said to the user: only LFS shows it.
