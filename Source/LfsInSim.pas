unit LfsInSim;

{$INCLUDE .\LfsDefines.inc}

interface

uses
  Windows, Controls, Classes, Sysutils, Messages, ExtCtrls, WinSock, Math, IniFiles,
  InSim, LfsTypes, LfsClock, LfsSocket, LfsConfig;

const
  LFS_INSIM_PORT = 29999; // Port of a new TLfsInSim

type
  // Time between the car packets (NLP, MCI) LFS sends: LfsInSimUpdateRateMs
  TLfsInSimUpdateRate = (urRealtime, urNormal, urLow);

const
  LfsPlaceMax = 2047; // metres from the middle of the map ObjectInfo's X and Y reach
  // Milliseconds of each update rate (LFS takes 10 - 8000 in steps of 10)
  LfsInSimUpdateRateMs: array[TLfsInSimUpdateRate] of Word = (10, 30, 100);

type
  TLfsInSimConnectEvent = procedure(Sender: TObject; VER: IS_VER) of object;
  TLfsInSimPacketEvent = procedure(Sender: TObject; const PacketType: byte; const packet) of object;
  TLfsInSimConsoleEvent = procedure(Sender: TObject; const Text: string; const Chat: boolean) of object;

  TLfsInSimISIFlag = (
    AF_ISF_RES_0,
    AF_ISF_RES_1,
    AF_ISF_LOCAL, // bit  2: guest or single player
    AF_ISF_MSO_COLS, // bit  3: keep colours in MSO text
    AF_ISF_NLP, // bit  4: receive NLP packets
    AF_ISF_MCI, // bit  5: receive MCI packets
    AF_ISF_CON, // bit  6: receive CON packets
    AF_ISF_OBH, // bit  7: receive OBH packets
    AF_ISF_HLV, // bit  8: receive HLV packets
    AF_ISF_AXM_LOAD, // bit  9: receive AXM when loading a layout
    AF_ISF_AXM_EDIT, // bit 10: receive AXM when changing objects
    AF_ISF_REQ_JOIN, // bit 11: process join requests
    AF_ISF_SET // bit 12: receive SET packets (setups sent by players)
    );
  TLfsInSimISIFlags = set of TLfsInSimISIFlag;

  TLfsInSim = class;

  // LFS's button IDs from First to Last, each given to a button of an InSim as it is first shown. It keeps it after it
  // was deleted, until there is no other left for a new one. Several InSims can share them (IDs)
  TLfsButtonIDs = class
  private
    FFirst, FLast: Byte;
    FUsers: array[0..CLICKID_MAX] of TLfsInSim; // nil: free
    FOwn: array[0..CLICKID_MAX] of Byte; // the button's ID in the program
    FShownTo: array[0..CLICKID_MAX] of set of Byte; // the connections that have it on their screen (255: all)
    FNext: Byte; // the first one looked at when a deleted button's is taken
    function UnusedID: Integer;
  public
    constructor Create(First: Byte = 0; Last: Byte = CLICKID_MAX);
    // LFS's ID of the button ClickID of User, shown to the connection UCID; -1 when all are on a screen
    function Take(User: TLfsInSim; ClickID, UCID: Byte): Integer;
    // The buttons with LFS's IDs from First to Last are gone from the screen of UCID (255: from every one)
    procedure Gone(First, Last, UCID: Byte);
    // All of User's are free again
    procedure Release(User: TLfsInSim);
    // The InSim that has LFS's ID, nil for none, and which button of it that is
    function UserOf(ID: Integer; out ClickID: Byte): TLfsInSim;
  end;

  TLfsInSimSubscriber = class(TComponent)
  private
    FInSim: TLfsInSim;
  protected
    procedure ProcessPacket(const packet); virtual; abstract;
    procedure Update; virtual;
    // The InSim finished a batch of packets
    procedure BatchDone; virtual;
    // What it needs of LFS beside the InSim's Flags, asked for as the InSim connects
    function NeededFlags: TLfsInSimISIFlags; virtual;
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    procedure SetInSim(const Value: TLfsInSim); virtual;
  public
    destructor Destroy; override;
  published
    property InSim: TLfsInSim read FInSim write SetInSim;
  end;

  TLfsInSim = class(TLfsSocket)
  protected
    procedure Activate; override;
    function ApplyLfsConfig(const Config: TLfsConfig): boolean; override;
    procedure Deactivate; override;
    procedure ProcessPacket(const packet); override;
    procedure BatchDone; override;
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    procedure DefineProperties(Filer: TFiler); override;
    procedure Loaded; override;
  private
    FSubscribers: TList;
    FOuts: TList;
    FStreamedOuts: TStringList; // OutSim / OutGauge of an older form file, linked in Loaded
    FOnPacket: TLfsInSimPacketEvent;
    FOnConnect: TLfsInSimConnectEvent;
    FOnDisconnect: TLfsEvent;
    FAdminPassword: AnsiString;
    FIName: string;
    FFlags: TLfsInSimISIFlags;
    FAskedFlags: TLfsInSimISIFlags;
    FButtonIDs: string;
    FIDs: TLfsButtonIDs; // nil: LFS sees the program's own
    FOwnIDs: TLfsButtonIDs; // of FButtonIDs
    FIDsShort: boolean; // told that there are too few
    FPrefix: AnsiChar;
    FOnConsole: TLfsInSimConsoleEvent;
    FUpdateRate: TLfsInSimUpdateRate;
    FNodeLapInterval: Word; // ms between the car packets asked for last
    FObjectsDone: Double; // LfsClockTime at which LFS has worked off the objects sent (IS_AXM)
    FConfigFile: string;
    FServer: string;
    FServerSection: string; // of ConfigFile, as written there; '' before one is chosen
    FDataName: string;
    FOwn: TLfsInSim; // the settings the program gave, before ConfigFile was read; nil before
    FOldTold: boolean;
    FLfsFolder: string;
    function GetHost: boolean;
    procedure SetHost(const Value: boolean);
    procedure SetServer(const Value: string);
    function HasSection: boolean;
    procedure SetByText(const PropName, Value: string);
    procedure CopySettings(Source: TLfsInSim);
    procedure CopyOwn(Source: TLfsInSim);
    procedure SetButtonIDs(const Value: string);
    procedure SetIDs(const Value: TLfsButtonIDs);
    function SendButton(var Button: IS_BTN; Len: Integer): Integer;
    function SendDelete(const Buttons: IS_BFN): Integer;
    procedure ButtonUsed(const packet);
    function OldSized(const packet): boolean;
    procedure Widen(const packet);
    procedure SendCPP(var packet: IS_CPP; Free: boolean);
    procedure ActivateOuts(Value: boolean);
    procedure ReadStreamedOut(Reader: TReader);
    procedure SetUpdateRate(const Value: TLfsInSimUpdateRate);
    procedure NotifySubscribers(Batch: boolean);
    procedure ProcessPacketEvents(const packet);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Console(Text: string); overload;
    procedure Console(const Fmt: string; const Args: array of const); overload;
    procedure Command(Text: string);
    function Send(const PacketType: byte; var packet; PacketLen: Integer): Integer; overload;
    // Hands a packet to OnPacket and the subscribers as if LFS had sent it
    procedure Deliver(const PacketType: byte; var packet; PacketLen: Integer);
    // The header of a packet: its size, in the units of the InSim version, and its type
    procedure SetHeader(const PacketType: byte; var packet; PacketLen: Integer);
    procedure SendSmall(SubT: byte; ReqI: byte; UVal: Cardinal = 0);
    procedure SendTiny(SubT: byte; ReqI: byte);
    procedure SendMTC(ID: byte; const Message: string; IsUCID: boolean = true); overload;
    procedure SendMTC(const Message: string); overload;
    // Views the car of PLID with the camera InGameCam (VIEW_FOLLOW .. VIEW_CUSTOM;
    // VIEW_ANOTHER, the default: the camera stays as it is)
    procedure SendSCC(PLID: byte; InGameCam: byte = VIEW_ANOTHER);
    // The free camera (LFS's Shift+U, its buttons hidden) at X, Y, Z in metres, Heading in degrees as a car's, Pitch
    // above 0 upwards; there in Ms, 0 at once. Only SendCarCamera leaves it, SendSCC does not
    procedure SendFreeCamera(X, Y, Z, Heading, Pitch, FOV: Double; Ms: Word = 0);
    procedure SendCarCamera(PLID: Byte = VIEW_ANOTHER; InGameCam: Byte = VIEW_ANOTHER);
    // An input of a local AI car (CS_x): its Value, for Time hundredths of a second (0: until changed)
    procedure SendAIC(PLID, Input: Byte; Value: Word = 0; Time: Byte = 0); overload;
    // Several of them in one packet, AIC_MAX_INPUTS at most: they take effect together
    procedure SendAIC(PLID: Byte; const Inputs: array of AIInputVal); overload;
    // The start lights: Action OCO_LIGHTS_SET with the bulbs of Data, OCO_LIGHTS_UNSET (LFS's again) or, for all of
    // them, OCO_LIGHTS_RESET. Index: OCO_INDEX_MAIN or the AXO_START_LIGHTS1 to 3 of a layout, ID theirs (255: every
    // one). LFS wants one of these with OCO_LIGHTS_RESET too ("unknown index")
    procedure SendLights(Action: Byte; Index: Byte = OCO_INDEX_MAIN; ID: Byte = 255; Data: Byte = 0);
    // The answer to a join request (IS_NPL with NumP 0, with AF_ISF_REQ_JOIN). LFS lets a car in without one after 3 s
    procedure SendJoinAnswer(UCID: Byte; Allow: boolean);
    // Puts a car of the race at X, Y (metres, LfsPlaceMax from the middle at most) on the highest ground there,
    // standing, Heading in degrees, 0 = north, anticlockwise; Repair: without its damage
    procedure SendMoveCar(PLID: Byte; X, Y, Heading: Double; Repair: boolean = false);
    // Objects of the layout put or taken away (Action: PMO_ADD_OBJECTS, PMO_DEL_OBJECTS). LFS takes one away for the
    // bytes it was put with. It does so in single player and for the host of a server and its admins
    procedure SendObjects(Action: Byte; const Objects: array of ObjectInfo);
    // SMALL_NLI: Value ms between the car packets, 0 = those of UpdateRate. Asked for again at every race start
    procedure SendNLI(Value: Integer = 0);
    // ConfigFile with its folder (beside the program when it names none), '' when there is none
    function ConfigFileName: string;
    // ConfigFile set to a file that is there, from the current folder, and Server to its first one: an exception without
    // the file. '' leaves both as they are, the result is false
    function UseConfigFile(const FileName: string): boolean;
    // Without an Address
    function FromLfs: boolean; override;
    // The names of the servers in ConfigFile, its sections [Server <name>], added to Names, the sections to Sections. A
    // file without one has this computer's
    procedure GetServers(Names: TStrings; Sections: TStrings = nil);
    // The one of them to connect to, '' the first one, as without a choice: an exception for a name that is not there.
    // Changing it disconnects
    property Server: string read FServer write SetServer;
    // Server set to one chosen earlier, to the first one when it is gone
    procedure RestoreServer(const Name: string);
    // The key of a settings file under which a program keeps its choice of Server: Key, with the path of a ConfigFile
    // that names its folder (UseConfigFile) behind it, so that each file has its own
    function KeptServerKey(const Key: string): string;
    // The name under which programs keep apart what belongs to the Server (LfsUIDataFolder): Server's, '' before there is
    // one (no ConfigFile)
    property DataName: string read FDataName write FDataName;
    // The servers of ConfigFile named Old get the names at the same places of New: '' in Old is a new one, without keys
    // at the end, '' in New takes one out. Others stay. An exception for a name that does not fit (LfsServerNameFits) or
    // is there twice. Server is to be set again
    procedure ChangeServers(Old, New: TStrings);
    // The settings the program gave, before ConfigFile was read
    procedure UseOwnSettings;
    // The Server's settings now, as before connecting: the keys of its section, for the others what the program gave
    procedure ReadConfigFile; override;
    // A key of the Server's section written, '' takes it away; an exception when the file has the section no more
    procedure WriteConfigKey(const Key, Value: string);
    // The settings of another one, not its connection
    procedure Assign(Source: TPersistent); override;
    // LFS's folder on this computer, with a trailing backslash, wherever the LFS connected to is: LfsFolder, else that of
    // the LFS running now, else of the one installed (neither looked for in a designer); '' when there is none
    function FindLfsFolder: string;
    // Without an Address, as ConfigFile sets it, and no LFS running: the LFS.exe to start (LfsStart) before activating,
    // that of LfsFolder, else the one installed. '' when there is none, or nothing to start
    function LfsToStart: string;
    // Looks, without waiting, for the LFS that activating would connect to, and tells Told; no error when there is none
    procedure LookForLfs(Told: TLfsReachedEvent);
    property Subscribers: TList read FSubscribers;
    // The button IDs LFS sees, shared with other InSims (ButtonIDs makes one of its own); nil: the program's own
    property IDs: TLfsButtonIDs read FIDs write SetIDs;
    // What LFS was asked for as the InSim connected last: Flags and its subscribers' NeededFlags
    property AskedFlags: TLfsInSimISIFlags read FAskedFlags;
    // The OutSim and OutGauge (TLfsOut) linked to it by their InSim: activated and deactivated
    // with it
    property Outs: TList read FOuts;
  published
    property AdminPassword: AnsiString read FAdminPassword write FAdminPassword;
    // The computer LFS runs on. '': this one, on the InSim port the LFS running there opened, whatever Port is
    property Address;
    property Port default LFS_INSIM_PORT;
    property IName: string read FIName write FIName;
    property Flags: TLfsInSimISIFlags read FFlags write FFlags;
    // A host control program (Flags without AF_ISF_LOCAL): it reaches every connection of the server LFS hosts, not
    // only this computer's
    property Host: boolean read GetHost write SetHost stored false;
    // The button IDs LFS sees, '120-239': the local programs on one LFS share its 240, and the same ID is the same
    // button. The program keeps its own numbers, each gets one of these as it is first shown. '': its own. Set it
    // before connecting; ConfigFile has it not, as programs side by side share that
    property ButtonIDs: string read FButtonIDs write SetButtonIDs;
    // A character LFS keeps for this program, sent on connecting (IS_ISI): a line typed in LFS
    // starting with it is hidden from the others and comes as IS_MSO, UserType MSO_PREFIX
    // (#0: none)
    property Prefix: AnsiChar read FPrefix write FPrefix default #0;
    property Version;
    // Sent to LFS on connecting and, while connected, when it changes
    property UpdateRate: TLfsInSimUpdateRate read FUpdateRate write SetUpdateRate default urNormal;
    // The folder LFS is installed in, for the files read from it (a track's path, data\smx\<track>.pth, when the track
    // comes up). Empty: that of the LFS running on this computer, else of the one installed (FindLfsFolder)
    property LfsFolder: string read FLfsFolder write FLfsFolder;
    // An ini file (a name without a folder: beside the program) read each time it activates; programs naming the same
    // file share it. It has a section [Server <name>] for each server with all its settings (LfsServerKeys); those of
    // the Server are applied. A key names a property of this list and gives its value as a form file writes it
    // (Port=29999, Host=True, UpdateRate=urLow, Flags=[AF_ISF_MCI], Prefix=!); one that is left out has the value the
    // program gave. '': not used
    property ConfigFile: string read FConfigFile write FConfigFile;
    property Active;
    property OnConnect: TLfsInSimConnectEvent read FOnConnect write FOnConnect;
    property OnDisconnect: TLfsEvent read FOnDisconnect write FOnDisconnect;
    property OnPacket: TLfsInSimPacketEvent read FOnPacket write FOnPacket;
    property OnConsole: TLfsInSimConsoleEvent read FOnConsole write FOnConsole;
  end;

