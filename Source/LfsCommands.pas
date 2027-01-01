{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsCommands;

{$INCLUDE .\LfsDefines.inc}

// TLfsCommands: what a program can have LFS do, each as a method that makes its packet. A game has one (TLfsBaseGame.Commands).
// LFS's buttons are TLfsUI's.

interface

uses
  Math, InSim, LfsTypes;

const
  LfsPlaceMax = 2047; // metres from the middle of the map ObjectInfo's X and Y reach

type
  // Sends a packet, its size and type filled in; the bytes sent
  TLfsSendPacket = function(const PacketType: byte; var packet; PacketLen: Integer): Integer of object;

  TLfsCommands = class
  private
    FSend: TLfsSendPacket;
    procedure SendCamera(var packet: IS_CPP; Free: boolean);
  public
    constructor Create(Send: TLfsSendPacket);
    // A request without a value (TINY_x), and one with (SMALL_x). LFS's answer has the ReqI
    procedure Tiny(SubT: byte; ReqI: byte = 1);
    procedure Small(SubT: byte; ReqI: byte = 1; UVal: Cardinal = 0);
    // A line as typed in LFS: one of its commands (/...), or for the chat
    procedure Line(const Text: string);
    // A message on this computer's screen, and one to a connection (255: all) or, IsPLID, to a car's driver
    procedure Message(const Text: string; Sound: byte = SND_SILENT);
    procedure Tell(ID: byte; const Text: string; Sound: byte = SND_SILENT; IsPLID: boolean = false);
    // Views the car of PLID with the camera InGameCam (VIEW_FOLLOW .. VIEW_CUSTOM;
    // VIEW_ANOTHER, the default: the camera stays as it is)
    procedure ViewCar(PLID: byte; InGameCam: byte = VIEW_ANOTHER);
    // The free camera (LFS's Shift+U, its buttons hidden) at X, Y, Z in metres, Heading in degrees as a car's, Pitch
    // above 0 upwards; there in Ms, 0 at once. Only CarCamera leaves it, ViewCar does not
    procedure FreeCamera(X, Y, Z, Heading, Pitch, FOV: Double; Ms: Word = 0);
    procedure CarCamera(PLID: Byte = VIEW_ANOTHER; InGameCam: Byte = VIEW_ANOTHER);
    // An input of a local AI car (CS_x): its Value, for Time hundredths of a second (0: until changed)
    procedure DriveCar(PLID, Input: Byte; Value: Word = 0; Time: Byte = 0); overload;
    // Several of them in one packet, AIC_MAX_INPUTS at most: they take effect together
    procedure DriveCar(PLID: Byte; const Inputs: array of AIInputVal); overload;
    // The start lights: Action OCO_LIGHTS_SET with the bulbs of Data, OCO_LIGHTS_UNSET (LFS's again) or, for all of
    // them, OCO_LIGHTS_RESET. Index: OCO_INDEX_MAIN or the AXO_START_LIGHTS1 to 3 of a layout, ID theirs (255: every
    // one). LFS wants one of these with OCO_LIGHTS_RESET too ("unknown index")
    procedure SetLights(Action: Byte; Index: Byte = OCO_INDEX_MAIN; ID: Byte = 255; Data: Byte = 0);
    // The answer to a join request (IS_NPL with NumP 0, with AF_ISF_REQ_JOIN). LFS lets a car in without one after 3 s
    procedure AnswerJoin(UCID: Byte; Allow: boolean);
    // Puts a car of the race at X, Y (metres, LfsPlaceMax from the middle at most) on the highest ground there,
    // standing, Heading in degrees, 0 = north, anticlockwise; Repair: without its damage
    procedure MoveCar(PLID: Byte; X, Y, Heading: Double; Repair: boolean = false);
    // Objects of the layout put or taken away (Action: PMO_ADD_OBJECTS, PMO_DEL_OBJECTS). LFS takes one away for the
    // bytes it was put with. It does so in single player and for the host of a server and its admins
    procedure PlaceObjects(Action: Byte; const Objects: array of ObjectInfo; ReqI: Byte = 0);
  end;

// An object at X, Y (metres, LfsPlaceMax from the middle at most) on the highest ground there, Heading in degrees, 0 =
// north, anticlockwise; and back
function LfsObjectAt(X, Y, Heading: Double): ObjectInfo;
procedure LfsObjectPlace(const Info: ObjectInfo; out X, Y, Heading: Double);

// The line or message of a packet a program sends (IS_MST, IS_MSX, IS_MSL, IS_MTC), without colours, '' for any other
// packet. UCID: the connection it is for (255: all), -1 when the packet names none
function LfsSentText(const Packet; out UCID: Integer): string;

implementation

function LfsSentText(const Packet; out UCID: Integer): string;
var
  Bytes: TLfsBuffer absolute Packet;
  Start: Integer;
begin
  UCID := -1;
  Start := 4;
  Result := '';
  case Bytes[1] of
    ISP_MST, ISP_MSX, ISP_MSL: ;
    ISP_MTC:
      begin
        Start := 8;
        UCID := Bytes[4];
      end;
  else
    exit;
  end;
  Result := LfsColorless(LfsFromBytes(AnsiString(PAnsiChar(@Bytes[Start]))));
end;

function LfsObjectAt(X, Y, Heading: Double): ObjectInfo;
const
  HighestGround = 240; // Zbyte: LFS looks for the ground from there down
begin
  FillChar(Result, SizeOf(Result), 0);
  Result.X := Round(EnsureRange(X, -LfsPlaceMax, LfsPlaceMax) * 16);
  Result.Y := Round(EnsureRange(Y, -LfsPlaceMax, LfsPlaceMax) * 16);
  Result.Zbyte := HighestGround;
  // An object's heading is half a turn off
  Result.Heading := LfsDegreesHeading(Heading + 180, 256);
end;

procedure LfsObjectPlace(const Info: ObjectInfo; out X, Y, Heading: Double);
begin
  X := Info.X / 16;
  Y := Info.Y / 16;
  Heading := Info.Heading * 360 / 256 + 180;
  if Heading >= 360 then Heading := Heading - 360;
end;

{ TLfsCommands }

constructor TLfsCommands.Create(Send: TLfsSendPacket);
begin
  inherited Create;
  FSend := Send;
end;

procedure TLfsCommands.Tiny(SubT, ReqI: byte);
var
  p: IS_TINY;
begin
  FillChar(p, SizeOf(p), #0);
  p.ReqI := ReqI;
  p.SubT := SubT;
  FSend(ISP_TINY, p, SizeOf(p));
end;

procedure TLfsCommands.Small(SubT, ReqI: byte; UVal: Cardinal);
var
  p: IS_SMALL;
begin
  FillChar(p, SizeOf(p), #0);
  p.ReqI := ReqI;
  p.SubT := SubT;
  p.UVal := UVal;
  FSend(ISP_SMALL, p, SizeOf(p));
end;

procedure TLfsCommands.Line(const Text: string);
var
  p: IS_MST;
begin
  FillChar(p, SizeOf(p), #0);
  LfsSetStr(p.Msg, Text);
  FSend(ISP_MST, p, SizeOf(p));
end;

procedure TLfsCommands.Message(const Text: string; Sound: byte);
var
  p: IS_MSL;
begin
  FillChar(p, SizeOf(p), #0);
  p.Sound := Sound;
  LfsSetStr(p.Msg, Text);
  FSend(ISP_MSL, p, SizeOf(p));
end;

procedure TLfsCommands.Tell(ID: byte; const Text: string; Sound: byte; IsPLID: boolean);
var
  p: IS_MTC;
begin
  FillChar(p, SizeOf(p), #0);
  if IsPLID then p.PLID := ID else p.UCID := ID;
  p.Sound := Sound;
  LfsSetStr(p.Msg, Text);
  FSend(ISP_MTC, p, SizeOf(p));
end;

procedure TLfsCommands.ViewCar(PLID, InGameCam: byte);
var
  p: IS_SCC;
begin
  FillChar(p, SizeOf(p), #0);
  p.ViewPLID := PLID;
  p.InGameCam := InGameCam;
  FSend(ISP_SCC, p, SizeOf(p));
end;

// Free: in LFS's free view, without the buttons it has there
procedure TLfsCommands.SendCamera(var packet: IS_CPP; Free: boolean);
var
  State: IS_SFP;
begin
  FillChar(State, SizeOf(State), #0);
  State.Flag := ISS_SHIFTU_NO_OPT;
  State.OffOn := Ord(Free);
  FSend(ISP_SFP, State, SizeOf(State));
  packet.Flags := Ord(Free) * ISS_SHIFTU;
  FSend(ISP_CPP, packet, SizeOf(packet));
end;

procedure TLfsCommands.FreeCamera(X, Y, Z, Heading, Pitch, FOV: Double; Ms: Word);
var
  p: IS_CPP;
begin
  FillChar(p, SizeOf(p), #0);
  p.Pos.X := Round(X * 65536);
  p.Pos.Y := Round(Y * 65536);
  p.Pos.Z := Round(Z * 65536);
  // LFS's camera looks half a turn away from its heading, and down with a pitch above 0
  p.H := LfsDegreesHeading(Heading + 180);
  p.P := LfsDegreesHeading(-Pitch);
  p.ViewPLID := VIEW_ANOTHER;
  p.InGameCam := VIEW_ANOTHER;
  p.FOV := FOV;
  p.Time := Ms;
  SendCamera(p, true);
end;

procedure TLfsCommands.CarCamera(PLID, InGameCam: Byte);
var
  p: IS_CPP;
begin
  FillChar(p, SizeOf(p), #0);
  p.ViewPLID := PLID;
  p.InGameCam := InGameCam;
  SendCamera(p, false);
end;

procedure TLfsCommands.DriveCar(PLID, Input: Byte; Value: Word; Time: Byte);
var
  One: array[0..0] of AIInputVal;
begin
  One[0].Input := Input;
  One[0].Time := Time;
  One[0].Value := Value;
  DriveCar(PLID, One);
end;

procedure TLfsCommands.DriveCar(PLID: Byte; const Inputs: array of AIInputVal);
var
  p: IS_AIC;
  i, Count: Integer;
begin
  FillChar(p, SizeOf(p), #0);
  p.PLID := PLID;
  Count := Min(Length(Inputs), AIC_MAX_INPUTS);
  for i := 0 to Count - 1 do
    p.Inputs[i] := Inputs[i];
  FSend(ISP_AIC, p, SizeOf(p) - (AIC_MAX_INPUTS - Count) * SizeOf(AIInputVal));
end;

procedure TLfsCommands.SetLights(Action, Index, ID, Data: Byte);
var
  p: IS_OCO;
begin
  FillChar(p, SizeOf(p), #0);
  p.OCOAction := Action;
  p.Index := Index;
  p.Identifier := ID;
  p.Data := Data;
  FSend(ISP_OCO, p, SizeOf(p));
end;

procedure TLfsCommands.AnswerJoin(UCID: Byte; Allow: boolean);
var
  p: IS_JRR;
begin
  FillChar(p, SizeOf(p), #0);
  p.UCID := UCID;
  if Allow then p.JRRAction := JRR_SPAWN else p.JRRAction := JRR_REJECT;
  FSend(ISP_JRR, p, SizeOf(p));
end;

procedure TLfsCommands.MoveCar(PLID: Byte; X, Y, Heading: Double; Repair: boolean);
var
  p: IS_JRR;
begin
  FillChar(p, SizeOf(p), #0);
  p.PLID := PLID;
  if Repair then p.JRRAction := JRR_RESET else p.JRRAction := JRR_RESET_NO_REPAIR;
  p.StartPos := LfsObjectAt(X, Y, Heading);
  p.StartPos.Flags := OBJECT_POSITION;
  FSend(ISP_JRR, p, SizeOf(p));
end;

// With a ReqI they are the answer to a request for all: its last packet says so, and there is one without objects too
procedure TLfsCommands.PlaceObjects(Action: Byte; const Objects: array of ObjectInfo; ReqI: Byte);
var
  p: IS_AXM;
  i: Integer;
begin
  FillChar(p, SizeOf(p), #0);
  p.PMOAction := Action;
  p.ReqI := ReqI;
  for i := 0 to High(Objects) do
    begin
      p.Info[p.NumO] := Objects[i];
      Inc(p.NumO);
      if (p.NumO < AXM_MAX_OBJECTS) and (i < High(Objects)) then continue;
      if (ReqI <> 0) and (i = High(Objects)) then p.PMOFlags := PMO_FILE_END;
      FSend(ISP_AXM, p, SizeOf(p) - (AXM_MAX_OBJECTS - p.NumO) * SizeOf(ObjectInfo));
      p.NumO := 0;
    end;
  if (ReqI = 0) or (High(Objects) >= 0) then exit;
  p.PMOFlags := PMO_FILE_END;
  FSend(ISP_AXM, p, SizeOf(p) - AXM_MAX_OBJECTS * SizeOf(ObjectInfo));
end;

end.
