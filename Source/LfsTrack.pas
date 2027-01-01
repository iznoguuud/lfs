{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsTrack;

{$INCLUDE .\LfsDefines.inc}

interface

uses
  Windows, Classes, SysUtils, Math, LfsTypes;

const
  // The built-in circuit (MakeCircuit), in metres: each straight, and the half turns between them
  LfsCircuitStraight = 200;
  LfsCircuitRadius = 30;
  // Metres the nodes of LFS's paths lie above the position (CompCar's Z) of a car that drives over them
  LfsPathAboveCar = 0.43;

type
  TLfsTrackSide = (tsLeft, tsRight);

  // One node of a track path, in metres; limits are distances to the right of the
  // centre (left limits are negative)
  TLfsTrackNode = record
    Section: Integer; // nodes of one continuous piece have the same section
    X, Y, Z: Single;
    DirX, DirY: Single;
    OuterLeft, OuterRight: Single;
    RoadLeft, RoadRight: Single;
  end;

  TLfsSingleArray = LfsTypes.TLfsSingleArray;
  TLfsBooleanArray = LfsTypes.TLfsBooleanArray;

  TLfsTrackSplits = array[0..2] of Integer;

  // A place beside the lap's centre line: the node before it, the metres from the finish line along it and those to
  // the right of it, and the way of the road there
  TLfsTrackPlace = record
    Node: Integer;
    Along, Right: Double;
    DirX, DirY: Double;
  end;

  // Path of one track configuration: LFS data\smx\<track>.pth ("SRPATH", LFS 0.8)
  // or the older "LFSPTH" format. Open configurations have no nodes. The road edges,
  // the pieces and the bounds never change: they are worked out once, on loading.
  TLfsTrackPath = class
  private
    FNodes: array of TLfsTrackNode;
    FEdges: array[TLfsTrackSide] of TLfsPointArray;
    FJoined: TLfsBooleanArray;
    FBounds: TLfsRect;
    FFinish: Integer;
    FSplits: TLfsTrackSplits;
    // The lap (NeedLap): its nodes from the finish line on, the metres to each and, last, all round
    FLapNodes: array of Integer;
    FLapAlong: TLfsDoubleArray;
    procedure NodesSet;
    // The nodes First .. First + Count - 1 of a lap, in driving order: those round the finish line, which end where
    // they begin. False for an open configuration, a drag strip or a skid pad.
    function FindLap(out First, Count: Integer): boolean;
    procedure NeedLap;
    function GetLapNode(Index: Integer): Integer;
    function LapPoint(Index: Integer): TLfsPoint;
    function GetCount: Integer;
    function GetNode(Index: Integer): TLfsTrackNode;
    function GetEdges(Side: TLfsTrackSide): TLfsPointArray;
  public
    constructor Create;
    procedure Clear;
    function LoadFromFile(const FileName: string): boolean;
    // The path of a track configuration (BL1) from LFS's folder, given with its trailing backslash; none for '' or a
    // track without one
    function LoadTrack(const LfsFolder, Track: string): boolean;
    // The built-in circuit: two straights of 200 m and two left half turns of 30 m radius, from the finish line at 0, 0
    // north (LfsCircuitStraight, LfsCircuitRadius). Its splits are at the nodes nearest to the thirds of the lap
    procedure MakeCircuit;
    // Whether node Index - 1 and node Index belong to one continuous piece
    function Connected(Index: Integer): boolean;
    // Edge of the road at node Index
    function RoadEdge(Index: Integer; Side: TLfsTrackSide): TLfsPoint;
    // The nodes of a lap in driving order, the first at the finish line; none for a configuration without a lap
    function LapCount: Integer;
    property LapNodes[Index: Integer]: Integer read GetLapNode;
    // Metres of a lap, 0 for none
    function LapLength: Double;
    // The metres from the finish line to each split; none without a lap or without splits
    function LapSplits: TLfsDoubleArray;
    // The sector, from 1, of a place so many metres after the finish line; 0 without splits
    function SectorAt(Along: Double): Integer;
    // Where X, Y is beside the lap; false without one
    function Locate(X, Y: Double; out Place: TLfsTrackPlace): boolean;
    // Rectangle of the nodes; false without nodes
    function Bounds(var Rect: TLfsRect): boolean;
    property Count: Integer read GetCount;
    property Nodes[Index: Integer]: TLfsTrackNode read GetNode;
    // Road edge at every node
    property Edges[Side: TLfsTrackSide]: TLfsPointArray read GetEdges;
    // Joined[i]: Connected(i) for every node
    property Joined: TLfsBooleanArray read FJoined;
    // The nodes at the finish line and at the splits, -1 for none
    property Finish: Integer read FFinish;
    property Splits: TLfsTrackSplits read FSplits;
  end;

  TLfsWordArray = array of Word;

  // One learned road: a continuous line of points, in metres. Weights[i]: the number of
  // samples (near ones count fully, farther ones less) point i is the average of; Spread[i]:
  // the same average of their squared distances across the road (how wide cars drive).
  // Visits[i]: how often cars came back over point i after it was learned (a car's
  // continuous pass once; another car or a later lap again).
  // Heights[i]: the height (metres, the cars' Z) of the cars driving over point i, the same
  // kind of average of HeightWeights[i] samples; 0 samples: not known yet (a line of a file
  // from before heights were kept, until cars drive there again).
  TLfsTrackLine = record
    Points: TLfsPointArray;
    Weights: TLfsSingleArray;
    Spread: TLfsSingleArray;
    Visits: TLfsWordArray;
    Heights: TLfsSingleArray;
    HeightWeights: TLfsSingleArray;
    Count: Integer;
    Changed: Cardinal; // GetTickCount when it last got a point
    Sessions: Word; // sessions it ended without being a road (pending), 0 = a road
  end;

  TLfsTrackLineArray = array of TLfsTrackLine;

  // Where a learned point is: line and index in it
  TLfsTrackPointRef = record
    Line, Index: Integer;
  end;

  // A learned point of a grid cell, linked to the next point of the same cell
  TLfsTrackCellEntry = record
    Point: TLfsTrackPointRef;
    Next: Integer; // -1 = last
  end;

  TLfsInt64Array = array of Int64;
  TLfsIntegerArray = array of Integer;
  TLfsTrackCellEntryArray = array of TLfsTrackCellEntry;
  TLfsTrackPointRefArray = array of TLfsTrackPointRef;

const
  RoadsRecentPoints = 64; // learned points a car remembers visiting: about 50 to 100 m of road

type
  // The learned points a car visited lately, a ring: a car's continuous pass visits a point
  // once (also when cars drive close together, taking turns over it); a later lap has left
  // the ring
  TLfsTrackRecent = record
    Points: array[0..RoadsRecentPoints - 1] of TLfsTrackPointRef;
    Head, Count: Integer;
  end;

  // Roads learned from where cars drive, one centre line per road. A car extends its
  // line while it drives where no road is known; on a known road (within
  // RoadsMergeDistance of a learned segment: both lanes and directions) each sample pulls
  // the nearest learned point toward it, so the line settles in the middle of the
  // traffic. A new road starts and ends on the known roads it leaves and joins; a car
  // driving on from the end of a road extends that road. A road is where cars come back:
  // its points were revisited at least RoadsMinVisits times and at least RoadsBusyShare as
  // often as the busiest point. Where one car went once (off the road) or cars rarely go
  // is not.
  TLfsTrackRoads = class
  private
    FLines: TLfsTrackLineArray;
    FLineCount: Integer;
    FOpen: array[Byte] of Integer; // line a car extends, -1 = none
    FOnRoad: array[Byte] of boolean; // a car's last sample was on a known road
    FRecent: array[Byte] of TLfsTrackRecent;
    FBusiest: Word; // most visits of a point
    FDriven: boolean; // cars drove here (Add) since loading or the last session's CleanUp
    // Grid of RoadsCellSize cells (open addressing): first entry of each cell's points
    FCellKeys: TLfsInt64Array;
    FCellHeads: TLfsIntegerArray;
    FCellCount: Integer;
    FEntries: TLfsTrackCellEntryArray;
    FEntryCount: Integer;
    FNear: TLfsTrackPointRefArray;
    FNearCount: Integer;
    function CellKey(const P: TLfsPoint; dx, dy: Integer): Int64;
    function FindCell(Key: Int64; var Slot: Integer): boolean;
    procedure Mark(Line, Index: Integer);
    procedure FindNear(const P: TLfsPoint);
    function OnRoad(const P: TLfsPoint; OpenLine: Integer; var Ref: TLfsTrackPointRef; var Closest: TLfsPoint): boolean;
    function RoadEnd(const P: TLfsPoint): Integer;
    function Extended(Line: Integer): boolean;
    procedure Correct(const Ref: TLfsTrackPointRef; const Closest, P: TLfsPoint; Z: Single);
    procedure Visit(PLID: Byte; const A, B: TLfsPoint);
    function Revisit(PLID: Byte; const Ref: TLfsTrackPointRef): boolean;
    function Stretch(const Line: TLfsTrackLine; Need: Word; var Start, First, Size: Integer): boolean;
    procedure AppendPoint(Line: Integer; const P: TLfsPoint; Z: Single);
    procedure Append(Line: Integer; const P: TLfsPoint; Z: Single);
    function NewLine(const P: TLfsPoint; Z: Single): Integer;
    procedure AddLine(const Source: TLfsTrackLine; First, Size: Integer);
    procedure Smooth(const Source: TLfsTrackLine; First, Size: Integer; Need: Word; var Road: TLfsTrackLine);
    procedure KeepPending(const Source: TLfsTrackLine; First, Last: Integer; Final: boolean);
    procedure FadeVisits;
    function GetLine(Index: Integer): TLfsTrackLine;
  public
    constructor Create;
    procedure Clear;
    // Car PLID moved from A to B, where its height is Z (metres); a longer move than
    // RoadsMaxJump (pits, reset) ends its line
    procedure Add(PLID: Byte; const A, B: TLfsPoint; Z: Single);
    // The car left: its line ends
    procedure Forget(PLID: Byte);
    // Roads (NextStretch) smoothed to flowing curves; the rest of the lines (not a road yet:
    // where cars went off the road, rarely go or drove only once so far) pending, so that
    // learning goes on. StaleAfter 0: all lines, at the end of a session: the cars' lines end,
    // pending lines age a session (only one in which cars drove here, Driven) and go after
    // RoadsPendingSessions. Otherwise only the lines no car extends that got no point for
    // StaleAfter ms (the others are still being learned).
    procedure CleanUp(StaleAfter: Cardinal = 0);
    // Visits a point needs to be road: RoadsMinVisits, and RoadsBusyShare of the busiest
    function MinVisits: Word;
    // Width of the road at a point, metres: the spread of the cars on it and a car's width,
    // at least a lane
    function Width(const Line: TLfsTrackLine; Index: Integer): Single;
    // Height of the cars at a point (metres); false where it is not known yet
    function Height(const Line: TLfsTrackLine; Index: Integer; out Z: Single): boolean;
    // Heights of points First..First + Size - 1 of a line in Z[0..Size - 1], Known[j] where
    // point First + j has one: the known ones, and between two of them across a gap of at most
    // RoadsHeightGap metres, evenly; false when none is known. Longer stretches without heights
    // (roads learned before heights were kept, not driven since) could be anywhere above or
    // below: the height of a point nearby (a bridge, a ramp) would stand them in the air.
    function StretchHeights(const Line: TLfsTrackLine; First, Size: Integer; var Z: TLfsSingleArray; var Known: TLfsBooleanArray): boolean;
    // Next road of a line from point Start on: a run of points with MinVisits (gaps of at
    // most RoadsMaxGap bridged: a road is one solid piece), at least RoadsMinLength long;
    // points First..First + Size - 1 (Start moves past it); false when there is none
    function NextStretch(const Line: TLfsTrackLine; var Start, First, Size: Integer): boolean;
    // Rectangle of the roads; false without any
    function Bounds(var Rect: TLfsRect): boolean;
    // The lines (roads and pending lines) to an "LFSROADS" file, with their visits
    function SaveToFile(const FileName: string): boolean;
    function LoadFromFile(const FileName: string): boolean;
    property LineCount: Integer read FLineCount;
    property Lines[Index: Integer]: TLfsTrackLine read GetLine;
    // Cars drove here (Add) in this session: since loading, Clear or the end of the last
    // session (CleanUp with StaleAfter 0); a session without is no session for the roads
    property Driven: boolean read FDriven;
  end;

const
  RoadsMergeDistance = 6.0; // metres: closer to a learned road is that road (lanes, directions)
  RoadsPointSpacing = 3.0; // metres: most between two learned points
  RoadsMaxJump = 40.0; // metres: a longer move is not driving
  RoadsMaxWeight = 30; // a learned point keeps following the traffic: average of at most this many
  RoadsMinLength = 2 * RoadsMergeDistance; // metres: a shorter stretch is no road
  RoadsMaxGap = 2 * RoadsMergeDistance; // metres: a road goes on over a shorter quiet stretch
  RoadsCarWidth = 2.0; // metres
  RoadsSmoothSpacing = 2.5; // metres between the points of a cleaned up road
  RoadsSmoothReach = 15.0; // metres: a cleaned up road follows a quadratic fit this far each way
  RoadsLaneWidth = 4.0; // metres: a road is at least this wide
  RoadsMinVisits = 2; // revisits of a road at the least
  RoadsPendingSessions = 5; // sessions a line may end without being a road; then it goes
  RoadsBusyShare = 0.1; // revisits of a road at the least, as a share of the busiest point
  // visits of the busiest point when loaded (past sessions): at most RoadsMinVisits / RoadsBusyShare,
  // so a road needs RoadsMinVisits again and then RoadsBusyShare of the new traffic
  RoadsLoadedBusiest = 20;
  RoadsLevelGap = 3.0; // metres: a car higher or lower than a point is on another level (a bridge)
  RoadsHeightGap = 25.0; // metres of a road without heights filled in between two known ones
  RoadsStaleTime = 5 * 60 * 1000; // ms: a line no car extended for this long is learned
  RoadsSaveInterval = 60 * 1000; // ms: how often a race cleans up and keeps its learned roads

implementation

// The whole file in memory; false when it is missing or cannot be read (locked, for one)
function OpenFileStream(const FileName: string; out Stream: TMemoryStream): boolean;
begin
  Result := false;
  Stream := nil;
  if not FileExists(FileName) then exit;
  Stream := TMemoryStream.Create;
  try
    try
      Stream.LoadFromFile(FileName);
      Result := true;
    except
      on EStreamError do ;
    end;
  finally
    if not Result then FreeAndNil(Stream);
  end;
end;

// Length of the segment from point Index - 1 to point Index
function SegmentLength(const Points: TLfsPointArray; Index: Integer): Extended;
begin
  Result := LfsDistance(Points[Index], Points[Index - 1]);
end;

// Point Index of the Steps even steps from A to B
function StepPoint(const A, B: TLfsPoint; Index, Steps: Integer): TLfsPoint;
begin
  Result := LfsLerp(A, B, Index / Steps);
end;

{ TLfsTrackPath }

constructor TLfsTrackPath.Create;
begin
  inherited;
  Clear;
end;

procedure TLfsTrackPath.Clear;
var
  Side: TLfsTrackSide;
begin
  SetLength(FNodes, 0);
  for Side := tsLeft to tsRight do
    SetLength(FEdges[Side], 0);
  SetLength(FJoined, 0);
  FLapNodes := nil;
  FLapAlong := nil;
  FFinish := -1;
  FillChar(FSplits, SizeOf(FSplits), $FF);
end;

function TLfsTrackPath.GetEdges(Side: TLfsTrackSide): TLfsPointArray;
begin
  Result := FEdges[Side];
end;

function TLfsTrackPath.GetCount: Integer;
begin
  Result := Length(FNodes);
end;

function TLfsTrackPath.GetNode(Index: Integer): TLfsTrackNode;
begin
  Result := FNodes[Index];
end;

function TLfsTrackPath.LoadFromFile(const FileName: string): boolean;
var
  Stream: TMemoryStream;
  Data: PByteArray;
  Magic: AnsiString;
  HeaderSize, NodeSize, SectionSize, n, i, Offset: Integer;

  function Int(At: Integer): Integer;
  begin
    Move(Data[At], Result, SizeOf(Result));
  end;

  function Float(At: Integer): Single;
  begin
    Move(Data[At], Result, SizeOf(Result));
  end;

begin
  Clear;
  Result := false;
  if not OpenFileStream(FileName, Stream) then exit;
  try
    if Stream.Size < 16 then exit;
    Data := Stream.Memory;
    SetString(Magic, PAnsiChar(@Data[0]), 6);
    // SRPATH: 56 byte header, 44 byte nodes starting with a section number.
    // LFSPTH: 16 byte header, 40 byte nodes.
    if Magic = 'SRPATH' then
      begin
        HeaderSize := 56;
        NodeSize := 44;
        SectionSize := 4;
        if Stream.Size < HeaderSize then exit;
        FFinish := Int(24);
        for i := 0 to High(FSplits) do
          FSplits[i] := Int(28 + 4 * i);
      end
    else if Magic = 'LFSPTH' then
      begin
        HeaderSize := 16;
        NodeSize := 40;
        SectionSize := 0;
        FFinish := Int(12);
      end
    else
      exit;
    if (Stream.Size < HeaderSize) or ((Stream.Size - HeaderSize) mod NodeSize <> 0) then exit;
    n := (Stream.Size - HeaderSize) div NodeSize;
    SetLength(FNodes, n);
    for i := 0 to n - 1 do
      begin
        Offset := HeaderSize + i * NodeSize;
        if SectionSize > 0 then
          FNodes[i].Section := Int(Offset)
        else
          FNodes[i].Section := 0;
        Inc(Offset, SectionSize);
        FNodes[i].X := LfsUnit(Int(Offset));
        FNodes[i].Y := LfsUnit(Int(Offset + 4));
        FNodes[i].Z := LfsUnit(Int(Offset + 8));
        FNodes[i].DirX := Float(Offset + 12);
        FNodes[i].DirY := Float(Offset + 16);
        FNodes[i].OuterLeft := Float(Offset + 24);
        FNodes[i].OuterRight := Float(Offset + 28);
        FNodes[i].RoadLeft := Float(Offset + 32);
        FNodes[i].RoadRight := Float(Offset + 36);
      end;
    NodesSet;
    Result := true;
  finally
    Stream.Free;
  end;
end;

// What comes of the nodes: the pieces, the road's edges, the bounds
procedure TLfsTrackPath.NodesSet;
var
  i, n: Integer;
  Step, MaxStep, Width: Double;
  Side: TLfsTrackSide;
  Empty: boolean;

  // Distance from node i - 1 to node i
  function NodeStep(i: Integer): Extended;
  begin
    Result := LfsDistance(LfsPoint(FNodes[i].X, FNodes[i].Y), LfsPoint(FNodes[i - 1].X, FNodes[i - 1].Y));
  end;

begin
  n := Length(FNodes);
  Step := 0;
  for i := 1 to n - 1 do
    Step := Step + NodeStep(i);
  // A gap of more than three average steps separates two pieces
  if n > 1 then MaxStep := 3 * Step / (n - 1) else MaxStep := 0;
  // Pieces, road edges (the right of the direction (DirX, DirY) is (DirY, -DirX)), bounds
  SetLength(FJoined, n);
  for Side := tsLeft to tsRight do
    SetLength(FEdges[Side], n);
  Empty := true;
  for i := 0 to n - 1 do
    with FNodes[i] do
      begin
        FJoined[i] := (i > 0) and (Section = FNodes[i - 1].Section) and (NodeStep(i) <= MaxStep);
        for Side := tsLeft to tsRight do
          begin
            if Side = tsLeft then Width := RoadLeft else Width := RoadRight;
            FEdges[Side][i] := LfsPoint(X + DirY * Width, Y - DirX * Width);
          end;
        LfsExtendRect(FBounds, X, Y, Empty);
      end;
end;

procedure TLfsTrackPath.MakeCircuit;
const
  Straight = LfsCircuitStraight;
  StraightStep = 10;
  Radius = LfsCircuitRadius;
  Arc = 12; // steps of a half turn
  Road = 6; // from its middle to an edge
  Outer = 10;

  procedure Add(X, Y, DirX, DirY: Double);
  var
    n: Integer;
  begin
    n := Length(FNodes);
    SetLength(FNodes, n + 1);
    FillChar(FNodes[n], SizeOf(FNodes[n]), 0);
    FNodes[n].X := X;
    FNodes[n].Y := Y;
    FNodes[n].DirX := DirX;
    FNodes[n].DirY := DirY;
    FNodes[n].RoadLeft := -Road;
    FNodes[n].RoadRight := Road;
    FNodes[n].OuterLeft := -Outer;
    FNodes[n].OuterRight := Outer;
  end;

var
  Half, i: Integer;
  Sign, Turn: Double;
begin
  Clear;
  for Half := 0 to 1 do
    begin
      Sign := 1 - 2 * Half;
      for i := 0 to Straight div StraightStep - 1 do
        Add(-2 * Radius * Half, Straight * Half + Sign * i * StraightStep, 0, Sign);
      for i := 0 to Arc - 1 do
        begin
          Turn := Pi * i / Arc;
          Add(-Radius + Sign * Radius * Cos(Turn), Straight * (1 - Half) + Sign * Radius * Sin(Turn), -Sign * Sin(Turn),
            Sign * Cos(Turn));
        end;
    end;
  FFinish := 0;
  FSplits[0] := Straight div StraightStep; // the end of the first straight
  FSplits[1] := Length(FNodes) div 2 + FSplits[0] div 2; // the middle of the second one
  NodesSet;
end;


function TLfsTrackPath.LoadTrack(const LfsFolder, Track: string): boolean;
begin
  Clear;
  Result := (LfsFolder <> '') and LoadFromFile(LfsFolder + 'data\smx\' + Track + '.pth');
end;

function TLfsTrackPath.Connected(Index: Integer): boolean;
begin
  Result := (Index > 0) and (Index < Length(FJoined)) and FJoined[Index];
end;

function TLfsTrackPath.FindLap(out First, Count: Integer): boolean;
const
  MaxStep = 50; // metres between two nodes that follow each other on the road
  MaxClosing = 25; // and from the last one of a lap to its first
  MaxBeside = 1.5; // the way of the last one
var
  From, Last, Less, i: Integer;

  // Whether node A lies ahead of node B, at most so many metres away and beside its way
  function Follows(A, B: Integer; Most, Beside: Extended): boolean;
  var
    dx, dy: Extended;
  begin
    dx := FNodes[A].X - FNodes[B].X;
    dy := FNodes[A].Y - FNodes[B].Y;
    with FNodes[B] do
      Result := (Hypot(dx, dy) <= Most) and (dx * DirX + dy * DirY > 0) and
        (Abs(dx * DirY - dy * DirX) <= Beside) and (DirX * FNodes[A].DirX + DirY * FNodes[A].DirY > 0);
  end;

begin
  First := FFinish;
  Count := 0;
  Result := false;
  if (First < 0) or (First >= Length(FNodes)) then exit;
  From := First;
  Last := First;
  while (From > 0) and Follows(From, From - 1, MaxStep, MaxStep) do
    Dec(From);
  while (Last < High(FNodes)) and Follows(Last + 1, Last, MaxStep, MaxStep) do
    Inc(Last);
  // Other roads can follow the lap's nodes, or come before them, without a gap: the fewest nodes less that close it
  for Less := 0 to Last - From - 10 do
    for i := 0 to Less do
      begin
        First := From + i;
        Count := Last - From + 1 - Less;
        if (First > FFinish) or (First + Count <= FFinish) or
          not Follows(First, First + Count - 1, MaxClosing, MaxBeside) then continue;
        Result := true;
        exit;
      end;
end;
// FLapNodes and FLapAlong, the first time they are asked for
procedure TLfsTrackPath.NeedLap;
var
  First, Count, i: Integer;
begin
  if Assigned(FLapAlong) or (Length(FNodes) = 0) then exit;
  SetLength(FLapAlong, 1);
  FLapAlong[0] := 0;
  if not FindLap(First, Count) then exit;
  SetLength(FLapNodes, Count);
  SetLength(FLapAlong, Count + 1);
  for i := 0 to Count - 1 do
    FLapNodes[i] := First + (FFinish - First + i) mod Count;
  for i := 1 to Count do
    FLapAlong[i] := FLapAlong[i - 1] + LfsDistance(LapPoint(i - 1), LapPoint(i));
end;

// Node Index of FLapNodes, the first again after the last
function TLfsTrackPath.LapPoint(Index: Integer): TLfsPoint;
begin
  with FNodes[FLapNodes[Index mod Length(FLapNodes)]] do
    Result := LfsPoint(X, Y);
end;

function TLfsTrackPath.GetLapNode(Index: Integer): Integer;
begin
  NeedLap;
  Result := FLapNodes[Index];
end;

function TLfsTrackPath.LapCount: Integer;
begin
  NeedLap;
  Result := Length(FLapNodes);
end;

function TLfsTrackPath.LapLength: Double;
begin
  if LapCount = 0 then Result := 0 else Result := FLapAlong[High(FLapAlong)];
end;

function TLfsTrackPath.LapSplits: TLfsDoubleArray;
var
  i, j: Integer;
begin
  Result := nil;
  for i := 0 to High(FSplits) do
    for j := 1 to LapCount - 1 do
      if FLapNodes[j] = FSplits[i] then
        begin
          SetLength(Result, Length(Result) + 1);
          Result[High(Result)] := FLapAlong[j];
        end;
end;

function TLfsTrackPath.SectorAt(Along: Double): Integer;
var
  Splits: TLfsDoubleArray;
  i: Integer;
begin
  Splits := LapSplits;
  Result := Ord(Assigned(Splits));
  for i := 0 to High(Splits) do
    if Along >= Splits[i] then Inc(Result);
end;

function TLfsTrackPath.Locate(X, Y: Double; out Place: TLfsTrackPlace): boolean;
var
  i: Integer;
  P, A, B: TLfsPoint;
  T: Single;
  Step, Off, Best: Double;
begin
  Result := LapCount > 0;
  P := LfsPoint(X, Y);
  Best := MaxDouble;
  // The nearest of the lines from a node to the next
  for i := 0 to LapCount - 1 do
    begin
      A := LapPoint(i);
      B := LapPoint(i + 1);
      if not LfsProject(P, A, B, T) then continue;
      T := EnsureRange(T, 0, 1);
      Off := LfsDistance(P, LfsLerp(A, B, T));
      if Off >= Best then continue;
      Best := Off;
      Step := FLapAlong[i + 1] - FLapAlong[i];
      Place.Node := FLapNodes[i];
      Place.Along := FLapAlong[i] + T * Step;
      Place.DirX := (B.X - A.X) / Step;
      Place.DirY := (B.Y - A.Y) / Step;
      Place.Right := (X - A.X) * Place.DirY - (Y - A.Y) * Place.DirX;
    end;
end;

function TLfsTrackPath.RoadEdge(Index: Integer; Side: TLfsTrackSide): TLfsPoint;
begin
  Result := FEdges[Side][Index];
end;

function TLfsTrackPath.Bounds(var Rect: TLfsRect): boolean;
begin
  Result := Length(FNodes) > 0;
  if Result then
    Rect := FBounds;
end;
{ TLfsTrackRoads }

// Room for Capacity points in every array of a line
procedure SetCapacity(var Line: TLfsTrackLine; Capacity: Integer);
begin
  SetLength(Line.Points, Capacity);
  SetLength(Line.Weights, Capacity);
  SetLength(Line.Spread, Capacity);
  SetLength(Line.Visits, Capacity);
  SetLength(Line.Heights, Capacity);
  SetLength(Line.HeightWeights, Capacity);
end;

// LfsReserve of the arrays of this unit
procedure LfsReserve(var A: TLfsTrackCellEntryArray; Needed, Minimum: Integer); overload;
begin
  if Length(A) < Needed then SetLength(A, LfsGrowCapacity(Length(A), Needed, Minimum));
end;

procedure LfsReserve(var A: TLfsTrackPointRefArray; Needed, Minimum: Integer); overload;
begin
  if Length(A) < Needed then SetLength(A, LfsGrowCapacity(Length(A), Needed, Minimum));
end;

procedure LfsReserve(var A: TLfsTrackLineArray; Needed, Minimum: Integer); overload;
begin
  if Length(A) < Needed then SetLength(A, LfsGrowCapacity(Length(A), Needed, Minimum));
end;

const
  NoCell = Low(Int64); // empty slot of the cell table
  // A point within RoadsMergeDistance of a segment is within this of one of its ends,
  // so the 3 x 3 cells around it hold that end
  RoadsCellSize = RoadsMergeDistance + RoadsPointSpacing;

constructor TLfsTrackRoads.Create;
begin
  inherited;
  Clear;
end;

procedure TLfsTrackRoads.Clear;
var
  PLID: Byte;
begin
  SetLength(FLines, 0);
  FLineCount := 0;
  SetLength(FCellKeys, 0);
  SetLength(FCellHeads, 0);
  FCellCount := 0;
  SetLength(FEntries, 0);
  FEntryCount := 0;
  FNearCount := 0;
  FBusiest := 0;
  FDriven := false;
  // Points are renumbered: the cars' recent visits are gone
  FillChar(FRecent, SizeOf(FRecent), 0);
  for PLID := Low(Byte) to High(Byte) do
    begin
      FOpen[PLID] := -1;
      FOnRoad[PLID] := false;
    end;
end;

function TLfsTrackRoads.GetLine(Index: Integer): TLfsTrackLine;
begin
  Result := FLines[Index];
end;

// Key of the cell dx, dy cells away from the cell of P
function TLfsTrackRoads.CellKey(const P: TLfsPoint; dx, dy: Integer): Int64;
begin
  Result := (Int64(Floor(P.X / RoadsCellSize) + dx) shl 32) or
    (Int64(Floor(P.Y / RoadsCellSize) + dy) and $FFFFFFFF);
end;

// Slot of Key in the cell table: true when it is there, otherwise the free slot for it
function TLfsTrackRoads.FindCell(Key: Int64; var Slot: Integer): boolean;
var
  Mask: Integer;
begin
  Result := false;
  if Length(FCellKeys) = 0 then exit;
  Mask := Length(FCellKeys) - 1;
  Slot := Integer((Key * 2654435761) shr 16) and Mask;
  while FCellKeys[Slot] <> NoCell do
    begin
      if FCellKeys[Slot] = Key then
        begin
          Result := true;
          exit;
        end;
      Slot := (Slot + 1) and Mask;
    end;
end;

// Adds the point to the points of its cell, unless it is there already
procedure TLfsTrackRoads.Mark(Line, Index: Integer);
var
  OldKeys: TLfsInt64Array;
  OldHeads: TLfsIntegerArray;
  Key: Int64;
  i, Slot: Integer;
begin
  if 2 * (FCellCount + 1) > Length(FCellKeys) then
    begin
      // Grow (power of two) and re-insert
      OldKeys := Copy(FCellKeys);
      OldHeads := Copy(FCellHeads);
      SetLength(FCellKeys, LfsGrowCapacity(Length(OldKeys), 2 * (FCellCount + 1), 1024));
      SetLength(FCellHeads, Length(FCellKeys));
      for i := 0 to High(FCellKeys) do
        FCellKeys[i] := NoCell;
      for i := 0 to High(OldKeys) do
        if (OldKeys[i] <> NoCell) and not FindCell(OldKeys[i], Slot) then
          begin
            FCellKeys[Slot] := OldKeys[i];
            FCellHeads[Slot] := OldHeads[i];
          end;
    end;
  Key := CellKey(FLines[Line].Points[Index], 0, 0);
  if FindCell(Key, Slot) then
    begin
      i := FCellHeads[Slot];
      while i >= 0 do
        begin
          if (FEntries[i].Point.Line = Line) and (FEntries[i].Point.Index = Index) then exit;
          i := FEntries[i].Next;
        end;
    end
  else
    begin
      FCellKeys[Slot] := Key;
      FCellHeads[Slot] := -1;
      Inc(FCellCount);
    end;
  LfsReserve(FEntries, FEntryCount + 1, 1024);
  FEntries[FEntryCount].Point.Line := Line;
  FEntries[FEntryCount].Point.Index := Index;
  FEntries[FEntryCount].Next := FCellHeads[Slot];
  FCellHeads[Slot] := FEntryCount;
  Inc(FEntryCount);
end;

// The learned points of the 3 x 3 cells around P, into FNear
procedure TLfsTrackRoads.FindNear(const P: TLfsPoint);
var
  dx, dy, Slot, Entry: Integer;
begin
  FNearCount := 0;
  for dx := -1 to 1 do
    for dy := -1 to 1 do
      if FindCell(CellKey(P, dx, dy), Slot) then
        begin
          Entry := FCellHeads[Slot];
          while Entry >= 0 do
            begin
              LfsReserve(FNear, FNearCount + 1, 64);
              FNear[FNearCount] := FEntries[Entry].Point;
              Inc(FNearCount);
              Entry := FEntries[Entry].Next;
            end;
        end;
end;

// Whether P is on a learned road: within RoadsMergeDistance of a segment it projects onto,
// or of a corner it is past both segments of (beyond the end of a road is not on it). Ref
// is the start of the nearest such segment, Closest the point on it. The last stretch of the car's own open line
// (where it just came from) does not count.
function TLfsTrackRoads.OnRoad(const P: TLfsPoint; OpenLine: Integer; var Ref: TLfsTrackPointRef; var Closest: TLfsPoint): boolean;
var
  i, j, ExcludeFrom: Integer;
  A, B, Q: TLfsPoint;
  Best, t, d, Walked: Single;

  // Where P projects onto segment j of a line: 0 at its start, 1 at its end (0.5 for a
  // segment of no length)
  function Project(const Line: TLfsTrackLine; j: Integer): Single;
  var
    T: Single;
  begin
    LfsProject(P, Line.Points[j], Line.Points[j + 1], T);
    Result := T;
  end;

begin
  Result := false;
  // Own open line: its last 2 * RoadsMergeDistance metres do not count
  ExcludeFrom := MaxInt;
  if OpenLine >= 0 then
    with FLines[OpenLine] do
      begin
        ExcludeFrom := Count - 1;
        Walked := 0;
        while (ExcludeFrom > 0) and (Walked < 2 * RoadsMergeDistance) do
          begin
            Walked := Walked + SegmentLength(Points, ExcludeFrom);
            Dec(ExcludeFrom);
          end;
      end;
  Best := RoadsMergeDistance;
  FindNear(P);
  for i := 0 to FNearCount - 1 do
    with FNear[i], FLines[Line] do
      // The two segments at the point
      for j := Index - 1 to Index do
        begin
          if (j < 0) or (j + 1 >= Count) then continue;
          if (Line = OpenLine) and (j + 1 > ExcludeFrom) then continue;
          A := Points[j];
          B := Points[j + 1];
          if not LfsProject(P, A, B, t) then continue;
          // Before the segment: on the one before it, or past the corner between them (not
          // before the line's start). After it likewise.
          if t < 0 then
            if (j = 0) or (Project(FLines[Line], j - 1) <= 1) then continue else t := 0;
          if t > 1 then
            if (j + 2 = Count) or (Project(FLines[Line], j + 1) >= 0) then continue else t := 1;
          Q := LfsLerp(A, B, t);
          d := LfsDistance(Q, P);
          if d > Best then continue;
          Best := d;
          Ref.Line := Line;
          Ref.Index := j;
          Closest := Q;
          Result := true;
        end;
end;

// Line whose last point is the nearest within RoadsMergeDistance of P, when that road
// ends there: no car extends it and it does not join another road; -1 = none
function TLfsTrackRoads.RoadEnd(const P: TLfsPoint): Integer;
var
  i: Integer;
  Best, d: Single;
  Ref: TLfsTrackPointRef;
  Closest: TLfsPoint;
begin
  Result := -1;
  Best := RoadsMergeDistance;
  FindNear(P);
  for i := 0 to FNearCount - 1 do
    with FNear[i], FLines[Line] do
      if (Index > 0) and (Index = Count - 1) then
        begin
          d := LfsDistance(Points[Index], P);
          if d > Best then continue;
          Best := d;
          Result := Line;
        end;
  if (Result >= 0) and (Extended(Result) or
    OnRoad(FLines[Result].Points[FLines[Result].Count - 1], Result, Ref, Closest)) then
    Result := -1;
end;

// Whether a car extends the line
function TLfsTrackRoads.Extended(Line: Integer): boolean;
var
  PLID: Byte;
begin
  Result := true;
  for PLID := Low(Byte) to High(Byte) do
    if FOpen[PLID] = Line then exit;
  Result := false;
end;

// The road follows the traffic: the points within RoadsMergeDistance along the line of
// Closest (on segment Ref) move across toward the sample P, as a running average in
// which a point counts the sample the less the farther it is from Closest; the same
// average of the squared distance across gives the spread of the cars on the road, and of
// the car's height Z the height of the road (not from a car on another level: a bridge over
// it, or a road under it)
procedure TLfsTrackRoads.Correct(const Ref: TLfsTrackPointRef; const Closest, P: TLfsPoint; Z: Single);
var
  i, Step: Integer;
  d, Offset: Single;
  Share: System.Extended; // of the sample a point takes (the type: Extended is a method here)
  Prev: TLfsPoint;
begin
  Offset := Sqr(P.X - Closest.X) + Sqr(P.Y - Closest.Y);
  with FLines[Ref.Line] do
    for Step := -1 to 1 do
      begin
        if Step = 0 then continue;
        // Backward from the segment start, forward from its end
        if Step < 0 then i := Ref.Index else i := Ref.Index + 1;
        Prev := Closest;
        d := 0;
        while (i >= 0) and (i < Count) do
          begin
            d := d + LfsDistance(Points[i], Prev);
            if d >= RoadsMergeDistance then break;
            Prev := Points[i];
            Share := 1 - d / RoadsMergeDistance;
            Weights[i] := Min(Weights[i] + Share, RoadsMaxWeight);
            Points[i].X := Points[i].X + (P.X - Closest.X) * Share / Weights[i];
            Points[i].Y := Points[i].Y + (P.Y - Closest.Y) * Share / Weights[i];
            Spread[i] := Spread[i] + (Offset - Spread[i]) * Share / Weights[i];
            if (HeightWeights[i] = 0) or (Abs(Z - Heights[i]) <= RoadsLevelGap) then
              begin
                HeightWeights[i] := Min(HeightWeights[i] + Share, RoadsMaxWeight);
                Heights[i] := Heights[i] + (Z - Heights[i]) * Share / HeightWeights[i];
              end;
            // It may have moved to another cell
            Mark(Ref.Line, i);
            Inc(i, Step);
          end;
      end;
end;

// Car PLID drove on known roads from A to B: the learned points along its way (within
// RoadsMergeDistance, on a line running about the same way, either direction) are visited,
// once for a car's continuous pass (Revisit).
// A road joining or crossing there runs another way and is not.
procedure TLfsTrackRoads.Visit(PLID: Byte; const A, B: TLfsPoint);
var
  Len, d, t, Dot: Single;
  Steps, s, i, Prev, Next: Integer;
  dX, dY, lX, lY: Single;
begin
  Len := LfsDistance(B, A);
  if Len = 0 then exit;
  dX := (B.X - A.X) / Len;
  dY := (B.Y - A.Y) / Len;
  // Cells along the way: RoadsCellSize apart, the 3 x 3 cells around each cover it
  Steps := Ceil(Len / RoadsCellSize);
  for s := 0 to Steps do
    begin
      FindNear(StepPoint(A, B, s, Steps));
      for i := 0 to FNearCount - 1 do
        with FNear[i], FLines[Line] do
          begin
            // Distance to the way
            t := (Points[Index].X - A.X) * dX + (Points[Index].Y - A.Y) * dY;
            t := Max(0, Min(Len, t));
            d := Hypot(A.X + dX * t - Points[Index].X, A.Y + dY * t - Points[Index].Y);
            if d > RoadsMergeDistance then continue;
            // Direction of the line at the point
            Prev := Max(Index - 1, 0);
            Next := Min(Index + 1, Count - 1);
            lX := Points[Next].X - Points[Prev].X;
            lY := Points[Next].Y - Points[Prev].Y;
            d := Hypot(lX, lY);
            if d = 0 then continue;
            Dot := (lX * dX + lY * dY) / d;
            if Abs(Dot) < 0.7 then continue;
            if not Revisit(PLID, FNear[i]) then continue;
            if Visits[Index] < High(Word) then
              Inc(Visits[Index]);
            if Visits[Index] > FBusiest then
              FBusiest := Visits[Index];
          end;
    end;
end;

// Whether the point is a new visit of the car (not among its recent ones); it becomes one
function TLfsTrackRoads.Revisit(PLID: Byte; const Ref: TLfsTrackPointRef): boolean;
var
  i: Integer;
begin
  Result := false;
  with FRecent[PLID] do
    begin
      // The Count entries before Head (Forget empties the ring anywhere)
      for i := 1 to Count do
        with Points[(Head - i + RoadsRecentPoints) mod RoadsRecentPoints] do
          if (Line = Ref.Line) and (Index = Ref.Index) then exit;
      Points[Head] := Ref;
      Head := (Head + 1) mod RoadsRecentPoints;
      if Count < RoadsRecentPoints then
        Inc(Count);
    end;
  Result := true;
end;

// A new point at the end of the line, Z high (a known height)
procedure TLfsTrackRoads.AppendPoint(Line: Integer; const P: TLfsPoint; Z: Single);
begin
  with FLines[Line] do
    begin
      if Count = Length(Points) then
        SetCapacity(FLines[Line], LfsGrowCapacity(Length(Points), Count + 1, 16));
      Points[Count] := P;
      Weights[Count] := 1;
      Spread[Count] := 0;
      Visits[Count] := 0;
      Heights[Count] := Z;
      HeightWeights[Count] := 1;
      Inc(Count);
      Changed := GetTickCount;
    end;
  Mark(Line, FLines[Line].Count - 1);
end;

// Extends the line to P (Z high), with points at most RoadsPointSpacing apart; the points
// between rise or fall evenly from the height of the line's end (Z where it has none)
procedure TLfsTrackRoads.Append(Line: Integer; const P: TLfsPoint; Z: Single);
var
  Last: TLfsPoint;
  LastZ: Single;
  Steps, i: Integer;
begin
  if not Height(FLines[Line], FLines[Line].Count - 1, LastZ) then LastZ := Z;
  with FLines[Line] do
    Last := Points[Count - 1];
  Steps := Ceil(LfsDistance(P, Last) / RoadsPointSpacing);
  for i := 1 to Steps - 1 do
    AppendPoint(Line, StepPoint(Last, P, i, Steps), LastZ + (Z - LastZ) * i / Steps);
  if Steps > 0 then
    AppendPoint(Line, P, Z);
end;

function TLfsTrackRoads.NewLine(const P: TLfsPoint; Z: Single): Integer;
begin
  LfsReserve(FLines, FLineCount + 1, 64);
  Result := FLineCount;
  Inc(FLineCount);
  FLines[Result].Count := 0;
  FLines[Result].Sessions := 0;
  SetCapacity(FLines[Result], 0);
  AppendPoint(Result, P, Z);
end;

// A line of the points First..First + Size - 1 of Source, as they are
procedure TLfsTrackRoads.AddLine(const Source: TLfsTrackLine; First, Size: Integer);
var
  Line, i: Integer;
begin
  Line := NewLine(Source.Points[First], 0);
  for i := First + 1 to First + Size - 1 do
    AppendPoint(Line, Source.Points[i], 0);
  for i := 0 to Size - 1 do
    begin
      FLines[Line].Weights[i] := Source.Weights[First + i];
      FLines[Line].Spread[i] := Source.Spread[First + i];
      FLines[Line].Visits[i] := Source.Visits[First + i];
      FLines[Line].Heights[i] := Source.Heights[First + i];
      FLines[Line].HeightWeights[i] := Source.HeightWeights[First + i];
      if Source.Visits[First + i] > FBusiest then
        FBusiest := Source.Visits[First + i];
    end;
  FLines[Line].Changed := Source.Changed;
  FLines[Line].Sessions := Source.Sessions;
end;

// Points First..First + Size - 1 of Source as a road: evenly RoadsSmoothSpacing apart along
// it, then the points and the spread each a local quadratic fit (Savitzky-Golay) over
// RoadsSmoothReach each way. A quadratic follows the arc of a bend, so wobbles shorter than
// the reach go and bends keep their radius, also when cleaned up again. Near the ends the
// reach shrinks to stay centred; the ends, where roads join, stay. Every point has at least
// Need visits: a road is one solid piece.
procedure TLfsTrackRoads.Smooth(const Source: TLfsTrackLine; First, Size: Integer; Need: Word; var Road: TLfsTrackLine);
var
  Along: TLfsSingleArray;
  Points: TLfsPointArray;
  Spread, Heights: TLfsSingleArray;
  Total, s, t, c, Sum, H: Single;
  n, i, j, k, a, Near, m, Reach: Integer;
  AllHeights: boolean;
begin
  SetLength(Along, Size);
  Along[0] := 0;
  for i := 1 to Size - 1 do
    Along[i] := Along[i - 1] + SegmentLength(Source.Points, First + i);
  Total := Along[Size - 1];
  n := Max(2, Ceil(Total / RoadsSmoothSpacing) + 1);
  Road.Count := n;
  Road.Changed := Source.Changed;
  Road.Sessions := 0;
  SetCapacity(Road, n);
  // Evenly spaced, interpolated
  k := 0;
  for i := 0 to n - 1 do
    begin
      s := Total * i / (n - 1);
      while (k < Size - 2) and (Along[k + 1] < s) do
        Inc(k);
      if Along[k + 1] > Along[k] then
        t := Max(0, Min(1, (s - Along[k]) / (Along[k + 1] - Along[k])))
      else
        t := 0;
      a := First + k;
      if t < 0.5 then Near := a else Near := a + 1;
      Road.Points[i] := LfsLerp(Source.Points[a], Source.Points[a + 1], t);
      Road.Weights[i] := Source.Weights[a] + (Source.Weights[a + 1] - Source.Weights[a]) * t;
      Road.Spread[i] := Source.Spread[a] + (Source.Spread[a + 1] - Source.Spread[a]) * t;
      Road.Visits[i] := Max(Source.Visits[Near], Need);
      // Between two known heights; else the one that is known, if either is
      if (Source.HeightWeights[a] > 0) and (Source.HeightWeights[a + 1] > 0) then
        begin
          Road.Heights[i] := Source.Heights[a] + (Source.Heights[a + 1] - Source.Heights[a]) * t;
          Road.HeightWeights[i] := Source.HeightWeights[a] + (Source.HeightWeights[a + 1] - Source.HeightWeights[a]) * t;
        end
      else
        begin
          if Source.HeightWeights[a] > 0 then Near := a else Near := a + 1;
          Road.Heights[i] := Source.Heights[Near];
          Road.HeightWeights[i] := Source.HeightWeights[Near];
        end;
    end;
  // Quadratic fit over points i - m..i + m, at point i: weights
  // (3 (3m^2 + 3m - 1) - 15 j^2) / ((2m + 1)(4m^2 + 4m - 3)) for point i + j
  Reach := Max(1, Round(RoadsSmoothReach * (n - 1) / Max(Total, 1E-3)));
  SetLength(Points, n);
  SetLength(Spread, n);
  SetLength(Heights, n);
  for i := 0 to n - 1 do
    begin
      m := Min(Reach, Min(i, n - 1 - i));
      Points[i] := Road.Points[i];
      Spread[i] := Road.Spread[i];
      Heights[i] := Road.Heights[i];
      // A quadratic through 3 points or fewer is the points themselves
      if m < 2 then continue;
      Points[i] := LfsPoint(0, 0);
      Spread[i] := 0;
      Sum := (2 * m + 1) * (4 * m * m + 4 * m - 3);
      AllHeights := true;
      H := 0;
      for j := -m to m do
        begin
          c := (3 * (3 * m * m + 3 * m - 1) - 15 * j * j) / Sum;
          Points[i].X := Points[i].X + c * Road.Points[i + j].X;
          Points[i].Y := Points[i].Y + c * Road.Points[i + j].Y;
          Spread[i] := Spread[i] + c * Road.Spread[i + j];
          H := H + c * Road.Heights[i + j];
          AllHeights := AllHeights and (Road.HeightWeights[i + j] > 0);
        end;
      Spread[i] := Max(0, Spread[i]);
      // The heights only where all of them are known
      if AllHeights then Heights[i] := H;
    end;
  for i := 0 to n - 1 do
    begin
      Road.Points[i] := Points[i];
      Road.Spread[i] := Spread[i];
      Road.Heights[i] := Heights[i];
    end;
end;

function TLfsTrackRoads.MinVisits: Word;
begin
  Result := Max(RoadsMinVisits, Ceil(FBusiest * RoadsBusyShare));
end;

// Cars spread evenly over a road of width W - RoadsCarWidth have a squared spread of
// (W - RoadsCarWidth)^2 / 12
function TLfsTrackRoads.Width(const Line: TLfsTrackLine; Index: Integer): Single;
begin
  Result := Max(RoadsLaneWidth, Sqrt(12 * Line.Spread[Index]) + RoadsCarWidth);
end;

function TLfsTrackRoads.Height(const Line: TLfsTrackLine; Index: Integer; out Z: Single): boolean;
begin
  Z := Line.Heights[Index];
  Result := Line.HeightWeights[Index] > 0;
end;

function TLfsTrackRoads.StretchHeights(const Line: TLfsTrackLine; First, Size: Integer; var Z: TLfsSingleArray; var Known: TLfsBooleanArray): boolean;
var
  j, b, Last: Integer;
  Gap: Single;
begin
  Result := false;
  LfsReserve(Z, Size);
  LfsReserve(Known, Size);
  Last := -1;
  for j := 0 to Size - 1 do
    begin
      Known[j] := Height(Line, First + j, Z[j]);
      if not Known[j] then continue;
      Result := true;
      if (Last >= 0) and (Last < j - 1) then
        begin
          Gap := 0;
          for b := Last + 1 to j do
            Gap := Gap + LfsDistance(Line.Points[First + b], Line.Points[First + b - 1]);
          if Gap <= RoadsHeightGap then
            for b := Last + 1 to j - 1 do
              begin
                Z[b] := Z[Last] + (Z[j] - Z[Last]) * (b - Last) / (j - Last);
                Known[b] := true;
              end;
        end;
      Last := j;
    end;
end;

function TLfsTrackRoads.NextStretch(const Line: TLfsTrackLine; var Start, First, Size: Integer): boolean;
begin
  Result := Stretch(Line, MinVisits, Start, First, Size);
end;

// NextStretch with the visits a point needs
function TLfsTrackRoads.Stretch(const Line: TLfsTrackLine; Need: Word; var Start, First, Size: Integer): boolean;
var
  k, g: Integer;
  Along, Gap: Single;

  // Each step rounded to Single before it is summed
  function Step(Index: Integer): Single;
  begin
    Result := SegmentLength(Line.Points, Index);
  end;

begin
  Result := false;
  while Start < Line.Count do
    begin
      // Skip points with too few visits, then take the run of the others
      while (Start < Line.Count) and (Line.Visits[Start] < Need) do
        Inc(Start);
      First := Start;
      Along := 0;
      k := First + 1;
      repeat
        while (k < Line.Count) and (Line.Visits[k] >= Need) do
          begin
            Along := Along + Step(k);
            Inc(k);
          end;
        // A short quiet stretch with road after it is part of the road
        g := k;
        Gap := 0;
        while (g < Line.Count) and (Line.Visits[g] < Need) and (Gap <= RoadsMaxGap) do
          begin
            Gap := Gap + Step(g);
            Inc(g);
          end;
        if (g = k) or (g >= Line.Count) or (Gap > RoadsMaxGap) then break;
        Along := Along + Gap;
        k := g;
      until false;
      Start := k;
      if (k - First >= 2) and (Along >= RoadsMinLength) then
        begin
          Size := k - First;
          Result := true;
          exit;
        end;
    end;
end;

function TLfsTrackRoads.Bounds(var Rect: TLfsRect): boolean;
var
  i, k, Start, First, Size: Integer;
  Empty: boolean;
begin
  Empty := true;
  for i := 0 to FLineCount - 1 do
    begin
      Start := 0;
      while NextStretch(FLines[i], Start, First, Size) do
        for k := First to First + Size - 1 do
          LfsExtendRect(Rect, FLines[i].Points[k].X, FLines[i].Points[k].Y, Empty);
    end;
  Result := not Empty;
end;

// Points First..Last of Source, not a road (yet), as a pending line; at the end of a
// session (Final) it ages one, and after RoadsPendingSessions it goes
procedure TLfsTrackRoads.KeepPending(const Source: TLfsTrackLine; First, Last: Integer; Final: boolean);
var
  Sessions: Word;
begin
  if Last <= First then exit;
  Sessions := Source.Sessions;
  if Final then
    Inc(Sessions);
  if Sessions > RoadsPendingSessions then exit;
  AddLine(Source, First, Last - First + 1);
  FLines[FLineCount - 1].Sessions := Sessions;
end;

procedure TLfsTrackRoads.CleanUp(StaleAfter: Cardinal = 0);
var
  Old: TLfsTrackLineArray;
  Keep: TLfsBooleanArray;
  OldOpen: array[Byte] of Integer;
  OldOnRoad: array[Byte] of boolean;
  OldCount, i, Start, First, Size, Done: Integer;
  PLID: Byte;
  Need: Word;
  Road: TLfsTrackLine;
  Driven, Aging: boolean;
begin
  Need := MinVisits; // of the roads as they are
  Driven := FDriven;
  Aging := (StaleAfter = 0) and Driven; // the end of a session in which cars drove here
  OldCount := FLineCount;
  Old := Copy(FLines, 0, OldCount);
  SetLength(Keep, OldCount);
  for i := 0 to OldCount - 1 do
    Keep[i] := (StaleAfter > 0) and (Extended(i) or (GetTickCount - Old[i].Changed < StaleAfter));
  Move(FOpen, OldOpen, SizeOf(FOpen));
  Move(FOnRoad, OldOnRoad, SizeOf(FOnRoad));
  Clear;
  if StaleAfter > 0 then
    begin
      // Within the session: the cars go on as they were
      Move(OldOnRoad, FOnRoad, SizeOf(FOnRoad));
      FDriven := Driven;
    end;
  for i := 0 to OldCount - 1 do
    if Keep[i] then
      begin
        // Still being learned: as it is, the cars extending it go on
        AddLine(Old[i], 0, Old[i].Count);
        for PLID := Low(Byte) to High(Byte) do
          if OldOpen[PLID] = i then
            FOpen[PLID] := FLineCount - 1;
      end
    else
      begin
        // Roads smoothed, the pieces between them pending (sharing the end points)
        Start := 0;
        Done := 0;
        while Stretch(Old[i], Need, Start, First, Size) do
          begin
            KeepPending(Old[i], Done, First, Aging);
            Smooth(Old[i], First, Size, Need, Road);
            AddLine(Road, 0, Road.Count);
            Done := First + Size - 1;
          end;
        KeepPending(Old[i], Done, Old[i].Count - 1, Aging);
      end;
end;

// Visits scaled down so the busiest point has RoadsLoadedBusiest: past sessions count as some
// traffic, not as all of it, or the visits a road needs would keep growing with them. Roads
// (MinVisits) stay roads, the other points stay below the new MinVisits (RoadsMinVisits):
// they had less than RoadsBusyShare of the busiest.
procedure TLfsTrackRoads.FadeVisits;
var
  Need: Word;
  Scale: Single;
  i, k: Integer;
begin
  if FBusiest <= RoadsLoadedBusiest then exit;
  Need := MinVisits;
  Scale := RoadsLoadedBusiest / FBusiest;
  FBusiest := 0;
  for i := 0 to FLineCount - 1 do
    with FLines[i] do
      for k := 0 to Count - 1 do
        begin
          if Visits[k] >= Need then
            Visits[k] := Max(Floor(Visits[k] * Scale), RoadsMinVisits)
          else
            Visits[k] := Floor(Visits[k] * Scale);
          if Visits[k] > FBusiest then
            FBusiest := Visits[k];
        end;
end;

const
  RoadsMagic: array[0..7] of AnsiChar = 'LFSROADS';
  RoadsVersion = 5;

// Magic, version, line count, then per line its point count, Sessions (Word) and per point
// X, Y, Weight, Spread (Single), Visits (Word), Height, HeightWeight (Single). Version 1 had
// X, Y, Weight, version 2 also Visits, version 3 also Spread, all lines were roads; version 4
// had no heights.
function TLfsTrackRoads.SaveToFile(const FileName: string): boolean;
var
  Stream: TMemoryStream;
  i, k: Integer;
begin
  Result := false;
  Stream := TMemoryStream.Create;
  try
    Stream.WriteBuffer(RoadsMagic, SizeOf(RoadsMagic));
    i := RoadsVersion;
    Stream.WriteBuffer(i, SizeOf(i));
    Stream.WriteBuffer(FLineCount, SizeOf(FLineCount));
    for i := 0 to FLineCount - 1 do
      with FLines[i] do
        begin
          Stream.WriteBuffer(Count, SizeOf(Count));
          Stream.WriteBuffer(Sessions, SizeOf(Sessions));
          for k := 0 to Count - 1 do
            begin
              Stream.WriteBuffer(Points[k].X, SizeOf(Single));
              Stream.WriteBuffer(Points[k].Y, SizeOf(Single));
              Stream.WriteBuffer(Weights[k], SizeOf(Single));
              Stream.WriteBuffer(Spread[k], SizeOf(Single));
              Stream.WriteBuffer(Visits[k], SizeOf(Word));
              Stream.WriteBuffer(Heights[k], SizeOf(Single));
              Stream.WriteBuffer(HeightWeights[k], SizeOf(Single));
            end;
        end;
    try
      if ExtractFileDir(FileName) <> '' then
        ForceDirectories(ExtractFileDir(FileName));
      Stream.SaveToFile(FileName);
      Result := true;
    except
      on EStreamError do ;
    end;
  finally
    Stream.Free;
  end;
end;

function TLfsTrackRoads.LoadFromFile(const FileName: string): boolean;
var
  Stream: TMemoryStream;
  Magic: array[0..7] of AnsiChar;
  Line: TLfsTrackLine;
  Version, LineTotal, PointSize, n, i, k: Integer;
begin
  Clear;
  Result := false;
  if not OpenFileStream(FileName, Stream) then exit;
  try
    try
      Stream.ReadBuffer(Magic, SizeOf(Magic));
      Stream.ReadBuffer(Version, SizeOf(Version));
      Stream.ReadBuffer(LineTotal, SizeOf(LineTotal));
      if not CompareMem(@Magic, @RoadsMagic, SizeOf(Magic)) or (Version < 1) or (Version > RoadsVersion) or (LineTotal < 0) then exit;
      case Version of
        1: PointSize := 12;
        2: PointSize := 14;
        3, 4: PointSize := 18;
      else
        PointSize := 26;
      end;
      for i := 0 to LineTotal - 1 do
        begin
          Stream.ReadBuffer(n, SizeOf(n));
          Line.Sessions := 0;
          if Version > 3 then
            Stream.ReadBuffer(Line.Sessions, SizeOf(Line.Sessions));
          if (n < 2) or (n > (Stream.Size - Stream.Position) div PointSize) then
            begin
              Clear;
              exit;
            end;
          Line.Count := n;
          Line.Changed := 0;
          SetCapacity(Line, n);
          for k := 0 to n - 1 do
            begin
              Stream.ReadBuffer(Line.Points[k].X, SizeOf(Single));
              Stream.ReadBuffer(Line.Points[k].Y, SizeOf(Single));
              Stream.ReadBuffer(Line.Weights[k], SizeOf(Single));
              Line.Spread[k] := 0;
              if Version > 2 then
                Stream.ReadBuffer(Line.Spread[k], SizeOf(Single));
              // Version 1 kept roads: as many visits as a road needs at the least
              Line.Visits[k] := RoadsMinVisits;
              if Version > 1 then
                Stream.ReadBuffer(Line.Visits[k], SizeOf(Word));
              // Before version 5: heights not known
              Line.Heights[k] := 0;
              Line.HeightWeights[k] := 0;
              if Version > 4 then
                begin
                  Stream.ReadBuffer(Line.Heights[k], SizeOf(Single));
                  Stream.ReadBuffer(Line.HeightWeights[k], SizeOf(Single));
                end;
            end;
          AddLine(Line, 0, n);
        end;
      FadeVisits;
      Result := true;
    except
      on EStreamError do
        Clear;
    end;
  finally
    Stream.Free;
  end;
end;

procedure TLfsTrackRoads.Add(PLID: Byte; const A, B: TLfsPoint; Z: Single);
var
  Line: Integer;
  Ref: TLfsTrackPointRef;
  Closest: TLfsPoint;
begin
  if LfsDistance(B, A) > RoadsMaxJump then
    begin
      Forget(PLID);
      exit;
    end;
  FDriven := true;
  Line := FOpen[PLID];
  if OnRoad(B, Line, Ref, Closest) then
    begin
      // On a known road: it follows the traffic and is visited (unless the car learned this
      // step: a new road joins the known road there and ends)
      Correct(Ref, Closest, B, Z);
      if Line >= 0 then
        Append(Line, Closest, Z)
      else if FOnRoad[PLID] then
        Visit(PLID, A, B);
      FOpen[PLID] := -1;
      FOnRoad[PLID] := true;
      exit;
    end;
  FOnRoad[PLID] := false;
  if Line < 0 then
    begin
      // Driving on from where a road ends: that road goes on. Otherwise a new road,
      // from where the car leaves a known road or from where it was (A is a step back: about
      // as high as the car is now).
      Line := RoadEnd(A);
      if Line < 0 then
        if OnRoad(A, -1, Ref, Closest) then
          Line := NewLine(Closest, Z)
        else
          Line := NewLine(A, Z);
      FOpen[PLID] := Line;
    end;
  Append(Line, B, Z);
end;

procedure TLfsTrackRoads.Forget(PLID: Byte);
begin
  FOpen[PLID] := -1;
  FOnRoad[PLID] := false;
  FRecent[PLID].Count := 0;
end;

end.