const
  // What ConfigFile can have for each server; Host after Flags, of which it is one
  LfsServerKeys: array[0..9] of string = ('Address', 'Port', 'AdminPassword', 'IName', 'Flags', 'Host', 'Prefix',
    'Version', 'UpdateRate', 'LfsFolder');
  // The languages of LFS (LFS_ENGLISH ...) by their usual codes
  LfsLanguages: array[0..LFS_NUM_LANG - 1] of string = ('en', 'de', 'pt', 'fr', 'fi', 'no', 'nl', 'ca', 'tr', 'es', 'it',
    'da', 'cs', 'ru', 'et', 'sr', 'el', 'pl', 'hr', 'hu', 'pt', 'sv', 'sk', 'gl', 'sl', 'be', 'lv', 'lt', 'zh-TW',
    'zh-CN', 'ja', 'ko', 'bg', 'es', 'uk', 'id', 'ro');

// The code of a Language; '' for one that LFS had not when this was written
function LfsLanguageCode(Language: Byte): string;
// The Language of a code, -1 for none
function LfsLanguageOf(const Code: string): Integer;

// An object at X, Y (metres, LfsPlaceMax from the middle at most) on the highest ground there, Heading in degrees, 0 =
// north, anticlockwise; and back
function LfsObjectAt(X, Y, Heading: Double): ObjectInfo;
procedure LfsObjectPlace(const Info: ObjectInfo; out X, Y, Heading: Double);
// A server of ConfigFile can have the name: one a folder can have too (DataName), without what ends a section's name
function LfsServerNameFits(const Name: string): boolean;

