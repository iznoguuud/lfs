{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsGamePlayer;

{$INCLUDE .\LfsDefines.inc}

// TLfsGamePlayer: shows a recording (TLfsGameRecorder's) again, without LFS: it is a game as TLfsGame is, so
// a TLfsRace whose Game it is and a TLfsRaceMap on the race show it as they show LFS. No script runs: the recording has
// what the projects did too.
// - Open reads all of it once: the moments worth a line (Moments), the races (Races) and the hours without anything
//   (Gaps), which Playing goes over. What is written to the file later is read as it comes.
// - MoveTo shows any moment, before or after the one shown; Playing lets the time run, at Speed. A step on only gives the
//   packets between. A jump goes to the block of the file some seconds before, gives what is in force since long (who is
//   there, the track: FStanding) and then the packets from there on, as LFS tells where each car is several times a
//   second.
// - ShowMoment goes to one: to a contact some seconds before it, slowly, with the ways its cars came (Contact, Paths).
// - Find and Kinds choose which moments are shown (ShownMoments); GoNext and GoPrevious go by them, GoNextRace and
//   GoPreviousRace by the races.
// - Watched is the driver looked at. Their car is the one in view, and their screen is shown (Screen): the menus and HUDs
//   the projects had on it. Those of LFS itself, and what a script draws over it, are not in a recording.
// - Its views (ILfsPlayerView: TLfsTimeline, TLfsMomentList, TLfsScreenView) follow it, linked by their Player.
// A moment is told by its place in the run, by the recording's ticks (At; LfsTicks in a second).

interface

uses
  Windows, SysUtils, Classes, Graphics, Contnrs, Math, InSim, LfsTypes, LfsClock, LfsConfig, LfsCommands, LfsGame, LfsRace,
  LfsTrack, LfsUI, LfsUISettings, LfsUIRecording, LfsUIIncident;

type
  TLfsMomentKind = (mkRace, mkLap, mkPass, mkPit, mkFlag, mkContact, mkOffTrack, mkPenalty, mkPlayer, mkMessage, mkCommand,
    mkFault, mkScript, mkLfs);
  TLfsMomentKinds = set of TLfsMomentKind;

const
  LfsMomentNames: array[TLfsMomentKind] of string = ('Race', 'Laps', 'Places', 'Pits', 'Flags', 'Contacts', 'Off track',
    'Penalties', 'Players', 'Messages', 'Commands', 'Errors', 'Scripts', 'LFS');
  // Their colours in every view
  LfsMomentColors: array[TLfsMomentKind] of TColor = ($007A4024, $00C4823B, $001EB89A, $00E6B656, $000AB6E3, $002B82D9,
    $002B5A8A, $002D37C8, $009A8A78, $005BAF4F, $00C05C7A, $001A1A6E, $00A09B1E, $009650C8);
  LfsAllMoments = [Low(TLfsMomentKind)..High(TLfsMomentKind)];
  // So many that the others would be lost among them: cars beside the road, what the scripts wrote to the log, and LFS on
  // its own console
  LfsManyMoments = [mkOffTrack, mkScript, mkLfs];

type
  TLfsMoment = class
    At: Int64;
    Kind: TLfsMomentKind;
    Text: string;
    Cars: array[0..1] of Byte; // the PLIDs of those that touched, 0: none
    Places: array[0..1] of TLfsPoint; // where they were as they did, LFS's metres
    Controls: TLfsCarControlsPair; // of a contact of two cars
    Closing: Single; // m/s
  end;

  // A race, a qualifying or a practice, on Track
  TLfsRecordedRace = class
    Start, Finish: Int64;
    Track: string;
    Laps: Integer; // 0: not by laps
    IsRace: boolean; // no qualifying, no practice
    Text: string;
  end;

  // Minutes in which no car was on the track and nothing happened: without those next to what did
  TLfsRecordedGap = record
    From, Till: Int64;
  end;

  // What a view of the player is told: another recording, or none; it has got longer; other moments are shown; a contact
  // is looked at, or no more; the time
  TLfsPlayerChange = (pcRecording, pcGrown, pcShown, pcContact, pcTime);

  ILfsPlayerView = interface
    ['{B0A3C6E4-6C1D-4F0B-9C0E-6B1B6A0F5D27}']
    procedure PlayerChanged(Change: TLfsPlayerChange);
  end;

  // Somebody on the server, or a car on the track, from when they came until they went
  TLfsPlayerStay = class
  private
    FSince: array of Int64; // when each of FNames began
    FScreen: Integer; // the UCID by which its screen is reached, -1: not from here
  public
    UCID: Byte;
    PLID: Byte; // of a car
    Car: string; // of a car: XFG, or a mod's code
    AI: boolean; // a car whose driver has a name of their own
    From, Till: Int64;
    Buttons: Integer; // how many times one was shown to them
    Names: TStringList;
    constructor Create(UCID: Byte; const From: Int64);
    destructor Destroy; override;
    procedure Rename(const At: Int64; const Name: string);
    function NameAt(const At: Int64): string;
    function IsHere(const At: Int64): boolean;
  end;

  TLfsCarSet = set of Byte; // PLIDs

  // A car got before another one, which was before it
  TLfsPass = record
    Front, Rear: Byte; // their PLIDs
    Place: Byte; // the one the car has now
    At: Int64;
  end;

  // Who passes whom in a race, by the places LFS tells with the cars. A pass counts once it has held for a second. A car
  // that is seen first, leaves or has finished passes nobody, nor is it passed
  TLfsPlaceWatch = class
  private
    FPlaces: array[Byte] of Byte; // 0: none is known
    FAhead: array[Byte] of TLfsCarSet; // the cars each was before, without the FPasses
    FFinished: TLfsCarSet;
    FMoved: TLfsCarSet; // have another place since the last whole update
    FPasses: array of TLfsPass; // that have not held long enough yet, by their At
    procedure Compare(Car: Byte; const At: Int64);
    procedure Drop(Index: Integer);
  public
    procedure Clear;
    procedure Leave(PLID: Byte; Finished: boolean = false);
    // Whether an update is whole with this packet: then Next gives the passes that count now, one by one
    function Take(const Cars: IS_MCI; const At: Int64): boolean;
    function Next(const At: Int64; out Pass: TLfsPass): boolean;
  end;

  // Active while a recording is open
  TLfsGamePlayer = class(TLfsBaseGame)
  private
    FRecording: TLfsUIRecording; // what is shown is read by it; nil: none is open
    FReader: TLfsUIRecording; // it is at the end, for what is written there; nil: damaged, no more is read
    FLook: TLfsTimer; // for that
    FHead: TLfsUIRecordingHead;
    FItsFolder: string; // LFS's, as the recording names it
    FViews: TList;
    FKinds: TLfsMomentKinds;
    FFind: string;
    FShownMoments: TList;
    FSpeed: Double;
    FContact: TLfsMoment; // of FMoments, nil: none is looked at
    FContactAt: Int64; // when it was: LFS tells it later
    FSpeedBefore: Double; // FSpeed without it, and Playing
    FPlayingBefore: boolean;
    FPaths: TLfsCarPaths; // of its cars
    FTimer: TLfsTimer; // on while it plays
    FSince: Double; // LfsSeconds as the time began to run ...
    FFrom: Int64; // ... from here
    FOnChange, FOnContact, FOnTime: TNotifyEvent;
    FMarks: array of record // each block of the file
      At: Int64; // before its first record
      Standing: Integer; // of FStanding, those before it
      Mark: TLfsUIRecordingMark;
    end;
    FMarkCount: Integer;
    FStanding: TObjectList; // of TLfsUIRecord: who is there, the track
    FMoments, FRaces: TObjectList;
    FGaps: array of TLfsRecordedGap;
    FProjects: TStringList;
    FNames: TStringList; // while the recording is read: the projects' by their numbers there
    FFileName, FProblem: string;
    FFirst, FLast: TLfsClockMoment;
    FNow: Int64;
    FNext: TLfsUIRecord; // read, and not given yet: it is after FNow
    // Every packet about buttons, one behind the other, each after a TButtonHead
    FButtonLog: TLfsByteArray;
    FButtonLogSize: Integer;
    FWatched: string; // one of their names
    FLooking: boolean; // for one whose name has the text Find: none was there yet
    FStays, FCars: TObjectList; // of TLfsPlayerStay: the connections, the cars
    FState: AnsiString; // the last IS_STA given
    FViewPLID: Byte; // the car in view, as the followers were told last
    FScreen: TLfsShownButtons;
    FScreenOf: TLfsPlayerStay; // whose it is, nil: nobody's
    FScreenAt: Integer; // of FButtonLog, up to where it is in it
    FScreenSince: Int64; // it is as it is since then
    FScreenChanges: Integer;
    // For reading on
    FStaying: array[Byte] of TLfsPlayerStay; // the last one of each connection
    FGuest: TLfsPlayerStay; // this computer's, on the host of another one, nil: none
    FRacing: TLfsRecordedRace; // nil: none is on
    FPlaces: TLfsPlaceWatch; // of that race
    FTold: TLfsRepeats; // what comes many times in a row
    FDriving: array[Byte] of TLfsPlayerStay; // the last one of each car
    FButtons: array[Byte, 0..CLICKID_MAX] of string; // of a connection, 255 those of all
    procedure SetKinds(const Value: TLfsMomentKinds);
    procedure SetFind(const Value: string);
    procedure SetSpeed(const Value: Double);
    function IsSpeedStored: boolean;
    function GetPlaying: boolean;
    procedure SetPlaying(const Value: boolean);
    procedure Tick(Sender: TObject);
    procedure Tell(Change: TLfsPlayerChange);
    procedure ChooseShown;
    procedure Show(const At: Int64; Anew: boolean = false);
    function MarkBefore(const At: Int64): Integer;
    procedure ReadPaths;
    function DropContact: boolean;
    procedure LeaveContact;
    function Middle: Int64;
    function PathOf(Index: Integer): TLfsCarPath;
    procedure ViewFound;
    function FindStay(Stays: TObjectList): TLfsPlayerStay;
    function GetWatched: string;
    procedure SetWatched(const Value: string);
    function WatchedIn(Stays: TObjectList): TLfsPlayerStay;
    function Watching: TLfsPlayerStay;
    function WhoIs(UCID: Byte): string;
    function AtScreen(UCID: Byte): TLfsPlayerStay;
    function WhoSees(UCID: Byte): string;
    procedure FindGuest(Stay: TLfsPlayerStay; Remote: boolean);
    function CarOf(PLID: Byte): string;
    procedure Gone(const At: Int64; UCID: Byte);
    procedure CarGone(const At: Int64; PLID: Byte = 255);
    procedure LogButtons(const At: Int64; UCID: Byte; const Packet; Len: Integer);
    procedure LogCleared(const At: Int64; UCID: Byte);
    procedure ShowScreen;
    procedure AddMark;
    function ReadOn: boolean;
    procedure LookForMore(Sender: TObject);
    procedure FindGaps;
    function GapOf(Index: Integer): TLfsRecordedGap;
    procedure Look(Item: TLfsUIRecord; out Keep: boolean);
    procedure LookAtPacket(Item: TLfsUIRecord; out Keep: boolean);
    procedure LookAtSent(Item: TLfsUIRecord);
    procedure Add(Item: TLfsUIRecord; Kind: TLfsMomentKind; const Text: string; At: Int64 = 0);
    function IsAgain(Item: TLfsUIRecord; const What: string): boolean;
    procedure AddOnce(Item: TLfsUIRecord; Kind: TLfsMomentKind; const Text: string);
    procedure TellPlaces(Item: TLfsUIRecord);
    // Its moment, which knows of no controls; nil when the same was told a moment ago
    function TellHit(Item: TLfsUIRecord; const What: string; SpClose: Word; Car, Other: Byte; const Place,
      OtherPlace: TLfsPoint): TLfsMoment;
    procedure TellLine(Item: TLfsUIRecord);
    procedure TellPenalty(Item: TLfsUIRecord; const Packet: IS_PEN);
    procedure RaceBegins(Item: TLfsUIRecord; const Track: string; RaceLaps, QualMins: Byte);
    procedure RaceEnds(Item: TLfsUIRecord);
    procedure ForgetPlayers;
    procedure ForgetButtons(UCID: Byte);
    function ButtonName(UCID, ClickID: Byte): string;
    procedure NameProject(Number: Integer; const Name: string);
    procedure UseConnection(const Text: AnsiString);
    procedure Give(const Data: AnsiString);
    procedure GiveOn(Item: TLfsUIRecord);
    procedure GiveOut(Kind: TLfsOutKind; Item: TLfsUIRecord);
    procedure Forget;
    procedure Jump(const At: Int64);
  protected
    function GetActive: boolean; override;
    // False closes the recording; Open makes it true
    procedure SetActive(const Value: boolean); override;
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    // Without an LfsFolder that of the recording, when this computer has it
    function FindLfsFolder: string; override;
    procedure NeedLive(User: TComponent); override;
    // An exception for a file that is no recording. One that is damaged, or still written, is taken as far as it goes
    // (Problem)
    procedure Open(const FileName: string);
    procedure Close;
    // The time shown; one before the recording is its beginning, one after it its end
    procedure MoveTo(const At: Int64);
    // To a moment, one of Moments: MoveTo, but for a contact. That is looked at from LfsContactBefore on, at
    // LfsContactSpeed and until LfsContactAfter; any time beyond leaves it, and Speed and Playing are as before
    procedure ShowMoment(Moment: TLfsMoment);
    property Contact: TLfsMoment read FContact;
    // When its cars were where LFS says they touched: LFS tells of it some half a second later, at Contact.At
    property ContactAt: Int64 read FContactAt;
    // The ways its cars came and went, over that time
    function PathCount: Integer;
    property Paths[Index: Integer]: TLfsCarPath read PathOf;
    // An address that shows the Contact to anybody (LfsUIIncident); '' without one, or when its car was not seen then. The
    // road is in it when LFS's files are found
    function ContactLink: string;
    // To the shown moment after or before the time, the end or the beginning without one
    procedure GoNext;
    procedure GoPrevious;
    // To the beginning of a race, one of Races, with the cars on the grid
    procedure ShowRace(Race: TLfsRecordedRace);
    // To the race after the time, or to the one it is in; from its first seconds to the one before. The end or the
    // beginning without one
    procedure GoNextRace;
    procedure GoPreviousRace;
    // The time runs, until the recording's end, but not through the Gaps; at its end it begins anew
    property Playing: boolean read GetPlaying write SetPlaying;
    // For the Player property setter of a view
    class procedure Link(View: TComponent; var Player: TLfsGamePlayer; Value: TLfsGamePlayer);
    // The race of a moment, nil for none
    function RaceAt(const At: Int64): TLfsRecordedRace;
    // This computer's time then, as it was at the recording's beginning
    function Date(const At: Int64): TDateTime;
    // '' for none
    property FileName: string read FFileName;
    // The program that made the recording, with its version, and the server, as server.ini names it
    property Made: string read FHead.Made;
    property Server: string read FHead.Server;
    property Problem: string read FProblem;
    property First: Int64 read FFirst.Ticks;
    property Last: Int64 read FLast.Ticks;
    property Now: Int64 read FNow;
    // Of TLfsMoment, in the order of their At
    property Moments: TObjectList read FMoments;
    // Of TLfsRecordedRace, one after the other
    property Races: TObjectList read FRaces;
    // One after the other
    function GapCount: Integer;
    property Gaps[Index: Integer]: TLfsRecordedGap read GapOf;
    // The titles of the projects
    property Projects: TStringList read FProjects;
    // Of Moments those of Kinds that have the text Find, in any case
    property ShownMoments: TList read FShownMoments;
    property Find: string read FFind write SetFind;
    property Views: TList read FViews;
    // The driver looked at, by the name they had at the time shown: at first the one with the most buttons, then the one
    // Find finds. Their screen is shown (Screen), and their car is the one in view (TLfsRace.ViewPLID). IsWatchedHere: they
    // were there then. Names: all who were, the AI drivers last, who have a car and no screen
    property Watched: string read GetWatched write SetWatched;
    function IsWatchedHere: boolean;
    procedure GetDrivers(Names: TStrings);
    // The buttons on that screen; Changes: another number each time they are others
    property Screen: TLfsShownButtons read FScreen;
    property ScreenChanges: Integer read FScreenChanges;
  published
    property Kinds: TLfsMomentKinds read FKinds write SetKinds default LfsAllMoments - LfsManyMoments;
    // How many times as fast as it was
    property Speed: Double read FSpeed write SetSpeed stored IsSpeedStored;
    // A recording was opened or closed, has got longer, or other moments are shown; the time, or Playing, is another
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
    // Another Contact, or none any more
    property OnContact: TNotifyEvent read FOnContact write FOnContact;
    property OnTime: TNotifyEvent read FOnTime write FOnTime;
  end;

const
  LfsContactBefore = 5 * LfsTicks;
  LfsContactAfter = 3 * LfsTicks;
  LfsContactSpeed = 0.5;

// The last moment of a list up to At; -1: they are all later
function LfsMomentAt(Moments: TList; const At: Int64): Integer;

implementation

type
  PLfsState = ^IS_STA;

  // Before each packet of FButtonLog
  TButtonHead = packed record
    At: Int64;
    Len: Integer;
    UCID: Byte; // on whose screen, 255: on every one
  end;

const
  StillHere = High(Int64); // Till of one who is there at the recording's end
  Ahead = 5 * LfsTicks; // more than this on is a jump
  Before = 3 * LfsTicks; // a jump begins so long before, in which LFS tells of every car
  SameAgain = 3000; // ms in which the same cars do not touch anew, or a car leaves the road
  PassHolds = LfsTicks; // so long the one that passed stays before the other
  PlacesFrom = 3 * LfsTicks; // so long after a race's start LFS still puts its cars on the grid
  LeastGap = 5 * 60 * LfsTicks; // less is no gap
  GapEdge = 30 * LfsTicks; // of it, at both ends, that does not belong to the gap
  LookEvery = 2000; // ms
  OnGrid = LfsTicks; // so long after a race's start LFS has told of its cars: the start takes them away
  RaceBegin = 3 * LfsTicks; // up to so long after its start GoPreviousRace goes to the one before

function LfsMomentAt(Moments: TList; const At: Int64): Integer;
var
  Low, High, Middle: Integer;
begin
  Low := 0;
  High := Moments.Count;
  while Low < High do
    begin
      Middle := (Low + High) div 2;
      if TLfsMoment(Moments[Middle]).At <= At then Low := Middle + 1 else High := Middle;
    end;
  Result := Low - 1;
end;

// Text has Wanted, which is in small letters
function HasText(const Text: string; const Wanted: WideString): boolean;
begin
  Result := Pos(Wanted, WideLowerCase(LfsToWide(Text))) > 0;
end;

// The state of LFS a packet has
function StateOf(const Data: AnsiString): PLfsState;
begin
  Result := Pointer(PAnsiChar(Data));
end;

{ TLfsPlayerStay }

constructor TLfsPlayerStay.Create(UCID: Byte; const From: Int64);
begin
  inherited Create;
  Self.UCID := UCID;
  FScreen := UCID;
  Self.From := From;
  Till := StillHere;
  Names := TStringList.Create;
end;

destructor TLfsPlayerStay.Destroy;
begin
  Names.Free;
  inherited;
end;

procedure TLfsPlayerStay.Rename(const At: Int64; const Name: string);
begin
  if (Names.Count > 0) and (Names[Names.Count - 1] = Name) then exit;
  Names.Add(Name);
  SetLength(FSince, Names.Count);
  FSince[High(FSince)] := At;
end;

function TLfsPlayerStay.NameAt(const At: Int64): string;
var
  i: Integer;
begin
  i := High(FSince);
  while (i > 0) and (FSince[i] > At) do Dec(i);
  Result := Names[i];
end;

function TLfsPlayerStay.IsHere(const At: Int64): boolean;
begin
  Result := (From <= At) and (At < Till);
end;

{ TLfsPlaceWatch }

procedure TLfsPlaceWatch.Clear;
begin
  FillChar(FPlaces, SizeOf(FPlaces), 0);
  FillChar(FAhead, SizeOf(FAhead), 0);
  FFinished := [];
  FMoved := [];
  FPasses := nil;
end;

procedure TLfsPlaceWatch.Leave(PLID: Byte; Finished: boolean);
var
  i: Integer;
begin
  if Finished then Include(FFinished, PLID) else Exclude(FFinished, PLID);
  FPlaces[PLID] := 0;
  FAhead[PLID] := [];
  for i := 0 to 255 do
    Exclude(FAhead[i], PLID);
  for i := High(FPasses) downto 0 do
    if PLID in [FPasses[i].Front, FPasses[i].Rear] then Drop(i);
end;

procedure TLfsPlaceWatch.Drop(Index: Integer);
var
  i: Integer;
begin
  for i := Index to High(FPasses) - 1 do
    FPasses[i] := FPasses[i + 1];
  SetLength(FPasses, Length(FPasses) - 1);
end;

function TLfsPlaceWatch.Take(const Cars: IS_MCI; const At: Int64): boolean;
var
  Count, i: Integer;
begin
  Count := Min(Cars.NumC, MCI_MAX_CARS);
  for i := 0 to Count - 1 do
    with Cars.Info[i] do
      if not (PLID in FFinished) and (FPlaces[PLID] <> Position) then
        if Position = 0 then Leave(PLID)
        else begin
          FPlaces[PLID] := Position;
          Include(FMoved, PLID);
        end;
  Result := (Count > 0) and (Cars.Info[Count - 1].Info and CCI_LAST <> 0);
  if not Result or (FMoved = []) then exit;
  for i := 0 to 255 do
    if i in FMoved then Compare(i, At);
  FMoved := [];
end;

procedure TLfsPlaceWatch.Compare(Car: Byte; const At: Int64);
var
  Front, Rear: Byte;
  Other, i: Integer;
begin
  if FPlaces[Car] = 0 then exit;
  for Other := 0 to 255 do
    begin
      if (FPlaces[Other] = 0) or (FPlaces[Other] = FPlaces[Car]) then continue;
      Front := Car;
      Rear := Other;
      if FPlaces[Other] < FPlaces[Car] then
        begin
          Front := Other;
          Rear := Car;
        end;
      if Rear in FAhead[Front] then continue;
      // Seen beside one another first
      if not (Front in FAhead[Rear]) then
        begin
          Include(FAhead[Front], Rear);
          continue;
        end;
      i := High(FPasses);
      while (i >= 0) and ((FPasses[i].Front <> Front) or (FPasses[i].Rear <> Rear)) do Dec(i);
      if i >= 0 then continue;
      SetLength(FPasses, Length(FPasses) + 1);
      FPasses[High(FPasses)].Front := Front;
      FPasses[High(FPasses)].Rear := Rear;
      FPasses[High(FPasses)].Place := FPlaces[Front];
      FPasses[High(FPasses)].At := At;
    end;
end;

function TLfsPlaceWatch.Next(const At: Int64; out Pass: TLfsPass): boolean;
var
  i: Integer;
begin
  Result := false;
  i := 0;
  while (i < Length(FPasses)) and not Result do
    begin
      Pass := FPasses[i];
      // The other one came back
      if FPlaces[Pass.Front] >= FPlaces[Pass.Rear] then Drop(i)
      else if At - Pass.At < PassHolds then Inc(i)
      else
        begin
          Drop(i);
          Exclude(FAhead[Pass.Rear], Pass.Front);
          Include(FAhead[Pass.Front], Pass.Rear);
          Result := true;
        end;
    end;
end;

{ TLfsGamePlayer }

constructor TLfsGamePlayer.Create(AOwner: TComponent);
begin
  inherited;
  FStanding := TObjectList.Create;
  FMoments := TObjectList.Create;
  FRaces := TObjectList.Create;
  FProjects := TStringList.Create;
  FNames := TStringList.Create;
  FTold := TLfsRepeats.Create(SameAgain);
  FPlaces := TLfsPlaceWatch.Create;
  FShownMoments := TList.Create;
  FViews := TList.Create;
  FScreen := TLfsShownButtons.Create;
  FStays := TObjectList.Create;
  FCars := TObjectList.Create;
  FKinds := LfsAllMoments - LfsManyMoments;
  FSpeed := 1;
  FTimer := LfsNewTimer(Self, Tick, 40);
  FLook := LfsNewTimer(Self, LookForMore, LookEvery);
end;

destructor TLfsGamePlayer.Destroy;
begin
  FOnChange := nil;
  FOnContact := nil;
  FOnTime := nil;
  Close;
  FreeAndNil(FViews);
  FCars.Free;
  FStays.Free;
  FScreen.Free;
  FShownMoments.Free;
  FPlaces.Free;
  FTold.Free;
  FNames.Free;
  FProjects.Free;
  FRaces.Free;
  FMoments.Free;
  FStanding.Free;
  inherited;
end;

procedure TLfsGamePlayer.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if (Operation = opRemove) and Assigned(FViews) then FViews.Remove(AComponent);
end;

function TLfsGamePlayer.GetActive: boolean;
begin
  Result := FFileName <> '';
end;

procedure TLfsGamePlayer.SetActive(const Value: boolean);
begin
  if not Value then Close;
end;

procedure TLfsGamePlayer.NeedLive(User: TComponent);
begin
  raise Exception.CreateFmt('A %s cannot use %s, a recording: it needs a TLfsGame or a TLfsGameEmulator',
    [User.ClassName, Name]);
end;

function TLfsGamePlayer.FindLfsFolder: string;
begin
  if (LfsFolder = '') and (FItsFolder <> '') and DirectoryExists(FItsFolder) then
    Result := IncludeTrailingPathDelimiter(FItsFolder)
  else
    Result := inherited FindLfsFolder;
end;

function ViewsOf(Server: TComponent): TList;
begin
  Result := TLfsGamePlayer(Server).Views;
end;

class procedure TLfsGamePlayer.Link(View: TComponent; var Player: TLfsGamePlayer; Value: TLfsGamePlayer);
begin
  LfsRelink(View, TComponent(Player), Value, ViewsOf);
end;

procedure TLfsGamePlayer.Tell(Change: TLfsPlayerChange);
var
  View: ILfsPlayerView;
  i: Integer;
begin
  if FViews = nil then exit;
  for i := 0 to FViews.Count - 1 do
    if TObject(FViews[i]).GetInterface(ILfsPlayerView, View) then View.PlayerChanged(Change);
  if Change = pcTime then
    begin
      if Assigned(FOnTime) then FOnTime(Self);
    end
  else if Change = pcContact then
    begin
      if Assigned(FOnContact) then FOnContact(Self);
    end
  else if Assigned(FOnChange) then FOnChange(Self);
end;

procedure TLfsGamePlayer.Close;
var
  WasOpen, WasActive: boolean;
begin
  WasOpen := Assigned(FRecording);
  WasActive := Active;
  FTimer.Enabled := false;
  FLook.Enabled := false;
  LeaveContact;
  FShownMoments.Clear;
  FreeAndNil(FRecording);
  FreeAndNil(FReader);
  FreeAndNil(FNext);
  FFileName := '';
  FProblem := '';
  FMarks := nil;
  FMarkCount := 0;
  FStanding.Clear;
  FMoments.Clear;
  FRaces.Clear;
  FGaps := nil;
  FProjects.Clear;
  FNames.Clear;
  FTold.Clear;
  FRacing := nil;
  FButtonLog := nil;
  FButtonLogSize := 0;
  FWatched := '';
  FScreenAt := 0;
  FScreenSince := 0;
  FScreenOf := nil;
  if FScreen.Count > 0 then Inc(FScreenChanges);
  FScreen.Clear;
  ForgetPlayers;
  FStays.Clear;
  FCars.Clear;
  FState := '';
  FViewPLID := 0;
  FillChar(FFirst, SizeOf(FFirst), 0);
  FLast := FFirst;
  FNow := 0;
  FItsFolder := '';
  if WasActive and not (csDestroying in ComponentState) then
    begin
      TellEnd;
      Notify(gnChanged);
    end;
  if WasOpen then Tell(pcRecording);
end;

procedure TLfsGamePlayer.Open(const FileName: string);
begin
  Close;
  FRecording := TLfsUIRecording.Create(FileName);
  try
    FReader := TLfsUIRecording.Create(FileName);
    FHead := FReader.ReadHead;
    ReadOn;
    if FMarkCount = 0 then raise Exception.Create('The recording is empty');
  except
    Close;
    raise;
  end;
  FFileName := FileName;
  FLook.Enabled := Assigned(FReader);
  Notify(gnChanged);
  Show(First, true);
  ChooseShown;
  Tell(pcRecording);
end;

// What there is after what was read; false: nothing
function TLfsGamePlayer.ReadOn: boolean;
var
  Item: TLfsUIRecord;
  Keep: boolean;
  Most: TLfsPlayerStay;
  i: Integer;
begin
  Result := false;
  try
    repeat
      Item := FReader.Next;
      if Item = nil then break;
      Result := true;
      Keep := false;
      try
        AddMark;
        if FFirst.Ticks = 0 then FFirst := Item.Moment;
        FLast := Item.Moment;
        Look(Item, Keep);
      finally
        if Keep then FStanding.Add(Item) else Item.Free;
      end;
    until false;
  except
    on E: Exception do
      begin
        FProblem := E.Message;
        FreeAndNil(FReader);
      end;
  end;
  if not Result then exit;
  if Assigned(FRacing) then FRacing.Finish := FLast.Ticks;
  FindGaps;
  if FWatched <> '' then exit;
  Most := nil;
  for i := 0 to FStays.Count - 1 do
    if (Most = nil) or (TLfsPlayerStay(FStays[i]).Buttons > Most.Buttons) then Most := TLfsPlayerStay(FStays[i]);
  if Assigned(Most) then FWatched := Most.NameAt(StillHere);
end;

// The runner adds to the file of the day every minute
procedure TLfsGamePlayer.LookForMore(Sender: TObject);
var
  More: boolean;
begin
  More := ReadOn;
  FLook.Enabled := Assigned(FReader);
  if not More then exit;
  ChooseShown;
  Tell(pcGrown);
end;

// Between the moments, without those there are many of, and the stays of the cars, both in the order in which they began
procedure TLfsGamePlayer.FindGaps;
var
  Busy: Int64; // up to here something was

  procedure Take(const From, Till: Int64);
  begin
    if From - Busy >= LeastGap then
      begin
        SetLength(FGaps, Length(FGaps) + 1);
        FGaps[High(FGaps)].From := Busy + GapEdge;
        FGaps[High(FGaps)].Till := From - GapEdge;
      end;
    Busy := Max(Busy, Till);
  end;

var
  Car: TLfsPlayerStay;
  i, Next: Integer;
  At: Int64;
begin
  FGaps := nil;
  Busy := First;
  Next := 0;
  for i := 0 to FMoments.Count do
    begin
      At := Last;
      if i < FMoments.Count then
        begin
          if TLfsMoment(FMoments[i]).Kind in LfsManyMoments then continue;
          At := TLfsMoment(FMoments[i]).At;
        end;
      while Next < FCars.Count do
        begin
          Car := TLfsPlayerStay(FCars[Next]);
          if Car.From > At then break;
          Take(Car.From, Min(Car.Till, Last));
          Inc(Next);
        end;
      Take(At, At);
    end;
end;

function TLfsGamePlayer.GapCount: Integer;
begin
  Result := Length(FGaps);
end;

function TLfsGamePlayer.GapOf(Index: Integer): TLfsRecordedGap;
begin
  Result := FGaps[Index];
end;

procedure TLfsGamePlayer.AddMark;
begin
  if (FMarkCount > 0) and (FMarks[FMarkCount - 1].Mark.Position = FReader.Mark.Position) then exit;
  if FMarkCount = Length(FMarks) then SetLength(FMarks, LfsGrowCapacity(FMarkCount, FMarkCount + 1, 256));
  FMarks[FMarkCount].Mark := FReader.Mark;
  FMarks[FMarkCount].At := FReader.Mark.Before.Ticks;
  FMarks[FMarkCount].Standing := FStanding.Count;
  Inc(FMarkCount);
end;

procedure TLfsGamePlayer.NameProject(Number: Integer; const Name: string);
begin
  while FNames.Count <= Number do FNames.Add('');
  FNames[Number] := Name;
  if (Name <> '') and (FProjects.IndexOf(Name) < 0) then FProjects.Add(Name);
end;

{ What happened }

// At: when it was, for what is known only later
procedure TLfsGamePlayer.Add(Item: TLfsUIRecord; Kind: TLfsMomentKind; const Text: string; At: Int64);
var
  Moment: TLfsMoment;
begin
  if At = 0 then At := Item.Moment.Ticks;
  Moment := TLfsMoment.Create;
  Moment.At := At;
  Moment.Kind := Kind;
  Moment.Text := Text;
  FMoments.Insert(LfsMomentAt(FMoments, At) + 1, Moment);
end;

// Whether the same was told a moment ago: cars that lean on each other touch many times a second
function TLfsGamePlayer.IsAgain(Item: TLfsUIRecord; const What: string): boolean;
begin
  Result := FTold.Again(What, (Item.Moment.Ticks - First) / (LfsTicks div 1000));
end;

procedure TLfsGamePlayer.AddOnce(Item: TLfsUIRecord; Kind: TLfsMomentKind; const Text: string);
begin
  if not IsAgain(Item, Text) then Add(Item, Kind, Text);
end;

function TLfsGamePlayer.TellHit(Item: TLfsUIRecord; const What: string; SpClose: Word; Car, Other: Byte; const Place,
  OtherPlace: TLfsPoint): TLfsMoment;
begin
  Result := nil;
  if IsAgain(Item, What) then exit;
  Add(Item, mkContact, Format('%s, %.0f km/h', [What, LfsClosingSpeed(SpClose) * 3.6]));
  Result := TLfsMoment(FMoments.Last);
  with Result do
    begin
      Closing := LfsClosingSpeed(SpClose);
      Places[0] := Place;
      Places[1] := OtherPlace;
      Cars[0] := Car;
      Cars[1] := Other;
    end;
end;

// Of the cars only who passes whom, in a race
procedure TLfsGamePlayer.TellPlaces(Item: TLfsUIRecord);
var
  Whole: TLfsBuffer;
  Packet: IS_MCI absolute Whole;
  Pass: TLfsPass;
begin
  if (FRacing = nil) or not FRacing.IsRace or (Item.Moment.Ticks - FRacing.Start < PlacesFrom) then exit;
  LfsUIRecordedPacket(Item.Data, Whole);
  if FPlaces.Take(Packet, Item.Moment.Ticks) then
    while FPlaces.Next(Item.Moment.Ticks, Pass) do
      Add(Item, mkPass, Format('%s passes %s for place %d', [CarOf(Pass.Front), CarOf(Pass.Rear), Pass.Place]), Pass.At);
end;

procedure TLfsGamePlayer.TellLine(Item: TLfsUIRecord);
const
  Kinds: array[boolean] of TLfsMomentKind = (mkScript, mkFault);
var
  Text: string;
begin
  Text := Item.DataText;
  if Item.Project < FNames.Count then Text := FNames[Item.Project] + ': ' + Text;
  Add(Item, Kinds[Item.Kind = rkFailed], Text);
end;

procedure TLfsGamePlayer.TellPenalty(Item: TLfsUIRecord; const Packet: IS_PEN);
const
  // By LFS's PENALTY_, of which one that can be cleared now is the same penalty, and PENR_
  Names: array[0..PENALTY_NUM - 1] of string = ('', 'drive-through', 'drive-through', 'stop-go', 'stop-go',
    '30 seconds', '45 seconds');
  Reasons: array[0..PENR_NUM - 1] of string = ('', ' by an admin', ' for the wrong way', ' for a false start',
    ' for speeding in the pit lane', ' for a stop too short', ' for a stop too late');
var
  Was, Now, Why: string;
begin
  if Packet.OldPen < PENALTY_NUM then Was := Names[Packet.OldPen];
  if Packet.NewPen < PENALTY_NUM then Now := Names[Packet.NewPen];
  if Was = Now then exit;
  if Packet.Reason < PENR_NUM then Why := Reasons[Packet.Reason];
  if Now = '' then
    Add(Item, mkPenalty, Format('%s: %s is over', [CarOf(Packet.PLID), Was]))
  else
    Add(Item, mkPenalty, Format('%s: %s%s', [CarOf(Packet.PLID), Now, Why]));
end;

procedure TLfsGamePlayer.RaceBegins(Item: TLfsUIRecord; const Track: string; RaceLaps, QualMins: Byte);
var
  Laps, Minutes: Integer;
begin
  RaceEnds(Item);
  LfsRaceLength(RaceLaps, Laps, Minutes);
  FRacing := TLfsRecordedRace.Create;
  FRaces.Add(FRacing);
  FRacing.Start := Item.Moment.Ticks;
  FRacing.Track := Track;
  FRacing.Laps := Laps;
  FRacing.IsRace := (QualMins = 0) and (RaceLaps > 0);
  if QualMins > 0 then FRacing.Text := Format('Qualifying, %d min', [QualMins])
  else if Laps > 0 then FRacing.Text := Format('Race, %d laps', [Laps])
  else if Minutes > 0 then FRacing.Text := Format('Race, %d h', [Minutes div 60])
  else FRacing.Text := 'Practice';
  Add(Item, mkRace, Format('%s on %s', [FRacing.Text, Track]));
end;

procedure TLfsGamePlayer.RaceEnds(Item: TLfsUIRecord);
begin
  if Assigned(FRacing) then FRacing.Finish := Item.Moment.Ticks;
  FRacing := nil;
  FPlaces.Clear;
end;

procedure TLfsGamePlayer.ForgetPlayers;
var
  i: Integer;
begin
  FillChar(FStaying, SizeOf(FStaying), 0);
  FillChar(FDriving, SizeOf(FDriving), 0);
  FPlaces.Clear;
  FGuest := nil;
  for i := 0 to 255 do
    ForgetButtons(i);
end;

procedure TLfsGamePlayer.ForgetButtons(UCID: Byte);
var
  i: Integer;
begin
  for i := 0 to CLICKID_MAX do
    FButtons[UCID, i] := '';
end;

function TLfsGamePlayer.ButtonName(UCID, ClickID: Byte): string;
begin
  Result := '';
  if ClickID <= CLICKID_MAX then
    begin
      Result := FButtons[UCID, ClickID];
      if Result = '' then Result := FButtons[255, ClickID];
    end;
  if Result = '' then Result := Format('button %d', [ClickID]) else Result := '"' + Result + '"';
end;

procedure TLfsGamePlayer.Look(Item: TLfsUIRecord; out Keep: boolean);
const
  States: array[boolean] of string = ('off', 'on');

  function Project: string;
  begin
    if Item.Project < FNames.Count then Result := FNames[Item.Project] else Result := 'A project';
  end;

begin
  Keep := false;
  case Item.Kind of
    rkHead: // of the next recording in the file; the one before may have no end, as its program was closed by force
      begin
        Gone(FReader.Mark.Before.Ticks, 255);
        if Assigned(FRacing) then FRacing.Finish := FReader.Mark.Before.Ticks;
        FRacing := nil;
        FNames.Clear;
        Keep := true;
      end;
    rkConnect, rkState:
      begin
        // Before the packets, which the track's files are needed for
        UseConnection(Item.Data);
        Gone(Item.Moment.Ticks, 255);
        ForgetPlayers;
        if Item.Kind = rkConnect then Add(Item, mkPlayer, 'Connected to LFS');
        Keep := true;
      end;
    rkEnd:
      begin
        Gone(Item.Moment.Ticks, 255);
        RaceEnds(Item);
        Add(Item, mkPlayer, 'Disconnected');
        Keep := true;
      end;
    rkInSim: LookAtPacket(Item, Keep);
    rkSent: LookAtSent(Item);
    rkLog, rkFailed: TellLine(Item);
    rkTyped: Add(Item, mkCommand, 'Typed at the program: ' + Item.DataText);
    rkSwitch: Add(Item, mkCommand, Format('%s switched %s', [Project, States[Item.Data = '1']]));
    rkReload: Add(Item, mkCommand, Project + ' read again');
    rkNamed: NameProject(Item.Project, Item.PlainText);
  end;
end;

procedure TLfsGamePlayer.LookAtPacket(Item: TLfsUIRecord; out Keep: boolean);
const
  Leaves: array[0..LEAVR_NUM - 1] of string = ('leaves', 'timed out', 'lost the connection', 'was kicked', 'was banned',
    'was thrown out: security', 'was thrown out: cheating', 'is out of sync', 'joined out of sync', 'was thrown out');
  Votes: array[VOTE_END..VOTE_NUM - 1] of string = ('end the race', 'restart', 'qualify');
  Lanes: array[0..PITLANE_NUM - 1] of string = ('leaves the pit lane', 'enters the pit lane',
    'enters the pit lane for nothing', 'enters the pit lane for a drive-through', 'enters the pit lane for a stop-go');
  // By IS_HLV's HLVC, of which LFS sends no 2 and 3
  Violations: array[0..5] of string = ('leaves the road', 'hits a wall', '', '', 'is too fast in the pit lane',
    'is out of bounds');
var
  Packet: TLfsBuffer;
  Who: string;
  Stay: TLfsPlayerStay;
  Touch: TLfsMoment;
  i: Integer;
begin
  if Item.Data = '' then
    begin
      Gone(Item.Moment.Ticks, 255);
      RaceEnds(Item);
      Add(Item, mkPlayer, 'The connection to LFS is lost');
      Keep := true;
      exit;
    end;
  // The most frequent ones
  if Byte(Item.Data[2]) = ISP_MCI then TellPlaces(Item);
  if Byte(Item.Data[2]) in [ISP_MCI, ISP_NLP, ISP_AII] then exit;
  LfsUIRecordedPacket(Item.Data, Packet);
  Who := CarOf(Packet[3]); // for those that have the PLID there
  case Packet[1] of
    ISP_NCN:
      begin
        Keep := true;
        // Whoever comes sees no button yet; an answer (ReqI) tells of one who is there, maybe known already
        if Packet[2] = 0 then
          begin
            Gone(Item.Moment.Ticks, Packet[3]);
            ForgetButtons(Packet[3]);
          end;
        Stay := FStaying[Packet[3]];
        if (Stay = nil) or (Stay.Till <> StillHere) then
          begin
            Stay := TLfsPlayerStay.Create(Packet[3], Item.Moment.Ticks);
            FStays.Add(Stay);
            FStaying[Packet[3]] := Stay;
          end;
        Stay.Rename(Item.Moment.Ticks, Item.PacketText(28));
        FindGuest(Stay, IS_NCN(Pointer(@Packet)^).Flags and NCN_REMOTE <> 0);
        if Packet[2] <> 0 then exit;
        Add(Item, mkPlayer, Format('%s (%s) connects', [WhoIs(Packet[3]), LfsStr(IS_NCN(Pointer(@Packet)^).UName)]));
      end;
    ISP_CNL:
      begin
        Keep := true;
        Gone(Item.Moment.Ticks, Packet[3]);
        Who := WhoIs(Packet[3]) + ' ';
        if Packet[4] in [LEAVR_KICKED, LEAVR_BANNED] then
          Add(Item, mkPenalty, Who + Leaves[Packet[4]])
        else
          Add(Item, mkPlayer, Who + Leaves[Min(Packet[4], LEAVR_NUM - 1)]);
      end;
    ISP_CPR:
      begin
        Keep := true;
        Add(Item, mkPlayer, Format('%s is now %s', [WhoIs(Packet[3]), Item.PacketText(4)]));
        if Assigned(FStaying[Packet[3]]) then FStaying[Packet[3]].Rename(Item.Moment.Ticks, Item.PacketText(4));
        for i := 0 to 255 do
          if Assigned(FDriving[i]) and (FDriving[i].UCID = Packet[3]) and not FDriving[i].AI then
            FDriving[i].Rename(Item.Moment.Ticks, Item.PacketText(4));
      end;
    ISP_NPL:
      with IS_NPL(Pointer(@Packet)^) do
        begin
          if NumP = 0 then exit; // asks to join
          Keep := true;
          CarGone(Item.Moment.Ticks, PLID);
          Stay := TLfsPlayerStay.Create(UCID, Item.Moment.Ticks);
          FCars.Add(Stay);
          FDriving[PLID] := Stay;
          Stay.PLID := PLID;
          Stay.Car := LfsCarName(CName);
          Stay.AI := PType and PTYPE_AI <> 0;
          Stay.Rename(Item.Moment.Ticks, Item.PacketText(8));
          if ReqI = 0 then Add(Item, mkPlayer, Format('%s joins with %s', [CarOf(PLID), Stay.Car]));
        end;
    ISP_PLP:
      begin
        FPlaces.Leave(Packet[3]);
        Add(Item, mkPlayer, Who + ' goes to the garage');
      end;
    ISP_PLL:
      begin
        Keep := true;
        CarGone(Item.Moment.Ticks, Packet[3]);
        Add(Item, mkPlayer, Who + ' leaves the track');
      end;
    ISP_STA:
      with IS_STA(Pointer(@Packet)^) do
        begin
          Keep := true;
          if RaceInProg = 0 then RaceEnds(Item)
          else if FRacing = nil then RaceBegins(Item, LfsStr(Track), RaceLaps, QualMins);
        end;
    ISP_RST:
      with IS_RST(Pointer(@Packet)^) do
        // ReqI: an answer to a request, not a start
        if ReqI = 0 then
          begin
            Keep := true;
            CarGone(Item.Moment.Ticks);
            RaceBegins(Item, LfsStr(Track), RaceLaps, QualMins);
          end;
    ISP_TINY:
      if Packet[3] in [TINY_REN, TINY_CLR] then
        begin
          Keep := true;
          CarGone(Item.Moment.Ticks);
          if Packet[3] = TINY_REN then RaceEnds(Item) else Add(Item, mkPlayer, 'All cars are taken off the track');
        end
      else if Packet[3] = TINY_VTC then Add(Item, mkRace, 'The vote is cancelled');
    ISP_VTN:
      with IS_VTN(Pointer(@Packet)^) do
        if Action in [VOTE_END..VOTE_NUM - 1] then
          Add(Item, mkRace, Format('%s votes: %s', [WhoIs(UCID), Votes[Action]]));
    ISP_SMALL:
      with IS_SMALL(Pointer(@Packet)^) do
        if (SubT = SMALL_VTA) and (UVal >= VOTE_END) and (UVal < VOTE_NUM) then
          Add(Item, mkRace, 'The vote is decided: ' + Votes[UVal]);
    ISP_LAP:
      with IS_LAP(Pointer(@Packet)^) do
        Add(Item, mkLap, Format('%s: %s, lap %d', [Who, LfsTimeText(LTime), LapsDone]));
    ISP_PLA: if Packet[4] < PITLANE_NUM then Add(Item, mkPit, Who + ' ' + Lanes[Packet[4]]);
    ISP_PIT: Add(Item, mkPit, Format('%s stops in the pits (stop %d)', [Who, IS_PIT(Pointer(@Packet)^).NumStops]));
    ISP_PSF: Add(Item, mkPit, Format('%s has stopped for %s', [Who, LfsTimeText(IS_PSF(Pointer(@Packet)^).STime)]));
    ISP_FLG:
      with IS_FLG(Pointer(@Packet)^) do
        if (OffOn = 1) and (Flag = 1) then
          AddOnce(Item, mkFlag, Format('%s has the blue flag: %s is behind', [Who, CarOf(CarBehind)]))
        else if (OffOn = 1) and (Flag = 2) then AddOnce(Item, mkFlag, Who + ' causes a yellow flag');
    ISP_HLV:
      with IS_HLV(Pointer(@Packet)^) do
        if (HLVC <= High(Violations)) and (Violations[HLVC] <> '') then AddOnce(Item, mkOffTrack, Who + ' ' + Violations[HLVC]);
    ISP_CRS: AddOnce(Item, mkOffTrack, Who + ' is reset');
    ISP_FIN: FPlaces.Leave(Packet[3], true);
    ISP_RES:
      with IS_RES(Pointer(@Packet)^) do
        if (ReqI = 0) and (ResultNum < 255) then
          Add(Item, mkRace, Format('%s finishes in place %d', [Item.PacketText(28), ResultNum + 1]));
    ISP_PEN: TellPenalty(Item, IS_PEN(Pointer(@Packet)^));
    ISP_CON:
      with IS_CON(Pointer(@Packet)^) do
        begin
          Touch := TellHit(Item, Format('%s and %s touch', [CarOf(A.PLID), CarOf(B.PLID)]), SpClose, A.PLID, B.PLID,
            LfsPoint(LfsContactUnit(A.X), LfsContactUnit(A.Y)), LfsPoint(LfsContactUnit(B.X), LfsContactUnit(B.Y)));
          if Assigned(Touch) then Touch.Controls := LfsControlsOf(A, B);
        end;
    ISP_OBH:
      with IS_OBH(Pointer(@Packet)^) do
        TellHit(Item, Who + ' hits an object', SpClose, PLID, 0, LfsPoint(LfsContactUnit(C.X), LfsContactUnit(C.Y)),
          LfsPoint(0, 0));
    ISP_MSO:
      with IS_MSO(Pointer(@Packet)^) do
        case UserType of
          MSO_SYSTEM: Add(Item, mkLfs, Item.PacketText(8));
          MSO_USER: Add(Item, mkMessage, Format('%s says: %s', [WhoIs(UCID), Item.PacketText(8 + TextStart)]));
          MSO_PREFIX, MSO_O:
            Add(Item, mkCommand, Format('%s types: %s', [WhoIs(UCID), Item.PacketText(8 + TextStart)]));
        end;
    ISP_III: Add(Item, mkCommand, Format('%s types: /i %s', [WhoIs(Packet[4]), Item.PacketText(8)]));
    ISP_ACR: Add(Item, mkCommand, Format('%s types: %s', [WhoIs(Packet[4]), Item.PacketText(8)]));
    // Their player took them away (Shift+I); shown again they are sent again
    ISP_BFN: if Packet[3] = BFN_USER_CLEAR then LogCleared(Item.Moment.Ticks, Packet[4]);
    ISP_BTC: Add(Item, mkCommand, Format('%s clicks %s', [WhoSees(Packet[3]), ButtonName(Packet[3], Packet[4])]));
    ISP_BTT:
      Add(Item, mkCommand, Format('%s types into %s: %s', [WhoSees(Packet[3]), ButtonName(Packet[3], Packet[4]),
        Item.PacketText(8)]));
  end;
end;

// What the projects sent; which of them did is not in the recording
procedure TLfsGamePlayer.LookAtSent(Item: TLfsUIRecord);
const
  Hard: array[0..5] of string = ('/kick', '/ban', '/spec', '/p_', '/pit', '/unban');
var
  Caption, Text, Name: string;
  UCID, ClickID: Byte;
  Whom: Integer;
  Kind: TLfsMomentKind;
  i: Integer;
begin
  if Length(Item.Data) < 8 then exit;
  Text := LfsSentText(PAnsiChar(Item.Data)^, Whom);
  case Byte(Item.Data[2]) of
    ISP_MST, ISP_MSX:
      begin
        if Copy(Text, 1, 1) = '/' then Kind := mkCommand else Kind := mkMessage;
        for i := 0 to High(Hard) do
          if SameText(Copy(Text, 1, Length(Hard[i])), Hard[i]) then Kind := mkPenalty;
        Add(Item, Kind, 'Projects: ' + Text);
      end;
    ISP_MSL: Add(Item, mkMessage, 'Projects: ' + Text);
    ISP_MTC:
      begin
        if Whom = 255 then Name := 'all' else Name := WhoSees(Whom);
        Add(Item, mkMessage, Format('Projects to %s: %s', [Name, Text]));
      end;
    ISP_BFN: LogButtons(Item.Moment.Ticks, Byte(Item.Data[5]), PAnsiChar(Item.Data)^, Length(Item.Data));
    ISP_BTN:
      begin
        if Length(Item.Data) < SizeOf(IS_BTN) then exit;
        UCID := Byte(Item.Data[4]);
        ClickID := Byte(Item.Data[5]);
        LogButtons(Item.Moment.Ticks, UCID, PAnsiChar(Item.Data)^, Length(Item.Data));
        if Assigned(AtScreen(UCID)) then Inc(AtScreen(UCID).Buttons);
        if ClickID > CLICKID_MAX then exit;
        LfsButtonText(Copy(Item.Data, SizeOf(IS_BTN) + 1, MaxInt), Caption, Text);
        FButtons[UCID, ClickID] := LfsColorless(Text);
      end;
  end;
end;

{ The race at a moment }

function TLfsGamePlayer.Date(const At: Int64): TDateTime;
var
  Moment: TLfsClockMoment;
begin
  Moment := FFirst;
  Moment.Ticks := At;
  Result := LfsClockDate(Moment);
end;

function TLfsGamePlayer.RaceAt(const At: Int64): TLfsRecordedRace;
var
  i: Integer;
begin
  for i := FRaces.Count - 1 downto 0 do
    begin
      Result := TLfsRecordedRace(FRaces[i]);
      if (Result.Start <= At) and (At <= Result.Finish) then exit;
    end;
  Result := nil;
end;

// How Game was set up: the version its packets have, and where LFS was
procedure TLfsGamePlayer.UseConnection(const Text: AnsiString);
var
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  try
    LfsUIReadConnection(Text, Lines);
    Version := StrToIntDef(Lines.Values['Version'], INSIM_VERSION);
    FItsFolder := Lines.Values['LfsFolder'];
  finally
    Lines.Free;
  end;
end;

// To the followers. What Data lacks of a whole packet is 0
procedure TLfsGamePlayer.Give(const Data: AnsiString);
var
  Packet: TLfsBuffer;
begin
  LfsUIRecordedPacket(Data, Packet);
  ProcessPacket(Packet);
end;

// The dashboard and the physics as they were, when somebody wants them: recorded for a script that did. Item.Project is
// OutSim's Opts
procedure TLfsGamePlayer.GiveOut(Kind: TLfsOutKind; Item: TLfsUIRecord);
var
  Packet: TLfsBuffer;
begin
  if (Item.Data = '') or not Wanted(Kind) then exit;
  LfsUIRecordedPacket(Item.Data, Packet);
  TakeOut(Kind, Packet, Length(Item.Data), Item.Project);
end;

procedure TLfsGamePlayer.GiveOn(Item: TLfsUIRecord);
begin
  if (Item.Kind in [rkHead, rkConnect, rkState, rkEnd]) or (Item.Kind = rkInSim) and (Item.Data = '') then
    begin
      BatchDone;
      Forget;
    end
  else if Item.Kind = rkOutGauge then
    GiveOut(ikGauge, Item)
  else if Item.Kind = rkOutSim then
    GiveOut(ikSim, Item)
  else if Item.Kind = rkInSim then
    begin
      Give(Item.Data);
      if (Byte(Item.Data[2]) <> ISP_STA) or (Length(Item.Data) < SizeOf(IS_STA)) then exit;
      FState := Item.Data;
      FViewPLID := StateOf(FState).ViewPLID;
    end;
end;

// Who is there, and the car in view
procedure TLfsGamePlayer.Forget;
begin
  StartAnew;
  FViewPLID := 0;
end;

// The last block that began up to At, else the first one
function TLfsGamePlayer.MarkBefore(const At: Int64): Integer;
var
  Low, High, Middle: Integer;
begin
  Low := 0;
  High := FMarkCount;
  while Low < High do
    begin
      Middle := (Low + High) div 2;
      if FMarks[Middle].At <= At then Low := Middle + 1 else High := Middle;
    end;
  Result := Max(Low - 1, 0);
end;

// Everything anew: from what stood at the last block that began long enough before. A race start among it is not given
// again, nor the cars before it, which it took away: the race would tell its views of an empty one, and a map forget
// where it was zoomed to
procedure TLfsGamePlayer.Jump(const At: Int64);
var
  Item, Track: TLfsUIRecord;
  Mark, Start, i: Integer;

  // The packet's type, 0 for what is none
  function Kind(Item: TLfsUIRecord): Byte;
  begin
    if (Item.Kind = rkInSim) and (Item.Data <> '') then Result := Byte(Item.Data[2]) else Result := 0;
  end;

begin
  Mark := MarkBefore(At - Before);
  Forget;
  // Of the tracks there were the last one alone: each reads its files
  Track := nil;
  Start := FMarks[Mark].Standing - 1;
  while (Start >= 0) and not (Kind(TLfsUIRecord(FStanding[Start])) in [ISP_RST, ISP_TINY]) do
    Dec(Start);
  for i := 0 to FMarks[Mark].Standing - 1 do
    begin
      Item := TLfsUIRecord(FStanding[i]);
      if Kind(Item) = ISP_STA then
        Track := Item
      else if (i > Start) or not (Kind(Item) in [ISP_NPL, ISP_PLL, ISP_RST, ISP_TINY]) then
        GiveOn(Item);
    end;
  if Assigned(Track) then GiveOn(Track);
  FRecording.ReturnTo(FMarks[Mark].Mark);
  FreeAndNil(FNext);
end;

// At within the recording; Anew: by a jump in any case
procedure TLfsGamePlayer.Show(const At: Int64; Anew: boolean);
var
  Left: boolean; // a contact: told at the end, or a list would show the row of the time before for a moment
begin
  Left := Assigned(FContact) and ((At < FContactAt - LfsContactBefore) or (At > FContactAt + LfsContactAfter)) and DropContact;
  if Anew or (At < FNow) or (At - FNow > Ahead) then Jump(At);
  FNow := At;
  try
    repeat
      if FNext = nil then FNext := FRecording.Next;
      if (FNext = nil) or (FNext.Moment.Ticks > At) then break;
      GiveOn(FNext);
      FreeAndNil(FNext);
    until false;
  except
    // Damaged from here on, as Open has told
    FreeAndNil(FNext);
  end;
  ViewFound;
  BatchDone;
  ShowScreen;
  if Left then Tell(pcContact);
end;

procedure TLfsGamePlayer.MoveTo(const At: Int64);
begin
  if FFileName = '' then exit;
  Show(Max(First, Min(At, Last)));
  FFrom := FNow;
  FSince := LfsSeconds;
  Tell(pcTime);
end;

// The time GoNext and GoPrevious go from
function TLfsGamePlayer.Middle: Int64;
begin
  if FContact = nil then Result := FNow else Result := FContact.At;
end;

procedure TLfsGamePlayer.GoNext;
var
  Place: Integer;
begin
  Place := LfsMomentAt(FShownMoments, Middle) + 1;
  if Place < FShownMoments.Count then ShowMoment(TLfsMoment(FShownMoments[Place])) else MoveTo(Last);
end;

procedure TLfsGamePlayer.GoPrevious;
var
  Place: Integer;
begin
  Place := LfsMomentAt(FShownMoments, Middle - 1);
  if Place >= 0 then ShowMoment(TLfsMoment(FShownMoments[Place])) else MoveTo(First);
end;

procedure TLfsGamePlayer.ShowRace(Race: TLfsRecordedRace);
begin
  MoveTo(Min(Race.Start + OnGrid, Race.Finish));
end;

procedure TLfsGamePlayer.GoNextRace;
var
  i: Integer;
begin
  i := 0;
  while (i < FRaces.Count) and (TLfsRecordedRace(FRaces[i]).Start <= FNow) do Inc(i);
  if i < FRaces.Count then ShowRace(TLfsRecordedRace(FRaces[i])) else MoveTo(Last);
end;

procedure TLfsGamePlayer.GoPreviousRace;
var
  i: Integer;
begin
  i := FRaces.Count - 1;
  while (i >= 0) and (TLfsRecordedRace(FRaces[i]).Start > FNow - RaceBegin) do Dec(i);
  if i >= 0 then ShowRace(TLfsRecordedRace(FRaces[i])) else MoveTo(First);
end;

procedure TLfsGamePlayer.ShowMoment(Moment: TLfsMoment);
var
  Left: boolean;
begin
  if (Moment.Kind <> mkContact) or (Moment.Cars[0] = 0) then
    begin
      Left := DropContact;
      MoveTo(Moment.At);
      if Left then Tell(pcContact);
      exit;
    end;
  if FContact = nil then
    begin
      FSpeedBefore := FSpeed;
      FPlayingBefore := Playing;
    end;
  FContact := Moment;
  ReadPaths;
  Speed := LfsContactSpeed;
  MoveTo(FContactAt - LfsContactBefore);
  Tell(pcContact);
  Playing := true;
end;

// Without a word to the views; false: there was none
function TLfsGamePlayer.DropContact: boolean;
begin
  Result := Assigned(FContact);
  if not Result then exit;
  FContact := nil;
  FPaths := nil;
  // Unless it was chosen meanwhile
  if FSpeed = LfsContactSpeed then Speed := FSpeedBefore;
  if not FPlayingBefore then FTimer.Enabled := false;
end;

procedure TLfsGamePlayer.LeaveContact;
begin
  if DropContact then Tell(pcContact);
end;

function TLfsGamePlayer.PathCount: Integer;
begin
  Result := Length(FPaths);
end;

function TLfsGamePlayer.PathOf(Index: Integer): TLfsCarPath;
begin
  Result := FPaths[Index];
end;

function TLfsGamePlayer.ContactLink: string;
var
  Road: TLfsTrackPath;
  Race: TLfsRecordedRace;
  Track: string;
begin
  Result := '';
  if FContact = nil then exit;
  Race := RaceAt(FContact.At);
  if Assigned(Race) then Track := Race.Track;
  Road := TLfsTrackPath.Create;
  try
    Road.LoadTrack(FindLfsFolder, Track);
    Result := LfsUIIncidentLink(FContact.Text, Track, Date(FContactAt), FContactAt, FContact.Closing, FPaths, Road);
  finally
    Road.Free;
  end;
end;

// By a reader of its own: the other one stays at the time shown
procedure TLfsGamePlayer.ReadPaths;
var
  Reader: TLfsUIRecording;
  Item: TLfsUIRecord;
  Stay: TLfsPlayerStay;
  i, j, Count: Integer;

  procedure Take;
  var
    Whole: TLfsBuffer;
    Packet: IS_MCI absolute Whole;
    i, j, Count: Integer;
  begin
    LfsUIRecordedPacket(Item.Data, Whole);
    for i := 0 to Min(Packet.NumC, MCI_MAX_CARS) - 1 do
      for j := 0 to High(FPaths) do
        if Packet.Info[i].PLID = FPaths[j].PLID then
          begin
            Count := Length(FPaths[j].At);
            LfsSizeCarPath(FPaths[j], Count + 1);
            LfsSetCarPlace(FPaths[j], Count, Packet.Info[i], Item.Moment.Ticks);
          end;
  end;

begin
  FPaths := nil;
  SetLength(FPaths, 1 + Ord(FContact.Cars[1] <> 0));
  for i := 0 to High(FPaths) do
    begin
      FPaths[i].PLID := FContact.Cars[i];
      for j := 0 to FCars.Count - 1 do
        begin
          Stay := TLfsPlayerStay(FCars[j]);
          if (Stay.PLID <> FPaths[i].PLID) or not Stay.IsHere(FContact.At) then continue;
          FPaths[i].Name := Stay.NameAt(FContact.At);
          FPaths[i].Car := Stay.Car;
        end;
      FPaths[i].Controls := FContact.Controls[i];
    end;
  Reader := TLfsUIRecording.Create(FFileName);
  try
    Reader.ReturnTo(FMarks[MarkBefore(FContact.At - LfsContactLate - LfsContactBefore)].Mark);
    try
      repeat
        Item := Reader.Next;
        if Item = nil then break;
        try
          if Item.Moment.Ticks > FContact.At + LfsContactAfter then break;
          if (Item.Moment.Ticks >= FContact.At - LfsContactLate - LfsContactBefore) and (Item.Kind = rkInSim) and (Length(Item.Data) > 4) and
            (Byte(Item.Data[2]) = ISP_MCI) then Take;
        finally
          Item.Free;
        end;
      until false;
    except
      // Damaged from here on, as Open has told
    end;
  finally
    Reader.Free;
  end;
  FContactAt := LfsContactTime(FPaths, FContact.Places, FContact.At);
  // Of the ways only what is looked at
  for i := 0 to High(FPaths) do
    begin
      j := 0;
      Count := 0;
      with FPaths[i] do
        begin
          while (j < Length(At)) and (At[j] < FContactAt - LfsContactBefore) do Inc(j);
          while (j + Count < Length(At)) and (At[j + Count] <= FContactAt + LfsContactAfter) do Inc(Count);
        end;
      FPaths[i] := LfsPartOfCarPath(FPaths[i], j, Count);
    end;
end;

function TLfsGamePlayer.GetPlaying: boolean;
begin
  Result := FTimer.Enabled;
end;

procedure TLfsGamePlayer.SetPlaying(const Value: boolean);
begin
  if (Value = Playing) or Value and (FFileName = '') then exit;
  // On from where a contact ended
  if Value and Assigned(FContact) and (FNow >= FContactAt + LfsContactAfter) then LeaveContact;
  FTimer.Enabled := Value;
  if Value and (FNow >= Last) then MoveTo(First) else MoveTo(FNow);
end;

function TLfsGamePlayer.IsSpeedStored: boolean;
begin
  Result := FSpeed <> 1;
end;

procedure TLfsGamePlayer.SetSpeed(const Value: Double);
begin
  FSpeed := Max(Value, 0.01);
  FFrom := FNow;
  FSince := LfsSeconds;
end;

procedure TLfsGamePlayer.Tick(Sender: TObject);
var
  At, Stop: Int64;
  i: Integer;
begin
  Stop := Last;
  if Assigned(FContact) then Stop := Min(Stop, FContactAt + LfsContactAfter);
  At := FFrom + Round((LfsSeconds - FSince) * FSpeed * LfsTicks);
  for i := 0 to High(FGaps) do
    if (FGaps[i].From <= At) and (At < FGaps[i].Till) then
      begin
        At := FGaps[i].Till;
        FFrom := At;
        FSince := LfsSeconds;
        break;
      end;
  Show(Min(At, Stop));
  if FNow >= Stop then FTimer.Enabled := false;
  Tell(pcTime);
end;

{ What is shown }

procedure TLfsGamePlayer.SetKinds(const Value: TLfsMomentKinds);
begin
  if Value = FKinds then exit;
  FKinds := Value;
  ChooseShown;
  Tell(pcShown);
end;

procedure TLfsGamePlayer.SetFind(const Value: string);
begin
  if Trim(Value) = FFind then exit;
  FFind := Trim(Value);
  FLooking := (FFind <> '') and not HasText(Watched, WideLowerCase(LfsToWide(FFind)));
  ChooseShown;
  if FFileName <> '' then
    begin
      ViewFound;
      BatchDone;
      ShowScreen;
    end;
  Tell(pcShown);
end;

procedure TLfsGamePlayer.ChooseShown;
var
  Wanted: WideString;
  Moment: TLfsMoment;
  i: Integer;
begin
  Wanted := WideLowerCase(LfsToWide(FFind));
  FShownMoments.Clear;
  for i := 0 to FMoments.Count - 1 do
    begin
      Moment := TLfsMoment(FMoments[i]);
      if (Moment.Kind in FKinds) and ((Wanted = '') or HasText(Moment.Text, Wanted)) then FShownMoments.Add(Moment);
    end;
end;

// The first one there now whose name has the text Find, nil for none
function TLfsGamePlayer.FindStay(Stays: TObjectList): TLfsPlayerStay;
var
  Wanted: WideString;
  i: Integer;
begin
  Wanted := WideLowerCase(LfsToWide(FFind));
  for i := 0 to Stays.Count - 1 do
    begin
      Result := TLfsPlayerStay(Stays[i]);
      if Result.IsHere(FNow) and HasText(Result.NameAt(FNow), Wanted) then exit;
    end;
  Result := nil;
end;

// Once Find finds one that one is watched, unless who is has the text too. LFS tells now and then which car it had in view:
// after each step that of the one watched is told, as LFS would
procedure TLfsGamePlayer.ViewFound;
var
  Stay: TLfsPlayerStay;
begin
  if FLooking then
    begin
      Stay := FindStay(FStays);
      if Stay = nil then Stay := FindStay(FCars);
      FLooking := Stay = nil;
      if Assigned(Stay) then FWatched := Stay.NameAt(FNow);
    end;
  Stay := WatchedIn(FCars);
  if (Stay = nil) or (Stay.PLID = FViewPLID) or (FState = '') then exit;
  UniqueString(FState);
  FViewPLID := Stay.PLID;
  StateOf(FState).ViewPLID := FViewPLID;
  Give(FState);
end;

{ The screen of a player }

// Whoever has the connection now, while the recording is read
function TLfsGamePlayer.WhoIs(UCID: Byte): string;
begin
  if FStaying[UCID] = nil then Result := Format('Connection %d', [UCID]) else Result := FStaying[UCID].NameAt(StillHere);
end;

// Whose screen a program reaches by the UCID. Of a host elsewhere it reaches this computer's alone, by 0, which is the host's
// connection everywhere else
function TLfsGamePlayer.AtScreen(UCID: Byte): TLfsPlayerStay;
begin
  if (UCID = 0) and Assigned(FGuest) then Result := FGuest else Result := FStaying[UCID];
end;

function TLfsGamePlayer.WhoSees(UCID: Byte): string;
begin
  if AtScreen(UCID) = nil then Result := WhoIs(UCID) else Result := AtScreen(UCID).NameAt(StillHere);
end;

// This computer's connection, which LFS calls not remote, or the host's, known before it or after. What was shown until then
// was on this computer's screen too
procedure TLfsGamePlayer.FindGuest(Stay: TLfsPlayerStay; Remote: boolean);
var
  Host: TLfsPlayerStay;
begin
  if (Stay.UCID <> 0) and not Remote then FGuest := Stay;
  Host := FStaying[0];
  if (FGuest = nil) or (Host = nil) or (Host.FScreen < 0) then exit;
  FGuest.FScreen := 0;
  Inc(FGuest.Buttons, Host.Buttons);
  Host.FScreen := -1;
  Host.Buttons := 0;
end;

// The driver of the car, its last one
function TLfsGamePlayer.CarOf(PLID: Byte): string;
begin
  if FDriving[PLID] = nil then Result := Format('Car %d', [PLID]) else Result := FDriving[PLID].NameAt(StillHere);
end;

// One of Last ended, 255: all did
procedure EndStays(const Last: array of TLfsPlayerStay; const At: Int64; ID: Byte);
var
  i: Integer;
begin
  for i := 0 to High(Last) do
    if ((ID = 255) or (ID = i)) and Assigned(Last[i]) then Last[i].Till := Min(Last[i].Till, At);
end;

// The connection ended, 255: all did, and with them the cars
procedure TLfsGamePlayer.Gone(const At: Int64; UCID: Byte);
begin
  EndStays(FStaying, At, UCID);
  if UCID = 255 then CarGone(At);
  if (UCID = 255) or (FStaying[UCID] = nil) then LogCleared(At, UCID)
  else if FStaying[UCID].FScreen >= 0 then LogCleared(At, FStaying[UCID].FScreen);
  if Assigned(FGuest) and (FGuest.Till <> StillHere) then FGuest := nil;
end;

// The car is off the track, 255: all are
procedure TLfsGamePlayer.CarGone(const At: Int64; PLID: Byte);
begin
  EndStays(FDriving, At, PLID);
  if PLID = 255 then FPlaces.Clear else FPlaces.Leave(PLID);
end;

// The one watched as they are there at FNow, a connection or a car; nil when they are not. Any name they have during that
// stay will do
function TLfsGamePlayer.WatchedIn(Stays: TObjectList): TLfsPlayerStay;
var
  i: Integer;
begin
  for i := 0 to Stays.Count - 1 do
    begin
      Result := TLfsPlayerStay(Stays[i]);
      if Result.IsHere(FNow) and (Result.Names.IndexOf(FWatched) >= 0) then exit;
    end;
  Result := nil;
end;

// By their connection, an AI driver by the car
function TLfsGamePlayer.Watching: TLfsPlayerStay;
begin
  Result := WatchedIn(FStays);
  if Result = nil then Result := WatchedIn(FCars);
end;

function TLfsGamePlayer.GetWatched: string;
var
  Stay: TLfsPlayerStay;
begin
  Stay := Watching;
  if Stay = nil then Result := FWatched else Result := Stay.NameAt(FNow);
end;

function TLfsGamePlayer.IsWatchedHere: boolean;
begin
  Result := Watching <> nil;
end;

procedure TLfsGamePlayer.LogButtons(const At: Int64; UCID: Byte; const Packet; Len: Integer);
var
  Head: TButtonHead;
begin
  Head.At := At;
  Head.Len := Len;
  Head.UCID := UCID;
  LfsReserve(FButtonLog, FButtonLogSize + SizeOf(Head) + Len, 65536);
  Move(Head, FButtonLog[FButtonLogSize], SizeOf(Head));
  Move(Packet, FButtonLog[FButtonLogSize + SizeOf(Head)], Len);
  Inc(FButtonLogSize, SizeOf(Head) + Len);
end;

// No button is on the screen of UCID any more, 255: of nobody
procedure TLfsGamePlayer.LogCleared(const At: Int64; UCID: Byte);
var
  Packet: IS_BFN;
begin
  FillChar(Packet, SizeOf(Packet), 0);
  Packet.Size := SizeOf(Packet) div 4;
  Packet._Type := ISP_BFN;
  Packet.SubT := BFN_CLEAR;
  Packet.UCID := UCID;
  LogButtons(At, UCID, Packet, SizeOf(Packet));
end;

// The buttons of the one watched at FNow: on from where they were, or from the beginning for another stay, and after a
// step back past the last change of them
procedure TLfsGamePlayer.ShowScreen;
var
  Stay: TLfsPlayerStay;
  Head: TButtonHead;
begin
  Stay := WatchedIn(FStays);
  if (Stay <> FScreenOf) or (FNow < FScreenSince) then
    begin
      FScreenOf := Stay;
      FScreenAt := 0;
      FScreenSince := 0;
      FScreen.Clear;
      Inc(FScreenChanges);
    end;
  while FScreenAt < FButtonLogSize do
    begin
      Move(FButtonLog[FScreenAt], Head, SizeOf(Head));
      if Head.At > FNow then break;
      if Assigned(Stay) and ((Head.UCID = Stay.FScreen) or (Head.UCID = 255)) then
        begin
          FScreen.Take(FButtonLog[FScreenAt + SizeOf(Head)], Head.Len);
          FScreenSince := Head.At;
          Inc(FScreenChanges);
        end;
      Inc(FScreenAt, SizeOf(Head) + Head.Len);
    end;
end;

procedure TLfsGamePlayer.SetWatched(const Value: string);
begin
  if (Value = Watched) or (FFileName = '') then exit;
  FWatched := Value;
  FLooking := false;
  ViewFound;
  BatchDone;
  ShowScreen;
  Tell(pcTime);
end;

procedure TLfsGamePlayer.GetDrivers(Names: TStrings);
var
  Stay: TLfsPlayerStay;
  i: Integer;
begin
  Names.Clear;
  for i := 0 to FStays.Count + FCars.Count - 1 do
    begin
      if i < FStays.Count then Stay := TLfsPlayerStay(FStays[i]) else Stay := TLfsPlayerStay(FCars[i - FStays.Count]);
      if i >= FStays.Count then
        if not Stay.AI then continue;
      if Stay.IsHere(FNow) and (Stay.NameAt(FNow) <> '') then Names.Add(Stay.NameAt(FNow));
    end;
end;

end.