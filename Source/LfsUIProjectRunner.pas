unit LfsUIProjectRunner;

{$INCLUDE .\LfsDefines.inc}

// TLfsUIProjectRunner: runs the screens of a TLfsUIProject (Project) in LFS with the project's script
// (TLfsUIProject.Script, JavaScript run by quickjs-ng through LfsJs: LfsJs.dll beside the program),
// and tells every event of the run as a line (OnLog; the script's own also to OnScriptLog). It is
// the project's hook (TLfsUIProjectHook): it takes part in what they do ahead of their events,
// which stay the program's. Connect connects the InSim of the project's TLfsUI (as it is set up: address or
// flags); the script loads when the project connects (IS_VER, whoever activated the
// InSim: Connect or the form's Active) and runs until the InSim disconnects.
//
// The script, in JavaScript, by its conventions (its main code runs when it loads; names are case
// sensitive; the functions it calls are camelCase, the events it handles on + PascalCase). A ucid
// is a connection's session, as LfsUIProject numbers them: with AF_ISF_LOCAL this computer's
// connection is 0 whatever LFS calls it, and a connection the program cannot reach is -1, which
// the functions taking a ucid ignore (driverUCID and onPlayerJoin give the same numbers):
// - Functions the actions name (onclick, ontype), as a program names its published methods:
//     function pingClick(ucid, clickId, cflags, text) { ... }
//   cflags for a click (text empty), text for a text typed (cflags 0).
// - Events, each optional: ScriptEvents (names, parameters) and ScriptEventHelp (what each is), in the
//   implementation; LfsUIScriptTemplate writes them all into a new project's script. The race events have a plid
//   (a player in the race; times in ms, speeds in m/s and km/h, places in metres); onContact, onObjectHit,
//   onHotlapViolation and onCarUpdate come when the InSim's Flags ask for them (AF_ISF_CON, AF_ISF_OBH,
//   AF_ISF_HLV, AF_ISF_MCI); onPlayerJoin's inRace is set for a car in the race already (LFS's answer when the
//   program connects), not joining now.
// - What it can call (ucid 255: every session, for show, hide, closeMenus and sendMessage):
//     log(text); getValue(ucid, name), setValue(ucid, name, value): a session's values;
//     getGlobal(name), setGlobal(name, value): every session's (the project's Values);
//     show(ucid, screen), hide(ucid, screen), back(ucid), closeMenus(ucid), showing(ucid, screen);
//     userName(ucid), playerName(ucid); sendMessage(ucid, text): a message on the connection's
//     screen (a local program: on this computer's, when the connection is this computer's);
//     saveData(name, text), loadData(name): text kept between runs, a file <name>.json in the
//     folder <project>.data beside the project's file (name: letters, digits, _ and -;
//     loadData gives '' for none);
//     dbQuery(sql, ...values), dbExec(sql, ...values): the program's SQLite database, Database
//     (shared; on the project's data.db in <project>.data, made when first used, when it names no
//     file; without one they throw): the SQL's statements run one after the other, the values
//     bound to their ? in order (null, booleans as 0 / 1, numbers, strings; an array or object as
//     its JSON);
//     dbQueryFile(file, sql, ...values): dbQuery on another SQLite file of the data folder, which is only read;
//     dbQuery gives the rows, an array of objects ({column: value, ...}), dbExec the number of rows
//     inserted, updated or deleted; an SQL error is thrown (the statements before it are done;
//     BEGIN ... COMMIT for all or none; a transaction left open is rolled back when the script
//     unloads); the SQL reaches no other file (doRestricted);
//     sendCommand(text): an LFS command, as typed (/spec, /p_dt...: on a host, with its
//     rights); from the race (Race, the program's; without one they throw): driverName(plid),
//     driverUCID(plid), carModel(plid), racePosition(plid), lapNumber(plid), speedKmh(plid),
//     trackName() ('' or 0 for a player not in the race), trackPath(), trackPosition(x, y); formatDateTime(format):
//     the time now as Delphi formats it ('hh:nn:ss'); and JavaScript's own objects (Date, Math, JSON, strings).
//   setTimeout(run, ms, ...args), setInterval, clearTimeout, clearInterval: as in a browser, by LfsClock.
//   setCarUpdateInterval(ms): the car updates every ms ms (10 to 8000, in tens; 0: the program's
//   own again, as when the script unloads). An array or a plain object given to any of them comes as its JSON text
//   (log({a: 1}) writes {"a":1}).
// Its global variables keep their values while it runs. A call running longer than a second is
// stopped (an endless loop) with an error in the log.
//
// Debugger (TLfsJsDebugger) debugs the script. The events for the script that come while it is paused wait and run
// when it goes on, and so do setTimeout's functions; onTimer's ticks, onGauges, onPhysics and onPacket are dropped,
// onPlaceholder and onCommand not called (their answer is needed at once). Unloading or loading the script again while
// paused stops it first.

interface

uses
  SysUtils, Classes, Contnrs, Variants, Math, InSim, LfsTypes, LfsClock, LfsInSim, LfsUI, LfsUIProject,
  LfsRace, LfsTrack, LfsJs, LfsJsDebugger, LfsSqlite, LfsSocket, LfsOut, LfsOutGauge, LfsOutSim, LfsUISettings,
  LfsUIObjects, LfsUIDrawing, LfsWeb;

const
  LfsUIRunCommand = 'run'; // /i run, the runners' own command

type

  // The server LFS is on (IS_ISM, asked for with InSim.Host only): none known (single player), another computer's, its own
  TLfsUIServer = (svNone, svGuest, svHost);

  TLfsUIProjectRunner = class;

  TLfsUIToldEvent = procedure(const Name: string; const Json: TLfsUtf8) of object;

  // A setTimeout or setInterval of the script that waits, by its number there
  TLfsUIScriptTimer = class
    Id: Integer;
    Due: Double; // LfsClockTicks
    Every: Double; // ms, 0: once
  end;

  // How projects that run at once work together: the messages they tell each other (tellProjects) and the values they
  // share (setShared, getShared). A runner has one of its own, so a project alone runs the same; runners given the same
  // one (TLfsUIProjectRunner.Shared) hear of each other.
  // - The others are told at the next tick of the clock, when the script's call has ended: no script runs inside
  //   another's, and two that answer each other for ever do not stop the program.
  // - A value belongs to the project that set it last, and goes as that one ends. Json null: none.
  // - A player has one menu open: another project's closes as one is shown.
  // - An AI car is driven by the first project that does so, until it ends, lets go of it or a race starts.
  // - The camera and the start lights, which there are once: a script that ends gives them back to LFS, unless another
  //   one has them since.
  // - What the scripts draw (draw) is seen in one window over LFS, there while one of them draws.
  TLfsUIShared = class
  private
    FRunners: TList;
    FValues, FNews: TObjectList; // of TSharedItem: the values, and what the others are not told yet
    FTimer: TLfsTimer;
    FOnTold: TLfsUIToldEvent;
    FFreeCamera: boolean; // a script put the camera somewhere itself (setCamera)
    FCameraBy: TLfsUIProjectRunner; // ... which
    FLightsBy: TLfsUIProjectRunner; // whose script switched start lights last (setLights)
    FAiDrivers: array[Byte] of TLfsUIProjectRunner; // whose script drives the AI car (aiControl), nil for none
    FOverlay: TLfsUIDrawingsOverlay; // nil until a script draws over an LFS on this computer
    procedure LetGo(Runner: TLfsUIProjectRunner; PLID: Integer = -1);
    function OthersHave(Runner: TLfsUIProjectRunner; PLID: Byte): boolean;
    procedure MenuShown(Runner: TLfsUIProjectRunner; UCID: Byte);
    procedure DrawingsChanged;
    function TellsOverlay(Runner: TLfsUIProjectRunner): boolean;
    function IndexOf(const Name: string): Integer;
    procedure Add(List: TObjectList; From: TLfsUIProjectRunner; const Project, Name: string; const Json: TLfsUtf8;
      IsValue: boolean);
    procedure DropValues(Runner: TLfsUIProjectRunner);
    procedure Tick(Sender: TObject);
  public
    constructor Create;
    destructor Destroy; override;
    // From nil: a project that is none of the runners (a test's)
    procedure Tell(From: TLfsUIProjectRunner; const Project, Name: string; const Json: TLfsUtf8);
    procedure SetValue(From: TLfsUIProjectRunner; const Project, Name: string; const Json: TLfsUtf8);
    function Value(const Name: string): TLfsUtf8;
    // The others told at once
    procedure Deliver;
    // No values and nothing to tell
    procedure Clear;
    // /i run move, typed by UCID, Text what stands behind /i run (false: something else): the player at this computer
    // begins to move the drawings with the mouse, or ends it. Answer is for the one who typed it
    function MoveCommand(const Text: string; UCID: Byte; out Answer: string): boolean;
    // What a project of the runners tells
    property OnTold: TLfsUIToldEvent read FOnTold write FOnTold;
  end;

  TLfsUIProjectRunner = class(TLfsUIProjectHook)
  private
    FShared, FOwnShared: TLfsUIShared;
    FExec: TLfsJs; // the script loaded, nil for none
    FDatabase: TLfsDatabase; // linked: the program's
    FDataPath: string;
    FDatabaseFile: string; // the project's data.db the runner gave the database last ('' for none)
    FCarIntervalSet: boolean; // the script set the car updates' interval: the InSim's own is sent back when it unloads
    FPlayers: set of Byte; // the PLIDs the script was told of (onPlayerJoin), while they are in the race
    FCars: array[Byte] of IS_NPL; // of FPlayers, as LFS told them last
    FRacing: boolean; // a race runs, not the race setup screen (LFS tells it)
    FWaiting: set of Byte; // those of FPlayers that joined while none runs, until one starts
    FCarFlags: array[Byte] of Byte; // the CCI_ bits the script was told of (onCarFlag)
    FAiTaken: set of Byte; // the PLIDs of the AI cars the script drives or is told of, until the next race start
    FAiRefused: set of Byte; // ... of those another project drives, told once
    FLfsVersion: string; // LFS's, as it told it: 0.8D
    FMissingTold: string; // what it has not, of what the script uses (Has)
    FObjects: array of record // the script put into the layout (placeObject), taken away as it unloads
      Number: Integer;
      Info: ObjectInfo;
    end;
    FObjectNumber: Integer; // the last one given
    FPutting: array of ObjectInfo; // to send when the script's call ends, all with FPutAction
    FPutAction: Byte;
    FDrawings: TLfsUIDrawings; // the script's (draw)
    FDrew: boolean; // it drew since it was loaded: the window over LFS stays until it ends
    FWeb: TLfsWeb; // the script's requests (webRequest), nil before the first one
    FWebHosts: TStringList; // the addresses it names, <host>=true for one that is allowed
    FServer: TLfsUIServer;
    FAdminsAsked: boolean; // the script asked who is an admin: LFS is asked again every AdminSeconds
    FAdminTicks: Integer; // seconds since it was
    FTimer: TLfsTimer; // the script's Timer, every second while it is loaded
    FScriptTimers: TObjectList; // of TLfsUIScriptTimer, the next one first
    FDueTimer: TLfsTimer; // until the first of them is due
    FTrackTold: string; // the track the script was told of (onTrack)
    FLink: TLfsUILink; // follows the InSim of the project's TLfsUI: connection and race packets
    FRace: TLfsRace; // linked: the form's
    FOutGauge: TLfsOutGauge; // linked: the form's, on while a script with onGauges runs
    FOutSim: TLfsOutSim; // ... onPhysics
    FOnLog: TLfsLogEvent;
    FOnScriptLog: TLfsLogEvent;
    FOnSent: TLfsUIToldEvent;
    FOnWebRequest: TLfsUIToldEvent;
    FOnChange: TNotifyEvent;
    FDebugger: TLfsJsDebugger;
    FCallDepth: Integer; // the script's calls running (a paused one among them)
    FPendingUnload: boolean; // asked while a call ran: done when it ended
    FPendingReload: boolean;
    FLoadedScript: string; // the text LoadScript took last
    FScriptTaken: boolean; // it did, and it is not unloaded
    FQueue: TList; // the events given while paused (TQueuedCall), run when it continues
    procedure DebuggerLog(Sender: TObject; const Text: string; Kind: TLfsLogKind);
    procedure AfterCalls;
    procedure ClearQueue;
    function Deferred(var Pending: boolean): boolean;
    function InSim: TLfsInSim;
    procedure LinkInSim;
    procedure PacketReceived(const Packet);
    procedure Told(Sender: TObject; const Text: string; Kind: TLfsLogKind);
    procedure ServerKnown(const Packet: IS_ISM);
    procedure JoinRequested(const Car: IS_NPL);
    procedure RacePacket(const Packet);
    procedure SetShared(const Value: TLfsUIShared);
    procedure Heard(News: TObject);
    function Title: string;
    procedure SetRace(const Value: TLfsRace);
    function ScriptRace: TLfsRace;
    // The script has a function of the name
    function HasEvent(const Name: string): boolean;
    procedure TellPacket(const Packet);
    function RacePlayer(PLID: Byte; out Player: PLfsPlayer): boolean;
    procedure FlagsChanged(PLID, Info: Byte);
    procedure Changed(Sender: TObject = nil);
    procedure Log(const Text: string; Script: boolean = false; Kind: TLfsLogKind = lkPlain);
    procedure LoadScript;
    procedure UnloadScript;
    procedure ScriptFailed(const Where: string);
    procedure TimerTick(Sender: TObject);
    procedure StartScriptTimer(Id: Integer; const Ms: Double; Again: boolean);
    procedure AddScriptTimer(Timer: TLfsUIScriptTimer; const Due: Double);
    procedure StopScriptTimer(Id: Integer);
    procedure WaitForScriptTimers;
    procedure ScriptTimersDue(Sender: TObject);
    procedure TellTrack(const Track: string);
    procedure PlayerLeft(PLID: Byte);
    function Call(const Name: string; const Params: array of Variant; out Value: Variant): boolean;
    // What the longer ones of HostFunctions do (HostCall)
    procedure ScriptSendMessage(UCID: Byte; const Text: string);
    function DataFolder(Make: boolean = false): string;
    function DataFile(const Name: string; Make: boolean = false): string;
    function ScriptAsSet: string;
    procedure ScriptSaveData(const Name: string; const Text: TLfsUtf8);
    procedure SetDatabase(const Value: TLfsDatabase);
    procedure SetOutGauge(const Value: TLfsOutGauge);
    procedure SetOutSim(const Value: TLfsOutSim);
    procedure OpenOuts;
    procedure CloseOuts;
    procedure PhysicsReceived(Sender: TObject; const Data);
    procedure ScriptAiControl(PLID: Byte; const Args: array of Variant);
    procedure TakeAiCar(PLID: Byte; const Inputs: array of AIInputVal);
    procedure DriveAiCar(PLID: Byte; const Inputs: array of AIInputVal);
    procedure ReleaseAiCars;
    function AiCar(PLID: Byte): boolean;
    function Has(const Since, What, Functions: string): boolean;
    procedure ScriptViewCar(PLID: Byte; const Args: array of Variant);
    procedure ScriptSetCamera(const Args: array of Variant);
    procedure ScriptSetLights(const Args: array of Variant);
    procedure ScriptSendPacket(const Kind, Data: string);
    procedure ScriptWebRequest(const Name: string; const Url, Body: WideString; const Args: array of Variant);
    procedure WebAnswered(Sender: TObject; const Name: string; Status: Integer; const Text: WideString);
    procedure CarCamera(PLID: Byte = VIEW_ANOTHER; View: Byte = VIEW_ANOTHER);
    procedure ScriptMoveCar(PLID: Byte; const Args: array of Variant);
    function ScriptPlaceObject(const Args: array of Variant): Integer;
    function ScriptLoadLayout(const Name: string): Variant;
    function ScriptQueryFile(const FileName: string; const SQL: WideString; const Values: array of Variant): Variant;
    function HasDataFolder: boolean;
    function DataName: string;
    function GivenFolder: string;
    procedure ScriptRemoveObject(const Args: array of Variant);
    procedure PutObject(Action: Byte; const Info: ObjectInfo);
    procedure SendPutting;
    function ObjectHit(const Packet: IS_OBH): Variant;
    procedure DrawingProblem(const Text: string);
    procedure ScriptDraw(const Name: string; X, Y: Double; const Shapes: string; const Json: TLfsUtf8);
    procedure GaugesReceived(Sender: TObject; const Data);
    procedure ScriptSetCarUpdateInterval(Ms: Integer);
  protected
    procedure Loaded; override;
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    // The project's hook: the script's events, and the log. The script loads when the project
    // connects, whoever activated its InSim (Connect, or the form's Active), and unloads when it has
    // disconnected, after the sessions ended (their onSessionEnd).
    procedure ProjectConnected; override;
    procedure ProjectDisconnected; override;
    procedure SessionStart(Session: TLfsUISession); override;
    procedure SessionEnd(Session: TLfsUISession); override;
    procedure Renamed(UCID: Integer; const Name, OldName: string); override;
    procedure ScreenShown(Session: TLfsUISession; Screen: TLfsUIScreen; Shown: boolean); override;
    procedure Pressed(Session: TLfsUISession; Button: TLfsButton; IsType: boolean; CFlags: Byte;
      const Text: string); override;
    procedure Command(Session: TLfsUISession; const Command, Params: string;
      var Handled: boolean); override;
    procedure Placeholder(Session: TLfsUISession; const Name: string; var Value: string;
      var Found: boolean); override;
    function TakesMethods: boolean; override;
    function Method(Session: TLfsUISession; Button: TLfsButton; const Name: string; CFlags: Byte;
      const Text: string): boolean; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    // The InSim of Project.LfsUI connected (the script loads as it connects); true when connected
    function Connect: boolean;
    procedure Disconnect;
    function Connected: boolean;
    // What the script needs of LFS beside the InSim's Flags (TLfsInSimSubscriber.NeededFlags)
    function NeededFlags: TLfsInSimISIFlags;
    // The project's screens, values and script read from FileName, and while connected the run loaded with them again;
    // false when the file is not there or could not be read (logged). FileName is no const: it can be the project's
    // own, which loading clears
    function OpenProject(FileName: string): boolean;
    // After the project changed (opened again, its script edited): while connected the script is
    // loaded again and every session is shown the AutoShow screens again
    procedure Reload;
    // A script is loaded and runs
    function Running: boolean;
    // The project's script is another than the one the run loaded last (compiled or not); not before LFS answered,
    // when none is loaded yet
    function ScriptChanged: boolean;
    // The script's debugger, not Enabled at first; its pauses are in the log
    property Debugger: TLfsJsDebugger read FDebugger;
    // The functions a script can call given to Engine, for another script than the project's (a test's): its OnHost
    // passes the calls of their ids, 0 to Result - 1, on to HostCall
    function AddFunctions(Engine: TLfsJs): Integer;
    procedure HostCall(Sender: TObject; Id: Integer; const Args: array of Variant; var Value: Variant);
    // What the script draws now
    property Drawings: TLfsUIDrawings read FDrawings;
    // A packet the script sent (sendPacket): its name and its bytes, a JSON array
    property OnSent: TLfsUIToldEvent read FOnSent write FOnSent;
    // Set (by a test) it gets the script's requests to the web, and none is sent: the request's name and { url, method,
    // headers, body }, for WebAnswer to answer
    property OnWebRequest: TLfsUIToldEvent read FOnWebRequest write FOnWebRequest;
    procedure WebAnswer(const Name: string; Status: Integer; const Text: WideString);
    // Where the project's script meets those of other projects; nil: one of its own again
    property Shared: TLfsUIShared read FShared write SetShared;
    // The folder of the script's data (saveData, data.db) instead of the server's in <project>.data beside the project's
    // file; '' for that one
    property DataPath: string read FDataPath write FDataPath;
    // The database of the script's dbQuery and dbExec, opened: Database, on the project's data.db
    // (in the folder of its data) when its FileName is empty or the one this gave it last (it follows
    // the project); an exception without one
    function ScriptDatabase: TLfsDatabase;
  published
    property Project;
    // The race the script asks about (DriverName, RacePosition...): a TLfsRace of the form on the
    // same InSim, shared (a map's); without one the race functions throw in the script
    property Race: TLfsRace read FRace write SetRace;
    // The database of the script's dbQuery and dbExec: a TLfsDatabase of the form, shared with the
    // program (the script's SQL restricted all the same), on the project's data.db when its
    // FileName is empty; without one the script has no database (dbQuery and dbExec throw)
    property Database: TLfsDatabase read FDatabase write SetDatabase;
    // The gauges of the script's onGauges: a TLfsOutGauge of the form, activated only while a script that has
    // onGauges runs (LFS's settings used as the InSim uses them); its OnPacket stays the form's. Without one
    // onGauges never comes
    property OutGauge: TLfsOutGauge read FOutGauge write SetOutGauge;
    // The same for the script's onPhysics: a TLfsOutSim of the form
    property OutSim: TLfsOutSim read FOutSim write SetOutSim;
    // A line for every event of the run: connecting, the sessions, the screens shown and hidden,
    // the buttons clicked and the texts typed, commands, the script's lines and errors
    // (lkError: the script not loaded, an error in it, a pause on one)
    property OnLog: TLfsLogEvent read FOnLog write FOnLog;
    // The script's own lines of the log (after OnLog): its log() lines, loading it, its errors, the
    // pauses of the debugger, the calls it could not make
    property OnScriptLog: TLfsLogEvent read FOnScriptLog write FOnScriptLog;
    // Connected or disconnected, a script loaded or not, paused or going on
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
  end;

