unit LfsEmulator;

{$INCLUDE .\LfsDefines.inc}

// TLfsEmulator: a Live for Speed played inside the program, to try or test one without LFS. While it is Active, InSim,
// OutGauge and OutSim connect to it instead of LFS: no socket, no port. Their packets take the way of LFS's from there
// on, so everything above the connection is what runs with LFS.
// - Like LFS it answers the program's requests (its IS_ISI, the connections, the players, the state) and sends
//   contacts, object hits, hotlap violations and car updates only to a program whose Flags ask for them.
// - Its methods are what happens in LFS: a driver connects, joins, does a lap, clicks a button. Each gives the
//   program the packets LFS would; the message loop processes them, or Process at once.
// - A race start ends the car updates until the program asks for them again: LFS was seen to do so when they had been
//   asked for in its race setup screen, and gives no sign of it.
// - A program that asks for the join requests (ISF_REQ_JOIN) decides about every car that joins (AddPlayer).
// - What the program did is kept: the buttons it shows (Button), its messages and commands (Messages), the car
//   updates it asked for (CarUpdateInterval), the car and the camera viewed, where it put a car (Moved). Commands are
//   only kept: /spec moves nobody to the spectators.
// - It moves no car by itself: the program gives each update (CarUpdate), or its Drivers drive the cars. One the
//   program puts elsewhere (IS_JRR) is there from then on, with an update that tells it.

interface

uses
  Windows, SysUtils, Classes, Contnrs, Math, InSim, LfsTypes, LfsClock, LfsSocket, LfsInSim, LfsOutGauge, LfsOutSim,
  LfsRace, LfsAiCar,
  LfsUI;

type
  // A button the program shows, on the screen of a connection (255: of every one)
  TLfsEmulatorButton = class(TLfsButton)
  public
    constructor Create(ClickID, UCID: Byte);
  end;

  TLfsEmulatorIds = set of Byte;

  // What its Drivers are told of: Reset, the track, a race started, a car left
  TLfsEmulatorChange = (ecReset, ecTrack, ecRaceStart, ecPlayerLeft);

  TLfsEmulator = class;

  // Where the program put a car last (IS_JRR): metres, degrees as LfsEmulatorCar's
  TLfsEmulatorMove = record
    Done: boolean;
    X, Y, Heading: Double;
    Repaired: boolean;
  end;

  // Start lights the program switches (IS_OCO): the bulbs of each, -1 for LFS's own; the last one is the track's
  TLfsEmulatorLights = array[0..64] of SmallInt;

  // Allow false: the cars stand still for now (the program is paused)
  TLfsEmulatorMoveEvent = procedure(Sender: TObject; var Allow: boolean) of object;

  // A place of the lap, every FStep metres from the finish line on
  TLfsLapPoint = record
    X, Y: Double;
    DirX, DirY: Double;
    Left, Right: Double; // the road's edges, metres to the right of the place
    Speed: Double; // m/s it can be driven at, with the braking for what follows
    Node: Integer; // of the track's path
  end;

  TLfsDrivenCar = class
  private
    FPLID: Byte;
    FSkill: Byte;
    FRandom: Integer;
    FPace, FLapPace: Double; // parts of the lap's speed: its own, and in this lap
    FLane: Integer; // -1 the left half of the road, 1 the right
    FDistance: Double; // metres from the finish line at the start, below 0 before it
    FSpeed: Double; // m/s
    FLaps: Integer; // done
    FSplit: Integer; // passed in this lap
    FLapStart, FSplitStart: Cardinal; // the race time then, ms
    FBest: Cardinal;
    FFinished: Cardinal; // the race time at the finish, 0 before it
    FByHand: TLfsAiCar; // the car while the program's inputs drive it, nil while its driver does
    FRight: Double; // metres to the right of the road's middle, by hand
    FInfoEvery, FInfoTold: Double; // ms between what LFS tells of it (0: nothing), LfsClockTime it did last
    function Chance: Double;
  public
    destructor Destroy; override;
  end;

  // The drivers of a TLfsEmulator's cars (its Drivers). They follow the path of the track, each bend as fast as a road car
  // takes it, and everything that comes of it is told as LFS does: car updates with the race positions and blue flags,
  // splits, laps, the finish and the results.
  // - The path is LFS's own (data\smx\<track>.pth of the InSim's FindLfsFolder). Without one, or with OwnCircuit, they
  //   drive the built-in circuit (TLfsTrackPath.MakeCircuit).
  // - An AI car the program gives an input (IS_AIC) is driven by those from then on, by the rules of TLfsAiCar,
  //   until the next race start; LFS tells of it as often as the program asks.
  // - The cars know nothing of each other: every one keeps to its half of the road, through one before it there.
  //   They do not pit, refuel or make mistakes, and all are as fast as an XF GTI.
  // - The same Seed gives the same race, whatever the computer does meanwhile: they are moved in steps of their own time.
  //   TimesFaster lets that run ahead of the clock.
  TLfsEmulatorDrivers = class
  private
    FEmulator: TLfsEmulator;
    FTimer: TLfsTimer;
    FCars: TList; // of TLfsDrivenCar, in the order they joined
    FLap: array of TLfsLapPoint; // empty until it is needed
    FStep: Double; // metres between two of them
    FMarks: array of Double; // metres of the splits and, last, of the lap
    FOwnCircuit: boolean;
    FTimesFaster, FSeed: Integer;
    FTime: Double; // ms since the race's start, below 0 on the grid
    FRest: Double; // ms not driven yet, less than a step
    FMoved, FUpdated: Double; // LfsClockTime of the last move and car update
    FLaps, FMinutes: Integer; // of the race, 0: it does not end by them
    FTimed: boolean;
    FWon: boolean; // the first one is over the finish line: every other one finishes with its lap
    FOnMove: TLfsEmulatorMoveEvent;
    procedure SetOwnCircuit(const Value: boolean);
    procedure Happened(Change: TLfsEmulatorChange; PLID: Byte = 0);
    procedure Tick(Sender: TObject);
    function Car(Index: Integer): TLfsDrivenCar;
    function Find(PLID: Byte): TLfsDrivenCar;
    procedure Controlled(PLID: Byte; const Input: AIInputVal);
    procedure GiveBack(C: TLfsDrivenCar);
    procedure PlaceOf(C: TLfsDrivenCar; out X, Y, Heading: Double);
    procedure Line(C: TLfsDrivenCar; Behind: Double);
    procedure ToGrid;
    procedure NeedLap;
    function LapPoint(Distance: Double): TLfsLapPoint;
    procedure Move(C: TLfsDrivenCar; Seconds: Double);
    procedure MoveByHand(C: TLfsDrivenCar; Seconds: Double);
    function NearestPoint(X, Y: Double; First, Last: Integer): Integer;
    procedure Follow(C: TLfsDrivenCar; Point: Integer; X, Y: Double);
    function Place(PLID: Byte; const Move: TLfsEmulatorMove): boolean;
    procedure PassMarks(C: TLfsDrivenCar; Way, Seconds: Double);
    procedure Pass(C: TLfsDrivenCar; Time: Cardinal);
    procedure FinishRace(C: TLfsDrivenCar; Time: Cardinal);
    function Before(A, B: TLfsDrivenCar): boolean;
    function PositionOf(C: TLfsDrivenCar): Integer;
    function IsLapped(C: TLfsDrivenCar): boolean;
    procedure Update;
  public
    constructor Create(Emulator: TLfsEmulator);
    destructor Destroy; override;
    // The car PLID of the race has a driver from now on, from behind the finish line. Skill as LFS's AI drivers have:
    // 1 to 5, the best
    procedure Drive(PLID: Byte; Skill: Byte = 5);
    // It has none any more, and no car update tells of it
    procedure Leave(PLID: Byte);
    // An AI driver of this computer (connection 0) joins and drives: its PLID, 0 when there is no place or the program
    // keeps it out
    function AddDriver(Skill: Byte = 5): Byte;
    // Nobody drives, and no race runs
    procedure Clear;
    // Drives on for so many ms of their own time at once
    procedure Advance(Ms: Integer);
    // Metres of a lap
    function LapLength: Double;
    // The built-in circuit on every track
    property OwnCircuit: boolean read FOwnCircuit write SetOwnCircuit;
    // How much faster than the clock their time runs
    property TimesFaster: Integer read FTimesFaster write FTimesFaster;
    // What the small differences between the drivers and between their laps come from
    property Seed: Integer read FSeed write FSeed;
    property OnMove: TLfsEmulatorMoveEvent read FOnMove write FOnMove;
  end;

  TLfsEmulator = class(TLfsPeer)
  private
    FActive: boolean;
    FInSim: TLfsInSim;
    FOutGauge: TLfsOutGauge;
    FOutSim: TLfsOutSim;
    FAiInputs: array[Byte] of array[Byte] of Integer; // the Value of each input (CS_x) of a car + 1, 0: none given
    FIsiFlags: Word; // of the program's IS_ISI
    FPrefix: AnsiChar;
    FInterval: Integer;
    FTrack: string;
    FRaceLaps, FQualMins: Byte;
    FLfsVersion: string;
    FConnected: TLfsEmulatorIds; // the UCIDs in FConnections
    FConnections: array[Byte] of IS_NCN;
    FLanguages: array[Byte] of Integer; // of the connections, -1: LFS does not tell it
    FJoined: TLfsEmulatorIds; // the PLIDs in FPlayers
    FPlayers: array[Byte] of IS_NPL;
    FWaiting: IS_NPL; // the car the program was asked about (PLID 0: none)
    FLast: array[Byte] of CompCar; // the last update of each car
    FMoves: array[Byte] of TLfsEmulatorMove;
    FViewed: Byte; // the PLID of the car viewed, 0 for none
    FCamera: Byte; // VIEW_x
    FFreeCamera: IS_CPP; // while its Flags have ISS_SHIFTU
    FLights: TLfsEmulatorLights;
    FObjects: array of ObjectInfo; // of the layout
    FButtons: TObjectList;
    FMessages: TStringList;
    FDrivers: TLfsEmulatorDrivers;
    procedure SetActive(const Value: boolean);
    procedure SetInSim(const Value: TLfsInSim);
    procedure SetOutGauge(const Value: TLfsOutGauge);
    procedure SetOutSim(const Value: TLfsOutSim);
    procedure AiControlled(const Packet: IS_AIC; Len: Integer);
    procedure CameraSet(PLID, InGameCam: Byte);
    procedure LightsSet(const Packet: IS_OCO);
    procedure ObjectsSet(const Packet: IS_AXM);
    function GetObject(Index: Integer): ObjectInfo;
    procedure JoinAnswered(const Packet: IS_JRR);
    procedure CarMoved(const Packet: IS_JRR);
    procedure PlayerIn(Player: IS_NPL; InRace: boolean);
    procedure SetTrack(const Value: string);
    procedure Attach(Socket: TLfsSocket; Attached: boolean);
    procedure SendVersion(ReqI: Byte);
    procedure SendState(ReqI: Byte);
    procedure SendServer(ReqI: Byte);
    procedure SendLanguage(UCID, ReqI: Byte);
    procedure SendTiny(SubT, ReqI: Byte);
    procedure Sent(const Packet; Len: Integer);
    procedure Requested(SubT, ReqI: Byte);
    procedure ButtonShown(const Packet: IS_BTN; const Text: AnsiString);
    procedure RemoveButtons(UCID, First, Last: Byte);
    function Shown(UCID: Byte; ClickID: Integer): TLfsEmulatorButton;
    function NeedButton(ClickID: Integer; UCID: Byte): TLfsEmulatorButton;
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    procedure Received(Socket: TLfsSocket; const Data; Len: Integer); override;
  public
    function BuiltInCircuit: boolean; override;
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    // LFS as just started: nobody connected, no buttons, no messages. Not while the program is connected.
    procedure Reset;
    // LFS closes: the program loses its connection
    procedure Close;
    // The packets given so far processed at once, and what they bring, instead of by the message loop
    procedure Process;
    // Any packet of LFS's (a record of InSim.pas), its header set here
    procedure Send(PacketType: Byte; var Packet; Size: Integer);

    // Remote: another computer's (for a guest every connection but this computer's and the host's 0). Connection 0
    // begins the server: remote, LFS is a guest of it, else its host. Language: of their LFS, one of LfsLanguages, which
    // LFS tells a host only.
    procedure AddConnection(UCID: Byte; const UserName, PlayerName: string; Remote: boolean = false;
      Admin: boolean = false; const Language: string = '');
    procedure RemoveConnection(UCID: Byte);
    // A connection becomes an admin of the server, or no longer is one: like LFS it tells it only when asked for the
    // connections
    procedure SetAdmin(UCID: Byte; Admin: boolean);
    // A connection has another player name now, and its car
    procedure Rename(UCID: Byte; const PlayerName: string);
    // InRace: a car in the race already (as LFS answers a request for the players), not one joining now. One that
    // joins is in the race only when the program lets it in, if it asked to be asked
    procedure AddPlayer(PLID, UCID: Byte; const PlayerName: string; const Car: string = 'XFG'; InRace: boolean = false;
      AI: boolean = false); overload;
    // ... with all LFS tells of it: PLID, UCID, CName, Tyres ...
    procedure AddPlayer(Player: IS_NPL; InRace: boolean = false); overload;
    procedure RemovePlayer(PLID: Byte);
    // RaceLaps as LFS packs it (LfsRaceLaps; 0 for qualifying and practice, 255 no lap timing)
    procedure StartRace(RaceLaps: Byte = 5; QualMins: Byte = 0);
    procedure EndRace;
    // Times in ms; Fuel in %, below 0: LFS does not show it
    procedure Lap(PLID: Byte; LapTime, TotalTime: Cardinal; LapsDone: Word; Fuel: Double = -1);
    procedure Split(PLID, Number: Byte; SplitTime, TotalTime: Cardinal; Fuel: Double = -1);
    // Tyres: TYRE_x of rear left and right, front left and right (NOT_CHANGED)
    procedure Pit(PLID: Byte; LapsDone: Word; Stops: Byte; FuelAdded: Double; const Tyres: array of Byte);
    procedure PitEnd(PLID: Byte; StopTime: Cardinal);
    procedure PitLane(PLID, Fact: Byte);
    procedure Penalty(PLID, OldPenalty, NewPenalty, Reason: Byte);
    procedure Finish(PLID: Byte; RaceTime, BestLap: Cardinal; LapsDone: Word; Stops: Byte = 0);
    // Position from 1, 0: not in the table; PLID 0: a driver who has left
    procedure RaceResult(PLID: Byte; const PlayerName, Car: string; Position: Byte; RaceTime, BestLap: Cardinal;
      LapsDone: Word; PenaltySeconds: Word = 0; Disqualified: boolean = false);
    // Two cars touch. Approach: how fast each moved toward the other (m/s, below 0: away)
    procedure Contact(PLID1, PLID2: Byte; ClosingSpeed, Approach1, Approach2: Double);
    procedure ObjectHit(PLID: Byte; ClosingSpeed: Double; X: Double = 0; Y: Double = 0);
    // Kind: IS_HLV's HLVC; Speed in m/s as onHotlapViolation has it; X, Y in metres
    procedure HotlapViolation(PLID, Kind, Speed: Byte; X: Double = 0; Y: Double = 0);
    procedure CarReset(PLID: Byte);
    // One car update of every car of Cars (LfsEmulatorCar makes one)
    procedure CarUpdate(const Cars: array of CompCar);
    // The car viewed from now on, 0: this computer's driver's
    procedure View(PLID: Byte);
    // The dashboard of the viewed car, to OutGauge
    procedure Gauges(const Packet: OutGaugePack);
    // The physics of the viewed car, to OutSim
    procedure Physics(const Data: TLfsOutSimData);
    // LFS tells of an AI car (IS_AII); a player sends a setup (IS_SET), told to a program whose Flags ask for it
    procedure AiInfo(Packet: IS_AII);
    procedure Setup(Packet: IS_SET);

    // A line typed in LFS: '/i name params', one starting with the program's Prefix, or a chat line
    procedure TypeLine(const Text: string; UCID: Byte = 0);
    // A click on a button the program shows (CFlags: ISB_LMB ...), a text typed into one; an exception when it shows
    // no such button
    procedure Click(ClickID: Integer; CFlags: Byte = ISB_LMB; UCID: Byte = 0);
    procedure TypeIn(ClickID: Integer; const Text: string; UCID: Byte = 0);

    // The player name of a connection, '' for one there is not
    function PlayerName(UCID: Byte): string;
    // The car PLID is in the race; its driver's name and its code ('XFG'), '' for one that is not
    function InRace(PLID: Byte): boolean;
    function DriverName(PLID: Byte): string;
    function CarName(PLID: Byte): string;
    // The button ClickID on the screen of UCID, nil when the program shows none. An Integer, here and below: a number
    // past those of buttons is no button, not the one it is as a Byte
    function Button(ClickID: Integer; UCID: Byte = 0): TLfsEmulatorButton;
    // The value the program gave an AI car's input last (IS_AIC, CS_x), -1 for none
    function AiInput(PLID, Input: Byte): Integer;
    // Where the program put the car PLID last
    function Moved(PLID: Byte): TLfsEmulatorMove;
    // The car viewed (0: none) and the camera (VIEW_x)
    property Viewed: Byte read FViewed;
    property Camera: Byte read FCamera;
    // The bulbs of start lights, as IS_OCO's Data has them, -1 while LFS switches them: a layout's by their number, the
    // track's without one (-1)
    function Lights(Number: Integer = -1): Integer;
    // The objects the program put into the layout, oldest first
    function ObjectCount: Integer;
    property Objects[Index: Integer]: ObjectInfo read GetObject;
    // The program put the camera somewhere itself (IS_CPP with ISS_SHIFTU): how
    function IsFreeCamera(out Packet: IS_CPP): boolean;
    // The buttons on the screens (TLfsEmulatorButton)
    property Buttons: TObjectList read FButtons;
    // What the program sent, oldest first: a message as its text ('3: text' for one to the connection 3), a command
    // as typed ('/spec me')
    property Messages: TStringList read FMessages;
    // ms between the car updates, as the program asked last
    property CarUpdateInterval: Integer read FInterval;
    // The length of the race started last, as LFS packs it (StartRace)
    property RaceLaps: Byte read FRaceLaps;
    // The version it says it is, 0.8B at first: for what a program does with an older one
    property LfsVersion: string read FLfsVersion write FLfsVersion;
    // AI drivers for its cars
    property Drivers: TLfsEmulatorDrivers read FDrivers;
  published
    // While it is on, InSim, OutGauge and OutSim connect here instead of to LFS. Changing it disconnects them.
    property Active: boolean read FActive write SetActive default false;
    property InSim: TLfsInSim read FInSim write SetInSim;
    property OutGauge: TLfsOutGauge read FOutGauge write SetOutGauge;
    property OutSim: TLfsOutSim read FOutSim write SetOutSim;
    // The track LFS is on; while the program is connected it is told of a change
    property Track: string read FTrack write SetTrack;
  end;

