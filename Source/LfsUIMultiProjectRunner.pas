unit LfsUIMultiProjectRunner;

{$INCLUDE .\LfsDefines.inc}

// TLfsUIMultiProjectRunner: runs several projects of LfsUI Studio at once over one connection to LFS. InSim, Race,
// OutGauge and OutSim are the program's, one each, shared by all of them; every project has a TLfsUIProject, a
// TLfsUIProjectRunner and a TLfsDatabase of its own (its data.db is its own).
// The projects cannot all use InSim as it is: two number their buttons alike, want the car updates at another rate or
// decide on the same join request. So each has a TLfsInSim that connects to this component instead of LFS (Peer), which
// stands between them and InSim:
// - Buttons: LFS's IDs are shared out (TLfsButtonIDs). A click or a text typed goes to the project whose button it is.
// - Car updates: InSim asks for them as often as the project that wants the most; each gets them at its own rate.
// - A join request goes to the projects that have onJoinRequest. One that says no keeps the driver out.
// - The answer to a project's request goes to that project alone. Everything else LFS sends goes to all.
// - The projects can tell each other messages and share values (TLfsUIShared).
// - What there is one of in LFS (the camera, the start lights) follows the project that set it last, an AI car stays
//   with the first one that drives it, a player has one menu open (TLfsUIShared), and HUDs that cover each other are
//   told as the projects start.
// A project that is closed takes its buttons along; the others go on.
// Connect goes on trying while there is no LFS, or its connection is lost, until Disconnect (Waiting).
// /i run in LFS (or !run) switches the projects (Command): the projects do not hear of it.

interface

uses
  Windows, SysUtils, Classes, Math, InSim, LfsTypes, LfsClock, LfsSocket, LfsInSim, LfsUI, LfsUIProject,
  LfsUIProjectRunner, LfsUISettings, LfsRace, LfsSqlite, LfsOutGauge, LfsOutSim;

const
  LfsUIProjectListExt = '.lfsrun'; // a list of projects (AddList)

