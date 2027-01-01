{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsUIProjectTester;

{$INCLUDE .\LfsDefines.inc}

// TLfsUIProjectTester: runs the tests of what is Testable, one after the other: a project's (its Test), those of a
// group's projects, one in a file of its own (TLfsUITestFile). A test is a script in JavaScript. Its project runs alone
// on the Runner meanwhile, on the LFS Emulator (Emulator) in the place of its Game. The test plays what happens in LFS
// and checks what the project does about it:
//     startLfs("BL1");
//     connectionJoin(0, "me", "Me");
//     playerJoin(1, 0, "Me", "XFG");
//     lap(1, 85000, {lapsDone: 2});
//     check("the HUD shows the lap", button(200), /1:25\.00/);
// - TestFunctions (the implementation) has its functions: what happens in a race is named as the script's event
//   without its "on" and takes the event's parameters. Every parameter can be given by its name, in an object after
//   the others. The project has taken what a function sent when it returns; wait(ms) lets time pass, after
//   fastClock() at once (LfsClock).
// - It can call every function of a project's script too (TLfsUIProjectRun.AddFunctions): trackName(),
//   getValue(0, "name"), dbQuery(...).
// - startLfs is a new start of LFS and of the program: nobody connected, the project's values as before the test. The
//   data the project saves stays for the next startLfs, in a folder of the test's own, deleted at its end: the
//   project's own data is neither read nor changed.
// - A project reaches this computer's connection only (ucid 0), or with startLfs({host: true}) every one of the
//   server, as with Game.Host.
// - Every start ends with the check that the run had no errors.
// - settings gives constants of the project's script other values, include runs a script beside the project, or of
//   LfsProjectsFolder: what several tests share. param, fullPath, readFile and listFiles make a tool of a test, a
//   script in a file of its own (LfsUI Runner Console: name=value parameters).
// - Files as LFS writes them (setupFile, replayFile, lapFile, binaryFile) are made by LfsUITestFiles.js, linked as the
//   RCDATA of LfsUITestFiles.res (LfsUITestFiles.rc).
// - Debugger (TLfsJsDebugger) debugs the test itself; the project's script runs without its own meanwhile. What the
//   test includes, and its functions written in JavaScript (Prelude), are gone past.

interface

uses
  Windows, SysUtils, Classes, Variants, Math, Forms, InSim, LfsTypes, LfsClock, LfsRace, LfsJs, LfsJsDebugger,
  LfsSqlite, LfsUI, LfsUIProject, LfsUISettings, LfsUIObjects, LfsUIDrawing, LfsUIProjectRunner, LfsUIScript,
  LfsUIScriptValues, LfsUIScriptCars, LfsUIPacketFields, LfsGameEmulator, LfsOutSim;

const
  // The check that fails when the test's own code ends early, its error behind it
  LfsUITestEndsCheck = 'the test runs to its end';

type
  // A test, or a tool written like one, in a file of its own, <project>.<what>.js, for Project
  TLfsUITestFile = class(TComponent, ILfsUITestable)
  private
    FFileName: string;
    FProject: TLfsUIProject;
  public
    // Its file, for a project that is read already
    constructor CreateFor(const FileName: string; Project: TLfsUIProject);
    // The file of the project by its name: <project>.lfsproj beside it
    class function ProjectFile(const TestFile: string): string;
    function TestCount: Integer;
    function TestAt(Index: Integer): TLfsUITest;
  end;

  TLfsUIProjectTester = class(TComponent)
  private
    FRunner: TLfsUIProjectRunner;
    FTestable: ILfsUITestable;
    FEmulator: TLfsGameEmulator;
    FOnLine: TLfsLogEvent;
    FOnChange: TNotifyEvent;
    FDebugger: TLfsJsDebugger;
    FStopEvent: THandle;
    FPassed, FFailed: Integer;
    FTestError: string;
    FRunning: boolean;
    // While a test runs
    FEngine: TLfsJs;
    FProject: TLfsUIProject;
    FRun: TLfsUIProjectRun;
    FOwn: record // the Runner's, before
      Runnable: ILfsUIRunnable;
      RetryInterval: Integer;
      LogNames, LogMessages, Switches: boolean;
      OnLog: TLfsLogEvent;
    end;
    FWasEnabled: boolean; // the project
    FStopping: boolean; // Stop: the test's next call fails
    FWasMove: string; // the project's OverlayMove, before
    FWasDebugged: boolean; // the project's script, before
    FHostCount: Integer; // the ids of the runner's functions; the test's own come after them
    FStarted: boolean;
    FFolder: string; // of the project or the test's file, '' for a test from a text
    FValues: TStringList; // the project's values before the test
    FScript, FRunScript: string; // the project's script before the test, and as it runs (FConstants)
    FConstants: TStringList; // settings: name=value of the script's constants
    FLog, FErrors: TStringList; // the run's lines since startLfs, and those of errors
    FCars: array of CompCar; // of the car update being put together
    FTold: TLfsUtf8; // what the project told others (toldProjects), with commas between
    FSent: TLfsUtf8; // ... the packets it sent (sentPackets)
    FAskedWeb: TLfsUtf8; // ... what it asked the web for (webRequests)
    FHeard: TLfsUtf8; // ... what it let be heard (sounds)
    procedure SetRunner(const Value: TLfsUIProjectRunner);
    procedure SetTestable(const Value: ILfsUITestable);
    procedure SetEmulator(const Value: TLfsGameEmulator);
    procedure MayDrive(Sender: TObject; var Allow: boolean);
    procedure Changed(Sender: TObject = nil);
    procedure DebuggerLog(Sender: TObject; const Text: string; Kind: TLfsLogKind);
    procedure Line(const Text: string; Kind: TLfsLogKind = lkPlain);
    procedure Checked(const Name: string; Ok: boolean; const Detail: string = '');
    procedure ProjectTold(const Name: string; const Json: TLfsUtf8);
    procedure PacketSent(const Name: string; const Json: TLfsUtf8);
    procedure WebAsked(const Name: string; const Json: TLfsUtf8);
    procedure SoundMade(const Name: string; const Json: TLfsUtf8);
    procedure RunLog(Sender: TObject; const Text: string; Kind: TLfsLogKind);
    procedure HostCall(Sender: TObject; Id: Integer; const Args: array of Variant; var Value: Variant);
    procedure TestCall(Id: Integer; const Args: array of Variant; var Value: Variant);
    procedure TakeRunner;
    procedure GiveRunnerBack;
    procedure RunTest(const Test: TLfsUITest);
    function ShownID(ID: Integer): Integer;
    function LfsID(ClickID: Integer): Integer;
    function NeedButton(ClickID, UCID: Integer): Integer;
    procedure OpenRun(const Folder: string);
    procedure CloseRun;
    procedure StartLfs(const Track: string; Host: boolean; const ButtonIDs, Move: string; ObeyCommands: boolean);
    procedure StopLfs;
    function ScriptWithSettings: string;
    function FileName(const Name: string): string;
    procedure Include(const Name: string);
    function FileText(const Name: string): Variant;
    function FilesJson(const Mask: string): Variant;
    procedure CloseData;
    procedure Wait(Ms: Integer);
    function ButtonsJson(UCID: Byte): Variant;
    function SavePicture(const Name: string; UCID: Byte): string;
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    // Runs the tests of Testable; true when every check passed. What they check goes to OnLine. An exception when there is
    // no test at all. The program's messages go on meanwhile
    function Run: boolean;
    // Ends the test running: its next call or wait fails, or where it is paused
    procedure Stop;
    property Running: boolean read FRunning;
    // The checks of the last Run
    property Passed: Integer read FPassed;
    property Failed: Integer read FFailed;
    // Why the code of the last Run's test ended before its end, with its line; '' when it did not, or was stopped
    property TestError: string read FTestError;
    // An event of Windows' that ends a test waiting (a console's Ctrl+C); 0 for none
    property StopEvent: THandle read FStopEvent write FStopEvent;
    // The test's debugger, not Enabled at first; its pauses go to OnLine
    property Debugger: TLfsJsDebugger read FDebugger;
    // A test began or ended (Running), or is paused or goes on. The program is not idle while one runs
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
  published
    property Testable: ILfsUITestable read FTestable write SetTestable;
    // Runs the project of a test, in the place of its own Runnable and Game meanwhile
    property Runner: TLfsUIProjectRunner read FRunner write SetRunner;
    // The LFS of the test: the Game of the Runner and of its Race while one runs, with the settings of theirs
    property Emulator: TLfsGameEmulator read FEmulator write SetEmulator;
    // A line of the test's result: each check (lkError: it failed), what it prints, the total (lkPassed: none failed)
    property OnLine: TLfsLogEvent read FOnLine write FOnLine;
  end;

// The functions of a test alone (it can call the script's too), added to Items as 'name(params)', or as their names
procedure LfsUITestFunctions(Items: TStrings; NamesOnly: boolean = false);
// What each of them is for, as 'name=text', added to Items
procedure LfsUITestHelp(Items: TStrings);
// The file a test in Folder includes as Name: beside it, else in the program's LfsProjectsFolder, so that what tests share
// serves a project anywhere
function LfsUITestInclude(const Folder, Name: string): string;

// The file of a picture a project's test saves (savePicture), in the folder for temporary files: it is there after the
// test, until the next one of that name
function LfsUITestPicture(const Project, Name: string): string;


implementation

uses
  LfsTrack;

{$R LfsUITestFiles.res}

const
  FilesResource = 'LFSUITESTFILES';
  TimeLimit = 10000; // ms the test's own code may run, what it calls and waits for not counted

type
  TTestId = (tStartLfs, tStopLfs, tReload, tSetTrack, tConnectionJoin, tConnectionLeave, tAdminChange, tPlayerRename,
    tPlayerControls, tPlayerSetup, tPlayerJoin, tPlayerLeave, tRaceStart, tRaceEnd, tLap, tSplit, tPit, tPitEnd, tPitLane, tPenalty,
    tContact, tObjectHit, tHotlapViolation, tCarReset, tFinish, tResult, tCar, tCarsDone, tGauges, tPhysics, tAiInfo, tSetup, tPacket,
    tProjectMessage, tShared, tAiInput, tCamera, tMovedTo, tLights, tObjects, tSaveLayout, tSaveDatabase, tSaveBytes,
    tDrawings, tSavePicture, tAiDrivers,
    tAiDrive, tAiSpeed, tTypeLine, tClick, tTypeIn, tButton, tButtons, tMessages, tToldProjects, tSentPackets,
    tWebRequests, tSounds, tTextProblems, tWebAnswer, tCarUpdateInterval, tRunLog, tWait, tFastClock, tPrint,
    tSetting, tInclude, tReadFile,
    tListFiles, tFullPath, tParam, tChecked);

  TTestFunction = record
    Name: string;
    Params: string;
    Needed: Integer; // how many of them have no default
  end;

const
  TestFunctions: array[TTestId] of TTestFunction = (
    (Name: 'startLfs'; Params: 'track, host, ids, move, commands'; Needed: 0), (Name: 'stopLfs'; Params: ''; Needed: 0),
    (Name: 'reload'; Params: ''; Needed: 0),
    (Name: 'setTrack'; Params: 'track'; Needed: 1),
    (Name: 'connectionJoin'; Params: 'ucid, userName, playerName, remote, admin, language'; Needed: 3),
    (Name: 'connectionLeave'; Params: 'ucid'; Needed: 1), (Name: 'adminChange'; Params: 'ucid, admin'; Needed: 2),
    (Name: 'playerRename'; Params: 'ucid, name'; Needed: 2),
    (Name: 'playerControls'; Params: 'plid, controls'; Needed: 1),
    (Name: 'playerSetup'; Params: 'plid, setup, fuel'; Needed: 1),
    (Name: 'playerJoin'; Params: 'plid, ucid, name, car, inRace, ai, addedMass, restriction, tractionControl, abs, ' +
      'symmetricWheels, fuel, tyres'; Needed: 3),
    (Name: 'playerLeave'; Params: 'plid'; Needed: 1), (Name: 'raceStart'; Params: 'kind, laps, minutes'; Needed: 0),
    (Name: 'raceEnd'; Params: ''; Needed: 0),
    (Name: 'lap'; Params: 'plid, lapTime, totalTime, lapsDone, fuel'; Needed: 2),
    (Name: 'split'; Params: 'plid, split, splitTime, totalTime, fuel'; Needed: 3),
    (Name: 'pit'; Params: 'plid, lapsDone, stops, fuelAdded, tyres, repairs'; Needed: 1),
    (Name: 'pitEnd'; Params: 'plid, stopTime'; Needed: 2), (Name: 'pitLane'; Params: 'plid, what'; Needed: 1),
    (Name: 'penalty'; Params: 'plid, oldPenalty, newPenalty, reason'; Needed: 1),
    (Name: 'contact'; Params: 'plid1, plid2, closingSpeed, approach1, approach2'; Needed: 2),
    (Name: 'objectHit'; Params: 'plid, closingSpeed, x, y'; Needed: 1),
    (Name: 'hotlapViolation'; Params: 'plid, kind, speed, x, y'; Needed: 1),
    (Name: 'carReset'; Params: 'plid'; Needed: 1),
    (Name: 'finish'; Params: 'plid, raceTime, bestLap, lapsDone, stops'; Needed: 2),
    (Name: 'result'; Params: 'plid, name, car, position, raceTime, bestLap, lapsDone, penaltySeconds, disqualified';
      Needed: 5),
    (Name: 'carUpdate'; Params: 'plid, position, lap, speed, x, y, heading, direction, node, flags'; Needed: 1),
    (Name: 'carsDone'; Params: ''; Needed: 0),
    (Name: 'gauges'; Params: 'plid, gear, speed, rpm, throttle, brake, clutch, fuel, lights'; Needed: 1),
    (Name: 'physics'; Params: 'data'; Needed: 1),
    (Name: 'aiInfo'; Params: 'plid, gear, speed, rpm, x, y, heading, direction, lights, data'; Needed: 1),
    (Name: 'setup'; Params: 'plid, car, fuel, setup'; Needed: 1), (Name: 'packet'; Params: 'type, fields'; Needed: 2),
    (Name: 'projectMessage'; Params: 'project, name, data'; Needed: 2),
    (Name: 'shared'; Params: 'project, name, value'; Needed: 2),
    (Name: 'aiInput'; Params: 'plid, control'; Needed: 2), (Name: 'camera'; Params: ''; Needed: 0),
    (Name: 'movedTo'; Params: 'plid'; Needed: 1), (Name: 'lights'; Params: 'number'; Needed: 0),
    (Name: 'objects'; Params: ''; Needed: 0), (Name: 'saveLayout'; Params: 'name'; Needed: 1),
    (Name: 'saveDatabase'; Params: 'file, sql'; Needed: 2), (Name: 'saveBytes'; Params: 'file, bytes'; Needed: 2),
    (Name: 'drawings'; Params: ''; Needed: 0), (Name: 'savePicture'; Params: 'name, ucid'; Needed: 1),
    (Name: 'aiDrivers'; Params: 'count, skill'; Needed: 1), (Name: 'aiDrive'; Params: 'plid, skill'; Needed: 1),
    (Name: 'aiSpeed'; Params: 'times'; Needed: 1),
    (Name: 'typeLine'; Params: 'text, ucid'; Needed: 1),
    (Name: 'click'; Params: 'clickId, right, ctrl, shift, ucid'; Needed: 1),
    (Name: 'typeIn'; Params: 'clickId, text, ucid'; Needed: 2), (Name: 'button'; Params: 'clickId, ucid'; Needed: 1),
    (Name: 'buttons'; Params: 'ucid'; Needed: 0), (Name: 'messages'; Params: 'clear'; Needed: 0),
    (Name: 'toldProjects'; Params: 'clear'; Needed: 0), (Name: 'sentPackets'; Params: 'clear'; Needed: 0),
    (Name: 'webRequests'; Params: 'clear'; Needed: 0),
    (Name: 'sounds'; Params: 'clear'; Needed: 0), (Name: 'textProblems'; Params: ''; Needed: 0), (Name: 'webAnswer';
    Params: 'name, status, text'; Needed: 1),
    (Name: 'carUpdateInterval'; Params: ''; Needed: 0), (Name: 'runLog'; Params: ''; Needed: 0),
    (Name: 'wait'; Params: 'ms'; Needed: 0), (Name: 'fastClock'; Params: ''; Needed: 0),
    (Name: 'print'; Params: 'text'; Needed: 1),
    (Name: 'setting'; Params: 'name, value'; Needed: 1), (Name: 'include'; Params: 'file'; Needed: 1),
    (Name: 'readFile'; Params: 'file'; Needed: 1), (Name: 'listFiles'; Params: 'mask'; Needed: 1),
    (Name: 'fullPath'; Params: 'file'; Needed: 1), (Name: 'param'; Params: 'name, value'; Needed: 1),
    (Name: 'check'; Params: 'name, actual, expected'; Needed: 2));

  // What each does, for an editor's tips: a short line
  TestHelp: array[TTestId] of string = (
    'LFS starts on the track and the project connects; host: true for host mode, ids, move: as the runner''s;'#10 +
      'commands: true, and what the project commands is done (/spec, /p_dt, /laps, /restart, /track ...)',
    'LFS closes: what the project saved can be looked at',
    'The script is loaded again while LFS runs on',
    'LFS changes to another track, with an empty layout',
    'A connection comes; remote: another computer''s; language: of their LFS ("el"), told in host mode',
    'A connection leaves, its cars first',
    'A connection becomes an admin, or no longer is one',
    'A player takes another name',
    'How a player steers and what helps them, an array of carDetails'' controls: before they join or meanwhile',
    'The setup a guest drives with, SS on: LFS sends it to the host at once, behind each join and at a race'#10 +
      'start; null: off',
    'A car joins the race (car: "XFG" when left out)',
    'A car leaves the race',
    'A race starts: "race" (5 laps), "qualifying" or "practice"; the green light is 10 s later, 3 s in a qualifying',
    'Back to the race setup screen',
    'A lap is done (times in ms)',
    'A split is passed (times in ms)',
    'A pit stop begins (tyres, repairs: arrays as onPit gets them)',
    'A pit stop is over (ms)',
    'The pit lane entered or left: "enter", "exit"...',
    'A penalty given or cleared, by LFS''s numbers',
    'Two cars touch (m/s): car 1 drives into car 2; LFS names the lower plid first',
    'A car hits an object (m/s)',
    'A violation: "ground", "wall", "speeding" or "outOfBounds"',
    'A car is reset',
    'A car crosses the line at the end (times in ms)',
    'A result is confirmed',
    'One update of these cars, each an object: { plid, x, y, speed, ... }',
    '',
    'The dashboard of the car viewed (onGauges)',
    'The physics of the car viewed (onPhysics), an object of what is not 0',
    'What LFS tells of an AI car (onAiInfo)',
    'A player sends a setup',
    'Any packet of LFS''s, by its fields'' names, as { UCID: 5, Action: 1 }, or its bytes as onPacket has them',
    'Another project running at once says something (its tellProjects)',
    'Another project running at once sets a shared value; null: it takes it back',
    'What the project gave a control of an AI car last, null for nothing',
    'The car viewed (0: none) and the camera: { plid, view }; view "free" with setCamera''s values',
    'Where the project put a car last: { x, y, heading, repaired }, null for nowhere',
    'The bulbs on of the start lights, or of a layout''s by their number; null while LFS switches them',
    'Every object the project put on the track: { kind, color, x, y, heading, z } each, oldest first',
    'What stands on the track saved as a layout, for the project''s loadLayout(name)',
    'An SQLite file made by SQL, for the project''s dbQueryFile(file, sql)',
    'A file of these bytes in the project''s data folder, as one of LFS''s, for loadSetup and the others',
    'What the project draws over LFS now: { name, x, y, rotate, scale, opacity, shapes } each, the shapes as it'#10 +
      'gave them',
    'A picture of a player''s screen now, buttons and drawings, as a PNG file; gives its name with its folder',
    'So many AI drivers join and drive; gives their plids (skill 1 to 5)',
    'A car in the race drives by itself from now on (skill 0: no more)',
    'Their time runs so many times faster than the clock',
    'A line typed in LFS: "/i menu", "!menu", a chat line or a command of the host''s',
    'A click on a button, by its ID or its text',
    'A text typed into a type-in button, by its ID or its text',
    'The text of a button on the screen, null when it is not shown',
    'Every button shown: { clickId, left, top, width, height, style, typeIn, text }',
    'What the project sent so far; { clear: true } empties the list after',
    'What the project told other projects so far: { name, data } each; { clear: true } empties the list after',
    'The packets the project sent with sendPacket so far: { type, data } each; { clear: true } empties the list after',
    'What the project asked the web for with webRequest, none of it sent: { name, data: { url, method, headers, body } }',
    'What the project let be heard, in a test by nobody: { name, data } each. "say" with { text, language, urgent,'#10 +
      'volume, speed }, "playSound" with { file, volume } or { tone, ms, volume }, "sendMessage" with { ucid, text,'#10 +
      'sound }',
    'What is wrong with the texts the script gave setTexts, a line each: a language one has not, other {names}'#10 +
      'in one.'#10 +
      '"" for none',
    'The web answers a request of the project: HTTP''s status (200), 0 for no answer, and the text',
    'The ms between car updates the project asked for',
    'The run''s log lines since startLfs',
    'Lets time pass (ms)',
    'Before startLfs: time passes at once wherever the test waits',
    'Prints a line of its own',
    '',
    'Runs a script, beside the project or in the .projects folder: its functions are there from then on',
    'The text of a file, null for none',
    'The files of a mask, with their folder',
    'A path of the command line made whole',
    'name=value of the command line, else value',
    'Passes when the value is true, or is expected (a value or a pattern)');

  // The functions that need LFS started
  LfsFunctions = [tReload..tTypeIn];

  // In JavaScript around the functions above, called with TestFunctions and PreludeFunctions as [[name, 'a, b'] ...]
  // and the size of the built-in circuit (TLfsTrackPath.MakeCircuit):
  // - An object after the other arguments gives parameters by their names. carUpdate takes the cars of one update, each
  //   such an object.
  // - As a call takes 16 arguments, physics passes the numbers of onPhysics's data in their order (TakePhysics), aiInfo
  //   those of onAiInfo's data ahead of its lights (TellAiInfo), packet its bytes (SendPacket). projectMessage and
  //   shared stay as they are: an object is their data.
  // - pit passes four tyres always, '' for one left out, so that the repairs behind them have their place (PitStop).
  // - check compares; waitFor; settings; plain, texts, and buttons by their text (find, for click and typeIn too) on
  //   the screen of ucid.
  // - The rest is written with those alone: checks of what is shown and said, a table's rows, joinMe, and the circuit
  //   with cars on it. checkShown waits 1.5 s, as a HUD follows every second. checkFit takes a character as 2.5 of a
  //   layout's units wide at height 8, 3 at 10, 4 above; LFS's units are twice as large.
  Prelude =
    '(functions, added, STRAIGHT, RADIUS) => {'#10 +
    '  const wrap = (name, params, call) => (...args) => {'#10 +
    '    const last = args.at(-1);'#10 +
    '    if (last && typeof last === "object" && !Array.isArray(last) && !(last instanceof RegExp)) {'#10 +
    '      args.pop();'#10 +
    '      for (const [key, value] of Object.entries(last)) {'#10 +
    '        const i = params.split(", ").indexOf(key);'#10 +
    '        if (i < 0) throw new Error(`${name} has no ${key}, only ${params}`);'#10 +
    '        args[i] = value;'#10 +
    '      }'#10 +
    '    }'#10 +
    '    return call(...args);'#10 +
    '  };'#10 +
    '  const paramsOf = (name) => [...functions, ...added].find((f) => f[0] === name)[1];'#10 +
    '  const { aiInfo: tellAiInfo, pit: tellPit, projectMessage, saveBytes, shared } = globalThis;'#10 +
    '  for (const [name, params] of functions) {'#10 +
    '    const call = globalThis[name];'#10 +
    '    globalThis[name] = wrap(name, params, (...args) => call(...args.flat()));'#10 +
    '  }'#10 +
    '  Object.assign(globalThis, { projectMessage, saveBytes, shared });'#10 +
    '  const { buttons, carUpdate, carsDone, check, packet, physics, print, setting, wait } = globalThis;'#10 +
    '  delete globalThis.carsDone;'#10 +
    '  delete globalThis.setting;'#10 +
    '  globalThis.carUpdate = (...cars) => {'#10 +
    '    for (const car of cars) carUpdate(car);'#10 +
    '    carsDone();'#10 +
    '  };'#10 +
    '  const names = (text) => text.split(" ");'#10 +
    '  const VECTORS = ["velocity", "acceleration", "rotation"];'#10 +
    '  const PHYSICS = names("plid time x y z heading pitch roll velocity acceleration rotation throttle brake" +'#10 +
    '    " clutch handbrake steer gear rpm maxTorque lapDistance trackDistance steerTorque");'#10 +
    '  const WHEEL = names("touching suspension steer sideForce driveForce load rotation lean airTemperature" +'#10 +
    '    " slip slipRatio slipAngle");'#10 +
    '  const AI_DATA = names("z pitch roll acceleration rotation");'#10 +
    '  const numbersOf = (name, data, fields) => {'#10 +
    '    for (const key of Object.keys(data)) {'#10 +
    '      if (!fields.includes(key)) throw new Error(`${name} has no ${key}`);'#10 +
    '    }'#10 +
    '    return fields.flatMap((field) => data[field] ?? (VECTORS.includes(field) ? [0, 0, 0] : 0));'#10 +
    '  };'#10 +
    '  globalThis.physics = ({ wheels = [], ...data }) => {'#10 +
    '    const numbers = numbersOf("physics", data, PHYSICS);'#10 +
    '    for (let i = 0; i < 4; i++) {'#10 +
    '      for (const name of WHEEL) numbers.push(Number(wheels[i]?.[name] ?? name === "touching"));'#10 +
    '    }'#10 +
    '    physics(numbers.join(" "));'#10 +
    '  };'#10 +
    '  globalThis.aiInfo = wrap("aiInfo", paramsOf("aiInfo"), (...args) => {'#10 +
    '    const [lights, data] = [args[8] ?? [], args[9] ?? {}];'#10 +
    '    args.length = 8;'#10 +
    '    tellAiInfo(...args, numbersOf("aiInfo", data, AI_DATA).join(" "), ...lights);'#10 +
    '  });'#10 +
    '  globalThis.pit = wrap("pit", paramsOf("pit"), (plid, laps, stops, fuel, tyres, repairs) =>'#10 +
    '    tellPit(plid, laps, stops, fuel, ...[0, 1, 2, 3].map((i) => tyres?.[i] ?? ""), ...(repairs ?? [])));'#10 +
    '  globalThis.packet = (type, data) => packet(type, JSON.stringify(data));'#10 +
    '  globalThis.print = (value) => print(String(value));'#10 +
    '  const text = (value) =>'#10 +
    '    value instanceof RegExp ? String(value) : (JSON.stringify(value) ?? String(value));'#10 +
    '  const matches = (value, wanted) =>'#10 +
    '    wanted instanceof RegExp ? value != null && wanted.test(String(value)) : Object.is(value, wanted);'#10 +
    '  globalThis.check = (name, actual, ...expected) => {'#10 +
    '    if (!expected.length) return check(name, !!actual, "");'#10 +
    '    const [wanted] = expected;'#10 +
    '    const ok = Array.isArray(actual)'#10 +
    '      ? actual.some((value) => matches(value, wanted))'#10 +
    '      : matches(actual, wanted);'#10 +
    '    return check(name, ok, `${text(actual)}, not ${text(wanted)}`);'#10 +
    '  };'#10 +
    '  globalThis.waitFor = (condition, ms = 3000) => {'#10 +
    '    for (const end = Date.now() + ms; !condition(); wait(20)) if (Date.now() >= end) return false;'#10 +
    '    return true;'#10 +
    '  };'#10 +
    '  globalThis.settings = (constants) => {'#10 +
    '    setting("");'#10 +
    '    for (const [name, value] of Object.entries(constants)) setting(name, JSON.stringify(value));'#10 +
    '  };'#10 +
    '  globalThis.plain = (value) =>'#10 +
    '    Array.isArray(value) ? value.map(plain) : typeof value === "string" ? value.replace(/\^\d/g, "") : value;'#10 +
    '  const ucidOf = (args, at) => {'#10 +
    '    const last = args.at(-1);'#10 +
    '    return (last && typeof last === "object" ? last.ucid : args[at]) ?? 0;'#10 +
    '  };'#10 +
    '  globalThis.texts = (...args) => {'#10 +
    '    const shown = buttons(ucidOf(args, 0)).sort((a, b) => a.clickId - b.clickId);'#10 +
    '    return shown.map((b) => plain(b.text)).filter((text) => text);'#10 +
    '  };'#10 +
    '  const found = (wanted, ucid, usable) => {'#10 +
    '    const shown = buttons(ucid).filter((b) => usable(b) && matches(plain(b.text), wanted));'#10 +
    '    return shown.length ? Math.min(...shown.map((b) => b.clickId)) : null;'#10 +
    '  };'#10 +
    '  const byText = (name, usable) => {'#10 +
    '    const call = globalThis[name];'#10 +
    '    const at = paramsOf(name).split(", ").indexOf("ucid") - 1;'#10 +
    '    globalThis[name] = (wanted, ...args) => {'#10 +
    '      const ucid = ucidOf(args, at);'#10 +
    '      const id = typeof wanted === "number" ? wanted : found(wanted, ucid, usable);'#10 +
    '      if (id === null) throw new Error(`No button ${text(wanted)} is shown: ${texts(ucid).join(" | ")}`);'#10 +
    '      return call(id, ...args);'#10 +
    '    };'#10 +
    '  };'#10 +
    '  globalThis.find = (wanted, ...args) => found(wanted, ucidOf(args, 0), () => true);'#10 +
    '  byText("click", (b) => b.style & 8);'#10 +
    '  byText("typeIn", (b) => b.typeIn);'#10 +
    '  const { button, connectionJoin, find, messages, plain, playerJoin, texts, waitFor } = globalThis;'#10 +
    '  const { binaryFile, setupFile } = globalThis;'#10 +
    '  const [verify, updateCars] = [globalThis.check, globalThis.carUpdate];'#10 +
    '  const checkShown = (name, expected, ucid = 0) => {'#10 +
    '    waitFor(() => find(expected, ucid) !== null, 1500);'#10 +
    '    verify(name, texts(ucid), expected);'#10 +
    '  };'#10 +
    '  const checkNotShown = (name, unexpected, ucid = 0) => {'#10 +
    '    const clickId = find(unexpected, ucid);'#10 +
    '    verify(name, clickId === null ? null : button(clickId, ucid), null);'#10 +
    '  };'#10 +
    '  const checkButton = (name, clickId, expected, ucid = 0) =>'#10 +
    '    verify(name, plain(button(clickId, ucid)), expected);'#10 +
    '  const checkSaid = (name, expected) => verify(name, plain(messages()), expected);'#10 +
    '  const checkNotSaid = (name, unexpected) =>'#10 +
    '    verify(name, plain(messages()).find((text) => matches(text, unexpected)) ?? null, null);'#10 +
    '  const checkNear = (name, actual, expected, within) =>'#10 +
    '    verify(name, Math.abs(actual - expected) <= within ? expected : actual, expected);'#10 +
    '  const checkFit = (name, ucid = 0) => {'#10 +
    '    const isLeft = /\{\w+\}|undefined|\[object|^\w+Label$/;'#10 + // a name in the place of its text or value
    '    const left = texts(ucid).filter((text) => isLeft.test(text));'#10 +
    '    const tight = buttons(ucid).filter((b) => {'#10 +
    '      const height = 2 * b.height;'#10 +
    '      const each = height <= 8 ? (2.5 * height) / 8 : height <= 10 ? 3 : 4;'#10 +
    '      return b.width && plain(b.text).length * each > 2 * b.width * 1.1;'#10 +
    '    });'#10 +
    '    const wrong = [...left, ...tight.map((b) => `"${b.text}" in ${2 * b.width}`)];'#10 +
    '    verify(`${name}: the texts fit`, wrong.join(", "), "");'#10 +
    '  };'#10 +
    '  const tableRows = (firstId = 100, columns = 10, rows = 8, ucid = 0) => {'#10 +
    '    const cell = (row, column) => plain(button(firstId + columns * row + column, ucid));'#10 +
    '    const list = (length, item) => Array.from({ length }, (_, i) => item(i)).filter((text) => text);'#10 +
    '    return list(rows, (row) => list(columns, (column) => cell(row, column)).join(" "));'#10 +
    '  };'#10 +
    '  const HALF_LAP = STRAIGHT + Math.PI * RADIUS;'#10 +
    '  const LAP = 2 * HALF_LAP;'#10 +
    '  const ovalSize = () => ({ length: LAP, straight: STRAIGHT, radius: RADIUS });'#10 +
    '  const ovalPlace = (metres, right = 0) => {'#10 +
    '    let along = ((metres % LAP) + LAP) % LAP;'#10 +
    '    const second = along >= HALF_LAP;'#10 +
    '    if (second) along -= HALF_LAP;'#10 +
    '    const turn = Math.max(0, along - STRAIGHT) / RADIUS;'#10 +
    '    const x = -RADIUS + (RADIUS + right) * Math.cos(turn);'#10 +
    '    const y = Math.min(along, STRAIGHT) + (RADIUS + right) * Math.sin(turn);'#10 +
    '    const direction = (turn * 180) / Math.PI;'#10 +
    '    return second'#10 +
    '      ? { x: -2 * RADIUS - x, y: STRAIGHT - y, direction: direction + 180 }'#10 +
    '      : { x, y, direction };'#10 +
    '  };'#10 +
    '  const lapAt = (metres) => 1 + Math.max(0, Math.floor(metres / LAP));'#10 +
    '  const ovalCar = (plid, metres, speed, right = 0, position = 0, lap = lapAt(metres)) =>'#10 +
    '    ({ plid, speed, position, lap, ...ovalPlace(metres, right) });'#10 +
    '  const driveFor = (ms, cars, step = 40) => {'#10 +
    '    const send = (gone) => updateCars(...[cars(gone)].flat());'#10 +
    '    const start = Date.now();'#10 +
    '    for (let next = step, gone = 0; gone < ms; next += step) {'#10 +
    '      send(gone);'#10 +
    '      wait(Math.max(0, start + next - Date.now()));'#10 +
    '      gone = Date.now() - start;'#10 +
    '    }'#10 +
    '    send(ms);'#10 +
    '  };'#10 +
    '  const kit = { checkShown, checkNotShown, checkButton, checkSaid, checkNotSaid, checkNear, checkFit,'#10 +
    '    tableRows, ovalSize, ovalPlace, ovalCar, driveFor, binaryFile, setupFile };'#10 +
    '  for (const [name, call] of Object.entries(kit)) globalThis[name] = wrap(name, paramsOf(name), call);'#10 +
    '  globalThis.joinMe = (options = {}) => {'#10 +
    '    connectionJoin(0, "me", "Me");'#10 +
    '    playerJoin(1, 0, "Me", options);'#10 +
    '  };'#10 +
    '}';

  // The functions Prelude and LfsUITestFiles.js add, and those of TestFunctions kept from the test
  PreludeFunctions: array[0..22] of TTestFunction = (
    (Name: 'waitFor'; Params: 'condition, ms'; Needed: 1), (Name: 'settings'; Params: 'constants'; Needed: 1),
    (Name: 'plain'; Params: 'value'; Needed: 1), (Name: 'texts'; Params: 'ucid'; Needed: 0),
    (Name: 'find'; Params: 'text, ucid'; Needed: 1),
    (Name: 'checkShown'; Params: 'name, expected, ucid'; Needed: 2),
    (Name: 'checkNotShown'; Params: 'name, unexpected, ucid'; Needed: 2),
    (Name: 'checkButton'; Params: 'name, clickId, expected, ucid'; Needed: 3),
    (Name: 'checkSaid'; Params: 'name, expected'; Needed: 2),
    (Name: 'checkNotSaid'; Params: 'name, unexpected'; Needed: 2),
    (Name: 'checkNear'; Params: 'name, actual, expected, within'; Needed: 4),
    (Name: 'checkFit'; Params: 'name, ucid'; Needed: 1),
    (Name: 'tableRows'; Params: 'firstId, columns, rows, ucid'; Needed: 0),
    (Name: 'joinMe'; Params: 'options'; Needed: 0), (Name: 'ovalSize'; Params: ''; Needed: 0),
    (Name: 'ovalPlace'; Params: 'metres, right'; Needed: 1),
    (Name: 'ovalCar'; Params: 'plid, metres, speed, right, position, lap'; Needed: 3),
    (Name: 'driveFor'; Params: 'ms, cars, step'; Needed: 2),
    (Name: 'setupFile'; Params: 'setup, version'; Needed: 1), (Name: 'replayFile'; Params: 'race'; Needed: 1),
    (Name: 'lapFile'; Params: 'lap'; Needed: 1), (Name: 'carInfoFile'; Params: 'car'; Needed: 0),
    (Name: 'binaryFile'; Params: 'size'; Needed: 1));
  PreludeHelp: array[0..22] of string = (
    'Lets time pass until condition() is true, at most ms (3000); whether it was',
    'Constants of the script with other values from the next startLfs on',
    'A text, or an array of them, without its colour codes',
    'The texts shown, without colour codes, in the order of their IDs',
    'The ID of the first button with the text, null for none',
    'Passes when a button shows the text or matches the pattern, now or within 1.5 s',
    'Passes when no button shows the text or matches the pattern',
    'Passes when the button has the text or matches the pattern, colour codes left out',
    'Passes when a message sent so far is the text or matches the pattern',
    'Passes when no message sent so far is the text or matches the pattern',
    'Passes when a number is no further than within from expected',
    'Passes when every text shown is readable in its button',
    'The rows of a table of buttons, each the texts of its cells: IDs from firstId (100), columns (10) a row',
    'This computer''s connection 0 comes with its car 1; options by name as playerJoin''s',
    'The test circuit, in metres: { length, straight, radius }',
    'The place on the test circuit, metres after its line: { x, y, direction }',
    'A car on the test circuit for carUpdate, its speed in km/h',
    'Sends for ms what cars(gone) gives, a car or a list of them, every step (40 ms)',
    'The bytes of a setup of LFS''s for saveBytes, from the text of onSetup',
    'The bytes of a replay for saveBytes, by loadReplay''s names: a server''s (.mpr) with results, else single player''s',
    'The bytes of a lap (.raf) for saveBytes, by loadLap''s names: { track, points: [{ speed, trackDistance }] }',
    'The bytes of a car (_info.bin) for saveBytes, by loadCarInfo''s names: { car, mass, wheels: [{ stiffness }] }',
    'A file of any kind, so many bytes of 0: text(at, text), u8, i8, u16, i16, i32, u32, f32(at, ...values), bytes()');
  InnerFunctions = [tCarsDone, tSetting];

procedure LfsUITestFunctions(Items: TStrings; NamesOnly: boolean);

  procedure Add(const F: TTestFunction);
  begin
    if NamesOnly then Items.Add(F.Name) else Items.Add(F.Name + '(' + F.Params + ')');
  end;

var
  Id: TTestId;
  i: Integer;
begin
  for Id := Low(TTestId) to High(TTestId) do
    if not (Id in InnerFunctions) then Add(TestFunctions[Id]);
  for i := 0 to High(PreludeFunctions) do
    Add(PreludeFunctions[i]);
end;

procedure LfsUITestHelp(Items: TStrings);
var
  Id: TTestId;
  i: Integer;
begin
  for Id := Low(TTestId) to High(TTestId) do
    if not (Id in InnerFunctions) then Items.Add(TestFunctions[Id].Name + '=' + TestHelp[Id]);
  for i := 0 to High(PreludeFunctions) do
    Items.Add(PreludeFunctions[i].Name + '=' + PreludeHelp[i]);
end;

function LfsUITestPicture(const Project, Name: string): string;
begin
  if not LfsPlainName(Name) then raise ELfsUI.CreateFmt('A picture is given by its name alone, not "%s"', [Name]);
  Result := Format('%sLfsUIPictures\%s\%s.png', [LfsTempFolder, Project, Name]);
end;

function LfsUITestInclude(const Folder, Name: string): string;
begin
  Result := LfsFileFrom(Folder, Name);
  if not FileExists(Result) then Result := LfsProgramFile(LfsProjectsFolder + Name);
end;

{ TLfsUITestFile }

constructor TLfsUITestFile.CreateFor(const FileName: string; Project: TLfsUIProject);
begin
  inherited Create(nil);
  FFileName := FileName;
  FProject := Project;
end;

class function TLfsUITestFile.ProjectFile(const TestFile: string): string;
begin
  Result := ChangeFileExt(ChangeFileExt(TestFile, ''), LfsUIProjectExt);
end;

function TLfsUITestFile.TestCount: Integer;
begin
  Result := 1;
end;

function TLfsUITestFile.TestAt(Index: Integer): TLfsUITest;
begin
  if not FileExists(FFileName) then raise ELfsUI.CreateFmt('There is no test %s', [FFileName]);
  Result.Name := LfsFileTitle(FFileName);
  Result.Source := LfsFromWide(LfsFileText(FFileName));
  Result.Folder := ExtractFilePath(ExpandFileName(FFileName));
  Result.Project := FProject;
end;

{ TLfsUIProjectTester }

constructor TLfsUIProjectTester.Create(AOwner: TComponent);
begin
  inherited;
  FDebugger := TLfsJsDebugger.Create(DebuggerLog, Changed);
end;

destructor TLfsUIProjectTester.Destroy;
begin
  Testable := nil;
  Runner := nil;
  Emulator := nil;
  FreeAndNil(FDebugger);
  inherited;
end;

procedure TLfsUIProjectTester.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if Operation <> opRemove then exit;
  if AComponent.IsImplementorOf(FTestable) then FTestable := nil;
  if AComponent.IsImplementorOf(FOwn.Runnable) then FOwn.Runnable := nil;
  if AComponent = FRunner then FRunner := nil;
  if AComponent = FEmulator then FEmulator := nil;
end;

procedure TLfsUIProjectTester.SetTestable(const Value: ILfsUITestable);
begin
  if Value = FTestable then exit;
  ReferenceInterface(FTestable, opRemove);
  FTestable := Value;
  ReferenceInterface(FTestable, opInsert);
end;

procedure TLfsUIProjectTester.SetRunner(const Value: TLfsUIProjectRunner);
begin
  LfsRelink(Self, TComponent(FRunner), Value);
end;

procedure TLfsUIProjectTester.SetEmulator(const Value: TLfsGameEmulator);
begin
  LfsRelink(Self, TComponent(FEmulator), Value);
end;

// Not while the test is paused: the car updates would wait there and all come at once after it
procedure TLfsUIProjectTester.MayDrive(Sender: TObject; var Allow: boolean);
begin
  Allow := not FDebugger.Paused;
end;

procedure TLfsUIProjectTester.Changed(Sender: TObject);
begin
  if Assigned(FOnChange) then FOnChange(Self);
end;

procedure TLfsUIProjectTester.DebuggerLog(Sender: TObject; const Text: string; Kind: TLfsLogKind);
begin
  Line(Text, Kind);
end;

procedure TLfsUIProjectTester.Line(const Text: string; Kind: TLfsLogKind);
begin
  if Assigned(FOnLine) then FOnLine(Self, Text, Kind);
end;

procedure TLfsUIProjectTester.Checked(const Name: string; Ok: boolean; const Detail: string);
begin
  if Ok then
    begin
      Inc(FPassed);
      Line('PASS  ' + Name);
    end
  else
    begin
      Inc(FFailed);
      if Detail = '' then Line('FAIL  ' + Name, lkError) else Line('FAIL  ' + Name + ': ' + Detail, lkError);
    end;
end;

// One more of a list for the test: { <Key>: Name, data }
procedure AddTold(var List: TLfsUtf8; const Key: TLfsUtf8; const Name: string; const Json: TLfsUtf8);
begin
  if List <> '' then List := List + ',';
  List := List + '{"' + Key + '":' + LfsJsQuoted(Name) + ',"data":' + Json + '}';
end;

procedure TLfsUIProjectTester.ProjectTold(const Name: string; const Json: TLfsUtf8);
begin
  AddTold(FTold, 'name', Name, Json);
end;

procedure TLfsUIProjectTester.PacketSent(const Name: string; const Json: TLfsUtf8);
begin
  AddTold(FSent, 'type', Name, Json);
end;

procedure TLfsUIProjectTester.WebAsked(const Name: string; const Json: TLfsUtf8);
begin
  AddTold(FAskedWeb, 'name', Name, Json);
end;

procedure TLfsUIProjectTester.SoundMade(const Name: string; const Json: TLfsUtf8);
begin
  AddTold(FHeard, 'name', Name, Json);
end;

// The runner's log kept (as LFS text for runLog), and given to the program's OnLog as without a test
procedure TLfsUIProjectTester.RunLog(Sender: TObject; const Text: string; Kind: TLfsLogKind);
begin
  FLog.Add(LfsToText(Text));
  if Kind = lkError then FErrors.Add(Text);
  if Assigned(FOwn.OnLog) then FOwn.OnLog(Sender, Text, Kind);
end;

// FProject alone on the Runner, open but not connected, and FEmulator its game. A lost connection is the end of a run:
// the emulator's LFS is closed by the test
procedure TLfsUIProjectTester.TakeRunner;
begin
  FRunner.Disconnect;
  FRunner.TakeStandIn(FEmulator);
  FOwn.RetryInterval := FRunner.RetryInterval;
  FOwn.LogNames := FRunner.LogNames;
  FOwn.LogMessages := FRunner.LogMessages;
  FOwn.Switches := FRunner.Switches;
  FRunner.RetryInterval := 0;
  FRunner.LogNames := false;
  FRunner.LogMessages := false;
  // The test's project stays on
  FRunner.Switches := false;
  FWasEnabled := FProject.Enabled;
  FProject.Enabled := true;
  FOwn.Runnable := FRunner.Runnable;
  ReferenceInterface(FOwn.Runnable, opInsert);
  FRunner.Runnable := FProject;
  FRunner.ReadProjects;
  FRun := FRunner.RunFor(FProject);
  if not FRun.IsOpen then raise ELfsUI.Create('The project cannot be read');
end;

procedure TLfsUIProjectTester.GiveRunnerBack;
begin
  FRun := nil;
  if Assigned(FRunner) then
    begin
      FRunner.Disconnect;
      FRunner.DropStandIn;
      FRunner.Runnable := FOwn.Runnable;
      FRunner.RetryInterval := FOwn.RetryInterval;
      FRunner.LogNames := FOwn.LogNames;
  FRunner.LogMessages := FOwn.LogMessages;
      FRunner.Switches := FOwn.Switches;
    end;
  // Told of its end from now on too: it can be what is Testable
  FOwn.Runnable := nil;
  FProject.Enabled := FWasEnabled;
end;

// The project connected to the LFS Emulator from now on, its data in Folder, and an engine with the test's functions
procedure TLfsUIProjectTester.OpenRun(const Folder: string);
var
  Id: TTestId;
  i: Integer;
  Functions, Added: TLfsUtf8;

  procedure List(var Items: TLfsUtf8; const F: TTestFunction);
  begin
    Items := Items + '[' + LfsJsQuoted(F.Name) + ',' + LfsJsQuoted(F.Params) + '],';
  end;

begin
  FStarted := false;
  FEngine := TLfsJs.Create(64 shl 20, TimeLimit);
  FValues := TStringList.Create;
  FLog := TStringList.Create;
  FErrors := TStringList.Create;
  FConstants := TStringList.Create;
  FScript := FProject.Script.Text;
  FRunScript := FScript;
  FOwn.OnLog := FRunner.OnLog;
  FWasMove := FProject.OverlayMove;
  FWasDebugged := FRun.Debugger.Enabled;
  try
    FRun.Debugger.Enabled := false;
    FDebugger.Engine := FEngine;
    FValues.Assign(FProject.Values);
    FRunner.OnLog := RunLog;
    FRunner.Shared.OnTold := ProjectTold;
    FRun.OnSent := PacketSent;
    FRun.Web.OnRequest := WebAsked;
    FRun.Sounds.OnSound := SoundMade;
    FRun.DataPath := Folder;
    FEmulator.Drivers.OnMove := MayDrive;
    FEngine.OnHost := HostCall;
    FHostCount := FRun.AddFunctions(FEngine);
    Functions := '';
    for Id := Low(TTestId) to High(TTestId) do
      begin
        FEngine.AddFunction(TestFunctions[Id].Name, FHostCount + Ord(Id), TestFunctions[Id].Needed);
        List(Functions, TestFunctions[Id]);
      end;
    Added := '';
    for i := 0 to High(PreludeFunctions) do
      List(Added, PreludeFunctions[i]);
    if not (FEngine.RunFile(LfsResourceText(HInstance, FilesResource), 'LfsUITestFiles.js') and
      FEngine.Run(Format('(%s)([%s], [%s], %d, %d);', [Prelude, string(Functions), string(Added), LfsCircuitStraight,
      LfsCircuitRadius]), true)) then raise ELfsUI.Create(FEngine.Error);
  except
    CloseRun;
    raise;
  end;
end;

// Everything as before OpenRun
procedure TLfsUIProjectTester.CloseRun;
begin
  LfsClockSimulate(false);
  FDebugger.Engine := nil;
  FreeAndNil(FEngine);
  if Assigned(FEmulator) then
    begin
      FEmulator.Drivers.OnMove := nil;
      FEmulator.Drivers.Clear;
    end;
  if Assigned(FRunner) then
    begin
      FRunner.OnLog := FOwn.OnLog;
      FRunner.Shared.OnTold := nil;
      FRun.OnSent := nil;
      FRun.Web.OnRequest := nil;
      FRun.Sounds.OnSound := nil;
      FRunner.Shared.Clear;
      CloseData;
      FRun.DataPath := '';
      FProject.OverlayMove := FWasMove;
      FRun.Debugger.Enabled := FWasDebugged;
    end;
  FCars := nil;
  FreeAndNil(FConstants);
  FreeAndNil(FErrors);
  FreeAndNil(FLog);
  FreeAndNil(FValues);
end;

// One that cannot be read counts as one check that failed, and those after it run
function TLfsUIProjectTester.Run: boolean;
var
  Test: TLfsUITest;
  i, Ran: Integer;
begin
  if FTestable = nil then raise ELfsUI.CreateFmt('%s has nothing Testable', [Name]);
  if (FRunner = nil) or (FEmulator = nil) then
    raise ELfsUI.CreateFmt('%s needs its Runner and its Emulator', [Name]);
  if FRunning then raise ELfsUI.Create('A test runs already');
  FPassed := 0;
  FFailed := 0;
  FTestError := '';
  FStopping := false;
  Ran := 0;
  FRunning := true;
  Changed;
  try
    for i := 0 to FTestable.TestCount - 1 do
      begin
        if FStopping then break;
        try
          Test := FTestable.TestAt(i);
          if Trim(Test.Source) = '' then continue;
          Inc(Ran);
          if FTestable.TestCount > 1 then Line(Format('-- %s', [Test.Name]));
          RunTest(Test);
        except
          on E: Exception do Checked(Format('the test %d of %d runs', [i + 1, FTestable.TestCount]), false, E.Message);
        end;
      end;
  finally
    FRunning := false;
    FStopping := false;
    Changed;
  end;
  if (Ran = 0) and (FFailed = 0) then raise ELfsUI.Create('The project has no test');
  Result := FFailed = 0;
  Line(Format('%d passed, %d failed', [FPassed, FFailed]), LfsLogTotals[Result]);
end;

procedure TLfsUIProjectTester.RunTest(const Test: TLfsUITest);
var
  Folder: string;
  Before: Integer;
begin
  FProject := Test.Project;
  FFolder := Test.Folder;
  Before := FPassed + FFailed;
  Folder := LfsNewTempFolder('LfsUITest');
  try
    TakeRunner;
    OpenRun(Folder);
    try
      // An Error of its own: in an async function nothing waits for
      if not FEngine.Run(Test.Source) or (FEngine.Error <> '') then
        begin
          if not FStopping then FTestError := FEngine.Error;
          Checked(LfsUITestEndsCheck, false, FEngine.Error);
        end;
      StopLfs;
      if FPassed + FFailed = Before then Checked('the test checks something', false);
    finally
      CloseRun;
    end;
  finally
    GiveRunnerBack;
    FFolder := '';
    LfsDeleteFolder(Folder);
  end;
end;

// The debugger lets go of the engine: the error that ends the test is none to pause at
procedure TLfsUIProjectTester.Stop;
begin
  FStopping := FRunning;
  if not FStopping then exit;
  FDebugger.Resume(jcStop);
  FEngine.StopDebugging;
end;

procedure TLfsUIProjectTester.StartLfs(const Track: string; Host: boolean; const ButtonIDs, Move: string;
  ObeyCommands: boolean);
begin
  StopLfs;
  FLog.Clear;
  FErrors.Clear;
  FTold := '';
  FSent := '';
  FAskedWeb := '';
  FHeard := '';
  FRunner.Shared.Clear;
  FProject.Values.Assign(FValues);
  FRunScript := ScriptWithSettings;
  if FRunScript <> FScript then FProject.Script.Text := FRunScript;
  // A test runs alike on every computer: without LFS's files, which another may not have
  FEmulator.Drivers.OwnCircuit := true;
  FEmulator.Drivers.TimesFaster := 1;
  FEmulator.Reset;
  FEmulator.Track := Track;
  FEmulator.Host := Host;
  FEmulator.ObeyCommands := ObeyCommands;
  FEmulator.ButtonIDs := ButtonIDs;
  FProject.OverlayMove := Move;
  if not FRunner.Connect then raise ELfsUI.Create('The project does not connect to the LFS Emulator');
  FStarted := true;
  FEmulator.Process;
end;

// LFS closed: the script unloads and the project's data is closed, as when the program ends
procedure TLfsUIProjectTester.StopLfs;
begin
  if not FStarted then exit;
  FStarted := false;
  FEmulator.Close;
  FEmulator.Process;
  CloseData;
  FProject.Values.Assign(FValues);
  // Not when the program changed it meanwhile (a script edited while its test runs)
  if (FRunScript <> FScript) and (FProject.Script.Text = FRunScript) then FProject.Script.Text := FScript;
  Checked('no errors in the run', FErrors.Count = 0, FErrors.CommaText);
end;

// FScript with the constants of FConstants, in the lines' form Script.Text gives back
function TLfsUIProjectTester.ScriptWithSettings: string;
var
  Lines: TStringList;
  i: Integer;
begin
  Result := FScript;
  for i := 0 to FConstants.Count - 1 do
    if not LfsUISetConstant(Result, FConstants.Names[i], FConstants.ValueFromIndex[i]) then
      raise ELfsUI.CreateFmt('settings: the script has no constant %s', [FConstants.Names[i]]);
  Lines := TStringList.Create;
  try
    Lines.Text := Result;
    Result := Lines.Text;
  finally
    Lines.Free;
  end;
end;

function TLfsUIProjectTester.FileName(const Name: string): string;
begin
  Result := LfsFileFrom(FFolder, LfsFromText(Name));
end;

procedure TLfsUIProjectTester.Include(const Name: string);
var
  Source: string;
begin
  Source := LfsFromWide(LfsFileText(LfsUITestInclude(FFolder, LfsFromText(Name))));
  if Source = '' then raise ELfsUI.CreateFmt('include: there is no %s', [Name]);
  if not FEngine.RunFile(Source, ExtractFileName(LfsFromText(Name))) then
    raise ELfsUI.CreateFmt('%s: %s', [Name, FEngine.Error]);
end;

// A file's text; null for none
function TLfsUIProjectTester.FileText(const Name: string): Variant;
var
  Text: WideString;
begin
  Text := LfsFileText(FileName(Name));
  if Text = '' then Result := LfsJsJson('null') else Result := Text;
end;

// The files of a mask ('*.lfsproj'), with the mask's folder
function TLfsUIProjectTester.FilesJson(const Mask: string): Variant;
var
  Files: TStringList;
  Json: TLfsUtf8;
  i: Integer;
begin
  Json := '';
  Files := TStringList.Create;
  try
    LfsFindFiles(FileName(Mask), Files);
    for i := 0 to Files.Count - 1 do
      begin
        if i > 0 then Json := Json + ',';
        Json := Json + LfsJsQuoted(LfsToText(Files[i]));
      end;
  finally
    Files.Free;
  end;
  Result := LfsJsJson('[' + Json + ']');
end;

procedure TLfsUIProjectTester.CloseData;
begin
  FRun.Data.Close;
end;

// The number of a button shown, ID in the emulator's LFS, for the test: the project's own. With IDs of the test's choice
// (startLfs) it is LFS's
function TLfsUIProjectTester.ShownID(ID: Integer): Integer;
begin
  Result := ID;
  if (FEmulator.ButtonIDs = '') and (FRun.ButtonOf(ID) >= 0) then Result := FRun.ButtonOf(ID);
end;

// ... and back, for one the test names; -1 for none
function TLfsUIProjectTester.LfsID(ClickID: Integer): Integer;
begin
  if FEmulator.ButtonIDs = '' then Result := FRun.LfsButtonOf(ClickID) else Result := ClickID;
end;

// ... to be clicked: an exception when it is not shown
function TLfsUIProjectTester.NeedButton(ClickID, UCID: Integer): Integer;
begin
  Result := LfsID(ClickID);
  if FEmulator.Button(Result, UCID) = nil then raise ELfsUI.CreateFmt('Button %d is not shown', [ClickID]);
end;

// Lets the program run for Ms milliseconds: its messages, timers and what they bring. A simulated time does not wait:
// it goes from one timer to the next
procedure TLfsUIProjectTester.Wait(Ms: Integer);
var
  Stop, Left: Double;
  Count: Cardinal;
  Handle: THandle;
begin
  Stop := LfsClockTime + Ms;
  Handle := FStopEvent;
  Count := Ord(Handle <> 0);
  while true do
    begin
      Application.ProcessMessages;
      if FStopping or Application.Terminated or
        (Count = 1) and (WaitForSingleObject(Handle, 0) = WAIT_OBJECT_0) then raise ELfsUI.Create('stopped');
      if LfsClockSimulated then
        begin
          if not LfsClockMove(Stop) then exit;
          continue;
        end;
      Left := Stop - LfsClockTime;
      if Left <= 0 then exit;
      MsgWaitForMultipleObjects(Count, Handle, False, Ceil(Left), QS_ALLINPUT);
    end;
end;

function TLfsUIProjectTester.ButtonsJson(UCID: Byte): Variant;
var
  Json: TLfsUtf8;
  B: TLfsShownButton;
  i: Integer;
begin
  Json := '';
  for i := 0 to FEmulator.Buttons.Count - 1 do
    begin
      B := TLfsShownButton(FEmulator.Buttons[i]);
      if not B.ShownOn(UCID) then continue;
      if Json <> '' then Json := Json + ',';
      Json := Json + TLfsUtf8(Format('{"clickId":%d,"left":%d,"top":%d,"width":%d,"height":%d,"style":%d,' +
        '"typeIn":%d,"text":',
        [ShownID(B.ClickID), B.Left, B.Top, B.Width, B.Height, B.Style, B.TypeIn])) + LfsJsQuoted(B.Text) + '}';
    end;
  Result := LfsJsJson('[' + Json + ']');
end;

// The drawings are on the screen of this computer's player alone
function TLfsUIProjectTester.SavePicture(const Name: string; UCID: Byte): string;
var
  Shown: TList;
  Drawings: TLfsUIDrawings;
  Png: TFileStream;
  i: Integer;
begin
  Result := LfsUITestPicture(FProject.Title, Name);
  Shown := TList.Create;
  try
    for i := 0 to FEmulator.Buttons.Count - 1 do
      if TLfsShownButton(FEmulator.Buttons[i]).ShownOn(UCID) then Shown.Add(FEmulator.Buttons[i]);
    if UCID = 0 then Drawings := FRun.Drawings else Drawings := nil;
    ForceDirectories(ExtractFilePath(Result));
    Png := TFileStream.Create(Result, fmCreate);
    try
      LfsUIScreenPicture(Shown, Drawings, Png);
    finally
      Png.Free;
    end;
  finally
    Shown.Free;
  end;
  Line('Picture: ' + LfsToText(Result));
end;

// A function of the project's script goes to the runner, one of the test's to TestCall
procedure TLfsUIProjectTester.HostCall(Sender: TObject; Id: Integer; const Args: array of Variant; var Value: Variant);
var
  Test: TTestId;
  i: Integer;
begin
  if Id < FHostCount then
    begin
      FRun.HostCall(Sender, Id, Args, Value);
      exit;
    end;
  if FStopping then raise ELfsUI.Create('stopped');
  Test := TTestId(Id - FHostCount);
  with TestFunctions[Test] do
    begin
      for i := 0 to Needed - 1 do
        if (i > High(Args)) or VarIsNull(Args[i]) then
          raise ELfsUI.CreateFmt('%s(%s): too few arguments', [Name, Params]);
      if (Test in LfsFunctions) and not FStarted then raise ELfsUI.CreateFmt('%s: call startLfs first', [Name]);
    end;
  TestCall(Ord(Test), Args, Value);
  // What LFS sent reaches the project before the test goes on
  if Test in LfsFunctions then FEmulator.Process;
end;

procedure TLfsUIProjectTester.TestCall(Id: Integer; const Args: array of Variant; var Value: Variant);
var
  Numbers: string; // those not taken yet of physics or aiInfo (Prelude), with spaces between

  function Given(i: Integer): boolean;
  begin
    Result := (i <= High(Args)) and not VarIsNull(Args[i]);
  end;

  function Int(i: Integer; Default: Integer = 0): Integer;
  begin
    if Given(i) then Result := Round(Double(Args[i])) else Result := Default;
  end;

  function Num(i: Integer; Default: Double = 0): Double;
  begin
    if Given(i) then Result := Args[i] else Result := Default;
  end;

  function Text(i: Integer; const Default: string = ''): string;
  begin
    if Given(i) then Result := VarToStr(Args[i]) else Result := Default;
  end;

  // Argument i exactly as the test has it: a pattern's /^Start/ is no switch of LFS's code page
  function Exact(i: Integer): string;
  begin
    Result := LfsFromWide(FEngine.HostText(i));
  end;

  function Flag(i: Integer): boolean;
  begin
    Result := Given(i) and Boolean(Args[i]);
  end;

  // What the project told or sent; argument 0: the list emptied after
  function Listed(var List: TLfsUtf8): Variant;
  begin
    Result := LfsJsJson('[' + List + ']');
    if Flag(0) then List := '';
  end;

  // The number of the name in argument i
  function Named(i: Integer; const Names: array of string; const Default: string): Integer;
  begin
    Result := LfsNameIndex(Text(i, Default), Names);
    if Result < 0 then
      raise ELfsUI.CreateFmt('%s: there is no "%s"', [TestFunctions[TTestId(Id)].Name, Text(i)]);
  end;

  // The bits of the names from argument First on: bit i is Names[i]
  function Bits(First: Integer; const Names: array of string): Cardinal;
  var
    i: Integer;
  begin
    Result := 0;
    for i := First to High(Args) do
      if Given(i) then Result := Result or Cardinal(1 shl Named(i, Names, ''));
  end;

  // Tyre names from argument First on
  procedure TakeTyres(First: Integer; out Tyres: array of Byte);
  var
    i: Integer;
  begin
    for i := 0 to High(Tyres) do
      if Text(First + i) = '' then Tyres[i] := NOT_CHANGED else Tyres[i] := Named(First + i, LfsUITyreNames, '');
  end;

  procedure Join;
  var
    P: IS_NPL;
  begin
    FillChar(P, SizeOf(P), 0);
    P.PLID := Int(0);
    P.UCID := Int(1);
    if Flag(5) then P.PType := PTYPE_AI;
    LfsSetStr(P.PName, Text(2));
    LfsSetCarName(P.CName, Text(3, 'XFG'));
    P.H_Mass := Int(6);
    P.H_TRes := Int(7);
    P.SetF := Ord(Flag(8)) * SETF_TC_ENABLE + Ord(Flag(9)) * SETF_ABS_ENABLE + Ord(Flag(10)) * SETF_SYMM_WHEELS;
    P.Fuel := Int(11, 255);
    TakeTyres(12, P.Tyres);
    FEmulator.AddPlayer(P, Flag(4));
  end;

  procedure BeginRace;
  var
    Laps: Integer;
  begin
    case TLfsUIRaceKind(Named(0, LfsUIRaceKinds, LfsUIRaceKinds[rkRace])) of
      rkRace:
        begin
          if Given(2) then Laps := Int(1) else Laps := Int(1, 5);
          Laps := LfsRaceLaps(Laps, Int(2));
          if Laps = 0 then Laps := 255; // no lap timing
          FEmulator.StartRace(Laps);
        end;
      rkQualifying: FEmulator.StartRace(0, Int(2, 10));
      rkPractice: FEmulator.StartRace(0);
    end;
  end;

  // Without the speeds car 1 drives at 12 m/s at car 2, standing
  procedure Touch;
  var
    Approach1, Approach2: Double;
  begin
    Approach2 := Num(4);
    Approach1 := Num(3, Num(2, 12) - Approach2);
    FEmulator.Contact(Int(0), Int(1), Num(2, Abs(Approach1 + Approach2)), Approach1, Approach2);
  end;

  procedure PitStop;
  var
    Tyres: array[0..3] of Byte;
  begin
    TakeTyres(4, Tyres);
    FEmulator.Pit(Int(0), Int(1, 1), Int(2, 1), Num(3, -1), Tyres, Bits(8, LfsUIRepairNames));
  end;

  procedure AddCar;
  begin
    SetLength(FCars, Length(FCars) + 1);
    FCars[High(FCars)] := LfsEmulatorCar(Int(0), Num(4), Num(5), Num(3), Num(6, Num(7)), Num(7, Num(6)), Int(2, 1),
      Int(1), Int(8), Bits(9, LfsUICarFlags));
  end;

  procedure ShowGauges;
  var
    P: OutGaugePack;
  begin
    FillChar(P, SizeOf(P), 0);
    P.PLID := Int(0);
    P.Gear := Int(1, 1) + 1;
    P.Speed := Num(2) / 3.6;
    P.RPM := Num(3, 1000);
    P.Throttle := Num(4);
    P.Brake := Num(5);
    P.Clutch := Num(6);
    P.Fuel := Num(7, 50) / 100;
    P.ShowLights := Bits(8, LfsUILightNames);
    FEmulator.View(P.PLID);
    FEmulator.Gauges(P);
  end;

  // The first of Numbers, taken off them
  function Next: Double;
  var
    Code: Integer;
    Number, Rest: string;
  begin
    Number := LfsFirstWord(Numbers, Rest);
    Val(Number, Result, Code);
    if Code <> 0 then raise ELfsUI.CreateFmt('%s: "%s" is no number', [TestFunctions[TTestId(Id)].Name, Number]);
    Numbers := Rest;
  end;

  procedure NextVector(out V: Vector);
  begin
    V.X := Next;
    V.Y := Next;
    V.Z := Next;
  end;

  // A packet of LFS's by its name and its fields or bytes: its size and its type are filled in
  procedure SendPacket;
  var
    P: TLfsBuffer;
    Count: Integer;
  begin
    Count := LfsUIPacketBytes(Text(0), Text(1), 'packet', P);
    FEmulator.Give(Named(0, ISP_NAMES, ''), P, Max(Count + 3, 4) and not 3);
  end;

  // The numbers of physics (Prelude), in their order and onPhysics's units, as OutSim's
  procedure TakePhysics;
  var
    Data: TLfsOutSimData;
    i: Integer;
  begin
    FillChar(Data, SizeOf(Data), 0);
    Numbers := Text(0);
    FEmulator.View(Round(Next));
    FEmulator.Process; // the game's packet before OutSim's
    Data.Time := Round(Next);
    with Data.Main do
      begin
        Pos.X := Round(Next * 65536);
        Pos.Y := Round(Next * 65536);
        Pos.Z := Round(Next * 65536);
        Heading := DegToRad(Next);
        Pitch := DegToRad(Next);
        Roll := DegToRad(Next);
        NextVector(Vel);
        NextVector(Accel);
        NextVector(AngVel);
      end;
    with Data.Inputs do
      begin
        Throttle := Next;
        Brake := Next;
        Clutch := Next;
        Handbrake := Next;
        InputSteer := DegToRad(Next);
      end;
    Data.Drive.Gear := Round(Next) + 1;
    Data.Drive.EngineAngVel := Next * Pi / 30;
    Data.Drive.MaxTorqueAtVel := Next;
    Data.Distance.CurrentLapDist := Next;
    Data.Distance.IndexedDistance := Next;
    Data.Extra1.SteerTorque := Next;
    for i := 0 to High(Data.Wheels) do
      with Data.Wheels[i] do
        begin
          Touching := Round(Next);
          SuspDeflect := Next;
          Steer := DegToRad(Next);
          XForce := Next;
          YForce := Next;
          VerticalLoad := Next;
          AngVel := Next;
          LeanRelToRoad := DegToRad(Next);
          AirTemp := Round(Next);
          SlipFraction := Round(Next * 255);
          SlipRatio := Next;
          TanSlipAngle := Tan(DegToRad(Next));
        end;
    FEmulator.Physics(Data);
  end;

  // So many AI drivers join and drive; gives their plids
  function DriversJson: Variant;
  var
    Json: TLfsUtf8;
    i, PLID: Integer;
  begin
    Json := '';
    for i := 1 to Int(0) do
      begin
        PLID := FEmulator.Drivers.AddDriver(Int(1, 5));
        if PLID = 0 then continue;
        if Json <> '' then Json := Json + ',';
        Json := Json + TLfsUtf8(IntToStr(PLID));
      end;
    Result := LfsJsJson('[' + Json + ']');
  end;

  procedure DriveCar;
  begin
    if not FEmulator.InRace(Int(0)) then raise ELfsUI.CreateFmt('aiDrive: car %d is not in the race', [Int(0)]);
    if Int(1, 5) > 0 then FEmulator.Drivers.Drive(Int(0), Int(1, 5)) else FEmulator.Drivers.Leave(Int(0));
  end;

  procedure TellAiInfo;
  var
    P: IS_AII;
    Direction: Double;
  begin
    FillChar(P, SizeOf(P), 0);
    P.PLID := Int(0);
    P.Gear := Int(1, 1) + 1;
    Direction := DegToRad(Num(7, Num(6)));
    P.OSData.Vel.X := -Sin(Direction) * Num(2) / 3.6;
    P.OSData.Vel.Y := Cos(Direction) * Num(2) / 3.6;
    P.RPM := Num(3, 1000);
    P.OSData.Pos.X := Round(Num(4) * 65536);
    P.OSData.Pos.Y := Round(Num(5) * 65536);
    P.OSData.Heading := DegToRad(Num(6, Num(7)));
    // In the order of Prelude's AI_DATA
    Numbers := Text(8);
    P.OSData.Pos.Z := Round(Next * 65536);
    P.OSData.Pitch := DegToRad(Next);
    P.OSData.Roll := DegToRad(Next);
    NextVector(P.OSData.Accel);
    NextVector(P.OSData.AngVel);
    P.ShowLights := Bits(9, LfsUILightNames);
    FEmulator.AiInfo(P);
  end;

  // A setup of the car of argument 0. Bytes, Fuel: the arguments with its bytes as onSetup has them, two hexadecimal
  // digits each, and with its fuel
  function SetupOf(const Car: string; Bytes, Fuel: Integer): IS_SET;
  var
    i: Integer;
  begin
    FillChar(Result, SizeOf(Result), 0);
    Result.PLID := Int(0);
    LfsSetCarName(Result.CName, Car);
    Result.FuelLoad := Int(Fuel, 50);
    for i := 0 to Min(SizeOf(Result.Setup), Length(Text(Bytes)) div 2) - 1 do
      Result.Setup[i] := StrToInt('$' + Copy(Text(Bytes), 2 * i + 1, 2));
  end;

  // What the project gave an AI car's control last, as aiControl takes it; null for nothing. aiInfoInterval in ms and
  // aiHelp as LFS's PIF_ bits too
  function ControlValue: Variant;
  var
    i, Given: Integer;
    Choices: TStringList;
  begin
    Result := LfsJsJson('null');
    if SameText(Text(1), 'aiInfoInterval') or SameText(Text(1), 'aiHelp') then
      begin
        if SameText(Text(1), 'aiHelp') then
          Given := FEmulator.AiInput(Int(0), CS_SET_HELP_FLAGS)
        else
          Given := 10 * FEmulator.AiInput(Int(0), CS_REPEAT_AI_INFO);
        if Given >= 0 then Result := Given;
        exit;
      end;
    i := LfsUIAiControlIndex(Text(1), 'aiInput');
    Given := FEmulator.AiInput(Int(0), LfsUIAiControls[i].Input);
    if Given < 0 then exit;
    case LfsUIAiControls[i].Kind of
      akPart: Result := Round(Given / 65535 * 1000) / 1000;
      akSides: Result := Round((Given - 32768) / 32767 * 1000) / 1000;
      akSwitch: Result := Given = 3;
      akHold: Result := Given;
      akAction: Result := true;
      akGear: if Given = LfsAiSequential then Result := 'levers' else Result := Given - 1;
      akNames:
        begin
          Choices := TStringList.Create;
          try
            Choices.CommaText := LfsUIAiControls[i].Names;
            Result := Choices.Values[IntToStr(Given)];
          finally
            Choices.Free;
          end;
        end;
    end;
  end;

  // A free camera as setCamera takes it, with the ms it takes to get there
  function CameraJson: Variant;
  var
    Free: IS_CPP;
    Pitch: Double;
  begin
    if FEmulator.IsFreeCamera(Free) then
      begin
        Pitch := -LfsHeadingDegrees(Free.P);
        if Pitch < -180 then Pitch := Pitch + 360;
        Result := LfsJsJson(TLfsUtf8(Format('{"plid":%d,"view":"free","x":%s,"y":%s,"z":%s,"heading":%s,"pitch":%s,' +
          '"fov":%s,"ms":%d}', [FEmulator.Viewed, LfsJsNumber(Free.Pos.X / 65536), LfsJsNumber(Free.Pos.Y / 65536),
          LfsJsNumber(Free.Pos.Z / 65536), LfsJsNumber(LfsHeadingDegrees((Free.H + 32768) and $FFFF)),
          LfsJsNumber(Pitch), LfsJsNumber(Free.FOV), Free.Time])));
      end
    else
      Result := LfsJsJson(TLfsUtf8(Format('{"plid":%d,"view":"%s"}',
        [FEmulator.Viewed, LfsUIViewNames[FEmulator.Camera]])));
  end;

  function MoveJson(PLID: Byte): Variant;
  begin
    with FEmulator.Moved(PLID) do
      if Done then
        Result := LfsJsJson(TLfsUtf8(Format('{"x":%s,"y":%s,"heading":%s,"repaired":%s}',
          [LfsJsNumber(X), LfsJsNumber(Y), LfsJsNumber(Heading), LfsJsBools[Repaired]])))
      else
        Result := LfsJsJson('null');
  end;

  // The time of the test and of what it runs is simulated until the test ends. The project's script gets its Date as it
  // loads
  procedure StartFastClock;
  begin
    if FStarted then raise ELfsUI.Create('fastClock: call it before startLfs');
    if LfsClockSimulated then exit;
    LfsClockSimulate(true);
    FEngine.UseClock;
  end;

  function ListJson(List: TStrings): Variant;
  var
    Texts: array of string;
    i: Integer;
  begin
    SetLength(Texts, List.Count);
    for i := 0 to List.Count - 1 do
      Texts[i] := List[i];
    Result := LfsJsJson(LfsJsQuotedList(Texts));
  end;

  function LightsJson: Variant;
  var
    Names: TStringList;
    Bulbs, Kind, i: Integer;
  begin
    Bulbs := FEmulator.Lights(Int(0, -1));
    Result := LfsJsJson('null');
    if Bulbs < 0 then exit;
    Kind := Ord(Given(0));
    Names := TStringList.Create;
    try
      for i := 0 to High(LfsUIBulbs[Kind]) do
        if Bulbs and (1 shl i) <> 0 then Names.Add(LfsUIBulbs[Kind][i]);
      Result := ListJson(Names);
    finally
      Names.Free;
    end;
  end;

  function ObjectsJson: Variant;
  var
    Json: TLfsUtf8;
    i: Integer;
  begin
    Json := '';
    for i := 0 to FEmulator.ObjectCount - 1 do
      begin
        if i > 0 then Json := Json + ',';
        Json := Json + LfsUIObjectJson(FEmulator.Objects[i]);
      end;
    Result := LfsJsJson('[' + Json + ']');
  end;

  // A file of the project's data folder, which is made
  function DataFile(const Name: string): string;
  begin
    ForceDirectories(FRun.DataPath);
    Result := IncludeTrailingPathDelimiter(FRun.DataPath) + Name;
  end;

  procedure SaveDatabase(const Name: string; const SQL: WideString);
  var
    Database: TLfsDatabase;
  begin
    Database := TLfsDatabase.Create(nil);
    try
      Database.FileName := DataFile(Name);
      Database.Exec(SQL, []);
    finally
      Database.Free;
    end;
  end;

  // As LFS's editor saves what stands on the track, into the project's data folder
  procedure SaveLayout(const Name: string);
  var
    Objects: TLfsUILayoutObjects;
    i: Integer;
  begin
    SetLength(Objects, FEmulator.ObjectCount);
    for i := 0 to High(Objects) do
      Objects[i] := FEmulator.Objects[i];
    LfsWriteFile(DataFile(Name + '.lyt'), LfsUILayoutWrite(Objects));
  end;

  // Json: an array of numbers, 0 to 255
  procedure SaveBytes(const Name, Json: string);
  var
    Bytes: AnsiString;
  begin
    if not LfsJsBytes(Json, 'saveBytes', Bytes) then raise ELfsUI.Create('saveBytes takes an array of bytes');
    LfsWriteFile(DataFile(Name), Bytes);
  end;

  // The value of name=value of the command line; the default when it is not there
  function Param: Variant;
  begin
    Result := LfsToText(LfsParamValue(Text(0)));
    if (Result = '') and Given(1) then Result := Args[1];
  end;

  // null for a button not shown (undefined otherwise)
  function ButtonText(B: TLfsShownButton): Variant;
  begin
    if B = nil then Result := LfsJsJson('null') else Result := B.Text;
  end;

begin
  with FEmulator do
    case TTestId(Id) of
      tStartLfs: Self.StartLfs(Text(0, 'BL1'), Flag(1), Text(2), Text(3), Flag(4));
      tStopLfs: Self.StopLfs;
      tReload: FRun.Restart;
      tSetTrack: Track := Text(0);
      tConnectionJoin: AddConnection(Int(0), Text(1), Text(2), Flag(3), Flag(4), Text(5));
      tConnectionLeave: RemoveConnection(Int(0));
      tAdminChange: SetAdmin(Int(0), Flag(1));
      tPlayerRename: Rename(Int(0), Text(1));
      // A wheel is no flag of LFS's: it is neither of the others
      tPlayerControls: SetControls(Int(0), Bits(1, LfsUIControlNames) and (1 shl High(LfsUIControlNames) - 1));
      tPlayerSetup: SetSetup(SetupOf('', 1, 2), Text(1) <> '');
      tPlayerJoin: Join;
      tPlayerLeave: RemovePlayer(Int(0));
      tRaceStart: BeginRace;
      tRaceEnd: EndRace;
      tLap: Lap(Int(0), Int(1), Int(2, Int(1) * Int(3, 1)), Int(3, 1), Num(4, -1));
      tSplit: Split(Int(0), Int(1), Int(2), Int(3, Int(2)), Num(4, -1));
      tPit: PitStop;
      tPitEnd: PitEnd(Int(0), Int(1));
      tPitLane: PitLane(Int(0), Named(1, LfsUIPitLaneFacts, LfsUIPitLaneFacts[PITLANE_ENTER]));
      tPenalty: Penalty(Int(0), Int(1), Int(2, PENALTY_DT), Int(3, 1));
      tContact: Touch;
      tObjectHit: ObjectHit(Int(0), Num(1, 5), Num(2), Num(3));
      tHotlapViolation: HotlapViolation(Int(0), Named(1, LfsUIHotlapKinds, 'wall'), Int(2, 20), Num(3), Num(4));
      tCarReset: CarReset(Int(0));
      tFinish: Finish(Int(0), Int(1), Int(2, 60000), Int(3, 5), Int(4));
      tResult:
        RaceResult(Int(0), Text(1), Text(2, 'XFG'), Int(3), Int(4), Int(5, 60000), Int(6, 5), Int(7), Flag(8));
      tCar: AddCar;
      tCarsDone:
        begin
          CarUpdate(FCars);
          FCars := nil;
        end;
      tGauges: ShowGauges;
      tPhysics: TakePhysics;
      tAiInfo: TellAiInfo;
      tSetup: Setup(SetupOf(Text(1, 'XFG'), 3, 2));
      tPacket: SendPacket;
      tProjectMessage:
        begin
          FRunner.Shared.Tell(nil, Text(0), Text(1), FEngine.HostJson(2));
          FRunner.Shared.Deliver;
        end;
      tShared:
        begin
          FRunner.Shared.SetValue(nil, Text(0), Text(1), FEngine.HostJson(2));
          FRunner.Shared.Deliver;
        end;
      tToldProjects: Value := Listed(FTold);
      tSentPackets: Value := Listed(FSent);
      tWebRequests: Value := Listed(FAskedWeb);
      tSounds: Value := Listed(FHeard);
      tTextProblems: Value := FRun.TextProblems;
      tWebAnswer: FRun.Tell(seWebAnswer, [Text(0), Int(1, 200), FEngine.HostText(2)]);
      tAiInput: Value := ControlValue;
      tCamera: Value := CameraJson;
      tMovedTo: Value := MoveJson(Int(0));
      tLights: Value := LightsJson;
      tObjects: Value := ObjectsJson;
      tSaveLayout: SaveLayout(LfsFromText(Text(0)));
      tSaveDatabase: SaveDatabase(LfsFromText(Text(0)), FEngine.HostText(1));
      tSaveBytes: SaveBytes(LfsFromText(Text(0)), VarToStr(Args[1]));
      tDrawings: Value := LfsJsJson(FRun.Drawings.Json);
      tSavePicture: Value := LfsToText(Self.SavePicture(LfsFromText(Text(0)), Int(1)));
      tAiDrivers: Value := DriversJson;
      tAiDrive: DriveCar;
      tAiSpeed: FEmulator.Drivers.TimesFaster := EnsureRange(Int(0), 1, 1000);
      tTypeLine: TypeLine(Text(0), Int(1));
      tClick: Click(Self.NeedButton(Int(0), Int(4)), LfsClickFlags(Flag(1), Flag(2), Flag(3)), Int(4));
      tTypeIn: TypeIn(Self.NeedButton(Int(0), Int(2)), Text(1), Int(2));
      tButton: Value := ButtonText(Button(LfsID(Int(0)), Int(1)));
      tButtons: Value := ButtonsJson(Int(0));
      tMessages:
        begin
          Value := ListJson(Messages);
          if Flag(0) then Messages.Clear;
        end;
      tCarUpdateInterval: Value := CarUpdateInterval;
      tRunLog: Value := ListJson(FLog);
      tWait: Self.Wait(Int(0));
      tFastClock: StartFastClock;
      tPrint: Self.Line(Exact(0));
      tSetting: if Text(0) = '' then FConstants.Clear else FConstants.Values[Text(0)] := Exact(1);
      tInclude: Self.Include(Text(0));
      tReadFile: Value := FileText(Text(0));
      tListFiles: Value := FilesJson(Text(0));
      tFullPath: Value := LfsToText(ExpandFileName(LfsFromText(Text(0))));
      tParam: Value := Param;
      tChecked:
        begin
          Checked(Exact(0), Flag(1), Exact(2));
          Value := Flag(1);
        end;
    end;
end;

end.