// A car of CarUpdate: X, Y in metres, Speed in km/h, Heading (where it points) and Direction (where it moves) in
// degrees, 0 = north, anticlockwise; Info: LFS's flags of it (CCI_BLUE ...)
function LfsEmulatorCar(PLID: Byte; X, Y, Speed: Double; Heading: Double = 0; Direction: Double = 0; Lap: Word = 1;
  Position: Byte = 0; Node: Word = 0; Info: Byte = 0): CompCar;

implementation

uses
  LfsTrack;

const
  ServerName = 'LFS Emulator';

// Fuel in % as a byte of LFS's, Units a percent; 255: not shown
function FuelByte(Percent: Double; Units: Integer): Byte;
begin
  if Percent < 0 then Result := 255 else Result := Round(Percent * Units);
end;

// Metres as in CarContact, CarContOBJ and the object packets
function ContactPlace(Metres: Double): SmallInt;
begin
  Result := Round(Metres * 16);
end;

function LfsEmulatorCar(PLID: Byte; X, Y, Speed, Heading, Direction: Double; Lap: Word; Position: Byte;
  Node: Word; Info: Byte): CompCar;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result.PLID := PLID;
  Result.X := Round(X * 65536);
  Result.Y := Round(Y * 65536);
  Result.Speed := Round(Speed * 32768 / 360);
  Result.Heading := LfsDegreesHeading(Heading);
  Result.Direction := LfsDegreesHeading(Direction);
  Result.Lap := Lap;
  Result.Position := Position;
  Result.Node := Node;
  Result.Info := Info;
end;

{ TLfsEmulatorButton }

constructor TLfsEmulatorButton.Create(ClickID, UCID: Byte);
begin
  inherited Create(false);
  Self.ClickID := ClickID;
  FUCID := UCID;