implementation

uses
  TypInfo, LfsOut, LfsOutSim, LfsOutGauge;

{ TLfsInSim }

constructor TLfsInSim.Create(AOwner: TComponent);
begin
  inherited;
  FSubscribers := TList.Create;
  FOuts := TList.Create;
  FProtocol := spTcp;
  FPort := LFS_INSIM_PORT;
  FIName := 'InSim';
  FFlags := [];
  FAdminPassword := '';
  FUpdateRate := urNormal;
end;

procedure TLfsInSim.SetHeader(const PacketType: byte; var packet; PacketLen: Integer);
begin
  TLfsBuffer(packet)[0] := PacketLen div FSizeFactor;
  TLfsBuffer(packet)[1] := PacketType;
end;

function TLfsInSim.Send(const PacketType: byte; var packet; PacketLen: Integer): Integer;
const
  ObjectsTime = 50; // ms allowed for a packet of objects to be worked off
begin
  SetHeader(PacketType, packet, PacketLen);
  if PacketType = ISP_AXM then FObjectsDone := Max(FObjectsDone, LfsClockTime) + ObjectsTime;
  if Assigned(FIDs) and (PacketType = ISP_BTN) then
    result := SendButton(IS_BTN(packet), PacketLen)
  else if Assigned(FIDs) and (PacketType = ISP_BFN) and (IS_BFN(packet).SubT in [BFN_DEL_BTN, BFN_CLEAR]) then
    result := SendDelete(IS_BFN(packet))
  else
    result := inherited Send(packet, PacketLen);
end;

{ TLfsButtonIDs }

constructor TLfsButtonIDs.Create(First, Last: Byte);
begin
  inherited Create;
  FFirst := First;
  FLast := Last;
end;

function TLfsButtonIDs.Take(User: TLfsInSim; ClickID, UCID: Byte): Integer;
var
  i: Integer;
begin
  Result := -1;
  for i := FFirst to FLast do
    if (FUsers[i] = User) and (FOwn[i] = ClickID) then Result := i;
  if Result < 0 then Result := UnusedID;
  if Result < 0 then exit;
  FUsers[Result] := User;
  FOwn[Result] := ClickID;
  Include(FShownTo[Result], UCID);
end;

// One nobody has, else one of a deleted button: another one each time, so that a click on its way finds the button
function TLfsButtonIDs.UnusedID: Integer;
var
  i, Count: Integer;