type
  TLfsUIMultiProjectRunner = class;

  // One of its projects, with what it does not share: made as the project is opened, none before (nil)
  TLfsUIProjectRun = class(TCollectionItem)
  private
    FMulti: TLfsUIMultiProjectRunner;
    FFileName: string;
    FOverlayMove: string;
    FEnabled: boolean;
    FParts: TComponent; // the owner of the components
    FInSim: TLfsInSim;
    FProject: TLfsUIProject;
    FRunner: TLfsUIProjectRunner;
    FOpen: boolean; // its InSim is connected (IS_ISI)
    FInterval: Integer; // ms between the car updates it asked for
    FWaited: Integer; // ms since it had one
    FUpdated: boolean; // the car update LFS is sending is for it too
    FAsked: set of Byte; // the connections whose join request waits for its answer
    FCounted: boolean; // FSettingCount and FChosenCount are those of its files
    FSettingCount: Integer;
    FChosenCount: Integer;
    procedure SetFileName(const Value: string);
    procedure SetOverlayMove(const Value: string);
    procedure SetEnabled(const Value: boolean);
    procedure RunnerChanged(Sender: TObject);
    procedure CountSettings;
    function Open: boolean;
    procedure Start;
    procedure Close;
    procedure Log(Sender: TObject; const Text: string; Kind: TLfsLogKind);
    procedure ScriptLog(Sender: TObject; const Text: string; Kind: TLfsLogKind);
    procedure InSimError(Sender: TObject; const ErrorMessage: string);
  protected
    function GetDisplayName: string; override;
  public
    constructor Create(Collection: TCollection); override;
    destructor Destroy; override;
    procedure Assign(Source: TPersistent); override;
    // The file's name alone, before the project's lines of the log
    function Title: string;
    // The file with its folder
    function FullName: string;
    // What it does now: 'running', 'off' ...; '' while nothing is to run
    function State: string;
    // Its number in the list, name and state
    function Line: string;
    // Read again from its file, or read and run when it could not be before
    procedure Reload;
    // Its settings with the values chosen, read from its files; the caller frees them, and calls Reload after it saved
    // them. An exception for a project that cannot be read
    function Settings: TLfsUISettings;
    // How many settings it has, and for how many another value than the project's own was chosen; none when it cannot be
    // read. Counted once, and again after it was read again
    function SettingCount: Integer;
    function ChosenCount: Integer;
    property Project: TLfsUIProject read FProject;
    property Runner: TLfsUIProjectRunner read FRunner;
  published
    // The project's file, from the program's folder when it names none; read by Connect, at once while connected
    property FileName: string read FFileName write SetFileName;
    // Its overlays' place, '0,8' (TLfsUIProject.OverlayMove)
    property OverlayMove: string read FOverlayMove write SetOverlayMove;
    // Off, it stays among the projects and does not run; while connected it ends, and runs again, at once
    property Enabled: boolean read FEnabled write SetEnabled default true;
  end;

  TLfsUIProjectRuns = class(TOwnedCollection)
  private
    FMulti: TLfsUIMultiProjectRunner;
    function GetItem(Index: Integer): TLfsUIProjectRun;
  protected
    procedure Update(Item: TCollectionItem); override;
  public
    constructor Create(Multi: TLfsUIMultiProjectRunner);
    // Freed, a project ends and is closed
    property Items[Index: Integer]: TLfsUIProjectRun read GetItem; default;
    // The project of a file, nil for none
    function Find(const FileName: string): TLfsUIProjectRun;
    // Those that run now
    function Running: Integer;
  end;

  TLfsUIMultiProjectRunner = class(TLfsPeer)
  private
    FInSim: TLfsInSim;
    FLink: TLfsUILink; // InSim's packets
    FRace: TLfsRace;
    FOutGauge: TLfsOutGauge;
    FOutSim: TLfsOutSim;
    FProjects: TLfsUIProjectRuns;
    FIDs: TLfsButtonIDs; // of all projects
    FShared: TLfsUIShared; // ...
    FVersion: IS_VER; // LFS's
    FRunning: boolean; // connected by Connect: before, what InSim gets is another component's
    FAnswered: boolean; // LFS sent FVersion
    FWanted: boolean; // Connect was called, Disconnect not yet
    FOverlapsTold: boolean; // since then
    FRetry: TLfsTimer; // looks for LFS again
    FRetryInterval: Integer;
    FAdminAsked: TStringList; // commands that wait for LFS's word on who typed them: the text, the UCID as its object
    FInterval: Integer; // ms between the car updates LFS sends
    FRequests: array[Byte] of record // whose request has this ReqI in LFS, and which it had there
      Run: TLfsUIProjectRun;
      ReqI: Byte;
    end;
    FOnLog: TLfsLogEvent;
    FOnScriptLog: TLfsLogEvent;
    FOnChange: TNotifyEvent;
    procedure SetInSim(const Value: TLfsInSim);
    procedure SetRace(const Value: TLfsRace);
    procedure SetOutGauge(const Value: TLfsOutGauge);
    procedure SetOutSim(const Value: TLfsOutSim);
    procedure SetProjects(const Value: TLfsUIProjectRuns);
    function DataName: string;
    function RunOf(Socket: TLfsSocket): TLfsUIProjectRun;
    function NeededFlags: TLfsInSimISIFlags;
    procedure Told(Sender: TObject; const Text: string; Kind: TLfsLogKind);
    procedure Changed;
    function TryConnect: boolean;
    procedure Lost(Answered: boolean);
    procedure Retry(Sender: TObject);
    procedure Reached(Sender: TObject; Reached: boolean);
    function CommandTyped(const Packet): boolean;
    function AdminTold(const Packet: IS_NCN): boolean;
    procedure Answer(UCID: Byte; const Text: string);
    procedure TellOverlaps(Run: TLfsUIProjectRun = nil);
    procedure Join(Run: TLfsUIProjectRun);
    procedure Closed(Run: TLfsUIProjectRun);
    procedure Greet(Run: TLfsUIProjectRun);
    procedure Pass(Run: TLfsUIProjectRun; const Packet);
    procedure PassToAll(const Packet);
    function RequestOf(Run: TLfsUIProjectRun; ReqI: Byte): Byte;
    procedure PacketReceived(const Packet);
    procedure CarsUpdated(const Packet: IS_MCI);
    procedure SetInterval;
    procedure JoinRequested(const Car: IS_NPL);
    procedure JoinAnswered(Run: TLfsUIProjectRun; UCID: Byte; Allow: boolean);
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    procedure Received(Socket: TLfsSocket; const Data; Len: Integer); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    // The project of FileName (from the current folder when it names none) added to Projects and read, while connected
    // it runs at once; nil when it could not be read or is there already (logged)
    function Add(const FileName: string; const OverlayMove: string = ''): TLfsUIProjectRun;
    // A line of a list: a project's file, from Folder when it names none, and after it move=0,8 (OverlayMove) and run=0
    // (not Enabled), or nothing. Connect reads the project
    function AddLine(const Line: string; const Folder: string = ''): TLfsUIProjectRun;
    // The projects of a list (.lfsrun), a text file in UTF-8 with a line for each, # begins a comment; the list written
    procedure AddList(const FileName: string);
    procedure SaveList(const FileName: string);
    // The projects not read yet read; true when there is one to run. Connect does it too
    function ReadProjects: boolean;
    // InSim connected, then the projects that are on run, if any; true when connected. Until then this takes no part in what others do with
    // InSim, whose connection this ends. Without an LFS that answers, and when its connection is lost, it tries again
    // every RetryInterval ms, until Disconnect
    function Connect: boolean;
    procedure Disconnect;
    function Connected: boolean;
    function Waiting: boolean;
    // What stands behind /i run, typed by UCID: nothing (the list), or a project's name or number, and after it nothing
    // or on, off, reload. The answer goes to the one who typed it
    procedure Command(const Text: string; UCID: Byte = 0);
    // Every project read again from its file
    procedure Reload;
  published
    property Projects: TLfsUIProjectRuns read FProjects write SetProjects;
    // The one connection to LFS. Its ConfigFile, Flags, Prefix, UpdateRate ... are every project's
    property InSim: TLfsInSim read FInSim write SetInSim;
    // What every project's TLfsUIProjectRunner has linked: a TLfsRace on InSim, a TLfsOutGauge and a TLfsOutSim,
    // active while a script has a use for them
    property Race: TLfsRace read FRace write SetRace;
    property OutGauge: TLfsOutGauge read FOutGauge write SetOutGauge;
    property OutSim: TLfsOutSim read FOutSim write SetOutSim;
    // The projects' lines as TLfsUIProjectRunner's events have them, each after its project's name and a colon
    property OnLog: TLfsLogEvent read FOnLog write FOnLog;
    property OnScriptLog: TLfsLogEvent read FOnScriptLog write FOnScriptLog;
    // The projects are others, one begins or ends to run, or the connection
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
    property RetryInterval: Integer read FRetryInterval write FRetryInterval default 5000;
  end;

