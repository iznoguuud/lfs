{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsRace;

{$INCLUDE .\LfsDefines.inc} // Include LFS-specific definitions

interface

uses
  Windows, Classes, Sysutils, Math, InSim, LfsTypes, LfsGame, LfsTrack, LfsClock;

const
  LFS_TRACES_MAXSIZE = 1000;

type

  // Represents a point in 2D space with a heading
  TLfsPosition = record
    X, Y: Longint; // Coordinates in the game world
    Heading: Word; // Direction the point is facing
  end;

  // Circular buffer holding the last LFS_Traces_SIZE points
  TLfsDriverTraces = record
    Points: array[0..LFS_Traces_MAXSIZE - 1] of TPoint;
    Heights: array[0..LFS_Traces_MAXSIZE - 1] of Single; // metres, of the point at the same index
    Head: Integer;
    Count: Integer;
    Limit: Integer; // Custom limit, can be less than or equal to BUFFER_SIZE
    Sample: TPoint; // last sampled position (every UnitsPerTrace metres)
    HasSample: boolean;
  end;
  PLfsDriverTraces = ^TLfsDriverTraces;

  // Flags to represent the state of a Player
  TLfsDriverStateFlags = (psfConnected, psfjoined, psfInRace);
  TLfsDriverState = set of TLfsDriverStateFlags;

  // Represents a connection in the InSim protocol.
  // Text fields have one byte more than in the packets, so they are always zero terminated.
  TLfsInSimConnection = record
    PLID: byte; // Player ID
    UName: array[0..24] of AnsiChar; // Username
    Admin: byte; // Admin status
    Flags: byte; // Connection flags
  end;
  PLfsConnection = ^TLfsInSimConnection;

  TLfsInSimConnections = array[1..255] of TLfsInSimConnection;

  // Represents a Player in the race
  TLfsDriver = record
    PLID: byte; // Player ID
    UCID: byte; // Unique connection ID
    PName: array[0..24] of AnsiChar; // Player name
    Plate: array[0..8] of AnsiChar; // License plate
    CName: array[0..4] of AnsiChar; // Car name (IS_NPL): an LFS car (e.g. 'XFG') or, for a mod, its SkinID
    SName: array[0..16] of AnsiChar; // Skin name (IS_NPL): <LFS>\data\skins_dds\<car>_<skin>.dds
    Connection: PLfsConnection; // Pointer to the Player's connection
    AI: boolean; // an AI driver of the connection's
    Info: CompCar; // Car information
    InfoTime: Double; // when it came (LfsSeconds)
    Seen: boolean; // Flag to indicate if the Player has been seen
    State: TLfsDriverState; // Current state of the Player
    Traces: TLfsDriverTraces;
    Data: pointer; // Additional data (if needed)
  end;

  PLfsDriver = ^TLfsDriver;
  TLfsDrivers = array[1..255] of TLfsDriver;

  // Represents positions on a radar
  TLfsRaceRadarPos = (rrpLeft, rrpRight, rrpFront, rrpBack);
  TLfsRaceRadar = set of TLfsRaceRadarPos;

  // The eight directions around a car, from the radar flags of one other car
  TLfsRaceDirection = (rdFront, rdFrontRight, rdRight, rdBackRight, rdBack, rdBackLeft, rdLeft, rdFrontLeft);
  TLfsRaceDirections = set of TLfsRaceDirection;
  // Metres to the nearest car in each direction, RadarNoCar where there is none
  TLfsRaceDistances = array[TLfsRaceDirection] of Single;

  // A car seen from another one: metres to its right and ahead of it, and the degrees it is turned clockwise from it
  TLfsRaceNearCar = record
    Side, Ahead, Turn: Single;
  end;
  TLfsRaceNearCars = array of TLfsRaceNearCar;

  // Represents a position in the race
  TLfsRacePosition = record
    Distance: Longint; // Distance between two points
    Radar: TLfsRaceRadar; // Radar position
  end;

  // Options for race refreshes
  TLfsRaceRefreshOption = (rroPlayers, rroConnections, rroStat);
  TLfsRaceRefreshSet = set of TLfsRaceRefreshOption;

  // Event types
  TLfsRaceDriverEvent = procedure(Sender: TObject; Player: PLfsDriver) of object;

  // A control that shows race data (race map, spotter): linked to a race with
  // TLfsRace.Link, it gets UpdateData after every race update
  ILfsRaceView = interface
    ['{6E0C3A52-6B8F-4C0E-9C55-2B7C1F4A9D31}']
    procedure UpdateData;
  end;

  // Main TLfsRace component
  TLfsRace = class(TComponent, ILfsGameFollower)
  private
    FGame: TLfsBaseGame;
    // Internal state
    FViews: TList;
    FConnections: TLfsInSimConnections; // Array of connections
    FPlayers: TLfsDrivers; // Array of Players
    FViewPLID: byte; // Viewed Player ID
    FTraces: Word;
    // Event handlers
    FOnViewerChange: TLfsRaceDriverEvent; // Event for viewer changes
    FOnPlayerAdd: TLfsRaceDriverEvent; // Event for Player additions
    FOnPlayerRemove: TLfsRaceDriverEvent; // Event for Player removals
    FOnUpdate: TLfsEvent; // Event for general updates
    FUnitsPerTrace: Word;
    FChanged: boolean; // packets changed the race since its last Update
    FUpdateInterval: Word;
    FUpdated: Cardinal; // GetTickCount of the last Update
    FUpdateTimer: TLfsTimer; // the update left out by UpdateInterval
    FTrack: string;
    FTrackTold: boolean; // LFS told it since the connection began
    FTrackPath: TLfsTrackPath;
    FBuiltIn: boolean; // FTrackPath is the built-in circuit, that of the game's Peer
    FTrackRoads: TLfsTrackRoads;
    FRoadsFolder: string;
    FRoadsSaved: Cardinal; // GetTickCount of the last SaveRoads
    FTrackLoads: Cardinal;
    procedure SetGame(const Value: TLfsBaseGame);
    procedure UpdateTimer(Sender: TObject);
    procedure SetRoadsFolder(const Value: string);
    procedure SetTrack(const Value: string);
    procedure SwitchTrack(var Field: string; const Value: string);
    procedure LoadTrack;
    procedure SaveRoads(Final: boolean = true);
    function RoadsFile: string;
    // Internal methods
    procedure Refresh(Options: TLfsRaceRefreshSet = [rroPlayers, rroConnections, rroStat]);
    procedure ResetPlayers;
    procedure ResetPlayer(Player: PLfsDriver);
    procedure ResetTraces;
    procedure ResetPlayerTraces(Player: PLfsDriver);
    function Connection(UCID: byte): PLfsConnection;
    procedure SetViewPLID(const Value: byte);
    procedure SetTraces(const Value: Word);
    procedure SetUnitsPerTrace(const Value: Word);
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    procedure GamePacket(const packet);
    procedure GameNotice(Notice: TLfsGameNotice; Data: Pointer);
    function GameNeeds: TLfsGameNeeds;
    procedure Update;
    procedure BatchDone;
    procedure Changed;
  public
    // Nobody is in the race, and with KeepConnections false on the server either, as before LFS told of any
    procedure Reset(KeepConnections: boolean = true);
    // The track is the built-in circuit of its game (a test's), whatever its name: nothing of LFS's files
    function BuiltInCircuit: boolean;
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    // Player and race information methods
    function PlayerSlots: byte;
    function ViewUCID: byte;
    function Player(ID: byte; IsUCID: boolean = false): PLfsDriver;
    // A player that is ready (joined and in the race); false for nil
    class function Ready(Player: PLfsDriver): boolean;
    // The next ready player after slot Slot (start with 0): for the ready players, in slot order
    function NextReady(var Slot: Integer; out Player: PLfsDriver): boolean;
    // Geometric methods
    function Position(X, Y: Longint; Heading: Longint = 0): TLfsPosition; overload;
    function Position(Obj: CompCar): TLfsPosition; overload;
    function Radar(Info1, Info2: CompCar; Radar: TLfsRaceRadar = []): TLfsRaceRadar;
    function RelativePosition(Info1, Info2: CompCar): TLfsRacePosition;
    // Direction of one car from its radar flags (Radar of that car alone)
    class function Direction(Radar: TLfsRaceRadar; var Dir: TLfsRaceDirection): boolean;
    // Directions of all ready cars around Player, one per car
    function Directions(Player: PLfsDriver): TLfsRaceDirections;
    // Distance of the nearest of them in each direction
    function Distances(Player: PLfsDriver): TLfsRaceDistances;
    // The ready cars within RadarReach of Player, those in none of the directions too
    function NearCars(Player: PLfsDriver): TLfsRaceNearCars;
    // The directions that have a car
    class function DistancesToDirections(const Distances: TLfsRaceDistances): TLfsRaceDirections;
    // e.g. 'left, front-left'
    class function DirectionsToStr(Directions: TLfsRaceDirections): string;
    // Points the Race field of View at Value: for the Race property setter of a view
    class procedure Link(View: TComponent; var Race: TLfsRace; Value: TLfsRace);

    // Public properties
    property ViewPLID: byte read FViewPLID write SetViewPLID;
    // ... set, and shown by the views at once: until LFS tells of another one
    procedure View(PLID: byte);
    property Views: TList read FViews;
    // Short name of the track configuration (e.g. 'BL1', 'SO7'), from the state packet
    property Track: string read FTrack;
    // Track, but '' from the beginning of a connection until LFS has told it: Track is the last connection's meanwhile
    function TrackNow: string;
    // Path of the track from LFS's folder (Game.FindLfsFolder), <folder>\data\smx\<Track>.pth, read when the track
    // comes up (no nodes for open configurations)
    property TrackPath: TLfsTrackPath read FTrackPath;
    // Roads learned from where cars drive, while the track has no path
    property TrackRoads: TLfsTrackRoads read FTrackRoads;
    // Rectangle of the track: its path or, without one, the learned roads; false without either
    function TrackBounds(var Rect: TLfsRect): boolean;
    // Different after every track loaded from its files: its path, or the roads learned
    // before (a map fits to it, TLfsRaceMap.UpdateData); the same while nothing was loaded
    property TrackLoads: Cardinal read FTrackLoads;
  published
    // What it follows
    property Game: TLfsBaseGame read FGame write SetGame;
    // Published events
    property OnUpdate: TLfsEvent read FOnUpdate write FOnUpdate;
    property OnViewerChange: TLfsRaceDriverEvent read FOnViewerChange write FOnViewerChange;
    property OnPlayerAdd: TLfsRaceDriverEvent read FOnPlayerAdd write FOnPlayerAdd;
    property OnPlayerRemove: TLfsRaceDriverEvent read FOnPlayerRemove write FOnPlayerRemove;
    property Traces: Word read FTraces write SetTraces;
    property UnitsPerTrace: Word read FUnitsPerTrace write SetUnitsPerTrace;
    // Milliseconds at least between two updates (player events, views, OnUpdate) while packets
    // keep coming: every packet is applied at once, the update follows at this pace and always
    // after the last change. 0 = after every batch of packets.
    property UpdateInterval: Word read FUpdateInterval write FUpdateInterval default 50;
    // Folder of the learned roads of tracks without a path, <Track>.roads: saved cleaned up
    // when the track changes, Game disconnects or the race is destroyed, and every
    // RoadsSaveInterval on the track; loaded with the track. A relative folder is from the
    // program's. Empty: the .tracks folder beside the program.
    property RoadsFolder: string read FRoadsFolder write SetRoadsFolder;
  end;

const
  psReady: TLfsDriverState = [psfjoined, psfInRace]; // State indicating a Player is ready and in the race
  // Radar zones in metres around a car (TLfsRace.Radar); the four flags give eight directions
  // (right + front = ahead on the right)
  RadarReach = 20.0; // furthest car in any direction
  RadarNoCar = -1; // TLfsRaceDistances: no car in that direction
  RadarSideSpan = 3.0; // beside (left / right only): within this distance along the car
  RadarLineSpan = 6.0; // in front / behind: within this distance sideways ...
  RadarLaneWidth = 2.0; // ... and further sideways than this also left / right (diagonal)

// Position of a car in metres
function LfsCarPoint(const Info: CompCar): TLfsPoint;
// Distance of two cars in metres
function LfsCarDistance(const A, B: CompCar): Extended;
// A car that moves: at least 1 km/h when rounded
function LfsMoving(const Info: CompCar): boolean;
// Speed (m/s) at which Car of a contact (IS_CON) moves toward Other: its speed along the line
// between them, 0 or less when it moves away
function LfsContactApproach(const Car, Other: CarContact): Single;
// The vehicle of a player's CName (IS_NPL, TLfsDriver): the short name of an LFS car (e.g. 'XFG',
// 'FZR') or, for a mod, its SkinID as six hexadecimal digits (a mod's SkinID is three bytes)
function LfsCarName(const CName: array of AnsiChar): string;
// ... and Name as a packet has it
procedure LfsSetCarName(var CName: array of AnsiChar; const Name: string);
// The bit LFS has for one of its cars where it tells which are allowed (SMALL_ALC, IS_PLC); 0 for a mod
function LfsCarBit(const Car: string): Cardinal;

implementation

function LfsCarPoint(const Info: CompCar): TLfsPoint;
begin
  Result := LfsPoint(LfsUnit(Info.X), LfsUnit(Info.Y));
end;

// Extended arithmetic: the Longint differences can overflow
function LfsCarDistance(const A, B: CompCar): Extended;
begin
  Result := Hypot(1.0 * A.X - B.X, 1.0 * A.Y - B.Y) / 65536;
end;

function LfsContactApproach(const Car, Other: CarContact): Single;
var
  dx, dy, d, Side, Ahead: Extended;
begin
  dx := LfsContactUnit(Other.X - Car.X);
  dy := LfsContactUnit(Other.Y - Car.Y);
  d := Hypot(dx, dy);
  if d < 0.01 then
    Result := 0
  else
    begin
      LfsToLocal(LfsByteHeadingRad(Car.Direction), dx, dy, Side, Ahead);
      Result := Car.Speed * Ahead / d;
    end;
end;

function LfsMoving(const Info: CompCar): boolean;
begin
  Result := LfsSpeed(Info.Speed) > 0;
end;

function LfsCarBit(const Car: string): Cardinal;
const
  // In the order of their bits
  LfsCars = 'XFG XRG XRT RB4 FXO LX4 LX6 MRT UF1 RAC FZ5 FOX XFR UFR FO8 FXR XRR FZR BF1 FBM ';
var
  At: Integer;
begin
  At := Pos(Car + ' ', LfsCars) - 1;
  if (Length(Car) = 3) and (At >= 0) then Result := 1 shl (At div 4) else Result := 0;
end;

function LfsCarName(const CName: array of AnsiChar): string;
begin
  Result := LfsStr(CName);
  if LfsCarBit(Result) = 0 then
    Result := IntToHex(Byte(CName[0]) or (Byte(CName[1]) shl 8) or (Byte(CName[2]) shl 16), 6);
end;

procedure LfsSetCarName(var CName: array of AnsiChar; const Name: string);
var
  Id: Integer;
begin
  LfsSetStr(CName, Name);
  if Length(Name) <> 6 then exit;
  Id := StrToIntDef('$' + Name, -1);
  if Id >= 0 then Move(Id, CName[0], 4);
end;
{ TLfsRace }

constructor TLfsRace.Create(AOwner: TComponent);
begin
  inherited;
  FViews := TList.Create;
  FTrackPath := TLfsTrackPath.Create;
  FTrackRoads := TLfsTrackRoads.Create;
  FTraces := 200;
  FUnitsPerTrace := 5;
  FUpdateInterval := 50;
end;

destructor TLfsRace.Destroy;
begin
  FreeAndNil(FUpdateTimer);
  SaveRoads;
  FreeAndNil(FViews);
  FTrackPath.Free;
  FTrackRoads.Free;
  inherited;
end;

procedure TLfsRace.SetRoadsFolder(const Value: string);
begin
  SwitchTrack(FRoadsFolder, Value);
end;

procedure TLfsRace.SetTrack(const Value: string);
begin
  SwitchTrack(FTrack, Value);
end;

// A setting the track's files depend on changes: the learned roads are saved under the old
// one, the track loaded again under the new one
procedure TLfsRace.SwitchTrack(var Field: string; const Value: string);
begin
  if Field = Value then exit;
  SaveRoads;
  Field := Value;
  LoadTrack;
end;

function TLfsRace.TrackNow: string;
begin
  if FTrackTold then Result := FTrack else Result := '';
end;

function TLfsRace.BuiltInCircuit: boolean;
begin
  Result := Assigned(Game) and Game.BuiltInCircuit;
end;

// Path of the current track configuration or, without one, its roads learned before;
// TrackLoads changes when either brought a track
procedure TLfsRace.LoadTrack;
var
  Folder: string;
begin
  FTrackPath.Clear;
  FTrackRoads.Clear;
  if FTrack = '' then exit;
  if Assigned(Game) then Folder := Game.FindLfsFolder else Folder := '';
  FBuiltIn := BuiltInCircuit;
  if FBuiltIn then FTrackPath.MakeCircuit else FTrackPath.LoadTrack(Folder, FTrack);
  if FTrackPath.Count = 0 then
    FTrackRoads.LoadFromFile(RoadsFile);
  if (FTrackPath.Count > 0) or (FTrackRoads.LineCount > 0) then
    Inc(FTrackLoads);
end;

function TLfsRace.TrackBounds(var Rect: TLfsRect): boolean;
begin
  if FTrackPath.Count > 0 then
    Result := FTrackPath.Bounds(Rect)
  else
    Result := FTrackRoads.Bounds(Rect);
end;

function TLfsRace.RoadsFile: string;
begin
  Result := FRoadsFolder;
  if Result = '' then Result := '.tracks';
  Result := IncludeTrailingPathDelimiter(LfsProgramFile(Result)) + FTrack + '.roads';
end;

// The learned roads of the track (it has no path), cleaned up, kept for its next time.
// Final: leaving the track, all is cleaned up; otherwise only the stale lines. Without cars
// driving there since the track came up the file stays as it is: a program started and closed
// again learns nothing, and its session must not age the pending lines.
procedure TLfsRace.SaveRoads(Final: boolean = true);
begin
  FRoadsSaved := GetTickCount;
  if (FTrack = '') or (FTrackPath.Count > 0) or (FTrackRoads.LineCount = 0) or not FTrackRoads.Driven then exit;
  if Final then
    FTrackRoads.CleanUp
  else
    FTrackRoads.CleanUp(RoadsStaleTime);
  FTrackRoads.SaveToFile(RoadsFile);
end;

function ViewsOf(Server: TComponent): TList;
begin
  Result := TLfsRace(Server).Views;
end;

class procedure TLfsRace.Link(View: TComponent; var Race: TLfsRace; Value: TLfsRace);
begin
  LfsRelink(View, TComponent(Race), Value, ViewsOf);
end;

procedure TLfsRace.SetTraces(const Value: Word);
begin
  if (Value <= LFS_TRACES_MAXSIZE) and LfsChange(FTraces, Value) then
    ResetTraces;
end;

procedure TLfsRace.SetUnitsPerTrace(const Value: Word);
begin
  if LfsChange(FUnitsPerTrace, Value) then
    ResetTraces;
end;

procedure TLfsRace.Reset(KeepConnections: boolean = true);
begin
  ResetPlayers;
  if not KeepConnections then
    FillChar(FConnections, SizeOf(TLfsInSimConnections), #0);
  ViewPLID := 0;
end;

procedure TLfsRace.GameNotice(Notice: TLfsGameNotice; Data: Pointer);
begin
  case Notice of
    gnChanged: Update;
    gnBatchDone: BatchDone;
    gnStartAnew: Reset(false);
  end;
end;

procedure TLfsRace.ResetPlayers;
var
  i: Integer;
begin
  for i := Low(FPlayers) to High(FPlayers) do
    ResetPlayer(@FPlayers[i]);
end;

procedure TLfsRace.ResetPlayer(Player: PLfsDriver);
begin
  Player.State := [];
  ResetPlayerTraces(Player);
end;

procedure TLfsRace.ResetTraces;
var
  i: Integer;
begin
  for i := Low(FPlayers) to High(FPlayers) do
    ResetPlayerTraces(@FPlayers[i]);
end;

procedure TLfsRace.ResetPlayerTraces(Player: PLfsDriver);
begin
  Player.Traces.Head := 0;
  Player.Traces.Count := 0;
  Player.Traces.Limit := FTraces;
  Player.Traces.HasSample := false;
end;

function TLfsRace.Connection(UCID: byte): PLfsConnection;
begin
  if UCID = 0 then
    Result := nil // the host has no slot
  else
    Result := @FConnections[UCID];
end;

procedure TLfsRace.GamePacket(const packet);

  // Samples a moving car every UnitsPerTrace metres: the sample goes to its trace and,
  // while the track has no path, the step from the previous sample (with the car's height Z)
  // to the learned roads (not from the LFS Emulator: its cars drive where no road is)
  procedure SamplePosition(Player: PLfsDriver; Point: TPoint; Z: Single);
  begin
    with Player.Traces do
      begin
        if HasSample and (LfsDistance(LfsPoint(Sample), LfsPoint(Point)) < FUnitsPerTrace) then exit;
        if HasSample and (FTrackPath.Count = 0) and ((Game = nil) or Game.IsLfs) then
          FTrackRoads.Add(Player.PLID, LfsPoint(Sample), LfsPoint(Point), Z);
        Sample := Point;
        HasSample := true;
        if Limit = 0 then exit;
        if Count < Limit then
          begin
            Points[(Head + Count) mod Limit] := Point;
            Heights[(Head + Count) mod Limit] := Z;
            Inc(Count);
          end
        else
          begin
            // Full: overwrite the oldest point
            Points[Head] := Point;
            Heights[Head] := Z;
            Head := (Head + 1) mod Limit;
          end;
      end;
  end;

  // Name and plate of a player, from IS_NPL or IS_CPR
  procedure SetNames(Player: PLfsDriver; const PName, Plate: array of AnsiChar);
  begin
    LfsCopyStr(Player.PName, PName);
    LfsCopyStr(Player.Plate, Plate);
  end;

var
  i: Integer;
  Mci: ^IS_MCI;
  Npl: ^IS_NPL;
  Cpr: ^IS_CPR;
  Player: PLfsDriver;
  Conn: PLfsConnection;
begin
  case TLfsBuffer(packet)[1] of
    ISP_VER: // connected
      begin
        // To another LFS than before: the track of the name can be another one
        if FBuiltIn <> BuiltInCircuit then LoadTrack;
        FTrackTold := false;
        Refresh;
      end;
    ISP_NONE: // disconnected
      begin
        FTrackTold := false;
        SaveRoads;
        Reset;
      end;
    // ReqI: an answer to a request, not a start
    ISP_RST:
      if IS_RST(packet).ReqI = 0 then
        begin
          ResetPlayers;
          Refresh;
        end
      else
        exit;
    ISP_STA:
      begin
        SetTrack(LfsStr(IS_STA(packet).Track));
        FTrackTold := true;
        ViewPLID := IS_STA(packet).ViewPLID;
      end;
    ISP_NCN:
      begin
        Conn := Connection(IS_NCN(packet).UCID);
        if Conn = nil then exit;
        LfsCopyStr(Conn.UName, IS_NCN(packet).UName);
        Conn.Admin := IS_NCN(packet).Admin;
        Conn.Flags := IS_NCN(packet).Flags;
      end;
    ISP_NPL:
      begin
        Npl := @packet;
        if Npl.NumP = 0 then exit; // a join request: no player yet
        Player := self.Player(Npl.PLID);
        if Player = nil then exit;
        Player.Data := nil;
        Player.PLID := Npl.PLID;
        Player.UCID := Npl.UCID;
        SetNames(Player, Npl.PName, Npl.Plate);
        LfsCopyStr(Player.CName, Npl.CName);
        LfsCopyStr(Player.SName, Npl.SName);
        Player.AI := Npl.PType and PTYPE_AI <> 0;
        Player.Connection := Connection(Npl.UCID);
        if Assigned(Player.Connection) then
          Player.Connection.PLID := Player.PLID;
        Player.State := Player.State + [psfjoined];
      end;
    ISP_PLL:
      begin
        Player := self.Player(IS_PLL(packet).PLID);
        if Player = nil then exit;
        if Assigned(Player.Connection) and (Player.Connection.PLID = Player.PLID) then
          Player.Connection.PLID := 0;
        FTrackRoads.Forget(Player.PLID);
        ResetPlayer(Player);
      end;
    ISP_CPR:
      begin
        Cpr := @packet;
        // Not its AI drivers, which have names of their own
        for i := 1 to PlayerSlots do
          if (psfJoined in FPlayers[i].State) and (FPlayers[i].UCID = Cpr.UCID) and not FPlayers[i].AI then
            SetNames(@FPlayers[i], Cpr.PName, Cpr.Plate);
      end;
    ISP_TINY:
      if IS_TINY(packet).SubT in [TINY_REN, TINY_CLR] then
        Reset
      else
        exit;
    ISP_MCI:
      begin
        Mci := @packet;
        for i := 0 to Mci.NumC - 1 do
          begin
            Player := self.Player(Mci.Info[i].PLID);
            if (Player = nil) or not (psfjoined in Player.State) then continue;
            if LfsMoving(Mci.Info[i]) then
              SamplePosition(Player, Point(Round(LfsUnit(Mci.Info[i].X)), Round(LfsUnit(Mci.Info[i].Y))), LfsUnit(Mci.Info[i].Z));
            Player.Info := Mci.Info[i];
            Player.InfoTime := LfsSeconds;
            if (Mci.Info[i].Lap > 0) then
              Player.State := Player.State + [psfInRace]
            else
              Player.State := Player.State - [psfInRace];
          end;
        if GetTickCount - FRoadsSaved >= RoadsSaveInterval then
          SaveRoads(false);
      end;
  else
    exit; // nothing changed
  end;
  Changed;
end;

// The race changed: its update (player events, views, OnUpdate) runs once at the end of the
// Game's batch for all its packets; without a game (packets given directly) at once
procedure TLfsRace.Changed;
begin
  if Assigned(Game) then
    FChanged := true
  else
    Update;
end;

// At most every UpdateInterval ms: a sooner update is left to the timer, so the last change
// is never left out (on the main thread, as every batch: the program's message loop runs the timer)
procedure TLfsRace.BatchDone;
var
  Since: Cardinal;
begin
  if not FChanged then exit;
  Since := GetTickCount - FUpdated;
  if (FUpdateInterval = 0) or (Since >= FUpdateInterval) then
    begin
      Update;
      exit;
    end;
  if FUpdateTimer = nil then FUpdateTimer := LfsNewTimer(nil, UpdateTimer);
  if not FUpdateTimer.Enabled then
    begin
      FUpdateTimer.Interval := FUpdateInterval - Since;
      FUpdateTimer.Enabled := true;
    end;
end;

procedure TLfsRace.UpdateTimer(Sender: TObject);
begin
  FUpdateTimer.Enabled := false;
  if FChanged then
    Update;
end;

function TLfsRace.PlayerSlots: byte;
begin
  Result := Length(FPlayers); // Return the number of Player slots
end;

function TLfsRace.ViewUCID: byte;
var
  ViewPlayer: PLfsDriver;
begin
  ViewPlayer := Player(FViewPLID);
  if Assigned(ViewPlayer) then
    Result := ViewPlayer.UCID
  else
    Result := 0;
end;

// Player by PLID, or by UCID when IsUCID; nil for ID 0 or a connection without a player
function TLfsRace.Player(ID: byte; IsUCID: boolean = false): PLfsDriver;
begin
  Result := nil;
  if ID = 0 then exit;
  if IsUCID then
    ID := FConnections[ID].PLID;
  if ID > 0 then
    Result := @FPlayers[ID];
end;

class function TLfsRace.Ready(Player: PLfsDriver): boolean;
begin
  Result := Assigned(Player) and (Player.State = psReady);
end;

function TLfsRace.NextReady(var Slot: Integer; out Player: PLfsDriver): boolean;
begin
  Result := true;
  while Slot < PlayerSlots do
    begin
      Inc(Slot);
      Player := @FPlayers[Slot];
      if Ready(Player) then exit;
    end;
  Player := nil;
  Result := false;
end;

function TLfsRace.Position(Obj: CompCar): TLfsPosition;
begin
  Result := Position(Obj.X, Obj.Y, Obj.Heading);
end;

function TLfsRace.Position(X, Y: Longint; Heading: Longint): TLfsPosition;
begin
  Result.X := X;
  Result.Y := Y;
  Result.Heading := Heading;
end;

// Metres of Car to the right of the car From and ahead of it
procedure CarOffset(const From, Car: CompCar; out Side, Ahead: Extended);
begin
  LfsToLocal(LfsHeadingRad(From.Heading), LfsUnitDelta(Car.X, From.X), LfsUnitDelta(Car.Y, From.Y), Side, Ahead);
end;

// Directions of the car Info2 seen from the car Info1, added to Radar (so the
// directions of several cars can be collected, e.g. a car on each side). A car beside
// is only left or right; a car in front or behind is also left or right when it is in
// another lane.
function TLfsRace.Radar(Info1, Info2: CompCar; Radar: TLfsRaceRadar = []): TLfsRaceRadar;
var
  Side, Ahead: Extended;

  procedure AddSide;
  begin
    if Side >= 0 then
      Include(Result, rrpRight)
    else
      Include(Result, rrpLeft);
  end;

begin
  Result := Radar;
  CarOffset(Info1, Info2, Side, Ahead);
  if Abs(Ahead) <= RadarSideSpan then
    begin
      if Abs(Side) <= RadarReach then
        AddSide;
    end
  else if (Abs(Ahead) <= RadarReach) and (Abs(Side) <= RadarLineSpan) then
    begin
      if Ahead > 0 then
        Include(Result, rrpFront)
      else
        Include(Result, rrpBack);
      if Abs(Side) > RadarLaneWidth then
        AddSide;
    end;
end;

const
  DirectionRadar: array[TLfsRaceDirection] of TLfsRaceRadar = (
    [rrpFront], [rrpFront, rrpRight], [rrpRight], [rrpBack, rrpRight],
    [rrpBack], [rrpBack, rrpLeft], [rrpLeft], [rrpFront, rrpLeft]);
  DirectionNames: array[TLfsRaceDirection] of string = (
    'front', 'front-right', 'right', 'back-right', 'back', 'back-left', 'left', 'front-left');

class function TLfsRace.Direction(Radar: TLfsRaceRadar; var Dir: TLfsRaceDirection): boolean;
var
  d: TLfsRaceDirection;
begin
  for d := Low(TLfsRaceDirection) to High(TLfsRaceDirection) do
    if Radar = DirectionRadar[d] then
      begin
        Dir := d;
        Result := true;
        exit;
      end;
  Result := false;
end;

function TLfsRace.Directions(Player: PLfsDriver): TLfsRaceDirections;
begin
  Result := DistancesToDirections(Distances(Player));
end;

function TLfsRace.Distances(Player: PLfsDriver): TLfsRaceDistances;
var
  Slot: Integer;
  Other: PLfsDriver;
  Dir: TLfsRaceDirection;
  Distance: Single;
begin
  for Dir := Low(TLfsRaceDirection) to High(TLfsRaceDirection) do
    Result[Dir] := RadarNoCar;
  if not Ready(Player) then exit;
  Slot := 0;
  while NextReady(Slot, Other) do
    begin
      if (Other = Player) or not Direction(Radar(Player.Info, Other.Info), Dir) then continue;
      Distance := LfsCarDistance(Other.Info, Player.Info);
      if (Result[Dir] = RadarNoCar) or (Distance < Result[Dir]) then
        Result[Dir] := Distance;
    end;
end;

function TLfsRace.NearCars(Player: PLfsDriver): TLfsRaceNearCars;
var
  Slot, Count: Integer;
  Other: PLfsDriver;
  Side, Ahead: Extended;
begin
  Result := nil;
  if not Ready(Player) then exit;
  Slot := 0;
  Count := 0;
  while NextReady(Slot, Other) do
    begin
      if (Other = Player) or (LfsCarDistance(Other.Info, Player.Info) > RadarReach) then continue;
      CarOffset(Player.Info, Other.Info, Side, Ahead);
      SetLength(Result, Count + 1);
      Result[Count].Side := Side;
      Result[Count].Ahead := Ahead;
      // LFS's headings run anticlockwise
      Result[Count].Turn := LfsHeadingDegrees(Integer(Player.Info.Heading) - Other.Info.Heading);
      Inc(Count);
    end;
end;

class function TLfsRace.DistancesToDirections(const Distances: TLfsRaceDistances): TLfsRaceDirections;
var
  Dir: TLfsRaceDirection;
begin
  Result := [];
  for Dir := Low(TLfsRaceDirection) to High(TLfsRaceDirection) do
    if Distances[Dir] <> RadarNoCar then
      Include(Result, Dir);
end;

class function TLfsRace.DirectionsToStr(Directions: TLfsRaceDirections): string;
var
  d: TLfsRaceDirection;
begin
  Result := '';
  for d := Low(TLfsRaceDirection) to High(TLfsRaceDirection) do
    if d in Directions then
      begin
        if Result <> '' then Result := Result + ', ';
        Result := Result + DirectionNames[d];
      end;
end;

function TLfsRace.RelativePosition(Info1, Info2: CompCar): TLfsRacePosition;
begin
  // In LFS units: metres * 65536, exact (a power of two)
  Result.Distance := Round(LfsCarDistance(Info1, Info2) * 65536);
  Result.Radar := Radar(Info1, Info2);
end;

procedure TLfsRace.SetViewPLID(const Value: byte);
begin
  if (Value <> FViewPLID) and (Value <> 0) and Assigned(FOnViewerChange) then
    FOnViewerChange(self, @FPlayers[Value]);
  FViewPLID := Value;
end;

procedure TLfsRace.View(PLID: byte);
begin
  if PLID = FViewPLID then exit;
  ViewPLID := PLID;
  Update;
end;

function TLfsRace.GameNeeds: TLfsGameNeeds;
begin
  Result := [needCars];
end;

procedure TLfsRace.SetGame(const Value: TLfsBaseGame);
begin
  if Value = FGame then exit;
  LfsFollowGame(Self, FGame, Value);
  FGame := Value;
  Reset;
end;

procedure TLfsRace.Refresh(Options: TLfsRaceRefreshSet);
begin
  Update; // Run all handlers to update Player information (Especially removals) before resetting
  if rroConnections in Options then
    Game.Commands.Tiny(TINY_NCN, 1); // Request connection info
  if rroPlayers in Options then
    Game.Commands.Tiny(TINY_NPL, 1); // Request Player info
  if rroStat in Options then
    Game.Commands.Tiny(TINY_SST, 1); // Request state info
end;

procedure TLfsRace.Update;
var
  i: integer;
  Player: PLfsDriver;
  View: ILfsRaceView;
begin
  FChanged := false;
  FUpdated := GetTickCount;
  if Assigned(FUpdateTimer) then
    FUpdateTimer.Enabled := false;
  for i := Low(FPlayers) to High(FPlayers) do
    begin
      Player := @FPlayers[i];
      if Ready(Player) and not Player.Seen then
        begin
          Player.Seen := true;
          if Assigned(FOnPlayerAdd) then FOnPlayerAdd(self, Player);
        end
    end;
  for i := 0 to FViews.Count - 1 do
    if TObject(FViews[i]).GetInterface(ILfsRaceView, View) then
      View.UpdateData;
  if Assigned(FOnUpdate) then FOnUpdate(self);
  for i := Low(FPlayers) to High(FPlayers) do
    begin
      Player := @FPlayers[i];
      if not Ready(Player) and Player.Seen then
        begin
          Player.Seen := false;
          if Assigned(FOnPlayerRemove) then FOnPlayerRemove(self, Player);
        end
    end;
end;

procedure TLfsRace.Notification(AComponent: TComponent;
  Operation: TOperation);
begin
  inherited;
  if Operation <> opRemove then exit;
  if Assigned(FViews) then FViews.Remove(AComponent);
  if AComponent = FGame then FGame := nil;
end;
end.