end;

{ TLfsEmulator }

constructor TLfsEmulator.Create(AOwner: TComponent);
begin
  inherited;
  FButtons := TObjectList.Create;
  FMessages := TStringList.Create;
  FDrivers := TLfsEmulatorDrivers.Create(Self);
  FTrack := 'BL1';
  FLfsVersion := '0.8B';
  FCamera := VIEW_DRIVER;
  FillChar(FLights, SizeOf(FLights), $FF);
end;

destructor TLfsEmulator.Destroy;
begin
  InSim := nil;
  OutGauge := nil;
  OutSim := nil;
  FDrivers.Free;
  FButtons.Free;
  FMessages.Free;
  inherited;
end;

procedure TLfsEmulator.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if Operation <> opRemove then exit;
  if AComponent = FInSim then FInSim := nil;
  if AComponent = FOutGauge then FOutGauge := nil;
  if AComponent = FOutSim then FOutSim := nil;
end;

function TLfsEmulator.InRace(PLID: Byte): boolean;
begin
  Result := PLID in FJoined;
end;

function TLfsEmulator.DriverName(PLID: Byte): string;
begin
  if InRace(PLID) then Result := LfsStr(FPlayers[PLID].PName) else Result := '';
end;

function TLfsEmulator.CarName(PLID: Byte): string;
begin
  if InRace(PLID) then Result := LfsCarName(FPlayers[PLID].CName) else Result := '';
end;

procedure TLfsEmulator.Attach(Socket: TLfsSocket; Attached: boolean);
begin
  if (Socket = nil) or (csDesigning in ComponentState) then exit;
  if Attached then
    Socket.Peer := Self
  else if Socket.Peer = Self then
    Socket.Peer := nil;
  // The socket's link to this one and this one's to it share their notification: the end of one ended it for both
  Socket.FreeNotification(Self);
end;

procedure TLfsEmulator.SetActive(const Value: boolean);
begin
  FActive := Value;
  Attach(FInSim, FActive);
  Attach(FOutGauge, FActive);
  Attach(FOutSim, FActive);
end;

procedure TLfsEmulator.SetInSim(const Value: TLfsInSim);
begin
  if Value = FInSim then exit;
  Attach(FInSim, false);
  LfsRelink(Self, TComponent(FInSim), Value);
  Attach(FInSim, FActive);
end;

procedure TLfsEmulator.SetOutGauge(const Value: TLfsOutGauge);
begin
  if Value = FOutGauge then exit;
  Attach(FOutGauge, false);
  LfsRelink(Self, TComponent(FOutGauge), Value);
  Attach(FOutGauge, FActive);
end;

procedure TLfsEmulator.SetOutSim(const Value: TLfsOutSim);
begin
  if Value = FOutSim then exit;
  Attach(FOutSim, false);
  LfsRelink(Self, TComponent(FOutSim), Value);
  Attach(FOutSim, FActive);
end;

function TLfsEmulator.BuiltInCircuit: boolean;
begin
  Result := FDrivers.OwnCircuit;
end;

procedure TLfsEmulator.SetTrack(const Value: string);
begin
  if Value = FTrack then exit;
  FTrack := Value;
  SendState(0);
  FDrivers.Happened(ecTrack);
end;

procedure TLfsEmulator.Reset;
begin
  FConnected := [];
  FJoined := [];
  FWaiting.PLID := 0;
  FillChar(FLast, SizeOf(FLast), 0);
  FillChar(FMoves, SizeOf(FMoves), 0);
  FViewed := 0;
  FCamera := VIEW_DRIVER;
  FFreeCamera.Flags := 0;
  FillChar(FLights, SizeOf(FLights), $FF);
  FObjects := nil;
  FRaceLaps := 0;
  FQualMins := 0;
  FInterval := 0;
  FillChar(FAiInputs, SizeOf(FAiInputs), 0);
  RemoveButtons(255, 0, 255);
  FMessages.Clear;
  FDrivers.Happened(ecReset);
end;

procedure TLfsEmulator.Close;
var
  Nothing: Byte;
begin
  Nothing := 0;
  if Assigned(FInSim) then Deliver(FInSim, Nothing, -1);
end;

procedure TLfsEmulator.Process;
begin
  if Assigned(FInSim) then Flush(FInSim);
  if Assigned(FOutGauge) then Flush(FOutGauge);
  if Assigned(FOutSim) then Flush(FOutSim);
end;

procedure TLfsEmulator.Send(PacketType: Byte; var Packet; Size: Integer);
begin
  if FInSim = nil then exit;
  FInSim.SetHeader(PacketType, Packet, Size);
  Deliver(FInSim, Packet, Size);
end;

{ What the program sends }

// A text may be sent short of its record's size: zeros after it
procedure TLfsEmulator.Received(Socket: TLfsSocket; const Data; Len: Integer);
var
  Packet: array[0..1023] of Byte;
begin
  if (Socket <> FInSim) or (Len > SizeOf(Packet)) then exit;
  FillChar(Packet, SizeOf(Packet), 0);
  Move(Data, Packet, Len);
  Sent(Packet, Len);
end;

procedure TLfsEmulator.Sent(const Packet; Len: Integer);
var
  Text: AnsiString;
begin
  case TLfsBuffer(Packet)[1] of
    ISP_ISI:
      with IS_ISI(Packet) do
        begin
          FIsiFlags := Flags;
          FPrefix := AnsiChar(Prefix);
          FInterval := Interval;
          RemoveButtons(255, 0, 255);
          if ReqI <> 0 then SendVersion(ReqI);
        end;
    ISP_TINY: Requested(IS_TINY(Packet).SubT, IS_TINY(Packet).ReqI);
    ISP_SMALL: if IS_SMALL(Packet).SubT = SMALL_NLI then FInterval := IS_SMALL(Packet).UVal;
    ISP_AIC: AiControlled(IS_AIC(Packet), Len);
    ISP_OCO: LightsSet(IS_OCO(Packet));
    ISP_AXM: ObjectsSet(IS_AXM(Packet));
    ISP_SCC: CameraSet(IS_SCC(Packet).ViewPLID, IS_SCC(Packet).InGameCam);
    ISP_CPP:
      begin
        FFreeCamera := IS_CPP(Packet);
        CameraSet(IS_CPP(Packet).ViewPLID, IS_CPP(Packet).InGameCam);
      end;
    ISP_JRR: if IS_JRR(Packet).PLID = 0 then JoinAnswered(IS_JRR(Packet)) else CarMoved(IS_JRR(Packet));
    ISP_MST: FMessages.Add(LfsStr(IS_MST(Packet).Msg));
    ISP_MSX: FMessages.Add(LfsStr(IS_MSX(Packet).Msg));
    ISP_MSL: FMessages.Add(LfsStr(IS_MSL(Packet).Msg));
    ISP_MTC: FMessages.Add(Format('%d: %s', [IS_MTC(Packet).UCID, LfsStr(IS_MTC(Packet).Msg)]));
    ISP_BFN:
      with IS_BFN(Packet) do
        case SubT of
          BFN_DEL_BTN: RemoveButtons(UCID, ClickID, Max(ClickID, ClickMax));
          BFN_CLEAR: RemoveButtons(UCID, 0, 255);
        end;
    ISP_BTN:
      begin
        SetString(Text, PAnsiChar(@TLfsBuffer(Packet)[SizeOf(IS_BTN)]), Len - SizeOf(IS_BTN));
        ButtonShown(IS_BTN(Packet), Text);
      end;
  end;
end;
// An IS_TINY: LFS answers a request with its ReqI, and none without one
procedure TLfsEmulator.Requested(SubT, ReqI: Byte);
var
  i: Integer;
  Conn: IS_NCN;
  Player: IS_NPL;
begin
  if SubT = TINY_CLOSE then
    begin
      RemoveButtons(255, 0, 255);
      FIsiFlags := 0;
    end;
  if ReqI = 0 then exit;
  case SubT of
    TINY_VER: SendVersion(ReqI);
    TINY_PING: SendTiny(TINY_REPLY, ReqI);
    TINY_SST: SendState(ReqI);
    TINY_ISM: if 0 in FConnected then SendServer(ReqI);
    TINY_NCN:
      for i := 0 to 255 do
        if i in FConnected then
          begin
            Conn := FConnections[i];
            Conn.ReqI := ReqI;
            Send(ISP_NCN, Conn, SizeOf(Conn));
          end;
    TINY_NCI:
      if not (0 in FConnected) or (FConnections[0].Flags and NCN_REMOTE <> 0) then
        FMessages.Add('TINY_NCI only on multiplayer hosts') // LFS's own words, on its screen
      else
        for i := 0 to 255 do
          if i in FConnected then SendLanguage(i, ReqI);
    TINY_NPL:
      for i := 0 to 255 do
        if i in FJoined then
          begin
            Player := FPlayers[i];
            Player.ReqI := ReqI;
            Send(ISP_NPL, Player, SizeOf(Player));
          end;
  end;
end;

procedure TLfsEmulator.SendVersion(ReqI: Byte);
var
  P: IS_VER;
begin
  FillChar(P, SizeOf(P), 0);
  P.ReqI := ReqI;
  LfsSetStr(P.Version, FLfsVersion);
  LfsSetStr(P.Product, 'S3');
  P.InSimVer := INSIM_VERSION;
  Send(ISP_VER, P, SizeOf(P));
end;

procedure TLfsEmulator.SendTiny(SubT, ReqI: Byte);
var
  P: IS_TINY;
begin
  FillChar(P, SizeOf(P), 0);
  P.SubT := SubT;
  P.ReqI := ReqI;
  Send(ISP_TINY, P, SizeOf(P));
end;

function CountOf(const Ids: TLfsEmulatorIds): Integer;
var
  i: Integer;
begin
  Result := 0;
  for i := 0 to 255 do
    if i in Ids then Inc(Result);
end;

procedure TLfsEmulator.SendState(ReqI: Byte);
var
  P: IS_STA;
begin
  FillChar(P, SizeOf(P), 0);
  P.ReqI := ReqI;
  P.ReplaySpeed := 1;
  P.Flags := ISS_GAME;
  P.InGameCam := FCamera;
  P.ViewPLID := FViewed;
  P.NumP := CountOf(FJoined);
  P.NumConns := CountOf(FConnected);
  P.RaceInProg := 1;
  P.QualMins := FQualMins;
  P.RaceLaps := FRaceLaps;
  P.ServerStatus := 1;
  LfsSetStr(P.Track, FTrack);
  Send(ISP_STA, P, SizeOf(P));
