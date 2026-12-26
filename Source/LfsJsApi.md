# LfsUI script API (JavaScript)

An LfsUI project (`.lfsproj`) holds one JavaScript script, its `<script>` section. LfsUI Runner runs it with the project's screens next to LFS; LfsUI Studio edits it (its main window), runs it the same way (Run > Run in LFS) and debugs it. This file is the script's whole API: the events it gets, the functions it calls, and what they mean. How a project is written around it (the file, layouts, values, commands, patterns, tests) is in the developer guide, `AGENT.md`.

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
The driver running the project chooses, for LfsUI Runner and LfsUI Studio together: *Host mode* on LfsUI Runner's tool bar, or in LfsUI Studio's Tools > Options. It is off unless they turned it on.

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
  2. The connection's session starts: `onSessionStart(0)`, then the screens with `autoshow` show. Its names may not be known yet (`userName(0)` and `playerName(0)` give `''`): LFS sends them just after, with no event; `{user}` and `{player}` follow by themselves. `onTrack` comes as soon as the track is known. To decide per connection whether a screen shows at start, give it no `autoshow` and `show()` it in `onSessionStart`.
  3. The cars already in the race come as `onPlayerJoin(..., inRace = true)`.
  4. Then the events as they happen.
- **Lifetime**: global variables live until the script stops: a disconnect, *Reload*, or the program closing. A disconnect (*Stop* in LfsUI Studio, *Run in LFS* pressed again in LfsUI Runner, LFS gone, the program closing) ends every session first, this computer's (0) too: `onSessionEnd` comes for each, then the script stops; connecting again starts as the first time (`onSessionStart`, the `autoshow` screens). *Reload* (the studio's *Apply*) stops it with no event and loads it again: the cars in the race come as `onPlayerJoin(..., inRace = true)`, as at connect; the sessions go on with their values, without an `onSessionStart`. Nothing runs when the script stops, and what `setTimeout` had waiting is gone: write what must last as it changes, or every few `onTimer` ticks.
- **Race start**: `onRaceStart` comes for a start and a restart alike; LFS does not tell them apart. The cars stay in the race with their `plid`, without another `onPlayerJoin`: clear what the script keeps of their unfinished laps. The first lap comes with `lapsDone` 1. `onRaceEnd` comes when LFS goes back to the race setup screen. The start of a lap has no event.
- **Events asked for**: the programs' InSim asks LFS for contacts, object hits, hotlap violations, car positions and players' setups (`AF_ISF_CON`, `AF_ISF_OBH`, `AF_ISF_HLV`, `AF_ISF_MCI`, `AF_ISF_SET`), so every race event below arrives. A flag taken out of `insim.ini`'s `Flags` turns the events that need it off. Join requests (`AF_ISF_REQ_JOIN`) are asked for by themselves, as the program connects, for a script that has `onJoinRequest`.

