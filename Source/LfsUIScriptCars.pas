{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsUIScriptCars;

{$INCLUDE .\LfsDefines.inc}

// A script's functions about cars: what LFS told of them, AI cars driven, a car moved, the camera, the start lights.
// - An AI car the script drives or wants to be told of is LFS's driver's again at a race start, or when the script unloads.
// - Not one that another project drives: their inputs would mix. The camera and the lights are the project's that set them
//   last (TLfsUIShared).

interface

uses
  SysUtils, Classes, Variants, Math, InSim, LfsTypes, LfsClock, LfsUI, LfsJs, LfsUIScript, LfsUIScriptValues,
  LfsUIScriptRun;

type
  // How a value of an AI car's control is given: 0 to 1, -1 to 1, on or off, a number while held, one of Names, a gear
  // (-1 reverse, 0 neutral; none: the levers shift), none
  TLfsUIAiKind = (akPart, akSides, akSwitch, akHold, akNames, akGear, akAction);
  TLfsUIAiControl = record
    Name: string;
    Input: Byte; // CS_x
    Kind: TLfsUIAiKind;
    Names: string; // akNames: 'value=name', separated by commas
  end;

const
  // CS_GEAR's value that leaves the gears to the levers
  LfsAiSequential = 255;
  LfsUIAiControls: array[0..20] of TLfsUIAiControl = (
    (Name: 'steer'; Input: CS_MSX; Kind: akSides), (Name: 'throttle'; Input: CS_THROTTLE; Kind: akPart),
    (Name: 'brake'; Input: CS_BRAKE; Kind: akPart), (Name: 'clutch'; Input: CS_CLUTCH; Kind: akPart),
    (Name: 'handbrake'; Input: CS_HANDBRAKE; Kind: akPart), (Name: 'shiftUp'; Input: CS_CHUP; Kind: akHold),
    (Name: 'shiftDown'; Input: CS_CHDN; Kind: akHold), (Name: 'ignition'; Input: CS_IGNITION; Kind: akSwitch),
    (Name: 'extraLight'; Input: CS_EXTRALIGHT; Kind: akSwitch),
    (Name: 'gear'; Input: CS_GEAR; Kind: akGear),
    (Name: 'headlights'; Input: CS_HEADLIGHTS; Kind: akNames; Names: '1=off,2=side,3=low,4=high'),
    (Name: 'siren'; Input: CS_SIREN; Kind: akHold), (Name: 'horn'; Input: CS_HORN; Kind: akHold),
    (Name: 'flash'; Input: CS_FLASH; Kind: akHold),
    (Name: 'indicators'; Input: CS_INDICATORS; Kind: akNames; Names: '1=off,2=left,3=right,4=hazard'),
    (Name: 'pitSpeed'; Input: CS_PITSPEED; Kind: akSwitch),
    (Name: 'noTractionControl'; Input: CS_TCDISABLE; Kind: akSwitch),
    (Name: 'fogRear'; Input: CS_FOGREAR; Kind: akSwitch), (Name: 'fogFront'; Input: CS_FOGFRONT; Kind: akSwitch),
    (Name: 'reset'; Input: CS_RESET_INPUTS; Kind: akAction), (Name: 'stop'; Input: CS_STOP_CONTROL; Kind: akAction));

// The control of LfsUIAiControls named Name; an exception of Caller's without one
function LfsUIAiControlIndex(const Name, Caller: string): Integer;

type
  TLfsUIScriptCars = class(TLfsUIScriptPart)
  private
    FTaken: set of Byte; // the PLIDs of the AI cars the script drives or is told of, until the next race start
    FRefused: set of Byte; // ... of those another project drives, told once
    FIntervalSet: boolean; // the script set the car updates' interval: the game's own is sent back when it unloads
    function AiCar(PLID: Byte): boolean;
    procedure TakeAiCar(PLID: Byte; const Inputs: array of AIInputVal);
    procedure DriveAiCar(PLID: Byte; const Inputs: array of AIInputVal);
    procedure CarCamera(PLID: Byte = VIEW_ANOTHER; View: Byte = VIEW_ANOTHER);
  public
    Known: set of Byte; // the PLIDs the script was told of (onPlayerJoin), while they are in the race
    Cars: array[Byte] of IS_NPL; // of Known, as LFS told them last
    // What the script is told as it asks for a car (carDetails), null for one it does not know
    function Details(PLID: Byte): Variant;
    procedure Left(PLID: Byte);
    procedure RaceStarts;
    // The script has it from its driver
    function Takes(PLID: Byte): boolean;
    // LFS tells a reset for a car moved by a script too: whether it was that
    function WasMoved(PLID: Byte): boolean;
    procedure Control(PLID: Byte; const Args: array of Variant);
    procedure SetHelp(PLID: Byte; AutoGears, BrakeHelp, AutoClutch: boolean);
    procedure SetInfoInterval(PLID: Byte; const Ms: Double);
    procedure Move(PLID: Byte; const Args: array of Variant);
    procedure SetUpdateInterval(Ms: Integer);
    procedure View(PLID: Byte; const Args: array of Variant);
    procedure SetCamera(const Args: array of Variant);
    procedure SetLights(const Args: array of Variant);
    procedure Unloaded;
  end;

implementation

type
  TLfsAiInputs = array of AIInputVal;

// ms as IS_AIC's Time, hundredths of a second in a byte; 0 for none
function AiTime(Ms: Double): Byte;
begin
  if Ms <= 0 then Result := 0 else Result := EnsureRange(Round(Ms / 10), 1, 255);
end;

function AiInput(Input: Byte; Value: Word; Time: Byte): TLfsAiInputs;
begin
  SetLength(Result, 1);
  Result[0].Input := Input;
  Result[0].Value := Value;
  Result[0].Time := Time;
end;

function LfsUIAiControlIndex(const Name, Caller: string): Integer;
begin
  Result := 0;
  while (Result <= High(LfsUIAiControls)) and not SameText(LfsUIAiControls[Result].Name, Name) do Inc(Result);
  if Result > High(LfsUIAiControls) then raise ELfsUI.CreateFmt('%s: there is no control "%s"', [Caller, Name]);
end;

// Control with the value Given (by its kind) as LFS takes it, for Time
function AiControlInput(const Control: string; const Given: Variant; Time: Byte): AIInputVal;
var
  i: Integer;
  Choices: TStringList;
begin
  i := LfsUIAiControlIndex(Control, 'aiControl');
  Result.Time := Time;
  Result.Input := LfsUIAiControls[i].Input;
  Result.Value := 0;
  with LfsUIAiControls[i] do
    begin
      if VarIsNull(Given) and (Kind in [akPart, akSides, akSwitch, akNames]) then
        raise ELfsUI.CreateFmt('aiControl: "%s" needs a value', [Name]);
      case Kind of
        akPart: Result.Value := Round(EnsureRange(Double(Given), 0, 1) * 65535);
        akSides: Result.Value := 32768 + Round(EnsureRange(Double(Given), -1, 1) * 32767);
        akSwitch: if Boolean(Given) then Result.Value := 3 else Result.Value := 2;
        akGear:
          if VarIsNull(Given) then
            Result.Value := LfsAiSequential
          else
            Result.Value := EnsureRange(Round(Double(Given)) + 1, 0, LfsAiSequential - 1);
        akHold: if VarIsNull(Given) then Result.Value := 1 else Result.Value := Integer(Round(Double(Given)));
        akNames:
          begin
            Choices := TStringList.Create;
            try
              Choices.CommaText := Names;
              for i := 0 to Choices.Count - 1 do
                if SameText(Choices.ValueFromIndex[i], VarToStr(Given)) then Result.Value := StrToInt(Choices.Names[i]);
            finally
              Choices.Free;
            end;
            if Result.Value = 0 then
              raise ELfsUI.CreateFmt('aiControl: "%s" has no "%s"', [Name, VarToStr(Given)]);
          end;
      end;
    end;
end;

{ TLfsUIScriptCars }

function TLfsUIScriptCars.Details(PLID: Byte): Variant;
begin
  if PLID in Known then Result := LfsUICarDetails(Cars[PLID]) else Result := LfsJsJson('null');
end;

procedure TLfsUIScriptCars.Left(PLID: Byte);
begin
  Exclude(Known, PLID);
  Exclude(FTaken, PLID);
  Exclude(FRefused, PLID);
  FRun.Shared.LetGo(FRun, PLID);
end;

// Every AI car is its driver's again
procedure TLfsUIScriptCars.RaceStarts;
begin
  FTaken := [];
  FRefused := [];
  FRun.Shared.LetGo(FRun);
end;

function TLfsUIScriptCars.Takes(PLID: Byte): boolean;
begin
  Result := PLID in FTaken;
end;

function TLfsUIScriptCars.WasMoved(PLID: Byte): boolean;
const
  MovedTime = 2000; // ms in which LFS answers moveCar
begin
  Result := LfsClockTicks - FRun.Shared.MovedAt[PLID] < MovedTime;
end;

procedure TLfsUIScriptCars.SetHelp(PLID: Byte; AutoGears, BrakeHelp, AutoClutch: boolean);
begin
  if AiCar(PLID) then
    FRun.Game.Commands.DriveCar(PLID, CS_SET_HELP_FLAGS, Ord(AutoGears) * PIF_AUTOGEARS + Ord(BrakeHelp) * PIF_HELP_B +
      Ord(AutoClutch) * PIF_AUTOCLUTCH);
end;

procedure TLfsUIScriptCars.SetInfoInterval(PLID: Byte; const Ms: Double);
begin
  if AiCar(PLID) then TakeAiCar(PLID, AiInput(CS_REPEAT_AI_INFO, 0, AiTime(Ms)));
end;

// PLID is an AI car to control: false when it is not in the race (it may have just left), an exception for a driver's.
// False too for an LFS before IS_AIC, which has the same InSim version: it shows an error for each
function TLfsUIScriptCars.AiCar(PLID: Byte): boolean;
begin
  Result := PLID in Known;
  if Result and (Cars[PLID].PType and PTYPE_AI = 0) then
    raise ELfsUI.CreateFmt('Car %d has a driver: only AI cars can be controlled', [PLID]);
  if Result then Result := FRun.Has('0.7F5', 'control of AI cars', 'aiControl, aiHelp and setAiInfoInterval do');
end;

// Args: plid, the camera's name (none: the one there is). Nothing for a car not in the race
procedure TLfsUIScriptCars.View(PLID: Byte; const Args: array of Variant);
var
  View: Integer;
begin
  View := VIEW_ANOTHER;
  if not VarIsNull(LfsUIGivenArg(Args, 1)) then
    begin
      View := LfsNameIndex(VarToStr(Args[1]), LfsUIViewNames);
      if View < 0 then raise ELfsUI.CreateFmt('viewCar: there is no view "%s"', [VarToStr(Args[1])]);
    end;
  if not (PLID in Known) then exit;
  if FRun.Shared.FreeCamera then CarCamera(PLID, View) else FRun.Game.Commands.ViewCar(PLID, View);
end;

// Out of the free view, whichever script put it there, to the car there was unless another one is given
procedure TLfsUIScriptCars.CarCamera(PLID, View: Byte);
begin
  if FRun.Shared.FreeCamera and (FRun.Game <> nil) then FRun.Game.Commands.CarCamera(PLID, View);
  FRun.Shared.FreeCamera := false;
  FRun.Shared.CameraBy := nil;
end;

// Args: an object with x, y, z and, when they are to be others, heading, pitch (0) and fov (60); then ms (none: 0)
procedure TLfsUIScriptCars.SetCamera(const Args: array of Variant);
const
  Fields: array[0..5] of string = ('x', 'y', 'z', 'heading', 'pitch', 'fov');
  Needed = 3; // of them
  MaxPlace = 32767;
  MinFov = 10;
  MaxFov = 160;
var
  Values: TLfsJsValues;
  Camera: array[0..High(Fields)] of Double;
  i, Found: Integer;
  Ms: Double;
begin
  FillChar(Camera, SizeOf(Camera), 0);
  Camera[High(Fields)] := 60;
  Found := 0;
  Values := LfsJsOptions(Args[0], Fields, 'setCamera');
  for i := 0 to High(Fields) do
    if VarType(Values[i]) = varDouble then
      begin
        if i < Needed then Inc(Found);
        Camera[i] := Values[i];
      end
    else if not VarIsNull(Values[i]) then
      raise ELfsUI.CreateFmt('setCamera: %s is a number', [Fields[i]]);
  if Found < Needed then
    raise ELfsUI.Create('setCamera needs x, y and z: setCamera({ x, y, z, heading, pitch, fov }, ms)');
  for i := 0 to Needed - 1 do
    if Abs(Camera[i]) > MaxPlace then raise ELfsUI.CreateFmt('setCamera: %s is too far away', [Fields[i]]);
  if VarIsNull(LfsUIGivenArg(Args, 1)) then Ms := 0 else Ms := Args[1];
  FRun.Game.Commands.FreeCamera(Camera[0], Camera[1], Camera[2], Camera[3], Camera[4], EnsureRange(Camera[5], MinFov, MaxFov),
    Round(EnsureRange(Ms, 0, High(Word))));
  FRun.Shared.FreeCamera := true;
  FRun.Shared.CameraBy := FRun;
end;

// Args: 'main' or 'layout'; the bulbs on, an array of their names (its JSON) or one name, none for LFS's own switching;
// the number of a layout's lights (none: every one)
procedure TLfsUIScriptCars.SetLights(const Args: array of Variant);
var
  Kind, i, Bulb, ID: Integer;
  Data, Action: Byte;
  Text: string;
  Names: TStringList;
begin
  Kind := LfsNameIndex(VarToStr(Args[0]), LfsUILightKinds);
  if Kind < 0 then
    raise ELfsUI.CreateFmt('setLights: there are no lights "%s", only main and layout', [VarToStr(Args[0])]);
  Data := 0;
  Action := OCO_LIGHTS_UNSET;
  if not VarIsNull(LfsUIGivenArg(Args, 1)) then
    begin
      Action := OCO_LIGHTS_SET;
      Text := VarToStr(Args[1]);
      if Copy(Text, 1, 1) = '[' then Text := Copy(Text, 2, Length(Text) - 2);
      Names := TStringList.Create;
      try
        Names.CommaText := Text;
        for i := 0 to Names.Count - 1 do
          begin
            Bulb := LfsNameIndex(Names[i], LfsUIBulbs[Kind]);
            if (Bulb < 0) or (Names[i] = '') then
              raise ELfsUI.CreateFmt('setLights: %s lights have no bulb "%s"', [LfsUILightKinds[Kind], Names[i]]);
            Data := Data or (1 shl Bulb);
          end;
      finally
        Names.Free;
      end;
    end;
  if VarIsNull(LfsUIGivenArg(Args, 2)) then ID := 255 else ID := Args[2];
  if (ID <> 255) and ((ID < 0) or (ID > LfsUILayoutLights)) then
    raise ELfsUI.CreateFmt('setLights: a layout''s lights are numbered 0 to %d', [LfsUILayoutLights]);
  if Kind = 0 then
    FRun.Game.Commands.SetLights(Action, OCO_INDEX_MAIN, 255, Data)
  else
    // The three kinds of them there are
    for i := AXO_START_LIGHTS1 to AXO_START_LIGHTS3 do
      FRun.Game.Commands.SetLights(Action, i, ID, Data);
  FRun.Shared.LightsBy := FRun;
end;

// Args: plid, x, y, heading, repair (none: false). Nothing for a car not in the race
procedure TLfsUIScriptCars.Move(PLID: Byte; const Args: array of Variant);
var
  X, Y, Heading: Double;
  Repair: boolean;
begin
  LfsUIPlaceArgs(Args, 'moveCar', X, Y, Heading);
  Repair := not VarIsNull(LfsUIGivenArg(Args, 4)) and Boolean(Args[4]);
  if not (PLID in Known) then exit;
  FRun.Shared.MovedAt[PLID] := LfsClockTicks;
  FRun.Game.Commands.MoveCar(PLID, X, Y, Heading, Repair);
end;

// An AI car the script drives or wants to be told of: LFS's driver has it back at a race start, or when the script
// unloads
procedure TLfsUIScriptCars.TakeAiCar(PLID: Byte; const Inputs: array of AIInputVal);
begin
  Include(FTaken, PLID);
  FRun.Game.Commands.DriveCar(PLID, Inputs);
end;

// Not one that another project drives: their inputs would mix. That is told once
procedure TLfsUIScriptCars.DriveAiCar(PLID: Byte; const Inputs: array of AIInputVal);
var
  Driver: TLfsUIScriptRun;
  i: Integer;
begin
  Driver := FRun.Shared.AiDrivers[PLID];
  if Assigned(Driver) and (Driver <> FRun) then
    begin
      if not (PLID in FRefused) then
        FRun.Log(Format('%s drives car %d: aiControl does nothing for it', [Driver.Title, PLID]), true);
      Include(FRefused, PLID);
      exit;
    end;
  FRun.Shared.AiDrivers[PLID] := FRun;
  TakeAiCar(PLID, Inputs);
  for i := 0 to High(Inputs) do
    if Inputs[i].Input = CS_STOP_CONTROL then FRun.Shared.LetGo(FRun, PLID);
end;

// The AI cars the script drove: no more told of, and stopped by their drivers. They would drive on as they were left.
// One that another project drives or is told of goes on so. The camera and the lights are LFS's again. While the program
// disconnects LFS still takes it
procedure TLfsUIScriptCars.Unloaded;
var
  PLID: Integer;
  Inputs: array[0..1] of AIInputVal;
begin
  FillChar(Inputs, SizeOf(Inputs), 0);
  Inputs[0].Input := CS_REPEAT_AI_INFO;
  Inputs[1].Input := CS_STOP_CONTROL;
  for PLID := 0 to 255 do
    if (PLID in FTaken) and (FRun.Game <> nil) then
      if not FRun.Shared.OthersHave(FRun, PLID) then
        FRun.Game.Commands.DriveCar(PLID, Inputs)
      else if FRun.Shared.AiDrivers[PLID] = FRun then
        FRun.Game.Commands.DriveCar(PLID, CS_STOP_CONTROL);
  RaceStarts;
  if FRun.Shared.CameraBy = FRun then CarCamera;
  if FRun.Shared.LightsBy = FRun then
    begin
      if FRun.Game <> nil then FRun.Game.Commands.SetLights(OCO_LIGHTS_RESET);
      FRun.Shared.LightsBy := nil;
    end;
  if FIntervalSet and FRun.Active then FRun.Game.SendNLI(0);
  FIntervalSet := false;
end;

// Args: plid, then a control's name, its value and for how many ms (none: until it is given again); or an object with
// several controls (its JSON) and the ms of them all, which go out together. One that is wrong: nothing is sent
procedure TLfsUIScriptCars.Control(PLID: Byte; const Args: array of Variant);

  function TimeArg(i: Integer): Byte;
  begin
    if VarIsNull(LfsUIGivenArg(Args, i)) then Result := 0 else Result := AiTime(Args[i]);
  end;

var
  Names: TStringList;
  Values: TLfsJsValues;
  Inputs: TLfsAiInputs;
  i: Integer;
begin
  Names := TStringList.Create;
  try
    if Copy(VarToStr(Args[1]), 1, 1) = '{' then
      begin
        Values := LfsJsFields(Args[1], Names);
        if Names.Count > AIC_MAX_INPUTS then
          raise ELfsUI.CreateFmt('aiControl: %d controls at once, not %d', [AIC_MAX_INPUTS, Names.Count]);
        SetLength(Inputs, Names.Count);
        for i := 0 to High(Inputs) do
          Inputs[i] := AiControlInput(Names[i], Values[i], TimeArg(2));
      end
    else
      begin
        SetLength(Inputs, 1);
        Inputs[0] := AiControlInput(VarToStr(Args[1]), LfsUIGivenArg(Args, 2), TimeArg(3));
      end;
  finally
    Names.Free;
  end;
  if (Length(Inputs) > 0) and AiCar(PLID) then DriveAiCar(PLID, Inputs);
end;

// The car updates (IS_MCI, onCarUpdate) every Ms ms, as LFS takes it: a multiple of 10 from 10 to
// 8000; 0 or less: the game's own interval (its UpdateRate) again. How often LFS then sends them to
// the whole program is the runner's to settle (TLfsUIProjectRunner.SetInterval).
procedure TLfsUIScriptCars.SetUpdateInterval(Ms: Integer);
begin
  if (FRun.Game = nil) or not FRun.Active then exit;
  if Ms <= 0 then
    begin
      FRun.Game.SendNLI(0);
      FIntervalSet := false;
      FRun.Log('Car updates at the program''s own interval');
      exit;
    end;
  Ms := Round(Ms / 10) * 10;
  if Ms < 10 then Ms := 10;
  if Ms > 8000 then Ms := 8000;
  FRun.Game.SendNLI(Ms);
  FIntervalSet := true;
  FRun.Log(Format('Car updates every %d ms', [Ms]));
end;

end.
