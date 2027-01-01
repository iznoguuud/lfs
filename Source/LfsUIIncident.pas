{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsUIIncident;

{$INCLUDE .\LfsDefines.inc}

// A contact as a web address that anybody can open: who, where and how fast, the ways of its cars some seconds before and
// after it, and the piece of road beside them. All of it is behind the # of the address, which a browser does not send, so
// nothing is kept anywhere; the page at LfsIncidentPage draws it.
//
// Behind the # is the number of the format, IncidentFormat, then base64url (without =) of what zlib made of these bytes. A
// number is as LfsNumberBytes has it, one that can be below 0 folded (LfsFolded); a text is its length and its UTF-8:
//   What happened; the track (BL1R), behind it where on its lap the contact was when that is known, as in 'BL1R, 1240 m after
//     the finish line, sector 2'; the seconds since 2000 of the computer's own time
//   The steps before the contact, and all of them, each StepTime ms
//   How fast the two closed on each other, in tenths of m/s, 0 when that is not known
//   The cars; of each: its driver, the car (XFG, or a mod's code), the first step it was there and how many; then of all
//     these steps X, then Y, then Z, then the heading; then what its driver did at the contact: 0 when LFS did not tell, else
//     1, the degrees the front wheels were steered (folded, to the right above 0), the throttle and the brake (0 to 15)
//   The pieces of road, of two places at least; of each: the places along it; of all of them X, then Y, then Z, then the
//     metres to the left edge, then to the right one
// X and Y are from the contact on, X east, Y north, in Units to a metre, those of the road and its edges in RoadUnits. Z is
// that of the road, under a car too, from the first car's at the contact on, up, all in HeightUnits. Each is what is left when
// it goes on as from the two before it; the headings (HeadingUnits all round, 0 north, anticlockwise) and the edges are the
// change from the one before.

interface

uses
  SysUtils, Classes, Contnrs, Math, DateUtils, ZLib, InSim, LfsTypes, LfsClock, LfsTrack, LfsRace;

const
  LfsIncidentPage = 'https://lfsui.io/incident';
  LfsContactLate = LfsTicks; // a contact is told no later than this after it was (some 0.3 to 0.7 s seen)

type
  // What a driver did as their car touched another one, as LFS tells it of two cars alone
  TLfsCarControls = record
    Known: boolean;
    Steer: ShortInt; // degrees of the front wheels, to the right above 0
    Throttle, Brake: Byte; // 0 to 15
  end;
  TLfsCarControlsPair = array[0..1] of TLfsCarControls;

  // The way a car came: where it was, LFS's metres, as often as LFS told it
  TLfsCarPath = record
    PLID: Byte;
    Name, Car: string; // its driver's; XFG, or a mod's code
    Controls: TLfsCarControls; // at the contact
    At: array of Int64; // LfsTicks in a second
    Points: TLfsPointArray;
    Heights: TLfsSingleArray;
    Headings: array of Word; // LFS's: 32768 is half round, 0 north, anticlockwise
  end;
  TLfsCarPaths = array of TLfsCarPath;

  // The ways of all cars in the last seconds and what they touched, taken from LFS's packets as they come: for the address of
  // a contact some seconds after it
  TLfsUIIncidentWatch = class
  private
    FPaths: array[Byte] of TLfsCarPath; // by PLID; Points and all others have room for more than they are
    FCounts: array[Byte] of Integer; // ... of them
    FHits: TObjectList; // of THit, the oldest first
    procedure AddPlace(const Info: CompCar; const At: Int64);
  public
    constructor Create;
    destructor Destroy; override;
    // For another connection to LFS, whose cars have the same numbers
    procedure Clear;
    // Race: who drives the cars, which can be gone when the address is asked for
    procedure Take(const Packet; Race: TLfsRace);
    // The address of the last contact of the two cars, or of PLID1 with an object for a PLID2 of 0; of several that came one
    // right after the other the first. '' when there was none in the last seconds, or on another track. What has gone by since
    // is in it, 3 s at most
    function Link(const What: string; PLID1, PLID2: Byte; Race: TLfsRace): string;
  end;

// The address of what happened at Contact, on Road, which can be empty. What: a line that tells it; Closing: m/s, 0 when not
// known. The first car was at the contact; '' when it was not seen then
function LfsUIIncidentLink(const What, Track: string; const Date: TDateTime; const Contact: Int64; Closing: Single;
  const Cars: TLfsCarPaths; Road: TLfsTrackPath): string;
// What the drivers of A and B did
function LfsControlsOf(const A, B: CarContact): TLfsCarControlsPair;
// Room for Count places in Path; a place of it, as LFS tells it; Count places of Path from From on
procedure LfsSizeCarPath(var Path: TLfsCarPath; Count: Integer);
procedure LfsSetCarPlace(var Path: TLfsCarPath; Index: Integer; const Info: CompCar; const At: Int64);
function LfsPartOfCarPath(const Path: TLfsCarPath; From, Count: Integer): TLfsCarPath;
// When Cars touched, each at its one of Places, which LFS told at Told, some time later: the way of the one that drove farther
// comes nearest to its place then, between two updates too, as one that stands is there all the time. Told itself when it was
// not near enough shortly before
function LfsContactTime(const Cars: TLfsCarPaths; const Places: array of TLfsPoint; const Told: Int64): Int64;

implementation

const
  IncidentFormat = '2';
  LongestText = 200; // letters of what happened: the page refuses a much longer one
  StepTime = 100; // ms
  StepsBefore = 50;
  Steps = StepsBefore + 30 + 1;
  Units = 10; // to a metre
  RoadUnits = 4;
  HeightUnits = 20;
  HeadingUnits = 1024;
  MostApart = LfsTicks; // between two places of a car, else it was away ...
  MostMoved = 30; // ... or, metres, was put somewhere else
  Beside = 30; // metres round the cars whose road is told ...
  Over = 6; // ... but not that of a bridge so much higher or lower
  AtPlace = 3; // metres from the place of a contact at most, for the way that a car drove
  // What a TLfsUIIncidentWatch keeps: what was touched for so long, the last places of a car, up to as many again, and those
  // no closer than so, as an address has one each StepTime
  Kept = 15 * LfsTicks;
  PlacesKept = 256;
  Between = 80 * (LfsTicks div 1000);
  Again = 3 * LfsTicks; // two contacts no longer apart are one

type
  TNumbers = array of Integer;

  TWriter = class
    Bytes: AnsiString;
    procedure Number(Value: Int64);
    procedure Text(const Value: string);
    // Values as they differ from what the last Last (1, 2) of them foretell; with Turn round it
    procedure Column(const Values: TNumbers; Last: Integer; Turn: Integer = 0);
    function Zipped: string;
  end;

procedure TWriter.Number(Value: Int64);
var
  Part: TLfsNumberBytes;
  Text: AnsiString;
begin
  SetString(Text, PAnsiChar(@Part), LfsNumberBytes(Value, Part));
  Bytes := Bytes + Text;
end;

procedure TWriter.Text(const Value: string);
var
  Utf8: TLfsUtf8;
  Text: AnsiString;
begin
  Utf8 := LfsToUtf8(Value);
  SetString(Text, PAnsiChar(Utf8), Length(Utf8));
  Number(Length(Text));
  Bytes := Bytes + Text;
end;

procedure TWriter.Column(const Values: TNumbers; Last, Turn: Integer);
var
  i, Value: Integer;
begin
  for i := 0 to High(Values) do
    begin
      Value := Values[i];
      if i > 0 then Dec(Value, Values[i - 1]);
      if (Last = 2) and (i > 1) then Dec(Value, Values[i - 1] - Values[i - 2]);
      if Turn > 0 then
        if Value > Turn div 2 then Dec(Value, Turn)
        else if Value < -Turn div 2 then Inc(Value, Turn);
      Number(LfsFolded(Value));
    end;
end;

function TWriter.Zipped: string;
var
  Stream: TMemoryStream;
  Zip: TCompressionStream;
  Text: AnsiString;
begin
  Stream := TMemoryStream.Create;
  try
    Zip := TCompressionStream.Create(clMax, Stream);
    try
      Zip.WriteBuffer(PAnsiChar(Bytes)^, Length(Bytes));
    finally
      Zip.Free;
    end;
    SetString(Text, PAnsiChar(Stream.Memory), Stream.Size);
  finally
    Stream.Free;
  end;
  Result := string(LfsBase64(Text));
  Result := StringReplace(StringReplace(Result, '+', '-', [rfReplaceAll]), '/', '_', [rfReplaceAll]);
  while (Result <> '') and (Result[Length(Result)] = '=') do SetLength(Result, Length(Result) - 1);
end;

// Where Path was at a time between two of its places; false when it was not there. A heading goes the shorter way round
function PlaceAt(const Path: TLfsCarPath; const At: Int64; out Place: TLfsPoint; out Height, Heading: Double): boolean;
var
  Share: Double;
  i: Integer;
begin
  Result := false;
  for i := 1 to High(Path.At) do
    if (Path.At[i - 1] <= At) and (Path.At[i] >= At) and (Path.At[i] - Path.At[i - 1] < MostApart) and
      (LfsDistance(Path.Points[i - 1], Path.Points[i]) < MostMoved) then
      begin
        Share := 0;
        if Path.At[i] > Path.At[i - 1] then Share := (At - Path.At[i - 1]) / (Path.At[i] - Path.At[i - 1]);
        Place := LfsLerp(Path.Points[i - 1], Path.Points[i], Share);
        Height := Path.Heights[i - 1] + Share * (Path.Heights[i] - Path.Heights[i - 1]);
        Heading := Path.Headings[i - 1] + Share * SmallInt(Path.Headings[i] - Path.Headings[i - 1]);
        Result := true;
        exit;
      end;
end;

function LfsControlsOf(const A, B: CarContact): TLfsCarControlsPair;

  function ControlsOf(const Car: CarContact): TLfsCarControls;
  begin
    Result.Known := true;
    Result.Steer := ShortInt(Car.Steer);
    Result.Throttle := Car.ThrBrk shr 4;
    Result.Brake := Car.ThrBrk and 15;
  end;

begin
  Result[0] := ControlsOf(A);
  Result[1] := ControlsOf(B);
end;

function LfsUIIncidentLink(const What, Track: string; const Date: TDateTime; const Contact: Int64; Closing: Single;
  const Cars: TLfsCarPaths; Road: TLfsTrackPath): string;
type
  TPlace = record
    IsThere: boolean;
    Point: TLfsPoint;
    Height, Heading: Double;
  end;
var
  Writer: TWriter;
  Places: array of array[0..Steps - 1] of TPlace;
  Origin, Middle: TLfsPoint;
  Ground: Double; // of the first car at the contact
  Xs, Ys, Zs, Left, Right: TNumbers;
  Near: array of boolean;
  From, Count, Pieces, i, j: Integer;

  // Behind the track; '' without a lap, or away from it
  function PlaceOnLap: string;
  var
    Place: TLfsTrackPlace;
    Sector: Integer;
  begin
    Result := '';
    if (Track = '') or not Road.Locate(Origin.X, Origin.Y, Place) or (Abs(Place.Right) > Beside) then exit;
    Result := Format(', %.0f m after the finish line', [Place.Along]);
    Sector := Road.SectorAt(Place.Along);
    if Sector > 0 then Result := Result + Format(', sector %d', [Sector]);
  end;

  // The steps round the contact the car was there, without what is behind a time it was away or before it was put elsewhere
  procedure FindSteps(const Car: array of TPlace);

    // Step is there, and goes on from the one before it
    function GoesOn(Step: Integer): boolean;
    begin
      Result := Car[Step].IsThere and Car[Step - 1].IsThere and (LfsDistance(Car[Step - 1].Point, Car[Step].Point) < MostMoved);
    end;

  begin
    From := StepsBefore;
    Count := Ord(Car[From].IsThere);
    if Count = 0 then exit;
    while (From > 0) and GoesOn(From) do Dec(From);
    Count := StepsBefore - From + 1;
    while (From + Count < Steps) and GoesOn(From + Count) do Inc(Count);
  end;

  // Elsewhere it is not there: the road is only that of the steps told
  procedure KeepSteps(var Car: array of TPlace);
  var
    i: Integer;
  begin
    FindSteps(Car);
    for i := 0 to High(Car) do
      Car[i].IsThere := (i >= From) and (i < From + Count);
  end;

  function IsNear(const Node: TLfsTrackNode; ByHeight: boolean): boolean;
  var
    i, j: Integer;
  begin
    Result := true;
    for i := 0 to High(Places) do
      for j := 0 to Steps - 1 do
        with Places[i][j] do
          if IsThere and (not ByHeight or (Abs(Node.Z - Height) < Over)) and
            (Hypot(Node.X - Point.X, Node.Y - Point.Y) < Beside) then exit;
    Result := false;
  end;

  // Near set; gives how many pieces of two nodes at least there are
  function FindRoad(ByHeight: boolean): Integer;
  var
    i: Integer;
  begin
    Near := nil;
    SetLength(Near, Road.Count + 1);
    for i := 0 to Road.Count - 1 do
      if IsNear(Road.Nodes[i], ByHeight) then
        begin
          if Road.Connected(i) then Near[i - 1] := true;
          Near[i] := true;
          if Road.Connected(i + 1) then Near[i + 1] := true;
        end;
    Result := 0;
    for i := 0 to Road.Count - 1 do
      if Near[i] and Near[i + 1] and Road.Connected(i + 1) and not (Road.Connected(i) and Near[i - 1]) then Inc(Result);
  end;

begin
  Result := '';
  SetLength(Places, Length(Cars));
  if Cars = nil then exit;
  for i := High(Cars) downto 0 do
    begin
      for j := 0 to Steps - 1 do
        with Places[i][j] do
          IsThere := PlaceAt(Cars[i], Contact + (j - StepsBefore) * StepTime * (LfsTicks div 1000), Point, Height, Heading);
      KeepSteps(Places[i]);
    end;
  if Count < 2 then exit;
  Origin := Places[0][StepsBefore].Point;
  Ground := Places[0][StepsBefore].Height - LfsCarGround;

  Writer := TWriter.Create;
  try
    Writer.Text(LfsShortened(What, LongestText));
    Writer.Text(Track + PlaceOnLap);
    Writer.Number(SecondsBetween(Date, EncodeDate(2000, 1, 1)));
    Writer.Number(StepsBefore);
    Writer.Number(Steps);
    Writer.Number(Round(Closing * 10));
    Writer.Number(Length(Cars));
    for i := 0 to High(Cars) do
      begin
        FindSteps(Places[i]);
        Writer.Text(Cars[i].Name);
        Writer.Text(Cars[i].Car);
        Writer.Number(From);
        Writer.Number(Count);
        SetLength(Xs, Count);
        SetLength(Ys, Count);
        SetLength(Zs, Count);
        SetLength(Left, Count);
        for j := 0 to Count - 1 do
          with Places[i][From + j] do
            begin
              Xs[j] := Round((Point.X - Origin.X) * Units);
              Ys[j] := Round((Point.Y - Origin.Y) * Units);
              Zs[j] := Round((Height - LfsCarGround - Ground) * HeightUnits);
              Left[j] := Round(Heading * HeadingUnits / 65536) and (HeadingUnits - 1);
            end;
        Writer.Column(Xs, 2);
        Writer.Column(Ys, 2);
        Writer.Column(Zs, 2);
        Writer.Column(Left, 1, HeadingUnits);
        with Cars[i].Controls do
          begin
            Writer.Number(Ord(Known));
            if Known then
              begin
                Writer.Number(LfsFolded(Steer));
                Writer.Number(Throttle);
                Writer.Number(Brake);
              end;
          end;
      end;

    // The road: one node more at each end of a piece, as it goes on there. When none is at the cars' height that is not told
    // rightly, as by the LFS Emulator
    Pieces := FindRoad(true);
    if Pieces = 0 then Pieces := FindRoad(false);
    Writer.Number(Pieces);
    i := 0;
    while i < Road.Count do
      begin
        Count := 0;
        while Near[i + Count] and ((Count = 0) or Road.Connected(i + Count)) do Inc(Count);
        if Count > 1 then
          begin
            Writer.Number(Count);
            SetLength(Xs, Count);
            SetLength(Ys, Count);
            SetLength(Zs, Count);
            SetLength(Left, Count);
            SetLength(Right, Count);
            for j := 0 to Count - 1 do
              with Road.Nodes[i + j] do
                begin
                  Middle := LfsPoint(X, Y);
                  Xs[j] := Round((Middle.X - Origin.X) * RoadUnits);
                  Ys[j] := Round((Middle.Y - Origin.Y) * RoadUnits);
                  Zs[j] := Round((Z - LfsPathAboveCar - LfsCarGround - Ground) * HeightUnits);
                  Left[j] := Round(Abs(RoadLeft) * RoadUnits);
                  Right[j] := Round(Abs(RoadRight) * RoadUnits);
                end;
            Writer.Column(Xs, 2);
            Writer.Column(Ys, 2);
            Writer.Column(Zs, 2);
            Writer.Column(Left, 1);
            Writer.Column(Right, 1);
          end;
        Inc(i, Max(Count, 1));
      end;
    Result := LfsIncidentPage + '#' + IncidentFormat + Writer.Zipped;
  finally
    Writer.Free;
  end;
end;

function LfsContactTime(const Cars: TLfsCarPaths; const Places: array of TLfsPoint; const Told: Int64): Int64;
var
  Nearest, Away, Share, X, Y, Long, Driven, Farthest: Double;
  Place: TLfsPoint;
  Mover, i: Integer;

  // The way from the place before to this one is in the time
  function IsIn(const Path: TLfsCarPath; i: Integer): boolean;
  begin
    Result := (Path.At[i] >= Told - LfsContactLate) and (Path.At[i - 1] <= Told) and
      (LfsDistance(Path.Points[i - 1], Path.Points[i]) < MostMoved);
  end;

  function DrivenIn(const Path: TLfsCarPath): Double;
  var
    i: Integer;
  begin
    Result := 0;
    for i := 1 to High(Path.At) do
      if IsIn(Path, i) then Result := Result + LfsDistance(Path.Points[i - 1], Path.Points[i]);
  end;

begin
  Result := Told;
  Mover := 0;
  Farthest := 0;
  for i := 0 to High(Cars) do
    begin
      Driven := DrivenIn(Cars[i]);
      if Driven <= Farthest then continue;
      Farthest := Driven;
      Mover := i;
    end;
  Place := Places[Mover];
  Nearest := AtPlace;
  with Cars[Mover] do
    for i := 1 to High(At) do
      if IsIn(Cars[Mover], i) then
        begin
          X := Points[i].X - Points[i - 1].X;
          Y := Points[i].Y - Points[i - 1].Y;
          Long := Sqr(X) + Sqr(Y);
          Share := 0;
          if Long > 0 then
            Share := EnsureRange(((Place.X - Points[i - 1].X) * X + (Place.Y - Points[i - 1].Y) * Y) / Long, 0, 1);
          Away := Hypot(Points[i - 1].X + Share * X - Place.X, Points[i - 1].Y + Share * Y - Place.Y);
          if Away >= Nearest then continue;
          Nearest := Away;
          Result := Min(At[i - 1] + Round(Share * (At[i] - At[i - 1])), Told);
        end;
end;

{ TLfsUIIncidentWatch }

type
  THit = class
    Cars: array[0..1] of Byte; // 0: an object
    Names, Models: array[0..1] of string;
    Track: string;
    Places: array[0..1] of TLfsPoint; // where they were then
    Controls: TLfsCarControlsPair;
    Closing: Single;
    Told: TLfsClockMoment;
  end;

constructor TLfsUIIncidentWatch.Create;
begin
  inherited;
  FHits := TObjectList.Create;
end;

destructor TLfsUIIncidentWatch.Destroy;
begin
  FHits.Free;
  inherited;
end;

procedure LfsSizeCarPath(var Path: TLfsCarPath; Count: Integer);
begin
  SetLength(Path.At, Count);
  SetLength(Path.Points, Count);
  SetLength(Path.Heights, Count);
  SetLength(Path.Headings, Count);
end;

procedure LfsSetCarPlace(var Path: TLfsCarPath; Index: Integer; const Info: CompCar; const At: Int64);
begin
  Path.At[Index] := At;
  Path.Points[Index] := LfsCarPoint(Info);
  Path.Heights[Index] := LfsUnit(Info.Z);
  Path.Headings[Index] := Info.Heading;
end;

function LfsPartOfCarPath(const Path: TLfsCarPath; From, Count: Integer): TLfsCarPath;
begin
  Result := Path;
  Result.At := Copy(Path.At, From, Count);
  Result.Points := Copy(Path.Points, From, Count);
  Result.Heights := Copy(Path.Heights, From, Count);
  Result.Headings := Copy(Path.Headings, From, Count);
end;

procedure TLfsUIIncidentWatch.AddPlace(const Info: CompCar; const At: Int64);
var
  Count: Integer;
begin
  Count := FCounts[Info.PLID];
  if (Count > 0) and (At - FPaths[Info.PLID].At[Count - 1] < Between) then exit;
  if Count = 2 * PlacesKept then
    begin
      Count := PlacesKept;
      FPaths[Info.PLID] := LfsPartOfCarPath(FPaths[Info.PLID], PlacesKept, Count);
    end;
  if Length(FPaths[Info.PLID].At) < 2 * PlacesKept then LfsSizeCarPath(FPaths[Info.PLID], 2 * PlacesKept);
  LfsSetCarPlace(FPaths[Info.PLID], Count, Info, At);
  FCounts[Info.PLID] := Count + 1;
end;

procedure TLfsUIIncidentWatch.Clear;
begin
  FHits.Clear;
  FillChar(FCounts, SizeOf(FCounts), 0);
end;

procedure TLfsUIIncidentWatch.Take(const Packet; Race: TLfsRace);

  // Its item, which knows of no controls
  function Hit(Car, Other: Byte; SpClose: Word; X, Y, OtherX, OtherY: SmallInt): THit;
  var
    Item: THit;
    Player: PLfsDriver;
    i: Integer;
  begin
    Item := THit.Create;
    FHits.Add(Item);
    Result := Item;
    Item.Closing := LfsClosingSpeed(SpClose);
    Item.Told := LfsClockMoment;
    Item.Cars[0] := Car;
    Item.Cars[1] := Other;
    Item.Places[0] := LfsPoint(LfsContactUnit(X), LfsContactUnit(Y));
    Item.Places[1] := LfsPoint(LfsContactUnit(OtherX), LfsContactUnit(OtherY));
    Item.Track := Race.TrackNow;
    for i := 0 to 1 do
      begin
        Player := Race.Player(Item.Cars[i]);
        if Player = nil then continue;
        Item.Names[i] := LfsColorless(LfsStr(Player.PName));
        Item.Models[i] := LfsCarName(Player.CName);
      end;
    while Item.Told.Ticks - THit(FHits[0]).Told.Ticks > Kept do
      FHits.Delete(0);
  end;

var
  At: Int64;
  i: Integer;
begin
  case TLfsBuffer(Packet)[1] of
    ISP_MCI:
      begin
        At := LfsClockMoment.Ticks;
        for i := 0 to Min(IS_MCI(Packet).NumC, MCI_MAX_CARS) - 1 do
          AddPlace(IS_MCI(Packet).Info[i], At);
      end;
    // Another driver can have the number now; an answer (ReqI) tells of a car that is there
    ISP_NPL: if (IS_NPL(Packet).NumP > 0) and (IS_NPL(Packet).ReqI = 0) then FCounts[IS_NPL(Packet).PLID] := 0;
    ISP_CON: with IS_CON(Packet) do Hit(A.PLID, B.PLID, SpClose, A.X, A.Y, B.X, B.Y).Controls := LfsControlsOf(A, B);
    ISP_OBH: with IS_OBH(Packet) do Hit(PLID, 0, SpClose, C.X, C.Y, 0, 0);
  end;
end;

function TLfsUIIncidentWatch.Link(const What: string; PLID1, PLID2: Byte; Race: TLfsRace): string;
var
  Item, Hit: THit;
  Cars: TLfsCarPaths;
  Moment: TLfsClockMoment;
  From: Int64;
  i, j: Integer;
begin
  Result := '';
  Item := nil;
  From := LfsClockMoment.Ticks - Kept;
  for i := FHits.Count - 1 downto 0 do
    begin
      Hit := THit(FHits[i]);
      if Hit.Told.Ticks < From then break;
      if ((Hit.Cars[0] <> PLID1) or (Hit.Cars[1] <> PLID2)) and ((Hit.Cars[0] <> PLID2) or (Hit.Cars[1] <> PLID1)) then continue;
      Item := Hit;
      From := Hit.Told.Ticks - Again;
    end;
  if (Item = nil) or (Item.Track <> Race.TrackNow) then exit;
  SetLength(Cars, 1 + Ord(PLID2 <> 0));
  for j := 0 to High(Cars) do
    begin
      Cars[j] := LfsPartOfCarPath(FPaths[Item.Cars[j]], 0, FCounts[Item.Cars[j]]);
      Cars[j].PLID := Item.Cars[j];
      Cars[j].Name := Item.Names[j];
      Cars[j].Car := Item.Models[j];
      Cars[j].Controls := Item.Controls[j];
    end;
  Moment := Item.Told;
  Moment.Ticks := LfsContactTime(Cars, Item.Places, Item.Told.Ticks);
  Result := LfsUIIncidentLink(What, Item.Track, LfsClockDate(Moment), Moment.Ticks, Item.Closing, Cars, Race.TrackPath);
end;

end.