implementation

const
  // ReqIs given to the projects' requests. Those below are InSim's own and its other components', whose answers every
  // project may use (the players TLfsRace asks for)
  FirstRequest = 32;
  OthersRequest = 1;
  AdminRequest = 2; // this component's: who are the admins now?
  // When LFS ends a connection without a word, as with a wrong admin password: no use in trying often
  RefusedInterval = 60000;
  // Behind a project's file in a list
  MoveKey = ' move=';
  RunKey = ' run=';

{ TLfsUIProjectRun }

constructor TLfsUIProjectRun.Create(Collection: TCollection);
begin
  FEnabled := true;
  FMulti := (Collection as TLfsUIProjectRuns).FMulti;
  inherited;
end;

destructor TLfsUIProjectRun.Destroy;
begin
  Close;
  inherited;
end;

procedure TLfsUIProjectRun.Assign(Source: TPersistent);
begin
  if Source is TLfsUIProjectRun then
    begin
      Enabled := TLfsUIProjectRun(Source).Enabled;
      OverlayMove := TLfsUIProjectRun(Source).OverlayMove;
      FileName := TLfsUIProjectRun(Source).FileName;
    end
  else
    inherited;
end;

procedure TLfsUIProjectRun.SetFileName(const Value: string);
begin
  if Value = FFileName then exit;
  Close;
  FFileName := Value;
  FCounted := false;
  Start;
  Changed(false);
end;

procedure TLfsUIProjectRun.SetEnabled(const Value: boolean);
begin
  if Value = FEnabled then exit;
  FEnabled := Value;
  if Value then Start else Close;
  Changed(false);
end;

// While the others run, or wait for LFS: then it is read, and runs with them
procedure TLfsUIProjectRun.Start;
begin
  if not (FMulti.FWanted and Open and FMulti.Connected) then exit;
  FMulti.Join(Self);
  // Its script loads now, not with the next message: State tells at once whether it runs
  FMulti.Flush(FInSim);
  FMulti.TellOverlaps(Self);
end;

procedure TLfsUIProjectRun.Reload;
begin
  FCounted := false;
  if Assigned(FParts) then FRunner.OpenProject(FullName) else Start;
  Changed(false);
end;

function TLfsUIProjectRun.Settings: TLfsUISettings;
var
  Any: TLfsUIProject;
begin
  Any := TLfsUIProject.Create(nil);
  try
    Any.LoadFromFile(FullName);
    Result := TLfsUISettings.Create(Any.Script.Text);
  finally
    Any.Free;
  end;
  Result.Load(LfsUISettingsFile(LfsUIDataFolder(FullName, FMulti.DataName)));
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
  if FFileName = '' then exit;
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

function TLfsUIProjectRun.State: string;
begin
  if not FEnabled then
    Result := 'off'
  else if FMulti.Waiting then
    Result := 'waiting for LFS'
  else if not FMulti.Connected then
    Result := ''
  else if FRunner = nil then
    Result := 'cannot be read'
  else if FRunner.Running then
    Result := 'running'
  else
    Result := 'its script does not run';
end;

function TLfsUIProjectRun.Line: string;
begin
  Result := Format('%d %s: %s', [Index + 1, Title, State]);
end;

procedure TLfsUIProjectRun.RunnerChanged(Sender: TObject);
begin
  Changed(false);
end;

// A project not read yet checks it too: an exception for a wrong one
procedure TLfsUIProjectRun.SetOverlayMove(const Value: string);
var
  Any: TLfsUIProject;
begin
  if Value = FOverlayMove then exit;
  Any := FProject;
  if Any = nil then Any := TLfsUIProject.Create(nil);
  try
    Any.OverlayMove := Value;
  finally
    if Any <> FProject then Any.Free;
  end;
  FOverlayMove := Value;
  Changed(false);
end;

function TLfsUIProjectRun.FullName: string;
begin
  Result := ExpandFileName(LfsProgramFile(FFileName));
end;

function TLfsUIProjectRun.Title: string;
begin
  Result := LfsFileTitle(FFileName);
end;

function TLfsUIProjectRun.GetDisplayName: string;
begin
  if FFileName <> '' then Result := Title else Result := inherited GetDisplayName;
end;

// The project read; true when it is, or was before. The reason why not is logged
function TLfsUIProjectRun.Open: boolean;
var
  UI: TLfsUI;