end;

// The server: hosted by this LFS, or by another computer's, whose guest it is
procedure TLfsEmulator.SendServer(ReqI: Byte);
var
  P: IS_ISM;
begin
  FillChar(P, SizeOf(P), 0);
  P.ReqI := ReqI;
  P.Host := Ord(FConnections[0].Flags and NCN_REMOTE = 0);
  LfsSetStr(P.HName, ServerName);
  Send(ISP_ISM, P, SizeOf(P));
end;

function TLfsEmulator.PlayerName(UCID: Byte): string;
begin
  if UCID in FConnected then Result := LfsStr(FConnections[UCID].PName) else Result := '';
end;

// The button of UCID's own or of every connection's (255)
function TLfsEmulator.Button(ClickID: Integer; UCID: Byte): TLfsEmulatorButton;
begin
  Result := Shown(UCID, ClickID);
  if (Result = nil) and (UCID <> 255) then Result := Shown(255, ClickID);
end;

function TLfsEmulator.NeedButton(ClickID: Integer; UCID: Byte): TLfsEmulatorButton;
begin
  Result := Button(ClickID, UCID);
  if Result = nil then raise Exception.CreateFmt('Button %d is not shown', [ClickID]);
end;

function TLfsEmulator.Shown(UCID: Byte; ClickID: Integer): TLfsEmulatorButton;
var
  i: Integer;
begin
  for i := 0 to FButtons.Count - 1 do
    begin
      Result := TLfsEmulatorButton(FButtons[i]);
      if (Result.UCID = UCID) and (Result.ClickID = ClickID) then exit;
    end;
  Result := nil;
end;

// Text: a type-in caption may come first (a zero, the caption, a zero). Without a size only the text of a button shown
// changes.
procedure TLfsEmulator.ButtonShown(const Packet: IS_BTN; const Text: AnsiString);
var
  B: TLfsEmulatorButton;
  Start: Integer;
  Caption: string;
