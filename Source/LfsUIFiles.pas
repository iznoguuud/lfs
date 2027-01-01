{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsUIFiles;

{$INCLUDE .\LfsDefines.inc}

// The files LFS keeps in its data folder, from their bytes to what a script gets of them, as JSON: layouts (.lyt),
// setups (.set), replays (.spr, .mpr), the laps LFS writes of a replay (.raf), the cars it writes in the garage
// (_info.bin) and the shapes of tracks (.smx). An ELfsUI for bytes that are none of the kind, of a newer LFS or cut
// short.
// The formats: lfs.net/programmer (SPR, MPR, RAF, CAR_info), en.lfsmanual.net/wiki/File_Formats (SET). LFS publishes
// none of SMX: it is as the programs that read it have it.

interface

uses
  SysUtils, Math, InSim, LfsTypes, LfsJs, LfsRace, LfsUI, LfsUIPacketFields, LfsUIObjects, LfsUIScriptValues;

type
  TLfsUIFileKind = (fkLayout, fkSetup, fkReplay, fkLap, fkTrackShape, fkCarInfo);

const
  // As a script names them (lfsFiles)
  LfsUIFileKinds: array[TLfsUIFileKind] of string = ('layout', 'setup', 'replay', 'lap', 'trackShape', 'carInfo');
  // Where LFS keeps each, in its data folder
  LfsUIFilePlaces: array[0..6] of record
    Kind: TLfsUIFileKind;
    Folder, Extension: string;
  end = (
    (Kind: fkLayout; Folder: 'layout'; Extension: '.lyt'),
    (Kind: fkSetup; Folder: 'setups'; Extension: '.set'),
    (Kind: fkReplay; Folder: 'mpr'; Extension: '.mpr'),
    (Kind: fkReplay; Folder: 'spr'; Extension: '.spr'),
    (Kind: fkLap; Folder: 'raf'; Extension: '.raf'),
    (Kind: fkTrackShape; Folder: 'smx'; Extension: '.smx'),
    (Kind: fkCarInfo; Folder: 'raf'; Extension: '.bin'));
  // The bytes at the start of a replay that LfsUIReplayJson reads, with the results of as many drivers as there can be:
  // what follows them is large, and what LFS alone can play
  LfsUIReplayBytes = 80 + 255 * 80;

function LfsUILayoutJson(const Bytes: AnsiString): TLfsUtf8;
// The values of setupValues, and "setup", the text onSetup gives
function LfsUISetupFileJson(const Bytes: AnsiString; const Caller: string): TLfsUtf8;
function LfsUIReplayJson(const Bytes: AnsiString): TLfsUtf8;
// A point every so many ms (LFS 0.8 writes one each ms), with what each wheel does when Wheels is true
function LfsUILapJson(const Bytes: AnsiString; Every: Double; Wheels: boolean): TLfsUtf8;
function LfsUITrackShapeJson(const Bytes: AnsiString): TLfsUtf8;
// The car in the garage with its setup, as LFS writes it at the key O
function LfsUICarInfoJson(const Bytes: AnsiString): TLfsUtf8;

implementation

type
  TMark = array[0..5] of AnsiChar;

  TSetupHead = packed record
    Mark: TMark;
    Sp0, LfsVersion, Version: Byte;
    Sp1: array[0..2] of Byte;
    Setup: array[0..119] of Byte; // as IS_SET has it, but for the order of the gears
  end;

  TSprHead = packed record
    Mark: TMark;
    Game: array[0..1] of Byte;
    Version: Byte;
    Sp0: array[0..1] of Byte;
    QualMins, RaceLaps, Skill, Wind, Hotlap: Byte;
    LfsVersion: array[0..7] of AnsiChar;
    Track: array[0..3] of AnsiChar;
    AddedMass, Restriction, Abs, Sp1: Byte;
    TrackName, UserName, CarName: array[0..31] of AnsiChar;
    Config, Reversed, Weather, NumP: Byte;
    Flags: Word; // PIF_x
    BestLap, SplitCount: Byte;
    Splits: array[0..3, 0..3] of Byte; // each: ms, hundredths, seconds, minutes
    Sp2: Integer;
    Length: Integer; // ms, before LFS 0.8 hundredths
    PlayerName: array[0..31] of AnsiChar;
  end;

  TMprHead = packed record
    Mark: TMark;
    Game: array[0..1] of Byte;
    Version, Joined: Byte;
    Sp0: array[0..1] of Byte;
    Rules, Flags: Integer;
    RaceLaps, Skill, Wind, NumP: Byte;
    LfsVersion: array[0..7] of AnsiChar;
    Track: array[0..3] of AnsiChar;
    Started: Integer; // seconds since 1970, UTC
    TrackName: array[0..31] of AnsiChar;
    Config, Reversed, Weather, NumFinished: Byte;
    Sp1: Integer;
  end;

  TMprResult = packed record
    PlayerName: array[0..23] of AnsiChar;
    Plate: array[0..7] of AnsiChar;
    CarName: array[0..3] of AnsiChar;
    UserName: array[0..23] of AnsiChar;
    LapsDone, Flags: Word;
    Confirm, Stops: Byte; // CONF_x
    PenaltySeconds: Word;
    RaceTime, BestLap: Integer; // ms
    Sp0, Start, AddedMass, Restriction: Byte;
  end;

  // As a RAF has them: where a wheel's values are in the file is told by the head
  TRafWheelInfo = packed record
    X, Y, Z, Radius, Width, Travel: Single;
    Sp0: array[0..4] of Byte;
    Tyre: Byte;
    Sp1: array[0..1] of Byte;
    Stiffness, BumpDamping, ReboundDamping, MaxBrake: Single;
    Sp2: array[0..79] of Byte;
  end;

  TRafHead = packed record
    Mark: TMark;
    Game: array[0..1] of Byte;
    Version, Interval: Byte;
    Sp0: Word;
    HeadSize, BlockSize, WheelSize, WheelAt: Word;
    Count: Integer;
    Track: array[0..3] of AnsiChar;
    TrackLength: Single;
    PlayerName, CarName, TrackName: array[0..31] of AnsiChar;
    Config, Weather: array[0..15] of AnsiChar;
    LfsVersion: array[0..7] of AnsiChar;
    Flags, WheelCount, Legal, SplitCount: Byte;
    Splits: array[0..3] of Integer; // ms
    Mass, SprungMass, RearAntiRoll, FrontAntiRoll, FinalDrive: Single;
    GearCount: Byte;
    Sp1: array[0..2] of Byte;
    Gears: array[0..6] of Single;
    Sp2: array[0..271] of Byte;
    Wheels: array[0..3] of TRafWheelInfo;
  end;

  TRafBlock = packed record
    Throttle, Brake, Steer, Clutch, Handbrake: Single;
    Gear: Byte;
    SideG, ForwardG, UpG: Shortint; // 20 a G
    Speed, Distance: Single;
    X, Y, Z: Integer; // 65536 a metre
    EngineAngVel, TrackDistance: Single;
    Right, Ahead: array[0..2] of Smallint; // 32767: 1
  end;

  TCarAero = packed record
    Place: Vector;
    Lift, Drag: Single; // N for (m/s)², Lift below 0 down
  end;

  // The wheels follow it, as many as the car has
  TCarInfoHead = packed record
    Mark: TMark;
    Sp0, Version: Byte;
    CarName: array[0..3] of AnsiChar;
    Aboard: Byte; // bit 0: the driver
    Sp1: array[0..2] of Byte;
    Body: array[0..8] of Single;
    WorldPlace, WorldCentre: array[0..2] of Integer;
    Centre, Tank: Vector;
    Sp2: array[0..6] of Integer;
    Aero: array[0..3] of TCarAero;
    Inertia: array[0..2, 0..2] of Single;
    Sp3: array[0..2] of Integer;
    Torque, TorqueRpm, Power, PowerRpm: Single; // Nm, W
    Fuel, Mass, Wheelbase, FrontWeight: Single; // l, kg, m, 1: all of it
    GearCount, Drive: Byte;
    Sp4: Word;
    TorqueSplit, Efficiency, Sp5, Reverse: Single;
    Gears: array[0..6] of Single;
    FinalDrive: Single;
    Sp6: array[0..2] of Integer;
    ParallelSteering, BrakeStrength, BrakeBalance: Single;
    Sp7: array[0..4] of Integer;
  end;

  TCarInfoWheel = packed record
    Tyre: Byte; // TYRE_x
    Sp0: array[0..2] of Byte;
    Pressure, AirTemp, Toe: Single; // Pa, C, radians as all angles
    Contact: Vector;
    UnsprungMass, Width, Sidewall, RimRadius, RimWidth: Single; // Sidewall: 1 is the width
    Stiffness, BumpDamping, ReboundDamping, AntiRoll: Single;
    Camber, Inclination, Caster, ScrubRadius, Inertia, Compression, Travel, Sp1: Single;
    TyreStiffness, TyreCompression: Single;
    Sp2: array[0..5] of Integer;
  end;

  TSmxHead = packed record
    Mark: TMark;
    Game: array[0..1] of Byte;
    Version, Dimensions, LowDetail, Colors: Byte;
    Sp0: Integer;
    TrackName: array[0..31] of AnsiChar;
    Ground: array[0..2] of Byte; // red, green, blue
    Sp1: array[0..8] of Byte;
    Count: Integer;
  end;

  TSmxObject = packed record
    X, Y, Z, Radius, PointCount, TriangleCount: Integer; // 65536 a metre
  end;

  TSmxPoint = packed record
    X, Y, Z: Integer;
    Color: Cardinal; // $AARRGGBB
  end;

  TSmxTriangle = packed record
    A, B, C, Sp0: Word;
  end;

  // A long text put together: one string made longer each time would be copied as often
  TText = class
  private
    FText: TLfsUtf8;
    FLength: Integer;
  public
    procedure Add(const Part: string);
    // An item of a list, with a comma before each but the first
    procedure AddItem(Index: Integer; const Item: string);
    function Done: TLfsUtf8;
  end;

const
  Metre = 65536;
  // What a wheel does in a RAF: OutSimWheel without its last two values, which OutSim alone has
  RafWheelSize = SizeOf(OutSimWheel) - 2 * SizeOf(Single);
  CutShort = 'its end is missing';
  OfNewer = 'it is of a newer LFS';

procedure TText.Add(const Part: string);
var
  Bytes: TLfsUtf8;
begin
  Bytes := TLfsUtf8(Part);
  if Bytes = '' then exit;
  if FLength + Length(Bytes) > Length(FText) then
    SetLength(FText, LfsGrowCapacity(Length(FText), FLength + Length(Bytes), 65536));
  Move(Bytes[1], FText[FLength + 1], Length(Bytes));
  Inc(FLength, Length(Bytes));
end;

procedure TText.AddItem(Index: Integer; const Item: string);
begin
  if Index > 0 then Add(',' + Item) else Add(Item);
end;

function TText.Done: TLfsUtf8;
begin
  Result := Copy(FText, 1, FLength);
end;

// Size bytes of a file from At (0: its first) into Value
procedure Take(const Bytes: AnsiString; At, Size: Integer; var Value);
begin
  if (At < 0) or (Size > Length(Bytes) - At) then raise ELfsUI.Create(CutShort);
  Move(Bytes[At + 1], Value, Size);
end;

// The head of a file that begins with Mark; What it is otherwise not
procedure TakeHead(const Bytes: AnsiString; const Mark, What: AnsiString; Size: Integer; var Head);
begin
  if Copy(Bytes, 1, Length(Mark)) <> Mark then
    raise ELfsUI.CreateFmt('it is no %s of LFS', [string(What)]);
  Take(Bytes, 0, Size, Head);
end;

// "name":value, a comma before it, as LfsUIField has a number with a fraction
function Field(const Name, Value: string): string;
begin
  Result := ',"' + Name + '":' + Value;
end;

function TextField(const Name: string; const Value: array of AnsiChar): string;
begin
  Result := Field(Name, string(LfsJsQuoted(LfsStr(Value))));
end;

function IntField(const Name: string; const Value: Int64): string;
begin
  Result := Field(Name, IntToStr(Value));
end;

function PlaceFields(const X, Y, Z: Double): string;
begin
  Result := LfsUIField('x', X) + LfsUIField('y', Y) + LfsUIField('z', Z);
end;

// In N/mm and Ns/mm, as LFS shows them
function SpringFields(const Stiffness, BumpDamping, ReboundDamping: Double): string;
begin
  Result := LfsUIField('stiffness', Stiffness / 1000) + LfsUIField('bumpDamping', BumpDamping / 1000) +
    LfsUIField('reboundDamping', ReboundDamping / 1000);
end;

function TyreField(Tyre: Byte): string;
begin
  Result := Field('tyre', '"' + LfsUITyreName(Tyre) + '"');
end;

// null in the place of 0, which says that LFS does not know it
function KnownField(const Name: string; const Value: Int64): string;
begin
  if Value = 0 then Result := Field(Name, 'null') else Result := IntField(Name, Value);
end;

function BoolField(const Name: string; Value: boolean): string;
begin
  Result := Field(Name, LfsJsBools[Value]);
end;

// Fields made an object, items a list: each has a comma before it
function ObjectOf(const Fields: string): string;
begin
  Result := '{' + Copy(Fields, 2, MaxInt) + '}';
end;

function ListOf(const Items: string): string;
begin
  Result := '[' + Copy(Items, 2, MaxInt) + ']';
end;

function SplitsField(const Splits: array of Integer; Count: Integer): string;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to Min(Count, Length(Splits)) - 1 do
    Result := Result + ',' + IntToStr(Splits[i]);
  Result := Field('splits', ListOf(Result));
end;

{ Layouts and setups }

function LfsUILayoutJson(const Bytes: AnsiString): TLfsUtf8;
var
  Objects: TLfsUILayoutObjects;
  Items: string;
  i: Integer;
begin
  Objects := LfsUILayoutRead(Bytes);
  Items := '';
  for i := 0 to High(Objects) do
    Items := Items + ',' + string(LfsUIObjectJson(Objects[i]));
  Result := TLfsUtf8(ListOf(Items));
end;

function LfsUISetupFileJson(const Bytes: AnsiString; const Caller: string): TLfsUtf8;
const
  Oldest = 2;
  Newest = 3;
  // The ratios, two bytes each: a file has the seventh gear and the final drive before the first six gears, IS_SET
  // behind them
  RatiosAt = 20;
  LastTwo = 4;
  FirstSix = 12;
var
  Head: TSetupHead;
  Ratios: array[0..LastTwo + FirstSix - 1] of Byte;
  Text: string;
begin
  TakeHead(Bytes, 'SRSETT', 'setup', SizeOf(Head), Head);
  if Head.Version > Newest then raise ELfsUI.Create(OfNewer);
  if Head.Version < Oldest then raise ELfsUI.Create('it is of an old LFS: load it in LFS and save it again');
  Move(Head.Setup[RatiosAt], Ratios, SizeOf(Ratios));
  Move(Ratios[LastTwo], Head.Setup[RatiosAt], FirstSix);
  Move(Ratios, Head.Setup[RatiosAt + FirstSix], LastTwo);
  Text := LfsUISetupText(Head.Setup);
  Result := TLfsUtf8('{"setup":"' + Text + '",') + Copy(LfsUISetupJson(Text, Caller), 2, MaxInt);
end;

{ Replays }

// What both kinds of replay tell of the race
function RaceFields(const LfsVersion, Track, TrackName: array of AnsiChar; RaceLaps, QualMins, Weather, Wind,
  NumP: Byte): string;
var
  Kind: TLfsUIRaceKind;
  Laps, Minutes: Integer;
begin
  Kind := LfsUIRaceLength(RaceLaps, QualMins, Laps, Minutes);
  Result := TextField('lfsVersion', LfsVersion) + TextField('track', Track) + TextField('trackName', TrackName) +
    Field('kind', '"' + LfsUIRaceKinds[Kind] + '"') + IntField('laps', Laps) + IntField('minutes', Minutes) +
    IntField('weather', Weather) + IntField('wind', Wind) + IntField('cars', NumP);
end;

function SingleReplayJson(const Bytes: AnsiString): string;
var
  Head: TSprHead;
  Splits: array[0..3] of Integer;
  i: Integer;
begin
  TakeHead(Bytes, 'LFSSPR', 'replay', SizeOf(Head), Head);
  for i := 0 to High(Splits) do
    Splits[i] := Head.Splits[i, 0] + 10 * Head.Splits[i, 1] + 1000 * (Head.Splits[i, 2] + 60 * Head.Splits[i, 3]);
  if LfsStr(Head.LfsVersion) < '0.8' then Head.Length := Head.Length * 10;
  Result := ObjectOf(BoolField('multiplayer', false) +
    RaceFields(Head.LfsVersion, Head.Track, Head.TrackName, Head.RaceLaps, Head.QualMins, Head.Weather, Head.Wind,
      Head.NumP) +
    BoolField('hotlap', Head.Hotlap = 1) + TextField('user', Head.UserName) + TextField('name', Head.PlayerName) +
    TextField('car', Head.CarName) + Field('controls', string(LfsUIControls(Head.Flags))) +
    KnownField('length', Head.Length) + KnownField('bestLapNumber', Head.BestLap) +
    SplitsField(Splits, Head.SplitCount));
end;

function MultiReplayJson(const Bytes: AnsiString): string;
var
  Head: TMprHead;
  Driver: TMprResult;
  Results: string;
  i: Integer;
begin
  TakeHead(Bytes, 'LFSMPR', 'replay', SizeOf(Head), Head);
  Results := '';
  for i := 0 to Head.NumFinished - 1 do
    begin
      Take(Bytes, SizeOf(Head) + i * SizeOf(Driver), SizeOf(Driver), Driver);
      Results := Results + ',' + ObjectOf(IntField('position', i + 1) + TextField('name', Driver.PlayerName) +
        TextField('user', Driver.UserName) + TextField('plate', Driver.Plate) +
        Field('car', string(LfsJsQuoted(LfsCarName(Driver.CarName)))) + IntField('raceTime', Driver.RaceTime) +
        KnownField('bestLap', Driver.BestLap) + IntField('lapsDone', Driver.LapsDone) +
        IntField('stops', Driver.Stops) + IntField('penaltySeconds', Driver.PenaltySeconds) +
        BoolField('disqualified', Driver.Confirm and CONF_DISQ <> 0) + KnownField('start', Driver.Start) +
        IntField('addedMass', Driver.AddedMass) + IntField('restriction', Driver.Restriction) +
        Field('controls', string(LfsUIControls(Driver.Flags))));
    end;
  Result := ObjectOf(BoolField('multiplayer', true) +
    RaceFields(Head.LfsVersion, Head.Track, Head.TrackName, Head.RaceLaps, 0, Head.Weather, Head.Wind, Head.NumP) +
    KnownField('started', Int64(Head.Started) * 1000) + BoolField('joinedLate', Head.Joined <> 0) +
    Field('results', ListOf(Results)));
end;

function LfsUIReplayJson(const Bytes: AnsiString): TLfsUtf8;
begin
  if Copy(Bytes, 1, 6) = 'LFSMPR' then Result := TLfsUtf8(MultiReplayJson(Bytes))
  else Result := TLfsUtf8(SingleReplayJson(Bytes));
end;

{ Laps }

function WheelInfoJson(const Wheel: TRafWheelInfo): string;
begin
  with Wheel do
    Result := ObjectOf(PlaceFields(X, Y, Z) + LfsUIField('radius', Radius) + LfsUIField('width', Width) +
      LfsUIField('travel', Travel) + TyreField(Tyre) + SpringFields(Stiffness, BumpDamping, ReboundDamping) +
      LfsUIField('maxBrake', MaxBrake));
end;

function PointFields(const Block: TRafBlock; Time: Integer): string;
const
  G = 20;
begin
  with Block do
    Result := IntField('time', Time) + PlaceFields(X / Metre, Y / Metre, Z / Metre) +
      LfsUIField('speed', Speed * 3.6) +
      LfsUIField('heading', LfsUIDirection(Ahead[0], Ahead[1])) + LfsUIField('throttle', Throttle) +
      LfsUIField('brake', Brake) + LfsUIField('clutch', Clutch) + LfsUIField('handbrake', Handbrake) +
      LfsUIField('steer', RadToDeg(Steer)) + IntField('gear', Gear - 1) +
      LfsUIField('rpm', EngineAngVel * 30 / Pi) + LfsUIField('sideG', SideG / G) +
      LfsUIField('forwardG', ForwardG / G) + LfsUIField('upG', UpG / G) + LfsUIField('lapDistance', Distance) +
      LfsUIField('trackDistance', TrackDistance);
end;

// The ms between two points. LFS 0.8 writes one each ms, while the head tells 10 as before: then the way the car made
// is what its speeds make at 1 ms
function LapInterval(const Bytes: AnsiString; const Head: TRafHead): Integer;
var
  Block: TRafBlock;
  i: Integer;
  Way, Speeds, Last: Double;
begin
  Result := Head.Interval;
  if Result = 0 then Result := 10; // as LFS wrote them before it told
  Way := 0;
  Speeds := 0;
  Last := 0;
  for i := 0 to Head.Count - 1 do
    begin
      Take(Bytes, Head.HeadSize + i * Head.BlockSize, SizeOf(Block), Block);
      if i > 0 then
        begin
          // Step by step: the distance can begin at 0 again on the way
          Way := Way + Max(0, Block.Distance - Last);
          Speeds := Speeds + Block.Speed;
        end;
      Last := Block.Distance;
    end;
  if (Speeds > 0) and (Abs(Way * 1000 / Speeds - 1) < 0.1) then Result := 1;
end;

function LfsUILapJson(const Bytes: AnsiString; Every: Double; Wheels: boolean): TLfsUtf8;
const
  Newest = 2;
var
  Head: TRafHead;
  Block: TRafBlock;
  Wheel: OutSimWheel;
  Text: TText;
  i, j, Step, At, Interval, WheelCount: Integer;
  Legal, Items: string;
begin
  TakeHead(Bytes, 'LFSRAF', 'lap', SizeOf(Head), Head);
  if Head.Version > Newest then raise ELfsUI.Create(OfNewer);
  WheelCount := Min(Head.WheelCount, Length(Head.Wheels));
  if (Head.HeadSize < SizeOf(Head)) or (Head.BlockSize < SizeOf(Block)) or (Head.WheelSize < RafWheelSize) or
    (Head.WheelAt + WheelCount * Head.WheelSize > Head.BlockSize) or (Head.Count < 0) then
    raise ELfsUI.Create('it is damaged');
  if Head.HeadSize + Int64(Head.Count) * Head.BlockSize > Length(Bytes) then raise ELfsUI.Create(CutShort);
  Interval := LapInterval(Bytes, Head);
  Step := Max(1, Round(Every / Interval));
  case Head.Legal of
    1: Legal := 'true';
    2: Legal := 'false';
  else
    Legal := 'null';
  end;

  Text := TText.Create;
  try
    Text.Add('{' + Copy(TextField('lfsVersion', Head.LfsVersion) + TextField('track', Head.Track) +
      TextField('trackName', Head.TrackName) + TextField('config', Head.Config) + TextField('weather', Head.Weather) +
      TextField('name', Head.PlayerName) + TextField('car', Head.CarName) +
      Field('controls', string(LfsUIQuotedBits(Head.Flags, LfsUIControlNames))) + Field('legal', Legal) +
      SplitsField(Head.Splits, Head.SplitCount), 2, MaxInt) +
      LfsUIField('trackLength', Head.TrackLength) + LfsUIField('mass', Head.Mass) +
      LfsUIField('sprungMass', Head.SprungMass) + LfsUIField('frontAntiRoll', Head.FrontAntiRoll / 1000) +
      LfsUIField('rearAntiRoll', Head.RearAntiRoll / 1000) + LfsUIField('finalDrive', Head.FinalDrive));
    Items := '';
    for i := 0 to Min(Head.GearCount, Length(Head.Gears)) - 1 do
      Items := Items + ',' + LfsJsNumber(Head.Gears[i]);
    Text.Add(Field('gears', ListOf(Items)));
    Items := '';
    for i := 0 to WheelCount - 1 do
      Items := Items + ',' + WheelInfoJson(Head.Wheels[i]);
    Text.Add(Field('wheels', ListOf(Items)) + ',"points":[');
    i := 0;
    while i < Head.Count do
      begin
        At := Head.HeadSize + i * Head.BlockSize;
        Take(Bytes, At, SizeOf(Block), Block);
        Items := '';
        if Wheels then
          begin
            for j := 0 to WheelCount - 1 do
              begin
                Take(Bytes, At + Head.WheelAt + j * Head.WheelSize, RafWheelSize, Wheel);
                Items := Items + ',' + ObjectOf(LfsUIWheelFields(Wheel));
              end;
            Items := Field('wheels', ListOf(Items));
          end;
        Text.AddItem(i, ObjectOf(PointFields(Block, i * Interval) + Items));
        Inc(i, Step);
      end;
    Text.Add(']}');
    Result := Text.Done;
  finally
    Text.Free;
  end;
end;

{ Cars }

function VectorField(const Name: string; const Place: Vector): string;
begin
  Result := Field(Name, ObjectOf(PlaceFields(Place.X, Place.Y, Place.Z)));
end;

function CarWheelJson(const Wheel: TCarInfoWheel): string;
begin
  with Wheel do
    Result := ObjectOf(PlaceFields(Contact.X, Contact.Y, Contact.Z) + TyreField(Tyre) +
      LfsUIField('pressure', Pressure / 1000) + LfsUIField('airTemperature', AirTemp) +
      LfsUIField('radius', RimRadius + Width * Sidewall) + LfsUIField('width', Width) +
      LfsUIField('sidewall', Sidewall) + LfsUIField('rimRadius', RimRadius) + LfsUIField('rimWidth', RimWidth) +
      LfsUIField('travel', Travel) + LfsUIField('compression', Compression) +
      SpringFields(Stiffness, BumpDamping, ReboundDamping) + LfsUIField('antiRoll', AntiRoll / 1000) +
      LfsUIField('tyreStiffness', TyreStiffness / 1000) + LfsUIField('tyreCompression', TyreCompression) +
      LfsUIField('load', TyreStiffness * TyreCompression) + LfsUIField('unsprungMass', UnsprungMass) +
      LfsUIField('inertia', Inertia) + LfsUIField('toe', RadToDeg(Toe)) + LfsUIField('camber', RadToDeg(Camber)) +
      LfsUIField('inclination', RadToDeg(Inclination)) + LfsUIField('caster', RadToDeg(Caster)) +
      LfsUIField('scrubRadius', ScrubRadius));
end;

function LfsUICarInfoJson(const Bytes: AnsiString): TLfsUtf8;
const
  Newest = 1;
  Drives: array[0..3] of string = ('', 'rear', 'front', 'all');
  AeroNames: array[0..3] of string = ('rearWing', 'frontWing', 'undertray', 'body');
var
  Head: TCarInfoHead;
  Wheel: TCarInfoWheel;
  Gears, Aero, Wheels, Drive: string;
  i: Integer;
begin
  TakeHead(Bytes, 'LFS_CI', 'car', SizeOf(Head), Head);
  if Head.Version > Newest then raise ELfsUI.Create(OfNewer);
  if (Length(Bytes) - SizeOf(Head)) mod SizeOf(Wheel) <> 0 then raise ELfsUI.Create(CutShort);
  Gears := '';
  for i := 0 to Min(Head.GearCount, Length(Head.Gears)) - 1 do
    Gears := Gears + ',' + LfsJsNumber(Head.Gears[i]);
  Aero := '';
  for i := 0 to High(Head.Aero) do
    with Head.Aero[i] do
      Aero := Aero + Field(AeroNames[i], ObjectOf(PlaceFields(Place.X, Place.Y, Place.Z) +
        LfsUIField('downforce', -Lift) + LfsUIField('drag', Drag)));
  Wheels := '';
  for i := 0 to (Length(Bytes) - SizeOf(Head)) div SizeOf(Wheel) - 1 do
    begin
      Take(Bytes, SizeOf(Head) + i * SizeOf(Wheel), SizeOf(Wheel), Wheel);
      Wheels := Wheels + ',' + CarWheelJson(Wheel);
    end;
  if Head.Drive <= High(Drives) then Drive := Drives[Head.Drive] else Drive := '';
  Result := TLfsUtf8(ObjectOf(Field('car', string(LfsJsQuoted(LfsCarName(Head.CarName)))) +
    BoolField('driver', Head.Aboard and 1 <> 0) + LfsUIField('fuel', Head.Fuel) + LfsUIField('mass', Head.Mass) +
    LfsUIField('frontWeight', Head.FrontWeight * 100) + LfsUIField('wheelbase', Head.Wheelbase) +
    VectorField('centreOfMass', Head.Centre) + VectorField('tank', Head.Tank) +
    Field('inertia', ObjectOf(LfsUIField('pitch', Head.Inertia[0, 0]) + LfsUIField('roll', Head.Inertia[1, 1]) +
      LfsUIField('yaw', Head.Inertia[2, 2]))) +
    LfsUIField('torque', Head.Torque) + LfsUIField('torqueRpm', Head.TorqueRpm) +
    LfsUIField('power', Head.Power / 1000) + LfsUIField('powerRpm', Head.PowerRpm) +
    Field('drive', '"' + Drive + '"') + LfsUIField('torqueSplit', Head.TorqueSplit * 100) +
    LfsUIField('efficiency', Head.Efficiency * 100) + Field('gears', ListOf(Gears)) +
    LfsUIField('reverse', Head.Reverse) + LfsUIField('finalDrive', Head.FinalDrive) +
    LfsUIField('parallelSteering', Head.ParallelSteering * 100) + LfsUIField('brakeStrength', Head.BrakeStrength) +
    LfsUIField('brakeBalance', Head.BrakeBalance * 100) + Field('aero', ObjectOf(Aero)) +
    Field('wheels', ListOf(Wheels))));
end;

{ Shapes of tracks }

// The points, their colours and the corners of the triangles as flat lists: an array for each point would take a script
// several times the memory
function LfsUITrackShapeJson(const Bytes: AnsiString): TLfsUtf8;
var
  Head: TSmxHead;
  Info: TSmxObject;
  Point: TSmxPoint;
  Triangle: TSmxTriangle;
  Text: TText;
  i, j, At, Points, Triangles, Count, Index: Integer;
begin
  TakeHead(Bytes, 'LFSSMX', 'track''s shape', SizeOf(Head), Head);
  if Head.Version > 0 then raise ELfsUI.Create(OfNewer);
  Text := TText.Create;
  try
    Text.Add('{' + Copy(TextField('trackName', Head.TrackName) + BoolField('lowDetail', Head.LowDetail <> 0) +
      IntField('groundColor', Head.Ground[0] shl 16 or Head.Ground[1] shl 8 or Head.Ground[2]), 2, MaxInt) +
      ',"objects":[');
    At := SizeOf(Head);
    for i := 0 to Head.Count - 1 do
      begin
        Take(Bytes, At, SizeOf(Info), Info);
        Points := At + SizeOf(Info);
        if (Info.PointCount < 0) or (Info.TriangleCount < 0) or
          (Points + Int64(Info.PointCount) * SizeOf(Point) + Int64(Info.TriangleCount) * SizeOf(Triangle) >
          Length(Bytes)) then raise ELfsUI.Create(CutShort);
        Triangles := Points + Info.PointCount * SizeOf(Point);
        At := Triangles + Info.TriangleCount * SizeOf(Triangle);
        Text.AddItem(i, '{' + Copy(PlaceFields(Info.X / Metre, Info.Y / Metre, Info.Z / Metre) +
          LfsUIField('radius', Info.Radius / Metre), 2, MaxInt) + ',"points":[');
        for j := 0 to Info.PointCount - 1 do
          begin
            Take(Bytes, Points + j * SizeOf(Point), SizeOf(Point), Point);
            Text.AddItem(j, LfsJsNumber(Point.X / Metre) + ',' + LfsJsNumber(Point.Y / Metre) + ',' +
              LfsJsNumber(Point.Z / Metre));
          end;
        Text.Add('],"colors":[');
        for j := 0 to Info.PointCount - 1 do
          begin
            Take(Bytes, Points + j * SizeOf(Point), SizeOf(Point), Point);
            Text.AddItem(j, IntToStr(Point.Color and $FFFFFF));
          end;
        Text.Add('],"triangles":[');
        for j := 0 to Info.TriangleCount - 1 do
          begin
            Take(Bytes, Triangles + j * SizeOf(Triangle), SizeOf(Triangle), Triangle);
            Text.AddItem(j, Format('%d,%d,%d', [Triangle.A, Triangle.B, Triangle.C]));
          end;
        Text.Add(']}');
      end;
    Text.Add('],"checkpoints":[');
    Take(Bytes, At, SizeOf(Count), Count);
    for i := 0 to Count - 1 do
      begin
        Take(Bytes, At + (i + 1) * SizeOf(Index), SizeOf(Index), Index);
        Text.AddItem(i, IntToStr(Index));
      end;
    Text.Add(']}');
    Result := Text.Done;
  finally
    Text.Free;
  end;
end;

end.