begin
  Result := Assigned(FParts);
  if Result or not FEnabled or (FFileName = '') then exit;
  if FMulti.FProjects.Find(FullName) <> Self then
    begin
      FMulti.Told(Self, 'Named twice, runs once: ' + FullName, lkError);
      exit;
    end;
  FCounted := false;
  FParts := TComponent.Create(nil);
  FInSim := TLfsInSim.Create(FParts);
  FInSim.OnError := InSimError;
  FInSim.Peer := FMulti;
  FInSim.IDs := FMulti.FIDs;
  FInSim.DataName := FMulti.DataName;
  UI := TLfsUI.Create(FParts);
  UI.InSim := FInSim;
  FProject := TLfsUIProject.Create(FParts);
  FProject.LfsUI := UI;
  FRunner := TLfsUIProjectRunner.Create(FParts);
  FRunner.Name := 'LfsUIProjectRunner1';
  FRunner.Database := TLfsDatabase.Create(FParts);
  FRunner.Project := FProject;
  FRunner.Shared := FMulti.FShared;
  FRunner.OnLog := Log;
  FRunner.OnScriptLog := ScriptLog;
  FRunner.OnChange := RunnerChanged;
  FProject.OverlayMove := FOverlayMove;
  Result := FRunner.OpenProject(FullName);
  if not Result then Close;
end;

// Its parts are gone for the others before they are freed: the run's last lines and changes are told meanwhile
procedure TLfsUIProjectRun.Close;
var
  i: Integer;
begin
  if FParts = nil then exit;
  FRunner.Disconnect;
  for i := 0 to 255 do
    if FMulti.FRequests[i].Run = Self then FMulti.FRequests[i].Run := nil;
  FInSim := nil;
  FProject := nil;
  FRunner := nil;
  FreeAndNil(FParts);
end;

procedure TLfsUIProjectRun.Log(Sender: TObject; const Text: string; Kind: TLfsLogKind);
begin
  if Assigned(FMulti.FOnLog) then FMulti.FOnLog(FMulti, Title + ': ' + Text, Kind);
end;

procedure TLfsUIProjectRun.ScriptLog(Sender: TObject; const Text: string; Kind: TLfsLogKind);
begin
  if Assigned(FMulti.FOnScriptLog) then FMulti.FOnScriptLog(FMulti, Title + ': ' + Text, Kind);
end;

procedure TLfsUIProjectRun.InSimError(Sender: TObject; const ErrorMessage: string);
begin
  FMulti.Told(Self, Title + ': ' + ErrorMessage, lkError);
end;

{ TLfsUIProjectRuns }

constructor TLfsUIProjectRuns.Create(Multi: TLfsUIMultiProjectRunner);
begin
  FMulti := Multi;
  inherited Create(Multi, TLfsUIProjectRun);
end;

function TLfsUIProjectRuns.GetItem(Index: Integer): TLfsUIProjectRun;
begin
  Result := TLfsUIProjectRun(inherited Items[Index]);
end;

procedure TLfsUIProjectRuns.Update(Item: TCollectionItem);
begin
  FMulti.Changed;
end;

function TLfsUIProjectRuns.Find(const FileName: string): TLfsUIProjectRun;
var
  i: Integer;
begin
  for i := 0 to Count - 1 do
    if SameText(Items[i].FullName, FileName) then
      begin
        Result := Items[i];
        exit;
      end;
  Result := nil;
end;

function TLfsUIProjectRuns.Running: Integer;
var
  i: Integer;
begin
  Result := 0;
  for i := 0 to Count - 1 do
    if Assigned(Items[i].FRunner) and Items[i].FRunner.Running then Inc(Result);
end;

{ TLfsUIMultiProjectRunner }

constructor TLfsUIMultiProjectRunner.Create(AOwner: TComponent);
begin
  inherited;
  FProjects := TLfsUIProjectRuns.Create(Self);
  FIDs := TLfsButtonIDs.Create;
  FShared := TLfsUIShared.Create;
  FLink := TLfsUILink.Create(Self);
  FLink.OnPacket := PacketReceived;
  FLink.OnFlags := NeededFlags;
  FRetryInterval := 5000;
  FRetry := TLfsTimer.Create(Self);
  FRetry.Enabled := false;
  FRetry.OnTimer := Retry;
  FAdminAsked := TStringList.Create;
end;

destructor TLfsUIMultiProjectRunner.Destroy;
begin
  FOnChange := nil;
  Disconnect;
  FProjects.Free;
  FIDs.Free;
  FShared.Free;
  FAdminAsked.Free;
  inherited;
end;

procedure TLfsUIMultiProjectRunner.SetInSim(const Value: TLfsInSim);
begin
  if Value = FInSim then exit;
  Disconnect;
  LfsRelink(Self, TComponent(FInSim), Value);
  FLink.InSim := Value;
end;

procedure TLfsUIMultiProjectRunner.SetRace(const Value: TLfsRace);
begin
  LfsRelink(Self, TComponent(FRace), Value);
end;

procedure TLfsUIMultiProjectRunner.SetOutGauge(const Value: TLfsOutGauge);
begin
  LfsRelink(Self, TComponent(FOutGauge), Value);
end;

procedure TLfsUIMultiProjectRunner.SetOutSim(const Value: TLfsOutSim);
begin
  LfsRelink(Self, TComponent(FOutSim), Value);
end;

