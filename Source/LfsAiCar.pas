{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsAiCar;

{$INCLUDE .\LfsDefines.inc}

// A car of the LFS Emulator that a program drives with LFS's AI controls (IS_AIC): a flat road, two axles with tyres
// that slide past their grip, an engine with gears. It is to find out whether a script's driving works at all (it steers
// the right way, slows down for a bend, does not spin): its numbers are those of a road car like the XF GTI, not LFS's.
// - Positions in metres, speeds in m/s, angles in radians, anticlockwise from north as LFS has them.
// - Forces are taken as accelerations: the mass counts for nothing else here.

interface

uses
  Windows, SysUtils, Math, InSim;

const
  // The XF GTI, in m/s and m/s2, which the emulator's own drivers have too
  LfsXfgTopSpeed = 57;
  LfsXfgTraction = 4.2; // the most it accelerates with
  LfsXfgPower = 52; // W/kg at the wheels, gear changes counted in
  LfsXfgDrag = 0.00022;
  LfsXfgRolling = 0.15;

type
  TLfsAiCar = class
  private
    FTime: Double; // ms it has driven
    FValue: array[Byte] of Word; // of each input (CS_x)
    FUntil: array[Byte] of Double; // FTime it goes back to its rest, 0: not by itself
    FHelps: Word; // PIF_x
    FGear: Integer; // -1 reverse, 0 neutral
    FWheel: Double; // the front wheels' angle, to the right
    FStopping: boolean; // the car is its driver's again, who stops it
    FForward, FRight: Double; // speeds along the car and across it
    FTurn: Double; // rad/s, clockwise
    FAccForward, FAccRight: Double;
    procedure Rest;
    procedure Shift(Gears: Integer);
    function Part(Input: Byte): Double;
    function Rpm: Double;
    function MostPull: Double;
    procedure Drive(Seconds, Grip: Double);
  public
    X, Y, Heading: Double;
    // Driving there already, in the gear for its speed; Helps: the PIF_x LFS was given for it last
    constructor Create(X, Y, Heading, Speed: Double; Helps: Word);
    // An input of LFS's; the special ones too (help flags, reset, stop)
    procedure Take(const Input: AIInputVal);
    // Puts it elsewhere, standing; its inputs stay as they are
    procedure Place(X, Y, Heading: Double);
    // Another car hits it: its speed along X and Y changes by so much
    procedure Push(AlongX, AlongY: Double);
    // Drives on; Grip: of its tyres on what it is on, in m/s2
    procedure Step(Seconds, Grip: Double);
    function Speed: Double;
    // The way it moves; its heading while it stands
    function Direction: Double;
    // How fast its heading changes, rad/s, anticlockwise
    function Turning: Double;
    // Its wheel and pedals as somebody holds them who goes on as it does, Acceleration in m/s2, Turning as Turning tells it
    procedure Follow(Acceleration, Turning: Double);
    // What its driver does, as LFS tells it when it touches another car
    procedure TellControls(var Car: CarContact);
    // What LFS tells of it
    function Info(PLID: Byte): IS_AII;
  end;

implementation

const
  Front = 1.05; // metres from the centre of mass to the axles
  Rear = 1.35;
  Inertia = 1.6; // m2: its resistance to turning
  Lock = 0.6; // the wheels' angle at full lock
  SteerRate = 2.4; // rad/s the wheels turn with
  TyreStiffness = 10; // of the tyres' curve
  TyreShape = 1.4;
  LeastSide = 0.15; // of the grip across that locked or spinning wheels keep
  Kinematic = 3; // m/s below which the tyres do not slide
  FrontBrakes = 0.6;
  MostBraking = 10; // the brakes' own force, more than the tyres have
  EngineBraking = 0.6;
  StopBraking = 0.5; // of the brakes, by the driver who stops it
  Substep = 0.005; // s
  Idle = 900;
  Redline = 8000;
  ShiftUpAt = 7500;
  ShiftDownAt = 3200;
  Gears = 5;
  // m/s at the redline: reverse, neutral, 1 to 5
  GearSpeeds: array[-1..Gears] of Double = (10, 1, 13, 22, 32, 43, 60);

constructor TLfsAiCar.Create(X, Y, Heading, Speed: Double; Helps: Word);
begin
  inherited Create;
  Self.X := X;
  Self.Y := Y;
  Self.Heading := Heading;
  FForward := Speed;
  FHelps := Helps;
  FGear := 1;
  while (FGear < Gears) and (Rpm > ShiftUpAt) do
    Inc(FGear);
  Rest;
end;

procedure TLfsAiCar.Rest;
begin
  FillChar(FValue, SizeOf(FValue), 0);
  FillChar(FUntil, SizeOf(FUntil), 0);
  FValue[CS_MSX] := 32768;
end;

procedure TLfsAiCar.Shift(Gears: Integer);
begin
  FGear := EnsureRange(FGear + Gears, Low(GearSpeeds), High(GearSpeeds));
end;

// A gear chosen stays until another one is; the levers shift once each time they are held
procedure TLfsAiCar.Take(const Input: AIInputVal);
var
  Held: boolean;
begin
  case Input.Input of
    CS_SET_HELP_FLAGS: FHelps := Input.Value;
    CS_RESET_INPUTS: Rest;
    CS_STOP_CONTROL:
      begin
        Rest;
        FStopping := true;
      end;
    CS_MSX..CS_LOOK:
      begin
        FStopping := false;
        Held := FValue[Input.Input] <> 0;
        FValue[Input.Input] := Input.Value;
        if Input.Time = 0 then FUntil[Input.Input] := 0 else FUntil[Input.Input] := FTime + Input.Time * 10;
        case Input.Input of
          CS_GEAR: if Input.Value <= Gears + 1 then FGear := Input.Value - 1;
          CS_CHUP: if (Input.Value <> 0) and not Held then Shift(1);
          CS_CHDN: if (Input.Value <> 0) and not Held then Shift(-1);
        end;
      end;
  end;
end;

procedure TLfsAiCar.Place(X, Y, Heading: Double);
begin
  Self.X := X;
  Self.Y := Y;
  Self.Heading := Heading;
  FForward := 0;
  FRight := 0;
  FTurn := 0;
  FAccForward := 0;
  FAccRight := 0;
end;

// A pedal's part, 0 to 1
function TLfsAiCar.Part(Input: Byte): Double;
begin
  Result := FValue[Input] / 65535;
end;

function TLfsAiCar.Rpm: Double;
begin
  Result := Max(Idle, Abs(FForward) / GearSpeeds[FGear] * Redline);
end;

// The m/s2 the engine has for it now, in its gear
function TLfsAiCar.MostPull: Double;
begin
  Result := Min(LfsXfgTraction * GearSpeeds[1] / Max(GearSpeeds[1], GearSpeeds[FGear]), LfsXfgPower / Max(1, Abs(FForward)));
end;

procedure TLfsAiCar.Push(AlongX, AlongY: Double);
begin
  FForward := FForward - Sin(Heading) * AlongX + Cos(Heading) * AlongY;
  FRight := FRight + Cos(Heading) * AlongX + Sin(Heading) * AlongY;
end;

function TLfsAiCar.Speed: Double;
begin
  Result := Hypot(FForward, FRight);
end;

function TLfsAiCar.Direction: Double;
begin
  Result := Heading;
  if Speed > 0.1 then Result := Heading - ArcTan2(FRight, FForward);
end;

function TLfsAiCar.Turning: Double;
begin
  Result := -FTurn;
end;

procedure TLfsAiCar.Step(Seconds, Grip: Double);
var
  i, Count: Integer;
begin
  for i := 0 to High(FUntil) do
    if (FUntil[i] > 0) and (FTime >= FUntil[i]) then
      begin
        FUntil[i] := 0;
        FValue[i] := Ord(i = CS_MSX) * 32768;
      end;
  if (FHelps and PIF_AUTOGEARS <> 0) and (FGear >= 0) then
    if (FGear = 0) and (Part(CS_THROTTLE) > 0) or (FGear > 0) and (FGear < Gears) and (Rpm > ShiftUpAt) then
      Shift(1)
    else if (FGear > 1) and (Rpm < ShiftDownAt) then
      Shift(-1);
  Count := Max(1, Round(Seconds / Substep));
  for i := 1 to Count do
    Drive(Seconds / Count, Grip);
  FTime := FTime + Seconds * 1000;
end;

// The force across of an axle whose tyres have Grip and roll at Angle to their way, while Along of it is used
function Across(Grip, Angle, Along: Double): Double;
begin
  Result := -Sqrt(Max(Sqr(Grip) - Sqr(Along), Sqr(Grip * LeastSide))) * Sin(TyreShape * ArcTan(TyreStiffness * Angle));
end;

procedure TLfsAiCar.Drive(Seconds, Grip: Double);
var
  FrontGrip, RearGrip, Pull, Brake, HandBrake, Clutch, Wanted: Double;
  FrontAlong, RearAlong, FrontAcross, RearAcross, Slowing, Along: Double;
begin
  // The load on each axle is that of the car standing
  FrontGrip := Grip * Rear / (Front + Rear);
  RearGrip := Grip * Front / (Front + Rear);
  Wanted := Lock * EnsureRange((FValue[CS_MSX] - 32768) / 32767, -1, 1);
  if FStopping then Wanted := 0;
  FWheel := FWheel + EnsureRange(Wanted - FWheel, -SteerRate * Seconds, SteerRate * Seconds);

  if FHelps and PIF_AUTOCLUTCH <> 0 then Clutch := 0 else Clutch := Part(CS_CLUTCH);
  Pull := 0;
  Slowing := LfsXfgRolling + LfsXfgDrag * Sqr(FForward);
  if FGear <> 0 then
    begin
      if Rpm < Redline then
        Pull := Part(CS_THROTTLE) * (1 - Clutch) * Sign(FGear) * MostPull;
      Slowing := Slowing + EngineBraking * (1 - Part(CS_THROTTLE)) * (1 - Clutch);
    end;
  Brake := Part(CS_BRAKE) * MostBraking;
  HandBrake := Part(CS_HANDBRAKE) * MostBraking;
  if FStopping then Brake := StopBraking * MostBraking;

  // Along: the engine drives the front wheels; what slows it down stops it at most
  FrontAlong := EnsureRange(Pull, -FrontGrip, FrontGrip);
  RearAlong := Min(Brake * (1 - FrontBrakes) + HandBrake, RearGrip);
  Slowing := Slowing + Min(Brake * FrontBrakes, FrontGrip) + RearAlong;
  Along := FrontAlong - Sign(FForward) * Min(Slowing, Abs(FForward) / Seconds + Max(0, FrontAlong * Sign(FForward)));
  if (FForward = 0) and (Abs(FrontAlong) <= Slowing) then Along := 0;

  if Abs(FForward) < Kinematic then
    begin
      // It rolls where its wheels point
      FTurn := FForward * Tan(FWheel) / (Front + Rear);
      FAccRight := FForward * FTurn;
      FRight := FTurn * Rear;
    end
  else
    begin
      FrontAcross := Across(FrontGrip, ArcTan2(FRight + Front * FTurn, Abs(FForward)) - FWheel * Sign(FForward),
        Abs(FrontAlong) + Min(Brake * FrontBrakes, FrontGrip));
      RearAcross := Across(RearGrip, ArcTan2(FRight - Rear * FTurn, Abs(FForward)), RearAlong);
      Along := Along - FrontAcross * Sin(FWheel);
      FAccRight := FrontAcross * Cos(FWheel) + RearAcross;
      FRight := FRight + (FAccRight - FForward * FTurn) * Seconds;
      Along := Along + FRight * FTurn;
      FTurn := FTurn + (Front * FrontAcross * Cos(FWheel) - Rear * RearAcross) / Inertia * Seconds;
    end;
  FAccForward := Along;
  FForward := FForward + Along * Seconds;

  Heading := Heading - FTurn * Seconds;
  X := X + (-Sin(Heading) * FForward + Cos(Heading) * FRight) * Seconds;
  Y := Y + (Cos(Heading) * FForward + Sin(Heading) * FRight) * Seconds;
end;

procedure TLfsAiCar.Follow(Acceleration, Turning: Double);
var
  Pull: Double;
begin
  FAccForward := Acceleration;
  FAccRight := -FForward * Turning;
  FTurn := -Turning;
  FWheel := EnsureRange(ArcTan2((Front + Rear) * FTurn, Max(1, FForward)), -Lock, Lock);
  Pull := 0; // one that stands needs none
  if (Acceleration > 0) or (FForward > 0.1) then Pull := Acceleration + LfsXfgRolling + LfsXfgDrag * Sqr(FForward);
  FValue[CS_THROTTLE] := Round(65535 * EnsureRange(Pull / MostPull, 0, 1));
  FValue[CS_BRAKE] := Round(65535 * EnsureRange(-Pull / MostBraking, 0, 1));
end;

procedure TLfsAiCar.TellControls(var Car: CarContact);

  // Two parts of 1 in a byte, the first one in its high half
  function Both(High, Low: Double): Byte;
  begin
    Result := Round(15 * High) shl 4 or Round(15 * Low);
  end;

  function Whole(Value: Double): AnsiChar;
  begin
    Result := AnsiChar(ShortInt(EnsureRange(Round(Value), -127, 127)));
  end;

begin
  Car.Steer := Whole(RadToDeg(FWheel));
  Car.ThrBrk := Both(Part(CS_THROTTLE), Part(CS_BRAKE));
  Car.CluHan := Both(Part(CS_CLUTCH), Part(CS_HANDBRAKE));
  Car.GearSp := (FGear and 15) shl 4; // reverse, -1, is 15
  Car.AccelF := Whole(FAccForward);
  Car.AccelR := Whole(FAccRight);
end;

function TLfsAiCar.Info(PLID: Byte): IS_AII;

  // A vector along the car and across it as one of the world
  procedure Put(out V: Vector; Along, ToRight: Double);
  begin
    V.X := -Sin(Heading) * Along + Cos(Heading) * ToRight;
    V.Y := Cos(Heading) * Along + Sin(Heading) * ToRight;
    V.Z := 0;
  end;

begin
  FillChar(Result, SizeOf(Result), 0);
  Result.PLID := PLID;
  Result.Gear := FGear + 1;
  Result.RPM := Rpm;
  Result.Flags := AIFLAGS_IGNITION;
  Result.ShowLights := Ord(Rpm > ShiftUpAt) shl DL_SHIFT or Ord(FValue[CS_HANDBRAKE] > 0) shl DL_HANDBRAKE;
  with Result.OSData do
    begin
      Pos.X := Round(X * 65536);
      Pos.Y := Round(Y * 65536);
      Put(Vel, FForward, FRight);
      Put(Accel, FAccForward, FAccRight);
      AngVel.Z := Turning;
    end;
  Result.OSData.Heading := Heading;
end;

end.