begin
  Start := 1;
  Caption := '';
  if (Text <> '') and (Text[1] = #0) then
    begin
      Caption := LfsFromBytes(AnsiString(PAnsiChar(@Text[2])));
      Start := 2 + StrLen(PAnsiChar(@Text[2])) + 1;
    end;
  B := Shown(Packet.UCID, Packet.ClickID);
  if (B = nil) or (Packet.W <> 0) or (Packet.H <> 0) then
    begin
      if B = nil then
        begin
          B := TLfsEmulatorButton.Create(Packet.ClickID, Packet.UCID);
          FButtons.Add(B);
        end;
      B.Style := Packet.BStyle;
      B.TypeIn := Packet.TypeIn;
      B.Left := Packet.L;
      B.Top := Packet.T;
      B.Width := Packet.W;
      B.Height := Packet.H;
    end;
  B.Caption := Caption;
  B.ReqI := Packet.ReqI;
  if Start <= Length(Text) then
    B.Text := LfsFromBytes(AnsiString(PAnsiChar(@Text[Start])))
  else
    B.Text := '';
end;

procedure TLfsEmulator.RemoveButtons(UCID, First, Last: Byte);
var
  B: TLfsEmulatorButton;
  i: Integer;
begin
  for i := FButtons.Count - 1 downto 0 do
    begin
      B := TLfsEmulatorButton(FButtons[i]);
      if B.BelongsTo(UCID) and (B.ClickID >= First) and (B.ClickID <= Last) then FButtons.Delete(i);
    end;
end;

{ What happens in LFS }

// IS_NCI, as LFS sends it to the host of a server
procedure TLfsEmulator.SendLanguage(UCID, ReqI: Byte);
var
  P: IS_NCI;
begin
  if (FLanguages[UCID] < 0) or (FConnections[0].Flags and NCN_REMOTE <> 0) then exit;
  FillChar(P, SizeOf(P), 0);
  P.ReqI := ReqI;
  P.UCID := UCID;
  P.Language := FLanguages[UCID];
  Send(ISP_NCI, P, SizeOf(P));
end;

procedure TLfsEmulator.AddConnection(UCID: Byte; const UserName, PlayerName: string; Remote, Admin: boolean;
  const Language: string);
var
  P: IS_NCN;
begin
  FLanguages[UCID] := LfsLanguageOf(Language);
  if (Language <> '') and (FLanguages[UCID] < 0) then
    raise Exception.CreateFmt('LFS has no language "%s": "en", "de", "el"...', [Language]);
  FillChar(P, SizeOf(P), 0);
  Include(FConnected, UCID);
  P.UCID := UCID;
  LfsSetStr(P.UName, UserName);
  LfsSetStr(P.PName, PlayerName);
  P.Admin := Ord(Admin);
  P.Total := CountOf(FConnected);
  if Remote then P.Flags := NCN_REMOTE;
  FConnections[UCID] := P;
  if UCID = 0 then SendServer(0);
  Send(ISP_NCN, P, SizeOf(P));
  SendLanguage(UCID, 0);
end;

procedure TLfsEmulator.SetAdmin(UCID: Byte; Admin: boolean);
begin
  FConnections[UCID].Admin := Ord(Admin);
end;

procedure TLfsEmulator.Rename(UCID: Byte; const PlayerName: string);
var
  P: IS_CPR;
  i: Integer;
begin
  for i := 0 to High(FPlayers) do
    if InRace(i) and (FPlayers[i].UCID = UCID) and (FPlayers[i].PType and PTYPE_AI = 0) then
      LfsSetStr(FPlayers[i].PName, PlayerName);
  LfsSetStr(FConnections[UCID].PName, PlayerName);
  FillChar(P, SizeOf(P), 0);
  P.UCID := UCID;
  LfsSetStr(P.PName, PlayerName);
  Send(ISP_CPR, P, SizeOf(P));
end;

procedure TLfsEmulator.RemoveConnection(UCID: Byte);
var
  P: IS_CNL;
begin
  FillChar(P, SizeOf(P), 0);
  Exclude(FConnected, UCID);
  RemoveButtons(UCID, 0, 255);
  P.UCID := UCID;
  P.Total := CountOf(FConnected);
  Send(ISP_CNL, P, SizeOf(P));
end;

procedure TLfsEmulator.AddPlayer(PLID, UCID: Byte; const PlayerName, Car: string; InRace, AI: boolean);
var
  P: IS_NPL;
begin
  FillChar(P, SizeOf(P), 0);
  P.PLID := PLID;
  P.UCID := UCID;
  if AI then P.PType := PTYPE_AI;
  LfsSetStr(P.PName, PlayerName);
  LfsSetCarName(P.CName, Car);
  P.Fuel := 255;
  AddPlayer(P, InRace);
end;

// As LFS, with ISF_REQ_JOIN: a packet with NumP 0 and the PLID to be asks, and the car is in when the answer lets it.
// LFS lets in one it got no answer for after 3 s, here at once
procedure TLfsEmulator.AddPlayer(Player: IS_NPL; InRace: boolean);
var
  Request: IS_NPL;
begin
  if InRace or (FIsiFlags and ISF_REQ_JOIN = 0) then
    begin
      PlayerIn(Player, InRace);
      exit;
    end;
  FWaiting := Player;
  Request := Player;
  Request.NumP := 0;
  Send(ISP_NPL, Request, SizeOf(Request));
  Process;
  if FWaiting.PLID = 0 then exit;
  FWaiting.PLID := 0;
  PlayerIn(Player, false);
end;

procedure TLfsEmulator.JoinAnswered(const Packet: IS_JRR);
var
  Player: IS_NPL;
begin
  if (FWaiting.PLID = 0) or (FWaiting.UCID <> Packet.UCID) then exit;
  Player := FWaiting;
  FWaiting.PLID := 0;
  if Packet.JRRAction = JRR_SPAWN then PlayerIn(Player, false);
end;

procedure TLfsEmulator.PlayerIn(Player: IS_NPL; InRace: boolean);
begin
  Include(FJoined, Player.PLID);
  Player.NumP := CountOf(FJoined);
  FPlayers[Player.PLID] := Player;
  Player.ReqI := Ord(InRace);
  Send(ISP_NPL, Player, SizeOf(Player));
end;

procedure TLfsEmulator.RemovePlayer(PLID: Byte);
var
  P: IS_PLL;
begin
  FillChar(P, SizeOf(P), 0);
  Exclude(FJoined, PLID);
  // Nothing of it for the next car with its PLID
  FillChar(FLast[PLID], SizeOf(FLast[PLID]), 0);
  FillChar(FMoves[PLID], SizeOf(FMoves[PLID]), 0);
  P.PLID := PLID;
  Send(ISP_PLL, P, SizeOf(P));
  if PLID = FViewed then View(0);
  FDrivers.Happened(ecPlayerLeft, PLID);
end;

procedure TLfsEmulator.StartRace(RaceLaps, QualMins: Byte);
var
  P: IS_RST;
begin
  FillChar(P, SizeOf(P), 0);
  FRaceLaps := RaceLaps;
  FQualMins := QualMins;
  P.RaceLaps := RaceLaps;
  P.QualMins := QualMins;
  P.NumP := CountOf(FJoined);
  LfsSetStr(P.Track, FTrack);
  FInterval := 0;
  FillChar(FLast, SizeOf(FLast), 0);
  Send(ISP_RST, P, SizeOf(P));
  FDrivers.Happened(ecRaceStart);
end;

procedure TLfsEmulator.EndRace;
begin
  SendTiny(TINY_REN, 0);
end;

procedure TLfsEmulator.Lap(PLID: Byte; LapTime, TotalTime: Cardinal; LapsDone: Word; Fuel: Double);
var
  P: IS_LAP;
begin
  FillChar(P, SizeOf(P), 0);
  P.PLID := PLID;
  P.LTime := LapTime;
  P.ETime := TotalTime;
  P.LapsDone := LapsDone;
  P.Fuel200 := FuelByte(Fuel, 2);
  Send(ISP_LAP, P, SizeOf(P));
end;

procedure TLfsEmulator.Split(PLID, Number: Byte; SplitTime, TotalTime: Cardinal; Fuel: Double);
var
  P: IS_SPX;
begin
  FillChar(P, SizeOf(P), 0);
  P.PLID := PLID;
  P.Split := Number;
  P.STime := SplitTime;
  P.ETime := TotalTime;
  P.Fuel200 := FuelByte(Fuel, 2);
  Send(ISP_SPX, P, SizeOf(P));
end;

procedure TLfsEmulator.Pit(PLID: Byte; LapsDone: Word; Stops: Byte; FuelAdded: Double; const Tyres: array of Byte);
var
  P: IS_PIT;
  i: Integer;
begin
  FillChar(P, SizeOf(P), 0);
  P.PLID := PLID;
  P.LapsDone := LapsDone;
  P.NumStops := Stops;
  P.FuelAdd := FuelByte(FuelAdded, 1);
  for i := 0 to High(P.Tyres) do
    if i <= High(Tyres) then P.Tyres[i] := Tyres[i] else P.Tyres[i] := NOT_CHANGED;
  Send(ISP_PIT, P, SizeOf(P));
end;

procedure TLfsEmulator.PitEnd(PLID: Byte; StopTime: Cardinal);
var
  P: IS_PSF;
begin
  FillChar(P, SizeOf(P), 0);
  P.PLID := PLID;
  P.STime := StopTime;
  Send(ISP_PSF, P, SizeOf(P));
end;

procedure TLfsEmulator.PitLane(PLID, Fact: Byte);
var
  P: IS_PLA;
begin
  FillChar(P, SizeOf(P), 0);
  P.PLID := PLID;
  P.Fact := Fact;
  Send(ISP_PLA, P, SizeOf(P));
end;

procedure TLfsEmulator.Penalty(PLID, OldPenalty, NewPenalty, Reason: Byte);
var
  P: IS_PEN;
begin
  FillChar(P, SizeOf(P), 0);
  P.PLID := PLID;
  P.OldPen := OldPenalty;
  P.NewPen := NewPenalty;
  P.Reason := Reason;
  Send(ISP_PEN, P, SizeOf(P));
end;

procedure TLfsEmulator.Finish(PLID: Byte; RaceTime, BestLap: Cardinal; LapsDone: Word; Stops: Byte);
var
  P: IS_FIN;
begin
  FillChar(P, SizeOf(P), 0);
  P.PLID := PLID;
  P.TTime := RaceTime;
  P.BTime := BestLap;
  P.LapsDone := LapsDone;
  P.NumStops := Stops;
  Send(ISP_FIN, P, SizeOf(P));
end;

procedure TLfsEmulator.RaceResult(PLID: Byte; const PlayerName, Car: string; Position: Byte; RaceTime,
  BestLap: Cardinal;
  LapsDone: Word; PenaltySeconds: Word; Disqualified: boolean);
var
  P: IS_RES;
begin
  FillChar(P, SizeOf(P), 0);
  P.PLID := PLID;
  LfsSetStr(P.PName, PlayerName);
  LfsSetCarName(P.CName, Car);
  P.TTime := RaceTime;
  P.BTime := BestLap;
  P.LapsDone := LapsDone;
  P.PSeconds := PenaltySeconds;
  if Disqualified then P.Confirm := CONF_DISQ else P.Confirm := CONF_CONFIRMED;
  if Position = 0 then P.ResultNum := 255 else P.ResultNum := Position - 1;
  P.NumRes := 1;
  Send(ISP_RES, P, SizeOf(P));
end;

// Car 2 stands 2 m north of car 1: each heads for the other, or away from it
procedure TLfsEmulator.Contact(PLID1, PLID2: Byte; ClosingSpeed, Approach1, Approach2: Double);
var
  P: IS_CON;

  procedure SetCar(var Car: CarContact; PLID: Byte; Speed, Toward: Double);
  begin
    Car.PLID := PLID;
    Car.Speed := Round(Abs(Speed));
    if Speed < 0 then Toward := Toward + 180;
    Car.Direction := LfsDegreesHeading(Toward, 256);
    Car.Heading := Car.Direction;
  end;

begin
  if FIsiFlags and ISF_CON = 0 then exit;
  FillChar(P, SizeOf(P), 0);
  P.SpClose := Round(ClosingSpeed * 10);
  SetCar(P.A, PLID1, Approach1, 0);
  SetCar(P.B, PLID2, Approach2, 180);
  P.B.Y := ContactPlace(2);
  Send(ISP_CON, P, SizeOf(P));
end;

procedure TLfsEmulator.ObjectHit(PLID: Byte; ClosingSpeed, X, Y: Double);
const
  Near = 8; // half a metre
var
  P: IS_OBH;
  i: Integer;
begin
  if FIsiFlags and ISF_OBH = 0 then exit;
  FillChar(P, SizeOf(P), 0);
  P.PLID := PLID;
  P.SpClose := Round(ClosingSpeed * 10);
  P.C.Speed := Round(ClosingSpeed);
  P.C.X := ContactPlace(X);
  P.C.Y := ContactPlace(Y);
  P.X := P.C.X;
  P.Y := P.C.Y;
  // One of the layout stands there
  for i := 0 to High(FObjects) do
    if (Abs(FObjects[i].X - P.C.X) <= Near) and (Abs(FObjects[i].Y - P.C.Y) <= Near) then
      begin
        P.X := FObjects[i].X;
        P.Y := FObjects[i].Y;
        P.Zbyte := FObjects[i].Zbyte;
        P.Index := FObjects[i].Index;
        P.OBHFlags := OBH_LAYOUT or OBH_ON_SPOT;
      end;
  Send(ISP_OBH, P, SizeOf(P));
end;

procedure TLfsEmulator.HotlapViolation(PLID, Kind, Speed: Byte; X, Y: Double);
var
  P: IS_HLV;
begin
  if FIsiFlags and ISF_HLV = 0 then exit;
  FillChar(P, SizeOf(P), 0);
  P.PLID := PLID;
  P.HLVC := Kind;
  P.C.Speed := Speed;
  P.C.X := ContactPlace(X);
  P.C.Y := ContactPlace(Y);
  Send(ISP_HLV, P, SizeOf(P));
end;

procedure TLfsEmulator.CarReset(PLID: Byte);
var
  P: IS_CRS;
begin
  FillChar(P, SizeOf(P), 0);
  P.PLID := PLID;
  Send(ISP_CRS, P, SizeOf(P));
end;

procedure TLfsEmulator.CarUpdate(const Cars: array of CompCar);
var
  P: IS_MCI;
  i: Integer;
begin
  for i := 0 to High(Cars) do
    FLast[Cars[i].PLID] := Cars[i];
  if FIsiFlags and ISF_MCI = 0 then exit;
  FillChar(P, SizeOf(P), 0);
  for i := 0 to High(Cars) do
    begin
      P.Info[P.NumC] := Cars[i];
      if i = 0 then P.Info[0].Info := P.Info[0].Info or CCI_FIRST;
      if i = High(Cars) then P.Info[P.NumC].Info := P.Info[P.NumC].Info or CCI_LAST;
      Inc(P.NumC);
      if (P.NumC = MCI_MAX_CARS) or (i = High(Cars)) then
        begin
          Send(ISP_MCI, P, 4 + P.NumC * SizeOf(CompCar));
          FillChar(P, SizeOf(P), 0);
        end;
    end;
end;

procedure TLfsEmulator.View(PLID: Byte);

  // The car of a driver at this computer: of its own connection, else of the host's
  function OwnCar: Byte;
  var
    i: Integer;
  begin
    Result := 0;
    for i := 1 to 255 do
      if InRace(i) and (FPlayers[i].PType and PTYPE_AI = 0) and
        (FConnections[FPlayers[i].UCID].Flags and NCN_REMOTE = 0) then
        begin
          Result := i;
          if FPlayers[i].UCID <> 0 then exit;
        end;
  end;

begin
  if PLID = 0 then PLID := OwnCar;
  if PLID = FViewed then exit;
  FViewed := PLID;
  SendState(0);
end;

procedure TLfsEmulator.Gauges(const Packet: OutGaugePack);
begin
  if Assigned(FOutGauge) then Deliver(FOutGauge, Packet, SizeOf(Packet));
end;

// With every block, as with OutSim Opts 1ff in LFS's cfg.txt
procedure TLfsEmulator.Physics(const Data: TLfsOutSimData);
var
  Packet: AnsiString;
begin
  if FOutSim = nil then exit;
  FOutSim.Opts := OSO_ALL;
  Packet := LfsOutSimPacket(Data);
  Deliver(FOutSim, Packet[1], Length(Packet));
end;

procedure TLfsEmulator.AiInfo(Packet: IS_AII);
begin
  Send(ISP_AII, Packet, SizeOf(Packet));
end;

procedure TLfsEmulator.Setup(Packet: IS_SET);
begin
  if FIsiFlags and ISF_SET <> 0 then Send(ISP_SET, Packet, SizeOf(Packet));
end;

// As LFS: only the AI cars in the race
procedure TLfsEmulator.AiControlled(const Packet: IS_AIC; Len: Integer);
var
  i: Integer;
begin
  if not InRace(Packet.PLID) or (FPlayers[Packet.PLID].PType and PTYPE_AI = 0) then exit;
  for i := 0 to (Len - 4) div SizeOf(AIInputVal) - 1 do
    with Packet.Inputs[i] do
      if Input = CS_RESET_INPUTS then
        FillChar(FAiInputs[Packet.PLID], SizeOf(FAiInputs[Packet.PLID]), 0)
      else if Input = CS_REPEAT_AI_INFO then
        FAiInputs[Packet.PLID][Input] := Time + 1
      else
        FAiInputs[Packet.PLID][Input] := Value + 1;
  for i := 0 to (Len - 4) div SizeOf(AIInputVal) - 1 do
    FDrivers.Controlled(Packet.PLID, Packet.Inputs[i]);
end;

// The car viewed and its camera, VIEW_ANOTHER for one that stays. A free view stays too
procedure TLfsEmulator.CameraSet(PLID, InGameCam: Byte);
begin
  if InGameCam < VIEW_MAX then FCamera := InGameCam;
  if InRace(PLID) then FViewed := PLID;
  SendState(0);
end;

// The car is reset and stands at its new place, and an update tells it: at once, or the next one of a driven car
procedure TLfsEmulator.CarMoved(const Packet: IS_JRR);
var
  Car: CompCar;
begin
  if not InRace(Packet.PLID) or (Packet.StartPos.Flags and OBJECT_POSITION = 0) then exit;
  with FMoves[Packet.PLID] do
    begin
      Done := true;
      CarReset(Packet.PLID);
      LfsObjectPlace(Packet.StartPos, X, Y, Heading);
      Repaired := Packet.JRRAction = JRR_RESET;
      if FDrivers.Place(Packet.PLID, FMoves[Packet.PLID]) then exit;
      Car := LfsEmulatorCar(Packet.PLID, X, Y, 0, Heading, Heading, Max(1, FLast[Packet.PLID].Lap),
        FLast[Packet.PLID].Position, FLast[Packet.PLID].Node, FLast[Packet.PLID].Info and not (CCI_FIRST or CCI_LAST));
    end;
  CarUpdate(Car);
end;

// Those of a layout by their number only, not by which of the three kinds they are. An Index that is none of them does
// nothing, whatever the action, as in LFS
procedure TLfsEmulator.LightsSet(const Packet: IS_OCO);
var
  i: Integer;
  Bulbs: SmallInt;
begin
  if not (Packet.Index in [OCO_INDEX_MAIN, AXO_START_LIGHTS1..AXO_START_LIGHTS3]) then exit;
  if Packet.OCOAction = OCO_LIGHTS_SET then Bulbs := Packet.Data else Bulbs := -1;
  for i := 0 to High(FLights) do
    if (Packet.OCOAction = OCO_LIGHTS_RESET) or (Packet.Index = OCO_INDEX_MAIN) and (i = High(FLights)) or
      (Packet.Index <> OCO_INDEX_MAIN) and (i < High(FLights)) and (Packet.Identifier in [i, 255]) then
      FLights[i] := Bulbs;
end;

// As LFS: a second one at the same place is not put, and one is taken away for the bytes it was put with
procedure TLfsEmulator.ObjectsSet(const Packet: IS_AXM);
var
  i, j, At: Integer;
begin
  if Packet.PMOAction = PMO_CLEAR_ALL then FObjects := nil;
  if not (Packet.PMOAction in [PMO_ADD_OBJECTS, PMO_DEL_OBJECTS]) then exit;
  for i := 0 to Packet.NumO - 1 do
    begin
      At := -1;
      for j := 0 to High(FObjects) do
        if (FObjects[j].X = Packet.Info[i].X) and (FObjects[j].Y = Packet.Info[i].Y) then At := j;
      if (Packet.PMOAction = PMO_ADD_OBJECTS) and (At < 0) then
        begin
          SetLength(FObjects, Length(FObjects) + 1);
          FObjects[High(FObjects)] := Packet.Info[i];
        end
      else if (Packet.PMOAction = PMO_DEL_OBJECTS) and (At >= 0) and
        CompareMem(@FObjects[At], @Packet.Info[i], SizeOf(ObjectInfo)) then
        begin
          for j := At to High(FObjects) - 1 do
            FObjects[j] := FObjects[j + 1];
          SetLength(FObjects, High(FObjects));
        end;
    end;
end;

function TLfsEmulator.ObjectCount: Integer;
begin
  Result := Length(FObjects);
end;

function TLfsEmulator.GetObject(Index: Integer): ObjectInfo;
begin
  Result := FObjects[Index];
end;

function TLfsEmulator.Lights(Number: Integer): Integer;
begin
  if (Number < 0) or (Number >= High(FLights)) then Number := High(FLights);
  Result := FLights[Number];
end;

function TLfsEmulator.IsFreeCamera(out Packet: IS_CPP): boolean;
begin
  Packet := FFreeCamera;
  Result := FFreeCamera.Flags and ISS_SHIFTU <> 0;
end;

function TLfsEmulator.Moved(PLID: Byte): TLfsEmulatorMove;
begin
  Result := FMoves[PLID];
end;

function TLfsEmulator.AiInput(PLID, Input: Byte): Integer;
begin
  Result := FAiInputs[PLID][Input] - 1;
end;

procedure TLfsEmulator.TypeLine(const Text: string; UCID: Byte);
const
  InSimCommand = '/i ';
var
  Command: IS_III;
  Chat: IS_MSO;
  Prefixed: boolean;
  Name: string;
  i: Integer;
begin
  if SameText(Copy(Text, 1, Length(InSimCommand)), InSimCommand) then
    begin
      FillChar(Command, SizeOf(Command), 0);
      Command.UCID := UCID;
      LfsSetStr(Command.Msg, Copy(Text, Length(InSimCommand) + 1, MaxInt));
      Send(ISP_III, Command, SizeOf(Command));
      exit;
    end;
  FillChar(Chat, SizeOf(Chat), 0);
  Chat.UCID := UCID;
  // The driver's car, when they have one
  for i := 1 to High(FPlayers) do
    if (Chat.PLID = 0) and (i in FJoined) and (FPlayers[i].UCID = UCID) then Chat.PLID := i;
  Prefixed := (FPrefix <> #0) and (Text <> '') and (Text[1] = Char(FPrefix));
  // A chat line comes after its driver's name
  if Prefixed then Name := '' else Name := LfsStr(FConnections[UCID].PName) + ' : ';
  if Prefixed then Chat.UserType := MSO_PREFIX else Chat.UserType := MSO_USER;
  Chat.TextStart := Length(Name);
  LfsSetStr(Chat.Msg, Name + Text);
  Send(ISP_MSO, Chat, 8 + (StrLen(Chat.Msg) + 1 + 3) and not 3);
end;

procedure TLfsEmulator.Click(ClickID: Integer; CFlags, UCID: Byte);
var
  B: TLfsEmulatorButton;
  P: IS_BTC;
begin
  B := NeedButton(ClickID, UCID);
  FillChar(P, SizeOf(P), 0);
  P.ReqI := B.ReqI;
  P.UCID := UCID;
  P.ClickID := ClickID;
  P.CFlags := CFlags;
  Send(ISP_BTC, P, SizeOf(P));
end;

procedure TLfsEmulator.TypeIn(ClickID: Integer; const Text: string; UCID: Byte);
var
  B: TLfsEmulatorButton;
  P: IS_BTT;
begin
  B := NeedButton(ClickID, UCID);
  FillChar(P, SizeOf(P), 0);
  P.ReqI := B.ReqI;
  P.UCID := UCID;
  P.ClickID := ClickID;
  P.TypeIn := B.TypeIn;
  LfsSetStr(P.Text, Text);
  Send(ISP_BTT, P, SizeOf(P));
end;

const
  TimeStep = 20; // ms of a step
  GridTime = 4000; // ms on the grid before the start
  GridFirst = 5; // metres from the first car to the finish line
  GridRow = 8; // and from one car to the next
  LaneCentre = 1.8; // metres from the middle of the road to a car's place in its half
  CarHalf = 1; // half the width of a car
  // What the drivers use of an XF GTI's tyres, in m/s2, and what those have for a car driven by the program
  Grip = 8.7; // across, in a bend
  Braking = 8;
  HandGrip = 9.5;
  SkillPart = 0.03; // of the speed a step of skill makes
  CarPart = 0.006; // and the most a driver, and a lap, differ from another by
  LapPart = 0.004;
  BlueDistance = 60; // metres behind from which a car a lap ahead has a blue flag shown

{ TLfsDrivenCar }

destructor TLfsDrivenCar.Destroy;
begin
  FByHand.Free;
  inherited;
end;

// From -1 to 1, the next of the car's own row
function TLfsDrivenCar.Chance: Double;
begin
  FRandom := (Int64(FRandom) * 1103515245 + 12345) and $7FFFFFFF;
  Result := (FRandom shr 8) / ($7FFFFFFF shr 8) * 2 - 1;
end;

{ TLfsEmulatorDrivers }

constructor TLfsEmulatorDrivers.Create(Emulator: TLfsEmulator);
begin
  inherited Create;
  FEmulator := Emulator;
  FCars := TList.Create;
  FTimesFaster := 1;
  FSeed := 1;
  FTimer := TLfsTimer.Create(nil);
  FTimer.Enabled := false;
  FTimer.OnTimer := Tick;
  Clear;
end;

destructor TLfsEmulatorDrivers.Destroy;
begin
  Clear;
  FTimer.Free;
  FCars.Free;
  inherited;
end;

procedure TLfsEmulatorDrivers.SetOwnCircuit(const Value: boolean);
begin
  if LfsChange(FOwnCircuit, Value) then FLap := nil;
end;

procedure TLfsEmulatorDrivers.Happened(Change: TLfsEmulatorChange; PLID: Byte);
begin
  case Change of
    ecReset: Clear;
    ecTrack:
      begin
        FLap := nil;
        ToGrid;
      end;
    ecRaceStart:
      begin
        LfsRaceLength(FEmulator.RaceLaps, FLaps, FMinutes);
        FTimed := FEmulator.RaceLaps <> 255;
        ToGrid;
        FTime := -GridTime;
      end;
    ecPlayerLeft: Leave(PLID);
  end;
end;

function TLfsEmulatorDrivers.Car(Index: Integer): TLfsDrivenCar;
begin
  Result := TLfsDrivenCar(FCars[Index]);
end;

function TLfsEmulatorDrivers.Find(PLID: Byte): TLfsDrivenCar;
var
  i: Integer;
begin
  for i := 0 to FCars.Count - 1 do
    begin
      Result := Car(i);
      if Result.FPLID = PLID then exit;
    end;
  Result := nil;
end;

// The car stands so many metres before the finish line, its race before it
procedure TLfsEmulatorDrivers.Line(C: TLfsDrivenCar; Behind: Double);
begin
  GiveBack(C);
  C.FDistance := -Behind;
  C.FSpeed := 0;
  C.FLaps := 0;
  C.FSplit := 0;
  C.FLapStart := Round(Max(0, FTime));
  C.FSplitStart := C.FLapStart;
  C.FBest := 0;
  C.FFinished := 0;
  C.FLapPace := 1 + LapPart * C.Chance;
end;

// Every car to its place on the grid, and the race time to 0
procedure TLfsEmulatorDrivers.ToGrid;
var
  i: Integer;
begin
  FTime := 0;
  FRest := 0;
  FWon := false;
  for i := 0 to FCars.Count - 1 do
    Line(Car(i), GridFirst + i * GridRow);
end;

procedure TLfsEmulatorDrivers.Drive(PLID: Byte; Skill: Byte);
var
  C: TLfsDrivenCar;
  i: Integer;
  Behind: Double;
begin
  if not FEmulator.InRace(PLID) then exit;
  C := Find(PLID);
  if C = nil then
    begin
      // Behind those that still stand on the grid
      Behind := GridFirst;
      for i := 0 to FCars.Count - 1 do
        if Car(i).FDistance < 0 then Behind := Max(Behind, GridRow - Car(i).FDistance);
      C := TLfsDrivenCar.Create;
      C.FPLID := PLID;
      C.FRandom := (FSeed * 7919 + PLID * 104729) and $7FFFFFFF;
      C.FLane := 1 - 2 * (FCars.Count mod 2);
      FCars.Add(C);
      C.Chance;
      Line(C, Behind);
    end;
  GiveBack(C);
  C.FSkill := EnsureRange(Skill, 1, 5);
  C.FPace := 1 - (5 - C.FSkill) * SkillPart + CarPart * C.Chance;
  if FTimer.Enabled then exit;
  FMoved := LfsClockTime;
  FTimer.Interval := TimeStep;
  FTimer.Enabled := not (csDesigning in FEmulator.ComponentState);
end;

// An AI car gets an input of the program's: from now on it is driven by them from where it is, no more by its own
// driver. The helps alone do not take it
procedure TLfsEmulatorDrivers.Controlled(PLID: Byte; const Input: AIInputVal);
var
  C: TLfsDrivenCar;
  X, Y, Heading: Double;
  Helps: Integer;
begin
  C := Find(PLID);
  if C = nil then exit;
  if (C.FByHand = nil) and (Input.Input <> CS_SET_HELP_FLAGS) then
    begin
      NeedLap;
      PlaceOf(C, X, Y, Heading);
      Helps := FEmulator.AiInput(PLID, CS_SET_HELP_FLAGS);
      if Helps < 0 then Helps := PIF_AUTOCLUTCH;
      C.FByHand := TLfsAiCar.Create(X, Y, Heading, C.FSpeed, Helps);
    end;
  if Input.Input = CS_REPEAT_AI_INFO then C.FInfoEvery := Input.Time * 10;
  if Assigned(C.FByHand) then C.FByHand.Take(Input);
end;

// Its own driver has the car again, where it is
procedure TLfsEmulatorDrivers.GiveBack(C: TLfsDrivenCar);
begin
  FreeAndNil(C.FByHand);
  C.FInfoEvery := 0;
end;

procedure TLfsEmulatorDrivers.Leave(PLID: Byte);
var
  C: TLfsDrivenCar;
begin
  C := Find(PLID);
  if C = nil then exit;
  FCars.Remove(C);
  C.Free;
  if FCars.Count = 0 then FTimer.Enabled := false;
end;

procedure TLfsEmulatorDrivers.Clear;
begin
  while FCars.Count > 0 do
    Leave(Car(0).FPLID);
  FTimed := true;
  FLaps := 0;
  FMinutes := 0;
  ToGrid;
end;

function TLfsEmulatorDrivers.AddDriver(Skill: Byte): Byte;
var
  PLID, Number: Integer;
  Name: string;
  Taken: boolean;
begin
  Result := 0;
  Number := 0;
  repeat
    Inc(Number);
    Name := Format('AI %d', [Number]);
    Taken := false;
    for PLID := 254 downto 1 do
      if not FEmulator.InRace(PLID) then
        Result := PLID
      else if FEmulator.DriverName(PLID) = Name then
        Taken := true;
  until not Taken;
  if Result = 0 then exit;
  FEmulator.AddPlayer(Result, 0, Name, 'XFG', false, true);
  if FEmulator.InRace(Result) then Drive(Result, Skill) else Result := 0;
end;

{ The lap }

function TLfsEmulatorDrivers.LapLength: Double;
begin
  NeedLap;
  Result := FMarks[High(FMarks)];
end;

// FLap and FMarks of the track, when it changed
procedure TLfsEmulatorDrivers.NeedLap;
const
  Spacing = 4; // metres between two places
  Smooth = 2; // places on either side a place is the average of
  Bend = 2; // and over which the bend at a place is measured
type
  TPlace = record
    X, Y, Left, Right, At: Double; // At: metres from the first
    Node: Integer;
  end;
var
  Raw: array of TPlace;
  Path: TLfsTrackPath;
  Total: Double;

  procedure Put(X, Y, Left, Right: Double; Node: Integer);
  begin
    SetLength(Raw, Length(Raw) + 1);
    Raw[High(Raw)].X := X;
    Raw[High(Raw)].Y := Y;
    Raw[High(Raw)].Left := Left;
    Raw[High(Raw)].Right := Right;
    Raw[High(Raw)].Node := Node;
  end;

  procedure TakePath;
  var
    i: Integer;
  begin
    for i := 0 to Path.LapCount - 1 do
      with Path.Nodes[Path.LapNodes[i]] do
        Put(X, Y, RoadLeft, RoadRight, Path.LapNodes[i]);
  end;

  function Around(Index: Integer): Integer;
  begin
    Result := (Index + 2 * Length(FLap)) mod Length(FLap);
  end;

  // The even places between those of Raw, the splits where the path has them, else at the thirds
  procedure Spread;
  var
    i, j, Count, Splits: Integer;
    At, T: Double;
    A, B: TPlace;
    Even: array of TLfsPoint;
    X, Y: Double;
  begin
    for i := 1 to High(Raw) do
      Raw[i].At := Raw[i - 1].At + Hypot(Raw[i].X - Raw[i - 1].X, Raw[i].Y - Raw[i - 1].Y);
    Total := Raw[High(Raw)].At + Hypot(Raw[0].X - Raw[High(Raw)].X, Raw[0].Y - Raw[High(Raw)].Y);
    Count := Round(Total / Spacing);
    FStep := Total / Count;
    SetLength(FLap, Count);
    SetLength(Even, Count);
    j := 0;
    for i := 0 to Count - 1 do
      begin
        At := i * FStep;
        while (j < High(Raw)) and (Raw[j + 1].At <= At) do
          Inc(j);
        A := Raw[j];
        B := Raw[(j + 1) mod Length(Raw)];
        if j = High(Raw) then B.At := Total;
        if B.At > A.At then T := (At - A.At) / (B.At - A.At) else T := 0;
        Even[i] := LfsPoint(A.X + (B.X - A.X) * T, A.Y + (B.Y - A.Y) * T);
        FLap[i].Left := A.Left + (B.Left - A.Left) * T;
        FLap[i].Right := A.Right + (B.Right - A.Right) * T;
        FLap[i].Node := A.Node;
      end;
    for i := 0 to Count - 1 do
      begin
        X := 0;
        Y := 0;
        for j := -Smooth to Smooth do
          begin
            X := X + Even[Around(i + j)].X;
            Y := Y + Even[Around(i + j)].Y;
          end;
        FLap[i].X := X / (2 * Smooth + 1);
        FLap[i].Y := Y / (2 * Smooth + 1);
      end;
    FMarks := nil;
    Splits := 0;
    if Raw[0].Node = Path.Finish then
      for i := 0 to High(Path.Splits) do
        for j := 1 to High(Raw) do
          if Raw[j].Node = Path.Splits[i] then
            begin
              Inc(Splits);
              SetLength(FMarks, Splits);
              FMarks[Splits - 1] := Raw[j].At;
            end;
    if Splits = 0 then
      begin
        SetLength(FMarks, 2);
        FMarks[0] := Total / 3;
        FMarks[1] := Total * 2 / 3;
      end;
    SetLength(FMarks, Length(FMarks) + 1);
    FMarks[High(FMarks)] := Total;
  end;

  // The directions, and the speed each place can be driven at: what its bend allows, then what can still be braked
  // down to for the places after it
  procedure Rate;
  var
    i, Round: Integer;
    dx, dy, Length_, Turn: Double;
  begin
    for i := 0 to High(FLap) do
      begin
        dx := FLap[Around(i + 1)].X - FLap[Around(i - 1)].X;
        dy := FLap[Around(i + 1)].Y - FLap[Around(i - 1)].Y;
        Length_ := Max(0.001, Hypot(dx, dy));
        FLap[i].DirX := dx / Length_;
        FLap[i].DirY := dy / Length_;
      end;
    for i := 0 to High(FLap) do
      begin
        with FLap[Around(i - Bend)] do
          Turn := Abs(ArcTan2(DirX * FLap[Around(i + Bend)].DirY - DirY * FLap[Around(i + Bend)].DirX,
            DirX * FLap[Around(i + Bend)].DirX + DirY * FLap[Around(i + Bend)].DirY));
        FLap[i].Speed := Min(LfsXfgTopSpeed, Sqrt(Grip * 2 * Bend * FStep / Max(Turn, 0.0001)));
      end;
    for Round := 1 to 2 do
      for i := High(FLap) downto 0 do
        FLap[i].Speed := Min(FLap[i].Speed, Sqrt(Sqr(FLap[Around(i + 1)].Speed) + 2 * Braking * FStep));
  end;

begin
  if Length(FLap) > 0 then exit;
  Path := TLfsTrackPath.Create;
  try
    if not FOwnCircuit and Assigned(FEmulator.InSim) then
      Path.LoadTrack(FEmulator.InSim.FindLfsFolder, FEmulator.Track);
    if Path.LapCount = 0 then Path.MakeCircuit;
    TakePath;
    Spread;
    Rate;
  finally
    Path.Free;
  end;
end;

// The place so many metres from the finish line, between the two of FLap beside it
function TLfsEmulatorDrivers.LapPoint(Distance: Double): TLfsLapPoint;
var
  i: Integer;
  At, T: Double;
  B: TLfsLapPoint;
begin
  At := Distance / FStep;
  i := Floor(At);
  T := At - i;
  i := ((i mod Length(FLap)) + Length(FLap)) mod Length(FLap);
  Result := FLap[i];
  B := FLap[(i + 1) mod Length(FLap)];
  Result.X := Result.X + (B.X - Result.X) * T;
  Result.Y := Result.Y + (B.Y - Result.Y) * T;
  Result.DirX := Result.DirX + (B.DirX - Result.DirX) * T;
  Result.DirY := Result.DirY + (B.DirY - Result.DirY) * T;
  Result.Left := Result.Left + (B.Left - Result.Left) * T;
  Result.Right := Result.Right + (B.Right - Result.Right) * T;
  Result.Speed := Result.Speed + (B.Speed - Result.Speed) * T;
end;

{ The race }

procedure TLfsEmulatorDrivers.Tick(Sender: TObject);
var
  Now, Gone: Double;
  Allow: boolean;
  i: Integer;
begin
  if FCars.Count = 0 then exit;
  Now := LfsClockTime;
  Gone := EnsureRange(Now - FMoved, 0, 1000);
  FMoved := Now;
  Allow := FEmulator.Active;
  if Allow and Assigned(FOnMove) then FOnMove(Self, Allow);
  if not Allow then exit;
  Advance(Round(Gone) * Max(1, FTimesFaster));
  if (FEmulator.CarUpdateInterval > 0) and (Abs(Now - FUpdated) >= FEmulator.CarUpdateInterval) then
    begin
      FUpdated := Now;
      Update;
    end;
  for i := 0 to FCars.Count - 1 do
    with Car(i) do
      if Assigned(FByHand) and (FInfoEvery > 0) and (Abs(Now - FInfoTold) >= FInfoEvery) then
        begin
          FInfoTold := Now;
          FEmulator.AiInfo(FByHand.Info(FPLID));
        end;
end;

procedure TLfsEmulatorDrivers.Advance(Ms: Integer);
var
  i: Integer;
begin
  NeedLap;
  FRest := FRest + Ms;
  while FRest >= TimeStep do
    begin
      FRest := FRest - TimeStep;
      if FTime >= 0 then
        for i := 0 to FCars.Count - 1 do
          Move(Car(i), TimeStep / 1000);
      FTime := FTime + TimeStep;
    end;
end;

// A car driven by the program's inputs: where they take it, and how far along the lap that is
// The number of the lap's place nearest to X, Y, of First to Last (from the finish line at the start on)
function TLfsEmulatorDrivers.NearestPoint(X, Y: Double; First, Last: Integer): Integer;
var
  i: Integer;
  Off, Best: Double;
  P: TLfsLapPoint;
begin
  Result := First;
  Best := MaxDouble;
  for i := First to Last do
    begin
      P := LapPoint(i * FStep);
      Off := Sqr(X - P.X) + Sqr(Y - P.Y);
      if Off >= Best then continue;
      Best := Off;
      Result := i;
    end;
end;

// The car at X, Y, near the place Point: how far it is, and how far beside the middle
procedure TLfsEmulatorDrivers.Follow(C: TLfsDrivenCar; Point: Integer; X, Y: Double);
var
  P: TLfsLapPoint;
begin
  P := LapPoint(Point * FStep);
  C.FDistance := Point * FStep + (X - P.X) * P.DirX + (Y - P.Y) * P.DirY;
  C.FRight := (X - P.X) * P.DirY - (Y - P.Y) * P.DirX;
end;

// The program put the car elsewhere: it stands there, in the lap it is in, the splits before it left out. Its driver
// goes on from the place of the road beside it. False for a car nobody drives here
function TLfsEmulatorDrivers.Place(PLID: Byte; const Move: TLfsEmulatorMove): boolean;
var
  C: TLfsDrivenCar;
  First: Integer;
begin
  C := Find(PLID);
  Result := Assigned(C);
  if not Result then exit;
  NeedLap;
  // On the grid, before the first lap's line, the end of the lap lies behind it: no lap done
  First := C.FLaps * Length(FLap);
  if C.FDistance < 0 then Dec(First, Length(FLap) div 2);
  Follow(C, NearestPoint(Move.X, Move.Y, First, First + High(FLap)), Move.X, Move.Y);
  C.FSpeed := 0;
  C.FSplit := 0;
  while (C.FSplit < High(FMarks)) and (C.FDistance >= C.FLaps * FMarks[High(FMarks)] + FMarks[C.FSplit]) do
    Inc(C.FSplit);
  if Assigned(C.FByHand) then C.FByHand.Place(Move.X, Move.Y, DegToRad(Move.Heading));
end;

procedure TLfsEmulatorDrivers.MoveByHand(C: TLfsDrivenCar; Seconds: Double);
const
  Window = 15; // places ahead and behind it is looked for in
  OffRoad = 0.6; // of the grip beside the road
var
  Grip, Before: Double;
  At: Integer;
  P: TLfsLapPoint;
begin
  P := LapPoint(C.FDistance);
  if (C.FRight < P.Left) or (C.FRight > P.Right) then Grip := HandGrip * OffRoad else Grip := HandGrip;
  C.FByHand.Step(Seconds, Grip);
  C.FSpeed := C.FByHand.Speed;
  At := Round(C.FDistance / FStep);
  Before := C.FDistance;
  Follow(C, NearestPoint(C.FByHand.X, C.FByHand.Y, At - Window, At + Window), C.FByHand.X, C.FByHand.Y);
  if C.FDistance > Before then PassMarks(C, C.FDistance - Before, Seconds);
end;

procedure TLfsEmulatorDrivers.Move(C: TLfsDrivenCar; Seconds: Double);
var
  Wanted: Double;
begin
  if Assigned(C.FByHand) then
    begin
      MoveByHand(C, Seconds);
      exit;
    end;
  Wanted := LapPoint(C.FDistance).Speed * C.FPace * C.FLapPace;
  if C.FSpeed < Wanted then
    C.FSpeed := Min(Wanted, C.FSpeed +
      (Min(LfsXfgTraction, LfsXfgPower / Max(1, C.FSpeed)) - LfsXfgDrag * Sqr(C.FSpeed) - LfsXfgRolling) * Seconds)
  else
    C.FSpeed := Max(Wanted, C.FSpeed - 1.5 * Braking * Seconds);
  C.FDistance := C.FDistance + C.FSpeed * Seconds;
  PassMarks(C, C.FSpeed * Seconds, Seconds);
end;

// The splits and the finish line behind the car after the last Way metres, driven in Seconds
procedure TLfsEmulatorDrivers.PassMarks(C: TLfsDrivenCar; Way, Seconds: Double);
var
  Mark: Double;
begin
  while true do
    begin
      Mark := C.FLaps * FMarks[High(FMarks)] + FMarks[C.FSplit];
      if C.FDistance < Mark then exit;
      Pass(C, Round(FTime + (1 - (C.FDistance - Mark) / Way) * Seconds * 1000));
    end;
end;

// The car passes its next split or the finish line at a time of the race
procedure TLfsEmulatorDrivers.Pass(C: TLfsDrivenCar; Time: Cardinal);
var
  LapTime: Cardinal;
  Told: boolean;
begin
  Told := FTimed and (C.FFinished = 0);
  Inc(C.FSplit);
  if C.FSplit < Length(FMarks) then
    begin
      if Told then FEmulator.Split(C.FPLID, C.FSplit, Time - C.FLapStart, Time);
      exit;
    end;
  C.FSplit := 0;
  Inc(C.FLaps);
  C.FLapPace := 1 + LapPart * C.Chance;
  LapTime := Time - C.FLapStart;
  C.FLapStart := Time;
  if not Told then exit;
  if (C.FBest = 0) or (LapTime < C.FBest) then C.FBest := LapTime;
  FEmulator.Lap(C.FPLID, LapTime, Time, C.FLaps);
  if FWon or (FLaps > 0) and (C.FLaps >= FLaps) or (FMinutes > 0) and (Time >= Cardinal(FMinutes) * 60000) then
    FinishRace(C, Time);
end;

procedure TLfsEmulatorDrivers.FinishRace(C: TLfsDrivenCar; Time: Cardinal);
begin
  FWon := true;
  C.FFinished := Time;
  FEmulator.Finish(C.FPLID, Time, C.FBest, C.FLaps);
  FEmulator.RaceResult(C.FPLID, FEmulator.DriverName(C.FPLID), FEmulator.CarName(C.FPLID), PositionOf(C), Time, C.FBest,
    C.FLaps);
end;

// Whether A is ahead of B in the race. Once it is won every one still driving ends with one more lap
function TLfsEmulatorDrivers.Before(A, B: TLfsDrivenCar): boolean;

  function Laps(C: TLfsDrivenCar): Integer;
  begin
    Result := C.FLaps + Ord(C.FFinished = 0);
  end;

begin
  if (A.FFinished = 0) and (B.FFinished = 0) then
    Result := A.FDistance > B.FDistance
  else if Laps(A) <> Laps(B) then
    Result := Laps(A) > Laps(B)
  else
    Result := (A.FFinished > 0) and ((B.FFinished = 0) or (A.FFinished < B.FFinished));
end;

function TLfsEmulatorDrivers.PositionOf(C: TLfsDrivenCar): Integer;
var
  i: Integer;
begin
  Result := 1;
  for i := 0 to FCars.Count - 1 do
    if (Car(i) <> C) and Before(Car(i), C) then Inc(Result);
end;

// Whether a car at least a lap ahead comes up close behind this one
function TLfsEmulatorDrivers.IsLapped(C: TLfsDrivenCar): boolean;
var
  i: Integer;
  Ahead, Lap: Double;
begin
  Lap := FMarks[High(FMarks)];
  Result := true;
  for i := 0 to FCars.Count - 1 do
    begin
      Ahead := Car(i).FDistance - C.FDistance;
      if (C.FFinished = 0) and (Ahead > 0) and (Ceil(Ahead / Lap) * Lap - Ahead < BlueDistance) and
        (Ahead > Lap - BlueDistance) then exit;
    end;
  Result := false;
end;

// Where the car is: in its half of the road, or where the program drove it
procedure TLfsEmulatorDrivers.PlaceOf(C: TLfsDrivenCar; out X, Y, Heading: Double);
var
  P: TLfsLapPoint;
  Side: Double;
begin
  if Assigned(C.FByHand) then
    begin
      X := C.FByHand.X;
      Y := C.FByHand.Y;
      Heading := C.FByHand.Heading;
      exit;
    end;
  P := LapPoint(C.FDistance);
  Side := Max(P.Left + CarHalf, Min(P.Right - CarHalf, (P.Left + P.Right) / 2 + C.FLane * LaneCentre));
  X := P.X + P.DirY * Side;
  Y := P.Y - P.DirX * Side;
  Heading := ArcTan2(-P.DirX, P.DirY);
end;

// The car update of every car that drives
procedure TLfsEmulatorDrivers.Update;
var
  Cars: array of CompCar;
  C: TLfsDrivenCar;
  i: Integer;
  X, Y, Heading, Direction: Double;
begin
  if FCars.Count = 0 then exit;
  NeedLap;
  SetLength(Cars, FCars.Count);
  for i := 0 to High(Cars) do
    begin
      C := Car(i);
      PlaceOf(C, X, Y, Heading);
      if Assigned(C.FByHand) then Direction := C.FByHand.Direction else Direction := Heading;
      Cars[i] := LfsEmulatorCar(C.FPLID, X, Y, C.FSpeed * 3.6, RadToDeg(Heading), RadToDeg(Direction),
        C.FLaps + 1, PositionOf(C), LapPoint(C.FDistance).Node, Ord(IsLapped(C)) * CCI_BLUE);
    end;
  FEmulator.CarUpdate(Cars);
end;

end.