procedure TLfsUIMultiProjectRunner.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if Operation <> opRemove then exit;
  if AComponent = FInSim then
    begin
      FInSim := nil;
      Disconnect;
    end
  else if AComponent = FRace then FRace := nil
  else if AComponent = FOutGauge then FOutGauge := nil
  else if AComponent = FOutSim then FOutSim := nil;
end;

procedure TLfsUIMultiProjectRunner.Told(Sender: TObject; const Text: string; Kind: TLfsLogKind);
begin
  if Assigned(FOnLog) then FOnLog(Self, Text, Kind);
  if Assigned(FOnScriptLog) then FOnScriptLog(Self, Text, Kind);
end;

procedure TLfsUIMultiProjectRunner.Changed;
begin
  if Assigned(FOnChange) then FOnChange(Self);
end;

{ The projects }

procedure TLfsUIMultiProjectRunner.SetProjects(const Value: TLfsUIProjectRuns);
begin
  FProjects.Assign(Value);
end;

function TLfsUIMultiProjectRunner.RunOf(Socket: TLfsSocket): TLfsUIProjectRun;
var
  i: Integer;
begin
  for i := 0 to FProjects.Count - 1 do
    if Assigned(Socket) and (FProjects[i].FInSim = Socket) then
      begin
        Result := FProjects[i];
        exit;
      end;
  Result := nil;
end;

function TLfsUIMultiProjectRunner.Add(const FileName, OverlayMove: string): TLfsUIProjectRun;
begin
  Result := TLfsUIProjectRun(FProjects.Add);
  Result.OverlayMove := OverlayMove;
  Result.FileName := ExpandFileName(FileName);
  // While it runs, or waits for LFS, it is read already, or could not be
  if not FWanted then Result.Open;
  if Result.FParts = nil then FreeAndNil(Result);
end;

function TLfsUIMultiProjectRunner.AddLine(const Line, Folder: string): TLfsUIProjectRun;
var
  Rest: string;

  // The value behind Key, taken out of Rest
  function Take(const Key: string): string;
  var
    At, Stop: Integer;
  begin
    Result := '';
    At := Pos(Key, LowerCase(Rest));
    if At = 0 then exit;
    Stop := At + Length(Key);
    while (Stop <= Length(Rest)) and (Rest[Stop] <> ' ') do
      Inc(Stop);
    Result := Copy(Rest, At + Length(Key), Stop - At - Length(Key));
    Delete(Rest, At, Stop - At);
  end;

begin
  Rest := Line;
  Result := TLfsUIProjectRun(FProjects.Add);
  Result.Enabled := Take(RunKey) <> '0';
  try
    Result.OverlayMove := Take(MoveKey);
  except
    on E: Exception do Told(Self, E.Message, lkError);
  end;
  Result.FileName := LfsFileFrom(Folder, AnsiDequotedStr(Trim(Rest), '"'));
end;

procedure TLfsUIMultiProjectRunner.AddList(const FileName: string);
var
  Lines: TStringList;
  i: Integer;
begin
  Lines := TStringList.Create;
  try
    if not FileExists(FileName) then Told(Self, 'List not found: ' + FileName, lkError);
    Lines.Text := LfsFromWide(LfsFileText(FileName));
    for i := 0 to Lines.Count - 1 do
      if (Trim(Lines[i]) <> '') and (Trim(Lines[i])[1] <> '#') then
        AddLine(Lines[i], ExtractFilePath(ExpandFileName(FileName)));
  finally
    Lines.Free;
  end;
end;

procedure TLfsUIMultiProjectRunner.SaveList(const FileName: string);
var
  Text: string;
  i: Integer;
begin
  Text := '';
  for i := 0 to FProjects.Count - 1 do
    with FProjects[i] do
      begin
        if FileName = '' then continue;
        Text := Text + FullName;
        if OverlayMove <> '' then Text := Text + MoveKey + OverlayMove;
        if not Enabled then Text := Text + RunKey + '0';
        Text := Text + #13#10;
      end;
  LfsWriteFile(FileName, LfsWideToUtf8(LfsToWide(Text)));
end;

function TLfsUIMultiProjectRunner.ReadProjects: boolean;
var
  i: Integer;
begin
  Result := false;
  for i := 0 to FProjects.Count - 1 do
    if FProjects[i].Open then Result := true;
end;

procedure TLfsUIMultiProjectRunner.Reload;
var
  i: Integer;
begin
  for i := 0 to FProjects.Count - 1 do
    FProjects[i].Reload;
end;

{ The connection }

function TLfsUIMultiProjectRunner.Connected: boolean;
begin
  Result := FRunning and Assigned(FInSim) and FInSim.Active;
end;

// The server whose data the projects have (TLfsInSim.DataName). Those read stay with the one there was
function TLfsUIMultiProjectRunner.DataName: string;
begin
  if Assigned(FInSim) then Result := FInSim.DataName else Result := '';
end;

function TLfsUIMultiProjectRunner.NeededFlags: TLfsInSimISIFlags;
var
  i: Integer;
begin
  Result := [];
  if not FRunning then exit;
  for i := 0 to FProjects.Count - 1 do
    if Assigned(FProjects[i].FParts) then Result := Result + FProjects[i].FRunner.NeededFlags;
end;

function TLfsUIMultiProjectRunner.Waiting: boolean;
begin
  Result := FWanted and not Connected;
end;

