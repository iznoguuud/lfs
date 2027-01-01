{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsUIRaceWatch;

{$INCLUDE .\LfsDefines.inc}

// TLfsUIRaceWatch: what happens in a race that LFS sends no packet for, worked out from those it sends. It is given
// every packet (Take), after the events the packet itself brings, and works out only what is wanted (Wanted).
// - rwGap: a car crosses a split or the line, and who crossed it before: the times between two cars that follow each
//   other there, in the same lap of a race. Told once for both.
// - rwBestLap, rwBestSplit: a driver's best since they came or the track changed, of clean laps in this car: not the
//   first lap, nor one with a hotlap violation, a car reset or a pit stop.
// - rwIdle: a car stands on the track, every second from IdleFrom on, and 0 as it drives again. Not in the pit lane,
//   nor on the grid before the first car has moved.
// - rwSpin: a car points SpinAngle or more off its way. Once, until it has caught itself.
// - rwPlace: a car comes into a place (WatchPlace: near a point or a line; WatchLap: a part of the track's lap) or leaves
//   it. One so fast that no update has it inside is told as both. A car that leaves the race, or goes to the garage, is
//   out of all without a word.

interface

uses
  SysUtils, Classes, Contnrs, Variants, Math, InSim, LfsTypes, LfsClock;

const
  IdleFrom = 5; // s
  SpinAngle = 110; // degrees

type
  TLfsUIRaceNews = (rwGap, rwBestLap, rwBestSplit, rwIdle, rwSpin, rwPlace);
  TLfsUIRaceNewsSet = set of TLfsUIRaceNews;

  TLfsUIRaceNewsEvent = procedure(News: TLfsUIRaceNews; const Values: array of Variant) of object;
  // Whose bests a car's are, '<car>|<driver>'; '' for nobody's
  TLfsUIDriverEvent = function(PLID: Byte): string of object;

  // Metres along the lap, below 0 for none
  TLfsUIAlongEvent = function(X, Y: Double): Double of object;

  TLfsUIRaceWatch = class
  private
    FOnNews: TLfsUIRaceNewsEvent;
    FOnDriver: TLfsUIDriverEvent;
    FOnAlong: TLfsUIAlongEvent;
    FPlaces: TObjectList; // of TWatchedPlace
    FLast: array[Byte] of record // where a car was at the update before
      Known: boolean; // and drove on from there
      Point: TLfsPoint;
      Ticks: Double; // LfsClockTicks
    end;
    FWanted: TLfsUIRaceNewsSet;
    FRace: boolean; // a race runs, no qualifying nor practice
    FMoved: boolean; // a car has moved since its start
    FHere: set of Byte; // the cars in the race
    FLaps: array[Byte] of Integer; // done, -1 while not known
    FClean: array[Byte] of boolean; // the lap now, so far
    FAside: array[Byte] of boolean; // in the pit lane, the garage or a pit stop
    FStood: array[Byte] of Double; // LfsClockTicks since when the car stands, 0: it does not
    FIdle: array[Byte] of Integer; // the seconds told last
    FSpun: array[Byte] of boolean;
    FPoints: array of record // by timing point, laps * PointsOfLap + split: who crossed it last, and when
      PLID: Byte;
      Time: Cardinal;
    end;
    FBests: TStringList; // <car>|<split, 0 the lap>|<driver>, the ms in Objects
    procedure CarNew(PLID: Byte; Aside: boolean);
    procedure Crossed(PLID: Byte; Laps, Split: Integer; Time: Cardinal);
    procedure Best(PLID: Byte; Split: Integer; Time: Cardinal);
    procedure Moves(const Car: CompCar);
    procedure InPlaces(const Car: CompCar; Speed: Double);
    procedure OutOfPlaces(PLID: Byte);
    function PlaceAt(const Name: string): Integer;
    procedure AddPlace(Place: TObject);
    procedure Tell(News: TLfsUIRaceNews; const Values: array of Variant);
  public
    constructor Create;
    destructor Destroy; override;
    // As when LFS has just been connected to
    procedure Clear;
    procedure TrackChanged;
    procedure Take(const Packet);
    // A place of rwPlace, instead of one with the same name: not further than Radius metres from a point, or from the
    // lines between several; from one distance along the lap to another, over the finish line when it is the smaller one
    procedure WatchPlace(const Name: string; const Points: TLfsPointArray; Radius: Double);
    procedure WatchLap(const Name: string; FromAlong, ToAlong: Double);
    procedure ForgetPlace(const Name: string);
    procedure ForgetPlaces;
    property Wanted: TLfsUIRaceNewsSet read FWanted write FWanted;
    property OnNews: TLfsUIRaceNewsEvent read FOnNews write FOnNews;
    property OnDriver: TLfsUIDriverEvent read FOnDriver write FOnDriver;
    property OnAlong: TLfsUIAlongEvent read FOnAlong write FOnAlong;
  end;

implementation

const
  PointsOfLap = 4; // its three splits and the line
  MostLaps = 1000; // of LFS's races
  // km/h
  Standing = 2;
  Driving = 10;
  SpinSpeed = 35; // from which a car can spin
  CaughtAngle = 45; // degrees at which it has caught itself
  MostPlaces = 500;
  // m further than a car can have driven since the update before: it was put there
  JumpSlack = 20;

type
  TWatchedPlace = class
    Name: string;
    Points: TLfsPointArray; // nil: a part of the lap
    Radius: Double;
    FromAlong, ToAlong: Double;
    Inside: array[Byte] of boolean; // the cars there
    function Has(const Point: TLfsPoint; Along: Double): boolean;
    function Passed(const A, B: TLfsPoint): boolean;
  end;

function DistanceToLine(const P, A, B: TLfsPoint): Double;
var
  T: Single;
begin
  if LfsProject(P, A, B, T) then Result := LfsDistance(P, LfsLerp(A, B, EnsureRange(T, 0, 1)))
  else Result := LfsDistance(P, A);
end;

// Whether the lines A-B and C-D cross
function LinesCross(const A, B, C, D: TLfsPoint): boolean;

  function Side(const A, B, P: TLfsPoint): Double;
  begin
    Result := (B.X - A.X) * (P.Y - A.Y) - (B.Y - A.Y) * (P.X - A.X);
  end;

begin
  Result := (Side(A, B, C) * Side(A, B, D) < 0) and (Side(C, D, A) * Side(C, D, B) < 0);
end;

function TWatchedPlace.Has(const Point: TLfsPoint; Along: Double): boolean;
var
  i: Integer;
begin
  if Points = nil then
    begin
      if Along < 0 then Result := false
      else if FromAlong <= ToAlong then Result := (Along >= FromAlong) and (Along <= ToAlong)
      else Result := (Along >= FromAlong) or (Along <= ToAlong);
      exit;
    end;
  Result := true;
  for i := 0 to High(Points) do
    if DistanceToLine(Point, Points[Max(i - 1, 0)], Points[i]) <= Radius then exit;
  Result := false;
end;

// On the way from A to B, neither of which is in it
function TWatchedPlace.Passed(const A, B: TLfsPoint): boolean;
var
  i: Integer;
begin
  Result := true;
  for i := 0 to High(Points) do
    if (DistanceToLine(Points[i], A, B) <= Radius) or LinesCross(A, B, Points[Max(i - 1, 0)], Points[i]) then exit;
  Result := false;
end;

constructor TLfsUIRaceWatch.Create;
begin
  inherited;
  FBests := TStringList.Create;
  FPlaces := TObjectList.Create;
  Clear;
end;

destructor TLfsUIRaceWatch.Destroy;
begin
  FBests.Free;
  FPlaces.Free;
  inherited;
end;

procedure TLfsUIRaceWatch.Clear;
var
  i: Integer;
begin
  FRace := false;
  FMoved := true;
  FPoints := nil;
  FHere := [];
  FBests.Clear;
  FPlaces.Clear;
  for i := 0 to High(Byte) do
    CarNew(i, false);
end;

procedure TLfsUIRaceWatch.TrackChanged;
begin
  FBests.Clear;
  FPoints := nil;
end;

procedure TLfsUIRaceWatch.CarNew(PLID: Byte; Aside: boolean);
begin
  FLaps[PLID] := -1;
  FClean[PLID] := false;
  FAside[PLID] := Aside;
  FStood[PLID] := 0;
  FIdle[PLID] := 0;
  FSpun[PLID] := false;
  FLast[PLID].Known := false;
end;

{ Places }

function TLfsUIRaceWatch.PlaceAt(const Name: string): Integer;
begin
  for Result := 0 to FPlaces.Count - 1 do
    if TWatchedPlace(FPlaces[Result]).Name = Name then exit;
  Result := -1;
end;

procedure TLfsUIRaceWatch.AddPlace(Place: TObject);
begin
  ForgetPlace(TWatchedPlace(Place).Name);
  if FPlaces.Count >= MostPlaces then
    begin
      Place.Free;
      raise Exception.CreateFmt('watchPlace: there are %d places already', [MostPlaces]);
    end;
  FPlaces.Add(Place);
end;

procedure TLfsUIRaceWatch.WatchPlace(const Name: string; const Points: TLfsPointArray; Radius: Double);
var
  Place: TWatchedPlace;
begin
  Place := TWatchedPlace.Create;
  Place.Name := Name;
  Place.Points := Points;
  Place.Radius := Radius;
  AddPlace(Place);
end;

procedure TLfsUIRaceWatch.WatchLap(const Name: string; FromAlong, ToAlong: Double);
var
  Place: TWatchedPlace;
begin
  Place := TWatchedPlace.Create;
  Place.Name := Name;
  Place.FromAlong := FromAlong;
  Place.ToAlong := ToAlong;
  AddPlace(Place);
end;

procedure TLfsUIRaceWatch.ForgetPlace(const Name: string);
var
  i: Integer;
begin
  i := PlaceAt(Name);
  if i >= 0 then FPlaces.Delete(i);
end;

procedure TLfsUIRaceWatch.ForgetPlaces;
begin
  FPlaces.Clear;
end;

procedure TLfsUIRaceWatch.OutOfPlaces(PLID: Byte);
var
  i: Integer;
begin
  for i := 0 to FPlaces.Count - 1 do
    TWatchedPlace(FPlaces[i]).Inside[PLID] := false;
  FLast[PLID].Known := false;
end;

procedure TLfsUIRaceWatch.InPlaces(const Car: CompCar; Speed: Double);
var
  Point: TLfsPoint;
  Along, Seconds: Double;
  Drove, Within: boolean;
  News: array of record
    Name: string;
    Within: boolean;
  end;
  i: Integer;

  procedure Add(const Name: string; Within: boolean);
  begin
    SetLength(News, Length(News) + 1);
    News[High(News)].Name := Name;
    News[High(News)].Within := Within;
  end;

begin
  Point := LfsPoint(Car.X / 65536, Car.Y / 65536);
  Along := -1;
  Seconds := (LfsClockTicks - FLast[Car.PLID].Ticks) / 1000;
  // Twice what its speed now makes: it can have braked since
  Drove := FLast[Car.PLID].Known and
    (LfsDistance(FLast[Car.PLID].Point, Point) <= 2 * Speed / 3.6 * Seconds + JumpSlack);
  for i := 0 to FPlaces.Count - 1 do
    if (TWatchedPlace(FPlaces[i]).Points = nil) and (Along < 0) and Assigned(FOnAlong) then
      Along := FOnAlong(Point.X, Point.Y);
  for i := 0 to FPlaces.Count - 1 do
    with TWatchedPlace(FPlaces[i]) do
      begin
        Within := Has(Point, Along);
        if Within <> Inside[Car.PLID] then Add(Name, Within)
        else if not Within and Drove and Passed(FLast[Car.PLID].Point, Point) then
          begin
            Add(Name, true);
            Add(Name, false);
          end;
        Inside[Car.PLID] := Within;
      end;
  FLast[Car.PLID].Known := true;
  FLast[Car.PLID].Point := Point;
  FLast[Car.PLID].Ticks := LfsClockTicks;
  // Behind it all: a script can change the places meanwhile
  for i := 0 to High(News) do
    Tell(rwPlace, [Car.PLID, News[i].Name, News[i].Within, Speed]);
end;

procedure TLfsUIRaceWatch.Tell(News: TLfsUIRaceNews; const Values: array of Variant);
begin
  if (News in FWanted) and Assigned(FOnNews) then FOnNews(News, Values);
end;

procedure TLfsUIRaceWatch.Crossed(PLID: Byte; Laps, Split: Integer; Time: Cardinal);
var
  Point: Integer;
  Before: Byte;
  Gap: Integer;
begin
  if not FRace or (Laps < 0) or (Laps > MostLaps) then exit;
  Point := Laps * PointsOfLap + Split;
  if Point > High(FPoints) then SetLength(FPoints, Point + PointsOfLap);
  Before := FPoints[Point].PLID;
  Gap := Integer(Time - FPoints[Point].Time);
  if (Before <> 0) and (Before <> PLID) and (Gap < 0) then
    begin
      // Two at the same moment, the packets in the other order
      Tell(rwGap, [PLID, Before, -Gap, Laps, Split]);
      exit;
    end;
  FPoints[Point].PLID := PLID;
  FPoints[Point].Time := Time;
  if (Before <> 0) and (Before <> PLID) then Tell(rwGap, [Before, PLID, Gap, Laps, Split]);
end;

procedure TLfsUIRaceWatch.Best(PLID: Byte; Split: Integer; Time: Cardinal);
const
  News: array[boolean] of TLfsUIRaceNews = (rwBestSplit, rwBestLap);
var
  Name, Car: string;
  i, Mine, Others: Integer;
  Before: Variant;
  IsBest: boolean;
begin
  if not FClean[PLID] or (Time = 0) or not Assigned(FOnDriver) or not (News[Split = 0] in FWanted) then exit;
  Name := FOnDriver(PLID);
  if Name = '' then exit;
  Car := Copy(Name, 1, Pos('|', Name)) + IntToStr(Split) + '|';
  Name := Car + Copy(Name, Pos('|', Name) + 1, MaxInt);
  Mine := FBests.IndexOf(Name);
  if (Mine >= 0) and (Integer(FBests.Objects[Mine]) <= Integer(Time)) then exit;
  Others := MaxInt;
  for i := 0 to FBests.Count - 1 do
    if Copy(FBests[i], 1, Length(Car)) = Car then Others := Min(Others, Integer(FBests.Objects[i]));
  if Mine >= 0 then
    begin
      Before := Integer(FBests.Objects[Mine]);
      FBests.Objects[Mine] := TObject(Time);
    end
  else
    begin
      Before := Null;
      FBests.AddObject(Name, TObject(Time));
    end;
  IsBest := Integer(Time) < Others;
  if Split = 0 then Tell(rwBestLap, [PLID, Integer(Time), Before, IsBest])
  else Tell(rwBestSplit, [PLID, Split, Integer(Time), Before, IsBest]);
end;

procedure TLfsUIRaceWatch.Moves(const Car: CompCar);
var
  Speed, Angle: Double;
  Seconds: Integer;
begin
  Speed := LfsSpeedKmh(Car.Speed);
  if Speed > Driving then
    begin
      FMoved := true;
      FStood[Car.PLID] := 0;
      if FIdle[Car.PLID] > 0 then
        begin
          FIdle[Car.PLID] := 0;
          Tell(rwIdle, [Car.PLID, 0]);
        end;
    end
  else if (Speed < Standing) and FMoved and not FAside[Car.PLID] then
    begin
      if FStood[Car.PLID] = 0 then FStood[Car.PLID] := LfsClockTicks;
      Seconds := Trunc((LfsClockTicks - FStood[Car.PLID]) / 1000);
      if (Seconds >= IdleFrom) and (Seconds > FIdle[Car.PLID]) then
        begin
          FIdle[Car.PLID] := Seconds;
          Tell(rwIdle, [Car.PLID, Seconds]);
        end;
    end;
  if (rwPlace in FWanted) and (FPlaces.Count > 0) then InPlaces(Car, Speed);
  if not (rwSpin in FWanted) then exit;
  Angle := LfsHeadingDegrees(Car.Heading) - LfsHeadingDegrees(Car.Direction);
  Angle := Angle - 360 * Floor((Angle + 180) / 360);
  if (Speed < Driving) or (Abs(Angle) < CaughtAngle) then
    FSpun[Car.PLID] := false
  else if not FSpun[Car.PLID] and (Speed >= SpinSpeed) and (Abs(Angle) >= SpinAngle) then
    begin
      FSpun[Car.PLID] := true;
      Tell(rwSpin, [Car.PLID, Angle, Speed]);
    end;
end;

procedure TLfsUIRaceWatch.Take(const Packet);
var
  i: Integer;
begin
  case TByteArray(Packet)[1] of
    ISP_NPL:
      with IS_NPL(Packet) do
        // All are sent again at each race start, as an answer (ReqI): nothing new. One in the race already can be
        // anywhere, one that joins comes out of the garage
        if (NumP > 0) and ((ReqI = 0) or not (PLID in FHere)) then
          begin
            CarNew(PLID, (ReqI = 0) and FMoved);
            OutOfPlaces(PLID);
            Include(FHere, PLID);
          end;
    ISP_PLL:
      begin
        Exclude(FHere, IS_PLL(Packet).PLID);
        OutOfPlaces(IS_PLL(Packet).PLID);
      end;
    ISP_PLP: OutOfPlaces(IS_PLP(Packet).PLID);
    ISP_RST:
      with IS_RST(Packet) do
        if ReqI = 0 then
          begin
            FRace := RaceLaps > 0;
            FMoved := false;
            FPoints := nil;
            for i := 0 to High(Byte) do
              begin
                CarNew(i, not FRace);
                FLaps[i] := 0;
              end;
          end;
    ISP_LAP:
      with IS_LAP(Packet) do
        begin
          Best(PLID, 0, LTime);
          FClean[PLID] := true;
          FLaps[PLID] := LapsDone;
          Crossed(PLID, LapsDone, 0, ETime);
        end;
    ISP_SPX:
      with IS_SPX(Packet) do
        begin
          Best(PLID, Split, STime);
          Crossed(PLID, FLaps[PLID], Split, ETime);
        end;
    ISP_HLV: FClean[IS_HLV(Packet).PLID] := false;
    // Reset where it stands, or put elsewhere
    ISP_CRS:
      begin
        FClean[IS_CRS(Packet).PLID] := false;
        FLast[IS_CRS(Packet).PLID].Known := false;
      end;
    ISP_PIT:
      begin
        FClean[IS_PIT(Packet).PLID] := false;
        FAside[IS_PIT(Packet).PLID] := true;
        FStood[IS_PIT(Packet).PLID] := 0;
      end;
    ISP_PSF: FAside[IS_PSF(Packet).PLID] := false;
    ISP_PLA:
      with IS_PLA(Packet) do
        begin
          FAside[PLID] := Fact <> PITLANE_EXIT;
          FStood[PLID] := 0;
        end;
    // Loaded in the middle of a race
    ISP_STA: FRace := (IS_STA(Packet).RaceInProg = 1) and (IS_STA(Packet).RaceLaps > 0);
    ISP_TINY:
      if IS_TINY(Packet).SubT = TINY_REN then FRace := false;
    ISP_MCI:
      if FWanted * [rwIdle, rwSpin, rwPlace] <> [] then
        with IS_MCI(Packet) do
          for i := 0 to NumC - 1 do
            Moves(Info[i]);
  end;
end;

end.