{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsGameEmulator;

{$INCLUDE .\LfsDefines.inc}

// TLfsGameEmulator: a Live for Speed played inside the program, to try or test one without LFS: the Game of a runner or
// a race in the place of a TLfsGame. No socket, no port; everything above the connection is what runs with LFS. Active:
// the program is connected.
// - Like LFS it answers the program's requests (its IS_ISI, every TINY_x and SMALL_x that asks) and sends contacts, object
//   hits, hotlap violations, car updates and changes of the layout only to a program whose Flags ask for them.
// - Its methods are what happens in LFS: a driver connects, joins, does a lap, clicks a button. Each gives the
//   program the packets LFS would, in LFS's order: the state (IS_STA) after each change of what is in it, the lines LFS
//   writes on its screen (IS_MSO), those of the program too. The message loop processes them, or Process at once.
// - It is in single player while connection 0 is alone and has no user name, as LFS tells none there, but for a program in
//   host mode: it is no server then, and does not know a server's commands.
// - A race start ends the car updates until the program asks for them again: LFS was seen to do so when they had been
//   asked for in its race setup screen, and gives no sign of it.
// - A program that asks for the join requests (ISF_REQ_JOIN) decides about every car that joins (AddPlayer).
// - What the program did is kept: the buttons it shows (Button), its messages and commands (Messages), the car
//   updates it asked for (CarUpdateInterval), the car and the camera viewed, where it put a car (Moved). Commands are
//   only kept: /spec moves nobody to the spectators. With ObeyCommands they are done, those of CommandNames.
// - The layout is what the program puts on the track: a car that crosses an InSim checkpoint of it, or is in an InSim
//   circle, is told of (IS_UCO).
// - It moves no car by itself: the program gives each update (CarUpdate), or its Drivers drive the cars. One the
//   program puts elsewhere (IS_JRR) is there from then on, with an update that tells it.

interface

uses
  Windows, SysUtils, Classes, Math, InSim, LfsTypes, LfsClock, LfsConfig, LfsCommands, LfsGame, LfsOutSim, LfsRace,
  LfsAiCar, LfsUI;

type
  TLfsEmulatorIds = set of Byte;

  // What its Drivers are told of: Reset, the track, a race started, another length of the race, a car leaves
  TLfsEmulatorChange = (ecReset, ecTrack, ecRaceStart, ecRaceLength, ecPlayerLeft);

  TLfsGameEmulator = class;

  // Where the program put a car last (IS_JRR): metres, degrees as LfsEmulatorCar's
  TLfsEmulatorMove = record
    Done: boolean;
    X, Y, Heading: Double;
    Repaired: boolean;
  end;

  // What LFS knows of a car of the race beside its IS_NPL
  TLfsEmulatorCarState = record
    Penalty: Byte; // PENALTY_x
    Stops: Byte; // at the pits, in this race
    Handicap: PlayerHCap; // given while it is in the race
    Drives: boolean; // it was told of as started (IS_CSC)
  end;

  // A setting a server tells the value before of for a moment after it was changed
  TLfsEmulatorSetting = record
    Value, Before: Cardinal;
    Since: Double; // LfsClockTime
  end;

  // Start lights the program switches (IS_OCO): the bulbs of each, -1 for LFS's own; the last one is the track's
  TLfsEmulatorLights = array[0..64] of SmallInt;

  // Allow false: the cars stand still for now (the program is paused)
  TLfsEmulatorMoveEvent = procedure(Sender: TObject; var Allow: boolean) of object;

  // A place of the lap, every FStep metres from the finish line on
  TLfsLapPoint = record
    X, Y, Z: Double;
    DirX, DirY: Double;
    Left, Right: Double; // the road's edges, metres to the right of the place
    Speed: Double; // m/s it can be driven at, with the braking for what follows
    Node: Integer; // of the track's path
  end;

  // Where a driver wants to be: in the right half of the road, in the left one to overtake, or still beside the road on the
  // right, as from the pits
  TLfsEmulatorLane = (elRight, elLeft, elBeside);

  TLfsDrivenCar = class
  private
    FPLID: Byte;
    FSkill: Byte;
    FRandom: Integer;
    FPace: Double; // its own part of the lap's speed
    FPush: Double; // -1 to 1, how hard it pushes in this lap: a little faster, and nearer to other cars
    FGoes: Double; // the part of the lap's speed it gets to now, with a slower car before it
    FLane: TLfsEmulatorLane;
    FDistance: Double; // metres from the finish line at the start, below 0 before it
    FSpeed: Double; // m/s
    FGains: Double; // m/s2 in the last step
    FRight: Double; // metres to the right of the lap's places
    FAlong, FAside: Double; // m/s along the road, below 0 the wrong way, and to its right
    FTouched: TLfsEmulatorIds; // the PLIDs of the cars it touches
    FLaps: Integer; // done
    FSplit: Integer; // passed in this lap
    FLapStart, FSplitStart: Cardinal; // the race time then, ms
    FBest: Cardinal;
    FFinished: Cardinal; // the race time at the finish, 0 before it
    FResultTold: boolean;
    FByHand: TLfsAiCar; // the car while the program's inputs drive it, nil while its driver does
    FInfoEvery, FInfoTold: Double; // ms between what LFS tells of it (0: nothing), LfsClockTime it did last
    function Chance: Double;
    function LapPace: Double;
    function Misjudges: Double;
    function Room: Double;
  public
    destructor Destroy; override;
  end;

  // The drivers of a TLfsGameEmulator's cars (its Drivers). They follow the path of the track, each bend as fast as a
  // road car takes it, and everything that comes of it is told as LFS does: car updates with the race positions and
  // blue flags, splits, laps, the finish and the results.
  // - The race time begins at the green light, as LFS has it 10 s after the start of a race, 3 s after that of a
  //   qualifying. There a lap from the pits or the grid has no time (NoTime), and each lap better than a driver's best
  //   one brings a result; once its minutes are over a car is told of up to its next time over the line.
  // - Results come together, 1 s after the last car over the line.
  // - The path is LFS's own (data\smx\<track>.pth of the game's FindLfsFolder). Without one, or with OwnCircuit, they
  //   drive the built-in circuit (TLfsTrackPath.MakeCircuit).
  // - An AI car the program gives an input (IS_AIC) is driven by those from then on, by the rules of TLfsAiCar,
  //   until the next race start; LFS tells of it as often as the program asks.
  // - They drive in the right half of the road, hold back behind a slower car, and overtake it on the left when there is
  //   room. One that pushes hard in a lap misjudges how near it is: some of them then touch (IS_CON), lose or gain speed
  //   by it, and are careful for the rest of the lap. They see each other and the cars the program drives, not one a
  //   program gives the car updates of.
  // - They do not pit or refuel, and all are as fast as an XF GTI.
  // - The same Seed gives the same race, whatever the computer does meanwhile: they are moved in steps of their own time.
  //   TimesFaster lets that run ahead of the clock.
  TLfsEmulatorDrivers = class
  private
    FEmulator: TLfsGameEmulator;
    FTimer: TLfsTimer;
    FCars: TList; // of TLfsDrivenCar, in the order they joined
    FLap: array of TLfsLapPoint; // empty until it is needed
    FStep: Double; // metres between two of them
    FMarks: TLfsDoubleArray; // metres of the splits and, last, of the lap
    FNodes, FFinishNode: Integer; // how many nodes of the track's path a lap has, and the one at its line
    FOwnCircuit: boolean;
    FTimesFaster, FSeed: Integer;
    FTime: Double; // ms since the green light, below 0 on the grid
    FGridTime: Integer; // ms the cars stand there from the start of this race, 0 without one
    FRest: Double; // ms not driven yet, less than a step
    FMoved, FUpdated: Double; // LfsClockTime of the last move and car update
    FLaps, FMinutes: Integer; // of the race or the qualifying, 0: it does not end by them
    FTimed, FQualifying: boolean;
    FResultsDue: Double; // FTime at which the results of those over the line are told, 0: there are none
    FWon: boolean; // the first one is over the finish line: every other one finishes with its lap
    FOnMove: TLfsEmulatorMoveEvent;
    procedure SetOwnCircuit(const Value: boolean);
    procedure Happened(Change: TLfsEmulatorChange; PLID: Byte = 0);
    procedure Tick(Sender: TObject);
    function Car(Index: Integer): TLfsDrivenCar;
    function Find(PLID: Byte): TLfsDrivenCar;
    procedure Controlled(PLID: Byte; const Input: AIInputVal);
    function CarOf(C: TLfsDrivenCar): TLfsAiCar;
    function Info(PLID: Byte; out Packet: IS_AII): boolean;
    procedure TellControls(PLID: Byte; var Contact: CarContact);
    procedure TellPath(var Race: IS_RST);
    procedure GiveBack(C: TLfsDrivenCar);
    procedure ToRoad(C: TLfsDrivenCar);
    procedure PlaceOf(C: TLfsDrivenCar; out X, Y, Heading: Double);
    procedure Line(C: TLfsDrivenCar; Behind: Double; Lane: TLfsEmulatorLane);
    procedure ToGrid;
    procedure NeedLap;
    function LapPoint(Distance: Double): TLfsLapPoint;
    function Apart(A, B: TLfsDrivenCar): Double;
    function IsIn(C: TLfsDrivenCar; const P: TLfsLapPoint; Lane: TLfsEmulatorLane): boolean;
    function SlowerIn(C: TLfsDrivenCar; const P: TLfsLapPoint; Lane: TLfsEmulatorLane): boolean;
    function RoomIn(C: TLfsDrivenCar; const P: TLfsLapPoint; Lane: TLfsEmulatorLane): boolean;
    procedure ChooseLane(C: TLfsDrivenCar; const P: TLfsLapPoint);
    procedure HoldBack(C: TLfsDrivenCar; var Speed: Double);
    procedure KeepClear(C: TLfsDrivenCar; var Right: Double);
    procedure Move(C: TLfsDrivenCar; Seconds: Double);
    procedure MoveByHand(C: TLfsDrivenCar; Seconds: Double);
    procedure FindTouches;
    procedure Hit(A, B: TLfsDrivenCar);
    function NearestPoint(X, Y: Double; First, Last: Integer): Integer;
    procedure Follow(C: TLfsDrivenCar; Point: Integer; X, Y: Double);
    function Place(PLID: Byte; const Move: TLfsEmulatorMove): boolean;
    procedure PassMarks(C: TLfsDrivenCar; Way, Seconds: Double);
    procedure Pass(C: TLfsDrivenCar; Time: Cardinal);
    procedure FinishRace(C: TLfsDrivenCar; Time: Cardinal);
    procedure TellResult(C: TLfsDrivenCar);
    procedure TellResults;
    function StartsIn: Integer;
    function Before(A, B: TLfsDrivenCar): boolean;
    function PositionOf(C: TLfsDrivenCar): Integer;
    function IsLapped(C: TLfsDrivenCar): boolean;
    function TurningOf(C: TLfsDrivenCar): Double;
    function UpdateOf(C: TLfsDrivenCar): CompCar;
    procedure Update;
  public
    constructor Create(Emulator: TLfsGameEmulator);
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

  TLfsGameEmulator = class(TLfsBaseGame)
  private
    FAiInputs: array[Byte] of array[Byte] of Integer; // the Value of each input (CS_x) of a car + 1, 0: none given
    FIsiFlags: Word; // of the program's IS_ISI
    FIsiVersion: Byte;
    FPrefix: AnsiChar;
    FInterval: Integer;
    FTrack: string;
    FRaceLaps, FQualMins: Byte;
    FRaceInProg: Byte; // 0 none, 1 a race, 2 qualifying
    FWeather, FWind: Byte;
    FRaceFlags: TLfsEmulatorSetting; // HOSTF_x
    FAllowedCars: TLfsEmulatorSetting; // LfsCarBit of each
    FAllowedMods: TStringList; // their SkinIDs; none: all are
    FStartOrder: Integer; // of StartOrders
    FLfsVersion: string;
    FTold: IS_STA; // the state as the program was told it last
    FStateFlags: Word; // the ISS_x the program can switch, and those that are always on
    FConnected: TLfsEmulatorIds; // the UCIDs in FConnections
    FConnections: array[Byte] of IS_NCN;
    FLanguages: array[Byte] of Integer; // of the connections, -1: LFS does not tell it
    FSelected: array[Byte] of IS_SLC; // the car each has chosen
    FJoined: TLfsEmulatorIds; // the PLIDs in FPlayers
    FPlayers: array[Byte] of IS_NPL;
    FStates: array[Byte] of TLfsEmulatorCarState;
    FLastPLID: Byte; // LFS gives a new car the next number, not one that is free again
    FGrid: array of Byte; // the PLIDs in the order of the start
    FGivenGrid: array of Byte; // ... as the program wants it for the race about to start (IS_REO)
    FResults: array of IS_RES;
    FFinishers: Byte;
    FVote: Byte; // VOTE_x about to be done
    FVoteTimer: TLfsTimer;
    FTrackTimer: TLfsTimer; // on while LFS loads a track
    FCarLights: Cardinal; // of this computer's car, as SMALL_LCL has them
    FWaiting: IS_NPL; // the car the program was asked about (PLID 0: none)
    FLast: array[Byte] of CompCar; // the last update of each car
    FMoves: array[Byte] of TLfsEmulatorMove;
    FControls: array[Byte] of Word; // PIF_x of SetControls
    FViewed: Byte; // the PLID of the car viewed, 0 for none
    FCamera: Byte; // VIEW_x
    FFreeCamera: IS_CPP; // while its Flags have ISS_SHIFTU
    FLights: TLfsEmulatorLights;
    FObjects: array of ObjectInfo; // of the layout
    FButtons: TLfsShownButtons;
    FMessages: TStringList;
    FAnswers: TLfsCommands; // makes the packets that LFS sends as a program does
    FObeyCommands: boolean;
    FSetups: array[Byte] of record // of the cars whose drivers have LFS send them (SetSetup)
      Sent: boolean;
      Packet: IS_SET;
    end;
    FRaceBegan: Double; // LfsClockTime
    FDrivers: TLfsEmulatorDrivers;
    function Hosts: boolean;
    function OnServer: boolean;
    function Here: Byte;
    function CarOf(UCID: Byte): Byte;
    function IsOwn(PLID: Byte): boolean;
    function CarToView: Byte;
    function NextPLID: Byte;
    function RaceTime: Cardinal;
    procedure Change(var Setting: TLfsEmulatorSetting; Value: Cardinal);
    function Told(const Setting: TLfsEmulatorSetting): Cardinal;
    procedure Say(const Text: string; UserType: Byte = MSO_SYSTEM; UCID: Byte = 0);
    procedure Obey(const Line: string; UCID: Byte);
    procedure Report(const Line: string; UCID, Outcome: Byte);
    function SetRace(Command: Integer; const Value: string): Byte;
    function SetMods(const List: string; Way: Char): boolean;
    procedure FindDriver(const Name: string; out UCID, PLID: Integer);
    procedure Vote(Action, UCID: Byte);
    procedure ForgetVote;
    procedure CancelVote;
    procedure VoteDone(Sender: TObject);
    procedure TrackLoaded(Sender: TObject);
    procedure OrderGrid(const First: array of Byte);
    procedure OrderGiven(const Packet: IS_REO);
    procedure GridByResults;
    procedure KeepResult(const Packet: IS_RES);
    procedure GiveHandicaps(const Given: IS_PLH);
    procedure ModsSet(const Packet: IS_MAL);
    procedure SendSetup(PLID: Byte);
    procedure ToldOfCar(const Was, Now: CompCar; const Cars: array of CompCar);
    procedure GiveCars(const Cars: array of CompCar; ReqI: Byte);
    procedure GiveNodes(const Cars: array of CompCar; ReqI: Byte);
    procedure CrossObjects(const Was, Now: CompCar);
    procedure ClearLayout;
    function Answer(const PacketType: Byte; var Packet; PacketLen: Integer): Integer;
    procedure AiControlled(const Packet: IS_AIC; Len: Integer);
    procedure CameraSet(PLID, InGameCam: Byte);
    procedure LightsSet(const Packet: IS_OCO);
    procedure ObjectsSet(const Packet: IS_AXM);
    function GetObject(Index: Integer): ObjectInfo;
    procedure JoinAnswered(const Packet: IS_JRR);
    procedure CarMoved(const Packet: IS_JRR);
    procedure PlayerIn(Player: IS_NPL; InRace: boolean);
    procedure PlayerOut(PLID: Byte);
    procedure CarGone(PLID: Byte);
    procedure SetTrack(const Value: string);
    function State: IS_STA;
    procedure StateChanged(Always: boolean = false);
    procedure CarsTouch(const A, B: CompCar; ClosingSpeed: Double);
    procedure SendVersion(ReqI: Byte);
    procedure SendState(ReqI: Byte);
    procedure SendRace(ReqI: Byte);
    procedure SendOrder(ReqI: Byte);
    procedure SendLayout(ReqI: Byte);
    procedure SendServer(ReqI: Byte);
    procedure SendLanguage(UCID, ReqI: Byte);
    procedure SendCamera(ReqI: Byte);
    procedure SendMods(ReqI: Byte);
    procedure SendHandicaps(ReqI: Byte);
    procedure TellHandicaps(var P: IS_PLH);
    procedure SendAiInfo(PLID, ReqI: Byte);
    procedure Sent(const Packet; Len: Integer);
    procedure Requested(SubT, ReqI: Byte);
    function NeedButton(ClickID: Integer; UCID: Byte): TLfsShownButton;
  protected
    procedure Received(const Packet; Len: Integer); override;
  public
    function BuiltInCircuit: boolean; override;
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    // LFS as just started, but in the game: nobody connected, no buttons, no messages. Not while the program is connected.
    procedure Reset;
    // Any packet of LFS's (a record of InSim.pas), its header set here
    procedure Give(PacketType: Byte; var Packet; Size: Integer);

    // Remote: another computer's (for a guest every connection but this computer's and the host's 0). Connection 0
    // begins the server: remote, LFS is a guest of it, else its host, or in single player when it stays alone, without a
    // UserName, and the program is not in host mode. Language: of their LFS, one of LfsLanguages, which LFS tells a host
    // only.
    procedure AddConnection(UCID: Byte; const UserName, PlayerName: string; Remote: boolean = false;
      Admin: boolean = false; const Language: string = '');
    // Reason: LEAVR_x. Its cars leave with it
    procedure RemoveConnection(UCID: Byte; Reason: Byte = LEAVR_DISCO);
    // A connection becomes an admin of the server, or no longer is one: like LFS it tells it only when asked for the
    // connections
    procedure SetAdmin(UCID: Byte; Admin: boolean);
    // A connection has another player name now, and its car
    procedure Rename(UCID: Byte; const PlayerName: string);
    // How a player steers and what helps them (PIF_x), now and as they join from now on
    procedure SetControls(PLID: Byte; Flags: Word);
    // The setup a player drives with, SS switched on beside the host: LFS sends it to the program, when it asked for
    // setups, at once, behind each join of the car and as a race starts. Only LFS as the host of another computer's
    // player does, not of an AI driver. Sent false: SS is off again
    procedure SetSetup(const Setup: IS_SET; Sent: boolean = true);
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
    // Tyres: TYRE_x of rear left and right, front left and right (NOT_CHANGED); Work: the bits PSE_x
    procedure Pit(PLID: Byte; LapsDone: Word; Stops: Byte; FuelAdded: Double; const Tyres: array of Byte;
      Work: Cardinal = 0);
    procedure PitEnd(PLID: Byte; StopTime: Cardinal);
    procedure PitLane(PLID, Fact: Byte);
    procedure Penalty(PLID, OldPenalty, NewPenalty, Reason: Byte);
    procedure Finish(PLID: Byte; RaceTime, BestLap: Cardinal; LapsDone: Word; Stops: Byte = 0);
    // Position from 1, 0: not in the table; PLID 0: a driver who has left
    procedure RaceResult(PLID: Byte; const PlayerName, Car: string; Position: Byte; RaceTime, BestLap: Cardinal;
      LapsDone: Word; PenaltySeconds: Word = 0; Disqualified: boolean = false);
    // Two cars touch, where the first of them was told of last. Approach: how fast each moved toward the other (m/s,
    // below 0: away). LFS tells of the one with the lower PLID first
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

    // A line typed in LFS: '/i name params', another command, done with ObeyCommands, one starting with the program's
    // Prefix, or a chat line
    procedure TypeLine(const Text: string; UCID: Byte = 0);
    // A click on a button the program shows (CFlags: ISB_LMB ...), a text typed into one, no more of it than the button
    // takes; an exception when it shows no such button, or one that is not to click or to type in. A click on one to type
    // in only opens LFS's dialog. A ^ that is typed comes twice, here and behind /i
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
    function Button(ClickID: Integer; UCID: Byte = 0): TLfsShownButton;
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
    // The buttons on the screens
    property Buttons: TLfsShownButtons read FButtons;
    // What the program sent, oldest first: a message as its text ('3: text' for one to the connection 3), a command
    // as typed ('/spec me')
    property Messages: TStringList read FMessages;
    // ms between the car updates, as the program asked last
    property CarUpdateInterval: Integer read FInterval;
    // The length of the race, as LFS packs it (StartRace, a command of ObeyCommands)
    property RaceLaps: Byte read FRaceLaps;
    // The version it says it is, 0.8D at first: for what a program does with an older one
    property LfsVersion: string read FLfsVersion write FLfsVersion;
    // AI drivers for its cars
    property Drivers: TLfsEmulatorDrivers read FDrivers;
  published
    // Commands are done, not only kept, and answered as LFS does (IS_ACR), its own words before: those about a driver,
    // by the user name or the player name (/spec, /kick, /ban, the penalties, /pitlane, the handicaps); those that set the
    // race (/laps, /hours, /qual, /wind, /weather, /start, /midrace, /mustpit, /canreset, /fcv, /cruise), a new length
    // for the race that runs too; those that start and end one (/restart, /qualify, /end, /cv), a moment later as LFS
    // does; /clear, /track, /axclear, /cars, /mods and /msg
    property ObeyCommands: boolean read FObeyCommands write FObeyCommands default false;
    // The track LFS is on; while the program is connected it is told of a change
    property Track: string read FTrack write SetTrack;
  end;

// A car of CarUpdate: X, Y in metres, Speed in km/h, Heading (where it points) and Direction (where it moves) in
// degrees, 0 = north, anticlockwise; Info: LFS's flags of it (CCI_BLUE ...)
function LfsEmulatorCar(PLID: Byte; X, Y, Speed: Double; Heading: Double = 0; Direction: Double = 0; Lap: Word = 1;
  Position: Byte = 0; Node: Word = 0; Info: Byte = 0): CompCar;

implementation

uses
  StrUtils, LfsTrack;

function HeightOf(const P: TLfsLapPoint): Integer; forward;

type
  TCommand = (cmSpec, cmKick, cmBan, cmDriveThrough, cmStopGo, cmSeconds30, cmSeconds45, cmClearPenalty, cmPitLane,
    cmMass, cmRestriction, cmLaps, cmHours, cmQual, cmWind, cmWeather, cmStart, cmMidRace, cmMustPit, cmCanReset,
    cmCockpit, cmCruise, cmTrack, cmCars, cmMods, cmMessage, cmRestart, cmQualify, cmEnd, cmCancelVote, cmClear,
    cmClearLayout);

const
  ServerName = 'LFS Emulator';
  ServerLag = 200; // ms a server tells a setting as it was before
  TrackTime = 650; // ms from the state with another track to the end of its loading
  // The commands of ObeyCommands
  CommandNames: array[TCommand] of string = ('/spec', '/kick', '/ban', '/p_dt', '/p_sg', '/p_30', '/p_45', '/p_clear',
    '/pitlane', '/h_mass', '/h_tres', '/laps', '/hours', '/qual', '/wind', '/weather', '/start', '/midrace', '/mustpit',
    '/canreset', '/fcv', '/cruise', '/track', '/cars', '/mods', '/msg', '/restart', '/qualify', '/end', '/cv', '/clear',
    '/axclear');
  FirstWithoutValue = cmRestart;
  // LFS does not know them in single player
  ServerCommands = [cmKick, cmBan, cmMidRace, cmCockpit, cmCruise, cmCars, cmMods];
  GivenPenalties: array[cmDriveThrough..cmClearPenalty] of Byte = (PENALTY_DT_VALID, PENALTY_SG_VALID, PENALTY_30,
    PENALTY_45, PENALTY_NONE);
  CommandFlags: array[cmMidRace..cmCruise] of Word = (HOSTF_MID_RACE, HOSTF_MUST_PIT, HOSTF_CAN_RESET, HOSTF_FCV,
    HOSTF_CRUISE);
  StartOrders: array[0..3] of string = ('fixed', 'finish', 'reverse', 'random');
  StartByFinish = 1;
  StartReverse = 2;
  StartRandom = 3;
  NoYes: array[0..1] of string = ('no', 'yes');
  // What LFS writes of a penalty an admin gives, by its value
  PenaltyTexts: array[0..PENALTY_NUM - 1] of string = ('PENALTY CLEARED', '', 'DRIVE-THROUGH PENALTY', '',
    'STOP-GO PENALTY', '30 SECOND TIME PENALTY', '45 SECOND TIME PENALTY');
  AllCars = $FFFFF;
  // The states the program can switch (IS_SFP)
  SwitchedStates = ISS_SHIFTU_NO_OPT or ISS_SHOW_2D or ISS_MPSPEEDUP or ISS_SOUND_MUTE;
  NoTime = 3600000; // ms LFS gives for a lap or split without a time
  // Result of IS_ACR
  ACR_PROCESSED = 1;
  ACR_REJECTED = 2;
  ACR_UNKNOWN = 3;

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

// BL1, FE2R, RO11X: whether LFS has that one is for LFS to tell
function IsTrack(const Name: string): boolean;
var
  Number: string;
begin
  Number := Copy(Name, 3, MaxInt);
  if (Number <> '') and LfsCharIn(Number[Length(Number)], ['R', 'X', 'Y', 'r', 'x', 'y']) then
    Delete(Number, Length(Number), 1);
  Result := (Length(Number) in [1, 2]) and (StrToIntDef(Number, 0) > 0) and LfsCharIn(Name[1], ['A'..'Z', 'a'..'z']) and
    LfsCharIn(Name[2], ['A'..'Z', 'a'..'z']);
end;

// The next of a row of numbers, from -1 to 1
function NextChance(var Row: Integer): Double;
begin
  Row := (Int64(Row) * 1103515245 + 12345) and $7FFFFFFF;
  Result := (Row shr 8) / ($7FFFFFFF shr 8) * 2 - 1;
end;

// A car as the packets on objects have it, at X, Y
function ContactCar(const Car: CompCar; X, Y: Double): CarContOBJ;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result.Direction := Car.Direction shr 8;
  Result.Heading := Car.Heading shr 8;
  Result.Speed := Min(255, Round(Car.Speed * 100 / 32768));
  Result.Zbyte := EnsureRange(Round(Car.Z / 65536 * 4 + 1), 0, 255); // quarters of a metre, as LFS was seen to count them
  Result.X := ContactPlace(X);
  Result.Y := ContactPlace(Y);
end;

// The cars of a list as /cars has it ('XFG+XRG', 'TBO', 'ROAD-UF1'); false with a name there is not
function ReadCars(const List: string; out Cars: Cardinal): boolean;
const
  Groups: array[0..5] of string = ('ALL', 'ROAD', 'RACE', 'TBO', 'LRF', 'GTR');
  GroupCars: array[0..5] of Cardinal = (AllCars, $77F, $FF800, $1C, $640, $38000); // the MRT5 is in neither ROAD nor RACE
var
  At, Next, Group: Integer;
  Name: string;
  Bits: Cardinal;
  Taken: boolean;
begin
  Result := false;
  Cars := 0;
  Taken := false;
  At := 1;
  repeat
    Next := At;
    while (Next <= Length(List)) and not LfsCharIn(List[Next], ['+', '-']) do
      Inc(Next);
    Name := UpperCase(Trim(Copy(List, At, Next - At)));
    Group := AnsiIndexText(Name, Groups);
    if Group >= 0 then Bits := GroupCars[Group] else Bits := LfsCarBit(Name);
    if Bits = 0 then exit;
    if Taken then Cars := Cars and not Bits else Cars := Cars or Bits;
    Taken := (Next <= Length(List)) and (List[Next] = '-');
    At := Next + 1;
  until Next > Length(List);
  Result := true;
end;

// A command as typed: its name, and what is behind it after a space or, for a list, '=', '+=' or '-=' (Way: '+', '-')
procedure SplitCommand(const Line: string; out Name, Value: string; out Way: Char);
var
  At: Integer;
begin
  At := 2;
  while (At <= Length(Line)) and LfsCharIn(Line[At], ['a'..'z', 'A'..'Z', '0'..'9', '_']) do
    Inc(At);
  Name := Copy(Line, 1, At - 1);
  Value := Copy(Line, At, MaxInt);
  Way := #0;
  if (Length(Value) > 1) and LfsCharIn(Value[1], ['+', '-']) and (Value[2] = '=') then
    begin
      Way := Value[1];
      Delete(Value, 1, 1);
    end;
  if (Value <> '') and (Value[1] = '=') then Delete(Value, 1, 1);
  Value := Trim(Value);
end;

// 'name rest' as commands about a user have it, whose name can have spaces: up to the last one
procedure SplitLast(const Value: string; out Name, Last: string);
var
  At: Integer;
begin
  At := LastDelimiter(' ', Value);
  Name := Trim(Copy(Value, 1, At));
  Last := Copy(Value, At + 1, MaxInt);
end;

// A place in the results: 1st, 2nd, 3rd, 11th
function PlaceText(Position: Integer): string;
begin
  Result := 'th';
  if Position div 10 mod 10 <> 1 then
    case Position mod 10 of
      1: Result := 'st';
      2: Result := 'nd';
      3: Result := 'rd';
    end;
  Result := IntToStr(Position) + Result;
end;

// A line as it comes of LFS's dialog or behind /i: every ^ typed twice
function TypedText(const Text: string): string;
begin
  Result := LfsToLiteral(LfsFromText(Text));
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

function CountOf(const Ids: TLfsEmulatorIds): Integer;
var
  i: Integer;
begin
  Result := 0;
  for i := 0 to 255 do
    if i in Ids then Inc(Result);
end;

{ TLfsGameEmulator }

constructor TLfsGameEmulator.Create(AOwner: TComponent);
begin
  inherited;
  FButtons := TLfsShownButtons.Create;
  FMessages := TStringList.Create;
  FAllowedMods := TStringList.Create;
  FAnswers := TLfsCommands.Create(Answer);
  FDrivers := TLfsEmulatorDrivers.Create(Self);
  FVoteTimer := TLfsTimer.Create(nil);
  FVoteTimer.Enabled := false;
  FVoteTimer.OnTimer := VoteDone;
  FTrackTimer := TLfsTimer.Create(nil);
  FTrackTimer.Enabled := false;
  FTrackTimer.Interval := TrackTime;
  FTrackTimer.OnTimer := TrackLoaded;
  FTrack := 'BL1';
  FLfsVersion := '0.8D';
  FCamera := VIEW_DRIVER;
  FillChar(FLights, SizeOf(FLights), $FF);
end;

destructor TLfsGameEmulator.Destroy;
begin
  inherited;
  // Last: the program is told of its end before, and may still ask
  FVoteTimer.Free;
  FTrackTimer.Free;
  FAllowedMods.Free;
  FDrivers.Free;
  FAnswers.Free;
  FButtons.Free;
  FMessages.Free;
end;

function TLfsGameEmulator.InRace(PLID: Byte): boolean;
begin
  Result := PLID in FJoined;
end;

function TLfsGameEmulator.DriverName(PLID: Byte): string;
begin
  if InRace(PLID) then Result := LfsStr(FPlayers[PLID].PName) else Result := '';
end;

function TLfsGameEmulator.CarName(PLID: Byte): string;
begin
  if InRace(PLID) then Result := LfsCarName(FPlayers[PLID].CName) else Result := '';
end;

function TLfsGameEmulator.BuiltInCircuit: boolean;
begin
  Result := FDrivers.OwnCircuit;
end;

procedure TLfsGameEmulator.SetTrack(const Value: string);
begin
  if Value = FTrack then exit;
  FTrack := Value;
  FObjects := nil;
  StateChanged;
  FTrackTimer.Enabled := false;
  FTrackTimer.Enabled := Active; // before a program connects it is there already
  FDrivers.Happened(ecTrack);
end;

// The new track is there, some time after the state told it. In single player that clears the layout again, with what was
// placed meanwhile; on a server that stays, and nothing is told of the objects of the track before
procedure TLfsGameEmulator.TrackLoaded(Sender: TObject);
begin
  FTrackTimer.Enabled := false;
  if OnServer then Say(Format('Track loaded (%s)', [FTrack])) else ClearLayout;
end;

// The layout is empty, whether it had objects or not
procedure TLfsGameEmulator.ClearLayout;
var
  P: IS_AXM;
begin
  FObjects := nil;
  FillChar(P, SizeOf(P), 0);
  P.PMOAction := PMO_CLEAR_ALL;
  if FIsiFlags and (ISF_AXM_LOAD or ISF_AXM_EDIT) <> 0 then Give(ISP_AXM, P, SizeOf(P) - SizeOf(P.Info));
  FAnswers.Tiny(TINY_AXC, 0);
end;

procedure TLfsGameEmulator.Reset;
begin
  FConnected := [];
  FJoined := [];
  FWaiting.PLID := 0;
  FillChar(FLast, SizeOf(FLast), 0);
  FillChar(FMoves, SizeOf(FMoves), 0);
  FillChar(FControls, SizeOf(FControls), 0);
  FillChar(FStates, SizeOf(FStates), 0);
  FillChar(FSelected, SizeOf(FSelected), 0);
  FillChar(FSetups, SizeOf(FSetups), 0);
  FLastPLID := 0;
  FGrid := nil;
  FGivenGrid := nil;
  FResults := nil;
  FFinishers := 0;
  ForgetVote;
  FTrackTimer.Enabled := false;
  FCarLights := 0;
  FStartOrder := StartByFinish;
  FAllowedMods.Clear;
  FStateFlags := ISS_SHOW_2D or ISS_VISIBLE;
  FRaceBegan := LfsClockTime;
  FViewed := 0;
  FCamera := VIEW_DRIVER;
  FFreeCamera.Flags := 0;
  FillChar(FLights, SizeOf(FLights), $FF);
  FObjects := nil;
  FRaceLaps := 0;
  FQualMins := 0;
  FRaceInProg := 1;
  FWeather := 0;
  FWind := 0;
  Change(FRaceFlags, HOSTF_CAN_VOTE or HOSTF_CAN_SELECT or HOSTF_MID_RACE or HOSTF_CAN_RESET or HOSTF_ALLOW_MODS);
  FRaceFlags.Before := FRaceFlags.Value;
  Change(FAllowedCars, AllCars);
  FAllowedCars.Before := AllCars;
  FInterval := 0;
  FillChar(FAiInputs, SizeOf(FAiInputs), 0);
  FButtons.TakeAway(255);
  FMessages.Clear;
  FDrivers.Happened(ecReset);
end;

procedure TLfsGameEmulator.Give(PacketType: Byte; var Packet; Size: Integer);
begin
  SetHeader(PacketType, Packet, Size);
  Put(ikInSim, Packet, Size);
end;

{ What the program sends }

// A text may be sent short of its record's size: zeros after it
procedure TLfsGameEmulator.Received(const Packet; Len: Integer);
var
  Whole: array[0..1023] of Byte;
begin
  if Len > SizeOf(Whole) then exit;
  FillChar(Whole, SizeOf(Whole), 0);
  Move(Packet, Whole, Len);
  Sent(Whole, Len);
end;

procedure TLfsGameEmulator.Sent(const Packet; Len: Integer);

  procedure Typed(const Text: string);
  begin
    FMessages.Add(Text);
    if Copy(Text, 1, 1) <> '/' then Say(Text, MSO_USER, Here)
    else if FObeyCommands then Obey(Text, Here);
  end;

  // Its lowest bits tell which of the others count
  procedure LightCar(Switches: Cardinal);
  const
    Parts: array[0..4] of record
      Chosen, Bits: Cardinal;
    end = ((Chosen: LCL_SET_SIGNALS; Bits: $30000), (Chosen: LCL_SET_LIGHTS; Bits: $C0000),
      (Chosen: LCL_SET_FOG_REAR; Bits: $100000), (Chosen: LCL_SET_FOG_FRONT; Bits: $200000),
      (Chosen: LCL_SET_EXTRA; Bits: $400000));
  var
    i: Integer;
  begin
    for i := 0 to High(Parts) do
      if Switches and Parts[i].Chosen <> 0 then
        FCarLights := FCarLights and not Parts[i].Bits or Switches and Parts[i].Bits;
  end;

begin
  case TLfsBuffer(Packet)[1] of
    ISP_ISI:
      with IS_ISI(Packet) do
        begin
          FIsiFlags := Flags;
          FIsiVersion := InSimVer;
          FPrefix := AnsiChar(Prefix);
          FInterval := Interval;
          FTold := State;
          FButtons.TakeAway(255);
          if ReqI <> 0 then SendVersion(ReqI);
        end;
    ISP_TINY: Requested(IS_TINY(Packet).SubT, IS_TINY(Packet).ReqI);
    ISP_SMALL:
      with IS_SMALL(Packet) do
        case SubT of
          SMALL_NLI: FInterval := UVal;
          SMALL_ALC: if OnServer and Hosts then Change(FAllowedCars, UVal and AllCars);
          SMALL_LCL: LightCar(UVal);
          SMALL_AII: SendAiInfo(UVal, ReqI);
        end;
    ISP_SFP:
      with IS_SFP(Packet) do
        begin
          FStateFlags := FStateFlags and not (Flag and SwitchedStates);
          if OffOn <> 0 then FStateFlags := FStateFlags or Flag and SwitchedStates;
          StateChanged;
        end;
    ISP_AIC: AiControlled(IS_AIC(Packet), Len);
    ISP_OCO: LightsSet(IS_OCO(Packet));
    ISP_AXM: ObjectsSet(IS_AXM(Packet));
    ISP_MAL: if OnServer and Hosts then ModsSet(IS_MAL(Packet));
    ISP_PLH: if Hosts then GiveHandicaps(IS_PLH(Packet));
    ISP_REO: OrderGiven(IS_REO(Packet));
    ISP_SCC: CameraSet(IS_SCC(Packet).ViewPLID, IS_SCC(Packet).InGameCam);
    ISP_CPP:
      begin
        FFreeCamera := IS_CPP(Packet);
        CameraSet(IS_CPP(Packet).ViewPLID, IS_CPP(Packet).InGameCam);
      end;
    ISP_JRR: if IS_JRR(Packet).PLID = 0 then JoinAnswered(IS_JRR(Packet)) else CarMoved(IS_JRR(Packet));
    ISP_MST: Typed(LfsStr(IS_MST(Packet).Msg));
    // Never a command
    ISP_MSX:
      begin
        FMessages.Add(LfsStr(IS_MSX(Packet).Msg));
        Say(LfsStr(IS_MSX(Packet).Msg), MSO_USER, Here);
      end;
    ISP_MSL:
      begin
        FMessages.Add(LfsStr(IS_MSL(Packet).Msg));
        Say(LfsStr(IS_MSL(Packet).Msg));
      end;
    // On this LFS's own screen too when it is for everybody or for the host
    ISP_MTC:
      with IS_MTC(Packet) do
        begin
          FMessages.Add(Format('%d: %s', [UCID, LfsStr(Msg)]));
          if OnServer and Hosts and (PLID = 0) and (UCID in [0, 255]) then Say(LfsStr(Msg));
        end;
    ISP_BFN, ISP_BTN: FButtons.Take(Packet, Len);
  end;
end;

// An IS_TINY: LFS answers a request with its ReqI, and none without one
procedure TLfsGameEmulator.Requested(SubT, ReqI: Byte);
var
  i: Integer;
  Conn: IS_NCN;
  Player: IS_NPL;
  Outcome: IS_RES;
  Car: IS_SLC;
  Bans: IS_IPB;
  Replay: IS_RIP;
  Cars: array of CompCar;
begin
  if SubT = TINY_VTC then CancelVote;
  if SubT = TINY_CLOSE then
    begin
      FButtons.TakeAway(255);
      FIsiFlags := 0;
    end;
  if ReqI = 0 then exit;
  case SubT of
    TINY_VER: SendVersion(ReqI);
    TINY_PING: FAnswers.Tiny(TINY_REPLY, ReqI);
    TINY_SCP: SendCamera(ReqI);
    TINY_SST: SendState(ReqI);
    TINY_GTM: FAnswers.Small(SMALL_RTP, ReqI, RaceTime);
    TINY_RST: SendRace(ReqI);
    TINY_REO: SendOrder(ReqI);
    TINY_AXI: SendLayout(ReqI);
    TINY_ISM: if 0 in FConnected then SendServer(ReqI);
    TINY_ALC: FAnswers.Small(SMALL_ALC, ReqI, Told(FAllowedCars));
    TINY_LCL: FAnswers.Small(SMALL_LCL, ReqI, FCarLights);
    TINY_MAL: SendMods(ReqI);
    TINY_PLH: SendHandicaps(ReqI);
    TINY_NCN:
      for i := 0 to 255 do
        if i in FConnected then
          begin
            Conn := FConnections[i];
            Conn.ReqI := ReqI;
            Conn.Total := CountOf(FConnected);
            Give(ISP_NCN, Conn, SizeOf(Conn));
          end;
    TINY_SLC:
      if OnServer then
        for i := 0 to 255 do
          if i in FConnected then
            begin
              Car := FSelected[i];
              Car.ReqI := ReqI;
              Car.UCID := i;
              Give(ISP_SLC, Car, SizeOf(Car));
            end;
    TINY_NCI:
      if not (Hosts and OnServer) then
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
            Player.NumP := CountOf(FJoined);
            Give(ISP_NPL, Player, SizeOf(Player));
          end;
    TINY_RES:
      for i := 0 to High(FResults) do
        begin
          Outcome := FResults[i];
          Outcome.ReqI := ReqI;
          Outcome.NumRes := Length(FResults);
          Give(ISP_RES, Outcome, SizeOf(Outcome));
        end;
    TINY_MCI, TINY_NLP:
      begin
        for i := 1 to 255 do
          if InRace(i) and (FLast[i].PLID <> 0) then
            begin
              SetLength(Cars, Length(Cars) + 1);
              Cars[High(Cars)] := FLast[i];
            end;
        if SubT = TINY_MCI then GiveCars(Cars, ReqI) else GiveNodes(Cars, ReqI);
      end;
    TINY_IPB:
      if OnServer and Hosts then
        begin
          FillChar(Bans, SizeOf(Bans), 0);
          Bans.ReqI := ReqI;
          Give(ISP_IPB, Bans, SizeOf(Bans) - SizeOf(Bans.BanIPs));
        end;
    TINY_RIP:
      begin
        FillChar(Replay, SizeOf(Replay), 0);
        Replay.ReqI := ReqI;
        Replay.Error := RIP_NOT_REPLAY;
        Give(ISP_RIP, Replay, SizeOf(Replay));
      end;
    TINY_AXM: FAnswers.PlaceObjects(PMO_TINY_AXM, FObjects, ReqI);
  end;
end;

// A packet of FAnswers: from LFS to the program, not the other way
function TLfsGameEmulator.Answer(const PacketType: Byte; var Packet; PacketLen: Integer): Integer;
begin
  Give(PacketType, Packet, PacketLen);
  Result := PacketLen;
end;

procedure TLfsGameEmulator.SendVersion(ReqI: Byte);
var
  P: IS_VER;
begin
  FillChar(P, SizeOf(P), 0);
  P.ReqI := ReqI;
  LfsSetStr(P.Version, FLfsVersion);
  LfsSetStr(P.Product, 'S3');
  P.InSimVer := Min(FIsiVersion, INSIM_VERSION);
  Give(ISP_VER, P, SizeOf(P));
end;

// The state as LFS has it now
function TLfsGameEmulator.State: IS_STA;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result.ReplaySpeed := 1;
  Result.Flags := FStateFlags or FFreeCamera.Flags and (ISS_SHIFTU or ISS_SHIFTU_FOLLOW);
  if FRaceInProg <> 0 then Result.Flags := Result.Flags or ISS_GAME;
  if OnServer then Result.Flags := Result.Flags or ISS_MULTI;
  Result.InGameCam := FCamera;
  Result.ViewPLID := FViewed;
  Result.NumP := CountOf(FJoined);
  Result.NumConns := CountOf(FConnected);
  Result.NumFinished := FFinishers;
  Result.RaceInProg := FRaceInProg;
  Result.QualMins := FQualMins;
  Result.RaceLaps := FRaceLaps;
  Result.ServerStatus := Ord(OnServer and Hosts);
  LfsSetStr(Result.Track, FTrack);
  Result.Weather := FWeather;
  Result.Wind := FWind;
end;

procedure TLfsGameEmulator.SendState(ReqI: Byte);
var
  P: IS_STA;
begin
  P := State;
  P.ReqI := ReqI;
  Give(ISP_STA, P, SizeOf(P));
end;

// LFS tells the state each time something in it is another than before; Always: as a race starts and ends
procedure TLfsGameEmulator.StateChanged(Always: boolean);
var
  Now: IS_STA;
begin
  Now := State;
  if not Always and CompareMem(@Now, @FTold, SizeOf(Now)) then exit;
  FTold := Now;
  SendState(0);
end;

// A race start, or with ReqI the answer to a request for one. As in LFS a race tells no qualifying minutes, and all else
// no laps
procedure TLfsGameEmulator.SendRace(ReqI: Byte);
var
  P: IS_RST;
begin
  FillChar(P, SizeOf(P), 0);
  P.ReqI := ReqI;
  if FRaceInProg = 1 then P.RaceLaps := FRaceLaps else P.QualMins := FQualMins;
  P.NumP := CountOf(FJoined);
  LfsSetStr(P.Track, FTrack);
  P.Weather := FWeather;
  P.Wind := FWind;
  if ReqI = 0 then P.Flags := FRaceFlags.Value else P.Flags := Told(FRaceFlags);
  FDrivers.TellPath(P);
  Give(ISP_RST, P, SizeOf(P));
end;

procedure TLfsGameEmulator.SendOrder(ReqI: Byte);
var
  P: IS_REO;
  i: Integer;
begin
  FillChar(P, SizeOf(P), 0);
  P.ReqI := ReqI;
  P.NumP := Min(Length(FGrid), REO_MAX_PLAYERS);
  for i := 0 to P.NumP - 1 do
    P.PLID[i] := FGrid[i];
  Give(ISP_REO, P, SizeOf(P));
end;

// InSim's checkpoints and circles, and what the marshals have, are no objects to it
procedure TLfsGameEmulator.SendLayout(ReqI: Byte);
var
  P: IS_AXI;
  i: Integer;
begin
  FillChar(P, SizeOf(P), 0);
  P.ReqI := ReqI;
  for i := 0 to High(FObjects) do
    if FObjects[i].Index < MARSH_IS_CP then Inc(P.NumO);
  Give(ISP_AXI, P, SizeOf(P));
end;

// Where the camera is: LFS tells that of the free view alone
procedure TLfsGameEmulator.SendCamera(ReqI: Byte);
var
  P: IS_CPP;
begin
  if not IsFreeCamera(P) then
    begin
      FillChar(P, SizeOf(P), 0);
      P.FOV := 90;
    end;
  P.ReqI := ReqI;
  P.ViewPLID := FViewed;
  P.InGameCam := FCamera;
  P.Time := 0;
  P.Flags := State.Flags;
  Give(ISP_CPP, P, SizeOf(P));
end;

// This LFS hosts the server, or is in single player; not a guest
function TLfsGameEmulator.Hosts: boolean;
begin
  Result := (0 in FConnected) and (FConnections[0].Flags and NCN_REMOTE = 0);
end;

// In multiplayer. In single player there is one connection, whose user name LFS does not tell; that of a dedicated
// host has none either, but the program is in host mode there
function TLfsGameEmulator.OnServer: boolean;
begin
  Result := (0 in FConnected) and (not Hosts or (FConnections[0].UName[0] <> #0) or (FIsiFlags and ISF_LOCAL = 0) or
    (FConnected <> [0]));
end;

// This computer's connection
function TLfsGameEmulator.Here: Byte;
begin
  Result := iif(Hosts, 0, 255);
  while (Result > 0) and not ((Result in FConnected) and (FConnections[Result].Flags and NCN_REMOTE = 0)) do
    Dec(Result);
end;

// The car a connection's player drives, 0 for none
function TLfsGameEmulator.CarOf(UCID: Byte): Byte;
var
  i: Integer;
begin
  Result := 0;
  for i := 255 downto 1 do
    if InRace(i) and (FPlayers[i].UCID = UCID) and (FPlayers[i].PType and PTYPE_AI = 0) then Result := i;
end;

// A driver at this computer has the car, by all that is known of the connection
function TLfsGameEmulator.IsOwn(PLID: Byte): boolean;
begin
  Result := false;
  if InRace(PLID) then
    with FPlayers[PLID] do
      Result := (PType and PTYPE_AI = 0) and (UCID in FConnected + [0]) and (FConnections[UCID].Flags and NCN_REMOTE = 0);
end;

// ms since the start of the race, as the packets that tell a time have it: before the green light too
function TLfsGameEmulator.RaceTime: Cardinal;
begin
  if FRaceInProg = 0 then Result := 0 else Result := Round(Max(0, LfsClockTime - FRaceBegan));
end;

procedure TLfsGameEmulator.Change(var Setting: TLfsEmulatorSetting; Value: Cardinal);
begin
  Setting.Before := Setting.Value;
  Setting.Value := Value;
  Setting.Since := LfsClockTime;
end;

// What LFS answers when it is asked for a setting
function TLfsGameEmulator.Told(const Setting: TLfsEmulatorSetting): Cardinal;
begin
  if OnServer and (Abs(LfsClockTime - Setting.Since) < ServerLag) then Result := Setting.Before
  else Result := Setting.Value;
end;

// A line on LFS's screen: its own, or one a connection typed. A program gets the colours when it asked for them
procedure TLfsGameEmulator.Say(const Text: string; UserType, UCID: Byte);
var
  P: IS_MSO;
  Name: string;
begin
  FillChar(P, SizeOf(P), 0);
  P.UserType := UserType;
  if UserType <> MSO_SYSTEM then
    begin
      P.UCID := UCID;
      P.PLID := CarOf(UCID);
      if UserType <> MSO_O then Name := '^7' + LfsStr(FConnections[UCID].PName) + ' ^7: ^8';
    end;
  P.TextStart := Length(LfsBytes(Name));
  LfsSetStr(P.Msg, Name + Text);
  SetHeader(ISP_MSO, P, SizeOf(P) - SizeOf(P.Msg) + LfsTextSize(P.Msg));
  if FIsiFlags and ISF_MSO_COLS = 0 then P := PlainMessage(P);
  Give(ISP_MSO, P, PacketLength(P));
end;

// The server: hosted by this LFS, or by another computer's, whose guest it is; without a name in single player
procedure TLfsGameEmulator.SendServer(ReqI: Byte);
var
  P: IS_ISM;
begin
  FillChar(P, SizeOf(P), 0);
  P.ReqI := ReqI;
  P.Host := Ord(OnServer and Hosts);
  if OnServer then LfsSetStr(P.HName, ServerName);
  Give(ISP_ISM, P, SizeOf(P));
end;

procedure TLfsGameEmulator.SendMods(ReqI: Byte);
var
  P: IS_MAL;
  Id: array[0..3] of AnsiChar;
  i: Integer;
begin
  FillChar(P, SizeOf(P), 0);
  P.ReqI := ReqI;
  P.NumM := Min(FAllowedMods.Count, MAL_MAX_MODS);
  for i := 0 to P.NumM - 1 do
    begin
      LfsSetCarName(Id, FAllowedMods[i]);
      Move(Id, P.SkinID[i], SizeOf(Id));
    end;
  Give(ISP_MAL, P, SizeOf(P) - (MAL_MAX_MODS - P.NumM) * SizeOf(P.SkinID[0]));
end;

// The mods a program allows
procedure TLfsGameEmulator.ModsSet(const Packet: IS_MAL);
var
  Id: array[0..3] of AnsiChar;
  i: Integer;
begin
  FAllowedMods.Clear;
  for i := 0 to Min(Packet.NumM, MAL_MAX_MODS) - 1 do
    begin
      Move(Packet.SkinID[i], Id, SizeOf(Id));
      FAllowedMods.Add(LfsCarName(Id));
    end;
  SendMods(0);
end;

// /mods: a list of them ('C52608+B7B8DC'), ALL or NONE, or some put to those before (Way '+') or taken from them ('-')
function TLfsGameEmulator.SetMods(const List: string; Way: Char): boolean;
var
  Mods: TStringList;
  i, At: Integer;
  Allowed: Cardinal;
begin
  Mods := TStringList.Create;
  try
    ExtractStrings(['+'], [' '], PChar(UpperCase(List)), Mods);
    Result := Mods.Count > 0;
    Allowed := FRaceFlags.Value or HOSTF_ALLOW_MODS;
    if Result and (Mods.Count = 1) and (AnsiIndexStr(Mods[0], ['ALL', 'NONE']) >= 0) then
      begin
        if Mods[0] = 'NONE' then Allowed := Allowed and not HOSTF_ALLOW_MODS;
        Mods.Clear;
        Way := #0;
      end;
    for i := 0 to Mods.Count - 1 do
      Result := Result and (Length(Mods[i]) = 6) and (StrToIntDef('$' + Mods[i], -1) >= 0);
    if not Result then exit;
    if Way = #0 then FAllowedMods.Clear;
    for i := 0 to Mods.Count - 1 do
      begin
        At := FAllowedMods.IndexOf(Mods[i]);
        if (Way = '-') and (At >= 0) then FAllowedMods.Delete(At);
        if (Way <> '-') and (At < 0) then FAllowedMods.Add(Mods[i]);
      end;
  finally
    Mods.Free;
  end;
  Change(FRaceFlags, Allowed);
  SendMods(0);
end;

procedure TLfsGameEmulator.TellHandicaps(var P: IS_PLH);
begin
  Give(ISP_PLH, P, SizeOf(P) - (PLH_MAX_PLAYERS - P.NumP) * SizeOf(PlayerHCap));
end;

// Those of every car, 0 for one without any
procedure TLfsGameEmulator.SendHandicaps(ReqI: Byte);
var
  P: IS_PLH;
  i: Integer;
begin
  FillChar(P, SizeOf(P), 0);
  P.ReqI := ReqI;
  for i := 1 to 255 do
    if InRace(i) and (P.NumP < PLH_MAX_PLAYERS) then
      begin
        P.HCaps[P.NumP] := FStates[i].Handicap;
        P.HCaps[P.NumP].PLID := i;
        Inc(P.NumP);
      end;
  TellHandicaps(P);
end;

// Handicaps for cars of the race, by the bits of Flags: 1 the mass, 2 the restriction. LFS tells what it was given of them
procedure TLfsGameEmulator.GiveHandicaps(const Given: IS_PLH);
var
  P: IS_PLH;
  i: Integer;
begin
  FillChar(P, SizeOf(P), 0);
  for i := 0 to Min(Given.NumP, PLH_MAX_PLAYERS) - 1 do
    if InRace(Given.HCaps[i].PLID) then
      begin
        P.HCaps[P.NumP] := Given.HCaps[i];
        Inc(P.NumP);
        with FStates[Given.HCaps[i].PLID].Handicap do
          begin
            Flags := Flags or Given.HCaps[i].Flags and 3;
            if Given.HCaps[i].Flags and 1 <> 0 then H_Mass := Given.HCaps[i].H_Mass;
            if Given.HCaps[i].Flags and 2 <> 0 then H_TRes := Given.HCaps[i].H_TRes;
          end;
      end;
  if P.NumP > 0 then TellHandicaps(P);
end;

function TLfsGameEmulator.PlayerName(UCID: Byte): string;
begin
  if UCID in FConnected then Result := LfsStr(FConnections[UCID].PName) else Result := '';
end;

// The button of UCID's own or of every connection's (255)
function TLfsGameEmulator.Button(ClickID: Integer; UCID: Byte): TLfsShownButton;
begin
  Result := FButtons.Shown(UCID, ClickID);
  if (Result = nil) and (UCID <> 255) then Result := FButtons.Shown(255, ClickID);
end;

function TLfsGameEmulator.NeedButton(ClickID: Integer; UCID: Byte): TLfsShownButton;
begin
  Result := Button(ClickID, UCID);
  if Result = nil then raise Exception.CreateFmt('Button %d is not shown', [ClickID]);
end;

{ What happens in LFS }

// IS_NCI, as LFS sends it to the host of a server
procedure TLfsGameEmulator.SendLanguage(UCID, ReqI: Byte);
var
  P: IS_NCI;
begin
  if (FLanguages[UCID] < 0) or (FConnections[0].Flags and NCN_REMOTE <> 0) then exit;
  FillChar(P, SizeOf(P), 0);
  P.ReqI := ReqI;
  P.UCID := UCID;
  P.Language := FLanguages[UCID];
  P.License := 3; // S3
  Give(ISP_NCI, P, SizeOf(P));
end;

procedure TLfsGameEmulator.AddConnection(UCID: Byte; const UserName, PlayerName: string; Remote, Admin: boolean;
  const Language: string);
var
  P: IS_NCN;
  Arrives, Before: boolean;

  // A guest hears of it only after the packet
  procedure Welcome(Now: boolean);
  begin
    if Arrives and Now then Say(Format('%s^8 connected (%s^8)', [PlayerName, UserName]));
  end;

begin
  FLanguages[UCID] := LfsLanguageOf(Language);
  if (Language <> '') and (FLanguages[UCID] < 0) then
    raise Exception.CreateFmt('LFS has no language "%s": "en", "de", "el"...', [Language]);
  FillChar(P, SizeOf(P), 0);
  Before := OnServer and (UCID <> 0);
  Include(FConnected, UCID);
  P.UCID := UCID;
  LfsSetStr(P.UName, UserName);
  LfsSetStr(P.PName, PlayerName);
  P.Admin := Ord(Admin or (UCID = 0)); // the host is one always, this computer's player in single player too
  P.Total := CountOf(FConnected);
  if Remote then P.Flags := NCN_REMOTE;
  FConnections[UCID] := P;
  FillChar(FSelected[UCID], SizeOf(FSelected[UCID]), 0);
  if OnServer and not Before then SendServer(0);
  // The host is there before, and this computer's player as LFS joins
  Arrives := (UCID <> 0) and Remote and OnServer;
  if Arrives then Say(PlayerName + '^8 is connecting...');
  Welcome(Hosts);
  Give(ISP_NCN, P, SizeOf(P));
  SendLanguage(UCID, 0);
  StateChanged;
  Welcome(not Hosts);
end;

procedure TLfsGameEmulator.SetAdmin(UCID: Byte; Admin: boolean);
begin
  FConnections[UCID].Admin := Ord(Admin);
end;

procedure TLfsGameEmulator.Rename(UCID: Byte; const PlayerName: string);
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
  Give(ISP_CPR, P, SizeOf(P));
end;

procedure TLfsGameEmulator.SetControls(PLID: Byte; Flags: Word);
var
  P: IS_PFL;
begin
  FControls[PLID] := Flags;
  if not InRace(PLID) then exit;
  FPlayers[PLID].Flags := Flags;
  FillChar(P, SizeOf(P), 0);
  P.PLID := PLID;
  P.Flags := Flags;
  Give(ISP_PFL, P, SizeOf(P));
end;

procedure TLfsGameEmulator.RemoveConnection(UCID, Reason: Byte);
var
  P: IS_CNL;
  i: Integer;
begin
  if (UCID in FConnected) and OnServer and (Reason in [LEAVR_DISCO, LEAVR_KICKED]) then
    Say(Format('%s^8 %s (%s^8)', [PlayerName(UCID), iif(Reason = LEAVR_KICKED, 'was kicked', 'disconnected'),
      LfsStr(FConnections[UCID].UName)]));
  for i := 1 to 255 do
    if InRace(i) and (FPlayers[i].UCID = UCID) then PlayerOut(i);
  FillChar(P, SizeOf(P), 0);
  Exclude(FConnected, UCID);
  FButtons.TakeAway(UCID);
  P.UCID := UCID;
  P.Reason := Reason;
  P.Total := CountOf(FConnected);
  Give(ISP_CNL, P, SizeOf(P));
  StateChanged;
end;

procedure TLfsGameEmulator.AddPlayer(PLID, UCID: Byte; const PlayerName, Car: string; InRace, AI: boolean);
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
procedure TLfsGameEmulator.AddPlayer(Player: IS_NPL; InRace: boolean);
var
  Request: IS_NPL;
begin
  Player.Flags := Player.Flags or FControls[Player.PLID];
  if InRace or (FIsiFlags and ISF_REQ_JOIN = 0) then
    begin
      PlayerIn(Player, InRace);
      exit;
    end;
  FWaiting := Player;
  Request := Player;
  Request.NumP := 0;
  Give(ISP_NPL, Request, SizeOf(Request));
  Process;
  if FWaiting.PLID = 0 then exit;
  FWaiting.PLID := 0;
  PlayerIn(Player, false);
end;

procedure TLfsGameEmulator.JoinAnswered(const Packet: IS_JRR);
var
  Player: IS_NPL;
begin
  if (FWaiting.PLID = 0) or (FWaiting.UCID <> Packet.UCID) then exit;
  Player := FWaiting;
  FWaiting.PLID := 0;
  if Packet.JRRAction = JRR_SPAWN then PlayerIn(Player, false);
end;

procedure TLfsGameEmulator.PlayerIn(Player: IS_NPL; InRace: boolean);
var
  Car: string;
begin
  // A car back from the pits has the number it had
  if not (Player.PLID in FJoined) then
    begin
      Include(FJoined, Player.PLID);
      SetLength(FGrid, Length(FGrid) + 1);
      FGrid[High(FGrid)] := Player.PLID;
      if Player.PLID > FLastPLID then FLastPLID := Player.PLID;
    end;
  FillChar(FStates[Player.PLID].Handicap, SizeOf(PlayerHCap), 0);
  Car := LfsCarName(Player.CName);
  Player.NumP := CountOf(FJoined);
  if (Player.UCID in FConnected) and (FConnections[Player.UCID].Flags and NCN_REMOTE <> 0) then
    Player.PType := Player.PType or PTYPE_REMOTE;
  // As it was chosen, before the car joins
  if (Player.PType and PTYPE_AI = 0) and OnServer and Hosts and (LfsCarName(FSelected[Player.UCID].CName) <> Car) then
    begin
      Move(Player.CName, FSelected[Player.UCID].CName, SizeOf(Player.CName));
      FSelected[Player.UCID].UCID := Player.UCID;
      if not InRace then Give(ISP_SLC, FSelected[Player.UCID], SizeOf(IS_SLC));
    end;
  if not InRace and (FRaceInProg <> 0) then
    begin
      Player.RIFlags := Player.RIFlags or RIF_LATE_START;
      Say(Format('%s^8 left the pits (%s)', [LfsStr(Player.PName), Car]));
    end;
  // What helps an AI driver
  if (Player.PType and PTYPE_AI <> 0) and (Player.Flags = 0) then Player.Flags := PIF_LEFTSIDE or PIF_AUTOCLUTCH;
  FPlayers[Player.PLID] := Player;
  Player.ReqI := Ord(InRace);
  Give(ISP_NPL, Player, SizeOf(Player));
  if not InRace then SendSetup(Player.PLID);
  if (FRaceInProg <> 0) and ((FViewed = 0) or IsOwn(Player.PLID)) then FViewed := CarToView;
  StateChanged;
end;

// The car is out of the race, whoever took it there
procedure TLfsGameEmulator.CarGone(PLID: Byte);
var
  i, Kept: Integer;
begin
  FDrivers.Happened(ecPlayerLeft, PLID);
  Exclude(FJoined, PLID);
  Kept := 0;
  for i := 0 to High(FGrid) do
    if FGrid[i] <> PLID then
      begin
        FGrid[Kept] := FGrid[i];
        Inc(Kept);
      end;
  SetLength(FGrid, Kept);
  // Nothing of it for the next car with its PLID
  FillChar(FLast[PLID], SizeOf(FLast[PLID]), 0);
  FillChar(FMoves[PLID], SizeOf(FMoves[PLID]), 0);
  FillChar(FStates[PLID], SizeOf(FStates[PLID]), 0);
  if PLID = FViewed then FViewed := CarToView;
end;

procedure TLfsGameEmulator.PlayerOut(PLID: Byte);
var
  P: IS_PLL;
begin
  CarGone(PLID);
  FillChar(P, SizeOf(P), 0);
  P.PLID := PLID;
  Give(ISP_PLL, P, SizeOf(P));
end;

procedure TLfsGameEmulator.RemovePlayer(PLID: Byte);
begin
  if InRace(PLID) then Say(DriverName(PLID) + '^8 joined the spectators');
  PlayerOut(PLID);
  StateChanged;
end;

// Of a car that joins now: the next number, the lowest free one once LFS has none left; 0 without any
function TLfsGameEmulator.NextPLID: Byte;
begin
  Result := FLastPLID + 1;
  if Result < 255 then exit;
  Result := 1;
  while (Result < 255) and InRace(Result) do
    Inc(Result);
  if Result = 255 then Result := 0;
end;

// The cars First begin, the others follow in the order they had
procedure TLfsGameEmulator.OrderGrid(const First: array of Byte);
var
  Before: array of Byte;
  Placed: TLfsEmulatorIds;
  i: Integer;

  procedure Put(PLID: Byte);
  begin
    if (PLID in Placed) or not (PLID in FJoined) then exit;
    Include(Placed, PLID);
    SetLength(FGrid, Length(FGrid) + 1);
    FGrid[High(FGrid)] := PLID;
  end;

begin
  SetLength(Before, Length(FGrid));
  for i := 0 to High(Before) do
    Before[i] := FGrid[i];
  FGrid := nil;
  Placed := [];
  for i := 0 to High(First) do
    Put(First[i]);
  for i := 0 to High(Before) do
    Put(Before[i]);
end;

// The order of the start a program wants (IS_REO): in the race setup screen at once; in a race for the one about to start,
// once LFS has told of it (SMALL_VTA), and for nothing before that
procedure TLfsGameEmulator.OrderGiven(const Packet: IS_REO);
var
  Order: array of Byte;
  i: Integer;
begin
  SetLength(Order, Min(Packet.NumP, REO_MAX_PLAYERS));
  for i := 0 to High(Order) do
    Order[i] := Packet.PLID[i];
  if FRaceInProg = 0 then OrderGrid(Order)
  else if FVote <> VOTE_NONE then
    begin
      SetLength(FGivenGrid, Length(Order));
      for i := 0 to High(Order) do
        FGivenGrid[i] := Order[i];
    end;
end;

// The grid for what follows a race: as the program gave it, else by the order of the start that is set, from the results
procedure TLfsGameEmulator.GridByResults;
var
  Order: array of Byte;
  i, Place, Other, Row: Integer;
  Swapped: Byte;
begin
  if Length(FGivenGrid) > 0 then
    begin
      OrderGrid(FGivenGrid);
      FGivenGrid := nil;
      exit;
    end;
  if FStartOrder in [StartByFinish, StartReverse] then
    begin
      for Place := 0 to High(FResults) do
        for i := 0 to High(FResults) do
          if (FResults[i].ResultNum = Place) and (FResults[i].PLID <> 0) then
            begin
              SetLength(Order, Length(Order) + 1);
              Order[High(Order)] := FResults[i].PLID;
            end;
      if Order = nil then exit;
      OrderGrid(Order);
    end;
  if not (FStartOrder in [StartReverse, StartRandom]) then exit;
  Row := FDrivers.Seed;
  for i := High(FGrid) downto 1 do
    begin
      if FStartOrder = StartRandom then Other := Trunc((NextChance(Row) + 1) / 2 * i) else Other := High(FGrid) - i;
      if (FStartOrder = StartReverse) and (Other >= i) then break;
      Swapped := FGrid[i];
      FGrid[i] := FGrid[Other];
      FGrid[Other] := Swapped;
    end;
end;

procedure TLfsGameEmulator.StartRace(RaceLaps, QualMins: Byte);
var
  i: Integer;
begin
  ForgetVote;
  if FRaceInProg <> 0 then GridByResults;
  // The other one of them stays as it is set
  if QualMins > 0 then FQualMins := QualMins else FRaceLaps := RaceLaps;
  FRaceInProg := 1 + Ord(QualMins > 0);
  FInterval := 0;
  FResults := nil;
  FFinishers := 0;
  FillChar(FLast, SizeOf(FLast), 0);
  for i := 1 to High(FStates) do
    begin
      FStates[i].Penalty := PENALTY_NONE;
      FStates[i].Stops := 0;
      FStates[i].Drives := false;
      FPlayers[i].RIFlags := FPlayers[i].RIFlags and not RIF_LATE_START;
    end;
  FRaceBegan := LfsClockTime;
  FViewed := CarToView;
  FCamera := VIEW_DRIVER;
  SendOrder(0);
  SendRace(0);
  StateChanged(true);
  for i := 1 to High(FSetups) do
    SendSetup(i);
  FDrivers.Happened(ecRaceStart);
end;

// Back in the race setup screen. A server keeps the results until the next race
procedure TLfsGameEmulator.EndRace;
begin
  ForgetVote;
  GridByResults;
  FRaceInProg := 0;
  FViewed := 0;
  if not OnServer then
    begin
      FResults := nil;
      FFinishers := 0;
    end;
  FAnswers.Tiny(TINY_REN, 0);
  StateChanged(true);
end;

// What was decided by a vote, a host's command too, comes a moment after LFS has told of it
procedure TLfsGameEmulator.Vote(Action, UCID: Byte);
var
  P: IS_VTN;
begin
  FillChar(P, SizeOf(P), 0);
  P.UCID := UCID;
  P.Action := Action;
  Give(ISP_VTN, P, SizeOf(P));
  FAnswers.Small(SMALL_VTA, 0, Action);
  FVote := Action;
  FGivenGrid := nil;
  FVoteTimer.Enabled := false;
  FVoteTimer.Interval := iif(OnServer, 3000, 1000);
  FVoteTimer.Enabled := true;
end;

// Also when a race begins or ends otherwise in the meantime
procedure TLfsGameEmulator.ForgetVote;
begin
  FVote := VOTE_NONE;
  FVoteTimer.Enabled := false;
end;

procedure TLfsGameEmulator.CancelVote;
begin
  if FVote = VOTE_NONE then exit;
  ForgetVote;
  FAnswers.Tiny(TINY_VTC, 0);
end;

procedure TLfsGameEmulator.VoteDone(Sender: TObject);
var
  Action: Byte;
begin
  Action := FVote;
  CancelVote;
  case Action of
    VOTE_END: EndRace;
    VOTE_RESTART: StartRace(FRaceLaps);
    VOTE_QUALIFY: StartRace(0, FQualMins);
  end;
end;

procedure TLfsGameEmulator.Lap(PLID: Byte; LapTime, TotalTime: Cardinal; LapsDone: Word; Fuel: Double);
var
  P: IS_LAP;
begin
  FillChar(P, SizeOf(P), 0);
  P.PLID := PLID;
  P.LTime := LapTime;
  P.ETime := TotalTime;
  P.LapsDone := LapsDone;
  P.Flags := FPlayers[PLID].Flags;
  P.Penalty := FStates[PLID].Penalty;
  P.NumStops := FStates[PLID].Stops;
  P.Fuel200 := FuelByte(Fuel, 2);
  Give(ISP_LAP, P, SizeOf(P));
end;

procedure TLfsGameEmulator.Split(PLID, Number: Byte; SplitTime, TotalTime: Cardinal; Fuel: Double);
var
  P: IS_SPX;
begin
  FillChar(P, SizeOf(P), 0);
  P.PLID := PLID;
  P.Split := Number;
  P.STime := SplitTime;
  P.ETime := TotalTime;
  P.Penalty := FStates[PLID].Penalty;
  P.NumStops := FStates[PLID].Stops;
  P.Fuel200 := FuelByte(Fuel, 2);
  Give(ISP_SPX, P, SizeOf(P));
end;

procedure TLfsGameEmulator.Pit(PLID: Byte; LapsDone: Word; Stops: Byte; FuelAdded: Double; const Tyres: array of Byte;
  Work: Cardinal);
var
  P: IS_PIT;
  i: Integer;
begin
  FillChar(P, SizeOf(P), 0);
  P.PLID := PLID;
  P.LapsDone := LapsDone;
  P.Flags := FPlayers[PLID].Flags;
  P.Penalty := FStates[PLID].Penalty;
  P.NumStops := Stops;
  FStates[PLID].Stops := Stops;
  P.FuelAdd := FuelByte(FuelAdded, 1);
  for i := 0 to High(P.Tyres) do
    if i <= High(Tyres) then P.Tyres[i] := Tyres[i] else P.Tyres[i] := NOT_CHANGED;
  P.Work := Work;
  Give(ISP_PIT, P, SizeOf(P));
end;

procedure TLfsGameEmulator.PitEnd(PLID: Byte; StopTime: Cardinal);
var
  P: IS_PSF;
begin
  FillChar(P, SizeOf(P), 0);
  P.PLID := PLID;
  P.STime := StopTime;
  Give(ISP_PSF, P, SizeOf(P));
end;

procedure TLfsGameEmulator.PitLane(PLID, Fact: Byte);
var
  P: IS_PLA;
begin
  FillChar(P, SizeOf(P), 0);
  P.PLID := PLID;
  P.Fact := Fact;
  Give(ISP_PLA, P, SizeOf(P));
end;

procedure TLfsGameEmulator.Penalty(PLID, OldPenalty, NewPenalty, Reason: Byte);
var
  P: IS_PEN;
begin
  FillChar(P, SizeOf(P), 0);
  P.PLID := PLID;
  P.OldPen := OldPenalty;
  P.NewPen := NewPenalty;
  P.Reason := Reason;
  FStates[PLID].Penalty := NewPenalty;
  Give(ISP_PEN, P, SizeOf(P));
  if (Reason = PENR_ADMIN) and (OldPenalty or NewPenalty <> 0) and (NewPenalty < PENALTY_NUM) and
    (PenaltyTexts[NewPenalty] <> '') then Say(Format('%s^8 : %s', [DriverName(PLID), PenaltyTexts[NewPenalty]]));
end;

// The connection and the car (0: none) of a user name, else of the player name of a car; -1 for nobody
procedure TLfsGameEmulator.FindDriver(const Name: string; out UCID, PLID: Integer);
var
  i: Integer;
begin
  UCID := -1;
  PLID := 0;
  if Name = '' then exit;
  for i := 0 to High(FConnections) do
    if (i in FConnected) and SameText(LfsStr(FConnections[i].UName), Name) then UCID := i;
  for i := 1 to High(FPlayers) do
    if InRace(i) and (FPlayers[i].PType and PTYPE_AI = 0) and (FPlayers[i].UCID = UCID) then PLID := i;
  if UCID >= 0 then exit;
  for i := 1 to High(FPlayers) do
    if InRace(i) and SameText(LfsColorless(DriverName(i)), Name) then PLID := i;
end;

// What became of a command
procedure TLfsGameEmulator.Report(const Line: string; UCID, Outcome: Byte);
var
  P: IS_ACR;
begin
  FillChar(P, SizeOf(P), 0);
  P.UCID := UCID;
  P.Admin := FConnections[UCID].Admin;
  P.Result := Outcome;
  LfsSetStr(P.Text, Line);
  Give(ISP_ACR, P, SizeOf(P) - SizeOf(P.Text) + LfsTextSize(P.Text));
end;

// A command that sets the race, by its place from cmLaps on: the Result of its IS_ACR. LFS 0.8 has no weather to choose,
// one before takes it in its race setup screen alone, the last one there is for any above
function TLfsGameEmulator.SetRace(Command: Integer; const Value: string): Byte;
var
  Number: Integer;

  function Within(Least, Most: Integer): boolean;
  begin
    Result := (Number >= Least) and (Number <= Most);
  end;

  procedure TakeLength(Laps, Minutes: Integer);
  begin
    FRaceLaps := LfsRaceLaps(Laps, Minutes);
    FDrivers.Happened(ecRaceLength);
  end;

begin
  Result := ACR_PROCESSED;
  Number := StrToIntDef(Value, -1);
  case TCommand(Command) of
    cmLaps: if Within(0, 1000) then TakeLength(Number, 0) else Result := ACR_REJECTED;
    cmHours: if Within(1, 48) then TakeLength(0, Number * 60) else Result := ACR_REJECTED;
    cmQual: if Within(0, 240) then FQualMins := Number else Result := ACR_REJECTED;
    cmWind: if Within(0, 2) then FWind := Number else Result := ACR_REJECTED;
    cmWeather:
      if FLfsVersion >= '0.8' then Result := ACR_UNKNOWN
      else if Number < 1 then Result := ACR_REJECTED
      else if FRaceInProg = 0 then FWeather := Min(Number, 3) - 1;
    cmStart:
      begin
        Number := AnsiIndexText(Value, StartOrders);
        if Number >= 0 then FStartOrder := Number else Result := ACR_REJECTED;
      end;
    cmMidRace..cmCruise:
      begin
        Number := AnsiIndexText(Value, NoYes);
        if Number < 0 then Result := ACR_REJECTED
        else
          Change(FRaceFlags, FRaceFlags.Value and not CommandFlags[TCommand(Command)] or
            CommandFlags[TCommand(Command)] * Cardinal(Number));
      end;
  end;
end;

// A command of CommandNames is done, for a host or an admin of its server; LFS tells first what became of it, and before
// that what it writes about it. It refuses one about nobody, but for /kick and /ban, which take any name
procedure TLfsGameEmulator.Obey(const Line: string; UCID: Byte);
var
  Index, User, PLID: Integer;
  Command: TCommand;
  Word, Value, Name, Last: string;
  Way: Char;
  Outcome: Byte;
  Cars: Cardinal;
  Handicap: IS_PLH;

  // A command that LFS takes in its race setup screen alone
  procedure NeedSetup;
  begin
    if FRaceInProg = 0 then exit;
    Outcome := ACR_REJECTED;
    Say('Command for race setup screen');
  end;

begin
  SplitCommand(Line, Word, Value, Way);
  Index := AnsiIndexText(Word, CommandNames);
  if Index < 0 then exit;
  Command := TCommand(Index);
  if not Hosts or (UCID <> 0) and (FConnections[UCID].Admin = 0) then
    begin
      Report(Line, UCID, ACR_REJECTED);
      exit;
    end;
  Outcome := ACR_PROCESSED;
  User := -1;
  PLID := 0;
  Name := Value;
  if Command in [cmBan, cmMass, cmRestriction] then SplitLast(Value, Name, Last);
  if not OnServer and (Command in ServerCommands) then Outcome := ACR_UNKNOWN
  else if (Value = '') and (Command < FirstWithoutValue) then
    begin
      Outcome := ACR_REJECTED;
      Say('This command needs a parameter');
    end
  else
    begin
      case Command of
        cmSpec..cmRestriction:
          begin
            FindDriver(Name, User, PLID);
            if Command in [cmKick, cmBan] then
              begin
                if User = 0 then Outcome := ACR_REJECTED;
              end
            else if PLID = 0 then Outcome := ACR_REJECTED;
          end;
        cmLaps..cmCruise: Outcome := SetRace(Ord(Command), Value);
        cmTrack: if not IsTrack(Value) then Outcome := ACR_REJECTED;
        cmCars:
          if not ReadCars(Value, Cars) then Outcome := ACR_REJECTED
          else if Way = '+' then Change(FAllowedCars, FAllowedCars.Value or Cars)
          else if Way = '-' then Change(FAllowedCars, FAllowedCars.Value and not Cars)
          else Change(FAllowedCars, Cars);
        cmMods: if not SetMods(Value, Way) then Outcome := ACR_REJECTED;
        cmMessage: Say(Value);
        cmQualify: if FQualMins = 0 then Say('Can''t qualify - Not enabled');
      end;
      if Outcome = ACR_REJECTED then Say('Parameter is not valid');
      if Command = cmClear then NeedSetup;
    end;
  if Outcome = ACR_UNKNOWN then Say('Unknown command');
  Report(Line, UCID, Outcome);
  if Outcome <> ACR_PROCESSED then exit;
  case Command of
    // LFS writes nothing of a guest its host sends there
    cmSpec:
      if FPlayers[PLID].PType and PTYPE_REMOTE = 0 then RemovePlayer(PLID) else PlayerOut(PLID);
    cmKick: if User > 0 then RemoveConnection(User, LEAVR_KICKED);
    cmBan: if User > 0 then RemoveConnection(User, LEAVR_BANNED);
    // On the grid it is for nothing
    cmDriveThrough..cmClearPenalty:
      if FDrivers.StartsIn <= 0 then Penalty(PLID, FStates[PLID].Penalty, GivenPenalties[Command], PENR_ADMIN);
    cmPitLane: Say(DriverName(PLID) + '^8 returned to the pit lane');
    cmMass, cmRestriction:
      begin
        FillChar(Handicap, SizeOf(Handicap), 0);
        Handicap.NumP := 1;
        Handicap.HCaps[0].PLID := PLID;
        Handicap.HCaps[0].Flags := iif(Command = cmMass, 1, 2);
        if Command = cmMass then Handicap.HCaps[0].H_Mass := EnsureRange(StrToIntDef(Last, 0), 0, 200)
        else Handicap.HCaps[0].H_TRes := EnsureRange(StrToIntDef(Last, 0), 0, 50);
        GiveHandicaps(Handicap);
      end;
    cmTrack: if FRaceInProg = 0 then Track := UpperCase(Value);
    // From the race setup screen it starts as when all are ready, but not without a car
    cmRestart, cmQualify:
      if (Command = cmRestart) or (FQualMins > 0) then
        if FRaceInProg <> 0 then Vote(iif(Command = cmRestart, VOTE_RESTART, VOTE_QUALIFY), UCID)
        else if FJoined <> [] then
          if Command = cmRestart then StartRace(FRaceLaps) else StartRace(0, FQualMins);
    cmEnd: if FRaceInProg <> 0 then Vote(VOTE_END, UCID);
    cmCancelVote: CancelVote;
    cmClear:
      begin
        for PLID := 1 to 255 do
          if InRace(PLID) then CarGone(PLID);
        FAnswers.Tiny(TINY_CLR, 0);
      end;
    cmClearLayout: ClearLayout;
  end;
  StateChanged;
end;

procedure TLfsGameEmulator.Finish(PLID: Byte; RaceTime, BestLap: Cardinal; LapsDone: Word; Stops: Byte);
var
  P: IS_FIN;
begin
  FillChar(P, SizeOf(P), 0);
  P.PLID := PLID;
  P.TTime := RaceTime;
  P.BTime := BestLap;
  P.LapsDone := LapsDone;
  P.NumStops := Stops;
  P.Flags := FPlayers[PLID].Flags;
  Give(ISP_FIN, P, SizeOf(P));
  Inc(FFinishers);
  StateChanged;
end;

// The results so far, one for each driver; those of a qualifying by the best lap
procedure TLfsGameEmulator.KeepResult(const Packet: IS_RES);
var
  i, j, At: Integer;
begin
  At := Length(FResults);
  for i := 0 to High(FResults) do
    if (Packet.PLID <> 0) and (FResults[i].PLID = Packet.PLID) then At := i;
  if At > High(FResults) then SetLength(FResults, At + 1);
  FResults[At] := Packet;
  if FRaceInProg <> 2 then exit;
  FFinishers := Length(FResults);
  for i := 0 to High(FResults) do
    begin
      At := 0;
      for j := 0 to High(FResults) do
        if (FResults[j].BTime < FResults[i].BTime) or (FResults[j].BTime = FResults[i].BTime) and (j < i) then Inc(At);
      FResults[i].ResultNum := At;
    end;
end;

procedure TLfsGameEmulator.RaceResult(PLID: Byte; const PlayerName, Car: string; Position: Byte; RaceTime,
  BestLap: Cardinal;
  LapsDone: Word; PenaltySeconds: Word; Disqualified: boolean);
var
  P: IS_RES;
begin
  FillChar(P, SizeOf(P), 0);
  P.PLID := PLID;
  if InRace(PLID) then
    begin
      if FPlayers[PLID].PType and PTYPE_AI = 0 then
        Move(FConnections[FPlayers[PLID].UCID].UName, P.UName, SizeOf(P.UName));
      Move(FPlayers[PLID].Plate, P.Plate, SizeOf(P.Plate));
      P.Flags := FPlayers[PLID].Flags;
      P.NumStops := FStates[PLID].Stops;
    end;
  LfsSetStr(P.PName, PlayerName);
  LfsSetCarName(P.CName, Car);
  P.TTime := RaceTime;
  P.BTime := BestLap;
  P.LapsDone := LapsDone;
  P.PSeconds := PenaltySeconds;
  if Disqualified then P.Confirm := CONF_DISQ else P.Confirm := CONF_CONFIRMED;
  if Position = 0 then P.ResultNum := 255 else P.ResultNum := Position - 1;
  KeepResult(P);
  P.NumRes := Max(Length(FResults), FFinishers);
  Give(ISP_RES, P, SizeOf(P));
  if (FRaceInProg = 1) and (Position > 0) and not Disqualified then
    Say(Format('%s^8 %s', [PlayerName, iif(Position = 1, 'won the race', 'finished ' + PlaceText(Position))]));
  StateChanged;
end;

// Car 1 is where it was told of last, car 2 stands 2 m beside it, on the side it is on (north when nobody knows): each
// heads for the other, or away from it
procedure TLfsGameEmulator.Contact(PLID1, PLID2: Byte; ClosingSpeed, Approach1, Approach2: Double);
var
  X, Y, Side: Double;

  function CarAt(PLID: Byte; X, Y, Speed, Toward: Double): CompCar;
  begin
    if Speed < 0 then Toward := Toward + 180;
    Result := LfsEmulatorCar(PLID, X, Y, Abs(Speed) * 3.6, Toward, Toward, 0, 0, 0, FLast[PLID].Info);
  end;

  // A quarter turn, so that the speeds toward each other stay those given
  function SideOf(const A, B: CompCar): Double;
  begin
    Result := 0;
    if (A.PLID <> 0) and (B.PLID <> 0) and ((A.X <> B.X) or (A.Y <> B.Y)) then
      Result := Round(ArcTan2(1.0 * A.X - B.X, 1.0 * B.Y - A.Y) / (Pi / 2)) * 90;
  end;

begin
  if PLID1 > PLID2 then
    begin
      Contact(PLID2, PLID1, ClosingSpeed, Approach2, Approach1);
      exit;
    end;
  Side := SideOf(FLast[PLID1], FLast[PLID2]);
  X := FLast[PLID1].X / 65536;
  Y := FLast[PLID1].Y / 65536;
  CarsTouch(CarAt(PLID1, X, Y, Approach1, Side),
    CarAt(PLID2, X - 2 * Sin(DegToRad(Side)), Y + 2 * Cos(DegToRad(Side)), Approach2, Side + 180), ClosingSpeed);
end;

// LFS names the car with the lower PLID first
procedure TLfsGameEmulator.CarsTouch(const A, B: CompCar; ClosingSpeed: Double);

  function Touching(const Car: CompCar): CarContact;
  var
    There: CarContOBJ;
  begin
    There := ContactCar(Car, Car.X / 65536, Car.Y / 65536);
    FillChar(Result, SizeOf(Result), 0);
    Result.PLID := Car.PLID;
    Result.Info := Car.Info and not (CCI_FIRST or CCI_LAST);
    Result.Speed := There.Speed;
    Result.Direction := There.Direction;
    Result.Heading := There.Heading;
    Result.X := There.X;
    Result.Y := There.Y;
    FDrivers.TellControls(Car.PLID, Result);
  end;

var
  P: IS_CON;
begin
  if FIsiFlags and ISF_CON = 0 then exit;
  if A.PLID > B.PLID then
    begin
      CarsTouch(B, A, ClosingSpeed);
      exit;
    end;
  FillChar(P, SizeOf(P), 0);
  P.SpClose := Round(ClosingSpeed * 10);
  P.Time := RaceTime;
  P.A := Touching(A);
  P.B := Touching(B);
  Give(ISP_CON, P, SizeOf(P));
end;

procedure TLfsGameEmulator.ObjectHit(PLID: Byte; ClosingSpeed, X, Y: Double);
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
  P.Time := RaceTime;
  P.C := ContactCar(FLast[PLID], X, Y);
  P.C.Speed := Round(ClosingSpeed);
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
  Give(ISP_OBH, P, SizeOf(P));
end;

procedure TLfsGameEmulator.HotlapViolation(PLID, Kind, Speed: Byte; X, Y: Double);
var
  P: IS_HLV;
begin
  if FIsiFlags and ISF_HLV = 0 then exit;
  FillChar(P, SizeOf(P), 0);
  P.PLID := PLID;
  P.HLVC := Kind;
  P.Time := RaceTime;
  P.C := ContactCar(FLast[PLID], X, Y);
  P.C.Speed := Speed;
  Give(ISP_HLV, P, SizeOf(P));
end;

procedure TLfsGameEmulator.CarReset(PLID: Byte);
var
  P: IS_CRS;
begin
  FillChar(P, SizeOf(P), 0);
  P.PLID := PLID;
  Give(ISP_CRS, P, SizeOf(P));
end;

procedure TLfsGameEmulator.CarUpdate(const Cars: array of CompCar);
var
  i: Integer;
begin
  for i := 0 to High(Cars) do
    begin
      if FLast[Cars[i].PLID].PLID <> 0 then CrossObjects(FLast[Cars[i].PLID], Cars[i]);
      ToldOfCar(FLast[Cars[i].PLID], Cars[i], Cars);
      FLast[Cars[i].PLID] := Cars[i];
    end;
  if FIsiFlags and ISF_MCI <> 0 then GiveCars(Cars, 0);
  if FIsiFlags and ISF_NLP <> 0 then GiveNodes(Cars, 0);
end;

// What LFS tells of a car beside its update: its flags, and that it started or stopped, which it is slow to tell again
procedure TLfsGameEmulator.ToldOfCar(const Was, Now: CompCar; const Cars: array of CompCar);
const
  MetrePerSecond = 32768 / 100;
var
  Flag: IS_FLG;
  State: IS_CSC;
  i: Integer;

  // The car a blue flag is shown for: the nearest one with more laps
  function Behind: Byte;
  var
    i: Integer;
    Nearest: Extended;
  begin
    Result := 0;
    Nearest := MaxInt;
    for i := 0 to High(Cars) do
      if (Cars[i].Lap > Now.Lap) and (LfsCarDistance(Cars[i], Now) < Nearest) then
        begin
          Nearest := LfsCarDistance(Cars[i], Now);
          Result := Cars[i].PLID;
        end;
  end;

begin
  FillChar(Flag, SizeOf(Flag), 0);
  Flag.PLID := Now.PLID;
  // IS_FLG has the numbers of the bits
  for i := CCI_BLUE to CCI_YELLOW do
    if (Now.Info xor Was.Info) and i <> 0 then
      begin
        Flag.Flag := i;
        Flag.OffOn := Ord(Now.Info and i <> 0);
        if i = CCI_BLUE then Flag.CarBehind := Behind else Flag.CarBehind := 0;
        Give(ISP_FLG, Flag, SizeOf(Flag));
      end;
  with FStates[Now.PLID] do
    begin
      if Drives = (Now.Speed > iif(Drives, 0.5, 1.0) * MetrePerSecond) then exit;
      Drives := not Drives;
      FillChar(State, SizeOf(State), 0);
      State.PLID := Now.PLID;
      State.CSCAction := iif(Drives, CSC_START, CSC_STOP);
      State.Time := RaceTime;
      State.C := ContactCar(Now, Now.X / 65536, Now.Y / 65536);
      Give(ISP_CSC, State, SizeOf(State));
    end;
end;

procedure TLfsGameEmulator.GiveCars(const Cars: array of CompCar; ReqI: Byte);
var
  P: IS_MCI;
  i: Integer;
begin
  FillChar(P, SizeOf(P), 0);
  P.ReqI := ReqI;
  for i := 0 to High(Cars) do
    begin
      P.Info[P.NumC] := Cars[i];
      if i = 0 then P.Info[0].Info := P.Info[0].Info or CCI_FIRST;
      if i = High(Cars) then P.Info[P.NumC].Info := P.Info[P.NumC].Info or CCI_LAST;
      Inc(P.NumC);
      if (P.NumC < MCI_MAX_CARS) and (i < High(Cars)) then continue;
      Give(ISP_MCI, P, SizeOf(P) - (MCI_MAX_CARS - P.NumC) * SizeOf(CompCar));
      P.NumC := 0;
    end;
end;

// The nodes and laps of the cars, all in one packet
procedure TLfsGameEmulator.GiveNodes(const Cars: array of CompCar; ReqI: Byte);
var
  P: IS_NLP;
  i: Integer;
begin
  if High(Cars) < 0 then exit;
  FillChar(P, SizeOf(P), 0);
  P.ReqI := ReqI;
  P.NumP := Min(Length(Cars), NLP_MAX_CARS);
  for i := 0 to P.NumP - 1 do
    begin
      P.Info[i].Node := Cars[i].Node;
      P.Info[i].Lap := Cars[i].Lap;
      P.Info[i].PLID := Cars[i].PLID;
      P.Info[i].Position := Cars[i].Position;
    end;
  Give(ISP_NLP, P, (SizeOf(P) - (NLP_MAX_CARS - P.NumP) * SizeOf(NodeLap) + 3) and not 3);
end;

// A car went from Was to Now: the InSim checkpoints it crossed and the InSim circles it came into or left on the way, in
// their order. Their Flags have half the width, or the radius, in metres
procedure TLfsGameEmulator.CrossObjects(const Was, Now: CompCar);
var
  Found: array of record
    Part: Double; // of the way
    Packet: IS_UCO;
  end;
  A, B, Centre: TLfsPoint;
  Way, Size, Aside, Half, X, Y, Heading, Before, After: Double;
  At: Single;
  i: Integer;

  procedure Add(Part: Double; Action: Byte);
  var
    k: Integer;
  begin
    if (Part <= 0) or (Part > 1) then exit;
    SetLength(Found, Length(Found) + 1);
    k := High(Found);
    while (k > 0) and (Found[k - 1].Part > Part) do
      begin
        Found[k] := Found[k - 1];
        Dec(k);
      end;
    Found[k].Part := Part;
    FillChar(Found[k].Packet, SizeOf(IS_UCO), 0);
    with Found[k].Packet do
      begin
        PLID := Now.PLID;
        UCOAction := Action;
        Time := RaceTime;
        C := ContactCar(Now, A.X + (B.X - A.X) * Part, A.Y + (B.Y - A.Y) * Part);
        Info := FObjects[i];
      end;
  end;

begin
  if FObjects = nil then exit;
  A := LfsPoint(Was.X / 65536, Was.Y / 65536);
  B := LfsPoint(Now.X / 65536, Now.Y / 65536);
  Way := LfsDistance(A, B);
  if Way = 0 then exit;
  for i := 0 to High(FObjects) do
    begin
      LfsObjectPlace(FObjects[i], X, Y, Heading);
      Heading := DegToRad(Heading);
      Size := FObjects[i].Flags shr 2 and 31;
      case FObjects[i].Index of
        MARSH_IS_CP:
          begin
            // Metres before it, below 0, and behind it
            Before := (A.Y - Y) * Cos(Heading) - (A.X - X) * Sin(Heading);
            After := (B.Y - Y) * Cos(Heading) - (B.X - X) * Sin(Heading);
            if (Before < 0) = (After < 0) then continue;
            Half := Before / (Before - After);
            Aside := (A.X + (B.X - A.X) * Half - X) * Cos(Heading) + (A.Y + (B.Y - A.Y) * Half - Y) * Sin(Heading);
            if Abs(Aside) <= Size then Add(Max(Half, 1E-9), IfThen(After > Before, UCO_CP_FWD, UCO_CP_REV));
          end;
        MARSH_IS_AREA:
          begin
            Centre := LfsPoint(X, Y);
            LfsProject(Centre, A, B, At);
            Aside := LfsDistance(Centre, LfsLerp(A, B, At));
            if Aside >= Size then continue;
            Half := Sqrt(Sqr(Size) - Sqr(Aside)) / Way;
            Add(At - Half, UCO_CIRCLE_ENTER);
            Add(At + Half, UCO_CIRCLE_LEAVE);
          end;
      end;
    end;
  for i := 0 to High(Found) do
    Give(ISP_UCO, Found[i].Packet, SizeOf(IS_UCO));
end;

// The car LFS views by itself: of a driver at this computer, of its own connection rather than of the host's, else the
// first there is
function TLfsGameEmulator.CarToView: Byte;
var
  i: Integer;
begin
  Result := 0;
  for i := 255 downto 1 do
    if IsOwn(i) and (not IsOwn(Result) or (FPlayers[i].UCID <> 0) or (FPlayers[Result].UCID = 0)) or
      InRace(i) and not IsOwn(Result) then Result := i;
end;

procedure TLfsGameEmulator.View(PLID: Byte);
begin
  if PLID = 0 then PLID := CarToView;
  FViewed := PLID;
  StateChanged;
end;

procedure TLfsGameEmulator.Gauges(const Packet: OutGaugePack);
begin
  if Wanted(ikGauge) then Put(ikGauge, Packet, SizeOf(Packet));
end;

// With every block, as with OutSim Opts 1ff in LFS's cfg.txt
procedure TLfsGameEmulator.Physics(const Data: TLfsOutSimData);
var
  Packet: AnsiString;
begin
  if not Wanted(ikSim) then exit;
  Packet := LfsOutSimPacket(Data);
  Put(ikSim, Packet[1], Length(Packet));
end;

procedure TLfsGameEmulator.AiInfo(Packet: IS_AII);
begin
  Give(ISP_AII, Packet, SizeOf(Packet));
end;

procedure TLfsGameEmulator.Setup(Packet: IS_SET);
begin
  if FIsiFlags and ISF_SET <> 0 then Give(ISP_SET, Packet, SizeOf(Packet));
end;

procedure TLfsGameEmulator.SetSetup(const Setup: IS_SET; Sent: boolean);
begin
  FSetups[Setup.PLID].Packet := Setup;
  FSetups[Setup.PLID].Sent := Sent;
  SendSetup(Setup.PLID);
end;

procedure TLfsGameEmulator.SendSetup(PLID: Byte);
begin
  if not FSetups[PLID].Sent or not InRace(PLID) or (FPlayers[PLID].PType and PTYPE_AI <> 0) or not Hosts or
    IsOwn(PLID) then exit;
  LfsSetCarName(FSetups[PLID].Packet.CName, CarName(PLID));
  Setup(FSetups[PLID].Packet);
end;

// As LFS: only the AI cars in the race
procedure TLfsGameEmulator.AiControlled(const Packet: IS_AIC; Len: Integer);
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
  for i := 0 to (Len - 4) div SizeOf(AIInputVal) - 1 do
    if Packet.Inputs[i].Input = CS_SEND_AI_INFO then SendAiInfo(Packet.PLID, Packet.ReqI);
end;

// Of an AI car at once, as asked for
procedure TLfsGameEmulator.SendAiInfo(PLID, ReqI: Byte);
var
  P: IS_AII;
begin
  if not InRace(PLID) or (FPlayers[PLID].PType and PTYPE_AI = 0) or not FDrivers.Info(PLID, P) then exit;
  P.ReqI := ReqI;
  AiInfo(P);
end;

// The car viewed and its camera, VIEW_ANOTHER for one that stays. A free view stays too
procedure TLfsGameEmulator.CameraSet(PLID, InGameCam: Byte);
begin
  if InGameCam < VIEW_MAX then FCamera := InGameCam;
  if InRace(PLID) then FViewed := PLID;
  StateChanged;
end;

// The car is reset and stands at its new place, and an update tells it: at once, or the next one of a driven car
procedure TLfsGameEmulator.CarMoved(const Packet: IS_JRR);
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
      FLast[Packet.PLID].PLID := 0; // it drives no way there: nothing is crossed
      if FDrivers.Place(Packet.PLID, FMoves[Packet.PLID]) then exit;
      Car := LfsEmulatorCar(Packet.PLID, X, Y, 0, Heading, Heading, Max(1, FLast[Packet.PLID].Lap),
        FLast[Packet.PLID].Position, FLast[Packet.PLID].Node, FLast[Packet.PLID].Info and not (CCI_FIRST or CCI_LAST));
    end;
  CarUpdate(Car);
end;

// Those of a layout by their number only, not by which of the three kinds they are. An Index that is none of them does
// nothing, whatever the action, as in LFS
procedure TLfsGameEmulator.LightsSet(const Packet: IS_OCO);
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
procedure TLfsGameEmulator.ObjectsSet(const Packet: IS_AXM);
var
  i, j, At: Integer;
  Echo: IS_AXM;
begin
  if Packet.PMOAction = PMO_CLEAR_ALL then ClearLayout;
  if not (Packet.PMOAction in [PMO_ADD_OBJECTS, PMO_DEL_OBJECTS]) then exit;
  // LFS tells a program that asks for it what is put and taken, its own too, whether it can be done or not
  Echo := Packet;
  Echo.ReqI := 0;
  if FIsiFlags and ISF_AXM_EDIT <> 0 then
    Give(ISP_AXM, Echo, SizeOf(Echo) - (AXM_MAX_OBJECTS - Echo.NumO) * SizeOf(ObjectInfo));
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
      else if (Packet.PMOAction = PMO_ADD_OBJECTS) and (FObjects[At].Index = Packet.Info[i].Index) then
        Say('Can''t add : matching object')
      else if (Packet.PMOAction = PMO_DEL_OBJECTS) and (At >= 0) and
        CompareMem(@FObjects[At], @Packet.Info[i], SizeOf(ObjectInfo)) then
        begin
          for j := At to High(FObjects) - 1 do
            FObjects[j] := FObjects[j + 1];
          SetLength(FObjects, High(FObjects));
        end;
    end;
end;

function TLfsGameEmulator.ObjectCount: Integer;
begin
  Result := Length(FObjects);
end;

function TLfsGameEmulator.GetObject(Index: Integer): ObjectInfo;
begin
  Result := FObjects[Index];
end;

function TLfsGameEmulator.Lights(Number: Integer): Integer;
begin
  if (Number < 0) or (Number >= High(FLights)) then Number := High(FLights);
  Result := FLights[Number];
end;

function TLfsGameEmulator.IsFreeCamera(out Packet: IS_CPP): boolean;
begin
  Packet := FFreeCamera;
  Result := FFreeCamera.Flags and ISS_SHIFTU <> 0;
end;

function TLfsGameEmulator.Moved(PLID: Byte): TLfsEmulatorMove;
begin
  Result := FMoves[PLID];
end;

function TLfsGameEmulator.AiInput(PLID, Input: Byte): Integer;
begin
  Result := FAiInputs[PLID][Input] - 1;
end;

procedure TLfsGameEmulator.TypeLine(const Text: string; UCID: Byte);
var
  Command: IS_III;
begin
  if LfsInSimCommand(TypedText(Text), UCID, Command) then
    begin
      Command.PLID := CarOf(UCID);
      Give(ISP_III, Command, SizeOf(Command) - SizeOf(Command.Msg) + LfsTextSize(Command.Msg));
    end
  // Seen by the programs of this computer alone
  else if SameText(Copy(Text, 1, 3), '/o ') then Say(Copy(Text, 4, MaxInt), MSO_O, UCID)
  else if Copy(Text, 1, 1) = '/' then
    begin
      if FObeyCommands then Obey(Text, UCID);
    end
  else Say(Text, iif((FPrefix <> #0) and (Copy(Text, 1, 1) = Char(FPrefix)), MSO_PREFIX, MSO_USER), UCID);
end;

procedure TLfsGameEmulator.Click(ClickID: Integer; CFlags, UCID: Byte);
var
  B: TLfsShownButton;
  P: IS_BTC;
begin
  B := NeedButton(ClickID, UCID);
  P := LfsButtonClick(B, UCID, CFlags);
  if B.MaxChars > 0 then exit; // LFS opens its dialog, and tells nothing yet
  Give(ISP_BTC, P, SizeOf(P));
end;

procedure TLfsGameEmulator.TypeIn(ClickID: Integer; const Text: string; UCID: Byte);
var
  P: IS_BTT;
begin
  P := LfsButtonTyped(NeedButton(ClickID, UCID), UCID, Text);
  Give(ISP_BTT, P, SizeOf(P));
end;

const
  TimeStep = 20; // ms of a step
  GridTime = 10000; // ms from the start of a race to the green light, and to that of a qualifying
  QualifyingTime = 3000;
  PlacesTime = 1000; // ms before LFS tells the first positions
  ResultTime = 1000; // ms from the last car over the line to the results
  GridFirst = 5; // metres from the first car to the finish line
  GridRow = 8; // and from one car to the next
  LaneCentre = 1.8; // metres from the middle of the road to a car's place in its half
  // Cars LFS told of as touching were 4 to 4.8 m from each other nose to tail, some 2 m side by side
  CarHalf = 1; // half the width of a car
  CarLength = 4.2;
  CarRoom = 2; // metres a driver leaves to the car before it
  LookAhead = 10; // and before it that it looks for a slower one, more when it comes near fast
  Pushing = 0; // FPush from which it misjudges them; at 1 it is wrong by so many metres and m/s, and sees no car early
  Misjudged = 6;
  MisjudgedSpeed = 3;
  RoomBeside = 0.3; // metres left to a car beside it, less by so many
  MisjudgedBeside = 1;
  LaneTime = 2; // seconds it counts with to change to the other half
  Slower = 0.003; // part of the speed another one is slower by to be overtaken
  Overtaking = 0.02; // and that a driver is faster by meanwhile
  Bounce = 0.2; // of the speed two cars touch with they part again with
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
  Result := NextChance(FRandom);
end;

// The part of the lap's speed it drives at alone
function TLfsDrivenCar.LapPace: Double;
begin
  Result := FPace * (1 + LapPart * FPush);
end;

// 0 to 1, how wrong it is about other cars
function TLfsDrivenCar.Misjudges: Double;
begin
  Result := Max(0, FPush - Pushing) / (1 - Pushing);
end;

// Metres it leaves to another car: below 0 it takes itself for further away than it is
function TLfsDrivenCar.Room: Double;
begin
  Result := CarRoom - Misjudges * Misjudged;
end;

// So far to the right of a place, but not off the road
function OnRoad(const P: TLfsLapPoint; Right: Double): Double;
begin
  Result := Max(P.Left + CarHalf, Min(P.Right - CarHalf, Right));
end;

// How far to the right of a place that is
function RightOf(const P: TLfsLapPoint; Lane: TLfsEmulatorLane): Double;
const
  FromMiddle: array[elRight..elLeft] of Double = (LaneCentre, -LaneCentre);
begin
  if Lane = elBeside then Result := P.Right + 2 * CarHalf
  else Result := OnRoad(P, (P.Left + P.Right) / 2 + FromMiddle[Lane]);
end;

{ TLfsEmulatorDrivers }

constructor TLfsEmulatorDrivers.Create(Emulator: TLfsGameEmulator);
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
    ecRaceLength:
      if FQualifying then
        begin
          FLaps := 0;
          FMinutes := FEmulator.FQualMins;
        end
      else LfsRaceLength(FEmulator.RaceLaps, FLaps, FMinutes);
    ecRaceStart:
      begin
        FQualifying := FEmulator.FRaceInProg = 2;
        Happened(ecRaceLength);
        FTimed := FQualifying or (FEmulator.RaceLaps <> 255);
        ToGrid;
        FGridTime := iif(FQualifying, QualifyingTime, GridTime);
        FTime := -FGridTime;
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
procedure TLfsEmulatorDrivers.Line(C: TLfsDrivenCar; Behind: Double; Lane: TLfsEmulatorLane);
begin
  NeedLap;
  GiveBack(C);
  C.FDistance := -Behind;
  C.FLane := Lane;
  C.FRight := RightOf(LapPoint(C.FDistance), Lane);
  C.FAlong := 0;
  C.FAside := 0;
  C.FTouched := [];
  C.FSpeed := 0;
  C.FGains := 0;
  C.FLaps := 0;
  C.FSplit := 0;
  C.FLapStart := Round(Max(0, FTime));
  C.FSplitStart := C.FLapStart;
  C.FBest := 0;
  C.FFinished := 0;
  C.FResultTold := false;
  C.FPush := C.Chance;
  C.FGoes := C.LapPace;
end;

// Every car to its place on the grid, and the race time to 0
procedure TLfsEmulatorDrivers.ToGrid;
var
  C: TLfsDrivenCar;
  i, Count: Integer;
begin
  FTime := 0;
  FGridTime := 0;
  FRest := 0;
  FWon := false;
  FResultsDue := 0;
  Count := 0;
  for i := 0 to High(FEmulator.FGrid) do
    begin
      C := Find(FEmulator.FGrid[i]);
      if C = nil then continue;
      Line(C, GridFirst + Count * GridRow, TLfsEmulatorLane(Count mod 2));
      Inc(Count);
    end;
end;

// ms to the green light. Without drivers the clock tells
function TLfsEmulatorDrivers.StartsIn: Integer;
begin
  if FCars.Count > 0 then Result := Round(-FTime) else Result := FGridTime - Integer(FEmulator.RaceTime);
end;

procedure TLfsEmulatorDrivers.Drive(PLID: Byte; Skill: Byte);
var
  C: TLfsDrivenCar;
  i: Integer;
  Behind: Double;
  Lane: TLfsEmulatorLane;
begin
  if not FEmulator.InRace(PLID) then exit;
  C := Find(PLID);
  if C = nil then
    begin
      // Behind those that still stand on the grid. Others who drive already come by there
      Behind := GridFirst;
      Lane := TLfsEmulatorLane(FCars.Count mod 2);
      for i := 0 to FCars.Count - 1 do
        if Car(i).FDistance < 0 then Behind := Max(Behind, GridRow - Car(i).FDistance) else Lane := elBeside;
      C := TLfsDrivenCar.Create;
      C.FPLID := PLID;
      C.FRandom := (FSeed * 7919 + PLID * 104729) and $7FFFFFFF;
      FCars.Add(C);
      C.Chance;
      Line(C, Behind, Lane);
    end
  else if Assigned(C.FByHand) then
    begin
      GiveBack(C);
      ToRoad(C);
    end;
  C.FSkill := EnsureRange(Skill, 1, 5);
  C.FPace := 1 - (5 - C.FSkill) * SkillPart + CarPart * C.Chance;
  C.FGoes := C.LapPace;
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
begin
  C := Find(PLID);
  if C = nil then exit;
  if (C.FByHand = nil) and (Input.Input <> CS_SET_HELP_FLAGS) then C.FByHand := CarOf(C);
  if Input.Input = CS_REPEAT_AI_INFO then C.FInfoEvery := Input.Time * 10;
  if Assigned(C.FByHand) then C.FByHand.Take(Input);
end;

// A car for the program's inputs, where C is and as fast
function TLfsEmulatorDrivers.CarOf(C: TLfsDrivenCar): TLfsAiCar;
var
  X, Y, Heading: Double;
  Helps: Integer;
begin
  NeedLap;
  PlaceOf(C, X, Y, Heading);
  Helps := FEmulator.AiInput(C.FPLID, CS_SET_HELP_FLAGS);
  if Helps < 0 then Helps := PIF_AUTOCLUTCH;
  Result := TLfsAiCar.Create(X, Y, Heading, C.FSpeed, Helps);
end;

// What LFS tells of a car now, whoever drives it; false for one without a driver
function TLfsEmulatorDrivers.Info(PLID: Byte; out Packet: IS_AII): boolean;
var
  C: TLfsDrivenCar;
  Driven: TLfsAiCar;
begin
  C := Find(PLID);
  Result := Assigned(C);
  if not Result then exit;
  if Assigned(C.FByHand) then Driven := C.FByHand else Driven := CarOf(C);
  try
    Packet := Driven.Info(PLID);
  finally
    if Driven <> C.FByHand then Driven.Free;
  end;
  Packet.OSData.Pos.Z := HeightOf(LapPoint(C.FDistance));
end;

// What the driver of a car does as it touches another one; nothing of a car without a driver
procedure TLfsEmulatorDrivers.TellControls(PLID: Byte; var Contact: CarContact);
var
  C: TLfsDrivenCar;
  Driven: TLfsAiCar;
begin
  C := Find(PLID);
  if C = nil then exit;
  if Assigned(C.FByHand) then
    begin
      C.FByHand.TellControls(Contact);
      exit;
    end;
  Driven := CarOf(C);
  try
    Driven.Follow(C.FGains, TurningOf(C));
    Driven.TellControls(Contact);
  finally
    Driven.Free;
  end;
end;

// The path as LFS tells of it at a race start: none without lap timing
procedure TLfsEmulatorDrivers.TellPath(var Race: IS_RST);
const
  Standard = $40;
  Untimed = $C0;
  NoSplit = 65535;
var
  Splits: array[0..2] of Word;
  i: Integer;
begin
  Race.Timing := Untimed;
  if Race.RaceLaps = 255 then exit;
  NeedLap;
  for i := 0 to High(Splits) do
    if i < High(FMarks) then Splits[i] := FLap[Ceil(FMarks[i] / FStep - 0.001) mod Length(FLap)].Node
    else Splits[i] := NoSplit;
  Race.Timing := Standard or Min(High(FMarks), Length(Splits));
  Race.NumNodes := FNodes;
  Race.Finish := FFinishNode;
  Race.Split1 := Splits[0];
  Race.Split2 := Splits[1];
  Race.Split3 := Splits[2];
end;

// Its own driver has the car again, where it is
procedure TLfsEmulatorDrivers.GiveBack(C: TLfsDrivenCar);
begin
  FreeAndNil(C.FByHand);
  C.FInfoEvery := 0;
end;

// Its driver goes on from the place of the road beside it
procedure TLfsEmulatorDrivers.ToRoad(C: TLfsDrivenCar);
begin
  C.FRight := OnRoad(LapPoint(C.FDistance), C.FRight);
  C.FAside := 0;
  C.FLane := elRight;
end;

procedure TLfsEmulatorDrivers.Leave(PLID: Byte);
var
  C: TLfsDrivenCar;
begin
  C := Find(PLID);
  if C = nil then exit;
  // Over the line, but gone before the results
  if (C.FFinished > 0) and not FQualifying and not C.FResultTold then TellResult(C);
  FCars.Remove(C);
  C.Free;
  if FCars.Count = 0 then FTimer.Enabled := false;
end;

procedure TLfsEmulatorDrivers.Clear;
begin
  while FCars.Count > 0 do
    Leave(Car(0).FPLID);
  FTimed := true;
  FQualifying := false;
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
  Result := FEmulator.NextPLID;
  if Result = 0 then exit;
  Number := 0;
  repeat
    Inc(Number);
    Name := Format('AI %d', [Number]);
    Taken := false;
    for PLID := 1 to 254 do
      if FEmulator.DriverName(PLID) = Name then Taken := true;
  until not Taken;
  FEmulator.AddPlayer(Result, 0, Name, 'XFG', false, true);
  if FEmulator.InRace(Result) then Drive(Result, Skill) else Result := 0;
end;

{ The lap }

function TLfsEmulatorDrivers.LapLength: Double;
begin
  NeedLap;
  Result := FMarks[High(FMarks)];
end;

// The angle from the way at one place to that at another, anticlockwise
function TurnOf(const A, B: TLfsLapPoint): Double;
begin
  Result := ArcTan2(A.DirX * B.DirY - A.DirY * B.DirX, A.DirX * B.DirX + A.DirY * B.DirY);
end;

// The height of a car there, as CompCar has it
function HeightOf(const P: TLfsLapPoint): Integer;
begin
  Result := Round((P.Z - LfsPathAboveCar) * 65536);
end;

// FLap and FMarks of the track, when it changed
procedure TLfsEmulatorDrivers.NeedLap;
const
  Spacing = 4; // metres between two places
  Smooth = 2; // places on either side a place is the average of
  Bend = 2; // and over which the bend at a place is measured
type
  TPlace = record
    X, Y, Z, Left, Right, At: Double; // At: metres from the first
    Node: Integer;
  end;
var
  Raw: array of TPlace;
  Path: TLfsTrackPath;
  Total: Double;

  procedure Put(X, Y, Z, Left, Right: Double; Node: Integer);
  begin
    SetLength(Raw, Length(Raw) + 1);
    Raw[High(Raw)].X := X;
    Raw[High(Raw)].Y := Y;
    Raw[High(Raw)].Z := Z;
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
        Put(X, Y, Z, RoadLeft, RoadRight, Path.LapNodes[i]);
    FNodes := Path.LapCount;
    FFinishNode := Path.Finish;
  end;

  function Around(Index: Integer): Integer;
  begin
    Result := (Index + 2 * Length(FLap)) mod Length(FLap);
  end;

  // The even places between those of Raw, the splits where the path has them, else at the thirds
  procedure Spread;
  var
    i, j, Count: Integer;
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
        FLap[i].Z := A.Z + (B.Z - A.Z) * T;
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
    FMarks := Path.LapSplits;
    if FMarks = nil then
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
        Turn := Abs(TurnOf(FLap[Around(i - Bend)], FLap[Around(i + Bend)]));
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
    if not FOwnCircuit then
      Path.LoadTrack(FEmulator.FindLfsFolder, FEmulator.Track);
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
  Result.Z := Result.Z + (B.Z - Result.Z) * T;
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
  Told: IS_AII;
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
          if Info(FPLID, Told) then FEmulator.AiInfo(Told);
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
      if FTime >= 0 then FindTouches;
      FTime := FTime + TimeStep;
      if (FResultsDue > 0) and (FTime >= FResultsDue) then TellResults;
    end;
end;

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
  C.FAlong := 0;
  C.FSplit := 0;
  while (C.FSplit < High(FMarks)) and (C.FDistance >= C.FLaps * FMarks[High(FMarks)] + FMarks[C.FSplit]) do
    Inc(C.FSplit);
  if Assigned(C.FByHand) then C.FByHand.Place(Move.X, Move.Y, DegToRad(Move.Heading)) else ToRoad(C);
end;

// A car driven by the program's inputs: where they take it, and how far along the lap that is
procedure TLfsEmulatorDrivers.MoveByHand(C: TLfsDrivenCar; Seconds: Double);
const
  Window = 15; // places ahead and behind it is looked for in
  OffRoad = 0.6; // of the grip beside the road
var
  Grip, Before, RightBefore: Double;
  At: Integer;
  P: TLfsLapPoint;
begin
  P := LapPoint(C.FDistance);
  if (C.FRight < P.Left) or (C.FRight > P.Right) then Grip := HandGrip * OffRoad else Grip := HandGrip;
  C.FByHand.Step(Seconds, Grip);
  C.FSpeed := C.FByHand.Speed;
  At := Round(C.FDistance / FStep);
  Before := C.FDistance;
  RightBefore := C.FRight;
  Follow(C, NearestPoint(C.FByHand.X, C.FByHand.Y, At - Window, At + Window), C.FByHand.X, C.FByHand.Y);
  C.FAlong := (C.FDistance - Before) / Seconds;
  C.FAside := (C.FRight - RightBefore) / Seconds;
  C.FGoes := C.FAlong / P.Speed;
  if C.FDistance > Before then PassMarks(C, C.FDistance - Before, Seconds);
end;

// Metres along the lap from A to B, above 0 when B is before it, whatever lap each is in
function TLfsEmulatorDrivers.Apart(A, B: TLfsDrivenCar): Double;
var
  Lap: Double;
begin
  Lap := FMarks[High(FMarks)];
  Result := B.FDistance - A.FDistance;
  Result := Result - Lap * Round(Result / Lap);
end;

// Whether the car is there, or its driver wants to be; P: a place of the lap near it
function TLfsEmulatorDrivers.IsIn(C: TLfsDrivenCar; const P: TLfsLapPoint; Lane: TLfsEmulatorLane): boolean;
begin
  Result := (C.FByHand = nil) and (C.FLane = Lane) or (Abs(C.FRight - RightOf(P, Lane)) < 2 * CarHalf);
end;

// Whether C, at P, has a car before it there that it would have to follow
function TLfsEmulatorDrivers.SlowerIn(C: TLfsDrivenCar; const P: TLfsLapPoint; Lane: TLfsEmulatorLane): boolean;
var
  i: Integer;
  Way, Look: Double;
  Other: TLfsDrivenCar;
begin
  Result := true;
  for i := 0 to FCars.Count - 1 do
    begin
      Other := Car(i);
      if (Other = C) or (Other.FGoes >= C.LapPace * (1 - Slower)) then continue;
      Way := Apart(C, Other);
      Look := LookAhead * (1 - C.Misjudges) +
        LaneTime * Max(0, C.FAlong - Other.FAlong - C.Misjudges * MisjudgedSpeed);
      if (Way > 0) and (Way - CarLength < Look) and IsIn(Other, P, Lane) then exit;
    end;
  Result := false;
end;

// Whether C, at P, has room there: nobody is beside it, or will be before it is there
function TLfsEmulatorDrivers.RoomIn(C: TLfsDrivenCar; const P: TLfsLapPoint; Lane: TLfsEmulatorLane): boolean;
var
  i: Integer;
  Way, Least: Double;
  Other: TLfsDrivenCar;
begin
  Result := false;
  Least := CarLength + Max(-CarHalf, C.Room);
  for i := 0 to FCars.Count - 1 do
    begin
      Other := Car(i);
      if Other = C then continue;
      Way := Apart(C, Other);
      if (Abs(Way) < Least + LaneTime * Max(0, (C.FAlong - Other.FAlong) * Sign(Way))) and IsIn(Other, P, Lane) then exit;
    end;
  Result := true;
end;

// C, at P, goes to the left behind a slower car, and back to the right once there is room. When somebody comes beside it
// on its way there it turns back
procedure TLfsEmulatorDrivers.ChooseLane(C: TLfsDrivenCar; const P: TLfsLapPoint);
begin
  if (C.FLane <> elBeside) and (Abs(C.FRight - RightOf(P, C.FLane)) > CarHalf) and not RoomIn(C, P, C.FLane) then
    if C.FRight > P.Right - CarHalf then C.FLane := elBeside
    else if C.FLane = elLeft then C.FLane := elRight
    else C.FLane := elLeft
  else if C.FLane = elRight then
    begin
      if SlowerIn(C, P, elRight) and not SlowerIn(C, P, elLeft) and RoomIn(C, P, elLeft) then C.FLane := elLeft;
    end
  else if not SlowerIn(C, P, elRight) and RoomIn(C, P, elRight) then C.FLane := elRight;
end;

// The speed at which C can still brake for the cars in its way, when that is less
procedure TLfsEmulatorDrivers.HoldBack(C: TLfsDrivenCar; var Speed: Double);
var
  i: Integer;
  Way, Free, Most: Double;
  Other: TLfsDrivenCar;
begin
  for i := 0 to FCars.Count - 1 do
    begin
      Other := Car(i);
      Way := Apart(C, Other);
      if (Other = C) or (Way <= 0) then continue;
      if (Abs(Other.FRight - C.FRight) >= 2 * CarHalf) and
        (Assigned(Other.FByHand) or (Other.FLane <> C.FLane) or (Way < CarLength)) then continue;
      Free := Way - CarLength - C.Room;
      if Free > 0 then Most := Sqrt(Sqr(Max(0, Other.FAlong)) + 2 * Braking * Free)
      else Most := Max(0, Other.FAlong + Free);
      if Most >= Speed then continue;
      Speed := Most;
      C.FGoes := Min(C.FGoes, Other.FGoes);
    end;
end;

// How far to the right C can go, or to the left, with the cars beside it
procedure TLfsEmulatorDrivers.KeepClear(C: TLfsDrivenCar; var Right: Double);
var
  i: Integer;
  Least: Double;
  Other: TLfsDrivenCar;
begin
  Least := 2 * CarHalf + RoomBeside - C.Misjudges * MisjudgedBeside;
  for i := 0 to FCars.Count - 1 do
    begin
      Other := Car(i);
      if (Other = C) or (Abs(Apart(C, Other)) >= CarLength) then continue;
      if Other.FRight > C.FRight then Right := Min(Right, Other.FRight - Least)
      else Right := Max(Right, Other.FRight + Least);
    end;
end;

procedure TLfsEmulatorDrivers.Move(C: TLfsDrivenCar; Seconds: Double);
const
  // m/s to the side: a part of the car's speed, between these two; and the m/s2 it gets to that with
  AsidePart = 0.1;
  AsideLeast = 0.5;
  AsideMost = 1.5;
  AsideGain = 3;
var
  Wanted, Right, Aside, Was: Double;
  P: TLfsLapPoint;
begin
  if Assigned(C.FByHand) then
    begin
      MoveByHand(C, Seconds);
      exit;
    end;
  P := LapPoint(C.FDistance);
  ChooseLane(C, P);
  C.FGoes := C.LapPace;
  Wanted := P.Speed * C.FGoes;
  if C.FLane = elLeft then Wanted := Wanted * (1 + Overtaking);
  HoldBack(C, Wanted);
  Was := C.FSpeed;
  if C.FSpeed < Wanted then
    C.FSpeed := Min(Wanted, C.FSpeed +
      (Min(LfsXfgTraction, LfsXfgPower / Max(1, C.FSpeed)) - LfsXfgDrag * Sqr(C.FSpeed) - LfsXfgRolling) * Seconds)
  else
    C.FSpeed := Max(Wanted, C.FSpeed - 1.5 * Braking * Seconds);
  C.FGains := (C.FSpeed - Was) / Seconds;
  Right := RightOf(P, C.FLane);
  KeepClear(C, Right);
  Aside := EnsureRange(AsidePart * C.FSpeed, AsideLeast, AsideMost);
  Aside := EnsureRange((Right - C.FRight) * AsideGain / 2, -Aside, Aside);
  C.FAside := EnsureRange(Aside, C.FAside - AsideGain * Seconds, C.FAside + AsideGain * Seconds);
  C.FRight := C.FRight + C.FAside * Seconds;
  C.FAlong := C.FSpeed;
  C.FDistance := C.FDistance + C.FSpeed * Seconds;
  PassMarks(C, C.FSpeed * Seconds, Seconds);
end;

// Tells of the cars that touch since the last step
procedure TLfsEmulatorDrivers.FindTouches;
var
  i, j: Integer;
  A, B: TLfsDrivenCar;
begin
  for i := 0 to FCars.Count - 2 do
    for j := i + 1 to FCars.Count - 1 do
      begin
        A := Car(i);
        B := Car(j);
        if (Abs(B.FRight - A.FRight) >= 2 * CarHalf) or (Abs(Apart(A, B)) >= CarLength) then Exclude(A.FTouched, B.FPLID)
        else if not (B.FPLID in A.FTouched) then
          begin
            Include(A.FTouched, B.FPLID);
            Hit(A, B);
          end;
      end;
end;

// Two cars touch: along the road or across it, by where they are further apart. They part, and their drivers are careful
// for the rest of the lap
procedure TLfsEmulatorDrivers.Hit(A, B: TLfsDrivenCar);

  procedure Push(C: TLfsDrivenCar; Along, Across: Double);
  var
    P: TLfsLapPoint;
  begin
    C.FPush := -1;
    P := LapPoint(C.FDistance);
    if Assigned(C.FByHand) then
      C.FByHand.Push(P.DirX * Along + P.DirY * Across, P.DirY * Along - P.DirX * Across);
    C.FSpeed := Max(0, C.FSpeed + Along);
    C.FAlong := C.FAlong + Along;
    C.FAside := C.FAside + Across;
  end;

var
  Way, Side, Closing, Part: Double;
  Along: boolean;
begin
  Way := Apart(A, B);
  Side := B.FRight - A.FRight;
  Along := CarLength - Abs(Way) < 2 * CarHalf - Abs(Side);
  if Along then Closing := (A.FAlong - B.FAlong) * Sign(Way) else Closing := (A.FAside - B.FAside) * Sign(Side);
  if Closing < 0.1 then exit;
  FEmulator.CarsTouch(UpdateOf(A), UpdateOf(B), Closing);
  Part := Closing * (1 + Bounce) / 2;
  if Along then
    begin
      Push(A, -Part * Sign(Way), 0);
      Push(B, Part * Sign(Way), 0);
    end
  else
    begin
      Push(A, 0, -Part * Sign(Side));
      Push(B, 0, Part * Sign(Side));
    end;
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
  Told, Untimed, IsBest: boolean;
begin
  Told := FTimed and (C.FFinished = 0);
  // In a qualifying they come from the pits
  Untimed := FQualifying and (C.FLaps = 0);
  Inc(C.FSplit);
  if C.FSplit < Length(FMarks) then
    begin
      if Told and Untimed then FEmulator.Split(C.FPLID, C.FSplit, NoTime, NoTime)
      else if Told then FEmulator.Split(C.FPLID, C.FSplit, Time - C.FLapStart, Time);
      exit;
    end;
  C.FSplit := 0;
  Inc(C.FLaps);
  C.FPush := C.Chance;
  LapTime := iif(Untimed, NoTime, Integer(Time - C.FLapStart));
  C.FLapStart := Time;
  if not Told then exit;
  IsBest := not Untimed and ((C.FBest = 0) or (LapTime < C.FBest));
  if IsBest then C.FBest := LapTime;
  // LFS tells the result ahead of the lap
  if FQualifying and IsBest then TellResult(C);
  FEmulator.Lap(C.FPLID, LapTime, Time, C.FLaps);
  if (FLaps = 0) and (FMinutes = 0) and not FWon then exit;
  if FQualifying then
    begin
      if Time + Cardinal(FGridTime) >= Cardinal(FMinutes) * 60000 then C.FFinished := Time;
    end
  else if FWon or (FLaps > 0) and (C.FLaps >= FLaps) or (FMinutes > 0) and (Time >= Cardinal(FMinutes) * 60000) then
    FinishRace(C, Time);
end;

procedure TLfsEmulatorDrivers.FinishRace(C: TLfsDrivenCar; Time: Cardinal);
begin
  FWon := true;
  C.FFinished := Time;
  FEmulator.Finish(C.FPLID, Time, C.FBest, C.FLaps, FEmulator.FStates[C.FPLID].Stops);
  FResultsDue := Time + ResultTime;
end;

// Its time is the race's, in a qualifying that since its start; there the lap it comes with does not count yet
procedure TLfsEmulatorDrivers.TellResult(C: TLfsDrivenCar);
begin
  C.FResultTold := true;
  FEmulator.RaceResult(C.FPLID, FEmulator.DriverName(C.FPLID), FEmulator.CarName(C.FPLID), PositionOf(C),
    iif(FQualifying, Integer(C.FLapStart) + FGridTime, Integer(C.FFinished)), C.FBest, C.FLaps - Ord(FQualifying));
end;

procedure TLfsEmulatorDrivers.TellResults;
var
  Place, i: Integer;
begin
  FResultsDue := 0;
  for Place := 1 to FCars.Count do
    for i := 0 to FCars.Count - 1 do
      if (Car(i).FFinished > 0) and not Car(i).FResultTold and (PositionOf(Car(i)) = Place) then TellResult(Car(i));
end;

// Whether A is ahead of B in the race. Once it is won every one still driving ends with one more lap. In a qualifying the
// best laps count, before there are any the order they came in
function TLfsEmulatorDrivers.Before(A, B: TLfsDrivenCar): boolean;

  function Laps(C: TLfsDrivenCar): Integer;
  begin
    Result := C.FLaps + Ord(C.FFinished = 0);
  end;

begin
  if FQualifying then
    if A.FBest = B.FBest then Result := FCars.IndexOf(A) < FCars.IndexOf(B)
    else Result := (A.FBest > 0) and ((B.FBest = 0) or (A.FBest < B.FBest))
  else if (A.FFinished = 0) and (B.FFinished = 0) then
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
  Way: Double;
begin
  Result := true;
  for i := 0 to FCars.Count - 1 do
    begin
      Way := Apart(C, Car(i));
      if (C.FFinished = 0) and (Way <= 0) and (Way > -BlueDistance) and
        (Car(i).FDistance - C.FDistance > BlueDistance) then exit;
    end;
  Result := false;
end;

// Where the car is, and where it points; one that goes to the other half of the road a little that way
procedure TLfsEmulatorDrivers.PlaceOf(C: TLfsDrivenCar; out X, Y, Heading: Double);
var
  P: TLfsLapPoint;
begin
  if Assigned(C.FByHand) then
    begin
      X := C.FByHand.X;
      Y := C.FByHand.Y;
      Heading := C.FByHand.Heading;
      exit;
    end;
  P := LapPoint(C.FDistance);
  X := P.X + P.DirY * C.FRight;
  Y := P.Y - P.DirX * C.FRight;
  Heading := ArcTan2(-P.DirX, P.DirY) - ArcTan2(C.FAside, Max(C.FSpeed, 5));
end;

// How fast its heading changes, rad/s, anticlockwise
function TLfsEmulatorDrivers.TurningOf(C: TLfsDrivenCar): Double;
begin
  if Assigned(C.FByHand) then Result := C.FByHand.Turning
  else Result := TurnOf(LapPoint(C.FDistance - 1), LapPoint(C.FDistance + 1)) / 2 * C.FSpeed;
end;

function TLfsEmulatorDrivers.UpdateOf(C: TLfsDrivenCar): CompCar;
var
  Position: Integer;
  X, Y, Heading, Direction: Double;
  P: TLfsLapPoint;
begin
  P := LapPoint(C.FDistance);
  PlaceOf(C, X, Y, Heading);
  Direction := Heading;
  if Assigned(C.FByHand) then Direction := C.FByHand.Direction;
  if (FGridTime > 0) and (FTime < PlacesTime - FGridTime) then Position := 0 else Position := PositionOf(C);
  Result := LfsEmulatorCar(C.FPLID, X, Y, C.FSpeed * 3.6, RadToDeg(Heading), RadToDeg(Direction),
    C.FLaps + 1, Position, P.Node, Ord(IsLapped(C)) * CCI_BLUE);
  Result.Z := HeightOf(P);
  Result.AngVel := Round(EnsureRange(TurningOf(C) / (2 * Pi) * 16384, Low(SmallInt), High(SmallInt)));
end;

// The car update of every car that drives
procedure TLfsEmulatorDrivers.Update;
var
  Cars: array of CompCar;
  i: Integer;
begin
  if FCars.Count = 0 then exit;
  NeedLap;
  SetLength(Cars, FCars.Count);
  for i := 0 to High(Cars) do
    Cars[i] := UpdateOf(Car(i));
  FEmulator.CarUpdate(Cars);
end;

end.