function TLfsUIMultiProjectRunner.Connect: boolean;
begin
  if FInSim = nil then raise ELfsUI.CreateFmt('%s has no InSim', [Name]);
  Result := Connected;
  if Result then exit;
  // Also with none that is on: one switched on later runs at once
  ReadProjects;
  // What Retry looks for would connect once more
  FInSim.GiveUpReach;
  FWanted := true;
  FOverlapsTold := false;
  Result := TryConnect;
  if not Result then Told(Self, 'Trying again until LFS answers', lkPlain);
  Changed;
end;

function TLfsUIMultiProjectRunner.TryConnect: boolean;
var
  i: Integer;
begin
  FInSim.Active := false;
  // Behind Race: a script asks it about the packet its event came from
  FLink.InSim := nil;
  FLink.InSim := FInSim;
  FAnswered := false;
  FRunning := true;
  Result := LfsUIConnect(FInSim, Told);
  FRunning := Result;
  FRetry.Interval := FRetryInterval;
  FRetry.Enabled := not Result;
  if not Result then exit;
  for i := 0 to FProjects.Count - 1 do
    if Assigned(FProjects[i].FParts) then Join(FProjects[i]);
  if not FOverlapsTold then TellOverlaps;
  FOverlapsTold := true;
  Changed;
end;

// The connection ended, not by Disconnect; Answered: LFS had taken it before
procedure TLfsUIMultiProjectRunner.Lost(Answered: boolean);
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

procedure TLfsUIMultiProjectRunner.Retry(Sender: TObject);
begin
  FRetry.Enabled := false;
  if FWanted and Assigned(FInSim) then FInSim.LookForLfs(Reached);
end;

procedure TLfsUIMultiProjectRunner.Reached(Sender: TObject; Reached: boolean);
begin
  if not FWanted then
    FInSim.GiveUpReach
  else if Reached then
    TryConnect
  else
    FRetry.Enabled := true;
end;

procedure TLfsUIMultiProjectRunner.Disconnect;
var
  i: Integer;
begin
  FWanted := false;
  FRetry.Enabled := false;
  if Assigned(FInSim) then FInSim.GiveUpReach;
  if FRunning then
    begin
      // While InSim is connected: a script that ends gives LFS its camera, lights and AI cars back
      for i := 0 to FProjects.Count - 1 do
        if Assigned(FProjects[i].FParts) then FProjects[i].FRunner.Disconnect;
      if Assigned(FInSim) then FInSim.Active := false;
    end;
  FRunning := false;
  FAnswered := false;
  FAdminAsked.Clear;
  Changed;
end;

{ Commands }

procedure TLfsUIMultiProjectRunner.Answer(UCID: Byte; const Text: string);
begin
  Told(Self, Text, lkPlain);
  if not Connected then exit;
  // LFS takes no IS_MTC in single player, where only the host (0) is
  if FInSim.Host and (UCID > 0) then FInSim.SendMTC(UCID, Text) else FInSim.Console(Text);
end;

// The word move is for the drawings: a project of that name goes by its number
procedure TLfsUIMultiProjectRunner.Command(const Text: string; UCID: Byte);
var
  Name, Word, Reply: string;
  Run: TLfsUIProjectRun;
  i: Integer;
begin
  Name := Trim(Text);
  if Name = '' then
    begin
      for i := 0 to FProjects.Count - 1 do
        Answer(UCID, FProjects[i].Line);
      exit;
    end;
  if FShared.MoveCommand(Name, UCID, Reply) then
    begin
      Answer(UCID, Reply);
      exit;
    end;
  // A name can have spaces: only one of the words behind it is none of it
  Word := LowerCase(Copy(Name, LastDelimiter(' ', Name) + 1, MaxInt));
  if (Pos(' ', Name) > 0) and ((Word = 'on') or (Word = 'off') or (Word = 'reload')) then
    Name := Trim(Copy(Name, 1, Length(Name) - Length(Word)))
  else
    Word := 'on';
  Run := nil;
  i := StrToIntDef(Name, 0);
  if (i > 0) and (i <= FProjects.Count) then Run := FProjects[i - 1];
  for i := 0 to FProjects.Count - 1 do
    if SameText(FProjects[i].Title, Name) then Run := FProjects[i];
  if Run = nil then
    begin
      Answer(UCID, Format('There is no project %s here. /i %s lists them', [Name, LfsUIRunCommand]));
      exit;
    end;
  if Word = 'reload' then Run.Reload else Run.Enabled := Word = 'on';
  Answer(UCID, Run.Line);
end;

// /i run, before the projects hear of it. On a server only the host and its admins may: LFS is asked who is one now
function TLfsUIMultiProjectRunner.CommandTyped(const Packet): boolean;
var
  Text: string;
  UCID: Byte;
begin
  Text := LfsUITypedCommand(Packet, Char(FInSim.Prefix));
  Result := SameText(Copy(Text + ' ', 1, Length(LfsUIRunCommand) + 1), LfsUIRunCommand + ' ');
  if not Result then exit;
  Text := Copy(Text, Length(LfsUIRunCommand) + 2, MaxInt);
  UCID := IS_III(Packet).UCID;
  if FInSim.Host and (UCID > 0) then
    begin
      FAdminAsked.AddObject(Text, TObject(UCID));
      FInSim.SendTiny(TINY_NCN, AdminRequest);
    end
  // The driver here is 0, whatever connection of a server they are
  else if FInSim.Host or LfsUITypedHere(Packet) then
    Command(Text, 0);
