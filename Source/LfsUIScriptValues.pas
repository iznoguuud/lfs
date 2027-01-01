{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsUIScriptValues;

{$INCLUDE .\LfsDefines.inc}

// What LFS tells as a script gets it: the names of LFS's values, and its packets' parts as JavaScript has them. A Variant
// with JSON (LfsJsJson) comes as an object or an array.

interface

uses
  SysUtils, Math, InSim, LfsTypes, LfsTrack, LfsJs, LfsOutSim, LfsUIPacketFields, LfsUIScript;

type
  TLfsUIRaceKind = (rkRace, rkQualifying, rkPractice);

const
  // How the script's events name LFS's values: the kinds of race of IS_RST
  LfsUIRaceKinds: array[TLfsUIRaceKind] of string = ('race', 'qualifying', 'practice');
  // IS_HLV's HLVC ('' for a value LFS does not send)
  LfsUIHotlapKinds: array[0..5] of string = ('ground', 'wall', '', '', 'speeding', 'outOfBounds');
  // IS_PLA's Fact (PITLANE_x)
  LfsUIPitLaneFacts: array[0..PITLANE_NUM - 1] of string = ('exit', 'enter', 'noPurpose', 'driveThrough', 'stopGo');
  // CompCar's Info: bit i is CCI_ 1 shl i ('' for one that says nothing of the car)
  LfsUICarFlags: array[0..5] of string = ('blue', 'yellow', 'offTrack', 'retired', '', 'lagging');
  // How a player steers, and the helps: bit i of IS_NPL's Flags (PIF_x), the last one for neither mouse nor keyboard
  LfsUIControlNames: array[0..14] of string = ('', '', '', 'autoGears', 'shifter', '', 'brakeHelp', 'axisClutch', '',
    'autoClutch', 'mouse', 'keyboard', 'keyboard', 'customView', 'wheel');
  // What a pit stop repairs: bit i of IS_PIT's Work (PSE_x), '' for its other work
  LfsUIRepairNames: array[0..PSE_BODY_MAJOR] of string = ('', '', 'front', '', 'frontLeft', '', 'frontRight', '',
    'rear', '', 'rearLeft', '', 'rearRight', '', 'bodyMinor', 'bodyMajor');
  // OutGauge's lights (DL_x), the last one DLF_ENGINE_SEVERE
  LfsUILightNames: array[0..28] of string = ('shift', 'fullBeam', 'handbrake', 'pitSpeed', 'tractionControl',
    'signalLeft', 'signalRight', 'signalAny', 'oil', 'battery', 'abs', 'engine', 'fogRear', 'fogFront', 'dipped',
    'fuel', 'sideLights', 'neutral', '', '', '', '', '', '', '', '', '', '', 'engineSevere');
  // The cameras of IS_SCC and IS_STA (VIEW_x)
  LfsUIViewNames: array[0..VIEW_MAX - 1] of string = ('follow', 'heli', 'tv', 'driver', 'custom');
  // The start lights of setLights: the track's and those of a layout; the bulbs of each, bit i is IS_OCO's Data's
  LfsUILightKinds: array[0..1] of string = ('main', 'layout');
  LfsUIBulbs: array[0..1, 0..3] of string = (('red1', 'red2', 'red3', 'green'), ('red', 'amber', '', 'green'));
  LfsUILayoutLights = 63; // the highest number a layout's lights have
  // The sounds of LFS's messages (SND_x)
  LfsUIMessageSounds: array[0..SND_NUM - 1] of string = ('silent', 'message', 'system', 'invalidKey', 'error');

// A fuel byte of LFS's in %, Units a percent; null for 255 (LFS shows none: /showfuel no)
function LfsUIFuelPercent(Value: Byte; Units: Integer): Variant;
// IS_PIT's tyres as an array of names
function LfsUITyres(const Tyres: array of Byte): Variant;
// The names of the bits set, an array
function LfsUIBitNames(Bits: Cardinal; const Names: array of string): Variant;
// ... as JSON
function LfsUIQuotedBits(Bits: Cardinal; const Names: array of string): TLfsUtf8;
// How a player steers and what helps them (LfsUIControlNames), of the PIF_x of Flags: the array of carDetails, as JSON
function LfsUIControls(Flags: Word): TLfsUtf8;
// The kind of a race, its laps, and its minutes when it goes by these, of the bytes LFS has for them
function LfsUIRaceLength(RaceLaps, QualMins: Byte; out Laps, Minutes: Integer): TLfsUIRaceKind;
// ,"name":value
function LfsUIField(const Name: string; const Value: Double): string;
// The way DirX, DirY as a heading in degrees
function LfsUIDirection(DirX, DirY: Double): Double;
// What a wheel does as fields of onPhysics' wheels, a comma before each; without the last ones, which OutSim alone has
function LfsUIWheelFields(const Wheel: OutSimWheel): string;
// What LFS tells of a car as it joins, beside onPlayerJoin's arguments
function LfsUICarDetails(const Car: IS_NPL): Variant;
// The arguments of onAiInfo
function LfsUIAiInfo(const Packet: IS_AII): TLfsUIValues;
function LfsUITrackPath(Path: TLfsTrackPath): Variant;
function LfsUITrackPosition(Path: TLfsTrackPath; X, Y: Double): Variant;
// onPhysics' object; PLID: the car, which OutSim does not tell
function LfsUIPhysics(const Data: TLfsOutSimData; PLID: Byte): Variant;
// A setup's bytes, two hexadecimal digits each
function LfsUISetupText(const Setup: array of Byte): string;

implementation

// A fuel byte of LFS's in %, Units a percent; JavaScript's null (a Null would come as undefined) for 255 (LFS shows
// none: /showfuel no)
function LfsUIFuelPercent(Value: Byte; Units: Integer): Variant;
begin
  if Value = 255 then Result := LfsJsJson('null') else Result := Value / Units;
end;

// IS_PIT's tyres as a JSON array of names
function LfsUITyres(const Tyres: array of Byte): Variant;
var
  i: Integer;
  Names: array[0..3] of string;
begin
  for i := 0 to High(Names) do
    Names[i] := LfsUITyreName(Tyres[i]);
  Result := LfsJsJson(LfsJsQuotedList(Names));
end;

function LfsUIQuotedBits(Bits: Cardinal; const Names: array of string): TLfsUtf8;
var
  i, Count: Integer;
  Named: array of string;
begin
  SetLength(Named, Length(Names));
  Count := 0;
  for i := 0 to High(Names) do
    if (Bits and (1 shl i) <> 0) and (Names[i] <> '') then
      begin
        Named[Count] := Names[i];
        Inc(Count);
      end;
  SetLength(Named, Count);
  Result := LfsJsQuotedList(Named);
end;

function LfsUIBitNames(Bits: Cardinal; const Names: array of string): Variant;
begin
  Result := LfsJsJson(LfsUIQuotedBits(Bits, Names));
end;

function LfsUIControls(Flags: Word): TLfsUtf8;
const
  WheelBit = 1 shl High(LfsUIControlNames);
var
  Controls: Cardinal;
begin
  Controls := Flags;
  if Controls and (PIF_MOUSE or PIF_KB_NO_HELP or PIF_KB_STABILISED) = 0 then Controls := Controls or WheelBit;
  Result := LfsUIQuotedBits(Controls, LfsUIControlNames);
end;

function LfsUIRaceLength(RaceLaps, QualMins: Byte; out Laps, Minutes: Integer): TLfsUIRaceKind;
begin
  LfsRaceLength(RaceLaps, Laps, Minutes);
  Inc(Minutes, QualMins);
  if RaceLaps > 0 then Result := rkRace
  else if QualMins > 0 then Result := rkQualifying
  else Result := rkPractice;
end;

// What LFS tells of a car as it joins, beside onPlayerJoin's arguments
function LfsUICarDetails(const Car: IS_NPL): Variant;
var
  i: Integer;
  Tyres: array[0..3] of string;
  Fuel: string;
begin
  for i := 0 to High(Tyres) do
    Tyres[i] := LfsUITyreName(Car.Tyres[i]);
  if Car.Fuel = 255 then Fuel := 'null' else Fuel := IntToStr(Car.Fuel);
  Result := LfsJsJson(TLfsUtf8(Format('{"ai":%s,"addedMass":%d,"restriction":%d,"tractionControl":%s,"abs":%s,' +
    '"symmetricWheels":%s,"fuel":%s,"tyres":', [LfsJsBools[Car.PType and PTYPE_AI <> 0], Car.H_Mass, Car.H_TRes,
    LfsJsBools[Car.SetF and SETF_TC_ENABLE <> 0], LfsJsBools[Car.SetF and SETF_ABS_ENABLE <> 0],
    LfsJsBools[Car.SetF and SETF_SYMM_WHEELS <> 0], Fuel])) + LfsJsQuotedList(Tyres) + ',"controls":' +
    LfsUIControls(Car.Flags) + '}');
end;

// "name":[x,y,z]
function JsonVector(const Name: string; const V: Vector): string;
begin
  Result := Format(',"%s":[%s,%s,%s]', [Name, LfsJsNumber(V.X), LfsJsNumber(V.Y), LfsJsNumber(V.Z)]);
end;

// Radians anticlockwise from above as a heading in degrees, 0 to 360
function HeadingOf(Radians: Double): Double;
begin
  Result := RadToDeg(Radians) - 360 * Floor(RadToDeg(Radians) / 360);
end;

function LfsUIDirection(DirX, DirY: Double): Double;
begin
  Result := HeadingOf(ArcTan2(-DirX, DirY));
end;

function SpeedOf(const V: Vector): Double;
begin
  Result := Sqrt(Sqr(V.X) + Sqr(V.Y) + Sqr(V.Z)) * 3.6;
end;

function LfsUIField(const Name: string; const Value: Double): string;
begin
  Result := Format(',"%s":%s', [Name, LfsJsNumber(Value)]);
end;

// Where a car is, how it lies and what moves it, as fields of onPhysics' and onAiInfo's data, a comma before each
function MotionFields(const Main: OutSimMain): string;
begin
  with Main do
    Result := LfsUIField('x', Pos.X / 65536) + LfsUIField('y', Pos.Y / 65536) + LfsUIField('z', Pos.Z / 65536) +
      LfsUIField('speed', SpeedOf(Vel)) + LfsUIField('heading', HeadingOf(Heading)) +
      LfsUIField('pitch', RadToDeg(Pitch)) + LfsUIField('roll', RadToDeg(Roll)) + JsonVector('velocity', Vel) +
      JsonVector('acceleration', Accel) + JsonVector('rotation', AngVel);
end;

// LFS's path of the track, null without one: its nodes by their numbers, the metres to the left of the middle above 0
// too
function LfsUITrackPath(Path: TLfsTrackPath): Variant;
var
  i: Integer;
  Nodes, Numbers: string;
begin
  if Path.Count = 0 then
    begin
      Result := LfsJsJson('null');
      exit;
    end;
  Nodes := '';
  for i := 0 to Path.Count - 1 do
    with Path.Nodes[i] do
      Nodes := Nodes + ',{' + Copy(LfsUIField('x', X) + LfsUIField('y', Y) + LfsUIField('z', Z) +
        LfsUIField('direction', LfsUIDirection(DirX, DirY)) + LfsUIField('roadLeft', -RoadLeft) +
        LfsUIField('roadRight', RoadRight) + LfsUIField('outerLeft', -OuterLeft) + LfsUIField('outerRight', OuterRight), 2,
        MaxInt) + '}';
  Numbers := '';
  for i := 0 to Path.LapCount - 1 do
    Numbers := Numbers + ',' + IntToStr(Path.LapNodes[i]);
  Result := LfsJsJson(TLfsUtf8('{"nodes":[' + Copy(Nodes, 2, MaxInt) + '],"lap":[' + Copy(Numbers, 2, MaxInt) + ']' +
    LfsUIField('length', Path.LapLength) + '}'));
end;

// Where X, Y is on the lap, null without one
function LfsUITrackPosition(Path: TLfsTrackPath; X, Y: Double): Variant;
var
  Place: TLfsTrackPlace;
begin
  if Path.Locate(X, Y, Place) then
    Result := LfsJsJson(TLfsUtf8(Format('{"node":%d', [Place.Node]) + LfsUIField('along', Place.Along) +
      LfsUIField('right', Place.Right) + LfsUIField('direction', LfsUIDirection(Place.DirX, Place.DirY)) + '}'))
  else
    Result := LfsJsJson('null');
end;

function LfsUIWheelFields(const Wheel: OutSimWheel): string;
begin
  with Wheel do
    Result := LfsUIField('suspension', SuspDeflect) + LfsUIField('steer', RadToDeg(Steer)) +
      LfsUIField('sideForce', XForce) + LfsUIField('driveForce', YForce) + LfsUIField('load', VerticalLoad) +
      LfsUIField('rotation', AngVel) + LfsUIField('lean', RadToDeg(LeanRelToRoad)) +
      LfsUIField('airTemperature', AirTemp) + LfsUIField('slip', SlipFraction / 255);
end;

// Data as onPhysics has it: the car it is of (PLID, 0 while that is not known) and the blocks LFS sent (OutSim Opts)
function LfsUIPhysics(const Data: TLfsOutSimData; PLID: Byte): Variant;
var
  Text: string;
  i: Integer;

  function Has(Bit: Word): boolean;
  begin
    Result := Data.Opts and Bit <> 0;
  end;

  procedure Add(const Name: string; const Value: Double);
  begin
    Text := Text + LfsUIField(Name, Value);
  end;

begin
  Text := Format('{"plid":%d,"time":%d', [PLID, Data.Time]);
  if Has(OSO_MAIN) then Text := Text + MotionFields(Data.Main);

  if Has(OSO_INPUTS) then
    with Data.Inputs do
      begin
        Add('throttle', Throttle);
        Add('brake', Brake);
        Add('clutch', Clutch);
        Add('handbrake', Handbrake);
        Add('steer', RadToDeg(InputSteer));
      end;
  if Has(OSO_DRIVE) then
    with Data.Drive do
      begin
        Add('gear', Gear - 1);
        Add('rpm', EngineAngVel * 30 / Pi);
        Add('maxTorque', MaxTorqueAtVel);
      end;
  if Has(OSO_DISTANCE) then
    begin
      Add('lapDistance', Data.Distance.CurrentLapDist);
      Add('trackDistance', Data.Distance.IndexedDistance);
    end;
  if Has(OSO_EXTRA_1) then Add('steerTorque', Data.Extra1.SteerTorque);
  if Has(OSO_WHEELS) then
    begin
      Text := Text + ',"wheels":[';
      for i := 0 to High(Data.Wheels) do
        with Data.Wheels[i] do
          begin
            if i > 0 then Text := Text + ',';
            Text := Text + '{"touching":' + LfsJsBools[Touching <> 0] + LfsUIWheelFields(Data.Wheels[i]);
            Add('slipRatio', SlipRatio);
            Add('slipAngle', RadToDeg(ArcTan(TanSlipAngle)));
            Text := Text + '}';
          end;
      Text := Text + ']';
    end;
  Result := LfsJsJson(TLfsUtf8(Text + '}'));
end;

// The bytes of a setup as text
function LfsUISetupText(const Setup: array of Byte): string;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to High(Setup) do
    Result := Result + LowerCase(IntToHex(Setup[i], 2));
end;

function LfsUIAiInfo(const Packet: IS_AII): TLfsUIValues;
begin
  SetLength(Result, 10);
  with Packet do
    begin
      Result[0] := PLID;
      Result[1] := Gear - 1;
      Result[2] := SpeedOf(OSData.Vel);
      Result[3] := RPM;
      Result[4] := OSData.Pos.X / 65536;
      Result[5] := OSData.Pos.Y / 65536;
      Result[6] := HeadingOf(OSData.Heading);
      Result[7] := LfsUIDirection(OSData.Vel.X, OSData.Vel.Y);
      Result[8] := LfsUIBitNames(ShowLights, LfsUILightNames);
      Result[9] := LfsJsJson(TLfsUtf8('{' + Copy(MotionFields(OSData), 2, MaxInt) + '}'));
    end;
end;

end.
