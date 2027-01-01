{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsUIScript;

{$INCLUDE .\LfsDefines.inc}

// What a project's script is made of: the functions it can call and the events it can have, by their names, parameters and
// help; the JavaScript of the program's own that runs before it; a new project's script. What the functions do is in the
// units of their subjects (LfsUIScriptCars, LfsUIScriptData ...), and TLfsUIProjectRun.HostCall leads to them.
// A new function: its name here, its help, a line in HostCall. A new event: its name, its help, and Tell where it happens.

interface

uses
  SysUtils, Classes, Variants, Math, LfsJs;

type
  // The functions the script can call (their id in the engine)
  TLfsUIFunction = (sfLog, sfGetValue, sfSetValue, sfGetGlobal, sfSetGlobal, sfShow, sfHide, sfBack, sfCloseMenus,
    sfShowing, sfUserName, sfPlayerName, sfIsAdmin, sfSendMessage, sfSendCommand, sfDriverName, sfDriverUCID,
    sfCarModel, sfCarDetails, sfRacePosition, sfLapNumber, sfSpeedKmh, sfTrackName, sfTrackPath, sfTrackPosition,
    sfFormatDateTime, sfSetTimeout, sfSetInterval, sfEveryDay, sfClearTimeout, sfClearInterval,
    sfSaveData, sfLoadData,
    sfDbQuery, sfDbExec, sfDbQueryFile, sfSetCarUpdateInterval, sfAiControl, sfAiHelp, sfSetAiInfoInterval, sfIsHost,
    sfViewCar, sfViewedCar, sfSetCamera, sfMoveCar, sfSetLights, sfTellProjects, sfSetShared, sfGetShared,
    sfSendPacket, sfPlaceObject, sfRemoveObject, sfLoadLayout, sfLoadSetup, sfLoadReplay, sfLoadLap,
    sfLoadTrackShape, sfLoadCarInfo, sfLfsFiles, sfDraw, sfMoveDrawing, sfRemoveDrawing,
    sfPlayerLanguage,
    sfWebRequest, sfSay, sfPlaySound, sfDriverKey, sfPlayerKey, sfSpeedText, sfSetTexts, sfTextFor, sfTextIn,
    sfPacketFields, sfSetupValues, sfWatchPlace, sfRemovePlace, sfContactLink, sfShowSettings);

  // The events the script can have
  TLfsUIEvent = (seSessionStart, seSessionEnd, sePlayerKnown, sePlayerRename, seCommand, seChat, sePlaceholder,
    seTimer, seTrack,
    seJoinRequest, sePlayerJoin, sePlayerLeave, seRaceStart, seLap, seSplit, sePit, sePitEnd, sePitLane, sePenalty,
    seContact, seObjectHit, seHotlapViolation, seCarReset, seFinish, seResult, seRaceEnd, seCarFlag, seGap, seBestLap,
    seBestSplit, seIdle, seSpin, sePlace, seCarUpdate, seGauges, sePhysics, seAiInfo, seSetup, seProjectMessage,
    seShared,
    seWebAnswer, sePacket);

  TLfsUIValues = array of Variant;

  // A function's name in the script and its parameters ('a, b')
  TLfsUISignature = record
    Name: string;
    Params: string;
  end;

const
  LfsUIFunctions: array[TLfsUIFunction] of TLfsUISignature = (
    (Name: 'log'; Params: 'text'), (Name: 'getValue'; Params: 'ucid, name'),
    (Name: 'setValue'; Params: 'ucid, name, value'), (Name: 'getGlobal'; Params: 'name'),
    (Name: 'setGlobal'; Params: 'name, value'), (Name: 'show'; Params: 'ucid, screen'),
    (Name: 'hide'; Params: 'ucid, screen'), (Name: 'back'; Params: 'ucid'),
    (Name: 'closeMenus'; Params: 'ucid'), (Name: 'showing'; Params: 'ucid, screen'),
    (Name: 'userName'; Params: 'ucid'), (Name: 'playerName'; Params: 'ucid'),
    (Name: 'isAdmin'; Params: 'ucid'),
    (Name: 'sendMessage'; Params: 'ucid, text, ...sound'), (Name: 'sendCommand'; Params: 'text'),
    (Name: 'driverName'; Params: 'plid'), (Name: 'driverUCID'; Params: 'plid'),
    (Name: 'carModel'; Params: 'plid'), (Name: 'carDetails'; Params: 'plid'), (Name: 'racePosition'; Params: 'plid'),
    (Name: 'lapNumber'; Params: 'plid'), (Name: 'speedKmh'; Params: 'plid'),
    (Name: 'trackName'; Params: ''), (Name: 'trackPath'; Params: ''), (Name: 'trackPosition'; Params: 'x, y'),
    (Name: 'formatDateTime'; Params: 'format'),
    (Name: 'setTimeout'; Params: 'run, ms, ...args'), (Name: 'setInterval'; Params: 'run, ms, ...args'),
    (Name: 'everyDay'; Params: 'time, run, ...args'), (Name: 'clearTimeout'; Params: 'id'),
    (Name: 'clearInterval'; Params: 'id'),
    (Name: 'saveData'; Params: 'name, text'), (Name: 'loadData'; Params: 'name'),
    (Name: 'dbQuery'; Params: 'sql, ...values'), (Name: 'dbExec'; Params: 'sql, ...values'),
    (Name: 'dbQueryFile'; Params: 'file, sql, ...values'),
    (Name: 'setCarUpdateInterval'; Params: 'ms'), (Name: 'aiControl'; Params: 'plid, control, ...value'),
    (Name: 'aiHelp'; Params: 'plid, autoGears, brakeHelp, autoClutch'),
    (Name: 'setAiInfoInterval'; Params: 'plid, ms'), (Name: 'isHost'; Params: ''),
    (Name: 'viewCar'; Params: 'plid, ...view'), (Name: 'viewedCar'; Params: ''),
    (Name: 'setCamera'; Params: 'camera, ...ms'),
    (Name: 'moveCar'; Params: 'plid, x, y, heading, ...repair'),
    (Name: 'setLights'; Params: 'lights, ...bulbs'), (Name: 'tellProjects'; Params: 'name, ...data'),
    (Name: 'setShared'; Params: 'name, value'), (Name: 'getShared'; Params: 'name'),
    (Name: 'sendPacket'; Params: 'type, fields'), (Name: 'placeObject'; Params: 'kind, x, y, ...heading'),
    (Name: 'removeObject'; Params: '...number'), (Name: 'loadLayout'; Params: 'name'),
    (Name: 'loadSetup'; Params: 'name'), (Name: 'loadReplay'; Params: 'name'),
    (Name: 'loadLap'; Params: 'name, ...options'), (Name: 'loadTrackShape'; Params: 'name'),
    (Name: 'loadCarInfo'; Params: 'name'), (Name: 'lfsFiles'; Params: 'kind'),
    (Name: 'draw'; Params: 'name, x, y, shapes'), (Name: 'moveDrawing'; Params: 'name, place, ...ms'),
    (Name: 'removeDrawing'; Params: '...name'),
    (Name: 'playerLanguage'; Params: 'ucid'), (Name: 'webRequest'; Params: 'name, url, ...body'),
    (Name: 'say'; Params: 'text, ...options'), (Name: 'playSound'; Params: 'sound, ...options'),
    (Name: 'driverKey'; Params: 'plid'), (Name: 'playerKey'; Params: 'ucid'),
    (Name: 'speedText'; Params: 'ucid, kmh, ...unit'), (Name: 'setTexts'; Params: 'texts, ...language'),
    (Name: 'textFor'; Params: 'ucid, name, ...given'), (Name: 'textIn'; Params: 'language, name, ...given'),
    (Name: 'packetFields'; Params: 'type, data'),
    (Name: 'setupValues'; Params: 'setup'), (Name: 'watchPlace'; Params: 'name, place'),
    (Name: 'removePlace'; Params: '...name'), (Name: 'contactLink'; Params: 'text, plid1, ...plid2'),
    (Name: 'showSettings'; Params: 'ucid'));

  // What each function does, for an editor's tips: short lines, split by #10
  // setTexts, textFor and textIn for a script: its texts stay in its engine, as some are functions. A given value can
  // be a text itself, as [name, given], or a list of them. LfsUIScreenTextFunction gives a screen's {name}, there once a
  // script has texts; LfsUITextFunction serves a test, LfsUITextProblemsFunction tells what is wrong.
  // setValue, setGlobal and sendMessage take a text as [name, given] too: it goes through the program as JSON between
  // LfsUITextStart and LfsUITextEnd, and is asked for in each player's language as it is shown (WithTexts)
  LfsUITextStart = #1;
  LfsUITextEnd = #2;
  LfsUIScreenTextFunction = '__screenText';
  LfsUITextFunction = '__text';
  LfsUITextProblemsFunction = '__textProblems';
  LfsUITextsCode =
    '(() => {'#10 +
    '  const { playerLanguage, setTexts: newTexts } = globalThis;'#10 +
    '  let texts = {};'#10 +
    '  let own = "en";'#10 +
    '  const has = (name) => typeof name === "string" && Object.hasOwn(texts, name);'#10 +
    '  const put = (language, value) => {'#10 +
    '    if (!Array.isArray(value)) return value;'#10 +
    '    return has(value[0]) ? textIn(language, value[0], value[1]) : value.map((one) => put(language, one));'#10 +
    '  };'#10 +
    '  const textIn = (language, name, given) => {'#10 +
    '    if (!has(name)) return String(name);'#10 +
    '    let text = texts[name];'#10 +
    '    if (typeof text === "object") text = text[language || own] ?? text.en ?? "";'#10 +
    '    const values = {};'#10 +
    '    for (const key in given) values[key] = put(language, given[key]);'#10 +
    '    if (typeof text === "function") return String(text(values));'#10 +
    '    return text.replace(/\{(\w+)\}/g, (all, key) =>'#10 +
    '      Array.isArray(values[key]) ? values[key].join(", ") : (values[key] ?? all),'#10 +
    '    );'#10 +
    '  };'#10 +
    '  const textFor = (ucid, name, given) => textIn(playerLanguage(ucid), name, given);'#10 +
    // What a text takes: its {names}, or those that a function reads
    '  const takes = (text = "") => {'#10 +
    '    const names = new Set();'#10 +
    '    if (typeof text !== "function") for (const [, name] of text.matchAll(/\{(\w+)\}/g)) names.add(name);'#10 +
    '    else text(new Proxy({}, { get: (none, name) => (names.add(name), []) }));'#10 +
    '    return [...names].sort().join(", ");'#10 +
    '  };'#10 +
    '  const escaped = (char) => "\\u" + char.charCodeAt(0).toString(16).padStart(4, "0");'#10 +
    '  const packed = (value) =>'#10 +
    '    has(value[0])'#10 +
    '      ? `\x01${JSON.stringify(value.slice(0, 2)).replace(/[^ -~]|\^/g, escaped)}\x02`'#10 +
    '      : value;'#10 +
    // Where each takes a text; the rest passes as it is, as values are set hundreds of times at a lap
    '  for (const [name, at] of [["setValue", 2], ["setGlobal", 1], ["sendMessage", 1]]) {'#10 +
    '    const call = globalThis[name];'#10 +
    '    globalThis[name] = function () {'#10 +
    '      if (Array.isArray(arguments[at])) arguments[at] = packed(arguments[at]);'#10 +
    '      return call.apply(undefined, arguments);'#10 +
    '    };'#10 +
    '  }'#10 +
    '  Object.assign(globalThis, {'#10 +
    '    textIn,'#10 +
    '    textFor,'#10 +
    '    setTexts(table, language = "en") {'#10 +
    '      if (typeof table !== "object" || !table) throw new TypeError("setTexts takes an object of texts");'#10 +
    '      texts = table;'#10 +
    '      own = language || "en";'#10 +
    '      newTexts(own);'#10 + // the program forgets those it had
    '      const names = new Map(Object.keys(texts).map((name) => [name.toLowerCase(), name]));'#10 +
    '      globalThis.' + LfsUIScreenTextFunction + ' = (ucid, name) => {'#10 +
    '        const text = names.get(name.toLowerCase());'#10 +
    '        return text === undefined ? null : textFor(ucid, text);'#10 +
    '      };'#10 +
    '    },'#10 +
    '    ' + LfsUITextFunction + ': (byUcid, who, text) => (byUcid ? textFor : textIn)(who, ...JSON.parse(text)),'#10 +
    '    ' + LfsUITextProblemsFunction + ': () => {'#10 +
    '      const names = Object.keys(texts).filter((name) => typeof texts[name] === "object");'#10 +
    '      const languages = new Set(names.flatMap((name) => Object.keys(texts[name])));'#10 +
    '      const wrong = (name, language) => {'#10 +
    '        const text = texts[name][language];'#10 +
    '        if (!text) return `${name} has no ${language}`;'#10 +
    '        const [wanted, there] = [takes(texts[name].en), takes(text)];'#10 +
    '        return wanted === there ? "" : `${name} in ${language}: {${there}}, not {${wanted}}`;'#10 +
    '      };'#10 +
    '      const all = names.flatMap((name) => [...languages].map((one) => wrong(name, one)));'#10 +
    '      return all.filter(Boolean).join("\n");'#10 +
    '    },'#10 +
    '  });'#10 +
    '})();';

  // The function of LfsUITimers.js that runs the one of a timer's number
  LfsUITimerFunction = '__timerDue';

  LfsUIEvents: array[TLfsUIEvent] of TLfsUISignature = (
    (Name: 'onSessionStart'; Params: 'ucid'), (Name: 'onSessionEnd'; Params: 'ucid'),
    (Name: 'onPlayerKnown'; Params: 'ucid, key, nameKey'),
    (Name: 'onPlayerRename'; Params: 'ucid, name, oldName'),
    (Name: 'onCommand'; Params: 'ucid, name, params'), (Name: 'onChat'; Params: 'ucid, plid, name, text'),
    (Name: 'onPlaceholder'; Params: 'ucid, name'),
    (Name: 'onTimer'; Params: ''), (Name: 'onTrack'; Params: 'track'),
    (Name: 'onJoinRequest'; Params: 'ucid, name, car, data'),
    (Name: 'onPlayerJoin'; Params: 'plid, ucid, name, car, inRace, ai'),
    (Name: 'onPlayerLeave'; Params: 'plid'), (Name: 'onRaceStart'; Params: 'kind, laps, minutes, cars'),
    (Name: 'onLap'; Params: 'plid, lapTime, totalTime, lapsDone, fuel'),
    (Name: 'onSplit'; Params: 'plid, split, splitTime, totalTime, fuel'),
    (Name: 'onPit'; Params: 'plid, lapsDone, stops, fuelAdded, tyres, repairs'),
    (Name: 'onPitEnd'; Params: 'plid, stopTime'), (Name: 'onPitLane'; Params: 'plid, what'),
    (Name: 'onPenalty'; Params: 'plid, oldPenalty, newPenalty, reason'),
    (Name: 'onContact'; Params: 'plid1, plid2, closingSpeed, approach1, approach2'),
    (Name: 'onObjectHit'; Params: 'plid, closingSpeed, x, y, object'),
    (Name: 'onHotlapViolation'; Params: 'plid, kind, speed, x, y'), (Name: 'onCarReset'; Params: 'plid, moved'),
    (Name: 'onFinish'; Params: 'plid, raceTime, bestLap, lapsDone, stops'),
    (Name: 'onResult'; Params: 'plid, name, car, position, raceTime, bestLap, lapsDone, penaltySeconds, disqualified'),
    (Name: 'onRaceEnd'; Params: ''), (Name: 'onCarFlag'; Params: 'plid, flag, raised'),
    (Name: 'onGap'; Params: 'plidAhead, plidBehind, gap, laps, split'),
    (Name: 'onBestLap'; Params: 'plid, lapTime, before, isBest'),
    (Name: 'onBestSplit'; Params: 'plid, split, splitTime, before, isBest'),
    (Name: 'onIdle'; Params: 'plid, seconds'), (Name: 'onSpin'; Params: 'plid, angle, speed'),
    (Name: 'onPlace'; Params: 'plid, name, inside, speed'),
    (Name: 'onCarUpdate'; Params: 'plid, position, lap, speed, x, y, heading, direction, node'),
    (Name: 'onGauges'; Params: 'plid, gear, speed, rpm, throttle, brake, clutch, fuel, lights'),
    (Name: 'onPhysics'; Params: 'data'),
    (Name: 'onAiInfo'; Params: 'plid, gear, speed, rpm, x, y, heading, direction, lights, data'),
    (Name: 'onSetup'; Params: 'plid, car, fuel, setup'),
    (Name: 'onProjectMessage'; Params: 'project, name, data'), (Name: 'onShared'; Params: 'project, name, value'),
    (Name: 'onWebAnswer'; Params: 'name, status, text'), (Name: 'onPacket'; Params: 'type, data'));

// setTimeout, setInterval and everyDay for a script (LfsUITimers.js), run in its engine ahead of it
function LfsUITimersCode: string;
// What is wrong compiling a script, 'message (line N)'; '' when it compiles
function LfsUIScriptCheck(const Source: string): string;
// The names of the functions a script can call (log, getValue, show ...), added to Names
procedure LfsUIScriptNames(Names: TStrings);
// The functions a script can call and the events it can have, as 'name(params)', added to Items
procedure LfsUIScriptSignatures(Items: TStrings);
// What each of them is for, as 'name=text' (its lines split by #10), added to Items
procedure LfsUIScriptHelp(Items: TStrings);
// The names of the events, added to Items, in the order of a race; an event as a script has it: its comment, then the
// function with nothing in it but what it gives back
procedure LfsUIScriptEvents(Items: TStrings);
function LfsUIEventCode(const Name, Indent: string): string;
// A new project's script: every event, each with its comment (EventHelp) and a line it logs when it comes
// (commented out for those that come many times a second), an example where one is (EventExamples: onCommand
// answering !hello and showing About for !about, onPlaceholder {player}, onTimer the Hud screen's clock), sayHello
// (the Main screen's button, LfsUIProjectTemplate), what it gives back where it gives something; one line per
// statement, however long: a formatter lays it out in its style (LfsUI Studio's File > New formats it)
function LfsUIScriptTemplate: string;
// A new project (a .lfsproj's text, for TLfsUIProject.LoadFromXML): the Main menu (!menu or /i menu: a greeting
// by the {player} placeholder, a Say hello button calling the script's sayHello, Close), the About menu (no command
// of its own: the script's onCommand shows it for !about), the Hud overlay (shown at start, a clock onTimer sets),
// LfsUIScriptTemplate and a test of them all, laid out as the formatter does by default
function LfsUIProjectTemplate: string;

// The number of parameters of 'a, b' a call needs: a rest parameter ('a, ...values') not counted
function LfsUINeededParams(const Params: string): Integer;
// An argument that can be left out: Null for one that is
function LfsUIGivenArg(const Args: array of Variant; i: Integer): Variant;
// A number of a script's options, Default for one left out
function LfsUINumberIn(const Value: Variant; const Default, Least, Most: Double): Double;

implementation

{$R LfsUITimers.res}

uses
  LfsTypes;

const
  TimersResource = 'LFSUITIMERS';
  FunctionHelp: array[TLfsUIFunction] of string = (
    'A line in the log',
    'A connection''s value ("" for none), always a text',
    'A connection''s value, shown by its {name} in the screens; a text of setTexts as [name, given], in their language',
    'The project''s value, the same for every connection',
    'The project''s value set, for every connection; a text of setTexts as [name, given], to each in their language',
    'Shows a screen; a menu goes on the back history (ucid 255: to everyone)',
    'Closes a screen',
    'The menu before the one shown; none: closes it',
    'Closes every menu; the overlays stay',
    'Whether the screen is shown to the connection',
    'The LFS user name ("" for ucid -1; in single player, where LFS tells none, the one of the'#10 +
      'last time online)',
    'The player name, with its colour codes',
    'Whether the connection is an admin of the server',
    'A message on the player''s screen, up to 127 bytes (ucid 255: to everyone). With one of LFS''s sounds:'#10 +
      'sendMessage(ucid, text, "error"), or "message", "system", "invalidKey". A text of setTexts goes as'#10 +
      '[name, given], to each in their language: sendMessage(255, ["won", { name: "Bob" }])',
    'An LFS command as typed, up to 63 bytes: "/spec user". A project with an <about> says there that it gives'#10 +
      'commands (commands="true")',
    'The name of a car''s driver',
    'The connection of a car''s driver (-1: not reachable)',
    'A car''s code: "XFG", or a mod''s SkinID',
    'What LFS tells of a car: { ai, addedMass, restriction, tractionControl,'#10'abs, symmetricWheels, fuel, tyres }, null for none',
    'A car''s place in the race',
    'The lap a car is in',
    'A car''s speed in km/h',
    'The track''s short name: "BL1", "BL1R" ("" until the first events)',
    'The middle of the road, node by node: { nodes, lap, length }, null for none',
    'Where a place is on the lap: { along, right, direction, node }, in metres',
    'The time now: "yyyy-mm-dd hh:nn:ss" (nn: the minutes)',
    'Runs a function once in ms (10 at least), with the args: setTimeout(hide, 5000, 0, "Hud").'#10 +
      'Gives a number for clearTimeout. Those that wait go as the script ends',
    'Runs a function every ms (10 at least), with the args, until clearInterval has the number'#10 +
      'it gives',
    'Runs a function every day at a time of this computer, with the args: everyDay("20:30", start). On some days'#10 +
      'with what has to fit before it, in English: "Fri 20:30", "Mon-Fri 20:30", "1st+15th 20:30", "last 20:30",'#10 +
      '"1st-7th Sun 20:30" (the first Sunday of a month), "1st Jan 0:00". Gives a number for clearTimeout',
    'The function of setTimeout or everyDay is not run any more; a number that is none is no error',
    'The function of setInterval is not run any more',
    'Keeps a text between runs, as a file of the project''s data',
    'The text saveData kept, "" for none',
    'The rows of an SQL query, an array of objects; ? takes the values',
    'Runs SQL; gives how many rows it changed. ? takes the values',
    'The rows of an SQL query on another SQLite file in the project''s data folder, by its'#10 +
      'name; it is only read. null when there is none',
    'How often onCarUpdate comes, in ms (10 to 8000; 0: the program''s own)',
    'One control of an AI car, or several: aiControl(plid, { steer: 0.1 }, ms)',
    'The helps of an AI car''s driver, each true or false',
    'How often onAiInfo comes for an AI car, in ms (0: no more)',
    'Whether the project runs in host mode, for every player of the server',
    'The camera of this computer on a car: view "follow", "heli", "tv", "driver" or'#10 +
      '"custom", as it is when left out',
    'The car the camera of this computer is on, 0 for none',
    'The camera of this computer at a place of its own, there in ms: { x, y, z, heading,'#10 +
      'pitch, fov }. viewCar puts it on a car again',
    'Puts a car at a place of the track, standing (metres; heading in degrees, 0 north);'#10 +
      'repair true: without its damage',
    'The start lights, "main" or a layout''s ("layout", bulbs, number): the bulbs on, as'#10 +
      '["red1", "red2", "red3", "green"], ["red", "amber", "green"]; without bulbs LFS''s again',
    'Tells the other projects running at once: their onProjectMessage(project, name, data)',
    'A value every project running at once can read with getShared, until this one ends'#10 +
      '(null: no more)',
    'A value a project running at once set with setShared, null for none',
    'Any packet LFS takes, by its name in LFS''s InSim.txt without ISP_: its fields by their names'#10 +
      'there, { ViewPLID: 5 }, or its bytes as onPacket has them, an array; size and type are filled in',
    'Puts an object on the track: "cone", "tyres3" ..., metres, heading in degrees, then'#10 +
      '{ color, z }. Gives its number for removeObject',
    'Takes an object away that placeObject put, by its number; without one all of them',
    'The objects of a layout saved in LFS, "BL1_chicane", null for none: { kind, color, x, y,'#10 +
      'heading, z } each, for placeObject(o.kind, o.x, o.y, o.heading, o)',
    'The values of a setup saved in LFS, "XFG_fast", null for none: as setupValues gives them, and setup, the'#10 +
      'text of onSetup',
    'What a replay saved in LFS tells of its race, null for none: { track, kind, laps, results: [{ position, name,'#10 +
      'raceTime ... }] ... }, or of one driver''s { car, length, splits ... }. Not how the cars drive',
    'A lap LFS wrote with "Output lap data" of a replay, null for none: { splits, points: [{ time, x, y, speed,'#10 +
      'throttle ... }] ... }. loadLap(name, { every: 100, wheels: true }): a point each 100 ms, the wheels too',
    'The shape of a track of LFS''s SMX files, null for none: { objects: [{ points, colors, triangles }] ... },'#10 +
      'each a flat list of numbers',
    'A car as LFS writes it at the key O in the garage, "XRG_info", null for none: { car, mass, power, gears, aero,'#10 +
      'wheels: [{ x, y, stiffness, load ... }] ... }',
    'The files a load function finds, the newest first: { name, file, time, size } each. kind: "layout", "setup",'#10 +
      '"replay", "lap", "trackShape" or "carInfo"',
    'Draws over LFS, for the player at this computer; x and y as a button''s, the shapes in'#10 +
      '1/200 of the screen''s height: [{ shape: "line", points: [0, 0, 20, 5], color: "red" }]',
    'Moves, turns (degrees), sizes or fades a drawing in ms, without its shapes given again:'#10 +
      'moveDrawing("needle", { rotate: 45 }, 100). { x, y, rotate, scale, opacity } or some of them; a fourth'#10 +
      'argument "in", "out" or "inOut" for a soft start or end. false when there is no such drawing',
    'Takes a drawing away by its name; without one all of them',
    'The language of a player''s LFS in host mode, "en", "de", "el"...; "" until LFS has told it,'#10 +
      'just after they came, and without host mode',
    'Calls an https address, webRequest(name, url, body, method, headers); its answer comes as'#10 +
      'onWebAnswer. Only one the script names (const WEB_X = false; // web: discord.com) and'#10 +
      'whoever runs the project allowed in its settings',
    'Says a text at this computer, by a voice of Windows'': say("Car left", { language: "en", urgent: true }).'#10 +
      'It waits for what is said already; urgent: now, in its place. Also volume (0 to 1), speed (1: normal)',
    'Plays a WAV file of the project''s data folder at this computer, playSound("beep.wav", { volume: 0.5 }),'#10 +
      'or a tone: playSound({ tone: 880, ms: 120 }). Several can be heard at once',
    'Whose results a car''s are, whatever the player name: the LFS user name in small letters; "?" and the player'#10 +
      'name for an AI driver and for one whose user LFS does not tell; "" for no car',
    'The same of a connection''s player ("" while LFS has not told who they are: onPlayerKnown)',
    'A speed as the player wants it (/i run units mph): "100 km/h" or "62 mph"; with false as the third'#10 +
      'argument the number alone',
    'The script''s texts by language: setTexts({ close: { en: "Close", es: "Cerrar" } }, "en"). A screen''s'#10 +
      '{close} is then in each player''s language by itself. The second: the language where LFS tells none',
    'A text of setTexts in the player''s language, its {names} filled: textFor(ucid, "won", { name: "Bob" })',
    'A text of setTexts in a language ("": the one given to setTexts), as textFor',
    'The fields of a packet of onPacket by their names in LFS''s InSim.txt: packetFields("VTN", data) gives'#10 +
      '{ ReqI, UCID, Action }',
    'The values of a setup as onSetup gives it: { brakeBalance, gears, front: { camber, pressure ... } ... }',
    'A place whose cars onPlace tells of: a circle { x, y, radius } in metres, a line { points: [{ x, y },'#10 +
      '...], radius }, or a part of the lap { from, to }. Those of a track go as another one is loaded',
    'Takes a place of watchPlace away by its name; without one all of them',
    'A web address that shows anybody what these two cars touched last, or the object one car hit, from 5 s before to'#10 +
      '3 s after it: call it 3 s later. The text tells what happened. "" when it was not in the last seconds',
    'Opens the runner''s menu of all projects'' settings for a player who is an admin, as /i run settings does');

  // What each event is: its comment in a new project's script (LfsUIScriptTemplate), lines split by #10
  EventHelp: array[TLfsUIEvent] of string = (
    'A connection''s session started (ucid: its session; this computer''s is 0)',
    'A connection''s session ended: it left, or the program disconnected',
    'Who a player is, once LFS has told it, and again when their name changes (key: as'#10 +
      'playerKey gives it; nameKey: that of the player name alone, which older results'#10 +
      'can have)',
    'A player has another name now (ucid: their session, -1 for another computer''s)',
    'A command typed in LFS (!name or /i name, then its params): true when'#10 +
      'handled (a screen with that command is not shown then)',
    'A chat line that is no command (name: who said it; ucid: their connection''s'#10 +
      'session, -1 for another computer''s; plid: their car, 0 for none)',
    'A {name} in a screen''s text that no value gives: its text ("" for none)',
    'Every second while the script runs (setTimeout and setInterval: any other time)',
    'The track, as "BL1": once it is known after the script has loaded, and each time'#10 +
      'it is another one',
    'A driver asks to join the race, in single player or on a server this LFS hosts:'#10 +
      'false keeps them out (data: what carDetails tells of a car)',
    'A car joined the race (inRace: it was in the race already when the script'#10 +
      'loaded; ai: an AI driver); ucid: its connection''s session, -1 for'#10 +
      'another computer''s',
    'A car left the race',
    'A race started or restarted: kind "race", "qualifying" or "practice", its laps'#10 +
      'or its minutes (0: not by them), the cars in it',
    'A lap done (times in ms; fuel: % left, null when LFS does not show it)',
    'A split passed (times in ms; fuel: % left, null when LFS does not show it)',
    'A pit stop begins (fuelAdded: %, null when LFS does not show it; tyres: rear'#10 +
      'left and right, front left and right, "" for one not changed; repairs: the'#10 +
      'damage repaired, as "frontLeft" or "bodyMajor")',
    'A pit stop is over (stopTime in ms)',
    'The pit lane: what "enter", "noPurpose", "driveThrough" or "stopGo" (entered,'#10 +
      'and what for), or "exit"',
    'A penalty given or cleared (LFS''s PENALTY_ and PENR_ values)',
    'Two cars touched (m/s; approach: how fast each car moved toward the other,'#10 +
      '0 or less: away, which tells who closed the gap)',
    'A car hit an object (closing speed in m/s, the place in metres; object: its number'#10 +
      'when placeObject put it and it stands where it was put, else null)',
    'A hotlap violation: kind "ground" (off the track), "wall", "speeding" (in the'#10 +
      'pit lane) or "outOfBounds" (speed in m/s, the place in metres)',
    'A car was reset (moved: by a project''s moveCar, not by its driver)',
    'A car crossed the finish line at the end (times in ms), the result not'#10 +
      'confirmed yet',
    'A result confirmed, of a race or qualifying (position 0: not in the table;'#10 +
      'plid 0: the driver has left; times in ms, penaltySeconds in raceTime already)',
    'The race ended: back to the race setup screen',
    'LFS raised a flag for a car, or took it back: "blue" (in the way of a car a'#10 +
      'lap ahead), "yellow" (slow or stopped in a dangerous place), "offTrack",'#10 +
      '"retired" or "lagging"',
    'Two cars that follow each other in a race have crossed a split or the line in the'#10 +
      'same lap (gap in ms; laps done; split 1 to 3, 0 for the line)',
    'A driver''s best clean lap in this car since they came (before: the best until'#10 +
      'now, null for the first; isBest: no driver was faster in this car)',
    'A driver''s best time at a split, of clean laps, as in onBestLap',
    'A car stands on the track, every second from the fifth on (seconds), and 0 as it'#10 +
      'drives again. Not in the pits, nor on the grid before the start',
    'A car has spun (angle: degrees it points off its way, above 0 to the left; speed'#10 +
      'in km/h). Once, until it has caught itself',
    'A car has come into a place of watchPlace, or left it (inside: true or false; speed'#10 +
      'in km/h). Also one that is there when the place is made',
    'Each car at every car update (speed in km/h, the place in metres, where it'#10 +
      'points and where it moves in degrees, the node of the track''s path it is'#10 +
      'at), many times a second'#10 +
      '(setCarUpdateInterval(ms) asks for another rate)',
    'The dashboard of the car viewed on this computer, many times a second (speed'#10 +
      'in km/h; throttle, brake, clutch 0 to 1; fuel in %; gear -1 reverse, 0'#10 +
      'neutral; lights: those on, as "shift" or "abs"): needs OutGauge on in LFS'#10 +
      '(cfg.txt, OutGauge Mode)',
    'The physics of the car you drive (in single player the one viewed), only from'#10 +
      'the driver''s seat or a custom view, up to 100 times a second (data: plid,'#10 +
      'forces, pedals, engine, distances, wheels): needs OutSim on in LFS (cfg.txt,'#10 +
      'OutSim Mode, OutSim Opts 1ff)',
    'An AI car of this computer, as often as setAiInfoInterval(plid, ms) asked'#10 +
      '(data: its height, pitch, roll and forces, named as in onPhysics)',
    'A player sent their setup: the car, the fuel at the start in %, and the setup'#10 +
      'as text, the same for the same setup',
    'Another project running at once says something: its tellProjects(name, data)',
    'Another project running at once set a shared value, or ended and took it along'#10 +
      '(value null)',
    'The answer to webRequest(name, ...): HTTP''s status (200: fine), 0 when there was'#10 +
      'none (text: why)',
    'What LFS sends, as it came, for what no other event tells (type: the packet''s'#10 +
      'name in LFS''s InSim.txt without ISP_, as "VTN"; data: its bytes, an array of'#10 +
      'numbers, with LFS''s own connection numbers). Not the car positions');

  // What an event gives back in the template ('' for nothing), with its comment
  EventResults: array[TLfsUIEvent] of string = ('', '', '', '',
    'false; // true: handled', '', '""; // the value, "" for none', '', '', 'true; // false: kept out',
    '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '',
    '', '', '', '');

  // An example of what an event does, after its log line in the template ('' for none), lines split by #10
  EventExamples: array[TLfsUIEvent] of string = ('', '', '', '',
    '// Examples: !hello (or /i hello) does what the Main screen''s button does, and'#10 +
      '// !about shows the About screen from the script (the Main screen shows by'#10 +
      '// itself with !menu, the Command set in its properties)'#10 +
      'if (name === "hello") {'#10 +
      '  sayHello(ucid);'#10 +
      '  return true;'#10 +
      '}'#10 +
      'if (name === "about") {'#10 +
      '  show(ucid, "About");'#10 +
      '  return true;'#10 +
      '}',
    '',
    '// An example: {player} in the Main screen''s text'#10 +
      'if (name === "player") return playerName(ucid);',
    '// An example: {clock} on the Hud screen, the same for every connection'#10 +
      'setGlobal("clock", formatDateTime("hh:nn:ss"));',
    '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '',
    '', '', '', '', '', '');

  // Events that come so often that a log line each time would fill the log: their demo line commented out
  NoisyEvents = [seTimer, seCarUpdate, seGauges, sePhysics, seAiInfo, sePacket];

function LfsUINeededParams(const Params: string): Integer;
var
  i: Integer;
begin
  if Params = '' then
    Result := 0
  else
    begin
      Result := 1;
      for i := 1 to Length(Params) do
        if Params[i] = ',' then Inc(Result);
      if Pos('...', Params) > 0 then Dec(Result);
    end;
end;

function Signature(const F: TLfsUISignature): string;
begin
  Result := F.Name + '(' + F.Params + ')';
end;

procedure LfsUIScriptNames(Names: TStrings);
var
  Id: TLfsUIFunction;
begin
  for Id := Low(TLfsUIFunction) to High(TLfsUIFunction) do
    Names.Add(LfsUIFunctions[Id].Name);
end;

procedure LfsUIScriptSignatures(Items: TStrings);
var
  Id: TLfsUIFunction;
  Event: TLfsUIEvent;
begin
  for Id := Low(TLfsUIFunction) to High(TLfsUIFunction) do
    Items.Add(Signature(LfsUIFunctions[Id]));
  for Event := Low(TLfsUIEvent) to High(TLfsUIEvent) do
    Items.Add(Signature(LfsUIEvents[Event]));
end;

procedure LfsUIScriptHelp(Items: TStrings);
var
  Id: TLfsUIFunction;
  Event: TLfsUIEvent;
begin
  for Id := Low(TLfsUIFunction) to High(TLfsUIFunction) do
    Items.Add(LfsUIFunctions[Id].Name + '=' + FunctionHelp[Id]);
  for Event := Low(TLfsUIEvent) to High(TLfsUIEvent) do
    Items.Add(LfsUIEvents[Event].Name + '=' + EventHelp[Event]);
end;

procedure LfsUIScriptEvents(Items: TStrings);
var
  Event: TLfsUIEvent;
begin
  for Event := Low(TLfsUIEvent) to High(TLfsUIEvent) do
    Items.Add(LfsUIEvents[Event].Name);
end;

// The event's comment and the first line of its function
function EventHead(Event: TLfsUIEvent): string;
const
  NL = #13#10;
begin
  Result := '// ' + StringReplace(EventHelp[Event], #10, NL + '// ', [rfReplaceAll]) + NL +
    'function ' + Signature(LfsUIEvents[Event]) + ' {' + NL;
end;

// The line that gives something back, '' for an event that does not
function EventResult(Event: TLfsUIEvent; const Indent: string): string;
begin
  Result := EventResults[Event];
  if Result <> '' then Result := Indent + 'return ' + Result + #13#10;
end;

function LfsUIEventCode(const Name, Indent: string): string;
var
  Event: TLfsUIEvent;
begin
  Result := '';
  for Event := Low(TLfsUIEvent) to High(TLfsUIEvent) do
    if LfsUIEvents[Event].Name = Name then
      Result := EventHead(Event) + Indent + #13#10 + EventResult(Event, Indent) + '}'#13#10;
end;

function LfsUIScriptTemplate: string;
const
  NL = #13#10;
var
  Event: TLfsUIEvent;
  Params: TStringList;
  i: Integer;
  Line, Value: string;
begin
  Result :=
    '// The project''s script, in JavaScript: it runs with the screens while the' + NL +
    '// project runs in LFS (Run in LFS, LfsUI Runner). Below is every event the' + NL +
    '// runner calls, each writing a line to the log when it comes: keep the events' + NL +
    '// you need, fill them in, and delete the others. What a script can call' + NL +
    '// (getValue, show, sendMessage, dbQuery...) and when its events come are in' + NL +
    '// LfsJsApi.md, the JavaScript API. The project''s test (Test, on the tool bar' + NL +
    '// over the script) checks what the project does, without LFS.' + NL + NL +
    '// Code here runs once, when the script loads' + NL +
    'log("Script loaded");' + NL + NL +
    '// A button''s onclick (or ontype) can name a function of the script: it gets' + NL +
    '// (ucid, clickId, cflags, text). The Main screen''s Say hello button calls this' + NL +
    '// one, as does the !hello command (onCommand)' + NL +
    'function sayHello(ucid) {' + NL +
    '  sendMessage(ucid, "Hello " + playerName(ucid));' + NL +
    '}' + NL;
  Params := TStringList.Create;
  try
    for Event := Low(TLfsUIEvent) to High(TLfsUIEvent) do
      begin
        Result := Result + NL + EventHead(Event);
        // The event's name and its arguments: `onLap: plid ${plid}, lapTime ${lapTime}`
        Params.CommaText := StringReplace(LfsUIEvents[Event].Params, ' ', '', [rfReplaceAll]);
        if Params.Count = 0 then
          Line := '"' + LfsUIEvents[Event].Name + '"'
        else
          begin
            Line := '`' + LfsUIEvents[Event].Name + ':';
            for i := 0 to Params.Count - 1 do
              begin
                if i > 0 then Line := Line + ',';
                // An object, which a template string would write as [object Object]
                Value := Params[i];
                if (Value = 'data') or (Value = 'value') then Value := 'JSON.stringify(' + Value + ')';
                Line := Line + ' ' + Params[i] + ' ${' + Value + '}';
              end;
            Line := Line + '`';
          end;
        if Event in NoisyEvents then
          Result := Result + '  // A line each time would fill the log' + NL + '  // log(' + Line + ');' + NL
        else
          Result := Result + '  log(' + Line + ');' + NL;
        if EventExamples[Event] <> '' then
          Result := Result + '  ' + StringReplace(EventExamples[Event], #10, NL + '  ', [rfReplaceAll]) + NL;
        Result := Result + EventResult(Event, '  ') + '}' + NL;
      end;
  finally
    Params.Free;
  end;
end;

function LfsUIProjectTemplate: string;
const
  NL = #13#10;
begin
  Result :=
    '<project>' + NL +
    '  <value name="clock" value="--:--:--"/>' + NL +
    '  <screen name="Main" kind="menu" command="menu">' + NL +
    '    <ui>' + NL +
    '      <element type="panel" id="0" left="20" top="80" width="160" height="92" bstyle="32">' + NL +
    '        <element type="text" id="1" left="24" top="84" width="152" height="16" bstyle="17" text="Main menu"/>' + NL +
    '        <element type="text" id="2" left="24" top="104" width="152" height="10" bstyle="64" ' +
      'text="^7Hello ^3{player}"/>' + NL +
    '        <element type="button" id="3" left="24" top="118" width="152" height="14" bstyle="43" ' +
      'text="Say hello" onclick="sayHello"/>' + NL +
    '        <element type="text" id="4" left="24" top="138" width="152" height="10" bstyle="64" ' +
      'text="^8Type ^7!menu ^8or ^7/i menu ^8to open this menu"/>' + NL +
    '        <element type="button" id="5" left="116" top="154" width="60" height="14" bstyle="45" ' +
      'text="Close" onclick="close"/>' + NL +
    '      </element>' + NL +
    '    </ui>' + NL +
    '  </screen>' + NL +
    '  <screen name="About" kind="menu">' + NL +
    '    <ui>' + NL +
    '      <element type="panel" id="0" left="20" top="80" width="160" height="76" bstyle="32">' + NL +
    '        <element type="text" id="1" left="24" top="84" width="152" height="16" bstyle="17" text="About"/>' + NL +
    '        <element type="text" id="2" left="24" top="104" width="152" height="10" bstyle="64" ' +
      'text="^7A second screen, shown by the script"/>' + NL +
    '        <element type="text" id="3" left="24" top="118" width="152" height="10" bstyle="64" ' +
      'text="^8Type ^7!about ^8or ^7/i about ^8to open it"/>' + NL +
    '        <element type="button" id="4" left="116" top="138" width="60" height="14" bstyle="45" ' +
      'text="Close" onclick="close"/>' + NL +
    '      </element>' + NL +
    '    </ui>' + NL +
    '  </screen>' + NL +
    '  <screen name="Hud" kind="overlay" autoshow="1">' + NL +
    '    <ui>' + NL +
    '      <element type="text" id="200" left="180" top="0" width="40" height="8" bstyle="32" text="^7{clock}"/>' + NL +
    '    </ui>' + NL +
    '  </screen>' + NL +
    '  <script><![CDATA[' + LfsUIScriptTemplate + ']]></script>' + NL +
    '  <test><![CDATA[' +
    '// The project''s test: it plays what happens in LFS and checks what the project' + NL +
    '// does, without LFS (Run > Run test). What a test can call is in AGENTS.md,' + NL +
    '// "Testing".' + NL + NL +
    'fastClock();' + NL +
    'startLfs("BL1");' + NL +
    'connectionJoin(0, "me", "Me");' + NL + NL +
    '// The Hud screen shows by itself, onTimer sets its clock' + NL +
    'const clockRuns = () => /^\d\d:\d\d:\d\d$/.test(plain(button(200)));' + NL +
    'check("the clock runs", waitFor(clockRuns, 3000));' + NL + NL +
    '// The Main menu' + NL +
    'typeLine("!menu");' + NL +
    'check("!menu opens the Main menu", showing(0, "Main"));' + NL +
    'check("it greets the player", plain(button(2)), "Hello Me");' + NL +
    'click("Say hello");' + NL +
    'check("its button says hello", messages({ clear: true }), "Hello Me");' + NL +
    'click("Close");' + NL +
    'check("Close closes it", !showing(0, "Main"));' + NL + NL +
    '// The commands of onCommand' + NL +
    'typeLine("!hello");' + NL +
    'check("!hello says hello", messages(), "Hello Me");' + NL +
    'typeLine("!about");' + NL +
    'check("!about opens the About menu", showing(0, "About"));' + NL +
    ']]></test>' + NL +
    '</project>' + NL;
end;

function LfsUITimersCode: string;
begin
  Result := LfsResourceText(HInstance, TimersResource);
end;

function LfsUIScriptCheck(const Source: string): string;
var
  Engine: TLfsJs;
begin
  Engine := TLfsJs.Create;
  try
    if Engine.Compile(Source) then Result := '' else Result := Engine.Error;
  finally
    Engine.Free;
  end;
end;

function LfsUIGivenArg(const Args: array of Variant; i: Integer): Variant;
begin
  if i <= High(Args) then Result := Args[i] else Result := Null;
end;

function LfsUINumberIn(const Value: Variant; const Default, Least, Most: Double): Double;
begin
  if VarIsNull(Value) then Result := Default else Result := EnsureRange(Double(Value), Least, Most);
end;

end.