type
  TLfsUIRaceKind = (rkRace, rkQualifying, rkPractice);

const
  // How the script's events name LFS's values: the kinds of race of IS_RST
  LfsUIRaceKinds: array[TLfsUIRaceKind] of string = ('race', 'qualifying', 'practice');
  // IS_HLV's HLVC ('' for a value LFS does not send)
  LfsUIHotlapKinds: array[0..5] of string = ('ground', 'wall', '', '', 'speeding', 'outOfBounds');
  // IS_PLA's Fact (PITLANE_x)
  LfsUIPitLaneFacts: array[0..PITLANE_NUM - 1] of string = ('exit', 'enter', 'noPurpose', 'driveThrough', 'stopGo');
  // The tyre compounds (TYRE_x)
  LfsUITyreNames: array[0..TYRE_NUM - 1] of string = ('R1', 'R2', 'R3', 'R4', 'road super', 'road normal', 'hybrid',
    'knobbly');
  // CompCar's Info: bit i is CCI_ 1 shl i ('' for one that says nothing of the car)
  LfsUICarFlags: array[0..5] of string = ('blue', 'yellow', 'offTrack', 'retired', '', 'lagging');
  // OutGauge's lights (DL_x)
  LfsUILightNames: array[0..DL_NEUTRAL] of string = ('shift', 'fullBeam', 'handbrake', 'pitSpeed', 'tractionControl',
    'signalLeft', 'signalRight', 'signalAny', 'oil', 'battery', 'abs', 'engine', 'fogRear', 'fogFront', 'dipped',
    'fuel', 'sideLights', 'neutral');
  // The cameras of IS_SCC and IS_STA (VIEW_x)
  LfsUIViewNames: array[0..VIEW_MAX - 1] of string = ('follow', 'heli', 'tv', 'driver', 'custom');
  // The start lights of setLights: the track's and those of a layout; the bulbs of each, bit i is IS_OCO's Data's
  LfsUILightKinds: array[0..1] of string = ('main', 'layout');
  LfsUIBulbs: array[0..1, 0..3] of string = (('red1', 'red2', 'red3', 'green'), ('red', 'amber', '', 'green'));
  LfsUILayoutLights = 63; // the highest number a layout's lights have

type
  // How a value of an AI car's control is given: 0 to 1, -1 to 1, on or off, a number while held, one of Names, a gear
  // (-1 reverse, 0 neutral; none: the levers shift), none
  TLfsUIAiKind = (akPart, akSides, akSwitch, akHold, akNames, akGear, akAction);
  TLfsUIAiControl = record
    Name: string;
    Input: Byte; // CS_x
    Kind: TLfsUIAiKind;
    Names: string; // akNames: 'value=name', separated by commas
  end;

const
  // CS_GEAR's value that leaves the gears to the levers
  LfsAiSequential = 255;
  LfsUIAiControls: array[0..20] of TLfsUIAiControl = (
    (Name: 'steer'; Input: CS_MSX; Kind: akSides), (Name: 'throttle'; Input: CS_THROTTLE; Kind: akPart),
    (Name: 'brake'; Input: CS_BRAKE; Kind: akPart), (Name: 'clutch'; Input: CS_CLUTCH; Kind: akPart),
    (Name: 'handbrake'; Input: CS_HANDBRAKE; Kind: akPart), (Name: 'shiftUp'; Input: CS_CHUP; Kind: akHold),
    (Name: 'shiftDown'; Input: CS_CHDN; Kind: akHold), (Name: 'ignition'; Input: CS_IGNITION; Kind: akSwitch),
    (Name: 'extraLight'; Input: CS_EXTRALIGHT; Kind: akSwitch),
    (Name: 'gear'; Input: CS_GEAR; Kind: akGear),
    (Name: 'headlights'; Input: CS_HEADLIGHTS; Kind: akNames; Names: '1=off,2=side,3=low,4=high'),
    (Name: 'siren'; Input: CS_SIREN; Kind: akHold), (Name: 'horn'; Input: CS_HORN; Kind: akHold),
    (Name: 'flash'; Input: CS_FLASH; Kind: akHold),
    (Name: 'indicators'; Input: CS_INDICATORS; Kind: akNames; Names: '1=off,2=left,3=right,4=hazard'),
    (Name: 'pitSpeed'; Input: CS_PITSPEED; Kind: akSwitch),
    (Name: 'noTractionControl'; Input: CS_TCDISABLE; Kind: akSwitch),
    (Name: 'fogRear'; Input: CS_FOGREAR; Kind: akSwitch), (Name: 'fogFront'; Input: CS_FOGFRONT; Kind: akSwitch),
    (Name: 'reset'; Input: CS_RESET_INPUTS; Kind: akAction), (Name: 'stop'; Input: CS_STOP_CONTROL; Kind: akAction));

// The bytes of a packet as a script has them, a JSON array ('[0,0,1]'), 0 behind them; how many. An exception of
// Caller's for one that is no byte
function LfsUIPacketBytes(const Json, Caller: string; out Packet: TLfsBuffer): Integer;
// The control of LfsUIAiControls named Name; an exception of Caller's without one
function LfsUIAiControlIndex(const Name, Caller: string): Integer;
// InSim connected; where to, when that is not this computer's LFS, and what to look at when nothing answers go to Told
function LfsUIConnect(InSim: TLfsInSim; Told: TLfsLogEvent): boolean;
// 'Connected to LFS S3 0.8D', as LFS answered
function LfsUIConnectedText(const Version: IS_VER): string;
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
// A new project's script: every event, each with its comment (ScriptEventHelp) and a line it logs when it comes
// (commented out for those that come many times a second), an example where one is (ScriptEventExamples: onCommand
// answering !hello and showing About for !about, onPlaceholder {player}, onTimer the Hud screen's clock), sayHello
// (the Main screen's button, LfsUIProjectTemplate), what it gives back where it gives something; one line per
// statement, however long: a formatter lays it out in its style (LfsUI Studio's File > New formats it)
function LfsUIScriptTemplate: string;
// A new project (a .lfsproj's text, for TLfsUIProject.LoadFromXML): the Main menu (!menu or /i menu: a greeting
// by the {player} placeholder, a Say hello button calling the script's sayHello, Close), the About menu (no command
// of its own: the script's onCommand shows it for !about), the Hud overlay (shown at start, a clock onTimer sets),
// LfsUIScriptTemplate and a test of them all, laid out as the formatter does by default
function LfsUIProjectTemplate: string;

implementation

type
  // The functions the script can call (their id in the engine)
  THostId = (hLog, hGetValue, hSetValue, hGetGlobal, hSetGlobal, hShow, hHide, hBack, hCloseMenus,
    hShowing, hUserName, hPlayerName, hIsAdmin, hSendMessage, hSendCommand, hDriverName, hDriverUCID,
    hCarModel, hCarDetails, hRacePosition, hLapNumber, hSpeedKmh, hTrackName, hTrackPath, hTrackPosition,
    hFormatDateTime, hSetTimeout, hSetInterval, hClearTimeout, hClearInterval, hSaveData, hLoadData,
    hDbQuery, hDbExec, hDbQueryFile, hSetCarUpdateInterval, hAiControl, hAiHelp, hSetAiInfoInterval, hIsHost,
    hViewCar, hViewedCar, hSetCamera, hMoveCar, hSetLights, hTellProjects, hSetShared, hGetShared,
    hSendPacket, hPlaceObject, hRemoveObject, hLoadLayout, hDraw, hRemoveDrawing, hPlayerLanguage,
    hWebRequest);

  // The events the script can have
  TScriptEvent = (seSessionStart, seSessionEnd, sePlayerRename, seCommand, seChat, sePlaceholder, seTimer, seTrack,
    seJoinRequest, sePlayerJoin, sePlayerLeave, seRaceStart, seLap, seSplit, sePit, sePitEnd, sePitLane, sePenalty,
    seContact, seObjectHit, seHotlapViolation, seCarReset, seFinish, seResult, seRaceEnd, seCarFlag, seCarUpdate,
    seGauges, sePhysics, seAiInfo, seSetup, seProjectMessage, seShared, seWebAnswer, sePacket);

  TVariants = array of Variant;
  TLfsAiInputs = array of AIInputVal;

  // A function's name in the script and its parameters ('a, b')
  TScriptFunction = record
    Name: string;
    Params: string;
  end;