begin
  Count := FLast - FFirst + 1;
  Result := FFirst;
  while (Result <= FLast) and (FUsers[Result] <> nil) do
    Inc(Result);
  if Result <= FLast then exit;
  for i := FNext to FNext + Count - 1 do
    begin
      Result := FFirst + i mod Count;
      if FShownTo[Result] <> [] then continue;
      FNext := (i + 1) mod Count;
      exit;
    end;
  Result := -1;
end;

procedure TLfsButtonIDs.Gone(First, Last, UCID: Byte);
var
  i: Integer;
begin
  for i := First to Last do
    if UCID = 255 then FShownTo[i] := [] else Exclude(FShownTo[i], UCID);
end;

procedure TLfsButtonIDs.Release(User: TLfsInSim);
var
  i: Integer;
begin
  for i := 0 to CLICKID_MAX do
    if FUsers[i] = User then
      begin
        FUsers[i] := nil;
        FShownTo[i] := [];
      end;
end;

function TLfsButtonIDs.UserOf(ID: Integer; out ClickID: Byte): TLfsInSim;
begin
  Result := nil;
  if (ID < 0) or (ID > CLICKID_MAX) then exit;
  Result := FUsers[ID];
  ClickID := FOwn[ID];
end;

{ TLfsInSim: IDs }

procedure TLfsInSim.SetIDs(const Value: TLfsButtonIDs);
begin
  if Assigned(FIDs) then FIDs.Release(Self);
  FIDs := Value;
  FIDsShort := false;
end;

procedure TLfsInSim.SetButtonIDs(const Value: string);
var
  First, Last: Integer;
begin
  First := 0;
  Last := 0;
  if Value <> '' then
    begin
      First := StrToIntDef(Trim(Copy(Value, 1, Pos('-', Value) - 1)), -1);
      Last := StrToIntDef(Trim(Copy(Value, Pos('-', Value) + 1, MaxInt)), -1);
      if (First < 0) or (Last < First) or (Last > CLICKID_MAX) then
        raise Exception.CreateFmt('Button IDs are given as 120-239, from 0 to %d, not "%s"', [CLICKID_MAX, Value]);
    end;
  FButtonIDs := Value;
  IDs := nil;
  FreeAndNil(FOwnIDs);
  if Value = '' then exit;
  FOwnIDs := TLfsButtonIDs.Create(First, Last);
  IDs := FOwnIDs;
end;

function TLfsInSim.SendButton(var Button: IS_BTN; Len: Integer): Integer;
var
  Own: Byte;
  ID: Integer;
begin
  Result := 0;
  Own := Button.ClickID;
  if Own > CLICKID_MAX then exit;
  ID := FIDs.Take(Self, Own, Button.UCID);
  if ID < 0 then
    begin
      // Told once
      if not FIDsShort then
        Error(Format('[ERROR] The button IDs %d-%d are too few: some buttons are not shown',
          [FIDs.FFirst, FIDs.FLast]));
      FIDsShort := true;
      exit;
    end;
  Button.ClickID := ID;
  Result := inherited Send(Button, Len);
  Button.ClickID := Own;
end;

// The buttons from ClickID to ClickMax that LFS has (BFN_CLEAR: all of this InSim's), a packet for those in a row there
function TLfsInSim.SendDelete(const Buttons: IS_BFN): Integer;
var
  Part: IS_BFN;
  i, First, Last: Integer;
  Own: Byte;
  InRow, Wanted: boolean;
begin
  Result := 0;
  First := Buttons.ClickID;
  Last := Max(Buttons.ClickID, Buttons.ClickMax);
  if Buttons.SubT = BFN_CLEAR then
    begin
      First := 0;
      Last := CLICKID_MAX;
    end;
  Part := Buttons;
  Part.SubT := BFN_DEL_BTN;
  InRow := false;
  for i := 0 to CLICKID_MAX + 1 do
    begin
      Wanted := (FIDs.UserOf(i, Own) = Self) and (Own >= First) and (Own <= Last);
      if Wanted and not InRow then Part.ClickID := i;
      if InRow and not Wanted then
        begin
          Part.ClickMax := i - 1;
          FIDs.Gone(Part.ClickID, Part.ClickMax, Part.UCID);
          Result := Result + inherited Send(Part, SizeOf(Part));
        end;
      InRow := Wanted;
    end;
end;

// A click or a text typed (IS_BTC, IS_BTT: ClickID at the same place), with the program's own number
procedure TLfsInSim.ButtonUsed(const packet);
var
  Own: IS_BTT;
  ClickID: Byte;
begin
  FillChar(Own, SizeOf(Own), 0);
  Move(packet, Own, Min(PacketLength(packet), SizeOf(Own)));
  if FIDs.UserOf(Own.ClickID, ClickID) <> Self then exit;
  Own.ClickID := ClickID;
  ProcessPacketEvents(Own);
end;

procedure TLfsInSim.Deliver(const PacketType: byte; var packet; PacketLen: Integer);
begin
  SetHeader(PacketType, packet, PacketLen);
  ProcessPacketEvents(packet);
end;

procedure TLfsInSim.SendNLI(Value: Integer);
begin
  FNodeLapInterval := iif(Value = 0, LfsInSimUpdateRateMs[FUpdateRate], Value);
  SendSmall(SMALL_NLI, 1, FNodeLapInterval);
end;

// LFS 0.7 (InSim 9): IS_CON, IS_OBH and IS_HLV with 4 bytes less
function TLfsInSim.OldSized(const packet): boolean;
begin
  case TLfsBuffer(packet)[1] of
    ISP_CON: Result := PacketLength(packet) < SizeOf(IS_CON);
    ISP_OBH: Result := PacketLength(packet) < SizeOf(IS_OBH);
    ISP_HLV: Result := PacketLength(packet) < SizeOf(IS_HLV);
  else
    Result := false;
  end;
end;

// One of those as InSim 10 has it: their Time is a word of hundredths at byte 6, not ms in 4 bytes at 8, where the rest
// follows already
procedure TLfsInSim.Widen(const packet);
const
  Time = 6;
  Rest = 8;
var
  Old: TLfsBuffer absolute packet;
  Wide: IS_CON; // the longest of them
  Len: Integer;
begin
  Len := Min(PacketLength(packet), SizeOf(Wide) - 4);
  FillChar(Wide, SizeOf(Wide), 0);
  Move(Old, Wide, Time);
  Wide.Time := (Old[Time] + Old[Time + 1] shl 8) * 10;
  Move(Old[Rest], PAnsiChar(@Wide)[Rest + 4], Len - Rest);
  SetHeader(Old[1], Wide, Len + 4);
  ProcessPacketEvents(Wide);
end;

