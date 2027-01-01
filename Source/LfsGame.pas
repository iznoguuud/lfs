{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsGame;

{$INCLUDE .\LfsDefines.inc}

interface

uses
  Windows, Classes, Sysutils, Math, IniFiles, InSim, LfsTypes, LfsClock, LfsConfig, LfsQueue, LfsSocket, LfsCommands,
  LfsOutSim, TypInfo;

const
  LFS_INSIM_PORT = 29999; // Port of a new TLfsGame
  LfsOutPorts: array[TLfsOutKind] of Integer = (30001, 30000); // ... of its OutGauge and OutSim

type
  // Time between the car packets (NLP, MCI) LFS sends: LfsInSimUpdateRateMs
  TLfsInSimUpdateRate = (urRealtime, urNormal, urLow);

const
  // Milliseconds of each update rate (LFS takes 10 - 8000 in steps of 10)
  LfsInSimUpdateRateMs: array[TLfsInSimUpdateRate] of Word = (10, 30, 100);

type
  TLfsGameConnectEvent = procedure(Sender: TObject; VER: IS_VER) of object;
  TLfsGamePacketEvent = procedure(Sender: TObject; const PacketType: byte; const packet) of object;
  TLfsGaugesEvent = procedure(Sender: TObject; const Gauges: OutGaugePack) of object;
  TLfsPhysicsEvent = procedure(Sender: TObject; const Physics: TLfsOutSimData) of object;
  TLfsGameConsoleEvent = procedure(Sender: TObject; const Text: string; const Chat: boolean) of object;
  TLfsGameSentEvent = procedure(Sender: TObject; const Packet; Len: Integer) of object;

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

  TLfsBaseGame = class;
  TLfsGame = class;

  // LFS's button IDs from First to Last, each given to a button of a game as it is first shown. It keeps it after it
  // was deleted, until there is no other left for a new one. Several games can share them (IDs)
  TLfsButtonIDs = class
  private
    FFirst, FLast: Byte;
    FUsers: array[0..CLICKID_MAX] of TLfsBaseGame; // nil: free
    FOwn: array[0..CLICKID_MAX] of Byte; // the button's ID in the program
    FShownTo: array[0..CLICKID_MAX] of set of Byte; // the connections that have it on their screen (255: all)
    FNext: Byte; // the first one looked at when a deleted button's is taken
    function UnusedID: Integer;
  public
    constructor Create(First: Byte = 0; Last: Byte = CLICKID_MAX);
    // LFS's ID of the button ClickID of User, shown to the connection UCID; -1 when all are on a screen
    function Take(User: TLfsBaseGame; ClickID, UCID: Byte): Integer;
    // The buttons with LFS's IDs from First to Last are gone from the screen of UCID (255: from every one)
    procedure Gone(First, Last, UCID: Byte);
    // All of User's are free again
    procedure Release(User: TLfsBaseGame);
    // The game that has LFS's ID, nil for none, and which button of it that is
    function UserOf(ID: Integer; out ClickID: Byte): TLfsBaseGame;
  end;

  // What the followers of a game are told beside its packets: it was activated or deactivated, a batch of packets is done,
  // what it told so far no longer counts (TLfsBaseGame.StartAnew)
  // ... its Data is the viewed car's dashboard (OutGaugePack), its physics (TLfsOutSimData); nil with the others
  TLfsGameNotice = (gnChanged, gnBatchDone, gnStartAnew, gnGauges, gnPhysics);

  // What a follower needs of LFS: the car updates (IS_MCI), to be asked about join requests, OutGauge, OutSim, the colours of
  // its messages (IS_MSO)
  TLfsGameNeed = (needCars, needJoinRequests, needGauges, needPhysics, needColors);
  TLfsGameNeeds = set of TLfsGameNeed;

  // A component that follows a game (TLfsBaseGame.Follow)
  ILfsGameFollower = interface
    ['{0C6B7C0E-3B0F-4C39-8A5D-6E1B7A9D2F41}']
    procedure GamePacket(const Packet);
    procedure GameNotice(Notice: TLfsGameNotice; Data: Pointer);
    // Asked for as the game connects, those of InSim beside its Flags, and by TLfsGame.NeedsChanged
    function GameNeeds: TLfsGameNeeds;
  end;

  // A game: it gives LFS's packets to its followers, those that arrive together as one batch, and takes what the program
  // sends. LFS itself is a TLfsGame, a simulated one a TLfsGameEmulator, a recorded one a TLfsGamePlayer.
  // This one by itself is inside the program: Put gives the program something, OnSent has what it sends. What it is given
  // waits in a queue, for the program's message loop: it can answer while the program is still in the call that asked
  TLfsBaseGame = class(TComponent)
  private
    FFollowers: TList; // of ILfsGameFollower
    FCommands: TLfsCommands;
    FActive: boolean;
    FOpen: boolean; // ... and the program has not been told of its end
    FQueue: TLfsPacketQueue;
    FVersion: Byte;
    FSizeFactor: Integer; // the bytes a packet's first byte counts in
    FSizeReported: boolean;
    FLfsFolder: string;
    FDataName: string;
    FFlags: TLfsInSimISIFlags;
    FAskedFlags: TLfsInSimISIFlags;
    FButtonIDs: string;
    FIDs: TLfsButtonIDs; // nil: LFS sees the program's own
    FOwnIDs: TLfsButtonIDs; // of FButtonIDs
    FIDsShort: boolean; // told that there are too few
    FPrefix: AnsiChar;
    FWatchOnly: boolean;
    FUpdateRate: TLfsInSimUpdateRate;
    FNodeLapInterval: Word; // ms between the car packets asked for last
    FTap: TLfsTap;
    FOnPacket: TLfsGamePacketEvent;
    FOnGauges: TLfsGaugesEvent;
    FOnPhysics: TLfsPhysicsEvent;
    FOnConnect: TLfsGameConnectEvent;
    FOnDisconnect: TLfsEvent;
    FOnConsole: TLfsGameConsoleEvent;
    FOnError: TLfsSocketErrorEvent;
    FOnSent: TLfsGameSentEvent;
    function OldSized(const packet): boolean;
    procedure Widen(const packet);
    procedure SetVersion(const Value: Byte);
    function GetHost: boolean;
    procedure SetHost(const Value: boolean);
    procedure SetButtonIDs(const Value: string);
    procedure SetIDs(const Value: TLfsButtonIDs);
    procedure SetUpdateRate(const Value: TLfsInSimUpdateRate);
    function PropertyOf(const Key: string): PPropInfo;
    procedure SetByText(const Key, Value, FileName: string);
    function SendButton(var Button: IS_BTN; Len: Integer): Integer;
    function SendDelete(const Buttons: IS_BFN): Integer;
    procedure ButtonUsed(const packet);
    procedure PacketCame(Kind: TLfsInputKind; const Packet; Size: Integer);
  protected
    function GetActive: boolean; virtual;
    procedure SetActive(const Value: boolean); virtual;
    function GetIsHere: boolean; virtual;
    procedure Notify(Notice: TLfsGameNotice; Data: Pointer = nil);
    // Of all followers
    function Needs: TLfsGameNeeds;
    // A packet of OutGauge or OutSim, for the followers and the program; Opts: OutSim's (OSO_x) it was sent with
    procedure TakeOut(Kind: TLfsOutKind; const Packet; Size: Integer; Opts: Word);
    procedure Error(const Text: string);
    // A packet of LFS's (its type is no other): OnPacket and the followers get it, one of an older LFS as InSim 10 has it
    procedure ProcessPacket(const packet);
    procedure ProcessPacketEvents(const packet);
    procedure BatchDone;
    // They get an ISP_NONE: no more packets come
    procedure TellEnd;
    // A packet on its way to the game, with the button IDs LFS sees; the bytes sent
    function Transmit(var packet; PacketLen: Integer): Integer; virtual;
    // ... has arrived, in one inside the program
    procedure Received(const Packet; Len: Integer); virtual;
    // The first packet, once the way to the game is open; a descendant fills in what it alone knows
    procedure SendHello;
    procedure FillHello(var Hello: IS_ISI); virtual;
    // The program is connected; it is no more, with TellEnd and OnDisconnect
    procedure Began;
    procedure Ended;
    procedure SetTap(const Value: TLfsTap); virtual;
    procedure CopySettings(Source: TLfsBaseGame); virtual;
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    // The settings of another one, not its connection
    procedure Assign(Source: TPersistent); override;
    procedure Follow(const Follower: ILfsGameFollower);
    procedure Unfollow(const Follower: ILfsGameFollower);
    function FollowerCount: Integer;
    // A follower needs something else than before
    procedure NeedsChanged; virtual;
    // Somebody wants its OutGauge, its OutSim, while it is active: a follower, or the program by its event
    function Wanted(Kind: TLfsOutKind): boolean;
    // The port OutGauge or OutSim is received on (LFS's usual one for a game without ports), 0 for none; Opts: OutSim's
    // in use
    function OutPort(Kind: TLfsOutKind; out Opts: Word): Integer; virtual;

    // To LFS; without one it goes nowhere
    function Send(const PacketType: byte; var packet; PacketLen: Integer): Integer;
    // ... each by a method
    function Commands: TLfsCommands;
    // With WatchOnly: Send keeps this packet, as it is more than a question
    function HoldsBack(const packet): boolean;
    // SMALL_NLI: Value ms between the car packets, 0 = those of UpdateRate. Asked for again at every race start
    procedure SendNLI(Value: Integer = 0);
    // Hands a packet to OnPacket and the followers as if LFS had sent it
    procedure Deliver(const PacketType: byte; var packet; PacketLen: Integer);
    // The followers forget who is there: it goes on with another moment or connection
    procedure StartAnew;
    // The header of a packet: its size, in the units of the InSim version, and its type
    procedure SetHeader(const PacketType: byte; var packet; PacketLen: Integer);
    // ... and back: the bytes of a packet, as its first byte tells
    function PacketLength(const packet): Integer;
    // A message as LFS sends it to a program that has not asked for its colours
    function PlainMessage(const Packet: IS_MSO): IS_MSO;

    // Of one inside the program: something for the program, while it is connected; Opts: of ikSim (OSO_x)
    procedure Put(Kind: TLfsInputKind; const Packet; Len: Integer; Opts: Word = OSO_ALL);
    // ... LFS closes: the program loses its connection
    procedure Close;
    // ... what was given so far processed at once, and what that brings, instead of by the message loop
    procedure Process;
    property OnSent: TLfsGameSentEvent read FOnSent write FOnSent;

    // For what needs a game that can be told something: an exception for one that cannot, a recording
    procedure NeedLive(User: TComponent); virtual;
    // LFS itself gives the packets, not what stands in its place
    function IsLfs: boolean; virtual;
    // LFS is on this computer, as one inside the program is
    property IsHere: boolean read GetIsHere;
    // Where it is reached, '' on this computer: activating can take long, or fail
    function Place: string; virtual;
    // Looks, without waiting, for what activating would connect to, and tells Told; no error when there is none
    procedure LookForLfs(Told: TLfsReachedEvent); virtual;
    procedure GiveUpLooking; virtual;
    // Every track is the built-in circuit (TLfsTrackPath.MakeCircuit), whatever its name
    function BuiltInCircuit: boolean; virtual;
    // LFS's folder on this computer, with a trailing backslash, wherever the LFS connected to is: LfsFolder, else that of
    // the LFS running now, else of the one installed (neither looked for in a designer); '' when there is none
    function FindLfsFolder: string; virtual;

    // Settings by the names of their properties, lines NAME=value as a form file writes it, and set by such lines; one
    // that does not fit is an error of the file FileName, and the property keeps what it had
    procedure GetSettings(const Keys: array of string; Lines: TStrings);
    procedure UseSettings(Lines: TStrings; const FileName: string = '');
    // It has something to give its followers packets from: the program is connected to it, as an InSim program with the
    // settings below
    property Active: boolean read GetActive write SetActive;
    // The name under which programs keep apart what belongs to a server (LfsUIDataFolder)
    property DataName: string read FDataName write FDataName;
    // The button IDs LFS sees, shared with other games (ButtonIDs makes one of its own); nil: the program's own
    property IDs: TLfsButtonIDs read FIDs write SetIDs;
    // What LFS was asked for as the game connected last: Flags and its followers' GameNeeds
    property AskedFlags: TLfsInSimISIFlags read FAskedFlags;
    // Follows what comes and what is sent; nil for none
    property Tap: TLfsTap read FTap write SetTap;
  published
    property Flags: TLfsInSimISIFlags read FFlags write FFlags default [];
    // A host control program (Flags without AF_ISF_LOCAL): it reaches every connection of the server LFS hosts, not
    // only this computer's
    property Host: boolean read GetHost write SetHost stored false;
    // The button IDs LFS sees, '120-239': the local programs on one LFS share its 240, and the same ID is the same
    // button. The program keeps its own numbers, each gets one of these as it is first shown. '': its own. Set it
    // before connecting; a TLfsGame's ConfigFile has it not, as programs side by side share that
    property ButtonIDs: string read FButtonIDs write SetButtonIDs;
    // Beside another program that looks after the server: LFS is asked, and told nothing. Join requests are not asked
    // for, as the other program answers them. Set it before connecting. What stands in the place of a TLfsGame in a
    // test does not take it over (Assign)
    property WatchOnly: boolean read FWatchOnly write FWatchOnly default false;
    // A character LFS keeps for this program, sent on connecting (IS_ISI): a line typed in LFS
    // starting with it is hidden from the others and comes as IS_MSO, UserType MSO_PREFIX
    // (#0: none)
    property Prefix: AnsiChar read FPrefix write FPrefix default #0;
    // The InSim version its packets have the sizes of. LFS is asked for it (IS_ISI): it sends some packets only to
    // the current one
    property Version: Byte read FVersion write SetVersion default INSIM_VERSION;
    // Sent to LFS on connecting and, while connected, when it changes
    property UpdateRate: TLfsInSimUpdateRate read FUpdateRate write SetUpdateRate default urNormal;
    // The folder LFS is installed in, for the files read from it (a track's path, data\smx\<track>.pth, when the track
    // comes up). Empty: that of the LFS running on this computer, else of the one installed (FindLfsFolder)
    property LfsFolder: string read FLfsFolder write FLfsFolder;
    property OnPacket: TLfsGamePacketEvent read FOnPacket write FOnPacket;
    // The dashboard and the physics of the viewed car: with a handler, set before it activates, LFS's OutGauge and OutSim
    // are received. Other followers get them before
    property OnGauges: TLfsGaugesEvent read FOnGauges write FOnGauges;
    property OnPhysics: TLfsPhysicsEvent read FOnPhysics write FOnPhysics;
    property OnConnect: TLfsGameConnectEvent read FOnConnect write FOnConnect;
    property OnDisconnect: TLfsEvent read FOnDisconnect write FOnDisconnect;
    property OnConsole: TLfsGameConsoleEvent read FOnConsole write FOnConsole;
    property OnError: TLfsSocketErrorEvent read FOnError write FOnError;
  end;

  // LFS itself: its InSim, by the connection an address and a port or a file (ConfigFile) tell, and with it its OutGauge
  // and OutSim, each open while a follower needs it or the program has an event for it
  TLfsGame = class(TLfsBaseGame)
  protected
    procedure SetActive(const Value: boolean); override;
    function GetIsHere: boolean; override;
    function Activate: boolean;
    procedure Deactivate;
    function Transmit(var packet; PacketLen: Integer): Integer; override;
    procedure FillHello(var Hello: IS_ISI); override;
    procedure SetTap(const Value: TLfsTap); override;
    procedure CopySettings(Source: TLfsBaseGame); override;
    procedure Loaded; override;
  private
    FSocket: TLfsSocket;
    FAddress: string;
    FInSimPort: Integer;
    FUseInSim: boolean;
    FOuts: array[TLfsOutKind] of TLfsSocket;
    FStreamedActive: boolean; // Active read from the form file, not applied yet (Loaded)
    FOutGaugePort, FOutSimPort: Integer;
    FOutSimOpts: Word;
    FAdminPassword: AnsiString;
    FIName, FAlertAddress: string;
    FObjectsDone: Double; // LfsClockTime at which LFS has worked off the objects sent (IS_AXM)
    FConfigFile: string;
    FServer: string;
    FServerSection: string; // of ConfigFile, as written there; '' before one is chosen
    FOwn: TLfsGame; // the settings the program gave, before ConfigFile was read; nil before
    FOldTold: boolean;
    function FindPort: boolean;
    procedure SetServer(const Value: string);
    function SectionOf(const Name: string): string;
    function HasSection: boolean;
    procedure CopyOwn(Source: TLfsGame);
    function OpenInSim: boolean;
    procedure OpenOut(Kind: TLfsOutKind);
    procedure UseOutConfig(Kind: TLfsOutKind; var Port: Integer);
    procedure OutCame(Kind: TLfsInputKind; const Packet; Size: Integer);
    procedure Start(Sender: TObject);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    // The connection
    function Socket: TLfsSocket;
    procedure NeedsChanged; override;
    function OutPort(Kind: TLfsOutKind; out Opts: Word): Integer; override;
    function Place: string; override;
    procedure LookForLfs(Told: TLfsReachedEvent); override;
    procedure GiveUpLooking; override;
    // ConfigFile with its folder (beside the program when it names none), '' when there is none
    function ConfigFileName: string;
    // ConfigFile set to a file that is there, from the current folder, and Server to its first one: an exception without
    // the file. '' leaves both as they are, the result is false
    function UseConfigFile(const FileName: string): boolean;
    // Without an Address: it takes its connection from the LFS running on this computer as it activates (LfsConfig)
    function FromLfs: boolean;
    function IsLfs: boolean; override;
    // The names of the servers in ConfigFile, its sections [Server <name>], added to Names, the sections to Sections. A
    // file without one has this computer's
    procedure GetServers(Names: TStrings; Sections: TStrings = nil);
    // The LfsServerKeys the server Name has in ConfigFile, as they are there, KEY=value each, added to Keys; none for one
    // that is not there
    procedure GetServerKeys(const Name: string; Keys: TStrings);
    // The one of them to connect to, '' the first one, as without a choice: an exception for a name that is not there.
    // Changing it disconnects, and DataName is its name
    property Server: string read FServer write SetServer;
    // Server set to one chosen earlier, to the first one when it is gone
    procedure RestoreServer(const Name: string);
    // The key of a settings file under which a program keeps its choice of Server: Key, with the path of a ConfigFile
    // that names its folder (UseConfigFile) behind it, so that each file has its own
    function KeptServerKey(const Key: string): string;
    // The servers of ConfigFile named Old get the names at the same places of New, and the order of New: '' in Old is a
    // new one, without keys, '' in New takes one out. Others stay where they are. An exception for a name that does not
    // fit (LfsServerNameFits) or is there twice. Server is to be set again
    procedure ChangeServers(Old, New: TStrings);
    // The settings the program gave, before ConfigFile was read
    procedure UseOwnSettings;
    // The Server's settings now, as before connecting: the keys of its section, for the others what the program gave
    procedure ReadConfigFile;
    // A key of the Server's section written, '' takes it away; an exception when the file has the section no more
    procedure WriteConfigKey(const Key, Value: string);
    procedure Assign(Source: TPersistent); override;
    // Without an Address, as ConfigFile sets it, and no LFS running: the LFS.exe to start (LfsStart) before activating,
    // that of LfsFolder, else the one installed. '' when there is none, or nothing to start
    function LfsToStart: string;
  published
    property AdminPassword: AnsiString read FAdminPassword write FAdminPassword;
    // The computer LFS runs on. '': this one, on the InSim port the LFS running there opened, whatever InSimPort is
    property Address: string read FAddress write FAddress;
    property InSimPort: Integer read FInSimPort write FInSimPort default LFS_INSIM_PORT;
    property IName: string read FIName write FIName;
    // An https address where the program tells what fails on this server, '' for none: kept here as a key of ConfigFile,
    // the program sends. Who knows it can write there: no log has it
    property AlertAddress: string read FAlertAddress write FAlertAddress;
    // An ini file (a name without a folder: beside the program) read each time it activates; programs naming the same
    // file share it. It has a section [Server <name>] for each server with all its settings (LfsServerKeys); those of
    // the Server are applied. A key names a property of this list, Port InSimPort, and gives its value as a form file writes it
    // (Port=29999, Host=True, UpdateRate=urLow, Flags=[AF_ISF_MCI], Prefix=!); one that is left out has the value the
    // program gave. '': not used
    property ConfigFile: string read FConfigFile write FConfigFile;
    // False: OutGauge and OutSim alone, for a dashboard. LFS needs no InSim port then, and OnConnect does not come
    property UseInSim: boolean read FUseInSim write FUseInSim default true;
    // Without an Address those of LFS's cfg.txt are used. OutSimOpts: "OutSim Opts" there (OSO_x), every block at first
    property OutGaugePort: Integer read FOutGaugePort write FOutGaugePort default 30001;
    property OutSimPort: Integer read FOutSimPort write FOutSimPort default 30000;
    property OutSimOpts: Word read FOutSimOpts write FOutSimOpts default OSO_ALL;
    property Active;
  end;

const
  // What ConfigFile can have for each server; Host after Flags, of which it is one
  LfsServerKeys: array[0..11] of string = ('Address', 'Port', 'AdminPassword', 'IName', 'Flags', 'Host', 'WatchOnly',
    'Prefix', 'Version', 'UpdateRate', 'LfsFolder', 'AlertAddress');
  // The languages of LFS (LFS_ENGLISH ...) by their usual codes
  LfsLanguages: array[0..LFS_NUM_LANG - 1] of string = ('en', 'de', 'pt', 'fr', 'fi', 'no', 'nl', 'ca', 'tr', 'es', 'it',
    'da', 'cs', 'ru', 'et', 'sr', 'el', 'pl', 'hr', 'hu', 'pt', 'sv', 'sk', 'gl', 'sl', 'be', 'lv', 'lt', 'zh-TW',
    'zh-CN', 'ja', 'ko', 'bg', 'es', 'uk', 'id', 'ro');

// Follower goes over from the game Old to New, behind those that follow it; nil for none
procedure LfsFollowGame(const Follower: ILfsGameFollower; Old, New: TLfsBaseGame);
// The Flags of a TLfsGame that bring what is needed
function LfsNeedFlags(Needs: TLfsGameNeeds): TLfsInSimISIFlags;

// The code of a Language; '' for one that LFS had not when this was written
function LfsLanguageCode(Language: Byte): string;
// The Language of a code, -1 for none
function LfsLanguageOf(const Code: string): Integer;

// A server of ConfigFile can have the name: one a folder can have too (DataName), without what ends a section's name
function LfsServerNameFits(const Name: string): boolean;

// What LFS sends for a line that begins with /i, typed by UCID; false for another one
function LfsInSimCommand(const Line: string; UCID: Byte; out Packet: IS_III): boolean;
// The bytes a text takes at the end of a packet that is as long as it needs to be: with a 0 behind it, in fours
function LfsTextSize(const Text: array of AnsiChar): Integer;

implementation

{ TLfsBaseGame }

constructor TLfsBaseGame.Create(AOwner: TComponent);
begin
  inherited;
  Version := INSIM_VERSION;
  FUpdateRate := urNormal;
  FFollowers := TList.Create;
  FCommands := TLfsCommands.Create(Send);
  FQueue := TLfsPacketQueue.Create(false, PacketCame, BatchDone);
end;

destructor TLfsBaseGame.Destroy;
begin
  // A descendant with a way of its own has ended that
  if FActive then Active := false;
  IDs := nil;
  FreeAndNil(FOwnIDs);
  FreeAndNil(FCommands);
  FreeAndNil(FFollowers);
  inherited;
  // Last: the program is told of its end before
  FQueue.Free;
end;

procedure LfsFollowGame(const Follower: ILfsGameFollower; Old, New: TLfsBaseGame);
begin
  if Assigned(Old) then Old.Unfollow(Follower);
  if Assigned(New) then New.Follow(Follower);
end;

function LfsNeedFlags(Needs: TLfsGameNeeds): TLfsInSimISIFlags;
begin
  Result := [];
  if needCars in Needs then Include(Result, AF_ISF_MCI);
  if needJoinRequests in Needs then Include(Result, AF_ISF_REQ_JOIN);
  if needColors in Needs then Include(Result, AF_ISF_MSO_COLS);
end;

// Both are told when the other is freed
procedure TLfsBaseGame.Follow(const Follower: ILfsGameFollower);
var
  Reference: IInterfaceComponentReference;
begin
  if FFollowers.IndexOf(Pointer(Follower)) >= 0 then exit;
  FFollowers.Add(Pointer(Follower));
  ReferenceInterface(Follower, opInsert);
  // With one owner that marks the follower alone: a form that is freed would not tell it that the game goes
  if Supports(Follower, IInterfaceComponentReference, Reference) then FreeNotification(Reference.GetComponent);
end;

procedure TLfsBaseGame.Unfollow(const Follower: ILfsGameFollower);
begin
  FFollowers.Remove(Pointer(Follower));
  ReferenceInterface(Follower, opRemove);
end;

function TLfsBaseGame.FollowerCount: Integer;
begin
  Result := FFollowers.Count;
end;

procedure TLfsBaseGame.Notification(AComponent: TComponent; Operation: TOperation);
var
  Follower: ILfsGameFollower;
begin
  inherited;
  if (Operation = opRemove) and Assigned(FFollowers) and AComponent.GetInterface(ILfsGameFollower, Follower) then
    FFollowers.Remove(Pointer(Follower));
end;

procedure TLfsBaseGame.SetVersion(const Value: Byte);
begin
  FVersion := Value;
  FSizeFactor := iif(FVersion > 8, 4, 1);
end;

function TLfsBaseGame.PacketLength(const packet): Integer;
begin
  Result := Byte(packet) * FSizeFactor;
end;

procedure TLfsBaseGame.TellEnd;
var
  None: IS_TINY;
begin
  FillChar(None, SizeOf(None), 0);
  None._Type := ISP_NONE;
  ProcessPacketEvents(None);
end;

procedure TLfsBaseGame.SetHeader(const PacketType: byte; var packet; PacketLen: Integer);
begin
  TLfsBuffer(packet)[0] := PacketLen div FSizeFactor;
  TLfsBuffer(packet)[1] := PacketType;
end;

procedure TLfsBaseGame.Deliver(const PacketType: byte; var packet; PacketLen: Integer);
begin
  SetHeader(PacketType, packet, PacketLen);
  ProcessPacketEvents(packet);
end;

// LFS 0.7 (InSim 9): IS_CON, IS_OBH and IS_HLV with 4 bytes less
function TLfsBaseGame.OldSized(const packet): boolean;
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
procedure TLfsBaseGame.Widen(const packet);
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

function TLfsBaseGame.PlainMessage(const Packet: IS_MSO): IS_MSO;
var
  Text, Plain: string;
begin
  FillChar(Result, SizeOf(Result), 0);
  Move(Packet, Result, Min(PacketLength(Packet), SizeOf(Result)));
  Text := LfsStr(Result.Msg);
  Plain := LfsDropColors(Text);
  if Plain = Text then exit;
  Result.TextStart := Length(LfsBytes(LfsDropColors(Copy(Text, 1, Packet.TextStart))));
  FillChar(Result.Msg, SizeOf(Result.Msg), 0);
  LfsSetStr(Result.Msg, Plain);
  SetHeader(ISP_MSO, Result, SizeOf(Result) - SizeOf(Result.Msg) + LfsTextSize(Result.Msg));
end;

procedure TLfsBaseGame.ProcessPacketEvents(const packet);
var
  i: Integer;
begin
  if Assigned(FOnPacket) then
    FOnPacket(self, TLfsBuffer(packet)[1], packet);
  for i := 0 to FFollowers.Count - 1 do
    ILfsGameFollower(FFollowers[i]).GamePacket(packet);
end;

procedure TLfsBaseGame.Notify(Notice: TLfsGameNotice; Data: Pointer);
var
  i: Integer;
begin
  for i := 0 to FFollowers.Count - 1 do
    ILfsGameFollower(FFollowers[i]).GameNotice(Notice, Data);
end;

function TLfsBaseGame.Needs: TLfsGameNeeds;
var
  i: Integer;
begin
  Result := [];
  for i := 0 to FFollowers.Count - 1 do
    Result := Result + ILfsGameFollower(FFollowers[i]).GameNeeds;
end;

function TLfsBaseGame.Wanted(Kind: TLfsOutKind): boolean;
begin
  if not Active then
    Result := false
  else if Kind = ikGauge then
    Result := Assigned(FOnGauges) or (needGauges in Needs)
  else
    Result := Assigned(FOnPhysics) or (needPhysics in Needs);
end;

procedure TLfsBaseGame.TakeOut(Kind: TLfsOutKind; const Packet; Size: Integer; Opts: Word);
var
  Physics: TLfsOutSimData;
  Expected: Integer;
begin
  if Kind = ikGauge then
    begin
      Notify(gnGauges, @Packet);
      if Assigned(FOnGauges) then FOnGauges(Self, OutGaugePack(Packet));
      exit;
    end;
  Expected := LfsReadOutSim(Packet, Size, Opts, Physics);
  if Expected <> Size then
    begin
      // Reported once until packets match again
      if not FSizeReported then
        Error(Format('OutSim packet of %d bytes does not match Opts %x (%d bytes): set OutSimOpts to "OutSim Opts" in LFS cfg.txt',
          [Size, Opts, Expected]));
      FSizeReported := true;
      exit;
    end;
  FSizeReported := false;
  Notify(gnPhysics, @Physics);
  if Assigned(FOnPhysics) then FOnPhysics(Self, Physics);
end;

procedure TLfsBaseGame.BatchDone;
begin
  Notify(gnBatchDone);
end;

procedure TLfsBaseGame.StartAnew;
begin
  Notify(gnStartAnew);
end;

function TLfsBaseGame.Commands: TLfsCommands;
begin
  Result := FCommands;
end;

function TLfsBaseGame.IsLfs: boolean;
begin
  Result := false;
end;

function TLfsBaseGame.BuiltInCircuit: boolean;
begin
  Result := false;
end;

function TLfsBaseGame.FindLfsFolder: string;
begin
  Result := FLfsFolder;
  if (Result = '') and not (csDesigning in ComponentState) then
    begin
      Result := LfsRunningFolder;
      if Result = '' then Result := ExtractFilePath(LfsInstalledExe);
    end;
  if Result <> '' then Result := IncludeTrailingPathDelimiter(Result);
end;

function TLfsBaseGame.Send(const PacketType: byte; var packet; PacketLen: Integer): Integer;
begin
  SetHeader(PacketType, packet, PacketLen);
  if HoldsBack(packet) then
    result := PacketLen
  else if Assigned(FIDs) and (PacketType = ISP_BTN) then
    result := SendButton(IS_BTN(packet), PacketLen)
  else if Assigned(FIDs) and (PacketType = ISP_BFN) and (IS_BFN(packet).SubT in [BFN_DEL_BTN, BFN_CLEAR]) then
    result := SendDelete(IS_BFN(packet))
  else
    result := Transmit(packet, PacketLen);
end;

// What may go out is named, so that a packet LFS learns later is kept
function TLfsBaseGame.HoldsBack(const packet): boolean;
begin
  Result := FWatchOnly;
  if not Result then exit;
  case TLfsBuffer(packet)[1] of
    ISP_ISI: Result := false;
    // Requests, but for the one that cancels a vote
    ISP_TINY: Result := IS_TINY(packet).SubT = TINY_VTC;
    ISP_SMALL: Result := not (IS_SMALL(packet).SubT in [SMALL_NLI, SMALL_AII]);
  end;
end;

procedure TLfsBaseGame.Error(const Text: string);
begin
  if Assigned(FOnError) then FOnError(Self, Text);
end;

procedure TLfsBaseGame.SetIDs(const Value: TLfsButtonIDs);
begin
  if Assigned(FIDs) then FIDs.Release(Self);
  FIDs := Value;
  FIDsShort := false;
end;

procedure TLfsBaseGame.SetButtonIDs(const Value: string);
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

function TLfsBaseGame.SendButton(var Button: IS_BTN; Len: Integer): Integer;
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
  Result := Transmit(Button, Len);
  Button.ClickID := Own;
end;

// The buttons from ClickID to ClickMax that LFS has (BFN_CLEAR: all of this game's), a packet for those in a row there
function TLfsBaseGame.SendDelete(const Buttons: IS_BFN): Integer;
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
          Result := Result + Transmit(Part, SizeOf(Part));
        end;
      InRow := Wanted;
    end;
end;

// A click or a text typed (IS_BTC, IS_BTT: ClickID at the same place), with the program's own number
procedure TLfsBaseGame.ButtonUsed(const packet);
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

procedure TLfsBaseGame.SendNLI(Value: Integer);
begin
  FNodeLapInterval := iif(Value = 0, LfsInSimUpdateRateMs[FUpdateRate], Value);
  Commands.Small(SMALL_NLI, 1, FNodeLapInterval);
end;

procedure TLfsBaseGame.ProcessPacket(const packet);
begin
  if Assigned(FIDs) and (TLfsBuffer(packet)[1] in [ISP_BTC, ISP_BTT]) then
    begin
      ButtonUsed(packet);
      exit;
    end;
  case TLfsBuffer(packet)[1] of
    ISP_TINY:
      if IS_TINY(packet).SubT = TINY_NONE then // keep alive
        Commands.Tiny(TINY_NONE, 0);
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
  if not (TLfsBuffer(packet)[1] in [1..ISP_SET]) then exit;
  if OldSized(packet) then Widen(packet) else ProcessPacketEvents(packet);
end;

procedure TLfsBaseGame.SetUpdateRate(const Value: TLfsInSimUpdateRate);
begin
  if FUpdateRate = Value then exit;
  FUpdateRate := Value;
  if Active then SendNLI;
end;

function TLfsBaseGame.GetHost: boolean;
begin
  Result := not (AF_ISF_LOCAL in FFlags);
end;

procedure TLfsBaseGame.SetHost(const Value: boolean);
begin
  if Value then Exclude(FFlags, AF_ISF_LOCAL) else Include(FFlags, AF_ISF_LOCAL);
end;

// The property of a key: ConfigFile's Port is InSimPort
function TLfsBaseGame.PropertyOf(const Key: string): PPropInfo;
begin
  Result := GetPropInfo(Self, iif(SameText(Key, 'Port'), 'InSimPort', Key));
end;

procedure TLfsBaseGame.SetByText(const Key, Value, FileName: string);
var
  Info: PPropInfo;
begin
  Info := PropertyOf(Key);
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
      Error(Format('[ERROR] %s: %s=%s: %s', [ExtractFileName(FileName), Key, Value, E.Message]));
  end;
end;

procedure TLfsBaseGame.UseSettings(Lines: TStrings; const FileName: string);
var
  i: Integer;
begin
  for i := 0 to Lines.Count - 1 do
    SetByText(Lines.Names[i], Lines.ValueFromIndex[i], FileName);
end;

procedure TLfsBaseGame.GetSettings(const Keys: array of string; Lines: TStrings);
var
  Info: PPropInfo;
  Value: string;
  i: Integer;
begin
  for i := 0 to High(Keys) do
    begin
      Info := PropertyOf(Keys[i]);
      case Info^.PropType^^.Kind of
        // None is an empty value
        tkChar: Value := Trim(Char(GetOrdProp(Self, Info)));
        tkSet: Value := GetSetProp(Self, Info, true);
      else
        Value := GetPropValue(Self, string(Info^.Name));
      end;
      Lines.Add(Keys[i] + '=' + Value);
    end;
end;

procedure TLfsBaseGame.CopySettings(Source: TLfsBaseGame);
begin
  Flags := Source.Flags;
  Prefix := Source.Prefix;
  Version := Source.Version;
  UpdateRate := Source.UpdateRate;
  LfsFolder := Source.LfsFolder;
end;

procedure TLfsBaseGame.Assign(Source: TPersistent);
begin
  if Source is TLfsBaseGame then CopySettings(TLfsBaseGame(Source)) else inherited;
end;

procedure TLfsBaseGame.SendHello;
var
  Hello: IS_ISI;
begin
  // None of the last connection's
  IDs := FIDs;
  FAskedFlags := FFlags + LfsNeedFlags(Needs);
  if FWatchOnly then Exclude(FAskedFlags, AF_ISF_REQ_JOIN);
  FillChar(Hello, SizeOf(Hello), #0);
  Hello.InSimVer := FVersion;
  // The ordinal of each TLfsInSimISIFlag is its ISF_ bit number
  Hello.Flags := Word(FAskedFlags) and not (ISF_RES_0 or ISF_RES_1);
  Hello.ReqI := 1;
  Hello.Prefix := Byte(FPrefix);
  // interval is set in the ProcessPacket method with a SMALL_NLI
  Hello.Interval := 1000;
  FillHello(Hello);
  Send(ISP_ISI, Hello, SizeOf(Hello));
end;

procedure TLfsBaseGame.FillHello(var Hello: IS_ISI);
begin
end;

procedure TLfsBaseGame.Began;
begin
  FSizeReported := false;
  NeedsChanged;
  if not (csDestroying in ComponentState) then Notify(gnChanged);
end;

procedure TLfsBaseGame.Ended;
begin
  NeedsChanged;
  if csDestroying in ComponentState then exit;
  TellEnd;
  if Assigned(FOnDisconnect) then FOnDisconnect(Self);
end;

procedure TLfsBaseGame.NeedsChanged;
begin
end;

function TLfsBaseGame.OutPort(Kind: TLfsOutKind; out Opts: Word): Integer;
begin
  Opts := OSO_ALL;
  if Wanted(Kind) then Result := LfsOutPorts[Kind] else Result := 0;
end;

procedure TLfsBaseGame.SetTap(const Value: TLfsTap);
begin
  FTap := Value;
  FQueue.Tap := Value;
end;

procedure TLfsBaseGame.NeedLive(User: TComponent);
begin
end;

function TLfsBaseGame.GetIsHere: boolean;
begin
  Result := true;
end;

function TLfsBaseGame.Place: string;
begin
  Result := '';
end;

procedure TLfsBaseGame.LookForLfs(Told: TLfsReachedEvent);
begin
  Told(Self, true);
end;

procedure TLfsBaseGame.GiveUpLooking;
begin
end;

function TLfsBaseGame.GetActive: boolean;
begin
  Result := FActive;
end;

procedure TLfsBaseGame.SetActive(const Value: boolean);
begin
  if Value = FActive then exit;
  FActive := Value;
  if Value then
    begin
      FQueue.Open;
      FOpen := true;
      SendHello;
      Began;
      exit;
    end;
  Ended;
  Commands.Tiny(TINY_CLOSE, 0);
  FOpen := false;
  FQueue.Clear;
  if not (csDestroying in ComponentState) then Notify(gnChanged);
end;

function TLfsBaseGame.Transmit(var packet; PacketLen: Integer): Integer;
begin
  if Assigned(Tap) then Tap.Sent(packet, PacketLen);
  if FOpen then Result := PacketLen else Result := 0;
  if FOpen then Received(packet, PacketLen);
end;

procedure TLfsBaseGame.Received(const Packet; Len: Integer);
begin
  if Assigned(FOnSent) then FOnSent(Self, Packet, Len);
end;

procedure TLfsBaseGame.Put(Kind: TLfsInputKind; const Packet; Len: Integer; Opts: Word);
begin
  if not FOpen then exit;
  FQueue.Opts := Opts;
  FQueue.Add(Kind, Packet, Len);
end;

procedure TLfsBaseGame.Close;
var
  Nothing: Byte;
begin
  Nothing := 0;
  Put(ikInSim, Nothing, -1);
end;

procedure TLfsBaseGame.Process;
begin
  FQueue.Flush;
end;

procedure TLfsBaseGame.PacketCame(Kind: TLfsInputKind; const Packet; Size: Integer);
begin
  if Size < 0 then
    begin
      FOpen := false;
      Active := false;
    end
  else if Kind = ikInSim then
    ProcessPacket(Packet)
  else
    TakeOut(Kind, Packet, Size, FQueue.Opts);
end;

{ TLfsGame }

constructor TLfsGame.Create(AOwner: TComponent);
var
  Kind: TLfsOutKind;
begin
  inherited;
  FSocket := TLfsSocket.Create(Self, ikInSim, PacketCame, BatchDone, Error);
  for Kind := Low(Kind) to High(Kind) do
    FOuts[Kind] := TLfsSocket.Create(Self, Kind, OutCame, nil, Error);
  FOutGaugePort := LfsOutPorts[ikGauge];
  FOutSimPort := LfsOutPorts[ikSim];
  FOutSimOpts := OSO_ALL;
  FUseInSim := true;
  FInSimPort := LFS_INSIM_PORT;
  FIName := 'InSim';
end;

function TLfsGame.Socket: TLfsSocket;
begin
  Result := FSocket;
end;

procedure TLfsGame.SetActive(const Value: boolean);
begin
  FStreamedActive := Value and (csLoading in ComponentState);
  if (csLoading in ComponentState) or (Value = FActive) then exit;
  FActive := Value;
  if not Value then
    Deactivate
  else if not Activate then
    FActive := false;
end;

// Active from the form file, applied by the message loop, after the form is created: the events of the connection then
// find what its OnCreate set up. Not at design time
procedure TLfsGame.Loaded;
begin
  inherited;
  if not FStreamedActive then exit;
  if csDesigning in ComponentState then Active := true else LfsNewTimer(Self, Start, 1).Enabled := true;
end;

procedure TLfsGame.Start(Sender: TObject);
begin
  TLfsTimer(Sender).Enabled := false;
  // Not when the program set Active since
  if FStreamedActive then Active := true;
end;

procedure TLfsGame.OutCame(Kind: TLfsInputKind; const Packet; Size: Integer);
begin
  if Size >= 0 then TakeOut(Kind, Packet, Size, FOuts[Kind].Queue.Opts);
end;

// Received from an LFS on this computer on its own address alone: no question of the firewall's
procedure TLfsGame.OpenOut(Kind: TLfsOutKind);
const
  Here: array[boolean] of string = ('0.0.0.0', '127.0.0.1');
var
  Port: Integer;
begin
  if Kind = ikGauge then Port := FOutGaugePort else Port := FOutSimPort;
  FOuts[Kind].Queue.Opts := FOutSimOpts;
  if FromLfs then UseOutConfig(Kind, Port);
  if not FOuts[Kind].Open(Here[IsHere], Port) then Error(Format('[ERROR] Cannot bind %s:%d', [Here[IsHere], Port]));
end;

// As the running LFS sends it (cfg.txt); a warning when it does not, or to another computer
procedure TLfsGame.UseOutConfig(Kind: TLfsOutKind; var Port: Integer);
var
  Config: TLfsConfig;
  Name: string;
begin
  LfsReadConfig(Config);
  if Config.Folder = '' then exit;
  Name := LfsOutNames[Kind];
  if Config.Outs[Kind].Mode = 0 then
    Error(Format('[WARNING] %s is off in LFS (cfg.txt: %s Mode 0)', [Name, Name]))
  else if (Config.Outs[Kind].IP <> '') and not LfsIsLocalAddress(Config.Outs[Kind].IP) then
    Error(Format('[WARNING] LFS sends %s to %s, not to this computer (cfg.txt: %s IP)', [Name, Config.Outs[Kind].IP, Name]));
  if Config.Outs[Kind].Port > 0 then Port := Config.Outs[Kind].Port;
  FOuts[Kind].Queue.Opts := Config.OutSimOpts;
end;

function TLfsGame.IsLfs: boolean;
begin
  Result := true;
end;

{ TLfsButtonIDs }

constructor TLfsButtonIDs.Create(First, Last: Byte);
begin
  inherited Create;
  FFirst := First;
  FLast := Last;
end;

function TLfsButtonIDs.Take(User: TLfsBaseGame; ClickID, UCID: Byte): Integer;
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

procedure TLfsButtonIDs.Release(User: TLfsBaseGame);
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

function TLfsButtonIDs.UserOf(ID: Integer; out ClickID: Byte): TLfsBaseGame;
begin
  Result := nil;
  if (ID < 0) or (ID > CLICKID_MAX) then exit;
  Result := FUsers[ID];
  ClickID := FOwn[ID];
end;

function LfsInSimCommand(const Line: string; UCID: Byte; out Packet: IS_III): boolean;
const
  Word = '/i ';
begin
  Result := SameText(Copy(Line, 1, Length(Word)), Word);
  FillChar(Packet, SizeOf(Packet), 0);
  Packet.Size := SizeOf(Packet) div 4;
  Packet._Type := ISP_III;
  Packet.UCID := UCID;
  LfsSetStr(Packet.Msg, Copy(Line, Length(Word) + 1, MaxInt));
end;

function LfsTextSize(const Text: array of AnsiChar): Integer;
begin
  Result := (Length(LfsBytes(LfsStr(Text))) + 1 + 3) and not 3;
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

function TLfsGame.FromLfs: boolean;
begin
  Result := FAddress = '';
end;

// The InSim port the LFS running here opened (/insim)
function TLfsGame.FindPort: boolean;
var
  Config: TLfsConfig;
begin
  LfsReadConfig(Config);
  Result := Config.InSimPort > 0;
  if Result then
    FInSimPort := Config.InSimPort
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

function TLfsGame.ConfigFileName: string;
begin
  Result := FConfigFile;
  if (Result <> '') and (ExtractFilePath(Result) = '') then Result := ExtractFilePath(ParamStr(0)) + Result;
end;

function TLfsGame.UseConfigFile(const FileName: string): boolean;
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

procedure TLfsGame.GetServers(Names, Sections: TStrings);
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

// The section of the server Name as it is in the file, '' when there is none
function TLfsGame.SectionOf(const Name: string): string;
var
  Names, Sections: TStringList;
begin
  Result := '';
  Names := TStringList.Create;
  Sections := TStringList.Create;
  try
    GetServers(Names, Sections);
    if Names.IndexOf(Name) >= 0 then Result := Sections[Names.IndexOf(Name)];
  finally
    Sections.Free;
    Names.Free;
  end;
end;

procedure TLfsGame.GetServerKeys(const Name: string; Keys: TStrings);
var
  Ini: TIniFile;
  Section: string;
  i: Integer;
begin
  Section := SectionOf(Name);
  // Windows writes into a section's empty name: an access violation
  if Section = '' then exit;
  Ini := TIniFile.Create(ConfigFileName);
  try
    for i := 0 to High(LfsServerKeys) do
      if Ini.ValueExists(Section, LfsServerKeys[i]) then
        Keys.Add(LfsServerKeys[i] + '=' + Trim(Ini.ReadString(Section, LfsServerKeys[i], '')));
  finally
    Ini.Free;
  end;
end;

// The file in parts, a section each with the comments right above it: a server's stands where one of those named was, the
// next in the order of New, the rest at the end. Everything else stays as it is
procedure TLfsGame.ChangeServers(Old, New: TStrings);
const
  Other = -1; // not a server, or one not told of
  Gone = -2;
type
  TPart = record
    Text: AnsiString;
    At: Integer; // the server's place in New
  end;
var
  Parts: array of TPart;
  PartOf: array of Integer; // the part of each of New, -1 for a new one
  Names: TStringList;
  Before, Rest, Line, Above, Text: AnsiString;
  Header, Name: string;
  Same, Moved: boolean;
  Next, i, At: Integer;

  // The place in Old of a server of the file: of two with one name each has its own
  function PlaceOf(const Name: string): Integer;
  begin
    for Result := 0 to Old.Count - 1 do
      if SameText(Old[Result], Name) and (PartOf[Result] < 0) then exit;
    Result := Other;
  end;

  procedure AddPart(At: Integer; const Text: AnsiString);
  begin
    SetLength(Parts, Length(Parts) + 1);
    Parts[High(Parts)].At := At;
    Parts[High(Parts)].Text := Text;
  end;

  // Apart: an empty line before it, as it stood elsewhere, or what is before it did
  procedure Put(const Part: AnsiString; Apart: boolean);
  begin
    if (Text <> '') and (Text[Length(Text)] <> #10) then Text := Text + #13#10;
    if Apart and (Text <> '') and (Copy(Text, Length(Text) - 3, 4) <> #13#10#13#10) and
      (Copy(Text, Length(Text) - 1, 2) <> #10#10) then Text := Text + #13#10;
    Text := Text + Part;
  end;

  // The next one of New at the place of the part Slot, -1 for the end
  procedure PutNext(Slot: Integer);
  var
    WasMoved: boolean;
  begin
    WasMoved := Moved;
    Moved := PartOf[Next] <> Slot;
    if PartOf[Next] >= 0 then
      Put(Parts[PartOf[Next]].Text, Moved or WasMoved)
    else
      begin
        Moved := true;
        Put(AnsiString('[' + ServerSection + New[Next] + ']'#13#10), true);
      end;
    Inc(Next);
  end;

  procedure SkipGone;
  begin
    while (Next < New.Count) and (New[Next] = '') do Inc(Next);
  end;

begin
  Names := TStringList.Create;
  try
    GetServers(Names);
    Same := Old.Equals(New) and Names.Equals(New);
  finally
    Names.Free;
  end;
  if Same then exit;
  for i := 0 to New.Count - 1 do
    if (New[i] <> '') and (not LfsServerNameFits(New[i]) or (New.IndexOf(New[i]) < i)) then
      raise Exception.CreateFmt(WrongServer, [New[i]]);
  SetLength(PartOf, New.Count);
  for i := 0 to High(PartOf) do PartOf[i] := -1;
  Before := LfsFileBytes(ConfigFileName);
  Rest := Before;
  Above := '';
  AddPart(Other, '');
  while Rest <> '' do
    begin
      At := Pos(AnsiString(#10), Rest);
      if At = 0 then At := Length(Rest);
      Line := Copy(Rest, 1, At);
      Delete(Rest, 1, At);
      Header := Trim(string(Line));
      if Copy(Header, 1, 1) = ';' then
        begin
          Above := Above + Line;
          continue;
        end;
      if Copy(Header, 1, 1) = '[' then
        begin
          Name := ServerOf(Copy(Header, 2, Pos(']', Header) - 2));
          if Name = '' then At := Other else At := PlaceOf(Name);
          if (Name <> '') and (At < 0) and (New.IndexOf(Name) >= 0) then raise Exception.CreateFmt(WrongServer, [Name]);
          if At >= 0 then
            begin
              PartOf[At] := Length(Parts);
              if New[At] = '' then
                At := Gone
              else if New[At] <> Name then
                Line := AnsiString('[' + ServerSection + New[At] + ']'#13#10);
            end;
          AddPart(At, '');
        end;
      Parts[High(Parts)].Text := Parts[High(Parts)].Text + Above + Line;
      Above := '';
    end;
  Parts[High(Parts)].Text := Parts[High(Parts)].Text + Above;
  Text := '';
  Next := 0;
  Moved := false;
  for i := 0 to High(Parts) do
    if Parts[i].At >= 0 then
      begin
        SkipGone;
        PutNext(i);
      end
    else if Parts[i].At = Other then
      begin
        if Parts[i].Text <> '' then Put(Parts[i].Text, Moved);
        Moved := false;
      end;
  SkipGone;
  while Next < New.Count do
    begin
      PutNext(-1);
      SkipGone;
    end;
  if Text <> Before then LfsWriteFile(ConfigFileName, Text);
end;

// Its name written as in the file
procedure TLfsGame.SetServer(const Value: string);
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

procedure TLfsGame.RestoreServer(const Name: string);
begin
  try
    Server := Name;
  except
    on Exception do Server := '';
  end;
end;

function TLfsGame.KeptServerKey(const Key: string): string;
begin
  Result := Key;
  if ExtractFilePath(ConfigFile) <> '' then Result := Result + ' ' + ConfigFile;
end;

procedure TLfsGame.CopySettings(Source: TLfsBaseGame);
begin
  inherited;
  if not (Source is TLfsGame) then exit;
  Address := TLfsGame(Source).Address;
  InSimPort := TLfsGame(Source).InSimPort;
  AdminPassword := TLfsGame(Source).AdminPassword;
  IName := TLfsGame(Source).IName;
  AlertAddress := TLfsGame(Source).AlertAddress;
  // Between two that are LFS alone: what stands in the place of one in a test is told everything
  WatchOnly := Source.WatchOnly;
end;

procedure TLfsGame.CopyOwn(Source: TLfsGame);
begin
  if FOwn = nil then FOwn := TLfsGame.Create(nil);
  FOwn.CopySettings(Source);
end;

procedure TLfsGame.UseOwnSettings;
begin
  if FOwn = nil then CopyOwn(Self) else CopySettings(FOwn);
end;

// The Server's section is in the file still
function TLfsGame.HasSection: boolean;
begin
  Result := SameText(SectionOf(FServer), FServerSection);
end;

procedure TLfsGame.ReadConfigFile;
var
  Ini: TIniFile;
  Keys: TStringList;
begin
  if ConfigFileName = '' then exit;
  if FServerSection = '' then Server := '';
  Keys := TStringList.Create;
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
    GetServerKeys(FServer, Keys);
    UseSettings(Keys, ConfigFileName);
    // A list of Flags does not decide on it
    if Keys.IndexOfName('Host') < 0 then Host := FOwn.Host;
  finally
    Ini.Free;
    Keys.Free;
  end;
end;

procedure TLfsGame.WriteConfigKey(const Key, Value: string);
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

procedure TLfsGame.Assign(Source: TPersistent);
var
  Other: TLfsGame;
begin
  inherited;
  if not (Source is TLfsGame) then exit;
  Other := TLfsGame(Source);
  if Assigned(Other.FOwn) then CopyOwn(Other.FOwn);
  ConfigFile := Other.ConfigFile;
  FServer := Other.FServer;
  FServerSection := Other.FServerSection;
  FDataName := Other.FDataName;
end;

function TLfsGame.LfsToStart: string;
begin
  Result := '';
  if Active then exit;
  ReadConfigFile;
  if not FromLfs or (LfsRunningFolder <> '') then exit;
  if FLfsFolder <> '' then Result := IncludeTrailingPathDelimiter(FLfsFolder) + 'LFS.exe';
  if not FileExists(Result) then Result := LfsInstalledExe;
end;

procedure TLfsGame.LookForLfs(Told: TLfsReachedEvent);
var
  Config: TLfsConfig;
  Report: TLfsSocketErrorEvent;
begin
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
    Told(Self, LfsPortOpen(InSimPort))
  else
    FSocket.Reach(FAddress, FInSimPort, Told);
end;

function TLfsGame.Activate: boolean;
begin
  Result := true;
  if csDesigning in ComponentState then
    exit;
  ReadConfigFile;
  Result := not FUseInSim or OpenInSim;
  if Result then Began;
end;

function TLfsGame.OpenInSim: boolean;
begin
  Result := not FromLfs or FindPort;
  FSocket.Queue.SizeFactor := FSizeFactor;
  Result := Result and FSocket.Open(FAddress, FInSimPort);
  if Result then SendHello;
end;

procedure TLfsGame.FillHello(var Hello: IS_ISI);
begin
  LfsSetStr(Hello.IName, FIName);
  LfsSetStr(Hello.Admin, FAdminPassword);
end;

function TLfsGame.Transmit(var packet; PacketLen: Integer): Integer;
const
  ObjectsTime = 50; // ms allowed for a packet of objects to be worked off
begin
  if TLfsBuffer(packet)[1] = ISP_AXM then FObjectsDone := Max(FObjectsDone, LfsClockTime) + ObjectsTime;
  Result := FSocket.Send(packet, PacketLen);
end;

procedure TLfsGame.SetTap(const Value: TLfsTap);
var
  Kind: TLfsOutKind;
begin
  inherited;
  FSocket.Queue.Tap := Value;
  for Kind := Low(Kind) to High(Kind) do
    FOuts[Kind].Queue.Tap := Value;
end;

function TLfsGame.GetIsHere: boolean;
begin
  Result := LfsIsLocalAddress(FAddress);
end;

// ConfigFile says which one it is
function TLfsGame.Place: string;
begin
  Result := '';
  ReadConfigFile;
  if not FromLfs then Result := Format('%s:%d', [FAddress, FInSimPort]);
end;

procedure TLfsGame.GiveUpLooking;
begin
  FSocket.GiveUpReach;
end;

procedure TLfsGame.NeedsChanged;
var
  Kind: TLfsOutKind;
begin
  for Kind := Low(Kind) to High(Kind) do
    if not Wanted(Kind) then
      FOuts[Kind].Close
    else if not FOuts[Kind].IsOpen then
      OpenOut(Kind);
end;

function TLfsGame.OutPort(Kind: TLfsOutKind; out Opts: Word): Integer;
begin
  Opts := FOuts[Kind].Queue.Opts;
  if FOuts[Kind].IsOpen then Result := FOuts[Kind].Port else Result := 0;
end;

procedure TLfsGame.Deactivate;
const
  CloseMargin = 150; // ms
  CloseMost = 1500;
begin
  if csDesigning in ComponentState then
    exit;
  Ended;
  // LFS forgets the packets of objects it has not come to when the connection ends: a script's would stay on the track
  Sleep(EnsureRange(Round(FObjectsDone - LfsClockTime) + CloseMargin, 0, CloseMost));
  Commands.Tiny(TINY_CLOSE, 0);
  FSocket.Close;
  if not(csDestroying in ComponentState) then
    Notify(gnChanged);
end;

destructor TLfsGame.Destroy;
var
  Kind: TLfsOutKind;
begin
  FreeAndNil(FOwn);
  Active := false;
  inherited;
  // Last: who was linked to it is told of its end before, and may still ask whether it is active
  for Kind := Low(Kind) to High(Kind) do
    FOuts[Kind].Free;
  FSocket.Free;
end;

initialization

  randomize;
end.