end;

function TLfsUIMultiProjectRunner.AdminTold(const Packet: IS_NCN): boolean;
var
  Text: string;
  i: Integer;
begin
  Result := Packet.ReqI = AdminRequest;
  if not Result then exit;
  for i := FAdminAsked.Count - 1 downto 0 do
    if Integer(FAdminAsked.Objects[i]) = Packet.UCID then
      begin
        Text := FAdminAsked[i];
        FAdminAsked.Delete(i);
        if Packet.Admin <> 0 then
          Command(Text, Packet.UCID)
        else
          Answer(Packet.UCID, Format('/i %s is for admins', [LfsUIRunCommand]));
      end;
end;

{ HUDs that cover each other }

// Told for each project whose overlays lie over those of one before it, or of any other one for Run, with the place
// below that is free. Each is taken to go where it was told to
procedure TLfsUIMultiProjectRunner.TellOverlaps(Run: TLfsUIProjectRun);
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
            if IntersectRect(Both, Place, Taken[j].Place) and (Names.IndexOf(Taken[j].By.Title) < 0) then
              Names.Add(Taken[j].By.Title);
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
            Place := One.FOverlayMove;
            if Place = '' then Place := '0,0';
            i := Pos(',', Place);
            Place := Copy(Place, 1, i) + IntToStr(StrToIntDef(Trim(Copy(Place, i + 1, MaxInt)), 0) + Down);
          end;
        if Down = 0 then
          Told(Self, Format('%s: its HUDs cover those of %s', [One.Title, Names]), lkPlain)
        else
          Told(Self, Format('%s: its HUDs cover those of %s. move=%s shows them below', [One.Title, Names, Place]),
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
  for i := 0 to FProjects.Count - 1 do
    if Assigned(FProjects[i].FParts) and (FProjects[i] <> Run) then Look(FProjects[i], Assigned(Run));
  if Assigned(Run) then Look(Run, false);
end;

{ The projects on the connection }

// The project runs over the connection of InSim, and as it is set up
procedure TLfsUIMultiProjectRunner.Join(Run: TLfsUIProjectRun);
begin
  with Run.FInSim do
    begin
      Address := Self.FInSim.Address;
      Version := Self.FInSim.Version;
      Flags := Self.FInSim.Flags;
      Prefix := Self.FInSim.Prefix;
      UpdateRate := Self.FInSim.UpdateRate;
    end;
  Run.FRunner.Race := FRace;
  Run.FRunner.OutGauge := FOutGauge;
  Run.FRunner.OutSim := FOutSim;
  if Run.FRunner.NeededFlags - FInSim.AskedFlags <> [] then
    Told(Self, Run.Title + ': LFS asks about join requests from the next connection on', lkPlain);
  Run.FRunner.Connect;
end;

// LFS's version, on which the project's script loads
procedure TLfsUIMultiProjectRunner.Greet(Run: TLfsUIProjectRun);
begin
  Run.FInterval := 0;
  Run.FWaited := 0;
  Deliver(Run.FInSim, FVersion, SizeOf(FVersion));
end;

procedure TLfsUIMultiProjectRunner.Closed(Run: TLfsUIProjectRun);
var
  Buttons: IS_BFN;
  UCID: Integer;
begin
  FillChar(Buttons, SizeOf(Buttons), 0);
  Buttons.SubT := BFN_CLEAR;
  Buttons.UCID := 255;
  Run.FInSim.Send(ISP_BFN, Buttons, SizeOf(Buttons));
  Run.FOpen := false;
  for UCID := 0 to 255 do
    JoinAnswered(Run, UCID, true);
  SetInterval;
end;

// The ReqI the request ReqI of Run has in LFS
function TLfsUIMultiProjectRunner.RequestOf(Run: TLfsUIProjectRun; ReqI: Byte): Byte;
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

procedure TLfsUIMultiProjectRunner.Received(Socket: TLfsSocket; const Data; Len: Integer);
var
  Packet: TLfsBuffer;
  Run: TLfsUIProjectRun;
begin
  Run := RunOf(Socket);
  if (Run = nil) or (Len > SizeOf(Packet)) then exit;
  // InSim was freed: no project is on it any more
  if FInSim = nil then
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
        Run.FInSim.SendTiny(TINY_NPL, 1);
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
  // A button's ReqI is no request
  if (Packet[1] <> ISP_BTN) and (Packet[2] <> 0) then Packet[2] := RequestOf(Run, Packet[2]);
  FInSim.Send(Packet[1], Packet, Len);
end;

// The car updates as often as the project that wants the most of them
procedure TLfsUIMultiProjectRunner.SetInterval;
var
  i, Shortest: Integer;
begin
  if not FAnswered then exit;
  Shortest := MaxInt;
  for i := 0 to FProjects.Count - 1 do
    if FProjects[i].FOpen and (FProjects[i].FInterval > 0) then Shortest := Min(Shortest, FProjects[i].FInterval);
  if Shortest = MaxInt then Shortest := LfsInSimUpdateRateMs[FInSim.UpdateRate];
  if Shortest = FInterval then exit;
  FInterval := Shortest;
  FInSim.SendNLI(FInterval);
end;

procedure TLfsUIMultiProjectRunner.JoinAnswered(Run: TLfsUIProjectRun; UCID: Byte; Allow: boolean);
var
  i: Integer;
begin
  if not (UCID in Run.FAsked) then exit;
  Exclude(Run.FAsked, UCID);
  for i := 0 to FProjects.Count - 1 do
    if not Allow then
      Exclude(FProjects[i].FAsked, UCID)
    else if UCID in FProjects[i].FAsked then
      exit;
  FInSim.SendJoinAnswer(UCID, Allow);
end;

{ What LFS sends }

procedure TLfsUIMultiProjectRunner.Pass(Run: TLfsUIProjectRun; const Packet);
begin
  if not Run.FOpen then exit;
  Deliver(Run.FInSim, Packet, FInSim.PacketLength(Packet));
  // At once: a script asks Race about it, which has the packet already and not the next one yet
  Flush(Run.FInSim);
end;

procedure TLfsUIMultiProjectRunner.PassToAll(const Packet);
var
  i: Integer;
begin
  for i := 0 to FProjects.Count - 1 do
    Pass(FProjects[i], Packet);
end;

procedure TLfsUIMultiProjectRunner.PacketReceived(const Packet);
var
  Bytes: TLfsBuffer absolute Packet;
  Answer: TLfsBuffer;
  Run: TLfsUIProjectRun;
  ClickID: Byte;
  Answered: boolean;
  i: Integer;
begin
  if not FRunning then exit;
  if (Bytes[1] in [ISP_III, ISP_MSO]) and CommandTyped(Packet) then exit;
  if (Bytes[1] = ISP_NCN) and AdminTold(IS_NCN(Packet)) then exit;
  Run := FRequests[Bytes[2]].Run;
  if Assigned(Run) and not (Bytes[1] in [ISP_NONE, ISP_BTC, ISP_BTT]) then
    begin
      Move(Packet, Answer, FInSim.PacketLength(Packet));
      Answer[2] := FRequests[Bytes[2]].ReqI;
      Pass(Run, Answer);
      exit;
    end;
  case Bytes[1] of
    // The connection ended, by the program or by LFS
    ISP_NONE:
      begin
        Answered := FAnswered;
        FAnswered := false;
        FAdminAsked.Clear;
        for i := 0 to FProjects.Count - 1 do
          if FProjects[i].FOpen then FProjects[i].FInSim.Active := false;
        FRunning := false;
        if FWanted then Lost(Answered);
        Changed;
      end;
    ISP_VER:
      begin
        FVersion := IS_VER(Packet);
        FAnswered := true;
        // The projects' own lines come with the debug log alone, and none without a project that is on
        Told(Self, LfsUIConnectedText(FVersion), lkPlain);
        FInterval := LfsInSimUpdateRateMs[FInSim.UpdateRate];
        for i := 0 to FProjects.Count - 1 do
          if FProjects[i].FOpen then
            begin
              Greet(FProjects[i]);
              Flush(FProjects[i].FInSim);
            end;
      end;
    // InSim answers what keeps the connection alive
    ISP_TINY: if IS_TINY(Packet).SubT <> TINY_NONE then PassToAll(Packet);
    ISP_BTC, ISP_BTT:
      begin
        Run := RunOf(FIDs.UserOf(IS_BTC(Packet).ClickID, ClickID));
        if Assigned(Run) then Pass(Run, Packet);
      end;
    ISP_MCI: CarsUpdated(IS_MCI(Packet));
    // LFS gives the number of a connection that left to another one, which did not type this one's commands
    ISP_CNL:
      begin
        for i := FAdminAsked.Count - 1 downto 0 do
          if Integer(FAdminAsked.Objects[i]) = IS_CNL(Packet).UCID then FAdminAsked.Delete(i);
        PassToAll(Packet);
      end;
  else
    if (Bytes[1] = ISP_NPL) and (IS_NPL(Packet).NumP = 0) then
      JoinRequested(IS_NPL(Packet))
    else
      PassToAll(Packet);
  end;
end;

// An update is several packets when there are many cars: all of them or none for a project
procedure TLfsUIMultiProjectRunner.CarsUpdated(const Packet: IS_MCI);
var
  Run: TLfsUIProjectRun;
  i: Integer;
begin
  for i := 0 to FProjects.Count - 1 do
    begin
      Run := FProjects[i];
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
procedure TLfsUIMultiProjectRunner.JoinRequested(const Car: IS_NPL);
var
  i: Integer;
  Asked: boolean;
begin
  Asked := false;
  for i := 0 to FProjects.Count - 1 do
    if FProjects[i].FOpen and (AF_ISF_REQ_JOIN in FProjects[i].FInSim.AskedFlags) then
      begin
        Include(FProjects[i].FAsked, Car.UCID);
        Asked := true;
      end;
  if not Asked then FInSim.SendJoinAnswer(Car.UCID, true);
  for i := 0 to FProjects.Count - 1 do
    if Car.UCID in FProjects[i].FAsked then Pass(FProjects[i], Car);
end;

end.