procedure TLfsInSim.ProcessPacket(const packet);
begin
  if OldSized(packet) then
    begin
      Widen(packet);
      exit;
    end;
  if Assigned(FIDs) and (TLfsBuffer(packet)[1] in [ISP_BTC, ISP_BTT]) then
    begin
      ButtonUsed(packet);
      exit;
    end;
  case TLfsBuffer(packet)[1] of
    ISP_TINY:
      if IS_TINY(packet).SubT = TINY_NONE then // keep alive
        SendTiny(TINY_NONE, 0);
    ISP_VER:
      begin
        if Assigned(FOnConnect) then
          FOnConnect(self, IS_VER(packet));
        SendNLI;
      end;
    // An interval asked for in LFS's race setup screen was seen to bring no car packets in the race after it.
    // ReqI: an answer to a request, not a start
    ISP_RST:
      if IS_RST(packet).ReqI = 0 then
        SendNLI(FNodeLapInterval);
    // A connection that left, on a host's server: LFS uses its number again
    ISP_CNL:
      if Assigned(FIDs) and Host then FIDs.Gone(0, CLICKID_MAX, IS_CNL(packet).UCID);
    ISP_MSO:
      if Assigned(FOnConsole) then
        FOnConsole(self, LfsStr(IS_MSO(packet).Msg), IS_MSO(packet).UserType = MSO_USER);
  end;
  ProcessPacketEvents(packet);
end;

procedure TLfsInSim.ProcessPacketEvents(const packet);
var
  i: Integer;
begin
  if Assigned(FOnPacket) then
    FOnPacket(self, TLfsBuffer(packet)[1], packet);
  for i := 0 to FSubscribers.Count - 1 do
    TLfsInSimSubscriber(FSubscribers[i]).ProcessPacket(packet);
end;

procedure TLfsInSim.Console(Text: string);
var
  packet: IS_MSL;
