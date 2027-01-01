{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsUIScriptRun;

{$INCLUDE .\LfsDefines.inc}

// A project's script as it runs, by quickjs-ng (LfsJs): loaded, called, stopped in a debugger; and what the projects that
// run at once share.
// - A ucid is a connection's session, as LfsUISessions numbers them: with AF_ISF_LOCAL this computer's is 0 whatever LFS
//   calls it, and a connection the program cannot reach is -1, which the functions taking a ucid ignore.
// - An array or a plain object given to a function comes as its JSON text.
// - A call running longer than a second is stopped (an endless loop) with an error in the log.
// - Debugger: the events that come while the script is paused wait and run when it goes on, and so do setTimeout's
//   functions; onTimer's ticks, onGauges, onPhysics and onPacket are dropped, onPlaceholder and onCommand not called
//   (their answer is needed at once). Unloading or loading the script again while paused stops it first.
// What its functions do and when its events come is in the units above: a part (TLfsUIScriptPart) for each subject, and
// the descendant TLfsUIProjectRun, which has them all.

interface

uses
  SysUtils, Classes, Contnrs, Variants, Math, InSim, LfsTypes, LfsClock, LfsCommands, LfsGame, LfsUI, LfsUIProject,
  LfsUISettings, LfsUISessions, LfsRace, LfsJs, LfsJsDebugger, LfsUIDrawing, LfsSound, LfsUIPlayers, LfsUIRecording,
  LfsUIScript;

type
  TLfsUIScriptRun = class;

  TLfsUIToldEvent = procedure(const Name: string; const Json: TLfsUtf8) of object;

  // How projects that run at once work together: the messages they tell each other (tellProjects) and the values they
  // share (setShared, getShared). A part of their TLfsUIProjectRunner, also for one alone.
  // - The others are told at the next tick of the clock, when the script's call has ended: no script runs inside
  //   another's, and two that answer each other for ever do not stop the program.
  // - A value belongs to the project that set it last, and goes as that one ends. Json null: none.
  // - A player has one menu open: another project's closes as one is shown.
  // - An AI car is driven by the first project that does so, until it ends, lets go of it or a race starts.
  // - The camera and the start lights, which there are once: a script that ends gives them back to LFS, unless another
  //   one has them since.
  // - What the scripts draw (draw) is seen in one window over LFS, there while one of them draws.
  // - They speak with one voice (say), one after the other.
  // - What a player chose (/i run units) holds for all.
  TLfsUIShared = class
  private
    FRuns: TList; // of the TLfsUIScriptRun that are open
    FValues, FNews: TObjectList; // of TSharedItem: the values, and what the others are not told yet
    FTimer: TLfsTimer;
    FOnTold: TLfsUIToldEvent;
    FTypedAt: Double; // LfsClockTicks of the last line typed at the program, 0: none
    FTold: TStringList; // the messages told since
    FOverlay: TLfsUIDrawingsOverlay; // nil until a script draws over an LFS on this computer
    FSounds: TLfsSounds; // nil until a script lets something be heard
    FPlayers: TLfsUIPlayers;
    FTap: TLfsUIRecordingWriter;
    FFolder: string;
    function TellsOverlay(Run: TLfsUIScriptRun): boolean;
    function IndexOf(const Name: string): Integer;
    procedure Add(List: TObjectList; From: TLfsUIScriptRun; const Project, Name: string; const Json: TLfsUtf8;
      IsValue: boolean);
    procedure Tick(Sender: TObject);
  public
    // What there is once in LFS, and who has it, for the scripts' functions (LfsUIScriptCars)
    FreeCamera: boolean; // a script put the camera somewhere itself (setCamera)
    CameraBy: TLfsUIScriptRun; // ... which
    LightsBy: TLfsUIScriptRun; // whose script switched start lights last (setLights)
    AiDrivers: array[Byte] of TLfsUIScriptRun; // whose script drives the AI car (aiControl), nil for none
    OwnMenu: TLfsUISessions; // the runner's own menu, of no project (LfsUISettingsMenu); nil for none
    MovedAt: array[Byte] of Double; // LfsClockTicks as a script moved the car last (moveCar): LFS tells it as a reset
    constructor Create;
    destructor Destroy; override;
    // A project is open, or no more; its script is gone
    procedure AddRun(Run: TLfsUIScriptRun);
    procedure DropRun(Run: TLfsUIScriptRun);
    procedure ScriptGone(Run: TLfsUIScriptRun);
    procedure DropValues(Run: TLfsUIScriptRun);
    // The car PLID, or every one, is not driven by Run any more
    procedure LetGo(Run: TLfsUIScriptRun; PLID: Integer = -1);
    // Another script drives the AI car or is told of it
    function OthersHave(Run: TLfsUIScriptRun; PLID: Byte): boolean;
    // A menu of Run, OwnMenu too, is on the player's screen: the others' close
    procedure MenuShown(Run: TLfsUISessions; UCID: Byte);
    // Run drew: the window over LFS is there from its first time on, for an Lfs on this computer. DrawingsChanged: they
    // are others
    procedure Drew(Run: TLfsUIScriptRun; Lfs: TLfsBaseGame);
    procedure DrawingsChanged;
    // LFS tells what its screen shows (IS_STA, IS_BFN)
    procedure ScreenPacket(Run: TLfsUIScriptRun; const Packet);
    // Made when first used
    function Sounds: TLfsSounds;
    // From nil: a project that is none of the runner's (a test's)
    procedure Tell(From: TLfsUIScriptRun; const Project, Name: string; const Json: TLfsUtf8);
    procedure SetValue(From: TLfsUIScriptRun; const Project, Name: string; const Json: TLfsUtf8);
    function Value(const Name: string): TLfsUtf8;
    // The others told at once
    procedure Deliver;
    // Somebody typed a line at the program itself (TLfsUIProjectRunner.TypeLine): for some seconds it is told too
    // what the player here is, as they cannot see it there
    procedure Typed;
    function AnswersTyped: boolean;
    // A message that is told so; LFS sends it back where it is shown on this computer
    procedure Tells(const Text: string);
    function WasTold(const Text: string): boolean;
    // No values and nothing to tell
    procedure Clear;
    // /i run move, typed by UCID, Text what stands behind /i run (false: something else): the player at this computer
    // begins to move the drawings with the mouse, or ends it. Answer is for the one who typed it
    function MoveCommand(const Text: string; UCID: Byte; out Answer: string): boolean;
    // /i run units, likewise, of any player: speeds in km/h or mph for them (TLfsUIPlayers.UnitsCommand)
    function UnitsCommand(const Text: string; UCID: Byte; out Answer: string): boolean;
    // What a project tells the others
    property OnTold: TLfsUIToldEvent read FOnTold write FOnTold;
    // Records the runs; nil for none
    property Tap: TLfsUIRecordingWriter read FTap write FTap;
    procedure Note(Kind: TLfsUIRecordKind; Project: Integer = 0; const Data: AnsiString = '');
    // Where what the players chose is kept (LfsUIPlayersFile), with its backslash; '' for the program's folder
    property Folder: string read FFolder write FFolder;
  end;

  TLfsUIScriptRun = class(TLfsUISessions)
  private
    FDrew: boolean; // it drew since it was loaded: the window over LFS stays until it ends
    FLfsVersion: string; // LFS's, as it told it: 0.8D
    FMissingTold: string; // what it has not, of what the script uses (Has)
    FTimers: TObjectList; // of TScriptTimer, the next one first
    FDueTimer: TLfsTimer; // until the first of them is due
    FPendingUnload: boolean; // asked while a call ran: done when it ended
    FPendingReload: boolean;
    FLoadedScript: string; // the text LoadScript took last
    FScriptTaken: boolean; // it did, and it is not unloaded
    FQueue: TList; // the events given while paused (TQueuedCall), run when it continues
    procedure Heard(News: TObject);
    procedure DebuggerLog(Sender: TObject; const Text: string; Kind: TLfsLogKind);
    procedure AfterCalls;
    procedure ClearQueue;
    function Deferred(var Pending: boolean): boolean;
    procedure ScriptFailed(const Where: string);
    procedure AddTimer(Timer: TObject; const Due: Double);
    procedure WaitForTimers;
  protected
    FShared: TLfsUIShared; // the runner's
    FNumber: Integer;
    FExec: TLfsJs; // the script loaded, nil for none
    FDebugger: TLfsJsDebugger;
    FCallDepth: Integer; // the script's calls running (a paused one among them)
    FDrawings: TLfsUIDrawings; // the script's (draw)
    FDataPath: string;
    FGivenPath: string;
    procedure LfsAnswered(const Version: IS_VER);
    procedure LoadScript;
    procedure UnloadScript;
    function HasFunction(const Name: string): boolean;
    function HasEvent(Event: TLfsUIEvent): boolean;
    function Call(const Name: string; const Params: array of Variant; out Value: Variant): boolean;
    procedure Wrote(const Text: string; Kind: TLfsUIRecordKind = rkLog);
    procedure StartTimer(Id: Integer; const Ms: Double; Again: boolean);
    procedure StopTimer(Id: Integer);
    procedure TimersDue(Sender: TObject);
    // The project's script with the values its user chose
    function ScriptAsSet: string; virtual; abstract;
    // Before its main code runs; after it; when it is gone
    procedure ScriptLoads(const Source: string); virtual; abstract;
    procedure ScriptLoaded; virtual; abstract;
    procedure ScriptGone; virtual; abstract;
    // No call of it runs any more
    procedure CallsEnded; virtual; abstract;
    // The server whose data the project has, '' for none
    function DataName: string; virtual; abstract;
    procedure Changed(Sender: TObject = nil); virtual; abstract;
    // What a script loaded now knows nothing of, as at connect: the connections, the cars in the race. The AutoShow
    // screens show again
    procedure TellAnew; virtual; abstract;
  public
    constructor Create(Shared: TLfsUIShared; Project: TLfsUIProject; Number: Integer);
    destructor Destroy; override;
    // Its own for as long as it is among the projects, whatever its place there: a recording's name for it
    property Number: Integer read FNumber;
    // A script is loaded and runs
    function Running: boolean;
    // The project's script is another than the one loaded last (compiled or not); not before LFS answered, when none is
    // loaded yet
    function ScriptChanged: boolean;
    // After the project was changed, not its file: while it is connected its script is loaded again, told of every session
    // (onSessionStart) and car, and every session is shown the AutoShow screens again
    procedure Restart;
    // The script's debugger, not Enabled at first; its pauses are in the log
    property Debugger: TLfsJsDebugger read FDebugger;
    // The functions a script can call given to Engine, for another script than the project's (a test's): its OnHost
    // passes the calls of their ids, 0 to Result - 1, on to HostCall
    function AddFunctions(Engine: TLfsJs): Integer;
    procedure HostCall(Sender: TObject; Id: Integer; const Args: array of Variant; var Value: Variant); virtual; abstract;
    // What the script draws now
    property Drawings: TLfsUIDrawings read FDrawings;
    // The folder of the script's data (saveData, data.db) instead of the server's in <project>.data beside the project's
    // file; '' for that one
    property DataPath: string read FDataPath write FDataPath;
    // With a DataPath: the GivenFolder, '' for none, as in a test
    property GivenPath: string read FGivenPath write FGivenPath;

    // For its parts. Script: one of the script's own lines, for OnScriptLog too
    procedure Log(const Text: string; Script: boolean = false; Kind: TLfsLogKind = lkPlain); virtual; abstract;
    property Shared: TLfsUIShared read FShared;
    // Its own game, nil while the project is closed
    property Game: TLfsBaseGame read FGame;
    // The race the script asks about; an exception without one
    function Race: TLfsRace; virtual; abstract;
    // An event, when the script has it. Ask: whether it has, and what it gave back
    procedure Tell(Event: TLfsUIEvent; const Params: array of Variant);
    function Ask(Event: TLfsUIEvent; const Params: array of Variant; out Value: Variant): boolean;
    // Whether this LFS has What, which came with the version Since; told once when it has not
    function Has(const Since, What, Functions: string): boolean;
    // The script drives the AI car or is told of it
    function TakesCar(PLID: Byte): boolean; virtual; abstract;
    function HasDataFolder: boolean;
    function DataFolder(Make: boolean = false): string;
    function GivenFolder: string;
    // The project's name for the others: its file's
    function Title: string;
    function Players: TLfsUIPlayers;
    // Under what the results of a session's player are kept (LfsUIPlayerKey), '' while LFS has not told who they are
    function PlayerKey(UCID: Byte): string;
  end;

  // The functions of one subject, with what they have to keep
  TLfsUIScriptPart = class
  protected
    FRun: TLfsUIScriptRun;
  public
    constructor Create(Run: TLfsUIScriptRun);
  end;

// The place in Args 1 to 3: x, y and the heading (none: north); an exception of Caller's for one off the map
procedure LfsUIPlaceArgs(const Args: array of Variant; const Caller: string; out X, Y, Heading: Double);
// An exception of Caller's for a file that is not given by its name alone
procedure LfsUINeedPlainName(const Name, Caller: string);

implementation

type
  // A setTimeout or setInterval of the script that waits, by its number there
  TScriptTimer = class
    Id: Integer;
    Due: Double; // LfsClockTicks
    Every: Double; // ms, 0: once
  end;

  // An event for the script given while it was paused
  TQueuedCall = class
    Name: string;
    Params: array of Variant;
  end;

procedure LfsUIPlaceArgs(const Args: array of Variant; const Caller: string; out X, Y, Heading: Double);
begin
  X := Args[1];
  Y := Args[2];
  if VarIsNull(LfsUIGivenArg(Args, 3)) then Heading := 0 else Heading := Args[3];
  if IsNan(X + Y + Heading) or (Abs(X) > LfsPlaceMax) or (Abs(Y) > LfsPlaceMax) then
    raise ELfsUI.CreateFmt('%s: x and y are -%d to %1:d metres, heading is in degrees', [Caller, LfsPlaceMax]);
end;

{ TLfsUIScriptPart }

constructor TLfsUIScriptPart.Create(Run: TLfsUIScriptRun);
begin
  inherited Create;
  FRun := Run;
end;

{ TLfsUIShared }

type
  TSharedItem = class
    From: TLfsUIScriptRun; // only compared: it may be gone
    Project, Name: string;
    Json: TLfsUtf8;
    IsValue: boolean;
  end;

constructor TLfsUIShared.Create;
begin
  inherited;
  FRuns := TList.Create;
  FValues := TObjectList.Create;
  FNews := TObjectList.Create;
  FTold := TStringList.Create;
  FPlayers := TLfsUIPlayers.Create;
  FTimer := TLfsTimer.Create(nil);
  FTimer.Enabled := false;
  FTimer.Interval := 1;
  FTimer.OnTimer := Tick;
end;

destructor TLfsUIShared.Destroy;
begin
  FOverlay.Free;
  FSounds.Free;
  FTimer.Free;
  FPlayers.Free;
  FTold.Free;
  FNews.Free;
  FValues.Free;
  FRuns.Free;
  inherited;
end;

procedure TLfsUIShared.AddRun(Run: TLfsUIScriptRun);
begin
  FRuns.Add(Run);
end;

procedure TLfsUIShared.DropRun(Run: TLfsUIScriptRun);
begin
  DropValues(Run);
  LetGo(Run);
  FRuns.Remove(Run);
  DrawingsChanged;
end;

procedure TLfsUIShared.ScriptGone(Run: TLfsUIScriptRun);
begin
  Run.FDrew := false;
  DrawingsChanged;
  if Assigned(FSounds) then FSounds.Stop(Run);
end;

procedure TLfsUIShared.Drew(Run: TLfsUIScriptRun; Lfs: TLfsBaseGame);
begin
  if not Run.FDrew then
    begin
      Run.FDrew := true;
      if (FOverlay = nil) and Assigned(Lfs) and Lfs.IsLfs and Lfs.IsHere then
        if TLfsUIDrawingsOverlay.Available then
          FOverlay := TLfsUIDrawingsOverlay.Create(nil)
        else
          Run.Log('This Windows cannot draw over LFS: draw shows nothing', true, lkError);
    end;
  // Whether LFS shows what programs draw is asked for each time the window comes; from then on LFS tells. Not asked as a
  // request of the project's own: the numbers of those (TLfsUIProjectRunner) must not depend on the window
  if Assigned(FOverlay) and not FOverlay.Active and Assigned(Lfs) then
    begin
      FOverlay.Allowed := false;
      FOverlay.Hidden := false;
      Lfs.Commands.Tiny(TINY_SST, 1);
    end;
  DrawingsChanged;
end;

procedure TLfsUIShared.ScreenPacket(Run: TLfsUIScriptRun; const Packet);
const
  // Drawings are seen in the game, while LFS shows its own display (Shift+F) and buttons
  DrawnWhile = ISS_GAME or ISS_SHOW_2D or ISS_VISIBLE;
begin
  if not TellsOverlay(Run) then exit;
  if TByteArray(Packet)[1] = ISP_STA then
    FOverlay.Allowed := IS_STA(Packet).Flags and (DrawnWhile or ISS_FRONT_END) = DrawnWhile
  // Shift+B: off and on again with the buttons. Without any LFS asks for them each time (BFN_REQUEST)
  else if (TByteArray(Packet)[1] = ISP_BFN) and (IS_BFN(Packet).UCID = 0) then
    FOverlay.Hidden := (IS_BFN(Packet).SubT = BFN_USER_CLEAR) or not FOverlay.Hidden;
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

procedure TLfsUIShared.Add(List: TObjectList; From: TLfsUIScriptRun; const Project, Name: string;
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

procedure TLfsUIShared.Tell(From: TLfsUIScriptRun; const Project, Name: string; const Json: TLfsUtf8);
begin
  Add(FNews, From, Project, Name, Json, false);
  if Assigned(From) and Assigned(FOnTold) then FOnTold(Name, Json);
end;

procedure TLfsUIShared.SetValue(From: TLfsUIScriptRun; const Project, Name: string; const Json: TLfsUtf8);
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

procedure TLfsUIShared.DropValues(Run: TLfsUIScriptRun);
var
  Project, Name: string; // not the item's own: SetValue frees it
  i: Integer;
begin
  for i := FValues.Count - 1 downto 0 do
    if TSharedItem(FValues[i]).From = Run then
      begin
        Project := TSharedItem(FValues[i]).Project;
        Name := TSharedItem(FValues[i]).Name;
        SetValue(Run, Project, Name, 'null');
      end;
end;

procedure TLfsUIShared.Tick(Sender: TObject);
begin
  Deliver;
end;

procedure TLfsUIShared.Note(Kind: TLfsUIRecordKind; Project: Integer; const Data: AnsiString);
begin
  if Assigned(FTap) then FTap.Note(Kind, Project, Data);
end;

// What they answer waits for the next tick
procedure TLfsUIShared.Deliver;
var
  News: TObjectList;
  Run: TLfsUIScriptRun;
  i, j: Integer;
begin
  FTimer.Enabled := false;
  News := FNews;
  FNews := TObjectList.Create;
  try
    for i := 0 to News.Count - 1 do
      for j := FRuns.Count - 1 downto 0 do
        if j < FRuns.Count then
          begin
            Run := FRuns[j];
            if Run <> TSharedItem(News[i]).From then Run.Heard(News[i]);
          end;
  finally
    News.Free;
  end;
end;

procedure TLfsUIShared.MenuShown(Run: TLfsUISessions; UCID: Byte);
var
  i: Integer;
begin
  for i := 0 to FRuns.Count - 1 do
    if FRuns[i] <> Run then
      TLfsUIScriptRun(FRuns[i]).CloseMenus(UCID);
  if Assigned(OwnMenu) and (OwnMenu <> Run) then OwnMenu.CloseMenus(UCID);
end;

procedure TLfsUIShared.LetGo(Run: TLfsUIScriptRun; PLID: Integer);
var
  i: Integer;
begin
  for i := 0 to High(AiDrivers) do
    if (AiDrivers[i] = Run) and ((PLID < 0) or (PLID = i)) then AiDrivers[i] := nil;
end;

function TLfsUIShared.OthersHave(Run: TLfsUIScriptRun; PLID: Byte): boolean;
var
  i: Integer;
begin
  Result := false;
  for i := 0 to FRuns.Count - 1 do
    if (FRuns[i] <> Run) and TLfsUIScriptRun(FRuns[i]).TakesCar(PLID) then Result := true;
end;

// The window over LFS is there from the first drawing of a project until it ends, also while it has none: a script can
// take its drawings away and draw them anew each time
procedure TLfsUIShared.DrawingsChanged;
var
  i: Integer;
begin
  if FOverlay = nil then exit;
  FOverlay.Clear;
  for i := 0 to FRuns.Count - 1 do
    if TLfsUIScriptRun(FRuns[i]).FDrew then FOverlay.Add(TLfsUIScriptRun(FRuns[i]).FDrawings);
  FOverlay.Refresh;
end;

function TLfsUIShared.Sounds: TLfsSounds;
begin
  if FSounds = nil then FSounds := TLfsSounds.Create;
  Result := FSounds;
end;

// Every project gets the packets that tell what LFS shows: the first one that drew passes them on, once each
function TLfsUIShared.TellsOverlay(Run: TLfsUIScriptRun): boolean;
var
  i: Integer;
begin
  Result := false;
  if FOverlay = nil then exit;
  for i := 0 to FRuns.Count - 1 do
    if TLfsUIScriptRun(FRuns[i]).FDrew then
      begin
        Result := FRuns[i] = Run;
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

function TLfsUIShared.UnitsCommand(const Text: string; UCID: Byte; out Answer: string): boolean;
var
  Session: TLfsUISession;
  i: Integer;
begin
  Result := FRuns.Count > 0;
  // The sessions are the same in every project
  if Result then
    with TLfsUIScriptRun(FRuns[0]) do
      Result := Players.UnitsCommand(Text, PlayerKey(UCID), Answer);
  if not Result then exit;
  // The {units} on their screens
  for i := 0 to FRuns.Count - 1 do
    begin
      Session := TLfsUIScriptRun(FRuns[i]).Find(UCID);
      if Session <> nil then Session.Update;
    end;
end;

procedure TLfsUIShared.Typed;
begin
  FTypedAt := LfsClockTicks;
  FTold.Clear;
end;

procedure TLfsUIShared.Tells(const Text: string);
begin
  if AnswersTyped then FTold.Add(LfsColorless(Text));
end;

function TLfsUIShared.WasTold(const Text: string): boolean;
begin
  Result := AnswersTyped and (FTold.IndexOf(LfsColorless(Text)) >= 0);
end;

function TLfsUIShared.AnswersTyped: boolean;
const
  AnswerTime = 5000; // ms in which a line typed at the program is answered
begin
  Result := (FTypedAt > 0) and (LfsClockTicks - FTypedAt < AnswerTime);
end;

procedure TLfsUIShared.Clear;
begin
  FTypedAt := 0;
  FillChar(MovedAt, SizeOf(MovedAt), 0);
  FValues.Clear;
  FNews.Clear;
  FTimer.Enabled := false;
end;

{ TLfsUIScriptRun }

constructor TLfsUIScriptRun.Create(Shared: TLfsUIShared; Project: TLfsUIProject; Number: Integer);
begin
  inherited Create(Project);
  FShared := Shared;
  FNumber := Number;
  FDrawings := TLfsUIDrawings.Create;
  FTimers := TObjectList.Create;
  FDueTimer := TLfsTimer.Create(nil);
  FDueTimer.OnTimer := TimersDue;
  FQueue := TList.Create;
  FDebugger := TLfsJsDebugger.Create(DebuggerLog, Changed);
end;

destructor TLfsUIScriptRun.Destroy;
begin
  ClearQueue;
  FQueue.Free;
  FDueTimer.Free;
  FTimers.Free;
  FreeAndNil(FExec);
  FreeAndNil(FDebugger);
  FDrawings.Free;
  inherited;
end;

procedure TLfsUIScriptRun.LfsAnswered(const Version: IS_VER);
begin
  FLfsVersion := LfsStr(Version.Version);
  FMissingTold := '';
end;

function TLfsUIScriptRun.HasEvent(Event: TLfsUIEvent): boolean;
begin
  Result := HasFunction(LfsUIEvents[Event].Name);
end;

procedure TLfsUIScriptRun.Tell(Event: TLfsUIEvent; const Params: array of Variant);
var
  Value: Variant;
begin
  Call(LfsUIEvents[Event].Name, Params, Value);
end;

function TLfsUIScriptRun.Ask(Event: TLfsUIEvent; const Params: array of Variant; out Value: Variant): boolean;
begin
  Result := Call(LfsUIEvents[Event].Name, Params, Value);
end;

procedure TLfsUIScriptRun.Heard(News: TObject);
const
  Events: array[boolean] of TLfsUIEvent = (seProjectMessage, seShared);
var
  Item: TSharedItem;
begin
  Item := TSharedItem(News);
  Tell(Events[Item.IsValue], [Item.Project, Item.Name, LfsJsJson(Item.Json)]);
end;

// The project's name for the others: its file's
function TLfsUIScriptRun.Title: string;
begin
  Result := LfsToText(Project.Title);
end;

function TLfsUIScriptRun.HasFunction(const Name: string): boolean;
begin
  Result := Assigned(FExec) and FExec.Has(Name);
end;

function TLfsUIScriptRun.Running: boolean;
begin
  Result := Assigned(FExec);
end;

function TLfsUIScriptRun.ScriptChanged: boolean;
begin
  Result := FScriptTaken and (Project.Script.Text <> FLoadedScript);
end;

// Whether this LFS has What, which came with the version Since; told once when it has not
function TLfsUIScriptRun.Has(const Since, What, Functions: string): boolean;
begin
  Result := FLfsVersion >= Since;
  if Result or (Pos(What, FMissingTold) > 0) then exit;
  FMissingTold := FMissingTold + What;
  Log(Format('LFS %s has no %s (%s has): %s nothing', [FLfsVersion, What, Since, Functions]), true, lkError);
end;

procedure LfsUINeedPlainName(const Name, Caller: string);
begin
  if not LfsPlainName(Name) then
    raise ELfsUI.CreateFmt('%s: a file is given by its name alone, not "%s"', [Caller, LfsToText(Name)]);
end;

function TLfsUIScriptRun.HasDataFolder: boolean;
begin
  Result := (FDataPath <> '') or (Project.FullName <> '');
end;

// The folder of files a user gives the project for every server, its layouts and images: they are looked for there when
// the server's own has none. '' without a server, when it is the project's own
function TLfsUIScriptRun.GivenFolder: string;
begin
  if FDataPath <> '' then
    Result := FGivenPath
  else if DataName <> '' then
    Result := LfsUIDataFolder(Project.FullName)
  else
    Result := '';
end;

// The folder of the script's data, <project>.data beside the project's file and in it that of the server (DataName),
// with a path delimiter after it; Make: made when there is none
function TLfsUIScriptRun.DataFolder(Make: boolean): string;
begin
  if FDataPath <> '' then
    Result := IncludeTrailingPathDelimiter(FDataPath)
  else if Project.FullName <> '' then
    Result := LfsUIDataFolder(Project.FullName, DataName)
  else
    raise ELfsUI.Create('The project has no file to keep data beside: save it first');
  if Make then ForceDirectories(Result);
end;

// A test has a file of its own
function TLfsUIScriptRun.Players: TLfsUIPlayers;
begin
  Result := FShared.FPlayers;
  if FDataPath <> '' then
    Result.FileName := IncludeTrailingPathDelimiter(FDataPath) + LfsUIPlayersFile
  else
    Result.FileName := LfsProgramFile(FShared.FFolder + LfsUIPlayersFile);
end;

function TLfsUIScriptRun.PlayerKey(UCID: Byte): string;
var
  Session: TLfsUISession;
begin
  Result := '';
  Session := Find(UCID);
  if (Session = nil) or ((Session.UserName = '') and (Session.PlayerName = '')) then exit;
  Result := LfsUIPlayerKey(Session.UserName, Session.PlayerName);
end;

// Project.Script compiled and its main code run in a new engine, replacing the script there was
// (and its variables); whether it loaded, or why not, logged (LfsJs.dll missing included)
procedure TLfsUIScriptRun.LoadScript;
var
  Engine: TLfsJs;
  Source: string;
begin
  if Deferred(FPendingReload) then exit;
  UnloadScript;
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
    if LfsClockSimulated then Engine.UseClock(FNumber);
    if not Engine.Run(LfsUITimersCode, true) or not Engine.Run(LfsUITextsCode, true) then
      raise ELfsUI.Create(Engine.Error);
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
  FDebugger.Engine := FExec;
  if HasDataFolder then FDrawings.Start(DataFolder, GivenFolder);
  ScriptLoads(Source);
  Log('Script loaded', true);
  // The main code: its errors are logged as those of any function, the script stays loaded
  Inc(FCallDepth);
  try
    if not FExec.Run(Source) or (FExec.Error <> '') then ScriptFailed('at start');
  finally
    Dec(FCallDepth);
  end;
  ScriptLoaded;
  AfterCalls;
end;

procedure TLfsUIScriptRun.Restart;
begin
  if not Active or Deferred(FPendingReload) then exit;
  LoadScript;
  TellAnew;
  Changed;
end;

function TLfsUIScriptRun.AddFunctions(Engine: TLfsJs): Integer;
var
  Id: TLfsUIFunction;
begin
  for Id := Low(TLfsUIFunction) to High(TLfsUIFunction) do
    Engine.AddFunction(LfsUIFunctions[Id].Name, Ord(Id), LfsUINeededParams(LfsUIFunctions[Id].Params));
  Result := Ord(High(TLfsUIFunction)) + 1;
end;

procedure TLfsUIScriptRun.UnloadScript;
begin
  if Deferred(FPendingUnload) then exit;
  FTimers.Clear;
  WaitForTimers;
  FDebugger.Engine := nil;
  FreeAndNil(FExec);
  FScriptTaken := false;
  FDrawings.Start('');
  FShared.ScriptGone(Self);
  ScriptGone;
  ClearQueue;
end;

// The error a call of the script ended with, logged; none of a paused one stopped to unload or load it
procedure TLfsUIScriptRun.ScriptFailed(const Where: string);
begin
  if FPendingUnload or FPendingReload then exit;
  Log(Format('Script error %s: %s', [Where, FExec.Error]), true, lkError);
  Wrote(FExec.Error, rkFailed);
end;

// A line of the script's own, or its error, for a recording
procedure TLfsUIScriptRun.Wrote(const Text: string; Kind: TLfsUIRecordKind);
begin
  FShared.Note(Kind, FNumber, LfsTextToUtf8(Text));
end;

// The script's function Name with Params; false when there is no script or it has no such
// function. A run-time error is logged with its line, the call then has no value (Null). While
// the script is paused in the debugger the call waits in the queue (true), onTimer is dropped
// (true), onPlaceholder, onCommand and onJoinRequest are not called (false: their answer is needed now).
function TLfsUIScriptRun.Call(const Name: string; const Params: array of Variant; out Value: Variant): boolean;
var
  Queued: TQueuedCall;
  i: Integer;
begin
  Value := Null;
  Result := HasFunction(Name);
  if not Result then exit;
  if FDebugger.Paused then
    begin
      if (Name = LfsUIEvents[sePlaceholder].Name) or (Name = LfsUIScreenTextFunction) or
        (Name = LfsUITextFunction) or
        (Name = LfsUIEvents[seCommand].Name) or (Name = LfsUIEvents[seJoinRequest].Name) then
        begin
          if Name = LfsUIEvents[seCommand].Name then
            Log('Not handled while the script is paused: a command', true)
          else if Name = LfsUIEvents[seJoinRequest].Name then
            Log('Let into the race while the script is paused: ' + VarToStr(Params[1]), true);
          Result := false;
        end
      else if Name <> LfsUIEvents[seTimer].Name then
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
      ScriptFailed('in ' + iif(Name = LfsUITimerFunction, 'a timer', Name));
  finally
    Dec(FCallDepth);
  end;
  AfterCalls;
end;

// When no call of the script runs any more: what was asked meanwhile (unload, load again), then
// the events that waited, in order
procedure TLfsUIScriptRun.AfterCalls;
var
  Queued: TQueuedCall;
  Value: Variant;
begin
  if FCallDepth > 0 then exit;
  CallsEnded;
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
      Restart;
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
  if not FDueTimer.Enabled then WaitForTimers;
end;

procedure TLfsUIScriptRun.ClearQueue;
var
  i: Integer;
begin
  for i := 0 to FQueue.Count - 1 do
    TQueuedCall(FQueue[i]).Free;
  FQueue.Clear;
end;

// The debugger's pauses, lines of the script's own
procedure TLfsUIScriptRun.DebuggerLog(Sender: TObject; const Text: string; Kind: TLfsLogKind);
begin
  Log(Text, true, Kind);
end;

// While a call of the script runs (paused in the debugger) unloading or loading it waits: Pending
// set and the paused script stopped; AfterCalls does it when the call has ended
function TLfsUIScriptRun.Deferred(var Pending: boolean): boolean;
begin
  Result := FCallDepth > 0;
  if not Result then exit;
  Pending := true;
  FDebugger.Resume(jcStop);
end;

// The timers' functions stay in the script, by their number (LfsUITimersCode); here is when the next one is due
procedure TLfsUIScriptRun.StartTimer(Id: Integer; const Ms: Double; Again: boolean);
const
  Least = 10; // ms: a script that starts itself again and again leaves time for the rest
  Most = 10000; // timers that wait
var
  Timer: TScriptTimer;
begin
  if FTimers.Count >= Most then raise ELfsUI.CreateFmt('%d timers wait already', [Most]);
  Timer := TScriptTimer.Create;
  Timer.Id := Id;
  if Again then Timer.Every := Max(Ms, Least);
  AddTimer(Timer, LfsClockTicks + Max(Ms, Least));
end;

// Behind those due at the same time
procedure TLfsUIScriptRun.AddTimer(Timer: TObject; const Due: Double);
var
  i: Integer;
begin
  TScriptTimer(Timer).Due := Due;
  i := FTimers.Count;
  while (i > 0) and (TScriptTimer(FTimers[i - 1]).Due > Due) do
    Dec(i);
  FTimers.Insert(i, Timer);
  if i = 0 then WaitForTimers;
end;

procedure TLfsUIScriptRun.StopTimer(Id: Integer);
var
  i: Integer;
begin
  for i := 0 to FTimers.Count - 1 do
    if TScriptTimer(FTimers[i]).Id = Id then
      begin
        FTimers.Delete(i);
        if i = 0 then WaitForTimers;
        exit;
      end;
end;

procedure TLfsUIScriptRun.WaitForTimers;
const
  Longest = 86400000; // ms Windows is asked to wait; what is due later is looked at again then
begin
  FDueTimer.Enabled := false;
  if FTimers.Count = 0 then exit;
  FDueTimer.Interval := Ceil(EnsureRange(TScriptTimer(FTimers[0]).Due - LfsClockTicks, 1, Longest));
  FDueTimer.Enabled := true;
end;

// While a call of the script runs, paused in the debugger, they wait for its end (AfterCalls). An interval missed
// meanwhile, or by a busy computer, is left out
procedure TLfsUIScriptRun.TimersDue(Sender: TObject);
var
  Ticks: Double;

  procedure CallDue;
  var
    Timer: TScriptTimer;
    Value: Variant;
    Id: Integer;
  begin
    while (FTimers.Count > 0) and (TScriptTimer(FTimers[0]).Due <= Ticks) do
      begin
        Timer := FTimers[0] as TScriptTimer;
        Id := Timer.Id;
        // Before its call, in which clearInterval and an error find it as it goes on
        if Timer.Every = 0 then
          FTimers.Delete(0)
        else
          begin
            FTimers.Extract(Timer);
            if Timer.Due + Timer.Every > Ticks then
              AddTimer(Timer, Timer.Due + Timer.Every)
            else
              AddTimer(Timer, Ticks + Timer.Every);
          end;
        Call(LfsUITimerFunction, [Id], Value);
      end;
  end;

begin
  FDueTimer.Enabled := false;
  if FCallDepth > 0 then exit;
  Ticks := LfsClockTicks;
  CallDue;
  WaitForTimers;
end;

end.