## Events
Each is optional: a script handles the events it has.
```js
function onSessionStart(ucid) { }                       // a connection's first screen
function onSessionEnd(ucid) { }                         // it left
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
function onPit(plid, lapsDone, stops, fuelAdded, tyres) { } // a pit stop begins
function onPitEnd(plid, stopTime) { }                   // it is over
function onPitLane(plid, what) { }                      // the pit lane entered or left
function onPenalty(plid, oldPenalty, newPenalty, reason) { }
function onContact(plid1, plid2, closingSpeed, approach1, approach2) { } // two cars touched
function onObjectHit(plid, closingSpeed, x, y, object) { } // a car hit an object; object: its number, of placeObject
function onHotlapViolation(plid, kind, speed, x, y) { } // 'ground' (off the track), 'wall',
                                                        // 'speeding' (in the pit lane), 'outOfBounds'
function onCarReset(plid) { }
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
function onSetup(plid, car, fuel, setup) { }            // a player sent their setup
function onProjectMessage(project, name, data) { }      // another project running at once says something
function onShared(project, name, value) { }             // another project running at once set a shared value
function onWebAnswer(name, status, text) { }            // the answer to a webRequest
function onPacket(type, data) { }                       // what LFS sends, as it came
```
- **A button's function**: a name in a button's actions that is no action (`pingClick` in its `onclick`, the studio's *OnClick*) calls the script's function of that name: `function pingClick(ucid, clickId, cflags, text) { }`. `clickId` is the button. A click gives `cflags` (1 left button, 2 right button, 4 Ctrl, 8 Shift) and `text` `''`; a type-in (`ontype`) gives `text` and `cflags` 0. It must be a function declaration, as must the events: one in a constant (`const pingClick = () => ...`, `const onLap = ...`) is not found. For a button the log says *Button 5 calls pingClick, which the script does not have*; an event is not called, without a word.
- **Commands**: `onCommand` runs first; when it does not return `true`, a screen whose `command` is that name shows.
- **Chat**: `onChat` comes for every line a player writes, on any computer. `name` is who wrote it, `plid` their car, 0 when they have none; `ucid` is -1 for another computer's player without host mode. `text` comes without colour codes (with them when `Flags` in `insim.ini` has `AF_ISF_MSO_COLS`), `name` with those of the name. A line starting with the command character (`!name`) is a command and does not come here, nor do LFS's own messages. What the script says itself with `sendCommand` comes back too: a script that answers chat must not answer itself.
- **The track**: `onTrack(track)` comes with the short name `trackName()` gives: once after the script has loaded, and then as LFS goes to another track. It does not come for a race start. Work out there what belongs to the track, such as `trackPath()`, and fill the screens again.
- **Names**: `onPlayerRename` comes when a player changes their name in LFS, not when LFS tells it the first time. `playerName(ucid)`, `driverName(plid)` and the screens' `{player}` have the new one already. `ucid` is -1 for another computer's player without host mode: tell them by `oldName`. The user name never changes.
- **Placeholders**: `onPlaceholder(ucid, name)` is asked for a `{name}` that no value gives (the guide's section 5 tells the order), `name` as written in the text, whenever the connection's buttons are worked out again: it suits texts computed when shown; for data that changes, set values.
- **Penalties**: `onPenalty` comes at every change of a car's penalty. `oldPenalty` / `newPenalty` are 0 none, 1 drive-through, 2 drive-through that can now be served, 3 stop-go, 4 stop-go that can now be served, 5 30 s added, 6 45 s added. A penalty given goes to 1, 3, 5 or 6; 1 to 2 or 3 to 4 is the same penalty becoming servable; 0 is a penalty served or cleared. `reason` is 0 unknown or cleared, 1 admin, 2 wrong way, 3 false start, 4 speeding in the pit lane, 5 stop-go too short, 6 compulsory stop too late.
- **Fuel**: LFS tells it at each lap and split, and what a stop adds, only with `/showfuel yes` (a host's setting); otherwise `fuel` and `fuelAdded` are `null`. Check for `null`: 0 is an empty tank.
- **Pit stops**: `onPitLane` comes with `what` `'enter'`, `'noPurpose'`, `'driveThrough'` or `'stopGo'` as a car enters, `'exit'` as it leaves, one that comes out of its garage too; `onPit` when it stops at its garage, `onPitEnd` when it may go, `stopTime` in ms. `tyres` is an array of four, rear left, rear right, front left, front right: the compound put on (`'R1'` to `'R4'`, `'road super'`, `'road normal'`, `'hybrid'`, `'knobbly'`), `''` for one not changed.
- **Finish and result**: `onFinish` is the car crossing the line, `onResult` what counts: LFS confirms it later, with penalties. `position` is 1 for the winner, 0 for a result not in the table. `raceTime` holds `penaltySeconds` already; in qualifying it is the session's time. Take `name`, not `plid`: it is 0 for a driver who has left, in both events.
- **Gauges**: `onGauges` is, with `onPhysics`, an event a script switches on by having it: the program then receives LFS's OutGauge. It needs `OutGauge Mode 1` (2: in replays too) and an `OutGauge Port` in LFS's `cfg.txt`; with it off the log says so. Only one program can receive on a port, so a dashboard program on the same one keeps it from the script. It tells of the car viewed on this computer alone: `throttle`, `brake` and `clutch` are 0 to 1, `gear` is -1 reverse, 0 neutral. `lights` is an array of the dashboard's lights that are on: `'shift'` (LFS's own shift light), `'fullBeam'`, `'dipped'`, `'sideLights'`, `'fogRear'`, `'fogFront'`, `'signalLeft'`, `'signalRight'`, `'signalAny'`, `'handbrake'`, `'pitSpeed'` (the limiter), `'tractionControl'`, `'abs'`, `'oil'`, `'battery'`, `'engine'`, `'fuel'`, `'neutral'`: `lights.includes('shift')`. It comes as often as LFS's `OutGauge Delay` says, up to 100 times a second: keep it light.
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
- **A car put elsewhere**: `moveCar(plid, x, y, heading, repair)` puts a car on the highest ground at a place, standing, `heading` in degrees as in `onCarUpdate` (0 is north); under a bridge that is the bridge. With `repair` true its damage is gone. `x` and `y` reach 2047 metres from the middle of the map. LFS does it in single player and for the host of a server; `onCarReset` comes with it. Not on the grid: LFS was seen to give a car moved there a drive-through and a stop-go. Look first that no car is near: `trackPosition` tells where the others are. The next `onCarUpdate` has the new place.
- **Objects on the track**: `placeObject(kind, x, y, heading, { color, z })` puts one, such as a cone, on the highest ground at a place and gives its number; `removeObject(number)` takes it away again, `removeObject()` all of the project's. When the script ends its objects go by themselves; those of LFS's own layout, or of another project, stay.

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
  | `line` | `points`: `[x, y, x, y, ...]`, 2 to 2000 of them | `thickness` (0.5), `smooth: true` for a curve through them |
  | `area` | `points` of its outline, at least 3 | |
  | `box` | `x`, `y` of its upper left corner, `width`, `height` | `thickness` for an outline alone |
  | `circle` | `x`, `y` of its middle, `radius` | `thickness` for an outline alone |
  | `arc` | `x`, `y`, `radius`, `from`, `to` in degrees: 0 is up, clockwise | `thickness` (0.5) |
  | `image` | `file`, `x`, `y` of its upper left corner, `width` or `height` (the other follows the picture) or both | No `color`. A PNG, JPEG, BMP or GIF in the project's data folder (`<project>.data`), by its name alone; see-through where the picture is. One that is missing is told in the log and left out: a test needs none |
  | `text` | `x`, `y` of its middle's height, `text` | `size` (5), `align`: `"left"`, `"center"` or `"right"` of `x`. Colour codes are left out |

  - `color` is `"white"` (when left out), `"black"`, `"grey"`, `"red"`, `"green"`, `"yellow"`, `"blue"`, `"orange"`, `"violet"`, `"cyan"` or any `"#ff8000"`. A wrong shape is an error that tells which one, and the drawing stays as it was.
  - The drawings lie over LFS's buttons, a later one over an earlier. They take no clicks: put a button beside or under them for that.
  - Whoever runs the project can move a drawing with the mouse and size it: `/i run move` in LFS. Where it is then is kept beside the project (`drawings.ini` in its data folder), as a distance from the place the script gives, so go on drawing at your own. Drawings whose names begin the same up to a dot, `dial.face` and `dial.needle`, are moved as one: name what belongs together so.
  - They are seen in the game only, not in LFS's entry screen, and go with Shift+B and Shift+F as the buttons do. LFS has to run in a window or borderless, on the computer the project runs on.
  - What moves can be drawn at every `onGauges` or `onCarUpdate`; some 30 times a second is smooth. Draw what stays as it is, such as a dial's face, under a name of its own and only once. Round the numbers, which makes a long line quicker.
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
- **Setups**: `onSetup` comes when a player sends their setup in LFS, not when they load one. `fuel` is the load at the start in %, `setup` the setup's bytes as text (240 digits): the same setup gives the same text, so a script can recognise one it has seen. LFS does not send its name.
- **Contacts**: `approach1` and `approach2` are each car's speed toward the other at the moment (m/s; 0 or less: moving away). The car whose approach is most of the sum closed the gap (a fair rule: blame a car whose approach is at least 70% of both, else share the blame).
- **Joining**: a driver who goes to the garage (Shift+P) keeps the car's `plid` and gets no `onPlayerLeave`; leaving the pits again brings `onPlayerJoin` with that same `plid`, maybe in another car. Treat a known `plid` as an update of that car. A driver who spectates leaves (`onPlayerLeave`) and comes back with a new `plid`. A connection's AI drivers share its ucid; `ai` tells them from the driver.
- **Car details**: `carDetails(plid)` gives what LFS tells of a car as it joins or leaves the pits: `{ ai, addedMass, restriction, tractionControl, abs, symmetricWheels, fuel, tyres }`, `null` for a car not in the race. `addedMass` in kg, `restriction` the intake's in %, `tractionControl`, `abs` and `symmetricWheels` what the setup has on, `fuel` in % (`null` without `/showfuel yes`), `tyres` the four compounds as in `onPit`. LFS does not tell the setup's name: a change in these hints at another one.
- **Flags**: `onCarFlag` comes when LFS's opinion of a car changes, as its car updates tell it: `'blue'` it is in the way of a car a lap ahead, `'yellow'` slow or stopped in a dangerous place, `'offTrack'` outside the path, `'retired'`, `'lagging'` its positions come late. `raised` is `true`, and `false` when it is over. Flags already up when the script loads come with the first car update.
- **Race starts**: `kind` is `'race'`, `'qualifying'` or `'practice'`. A race has its `laps`, or its `minutes` when it goes by hours; qualifying has its `minutes`. The other is 0, both in practice and in a race without lap timing. `cars` is the number of cars in it.
- **Other projects**: `onProjectMessage` and `onShared` come from the projects that run at once with this one ([below](#projects-that-work-together)).
- **Packets**: `onPacket` is for what no other event tells, such as votes or a layout's objects. `type` is the packet's name in LFS's `docs\InSim.txt` without `ISP_`, `data` its bytes as an array of numbers, in the order given there: for `struct IS_VTN` (`Size, Type, ReqI, Zero, UCID, Action`) `if (type === "VTN") log("connection " + data[4] + ", vote " + data[5]);`. A number of several bytes starts with the lowest: `data[4] + data[5] * 256`, and to send `n & 255, (n >> 8) & 255`.
- **Sending packets**: `sendPacket(type, data)` sends any packet LFS takes, for what no function here does, such as what the layout holds. `type` and `data` are as `onPacket` has them; the first two bytes, size and type, are filled in whatever they are, and those left out at the end are 0. Give the third byte (`ReqI`) a number of your own and LFS's answer comes to `onPacket` with it, to this project only. How many objects the layout has:
  ```js
  sendPacket("TINY", [0, 0, 6, 20]); // 20: TINY_AXI, 6: a number of ours
  function onPacket(type, data) {
    if (type === "AXI" && data[2] === 6) log(data[6] + data[7] * 256 + " objects");
  }
  ```
  - An error, and nothing sent: a packet LFS does not take, one longer than it says or can be, a number that is no byte, and what would end the connection, which is every project's (`ISI`, `TINY` with `TINY_CLOSE`). What is wrong in the bytes themselves only LFS can tell, in red on its screen.
  - Use the function where there is one: what `setCamera`, `setLights`, `aiControl`, `placeObject`, `draw` and `show` did is undone as the script ends. What a packet did stays.
  - It comes ahead of the packet's own event (`onLap` for `LAP`). The car positions (`NLP`, `MCI`) do not come: use `onCarUpdate`.
  - Connections have LFS's own numbers, not the script's `ucid`, and texts are bytes in LFS's code pages: use the other events for both.
  - Only what LFS sends the program anyway comes; a script cannot ask for more. That is every packet LFS sends without a flag, such as `FLG`, `CSC`, `PLP`, `VTN` and `TOC`, and those of the flags in *Events asked for*. While the script is paused in the debugger packets are dropped.
  - Having it costs a call at every packet: leave it out when you do not need it.
- **Hotlap violations**: `speed` in m/s; `x`, `y` where it happened.
- **Car updates**: `speed` (km/h), `x` and `y` are fractional (round them to show them). `heading` is where the car points, `direction` where it moves (of no use while it stands still); both are fractional too. Their difference is the drift angle: `((heading - direction + 540) % 360) - 180`, above 0 with the nose to the left. A car's front is the vector `(-sin(heading), cos(heading))`, its right `(cos(heading), sin(heading))`, which tells whether another car is left or right of it. They come for every car 10 times a second by default in LfsUI Runner, 33 times in LfsUI Studio (`UpdateRate` in `insim.ini`): keep `onCarUpdate` light. `node` is the place on the track's path as LFS counts it: `trackPath().nodes[node]`.
- **The track's path**: `trackPath()` gives LFS's own path of the track, read from the LFS on this computer. Take it once and keep it: it is large, and the same until the track changes. It is `null` for a track without one (an open configuration, a drag strip), and before the track is known (`trackName()`):

  | Field | Is |
  |---|---|
  | `nodes` | every node by its number: `x`, `y`, `z` in the middle of the road, `direction` (as `heading`), and metres to either side of the middle: `roadLeft`, `roadRight` to the road's edges, `outerLeft`, `outerRight` to those of the ground LFS counts as driveable |
  | `lap` | the numbers of a lap's nodes in driving order, the first at the finish line; empty for a track without a lap |
  | `length` | metres of a lap |

  `trackPosition(x, y)` tells where a place is on that lap: `along`, the metres from the finish line, `right`, those to the right of the middle (below 0: left), the `direction` of the road there and the `node` before it; `null` without a lap. Where two pieces of road lie beside or over each other it takes the nearer one.
- **What a script is not told**: a car's damage and tyre wear, which LFS does not send (simulate them).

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
| `getValue(ucid, name)`, `setValue(ucid, name, value)` | a connection's value (its `{name}` placeholders) |
| `getGlobal(name)`, `setGlobal(name, value)` | the project's value (every connection) |
| `show(ucid, screen)`, `hide(ucid, screen)` | a screen on or off; a menu shown goes on the back history |
| `back(ucid)`, `closeMenus(ucid)`, `showing(ucid, screen)` | the menu before (none: closes); every menu off (the overlays stay); whether a screen is shown |
| `userName(ucid)`, `playerName(ucid)` | the connection's LFS names (`''` for -1); in single player LFS tells no user name |
| `isAdmin(ucid)` | whether it is an admin of the server; `false` until LFS has sent the names, and for -1. LFS does not tell when somebody becomes one: once a script has called it, the runner asks LFS again every 5 seconds, so a change shows that much later |
| `playerLanguage(ucid)` | the language of a player's LFS, `en`, `de`, `el`..., in host mode ("Languages" below); `''` when LFS has not told it |
| `isHost()` | `true` in host mode, `false` without it, and when this LFS turns out to be a guest |
| `sendMessage(ucid, text)` | a message on the player's screen, up to 127 bytes; 255: every screen the project reaches (without host mode this computer's only); ignored for -1 |
| `sendCommand(text)` | an LFS command as typed, up to 63 bytes (`/spec user`, `/pitlane user`, `/p_dt user`: on a host) |
| `driverName(plid)`, `driverUCID(plid)`, `carModel(plid)` | a car's driver, connection (-1: not reachable), car code (`XFG`; a mod's SkinID, six hexadecimal digits) |
| `carDetails(plid)` | what LFS tells of the car: AI or not, added mass, tyres... ("Car details" above) |
| `racePosition(plid)`, `lapNumber(plid)`, `speedKmh(plid)` | where a car is now |
| `trackName()` | the track's short name with its configuration (`BL1`, `BL1R`, `SO4X`), from LFS's state, which arrives just after the script loads: `''` in its top-level code, known from `onTrack` on (no car update needed) |
| `trackPath()`, `trackPosition(x, y)` | the track's middle line with the road's edges; where a place is along it ("The track's path" above) |
| `setCarUpdateInterval(ms)` | `onCarUpdate` every `ms` ms for every car (10 to 8000, in tens; 0: the program's own rate again, as when the script unloads). The whole program follows it. Ask for what the script needs: a HUD shown each second needs no faster updates, a speed trap may want 50 ms |
| `aiControl(plid, control, value, ms)`, `aiControl(plid, controls, ms)` | one control of an AI car of this computer ("AI cars" above); `value` and `ms` where it takes them; or several together, an object with their values |
| `aiHelp(plid, autoGears, brakeHelp, autoClutch)` | an AI driver's helps, each `true` or `false` |
| `viewCar(plid, view)`, `viewedCar()` | this computer's camera on a car, `view` when it is to change too ("The camera" above); the car it is on, 0 for none |
| `setCamera(camera, ms)` | the camera at a place of its own, `camera` an object with `x`, `y`, `z` and, when wanted, `heading`, `pitch`, `fov` ("A camera of its own" above) |
| `moveCar(plid, x, y, heading, repair)` | a car put at a place, standing ("A car put elsewhere" above); `repair` `false` when left out |
| `setLights(lights, bulbs, number)` | the bulbs of the start lights that are on, `lights` `"main"` or `"layout"` ("Start lights" above); without `bulbs` LFS's own again |
| `placeObject(kind, x, y, heading, options)`, `removeObject(number)` | an object put on the track, its number; taken away, without a number all of them ("Objects on the track" above) |
| `loadLayout(name)` | the objects of a layout saved in LFS, for `placeObject` ("Objects on the track" above); `null` for none |
| `draw(name, x, y, shapes)`, `removeDrawing(name)` | a drawing over LFS ("Drawing over LFS" above); taken away, without a name all of them |
| `sendPacket(type, data)` | any packet LFS takes, by its bytes ("Sending packets" above) |
| `tellProjects(name, data)` | a message for the other projects running at once: their `onProjectMessage` ([below](#projects-that-work-together)) |
| `setShared(name, value)`, `getShared(name)` | a value every project running at once can read, the setting one too: an object, a list or a number as it was given; `null` for none |
| `webRequest(name, url, body, method, headers)` | calls an address on the web that whoever runs the project allowed; the answer comes as `onWebAnswer` ([below](#web-requests)) |
| `setAiInfoInterval(plid, ms)` | `onAiInfo` for this AI car every `ms` ms (10 to 2550), 0: no more; the car's own driver stops driving it |
| `setTimeout(run, ms, ...args)`, `setInterval(run, ms, ...args)` | runs a function once in `ms` ms, or every `ms` ms, with these arguments; gives a number ([Later, and again and again](#later-and-again-and-again)) |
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
- **For each server** (`[Server <name>]` of `insim.ini`) a project has data of its own: its folder is `<project>.data\<server>`, with the server's name, for `saveData`, the database and the settings. The script does nothing for it. Images and layouts are looked for there, then in `<project>.data`.
- `saveData` writes UTF-8 and `loadData` gives the text back exactly; it reads a UTF-8 file made by another program too.
- `saveData`, `loadData` and the database need the project saved to a file: without one they throw ("The project has no file to keep data beside: save it first").
- The race functions (`driverName` ... `speedKmh`) know a car once LFS has sent its position on a lap; before that they give `''`, 0 or -1. In LFS that is at once; a test sends a `carUpdate` first (the guide's section 8).

## Later, and again and again
`onTimer` comes every second. For any other time there are `setTimeout` and `setInterval`, as in a browser:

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
```

- **Give a function**, not a text: `setTimeout(hide, 5000, ucid, "News")` or `setTimeout(() => hide(ucid, "News"), 5000)`, never `setTimeout(hide(ucid, "News"), 5000)`.
- **The least is 10 ms**, also for `setInterval`. Windows' own clock goes in steps of some 16 ms, so a function can run that much late, never early. Times missed while something else ran are left out, not made up for.
- **Each run is a call of its own**, which may take a second at most. What it changes on the screens goes out as it ends.
- **They end with the script**: a disconnect, *Reload* or a project switched off leaves none, and nothing after an `await` runs any more.
- **Whom it is for may be gone by then**: `clearTimeout` in `onSessionEnd`, as another player can have the same `ucid` later. In `countDown` look after each `await` whether it is still wanted.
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
A constant of the script is a **setting** when the comment behind it says so: whoever runs the project changes it in LfsUI Runner (*Settings*) or LfsUI Studio (*View > Project settings...*), without touching the script.

```js
const TOW_PRICE = 150; // setting: Price of a tow, $ [0 to 10000]
const TELL_ALL = true; // setting: Tell everybody who was towed
const LEVEL = "normal"; // setting: How hard it is [easy, normal, hard]
```

- The constant begins its line, and its value is a number, a text in quotes (without a quote or a `\` in it), `true` or `false`. The script uses it like any other.
- The comment tells a user what it is, with its unit, as short as a line of a dialog. In brackets at its end are the least and the most of a number, or the values to choose from; without them any number or text is taken.
- One that is written wrong is told as an error when the script loads, with its line, and is no setting.
- What was chosen is kept in `settings.ini` in the folder `<project>.data\<server>`, a line `TOW_PRICE=300` for each value that is not the script's own, so a newer version of the project keeps it. A project that runs is loaded again when its settings change. The value takes the place of the script's own as the script loads, and the log tells it (`Settings: TOW_PRICE=300`). Not in a test, which has data of its own.

## Web requests
A script can call an address on the web, to tell a Discord channel something or to ask for a table. It names each host it wants to reach as a constant that is `false`, and whoever runs the project allows it in the project's settings (*May reach discord.com on the web*). Until then nothing goes out.

```js
const WEB_DISCORD = false; // web: discord.com
const WEBHOOK = ""; // setting: Address of the Discord channel's webhook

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
- **The answer** comes some time later, while the game and the script go on: `onWebAnswer(name, status, text)` with the `name` you gave, HTTP's `status` (200 is fine) and the text (`JSON.parse(text)` for JSON). `status` 0: there was none, `text` tells why. A script that ended or was loaded again gets none for what it asked for before.
- **Limits**: 4 at a time, the next ones wait, 100 at most; 1 MB each way; 30 seconds.
- **Secrets**, such as a webhook's address or a key, are settings: so they are in the project's data folder, not in the project you give to others. The log shows only the host of an address.
- **In a test** nothing is sent: `webRequests()` tells what the project asked for, `webAnswer(name, status, text)` answers. `settings({ WEB_DISCORD: true })` allows it there.

## Texts and names
- Names come with LFS's colour codes (`^1Bob`) and their letters as they are (`TmaxCanavarı`, `Γιώργος`): sent back in a message or a button they show as in LFS, and so do letters the script writes itself. Only the log shows texts without the colour codes (`Bob`). Compare names as given, and print them followed by a colour code to stop their colour running on (`name + '^7'`).
- `^0`..`^9` change the colour in a text: `^1` red, `^2` green, `^3` yellow, `^4` blue, `^5` violet, `^6` cyan, `^7` white, `^8` the default colour (in a message LFS's, in a button its own).
- A driver's lasting identity is their LFS user name (`userName(ucid)`), which only reachable connections (ucid 0 and up) have. For other drivers the player name, colour codes and all, is the only key: a renamed driver is a new one.
- In single player `userName(0)` is `''` though `playerName(0)` is known. To know the driver there as online, keep the user name with `saveData` when there is one, and take the kept one, else the player name, when there is none.
- The script's strings are Unicode; what it sends to LFS is encoded in LFS's code pages for you.

### Languages
LFS tells a host the language of each player's LFS, if the host has an admin password: `playerLanguage(ucid)` gives its code. It comes just after the player, so it is still `''` in `onSessionStart`, as it always is without host mode. Ask for it when you write a text, and take English when there is none:

```js
const TEXTS = {
  welcome: { en: "Welcome", el: "Καλώς ήρθες" },
  best: { en: "New best of {name}: {time}", el: "Νέο ρεκόρ, {name}: {time}" },
};

function textFor(ucid, name, put = {}) {
  const text = TEXTS[name][playerLanguage(ucid)] ?? TEXTS[name].en;
  return text.replace(/\{(\w+)\}/g, (all, key) => put[key] ?? all);
}

sendMessage(ucid, textFor(ucid, "best", { name: playerName(plid), time: "1:24.50" }));
```

Each text has its languages beside each other, and who translates it writes no JavaScript: `{time}` stands where that language wants it. Only a text whose words depend on what is put in (*1 lap*, *2 laps*) needs a function.

A message to everybody is then one for each player. The codes: `en de pt fr fi no nl ca tr es it da cs ru et sr el pl hr hu sv sk gl sl be lv lt zh-TW zh-CN ja ko bg uk id ro`.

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

## Errors and debugging
- A script that does not compile is not run: the log shows the error with its line (the studio's *Check* shows it before saving; a double click on it goes to the line).
- An error while a function runs is logged with its line; the screens and the other functions go on. A call running longer than a second is stopped with an error.
- To follow a script line by line, run it in LfsUI Studio (Run > Run in LFS) with breakpoints in its editor, or a `debugger;` statement; a test the same way, with the test shown (*Test* over the editor). LfsUI Runner runs it without stopping (`debugger;` does nothing there).