begin
  FillChar(packet, SizeOf(packet), #0);
  LfsSetStr(packet.Msg, Text);
  Send(ISP_MSL, packet, SizeOf(packet));
end;

procedure TLfsInSim.Console(const Fmt: string; const Args: array of const);
begin
  Console(Format(Fmt, Args));
end;

procedure TLfsInSim.Command(Text: string);
var
  packet: IS_MST;
begin
  FillChar(packet, SizeOf(packet), #0);
  LfsSetStr(packet.Msg, Text);
  Send(ISP_MST, packet, SizeOf(packet));
end;

procedure TLfsInSim.SetUpdateRate(const Value: TLfsInSimUpdateRate);
begin
  if FUpdateRate = Value then exit;
  FUpdateRate := Value;
  if Active then SendNLI;
end;

procedure TLfsInSim.SendTiny(SubT: byte; ReqI: byte);
var
  p: IS_TINY;
begin
  FillChar(p, SizeOf(p), #0);
  p.ReqI := ReqI;
  p.SubT := SubT;
  Send(ISP_TINY, p, SizeOf(p));
end;

procedure TLfsInSim.SendSmall(SubT: byte; ReqI: byte; UVal: Cardinal = 0);
var
  p: IS_SMALL;
begin
  FillChar(p, SizeOf(p), #0);
  p.ReqI := ReqI;
  p.SubT := SubT;
  p.UVal := UVal;
  Send(ISP_SMALL, p, SizeOf(p));
end;

procedure TLfsInSim.SendMTC(ID: byte; const Message: string; IsUCID: boolean);
var
  p: IS_MTC;
begin
  FillChar(p, SizeOf(p), #0);
  if IsUCID then
    p.UCID := ID
  else
    p.PLID := ID;
  LfsSetStr(p.Msg, Message);
  Send(ISP_MTC, p, SizeOf(p));
end;

procedure TLfsInSim.SendMTC(const Message: string);
begin
  SendMTC(255, Message, true);
end;

// Subscribers' Update (activated, deactivated) or BatchDone (after a batch of packets)
procedure TLfsInSim.NotifySubscribers(Batch: boolean);
var
  i: Integer;
begin
  for i := 0 to FSubscribers.Count - 1 do
    if Batch then
      TLfsInSimSubscriber(FSubscribers[i]).BatchDone
    else
      TLfsInSimSubscriber(FSubscribers[i]).Update;
end;

procedure TLfsInSim.BatchDone;
begin
  NotifySubscribers(true);
end;

procedure TLfsInSim.SendAIC(PLID, Input: Byte; Value: Word; Time: Byte);
var
  One: array[0..0] of AIInputVal;
begin
  One[0].Input := Input;
  One[0].Time := Time;
  One[0].Value := Value;
  SendAIC(PLID, One);
end;

procedure TLfsInSim.SendAIC(PLID: Byte; const Inputs: array of AIInputVal);
var
  p: IS_AIC;
  i, Count: Integer;
begin
  FillChar(p, SizeOf(p), #0);
  p.PLID := PLID;
  Count := Min(Length(Inputs), AIC_MAX_INPUTS);
  for i := 0 to Count - 1 do
    p.Inputs[i] := Inputs[i];
  Send(ISP_AIC, p, SizeOf(p) - (AIC_MAX_INPUTS - Count) * SizeOf(AIInputVal));
end;

procedure TLfsInSim.SendSCC(PLID: byte; InGameCam: byte);
var
  p: IS_SCC;
begin
  FillChar(p, SizeOf(p), #0);
  p.ViewPLID := PLID;
  p.InGameCam := InGameCam;
  Send(ISP_SCC, p, SizeOf(p));
end;

// Free: in LFS's free view, without the buttons it has there
procedure TLfsInSim.SendCPP(var packet: IS_CPP; Free: boolean);
var
  State: IS_SFP;
begin
  FillChar(State, SizeOf(State), #0);
  State.Flag := ISS_SHIFTU_NO_OPT;
  State.OffOn := Ord(Free);
  Send(ISP_SFP, State, SizeOf(State));
  packet.Flags := Ord(Free) * ISS_SHIFTU;
  Send(ISP_CPP, packet, SizeOf(packet));
end;

procedure TLfsInSim.SendFreeCamera(X, Y, Z, Heading, Pitch, FOV: Double; Ms: Word);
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
  SendCPP(p, true);
end;

procedure TLfsInSim.SendCarCamera(PLID, InGameCam: Byte);
var
  p: IS_CPP;
begin
  FillChar(p, SizeOf(p), #0);
  p.ViewPLID := PLID;
  p.InGameCam := InGameCam;
  SendCPP(p, false);
end;

procedure TLfsInSim.SendLights(Action, Index, ID, Data: Byte);
var
  p: IS_OCO;
begin
  FillChar(p, SizeOf(p), #0);
  p.OCOAction := Action;
  p.Index := Index;
  p.Identifier := ID;
  p.Data := Data;
  Send(ISP_OCO, p, SizeOf(p));
end;

procedure TLfsInSim.SendJoinAnswer(UCID: Byte; Allow: boolean);
var
  p: IS_JRR;
begin
  FillChar(p, SizeOf(p), #0);
  p.UCID := UCID;
  if Allow then p.JRRAction := JRR_SPAWN else p.JRRAction := JRR_REJECT;
  Send(ISP_JRR, p, SizeOf(p));
end;

procedure TLfsInSim.SendObjects(Action: Byte; const Objects: array of ObjectInfo);
var
  p: IS_AXM;
  i: Integer;
begin
  FillChar(p, SizeOf(p), #0);
  p.PMOAction := Action;
  for i := 0 to High(Objects) do
    begin
      p.Info[p.NumO] := Objects[i];
      Inc(p.NumO);
      if (p.NumO < AXM_MAX_OBJECTS) and (i < High(Objects)) then continue;
      Send(ISP_AXM, p, SizeOf(p) - (AXM_MAX_OBJECTS - p.NumO) * SizeOf(ObjectInfo));
      p.NumO := 0;
    end;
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

procedure TLfsInSim.SendMoveCar(PLID: Byte; X, Y, Heading: Double; Repair: boolean);
var
  p: IS_JRR;
begin
  FillChar(p, SizeOf(p), #0);
  p.PLID := PLID;
  if Repair then p.JRRAction := JRR_RESET else p.JRRAction := JRR_RESET_NO_REPAIR;
  p.StartPos := LfsObjectAt(X, Y, Heading);
  p.StartPos.Flags := OBJECT_POSITION;
  Send(ISP_JRR, p, SizeOf(p));
end;

function LfsLanguageCode(Language: Byte): string;
begin
  if Language <= High(LfsLanguages) then Result := LfsLanguages[Language] else Result := '';
end;

function LfsLanguageOf(const Code: string): Integer;
begin
  Result := 0;
  while (Result <= High(LfsLanguages)) and not SameText(LfsLanguages[Result], Code) do
    Inc(Result);
  if Result > High(LfsLanguages) then Result := -1;
end;

function TLfsInSim.FromLfs: boolean;
begin
  Result := FAddress = '';
end;

// The InSim port LFS opened (/insim)
function TLfsInSim.ApplyLfsConfig(const Config: TLfsConfig): boolean;
begin
  Result := Config.InSimPort > 0;
  if Result then
    FPort := Config.InSimPort
  else if Config.Folder = '' then
    Error('[ERROR] LFS is not running')
  else
    Error('[ERROR] LFS has no InSim port: start it with /insim=<port>, or put /insim <port> in data\script\autoexec.lfs');
end;

const
  ServerSection = 'Server '; // ConfigFile's sections: this and a name
  OldSection = 'InSim'; // not read
  OnlyServer = 'Local'; // without a file, or in one without servers
  WrongServer = 'The server "%s" cannot be used: it needs a name of its own, one a folder can have';
  GoneServer = '%s has no [%s] any more';

function TLfsInSim.ConfigFileName: string;
begin
  Result := FConfigFile;
  if (Result <> '') and (ExtractFilePath(Result) = '') then Result := ExtractFilePath(ParamStr(0)) + Result;
end;

function TLfsInSim.UseConfigFile(const FileName: string): boolean;
var
  FullName: string;
begin
  Result := FileName <> '';
  if not Result then exit;
  FullName := ExpandFileName(FileName);
  if not FileExists(FullName) then raise Exception.CreateFmt('The file of the servers, %s, is not there', [FullName]);
  ConfigFile := FullName;
  Server := '';
end;

function LfsServerNameFits(const Name: string): boolean;
begin
  Result := LfsPlainName(Name) and (Name[Length(Name)] <> '.') and (Pos(']', Name) = 0);
end;

// The server a section of ConfigFile is of, '' for another section
function ServerOf(const Section: string): string;
begin
  Result := '';
  if SameText(Copy(Section, 1, Length(ServerSection)), ServerSection) then
    Result := Trim(Copy(Section, Length(ServerSection) + 1, MaxInt));
end;

procedure TLfsInSim.GetServers(Names, Sections: TStrings);
var
  Ini: TIniFile;
  Found: TStringList;
  i: Integer;
begin
  Found := TStringList.Create;
  Ini := TIniFile.Create(ConfigFileName);
  try
    Ini.ReadSections(Found);
    for i := Found.Count - 1 downto 0 do
      if ServerOf(Found[i]) = '' then Found.Delete(i);
    if Found.Count = 0 then Found.Add(ServerSection + OnlyServer);
    for i := 0 to Found.Count - 1 do
      begin
        Names.Add(ServerOf(Found[i]));
        if Assigned(Sections) then Sections.Add(Found[i]);
      end;
  finally
    Ini.Free;
    Found.Free;
  end;
end;

// Line by line: the comments and the order stay, as the first server is the one without a choice
procedure TLfsInSim.ChangeServers(Old, New: TStrings);
var
  Rest, Line, Text: AnsiString;
  Header, Name: string;
  There: array of boolean; // the servers of New that have their section
  Keep: boolean;
  i, At: Integer;
begin
  if Old.Equals(New) then exit;
  for i := 0 to New.Count - 1 do
    if (New[i] <> '') and (not LfsServerNameFits(New[i]) or (New.IndexOf(New[i]) < i)) then
      raise Exception.CreateFmt(WrongServer, [New[i]]);
  SetLength(There, New.Count);
  for i := 0 to High(There) do There[i] := false;
  Rest := LfsFileBytes(ConfigFileName);
  Text := '';
  Keep := true;
  while Rest <> '' do
    begin
      At := Pos(AnsiString(#10), Rest);
      if At = 0 then At := Length(Rest);
      Line := Copy(Rest, 1, At);
      Delete(Rest, 1, At);
      Header := Trim(string(Line));
      if Copy(Header, 1, 1) = '[' then
        begin
          Name := ServerOf(Copy(Header, 2, Pos(']', Header) - 2));
          if Name = '' then At := -1 else At := Old.IndexOf(Name);
          if (Name <> '') and (At < 0) and (New.IndexOf(Name) >= 0) then raise Exception.CreateFmt(WrongServer, [Name]);
          Keep := (At < 0) or (New[At] <> '');
          if (At >= 0) and Keep then
            begin
              There[At] := true;
              if New[At] <> Name then Line := AnsiString('[' + ServerSection + New[At] + ']'#13#10);
            end;
        end;
      if Keep then Text := Text + Line;
    end;
  for i := 0 to High(There) do
    if not There[i] and (New[i] <> '') then
      begin
        if (Text <> '') and (Text[Length(Text)] <> #10) then Text := Text + #13#10;
        if (Text <> '') and (Copy(Text, Length(Text) - 3, 4) <> #13#10#13#10) then Text := Text + #13#10;
        Text := Text + AnsiString('[' + ServerSection + New[i] + ']'#13#10);
      end;
  LfsWriteFile(ConfigFileName, Text);
end;

// Its name written as in the file
procedure TLfsInSim.SetServer(const Value: string);
var
  Names, Sections: TStringList;
  At: Integer;
begin
  Names := TStringList.Create;
  Sections := TStringList.Create;
  try
    GetServers(Names, Sections);
    if Trim(Value) = '' then At := 0 else At := Names.IndexOf(Trim(Value));
    if At < 0 then
      raise Exception.CreateFmt('%s has no server "%s" ([%s%1:s]); it has: %3:s', [ExtractFileName(ConfigFileName),
        Trim(Value), ServerSection, StringReplace(Trim(Names.Text), #13#10, ', ', [rfReplaceAll])]);
    if not LfsServerNameFits(Names[At]) then raise Exception.CreateFmt(WrongServer, [Names[At]]);
    if (FServerSection <> '') and (FServerSection <> Sections[At]) then Active := false;
    FServer := Names[At];
    FServerSection := Sections[At];
    FDataName := FServer;
  finally
    Sections.Free;
    Names.Free;
  end;
end;

procedure TLfsInSim.RestoreServer(const Name: string);
begin
  try
    Server := Name;
  except
    on Exception do Server := '';
  end;
end;

function TLfsInSim.KeptServerKey(const Key: string): string;
begin
  Result := Key;
  if ExtractFilePath(ConfigFile) <> '' then Result := Result + ' ' + ConfigFile;
end;

// The property set to Value, written as in a form file; one that does not fit is reported (OnError), and the property
// keeps what it had
procedure TLfsInSim.SetByText(const PropName, Value: string);
var
  Info: PPropInfo;
begin
  Info := GetPropInfo(Self, PropName);
  try
    case Info^.PropType^^.Kind of
      tkChar:
        if Value = '' then SetOrdProp(Self, Info, 0) else SetOrdProp(Self, Info, Ord(Value[1]));
      tkEnumeration:
        if Info^.PropType^ = TypeInfo(Boolean) then
          SetOrdProp(Self, Info, Ord(StrToBool(Value)))
        else
          SetEnumProp(Self, Info, Value);
      tkSet: SetSetProp(Self, Info, Value);
      tkInteger: SetOrdProp(Self, Info, StrToInt(Value));
    else
      SetStrProp(Self, Info, Value);
    end;
  except
    on E: Exception do
      Error(Format('[ERROR] %s: %s=%s: %s', [ExtractFileName(ConfigFileName), PropName, Value, E.Message]));
  end;
end;

procedure TLfsInSim.CopySettings(Source: TLfsInSim);
begin
  Address := Source.Address;
  Port := Source.Port;
  AdminPassword := Source.AdminPassword;
  IName := Source.IName;
  Flags := Source.Flags;
  Prefix := Source.Prefix;
  Version := Source.Version;
  UpdateRate := Source.UpdateRate;
  LfsFolder := Source.LfsFolder;
end;

procedure TLfsInSim.CopyOwn(Source: TLfsInSim);
begin
  if FOwn = nil then FOwn := TLfsInSim.Create(nil);
  FOwn.CopySettings(Source);
end;

procedure TLfsInSim.UseOwnSettings;
begin
  if FOwn = nil then CopyOwn(Self) else CopySettings(FOwn);
end;

// The Server's section is in the file still
function TLfsInSim.HasSection: boolean;
var
  Names, Sections: TStringList;
begin
  Names := TStringList.Create;
  Sections := TStringList.Create;
  try
    GetServers(Names, Sections);
    Result := Sections.IndexOf(FServerSection) >= 0;
  finally
    Sections.Free;
    Names.Free;
  end;
end;

procedure TLfsInSim.ReadConfigFile;
var
  Ini: TIniFile;
  i: Integer;
begin
  if ConfigFileName = '' then exit;
  if FServerSection = '' then Server := '';
  Ini := TIniFile.Create(ConfigFileName);
  try
    if Ini.SectionExists(OldSection) and not FOldTold then
      begin
        FOldTold := true;
        Error(Format('[ERROR] %s: [%s] is not read any more: each server has a section [%s<name>] with its settings',
          [ExtractFileName(ConfigFileName), OldSection, ServerSection]));
      end;
    if not HasSection then
      begin
        Error(Format('[ERROR] ' + GoneServer + ': its last settings are used', [ExtractFileName(ConfigFileName),
          FServerSection]));
        exit;
      end;
    // Nothing of the server before, its password least
    UseOwnSettings;
    for i := 0 to High(LfsServerKeys) do
      if Ini.ValueExists(FServerSection, LfsServerKeys[i]) then
        SetByText(LfsServerKeys[i], Trim(Ini.ReadString(FServerSection, LfsServerKeys[i], '')));
    // A list of Flags does not decide on it
    if not Ini.ValueExists(FServerSection, 'Host') then Host := FOwn.Host;
  finally
    Ini.Free;
  end;
end;

procedure TLfsInSim.WriteConfigKey(const Key, Value: string);
var
  Ini: TIniFile;
begin
  if FServerSection = '' then Server := '';
  if not HasSection then raise Exception.CreateFmt(GoneServer, [ExtractFileName(ConfigFileName), FServerSection]);
  Ini := TIniFile.Create(ConfigFileName);
  try
    if Value = '' then Ini.DeleteKey(FServerSection, Key) else Ini.WriteString(FServerSection, Key, Value);
  finally
    Ini.Free;
  end;
end;

procedure TLfsInSim.Assign(Source: TPersistent);
var
  Other: TLfsInSim;
begin
  if not (Source is TLfsInSim) then
    begin
      inherited;
      exit;
    end;
  Other := TLfsInSim(Source);
  CopySettings(Other);
  if Assigned(Other.FOwn) then CopyOwn(Other.FOwn);
  ConfigFile := Other.ConfigFile;
  FServer := Other.FServer;
  FServerSection := Other.FServerSection;
  FDataName := Other.FDataName;
end;

function TLfsInSim.FindLfsFolder: string;
begin
  Result := FLfsFolder;
  if (Result = '') and not (csDesigning in ComponentState) then
    begin
      Result := LfsRunningFolder;
      if Result = '' then Result := ExtractFilePath(LfsInstalledExe);
    end;
  if Result <> '' then Result := IncludeTrailingPathDelimiter(Result);
end;

function TLfsInSim.LfsToStart: string;
begin
  Result := '';
  if Active or Assigned(Peer) then exit;
  ReadConfigFile;
  if not FromLfs or (LfsRunningFolder <> '') then exit;
  if FLfsFolder <> '' then Result := IncludeTrailingPathDelimiter(FLfsFolder) + 'LFS.exe';
  if not FileExists(Result) then Result := LfsInstalledExe;
end;

procedure TLfsInSim.LookForLfs(Told: TLfsReachedEvent);
var
  Config: TLfsConfig;
  Report: TLfsSocketErrorEvent;
begin
  if Assigned(Peer) then
    begin
      Told(Self, true);
      exit;
    end;
  // A wrong value was told as it connected
  Report := OnError;
  OnError := nil;
  try
    ReadConfigFile;
  finally
    OnError := Report;
  end;
  if FromLfs then
    begin
      LfsReadConfig(Config);
      Told(Self, (Config.InSimPort > 0) and LfsPortOpen(Config.InSimPort));
    end
  else if LfsIsLocalAddress(Address) then
    Told(Self, LfsPortOpen(Port))
  else
    Reach(Told);
end;

function TLfsInSim.GetHost: boolean;
begin
  Result := not (AF_ISF_LOCAL in FFlags);
end;

procedure TLfsInSim.SetHost(const Value: boolean);
begin
  if Value then Exclude(FFlags, AF_ISF_LOCAL) else Include(FFlags, AF_ISF_LOCAL);
end;

procedure TLfsInSim.Activate;
var
  packet: IS_ISI;
  i: Integer;
begin
  if csDesigning in ComponentState then
    exit;
  if not OpenConnection(false) then
  begin
    FActive := false;
    exit;
  end;
  // None of the last connection's
  IDs := FIDs;
  FAskedFlags := FFlags;
  for i := 0 to FSubscribers.Count - 1 do
    FAskedFlags := FAskedFlags + TLfsInSimSubscriber(FSubscribers[i]).NeededFlags;
  FillChar(packet, SizeOf(packet), #0);
  packet.InSimVer := FVersion;
  // The ordinal of each TLfsInSimISIFlag is its ISF_ bit number
  packet.Flags := Word(FAskedFlags) and not (ISF_RES_0 or ISF_RES_1);
  packet.ReqI := 1;
  packet.Prefix := Byte(FPrefix);
  LfsSetStr(packet.IName, FIName);
  LfsSetStr(packet.Admin, FAdminPassword);
  // interval is set in the ProcessPacket method with a SMALL_NLI
  packet.Interval := 1000;
  Send(ISP_ISI, packet, SizeOf(packet));
  ActivateOuts(true);
  if not(csDestroying in ComponentState) then
    NotifySubscribers(false);
end;

procedure TLfsInSim.Deactivate;
const
  CloseMargin = 150; // ms
  CloseMost = 1500;
var
  dummy: array[0 .. 3] of byte;
begin
  if csDesigning in ComponentState then
    exit;
  ActivateOuts(false);
  if not(csDestroying in ComponentState) then
  begin
    FillChar(dummy, SizeOf(dummy), 0);
    dummy[1] := ISP_NONE;
    ProcessPacketEvents(dummy);
    if Assigned(FOnDisconnect) then
      FOnDisconnect(self);
  end;
  // LFS forgets the packets of objects it has not come to when the connection ends: a script's would stay on the track
  if Peer = nil then Sleep(EnsureRange(Round(FObjectsDone - LfsClockTime) + CloseMargin, 0, CloseMost));
  SendTiny(TINY_CLOSE, 0);
  CloseSocket;
  if not(csDestroying in ComponentState) then
    NotifySubscribers(false);
end;

procedure TLfsInSim.Notification(AComponent: TComponent;
  Operation: TOperation);
begin
  inherited;
  if Operation <> opRemove then exit;
  // A component is in a list once (LfsLink)
  if Assigned(FSubscribers) then FSubscribers.Remove(AComponent);
  if Assigned(FOuts) then FOuts.Remove(AComponent);
end;

procedure TLfsInSim.ActivateOuts(Value: boolean);
var
  i: Integer;
begin
  if Assigned(FOuts) then
    for i := 0 to FOuts.Count - 1 do
      TLfsOut(FOuts[i]).Active := Value;
end;

// Form files written when the InSim held the links (OutSim = ..., OutGauge = ...): the
// components named are linked once the form is read (Loaded); written no more
procedure TLfsInSim.DefineProperties(Filer: TFiler);
begin
  inherited;
  Filer.DefineProperty('OutSim', ReadStreamedOut, nil, false);
  Filer.DefineProperty('OutGauge', ReadStreamedOut, nil, false);
end;

procedure TLfsInSim.ReadStreamedOut(Reader: TReader);
begin
  if FStreamedOuts = nil then FStreamedOuts := TStringList.Create;
  FStreamedOuts.Add(Reader.ReadIdent);
end;

procedure TLfsInSim.Loaded;
var
  i: Integer;
  Component: TComponent;
begin
  if Assigned(FStreamedOuts) and Assigned(Owner) then
    for i := 0 to FStreamedOuts.Count - 1 do
      begin
        Component := Owner.FindComponent(FStreamedOuts[i]);
        if Component is TLfsOut then TLfsOut(Component).InSim := Self;
      end;
  FreeAndNil(FStreamedOuts);
  inherited;
end;

destructor TLfsInSim.Destroy;
begin
  FreeAndNil(FOwn);
  // Disconnected while the linked OutSim and OutGauge are known: they stop with it
  Active := false;
  IDs := nil;
  FreeAndNil(FOwnIDs);
  FreeAndNil(FSubscribers);
  FreeAndNil(FOuts);
  FreeAndNil(FStreamedOuts);
  inherited;
end;

{ TLfsInSimSubscriber }

procedure TLfsInSimSubscriber.Notification(AComponent: TComponent;
  Operation: TOperation);
begin
  inherited;
  if (Operation = opRemove) then
    if (AComponent = FInSim) then
    begin
      FInSim := nil;
    end;
end;

destructor TLfsInSimSubscriber.Destroy;
begin
  InSim := nil;
  inherited;
end;

function SubscribersOf(Server: TComponent): TList;
begin
  Result := TLfsInSim(Server).Subscribers;
end;

procedure TLfsInSimSubscriber.SetInSim(const Value: TLfsInSim);
begin
  LfsRelink(Self, TComponent(FInSim), Value, SubscribersOf);
end;

procedure TLfsInSimSubscriber.Update;
begin
end;

procedure TLfsInSimSubscriber.BatchDone;
begin
end;

function TLfsInSimSubscriber.NeededFlags: TLfsInSimISIFlags;
begin
  Result := [];
end;

initialization

  randomize;
end.