const
  HostFunctions: array[THostId] of TScriptFunction = (
    (Name: 'log'; Params: 'text'), (Name: 'getValue'; Params: 'ucid, name'),
    (Name: 'setValue'; Params: 'ucid, name, value'), (Name: 'getGlobal'; Params: 'name'),
    (Name: 'setGlobal'; Params: 'name, value'), (Name: 'show'; Params: 'ucid, screen'),
    (Name: 'hide'; Params: 'ucid, screen'), (Name: 'back'; Params: 'ucid'),
    (Name: 'closeMenus'; Params: 'ucid'), (Name: 'showing'; Params: 'ucid, screen'),
    (Name: 'userName'; Params: 'ucid'), (Name: 'playerName'; Params: 'ucid'),
    (Name: 'isAdmin'; Params: 'ucid'),
    (Name: 'sendMessage'; Params: 'ucid, text'), (Name: 'sendCommand'; Params: 'text'),
    (Name: 'driverName'; Params: 'plid'), (Name: 'driverUCID'; Params: 'plid'),
    (Name: 'carModel'; Params: 'plid'), (Name: 'carDetails'; Params: 'plid'), (Name: 'racePosition'; Params: 'plid'),
    (Name: 'lapNumber'; Params: 'plid'), (Name: 'speedKmh'; Params: 'plid'),
    (Name: 'trackName'; Params: ''), (Name: 'trackPath'; Params: ''), (Name: 'trackPosition'; Params: 'x, y'),
    (Name: 'formatDateTime'; Params: 'format'),
    (Name: 'setTimeout'; Params: 'run, ms, ...args'), (Name: 'setInterval'; Params: 'run, ms, ...args'),
    (Name: 'clearTimeout'; Params: 'id'), (Name: 'clearInterval'; Params: 'id'),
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
    (Name: 'sendPacket'; Params: 'type, data'), (Name: 'placeObject'; Params: 'kind, x, y, ...heading'),
    (Name: 'removeObject'; Params: '...number'), (Name: 'loadLayout'; Params: 'name'),
    (Name: 'draw'; Params: 'name, x, y, shapes'), (Name: 'removeDrawing'; Params: '...name'),
    (Name: 'playerLanguage'; Params: 'ucid'), (Name: 'webRequest'; Params: 'name, url, ...body'));

  // What each function does, for an editor's tips: short lines, split by #10
  HostHelp: array[THostId] of string = (
    'A line in the log',
    'A connection''s value ("" for none), always a text',
    'A connection''s value, shown by its {name} in the screens',
    'The project''s value, the same for every connection',
    'The project''s value set, for every connection',
    'Shows a screen; a menu goes on the back history (ucid 255: to everyone)',
    'Closes a screen',
    'The menu before the one shown; none: closes it',
    'Closes every menu; the overlays stay',
    'Whether the screen is shown to the connection',
    'The LFS user name ("" in single player, and for ucid -1)',
    'The player name, with its colour codes',
    'Whether the connection is an admin of the server',
    'A message on the player''s screen, up to 127 bytes (ucid 255: to everyone)',
    'An LFS command as typed, up to 63 bytes: "/spec user"',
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
    'The function of setTimeout is not run any more; a number that is none is no error',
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
    'Any packet LFS takes, by its name in LFS''s InSim.txt without ISP_: its bytes as onPacket'#10 +
      'has them, an array; the first two, size and type, are filled in',
    'Puts an object on the track: "cone", "tyres3" ..., metres, heading in degrees, then'#10 +
      '{ color, z }. Gives its number for removeObject',
    'Takes an object away that placeObject put, by its number; without one all of them',
    'The objects of a layout saved in LFS, "BL1_chicane", null for none: { kind, color, x, y,'#10 +
      'heading, z } each, for placeObject(o.kind, o.x, o.y, o.heading, o)',
    'Draws over LFS, for the player at this computer; x and y as a button''s, the shapes in'#10 +
      '1/200 of the screen''s height: [{ shape: "line", points: [0, 0, 20, 5], color: "red" }]',
    'Takes a drawing away by its name; without one all of them',
    'The language of a player''s LFS in host mode, "en", "de", "el"...; "" until LFS has told it,'#10 +
      'just after they came, and without host mode',
    'Calls an https address, webRequest(name, url, body, method, headers); its answer comes as'#10 +
      'onWebAnswer. Only one the script names (const WEB_X = false; // web: discord.com) and'#10 +
      'whoever runs the project allowed in its settings');

  // setTimeout and the like for a script, over the host functions of the same names, which only know the numbers of
  // the timers and when they are due: a function cannot leave the engine. ScriptTimerFunction runs the one of a number
  ScriptTimerFunction = '__timerDue';
  ScriptTimersCode =
    '(() => {'#10 +
    '  const { setTimeout: start, clearTimeout: stop } = globalThis;'#10 +
    '  const timers = new Map();'#10 +
    '  let last = 0;'#10 +
    '  const starter = (name, again) => (run, ms, ...args) => {'#10 +
    '    if (typeof run !== "function") throw new TypeError(`${name} takes a function and the ms`);'#10 +
    '    start(last + 1, Math.min(Math.max(Number(ms) || 0, 0), 2 ** 31), again);'#10 +
    '    timers.set(++last, { run, args, again });'#10 +
    '    return last;'#10 +
    '  };'#10 +
    '  const clear = (id) => {'#10 +
    '    if (timers.delete(id)) stop(id);'#10 +
    '  };'#10 +
    '  globalThis.setTimeout = starter("setTimeout", false);'#10 +
    '  globalThis.setInterval = starter("setInterval", true);'#10 +
    '  globalThis.clearTimeout = globalThis.clearInterval = clear;'#10 +
    '  globalThis.' + ScriptTimerFunction + ' = (id) => {'#10 +
    '    const { run, args, again } = timers.get(id);'#10 +
    '    if (!again) timers.delete(id);'#10 +
    '    run(...args);'#10 +
    '  };'#10 +
    '})();';

  AdminSeconds = 5;
  // Drawings are seen in the game, while LFS shows its own display (Shift+F) and buttons
  DrawnWhile = ISS_GAME or ISS_SHOW_2D or ISS_VISIBLE;

  ScriptEvents: array[TScriptEvent] of TScriptFunction = (
    (Name: 'onSessionStart'; Params: 'ucid'), (Name: 'onSessionEnd'; Params: 'ucid'),
    (Name: 'onPlayerRename'; Params: 'ucid, name, oldName'),
    (Name: 'onCommand'; Params: 'ucid, name, params'), (Name: 'onChat'; Params: 'ucid, plid, name, text'),
    (Name: 'onPlaceholder'; Params: 'ucid, name'),
    (Name: 'onTimer'; Params: ''), (Name: 'onTrack'; Params: 'track'),
    (Name: 'onJoinRequest'; Params: 'ucid, name, car, data'),
    (Name: 'onPlayerJoin'; Params: 'plid, ucid, name, car, inRace, ai'),
    (Name: 'onPlayerLeave'; Params: 'plid'), (Name: 'onRaceStart'; Params: 'kind, laps, minutes, cars'),
    (Name: 'onLap'; Params: 'plid, lapTime, totalTime, lapsDone, fuel'),
    (Name: 'onSplit'; Params: 'plid, split, splitTime, totalTime, fuel'),
    (Name: 'onPit'; Params: 'plid, lapsDone, stops, fuelAdded, tyres'),
    (Name: 'onPitEnd'; Params: 'plid, stopTime'), (Name: 'onPitLane'; Params: 'plid, what'),
    (Name: 'onPenalty'; Params: 'plid, oldPenalty, newPenalty, reason'),
    (Name: 'onContact'; Params: 'plid1, plid2, closingSpeed, approach1, approach2'),
    (Name: 'onObjectHit'; Params: 'plid, closingSpeed, x, y, object'),
    (Name: 'onHotlapViolation'; Params: 'plid, kind, speed, x, y'), (Name: 'onCarReset'; Params: 'plid'),
    (Name: 'onFinish'; Params: 'plid, raceTime, bestLap, lapsDone, stops'),
    (Name: 'onResult'; Params: 'plid, name, car, position, raceTime, bestLap, lapsDone, penaltySeconds, disqualified'),
    (Name: 'onRaceEnd'; Params: ''), (Name: 'onCarFlag'; Params: 'plid, flag, raised'),
    (Name: 'onCarUpdate'; Params: 'plid, position, lap, speed, x, y, heading, direction, node'),
    (Name: 'onGauges'; Params: 'plid, gear, speed, rpm, throttle, brake, clutch, fuel, lights'),
    (Name: 'onPhysics'; Params: 'data'),
    (Name: 'onAiInfo'; Params: 'plid, gear, speed, rpm, x, y, heading, direction, lights, data'),
    (Name: 'onSetup'; Params: 'plid, car, fuel, setup'),
    (Name: 'onProjectMessage'; Params: 'project, name, data'), (Name: 'onShared'; Params: 'project, name, value'),
    (Name: 'onWebAnswer'; Params: 'name, status, text'), (Name: 'onPacket'; Params: 'type, data'));

  // What each event is: its comment in a new project's script (LfsUIScriptTemplate), lines split by #10
  ScriptEventHelp: array[TScriptEvent] of string = (
    'A connection''s session started (ucid: its session; this computer''s is 0)',
    'A connection''s session ended: it left, or the program disconnected',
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
      'left and right, front left and right, "" for one not changed)',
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
    'A car was reset',
    'A car crossed the finish line at the end (times in ms), the result not'#10 +
      'confirmed yet',
    'A result confirmed, of a race or qualifying (position 0: not in the table;'#10 +
      'plid 0: the driver has left; times in ms, penaltySeconds in raceTime already)',
    'The race ended: back to the race setup screen',
    'LFS raised a flag for a car, or took it back: "blue" (in the way of a car a'#10 +
      'lap ahead), "yellow" (slow or stopped in a dangerous place), "offTrack",'#10 +
      '"retired" or "lagging"',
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
  ScriptEventResults: array[TScriptEvent] of string = ('', '', '',
    'false; // true: handled', '', '""; // the value, "" for none', '', '', 'true; // false: kept out',
    '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '');

  // An example of what an event does, after its log line in the template ('' for none), lines split by #10
  ScriptEventExamples: array[TScriptEvent] of string = ('', '', '',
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
    '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '');

  // Events that come so often that a log line each time would fill the log: their demo line commented out
  NoisyEvents = [seTimer, seCarUpdate, seGauges, sePhysics, seAiInfo, sePacket];

  // The packets onPacket does not get: the car positions, up to 100 times a second in several packets each, and the
  // connection's end, which LFS does not send
  UntoldPackets = [ISP_NONE, ISP_NLP, ISP_MCI];

  PacketMax = 255 * 4; // bytes, by a packet's first one

  // The packets LFS takes (sendPacket) and their sizes in bytes. Each: those of an item, with their number in byte 3.
  // Without it one between Least and Most ends with a text or inputs, a multiple of 4. IS_ISI is the program's
  TakenPackets: array[0..25] of record
    Kind: Byte;
    Least, Most, Each: Integer;
  end = (
    (Kind: ISP_TINY; Least: SizeOf(IS_TINY); Most: SizeOf(IS_TINY); Each: 0),
    (Kind: ISP_SMALL; Least: SizeOf(IS_SMALL); Most: SizeOf(IS_SMALL); Each: 0),
    (Kind: ISP_SCH; Least: SizeOf(IS_SCH); Most: SizeOf(IS_SCH); Each: 0),
    (Kind: ISP_SFP; Least: SizeOf(IS_SFP); Most: SizeOf(IS_SFP); Each: 0),
    (Kind: ISP_SCC; Least: SizeOf(IS_SCC); Most: SizeOf(IS_SCC); Each: 0),
    (Kind: ISP_CPP; Least: SizeOf(IS_CPP); Most: SizeOf(IS_CPP); Each: 0),
    (Kind: ISP_MST; Least: SizeOf(IS_MST); Most: SizeOf(IS_MST); Each: 0),
    (Kind: ISP_MTC; Least: 12; Most: SizeOf(IS_MTC); Each: 0),
    (Kind: ISP_MOD; Least: SizeOf(IS_MOD); Most: SizeOf(IS_MOD); Each: 0),
    (Kind: ISP_REO; Least: SizeOf(IS_REO); Most: SizeOf(IS_REO); Each: 0),
    (Kind: ISP_MSX; Least: SizeOf(IS_MSX); Most: SizeOf(IS_MSX); Each: 0),
    (Kind: ISP_MSL; Least: SizeOf(IS_MSL); Most: SizeOf(IS_MSL); Each: 0),
    (Kind: ISP_BFN; Least: SizeOf(IS_BFN); Most: SizeOf(IS_BFN); Each: 0),
    (Kind: ISP_BTN; Least: SizeOf(IS_BTN); Most: SizeOf(IS_BTN) + 240; Each: 0),
    (Kind: ISP_RIP; Least: SizeOf(IS_RIP); Most: SizeOf(IS_RIP); Each: 0),
    (Kind: ISP_SSH; Least: SizeOf(IS_SSH); Most: SizeOf(IS_SSH); Each: 0),
    (Kind: ISP_PLC; Least: SizeOf(IS_PLC); Most: SizeOf(IS_PLC); Each: 0),
    (Kind: ISP_AXM; Least: 8; Most: SizeOf(IS_AXM); Each: SizeOf(ObjectInfo)),
    (Kind: ISP_HCP; Least: SizeOf(IS_HCP); Most: SizeOf(IS_HCP); Each: 0),
    (Kind: ISP_JRR; Least: SizeOf(IS_JRR); Most: SizeOf(IS_JRR); Each: 0),
    (Kind: ISP_OCO; Least: SizeOf(IS_OCO); Most: SizeOf(IS_OCO); Each: 0),
    (Kind: ISP_TTC; Least: SizeOf(IS_TTC); Most: SizeOf(IS_TTC); Each: 0),
    (Kind: ISP_MAL; Least: 8; Most: SizeOf(IS_MAL); Each: 4),
    (Kind: ISP_PLH; Least: 4; Most: SizeOf(IS_PLH); Each: SizeOf(PlayerHCap)),
    (Kind: ISP_IPB; Least: 8; Most: SizeOf(IS_IPB); Each: 4),
    (Kind: ISP_AIC; Least: 8; Most: SizeOf(IS_AIC); Each: 0));

// The number of parameters of 'a, b' a call needs: a rest parameter ('a, ...values') not counted
function ParamCount(const Params: string): Integer;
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

function Signature(const F: TScriptFunction): string;
begin
  Result := F.Name + '(' + F.Params + ')';
end;

procedure LfsUIScriptNames(Names: TStrings);
var
  Id: THostId;
begin
  for Id := Low(THostId) to High(THostId) do
    Names.Add(HostFunctions[Id].Name);
end;

procedure LfsUIScriptSignatures(Items: TStrings);
var
  Id: THostId;
  Event: TScriptEvent;
begin
  for Id := Low(THostId) to High(THostId) do
    Items.Add(Signature(HostFunctions[Id]));
  for Event := Low(TScriptEvent) to High(TScriptEvent) do
    Items.Add(Signature(ScriptEvents[Event]));
end;

procedure LfsUIScriptHelp(Items: TStrings);
var
  Id: THostId;
  Event: TScriptEvent;
begin
  for Id := Low(THostId) to High(THostId) do
    Items.Add(HostFunctions[Id].Name + '=' + HostHelp[Id]);
  for Event := Low(TScriptEvent) to High(TScriptEvent) do
    Items.Add(ScriptEvents[Event].Name + '=' + ScriptEventHelp[Event]);
end;

procedure LfsUIScriptEvents(Items: TStrings);
var
  Event: TScriptEvent;
begin
  for Event := Low(TScriptEvent) to High(TScriptEvent) do
    Items.Add(ScriptEvents[Event].Name);
end;

// The event's comment and the first line of its function
function EventHead(Event: TScriptEvent): string;
const
  NL = #13#10;
begin
  Result := '// ' + StringReplace(ScriptEventHelp[Event], #10, NL + '// ', [rfReplaceAll]) + NL +
    'function ' + Signature(ScriptEvents[Event]) + ' {' + NL;
end;

// The line that gives something back, '' for an event that does not
function EventResult(Event: TScriptEvent; const Indent: string): string;
begin
  Result := ScriptEventResults[Event];
  if Result <> '' then Result := Indent + 'return ' + Result + #13#10;
end;

function LfsUIEventCode(const Name, Indent: string): string;
var
  Event: TScriptEvent;
begin
  Result := '';
  for Event := Low(TScriptEvent) to High(TScriptEvent) do
    if ScriptEvents[Event].Name = Name then
      Result := EventHead(Event) + Indent + #13#10 + EventResult(Event, Indent) + '}'#13#10;
end;

function LfsUIScriptTemplate: string;
const
  NL = #13#10;
var
  Event: TScriptEvent;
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
    '// LfsJsApi.md, the script''s API. The project''s test (Test, on the tool bar' + NL +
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
    for Event := Low(TScriptEvent) to High(TScriptEvent) do
      begin
        Result := Result + NL + EventHead(Event);
        // The event's name and its arguments: `onLap: plid ${plid}, lapTime ${lapTime}`
        Params.CommaText := StringReplace(ScriptEvents[Event].Params, ' ', '', [rfReplaceAll]);
        if Params.Count = 0 then
          Line := '"' + ScriptEvents[Event].Name + '"'
        else
          begin
            Line := '`' + ScriptEvents[Event].Name + ':';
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
        if ScriptEventExamples[Event] <> '' then
          Result := Result + '  ' + StringReplace(ScriptEventExamples[Event], #10, NL + '  ', [rfReplaceAll]) + NL;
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
    '// does, without LFS (Run > Run test). What a test can call is in AGENT.md,' + NL +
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

type
  // An event for the script given while it was paused
  TQueuedCall = class
    Name: string;
    Params: array of Variant;
  end;

{ TLfsUIShared }

type
  TSharedItem = class
    From: TLfsUIProjectRunner; // only compared: it may be gone
    Project, Name: string;
    Json: TLfsUtf8;
    IsValue: boolean;
  end;

constructor TLfsUIShared.Create;
begin
  inherited;
  FRunners := TList.Create;
  FValues := TObjectList.Create;
  FNews := TObjectList.Create;
  FTimer := TLfsTimer.Create(nil);
  FTimer.Enabled := false;
  FTimer.Interval := 1;
  FTimer.OnTimer := Tick;
end;

destructor TLfsUIShared.Destroy;
begin
  FOverlay.Free;
  FTimer.Free;
  FNews.Free;
  FValues.Free;
  FRunners.Free;
  inherited;
end;

function TLfsUIShared.IndexOf(const Name: string): Integer;
begin
  Result := FValues.Count - 1;
  while (Result >= 0) and (TSharedItem(FValues[Result]).Name <> Name) do
    Dec(Result);
end;

function TLfsUIShared.Value(const Name: string): TLfsUtf8;
var
  i: Integer;
begin
  i := IndexOf(Name);
  if i < 0 then Result := 'null' else Result := TSharedItem(FValues[i]).Json;
end;

procedure TLfsUIShared.Add(List: TObjectList; From: TLfsUIProjectRunner; const Project, Name: string;
  const Json: TLfsUtf8; IsValue: boolean);
var
  Item: TSharedItem;
begin
  Item := TSharedItem.Create;
  Item.From := From;
  Item.Project := Project;
  Item.Name := Name;
  Item.Json := Json;
  Item.IsValue := IsValue;
  List.Add(Item);
  if List = FNews then FTimer.Enabled := true;
end;

procedure TLfsUIShared.Tell(From: TLfsUIProjectRunner; const Project, Name: string; const Json: TLfsUtf8);
begin
  Add(FNews, From, Project, Name, Json, false);
  if Assigned(From) and Assigned(FOnTold) then FOnTold(Name, Json);
end;

procedure TLfsUIShared.SetValue(From: TLfsUIProjectRunner; const Project, Name: string; const Json: TLfsUtf8);
var
  Before: TLfsUtf8;
  i: Integer;
begin
  Before := Value(Name);
  i := IndexOf(Name);
  if i >= 0 then FValues.Delete(i);
  if Json <> 'null' then Add(FValues, From, Project, Name, Json, true);
  if Json <> Before then Add(FNews, From, Project, Name, Json, true);
end;

procedure TLfsUIShared.DropValues(Runner: TLfsUIProjectRunner);
var
  Project, Name: string; // not the item's own: SetValue frees it
  i: Integer;
begin
  for i := FValues.Count - 1 downto 0 do
    if TSharedItem(FValues[i]).From = Runner then
      begin
        Project := TSharedItem(FValues[i]).Project;
        Name := TSharedItem(FValues[i]).Name;
        SetValue(Runner, Project, Name, 'null');
      end;
end;

procedure TLfsUIShared.Tick(Sender: TObject);
begin
  Deliver;
end;

// What they answer waits for the next tick
procedure TLfsUIShared.Deliver;
var
  News: TObjectList;
  Runner: TLfsUIProjectRunner;
  i, j: Integer;
begin
  FTimer.Enabled := false;
  News := FNews;
  FNews := TObjectList.Create;
  try
    for i := 0 to News.Count - 1 do
      for j := FRunners.Count - 1 downto 0 do
        if j < FRunners.Count then
          begin
            Runner := FRunners[j];
            if Runner <> TSharedItem(News[i]).From then Runner.Heard(News[i]);
          end;
  finally
    News.Free;
  end;
end;

procedure TLfsUIShared.MenuShown(Runner: TLfsUIProjectRunner; UCID: Byte);
var
  i: Integer;
begin
  for i := 0 to FRunners.Count - 1 do
    if (FRunners[i] <> Runner) and Assigned(TLfsUIProjectRunner(FRunners[i]).Project) then
      TLfsUIProjectRunner(FRunners[i]).Project.Close(UCID);
end;

// The car PLID, or every one, is not driven by Runner any more
procedure TLfsUIShared.LetGo(Runner: TLfsUIProjectRunner; PLID: Integer);
var
  i: Integer;
begin
  for i := 0 to High(FAiDrivers) do
    if (FAiDrivers[i] = Runner) and ((PLID < 0) or (PLID = i)) then FAiDrivers[i] := nil;
end;

// Another script drives the AI car or is told of it
function TLfsUIShared.OthersHave(Runner: TLfsUIProjectRunner; PLID: Byte): boolean;
var
  i: Integer;
begin
  Result := false;
  for i := 0 to FRunners.Count - 1 do
    if (FRunners[i] <> Runner) and (PLID in TLfsUIProjectRunner(FRunners[i]).FAiTaken) then Result := true;
end;

// The window over LFS is there from the first drawing of a project until it ends, also while it has none: a script can
// take its drawings away and draw them anew each time
procedure TLfsUIShared.DrawingsChanged;
var
  i: Integer;
begin
  if FOverlay = nil then exit;
  FOverlay.Clear;
  for i := 0 to FRunners.Count - 1 do
    if TLfsUIProjectRunner(FRunners[i]).FDrew then FOverlay.Add(TLfsUIProjectRunner(FRunners[i]).FDrawings);
  FOverlay.Refresh;
end;

// Every project gets the packets that tell what LFS shows: the first one that drew passes them on, once each
function TLfsUIShared.TellsOverlay(Runner: TLfsUIProjectRunner): boolean;
var
  i: Integer;
begin
  Result := false;
  if FOverlay = nil then exit;
  for i := 0 to FRunners.Count - 1 do
    if TLfsUIProjectRunner(FRunners[i]).FDrew then
      begin
        Result := FRunners[i] = Runner;
        exit;
      end;
end;

function TLfsUIShared.MoveCommand(const Text: string; UCID: Byte; out Answer: string): boolean;
begin
  Result := SameText(Trim(Text), 'move');
  if not Result then exit;
  if UCID > 0 then
    Answer := 'Drawings are moved at the computer they are seen on'
  else if (FOverlay = nil) or not FOverlay.Active or FOverlay.Empty then
    Answer := 'No project draws anything over LFS now'
  else
    begin
      FOverlay.Moving := not FOverlay.Moving;
      FOverlay.Hidden := false;
      if FOverlay.Moving then
        Answer := 'Drag the drawings with the mouse. A right click ends it'
      else
        Answer := 'The drawings stay where they are';
    end;
end;

procedure TLfsUIShared.Clear;
begin
  FValues.Clear;
  FNews.Clear;
  FTimer.Enabled := false;
end;

{ TLfsUIProjectRunner }

procedure TLfsUIProjectRunner.SetShared(const Value: TLfsUIShared);
begin
  if Assigned(FShared) then
    begin
      FShared.DropValues(Self);
      FShared.LetGo(Self);
      FShared.FRunners.Remove(Self);
      FShared.DrawingsChanged;
    end;
  if Assigned(Value) then FShared := Value else FShared := FOwnShared;
  FShared.FRunners.Add(Self);
end;

procedure TLfsUIProjectRunner.Heard(News: TObject);
const
  Events: array[boolean] of TScriptEvent = (seProjectMessage, seShared);
var
  Answer: Variant;
  Item: TSharedItem;
begin
  Item := TSharedItem(News);
  Call(ScriptEvents[Events[Item.IsValue]].Name, [Item.Project, Item.Name, LfsJsJson(Item.Json)], Answer);
end;

// The project's name for the others: its file's
function TLfsUIProjectRunner.Title: string;
begin
  Result := LfsToText(LfsFileTitle(Project.FileName));
end;

constructor TLfsUIProjectRunner.Create(AOwner: TComponent);
begin
  inherited;
  FDrawings := TLfsUIDrawings.Create;
  FDrawings.OnProblem := DrawingProblem;
  FOwnShared := TLfsUIShared.Create;
  Shared := nil;
  FTimer := TLfsTimer.Create(Self);
  FTimer.Enabled := false;
  FTimer.Interval := 1000;
  FTimer.OnTimer := TimerTick;
  FScriptTimers := TObjectList.Create;
  FDueTimer := TLfsTimer.Create(Self);
  FDueTimer.OnTimer := ScriptTimersDue;
  FQueue := TList.Create;
  FWebHosts := TStringList.Create;
  FDebugger := TLfsJsDebugger.Create(DebuggerLog, Changed);
end;

destructor TLfsUIProjectRunner.Destroy;
begin
  ClearQueue;
  FQueue.Free;
  FScriptTimers.Free;
  FWeb.Free;
  FWebHosts.Free;
  FreeAndNil(FExec);
  FreeAndNil(FDebugger);
  OutGauge := nil;
  OutSim := nil;
  Shared := nil;
  FOwnShared.Free;
  FDrawings.Free;
  inherited;
end;

procedure TLfsUIProjectRunner.Loaded;
begin
  inherited;
  LinkInSim;
end;

function TLfsUIProjectRunner.InSim: TLfsInSim;
begin
  Result := nil;
  if Assigned(Project) and Assigned(Project.LfsUI) then Result := Project.LfsUI.InSim;
end;

// The link follows the InSim of the project's TLfsUI (at run time)
procedure TLfsUIProjectRunner.LinkInSim;
var
  UI: TLfsUI;
begin
  UI := nil;
  if Assigned(Project) then UI := Project.LfsUI;
  TLfsUILink.Follow(FLink, Self, UI, PacketReceived);
  if Assigned(FLink) then FLink.OnFlags := NeededFlags;
end;

// Join requests only for a script that has onJoinRequest: with them every join waits for the answer. It is not loaded
// yet as the InSim connects, so its text tells
function TLfsUIProjectRunner.NeededFlags: TLfsInSimISIFlags;
begin
  if Assigned(Project) and (Pos(ScriptEvents[seJoinRequest].Name, Project.Script.Text) > 0) then
    Result := [AF_ISF_REQ_JOIN]
  else
    Result := [];
end;

// The race the script asks about: Race; an exception without one
function TLfsUIProjectRunner.ScriptRace: TLfsRace;
begin
  if FRace = nil then raise ELfsUI.CreateFmt('%s has no Race: the script cannot ask about the race', [Name]);
  Result := FRace;
end;

// A program that reaches every connection (InSim.Host) needs the LFS that hosts the server; none: no multiplayer
procedure TLfsUIProjectRunner.ServerKnown(const Packet: IS_ISM);
begin
  if Packet.HName[0] = #0 then
    FServer := svNone
  else if Packet.Host <> 0 then
    FServer := svHost
  else
    FServer := svGuest;
  if FServer = svNone then exit;
  if FServer = svHost then
    begin
      Log(Format('Host of %s: every player''s screen is reached', [LfsStr(Packet.HName)]), true);
      // The languages of those who are there already. Without a server, and as its guest, LFS shows an error for it
      InSim.SendTiny(TINY_NCI, 1);
    end
  else
    Log(Format('Host mode is on, but this LFS is a guest of %s: turn it off, the other players are not reached',
      [LfsStr(Packet.HName)]), true, lkError);
end;

function TLfsUIProjectRunner.HasEvent(const Name: string): boolean;
begin
  Result := Assigned(FExec) and FExec.Has(Name);
end;

// The bytes of a packet, for a script
function PacketJson(const Packet; Count: Integer): TLfsUtf8;
var
  i: Integer;
begin
  Result := '[';
  for i := 0 to Count - 1 do
    begin
      if i > 0 then Result := Result + ',';
      Result := Result + TLfsUtf8(IntToStr(TByteArray(Packet)[i]));
    end;
  Result := Result + ']';
end;

function LfsUIPacketBytes(const Json, Caller: string; out Packet: TLfsBuffer): Integer;
var
  Bytes: TStringList;
  i, Value: Integer;
begin
  FillChar(Packet, SizeOf(Packet), 0);
  if Copy(Json, 1, 1) <> '[' then raise ELfsUI.CreateFmt('%s: a packet is an array of its bytes', [Caller]);
  Bytes := TStringList.Create;
  try
    Bytes.CommaText := Copy(Json, 2, Length(Json) - 2);
    Result := Bytes.Count;
    if Result > PacketMax then raise ELfsUI.CreateFmt('%s: more than %d bytes', [Caller, PacketMax]);
    for i := 0 to Result - 1 do
      begin
        Value := StrToIntDef(Bytes[i], -1);
        if (Value < 0) or (Value > 255) then
          raise ELfsUI.CreateFmt('%s: byte %d is %s, not 0 to 255', [Caller, i, Bytes[i]]);
        Packet[i] := Value;
      end;
  finally
    Bytes.Free;
  end;
end;

// A packet as it came, ahead of the event it brings; dropped while the script is paused, as onTimer's ticks
procedure TLfsUIProjectRunner.TellPacket(const Packet);
var
  Data: TByteArray absolute Packet;
  Value: Variant;
begin
  if FDebugger.Paused or (Data[1] in UntoldPackets) or not HasEvent(ScriptEvents[sePacket].Name) then exit;
  Call(ScriptEvents[sePacket].Name, [ISP_NAMES[Data[1]], LfsJsJson(PacketJson(Packet, InSim.PacketLength(Packet)))],
    Value);
end;

procedure TLfsUIProjectRunner.PacketReceived(const Packet);
begin
  // The project was taken off its InSim, the link follows later
  if InSim = nil then exit;
  TellPacket(Packet);
  if (TByteArray(Packet)[1] = ISP_NPL) and (IS_NPL(Packet).NumP = 0) then
    begin
      JoinRequested(IS_NPL(Packet));
      exit;
    end;
  case TByteArray(Packet)[1] of
    ISP_VER:
      begin
        FLfsVersion := LfsStr(IS_VER(Packet).Version);
        FMissingTold := '';
        Log(LfsUIConnectedText(IS_VER(Packet)));
        Changed;
      end;
    ISP_ISM: if not Project.Local then ServerKnown(IS_ISM(Packet));
  else
    // The server is left
    if (TByteArray(Packet)[1] = ISP_TINY) and (IS_TINY(Packet).SubT = TINY_MPE) then FServer := svNone;
    if Assigned(FExec) then RacePacket(Packet);
  end;
end;


// A fuel byte of LFS's in %, Units a percent; JavaScript's null (a Null would come as undefined) for 255 (LFS shows
// none: /showfuel no)
function FuelPercent(Value: Byte; Units: Integer): Variant;
begin
  if Value = 255 then Result := LfsJsJson('null') else Result := Value / Units;
end;

// '' for a tyre not changed (IS_PIT)
function TyreName(Tyre: Byte): string;
begin
  if Tyre <= High(LfsUITyreNames) then Result := LfsUITyreNames[Tyre] else Result := '';
end;

// IS_PIT's tyres as a JSON array of names
function TyresJson(const Tyres: array of Byte): Variant;
var
  i: Integer;
  Names: array[0..3] of string;
begin
  for i := 0 to High(Names) do
    Names[i] := TyreName(Tyres[i]);
  Result := LfsJsJson(LfsJsQuotedList(Names));
end;

// The names of the bits set, a JSON array
function BitNamesJson(Bits: Cardinal; const Names: array of string): Variant;
var
  i, Count: Integer;
  Named: array of string;
begin
  SetLength(Named, Length(Names));
  Count := 0;
  for i := 0 to High(Names) do
    if (Bits and (1 shl i) <> 0) and (Names[i] <> '') then
      begin
        Named[Count] := Names[i];
        Inc(Count);
      end;
  SetLength(Named, Count);
  Result := LfsJsJson(LfsJsQuotedList(Named));
end;

// What LFS tells of a car as it joins, beside onPlayerJoin's arguments
function CarDetailsJson(const Car: IS_NPL): Variant;
var
  i: Integer;
  Tyres: array[0..3] of string;
  Fuel: string;
begin
  for i := 0 to High(Tyres) do
    Tyres[i] := TyreName(Car.Tyres[i]);
  if Car.Fuel = 255 then Fuel := 'null' else Fuel := IntToStr(Car.Fuel);
  Result := LfsJsJson(TLfsUtf8(Format('{"ai":%s,"addedMass":%d,"restriction":%d,"tractionControl":%s,"abs":%s,' +
    '"symmetricWheels":%s,"fuel":%s,"tyres":', [LfsJsBools[Car.PType and PTYPE_AI <> 0], Car.H_Mass, Car.H_TRes,
    LfsJsBools[Car.SetF and SETF_TC_ENABLE <> 0], LfsJsBools[Car.SetF and SETF_ABS_ENABLE <> 0],
    LfsJsBools[Car.SetF and SETF_SYMM_WHEELS <> 0], Fuel])) + LfsJsQuotedList(Tyres) + '}');
end;

// Every request is answered, as LFS waits for it: a driver is kept out only by a script that says so
procedure TLfsUIProjectRunner.JoinRequested(const Car: IS_NPL);
var
  Value: Variant;
  Allow: boolean;
begin
  Allow := not Call(ScriptEvents[seJoinRequest].Name, [Project.SessionUCID(Car.UCID), LfsStr(Car.PName),
    LfsCarName(Car.CName), CarDetailsJson(Car)], Value) or (VarType(Value) <> varBoolean) or Boolean(Value);
  if not Allow then Log(Format('%s is kept out of the race', [LfsStr(Car.PName)]));
  InSim.SendJoinAnswer(Car.UCID, Allow);
end;

// The flags of a car (CompCar's Info) that changed since the script was told of them
procedure TLfsUIProjectRunner.FlagsChanged(PLID, Info: Byte);
var
  Value: Variant;
  Before: Byte;
  i: Integer;
begin
  Before := FCarFlags[PLID];
  FCarFlags[PLID] := Info;
  for i := 0 to High(LfsUICarFlags) do
    if (LfsUICarFlags[i] <> '') and ((Info xor Before) and (1 shl i) <> 0) then
      Call(ScriptEvents[seCarFlag].Name, [PLID, LfsUICarFlags[i], Info and (1 shl i) <> 0], Value);
end;

// "name":[x,y,z]
function JsonVector(const Name: string; const V: Vector): string;
begin
  Result := Format(',"%s":[%s,%s,%s]', [Name, LfsJsNumber(V.X), LfsJsNumber(V.Y), LfsJsNumber(V.Z)]);
end;

// Radians anticlockwise from above as a heading in degrees, 0 to 360
function HeadingOf(Radians: Double): Double;
begin
  Result := RadToDeg(Radians) - 360 * Floor(RadToDeg(Radians) / 360);
end;

// The way DirX, DirY as a heading in degrees
function DirectionOf(DirX, DirY: Double): Double;
begin
  Result := HeadingOf(ArcTan2(-DirX, DirY));
end;

function SpeedOf(const V: Vector): Double;
begin
  Result := Sqrt(Sqr(V.X) + Sqr(V.Y) + Sqr(V.Z)) * 3.6;
end;

// "name":value
function JsonField(const Name: string; const Value: Double): string;
begin
  Result := Format(',"%s":%s', [Name, LfsJsNumber(Value)]);
end;

// Where a car is, how it lies and what moves it, as fields of onPhysics' and onAiInfo's data, a comma before each
function MotionFields(const Main: OutSimMain): string;
begin
  with Main do
    Result := JsonField('x', Pos.X / 65536) + JsonField('y', Pos.Y / 65536) + JsonField('z', Pos.Z / 65536) +
      JsonField('speed', SpeedOf(Vel)) + JsonField('heading', HeadingOf(Heading)) +
      JsonField('pitch', RadToDeg(Pitch)) + JsonField('roll', RadToDeg(Roll)) + JsonVector('velocity', Vel) +
      JsonVector('acceleration', Accel) + JsonVector('rotation', AngVel);
end;

// LFS's path of the track, null without one: its nodes by their numbers, the metres to the left of the middle above 0
// too
function TrackPathJson(Path: TLfsTrackPath): Variant;
var
  i: Integer;
  Nodes, Numbers: string;
begin
  if Path.Count = 0 then
    begin
      Result := LfsJsJson('null');
      exit;
    end;
  Nodes := '';
  for i := 0 to Path.Count - 1 do
    with Path.Nodes[i] do
      Nodes := Nodes + ',{' + Copy(JsonField('x', X) + JsonField('y', Y) + JsonField('z', Z) +
        JsonField('direction', DirectionOf(DirX, DirY)) + JsonField('roadLeft', -RoadLeft) +
        JsonField('roadRight', RoadRight) + JsonField('outerLeft', -OuterLeft) + JsonField('outerRight', OuterRight), 2,
        MaxInt) + '}';
  Numbers := '';
  for i := 0 to Path.LapCount - 1 do
    Numbers := Numbers + ',' + IntToStr(Path.LapNodes[i]);
  Result := LfsJsJson(TLfsUtf8('{"nodes":[' + Copy(Nodes, 2, MaxInt) + '],"lap":[' + Copy(Numbers, 2, MaxInt) + ']' +
    JsonField('length', Path.LapLength) + '}'));
end;

// Where X, Y is on the lap, null without one
function TrackPositionJson(Path: TLfsTrackPath; X, Y: Double): Variant;
var
  Place: TLfsTrackPlace;
begin
  if Path.Locate(X, Y, Place) then
    Result := LfsJsJson(TLfsUtf8(Format('{"node":%d', [Place.Node]) + JsonField('along', Place.Along) +
      JsonField('right', Place.Right) + JsonField('direction', DirectionOf(Place.DirX, Place.DirY)) + '}'))
  else
    Result := LfsJsJson('null');
end;

// Data as onPhysics has it: the car it is of (PLID, 0 while that is not known) and the blocks LFS sent (OutSim Opts)
function PhysicsJson(const Data: TLfsOutSimData; PLID: Byte): Variant;
var
  Text: string;
  i: Integer;

  function Has(Bit: Word): boolean;
  begin
    Result := Data.Opts and Bit <> 0;
  end;

  procedure Add(const Name: string; const Value: Double);
  begin
    Text := Text + JsonField(Name, Value);
  end;

begin
  Text := Format('{"plid":%d,"time":%d', [PLID, Data.Time]);
  if Has(OSO_MAIN) then Text := Text + MotionFields(Data.Main);

  if Has(OSO_INPUTS) then
    with Data.Inputs do
      begin
        Add('throttle', Throttle);
        Add('brake', Brake);
        Add('clutch', Clutch);
        Add('handbrake', Handbrake);
        Add('steer', RadToDeg(InputSteer));
      end;
  if Has(OSO_DRIVE) then
    with Data.Drive do
      begin
        Add('gear', Gear - 1);
        Add('rpm', EngineAngVel * 30 / Pi);
        Add('maxTorque', MaxTorqueAtVel);
      end;
  if Has(OSO_DISTANCE) then
    begin
      Add('lapDistance', Data.Distance.CurrentLapDist);
      Add('trackDistance', Data.Distance.IndexedDistance);
    end;
  if Has(OSO_EXTRA_1) then Add('steerTorque', Data.Extra1.SteerTorque);
  if Has(OSO_WHEELS) then
    begin
      Text := Text + ',"wheels":[';
      for i := 0 to High(Data.Wheels) do
        with Data.Wheels[i] do
          begin
            if i > 0 then Text := Text + ',';
            Text := Text + '{"touching":' + LfsJsBools[Touching <> 0];
            Add('suspension', SuspDeflect);
            Add('steer', RadToDeg(Steer));
            Add('sideForce', XForce);
            Add('driveForce', YForce);
            Add('load', VerticalLoad);
            Add('rotation', AngVel);
            Add('lean', RadToDeg(LeanRelToRoad));
            Add('airTemperature', AirTemp);
            Add('slip', SlipFraction / 255);
            Add('slipRatio', SlipRatio);
            Add('slipAngle', RadToDeg(ArcTan(TanSlipAngle)));
            Text := Text + '}';
          end;
      Text := Text + ']';
    end;
  Result := LfsJsJson(TLfsUtf8(Text + '}'));
end;

// The bytes of a setup as text
function SetupText(const Setup: array of Byte): string;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to High(Setup) do
    Result := Result + LowerCase(IntToHex(Setup[i], 2));
end;

// The race packets as the script's events
procedure TLfsUIProjectRunner.RacePacket(const Packet);
var
  Value: Variant;
  i, Laps, Minutes: Integer;
  Kind: TLfsUIRaceKind;
  Repeated: boolean;

  procedure SetRacing(Value: boolean);
  begin
    if Value = FRacing then exit;
    FRacing := Value;
    FWaiting := [];
  end;

  procedure ChatLine(const Line: IS_MSO);
  var
    Text: string;
  begin
    if Line.UserType <> MSO_USER then exit;
    Text := LfsChatText(Line);
    if not Project.IsCommandLine(Text) then
      Call(ScriptEvents[seChat].Name, [Project.SessionUCID(Line.UCID), Line.PLID, Project.ConnectionName(Line.UCID),
        Text], Value);
  end;

begin
  case TByteArray(Packet)[1] of
    ISP_NPL:
      with IS_NPL(Packet) do
        begin
          // LFS sends the AI cars twice as single player opens. In a race the same packet is a car back from the pits
          Repeated := (PLID in FWaiting) and CompareMem(@FCars[PLID], @Packet, SizeOf(IS_NPL));
          FCars[PLID] := IS_NPL(Packet);
          // ReqI: LFS's answer to a request for the players (TLfsRace's at connect and at every race start, Reload's),
          // a car in the race already, not one joining now: told only of a car the script does not know
          if (ReqI = 0) and not Repeated or not (PLID in FPlayers) then
            begin
              Include(FPlayers, PLID);
              if not FRacing then Include(FWaiting, PLID);
              Call(ScriptEvents[sePlayerJoin].Name, [PLID, Project.SessionUCID(UCID), LfsStr(PName), LfsCarName(CName),
                ReqI <> 0, PType and PTYPE_AI <> 0], Value);
            end;
        end;
    ISP_PLL:
      PlayerLeft(IS_PLL(Packet).PLID);
    ISP_RST:
      with IS_RST(Packet) do
        // ReqI: an answer to a request, not a start
        if ReqI = 0 then
          begin
            SetRacing(true);
            // Every AI car is its driver's again
            FAiTaken := [];
            FAiRefused := [];
            FShared.LetGo(Self);
            LfsRaceLength(RaceLaps, Laps, Minutes);
            if RaceLaps > 0 then Kind := rkRace
            else if QualMins > 0 then Kind := rkQualifying
            else Kind := rkPractice;
            Call(ScriptEvents[seRaceStart].Name, [LfsUIRaceKinds[Kind], Laps, Minutes + QualMins, NumP], Value);
          end;
    ISP_LAP:
      with IS_LAP(Packet) do
        Call(ScriptEvents[seLap].Name, [PLID, Integer(LTime), Integer(ETime), Integer(LapsDone),
          FuelPercent(Fuel200, 2)], Value);
    ISP_SPX:
      with IS_SPX(Packet) do
        Call(ScriptEvents[seSplit].Name, [PLID, Split, Integer(STime), Integer(ETime),
          FuelPercent(Fuel200, 2)], Value);
    ISP_PIT:
      with IS_PIT(Packet) do
        Call(ScriptEvents[sePit].Name, [PLID, Integer(LapsDone), Integer(NumStops),
          FuelPercent(FuelAdd, 1), TyresJson(Tyres)], Value);
    ISP_PSF:
      with IS_PSF(Packet) do
        Call(ScriptEvents[sePitEnd].Name, [PLID, Integer(STime)], Value);
    ISP_PLA:
      with IS_PLA(Packet) do
        if Fact <= High(LfsUIPitLaneFacts) then
          Call(ScriptEvents[sePitLane].Name, [PLID, LfsUIPitLaneFacts[Fact]], Value);
    ISP_PEN:
      with IS_PEN(Packet) do
        Call(ScriptEvents[sePenalty].Name, [PLID, OldPen, NewPen, Reason], Value);
    ISP_CON:
      with IS_CON(Packet) do
        Call(ScriptEvents[seContact].Name, [A.PLID, B.PLID, LfsClosingSpeed(SpClose),
          LfsContactApproach(A, B), LfsContactApproach(B, A)], Value);
    ISP_OBH:
      with IS_OBH(Packet) do
        Call(ScriptEvents[seObjectHit].Name, [PLID, LfsClosingSpeed(SpClose), LfsContactUnit(C.X),
          LfsContactUnit(C.Y), ObjectHit(IS_OBH(Packet))], Value);
    ISP_HLV:
      with IS_HLV(Packet) do
        if (HLVC <= High(LfsUIHotlapKinds)) and (LfsUIHotlapKinds[HLVC] <> '') then
          Call(ScriptEvents[seHotlapViolation].Name, [PLID, LfsUIHotlapKinds[HLVC], Integer(C.Speed),
            LfsContactUnit(C.X), LfsContactUnit(C.Y)], Value);
    ISP_CRS: Call(ScriptEvents[seCarReset].Name, [IS_CRS(Packet).PLID], Value);
    ISP_FIN:
      with IS_FIN(Packet) do
        Call(ScriptEvents[seFinish].Name, [PLID, Integer(TTime), Integer(BTime), Integer(LapsDone),
          Integer(NumStops)], Value);
    ISP_RES:
      with IS_RES(Packet) do
        // ReqI: an answer to a request, not a result given now. ResultNum 255: not in the table (position 0)
        if ReqI = 0 then
          Call(ScriptEvents[seResult].Name, [PLID, LfsStr(PName), LfsCarName(CName), (ResultNum + 1) and 255,
            Integer(TTime), Integer(BTime), Integer(LapsDone), Integer(PSeconds), Confirm and CONF_DISQ <> 0], Value);
    ISP_AII:
      with IS_AII(Packet) do
        Call(ScriptEvents[seAiInfo].Name, [PLID, Gear - 1, SpeedOf(OSData.Vel), RPM, OSData.Pos.X / 65536,
          OSData.Pos.Y / 65536, HeadingOf(OSData.Heading), DirectionOf(OSData.Vel.X, OSData.Vel.Y),
          BitNamesJson(ShowLights, LfsUILightNames),
          LfsJsJson(TLfsUtf8('{' + Copy(MotionFields(OSData), 2, MaxInt) + '}'))], Value);
    ISP_SET:
      with IS_SET(Packet) do
        Call(ScriptEvents[seSetup].Name, [PLID, LfsCarName(CName), FuelLoad, SetupText(Setup)], Value);
    ISP_MSO: ChatLine(IS_MSO(Packet));
    ISP_STA:
      begin
        SetRacing(IS_STA(Packet).RaceInProg <> 0);
        if FShared.TellsOverlay(Self) then
          FShared.FOverlay.Allowed := IS_STA(Packet).Flags and (DrawnWhile or ISS_FRONT_END) = DrawnWhile;
        TellTrack(LfsStr(IS_STA(Packet).Track));
      end;
    ISP_BFN:
      // Shift+B: off and on again with the buttons. Without any LFS asks for them each time (BFN_REQUEST)
      if (IS_BFN(Packet).UCID = 0) and FShared.TellsOverlay(Self) then
        FShared.FOverlay.Hidden := (IS_BFN(Packet).SubT = BFN_USER_CLEAR) or not FShared.FOverlay.Hidden;
    ISP_TINY:
      if IS_TINY(Packet).SubT = TINY_REN then
        begin
          SetRacing(false);
          Call(ScriptEvents[seRaceEnd].Name, [], Value);
        end
      // All cars at once, without a packet for each: a host's /clear
      else if IS_TINY(Packet).SubT = TINY_CLR then
        begin
          for i := 1 to High(Byte) do
            if i in FPlayers then PlayerLeft(i);
        end
      // The layout is empty: another track, or cleared by somebody
      else if IS_TINY(Packet).SubT = TINY_AXC then
        FObjects := nil;
    ISP_MCI:
      with IS_MCI(Packet) do
        begin
          for i := 0 to NumC - 1 do
            FlagsChanged(Info[i].PLID, Info[i].Info);
          for i := 0 to NumC - 1 do
            with Info[i] do
              if not Call(ScriptEvents[seCarUpdate].Name, [PLID, Position, Integer(Lap), LfsSpeedKmh(Speed),
                X / 65536, Y / 65536, LfsHeadingDegrees(Heading), LfsHeadingDegrees(Direction),
                Integer(Node)], Value) then exit;
        end;
  end;
end;

procedure TLfsUIProjectRunner.SetRace(const Value: TLfsRace);
begin
  if Value = FRace then exit;
  if Assigned(FRace) then FRace.RemoveFreeNotification(Self);
  FRace := Value;
  if Assigned(FRace) then FRace.FreeNotification(Self);
end;

procedure TLfsUIProjectRunner.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if Operation = opRemove then
    if AComponent = FRace then FRace := nil
    else if AComponent = FDatabase then FDatabase := nil
    else if AComponent = FOutGauge then FOutGauge := nil
    else if AComponent = FOutSim then FOutSim := nil;
end;

// A player of Race in the race; false without such a player (an exception without a Race)
function TLfsUIProjectRunner.RacePlayer(PLID: Byte; out Player: PLfsPlayer): boolean;
begin
  Player := ScriptRace.Player(PLID);
  Result := TLfsRace.Ready(Player);
end;

procedure TLfsUIProjectRunner.Changed(Sender: TObject);
begin
  if Assigned(FOnChange) then FOnChange(Self);
end;

// Names in it are LFS text (code page switches, colours) as the script has them: decoded to be read.
// Script: one of the script's own lines, told to OnScriptLog too
procedure TLfsUIProjectRunner.Log(const Text: string; Script: boolean; Kind: TLfsLogKind);
var
  Line: string;
begin
  Line := LfsColorless(Text);
  if Assigned(FOnLog) then FOnLog(Self, Line, Kind);
  if Script and Assigned(FOnScriptLog) then FOnScriptLog(Self, Line, Kind);
end;

function TLfsUIProjectRunner.Connect: boolean;
begin
  if InSim = nil then raise ELfsUI.CreateFmt('%s: its Project has no LfsUI with an InSim', [Name]);
  LinkInSim;
  Result := InSim.Active;
  if Result then exit;
  Result := LfsUIConnect(InSim, Told);
  Changed;
end;

procedure TLfsUIProjectRunner.Told(Sender: TObject; const Text: string; Kind: TLfsLogKind);
begin
  Log(Text, true, Kind);
end;

// Another LFS than this computer's can take long to answer, or never do
function LfsUIConnect(InSim: TLfsInSim; Told: TLfsLogEvent): boolean;
var
  Remote: boolean;
begin
  // ConfigFile says which one it is
  if InSim.Peer = nil then InSim.ReadConfigFile;
  Remote := not InSim.FromLfs and (InSim.Peer = nil);
  if Remote then
    begin
      Told(InSim, Format('Connecting to %s:%d ...', [InSim.Address, InSim.Port]), lkPlain);
      LfsPaintWindows;
    end;
  InSim.Active := true;
  Result := InSim.Active;
  if Remote and not Result then
    Told(InSim, 'Not connected. Is LFS or the host running, and is its InSim port open for this computer?', lkError);
end;

function LfsUIConnectedText(const Version: IS_VER): string;
begin
  Result := Format('Connected to LFS %s %s', [LfsStr(Version.Product), LfsStr(Version.Version)]);
end;

procedure TLfsUIProjectRunner.Disconnect;
begin
  // A paused script stops first (UnloadScript): the InSim goes when it has
  if (InSim <> nil) then InSim.Active := false;
  UnloadScript;
  Changed;
end;

function TLfsUIProjectRunner.Connected: boolean;
begin
  Result := (InSim <> nil) and InSim.Active;
end;

function TLfsUIProjectRunner.OpenProject(FileName: string): boolean;
begin
  Result := false;
  try
    if not FileExists(FileName) then raise ELfsUI.Create('Project not found: ' + FileName);
    Project.LoadFromFile(FileName);
  except
    on E: Exception do
      begin
        Log(E.Message, true, lkError);
        exit;
      end;
  end;
  Log(Format('Opened %s: %d screens', [FileName, Project.Screens.Count]), true);
  Reload;
  Result := true;
end;

procedure TLfsUIProjectRunner.Reload;
var
  i: Integer;
begin
  if not Connected or Deferred(FPendingReload) then exit;
  LoadScript;
  // The cars in the race, which the script loaded now knows nothing of, as at connect (RacePacket)
  InSim.SendTiny(TINY_NPL, 1);
  for i := 0 to Project.Screens.Count - 1 do
    if Project.Screens[i].AutoShow then Project.Show(255, Project.Screens[i].Name);
  Changed;
end;

function TLfsUIProjectRunner.Running: boolean;
begin
  Result := Assigned(FExec);
end;

function TLfsUIProjectRunner.ScriptChanged: boolean;
begin
  Result := FScriptTaken and (Project.Script.Text <> FLoadedScript);
end;

// Project.Script with the values its user chose (LfsUISettings); what is wrong with them logged
function TLfsUIProjectRunner.ScriptAsSet: string;
var
  Settings: TLfsUISettings;
  i: Integer;
begin
  FWebHosts.Clear;
  Settings := TLfsUISettings.Create(Project.Script.Text, Assigned(FOnWebRequest));
  try
    if HasDataFolder then Settings.Load(LfsUISettingsFile(DataFolder(false)));
    for i := 0 to Settings.Problems.Count - 1 do
      Log(Settings.Problems[i], true, lkError);
    if Settings.Chosen <> '' then Log('Settings: ' + Settings.Chosen, true);
    for i := 0 to Settings.Count - 1 do
      if Settings[i].Host <> '' then FWebHosts.Values[Settings[i].Host] := Settings[i].Value;
    Result := Settings.Applied;
  finally
    Settings.Free;
  end;
end;

// Project.Script compiled and its main code run in a new engine, replacing the script there was
// (and its variables); whether it loaded, or why not, logged (LfsJs.dll missing included)
procedure TLfsUIProjectRunner.LoadScript;
var
  Engine: TLfsJs;
  Source: string;
begin
  if Deferred(FPendingReload) then exit;
  UnloadScript;
  if Project = nil then exit;
  FLoadedScript := Project.Script.Text;
  FScriptTaken := true;
  if Trim(FLoadedScript) = '' then
    begin
      Log('The project has no script', true);
      exit;
    end;
  Source := ScriptAsSet;
  try
    Engine := TLfsJs.Create;
  except
    on E: ELfsJs do
      begin
        Log('The script cannot run: ' + E.Message, true, lkError);
        exit;
      end;
  end;
  try
    Engine.OnHost := HostCall;
    AddFunctions(Engine);
    if LfsClockSimulated then Engine.UseClock;
    if not Engine.Run(ScriptTimersCode, true) then raise ELfsUI.Create(Engine.Error);
    if not Engine.Compile(Source) then
      begin
        Log('The script does not compile: ' + Engine.Error, true, lkError);
        Engine.Free;
        exit;
      end;
  except
    Engine.Free;
    raise;
  end;
  FExec := Engine;
  FPlayers := [];
  FWaiting := [];
  FillChar(FCarFlags, SizeOf(FCarFlags), 0);
  FAdminsAsked := false;
  FAdminTicks := 0;
  FTrackTold := '';
  FDebugger.Engine := FExec;
  if HasDataFolder then FDrawings.Start(DataFolder, GivenFolder);
  Log('Script loaded', true);
  // The main code: its errors are logged as those of any function, the script stays loaded
  Inc(FCallDepth);
  try
    if not FExec.Run(Source) or (FExec.Error <> '') then ScriptFailed('at start');
  finally
    Dec(FCallDepth);
  end;
  if Assigned(FExec) then FTimer.Enabled := true;
  if HasEvent(ScriptEvents[seJoinRequest].Name) and not (AF_ISF_REQ_JOIN in InSim.AskedFlags) then
    Log(ScriptEvents[seJoinRequest].Name + ' comes from the next connection on: end the run and start it again', true);
  OpenOuts;
  // Known already when the script is loaded again, or the project joins others that run
  if Assigned(FRace) then TellTrack(FRace.TrackNow);
  AfterCalls;
end;

function TLfsUIProjectRunner.AddFunctions(Engine: TLfsJs): Integer;
var
  Id: THostId;
begin
  for Id := Low(THostId) to High(THostId) do
    Engine.AddFunction(HostFunctions[Id].Name, Ord(Id), ParamCount(HostFunctions[Id].Params));
  Result := Ord(High(THostId)) + 1;
end;

procedure TLfsUIProjectRunner.UnloadScript;
begin
  if Deferred(FPendingUnload) then exit;
  FTimer.Enabled := false;
  FScriptTimers.Clear;
  WaitForScriptTimers;
  if Assigned(FWeb) then FWeb.Forget;
  CloseOuts;
  FDebugger.Engine := nil;
  FreeAndNil(FExec);
  FScriptTaken := false;
  ReleaseAiCars;
  ScriptRemoveObject([]);
  SendPutting;
  FDrawings.Start('');
  FDrew := false;
  FShared.DrawingsChanged;
  if FShared.FCameraBy = Self then CarCamera;
  if FShared.FLightsBy = Self then
    begin
      if InSim <> nil then InSim.SendLights(OCO_LIGHTS_RESET);
      FShared.FLightsBy := nil;
    end;
  // A transaction the script left open is rolled back
  if Assigned(FDatabase) and FDatabase.InTransaction then
    try
      FDatabase.Rollback;
      Log('A transaction the script left open was rolled back', true);
    except
      on E: Exception do
        Log('A transaction the script left open could not be rolled back: ' + E.Message, true, lkError);
    end;
  if FCarIntervalSet and Connected then InSim.SendNLI(0);
  FCarIntervalSet := false;
  ClearQueue;
end;

// The error a call of the script ended with, logged; none of a paused one stopped to unload or load it
procedure TLfsUIProjectRunner.ScriptFailed(const Where: string);
begin
  if not FPendingUnload and not FPendingReload then
    Log(Format('Script error %s: %s', [Where, FExec.Error]), true, lkError);
end;

// The script's function Name with Params; false when there is no script or it has no such
// function. A run-time error is logged with its line, the call then has no value (Null). While
// the script is paused in the debugger the call waits in the queue (true), onTimer is dropped
// (true), onPlaceholder, onCommand and onJoinRequest are not called (false: their answer is needed now).
function TLfsUIProjectRunner.Call(const Name: string; const Params: array of Variant; out Value: Variant): boolean;
var
  Queued: TQueuedCall;
  i: Integer;
begin
  Value := Null;
  Result := HasEvent(Name);
  if not Result then exit;
  if FDebugger.Paused then
    begin
      if (Name = ScriptEvents[sePlaceholder].Name) or (Name = ScriptEvents[seCommand].Name) or
        (Name = ScriptEvents[seJoinRequest].Name) then
        begin
          if Name = ScriptEvents[seCommand].Name then
            Log('Not handled while the script is paused: a command', true)
          else if Name = ScriptEvents[seJoinRequest].Name then
            Log('Let into the race while the script is paused: ' + VarToStr(Params[1]), true);
          Result := false;
        end
      else if Name <> ScriptEvents[seTimer].Name then
        begin
          Queued := TQueuedCall.Create;
          Queued.Name := Name;
          SetLength(Queued.Params, Length(Params));
          for i := 0 to High(Params) do
            Queued.Params[i] := Params[i];
          FQueue.Add(Queued);
        end;
      exit;
    end;
  Inc(FCallDepth);
  try
    // An Error of its own: in an async function, whose call has ended well
    if not FExec.Call(Name, Params, Value) or (FExec.Error <> '') then
      ScriptFailed('in ' + iif(Name = ScriptTimerFunction, 'a timer', Name));
  finally
    Dec(FCallDepth);
  end;
  AfterCalls;
end;

{ Calls that wait }

// When no call of the script runs any more: what was asked meanwhile (unload, load again), then
// the events that waited, in order
procedure TLfsUIProjectRunner.AfterCalls;
var
  Queued: TQueuedCall;
  Value: Variant;
begin
  if FCallDepth > 0 then exit;
  SendPutting;
  if FPendingUnload then
    begin
      FPendingUnload := false;
      FPendingReload := false;
      UnloadScript;
      Changed;
      exit;
    end;
  if FPendingReload then
    begin
      FPendingReload := false;
      Reload;
      exit;
    end;
  while (FQueue.Count > 0) and Assigned(FExec) and not FDebugger.Paused do
    begin
      Queued := FQueue[0];
      FQueue.Delete(0);
      try
        Call(Queued.Name, Queued.Params, Value);
      finally
        Queued.Free;
      end;
    end;
  if not FDueTimer.Enabled then WaitForScriptTimers;
end;

procedure TLfsUIProjectRunner.ClearQueue;
var
  i: Integer;
begin
  for i := 0 to FQueue.Count - 1 do
    TQueuedCall(FQueue[i]).Free;
  FQueue.Clear;
end;

// The debugger's pauses, lines of the script's own
procedure TLfsUIProjectRunner.DebuggerLog(Sender: TObject; const Text: string; Kind: TLfsLogKind);
begin
  Log(Text, true, Kind);
end;

// While a call of the script runs (paused in the debugger) unloading or loading it waits: Pending
// set and the paused script stopped; AfterCalls does it when the call has ended
function TLfsUIProjectRunner.Deferred(var Pending: boolean): boolean;
begin
  Result := FCallDepth > 0;
  if not Result then exit;
  Pending := true;
  FDebugger.Resume(jcStop);
end;

// ms as IS_AIC's Time, hundredths of a second in a byte; 0 for none
function AiTime(Ms: Double): Byte;
begin
  if Ms <= 0 then Result := 0 else Result := EnsureRange(Round(Ms / 10), 1, 255);
end;

function AiInput(Input: Byte; Value: Word; Time: Byte): TLfsAiInputs;
begin
  SetLength(Result, 1);
  Result[0].Input := Input;
  Result[0].Value := Value;
  Result[0].Time := Time;
end;

// An argument that can be left out: Null for one that is
function GivenArg(const Args: array of Variant; i: Integer): Variant;
begin
  if i <= High(Args) then Result := Args[i] else Result := Null;
end;

// A function of HostFunctions called by the script; an exception here is thrown in the script
procedure TLfsUIProjectRunner.HostCall(Sender: TObject; Id: Integer; const Args: array of Variant;
  var Value: Variant);

  function TextArg(i: Integer): string;
  begin
    Result := VarToStr(Args[i]);
  end;

  function ByteArg(i: Integer): Byte;
  begin
    Result := Args[i];
  end;

  // Argument i exactly as the script has it, not as LFS text: what it keeps in files and the database
  function Exact(i: Integer): WideString;
  begin
    Result := TLfsJs(Sender).HostText(i);
  end;

  // The arguments from First on (the values of dbQuery, dbExec and dbQueryFile)
  function RestArgs(First: Integer): TVariants;
  var
    i: Integer;
  begin
    SetLength(Result, Length(Args) - First);
    for i := First to High(Args) do
      if VarIsStr(Args[i]) then Result[i - First] := Exact(i) else Result[i - First] := Args[i];
  end;

const
  // The functions whose first argument is a ucid
  SessionFunctions = [hGetValue, hSetValue, hShow, hHide, hBack, hCloseMenus, hShowing, hUserName,
    hPlayerName, hIsAdmin, hSendMessage, hPlayerLanguage];
  // The functions whose first argument is a plid: '' or 0 for a player not in the race (-1 from driverUCID)
  PlayerFunctions = [hDriverName, hDriverUCID, hCarModel, hRacePosition, hLapNumber, hSpeedKmh];
var
  Session: TLfsUISession;
  Player: PLfsPlayer;
  InRace: boolean;
begin
  // Their functions are in the script's engine (ScriptTimersCode)
  if (THostId(Id) in [hSetTimeout..hClearInterval]) and (Sender <> FExec) then
    raise ELfsUI.CreateFmt('%s is for a project''s script: a test lets time pass with wait',
      [HostFunctions[THostId(Id)].Name]);
  with HostFunctions[THostId(Id)] do
    if Length(Args) < ParamCount(Params) then
      raise ELfsUI.CreateFmt('%s takes %d arguments, not %d', [Name, ParamCount(Params), Length(Args)]);
  // A connection the program cannot reach (-1): nothing to do, nothing known
  if (THostId(Id) in SessionFunctions) and (Args[0] < 0) then
    begin
      if THostId(Id) in [hShowing, hIsAdmin] then Value := false
      else if THostId(Id) in [hGetValue, hUserName, hPlayerName, hPlayerLanguage] then Value := '';
      exit;
    end;
  // The session of a ucid (nil for none: 255 too) and the player of a plid, found once
  Session := nil;
  if THostId(Id) in SessionFunctions then Session := Project.Find(ByteArg(0));
  Player := nil;
  InRace := (THostId(Id) in PlayerFunctions) and RacePlayer(ByteArg(0), Player);
  case THostId(Id) of
    hLog: Log(TextArg(0), true);
    hGetValue: if Assigned(Session) then Value := Session.Value[TextArg(1)] else Value := '';
    hSetValue: Project.Session(ByteArg(0)).Value[TextArg(1)] := TextArg(2);
    hGetGlobal: Value := Project.Value[TextArg(0)];
    hSetGlobal: Project.Value[TextArg(0)] := TextArg(1);
    hShow: Project.Show(ByteArg(0), TextArg(1));
    hHide: Project.Hide(ByteArg(0), TextArg(1));
    hBack: if Assigned(Session) then Session.Back;
    hCloseMenus: Project.Close(ByteArg(0));
    hShowing: Value := Assigned(Session) and Session.Showing(TextArg(1));
    hUserName: if Assigned(Session) then Value := Session.UserName else Value := '';
    hPlayerName: if Assigned(Session) then Value := Session.PlayerName else Value := '';
    hPlayerLanguage: if Assigned(Session) then Value := Session.Language else Value := '';
    hIsAdmin:
      begin
        FAdminsAsked := true;
        Value := Assigned(Session) and Session.Admin;
      end;
    hIsHost: Value := not Project.Local and (FServer <> svGuest);
    hViewCar: ScriptViewCar(ByteArg(0), Args);
    hViewedCar: Value := Integer(ScriptRace.ViewPLID);
    hSetCamera: ScriptSetCamera(Args);
    hMoveCar: ScriptMoveCar(ByteArg(0), Args);
    hSetLights: ScriptSetLights(Args);
    hSendPacket: ScriptSendPacket(TextArg(0), VarToStr(Args[1]));
    hWebRequest: if VarIsNull(GivenArg(Args, 2)) then ScriptWebRequest(TextArg(0), Exact(1), '', Args)
      else ScriptWebRequest(TextArg(0), Exact(1), Exact(2), Args);
    hPlaceObject: Value := ScriptPlaceObject(Args);
    hRemoveObject: ScriptRemoveObject(Args);
    hLoadLayout: Value := ScriptLoadLayout(LfsFromWide(Exact(0)));
    hDraw: ScriptDraw(TextArg(0), Args[1], Args[2], LfsFromWide(Exact(3)), TLfsJs(Sender).HostJson(3));
    hRemoveDrawing:
      begin
        FDrawings.Remove(VarToStr(GivenArg(Args, 0)));
        FShared.DrawingsChanged;
      end;
    hTellProjects: FShared.Tell(Self, Title, TextArg(0), TLfsJs(Sender).HostJson(1));
    hSetShared: FShared.SetValue(Self, Title, TextArg(0), TLfsJs(Sender).HostJson(1));
    hGetShared: Value := LfsJsJson(FShared.Value(TextArg(0)));
    hSendMessage: ScriptSendMessage(ByteArg(0), TextArg(1));
    hSendCommand: if InSim <> nil then InSim.Command(TextArg(0));
    hDriverName: if InRace then Value := LfsStr(Player.PName) else Value := '';
    hDriverUCID: if InRace then Value := Project.SessionUCID(Player.UCID) else Value := -1;
    hCarModel: if InRace then Value := LfsCarName(Player.CName) else Value := '';
    hCarDetails:
      if ByteArg(0) in FPlayers then Value := CarDetailsJson(FCars[ByteArg(0)]) else Value := LfsJsJson('null');
    hRacePosition: if InRace then Value := Integer(Player.Info.Position) else Value := 0;
    hLapNumber: if InRace then Value := Integer(Player.Info.Lap) else Value := 0;
    hSpeedKmh: if InRace then Value := LfsSpeedKmh(Player.Info.Speed) else Value := 0;
    hTrackName: Value := ScriptRace.TrackNow;
    hTrackPath: Value := TrackPathJson(ScriptRace.TrackPath);
    hTrackPosition: Value := TrackPositionJson(ScriptRace.TrackPath, Args[0], Args[1]);
    hFormatDateTime: Value := FormatDateTime(TextArg(0), LfsClockNow);
    hSetTimeout: StartScriptTimer(Args[0], Args[1], Args[2]);
    hClearTimeout: StopScriptTimer(Args[0]);
    hSaveData: ScriptSaveData(TextArg(0), LfsWideToUtf8(Exact(1)));
    hLoadData: Value := LfsFileText(DataFile(TextArg(0)));
    hDbQuery: Value := LfsJsJson(ScriptDatabase.QueryJson(Exact(0), RestArgs(1), [doRestricted]));
    hDbExec: Value := ScriptDatabase.Exec(Exact(0), RestArgs(1), [doRestricted]);
    hDbQueryFile: Value := ScriptQueryFile(LfsFromWide(Exact(0)), Exact(1), RestArgs(2));
    hSetCarUpdateInterval: ScriptSetCarUpdateInterval(Round(Double(Args[0])));
    hAiControl: ScriptAiControl(ByteArg(0), Args);
    hAiHelp:
      if AiCar(ByteArg(0)) then
        InSim.SendAIC(ByteArg(0), CS_SET_HELP_FLAGS, Ord(Boolean(Args[1])) * PIF_AUTOGEARS +
          Ord(Boolean(Args[2])) * PIF_HELP_B + Ord(Boolean(Args[3])) * PIF_AUTOCLUTCH);
    hSetAiInfoInterval:
      if AiCar(ByteArg(0)) then TakeAiCar(ByteArg(0), AiInput(CS_REPEAT_AI_INFO, 0, AiTime(Double(Args[1]))));
  end;
  // Called by a test, in no call of the script
  if FCallDepth = 0 then SendPutting;
end;

// LFS sends no word when a connection becomes an admin: its answer to a request for the connections tells it
procedure TLfsUIProjectRunner.TimerTick(Sender: TObject);
var
  Value: Variant;
begin
  if FAdminsAsked then Inc(FAdminTicks);
  if FAdminTicks >= AdminSeconds then
    begin
      FAdminTicks := 0;
      if Connected then InSim.SendTiny(TINY_NCN, 1);
    end;
  Call(ScriptEvents[seTimer].Name, [], Value);
end;

{ setTimeout and setInterval }

// The timers' functions stay in the script, by their number (ScriptTimersCode); here is when the next one is due
procedure TLfsUIProjectRunner.StartScriptTimer(Id: Integer; const Ms: Double; Again: boolean);
const
  Least = 10; // ms: a script that starts itself again and again leaves time for the rest
  Most = 10000; // timers that wait
var
  Timer: TLfsUIScriptTimer;
begin
  if FScriptTimers.Count >= Most then raise ELfsUI.CreateFmt('%d timers wait already', [Most]);
  Timer := TLfsUIScriptTimer.Create;
  Timer.Id := Id;
  if Again then Timer.Every := Max(Ms, Least);
  AddScriptTimer(Timer, LfsClockTicks + Max(Ms, Least));
end;

// Behind those due at the same time
procedure TLfsUIProjectRunner.AddScriptTimer(Timer: TLfsUIScriptTimer; const Due: Double);
var
  i: Integer;
begin
  Timer.Due := Due;
  i := FScriptTimers.Count;
  while (i > 0) and (TLfsUIScriptTimer(FScriptTimers[i - 1]).Due > Due) do
    Dec(i);
  FScriptTimers.Insert(i, Timer);
  if i = 0 then WaitForScriptTimers;
end;

procedure TLfsUIProjectRunner.StopScriptTimer(Id: Integer);
var
  i: Integer;
begin
  for i := 0 to FScriptTimers.Count - 1 do
    if TLfsUIScriptTimer(FScriptTimers[i]).Id = Id then
      begin
        FScriptTimers.Delete(i);
        if i = 0 then WaitForScriptTimers;
        exit;
      end;
end;

procedure TLfsUIProjectRunner.WaitForScriptTimers;
const
  Longest = 86400000; // ms Windows is asked to wait; what is due later is looked at again then
begin
  FDueTimer.Enabled := false;
  if FScriptTimers.Count = 0 then exit;
  FDueTimer.Interval := Ceil(EnsureRange(TLfsUIScriptTimer(FScriptTimers[0]).Due - LfsClockTicks, 1, Longest));
  FDueTimer.Enabled := true;
end;

// While a call of the script runs, paused in the debugger, they wait for its end (AfterCalls). An interval missed
// meanwhile, or by a busy computer, is left out
procedure TLfsUIProjectRunner.ScriptTimersDue(Sender: TObject);
var
  Timer: TLfsUIScriptTimer;
  Value: Variant;
  Ticks: Double;
  Id: Integer;
begin
  FDueTimer.Enabled := false;
  if FCallDepth > 0 then exit;
  Ticks := LfsClockTicks;
  while (FScriptTimers.Count > 0) and (TLfsUIScriptTimer(FScriptTimers[0]).Due <= Ticks) do
    begin
      Timer := FScriptTimers[0] as TLfsUIScriptTimer;
      Id := Timer.Id;
      // Before its call, in which clearInterval and an error find it as it goes on
      if Timer.Every = 0 then
        FScriptTimers.Delete(0)
      else
        begin
          FScriptTimers.Extract(Timer);
          if Timer.Due + Timer.Every > Ticks then
            AddScriptTimer(Timer, Timer.Due + Timer.Every)
          else
            AddScriptTimer(Timer, Ticks + Timer.Every);
        end;
      Call(ScriptTimerFunction, [Id], Value);
    end;
  WaitForScriptTimers;
end;

procedure TLfsUIProjectRunner.TellTrack(const Track: string);
var
  Value: Variant;
begin
  if (Track = '') or (Track = FTrackTold) or not Assigned(FExec) then exit;
  FTrackTold := Track;
  Call(ScriptEvents[seTrack].Name, [Track], Value);
end;

procedure TLfsUIProjectRunner.PlayerLeft(PLID: Byte);
var
  Value: Variant;
begin
  Exclude(FPlayers, PLID);
  Exclude(FWaiting, PLID);
  Exclude(FAiTaken, PLID);
  Exclude(FAiRefused, PLID);
  FShared.LetGo(Self, PLID);
  FCarFlags[PLID] := 0;
  Call(ScriptEvents[sePlayerLeave].Name, [PLID], Value);
end;

{ The project's hook }

procedure TLfsUIProjectRunner.ProjectConnected;
begin
  FServer := svNone;
  LoadScript;
  if not Project.Local then InSim.SendTiny(TINY_ISM, 1);
  Changed;
end;

procedure TLfsUIProjectRunner.ProjectDisconnected;
begin
  UnloadScript;
  FShared.DropValues(Self);
  Log('Disconnected from LFS');
  Changed;
end;

procedure TLfsUIProjectRunner.SessionStart(Session: TLfsUISession);
var
  Value: Variant;
begin
  Log(Format('Connection %d: session started', [Session.UCID]));
  Call(ScriptEvents[seSessionStart].Name, [Session.UCID], Value);
end;

procedure TLfsUIProjectRunner.SessionEnd(Session: TLfsUISession);
var
  Value: Variant;
begin
  Log(Format('Connection %d: session ended', [Session.UCID]));
  Call(ScriptEvents[seSessionEnd].Name, [Session.UCID], Value);
end;

procedure TLfsUIProjectRunner.Renamed(UCID: Integer; const Name, OldName: string);
var
  Value: Variant;
begin
  Call(ScriptEvents[sePlayerRename].Name, [UCID, Name, OldName], Value);
end;

procedure TLfsUIProjectRunner.ScreenShown(Session: TLfsUISession; Screen: TLfsUIScreen; Shown: boolean);
const
  States: array[boolean] of string = ('hidden', 'shown');
begin
  Log(Format('Connection %d: %s %s', [Session.UCID, Screen.Name, States[Shown]]));
  if Shown and (Screen.Kind = skMenu) then FShared.MenuShown(Self, Session.UCID);
end;

procedure TLfsUIProjectRunner.Pressed(Session: TLfsUISession; Button: TLfsButton; IsType: boolean;
  CFlags: Byte; const Text: string);
begin
  if IsType then
    Log(Format('Connection %d: typed "%s" in button %d', [Session.UCID, Text, Button.ClickID]))
  else
    Log(Format('Connection %d: clicked button %d of %s (%s)', [Session.UCID, Button.ClickID,
      Session.ScreenOf(Button.ClickID).Name, LfsClickFlagsText(CFlags)]));
end;

// /i run move comes here only when the project runs alone: a runner of several takes /i run before they hear of it
procedure TLfsUIProjectRunner.Command(Session: TLfsUISession; const Command, Params: string;
  var Handled: boolean);
var
  Value: Variant;
  Answer: string;
begin
  Log(Format('Connection %d: command %s %s', [Session.UCID, Command, Params]));
  if SameText(Command, LfsUIRunCommand) and FShared.MoveCommand(Params, Session.UCID, Answer) then
    begin
      Log(Answer);
      ScriptSendMessage(Session.UCID, Answer);
      Handled := true;
    end
  else if Call(ScriptEvents[seCommand].Name, [Session.UCID, Command, Params], Value) and not VarIsNull(Value) then
    Handled := Value;
end;

procedure TLfsUIProjectRunner.Placeholder(Session: TLfsUISession; const Name: string; var Value: string;
  var Found: boolean);
var
  Result: Variant;
begin
  if Call(ScriptEvents[sePlaceholder].Name, [Session.UCID, Name], Result) and not VarIsNull(Result) then
    begin
      Value := VarToStr(Result);
      Found := Value <> '';
    end;
end;

// The names in the actions are the script's
function TLfsUIProjectRunner.TakesMethods: boolean;
begin
  Result := true;
end;

function TLfsUIProjectRunner.Method(Session: TLfsUISession; Button: TLfsButton; const Name: string;
  CFlags: Byte; const Text: string): boolean;
var
  Value: Variant;
begin
  if not Call(Name, [Session.UCID, Button.ClickID, CFlags, Text], Value) then
    Log(Format('Button %d calls %s, which the script does not have', [Button.ClickID, Name]), true, lkError);
  Result := true;
end;

{ What the script calls }

// In host mode a message to the connection (IS_MTC), which LFS takes only while it hosts a server; else, in single
// player too, on this computer's screen (IS_MSL): its session is 0
procedure TLfsUIProjectRunner.ScriptSendMessage(UCID: Byte; const Text: string);
begin
  if InSim = nil then exit;
  if not Project.Local and (FServer = svHost) then
    InSim.SendMTC(UCID, Text)
  else if (UCID = 255) or (UCID = 0) then
    InSim.Console(Text);
end;

function TLfsUIProjectRunner.HasDataFolder: boolean;
begin
  Result := (FDataPath <> '') or (Project.FileName <> '');
end;

// The server the project's data is of, '' without one (TLfsInSim.DataName)
function TLfsUIProjectRunner.DataName: string;
begin
  if InSim <> nil then Result := InSim.DataName else Result := '';
end;

// The folder of files a user gives the project for every server, its layouts and images: they are looked for there when
// the server's own has none. '' without a server, when it is the project's own
function TLfsUIProjectRunner.GivenFolder: string;
begin
  if (FDataPath = '') and (DataName <> '') then Result := LfsUIDataFolder(Project.FileName) else Result := '';
end;

// The folder of the script's data, <project>.data beside the project's file and in it that of the server (DataName),
// with a path delimiter after it; Make: made when there is none
function TLfsUIProjectRunner.DataFolder(Make: boolean): string;
begin
  if FDataPath <> '' then
    Result := IncludeTrailingPathDelimiter(FDataPath)
  else if Project.FileName <> '' then
    Result := LfsUIDataFolder(Project.FileName, DataName)
  else
    raise ELfsUI.Create('The project has no file to keep data beside: save it first');
  if Make then ForceDirectories(Result);
end;

// The file of saveData / loadData's Name: <Name>.json in DataFolder (Make: made)
function TLfsUIProjectRunner.DataFile(const Name: string; Make: boolean): string;
var
  i: Integer;
begin
  if (Name = '') or (Length(Name) > 64) then raise ELfsUI.Create('A data name has 1 to 64 letters');
  for i := 1 to Length(Name) do
    if not LfsCharIn(Name[i], ['A'..'Z', 'a'..'z', '0'..'9', '_', '-']) then
      raise ELfsUI.CreateFmt('A data name has letters, digits, _ and - only, not ''%s''', [Name]);
  Result := DataFolder(Make) + Name + '.json';
end;

procedure TLfsUIProjectRunner.SetDatabase(const Value: TLfsDatabase);
begin
  if Value = FDatabase then exit;
  if Assigned(FDatabase) then FDatabase.RemoveFreeNotification(Self);
  FDatabase := Value;
  FDatabaseFile := '';
  if Assigned(FDatabase) then FDatabase.FreeNotification(Self);
end;

procedure TLfsUIProjectRunner.SetOutGauge(const Value: TLfsOutGauge);
begin
  if Value = FOutGauge then exit;
  CloseOuts;
  if Assigned(FOutGauge) then FOutGauge.RemoveFreeNotification(Self);
  FOutGauge := Value;
  if Assigned(FOutGauge) then FOutGauge.FreeNotification(Self);
  OpenOuts;
end;

procedure TLfsUIProjectRunner.SetOutSim(const Value: TLfsOutSim);
begin
  if Value = FOutSim then exit;
  CloseOuts;
  if Assigned(FOutSim) then FOutSim.RemoveFreeNotification(Self);
  FOutSim := Value;
  if Assigned(FOutSim) then FOutSim.FreeNotification(Self);
  OpenOuts;
end;

// OutGauge and OutSim on for a script that has onGauges or onPhysics
procedure TLfsUIProjectRunner.OpenOuts;

  // The script has the event, and there is a socket for it
  function Wanted(Event: TScriptEvent; Socket: TLfsOut; const Kind: string): boolean;
  begin
    Result := HasEvent(ScriptEvents[Event].Name);
    if Result and (Socket = nil) then
      begin
        Log(Format('%s never comes: %s has no %s', [ScriptEvents[Event].Name, Name, Kind]), true);
        Result := false;
      end;
  end;

  procedure Open(Socket: TLfsOut; Event: TLfsOutEvent; const Kind: string);
  begin
    Socket.Follow(Event, InSim);
    if Socket.Active then Log(Format('%s received on port %d', [Kind, Socket.Port]), true);
  end;

begin
  if Wanted(seGauges, FOutGauge, 'OutGauge') then Open(FOutGauge, GaugesReceived, 'Gauges');
  if Wanted(sePhysics, FOutSim, 'OutSim') then
    begin
      Open(FOutSim, PhysicsReceived, 'Physics');
      if FOutSim.Active and (FOutSim.Opts <> OSO_ALL) then
        Log(Format('LFS sends a part of the physics: set OutSim Opts to %x in its cfg.txt (it is %x)',
          [OSO_ALL, FOutSim.Opts]), true);
    end;
end;

procedure TLfsUIProjectRunner.CloseOuts;
begin
  if Assigned(FOutGauge) then FOutGauge.Unfollow(Self);
  if Assigned(FOutSim) then FOutSim.Unfollow(Self);
end;

// As GaugesReceived. OutSim does not tell the car: it is the one viewed, which InSim tells
procedure TLfsUIProjectRunner.PhysicsReceived(Sender: TObject; const Data);
var
  Physics: TLfsOutSimData absolute Data;
  Value: Variant;
  PLID: Byte;
begin
  if FDebugger.Paused then exit;
  if Assigned(FRace) then PLID := FRace.ViewPLID else PLID := 0;
  Call(ScriptEvents[sePhysics].Name, [PhysicsJson(Physics, PLID)], Value);
end;

// The dashboard as onGauges; dropped while the script is paused, as onTimer's ticks: they would fill the queue
procedure TLfsUIProjectRunner.GaugesReceived(Sender: TObject; const Data);
var
  Packet: OutGaugePack absolute Data;
  Value: Variant;
begin
  if FDebugger.Paused then exit;
  with Packet do
    Call(ScriptEvents[seGauges].Name, [PLID, Gear - 1, Speed * 3.6, RPM, Throttle, Brake, Clutch, Fuel * 100,
      BitNamesJson(ShowLights, LfsUILightNames)], Value);
end;

function TLfsUIProjectRunner.ScriptDatabase: TLfsDatabase;
begin
  if FDatabase = nil then raise ELfsUI.CreateFmt('%s has no Database: the script has none', [Name]);
  Result := FDatabase;
  // Naming no file, or the one given last: the project's (it follows the project)
  if (Result.FileName = '') or (Result.FileName = FDatabaseFile) then
    begin
      FDatabaseFile := DataFolder(true) + 'data.db';
      Result.FileName := FDatabaseFile;
    end;
  if not Result.Active then
    begin
      Result.Open;
      Log('Database ' + Result.FullFileName + ' opened');
    end;
end;

// The rows of an SQLite file in the data folder, beside the project's own database: on a connection of its own, which
// attaches that file alone and writes nothing
function TLfsUIProjectRunner.ScriptQueryFile(const FileName: string; const SQL: WideString;
  const Values: array of Variant): Variant;
var
  Path: string;
  Other: TLfsDatabase;
begin
  if not LfsPlainName(FileName) then
    raise ELfsUI.CreateFmt('dbQueryFile: a file is given by its name alone, not "%s"', [LfsToText(FileName)]);
  Path := '';
  if HasDataFolder then Path := LfsFileInEither(DataFolder, GivenFolder, FileName);
  Result := LfsJsJson('null');
  if not FileExists(Path) then exit;
  Other := TLfsDatabase.Create(nil);
  try
    Other.FileName := ':memory:';
    Other.Exec('ATTACH ? AS file', [Path]);
    Other.Exec('PRAGMA query_only = ON', []);
    Result := LfsJsJson(Other.QueryJson(SQL, Values, [doRestricted]));
  finally
    Other.Free;
  end;
end;

// The script's text exactly as it holds it, in UTF-8; a program that ends while it writes keeps the last one
procedure TLfsUIProjectRunner.ScriptSaveData(const Name: string; const Text: TLfsUtf8);
begin
  LfsWriteFile(DataFile(Name, true), Text);
end;

// PLID is an AI car to control: false when it is not in the race (it may have just left), an exception for a driver's.
// False too for an LFS before IS_AIC, which has the same InSim version: it shows an error for each
function TLfsUIProjectRunner.AiCar(PLID: Byte): boolean;
begin
  Result := PLID in FPlayers;
  if Result and (FCars[PLID].PType and PTYPE_AI = 0) then
    raise ELfsUI.CreateFmt('Car %d has a driver: only AI cars can be controlled', [PLID]);
  if Result then Result := Has('0.7F5', 'control of AI cars', 'aiControl, aiHelp and setAiInfoInterval do');
end;

// Whether this LFS has What, which came with the version Since; told once when it has not
function TLfsUIProjectRunner.Has(const Since, What, Functions: string): boolean;
begin
  Result := FLfsVersion >= Since;
  if Result or (Pos(What, FMissingTold) > 0) then exit;
  FMissingTold := FMissingTold + What;
  Log(Format('LFS %s has no %s (%s has): %s nothing', [FLfsVersion, What, Since, Functions]), true, lkError);
end;

// Args: plid, the camera's name (none: the one there is). Nothing for a car not in the race
procedure TLfsUIProjectRunner.ScriptViewCar(PLID: Byte; const Args: array of Variant);
var
  View: Integer;
begin
  View := VIEW_ANOTHER;
  if not VarIsNull(GivenArg(Args, 1)) then
    begin
      View := LfsNameIndex(VarToStr(Args[1]), LfsUIViewNames);
      if View < 0 then raise ELfsUI.CreateFmt('viewCar: there is no view "%s"', [VarToStr(Args[1])]);
    end;
  if not (PLID in FPlayers) then exit;
  if FShared.FFreeCamera then CarCamera(PLID, View) else InSim.SendSCC(PLID, View);
end;

// Out of the free view, whichever script put it there, to the car there was unless another one is given
procedure TLfsUIProjectRunner.CarCamera(PLID, View: Byte);
begin
  if FShared.FFreeCamera and (InSim <> nil) then InSim.SendCarCamera(PLID, View);
  FShared.FFreeCamera := false;
  FShared.FCameraBy := nil;
end;

// Args: an object with x, y, z and, when they are to be others, heading, pitch (0) and fov (60); then ms (none: 0)
procedure TLfsUIProjectRunner.ScriptSetCamera(const Args: array of Variant);
const
  Fields: array[0..5] of string = ('x', 'y', 'z', 'heading', 'pitch', 'fov');
  Needed = 3; // of them
  MaxPlace = 32767;
  MinFov = 10;
  MaxFov = 160;
var
  Values: TLfsJsValues;
  Camera: array[0..High(Fields)] of Double;
  i, Found: Integer;
  Ms: Double;
begin
  FillChar(Camera, SizeOf(Camera), 0);
  Camera[High(Fields)] := 60;
  Found := 0;
  Values := LfsJsOptions(Args[0], Fields, 'setCamera');
  for i := 0 to High(Fields) do
    if VarType(Values[i]) = varDouble then
      begin
        if i < Needed then Inc(Found);
        Camera[i] := Values[i];
      end
    else if not VarIsNull(Values[i]) then
      raise ELfsUI.CreateFmt('setCamera: %s is a number', [Fields[i]]);
  if Found < Needed then
    raise ELfsUI.Create('setCamera needs x, y and z: setCamera({ x, y, z, heading, pitch, fov }, ms)');
  for i := 0 to Needed - 1 do
    if Abs(Camera[i]) > MaxPlace then raise ELfsUI.CreateFmt('setCamera: %s is too far away', [Fields[i]]);
  if VarIsNull(GivenArg(Args, 1)) then Ms := 0 else Ms := Args[1];
  InSim.SendFreeCamera(Camera[0], Camera[1], Camera[2], Camera[3], Camera[4], EnsureRange(Camera[5], MinFov, MaxFov),
    Round(EnsureRange(Ms, 0, High(Word))));
  FShared.FFreeCamera := true;
  FShared.FCameraBy := Self;
end;

// Args: 'main' or 'layout'; the bulbs on, an array of their names (its JSON) or one name, none for LFS's own switching;
// the number of a layout's lights (none: every one)
procedure TLfsUIProjectRunner.ScriptSetLights(const Args: array of Variant);
var
  Kind, i, Bulb, ID: Integer;
  Data, Action: Byte;
  Text: string;
  Names: TStringList;
begin
  Kind := LfsNameIndex(VarToStr(Args[0]), LfsUILightKinds);
  if Kind < 0 then
    raise ELfsUI.CreateFmt('setLights: there are no lights "%s", only main and layout', [VarToStr(Args[0])]);
  Data := 0;
  Action := OCO_LIGHTS_UNSET;
  if not VarIsNull(GivenArg(Args, 1)) then
    begin
      Action := OCO_LIGHTS_SET;
      Text := VarToStr(Args[1]);
      if Copy(Text, 1, 1) = '[' then Text := Copy(Text, 2, Length(Text) - 2);
      Names := TStringList.Create;
      try
        Names.CommaText := Text;
        for i := 0 to Names.Count - 1 do
          begin
            Bulb := LfsNameIndex(Names[i], LfsUIBulbs[Kind]);
            if (Bulb < 0) or (Names[i] = '') then
              raise ELfsUI.CreateFmt('setLights: %s lights have no bulb "%s"', [LfsUILightKinds[Kind], Names[i]]);
            Data := Data or (1 shl Bulb);
          end;
      finally
        Names.Free;
      end;
    end;
  if VarIsNull(GivenArg(Args, 2)) then ID := 255 else ID := Args[2];
  if (ID <> 255) and ((ID < 0) or (ID > LfsUILayoutLights)) then
    raise ELfsUI.CreateFmt('setLights: a layout''s lights are numbered 0 to %d', [LfsUILayoutLights]);
  if Kind = 0 then
    InSim.SendLights(Action, OCO_INDEX_MAIN, 255, Data)
  else
    // The three kinds of them there are
    for i := AXO_START_LIGHTS1 to AXO_START_LIGHTS3 do
      InSim.SendLights(Action, i, ID, Data);
  FShared.FLightsBy := Self;
end;

// Data: its bytes, a JSON array. One LFS does not take, or takes in another size, is an exception and not sent, and so
// is what would end the connection, which the program and other projects use. Bytes left out at the end are 0
procedure TLfsUIProjectRunner.ScriptSendPacket(const Kind, Data: string);
var
  Packet: TLfsBuffer;
  i, Count, Size: Integer;
begin
  Count := LfsUIPacketBytes(Data, 'sendPacket', Packet);
  Packet[1] := Max(LfsNameIndex(Kind, ISP_NAMES), 0);
  if (Packet[1] = ISP_ISI) or (Packet[1] = ISP_TINY) and (Packet[3] = TINY_CLOSE) then
    raise ELfsUI.Create('sendPacket: this would end the connection, which is the program''s');
  i := 0;
  while (i <= High(TakenPackets)) and (TakenPackets[i].Kind <> Packet[1]) do
    Inc(i);
  if i > High(TakenPackets) then raise ELfsUI.CreateFmt('sendPacket: LFS takes no packet "%s"', [Kind]);
  with TakenPackets[i] do
    if Each > 0 then Size := Least + Packet[3] * Each else Size := Max((Count + 3) and not 3, Least);
  if (Count > Size) or (Size > TakenPackets[i].Most) then
    begin
      if Size > TakenPackets[i].Most then Size := TakenPackets[i].Most;
      raise ELfsUI.CreateFmt('sendPacket: this %s has %d bytes at most, not %d', [Kind, Size, Count]);
    end;
  if InSim = nil then exit;
  InSim.Send(Packet[1], Packet, Size);
  if Assigned(FOnSent) then FOnSent(ISP_NAMES[Packet[1]], PacketJson(Packet, Size));
end;

// Args: name, url, body, method, headers. The body and its method: a text or an object, sent with POST, none with GET.
// Only the host is logged: the rest of an address can be a secret (Discord's webhooks are)
procedure TLfsUIProjectRunner.ScriptWebRequest(const Name: string; const Url, Body: WideString;
  const Args: array of Variant);
var
  Host, Method, Headers, HeadersJson: string;
  Names: TStringList;
  Values: TLfsJsValues;
  i: Integer;
begin
  Host := LfsWebHost(Url);
  if Host = '' then raise ELfsUI.Create('webRequest: the address begins with https:// and has no spaces or name in it');
  if FWebHosts.Values[Host] = '' then
    raise ELfsUI.CreateFmt('webRequest: the script does not name %s: const WEB = false; // web: %0:s', [Host]);
  if FWebHosts.Values[Host] <> 'true' then
    raise ELfsUI.CreateFmt('webRequest: %s is not allowed in the project''s settings: ask for its constant first', [Host]);
  Method := UpperCase(VarToStr(GivenArg(Args, 3)));
  if Method = '' then
    if Body = '' then Method := 'GET' else Method := 'POST';
  if LfsNameIndex(Method, LfsWebMethods) < 0 then
    raise ELfsUI.CreateFmt('webRequest: "%s" is none of %s', [Method, LfsNameList(LfsWebMethods)]);
  if Length(LfsWideToUtf8(Body)) > LfsWebBodyMax then raise ELfsUI.Create('webRequest: the body is larger than 1 MB');
  Headers := '';
  HeadersJson := VarToStr(GivenArg(Args, 4));
  Names := TStringList.Create;
  try
    if Copy(HeadersJson, 1, 1) = '{' then Values := LfsJsFields(HeadersJson, Names);
    if (Names.IndexOf('Content-Type') < 0) and (Body <> '') then
      if (Body[1] = '{') or (Body[1] = '[') then
        Headers := 'Content-Type: application/json'
      else
        Headers := 'Content-Type: text/plain; charset=utf-8';
    for i := 0 to Names.Count - 1 do
      begin
        if (LastDelimiter(#13#10': ', Names[i]) > 0) or (LastDelimiter(#13#10, VarToStr(Values[i])) > 0) or
          SameText(Names[i], 'Host') then
          raise ELfsUI.CreateFmt('webRequest: the header %s cannot be sent', [Names[i]]);
        if Headers <> '' then Headers := Headers + #13#10;
        Headers := Headers + Names[i] + ': ' + VarToStr(Values[i]);
      end;
  finally
    Names.Free;
  end;
  if Assigned(FOnWebRequest) then
    begin
      if Copy(HeadersJson, 1, 1) <> '{' then HeadersJson := '{}';
      FOnWebRequest(Name, '{"url":' + LfsJsQuotedWide(Url) + ',"method":' + LfsJsQuoted(Method) + ',"headers":' +
        LfsToUtf8(HeadersJson) + ',"body":' + LfsJsQuotedWide(Body) + '}');
      exit;
    end;
  if FWeb = nil then
    begin
      FWeb := TLfsWeb.Create;
      FWeb.OnAnswer := WebAnswered;
    end;
  FWeb.Send(Name, Url, Method, Headers, LfsWideToUtf8(Body));
  Log(Format('Web: %s, to %s', [Name, Host]));
end;

procedure TLfsUIProjectRunner.WebAnswered(Sender: TObject; const Name: string; Status: Integer; const Text: WideString);
begin
  if Status = 0 then
    Log(Format('Web: %s, no answer: %s', [Name, LfsFromWide(Text)]), true, lkError)
  else
    Log(Format('Web: %s, answered %d', [Name, Status]));
  WebAnswer(Name, Status, Text);
end;

procedure TLfsUIProjectRunner.WebAnswer(const Name: string; Status: Integer; const Text: WideString);
var
  Value: Variant;
begin
  Call(ScriptEvents[seWebAnswer].Name, [Name, Status, Text], Value);
end;

// The place in Args 1 to 3: x, y and the heading (none: north); an exception of Caller's for one off the map
procedure PlaceArgs(const Args: array of Variant; const Caller: string; out X, Y, Heading: Double);
begin
  X := Args[1];
  Y := Args[2];
  if VarIsNull(GivenArg(Args, 3)) then Heading := 0 else Heading := Args[3];
  if IsNan(X + Y + Heading) or (Abs(X) > LfsPlaceMax) or (Abs(Y) > LfsPlaceMax) then
    raise ELfsUI.CreateFmt('%s: x and y are -%d to %1:d metres, heading is in degrees', [Caller, LfsPlaceMax]);
end;

// Args: plid, x, y, heading, repair (none: false). Nothing for a car not in the race
procedure TLfsUIProjectRunner.ScriptMoveCar(PLID: Byte; const Args: array of Variant);
var
  X, Y, Heading: Double;
  Repair: boolean;
begin
  PlaceArgs(Args, 'moveCar', X, Y, Heading);
  Repair := not VarIsNull(GivenArg(Args, 4)) and Boolean(Args[4]);
  if PLID in FPlayers then InSim.SendMoveCar(PLID, X, Y, Heading, Repair);
end;

// Args: kind (a name of LfsUIObjectKinds, or LFS's number of any other), x, y, heading, then an object with color, z
// (metres: the ground is looked for from there down) or flags, LFS's byte; one of loadLayout has the others too, which
// say nothing new. The object's number, 0 when LFS is too old
function TLfsUIProjectRunner.ScriptPlaceObject(const Args: array of Variant): Integer;
const
  Fields: array[0..6] of string = ('color', 'z', 'flags', 'kind', 'x', 'y', 'heading');
  Highest = 60; // metres, as Zbyte reaches
  Most = 600; // objects of a project: ten packets as it ends, which LFS takes at once
var
  X, Y, Heading: Double;
  Info: ObjectInfo;
  Given: TLfsJsValues;
begin
  PlaceArgs(Args, 'placeObject', X, Y, Heading);
  Info := LfsObjectAt(X, Y, Heading);
  Given := LfsJsOptions(GivenArg(Args, 4), Fields, 'placeObject', 'color, z, flags');
  if VarIsNumeric(Args[0]) then
    Info.Index := EnsureRange(Round(Double(Args[0])), 0, 255)
  else
    LfsUIObjectSet(Info, VarToStr(Args[0]), VarToStr(Given[0]), 'placeObject');
  if not VarIsNull(Given[1]) then Info.Zbyte := Round(EnsureRange(Double(Given[1]), 0, Highest) * 4);
  if not VarIsNull(Given[2]) then Info.Flags := EnsureRange(Round(Double(Given[2])), 0, 255);
  Result := 0;
  if not Has('0.8', 'layout objects by these kinds', 'placeObject does') then exit;
  if Length(FObjects) >= Most then raise ELfsUI.CreateFmt('placeObject: a project has %d objects at most', [Most]);
  Inc(FObjectNumber);
  Result := FObjectNumber;
  SetLength(FObjects, Length(FObjects) + 1);
  FObjects[High(FObjects)].Number := Result;
  FObjects[High(FObjects)].Info := Info;
  PutObject(PMO_ADD_OBJECTS, Info);
end;

// The layout Name: a file in the project's data folder, else in LFS's own, but for a test, which has nothing of LFS's
function TLfsUIProjectRunner.ScriptLoadLayout(const Name: string): Variant;
const
  Extension = '.lyt';
var
  Bytes: AnsiString;
  Objects: TLfsUILayoutObjects;
  Json: TLfsUtf8;
  i: Integer;
begin
  if not LfsPlainName(Name) then
    raise ELfsUI.CreateFmt('loadLayout: a layout is given by its name alone, not "%s"', [LfsToText(Name)]);
  Bytes := '';
  if HasDataFolder then Bytes := LfsFileBytes(LfsFileInEither(DataFolder, GivenFolder, Name + Extension));
  if (Bytes = '') and not ScriptRace.BuiltInCircuit and Assigned(ScriptRace.InSim) then
    Bytes := LfsFileBytes(ScriptRace.InSim.FindLfsFolder + 'data\layout\' + Name + Extension);
  Result := LfsJsJson('null');
  if Bytes = '' then exit;
  try
    Objects := LfsUILayoutRead(Bytes);
  except
    on E: ELfsUI do raise ELfsUI.CreateFmt('loadLayout: %s: %s', [LfsToText(Name), E.Message]);
  end;
  Json := '';
  for i := 0 to High(Objects) do
    begin
      if i > 0 then Json := Json + ',';
      Json := Json + LfsUIObjectJson(Objects[i]);
    end;
  Result := LfsJsJson('[' + Json + ']');
end;

// Args: the number of an object (one not there any more: nothing), none for all of the script's
procedure TLfsUIProjectRunner.ScriptRemoveObject(const Args: array of Variant);
var
  i, Kept: Integer;
begin
  Kept := 0;
  for i := 0 to High(FObjects) do
    if VarIsNull(GivenArg(Args, 0)) or (FObjects[i].Number = Args[0]) then
      PutObject(PMO_DEL_OBJECTS, FObjects[i].Info)
    else
      begin
        FObjects[Kept] := FObjects[i];
        Inc(Kept);
      end;
  SetLength(FObjects, Kept);
end;

// Sent with the others of the script's call, in their order
procedure TLfsUIProjectRunner.PutObject(Action: Byte; const Info: ObjectInfo);
begin
  if Action <> FPutAction then SendPutting;
  FPutAction := Action;
  SetLength(FPutting, Length(FPutting) + 1);
  FPutting[High(FPutting)] := Info;
end;

procedure TLfsUIProjectRunner.SendPutting;
begin
  if (Length(FPutting) > 0) and (InSim <> nil) then InSim.SendObjects(FPutAction, FPutting);
  FPutting := nil;
end;

// The number of the object of the script a car hit, null for another one or one that was moved
function TLfsUIProjectRunner.ObjectHit(const Packet: IS_OBH): Variant;
var
  i: Integer;
begin
  Result := LfsJsJson('null');
  for i := 0 to High(FObjects) do
    with FObjects[i] do
      if (Info.X = Packet.X) and (Info.Y = Packet.Y) and (Info.Index = Packet.Index) then Result := Number;
end;

procedure TLfsUIProjectRunner.DrawingProblem(const Text: string);
begin
  Log(Text, true, lkError);
end;

// Seen over an LFS on this computer only: not with the emulator, nor over the network. The race's InSim is the
// connection itself, the project's own one may be a part of it
procedure TLfsUIProjectRunner.ScriptDraw(const Name: string; X, Y: Double; const Shapes: string;
  const Json: TLfsUtf8);
var
  Lfs: TLfsInSim;
begin
  FDrawings.Draw(Name, X, Y, Shapes, Json);
  if not FDrew then
    begin
      FDrew := true;
      Lfs := InSim;
      if Assigned(FRace) and Assigned(FRace.InSim) then Lfs := FRace.InSim;
      if (FShared.FOverlay = nil) and Assigned(Lfs) and (Lfs.Peer = nil) and LfsIsLocalAddress(Lfs.Address) then
        if TLfsUIDrawingsOverlay.Available then
          FShared.FOverlay := TLfsUIDrawingsOverlay.Create(nil)
        else
          Log('This Windows cannot draw over LFS: draw shows nothing', true, lkError);
    end;
  // Whether LFS shows what programs draw is asked for each time the window comes; from then on LFS tells
  if Assigned(FShared.FOverlay) and not FShared.FOverlay.Active and (InSim <> nil) then
    begin
      FShared.FOverlay.Allowed := false;
      FShared.FOverlay.Hidden := false;
      InSim.SendTiny(TINY_SST, 1);
    end;
  FShared.DrawingsChanged;
end;
// An AI car the script drives or wants to be told of: LFS's driver has it back at a race start, or when the script
// unloads
procedure TLfsUIProjectRunner.TakeAiCar(PLID: Byte; const Inputs: array of AIInputVal);
begin
  Include(FAiTaken, PLID);
  InSim.SendAIC(PLID, Inputs);
end;

// Not one that another project drives: their inputs would mix. That is told once
procedure TLfsUIProjectRunner.DriveAiCar(PLID: Byte; const Inputs: array of AIInputVal);
var
  Driver: TLfsUIProjectRunner;
  i: Integer;
begin
  Driver := FShared.FAiDrivers[PLID];
  if Assigned(Driver) and (Driver <> Self) then
    begin
      if not (PLID in FAiRefused) then
        Log(Format('%s drives car %d: aiControl does nothing for it', [Driver.Title, PLID]), true);
      Include(FAiRefused, PLID);
      exit;
    end;
  FShared.FAiDrivers[PLID] := Self;
  TakeAiCar(PLID, Inputs);
  for i := 0 to High(Inputs) do
    if Inputs[i].Input = CS_STOP_CONTROL then FShared.LetGo(Self, PLID);
end;

// The AI cars the script drove: no more told of, and stopped by their drivers. They would drive on as they were left.
// One that another project drives or is told of goes on so. While the program disconnects LFS still takes it
procedure TLfsUIProjectRunner.ReleaseAiCars;
var
  PLID: Integer;
  Inputs: array[0..1] of AIInputVal;
begin
  FillChar(Inputs, SizeOf(Inputs), 0);
  Inputs[0].Input := CS_REPEAT_AI_INFO;
  Inputs[1].Input := CS_STOP_CONTROL;
  for PLID := 0 to 255 do
    if (PLID in FAiTaken) and (InSim <> nil) then
      if not FShared.OthersHave(Self, PLID) then
        InSim.SendAIC(PLID, Inputs)
      else if FShared.FAiDrivers[PLID] = Self then
        InSim.SendAIC(PLID, CS_STOP_CONTROL);
  FAiTaken := [];
  FAiRefused := [];
  FShared.LetGo(Self);
end;

function LfsUIAiControlIndex(const Name, Caller: string): Integer;
begin
  Result := 0;
  while (Result <= High(LfsUIAiControls)) and not SameText(LfsUIAiControls[Result].Name, Name) do Inc(Result);
  if Result > High(LfsUIAiControls) then raise ELfsUI.CreateFmt('%s: there is no control "%s"', [Caller, Name]);
end;

// Control with the value Given (by its kind) as LFS takes it, for Time
function AiControlInput(const Control: string; const Given: Variant; Time: Byte): AIInputVal;
var
  i: Integer;
  Choices: TStringList;
begin
  i := LfsUIAiControlIndex(Control, 'aiControl');
  Result.Time := Time;
  Result.Input := LfsUIAiControls[i].Input;
  Result.Value := 0;
  with LfsUIAiControls[i] do
    begin
      if VarIsNull(Given) and (Kind in [akPart, akSides, akSwitch, akNames]) then
        raise ELfsUI.CreateFmt('aiControl: "%s" needs a value', [Name]);
      case Kind of
        akPart: Result.Value := Round(EnsureRange(Double(Given), 0, 1) * 65535);
        akSides: Result.Value := 32768 + Round(EnsureRange(Double(Given), -1, 1) * 32767);
        akSwitch: if Boolean(Given) then Result.Value := 3 else Result.Value := 2;
        akGear:
          if VarIsNull(Given) then
            Result.Value := LfsAiSequential
          else
            Result.Value := EnsureRange(Round(Double(Given)) + 1, 0, LfsAiSequential - 1);
        akHold: if VarIsNull(Given) then Result.Value := 1 else Result.Value := Integer(Round(Double(Given)));
        akNames:
          begin
            Choices := TStringList.Create;
            try
              Choices.CommaText := Names;
              for i := 0 to Choices.Count - 1 do
                if SameText(Choices.ValueFromIndex[i], VarToStr(Given)) then Result.Value := StrToInt(Choices.Names[i]);
            finally
              Choices.Free;
            end;
            if Result.Value = 0 then
              raise ELfsUI.CreateFmt('aiControl: "%s" has no "%s"', [Name, VarToStr(Given)]);
          end;
      end;
    end;
end;

// Args: plid, then a control's name, its value and for how many ms (none: until it is given again); or an object with
// several controls (its JSON) and the ms of them all, which go out together. One that is wrong: nothing is sent
procedure TLfsUIProjectRunner.ScriptAiControl(PLID: Byte; const Args: array of Variant);

  function TimeArg(i: Integer): Byte;
  begin
    if VarIsNull(GivenArg(Args, i)) then Result := 0 else Result := AiTime(Args[i]);
  end;

var
  Names: TStringList;
  Values: TLfsJsValues;
  Inputs: TLfsAiInputs;
  i: Integer;
begin
  Names := TStringList.Create;
  try
    if Copy(VarToStr(Args[1]), 1, 1) = '{' then
      begin
        Values := LfsJsFields(Args[1], Names);
        if Names.Count > AIC_MAX_INPUTS then
          raise ELfsUI.CreateFmt('aiControl: %d controls at once, not %d', [AIC_MAX_INPUTS, Names.Count]);
        SetLength(Inputs, Names.Count);
        for i := 0 to High(Inputs) do
          Inputs[i] := AiControlInput(Names[i], Values[i], TimeArg(2));
      end
    else
      begin
        SetLength(Inputs, 1);
        Inputs[0] := AiControlInput(VarToStr(Args[1]), GivenArg(Args, 2), TimeArg(3));
      end;
  finally
    Names.Free;
  end;
  if (Length(Inputs) > 0) and AiCar(PLID) then DriveAiCar(PLID, Inputs);
end;

// The car updates (IS_MCI, onCarUpdate) every Ms ms, as LFS takes it: a multiple of 10 from 10 to
// 8000; 0 or less: the InSim's own interval (its UpdateRate) again. LFS sends them to the whole
// program, so the race (its map, the race queries) follows the same interval.
procedure TLfsUIProjectRunner.ScriptSetCarUpdateInterval(Ms: Integer);
begin
  if (InSim = nil) or not Connected then exit;
  if Ms <= 0 then
    begin
      InSim.SendNLI(0);
      FCarIntervalSet := false;
      Log('Car updates at the program''s own interval');
      exit;
    end;
  Ms := Round(Ms / 10) * 10;
  if Ms < 10 then Ms := 10;
  if Ms > 8000 then Ms := 8000;
  InSim.SendNLI(Ms);
  FCarIntervalSet := true;
  Log(Format('Car updates every %d ms', [Ms]));
end;

end.
