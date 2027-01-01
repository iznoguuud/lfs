{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsUIProjectRunner;

{$INCLUDE .\LfsDefines.inc}

// TLfsUIProjectRunner: runs projects of LfsUI Studio, one or several at once, over one connection to LFS. Which ones,
// its Runnable tells: a TLfsUIProjectGroup, or a TLfsUIProject alone. Game and Race are the program's, one each,
// shared by all of them. Every project has a run (TLfsUIProjectRun), which runs its script: JavaScript, by
// quickjs-ng through LfsJs (LfsJs.dll beside the program).
// The projects cannot all use Game as it is: two number their buttons alike, want the car updates at another rate or
// decide on the same join request. So each has a game of its own (TLfsBaseGame), behind which this component
// stands between it and Game:
// - Buttons: LFS's IDs are shared out (TLfsButtonIDs). A click or a text typed goes to the project whose button it is.
// - Car updates: Game asks for them as often as the project that wants the most; each gets them at its own rate.
// - A join request goes to the projects that have onJoinRequest. One that says no keeps the driver out.
// - The answer to a project's request goes to that project alone. Everything else LFS sends goes to all.
// - The projects can tell each other messages and share values (TLfsUIShared).
// - What there is one of in LFS (the camera, the start lights) follows the project that set it last, an AI car stays
//   with the first one that drives it, a player has one menu open (TLfsUIShared), and HUDs that cover each other are
//   told as the projects start.
// A project that is closed takes its buttons along; the others go on.
// Connect goes on trying while there is no LFS, or its connection is lost, until Disconnect (Waiting).
// /i run in LFS (or !run) switches the projects and changes their settings (Command): the projects do not hear of it. The
// settings have a menu there too (LfsUISettingsMenu). What is changed is in the project's settings.ini at once; its script
// is loaded again with it at once, or once no race runs (NewSettings), as it forgets what it has only in memory.
// A TLfsGameRecorder linked to it records its runs, for TLfsGamePlayer.
//
// What a project's script is given is in LfsUIScript, how it runs in LfsUIScriptRun, what its functions do in the units
// of their subjects. Here they come together (HostCall), with the events (RacePacket). LfsJsApi.md is the guide.

interface

uses
  Windows, SysUtils, StrUtils, Classes, Contnrs, Variants, Math, InSim, LfsTypes, LfsClock, LfsCommands, LfsGame, LfsUI,
  LfsUIProject, LfsUISessions, LfsRace, LfsTrack, LfsJs, LfsConfig, LfsOutSim, LfsUISettings, LfsUIPlayers,
  LfsUIRaceWatch, LfsUIPacketFields, LfsUIRecording, LfsUIIncident, LfsUIScript, LfsUIScriptValues, LfsUIScriptRun,
  LfsUIScriptCars,
  LfsUIScriptLayout, LfsUIFiles, LfsUIScriptFiles, LfsUIScriptData, LfsUIScriptSounds, LfsUIScriptWeb;

type
  // The server LFS is on (IS_ISM, asked for with Game.Host only): none known (single player), another computer's, its
  // own
  TLfsUIServer = (svNone, svGuest, svHost);

  TLfsUIProjectRun = class;
  TLfsUIProjectRunner = class;

  // One of a runner's projects, on or off: there as long as it is one of them, its Debugger too. While it is open,
  // which is read and running or waiting for LFS, it has a game and a TLfsUI of its own (FParts, else nil)
  TLfsUIProjectRun = class(TLfsUIScriptRun)
  private
    FRunner: TLfsUIProjectRunner;
    FParts: TComponent; // the owner of FGame, FUI and these
    FOpen: boolean; // its game is connected (IS_ISI)
    FInterval: Integer; // ms between the car updates it asked for
    FWaited: Integer; // ms since it had one
    FUpdated: boolean; // the car update LFS is sending is for it too
    FAsked: set of Byte; // the connections whose join request waits for its answer
    FWantsLinks: boolean; // its script names contactLink
    FNotSentTold: set of Byte; // the packets told once since it is connected (PacketNotSent)
    FTold: TLfsRepeats; // the script's lines (ScriptLine)
    FCounted: boolean; // FSettingCount and FChosenCount are those of its files
    FSettingCount: Integer;
    FChosenCount: Integer;
    FNewSettings: boolean; // ... which its script does not have yet: it was loaded before
    FSource: string; // the script as it was loaded, with the values of its settings
    FFileScript: string; // ... as its file had it, FFileSize bytes written at FFileTime (Settings)
    FFileTime, FFileSize: Int64;
    FRacing: boolean; // a race runs, not the race setup screen (LFS tells it)
    FWaiting: set of Byte; // the cars that joined while none runs, until one starts
    FCarFlags: array[Byte] of Byte; // the CCI_ bits the script was told of (onCarFlag)
    // The parts of its script's functions, by their subject
    FCars: TLfsUIScriptCars;
    FLayout: TLfsUIScriptLayout;
    FFiles: TLfsUIScriptFiles;
    FData: TLfsUIScriptData;
    FSounds: TLfsUIScriptSounds;
    FWeb: TLfsUIScriptWeb;
    FServer: TLfsUIServer;
    FAdminsAsked: boolean; // the script asked who is an admin: LFS is asked again every AdminSeconds
    FAdminTicks: Integer; // seconds since it was
    FTimer: TLfsTimer; // the script's Timer, every second while it is loaded
    FTrackTold: string; // the track the script was told of (onTrack)
    FKnownTold: array[Byte] of string; // ... by session, the key and the player name (onPlayerKnown)
    FWatch: TLfsUIRaceWatch; // the events LFS sends no packet for
    FOnSent: TLfsUIToldEvent;
    FLabels: TStringList; // a screen's {name}s the script was asked for, <language>|<name>, sorted; their texts in
    FLabelTexts: TStringList; // ... this one, LfsUITextStart for one that is no text of the script
    procedure GamePacket(const Packet);
    procedure GameSent(Sender: TObject; const Packet; Len: Integer);
    function WatchOnly: boolean;
    procedure ScriptLine(const Text: string);
    procedure NotSent(const What: string);
    procedure PacketNotSent(const Packet);
    procedure ServerKnown(const Packet: IS_ISM);
    procedure JoinRequested(const Car: IS_NPL);
    procedure RacePacket(const Packet);
    procedure TellPacket(const Packet);
    function RacePlayer(PLID: Byte; out Player: PLfsDriver): boolean;
    procedure FlagsChanged(PLID, Info: Byte);
    procedure TellSession(Session: TLfsUISession);
    procedure TimerTick(Sender: TObject);
    procedure TellTrack(const Track: string);
    procedure PlayerLeft(PLID: Byte);
    procedure RaceNews(News: TLfsUIRaceNews; const Values: array of Variant);
    function AlongTrack(X, Y: Double): Double;
    function BestsOf(PLID: Byte): string;
    function IsHere: boolean;
    function DriverKey(PLID: Byte): string;
    procedure TakeUser(Session: TLfsUISession);
    procedure TellKnown(Session: TLfsUISession);
    function TextOf(const Who, Text: Variant; ByUCID: boolean): string;
    function WithTexts(const Who: Variant; const Text: string; ByUCID: boolean): string;
    // What the longer ones of LfsUIFunctions do (HostCall)
    procedure ScriptSendMessage(UCID: Byte; const Text: string; Sound: Byte = SND_SILENT);
    procedure ScriptSendPacket(const Kind, Data: string);
    procedure TellOuts;
    procedure PhysicsReceived(const Physics: TLfsOutSimData);
    procedure ScriptWatchPlace(const Name: string; const Given: Variant);
    procedure DrawingProblem(const Text: string);
    procedure GaugesReceived(const Packet: OutGaugePack);
    procedure CountSettings;
    function Open: boolean;
    function ReadFile: boolean;
    procedure Start;
    procedure EndRun;
    procedure Close;
    procedure GameError(Sender: TObject; const ErrorMessage: string);
    function Needs: TLfsGameNeeds;
  protected
    function ScriptAsSet: string; override;
    procedure ScriptLoads(const Source: string); override;
    procedure ScriptLoaded; override;
    procedure ScriptGone; override;
    procedure CallsEnded; override;
    function DataName: string; override;
    procedure Changed(Sender: TObject = nil); override;
    procedure TellAnew; override;
    // The script loads when the project connects and unloads when it has disconnected, after the sessions ended (their
    // onSessionEnd)
    procedure Connected; override;
    procedure Disconnected; override;
    procedure SessionStart(Session: TLfsUISession); override;
    procedure SessionEnd(Session: TLfsUISession); override;
    procedure Named(Session: TLfsUISession); override;
    procedure Renamed(UCID: Integer; const Name, OldName: string); override;
    procedure ScreenShown(Session: TLfsUISession; Screen: TLfsUIScreen; Shown: boolean); override;
    procedure Pressed(Session: TLfsUISession; Button: TLfsButton; IsType: boolean; CFlags: Byte;
      const Text: string); override;
    procedure Command(Session: TLfsUISession; const Command, Params: string;
      var Handled: boolean); override;
    procedure Placeholder(Session: TLfsUISession; const Name: string; var Value: string;
      var Found: boolean); override;
    function TextFor(Session: TLfsUISession; const Text: string): string; override;
    function LabelFor(Session: TLfsUISession; const Name: string; out Text: string): boolean;
    procedure ClearLabels;
    procedure Method(Session: TLfsUISession; Button: TLfsButton; const Name: string; IsType: boolean; CFlags: Byte;
      const Text: string); override;
  public
    constructor Create(Runner: TLfsUIProjectRunner; Project: TLfsUIProject; Number: Integer);
    destructor Destroy; override;
    function IsOpen: boolean;
    // What it does now: 'running', 'off' ...; '' while nothing is to run
    function State: string;
    // Its number in the list, name and state
    function Line: string;
    // Read again from its file, or read and run when it could not be before
    procedure Reload;
    // Its settings with the values chosen, read from its files; the caller frees them, and calls Reload after it saved
    // them. An exception for a project that cannot be read
    function Settings: TLfsUISettings;
    // How many settings it has, and for how many another value than the project's own was chosen; none when it cannot
    // be read. Counted once, and again after it was read again
    function SettingCount: Integer;
    function ChosenCount: Integer;
    // '5, 2 changed', '' for none; InWords: '5 settings, 2 changed', 'no settings'
    function SettingsText(InWords: boolean = false): string;
    // For who asks in LFS: how many there are and the names of those that can be changed there; the setting Name, a line
    // with its value and one with what it is and can be
    function SettingNames: string;
    function SettingText(const Name: string): string;
    // Text, as typed by the player By, made the value of the setting Name and kept in its file: true, with the line for
    // the log and the player in Told; else Told says why not. The script has it from its next loading on (NewSettings)
    function ChangeSetting(const Name, Text, By: string; out Told: string): boolean;
    property NewSettings: boolean read FNewSettings;
    // The number of the project's button that has ID in LFS (TLfsButtonIDs), -1 for none of its; and back
    // It runs on a copy of its data, made now in Folder (with its path delimiter), what the players chose with it; '': on
    // its own data again. Not while its script is loaded; who gave Folder deletes it
    procedure CopyDataTo(const Folder: string);
    function ButtonOf(ID: Integer): Integer;
    function LfsButtonOf(ClickID: Integer): Integer;
    procedure HostCall(Sender: TObject; Id: Integer; const Args: array of Variant; var Value: Variant); override;
    procedure Log(const Text: string; Script: boolean = false; Kind: TLfsLogKind = lkPlain); override;
    function Race: TLfsRace; override;
    function TakesCar(PLID: Byte): boolean; override;
    property Data: TLfsUIScriptData read FData;
    property Sounds: TLfsUIScriptSounds read FSounds;
    property Web: TLfsUIScriptWeb read FWeb;
    // What is wrong with the texts the script gave setTexts, a line each: languages one has not, other {names} in one
    function TextProblems: string;
    // A packet the script sent (sendPacket): its name and its bytes, a JSON array
    property OnSent: TLfsUIToldEvent read FOnSent write FOnSent;
  end;

  TLfsUIProjectRunner = class(TComponent, ILfsUIProjectsFollower, ILfsGameFollower)
  private
    FGame: TLfsBaseGame;
    FRace: TLfsRace;
    FRunnable: ILfsUIRunnable;
    FRuns: TObjectList; // of TLfsUIProjectRun, one for each project of FRunnable, in their order
    FIDs: TLfsButtonIDs; // of all projects
    FShared: TLfsUIShared; // ...
    FIncidents: TLfsUIIncidentWatch; // for contactLink, given all while a project wants it
    FVersion: IS_VER; // LFS's
    FRunning: boolean; // connected by Connect: before, what Game gets is another component's
    FAnswered: boolean; // LFS sent FVersion
    FWanted: boolean; // Connect was called, Disconnect not yet
    FOverlapsTold: boolean; // since then
    FRetry: TLfsTimer; // looks for LFS again
    FRetryInterval: Integer;
    FLogNames: boolean;
    FLogMessages: boolean;
    FSwitches: boolean;
    FAdminAsked: TObjectList; // of TAdminAsk: what waits for LFS's word on who wants it
    FMenu: TLfsUISessions; // a TLfsUISettingsMenu, nil until somebody opens it
    FRaceKind: Byte; // what runs, as LFS told it last (IS_STA.RaceInProg)
    FSettle: TLfsTimer; // for SettingsDue: not in a call of a script, whose project would be read again under it
    FTyping: boolean; // the command comes from TypeLine: whoever typed it does not see LFS
    FInterval: Integer; // ms between the car updates LFS sends
    FRequests: array[Byte] of record // whose request has this ReqI in LFS, and which it had there
      Run: TLfsUIProjectRun;
      ReqI: Byte;
    end;
    FOnLog: TLfsLogEvent;
    FOnScriptLog: TLfsLogEvent;
    FOnChange: TNotifyEvent;
    FOnSessionStart, FOnSessionEnd: TLfsUISessionEvent;
    FOnShow, FOnHide: TLfsUIScreenEvent;
    FOnClick: TLfsUIScreenClickEvent;
    FOnType: TLfsUIScreenTypeEvent;
    FOnPlaceholder: TLfsUIPlaceholderEvent;
    FOnCommand: TLfsUICommandEvent;
    FNumbers: Integer; // the next project's Number
    FHasStandIn: boolean;
    FOwnGame: TLfsBaseGame; // meanwhile
    FRaceGame: TLfsBaseGame; // ... and that of FRace
    function GetTap: TLfsUIRecordingWriter;
    procedure SetTap(const Value: TLfsUIRecordingWriter);
    procedure NoteName(Run: TLfsUIProjectRun; const FileName: string);
    procedure FollowGame;
    procedure SetGame(const Value: TLfsBaseGame);
    procedure SetRace(const Value: TLfsRace);
    procedure SetRunnable(const Value: ILfsUIRunnable);
    procedure ProjectChange(Project: TLfsUIProject; Change: TLfsUIProjectChange; const Value: string; Done: boolean);
    procedure TakeProjects(Change: TLfsUIProjectChange);
    function GetRun(Index: Integer): TLfsUIProjectRun;
    function DataName: string;
    function RunOf(Client: TLfsBaseGame): TLfsUIProjectRun;
    procedure Received(Run: TLfsUIProjectRun; const Data; Len: Integer);
    procedure Told(Sender: TObject; const Text: string; Kind: TLfsLogKind);
    procedure Changed;
    function TryConnect: boolean;
    procedure Lost(Answered: boolean);
    procedure Retry(Sender: TObject);
    procedure Reached(Sender: TObject; Reached: boolean);
    function CommandTyped(const Packet): boolean;
    procedure MayDo(UCID: Byte; const By, Text: string; Ask: TObject);
    function AdminTold(const Packet: IS_NCN): boolean;
    procedure ForgetAsked(UCID: Integer = -1);
    function RunNamed(const Text: string; out Rest: string): TLfsUIProjectRun;
    procedure Say(UCID: Byte; const Text: string);
    procedure Answer(UCID: Byte; const Text: string);
    procedure SettingCommand(Run: TLfsUIProjectRun; const Text: string; UCID: Byte; const By: string);
    procedure MenuSent(Sender: TObject; const Packet; Len: Integer);
    function NeedButton(Run: TLfsUIProjectRun; ClickID: Integer; out LfsID: Byte): TLfsButton;
    procedure CloseMenu;
    procedure SettingsDue(Sender: TObject);
    procedure SettleAtStart(const Packet: IS_RST);
    procedure TellOverlaps(Run: TLfsUIProjectRun = nil);
    procedure Join(Run: TLfsUIProjectRun);
    procedure Closed(Run: TLfsUIProjectRun);
    procedure Greet(Run: TLfsUIProjectRun);
    procedure Pass(Run: TLfsUIProjectRun; const Packet);
    procedure PassToAll(const Packet);
    procedure MessageReceived(const Packet: IS_MSO);
    procedure ForProjects(const Packet);
    function LinksWanted: boolean;
    function RequestOf(Run: TLfsUIProjectRun; ReqI: Byte): Byte;
    procedure GamePacket(const Packet);
    procedure GameNotice(Notice: TLfsGameNotice; Data: Pointer);
    function GameNeeds: TLfsGameNeeds;
    procedure CarsUpdated(const Packet: IS_MCI);
    procedure SetInterval;
    procedure JoinRequested(const Car: IS_NPL);
    procedure JoinAnswered(Run: TLfsUIProjectRun; UCID: Byte; Allow: boolean);
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    // A run for each project of Runnable, at the same place; that of a project, nil for one that is none of them
    function RunCount: Integer;
    property Runs[Index: Integer]: TLfsUIProjectRun read GetRun;
    function RunFor(Project: TLfsUIProject): TLfsUIProjectRun;
    // How many run now
    function RunningCount: Integer;
    // The projects not read yet read; true when there is one to run. Connect does it too
    function ReadProjects: boolean;
    // Game connected, then the projects that are on run, if any; true when connected. Until then this takes no part in
    // what others do with Game, whose connection this ends. Without an LFS that answers, and when its connection is
    // lost, it tries again every RetryInterval ms, until Disconnect
    function Connect: boolean;
    procedure Disconnect;
    function Connected: boolean;
    function Waiting: boolean;
    // What stands behind /i run, typed by UCID, the player By: nothing (the list), or a project's name or number, and
    // after it nothing or on, off, reload, settings, or a setting's name and its new value. The answer goes to the one
    // who typed it
    procedure Command(const Text: string; UCID: Byte = 0; const By: string = '');
    // Does it for UCID, once LFS has told that they are an admin (nobody is asked for 0): the Command Text, or without one
    // what the menu of the settings wants (Ask, freed here)
    procedure AskAdmin(UCID: Byte; const Text: string; Ask: TObject = nil);
    // The menu of the settings on the player's screen: every project, or that of Run
    procedure ShowSettings(UCID: Byte; Run: TLfsUIProjectRun = nil);
    // A race or a qualifying runs, not LFS's race setup screen
    function Racing: boolean;
    // The scripts of the projects with NewSettings loaded with them soon, but while a race runs, and of those whose
    // settings are open in the menu
    procedure SettleSettings;
    // A line as if this computer's player, on a host the host itself, had typed it in LFS: a command of the projects
    // (/i name, or with the game's Prefix), one of LFS's, or a line of the chat. What is answered in the next seconds
    // is logged. An exception when it is not connected, the line is longer than LFS takes, or, with ProjectsOnly, is no
    // command of the projects
    procedure TypeLine(const Text: string; ProjectsOnly: boolean = false);
    // A button of Run's project, by the project's own number, clicked as if this computer's player had done it in LFS,
    // or Text typed in it; what is answered is logged as for TypeLine. An exception when it is not on their screen, or
    // not one to click, or to type in
    procedure Click(Run: TLfsUIProjectRun; ClickID: Integer; CFlags: Byte = ISB_LMB);
    procedure TypeIn(Run: TLfsUIProjectRun; ClickID: Integer; const Text: string);
    // Every project read again from its file
    procedure Reload;
    // Another game in the place of Game and of Race's, with the settings of Game, until DropStandIn: for a test
    procedure TakeStandIn(StandIn: TLfsBaseGame);
    procedure DropStandIn;
    property HasStandIn: boolean read FHasStandIn;
    // Records the runs: Game and the projects; told as one ends. nil for none
    property Tap: TLfsUIRecordingWriter read GetTap write SetTap;
    property Shared: TLfsUIShared read FShared;
  published
    // What it runs: a TLfsUIProjectGroup, or a TLfsUIProject. A project that comes while it is connected runs at once,
    // one that goes ends, as when it is switched on or off. One with ReadAtRun is read by Connect
    property Runnable: ILfsUIRunnable read FRunnable write SetRunnable;
    // The one connection to LFS, or a TLfsGameEmulator in its place, no TLfsGamePlayer. Its Flags, Prefix, UpdateRate
    // ... are every project's
    property Game: TLfsBaseGame read FGame write SetGame;
    // What the scripts ask about the race: a TLfsRace on Game, that of a map too; without one those functions throw.
    property Race: TLfsRace read FRace write SetRace;
    // A line for every event of the runs: connecting, the sessions, the screens shown and hidden, the buttons clicked
    // and the texts typed, commands, the scripts' lines and errors (lkError), each after its project's name and a colon
    // (LogNames). OnScriptLog has the scripts' own alone: their log() lines, loading, errors, the debugger's pauses
    property OnLog: TLfsLogEvent read FOnLog write FOnLog;
    property OnScriptLog: TLfsLogEvent read FOnScriptLog write FOnScriptLog;
    // The projects are others, one begins or ends to run, or the connection
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
    // 0: it does not try again, and a lost connection is the end of the run
    property RetryInterval: Integer read FRetryInterval write FRetryInterval default 5000;
    // Before the projects' lines of the log
    property LogNames: boolean read FLogNames write FLogNames default true;
    // Every message LFS writes on its screen in the log, the chat too, each an lkMessage: with its colours. Without it only the answers to a line typed at the
    // program (TypeLine)
    property LogMessages: boolean read FLogMessages write FLogMessages default false;
    // Players can list the projects and switch them, by /i run (Command). Without it that is a command like others, but
    // for move and units
    property Switches: boolean read FSwitches write FSwitches default true;
    // For a program that shows screens without a script, or does more than the script: each comes behind the script's
    // own. Session.Project tells the project
    property OnSessionStart: TLfsUISessionEvent read FOnSessionStart write FOnSessionStart;
    property OnSessionEnd: TLfsUISessionEvent read FOnSessionEnd write FOnSessionEnd;
    // A screen came on or went off a connection's screen
    property OnShow: TLfsUIScreenEvent read FOnShow write FOnShow;
    property OnHide: TLfsUIScreenEvent read FOnHide write FOnHide;
    // A button of a screen clicked, a text typed: after the element's actions
    property OnClick: TLfsUIScreenClickEvent read FOnClick write FOnClick;
    property OnType: TLfsUIScreenTypeEvent read FOnType write FOnType;
    // A placeholder that no value gives
    property OnPlaceholder: TLfsUIPlaceholderEvent read FOnPlaceholder write FOnPlaceholder;
    // A command typed; Handled leaves out the screen of that command
    property OnCommand: TLfsUICommandEvent read FOnCommand write FOnCommand;
  end;

// The settings of the project in FileName, with the values chosen for the server DataName; the caller frees them. An
// exception for a project that cannot be read
function LfsUIProjectSettings(const FileName, DataName: string): TLfsUISettings;

implementation

uses
  LfsUISettingsMenu;

type
  // A command, or what the menu of the settings wants (Ask), by somebody of whom LFS is asked whether they are an admin
  TAdminAsk = class
    UCID: Byte;
    Text: string;
    Ask: TObject;
    destructor Destroy; override;
  end;

const
  LfsUIRunCommand = 'run'; // /i run, the runners' own command
  LfsUISettingsWord = 'settings'; // ... of the settings
  NoSetting = '%s has no setting %s';
  // The same whether one was chosen or not
  GuardedText = '%s: %s is a key or an address on the web: it is told and changed only at the computer this runs on';
  // IS_STA.RaceInProg
  RaceNone = 0;
  RaceRuns = 1;
  RaceQualifying = 2;
  // ReqIs given to the projects' requests. Those below are Game's own and its other components', whose answers every
  // project may use (the players TLfsRace asks for)
  FirstRequest = 32;
  OthersRequest = 1;
  AdminRequest = 2; // this component's: who are the admins now?
  // When LFS ends a connection without a word, as with a wrong admin password: no use in trying often
  RefusedInterval = 60000;
  // The events of TLfsUIRaceWatch
  RaceNewsEvents: array[TLfsUIRaceNews] of TLfsUIEvent = (seGap, seBestLap, seBestSplit, seIdle, seSpin,
    sePlace);

  // Of a game with WatchOnly: a script's line that comes again before so many ms without it is not told anew
  QuietLine = 30000;
  // ... a packet that is not sent is told in these words, one of those sent again and again once
  NotSentKinds: array[0..9] of record
    Kind: Byte;
    What: string;
    Once: boolean;
  end = ((Kind: ISP_BTN; What: 'its screens'; Once: true), (Kind: ISP_AIC; What: 'the controls of an AI car'; Once: true),
    (Kind: ISP_CPP; What: 'the camera''s place'; Once: true), (Kind: ISP_SCC; What: 'the car to look at'; Once: true),
    (Kind: ISP_OCO; What: 'start lights'; Once: true), (Kind: ISP_JRR; What: 'a car put somewhere else'),
    (Kind: ISP_PLH; What: 'handicaps'), (Kind: ISP_REO; What: 'the order of the grid'),
    (Kind: ISP_AXM; What: 'objects on the track'), (Kind: ISP_MAL; What: 'the mods allowed'));

  // The packets onPacket does not get: the car positions, up to 100 times a second in several packets each, and the
  // connection's end, which LFS does not send
  UntoldPackets = [ISP_NONE, ISP_NLP, ISP_MCI];

// 'Connected to LFS S3 0.8D', as LFS answered
function LfsUIConnectedText(const Version: IS_VER): string;
begin
  Result := Format('Connected to LFS %s %s', [LfsStr(Version.Product), LfsStr(Version.Version)]);
end;

// The script in a project's file; an exception for one that cannot be read
function ScriptIn(const FileName: string): string;
var
  Project: TLfsUIProject;
begin
  Project := TLfsUIProject.Create(nil);
  try
    Project.LoadFromFile(FileName);
    Result := Project.Script.Text;
  finally
    Project.Free;
  end;
end;

// Of Script, with the values chosen in the data folder Folder
function SettingsOf(const Script, Folder: string): TLfsUISettings;
begin
  Result := TLfsUISettings.Create(Script);
  try
    Result.Load(LfsUISettingsFile(Folder));
  except
    Result.Free;
    raise;
  end;
end;

// Text begins with Name, which can have spaces, or is it alone; Rest is what stands behind
function BeginsWith(const Text, Name: string; out Rest: string): boolean;
begin
  Result := SameText(Copy(Text + ' ', 1, Length(Name) + 1), Name + ' ');
  if Result then Rest := Trim(Copy(Text, Length(Name) + 1, MaxInt)) else Rest := '';
end;

function LfsUIProjectSettings(const FileName, DataName: string): TLfsUISettings;
begin
  Result := SettingsOf(ScriptIn(FileName), LfsUIDataFolder(FileName, DataName));
end;

{ TAdminAsk }

destructor TAdminAsk.Destroy;
begin
  Ask.Free;
  inherited;
end;

{ TLfsUIProjectRun }

constructor TLfsUIProjectRun.Create(Runner: TLfsUIProjectRunner; Project: TLfsUIProject; Number: Integer);
begin
  inherited Create(Runner.FShared, Project, Number);
  FRunner := Runner;
  FCars := TLfsUIScriptCars.Create(Self);
  FLayout := TLfsUIScriptLayout.Create(Self);
  FFiles := TLfsUIScriptFiles.Create(Self);
  FData := TLfsUIScriptData.Create(Self);
  FSounds := TLfsUIScriptSounds.Create(Self);
  FWeb := TLfsUIScriptWeb.Create(Self);
  FDrawings.OnProblem := DrawingProblem;
  FTimer := TLfsTimer.Create(nil);
  FTimer.Enabled := false;
  FTimer.Interval := 1000;
  FTimer.OnTimer := TimerTick;
  FWatch := TLfsUIRaceWatch.Create;
  FWatch.OnNews := RaceNews;
  FWatch.OnDriver := BestsOf;
  FWatch.OnAlong := AlongTrack;
  FTold := TLfsRepeats.Create(QuietLine);
  FLabels := TStringList.Create;
  FLabels.Sorted := true;
  FLabelTexts := TStringList.Create;
end;

destructor TLfsUIProjectRun.Destroy;
begin
  Close;
  FTimer.Free;
  FTold.Free;
  FWatch.Free;
  FLabelTexts.Free;
  FLabels.Free;
  FWeb.Free;
  FSounds.Free;
  FData.Free;
  FFiles.Free;
  FLayout.Free;
  FCars.Free;
  inherited;
end;

// What the script sends goes to the runner, which gives its game what it is to have of LFS
procedure TLfsUIProjectRun.GameSent(Sender: TObject; const Packet; Len: Integer);
begin
  FRunner.Received(Self, Packet, Len);
end;

// The runner's game can be freed before this has come to its last packets
function TLfsUIProjectRun.WatchOnly: boolean;
begin
  Result := Assigned(FRunner.FGame) and FRunner.FGame.WatchOnly;
end;

// A line of the script's own for the log and a recording. With WatchOnly what it does has no effect, and it can try it
// again every second: a driver it sends away stays
procedure TLfsUIProjectRun.ScriptLine(const Text: string);
begin
  if WatchOnly and FTold.Again(Text, LfsClockTicks) then exit;
  Log(Text, true);
  Wrote(Text);
end;

// What a game with WatchOnly keeps from LFS
procedure TLfsUIProjectRun.NotSent(const What: string);
begin
  ScriptLine('Not sent: ' + What);
end;

procedure TLfsUIProjectRun.PacketNotSent(const Packet);
var
  Kind: Byte;
  Text: string;
  Whom, i: Integer;
begin
  Kind := TLfsBuffer(Packet)[1];
  // Buttons taken away, which LFS never had
  if (Kind = ISP_BFN) or (Kind in FNotSentTold) then exit;
  Text := LfsSentText(Packet, Whom);
  if Whom = 255 then
    Text := 'to all: ' + Text
  else if (Whom >= 0) and Assigned(Find(Whom)) then
    Text := Format('to %s: %s', [Find(Whom).PlayerName, Text]);
  for i := 0 to High(NotSentKinds) do
    if NotSentKinds[i].Kind = Kind then
      begin
        Text := NotSentKinds[i].What;
        if not NotSentKinds[i].Once then continue;
        Include(FNotSentTold, Kind);
        Text := Text + ' (told once)';
      end;
  if Text = '' then Text := ISP_NAMES[Kind];
  NotSent(Text);
end;

// The project read; true when it is, or was before. The reason why not is logged
function TLfsUIProjectRun.Open: boolean;
var
  i: Integer;
begin
  Result := IsOpen;
  if Result or not FProject.Enabled then exit;
  for i := 0 to FRunner.FRuns.IndexOf(Self) - 1 do
    if (FProject.FullName <> '') and SameText(FRunner.Runs[i].FProject.FullName, FProject.FullName) then
      begin
        FRunner.Told(Self, 'Named twice, runs once: ' + FProject.FullName, lkError);
        exit;
      end;
  FCounted := false;
  // As in a program just started
  FRacing := false;
  FLayout.StartAnew;
  FFiles.StartAnew;
  FParts := TComponent.Create(nil);
  FGame := TLfsBaseGame.Create(FParts);
  FGame.OnSent := GameSent;
  FGame.OnError := GameError;
  FGame.IDs := FRunner.FIDs;
  FUI := TLfsUI.Create(FParts);
  FUI.Game := FGame;
  FUI.OnPacket := GamePacket;
  FShared.AddRun(Self);
  // Its file can have changed since it was read last. One without is as it is
  Result := not FProject.ReadAtRun or ReadFile;
  if not Result then Close;
end;

// The project's screens, values and script from its file, and while connected the run with them again; false when it is
// not there or could not be read (logged)
function TLfsUIProjectRun.ReadFile: boolean;
var
  FileName: string; // the project's own is cleared as it is read
begin
  Result := false;
  FileName := FProject.FullName;
  try
    if not FileExists(FileName) then raise ELfsUI.Create('Project not found: ' + FileName);
    FProject.LoadFromFile(FileName);
  except
    on E: Exception do
      begin
        Log(E.Message, true, lkError);
        exit;
      end;
  end;
  Log(Format('Opened %s: %d screens', [FileName, FProject.Screens.Count]), true);
  Restart;
  Result := true;
end;

// A paused script stops first (UnloadScript): its project goes when it has
procedure TLfsUIProjectRun.EndRun;
begin
  if Assigned(FGame) then FGame.Active := false;
  UnloadScript;
  Changed;
end;

// Its parts are gone for the others before they are freed: the run's last lines and changes are told meanwhile
procedure TLfsUIProjectRun.Close;
var
  i: Integer;
begin
  if not IsOpen then exit;
  EndRun;
  for i := 0 to 255 do
    if FRunner.FRequests[i].Run = Self then FRunner.FRequests[i].Run := nil;
  FShared.DropRun(Self);
  FData.Close;
  FGame := nil;
  FUI := nil;
  FreeAndNil(FParts);
end;

procedure TLfsUIProjectRun.GameError(Sender: TObject; const ErrorMessage: string);
begin
  Log(ErrorMessage, true, lkError);
end;

function TLfsUIProjectRun.IsOpen: boolean;
begin
  Result := Assigned(FParts);
end;

// While the others run, or wait for LFS: then it is read, and runs with them
procedure TLfsUIProjectRun.Start;
begin
  if not (FRunner.FWanted and Open and FRunner.Connected) then exit;
  FRunner.Join(Self);
  // Its script loads now, not with the next message: State tells at once whether it runs
  FGame.Process;
  FRunner.TellOverlaps(Self);
end;

procedure TLfsUIProjectRun.Reload;
begin
  FCounted := false;
  FShared.Note(rkReload, FNumber);
  if Assigned(FParts) then ReadFile else Start;
  FRunner.Changed;
end;

// Not FProject's script: its file can be another by now, and one that is off is not read. A large project takes some 30 ms
// to read, the clicks in the menu ask again and again
function TLfsUIProjectRun.Settings: TLfsUISettings;
var
  Time, Size: Int64;
  Folder: string;
begin
  if not LfsFileInfo(FProject.FullName, Time, Size) or (Time <> FFileTime) or (Size <> FFileSize) then
    begin
      FFileTime := 0;
      FFileScript := ScriptIn(FProject.FullName);
      FFileTime := Time;
      FFileSize := Size;
    end;
  if DataPath <> '' then Folder := DataFolder else Folder := LfsUIDataFolder(FProject.FullName, FRunner.DataName);
  Result := SettingsOf(FFileScript, Folder);
end;

// Why a project cannot be read is logged as it is opened
procedure TLfsUIProjectRun.CountSettings;
var
  Found: TLfsUISettings;
begin
  if FCounted then exit;
  FCounted := true;
  FSettingCount := 0;
  FChosenCount := 0;
  if FProject.FullName = '' then exit;
  try
    Found := Settings;
  except
    on Exception do exit;
  end;
  FSettingCount := Found.Count;
  FChosenCount := Found.ChosenCount;
  Found.Free;
end;

function TLfsUIProjectRun.SettingCount: Integer;
begin
  CountSettings;
  Result := FSettingCount;
end;

function TLfsUIProjectRun.ChosenCount: Integer;
begin
  CountSettings;
  Result := FChosenCount;
end;

function TLfsUIProjectRun.SettingsText(InWords: boolean): string;
begin
  if SettingCount > 0 then Result := IntToStr(SettingCount) else Result := iif(InWords, 'no', '');
  if InWords then Result := Result + iif(SettingCount = 1, ' setting', ' settings');
  if ChosenCount > 0 then Result := Format('%s, %d changed', [Result, ChosenCount]);
end;


function TLfsUIProjectRun.SettingNames: string;
var
  Found: TLfsUISettings;
  i: Integer;
begin
  Result := Format('%s: %s', [FProject.Title, SettingsText(true)]);
  if SettingCount = 0 then exit;
  Found := Settings;
  try
    for i := 0 to Found.Count - 1 do
      if not Found[i].Guarded then Result := Result + iif(Pos(#10, Result) = 0, #10, ', ') + Found[i].Name;
  finally
    Found.Free;
  end;
end;

function TLfsUIProjectRun.SettingText(const Name: string): string;
var
  Found: TLfsUISettings;
  Setting: TLfsUISetting;
begin
  Found := nil;
  try
    try
      Found := Settings;
      Setting := Found.Find(Name);
      if Setting = nil then
        Result := Format(NoSetting, [FProject.Title, Name])
      else if Setting.Guarded then
        Result := Format(GuardedText, [FProject.Title, Setting.Name])
      else
        begin
          Result := Format('%s: %s is "%s"', [FProject.Title, Setting.Name, Setting.Shown(Setting.Value)]);
          if Setting.Changed then Result := Result + Format(', in the project "%s"', [Setting.Shown(Setting.Own)]);
          Result := Result + #10 + Setting.Title;
          if Setting.Allowed <> '' then Result := Result + ' (' + Setting.Allowed + ')';
        end;
    except
      on E: Exception do Result := Format('%s: %s', [FProject.Title, E.Message]);
    end;
  finally
    Found.Free;
  end;
end;

function TLfsUIProjectRun.ChangeSetting(const Name, Text, By: string; out Told: string): boolean;
var
  Found: TLfsUISettings;
  Setting: TLfsUISetting;
  Value, Before: string;
begin
  Result := false;
  Found := nil;
  try
    try
      Found := Settings;
      Setting := Found.Find(Name);
      Told := Format(NoSetting, [FProject.Title, Name]);
      if Setting = nil then exit;
      Told := Format(GuardedText, [FProject.Title, Setting.Name]);
      if Setting.Guarded then exit;
      Value := Setting.Typed(Text);
      Told := Format('%s: %s can be %s', [FProject.Title, Setting.Name, Setting.Problem(Value)]);
      if Setting.Problem(Value) <> '' then exit;
      Before := Setting.Value;
      Told := Format('%s: %s is "%s" already', [FProject.Title, Setting.Name, Setting.Shown(Before)]);
      if Setting.Same(Value, Before) then exit;
      Setting.Value := Value;
      Found.Save;
      Told := Format('%s: %s is "%s" now, before "%s"', [FProject.Title, Setting.Name, Setting.Shown(Setting.Value),
        Setting.Shown(Before)]);
      // Back to what the script has: no need to load it again
      FNewSettings := Running and (Found.Applied <> FSource);
      Result := true;
    except
      on E: Exception do Told := Format('%s: %s', [FProject.Title, E.Message]);
    end;
  finally
    Found.Free;
  end;
  if not Result then exit;
  FCounted := false;
  FRunner.Told(FRunner, Told + iif(By = '', '', ' (' + By + ')'), lkPlain);
  FRunner.Changed;
end;

function TLfsUIProjectRun.State: string;
begin
  if not FProject.Enabled then
    Result := 'off'
  else if FRunner.Waiting then
    Result := 'waiting for LFS'
  else if not FRunner.Connected then
    Result := ''
  else if not IsOpen then
    Result := 'cannot be read'
  else if Running then
    Result := 'running'
  else
    Result := 'its script does not run';
end;

function TLfsUIProjectRun.Line: string;
begin
  Result := Format('%d %s: %s%s', [FRunner.FRuns.IndexOf(Self) + 1, FProject.Title, State,
    iif(FNewSettings, ', its new settings wait for the end of the race', '')]);
end;

procedure TLfsUIProjectRun.CopyDataTo(const Folder: string);
var
  Given, Known: string;
begin
  DataPath := '';
  GivenPath := '';
  if Folder = '' then exit;
  ForceDirectories(Folder);
  Given := GivenFolder;
  Known := Players.FileName;
  if HasDataFolder then FData.CopyTo(Folder);
  if FileExists(Known) and not CopyFile(PChar(Known), PChar(Folder + LfsUIPlayersFile), false) then RaiseLastOSError;
  DataPath := Folder;
  GivenPath := Given;
end;

function TLfsUIProjectRun.ButtonOf(ID: Integer): Integer;
var
  Own: Byte;
begin
  if IsOpen and (FRunner.FIDs.UserOf(ID, Own) = FGame) then Result := Own else Result := -1;
end;

function TLfsUIProjectRun.LfsButtonOf(ClickID: Integer): Integer;
begin
  Result := CLICKID_MAX;
  while (Result >= 0) and ((ButtonOf(Result) < 0) or (ButtonOf(Result) <> ClickID)) do
    Dec(Result);
end;

// Join requests only for a script that has onJoinRequest: with them every join waits for the answer. It is not loaded
// yet as the game connects, so its text tells
function TLfsUIProjectRun.Needs: TLfsGameNeeds;
begin
  Result := [];
  if Pos(LfsUIEvents[seJoinRequest].Name, Project.Script.Text) > 0 then Include(Result, needJoinRequests);
  if HasEvent(seGauges) then Include(Result, needGauges);
  if HasEvent(sePhysics) then Include(Result, needPhysics);
end;

function TLfsUIProjectRun.Race: TLfsRace;
begin
  if FRunner.FRace = nil then raise ELfsUI.CreateFmt('%s has no Race: the script cannot ask about the race', [FRunner.Name]);
  Result := FRunner.FRace;
end;

// A program that reaches every connection (Game.Host) needs the LFS that hosts the server; none: no multiplayer
procedure TLfsUIProjectRun.ServerKnown(const Packet: IS_ISM);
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
      FGame.Commands.Tiny(TINY_NCI, 1);
    end
  else
    Log(Format('Host mode is on, but this LFS is a guest of %s: turn it off, the other players are not reached',
      [LfsStr(Packet.HName)]), true, lkError);
end;

// A packet as it came, ahead of the event it brings; dropped while the script is paused, as onTimer's ticks
procedure TLfsUIProjectRun.TellPacket(const Packet);
var
  Data: TByteArray absolute Packet;
begin
  if FDebugger.Paused or (Data[1] in UntoldPackets) or not HasEvent(sePacket) then exit;
  Tell(sePacket, [ISP_NAMES[Data[1]], LfsJsJson(LfsUIPacketJson(Packet, FGame.PacketLength(Packet)))]);
end;

procedure TLfsUIProjectRun.GamePacket(const Packet);
begin
  SessionPacket(Packet);
  // Closed meanwhile
  if FGame = nil then exit;
  TellPacket(Packet);
  if (TByteArray(Packet)[1] = ISP_NPL) and (IS_NPL(Packet).NumP = 0) then
    begin
      JoinRequested(IS_NPL(Packet));
      exit;
    end;
  case TByteArray(Packet)[1] of
    ISP_VER:
      begin
        LfsAnswered(IS_VER(Packet));
        Log(LfsUIConnectedText(IS_VER(Packet)));
        Changed;
      end;
    ISP_ISM: if not Local then ServerKnown(IS_ISM(Packet));
  else
    // The server is left
    if (TByteArray(Packet)[1] = ISP_TINY) and (IS_TINY(Packet).SubT = TINY_MPE) then FServer := svNone;
    if Assigned(FExec) then RacePacket(Packet);
    if Assigned(FExec) then FWatch.Take(Packet);
  end;
end;

// Every request is answered, as LFS waits for it: a driver is kept out only by a script that says so
procedure TLfsUIProjectRun.JoinRequested(const Car: IS_NPL);
var
  Value: Variant;
  Allow: boolean;
  Text: string;
begin
  Allow := not Ask(seJoinRequest, [SessionUCID(Car.UCID), LfsStr(Car.PName),
    LfsCarName(Car.CName), LfsUICarDetails(Car)], Value) or (VarType(Value) <> varBoolean) or Boolean(Value);
  Text := Format('%s is kept out of the race', [LfsStr(Car.PName)]);
  if not Allow then
    if WatchOnly then NotSent(Text) else Log(Text);
  FGame.Commands.AnswerJoin(Car.UCID, Allow);
end;

// The flags of a car (CompCar's Info) that changed since the script was told of them
procedure TLfsUIProjectRun.FlagsChanged(PLID, Info: Byte);
var
  Before: Byte;
  i: Integer;
begin
  Before := FCarFlags[PLID];
  FCarFlags[PLID] := Info;
  for i := 0 to High(LfsUICarFlags) do
    if (LfsUICarFlags[i] <> '') and ((Info xor Before) and (1 shl i) <> 0) then
      Tell(seCarFlag, [PLID, LfsUICarFlags[i], Info and (1 shl i) <> 0]);
end;

// The race packets as the script's events
procedure TLfsUIProjectRun.RacePacket(const Packet);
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
    if not IsCommandLine(Text) then
      Tell(seChat, [SessionUCID(Line.UCID), Line.PLID, ConnectionName(Line.UCID),
        Text]);
  end;

begin
  case TByteArray(Packet)[1] of
    ISP_NPL:
      with IS_NPL(Packet) do
        begin
          // LFS sends the AI cars twice as single player opens. In a race the same packet is a car back from the pits
          Repeated := (PLID in FWaiting) and CompareMem(@FCars.Cars[PLID], @Packet, SizeOf(IS_NPL));
          FCars.Cars[PLID] := IS_NPL(Packet);
          // ReqI: LFS's answer to a request for the players (TLfsRace's at connect and at every race start, Reload's),
          // a car in the race already, not one joining now: told only of a car the script does not know
          if (ReqI = 0) and not Repeated or not (PLID in FCars.Known) then
            begin
              Include(FCars.Known, PLID);
              if not FRacing then Include(FWaiting, PLID);
              Tell(sePlayerJoin, [PLID, SessionUCID(UCID), LfsStr(PName), LfsCarName(CName),
                ReqI <> 0, PType and PTYPE_AI <> 0]);
            end;
        end;
    ISP_PFL:
      FCars.Cars[IS_PFL(Packet).PLID].Flags := IS_PFL(Packet).Flags;
    ISP_PLL:
      PlayerLeft(IS_PLL(Packet).PLID);
    ISP_RST:
      with IS_RST(Packet) do
        // ReqI: an answer to a request, not a start
        if ReqI = 0 then
          begin
            SetRacing(true);
            FCars.RaceStarts;
            Kind := LfsUIRaceLength(RaceLaps, QualMins, Laps, Minutes);
            Tell(seRaceStart, [LfsUIRaceKinds[Kind], Laps, Minutes, NumP]);
          end;
    ISP_LAP:
      with IS_LAP(Packet) do
        Tell(seLap, [PLID, Integer(LTime), Integer(ETime), Integer(LapsDone),
          LfsUIFuelPercent(Fuel200, 2)]);
    ISP_SPX:
      with IS_SPX(Packet) do
        Tell(seSplit, [PLID, Split, Integer(STime), Integer(ETime),
          LfsUIFuelPercent(Fuel200, 2)]);
    ISP_PIT:
      with IS_PIT(Packet) do
        Tell(sePit, [PLID, Integer(LapsDone), Integer(NumStops),
          LfsUIFuelPercent(FuelAdd, 1), LfsUITyres(Tyres), LfsUIBitNames(Work, LfsUIRepairNames)]);
    ISP_PSF:
      with IS_PSF(Packet) do
        Tell(sePitEnd, [PLID, Integer(STime)]);
    ISP_PLA:
      with IS_PLA(Packet) do
        if Fact <= High(LfsUIPitLaneFacts) then
          Tell(sePitLane, [PLID, LfsUIPitLaneFacts[Fact]]);
    ISP_PEN:
      with IS_PEN(Packet) do
        Tell(sePenalty, [PLID, OldPen, NewPen, Reason]);
    ISP_CON:
      with IS_CON(Packet) do
        Tell(seContact, [A.PLID, B.PLID, LfsClosingSpeed(SpClose),
          LfsContactApproach(A, B), LfsContactApproach(B, A)]);
    ISP_OBH:
      with IS_OBH(Packet) do
        Tell(seObjectHit, [PLID, LfsClosingSpeed(SpClose), LfsContactUnit(C.X),
          LfsContactUnit(C.Y), FLayout.Hit(IS_OBH(Packet))]);
    ISP_HLV:
      with IS_HLV(Packet) do
        if (HLVC <= High(LfsUIHotlapKinds)) and (LfsUIHotlapKinds[HLVC] <> '') then
          Tell(seHotlapViolation, [PLID, LfsUIHotlapKinds[HLVC], Integer(C.Speed),
            LfsContactUnit(C.X), LfsContactUnit(C.Y)]);
    ISP_CRS:
      with IS_CRS(Packet) do
        Tell(seCarReset, [PLID, FCars.WasMoved(PLID)]);
    ISP_FIN:
      with IS_FIN(Packet) do
        Tell(seFinish, [PLID, Integer(TTime), Integer(BTime), Integer(LapsDone),
          Integer(NumStops)]);
    ISP_RES:
      with IS_RES(Packet) do
        // ReqI: an answer to a request, not a result given now. ResultNum 255: not in the table (position 0)
        if ReqI = 0 then
          Tell(seResult, [PLID, LfsStr(PName), LfsCarName(CName), (ResultNum + 1) and 255,
            Integer(TTime), Integer(BTime), Integer(LapsDone), Integer(PSeconds), Confirm and CONF_DISQ <> 0]);
    ISP_AII:
      Tell(seAiInfo, LfsUIAiInfo(IS_AII(Packet)));
    ISP_SET:
      with IS_SET(Packet) do
        Tell(seSetup, [PLID, LfsCarName(CName), FuelLoad, LfsUISetupText(Setup)]);
    ISP_MSO: ChatLine(IS_MSO(Packet));
    ISP_STA:
      begin
        SetRacing(IS_STA(Packet).RaceInProg <> 0);
        FShared.ScreenPacket(Self, Packet);
        TellTrack(LfsStr(IS_STA(Packet).Track));
      end;
    ISP_BFN:
      FShared.ScreenPacket(Self, Packet);
    ISP_TINY:
      if IS_TINY(Packet).SubT = TINY_REN then
        begin
          SetRacing(false);
          Tell(seRaceEnd, []);
        end
      // All cars at once, without a packet for each: a host's /clear
      else if IS_TINY(Packet).SubT = TINY_CLR then
        begin
          for i := 1 to High(Byte) do
            if i in FCars.Known then PlayerLeft(i);
        end
      // The layout is empty: another track, or cleared by somebody
      else if IS_TINY(Packet).SubT = TINY_AXC then
        FLayout.Emptied;
    ISP_MCI:
      with IS_MCI(Packet) do
        begin
          for i := 0 to NumC - 1 do
            FlagsChanged(Info[i].PLID, Info[i].Info);
          for i := 0 to NumC - 1 do
            with Info[i] do
              if not Ask(seCarUpdate, [PLID, Position, Integer(Lap), LfsSpeedKmh(Speed),
                X / 65536, Y / 65536, LfsHeadingDegrees(Heading), LfsHeadingDegrees(Direction),
                Integer(Node)], Value) then exit;
        end;
  end;
end;

// A player in the race; false without such a player
function TLfsUIProjectRun.RacePlayer(PLID: Byte; out Player: PLfsDriver): boolean;
begin
  Player := Race.Player(PLID);
  Result := TLfsRace.Ready(Player);
end;

procedure TLfsUIProjectRun.Changed(Sender: TObject);
begin
  FRunner.Changed;
end;

// Names in it are LFS text (code page switches, colours) as the script has them: decoded to be read.
// Script: one of the script's own lines, for OnScriptLog too
procedure TLfsUIProjectRun.Log(const Text: string; Script: boolean; Kind: TLfsLogKind);
var
  Line: string;
begin
  Line := LfsColorless(Text);
  if FRunner.FLogNames then Line := FProject.Title + ': ' + Line;
  if Assigned(FRunner.FOnLog) then FRunner.FOnLog(FRunner, Line, Kind);
  if Script and Assigned(FRunner.FOnScriptLog) then FRunner.FOnScriptLog(FRunner, Line, Kind);
end;

// The cars come as at connect (RacePacket)
procedure TLfsUIProjectRun.TellAnew;
var
  i: Integer;
begin
  for i := 0 to SessionCount - 1 do
    TellSession(Sessions[i]);
  FGame.Commands.Tiny(TINY_NPL, 1);
  for i := 0 to Project.Screens.Count - 1 do
    if Project.Screens[i].AutoShow then Show(255, Project.Screens[i].Name);
end;

// Before its main code runs, which can call all of them
procedure TLfsUIProjectRun.ScriptLoads(const Source: string);
var
  i: Integer;
begin
  FSource := Source;
  FCars.Known := [];
  FWaiting := [];
  FillChar(FCarFlags, SizeOf(FCarFlags), 0);
  FAdminsAsked := false;
  FAdminTicks := 0;
  FTrackTold := '';
  for i := 0 to High(FKnownTold) do
    FKnownTold[i] := '';
  ClearLabels;
  FSounds.Prepare(Source);
  FWatch.Clear;
end;

procedure TLfsUIProjectRun.ScriptLoaded;
var
  News: TLfsUIRaceNews;
begin
  FTimer.Enabled := Running;
  FWatch.Wanted := [];
  for News := Low(TLfsUIRaceNews) to High(TLfsUIRaceNews) do
    if HasEvent(RaceNewsEvents[News]) then FWatch.Wanted := FWatch.Wanted + [News];
  FWantsLinks := Running and (Pos(LfsUIFunctions[sfContactLink].Name, Project.Script.Text) > 0);
  if HasEvent(seJoinRequest) and not (AF_ISF_REQ_JOIN in FGame.AskedFlags) then
    Log(LfsUIEvents[seJoinRequest].Name + ' comes from the next connection on: end the run and start it again', true);
  TellOuts;
  // Known already when the script is loaded again, or the project joins others that run
  if Assigned(FRunner.FRace) then TellTrack(FRunner.FRace.TrackNow);
end;

// What it had in LFS is given back
procedure TLfsUIProjectRun.ScriptGone;
begin
  FTimer.Enabled := false;
  FNewSettings := false; // the next one is loaded with them
  FWeb.Unloaded;
  if Assigned(FRunner.FGame) then FRunner.FGame.NeedsChanged;
  FCars.Unloaded;
  FLayout.Remove([]);
  FLayout.Send;
  FData.Unloaded;
end;

procedure TLfsUIProjectRun.CallsEnded;
begin
  FLayout.Send;
end;

function TLfsUIProjectRun.DataName: string;
begin
  Result := FRunner.DataName;
end;

function TLfsUIProjectRun.TakesCar(PLID: Byte): boolean;
begin
  Result := FCars.Takes(PLID);
end;

// Project.Script with the values its user chose (LfsUISettings); what is wrong with them logged
function TLfsUIProjectRun.ScriptAsSet: string;
var
  Settings: TLfsUISettings;
  i: Integer;
begin
  Settings := TLfsUISettings.Create(Project.Script.Text, Assigned(FWeb.OnRequest));
  try
    if HasDataFolder then Settings.Load(LfsUISettingsFile(DataFolder(false)));
    for i := 0 to Settings.Problems.Count - 1 do
      Log(Settings.Problems[i], true, lkError);
    if Settings.Chosen <> '' then Log('Settings: ' + Settings.Chosen, true);
    FWeb.TakeHosts(Settings);
    Result := Settings.Applied;
  finally
    Settings.Free;
  end;
end;

{ Calls that wait }

// A function of LfsUIFunctions called by the script; an exception here is thrown in the script
procedure TLfsUIProjectRun.HostCall(Sender: TObject; Id: Integer; const Args: array of Variant;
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
  function RestArgs(First: Integer): TLfsUIValues;
  var
    i: Integer;
  begin
    SetLength(Result, Length(Args) - First);
    for i := First to High(Args) do
      if VarIsStr(Args[i]) then Result[i - First] := Exact(i) else Result[i - First] := Args[i];
  end;

  // A project that says of itself what it does (About) does nothing else
  procedure CheckAllowed(const Right: string);
  begin
    if not Project.Allows(Right) then
      raise ELfsUI.CreateFmt('%s: the project does not say that it needs this: %s="true" in its <about>',
        [LfsUIFunctions[TLfsUIFunction(Id)].Name, Right]);
  end;

const
  // The functions whose first argument is a ucid
  SessionFunctions = [sfGetValue, sfSetValue, sfShow, sfHide, sfBack, sfCloseMenus, sfShowing, sfUserName,
    sfPlayerName, sfIsAdmin, sfSendMessage, sfPlayerLanguage, sfPlayerKey, sfShowSettings];
  // The functions whose first argument is a plid: '' or 0 for a player not in the race (-1 from driverUCID)
  PlayerFunctions = [sfDriverName, sfDriverUCID, sfCarModel, sfRacePosition, sfLapNumber, sfSpeedKmh];
var
  Session: TLfsUISession;
  Player: PLfsDriver;
  InRace, Miles: boolean;
  Json: TLfsUtf8;

  // The file named by the first argument
  function LoadFile(Kind: TLfsUIFileKind): Variant;
  begin
    Result := FFiles.Load(Kind, LfsFromWide(Exact(0)), LfsUIFunctions[TLfsUIFunction(Id)].Name, Args);
  end;

begin
  // Their functions are in the script's engine (LfsUITimersCode)
  if (TLfsUIFunction(Id) in [sfSetTimeout..sfClearInterval, sfSetTexts]) and (Sender <> FExec) then
    raise ELfsUI.CreateFmt('%s is for a project''s script%s', [LfsUIFunctions[TLfsUIFunction(Id)].Name,
      iif(TLfsUIFunction(Id) = sfSetTexts, '', ': a test lets time pass with wait')]);
  with LfsUIFunctions[TLfsUIFunction(Id)] do
    if Length(Args) < LfsUINeededParams(Params) then
      raise ELfsUI.CreateFmt('%s takes %d arguments, not %d', [Name, LfsUINeededParams(Params), Length(Args)]);
  // A connection the program cannot reach (-1): nothing to do, nothing known
  if (TLfsUIFunction(Id) in SessionFunctions) and (Args[0] < 0) then
    begin
      if TLfsUIFunction(Id) in [sfShowing, sfIsAdmin] then Value := false
      else if TLfsUIFunction(Id) in [sfGetValue, sfUserName, sfPlayerName, sfPlayerLanguage, sfPlayerKey] then Value := '';
      exit;
    end;
  // The session of a ucid (nil for none: 255 too) and the player of a plid, found once
  Session := nil;
  if TLfsUIFunction(Id) in SessionFunctions then Session := Find(ByteArg(0));
  Player := nil;
  InRace := (TLfsUIFunction(Id) in PlayerFunctions) and RacePlayer(ByteArg(0), Player);
  case TLfsUIFunction(Id) of
    sfLog: ScriptLine(TextArg(0));
    sfGetValue: if Assigned(Session) then Value := WithTexts(Args[0], Session.Value[TextArg(1)], true) else Value := '';
    sfSetValue: Self.Session(ByteArg(0)).Value[TextArg(1)] := TextArg(2);
    sfGetGlobal: Value := WithTexts('', Project.Value[TextArg(0)], false);
    sfSetGlobal: Project.Value[TextArg(0)] := TextArg(1);
    sfShow: Show(ByteArg(0), TextArg(1));
    sfHide: Hide(ByteArg(0), TextArg(1));
    sfBack: if Assigned(Session) then Session.Back;
    sfCloseMenus: CloseMenus(ByteArg(0));
    sfShowing: Value := Assigned(Session) and Session.Showing(TextArg(1));
    sfUserName: if Assigned(Session) then Value := Session.UserName else Value := '';
    sfPlayerName: if Assigned(Session) then Value := Session.PlayerName else Value := '';
    sfPlayerLanguage: if Assigned(Session) then Value := Session.Language else Value := '';
    sfIsAdmin:
      begin
        FAdminsAsked := true;
        Value := Assigned(Session) and Session.Admin;
      end;
    sfShowSettings:
      if Assigned(Session) then
        if FRunner.FSwitches then
          FRunner.AskAdmin(ByteArg(0), LfsUISettingsWord)
        else
          ScriptSendMessage(ByteArg(0), 'The menu of the settings is there in LfsUI Runner only');
    sfIsHost: Value := not Local and (FServer <> svGuest);
    sfViewCar: FCars.View(ByteArg(0), Args);
    sfViewedCar: Value := Integer(Race.ViewPLID);
    sfSetCamera: FCars.SetCamera(Args);
    sfMoveCar: FCars.Move(ByteArg(0), Args);
    sfSetLights: FCars.SetLights(Args);
    sfSendPacket:
      begin
        CheckAllowed('packets');
        ScriptSendPacket(TextArg(0), VarToStr(Args[1]));
      end;
    sfPacketFields: Value := LfsJsJson(LfsUIPacketAsFields(TextArg(0), VarToStr(Args[1]), LfsUIFunctions[sfPacketFields].Name));
    sfSetupValues: Value := LfsJsJson(LfsUISetupJson(TextArg(0), LfsUIFunctions[sfSetupValues].Name));
    sfWatchPlace: ScriptWatchPlace(TextArg(0), Args[1]);
    sfRemovePlace: if VarIsNull(LfsUIGivenArg(Args, 0)) then FWatch.ForgetPlaces else FWatch.ForgetPlace(TextArg(0));
    sfWebRequest: if VarIsNull(LfsUIGivenArg(Args, 2)) then FWeb.Request(TextArg(0), Exact(1), '', Args)
      else FWeb.Request(TextArg(0), Exact(1), Exact(2), Args);
    sfPlaceObject: Value := FLayout.Place(Args);
    sfRemoveObject: FLayout.Remove(Args);
    sfLoadLayout: Value := LoadFile(fkLayout);
    sfLoadSetup: Value := LoadFile(fkSetup);
    sfLoadReplay: Value := LoadFile(fkReplay);
    sfLoadLap: Value := LoadFile(fkLap);
    sfLoadTrackShape: Value := LoadFile(fkTrackShape);
    sfLoadCarInfo: Value := LoadFile(fkCarInfo);
    sfLfsFiles: Value := FFiles.List(TextArg(0));
    sfDraw:
      begin
        FDrawings.Draw(TextArg(0), Args[1], Args[2], LfsFromWide(Exact(3)), TLfsJs(Sender).HostJson(3));
        FShared.Drew(Self, FRunner.FGame);
      end;
    sfMoveDrawing:
      begin
        Value := FDrawings.Move(TextArg(0), Args[1], LfsUINumberIn(LfsUIGivenArg(Args, 2), 0, 0, SecsPerDay * 1000), VarToStr(LfsUIGivenArg(Args, 3)));
        FShared.DrawingsChanged;
      end;
    sfRemoveDrawing:
      begin
        FDrawings.Remove(VarToStr(LfsUIGivenArg(Args, 0)));
        FShared.DrawingsChanged;
      end;
    sfTellProjects: FShared.Tell(Self, Title, TextArg(0), TLfsJs(Sender).HostJson(1));
    sfSetShared: FShared.SetValue(Self, Title, TextArg(0), TLfsJs(Sender).HostJson(1));
    sfGetShared: Value := LfsJsJson(FShared.Value(TextArg(0)));
    sfSendMessage: ScriptSendMessage(ByteArg(0), TextArg(1), FSounds.OfMessage(LfsUIGivenArg(Args, 2)));
    sfDriverKey: Value := DriverKey(ByteArg(0));
    sfPlayerKey: Value := PlayerKey(ByteArg(0));
    sfSpeedText:
      begin
        Miles := (Args[0] >= 0) and Players.Miles[PlayerKey(ByteArg(0))];
        Value := Integer(Round(LfsUISpeedIn(Args[1], Miles)));
        if VarIsNull(LfsUIGivenArg(Args, 2)) or Boolean(LfsUIGivenArg(Args, 2)) then
          Value := Format('%d %s', [Integer(Value), LfsUISpeedUnits[Miles]]);
      end;
    // Of a test: in the script's own engine they are LfsUITextsCode's
    sfTextFor, sfTextIn:
      begin
        Json := '[' + LfsJsQuotedWide(Exact(1)) + ',' + TLfsJs(Sender).HostJson(2) + ']';
        if not HasFunction(LfsUITextFunction) then raise ELfsUI.Create('There is no script whose text it could be');
        Value := TextOf(Args[0], LfsUtf8ToWide(PAnsiChar(Json), Length(Json)), TLfsUIFunction(Id) = sfTextFor);
      end;
    sfSetTexts:
      begin
        ClearLabels;
        Update;
      end;
    sfSay: FSounds.Say(TextArg(0), LfsUIGivenArg(Args, 1));
    sfPlaySound:
      if Copy(VarToStr(Args[0]), 1, 1) = '{' then FSounds.Play('', Args[0])
      else FSounds.Play(LfsFromWide(Exact(0)), LfsUIGivenArg(Args, 1));
    sfSendCommand:
      begin
        CheckAllowed('commands');
        if FGame <> nil then FGame.Commands.Line(TextArg(0));
      end;
    sfDriverName: if InRace then Value := LfsStr(Player.PName) else Value := '';
    sfDriverUCID: if InRace then Value := SessionUCID(Player.UCID) else Value := -1;
    sfCarModel: if InRace then Value := LfsCarName(Player.CName) else Value := '';
    sfCarDetails: Value := FCars.Details(ByteArg(0));
    sfRacePosition: if InRace then Value := Integer(Player.Info.Position) else Value := 0;
    sfLapNumber: if InRace then Value := Integer(Player.Info.Lap) else Value := 0;
    sfSpeedKmh: if InRace then Value := LfsSpeedKmh(Player.Info.Speed) else Value := 0;
    sfTrackName: Value := Race.TrackNow;
    sfContactLink:
      Value := FRunner.FIncidents.Link(LfsColorless(TextArg(0)), ByteArg(1),
        Round(LfsUINumberIn(LfsUIGivenArg(Args, 2), 0, 0, 255)), Race);
    sfTrackPath: Value := LfsUITrackPath(Race.TrackPath);
    sfTrackPosition: Value := LfsUITrackPosition(Race.TrackPath, Args[0], Args[1]);
    sfFormatDateTime: Value := FormatDateTime(TextArg(0), LfsClockNow);
    sfSetTimeout: StartTimer(Args[0], Args[1], Args[2]);
    sfClearTimeout: StopTimer(Args[0]);
    sfSaveData: FData.Save(TextArg(0), LfsWideToUtf8(Exact(1)));
    sfLoadData: Value := FData.Load(TextArg(0));
    sfDbQuery: Value := FData.Query(Exact(0), RestArgs(1));
    sfDbExec: Value := FData.Exec(Exact(0), RestArgs(1));
    sfDbQueryFile: Value := FData.QueryFile(LfsFromWide(Exact(0)), Exact(1), RestArgs(2));
    sfSetCarUpdateInterval: FCars.SetUpdateInterval(Round(Double(Args[0])));
    sfAiControl: FCars.Control(ByteArg(0), Args);
    sfAiHelp: FCars.SetHelp(ByteArg(0), Boolean(Args[1]), Boolean(Args[2]), Boolean(Args[3]));
    sfSetAiInfoInterval: FCars.SetInfoInterval(ByteArg(0), Double(Args[1]));
  end;
  // Called by a test, in no call of the script
  if FCallDepth = 0 then FLayout.Send;
end;

// LFS sends no word when a connection becomes an admin: its answer to a request for the connections tells it
procedure TLfsUIProjectRun.TimerTick(Sender: TObject);
const
  AdminSeconds = 5;
begin
  if FAdminsAsked then Inc(FAdminTicks);
  if FAdminTicks >= AdminSeconds then
    begin
      FAdminTicks := 0;
      if Active then FGame.Commands.Tiny(TINY_NCN, 1);
    end;
  Tell(seTimer, []);
end;

{ setTimeout and setInterval }

procedure TLfsUIProjectRun.TellTrack(const Track: string);
begin
  if (Track = '') or (Track = FTrackTold) or not Assigned(FExec) then exit;
  // Those of the script's main code are there before it is told the first track. The objects are gone with the track; a
  // server does not tell of it
  if FTrackTold <> '' then
    begin
      FWatch.ForgetPlaces;
      FLayout.Emptied;
    end;
  FTrackTold := Track;
  FWatch.TrackChanged;
  Tell(seTrack, [Track]);
end;

procedure TLfsUIProjectRun.PlayerLeft(PLID: Byte);
begin
  FCars.Left(PLID);
  Exclude(FWaiting, PLID);
  FCarFlags[PLID] := 0;
  Tell(sePlayerLeave, [PLID]);
end;

{ What the sessions tell it }

procedure TLfsUIProjectRun.Connected;
begin
  FServer := svNone;
  FNotSentTold := [];
  FTold.Clear;
  LoadScript;
  if not Local then FGame.Commands.Tiny(TINY_ISM, 1);
  Changed;
  inherited;
end;

procedure TLfsUIProjectRun.Disconnected;
begin
  inherited;
  UnloadScript;
  FShared.DropValues(Self);
  Log('Disconnected from LFS');
  Changed;
end;

procedure TLfsUIProjectRun.SessionStart(Session: TLfsUISession);
begin
  TakeUser(Session);
  Log(Format('Connection %d: session started', [Session.UCID]));
  TellSession(Session);
  if Assigned(FRunner.FOnSessionStart) then FRunner.FOnSessionStart(FRunner, Session);
end;

procedure TLfsUIProjectRun.TellSession(Session: TLfsUISession);
begin
  Tell(seSessionStart, [Session.UCID]);
  TellKnown(Session);
end;

// In single player LFS tells no user name: this computer's is the one it told last. Not that of a server's own
// connection, nor of an LFS on another computer
procedure TLfsUIProjectRun.TakeUser(Session: TLfsUISession);
begin
  if (Session.UCID <> 0) or (Session.PlayerName = '') or not IsHere then exit;
  if Session.UserName <> '' then
    begin
      if Local then Players.Learn(Session.UserName);
    end
  else if FServer = svNone then
    begin
      Session.UserName := Players.User;
      Session.Update;
    end;
end;

procedure TLfsUIProjectRun.Named(Session: TLfsUISession);
begin
  TakeUser(Session);
  TellKnown(Session);
end;

procedure TLfsUIProjectRun.TellKnown(Session: TLfsUISession);
var
  Key, Told: string;
begin
  Key := PlayerKey(Session.UCID);
  Told := Key + #10 + Session.PlayerName;
  if (Key = '') or (Told = FKnownTold[Session.UCID]) or not HasEvent(sePlayerKnown) then exit;
  FKnownTold[Session.UCID] := Told;
  Tell(sePlayerKnown, [Session.UCID, Key, LfsUIPlayerKey('', Session.PlayerName)]);
end;

{ Who a driver is }

// The LFS is this computer's, or the emulator
function TLfsUIProjectRun.IsHere: boolean;
begin
  Result := FRunner.FGame <> nil;
  if not Result then exit;
  Result := FRunner.FGame.IsHere;
end;

function TLfsUIProjectRun.DriverKey(PLID: Byte): string;
var
  Session: Integer;
begin
  Result := '';
  if not (PLID in FCars.Known) then exit;
  Session := SessionUCID(FCars.Cars[PLID].UCID);
  if (FCars.Cars[PLID].PType and PTYPE_AI = 0) and (Session >= 0) then Result := PlayerKey(Session);
  if Result = '' then Result := LfsUIPlayerKey('', LfsStr(FCars.Cars[PLID].PName));
end;

{ The events of TLfsUIRaceWatch }

procedure TLfsUIProjectRun.RaceNews(News: TLfsUIRaceNews; const Values: array of Variant);
var
  Params: TLfsUIValues;
  i: Integer;
begin
  SetLength(Params, Length(Values));
  for i := 0 to High(Values) do
    if VarIsNull(Values[i]) then Params[i] := LfsJsJson('null') else Params[i] := Values[i];
  Tell(RaceNewsEvents[News], Params);
end;

// Metres along the track's lap, below 0 without one
function TLfsUIProjectRun.AlongTrack(X, Y: Double): Double;
var
  Place: TLfsTrackPlace;
begin
  if Assigned(FRunner.FRace) and FRunner.FRace.TrackPath.Locate(X, Y, Place) then Result := Place.Along else Result := -1;
end;

// Given: a circle { x, y, radius }, what is near a line { points: [{ x, y }, ...], radius } or a part of the lap
// { from, to }
procedure TLfsUIProjectRun.ScriptWatchPlace(const Name: string; const Given: Variant);
const
  Fields: array[0..5] of string = ('x', 'y', 'radius', 'points', 'from', 'to');
  Takes = 'watchPlace takes { x, y, radius }, { points: [{ x, y }, ...], radius } or { from, to }';
  DefaultRadius = 10; // m
var
  Values, Point: TLfsJsValues;
  Points: TLfsPointArray;
  Items, Names: TStringList;
  Radius: Double;
  i: Integer;

  function Missing(A, B: Integer): boolean;
  begin
    Result := VarIsNull(Values[A]) or VarIsNull(Values[B]);
  end;

begin
  if Name = '' then raise ELfsUI.Create('watchPlace: a place needs a name');
  Values := LfsJsOptions(Given, Fields, LfsUIFunctions[sfWatchPlace].Name);
  Radius := LfsUINumberIn(Values[2], DefaultRadius, 0.5, 10000);
  if not Missing(4, 5) then
    begin
      FWatch.WatchLap(Name, Values[4], Values[5]);
      exit;
    end;
  if not Missing(0, 1) then
    begin
      SetLength(Points, 1);
      Points[0] := LfsPoint(Values[0], Values[1]);
    end
  else
    begin
      Items := TStringList.Create;
      Names := TStringList.Create;
      try
        LfsJsItems(VarToStr(Values[3]), Items);
        SetLength(Points, Items.Count);
        for i := 0 to Items.Count - 1 do
          begin
            Names.Clear;
            if Copy(Items[i], 1, 1) = '{' then Point := LfsJsFields(Items[i], Names);
            if (Names.IndexOf('x') < 0) or (Names.IndexOf('y') < 0) then raise ELfsUI.Create(Takes);
            Points[i] := LfsPoint(Point[Names.IndexOf('x')], Point[Names.IndexOf('y')]);
          end;
      finally
        Items.Free;
        Names.Free;
      end;
    end;
  if Points = nil then raise ELfsUI.Create(Takes);
  FWatch.WatchPlace(Name, Points, Radius);
end;

function TLfsUIProjectRun.BestsOf(PLID: Byte): string;
begin
  Result := DriverKey(PLID);
  if Result <> '' then Result := LfsCarName(FCars.Cars[PLID].CName) + '|' + Result;
end;

{ Texts }

// A text of the script, the JSON of its [name, given], in the language of a ucid (ByUCID) or in one; '' without a
// script
function TLfsUIProjectRun.TextOf(const Who, Text: Variant; ByUCID: boolean): string;
var
  Value: Variant;
begin
  Call(LfsUITextFunction, [ByUCID, Who, Text], Value);
  Result := VarToStr(Value);
end;

// Text with the script's texts that are in it, for whom TextOf has them
function TLfsUIProjectRun.WithTexts(const Who: Variant; const Text: string; ByUCID: boolean): string;
var
  First, Last: Integer;
begin
  Result := Text;
  First := Pos(LfsUITextStart, Result);
  while First > 0 do
    begin
      Last := PosEx(LfsUITextEnd, Result, First);
      Result := Copy(Result, 1, First - 1) + TextOf(Who, Copy(Result, First + 1, Last - First - 1), ByUCID) +
        Copy(Result, Last + 1, MaxInt);
      First := Pos(LfsUITextStart, Result);
    end;
end;

function TLfsUIProjectRun.TextFor(Session: TLfsUISession; const Text: string): string;
begin
  Result := WithTexts(Session.UCID, Text, true);
end;

function TLfsUIProjectRun.TextProblems: string;
var
  Value: Variant;
begin
  Call(LfsUITextProblemsFunction, [], Value);
  Result := VarToStr(Value);
end;

procedure TLfsUIProjectRun.SessionEnd(Session: TLfsUISession);
begin
  FKnownTold[Session.UCID] := '';
  Log(Format('Connection %d: session ended', [Session.UCID]));
  Tell(seSessionEnd, [Session.UCID]);
  if Assigned(FRunner.FOnSessionEnd) then FRunner.FOnSessionEnd(FRunner, Session);
end;

procedure TLfsUIProjectRun.Renamed(UCID: Integer; const Name, OldName: string);
begin
  Tell(sePlayerRename, [UCID, Name, OldName]);
end;

procedure TLfsUIProjectRun.ScreenShown(Session: TLfsUISession; Screen: TLfsUIScreen; Shown: boolean);
const
  States: array[boolean] of string = ('hidden', 'shown');
var
  Event: TLfsUIScreenEvent;
begin
  Log(Format('Connection %d: %s %s', [Session.UCID, Screen.Name, States[Shown]]));
  if Shown and (Screen.Kind = skMenu) then FShared.MenuShown(Self, Session.UCID);
  if Shown then Event := FRunner.FOnShow else Event := FRunner.FOnHide;
  if Assigned(Event) then Event(FRunner, Session, Screen);
end;

procedure TLfsUIProjectRun.Pressed(Session: TLfsUISession; Button: TLfsButton; IsType: boolean;
  CFlags: Byte; const Text: string);
begin
  if IsType then
    Log(Format('Connection %d: typed "%s" in button %d', [Session.UCID, Text, Button.ClickID]))
  else
    Log(Format('Connection %d: clicked button %d of %s (%s)', [Session.UCID, Button.ClickID,
      Session.ScreenOf(Button.ClickID).Name, LfsClickFlagsText(CFlags)]));
  if not IsType and Assigned(FRunner.FOnClick) then FRunner.FOnClick(FRunner, Session, Button, CFlags);
  if IsType and Assigned(FRunner.FOnType) then FRunner.FOnType(FRunner, Session, Button, Text);
end;

// /i run move and /i run units come here only without the runner's Switches: with them the projects do not hear of it
procedure TLfsUIProjectRun.Command(Session: TLfsUISession; const Command, Params: string;
  var Handled: boolean);
var
  Value: Variant;
  Answer: string;
begin
  Log(Format('Connection %d: command %s %s', [Session.UCID, Command, Params]));
  if SameText(Command, LfsUIRunCommand) and (FShared.MoveCommand(Params, Session.UCID, Answer) or
    FShared.UnitsCommand(Params, Session.UCID, Answer)) then
    begin
      Log(Answer);
      ScriptSendMessage(Session.UCID, Answer);
      Handled := true;
    end
  else if Ask(seCommand, [Session.UCID, Command, Params], Value) and not VarIsNull(Value) then
    Handled := Value;
  if Assigned(FRunner.FOnCommand) then FRunner.FOnCommand(FRunner, Session, Command, Params, Handled);
end;

// The script's text for a screen's {Name}, false for none. It goes by the language alone, so each is asked for once:
// with
// 40 players there are hundreds of them at every change of a value
function TLfsUIProjectRun.LabelFor(Session: TLfsUISession; const Name: string; out Text: string): boolean;
var
  Key: string;
  Value: Variant;
  i: Integer;
begin
  Text := '';
  Result := HasFunction(LfsUIScreenTextFunction);
  if not Result then exit;
  Key := Session.Language + '|' + Name;
  if FLabels.Find(Key, i) then
    Text := FLabelTexts[i]
  else
    begin
      // Not while the script is paused
      Result := Call(LfsUIScreenTextFunction, [Session.UCID, Name], Value);
      if not Result then exit;
      if VarIsNull(Value) then Text := LfsUITextStart else Text := VarToStr(Value);
      FLabelTexts.Insert(FLabels.Add(Key), Text);
    end;
  Result := Text <> LfsUITextStart;
end;

procedure TLfsUIProjectRun.ClearLabels;
begin
  FLabels.Clear;
  FLabelTexts.Clear;
end;

procedure TLfsUIProjectRun.Placeholder(Session: TLfsUISession; const Name: string; var Value: string;
  var Found: boolean);
var
  Result: Variant;
begin
  Found := LabelFor(Session, Name, Value);
  if Found then exit;
  if SameText(Name, LfsUIUnitsPlaceholder) then
    begin
      Value := LfsUISpeedUnits[Players.Miles[PlayerKey(Session.UCID)]];
      Found := true;
      exit;
    end;
  if Ask(sePlaceholder, [Session.UCID, Name], Result) and not VarIsNull(Result) then
    begin
      Value := VarToStr(Result);
      Found := Value <> '';
    end;
  if not Found and Assigned(FRunner.FOnPlaceholder) then FRunner.FOnPlaceholder(FRunner, Session, Name, Value, Found);
end;

// A project without a script calls the published methods of its owner, as TLfsUI.SendUI does
procedure TLfsUIProjectRun.Method(Session: TLfsUISession; Button: TLfsButton; const Name: string;
  IsType: boolean; CFlags: Byte; const Text: string);
var
  Value: Variant;
  Own: TMethod;
begin
  if Call(Name, [Session.UCID, Button.ClickID, CFlags, Text], Value) then exit;
  Own.Data := FProject.Owner;
  Own.Code := nil;
  if (FExec = nil) and Assigned(FProject.Owner) then Own.Code := FProject.Owner.MethodAddress(Name);
  if Own.Code = nil then
    Log(Format('Button %d calls %s, which the script does not have', [Button.ClickID, Name]), true, lkError)
  else if IsType then
    TLfsButtonTypeEvent(Own)(Button, Session.UCID, Text)
  else
    TLfsButtonClickEvent(Own)(Button, Session.UCID, CFlags);
end;

{ What the script calls }

// Not in HostCall: Delphi clears all of a routine's local variables at each call, this buffer too
procedure TLfsUIProjectRun.ScriptSendPacket(const Kind, Data: string);
var
  Packet: TLfsBuffer;
  Size: Integer;
begin
  Size := LfsUIPacketToSend(Kind, Data, Packet);
  if FGame = nil then exit;
  FGame.Send(Packet[1], Packet, Size);
  if Assigned(FOnSent) then FOnSent(ISP_NAMES[Packet[1]], LfsUIPacketJson(Packet, Size));
end;

// In host mode a message to the connection (IS_MTC), which LFS takes only while it hosts a server; else, in single
// player too, on this computer's screen (IS_MSL): its session is 0. One with a text of setTexts goes to each alone
procedure TLfsUIProjectRun.ScriptSendMessage(UCID: Byte; const Text: string; Sound: Byte);
var
  i: Integer;
begin
  if FGame = nil then exit;
  if Pos(LfsUITextStart, Text) > 0 then
    begin
      if UCID <> 255 then ScriptSendMessage(UCID, WithTexts(UCID, Text, true), Sound)
      else
        for i := 0 to SessionCount - 1 do
          ScriptSendMessage(Sessions[i].UCID, Text, Sound);
      exit;
    end;
  if ((UCID = 0) or (UCID = 255)) and FShared.AnswersTyped then
    begin
      FShared.Tells(Text);
      Log(LfsColorless(Text), true);
    end;
  if (Sound <> SND_SILENT) and Assigned(FSounds.OnSound) then
    FSounds.OnSound(LfsUIFunctions[sfSendMessage].Name, '{"ucid":' + LfsToUtf8(IntToStr(UCID)) + ',"text":' + LfsJsQuoted(Text) +
      ',"sound":' + LfsJsQuoted(LfsUIMessageSounds[Sound]) + '}');
  if not Local and (FServer = svHost) then
    FGame.Commands.Tell(UCID, Text, Sound)
  else if (UCID = 255) or (UCID = 0) then
    FGame.Commands.Message(Text, Sound);
end;

{ say and playSound }

// The game's OutGauge and OutSim open for a script that has onGauges or onPhysics
procedure TLfsUIProjectRun.TellOuts;
var
  Opts: Word;

  function Received(Event: TLfsUIEvent; Kind: TLfsOutKind; const Name: string): boolean;
  begin
    Result := HasEvent(Event) and (FRunner.FGame.OutPort(Kind, Opts) > 0);
    if Result then Log(Format('%s received on port %d', [Name, FRunner.FGame.OutPort(Kind, Opts)]), true);
  end;

begin
  FRunner.FGame.NeedsChanged;
  Received(seGauges, ikGauge, 'Gauges');
  if Received(sePhysics, ikSim, 'Physics') and (Opts <> OSO_ALL) then
    Log(Format('LFS sends a part of the physics: set OutSim Opts to %x in its cfg.txt (it is %x)', [OSO_ALL, Opts]), true);
end;

// As GaugesReceived. OutSim does not tell the car: it is the one viewed, which Game tells
procedure TLfsUIProjectRun.PhysicsReceived(const Physics: TLfsOutSimData);
var
  PLID: Byte;
begin
  if not HasEvent(sePhysics) or FDebugger.Paused then exit;
  if Assigned(FRunner.FRace) then PLID := FRunner.FRace.ViewPLID else PLID := 0;
  Tell(sePhysics, [LfsUIPhysics(Physics, PLID)]);
end;

// The dashboard as onGauges; dropped while the script is paused, as onTimer's ticks: they would fill the queue
procedure TLfsUIProjectRun.GaugesReceived(const Packet: OutGaugePack);
begin
  if not HasEvent(seGauges) or FDebugger.Paused then exit;
  with Packet do
    Tell(seGauges, [PLID, Gear - 1, Speed * 3.6, RPM, Throttle, Brake, Clutch, Fuel * 100,
      LfsUIBitNames(ShowLights, LfsUILightNames)]);
end;

// No error in a test, which needs no file of an image: only a picture of the screen (savePicture) has them read there
procedure TLfsUIProjectRun.DrawingProblem(const Text: string);
const
  Kinds: array[boolean] of TLfsLogKind = (lkError, lkPlain);
begin
  Log(Text, true, Kinds[(FRunner.FGame <> nil) and not FRunner.FGame.IsLfs]);
end;

{ TLfsUIProjectRunner }

constructor TLfsUIProjectRunner.Create(AOwner: TComponent);
begin
  inherited;
  FRuns := TObjectList.Create;
  FIDs := TLfsButtonIDs.Create;
  FShared := TLfsUIShared.Create;
  FIncidents := TLfsUIIncidentWatch.Create;
  FRetryInterval := 5000;
  FLogNames := true;
  FSwitches := true;
  FRetry := TLfsTimer.Create(Self);
  FRetry.Enabled := false;
  FRetry.OnTimer := Retry;
  FSettle := TLfsTimer.Create(Self);
  FSettle.Enabled := false;
  FSettle.Interval := 1;
  FSettle.OnTimer := SettingsDue;
  FAdminAsked := TObjectList.Create;
end;

destructor TLfsUIProjectRunner.Destroy;
begin
  FOnChange := nil;
  Disconnect;
  Runnable := nil;
  FRuns.Free;
  FIDs.Free;
  FShared.Free;
  FIncidents.Free;
  FAdminAsked.Free;
  inherited;
end;

procedure TLfsUIProjectRunner.SetGame(const Value: TLfsBaseGame);
begin
  if Value = FGame then exit;
  if Assigned(Value) then Value.NeedLive(Self);
  Disconnect;
  LfsFollowGame(Self, FGame, Value);
  FGame := Value;
  FollowGame;
end;

procedure TLfsUIProjectRunner.TakeStandIn(StandIn: TLfsBaseGame);
begin
  FOwnGame := FGame;
  FHasStandIn := true;
  if Assigned(FOwnGame) then
    begin
      StandIn.Assign(FOwnGame);
      StandIn.DataName := FOwnGame.DataName;
      StandIn.OnError := FOwnGame.OnError;
    end;
  if Assigned(FRace) then
    begin
      FRaceGame := FRace.Game;
      FRace.Game := StandIn;
    end;
  Game := StandIn;
  // Told of their end meanwhile too: following it no more ended that
  if Assigned(FRaceGame) then FRaceGame.FreeNotification(Self);
  if Assigned(FOwnGame) then FOwnGame.FreeNotification(Self);
end;

procedure TLfsUIProjectRunner.DropStandIn;
begin
  if Assigned(FRace) then FRace.Game := FRaceGame;
  Game := FOwnGame;
  FRaceGame := nil;
  FOwnGame := nil;
  FHasStandIn := false;
end;

procedure TLfsUIProjectRunner.SetRace(const Value: TLfsRace);
begin
  LfsRelink(Self, TComponent(FRace), Value);
end;

procedure TLfsUIProjectRunner.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if Operation <> opRemove then exit;
  // Its projects are gone before
  if AComponent.IsImplementorOf(FRunnable) then FRunnable := nil;
  if AComponent = FGame then
    begin
      FGame := nil;
      Disconnect;
    end
  else if AComponent = FRace then FRace := nil;
  if AComponent = FOwnGame then FOwnGame := nil;
  if AComponent = FRaceGame then FRaceGame := nil;
  FollowGame;
end;

procedure TLfsUIProjectRunner.Told(Sender: TObject; const Text: string; Kind: TLfsLogKind);
begin
  if Assigned(FOnLog) then FOnLog(Self, Text, Kind);
  if Assigned(FOnScriptLog) then FOnScriptLog(Self, Text, Kind);
end;

// Not while the form is read or goes: it is not whole
procedure TLfsUIProjectRunner.Changed;
begin
  if Assigned(FOnChange) and ([csLoading, csDestroying] * ComponentState = []) then FOnChange(Self);
end;

{ The projects }

function TLfsUIProjectRunner.RunCount: Integer;
begin
  Result := FRuns.Count;
end;

function TLfsUIProjectRunner.GetRun(Index: Integer): TLfsUIProjectRun;
begin
  Result := TLfsUIProjectRun(FRuns[Index]);
end;

function TLfsUIProjectRunner.RunFor(Project: TLfsUIProject): TLfsUIProjectRun;
var
  i: Integer;
begin
  for i := 0 to FRuns.Count - 1 do
    begin
      Result := Runs[i];
      if Result.FProject = Project then exit;
    end;
  Result := nil;
end;

function TLfsUIProjectRunner.RunningCount: Integer;
var
  i: Integer;
begin
  Result := 0;
  for i := 0 to FRuns.Count - 1 do
    if Runs[i].Running then Inc(Result);
end;

procedure TLfsUIProjectRunner.SetRunnable(const Value: ILfsUIRunnable);
begin
  if Value = FRunnable then exit;
  if Assigned(FRunnable) then
    begin
      FRunnable.Unfollow(Self);
      TakeProjects(pcRemoved);
    end;
  ReferenceInterface(FRunnable, opRemove);
  FRunnable := Value;
  ReferenceInterface(FRunnable, opInsert);
  if FRunnable = nil then exit;
  FRunnable.Follow(Self);
  TakeProjects(pcAdded);
end;

// All of FRunnable's come, or go
procedure TLfsUIProjectRunner.TakeProjects(Change: TLfsUIProjectChange);
var
  Project: TLfsUIProject;
  i: Integer;
begin
  for i := FRunnable.ProjectCount - 1 downto 0 do
    begin
      if Change = pcAdded then Project := FRunnable.ProjectAt(FRunnable.ProjectCount - 1 - i)
      else Project := FRunnable.ProjectAt(i);
      ProjectChange(Project, Change, '', false);
      ProjectChange(Project, Change, '', true);
    end;
end;

procedure TLfsUIProjectRunner.ProjectChange(Project: TLfsUIProject; Change: TLfsUIProjectChange; const Value: string;
  Done: boolean);
var
  Run: TLfsUIProjectRun;
begin
  Run := RunFor(Project);
  if (Run = nil) and (Done or (Change <> pcAdded)) then exit;
  if Change in [pcShown, pcScreens] then
    begin
      if Change = pcShown then Run.Update else Run.DropGone;
      exit;
    end;
  if not Done then
    begin
      if Run = nil then
        begin
          Run := TLfsUIProjectRun.Create(Self, Project, FNumbers);
          FRuns.Add(Run);
          Inc(FNumbers);
        end;
      case Change of
        pcAdded: NoteName(Run, Project.FullName);
        pcRemoved: NoteName(Run, '');
        pcFile: NoteName(Run, Value);
        pcEnabled: FShared.Note(rkSwitch, Run.FNumber, LfsToUtf8(Value));
      end;
      if (Change in [pcRemoved, pcFile]) or (Change = pcEnabled) and Project.Enabled then Run.Close;
      exit;
    end;
  case Change of
    pcAdded: Run.Start;
    pcRemoved: FRuns.Remove(Run);
    pcFile:
      begin
        Run.FCounted := false;
        Run.Start;
      end;
    pcEnabled: if Project.Enabled then Run.Start;
    pcPlace: FRuns.Move(FRuns.IndexOf(Run), Project.Index);
    pcHuds: Run.Refresh;
  end;
  Changed;
end;

function TLfsUIProjectRunner.RunOf(Client: TLfsBaseGame): TLfsUIProjectRun;
var
  i: Integer;
begin
  for i := 0 to FRuns.Count - 1 do
    if Assigned(Client) and (Runs[i].FGame = Client) then
      begin
        Result := Runs[i];
        exit;
      end;
  Result := nil;
end;

function TLfsUIProjectRunner.ReadProjects: boolean;
var
  i: Integer;
begin
  Result := false;
  for i := 0 to FRuns.Count - 1 do
    if Runs[i].Open then Result := true;
end;

procedure TLfsUIProjectRunner.Reload;
var
  i: Integer;
begin
  for i := 0 to FRuns.Count - 1 do
    Runs[i].Reload;
end;

{ The connection }

function TLfsUIProjectRunner.Connected: boolean;
begin
  Result := FRunning and Assigned(FGame) and FGame.Active;
end;

// The server whose data the projects have (TLfsBaseGame.DataName)
function TLfsUIProjectRunner.DataName: string;
begin
  if Assigned(FGame) then Result := FGame.DataName else Result := '';
end;

function TLfsUIProjectRunner.GameNeeds: TLfsGameNeeds;
var
  i: Integer;
begin
  Result := [];
  if not FRunning then exit;
  // For the log, whenever it is switched on
  Result := [needColors];
  for i := 0 to FRuns.Count - 1 do
    if Runs[i].IsOpen then Result := Result + Runs[i].Needs;
end;

function TLfsUIProjectRunner.Waiting: boolean;
begin
  Result := FWanted and not Connected;
end;

function TLfsUIProjectRunner.Connect: boolean;
begin
  if FGame = nil then raise ELfsUI.CreateFmt('%s has no Game', [Name]);
  Result := Connected;
  if Result then exit;
  // Also with none that is on: one switched on later runs at once
  ReadProjects;
  // What Retry looks for would connect once more
  FGame.GiveUpLooking;
  FWanted := true;
  FOverlapsTold := false;
  Result := TryConnect;
  FWanted := Result or (FRetryInterval > 0);
  if Waiting then Told(Self, 'Trying again until LFS answers', lkPlain);
  Changed;
end;

// Another LFS than this computer's can take long to answer, or never do
function TLfsUIProjectRunner.TryConnect: boolean;
var
  Place: string;
  i: Integer;
begin
  FGame.Active := false;
  // Behind Race: a script asks it about the packet its event came from
  LfsFollowGame(Self, FGame, FGame);
  FAnswered := false;
  FRaceKind := RaceNone;
  FRunning := true;
  Place := FGame.Place;
  if Place <> '' then
    begin
      Told(Self, Format('Connecting to %s ...', [Place]), lkPlain);
      LfsPaintWindows;
    end;
  FGame.Active := true;
  Result := FGame.Active;
  if (Place <> '') and not Result then
    Told(Self, 'Not connected. Is LFS or the host running, and is its InSim port open for this computer?', lkError);
  FRunning := Result;
  FRetry.Interval := Max(FRetryInterval, 1);
  FRetry.Enabled := not Result and (FRetryInterval > 0);
  if not Result then exit;
  if FGame.WatchOnly then
    Told(Self, 'Watch only: the projects run, but nothing they do reaches LFS. The log has it as Not sent', lkPlain);
  for i := 0 to FRuns.Count - 1 do
    if Runs[i].IsOpen then Join(Runs[i]);
  if not FOverlapsTold then TellOverlaps;
  FOverlapsTold := true;
  Changed;
end;

// The connection ended, not by Disconnect; Answered: LFS had taken it before
procedure TLfsUIProjectRunner.Lost(Answered: boolean);
begin
  if Answered then
    begin
      Told(Self, 'The connection to LFS is lost. Trying again until it is back', lkError);
      FRetry.Interval := FRetryInterval;
    end
  else
    begin
      Told(Self, 'LFS ended the connection at once: is the admin password right? Trying again every minute', lkError);
      FRetry.Interval := RefusedInterval;
    end;
  FRetry.Enabled := true;
end;

procedure TLfsUIProjectRunner.Retry(Sender: TObject);
begin
  FRetry.Enabled := false;
  if FWanted and Assigned(FGame) then FGame.LookForLfs(Reached);
end;

procedure TLfsUIProjectRunner.Reached(Sender: TObject; Reached: boolean);
begin
  if not FWanted then
    FGame.GiveUpLooking
  else if Reached then
    TryConnect
  else
    FRetry.Enabled := true;
end;

procedure TLfsUIProjectRunner.Disconnect;
var
  i: Integer;
begin
  FWanted := false;
  FRetry.Enabled := false;
  if Assigned(FGame) then FGame.GiveUpLooking;
  CloseMenu;
  if FRunning then
    begin
      // While Game is connected: a script that ends gives LFS its camera, lights and AI cars back
      for i := 0 to FRuns.Count - 1 do
        if Runs[i].IsOpen then Runs[i].EndRun;
      if Assigned(FGame) then FGame.Active := false;
      FShared.Note(rkEnd);
    end;
  FRunning := false;
  FAnswered := false;
  ForgetAsked;
  if Assigned(Tap) then Tap.RunEnded;
  Changed;
end;

{ Recording }

function TLfsUIProjectRunner.GetTap: TLfsUIRecordingWriter;
begin
  Result := FShared.Tap;
end;

procedure TLfsUIProjectRunner.SetTap(const Value: TLfsUIRecordingWriter);
var
  i: Integer;
begin
  if Assigned(FShared.Tap) then FShared.Tap.Follow(nil);
  FShared.Tap := Value;
  FollowGame;
  if Value = nil then exit;
  for i := 0 to FRuns.Count - 1 do
    NoteName(Runs[i], Runs[i].FProject.FullName);
end;

procedure TLfsUIProjectRunner.NoteName(Run: TLfsUIProjectRun; const FileName: string);
begin
  FShared.Note(rkNamed, Run.FNumber, LfsToUtf8(LfsFileTitle(FileName)));
end;

// Also as it is another now or gone, or the Tap would go on with that one
procedure TLfsUIProjectRunner.FollowGame;
begin
  if Assigned(FShared) and Assigned(FShared.Tap) then FShared.Tap.Follow(FGame);
end;

{ Commands }

// To the player alone, a message for each of its lines and for each part of a longer one
procedure TLfsUIProjectRunner.Say(UCID: Byte; const Text: string);
const
  Longest = 110; // characters: LFS takes 127 bytes, some for the code pages of other alphabets
var
  Lines, Parts: TStringList;
  Line: string;
  i, j: Integer;
begin
  if not Connected then exit;
  Lines := TStringList.Create;
  Parts := TStringList.Create;
  try
    Lines.Text := Text;
    for i := 0 to Lines.Count - 1 do
      begin
        LfsWrap(Lines[i], Longest, Parts);
        for j := 0 to Parts.Count - 1 do
          begin
            Line := LfsToLiteral(Parts[j]);
            FShared.Tells(Line);
            // LFS takes no IS_MTC in single player, where only the host (0) is
            if FGame.Host and (UCID > 0) then FGame.Commands.Tell(UCID, Line) else FGame.Commands.Message(Line);
          end;
      end;
  finally
    Parts.Free;
    Lines.Free;
  end;
end;

// ... and to the log
procedure TLfsUIProjectRunner.Answer(UCID: Byte; const Text: string);
begin
  Told(Self, StringReplace(Text, #10, '. ', [rfReplaceAll]), lkPlain);
  Say(UCID, Text);
end;

// The project whose name Text begins with, or whose number: a name can have spaces, the longest one counts. Rest is what
// stands behind
function TLfsUIProjectRunner.RunNamed(const Text: string; out Rest: string): TLfsUIProjectRun;
var
  Behind: string;
  i, Longest: Integer;
begin
  Result := nil;
  Longest := 0;
  for i := 0 to FRuns.Count - 1 do
    if (Length(Runs[i].FProject.Title) > Longest) and BeginsWith(Text, Runs[i].FProject.Title, Behind) then
      begin
        Result := Runs[i];
        Longest := Length(Result.FProject.Title);
        Rest := Behind;
      end;
  if Assigned(Result) then exit;
  i := StrToIntDef(LfsFirstWord(Text, Rest), 0);
  if (i > 0) and (i <= FRuns.Count) then Result := Runs[i - 1];
end;

// The words move and settings are the runner's: a project of that name goes by its number
procedure TLfsUIProjectRunner.Command(const Text: string; UCID: Byte; const By: string);
var
  Name, Word, Reply: string;
  Run: TLfsUIProjectRun;
  i: Integer;
begin
  Name := Trim(Text);
  if Name = '' then
    begin
      for i := 0 to FRuns.Count - 1 do
        Answer(UCID, Runs[i].Line);
      exit;
    end;
  if FShared.MoveCommand(Name, UCID, Reply) then
    begin
      Answer(UCID, Reply);
      exit;
    end;
  if SameText(Name, LfsUISettingsWord) then
    begin
      ShowSettings(UCID);
      exit;
    end;
  Run := RunNamed(Name, Word);
  if Run = nil then
    begin
      Answer(UCID, Format('There is no project %s here. /i %s lists them', [Name, LfsUIRunCommand]));
      exit;
    end;
  if SameText(Word, LfsUISettingsWord) then
    ShowSettings(UCID, Run)
  else if (Word = '') or SameText(Word, 'on') or SameText(Word, 'off') or SameText(Word, 'reload') then
    begin
      if SameText(Word, 'reload') then Run.Reload else Run.FProject.Enabled := not SameText(Word, 'off');
      Answer(UCID, Run.Line);
    end
  else
    SettingCommand(Run, Word, UCID, By);
end;

{ Settings changed from inside LFS }

// Text: a setting's name, alone or with its new value, and later behind it: once no race runs
procedure TLfsUIProjectRunner.SettingCommand(Run: TLfsUIProjectRun; const Text: string; UCID: Byte; const By: string);
const
  Later = ' later';
var
  Name, Value, Reply: string;
  Waits: boolean;
begin
  Name := LfsFirstWord(Text, Value);
  if Value = '' then
    begin
      Answer(UCID, Run.SettingText(Name));
      exit;
    end;
  Waits := SameText(Copy(Value, Length(Value) - Length(Later) + 1, MaxInt), Later);
  if Waits then Value := TrimRight(Copy(Value, 1, Length(Value) - Length(Later)));
  if not Run.ChangeSetting(Name, Value, By, Reply) then
    begin
      Answer(UCID, Reply);
      exit;
    end;
  if Waits and Run.NewSettings and Racing then
    Reply := Reply + ', from the end of this race on'
  else if Run.NewSettings or not Run.Running then
    Run.Reload;
  Say(UCID, Reply);
end;

function TLfsUIProjectRunner.Racing: boolean;
begin
  Result := FRaceKind <> RaceNone;
end;

procedure TLfsUIProjectRunner.SettleSettings;
begin
  FSettle.Enabled := true;
end;

procedure TLfsUIProjectRunner.SettingsDue(Sender: TObject);
var
  i: Integer;
begin
  FSettle.Enabled := false;
  if not Connected or Racing then exit;
  for i := 0 to FRuns.Count - 1 do
    if Runs[i].FNewSettings and not (Assigned(FMenu) and TLfsUISettingsMenu(FMenu).Shows(Runs[i])) then
      Runs[i].Reload;
end;

// A race begins while another one runs: /restart, which brings no TINY_REN. The projects have their new settings from this
// race on, but behind a qualifying, whose race it is
procedure TLfsUIProjectRunner.SettleAtStart(const Packet: IS_RST);
var
  i: Integer;
begin
  if (Packet.ReqI <> 0) or (FRaceKind <> RaceRuns) then exit;
  for i := 0 to FRuns.Count - 1 do
    if Runs[i].FNewSettings then Runs[i].Reload;
end;

// Its menu where it can be seen, else the names in the answer
procedure TLfsUIProjectRunner.ShowSettings(UCID: Byte; Run: TLfsUIProjectRun);
var
  Game: TLfsBaseGame;
  i: Integer;
begin
  if not Connected then exit;
  if FTyping or FGame.WatchOnly then
    begin
      for i := 0 to FRuns.Count - 1 do
        if (Run = nil) and (Runs[i].SettingCount > 0) or (Run = Runs[i]) then
          Answer(UCID, iif(Run = nil, Format('%d %s: %s', [i + 1, Runs[i].FProject.Title, Runs[i].SettingsText(true)]),
            Runs[i].SettingNames));
      exit;
    end;
  if FMenu = nil then
    begin
      Game := TLfsBaseGame.Create(nil);
      Game.OnSent := MenuSent;
      Game.Flags := FGame.Flags;
      Game.Version := FGame.Version;
      Game.IDs := FIDs;
      Game.Active := true;
      FMenu := TLfsUISettingsMenu.Create(Self, Game);
      FShared.OwnMenu := FMenu;
    end;
  TLfsUISettingsMenu(FMenu).Open(UCID, Run);
end;

// LFS gets the menu's buttons alone: it is no program of its own that connects and asks
procedure TLfsUIProjectRunner.MenuSent(Sender: TObject; const Packet; Len: Integer);
var
  Buttons: TLfsBuffer;
begin
  if not Assigned(FGame) or not (TLfsBuffer(Packet)[1] in [ISP_BTN, ISP_BFN]) or (Len > SizeOf(Buttons)) then exit;
  Move(Packet, Buttons, Len);
  FGame.Send(Buttons[1], Buttons, Len);
end;

procedure TLfsUIProjectRunner.CloseMenu;
begin
  if Assigned(FShared) then FShared.OwnMenu := nil;
  FreeAndNil(FMenu);
end;

procedure TLfsUIProjectRunner.TypeLine(const Text: string; ProjectsOnly: boolean);
var
  Line: string;
  Packet: IS_III;
  IsCommand: boolean;
begin
  Line := Trim(Text);
  if Line = '' then exit;
  if not Connected then raise ELfsUI.Create('Not connected to LFS');
  if (FGame.Prefix <> #0) and (Line[1] = Char(FGame.Prefix)) then Line := '/i ' + Copy(Line, 2, MaxInt);
  if Length(LfsBytes(Line)) >= SizeOf(Packet.Msg) then
    raise ELfsUI.CreateFmt('LFS takes %d characters at most', [SizeOf(Packet.Msg) - 1]);
  IsCommand := LfsInSimCommand(Line, 0, Packet);
  if ProjectsOnly and not IsCommand then
    raise ELfsUI.CreateFmt('Only a command of the project: /i name, or %sname', [Trim(Char(FGame.Prefix))]);
  if FGame.WatchOnly and not IsCommand then
    raise ELfsUI.Create('Watch only: LFS gets no commands and no chat from here');
  FShared.Note(rkTyped, 0, LfsTextToUtf8(Line));
  FShared.Typed;
  FTyping := true;
  try
    if IsCommand then GamePacket(Packet) else FGame.Commands.Line(Line);
  finally
    FTyping := false;
  end;
end;

// The project's button on this computer's screen, and LFS's number of it, by which its game knows a click
function TLfsUIProjectRunner.NeedButton(Run: TLfsUIProjectRun; ClickID: Integer; out LfsID: Byte): TLfsButton;
var
  Session: TLfsUISession;
  ID: Integer;
begin
  if not Connected then raise ELfsUI.Create('Not connected to LFS');
  Session := Run.Find(0);
  Result := nil;
  if Assigned(Session) and not Session.Hidden and (ClickID in [0..CLICKID_MAX]) then Result := Session.Button(ClickID);
  ID := Run.LfsButtonOf(ClickID);
  LfsID := Max(ID, 0);
  if (Result = nil) or (ID < 0) then raise ELfsUI.CreateFmt('Button %d is not shown', [ClickID]);
end;

procedure TLfsUIProjectRunner.Click(Run: TLfsUIProjectRun; ClickID: Integer; CFlags: Byte);
var
  Button: TLfsButton;
  Packet: IS_BTC;
  LfsID: Byte;
begin
  Button := NeedButton(Run, ClickID, LfsID);
  Packet := LfsButtonClick(Button, 0, CFlags);
  Packet.ClickID := LfsID;
  // LFS opens its dialog then, and tells what was typed there
  if Button.MaxChars > 0 then raise ELfsUI.CreateFmt('Button %d is one to type in', [ClickID]);
  FShared.Typed;
  Pass(Run, Packet);
end;

procedure TLfsUIProjectRunner.TypeIn(Run: TLfsUIProjectRun; ClickID: Integer; const Text: string);
var
  Packet: IS_BTT;
  LfsID: Byte;
begin
  Packet := LfsButtonTyped(NeedButton(Run, ClickID, LfsID), 0, Text);
  Packet.ClickID := LfsID;
  FShared.Typed;
  Pass(Run, Packet);
end;

// /i run, before the projects hear of it. On a server only the host and its admins may: LFS is asked who is one now
function TLfsUIProjectRunner.CommandTyped(const Packet): boolean;
var
  Text, Reply: string;
  UCID: Byte;
begin
  Result := FSwitches and BeginsWith(LfsUITypedCommand(Packet, Char(FGame.Prefix)), LfsUIRunCommand, Text);
  if not Result then exit;
  Text := LfsFromLiteral(Text);
  UCID := IS_III(Packet).UCID;
  // The driver here is 0, whatever connection of a server they are
  if not FGame.Host then
    begin
      if not LfsUITypedHere(Packet) then exit;
      UCID := 0;
    end;
  // Each player's own to choose
  if FShared.UnitsCommand(Text, UCID, Reply) then Answer(UCID, Reply) else AskAdmin(UCID, Text);
end;

procedure TLfsUIProjectRunner.AskAdmin(UCID: Byte; const Text: string; Ask: TObject);
var
  Asked: TAdminAsk;
begin
  Asked := TAdminAsk.Create;
  Asked.UCID := UCID;
  Asked.Text := Text;
  Asked.Ask := Ask;
  if UCID > 0 then
    begin
      FAdminAsked.Add(Asked);
      FGame.Commands.Tiny(TINY_NCN, AdminRequest);
      exit;
    end;
  try
    MayDo(0, iif(FGame.Host, 'the host', ''), Text, Ask);
  finally
    Asked.Free;
  end;
end;

procedure TLfsUIProjectRunner.MayDo(UCID: Byte; const By, Text: string; Ask: TObject);
begin
  if Ask = nil then
    Command(Text, UCID, By)
  else if Assigned(FMenu) then
    TLfsUISettingsMenu(FMenu).Allowed(UCID, By, Ask as TLfsUISettingAsk);
end;

// In the order they came
function TLfsUIProjectRunner.AdminTold(const Packet: IS_NCN): boolean;
var
  Asked: TAdminAsk;
  i: Integer;
begin
  Result := Packet.ReqI = AdminRequest;
  if not Result then exit;
  i := 0;
  while i < FAdminAsked.Count do
    begin
      Asked := FAdminAsked[i] as TAdminAsk;
      Inc(i);
      if Asked.UCID <> Packet.UCID then continue;
      Dec(i);
      FAdminAsked.Extract(Asked);
      try
        if Packet.Admin <> 0 then
          MayDo(Packet.UCID, LfsColorless(LfsStr(Packet.PName)), Asked.Text, Asked.Ask)
        else
          begin
            if Assigned(FMenu) then FMenu.CloseMenus(Packet.UCID);
            Answer(Packet.UCID, Format('/i %s is for admins', [LfsUIRunCommand]));
          end;
      finally
        Asked.Free;
      end;
    end;
end;

// What UCID asked for, everybody without one
procedure TLfsUIProjectRunner.ForgetAsked(UCID: Integer);
var
  i: Integer;
begin
  for i := FAdminAsked.Count - 1 downto 0 do
    if (UCID < 0) or ((FAdminAsked[i] as TAdminAsk).UCID = UCID) then FAdminAsked.Delete(i);
end;

{ HUDs that cover each other }

// Told for each project whose overlays lie over those of one before it, or of any other one for Run, with the place
// below that is free. Each is taken to go where it was told to
procedure TLfsUIProjectRunner.TellOverlaps(Run: TLfsUIProjectRun);
var
  Taken: array of record
    Place: TRect;
    By: TLfsUIProjectRun;
  end;

  // Whose places Rects, so many units further down, cover: their names, '' for none
  function Covered(const Rects: TLfsRects; Down: Integer): string;
  var
    Names: TStringList;
    Place, Both: TRect;
    i, j: Integer;
  begin
    Names := TStringList.Create;
    try
      for i := 0 to High(Rects) do
        begin
          Place := Rects[i];
          OffsetRect(Place, 0, Down);
          for j := 0 to High(Taken) do
            if IntersectRect(Both, Place, Taken[j].Place) and (Names.IndexOf(Taken[j].By.FProject.Title) < 0) then
              Names.Add(Taken[j].By.FProject.Title);
        end;
      Result := StringReplace(Trim(Names.Text), #13#10, ', ', [rfReplaceAll]);
    finally
      Names.Free;
    end;
  end;

  procedure Look(One: TLfsUIProjectRun; Quiet: boolean);
  var
    Rects: TLfsRects;
    Names, Place: string;
    i, Down, Room: Integer;
  begin
    Rects := One.FProject.StartOverlays;
    Down := 0;
    Names := '';
    if not Quiet then Names := Covered(Rects, 0);
    if Names <> '' then
      begin
        Room := LfsUIScreenUnits;
        for i := 0 to High(Rects) do
          Room := Min(Room, LfsUIScreenUnits - Rects[i].Bottom);
        while (Down <= Room) and (Covered(Rects, Down) <> '') do
          Inc(Down);
        if Down > Room then
          Down := 0
        else
          begin
            Place := One.FProject.OverlayMove;
            if Place = '' then Place := '0,0';
            i := Pos(',', Place);
            Place := Copy(Place, 1, i) + IntToStr(StrToIntDef(Trim(Copy(Place, i + 1, MaxInt)), 0) + Down);
          end;
        if Down = 0 then
          Told(Self, Format('%s: its HUDs cover those of %s', [One.FProject.Title, Names]), lkPlain)
        else
          Told(Self, Format('%s: its HUDs cover those of %s. move=%s shows them below', [One.FProject.Title, Names, Place]),
            lkPlain);
      end;
    for i := 0 to High(Rects) do
      begin
        SetLength(Taken, Length(Taken) + 1);
        Taken[High(Taken)].Place := Rects[i];
        OffsetRect(Taken[High(Taken)].Place, 0, Down);
        Taken[High(Taken)].By := One;
      end;
  end;

var
  i: Integer;
begin
  Taken := nil;
  for i := 0 to FRuns.Count - 1 do
    if Runs[i].IsOpen and (Runs[i] <> Run) then Look(Runs[i], Assigned(Run));
  if Assigned(Run) then Look(Run, false);
end;

{ The projects on the connection }

// The project runs over the connection of Game, and as it is set up
procedure TLfsUIProjectRunner.Join(Run: TLfsUIProjectRun);
begin
  with Run.FGame do
    begin
      Version := Self.FGame.Version;
      Flags := Self.FGame.Flags + LfsNeedFlags(Run.Needs);
      Prefix := Self.FGame.Prefix;
      UpdateRate := Self.FGame.UpdateRate;
    end;
  if not FGame.WatchOnly and (LfsNeedFlags(Run.Needs) - FGame.AskedFlags <> []) then
    Told(Self, Run.FProject.Title + ': LFS asks about join requests from the next connection on', lkPlain);
  Run.FGame.Active := true;
  Changed;
end;

// LFS's version, on which the project's script loads
procedure TLfsUIProjectRunner.Greet(Run: TLfsUIProjectRun);
begin
  Run.FInterval := 0;
  Run.FWaited := 0;
  Run.FGame.Put(ikInSim, FVersion, SizeOf(FVersion));
end;

procedure TLfsUIProjectRunner.Closed(Run: TLfsUIProjectRun);
var
  Buttons: IS_BFN;
  UCID: Integer;
begin
  FillChar(Buttons, SizeOf(Buttons), 0);
  Buttons.SubT := BFN_CLEAR;
  Buttons.UCID := 255;
  Run.FGame.Send(ISP_BFN, Buttons, SizeOf(Buttons));
  Run.FOpen := false;
  for UCID := 0 to 255 do
    JoinAnswered(Run, UCID, true);
  SetInterval;
end;

// The ReqI the request ReqI of Run has in LFS
function TLfsUIProjectRunner.RequestOf(Run: TLfsUIProjectRun; ReqI: Byte): Byte;
var
  i, Unused: Integer;
begin
  Unused := OthersRequest;
  for i := FirstRequest to 255 do
    if FRequests[i].Run = nil then
      Unused := i
    else if (FRequests[i].Run = Run) and (FRequests[i].ReqI = ReqI) then
      begin
        Result := i;
        exit;
      end;
  Result := Unused;
  if Unused = OthersRequest then exit;
  FRequests[Unused].Run := Run;
  FRequests[Unused].ReqI := ReqI;
end;

{ What the projects send }

procedure TLfsUIProjectRunner.Received(Run: TLfsUIProjectRun; const Data; Len: Integer);
var
  Packet: TLfsBuffer;
begin
  if Len > SizeOf(Packet) then exit;
  // Game was freed: no project is on it any more
  if FGame = nil then
    begin
      Run.FOpen := false;
      exit;
    end;
  Move(Data, Packet, Len);
  case Packet[1] of
    ISP_ISI:
      begin
        Run.FOpen := true;
        if not FAnswered then exit;
        // Later than the others: the cars in the race it has to ask for itself
        Greet(Run);
        Run.FGame.Commands.Tiny(TINY_NPL, 1);
        exit;
      end;
    ISP_TINY:
      if IS_TINY(Data).SubT = TINY_CLOSE then
        begin
          Closed(Run);
          exit;
        end;
    ISP_SMALL:
      if IS_SMALL(Data).SubT = SMALL_NLI then
        begin
          Run.FInterval := IS_SMALL(Data).UVal;
          SetInterval;
          exit;
        end;
    ISP_JRR:
      if IS_JRR(Data).PLID = 0 then
        begin
          JoinAnswered(Run, IS_JRR(Data).UCID, IS_JRR(Data).JRRAction = JRR_SPAWN);
          exit;
        end;
  end;
  if FGame.HoldsBack(Packet) then
    begin
      Run.PacketNotSent(Packet);
      exit;
    end;
  // A button's ReqI is no request
  if (Packet[1] <> ISP_BTN) and (Packet[2] <> 0) then Packet[2] := RequestOf(Run, Packet[2]);
  FGame.Send(Packet[1], Packet, Len);
end;

// The car updates as often as the project that wants the most of them, and at least at the game's own rate, which the
// race's map and a recording go by: a project that wants fewer has them left out (CarsUpdated). A test sends some by
// hand, all of them for its project: there its rate alone counts
procedure TLfsUIProjectRunner.SetInterval;
var
  i, Shortest, Own: Integer;
begin
  if not FAnswered then exit;
  Shortest := MaxInt;
  for i := 0 to FRuns.Count - 1 do
    if Runs[i].FOpen and (Runs[i].FInterval > 0) then Shortest := Min(Shortest, Runs[i].FInterval);
  Own := LfsInSimUpdateRateMs[FGame.UpdateRate];
  if (Shortest = MaxInt) or (Shortest > Own) and not FHasStandIn then Shortest := Own;
  if Shortest = FInterval then exit;
  FInterval := Shortest;
  FGame.SendNLI(FInterval);
end;

procedure TLfsUIProjectRunner.JoinAnswered(Run: TLfsUIProjectRun; UCID: Byte; Allow: boolean);
var
  i: Integer;
begin
  if not (UCID in Run.FAsked) then exit;
  Exclude(Run.FAsked, UCID);
  for i := 0 to FRuns.Count - 1 do
    if not Allow then
      Exclude(Runs[i].FAsked, UCID)
    else if UCID in Runs[i].FAsked then
      exit;
  FGame.Commands.AnswerJoin(UCID, Allow);
end;

{ What LFS sends }

procedure TLfsUIProjectRunner.Pass(Run: TLfsUIProjectRun; const Packet);
begin
  if not Run.FOpen then exit;
  Run.FGame.Put(ikInSim, Packet, FGame.PacketLength(Packet));
  // At once: a script asks Race about it, which has the packet already and not the next one yet
  Run.FGame.Process;
end;

procedure TLfsUIProjectRunner.PassToAll(const Packet);
var
  i: Integer;
begin
  for i := 0 to FRuns.Count - 1 do
    Pass(Runs[i], Packet);
end;

procedure TLfsUIProjectRunner.GameNotice(Notice: TLfsGameNotice; Data: Pointer);
var
  i: Integer;
begin
  for i := 0 to FRuns.Count - 1 do
    case Notice of
      gnGauges: Runs[i].GaugesReceived(OutGaugePack(Data^));
      gnPhysics: Runs[i].PhysicsReceived(TLfsOutSimData(Data^));
    end;
end;

procedure TLfsUIProjectRunner.GamePacket(const Packet);
begin
  if not FRunning then exit;
  if TLfsBuffer(Packet)[1] = ISP_MSO then MessageReceived(IS_MSO(Packet)) else ForProjects(Packet);
end;

// LFS's own words and what is said: in the log, all of it or on a line typed at the program, with its colours. The
// projects get it with them only when the Flags ask for that
procedure TLfsUIProjectRunner.MessageReceived(const Packet: IS_MSO);
var
  Plain: IS_MSO;
begin
  if (FLogMessages or FShared.AnswersTyped) and not FShared.WasTold(LfsStr(Packet.Msg)) then
    Told(Self, LfsFromText(LfsStr(Packet.Msg)), lkMessage);
  Plain := FGame.PlainMessage(Packet);
  if AF_ISF_MSO_COLS in FGame.Flags then ForProjects(Packet) else ForProjects(Plain);
end;

function TLfsUIProjectRunner.LinksWanted: boolean;
var
  i: Integer;
begin
  Result := true;
  for i := 0 to FRuns.Count - 1 do
    if Runs[i].FOpen and Runs[i].FWantsLinks then exit;
  Result := false;
end;

procedure TLfsUIProjectRunner.ForProjects(const Packet);
var
  Bytes: TLfsBuffer absolute Packet;
  Answer: TLfsBuffer;
  Car: IS_NPL;
  Run: TLfsUIProjectRun;
  ClickID: Byte;
  Answered: boolean;
  i: Integer;
begin
  if (Bytes[1] in [ISP_III, ISP_MSO]) and CommandTyped(Packet) then exit;
  if (Bytes[1] = ISP_NCN) and AdminTold(IS_NCN(Packet)) then exit;
  Run := FRequests[Bytes[2]].Run;
  if Assigned(Run) and not (Bytes[1] in [ISP_NONE, ISP_BTC, ISP_BTT]) then
    begin
      Move(Packet, Answer, FGame.PacketLength(Packet));
      Answer[2] := FRequests[Bytes[2]].ReqI;
      Pass(Run, Answer);
      exit;
    end;
  if (Bytes[1] in [ISP_MCI, ISP_NPL, ISP_CON, ISP_OBH]) and Assigned(FRace) and LinksWanted then FIncidents.Take(Packet, FRace);
  if Assigned(FMenu) then TLfsUISettingsMenu(FMenu).Take(Packet, FGame.PacketLength(Packet));
  case Bytes[1] of
    // The connection ended, by the program or by LFS
    ISP_NONE:
      begin
        Answered := FAnswered;
        FAnswered := false;
        ForgetAsked;
        CloseMenu;
        for i := 0 to FRuns.Count - 1 do
          if Runs[i].FOpen then Runs[i].FGame.Active := false;
        FRunning := false;
        FWanted := FWanted and (FRetryInterval > 0);
        if FWanted then Lost(Answered);
        Changed;
      end;
    ISP_VER:
      begin
        FVersion := IS_VER(Packet);
        FIncidents.Clear;
        FAnswered := true;
        // The projects' own lines come with the debug log alone, and none without a project that is on. Without their
        // names it would be there twice
        if FLogNames then Told(Self, LfsUIConnectedText(FVersion), lkPlain);
        FInterval := LfsInSimUpdateRateMs[FGame.UpdateRate];
        for i := 0 to FRuns.Count - 1 do
          if Runs[i].FOpen then
            begin
              Greet(Runs[i]);
              Runs[i].FGame.Process;
            end;
      end;
    // Game answers what keeps the connection alive
    ISP_TINY:
      begin
        if IS_TINY(Packet).SubT <> TINY_NONE then PassToAll(Packet);
        if IS_TINY(Packet).SubT = TINY_REN then
          begin
            FRaceKind := RaceNone;
            SettleSettings;
          end;
      end;
    ISP_STA:
      begin
        FRaceKind := IS_STA(Packet).RaceInProg;
        PassToAll(Packet);
        SettleSettings;
      end;
    ISP_RST:
      begin
        SettleAtStart(IS_RST(Packet));
        if IS_RST(Packet).ReqI = 0 then FRaceKind := iif(IS_RST(Packet).QualMins > 0, RaceQualifying, RaceRuns);
        PassToAll(Packet);
      end;
    ISP_BTC, ISP_BTT:
      begin
        Run := RunOf(FIDs.UserOf(IS_BTC(Packet).ClickID, ClickID));
        if Assigned(Run) then Pass(Run, Packet);
      end;
    ISP_MCI: CarsUpdated(IS_MCI(Packet));
    // LFS gives the number of a connection that left to another one, which did not type this one's commands
    ISP_CNL:
      begin
        ForgetAsked(IS_CNL(Packet).UCID);
        PassToAll(Packet);
      end;
    ISP_NPL:
      begin
        Car := IS_NPL(Packet);
        // With WatchOnly LFS asks another program: the scripts are asked as the car comes, their answer is only told
        if FGame.WatchOnly and (Car.ReqI = 0) then Car.NumP := 0;
        if Car.NumP = 0 then JoinRequested(Car);
        if IS_NPL(Packet).NumP > 0 then PassToAll(Packet);
      end;
  else
    PassToAll(Packet);
  end;
end;

// An update is several packets when there are many cars: all of them or none for a project
procedure TLfsUIProjectRunner.CarsUpdated(const Packet: IS_MCI);
var
  Run: TLfsUIProjectRun;
  i: Integer;
begin
  for i := 0 to FRuns.Count - 1 do
    begin
      Run := Runs[i];
      if (Packet.NumC > 0) and (Packet.Info[0].Info and CCI_FIRST <> 0) then
        begin
          Inc(Run.FWaited, FInterval);
          Run.FUpdated := Run.FWaited >= Run.FInterval;
          // What is over counts for the next: 100 ms of updates every 30 come after 120, 90, 90 ...
          if Run.FUpdated then Run.FWaited := Run.FWaited mod Max(Run.FInterval, 1);
        end;
      if Run.FUpdated then Pass(Run, Packet);
    end;
end;

// All are noted before the first one is told: its answer comes at once
procedure TLfsUIProjectRunner.JoinRequested(const Car: IS_NPL);
var
  i: Integer;
  Asked: boolean;
begin
  Asked := false;
  for i := 0 to FRuns.Count - 1 do
    if Runs[i].FOpen and (AF_ISF_REQ_JOIN in Runs[i].FGame.AskedFlags) then
      begin
        Include(Runs[i].FAsked, Car.UCID);
        Asked := true;
      end;
  if not Asked then FGame.Commands.AnswerJoin(Car.UCID, true);
  for i := 0 to FRuns.Count - 1 do
    if Car.UCID in Runs[i].FAsked then Pass(Runs[i], Car);
end;

end.
