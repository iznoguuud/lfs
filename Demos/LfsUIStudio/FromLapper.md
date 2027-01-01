# Converting a script of LFSLapper

How a script written for LFSLapper (`.lpr`), and the settings of a server that runs it, become LfsUI projects. It is written for AI agents and for anyone who does it by hand. Compared with LFSLapper 8.0.0.2.

Read [AGENTS.md](AGENTS.md) and [LfsJsApi.md](LfsJsApi.md) first: this guide only tells what stands for what.

## The way to go
1. **Read all of the script** and what it includes. Its functions can be in another file: `includes\utils.lpr`, `includes\consts.lpr`, or another file named in `includes\addonsused.lpr`. Write down what it does for a player, not how.
2. **Look whether it is there already**: *File > Import from LFSLapper* of LfsUI Runner takes over [what LfsUI has as settings](LfsUIRunner.md#import-from-lfslapper), and lists the scripts that are left. What [`LFSLapper.lpr` itself does](#what-lfslapper-does-by-itself) is, for the most part, a setting of one of the example projects; the [index](.projects/README.md) has the others. Set or extend that one instead of making a second.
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

- **From a car to its player** goes `driverUCID(plid)`, and from there `userName(ucid)`. Keep in memory by `plid` or `ucid`, in the database by `driverKey(plid)`: the user name in small letters, for an AI driver `?` and the name.
- **AI drivers** have the `ucid` of the connection they belong to: their messages would go to that player. Leave them out (`ai` of `onPlayerJoin`), as LFSLapper does: it has no events for them. Its `$DisableAI` is `return !data.ai;` in `onJoinRequest`, or `AI_DRIVERS` of [admin](.projects/admin.md).
- **What an event does not give** (`GetCurrentPlayerVar("Car")`, `"Pos"`) comes from a function (`carModel(plid)`, `racePosition(plid)`) or from an earlier event: keep it in an object by `plid`, which `onPlayerJoin` fills and `onPlayerLeave` empties.
- **User names** are in small letters in LFSLapper's databases: so are the keys of `driverKey` and `playerKey`; compare `userName(ucid)` with `toLowerCase()`, or `COLLATE NOCASE` in SQL.

## The parts of a script
| In LFSLapper | In LfsUI |
|---|---|
| `Event`, `CatchEvent` | One function of the script for each event. Several `CatchEvent` of one event become one function that calls the parts |
| `CatchEvent OnLapperStart()` | The script's top-level code, with constants in the place of most `GlobalVar` |
| `Sub`, `EndSub` | `function` |
| `$MaxFloodLines = 4;` at the top, `GetConfigVar` | A constant with `// setting:` when a server's owner changes it (`// secret:` for a key, a password or a webhook, which the log does not show), else a plain one |
| `include("./includes/x.lpr");` | Nothing: a project is one file |
| `Lang "EN" ... EndLang`, `langEngine("%{main_ban}%", $a)` | A table of texts, each with its languages: `ban: { en: "{name} was banned", el: "..." }`, `{name}` in place of `{0}`, given to `setTexts` and sent as `sendMessage(ucid, ["ban", { name }])` ([LfsJsApi.md](LfsJsApi.md), "Languages") |
| `GlobalVar $x` | `let x` at the top level |
| `SetCurrentPlayerVar("x", v)`, `SetPlayerVar(name, "x", v)` | A field of your object by `ucid` or `plid` |
| `SetStoredValue`, `GetStoredValue`, `GetStoredNum` | `saveData`, `loadData`: JSON |
| `SetUserStoredValue`, `SetUserStoredNum` and their `Get` | Look first whether the script sets the value back at a race start or in lap 1: then it is only memory, and a field of your object by `plid` is enough. Else the same, an object by user name; for many players, or a list of the best, a table with `dbExec` and `dbQuery`. `GetUserStoredNum` and `GetStoredNum` give -1 for none: `?? -1`, or look what the script does with it |
| `getlisttopuser(...)` | `SELECT ... ORDER BY ... LIMIT ?` |
| `UserGroupFromFile`, `MoveUserToGroup`, `UserInGroup` | A setting with a list in one text, `"bob, anna"`, or a `Set` that is saved |

**What the server has stored** can come along: its user copies `Databases\storedvalue.dbs` into the project's data folder, and `dbQueryFile("storedvalue.dbs", ...)` reads it. The tables are `fi_stored` (`key`, `value`) and `fi_user_value` (`key`, `userName`, `nickName`, `strval`, `numval`). [laptimes](.projects/laptimes.md#coming-from-lfslapper) takes over the lap records so, from `GripPB.dbs`.

## Events
| In LFSLapper | In LfsUI |
|---|---|
| `OnLapperStart` | Top-level code. The track is not known there yet: `onTrack` tells it |
| `OnConnect`, `OnDisConnect` | `onSessionStart(ucid)`, `onSessionEnd(ucid)`; the reason by `onPacket("CNL")`, its `Reason`. The names are not known yet as it starts: greet a player in the first `onTimer` in which `playerName(ucid)` is not `""` |
| `OnNameChange` | `onPlayerRename(ucid, name, oldName)` |
| `OnMSO` with `CASE "!cmd"` | `onCommand(ucid, name, params)`: `name` without the `!`, `params` the rest. Typed as `!cmd` too |
| `OnMSO` for what is said | `onChat(ucid, plid, name, text)` |
| `OnNewPlayerJoin`, also out of the garage | `onPlayerJoin`: a `plid` it knows already comes out of the garage |
| `OnNewJoinRequest` | `onJoinRequest`: `return false` keeps the driver out |
| `OnLeaveRace` | `onPlayerLeave` |
| `OnPit` (into the garage, Shift+P) | `onPacket("PLP")`, its `PLID`; in a test `packet("PLP", { PLID: plid })` |
| `OnBeginPit`, `OnEndPit`, `OnChangeTyres` | `onPit` (its `tyres`: `''` for one not changed), `onPitEnd` |
| `OnEnterPitLane`, `OnExitPitLane` | `onPitLane(plid, what)`, `what` `'exit'` for the second |
| `OnSplit1` to `OnSplit3`, `OnLap` | `onSplit(plid, split, ...)`, `onLap` |
| `OnRaceStart`, `OnQualStart`, `OnPracStart` | `onRaceStart(kind, ...)`, `kind` `'race'`, `'qualifying'`, `'practice'` |
| `OnRaceEnd` | `onRaceEnd` |
| `OnFinish`, `OnResult` | `onFinish`, `onResult`: it comes for a confirmed result only, `position` 0 for one that does not count |
| `OnChangePos` | `position` of `onCarUpdate`, compared with the last one. It is 0 at first |
| `OnNewGapPlayerBefore`, `...Behind` | `onGap(plidAhead, plidBehind, gap, laps, split)`, once for the two |
| `OnSpbSplit1` ..., `OnSpbLast` | They come at every split and lap, not at a best only: `onSplit`, `onLap`, compared with the best you keep |
| `OnPB` | `onBestLap(plid, lapTime, before, isBest)`, for a split `onBestSplit(plid, split, ...)`: of clean laps, since the program connected. For bests kept longer `onLap` and the database, as in [laptimes](.projects/laptimes.md) |
| `OnCarContact` | `onContact`. It has the speed at which they met in m/s, not each car's speed: keep that from `onCarUpdate` |
| `OnObjectHit`, `$DetectHitObject` | `onObjectHit`; the kind of object as LFS's number: `onPacket("OBH")` |
| `OnLapValidation` | `onHotlapViolation(plid, kind, ...)`: 0 `'ground'`, 1 `'wall'`, 4 `'speeding'`, 5 `'outOfBounds'` |
| `OnCarReset`, `OnMaxCarResets` | `onCarReset(plid, moved)`, counted; [admin](.projects/admin.md) does it (`RESETS`) |
| `OnFalseStartL1`, `L2`, `OnFastDriveOnPitL1`, `L2` | `onPenalty(plid, old, new, reason)`: `reason` 3 is a false start, 4 speeding in the pit lane; `new` 1 and 5 are L1, 3 and 6 L2. While a drive-through is open LFS gives no other penalty for speeding: `onHotlapViolation` with `'speeding'` comes each time |
| `OnBlueFlag`, `OnYellowFlag` | `onCarFlag(plid, 'blue' or 'yellow', raised)` |
| `OnCarStateChanged` | The speed of `onCarUpdate`, or `onPacket("CSC")` ([sessionstate](.projects/sessionstate.md)) |
| `OnVoteRestartChange` ... | `onPacket("VTN")`; [admin](.projects/admin.md) counts votes |
| `OnIdle1`, `OnIdle2`, `OnFlood`, `OnSwearWords1`, `2` | [admin](.projects/admin.md) does it; else `onIdle(plid, seconds)`, not in the pits, and `onChat` |
| `OnDriftScore`, `OnGoodDrift`, `OnAngleVelocity` | [drift](.projects/drift.md); else `heading` and `direction` of `onCarUpdate` |
| `OnAcceleration` | `Date.now()` at two speeds of `onCarUpdate`, with `setCarUpdateInterval(20)` ([testbench](.projects/testbench.md)) |
| `OnDistDone` | Metres between two `onCarUpdate`, summed |
| `OnButtonFunction` | Nothing: Shift+B and Shift+I are the program's |
| `OnInterfaceMode`, `OnTakeOverCar`, `OnCrossingChecker`, `OnREO`, `OnObjectInfo`, `OnAdminCommandReport` | `onPacket` with `CIM`, `TOC`, `UCO`, `REO`, `AXM`, `ACR`: by the names of their fields (`packetFields`) |
| `OnReceiveDiscordMessage` | [discord](.projects/discord.md) reads the channel with a bot's token: chat, questions, commands. An answer of your own is one more function in its `ANSWERS` |

What the fields of a packet mean is in LFS's own `docs\InSim.txt`. When you cannot read it, ask the user to copy it beside the project; do not write numbers from memory without saying so.

## Functions
| In LFSLapper | In LfsUI |
|---|---|
| `privMsg(text)`, `privMsg(userName, text)` | `sendMessage(ucid, text)`, with a sound of LFS's `sendMessage(ucid, text, "error")` ([LfsJsApi.md](LfsJsApi.md), "Sounds") |
| `globalMsg(text)` | `sendMessage(255, text)`; a text of `setTexts` goes to each player in their language |
| `cmdLFS("/spec " . name)` | `sendCommand`. Name a player by the **user** name (`/spec`, `/kick`, `/ban`, `/p_dt`): a player name fails with colours or spaces in it |
| `privRcm(text)`, `globalRcm(text)` | A screen with one large text; or `sendCommand("/rcm " + text)`, then `/rcm_ply <user>` or `/rcm_all`, and `/rcc_ply`, `/rcc_all` to take it off |
| `openPrivButton`, `closePrivButton`, `openGlobalButton`, `textPrivButton`, `openPrivTextButton` | A screen ([Buttons](#buttons)) |
| `GetListOfPlayerButtons` | `showing(ucid, screen)` |
| `GetListOfPlayers()`, `GetPlayerInfo(name)` | The objects you fill in `onSessionStart` and `onPlayerJoin`. With `"N"` they are sorted by player name: `sort((a, b) => a.name.localeCompare(b.name))` |
| `UserIsAdmin(name)` | `ucid === 0 \|\| isAdmin(ucid)` |
| `DelayedCommand(5, Sub)`, `PrivDelayedCommand` | `setTimeout(sub, 5000, ucid)`, in ms. `RemoveDelayedCommand` is `clearTimeout` with the number it gave; do that in `onSessionEnd` for what is a player's |
| `RegisterScheduleAction("0 0 0 * * * *", Sub)` | `everyDay("0:00", sub)`; on some days `everyDay("Fri 0:00", sub)`, `"1st 0:00"`, `"1st Jan 0:00"`; for one year alone a look at `new Date()` in it, for each hour `setInterval`. Host commands alone: `DAILY` of [admin](.projects/admin.md) |
| `RegisterNodeAction("BL1", 140, Enter, Leave)` | In `onTrack`: `const { x, y } = trackPath().nodes[140]; watchPlace("trap", { x, y, radius: 20 })`, then `onPlace(plid, name, inside, speed)`. The numbers of the nodes are the same ([below](#places-on-the-track)) |
| `RegisterZoneAction("id", "BL1", x, y, metres, Enter, Leave)` | `watchPlace("id", { x, y, radius: metres })`, then `onPlace` |
| `RegisterStreetAction` | `watchPlace("id", { points: [{ x, y }, ...], radius })`, then `onPlace` |
| `GetPlayerSetup(name)` | `setupValues(setup)` of `onSetup`, kept from there: `BrakeBalance` is `brakeBalance`, `RearLeftCamber` `rear.camber[0]`. Setups held to limits: [scrutineer](.projects/scrutineer.md) |
| `GetListOfMods`, `UpdateListOfMods`, `GetModInfo` | [mods](.projects/mods.md) asks LFS for them: the message `modsWanted`, or `/i mods <words>` |
| `RegisterPlayerDetection`, `TrackUserDistance`, `GetAngle` | The places of two cars from `onCarUpdate`; `besides` in [LfsJsApi.md](LfsJsApi.md) tells ahead and beside |
| `JoinRequest(...)` to answer, to move a car | `onJoinRequest`; `moveCar(plid, x, y, heading, repair)` |
| `AddObject`, `RemoveObject` | `placeObject`, `removeObject` |
| `StartLightControl` | `setLights`; switched in a menu: [marshal](.projects/marshal.md) |
| `SetPlayerHandicap`, `SetListAllowedMods`, `SetAllowedCars` (`SetCarHandicap` and `AllowedPlayerCars` do nothing in 8.0.0.2) | [admin](.projects/admin.md)'s settings; `sendCommand("/cars XFG+XRG")`, `/mods`; an admin gives handicaps and allows cars and mods in the menu too (`/i admin handicaps`, `cars`, `mods`) |
| `Http(url)` | `webRequest`, to an `https` host whoever runs the project allows |
| `SendMessageToDiscord` | `tellProjects("news", { kind: "...", text })`, which [discord](.projects/discord.md) writes, a table too; or `webRequest` to a webhook |
| `NumToMSH`, `NumToMS` | A function of your own: `const timeText = (ms) => Math.floor(ms / 60000) + ":" + ((ms % 60000) / 1000).toFixed(3).padStart(6, "0")` |
| `ToPlayerUnit`, `ToKph`, `ToMph`, `GetCurrentPlayerVar("UnitSpeed")` | `speedText(ucid, kmh)`, with the units; the number alone with `false` as the third argument; `{units}` on a screen. A player chooses with `/i run units mph`. Whole numbers: LFSLapper shows two decimals |
| `StripLfsColor(text)` | `text.replace(/\^\d/g, "")` |
| `GetLengthTrack(name)` | `trackPath()?.length`, in metres, for the track that is on |
| `GetLongTrackName(name)` | A table of your own |
| `WriteLine`, `Write`; `Debug`, which tells admins who switched it on | `log` |
| `Reload`, `TermLapper`, the command `!reload` | None: LfsUI Runner's *Reload* and *Run in LFS*, or `/i run <project> reload` |
| `SetConfigVar` | None: a script does not change its settings. An admin does, [in LFS too](LfsUIRunner.md#settings-from-inside-lfs), by a menu or `/i run <project> <NAME> <value>`, and they are kept; `showSettings(ucid)` opens that menu |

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
| `PitWork`, a text | `onPit`: `repairs`, an array of the places (`"frontLeft"`, `"bodyMajor"`), `tyres`, `fuelAdded`. That the setup was changed: bit 16 of `Work` of `packetFields`, in `onPacket("PIT")` |
| `P_Mass`, `P_Tres` | `carDetails(plid)`: `addedMass`, `restriction` |
| `FinishedPos`, `RaceTotalTime`, `PenaltyNew` | `onResult`, `onPenalty` |
| `PlayerFlags` | `carDetails(plid).controls`, names of them |
| `NumberPlate`, `SkinName` | `onPacket("NPL")`: `Plate`, `SName` of `packetFields`, with `PLID` |
| `LFS_Language`, `IdLang` | `playerLanguage(ucid)` |
| `UCID`, `PLID` | `ucid`, `plid` |
| `ShortTrackName` | `trackName()`; `onTrack` tells of each new one |
| `HostName` | None: a setting, or left out |
| `RaceLaps`, `RaceMins`, `RaceInProg` | Kept from `onRaceStart` and `onRaceEnd` |
| `NbPlayersOnTrack`, `NumConns` | Your objects, counted |
| `ShortTime`, `LongTime`, `ShortDate` | `formatDateTime("hh:nn")`, `"hh:nn:ss"`, `"dd/mm/yyyy"` |
| `MustPit`, `CanVote`, `Weather`, `Wind` ... | `onPacket("RST")`, `onPacket("STA")`, their `Flags`, `Weather`, `Wind` |
| `WR`, `PSDistance` ..., `GetWR` | [laptimes](.projects/laptimes.md#lfs-world) shows them; how it asks LFS World is in its script (`askWorld`), with the user's own key |
| `GetListOfMods` | [mods](.projects/mods.md) tells the name of each mod that is driven or asked for, from the same web API of LFS, with the user's own key: `getShared("carNames")?.[car]`. For all of them at once, or more than the name, see how its script asks (`askNext`) |

## Units
| | In LFSLapper | In LfsUI |
|---|---|---|
| Places | metres | The same, `x` and `y`, with their fractions |
| Directions | degrees, 0 north, anticlockwise: `Heading` -180 to 180, `Direction` 0 to 360 | The same way round, both 0 to 360 |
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
The runner looks after them: `watchPlace` names a place, `onPlace` tells who comes into it and who leaves it ([LfsJsApi.md](LfsJsApi.md), "Places"). LFSLapper asks whether a car is there just then, and can miss a fast one; the runner looks at the way since the last update.

```js
const TRAPS = { AS1: [{ node: 137, limit: 120 }], BL1: [{ x: -152, y: 372, radius: 15, limit: 80 }] };

function onTrack(track) {
  const { nodes = [] } = trackPath() ?? {};
  (TRAPS[track] ?? []).forEach(({ node, x, y, radius = 20 }, i) => {
    const place = node === undefined ? { x, y } : nodes[node];
    if (place) watchPlace(String(i), { x: place.x, y: place.y, radius });
  });
}

function onPlace(plid, name, inside, speed) {
  const { limit } = TRAPS[trackName()][name];
  if (inside && speed > limit) sendMessage(driverUCID(plid), `Too fast: ${speedText(driverUCID(plid), speed)}`);
}
```

- **The list of places** (`RegisterNodeAction("AS1", 137, RadarTrap1)`, a line for each) becomes an object by track, as above. Keep what the Sub stands for: `{ node: 137, kind: "trap", number: 1 }`. One Sub at two nodes shares what it stores.
- **A speed at a place** is that of the next update; to have it closer it wants more updates: `setCarUpdateInterval(50)` in the top-level code.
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
Much of `LFSLapper.lpr` is settings. Most of them are settings of an example project too, chosen in *Settings* of LfsUI Runner, or [in LFS](LfsUIRunner.md#settings-from-inside-lfs) by an admin, without a script. *File > Import from LFSLapper* there [takes them over](LfsUIRunner.md#import-from-lfslapper) by this table. A setting whose event gives LFS no command, as some are commented out in `LFSLapper.lpr`, keeps nobody from anything there: it is off here.

| In `LFSLapper.lpr` | In LfsUI |
|---|---|
| `$OnIdleTimeout1`, `$OnIdleTimeout2`, `$IdleExclude` | [admin](.projects/admin.md): `IDLE_TIME`, `IDLE_SPARED`. The host and admins are spared too |
| `$MaxFloodLines`, `$MaxFloodLinesTime`, `$SwearWordsList`, `$SwearWordsMax` | `FLOOD_LINES`, in 5 seconds, `BAD_WORDS`, `WARNINGS`, `SENT_AWAY` |
| `$VoteRestart`, `$VoteQualify`, `$VoteEnd`, `$InRaceLapsVoteMinMax` | `VOTE_RESTART`, `VOTE_QUALIFY`, `VOTE_END`; `VOTE_FROM` and `VOTE_LAPS` for the laps between which votes are taken |
| `$AutoRestartRaceSec`, `$AutoRestartOnFirstFinished` | `NEXT_RACE`, counted from the last car home, or 3 minutes after the winner |
| `$EnableRotation`, `$RotateTracks`, `$RotateCars`, `$RotateEveryNbRaces` | `TRACKS`, `CARS`, `MODS`, `TRACK_RACES` |
| `$HandicapCars`, `$HandicapCarsTracks`, `$HandicapUsers` | `HANDICAPS`: `XRT:50:5, XRT/AS1:20:0, @bob:30:10`. The added mass and restriction are given to the driver, not asked for |
| `$Auth1` ..., `$AuthAllowPlayer`, `$AuthMinPlayer`, `!auth` | `LEVELS`, `ENTRY`, `ENTRY_FROM`, `/i level`: `+` for `&`, a comma for `\|`. `$Auth1 = "Bronze,XFG:BL1:1.45.00"` is `Bronze = XFG:BL1:1:45.00`, and `$AuthAllowPlayer = "Auth2\|@bob"` is `ENTRY` `Silver, @bob`. It needs [laptimes](.projects/laptimes.md) |
| `$AdminFile` | LFS's own admins |
| `$GripDatabase`, `!top`, `!stats` | [laptimes](.projects/laptimes.md), its records taken over |
| `$DriftDatabase`, `!drf`, `$MinimumDriftSpeed` ... | [drift](.projects/drift.md); its scores are counted in another way, so old ones are of no use |
| Players' statistics | [career](.projects/career.md) |
| `$PitWindowStart`, `$PitWindowStop` | [admin](.projects/admin.md): `PIT_FROM`, `PIT_TO`, with a penalty (`PENALTY`) |
| `$MaxCarResets` | `RESETS`, the same penalty, for those past the number; in `LFSLapper.lpr` every reset after the first lap brings a drive-through: that is `RESETS` 0 |
| `$MaxFastDriveOnPit` | `PIT_SPEEDING`, how often it is let pass, then to spectate: `$MaxFastDriveOnPit = 2` is `PIT_SPEEDING` 1. LFSLapper counts LFS's penalties, so not a time while one is open; what it does then is commented out |
| `!gui`, `!ll` | [admin](.projects/admin.md#the-next-race): `/i admin race`, `track`, `cars`, `layouts` |
| `!ctrack`, `!hc` | `/i admin track`; `/i admin handicaps`, where an admin gives them: a driver's own are LFS's, in its garage |
| `!mins`, `!kms` of `race_duration.lpr` | `RACE_TIME` and `RACE_KM`, or `45m` and `100km` as the length in `/i admin race`. `!mins 45 3` is `RACE_TIME` 45 and `EXTRA_LAPS` 3; `!mins 45` alone has one lap more there too, `EXTRA_LAPS` 1. The km are whole laps, none shorter, where LFSLapper adds one, and are counted anew on each track |
| `pit_reminder.lpr` | `STOPS`, the number each driver has to make, which they see all the time, with seconds for those not made |
| `$AutoGears`, `$Shifter`, `$HelpBrake`, `$AxisClutch`, `$AutoClutch`, `$Mouse`, `$CustomView` (controls asked for) | `CONTROLS`: `"N"` is `-brakeHelp`, `"Y"` is `+shifter`, `"*"` is left out. `$KbNoHelp` and `$KbStabilised` are one, `keyboard`; `$SwapSide` is not looked at |
| `$ShowSplitPB` | `SPLIT_TIME` of [laptimes](.projects/laptimes.md), 0 for `false` |
| `$ReorderGrid` | `GRID`, `best laps first` for `PB`. LFSLapper 8.0.0.2 reads its setting but gives LFS no order |
| `$QualUsers`, `DefGroup:5:5:2`, `!groupqual` | `GROUP_USERS`, `GROUP_SIZE`, `GROUP_LEAST`, `/i groups`; there is no most number of groups |
| `$MaxAllowedLapTime1`, `$MaxAllowedLapTime2`, with `trackInfo.cfg` | `SLOW_LAP`, in % of the record in that car on the track instead of a time of the file: a warning, then to spectate |
| `$DisableAI` | `AI_DRIVERS` |
| `$DiscordToken` | `TOKEN` of [discord](.projects/discord.md): the same bot |
| `$RestAPIClientID`, `$RestAPIClientSecret` | `CLIENT_ID`, `CLIENT_SECRET` of [mods](.projects/mods.md) |
| `$PubStatIdk` | `LFSW_KEY` of [laptimes](.projects/laptimes.md#lfs-world) |
| `$adminEmail` | `AlertAddress` of the server ([When something fails](LfsUIRunner.md#when-something-fails)): what fails goes to a Discord channel or a phone, not by mail |
| `RegisterScheduleAction` for host commands | `DAILY`: `20:00 /qualify; Mon-Fri 23:30 /msg Good night; 1st Jan 0:00 /restart` |

**Where the two cannot be the same**, which the import tells and does not guess:
- **One penalty for pit stops and car resets** (`PENALTY`). LFSLapper has an event for each, and another one from the last reset allowed on (`OnMaxCarResets`).
- **One way to send away for floods and bad words** (`WARNINGS`, `SENT_AWAY`). LFSLapper kicks for a flood at once and lets bad words go some times.
- **A flood** is more than `FLOOD_LINES` lines in 5 seconds here. There it is lines that each come within `$MaxFloodLinesTime` of the one before: with less than 5000 choose the number anew, or drivers are kicked who were not before.
- **Admins** may flood, use bad words and stand idle here: `admin` never sends them away for it. LFSLapper does so for floods and bad words. So try these rules with a player who is no admin.
- **Tracks and cars go on together**, in both. Leave one entry out of a list, and every track behind it has other cars. Mods in `$RotateCars` belong into `MODS`.
- **Votes** need 50 % at most: with more than half LFS decides by itself.
- **Lap times** of `$Auth1` end in hundredths: `1.45.5` is 1:45.05.

## What has no counterpart
- **FTP** (`$FtpServer`) and mail.
- **Files anywhere**: a script has its own data (`saveData`, the database), and reads databases its user puts there and some of LFS's files ([LfsJsApi.md](LfsJsApi.md), "LFS's own files").
- **Another host or LFSLapper's own console**: `GroupCmdLfs`, `Write`.
- **IP addresses and bans by them** (`SetIPBan`). LFS's `/ban` is there.

## Beside LFSLapper
A converted project can run on the server while LFSLapper still does: with [*Watch only*](LfsUIRunner.md#watch-only) of LfsUI Runner it gets every event and every `!` command, and nothing it does reaches LFS. The log tells what was not sent.

## Before you hand it over
- The test passes, and the check finds no error (sections 8 and 9 of [AGENTS.md](AGENTS.md)).
- The readme has a table of what differs from the script, who wrote that, and its licence.
- What you could not try, such as places on a track or what LFS does with a command, is said to the user: only LFS shows it.
