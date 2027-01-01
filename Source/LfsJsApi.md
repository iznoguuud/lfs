# LfsUI JavaScript API

An LfsUI project (`.lfsproj`) holds one JavaScript script, its `<script>` section. LfsUI Runner runs it with the project's screens next to LFS; LfsUI Studio edits it (its main window), runs it the same way (Run > Run in LFS) and debugs it. This file is the script's whole API: the events it gets, the functions it calls, and what they mean. How a project is written around it (the file, layouts, values, commands, patterns, tests) is in the developer guide, `AGENTS.md`.

## Environment
- **Language**: JavaScript (ES2023), run by [quickjs-ng](https://github.com/quickjs-ng/quickjs) through `LfsJs.dll`. `Math`, `Date`, `JSON`, `parseInt`, `String`, the methods of strings and arrays, `Object.values`, `Set`, `Map`, template strings, arrow functions and spread all work.
- **Not available**: `require`, modules, files, the network but for [web requests](#web-requests). Use `saveData` or the database to keep data.
- **Top-level code** (outside the functions) runs once, when the script loads. Every part of a script is optional.
- **Limits**: each call may run at most one second (an endless loop is stopped with an error in the log). Memory is 64 MB.
- **Names**: case sensitive. The functions a script calls are camelCase (`setValue`, `sendMessage`); the events are `on` + PascalCase (`onSessionStart`, `onLap`); a button's function is the script's own, camelCase too and by convention ending in `Click` (`pingClick`). A button's `pingClick` calls `function pingClick`, not `PingClick`. A function may declare fewer parameters than it is given (JavaScript ignores the rest). A script's own function with the name of one it could call here (`isAdmin`) takes that name's place in the script.
- **Formatting**: the studio's *Format* lays a script out in Prettier's default style (2-space indent, double quotes, semicolons), its lines wrapped at the editor's right margin (Tools > Options; 120 characters by default).

## Numbers the events and functions use
| Name | Means |
|---|---|
| `ucid` | a connection: 0 is this computer's; 255 means every connection (for `show`, `hide`, `closeMenus`, `sendMessage`: without host mode, this computer's); -1 is a connection the program cannot reach (without host mode, every other computer's). Functions taking a ucid ignore -1 (`playerName(-1)` is `''`, `showing` false). |
| `plid` | a car (player) in the race |
| time | milliseconds |
| speed | m/s, except km/h in `onCarUpdate`, `onGauges` and `speedKmh` |
| place | metres, `x` (east) and `y` (north) |
| fuel | % of the tank; `null` when LFS does not tell it |
| angle | degrees, 0 to 360, as LFS counts them: 0 is north (`y`), 90 is west: anticlockwise |

## Whose screens: this computer's, or every player's in host mode
The driver running the project chooses, for LfsUI Runner and LfsUI Studio together: *Host mode* on LfsUI Runner's tool bar, or for a server in *Edit server list* (the *Tools* menu, or the menu of *Server*, in either). It is off unless they turned it on.

### Without host mode: one screen
In single player, as a guest on a server, and on a host too:
- The project reaches one connection, this computer's: ucid 0, whatever LFS numbers it. Every other computer's connection is -1 to the script, so it has no user name (`userName(-1)` is `''`) and gets no buttons or messages. `driverUCID(plid)` is 0 for this computer's driver, so the values set for it show on this screen.
- `sendMessage`, even to 255, shows on this computer's screen only (`IS_MSL`): a message "to everyone" is the local driver's.
- Commands (`/i`, `!`) come from this computer only, so `onCommand`'s ucid is always 0.
- ucid 255 ("every connection") therefore also means this computer's connection alone: it exists for functions such as `show` and `sendMessage`, and is the same as 0 here.
- Race events come for every car in the race, so race logic (records, points, money) can cover every car, keyed by player name where there is no user name.
- On a host, `sendCommand` acts on the server with its rights (`/spec`, `/pitlane`, `/p_dt`, which take a user name: for another computer's driver the script has none). On a guest they reach the server as if typed, and act only when this computer joined as a server admin (with the admin password); otherwise the server refuses them. Either way the script gets no answer and cannot tell whether a command worked: write the script so that it still makes sense when they have no effect.

### In host mode: every player of the server
Only for the LFS that hosts the server; on a guest the log tells that it reaches nobody:
- Every connection has its ucid as LFS numbers it, and a session of its own: `onSessionStart(ucid)`, the `autoshow` screens, its values, its menus. The host's own is 0; a player leaving brings `onSessionEnd(ucid)`, and the next one may get the same ucid.
- `userName(ucid)` and `playerName(ucid)` know everyone, and `driverUCID(plid)` gives every driver's ucid, so a command can name anyone: `sendCommand("/spec " + userName(driverUCID(plid)))`.
- `sendMessage(ucid, text)` shows on that player's screen, and with 255 on everyone's; in single player on this computer's. `show`, `hide` and `setValue` work on that player's screen too.
- `onCommand` and a button's function come from every player, with their ucid. A command or a button that is the host's alone must check it: `if (ucid !== 0) return true;`.
- `onGauges` stays this computer's: LFS sends the dashboard of one car only.

A script that works by ucid throughout (`cars[plid].ucid`, `setValue(ucid, ...)`, state by ucid) runs in both; one that writes 0 for the driver shows its screens to all in host mode, but fills only the host's. The index of the example projects, `README.md` in `.projects`, tells which of them run in both.

## When the events come
- **At connect**:
  1. LFS answers the program (`IS_VER`) and the script loads: its top-level code runs once.
  2. The connection's session starts: `onSessionStart(0)`, then the screens with `autoshow` show. Its names may not be known yet (`userName(0)` and `playerName(0)` give `''`): LFS sends them just after, and `onPlayerKnown` comes then; `{user}` and `{player}` follow by themselves. `onTrack` comes as soon as the track is known. To decide per connection whether a screen shows at start, give it no `autoshow` and `show()` it in `onSessionStart`.
  3. The cars already in the race come as `onPlayerJoin(..., inRace = true)`.
  4. Then the events as they happen.
- **Lifetime**: global variables live until the script stops: a disconnect, *Reload*, or the program closing. A disconnect (*Stop* in LfsUI Studio, *Run in LFS* pressed again in LfsUI Runner, LFS gone, the program closing) ends every session first, this computer's (0) too: `onSessionEnd` comes for each, then the script stops; connecting again starts as the first time (`onSessionStart`, the `autoshow` screens). *Reload* (the studio's *Apply*) stops it with no event and loads it again: the cars in the race come as `onPlayerJoin(..., inRace = true)`, as at connect; the sessions go on with their values, and `onSessionStart` comes for each of them, ahead of the cars, as the new script knows nobody yet. Nothing runs when the script stops, and what `setTimeout` had waiting is gone: write what must last as it changes, or every few `onTimer` ticks.
- **Race start**: `onRaceStart` comes for a start and a restart alike; LFS does not tell them apart. The cars stay in the race with their `plid`, without another `onPlayerJoin`: clear what the script keeps of their unfinished laps. The first lap comes with `lapsDone` 1. `onRaceEnd` comes when LFS goes back to the race setup screen. The start of a lap has no event.
- **Events asked for**: the programs' InSim asks LFS for contacts, object hits, hotlap violations, car positions and players' setups (`AF_ISF_CON`, `AF_ISF_OBH`, `AF_ISF_HLV`, `AF_ISF_MCI`, `AF_ISF_SET`), so every race event below arrives. A flag taken out of `server.ini`'s `Flags` turns the events that need it off, but for the car positions, which the programs' race needs. Join requests (`AF_ISF_REQ_JOIN`) are asked for by themselves, as the program connects, for a script that has `onJoinRequest`.

## Events
Each is optional: a script handles the events it has.
```js
function onSessionStart(ucid) { }                       // a connection's first screen; also when the script is loaded again
function onSessionEnd(ucid) { }                         // it left
function onPlayerKnown(ucid, key, nameKey) { }          // LFS has told who a player is; again for another name
function onPlayerRename(ucid, name, oldName) { }        // a player has another name now
function onCommand(ucid, name, params) { }              // !name or /i name, name as typed; return true: handled
function onChat(ucid, plid, name, text) { }             // a chat line that is no command
function onPlaceholder(ucid, name) { }                  // a {name} no value gives: return its text, '' for none
function onTimer() { }                                  // every second; for other times see "Later, and again and again"
function onTrack(track) { }                             // the track, once it is known, and each time it is another one
function onJoinRequest(ucid, name, car, data) { }       // a driver asks to join the race; return false: kept out
function onPlayerJoin(plid, ucid, name, car, inRace, ai) { } // a car joined the race; inRace: it was
                                                        // driving already when the script loaded; ai: an AI driver
function onPlayerLeave(plid) { }
function onRaceStart(kind, laps, minutes, cars) { }     // a race started or restarted
function onLap(plid, lapTime, totalTime, lapsDone, fuel) { }
function onSplit(plid, split, splitTime, totalTime, fuel) { } // split 1..3, splitTime from the lap's start
function onGap(plidAhead, plidBehind, gap, laps, split) { } // in a race, two cars one after the other at a split
                                                        // or the line (split 0): the ms between them
function onBestLap(plid, lapTime, before, isBest) { }   // a driver's best clean lap in this car; isBest: of all
function onBestSplit(plid, split, splitTime, before, isBest) { } // the same at a split
function onIdle(plid, seconds) { }                      // a car stands on the track; 0: it drives again
function onSpin(plid, angle, speed) { }                 // a car has spun
function onPlace(plid, name, inside, speed) { }        // a car came into a place of watchPlace, or left it
function onPit(plid, lapsDone, stops, fuelAdded, tyres, repairs) { } // a pit stop begins
function onPitEnd(plid, stopTime) { }                   // it is over
function onPitLane(plid, what) { }                      // the pit lane entered or left
function onPenalty(plid, oldPenalty, newPenalty, reason) { }
function onContact(plid1, plid2, closingSpeed, approach1, approach2) { } // two cars touched
function onObjectHit(plid, closingSpeed, x, y, object) { } // a car hit an object; object: its number, of placeObject
function onHotlapViolation(plid, kind, speed, x, y) { } // 'ground' (off the track), 'wall',
                                                        // 'speeding' (in the pit lane), 'outOfBounds'
function onCarReset(plid, moved) { }                    // moved: a project put it elsewhere (moveCar)
function onFinish(plid, raceTime, bestLap, lapsDone, stops) { } // over the finish line at the end of the race
function onResult(plid, name, car, position, raceTime, bestLap, lapsDone, penaltySeconds, disqualified) { } // a
                                                        // confirmed result, of a race or qualifying
function onRaceEnd() { }                                // back to the race setup screen
function onCarFlag(plid, flag, raised) { }               // LFS raised a flag for a car ('blue', 'yellow'...), or
                                                        // took it back
function onCarUpdate(plid, position, lap, speed, x, y, heading, direction, node) { } // each car, every 100 ms in LfsUI
                                                        // Runner, 30 ms in LfsUI Studio (setCarUpdateInterval)
function onGauges(plid, gear, speed, rpm, throttle, brake, clutch, fuel, lights) { } // the dashboard of the car viewed on this
                                                        // computer; needs OutGauge on in LFS
function onPhysics(data) { }                            // forces, pedals, engine and wheels of the car you drive; needs
                                                        // OutSim on in LFS
function onAiInfo(plid, gear, speed, rpm, x, y, heading, direction, lights, data) { } // an AI car, as setAiInfoInterval asked
function onSetup(plid, car, fuel, setup) { }            // LFS sent a guest's setup to this host
function onProjectMessage(project, name, data) { }      // another project running at once says something
function onShared(project, name, value) { }             // another project running at once set a shared value
function onWebAnswer(name, status, text) { }            // the answer to a webRequest
function onPacket(type, data) { }                       // what LFS sends, as it came
```
- **A button's function**: a name in a button's actions that is no action (`pingClick` in its `onclick`, the studio's *OnClick*) calls the script's function of that name: `function pingClick(ucid, clickId, cflags, text) { }`. `clickId` is the button. A click gives `cflags` (1 left button, 2 right button, 4 Ctrl, 8 Shift) and `text` `''`; a type-in (`ontype`) gives `text` and `cflags` 0. It must be a function declaration, as must the events: one in a constant (`const pingClick = () => ...`, `const onLap = ...`) is not found. For a button the log says *Button 5 calls pingClick, which the script does not have*; an event is not called, without a word.
- **Commands**: `onCommand` runs first; when it does not return `true`, a screen whose `command` is that name shows.
- **Chat**: `onChat` comes for every line a player writes, on any computer. `name` is who wrote it, `plid` their car, 0 when they have none; `ucid` is -1 for another computer's player without host mode. `text` comes without colour codes (with them when `Flags` in `server.ini` has `AF_ISF_MSO_COLS`), `name` with those of the name. A line starting with the command character (`!name`) is a command and does not come here, nor do LFS's own messages. What the script says itself with `sendCommand` comes back too: a script that answers chat must not answer itself.
- **Contacts**: LFS names the car with the lower plid first, whoever drove into whom: that `approach1` and `approach2` tell, how fast each moved toward the other.
- **Laps without a time**: the first lap of a qualifying has none, and LFS gives it and its splits as an hour, 3600000. Leave those out: `if (lapTime >= 3600000) return;`.
- **The track**: `onTrack(track)` comes with the short name `trackName()` gives: once after the script has loaded, and then as LFS goes to another track. It does not come for a race start. Work out there what belongs to the track, such as `trackPath()`, and fill the screens again.
- **Names**: `onPlayerRename` comes when a player changes their name in LFS, not when LFS tells it the first time. `playerName(ucid)`, `driverName(plid)` and the screens' `{player}` have the new one already. `ucid` is -1 for another computer's player without host mode: tell them by `oldName`. The user name never changes.
- **Who a player is**: `onPlayerKnown` comes once LFS has told a player's names, after `onSessionStart`, again when they take another player name, and for everybody there when the script is loaded. `key` is what `playerKey(ucid)` gives, `nameKey` the key of the player name alone ("Whose results they are" below).
- **Gaps**: `onGap` comes in a race only, at each split and at the line, once for two cars that follow each other there in the same lap; `laps` are the laps they have done. With it a script knows how far apart cars are without a time of its own for every timing point.
- **Bests**: `onBestLap` and `onBestSplit` go by clean laps: not the first one, nor one with a hotlap violation, a reset or a pit stop. `before` is the driver's best until then, `null` for the first; `isBest` tells that nobody was faster in that car. They count from the moment the program connects, for one track, and go by `driverKey`: whoever comes back has theirs. What is to last longer belongs in the database (`laptimes` does so).
- **Standing and spinning**: `onIdle` comes every second from the fifth on, not in the pit lane, nor on the grid before a car has moved. `onSpin` comes once, as a car points 110 degrees or more off its way at 35 km/h or more, and again only after it has caught itself; `angle` is above 0 with the nose to the left.
- **Places**: `watchPlace(name, place)` has the runner watch a place, and `onPlace(plid, name, inside, speed)` tells of each car that comes into it (`inside` `true`) or leaves it, with its speed in km/h: a speed trap, a zone, a gate. In metres, a place is
  - `{ x, y, radius }`: a circle, 10 m without a `radius`;
  - `{ points: [{ x, y }, ...], radius }`: what is no further than `radius` from the lines between these points, such as a street;
  - `{ from, to }`: a part of the lap, by the distances `trackPosition` gives as `along`; over the finish line when `from` is the larger one. A track without a path has none.

  A car so fast that no car update has it inside is told of too, as both at once. A car there already as the place is made is told of at its next update. One that leaves the race or goes to the garage is out of every place without an event. A place of the same name takes the place of the one before; there are 500 at most. They belong to the track: LFS going to another one takes them away, so make them in `onTrack`:
  ```js
  const TRAPS = { BL1: [{ x: -152, y: 372, limit: 80 }] };
  function onTrack(track) {
    (TRAPS[track] ?? []).forEach(({ x, y }, i) => watchPlace(`trap ${i}`, { x, y, radius: 15 }));
  }
  function onPlace(plid, name, inside, speed) {
    if (inside) log(`${driverName(plid)}: ${Math.round(speed)} km/h at ${name}`);
  }
  ```
- **Placeholders**: `onPlaceholder(ucid, name)` is asked for a `{name}` that no value gives (the guide's section 5 tells the order), `name` as written in the text, whenever the connection's buttons are worked out again: it suits texts computed when shown; for data that changes, set values.
- **Penalties**: `onPenalty` comes at every change of a car's penalty. `oldPenalty` / `newPenalty` are 0 none, 1 drive-through, 2 drive-through that can now be served, 3 stop-go, 4 stop-go that can now be served, 5 30 s added, 6 45 s added. A penalty given goes to 1, 3, 5 or 6; 1 to 2 or 3 to 4 is the same penalty becoming servable; 0 is a penalty served or cleared. `reason` is 0 unknown or cleared, 1 admin, 2 wrong way, 3 false start, 4 speeding in the pit lane, 5 stop-go too short, 6 compulsory stop too late. One given by a command (`/p_30 user`) counts only before the driver is over the finish line: LFS takes it after that too, but the result stays. A car that speeds in the pit lane while its drive-through is still open gets no other penalty and no `onPenalty`: `onHotlapViolation` with `'speeding'` comes each time, in a race too.
- **Fuel**: LFS tells it at each lap and split, and what a stop adds, only with `/showfuel yes` (a host's setting); otherwise `fuel` and `fuelAdded` are `null`. Check for `null`: 0 is an empty tank.
- **Pit stops**: `onPitLane` comes with `what` `'enter'`, `'noPurpose'`, `'driveThrough'` or `'stopGo'` as a car enters, `'exit'` as it leaves, one that comes out of its garage too; `onPit` when it stops at its garage, `onPitEnd` as it drives off, not yet when LFS says *finished*; `stopTime` is all the time it stood, in ms. `tyres` is an array of four, rear left, rear right, front left, front right: the compound put on (`'R1'` to `'R4'`, `'road super'`, `'road normal'`, `'hybrid'`, `'knobbly'`), `''` for one not changed. `repairs` is an array of the damage repaired: `'frontLeft'`, `'frontRight'`, `'rearLeft'`, `'rearRight'`, `'front'` and `'rear'` where LFS names no side, `'bodyMinor'`, `'bodyMajor'`; empty for none. The engine is repaired too, but LFS does not name it: only its light goes out.
- **Finish and result**: `onFinish` is the car crossing the line, `onResult` what counts: LFS confirms it later, with penalties. `position` is 1 for the winner, 0 for a result not in the table. `raceTime` holds `penaltySeconds` already; in qualifying it is the session's time. Take `name`, not `plid`: it is 0 for a driver who has left, in both events.
- **Gauges**: `onGauges` is, with `onPhysics`, an event a script switches on by having it: the program then receives LFS's OutGauge. It needs `OutGauge Mode 1` (2: in replays too) and an `OutGauge Port` in LFS's `cfg.txt`; with it off the log says so. Only one program can receive on a port, so a dashboard program on the same one keeps it from the script. It tells of the car viewed on this computer alone: `throttle`, `brake` and `clutch` are 0 to 1, `gear` is -1 reverse, 0 neutral. `lights` is an array of the dashboard's lights that are on: `'shift'` (LFS's own shift light), `'fullBeam'`, `'dipped'`, `'sideLights'`, `'fogRear'`, `'fogFront'`, `'signalLeft'`, `'signalRight'`, `'signalAny'`, `'handbrake'`, `'pitSpeed'` (the limiter), `'tractionControl'`, `'abs'`, `'oil'`, `'battery'`, `'engine'` (engine damage), `'engineSevere'` (that damage is severe), `'fuel'`, `'neutral'`: `lights.includes('shift')`. It comes as often as LFS's `OutGauge Delay` says, up to 100 times a second: keep it light.
- **Physics**: `onPhysics` comes from LFS's OutSim, for the car you drive (in single player the one viewed), only while you look from the driver's seat or a custom view. It needs `OutSim Mode 1` (2: in replays too), an `OutSim Port` and `OutSim Opts 1ff` in LFS's `cfg.txt`; with fewer options the fields they bring are missing, and the log says so. Only one program can receive on a port. It comes up to 100 times a second (`OutSim Delay`): keep it light. `data` has:

  | Fields | Are |
  |---|---|
  | `plid` | the car it is of: the one viewed, so compare it with your own (`0` until LFS has told it) |
  | `time` | ms, to tell the order |
  | `x`, `y`, `z`, `speed`, `heading`, `pitch`, `roll` | metres, km/h, degrees (`heading` as in `onCarUpdate`) |
  | `velocity`, `acceleration`, `rotation` | `[x, y, z]` in m/s, m/s² and radians/s, as LFS gives them |
  | `throttle`, `brake`, `clutch`, `handbrake`, `steer` | 0 to 1; `steer` in degrees, of the front wheels, above 0 to the left |
  | `gear`, `rpm`, `maxTorque` | -1 reverse, 0 neutral; the torque in Nm at full throttle at this rpm |
  | `lapDistance`, `trackDistance` | metres driven in this lap, and along the track's ruler |
  | `steerTorque` | Nm on the front wheels, what force feedback gives |
  | `wheels` | an array of four, rear left, rear right, front left, front right: `touching`, `suspension` (its compression), `steer` (degrees), `sideForce`, `driveForce`, `load` (N), `rotation` (radians/s), `lean` (degrees), `airTemperature` (°C), `slip` (0 to 1), `slipRatio`, `slipAngle` (degrees) |
- **Who may join**: `onJoinRequest` comes before a car joins the race, or leaves the garage again: in single player and on the server this LFS hosts, for AI drivers too. `car` is its code (a mod's SkinID, six digits), `data` what `carDetails` tells of a car. `return false` keeps the driver out; anything else, an error too, lets them in. LFS tells a refused driver only that the host did not allow it, so say why with `sendMessage(ucid, ...)` (host mode; without it `ucid` is -1 for the others). No `onPlayerJoin` comes for one kept out. While the script is paused in the debugger everybody is let in. Without the event nobody is asked about; one added while the program is connected comes from the next connection on.
- **The camera**: `viewCar(plid, view)` puts this computer's camera on a car: `"follow"`, `"heli"`, `"tv"`, `"driver"` or `"custom"`; without `view` it stays as it is. `viewedCar()` tells the car it is on, a moment after it changed: another than the one you asked for means that the player chose it. It changes the view of a driver at this computer too, so leave it alone while they drive.
- **A camera of its own**: `setCamera({ x, y, z, heading, pitch, fov }, ms)` takes this computer's camera off the car and puts it at a place: metres (`z` is the height, as in `trackPath`'s nodes), `heading` in degrees as a car's (0 is north), `pitch` above 0 looks up, `fov` 10 to 160 degrees (60 when left out). With `ms` it moves there smoothly in that time; called often with a longer time than the time between two calls it follows softly, a little late. `viewCar` puts it on a car again, as does the end of the script. `viewedCar` stays the car viewed before.
- **A car put elsewhere**: `moveCar(plid, x, y, heading, repair)` puts a car on the highest ground at a place, standing, `heading` in degrees as in `onCarUpdate` (0 is north); under a bridge that is the bridge. With `repair` true its damage is gone. `x` and `y` reach 2047 metres from the middle of the map. LFS does it in single player and for the host of a server; `onCarReset` comes with it, `moved` true, so that nobody takes it for the driver's own reset. Not on the grid: LFS was seen to give a car moved there a drive-through and a stop-go. Look first that no car is near: `trackPosition` tells where the others are. The next `onCarUpdate` has the new place.
- **Objects on the track**: `placeObject(kind, x, y, heading, { color, z })` puts one, such as a cone, on the highest ground at a place and gives its number; `removeObject(number)` takes it away again, `removeObject()` all of the project's. When the script ends its objects go by themselves; those of LFS's own layout, or of another project, stay. Another track has none of them. Do not place any in `onTrack` itself: in single player LFS clears the layout once more when the track is loaded, up to 1.5 s later (`setTimeout(placeAll, 3000)`).

  ```js
  const cone = placeObject("cone", x, y, 0, { color: "blue" });
  function onObjectHit(plid, closingSpeed, x, y, object) { if (object === cone) log("the blue one"); }
  ```

  | Kinds | Colours, the first one when left out |
  |---|---|
  | `cone`, `cone2`, `tallCone`, `tallCone2`, `pointerCone` | `red`, `blue`, `lightBlue`, `green`, `orange`, `white`, `yellow` |
  | `tyre`, stacks `tyres2` to `tyres4`, `bigTyre`, `bigTyres2` to `bigTyres4` | `black`, `white`, `red`, `blue`, `green`, `yellow` |
  | `post` | `green`, `orange`, `red`, `white` |
  | on the road: `chalkLine`, `chalkAhead`, `chalkLeft`, `chalkRight` | `white`, `red`, `blue`, `yellow` |
  | `arrowLeft`, `arrowRight`, `arrowCurveLeft`, `arrowCurveRight`, `arrowAhead` | `white`, `yellow` |
  | `bale`, `bin`, `bin2`, `railing`, `railing2`, `redBarrier`, `whiteBarrier`, `longBarrier`, `armco`, `armco3`, `armco5`, `banner`, `banner2`, `marquee` | |
  | `ramp`, `ramp2`, `kerb`, `speedHump1`, `speedHump2`, `speedHump6`, `speedHump10` (metres) | |
  | `suv`, `van`, `truck`, `ambulance`; `startLights`, `startLights2`, `startLights3` (`setLights("layout", ...)`) | |
  | `keepLeft`, `keepRight`, `signLeft`, `signRight`, `signAhead`, `noEntry`, `chevronLeft`, `chevronRight`, `speed50`, `speed80`, `speed40mph`, `speed50mph` | |
  | `markerCurveLeft`, `markerLeft`, `markerHardLeft`, `markerSLeft`, `markerS2Left`, `markerULeft`, `markerKinkLeft`, and `...Right` of each; `markerLeftRight`, `markerRightLeft`; `distance25`, `50`, `75`, `100`, `125`, `150`, `200` and `250` | |

  - `heading` is as a car's, 0 (north) when left out: arrows on the road point that way. A sign or a marker is read by those who drive against it: give it the road's `direction + 180`.
  - `z` in metres is the height from which LFS looks down for the ground: give it under a bridge.
  - Any other object of LFS's is placed by its number (`Index` of its layout files) with its `Flags`: `placeObject(172, x, y, heading, { flags: 5 })`.
  - LFS leaves out, without a word, one that would stand in another or off the ground. It does all this in single player and for the host of a server and its admins, from LFS 0.8 on: with an older one the number is 0, and the log tells it once.
  - `loadLayout(name)` reads a layout saved in LFS's editor, `"BL1_chicane"` (`<project>.data\BL1_chicane.lyt`, else LFS's `data\layout`; `null` for none): an array of `{ kind, color, x, y, heading, z }`, with `flags` when they say more. To put it down: `for (const o of loadLayout("BL1_chicane") ?? []) placeObject(o.kind, o.x, o.y, o.heading, o);`. A `kind` without a name is LFS's number; 0 is a start, a checkpoint or the finish of an autocross. Layouts of LFS 0.7 are read as 0.8's; older ones have to be saved again in LFS.
  - 600 objects of a project at most. They stay at a race start; another track, or somebody clearing the layout, takes them away.
- **Drawing over LFS**: `draw(name, x, y, shapes)` draws what buttons cannot: lines, areas, dials, pictures. It is a picture of the script's own over LFS, seen by the player at this computer alone, in host mode too. `x` and `y` are its place in LFS's units as a button's (0 to 200, half of a layout's numbers). Inside it 0, 0 is that place and a unit is 1/200 of the screen's height **both across and down**, so a circle is round. Its name is one line without `=`. Drawn again under the same name it takes the place of the one before; `removeDrawing(name)` takes it away, `removeDrawing()` all of the project's, and so does the end of the script.

  ```js
  draw("rpm", 185, 170, [
    { shape: "circle", x: 0, y: 0, radius: 20, color: "black", opacity: 0.6 },
    { shape: "arc", x: 0, y: 0, radius: 18, from: -135, to: 45, color: "orange", thickness: 2 },
    { shape: "text", x: 0, y: 0, text: "4500", size: 8, align: "center" },
  ]);
  ```

  | Shape | Needs | Can have besides `color` and `opacity` (0 to 1) |
  |---|---|---|
  | `line` | `points`: `[x, y, x, y, ...]`, 2 to 2000 of them | `thickness` (0.5), `smooth: true` for a curve through them, `dash`, `ends` |
  | `area` | `points` of its outline, at least 3 | |
  | `box` | `x`, `y` of its upper left corner, `width`, `height` | `thickness` for an outline alone, `corner`: the radius of round corners, `rotate` about its middle, `dash` |
  | `circle` | `x`, `y` of its middle, `radius` | `thickness` for an outline alone, `dash` |
  | `arc` | `x`, `y`, `radius`, `from`, `to` in degrees: 0 is up, clockwise | `thickness` (0.5), `dash`, `ends` |
  | `path` | `d`: the path data of an SVG file, `"M12 2C6.5 2 2 6.5 2 12z"`, up to 2000 points | `x`, `y` where its 0, 0 is, `scale`, `rotate` about that place, `thickness` for an outline alone, `evenOdd: true` when a part inside another is a hole whichever way it is drawn (SVG's `fill-rule`), `dash`, `ends` |
  | `image` | `file`, `x`, `y` of its upper left corner, `width` or `height` (the other follows the picture) or both | No `color`. A PNG, JPEG, BMP or GIF in the project's data folder (`<project>.data`), by its name alone; see-through where the picture is. One that is missing is told in the log and left out: a test needs none. `part: [left, top, width, height]` in the picture's pixels: that part of it alone; `rotate` about its middle |
  | `text` | `x`, `y` of its middle's height, `text` | `size` (5), `align`: `"left"`, `"center"` or `"right"` of `x`. `font` (`"Tahoma"`, any that is installed), `bold: false`, `italic: true`, `rotate` about its place. `outline`: a colour round the letters, `thickness` thick. LFS's colour codes are left out; `codes: true` shows them, `color` where there is none |
  | `group` | `shapes`: an array of them, groups too | No `color`. `x`, `y` where their 0, 0 is, `scale`, `rotate` about that place; `opacity` of all as one; `clip`, a `box`, `circle`, `area` or `path`: nothing is seen outside it |

  - `color` is `"white"` (when left out), `"black"`, `"grey"`, `"red"`, `"green"`, `"yellow"`, `"blue"`, `"orange"`, `"violet"`, `"cyan"` or any `"#ff8000"`, with two digits more see-through: `"#ff800080"` is half. In its place a shape can have a gradient of 2 to 16 colours: `{ from: [0, 0], to: [0, 20], colors: ["red", "yellow"] }` along a line, `{ x: 0, y: 0, radius: 20, colors: [...] }` from a middle outwards; `at: [0, 0.3, 1]` says where each colour is. Its places are the drawing's (in a group the group's), not the shape's. A wrong shape is an error that tells which one, and the drawing stays as it was.
  - `dash: [4, 2]` breaks a line into pieces 4 long with gaps of 2 (more lengths go on in turn); `ends` is `"flat"`, `"round"` or `"square"`, of the pieces too.
  - **An icon** needs no file: open its SVG file as text and copy what is in `d="..."` of its `<path>` into a `path`. Most are 24 units large: `scale: 0.5` makes that 12.
  - **What moves**: `moveDrawing(name, { x, y, rotate, scale, opacity }, ms)` takes a drawing there in `ms` (at once without it), about 60 pictures a second, and the script gives its shapes once only. `x`, `y` as in `draw`; it is turned (degrees, clockwise) and sized about its 0, 0. What is left out stays, or goes on as it did. Every call starts from where the drawing is at that moment, so a needle follows smoothly when each event moves it in the time until the next one:

    ```js
    draw("dial.needle", 185, 170, [{ shape: "area", points: [-1, 0, 0, -17, 1, 0], color: "orange" }]);
    function onGauges(plid, gear, speed, rpm) {
      moveDrawing("dial.needle", { rotate: -135 + (rpm / 8000) * 270 }, 60);
    }
    ```

    A fourth argument, `"in"`, `"out"` or `"inOut"`, has it start or end softly: `moveDrawing("news", { x: 60 }, 400, "out")`. It turns the way the numbers go: from 350 on to 370, not back to 10. It gives `false` when there is no such drawing. `draw` with the same name has it as drawn again, upright and whole.
  - The drawings lie over LFS's buttons, a later one over an earlier. They take no clicks: put a button beside or under them for that.
  - Whoever runs the project can move a drawing with the mouse and size it: `/i run move` in LFS. Where it is then is kept beside the project (`drawings.ini` in its data folder), as a distance from the place the script gives, so go on drawing at your own. Drawings whose names begin the same up to a dot, `dial.face` and `dial.needle`, are moved as one: name what belongs together so.
  - They are seen in the game only, not in LFS's entry screen, and go with Shift+B and Shift+F as the buttons do. LFS has to run in a window or borderless, on the computer the project runs on.
  - What `moveDrawing` can do is cheaper and smoother with it. What changes its shape can be drawn at every `onGauges` or `onCarUpdate`; some 30 times a second is smooth. Draw what stays as it is, such as a dial's face, under a name of its own and only once. Round the numbers, which makes a long line quicker.
  - They cannot be fixed to a car or a place on the track: LFS does not tell where the camera is while it is on a car.
  - A window narrower than 16:9 has its units closer together across, and a drawing keeps its shape: one near the right edge can reach over it.
- **Start lights**: `setLights("main", ["red1", "red2"])` switches the bulbs of the track's start lights: those named are on (`red1`, `red2`, `red3`, `green`), the others off, `[]` none. `setLights("layout", ["red"], number)` does it for the start lights placed in a layout (`red`, `amber`, `green`), those with the number they have in the layout editor (0 to 63), without one all of them. Without bulbs, `setLights("main")`, LFS switches them itself again, as after the script ends. LFS does it in single player and for the host of a server. Only the lights at the track change: LFS's own start goes on, and the small lights in the corner of its screen show it. Give yours back in `onRaceStart`, so that they agree.
- **AI cars**: a script can drive the AI cars of this computer (with LFS 0.7F5 or later: an older one ignores it, and the log says so once). `aiControl(plid, control, value, ms)` sets one control, for `ms` milliseconds (at most 2550) or, without them, until it is set again; `setAiInfoInterval(plid, ms)` has `onAiInfo` come for a car every `ms` (0: no more), its gear, rpm and lights as in `onGauges`; `data` has `x`, `y`, `z`, `speed`, `heading`, `pitch`, `roll`, `velocity`, `acceleration` and `rotation`, as in `onPhysics`. That alone takes the car from its own driver, as `aiControl` does: it rolls on until the script drives it. A race start gives it back and ends the messages. A car that is not in the race is ignored; one with a driver is an error. When the script unloads (another one loaded, the program disconnects), LFS's driver stops each car it drove; a script that only ends with an error stays loaded, so give the pedals an `ms`. A script can take a car again that was stopped so. Seen in LFS, and written nowhere: a control on its way as the race starts can take the car from its driver again, who then leaves it standing on the grid. If you drove a car when the race started and it still stands once others have left, drive it. The controls:

  | Control | Value |
  |---|---|
  | `'throttle'`, `'brake'`, `'clutch'`, `'handbrake'` | 0 to 1 |
  | `'steer'` | -1 full left to 1 full right |
  | `'gear'` | -1 reverse, 0 neutral, 1 and up; without a value the gears are left to the two levers, as at first |
  | `'shiftUp'`, `'shiftDown'` | none: the lever is held; give it `ms` (`aiControl(plid, 'shiftUp', 1, 100)`) or set it to 0 after |
  | `'horn'` (1 to 5), `'siren'` (1 fast, 2 slow), `'flash'` | held like a lever |
  | `'headlights'` | `'off'`, `'side'`, `'low'`, `'high'` |
  | `'indicators'` | `'off'`, `'left'`, `'right'`, `'hazard'` |
  | `'ignition'`, `'pitSpeed'`, `'extraLight'`, `'fogRear'`, `'fogFront'`, `'noTractionControl'` | `true` on, `false` off |
  | `'reset'`, `'stop'` | none: every control back to its rest; the driver stops the car |

  Several at once go out together, so that LFS takes the wheel and the pedals at the same moment: `aiControl(plid, { steer: 0.1, throttle: 0.6, brake: 0 }, ms)`, 20 at most, `ms` for all of them. With one wrong name or value none is sent.

  `aiHelp(plid, autoGears, brakeHelp, autoClutch)` sets the AI driver's helps; LFS begins with the clutch alone. Once a script controls a car, it must do all of the driving.
- **Setups**: `onSetup` comes at the LFS that hosts a server (in host mode for a rented one), for guests who have switched on *SS* beside the host in LFS's list of connections (the setup screen, or the key N): at once, each time their car leaves the garage, right behind `onPlayerJoin`, and as a race starts. It never comes in single player, nor for the player at the hosting LFS. A car that joins without one has it switched off: wait some seconds before you say so. `fuel` is the load at the start in %, `setup` the setup's bytes as text (240 digits): the same setup gives the same text, so a script can recognise one it has seen. LFS does not send its name. `setupValues(setup)` gives what is in it: `{ symmetricWheels, tractionControl, abs, addedMass, massPosition, restriction, tyreMaker, brakeStrength, brakeBalance, handbrakeStrength, engineBrakeReduction, steeringLock, parallelSteering, frontWing, rearWing, tractionSlip, tractionSpeed, centreDiff, centreDiffViscous, torqueSplit, configuration, gears, finalDrive, passengers, front, rear }`. `gears` has seven ratios, `passengers` `"male"`, `"female"` or `""` for `front`, `rearLeft`, `rearMiddle` and `rearRight`. `front` and `rear` have `rideHeight` in m, `stiffness` and `antiRoll` in N/mm, `bumpDamping` and `reboundDamping` in Ns/mm, `toe` and `caster` in degrees, `tyre` as in `onPit`, `tyreWarmer`, `tyreSize`, `diff` (`"open"`, `"locked"`, `"viscous"`, `"clutchPack"`), `diffPreload` in Nm, `diffViscous`, `diffPower` and `diffCoast` in %, and for the left and the right wheel `camber: [0.5, 0.5]` in degrees and `pressure: [160, 160]` in kPa. Torques are in Nm, balances and splits in % to the front, `tractionSpeed` in m/s. Seven gears are there for a car with fewer too. One saved in LFS is read by `loadSetup` ([LFS's own files](#lfss-own-files)).
- **Contacts**: `approach1` and `approach2` are each car's speed toward the other at the moment (m/s; 0 or less: moving away). The car whose approach is most of the sum closed the gap (a fair rule: blame a car whose approach is at least 70% of both, else share the blame).
- **Joining**: a driver who goes to the garage (Shift+P) keeps the car's `plid` and gets no `onPlayerLeave`; leaving the pits again brings `onPlayerJoin` with that same `plid`, maybe in another car. Treat a known `plid` as an update of that car. A driver who spectates leaves (`onPlayerLeave`) and comes back with a new `plid`. A connection's AI drivers share its ucid; `ai` tells them from the driver.
- **Car details**: `carDetails(plid)` gives what LFS tells of a car as it joins or leaves the pits: `{ ai, addedMass, restriction, tractionControl, abs, symmetricWheels, fuel, tyres, controls }`, `null` for a car not in the race. `addedMass` in kg, `restriction` the intake's in %, `tractionControl`, `abs` and `symmetricWheels` what the setup has on, `fuel` in % (`null` without `/showfuel yes`), `tyres` the four compounds as in `onPit`. LFS does not tell the setup's name: a change in these hints at another one. `controls` is an array of how the player steers (`"wheel"`, `"mouse"` or `"keyboard"`) and of what is on: `"autoGears"`, `"shifter"`, `"brakeHelp"`, `"axisClutch"`, `"autoClutch"`, `"customView"`. It follows a change while driving, which brings no event.
- **Flags**: `onCarFlag` comes when LFS's opinion of a car changes, as its car updates tell it: `'blue'` it is in the way of a car a lap ahead, `'yellow'` slow or stopped in a dangerous place, `'offTrack'` outside the path, `'retired'`, `'lagging'` its positions come late. `raised` is `true`, and `false` when it is over. Flags already up when the script loads come with the first car update.
- **Race starts**: `kind` is `'race'`, `'qualifying'` or `'practice'`. A race has its `laps`, or its `minutes` when it goes by hours; qualifying has its `minutes`. The other is 0, both in practice and in a race without lap timing. `cars` is the number of cars in it.
- **Other projects**: `onProjectMessage` and `onShared` come from the projects that run at once with this one ([below](#projects-that-work-together)).
- **Packets**: `onPacket` is for what no other event tells, such as votes or a layout's objects. `type` is the packet's name in LFS's `docs\InSim.txt` without `ISP_`, `data` its bytes as an array of numbers. `packetFields(type, data)` gives them by the names they have there, without the spare ones: `if (type === "VTN") { const { UCID, Action } = packetFields(type, data); }`. A structure in it is an object, a list an array (`Info`, `SkinID`), a text a text, and the code of a car or a mod as `carModel` has it. Numbers are as LFS sends them: a speed or a place in LFS's own units.
- **Sending packets**: `sendPacket(type, fields)` sends any packet LFS takes, for what no function here does, such as what the layout holds. `fields` is an object with the names of `InSim.txt`: `sendPacket("SCC", { ViewPLID: 5, InGameCam: 255 })`. Those left out are 0, and the size, the type and the number of a list's items are filled in. The bytes do too, an array as `onPacket` has them. Give `ReqI` a number of your own and LFS's answer comes to `onPacket` with it, to this project only. How many objects the layout has:
  ```js
  sendPacket("TINY", { ReqI: 6, SubT: 20 }); // 20: TINY_AXI, 6: a number of ours
  function onPacket(type, data) {
    if (type !== "AXI") return;
    const { ReqI, NumO } = packetFields(type, data);
    if (ReqI === 6) log(NumO + " objects");
  }
  ```
  - Do not ask LFS for its version (`TINY` with `SubT` 1): its answer is taken for a new connection, and every script is loaded anew. `VER` comes to `onPacket` by itself, right after the script has loaded as the program connects.
  - An error, and nothing sent: a packet LFS does not take, one longer than it says or can be, a field it has not, a number that does not fit into it, and what would end the connection, which is every project's (`ISI`, `TINY` with `TINY_CLOSE`). What is wrong in the numbers themselves only LFS can tell, in red on its screen.
  - Use the function where there is one: what `setCamera`, `setLights`, `aiControl`, `placeObject`, `draw` and `show` did is undone as the script ends. What a packet did stays.
  - It comes ahead of the packet's own event (`onLap` for `LAP`). The car positions (`NLP`, `MCI`) do not come: use `onCarUpdate`.
  - Connections have LFS's own numbers, not the script's `ucid`, and texts are bytes in LFS's code pages: use the other events for both.
  - Only what LFS sends the program anyway comes; a script cannot ask for more. That is every packet LFS sends without a flag, such as `FLG`, `CSC`, `PLP`, `VTN` and `TOC`, and those of the flags in *Events asked for*. While the script is paused in the debugger packets are dropped.
  - Having it costs a call at every packet: leave it out when you do not need it.
- **Hotlap violations**: `speed` in m/s; `x`, `y` where it happened.
- **Car updates**: `speed` (km/h), `x` and `y` are fractional (round them to show them). `heading` is where the car points, `direction` where it moves (of no use while it stands still); both are fractional too. Their difference is the drift angle: `((heading - direction + 540) % 360) - 180`, above 0 with the nose to the left. A car's front is the vector `(-sin(heading), cos(heading))`, its right `(cos(heading), sin(heading))`, which tells whether another car is left or right of it. They come for every car 10 times a second by default in LfsUI Runner, 33 times in LfsUI Studio (`UpdateRate` in `server.ini`): keep `onCarUpdate` light. `node` is the place on the track's path as LFS counts it: `trackPath().nodes[node]`.
- **The track's path**: `trackPath()` gives LFS's own path of the track, read from the LFS on this computer. Take it once and keep it: it is large, and the same until the track changes. It is `null` for a track without one (an open configuration, a drag strip), and before the track is known (`trackName()`):

  | Field | Is |
  |---|---|
  | `nodes` | every node by its number: `x`, `y`, `z` in the middle of the road, `direction` (as `heading`), and metres to either side of the middle: `roadLeft`, `roadRight` to the road's edges, `outerLeft`, `outerRight` to those of the ground LFS counts as driveable |
  | `lap` | the numbers of a lap's nodes in driving order, the first at the finish line; empty for a track without a lap |
  | `length` | metres of a lap |

  `trackPosition(x, y)` tells where a place is on that lap: `along`, the metres from the finish line, `right`, those to the right of the middle (below 0: left), the `direction` of the road there and the `node` before it; `null` without a lap. Where two pieces of road lie beside or over each other it takes the nearer one.
- **A contact as a link**: `contactLink(text, plid1, plid2)` gives an address of `https://lfsui.io/incident` that shows in any browser how two cars touched: both on their piece of road, where on the lap that is, how fast they were and what their drivers did with throttle, brake and steering, from 5 s before to 3 s after. Call it 3 s after `onContact` (or `onObjectHit`, without `plid2`), or what came after is missing:

  ```js
  function onContact(plid1, plid2, closingSpeed) {
    if (closingSpeed > 5) setTimeout(tell, 3000, `${driverName(plid1)} and ${driverName(plid2)} touch`, plid1, plid2);
  }
  function tell(text, plid1, plid2) {
    tellProjects("news", { kind: "contact", text, link: contactLink(text, plid1, plid2) });
  }
  ```

  All of it is in the address, some 300 to 1300 characters, the names of both drivers too: nothing is sent anywhere. `text` is the line over it. Of cars that touch several times within 3 s of each other it shows the first time. The road is in it when this computer has LFS's files and the track has a path. The runner keeps the last seconds of the cars only for a script that names the function.
- **What a script is not told**: how worn the tyres are, and how damaged a car is: LFS sends neither (simulate them). Of damage it tells two things: what a pit stop repairs (`repairs` of `onPit`), and the engine's by the lights `'engine'` and `'engineSevere'` (`onGauges`, `onAiInfo`).

For example, whether another car is to the right (above 0) or the left of a car, and how far ahead, in metres:
```js
function besides(car, other) {
  const a = (car.heading * Math.PI) / 180;
  const dx = other.x - car.x;
  const dy = other.y - car.y;
  return { right: dx * Math.cos(a) + dy * Math.sin(a), ahead: dy * Math.cos(a) - dx * Math.sin(a) };
}
```

For example, a warning after a hard contact:
```js
function onContact(plid1, plid2, closingSpeed) {
  if (closingSpeed < 5) return;
  sendMessage(driverUCID(plid1), "^1Careful: contact with " + driverName(plid2));
  log(driverName(plid1) + " hit " + driverName(plid2) + " at " + Math.round(closingSpeed) + " m/s");
}
```

## Functions the script calls
| Function | Does |
|---|---|
| `log(text)` | a line in the log (the runner's log, the studio's messages) |
| `getValue(ucid, name)`, `setValue(ucid, name, value)` | a connection's value (its `{name}` placeholders); `value` can be a text as `[name, given]` ("Languages" below) |
| `getGlobal(name)`, `setGlobal(name, value)` | the project's value (every connection); `value` as in `setValue` |
| `show(ucid, screen)`, `hide(ucid, screen)` | a screen on or off; a menu shown goes on the back history |
| `back(ucid)`, `closeMenus(ucid)`, `showing(ucid, screen)` | the menu before (none: closes); every menu off (the overlays stay); whether a screen is shown |
| `userName(ucid)`, `playerName(ucid)` | the connection's LFS names (`''` for -1); in single player, where LFS tells no user name, the one of the last time online |
| `playerKey(ucid)`, `driverKey(plid)` | whose results a player's or a driver's are ("Whose results they are" below) |
| `speedText(ucid, kmh)`, `speedText(ucid, kmh, false)` | a speed as the player wants to read it, `"100 km/h"` or `"62 mph"`; the number alone ("Units" below) |
| `isAdmin(ucid)` | whether it is an admin of the server; `false` until LFS has sent the names, and for -1. LFS does not tell when somebody becomes one: once a script has called it, the runner asks LFS again every 5 seconds, so a change shows that much later |
| `showSettings(ucid)` | opens LfsUI Runner's own menu with the settings of every project for this player, as `/i run settings` does: only for an admin of the server, the others are told so. In LfsUI Studio and in a test there is none, which the player is told (`checkSaid("the settings", /LfsUI Runner only/)`) |
| `playerLanguage(ucid)` | the language of a player's LFS, `en`, `de`, `el`..., in host mode ("Languages" below); `''` when LFS has not told it |
| `setTexts(texts, language)`, `textFor(ucid, name, given)`, `textIn(language, name, given)` | the script's texts by language; one of them for a player, or in a language ("Languages" below) |
| `isHost()` | `true` in host mode, `false` without it, and when this LFS turns out to be a guest |
| `sendMessage(ucid, text, sound)` | a message on the player's screen, up to 127 bytes; 255: every screen the project reaches (without host mode this computer's only); ignored for -1. `text` can be a text as `[name, given]` ("Languages" below): each player gets it in their own language. `sound` is one of LFS's ("Sounds" below), none when left out |
| `sendCommand(text)` | an LFS command as typed, up to 63 bytes (`/spec user`, `/pitlane user`, `/p_dt user`: on a host). A project with an `<about>` needs `commands="true"` in it, else this is an error |
| `driverName(plid)`, `driverUCID(plid)`, `carModel(plid)` | a car's driver, connection (-1: not reachable), car code (`XFG`; a mod's SkinID, six hexadecimal digits: the example project `mods` tells its name) |
| `carDetails(plid)` | what LFS tells of the car: AI or not, added mass, tyres... ("Car details" above) |
| `racePosition(plid)`, `lapNumber(plid)`, `speedKmh(plid)` | where a car is now |
| `trackName()` | the track's short name with its configuration (`BL1`, `BL1R`, `SO4X`), from LFS's state, which arrives just after the script loads: `''` in its top-level code, known from `onTrack` on (no car update needed) |
| `trackPath()`, `trackPosition(x, y)` | the track's middle line with the road's edges; where a place is along it ("The track's path" above) |
| `setCarUpdateInterval(ms)` | `onCarUpdate` every `ms` ms for every car (10 to 8000, in tens; 0: the program's own rate again, as when the script unloads). Fewer than the program's own rate are for this project alone: the race map and a recording keep theirs. Ask for what the script needs, as each update costs time: 500 ms for what is looked at once a second, 50 ms for a speed trap |
| `aiControl(plid, control, value, ms)`, `aiControl(plid, controls, ms)` | one control of an AI car of this computer ("AI cars" above); `value` and `ms` where it takes them; or several together, an object with their values |
| `aiHelp(plid, autoGears, brakeHelp, autoClutch)` | an AI driver's helps, each `true` or `false` |
| `viewCar(plid, view)`, `viewedCar()` | this computer's camera on a car, `view` when it is to change too ("The camera" above); the car it is on, 0 for none |
| `setCamera(camera, ms)` | the camera at a place of its own, `camera` an object with `x`, `y`, `z` and, when wanted, `heading`, `pitch`, `fov` ("A camera of its own" above) |
| `moveCar(plid, x, y, heading, repair)` | a car put at a place, standing ("A car put elsewhere" above); `repair` `false` when left out |
| `setLights(lights, bulbs, number)` | the bulbs of the start lights that are on, `lights` `"main"` or `"layout"` ("Start lights" above); without `bulbs` LFS's own again |
| `placeObject(kind, x, y, heading, options)`, `removeObject(number)` | an object put on the track, its number; taken away, without a number all of them ("Objects on the track" above) |
| `loadLayout(name)` | the objects of a layout saved in LFS, for `placeObject` ("Objects on the track" above); `null` for none |
| `loadSetup(name)`, `loadReplay(name)`, `loadLap(name, options)`, `loadTrackShape(name)`, `loadCarInfo(name)` | a setup, a replay's race and results, a lap's telemetry, a track's shape, a car with its setup from LFS's own files ([below](#lfss-own-files)); `null` for none |
| `lfsFiles(kind)` | the files of `"layout"`, `"setup"`, `"replay"`, `"lap"`, `"trackShape"` or `"carInfo"` there are, the newest first ([below](#lfss-own-files)) |
| `draw(name, x, y, shapes)`, `removeDrawing(name)` | a drawing over LFS ("Drawing over LFS" above); taken away, without a name all of them |
| `moveDrawing(name, place, ms, way)` | a drawing moved, turned, sized or faded in `ms`; `place` some of `{ x, y, rotate, scale, opacity }`; `false` when there is none |
| `sendPacket(type, fields)` | any packet LFS takes, by its fields' names or its bytes ("Sending packets" above). A project with an `<about>` needs `packets="true"` in it, else this is an error |
| `packetFields(type, data)` | the fields of a packet of `onPacket`, by their names ("Packets" above) |
| `setupValues(setup)` | the values of a setup of `onSetup` ("Setups" above) |
| `contactLink(text, plid1, plid2)` | a web address that shows anybody how these two cars touched last, or without `plid2` how the car hit an object ("A contact as a link" above); `''` when it was not in the last 15 s |
| `watchPlace(name, place)`, `removePlace(name)` | a place whose cars `onPlace` tells of ("Places" above); no longer, without a name none of them |
| `tellProjects(name, data)` | a message for the other projects running at once: their `onProjectMessage` ([below](#projects-that-work-together)) |
| `setShared(name, value)`, `getShared(name)` | a value every project running at once can read, the setting one too: an object, a list or a number as it was given; `null` for none |
| `webRequest(name, url, body, method, headers)` | calls an address on the web that whoever runs the project allowed; the answer comes as `onWebAnswer` ([below](#web-requests)) |
| `say(text, options)` | a text said by a voice of Windows' at this computer ([below](#sounds)) |
| `playSound(file, options)`, `playSound(tone)` | a WAV file of the project's data folder, or a tone, heard at this computer ([below](#sounds)) |
| `setAiInfoInterval(plid, ms)` | `onAiInfo` for this AI car every `ms` ms (10 to 2550), 0: no more; the car's own driver stops driving it |
| `setTimeout(run, ms, ...args)`, `setInterval(run, ms, ...args)` | runs a function once in `ms` ms, or every `ms` ms, with these arguments; gives a number ([Later, and again and again](#later-and-again-and-again)) |
| `everyDay(time, run, ...args)` | runs a function every day at a time of this computer, `"20:30"`, or on some days, `"Fri 20:30"`, `"1st 20:30"`; gives a number for `clearTimeout` |
| `clearTimeout(id)`, `clearInterval(id)` | the function of that number is not run any more; one that has run, or is none, is no error |
| `formatDateTime(format)` | the time now, by Delphi's `FormatDateTime`: `yyyy` year, `mm` month (minutes after `hh`: use `nn`), `dd` day, `hh` hour, `nn` minutes, `ss` seconds, `zzz` ms, `ddd` day name; other text as it is (`'yyyy-mm-dd hh:nn:ss'`) |
| `saveData(name, text)`, `loadData(name)` | text kept between runs: the file `<name>.json` in the folder `<project>.data\<server>` beside the project. `name` is 1 to 64 letters, digits, `_`, `-`; `loadData` gives `''` for none; no size limit but memory. Keep JSON in it: `saveData('users', JSON.stringify(users))`, `JSON.parse(loadData('users') || '{}')` |
| `dbQuery(sql, ...values)`, `dbExec(sql, ...values)` | the project's SQLite database (below): the rows as an array of objects; the number of rows changed |
| `dbQueryFile(file, sql, ...values)` | the rows of another SQLite file in the project's data folder, given by its name; `null` when there is none |

- A call with too few arguments throws.
- Every value of a connection or the project is a string: `getValue` gives one (`parseInt(getValue(ucid, 'pings'), 10)` for a number); convert with `String(n)` and `n.toFixed(1)`.
- An array or plain object given to any function goes as its JSON text (`log({lap: 3})` writes `{"lap":3}`).
- A changed value sends only the buttons whose text changed: updating a clock every second is cheap. The changes a function makes go out together when it returns.
- In top-level code `setGlobal`, `getGlobal` and the database work; a connection's values do not belong there: `setValue` in top-level code starts that connection's session at once, so `onSessionStart` runs before the rest of the top-level code. Set them in `onSessionStart`.
- In a text for LFS (a value a button shows, a message, a command) `^` before one of the letters `L E T B G C J S K H` switches the alphabet and is not shown: `^Start` shows `tart`. `setValue`, `setGlobal` and their `get` functions work so too; what is saved or in the database is not touched.
- **For each server** (`[Server <name>]` of `server.ini`) a project has data of its own: its folder is `<project>.data\<server>`, with the server's name, for `saveData`, the database and the settings. The script does nothing for it. Images and layouts are looked for there, then in `<project>.data`.
- `saveData` writes UTF-8 and `loadData` gives the text back exactly; it reads a UTF-8 file made by another program too.
- `saveData`, `loadData` and the database need the project saved to a file: without one they throw ("The project has no file to keep data beside: save it first").
- The race functions (`driverName` ... `speedKmh`) know a car once LFS has sent its position on a lap; before that they give `''`, 0 or -1. In LFS that is at once; a test sends a `carUpdate` first (the guide's section 8).

## Later, and again and again
`onTimer` comes every second. For any other time there are `setTimeout` and `setInterval`, as in a browser, and `everyDay` for a time of the day:

```js
// A screen for five seconds, longer when there is something new meanwhile
const hiding = {}; // by ucid
function tell(ucid, text) {
  setValue(ucid, "news", text);
  show(ucid, "News");
  clearTimeout(hiding[ucid]);
  hiding[ucid] = setTimeout(hide, 5000, ucid, "News");
}

// One thing after the other
const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));
async function countDown() {
  for (const text of ["3", "2", "1", "Go!"]) {
    sendMessage(255, text);
    await sleep(1000);
  }
}

everyDay("20:30", sendCommand, "/restart"); // by this computer's clock
everyDay("Sat+Sun 18:00", sendCommand, "/qualify");
everyDay("1st-7th Sun 20:00", sendCommand, "/restart"); // the first Sunday of each month
```

- **Give a function**, not a text: `setTimeout(hide, 5000, ucid, "News")` or `setTimeout(() => hide(ucid, "News"), 5000)`, never `setTimeout(hide(ucid, "News"), 5000)`.
- **The least is 10 ms**, also for `setInterval`. Windows' own clock goes in steps of some 16 ms, so a function can run that much late, never early. Times missed while something else ran are left out, not made up for.
- **Each run is a call of its own**, which may take a second at most. What it changes on the screens goes out as it ends.
- **They end with the script**: a disconnect, *Reload* or a project switched off leaves none, and nothing after an `await` runs any more.
- **Whom it is for may be gone by then**: `clearTimeout` in `onSessionEnd`, as another player can have the same `ucid` later. In `countDown` look after each `await` whether it is still wanted.
- **`everyDay(time, run, ...args)`** takes the time as `"20:30"`, by the clock of the computer the project runs on, and runs the function each day until `clearTimeout`. Words before the time are for some days only, and all of them have to fit:
  - days of the week by their English names, of which three letters are enough: `"Fri 20:30"`, `"Sat+Sun 20:30"`, `"Mon-Fri 20:30"`;
  - days of the month: `"1st 20:30"`, `"1st+15th 20:30"`, `"25th-last 20:30"`. `last` is the last day, whichever that is; a month without a 31st has none;
  - months by their names: `"1st Jan 0:00"`, `"Nov-Feb Fri 20:30"`;
  - so `"1st-7th Sun 20:30"` is the first Sunday of a month. One that never comes, `"31st Feb 20:30"`, is an error.

  Several at the same time run in the order the script set them. What the computer sleeps through runs as it wakes up.
- **An event that has to answer** cannot wait: `onCommand`, `onJoinRequest` and `onPlaceholder` must not be `async`. They can call a function that is.
- **An error** is in the log with its line, *in a timer*; the other functions run on, and so does the interval it was in. One in an `async` function is told too.
- **While the script is paused** in the debugger they wait, and run as it goes on.
- **10000 can wait** at a time; one more is an error.
- **In a test** they go by its clock: after `fastClock()` a `wait(5000)` runs all that is due in these 5 seconds, each at its time. The test itself has `wait`, not `setTimeout`.

## Projects that work together
Projects run at once in one program (LfsUI Runner Console with several projects) can work together. A project that runs alone calls the same functions, and nobody hears it.

```js
// The project with the money
setShared("bank", { currency: "$" });
function onProjectMessage(project, name, data) {
  if (name === "charge") tellProjects("charged", { ucid: data.ucid, paid: take(data.ucid, data.amount) });
}

// Another one, which sells something
if (getShared("bank")) tellProjects("charge", { ucid, amount: 150 });
```

- **Messages** are for what happens once. `tellProjects` goes to all others, never back to the sender. `project` is the sender's file name without `.lfsproj`; `name` is yours to choose, `data` a text, a number, an object, an array or nothing (`null`).
- **Shared values** are for what lasts. A project that starts later finds them with `getShared` in its top-level code; one that runs already gets `onShared` when a value changes. So neither has to start first.
- A shared value belongs to the project that set it last. When that one ends the value is gone, and the others get `onShared` with `null`; `setShared(name, null)` does the same. It stays when its script is loaded again (*Reload*). Nothing of it is saved.
- The others hear of it just after the function that said it has ended, not during it: an answer comes as a message of its own.
- Do not wait for an answer without end: the other project may end meanwhile. Work without it when it is not there.
- `ucid` and `plid` are the same in all of them.
- A player has one menu open: showing one closes that of another project. `showing` tells it is gone.
- The camera (`setCamera`, `viewCar`) and the start lights (`setLights`) follow the project that set them last. LFS gets them back as that one ends.
- An AI car is driven by the first project that uses `aiControl` on it, until it ends, lets go of the car (`stop`) or a race starts. Another project's `aiControl` does nothing for that car, and the log tells it once. `setAiInfoInterval` works for all of them.

## Settings
A constant of the script is a **setting** when the comment behind it says so: whoever runs the project changes it in LfsUI Runner (*Settings*) or LfsUI Studio (*Project > Edit settings...*), without touching the script. An admin changes it in LFS as well, by [a menu or a command](LfsUIRunner.md#settings-from-inside-lfs) of LfsUI Runner: no project needs a menu of its own for that.

```js
const TOW_PRICE = 150; // setting: Price of a tow, $ [0 to 10000]
const TELL_ALL = true; // setting: Tell everybody who was towed
const LEVEL = "normal"; // setting: How hard it is [easy, normal, hard]
const KEY = ""; // secret: Your key for the web site
```

- The constant begins its line, and its value is a number, a text in quotes (without a quote or a `\` in it), `true` or `false`. The script uses it like any other.
- The comment tells a user what it is, with its unit, as short as a line of a dialog. In brackets at its end are the least and the most of a number, or the values to choose from; without them any number or text is taken.
- `// secret:` in the place of `// setting:` marks a key or a password: a setting like any other, but the log writes `KEY=(not shown)`, the dialog shows stars, and it is neither told nor changed in LFS.
- One that is written wrong is told as an error when the script loads, with its line, and is no setting.
- What was chosen is kept in `settings.ini` in the folder `<project>.data\<server>`, a line `TOW_PRICE=300` for each value that is not the script's own, so a newer version of the project keeps it. A project that runs is loaded again when its settings change; one changed in LFS during a race as that ends, so what a script has only in memory is there until then. The value takes the place of the script's own as the script loads, and the log tells it (`Settings: TOW_PRICE=300`). Not in a test, which has data of its own.

## Web requests
A script can call an address on the web, to tell a Discord channel something or to ask for a table. It names each host it wants to reach as a constant that is `false`, and whoever runs the project allows it in the project's settings (*May reach discord.com on the web*). Until then nothing goes out.

```js
const WEB_DISCORD = false; // web: discord.com
const WEBHOOK = ""; // secret: Address of the Discord channel's webhook

function tellDiscord(text) {
  if (WEB_DISCORD && WEBHOOK) webRequest("discord", WEBHOOK, { content: text });
}

function onWebAnswer(name, status, text) {
  if (status < 200 || status > 299) log(`${name}: ${status} ${text}`);
}
```

- **The constant** tells the script whether it may: ask for it first. A request to a host that is not allowed, or that no constant names, is an error. It has to be `false` in the project: `true` there is an error, and nothing is allowed by it.
- **The host** is a name alone, `discord.com`, with its port when that is not 443. Another name of the same site is another host (`www.`).
- **Addresses** begin with `https://`, others are not taken. One that sends elsewhere is not followed: the answer has a status of 301 or 302.
- **`body`**: a text, or an object, which goes as JSON; none or `null` asks with GET, else it is a POST. `method` is another one of GET, POST, PUT, PATCH, DELETE, HEAD; `headers` an object, `{ "X-Key": "abc" }`.
- **The answer** comes some time later, while the game and the script go on: `onWebAnswer(name, status, text)` with the `name` you gave, HTTP's `status` (200 is fine) and the text (`JSON.parse(text)` for JSON). `status` 0: there was none, `text` tells why. A script that ended or was loaded again gets none for what it asked for before. The log tells of a request and its answer by the name, and not again while the same name has the same answer: so a page can be asked for every few seconds.
- **Limits**: 4 at a time, the next ones wait, 100 at most; 8 MB for an answer, 1 MB for a body; 30 seconds.
- **Secrets**, such as a webhook's address or a key, are settings marked with `// secret:`: so they are in the project's data folder, not in the project you give to others, and not in the log. Of an address in another setting the log shows only the host.
- **In a test** nothing is sent: `webRequests()` tells what the project asked for, `webAnswer(name, status, text)` answers. `settings({ WEB_DISCORD: true })` allows it there.

## Sounds
| Call | Who hears it |
|---|---|
| `sendMessage(ucid, text, "error")` | the player the message is for, on whatever computer: one of LFS's own sounds, `"message"`, `"system"`, `"invalidKey"` or `"error"` |
| `say("Car left", { language: "en", urgent: true })` | who sits at the computer the program runs on |
| `playSound("beep.wav", { volume: 0.5 })`, `playSound({ tone: 880, ms: 120 })` | the same |

```js
const VOICE_VOLUME = 100; // setting: Volume of the voice, in %; 0: it is silent [0 to 100]

function speak(text) {
  if (VOICE_VOLUME) say(text, { language: "en", volume: VOICE_VOLUME / 100 });
}
```

- **On a server** only `sendMessage` reaches the players: `say` and `playSound` are for a project that serves one driver, at their own computer.
- **`say`** speaks with the voices of Windows. Its options, all of which can be left out:
  - `language`: that of the text, `"en"`, `"de"`, `"el"`...: a voice that speaks it is taken. Give it always: without it the voice chosen in Windows reads the text, whatever its language. When Windows has none for it, another voice speaks and the log says so once;
  - `urgent`: `true` says it now, in the place of all that is being said or waits. For what is true at this moment only, such as a car alongside. Else it waits for what was said before, also by other projects: they share one voice;
  - `volume`, 0 to 1, and `speed`, from 0.33 to 3 times as fast (1).
- At most ten texts wait: more are left out. Say little: what takes two seconds to say is two seconds old at its end.
- Colour codes in a text, as names have them, are not read.
- **`playSound`** plays a WAV file by its name alone. It is looked for in the project's data folder, `<project>.data\<server>`, then in `<project>.data`, where a user puts one for every server. MP3 is not played. A project cannot bring files along: a tone is always there, `tone` in Hz (20 to 20000), `ms` how long (200 when left out, 10000 at most). `volume` is 0 to 1. Up to 16 sounds are heard at once.
- **What cannot be heard is no error**: a file that is missing, a computer without speech or sound. The log tells it once. Under Wine there is no speech.
- What still plays as the script ends is stopped.
- **Let its user switch it**: a volume as a setting, 0 for none.
- **In a test** nothing is heard: `sounds()` tells what would have been.

## Texts and names
- Names come with LFS's colour codes (`^1Bob`) and their letters as they are (`TmaxCanavarı`, `Γιώργος`): sent back in a message or a button they show as in LFS, and so do letters the script writes itself. Only the log shows texts without the colour codes (`Bob`). Compare names as given, and print them followed by a colour code to stop their colour running on (`name + '^7'`).
- `^0`..`^9` change the colour in a text: `^1` red, `^2` green, `^3` yellow, `^4` blue, `^5` violet, `^6` cyan, `^7` white, `^8` the default colour (in a message LFS's, in a button its own).
- The script's strings are Unicode; what it sends to LFS is encoded in LFS's code pages for you.

### Whose results they are
A player name can change, and anybody can take one. Keep what belongs to a driver under `driverKey(plid)`, or `playerKey(ucid)` for a player without a car:

- the LFS user name in small letters, for whoever LFS tells it of;
- `?` and the player name, colour codes and all, for the others: AI drivers, and another computer's drivers without host mode. No user name has a `?`, so an AI driver called as you are is somebody else.

In single player LFS tells no user name. The programs remember this computer's from the last time it was online, for all projects, so `userName(0)` and the keys are the same there; before that the player name counts. Results kept under a player name can be given to its user as LFS tells who that is:

```js
function onPlayerKnown(ucid, key, nameKey) {
  if (key !== nameKey) dbExec("UPDATE laps SET who = ? WHERE who = ? AND ai = 0", key, nameKey);
}
```

### Units
Each player chooses their own with `/i run units mph` or `/i run units km/h`, in every project, and no admin is needed for it. The programs remember it by the LFS user name. Write a speed with `speedText(ucid, kmh)`; where a table or a HUD has the unit apart, `{units}` on a screen gives `km/h` or `mph`, as `{player}` gives the name. Values the script has set follow as it sets them again.

### Languages
LFS tells a host the language of each player's LFS, if the host has an admin password. Give all texts of the script to `setTexts`, and each player reads theirs:

```js
const LANGUAGE = "en"; // setting: Language of a player whose LFS does not tell its own [en, el]

const TEXTS = {
  close: { en: "Close", el: "Κλείσιμο" },
  best: { en: "New best of {name}: {time}", el: "Νέο ρεκόρ, {name}: {time}" },
  laps: {
    en: ({ count }) => `${count} ${count === 1 ? "lap" : "laps"}`,
    el: ({ count }) => `${count} ${count === 1 ? "γύρος" : "γύροι"}`,
  },
  said: "^3Records: ^7{what}",
};
setTexts(TEXTS, LANGUAGE);

sendMessage(255, ["best", { name: driverName(plid), time: "1:24.50" }]); // to each in their language
setGlobal("driven", ["laps", { count: 12 }]);
sendMessage(ucid, ["said", { what: ["laps", { count: 1 }] }]); // a text in a text
```

- **A text** has its languages beside each other, and who translates it writes no JavaScript: `{time}` stands where that language wants it. Only one whose words depend on what is given (*1 lap*, *2 laps*) needs a function. One that is the same in all languages is written once, as `said`.
- **Where one is wanted** `sendMessage`, `setValue` and `setGlobal` take `[name, given]`. A value follows by itself: for a player who comes later, and as LFS tells a language, which comes just after the player. What is given can be a text itself, as `[name, given]`, or a list of them.
- **A screen's fixed texts** need no value: `text="{close}"` shows the text `close`. A `<value>` of that name would hide it.
- **`textFor(ucid, name, given)`** gives a text as a string, to join it to others, `textIn(language, name, given)` one in a language (`""`: the second argument of `setTexts`), for the log or the news of a server. A language there is not is English.
- **Without host mode** LFS tells no language: then the second argument of `setTexts` counts.

`playerLanguage(ucid)` gives a player's code, `''` while LFS has not told it. The codes: `en de pt fr fi no nl ca tr es it da cs ru et sr el pl hr hu sv sk gl sl be lv lt zh-TW zh-CN ja ko bg uk id ro`.

## The database
A project's script keeps tables of its own in an SQLite database, `data.db` in the folder `<project>.data\<server>` beside the project, made when first used:
```js
dbExec("CREATE TABLE IF NOT EXISTS laps (driver TEXT, car TEXT, ms INTEGER)");

function onLap(plid, lapTime) {
  dbExec("INSERT INTO laps VALUES (?, ?, ?)", driverName(plid), carModel(plid), lapTime);
  const best = dbQuery("SELECT driver, min(ms) AS ms FROM laps WHERE car = ?", carModel(plid))[0];
  sendMessage(driverUCID(plid), "Best in " + carModel(plid) + ": " + best.driver + " " + best.ms / 1000 + " s");
}
```
- **Values**: give them as `?` and arguments, never pasted into the SQL (a driver's name can hold quotes). Up to 15 per call. `null`/`undefined` become NULL, booleans 1/0, an array or object its JSON text.
- **Rows**: `dbQuery` gives every row as an object, its columns by name (`AS` names a computed one). Integers and reals come back as numbers, text as strings, NULL as `null`, a blob as a string of hex digits.
- **Several statements** in one text run in order, the ones before an error done. The values bind in order across them: the first statement takes as many as it has `?`, the next the following ones; the values must match the `?` of all of them together.
- **What the calls give**: `dbQuery` gives the rows of every statement in its text, one array, including those of `INSERT ... RETURNING` and `UPDATE ... RETURNING` (`dbQuery('UPDATE accounts SET cash = cash + ? WHERE name = ? RETURNING cash', 10, name)[0].cash`). `dbExec` gives the rows that `INSERT`, `UPDATE` and `DELETE` changed, 0 for `BEGIN`, `COMMIT`, `CREATE` and the like.
- **Transactions**: the script has one connection to the database from its first call until it stops, so a `BEGIN` in one `dbExec` and the `COMMIT` (or `ROLLBACK`) in a later call make one transaction, and every call between them is part of it. Use that for all-or-none changes over several calls (`dbExec('BEGIN')`, the writes, `dbExec('COMMIT')`, with `ROLLBACK` in a `catch`); a nested `BEGIN` is an error. A transaction left open when the script stops is rolled back.
- **Errors** are thrown: `try { ... } catch (e) { log(e.message); }`.
- **When**: the database works from the script's top-level code on: create the tables there, with `CREATE TABLE IF NOT EXISTS` and `CREATE INDEX IF NOT EXISTS`. It opens at the script's first call and closes when the script stops.
- **Speed**: the database runs in SQLite's WAL mode: a write is about 0.03 ms, an indexed query well under a millisecond. A query run again is not parsed again, so keep each SQL text constant (`const SQL = { ... }`) and give what changes as values. Still, do not run per-connection queries every second; cache results until the data changes.
- **SQLite 3.55**: upsert (`INSERT ... ON CONFLICT (...) DO UPDATE`), `RETURNING`, window functions, JSON and math functions.
- **Files**: the SQL reaches no other file: `ATTACH` of a file, `VACUUM INTO` and extensions are refused. To take over what another program keeps, its user puts a copy of the file into the project's data folder (or into `<project>.data`, for every server) and `dbQueryFile("GripPB.dbs", "SELECT ...")` gives its rows: the file is only read, on a connection of its own, so a query sees either it or the project's tables (`laptimes` does so). Any SQLite tool opens `data.db`, between runs or while it runs; while it is open `data.db-wal` and `data.db-shm` sit beside it, merged into `data.db` when it closes.

## LFS's own files
A script reads files that LFS keeps in its `data` folder on this computer, by their names alone; it changes none, and reaches no other file:

| Function | File, in LFS's `data` | Gives |
|---|---|---|
| `loadLayout(name)` | `layout\*.lyt` | The objects of a layout ("Objects on the track" above) |
| `loadSetup(name)` | `setups\*.set` | What `setupValues` gives, and `setup`, the text of `onSetup` |
| `loadReplay(name)` | `mpr\*.mpr`, `spr\*.spr` | What the replay tells of its race. Not how the cars drive: only LFS can play that |
| `loadLap(name, options)` | `raf\*.raf` | A lap's telemetry. LFS writes the file in a replay of single player: Esc, *Output lap data* |
| `loadTrackShape(name)` | `smx\*.smx` | A track as triangles. LFS comes without these files, and there may be none for the tracks of today |
| `loadCarInfo(name)` | `raf\*_info.bin` | A car with its setup: mass, power, gears, wings, each wheel. LFS writes the file in the garage at the key O, one for each car (`"XRG_info"`, a mod's `"8C7C7F_info"`), over the one before |

```js
function onCommand(ucid, name) {
  if (name !== "last") return false;
  const file = lfsFiles("replay").find((one) => one.file.endsWith(".mpr"));
  const race = file && loadReplay(file.file);
  const winner = race?.results[0];
  sendMessage(ucid, winner ? `${race.track}: ${winner.name} in ${winner.car}` : "No finished race");
  return true;
}
```

- **Names**: with the extension or without. A file in the project's data folder (`<project>.data\<server>`, then `<project>.data`) comes before LFS's of the same name, and a test has the former alone (`saveBytes` makes one). `null` for none; a file of another kind, of a newer LFS or cut short is an error, so put a loop over many into a `try`.
- **`lfsFiles(kind)`**: `{ name, file, time, size }` each: `name` without the extension, `file` with it (a replay of each kind can have the same name), `time` when it was written, for `new Date(time)`, `size` in bytes.
- **Replays**: both kinds have `multiplayer`, `lfsVersion`, `track` (`"BL1"`), `trackName`, `kind`, `laps` and `minutes` as in `onRaceStart`, `weather`, `wind` (0 to 2) and `cars`.
  - One of single player has `hotlap`, `user`, `name`, `car` (its long name, `"XF GTI"`), `controls` as in `carDetails`, `length` in ms, `bestLapNumber` and `splits` in ms, the last one the lap; `null` or an empty array for what LFS did not write.
  - One of a server does not tell a qualifying: its `kind` is `"practice"`. It has `started` (ms, for `new Date`), `joinedLate` and `results`, in their order: `{ position, name, user, plate, car, raceTime, bestLap, lapsDone, stops, penaltySeconds, disqualified, start, addedMass, restriction, controls }`, `start` the place on the grid. `results` is empty for a race that was not finished, also the one LFS is recording now.
- **Laps**: `{ lfsVersion, track, trackName, config, weather, name, car, controls, legal, splits, trackLength, mass, sprungMass, frontAntiRoll, rearAntiRoll, finalDrive, gears, wheels, points }`. `legal` is `null` when LFS does not know.
  - `points` has one every 100 ms, or as `{ every: 10 }` says (LFS 0.8 writes one each ms, earlier ones each 10): `{ time, x, y, z, speed, heading, throttle, brake, clutch, handbrake, steer, gear, rpm, sideG, forwardG, upG, lapDistance, trackDistance }`, named and measured as in `onPhysics`, the forces in G. Compare two laps by `trackDistance`, not by `time`.
  - `{ wheels: true }` gives each point its `wheels` too, as in `onPhysics` without `touching`, `slipRatio` and `slipAngle`. `wheels` of the lap itself says what they are: `{ x, y, z, radius, width, travel, tyre, stiffness, bumpDamping, reboundDamping, maxBrake }`, `x` to the right and `y` to the front of the car.
- **Shapes of tracks**: `{ trackName, lowDetail, groundColor, objects, checkpoints }`. An object is `{ x, y, z, radius, points, colors, triangles }`, its lists flat to be small: `points` three metres for each point, `colors` a number for each (`0xRRGGBB`), `triangles` three numbers of points for each, from 0. `checkpoints` has numbers of objects.
- **Cars**: `{ car, driver, fuel, mass, frontWeight, wheelbase, centreOfMass, tank, inertia, torque, torqueRpm, power, powerRpm, drive, torqueSplit, efficiency, gears, reverse, finalDrive, parallelSteering, brakeStrength, brakeBalance, aero, wheels }`, as the car stands in the garage. `car` is as in `carModel`, `fuel` in litres, `power` in kW, torques in Nm, `drive` `"rear"`, `"front"` or `"all"`, shares and balances in % (to the front), `inertia` `{ pitch, roll, yaw }` in kg m². Places have `x` to the right, `y` to the front, `z` up, in metres.
  - **`driver`** is `false` and `fuel` 0 when they are set to *Out* in the garage: `mass` and the loads are without them then. Ask for *In*.
  - `aero` has `rearWing`, `frontWing`, `undertray` and `body`: `{ x, y, z, downforce, drag }`, in N for a speed of 1 m/s; times the square of the speed for another.
  - `wheels` are in the order of `onPhysics`, but as many as the car has: a motorbike has two, so tell front and rear by `y`. Each `{ x, y, z, tyre, pressure, airTemperature, radius, width, sidewall, rimRadius, rimWidth, travel, compression, stiffness, bumpDamping, reboundDamping, antiRoll, tyreStiffness, tyreCompression, load, unsprungMass, inertia, toe, camber, inclination, caster, scrubRadius }`: stiffness in N/mm, damping in Ns/mm, pressure in kPa, angles in degrees, `load` in N, `travel` all the suspension has and `compression` what is used of it.
- **Load once**, not in `onCarUpdate`: a lap of 100 s takes some 10 ms, 150 with `{ every: 10, wheels: true }`. Keep what you need of a track's shape, not all of it: a script has 64 MB.

## Errors and debugging
- A script that does not compile is not run: the log shows the error with its line (the studio's *Check* shows it before saving; a double click on it goes to the line).
- An error while a function runs is logged with its line; the screens and the other functions go on. A call running longer than a second is stopped with an error.
- To follow a script line by line, run it in LfsUI Studio (Run > Run in LFS) with breakpoints in its editor, or a `debugger;` statement; a test the same way, with the test shown (*Test* over the editor). LfsUI Runner runs it without stopping (`debugger;` does nothing there).
