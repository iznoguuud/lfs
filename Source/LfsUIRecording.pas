{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsUIRecording;

{$INCLUDE .\LfsDefines.inc}

// The recording of a run of projects, for TLfsGamePlayer: what LFS sent, what was typed and switched at the program, and
// what the projects did, each with its moment (LfsClockMoment). It can begin at any time: it has then what is there by
// that time (TLfsUIRecordingState). It collects in memory, and a thread adds it to the file every FlushMinutes and at
// its end, so that a slow disk holds nothing up. The admin password and the players' IP addresses are not in it. Cars, the
// dashboard and the physics come some ten times a second, however often LFS sends them.
//
// The file: blocks packed with zlib, before each the bytes of its records, its packed bytes and its cars (three
// Cardinals). A program that is ended from outside loses what was not written yet. The cars of the IS_MCI packets, nearly
// all of a recording, are not in their records but stand behind all of these, as TLfsUICarColumns has them: zlib packs
// them to some 40 % of what it makes of the packets.
// The records, numbers as 7 bits a byte, the lowest first, bit 7: more follow
//   kind (a byte), project (a number), its moment, then the length of its data and the data
//   moment: hundredths of a ms since the last one, twice that and one more when Windows' time was set meanwhile: then
//   follow TLfsClockMoment's Shift and Zone, 8 bytes each. That of rkHead counts from 0, which is 1970 (UTC)
// A file can have several recordings, one behind the other, each from its rkHead on, the first record of a block.

interface

uses
  Windows, Messages, SysUtils, Classes, Math, ZLib, InSim, LfsTypes, LfsClock, LfsConfig, LfsQueue, LfsGame, LfsUI;

const
  LfsUIRecordingExt = '.lfsrec';
  // Beside the programs, for the recordings of all of them, unless another folder is chosen (LfsUIRecordingsIn)
  LfsUIRecordingsFolder = '.recordings\';
  LfsUIFlushMinutes = 1; // unless another FlushMinutes is set

type
  TLfsUIRecordKind = (
    rkHead, // the first one of a recording, lines name=value: format, made, server
    rkConnect, // connected to LFS; LfsUIConnectionText
    rkState, // ... it was already, as the recording began: what is there follows
    rkInSim, rkOutGauge, rkOutSim, // a packet, '' the end of the connection. OutSim: Project is its Opts
    rkEnd, // disconnected
    rkNamed, // a project is among those of the run, or got another file: its name; '' once it is none of them
    rkSwitch, // ... on ('1') or off
    rkReload, // ... read again
    rkTyped, // a line typed at the program
    rkSent, rkLog, rkFailed); // what the projects did: a packet to LFS, a script's line, an error

const
  // Another one when a recording is written otherwise
  LfsUIRecordingFormat = '3';

type
  TLfsUIRecord = class
    Kind: TLfsUIRecordKind;
    Moment: TLfsClockMoment;
    Project: Integer; // its number (TLfsUIProjectRun.Number)
    Data: AnsiString;
    // To be read, without colours: LFS's text in a packet, from this byte on (0: the first); the data of one that is text
    function PacketText(From: Integer): string;
    function DataText: string;
    // ... of one that is the program's own
    function PlainText: string;
  end;

  // A CompCar by the size of its numbers
  TLfsUICarNumbers = packed record
    Laps: array[0..1] of Word;
    Bytes: array[0..3] of Byte;
    Places: array[0..2] of Integer;
    Turns: array[0..3] of Word;
  end;

  // The cars of a block's IS_MCI packets, in small numbers: what each does otherwise than foretold from its last two
  // updates in the block, so a block is read without those before it. They are written by columns: the first byte of
  // every car, then the second one of every car ...
  TLfsUICarColumns = class
  private
    FRows: TLfsByteArray; // a TLfsUICarNumbers for each car
    FCount: Integer;
    FAt: Integer; // the next one for Get
    FSeen: array[Byte] of record // by PLID
      Known: boolean;
      Last, Before: TLfsUICarNumbers;
    end;
    FNext: array[Byte] of Byte; // the PLID that came after this one
    FCar: Byte; // the last PLID
    function Foretold(PLID: Byte): TLfsUICarNumbers;
    procedure Seen(const Car: TLfsUICarNumbers);
  public
    procedure Clear;
    // Cars: CompCar records
    procedure Put(const Cars; Count: Integer);
    // The next ones, in the order they were put. An exception when there are not so many
    procedure Get(var Cars; Count: Integer);
    procedure Save(Stream: TStream);
    procedure Load(const Columns: AnsiString);
    function Size: Integer; // in bytes
    property Count: Integer read FCount;
  end;

  TLfsUIRecordPut = procedure(Kind: TLfsUIRecordKind; Project: Integer; const Data: AnsiString) of object;

  // What is there now by the records so far, for a recording that begins now: the connection, the race, who is on the
  // server and on the track, the buttons on the screens, the projects
  TLfsUIRecordingState = class
  private
    FNames: TStringList; // the projects' by their numbers
    FConnected: boolean;
    FConnection: AnsiString; // LfsUIConnectionText
    FRace: AnsiString; // the last IS_STA
    FPlayers: array[Byte] of AnsiString; // IS_NCN by UCID
    FCars: array[Byte] of AnsiString; // IS_NPL by PLID
    FButtons: TLfsShownButtons;
    procedure Forget;
    procedure ForgetCars;
    procedure TakePacket(const Data: AnsiString);
  public
    constructor Create;
    destructor Destroy; override;
    procedure Take(Kind: TLfsUIRecordKind; Project: Integer; const Data: AnsiString);
    // As records, in an order in which they can be read
    procedure Tell(Put: TLfsUIRecordPut);
    property Connected: boolean read FConnected;
  end;

  // Follows a game, from before it connects or at any time, and writes recordings of it, each from StartFile to StopFile
  TLfsUIRecordingWriter = class(TLfsTap)
  private
    FMade, FServer: string;
    FGame: TLfsBaseGame;
    FState: TLfsUIRecordingState;
    FFile: TFileStream; // nil: none is written
    FBlock: TLfsByteArray;
    FCount: Integer; // bytes of it
    FCars: TLfsUICarColumns; // its cars
    FPending: TMemoryStream; // the blocks that are not in the file yet
    FFlush: TThread; // TFlush, writes those before; nil: none does
    FWindow: HWND; // it tells here that it is done
    FLast: TLfsClockMoment;
    FEnded: Int64; // Ticks as the last block ended ...
    FFlushed: Int64; // ... and as they went to the file last
    FFlushMinutes: Integer;
    FFailed: boolean; // the last flush did: told already
    FTryAt: Int64; // LfsClockMoment's Ticks at which a file that could not be made is wanted again, 0: none is
    FOffset: Int64; // from LfsClockMoment's Ticks to the recording's
    FDay: Integer; // of the file, as TDateTime has it
    FDue: array[TLfsInputKind] of Int64; // Ticks at which the next cars, dashboard and physics are to be taken
    FCarsTaken: boolean; // those of the car update that LFS is sending
    FCarsEnded: boolean; // the last packet was the end of one
    FOnProblem: TLfsLogEvent;
    FOnNeedFile, FOnEnds: TNotifyEvent;
    function Now: TLfsClockMoment;
    function Interval: Int64;
    procedure OpenFile(const FileName: string);
    procedure Put(const Data; Size: Integer);
    procedure PutNumber(Value: Int64);
    procedure PutRecord(Kind: TLfsUIRecordKind; Project: Integer; const Data: AnsiString; const Moment: TLfsClockMoment);
    procedure PutState(Kind: TLfsUIRecordKind; Project: Integer; const Data: AnsiString);
    procedure EndBlock;
    procedure Flush(Last: boolean);
    procedure WndProc(var Message: TMessage);
    function IsDue(Kind: TLfsInputKind): boolean;
    function TakesCars(const Packet: IS_MCI): boolean;
    procedure Connects;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Taken(Kind: TLfsInputKind; Opts: Word; const Packet; Len: Integer); override;
    procedure Sent(const Packet; Len: Integer); override;
    // The game whose packets it gets, with its OutGauge and OutSim; nil: no more. One that is connected is asked who is
    // there
    procedure Follow(Game: TLfsBaseGame);
    procedure Note(Kind: TLfsUIRecordKind; Project: Integer = 0; const Data: AnsiString = '');
    // Behind what is in the file, when it is there. An exception when it cannot be made, is none of this format, or
    // another program writes it. What cannot be written later is told (OnProblem) and tried again with the
    // next flush
    procedure StartFile(const FileName: string);
    procedure StopFile;
    function Writes: boolean;
    // Waits until what was recorded, up to the last block, is in the file
    procedure Finish;
    // The run is over: nothing more comes until the next connection
    procedure RunEnded;
    // The program that records, with its version
    property Made: string read FMade write FMade;
    // How long it collects in memory before it is written
    property FlushMinutes: Integer read FFlushMinutes write FFlushMinutes;
    // The server of what is recorded, as server.ini names it; before there is any that of the game
    function Server: string;
    // There is a connection to record
    function Connected: boolean;
    // Of the next record
    class function Today: TDateTime;
    // Time for StartFile: the game is connected and nothing of it noted yet, another day has come than the one the file
    // began, or none could be made some FlushMinutes ago
    property OnNeedFile: TNotifyEvent read FOnNeedFile write FOnNeedFile;
    // The game is connected no more, or the run is over
    property OnEnds: TNotifyEvent read FOnEnds write FOnEnds;
    property OnProblem: TLfsLogEvent read FOnProblem write FOnProblem;
  end;

  // A place of a recording to read on from: a block of the file
  TLfsUIRecordingMark = record
    Position: Int64;
    Before: TLfsClockMoment; // of the last record before it
  end;

  TLfsUIRecordingHead = record
    Made: string; // the program that made it, with its version
    Server: string; // as server.ini names it
  end;

  // Reads one
  TLfsUIRecording = class
  private
    FRead: array[0..7] of record // the last blocks, unpacked: steps back and forth read the same ones again
      Position, Behind: Int64; // of the block in the file, and of the one after it
      Block, Cars: AnsiString; // Block '': none yet
    end;
    FOldest: Integer; // of FRead, the next to be another
    FFile: TFileStream;
    FMark: TLfsUIRecordingMark;
    FBlock: AnsiString;
    FCars: TLfsUICarColumns; // its cars
    FAt: Integer; // up to where it was read
    FLast: TLfsClockMoment;
    function ReadBlock: boolean;
    procedure Get(var Data; Size: Integer);
    function GetNumber: Int64;
  public
    constructor Create(const FileName: string);
    destructor Destroy; override;
    // Its first record. An exception for a file that is no recording, or one of another format
    function ReadHead: TLfsUIRecordingHead;
    // The next record, the caller's; nil at the end. An exception for a file that is none
    function Next: TLfsUIRecord;
    // Where the last whole block ends: one that a program could not write to its end is behind it
    function WholeSize: Int64;
    // The block the last record came from, some 4 s of a run at most, and back to one: Next gives its first record
    property Mark: TLfsUIRecordingMark read FMark;
    procedure ReturnTo(const Mark: TLfsUIRecordingMark);
  end;

// What the player needs to know of Game as it connects: the version of its packets, LFS's folder; and back, as name=value
function LfsUIConnectionText(Game: TLfsBaseGame): AnsiString;
procedure LfsUIReadConnection(const Text: AnsiString; Lines: TStrings);
// An exception: what was read is none
procedure LfsUIRecordingDamaged;
// A record's packet; what it lacks of a whole one is 0
procedure LfsUIRecordedPacket(const Data: AnsiString; out Packet: TLfsBuffer);
// The folder that has the recordings of all runs, whole and with a backslash at its end: Folder, from the program's
// folder; for '' LfsUIRecordingsFolder
function LfsUIRecordingsIn(const Folder: string): string;

implementation

const
  BlockSize = 1 shl 18; // bytes a block has at least, unless it is
  BlockTime = 4 * LfsTicks; // ... so old: a shorter one packs worse, a longer one makes a jump slower
  BlockMost = 1 shl 28; // more than one of a recording ever has
  MostProjects = 10000; // a project's number is less, and so are OutSim's Opts
  MostPending = 1 shl 28; // bytes that wait for a disk that takes none: the recording ends then
  WM_FLUSHED = WM_APP + 1; // LParam: the thread

type
  TBlockHead = packed record
    Size, Zipped, Cars: Cardinal;
  end;

  // Writes Data, its own, behind what is in Target, and with Last ends that too. After a Problem Target is as before
  TFlush = class(TThread)
  private
    FTarget: TFileStream;
    FData: TMemoryStream;
    FLast: boolean;
    FWindow: HWND;
    FProblem: string;
  protected
    procedure Execute; override;
  public
    constructor Create(Target: TFileStream; Data: TMemoryStream; Last: boolean; Window: HWND);
    destructor Destroy; override;
  end;

procedure LfsUIRecordingDamaged;
begin
  raise Exception.Create('This is no recording, or it is damaged');
end;

procedure LfsUIRecordedPacket(const Data: AnsiString; out Packet: TLfsBuffer);
begin
  FillChar(Packet, SizeOf(Packet), 0);
  Move(PAnsiChar(Data)^, Packet, Min(Length(Data), SizeOf(Packet)));
end;

function LfsUIConnectionText(Game: TLfsBaseGame): AnsiString;
var
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  try
    Game.GetSettings(['Version', 'LfsFolder'], Lines);
    Result := LfsToUtf8(Lines.Text);
  finally
    Lines.Free;
  end;
end;

procedure LfsUIReadConnection(const Text: AnsiString; Lines: TStrings);
var
  i: Integer;
begin
  Lines.Text := LfsFromUtf8(PAnsiChar(Text), Length(Text));
  // It can come from anybody: a look into a folder of another computer would log in there
  for i := Lines.Count - 1 downto 0 do
    if SameText(Trim(Lines.Names[i]), 'LfsFolder') and
      (Pos('//', StringReplace(Trim(Lines.ValueFromIndex[i]), '\', '/', [rfReplaceAll])) = 1) then Lines.Delete(i);
end;

function LfsUIRecordingsIn(const Folder: string): string;
begin
  Result := IncludeTrailingPathDelimiter(LfsProgramFile(iif(Folder = '', LfsUIRecordingsFolder, Folder)));
end;

{ TLfsUIRecord }

function TLfsUIRecord.PacketText(From: Integer): string;
begin
  Result := LfsColorless(LfsFromBytes(AnsiString(PAnsiChar(Copy(Data, From + 1, MaxInt)))));
end;

function TLfsUIRecord.DataText: string;
begin
  Result := LfsColorless(LfsTextFromUtf8(PAnsiChar(Data), Length(Data)));
end;

function TLfsUIRecord.PlainText: string;
begin
  Result := LfsFromUtf8(PAnsiChar(Data), Length(Data));
end;

{ TLfsUICarColumns }

const
  CarSize = SizeOf(TLfsUICarNumbers);
  // IS_MCI without its cars
  CarsHead = SizeOf(IS_MCI) - MCI_MAX_CARS * SizeOf(CompCar);

// How many cars the packet has when it is an IS_MCI, whole; else 0
function CarsOf(Kind: TLfsUIRecordKind; const Packet: AnsiString): Integer;
begin
  Result := 0;
  if (Kind = rkInSim) and (Length(Packet) > CarsHead) and (Byte(Packet[2]) = ISP_MCI) and
    (Length(Packet) = CarsHead + Byte(Packet[4]) * CarSize) then Result := Byte(Packet[4]);
end;

// Of LfsFolded
function Unfolded(Value: Cardinal): Integer;
begin
  Result := Integer(Value shr 1);
  if Value and 1 <> 0 then Result := not Result;
end;

// Rows of Columns bytes each, from From to Into: there as Columns rows of Rows bytes
procedure Transpose(const From; var Into; Rows, Columns: Integer);
var
  Row, Column: Integer;
  Source, Target: PByte;
begin
  Source := @From;
  for Row := 0 to Rows - 1 do
    begin
      Target := @Into;
      Inc(Target, Row);
      for Column := 0 to Columns - 1 do
        begin
          Target^ := Source^;
          Inc(Source);
          Inc(Target, Rows);
        end;
    end;
end;

procedure TLfsUICarColumns.Clear;
begin
  FCount := 0;
  FAt := 0;
  FCar := 0;
  FillChar(FSeen, SizeOf(FSeen), 0);
  FillChar(FNext, SizeOf(FNext), 0);
end;

// Places, speed and directions go on as they changed last, all else stays. A number too large for its size wraps round,
// the same way in Put and Get
function TLfsUICarColumns.Foretold(PLID: Byte): TLfsUICarNumbers;
var
  i: Integer;
begin
  Result := FSeen[PLID].Last;
  with FSeen[PLID] do
    begin
      for i := 0 to High(Result.Places) do Result.Places[i] := 2 * Last.Places[i] - Before.Places[i];
      for i := 0 to High(Result.Turns) - 1 do Result.Turns[i] := Word(2 * Last.Turns[i] - Before.Turns[i]);
    end;
end;

procedure TLfsUICarColumns.Seen(const Car: TLfsUICarNumbers);
begin
  FNext[FCar] := Car.Bytes[0];
  FCar := Car.Bytes[0];
  with FSeen[FCar] do
    begin
      if Known then Before := Last else Before := Car;
      Last := Car;
      Known := true;
    end;
end;

procedure TLfsUICarColumns.Put(const Cars; Count: Integer);
var
  Car, Row: ^TLfsUICarNumbers;
  Guess: TLfsUICarNumbers;
  i, j: Integer;
begin
  LfsReserve(FRows, (FCount + Count) * CarSize, BlockSize);
  Car := @Cars;
  for i := 1 to Count do
    begin
      Row := @FRows[FCount * CarSize];
      Guess := Foretold(Car.Bytes[0]);
      Row.Bytes[0] := Car.Bytes[0] xor FNext[FCar];
      for j := 1 to High(Row.Bytes) do Row.Bytes[j] := Byte(LfsFolded(ShortInt(Car.Bytes[j] - Guess.Bytes[j])));
      for j := 0 to High(Row.Laps) do Row.Laps[j] := Word(LfsFolded(SmallInt(Car.Laps[j] - Guess.Laps[j])));
      for j := 0 to High(Row.Places) do Row.Places[j] := Integer(LfsFolded(Car.Places[j] - Guess.Places[j]));
      for j := 0 to High(Row.Turns) do Row.Turns[j] := Word(LfsFolded(SmallInt(Car.Turns[j] - Guess.Turns[j])));
      Seen(Car^);
      Inc(FCount);
      Inc(Car);
    end;
end;

procedure TLfsUICarColumns.Get(var Cars; Count: Integer);
var
  Car, Row: ^TLfsUICarNumbers;
  Guess: TLfsUICarNumbers;
  i, j: Integer;
begin
  if Count > FCount - FAt then LfsUIRecordingDamaged;
  Car := @Cars;
  for i := 1 to Count do
    begin
      Row := @FRows[FAt * CarSize];
      Car.Bytes[0] := Row.Bytes[0] xor FNext[FCar];
      Guess := Foretold(Car.Bytes[0]);
      for j := 1 to High(Row.Bytes) do Car.Bytes[j] := Byte(Guess.Bytes[j] + Unfolded(Row.Bytes[j]));
      for j := 0 to High(Row.Laps) do Car.Laps[j] := Word(Guess.Laps[j] + Unfolded(Row.Laps[j]));
      for j := 0 to High(Row.Places) do Car.Places[j] := Guess.Places[j] + Unfolded(Cardinal(Row.Places[j]));
      for j := 0 to High(Row.Turns) do Car.Turns[j] := Word(Guess.Turns[j] + Unfolded(Row.Turns[j]));
      Seen(Car^);
      Inc(FAt);
      Inc(Car);
    end;
end;

function TLfsUICarColumns.Size: Integer;
begin
  Result := FCount * CarSize;
end;

procedure TLfsUICarColumns.Save(Stream: TStream);
var
  Columns: TLfsByteArray;
begin
  if FCount = 0 then exit;
  SetLength(Columns, Size);
  Transpose(FRows[0], Columns[0], FCount, CarSize);
  Stream.WriteBuffer(Columns[0], Size);
end;

procedure TLfsUICarColumns.Load(const Columns: AnsiString);
begin
  Clear;
  if Columns = '' then exit;
  FCount := Length(Columns) div CarSize;
  LfsReserve(FRows, Size, BlockSize);
  Transpose(Columns[1], FRows[0], CarSize, FCount);
end;

{ TLfsUIRecordingState }

constructor TLfsUIRecordingState.Create;
begin
  inherited;
  FNames := TStringList.Create;
  FButtons := TLfsShownButtons.Create;
end;

destructor TLfsUIRecordingState.Destroy;
begin
  FButtons.Free;
  FNames.Free;
  inherited;
end;

procedure TLfsUIRecordingState.ForgetCars;
var
  i: Integer;
begin
  for i := 0 to High(FCars) do
    FCars[i] := '';
end;

procedure TLfsUIRecordingState.Forget;
var
  i: Integer;
begin
  FConnected := false;
  FRace := '';
  for i := 0 to High(FPlayers) do
    FPlayers[i] := '';
  ForgetCars;
  FButtons.Clear;
end;

procedure TLfsUIRecordingState.Take(Kind: TLfsUIRecordKind; Project: Integer; const Data: AnsiString);
begin
  case Kind of
    rkConnect:
      begin
        Forget;
        FConnected := true;
        FConnection := Data;
      end;
    rkEnd: Forget;
    rkInSim: if Data = '' then Forget else TakePacket(Data);
    rkNamed:
      begin
        while FNames.Count <= Project do FNames.Add('');
        FNames[Project] := string(Data);
      end;
    rkSent: if Length(Data) >= SizeOf(IS_BFN) then FButtons.Take(PAnsiChar(Data)^, Length(Data));
  end;
end;

// Kept as LFS answers a request for them (ReqI): nobody comes as the recording begins
procedure TLfsUIRecordingState.TakePacket(const Data: AnsiString);
var
  Packet: TLfsBuffer;
  i: Integer;

  function Answer: AnsiString;
  begin
    Result := Data;
    UniqueString(Result);
    Result[3] := #1;
  end;

  // The player has a new name
  procedure Rename(var Data: AnsiString; const Named: IS_CPR);
  begin
    if Data = '' then exit;
    UniqueString(Data);
    if Byte(Data[2]) = ISP_NCN then
      Move(Named.PName, IS_NCN(Pointer(PAnsiChar(Data))^).PName, SizeOf(Named.PName))
    else
      with IS_NPL(Pointer(PAnsiChar(Data))^) do
        if (UCID = Named.UCID) and (PType and PTYPE_AI = 0) then Move(Named.PName, PName, SizeOf(Named.PName));
  end;

begin
  if Byte(Data[2]) in [ISP_MCI, ISP_NLP, ISP_AII] then exit;
  LfsUIRecordedPacket(Data, Packet);
  case Packet[1] of
    ISP_NCN:
      begin
        if Packet[2] = 0 then FButtons.TakeAway(Packet[3]);
        if Length(Data) >= SizeOf(IS_NCN) then FPlayers[Packet[3]] := Answer;
      end;
    ISP_CNL:
      begin
        FPlayers[Packet[3]] := '';
        FButtons.TakeAway(Packet[3]);
      end;
    ISP_CPR:
      begin
        Rename(FPlayers[Packet[3]], IS_CPR(Pointer(@Packet)^));
        for i := 0 to High(FCars) do
          Rename(FCars[i], IS_CPR(Pointer(@Packet)^));
      end;
    ISP_NPL: if (Length(Data) >= SizeOf(IS_NPL)) and (IS_NPL(Pointer(@Packet)^).NumP > 0) then FCars[Packet[3]] := Answer;
    ISP_PLL: FCars[Packet[3]] := '';
    ISP_RST: if Packet[2] = 0 then ForgetCars; // ReqI: else an answer to a request, not a start
    ISP_TINY: if Packet[3] in [TINY_REN, TINY_CLR] then ForgetCars;
    ISP_STA: FRace := Data;
    ISP_BFN: if Packet[3] = BFN_USER_CLEAR then FButtons.TakeAway(Packet[4]);
  end;
end;

procedure TLfsUIRecordingState.Tell(Put: TLfsUIRecordPut);
var
  Button: TLfsShownButton;
  i: Integer;
begin
  for i := 0 to FNames.Count - 1 do
    if FNames[i] <> '' then Put(rkNamed, i, AnsiString(FNames[i]));
  if not FConnected then exit;
  Put(rkState, 0, FConnection);
  if FRace <> '' then Put(rkInSim, 0, FRace);
  for i := 0 to High(FPlayers) do
    if FPlayers[i] <> '' then Put(rkInSim, 0, FPlayers[i]);
  for i := 0 to High(FCars) do
    if FCars[i] <> '' then Put(rkInSim, 0, FCars[i]);
  for i := 0 to FButtons.Count - 1 do
    begin
      Button := TLfsShownButton(FButtons[i]);
      Put(rkSent, 0, LfsButtonPacket(Button, Button.UCID));
    end;
end;

{ TFlush }

constructor TFlush.Create(Target: TFileStream; Data: TMemoryStream; Last: boolean; Window: HWND);
begin
  FTarget := Target;
  FData := Data;
  FLast := Last;
  FWindow := Window;
  inherited Create(false);
end;

destructor TFlush.Destroy;
begin
  inherited; // waits for its end
  if FLast then FTarget.Free;
  FData.Free;
end;

procedure TFlush.Execute;
var
  Before: Int64;
begin
  Before := FTarget.Position;
  if FTarget.Write(FData.Memory^, FData.Size) < FData.Size then
    begin
      FProblem := SysErrorMessage(GetLastError);
      SetFilePointer(FTarget.Handle, Before, nil, FILE_BEGIN);
      SetEndOfFile(FTarget.Handle);
    end;
  if FLast then FreeAndNil(FTarget);
  PostMessage(FWindow, WM_FLUSHED, 0, LPARAM(Self));
end;

{ TLfsUIRecordingWriter }

constructor TLfsUIRecordingWriter.Create;
begin
  inherited;
  FState := TLfsUIRecordingState.Create;
  FCars := TLfsUICarColumns.Create;
  FPending := TMemoryStream.Create;
  FFlushMinutes := LfsUIFlushMinutes;
  FCarsEnded := true;
end;

destructor TLfsUIRecordingWriter.Destroy;
begin
  Follow(nil);
  StopFile;
  Finish;
  if FWindow <> 0 then Classes.DeallocateHWnd(FWindow);
  FPending.Free;
  FCars.Free;
  FState.Free;
  inherited;
end;

procedure TLfsUIRecordingWriter.Follow(Game: TLfsBaseGame);
begin
  if Assigned(FGame) then FGame.Tap := nil;
  FGame := Game;
  if FGame = nil then exit;
  FGame.Tap := Self;
  if not FGame.Active then exit;
  Connects;
  FGame.Commands.Tiny(TINY_NCN, 1);
  FGame.Commands.Tiny(TINY_NPL, 1);
  FGame.Commands.Tiny(TINY_SST, 1);
end;

function TLfsUIRecordingWriter.Server: string;
begin
  Result := FServer;
  if (Result = '') and Assigned(FGame) then Result := FGame.DataName;
end;

function TLfsUIRecordingWriter.Connected: boolean;
begin
  Result := FState.Connected;
end;

procedure TLfsUIRecordingWriter.Connects;
begin
  FServer := FGame.DataName;
  if Assigned(FOnNeedFile) then FOnNeedFile(Self);
  Note(rkConnect, 0, LfsUIConnectionText(FGame));
end;

// By a grid of its own, so that updates that come a little sooner or later than ten times a second are all taken
function TLfsUIRecordingWriter.IsDue(Kind: TLfsInputKind): boolean;
const
  Every = LfsTicks div 10;
  Early = Every div 3;
var
  Now: Int64;
begin
  Now := LfsClockMoment.Ticks;
  // None for long, or another clock than before (LfsClockSimulate)
  if (Now > FDue[Kind] + Every) or (Now < FDue[Kind] - 2 * Every) then FDue[Kind] := Now;
  Result := Now >= FDue[Kind] - Early;
  if Result then Inc(FDue[Kind], Every);
end;

// An update of many cars comes in several packets: all of them or none
function TLfsUIRecordingWriter.TakesCars(const Packet: IS_MCI): boolean;
begin
  if FCarsEnded or (Packet.Info[0].Info and CCI_FIRST <> 0) then FCarsTaken := IsDue(ikInSim);
  FCarsEnded := (Packet.NumC = 0) or (Packet.NumC > MCI_MAX_CARS) or
    (Packet.Info[Packet.NumC - 1].Info and CCI_LAST <> 0);
  Result := FCarsTaken;
end;

procedure TLfsUIRecordingWriter.Taken(Kind: TLfsInputKind; Opts: Word; const Packet; Len: Integer);
const
  Kinds: array[TLfsInputKind] of TLfsUIRecordKind = (rkInSim, rkOutGauge, rkOutSim);
var
  Data: AnsiString;
begin
  Data := '';
  if Len > 0 then
    begin
      if not FState.Connected then Connects;
      if Kind <> ikInSim then
        begin
          if not IsDue(Kind) then exit;
        end
      else if (TLfsBuffer(Packet)[1] = ISP_MCI) and not TakesCars(IS_MCI(Packet)) then exit;
      SetString(Data, PAnsiChar(@Packet), Len);
      if (Kind = ikInSim) and (Len = SizeOf(IS_NCI)) and (Data[2] = AnsiChar(ISP_NCI)) then
        IS_NCI(Pointer(PAnsiChar(Data))^).IPAddress := 0;
    end;
  Note(Kinds[Kind], iif(Kind = ikSim, Opts, 0), Data);
  if (Kind = ikInSim) and (Len <= 0) then RunEnded;
end;

// Not the one with the admin password, nor what is asked for the window over LFS: a player shows none
procedure TLfsUIRecordingWriter.Sent(const Packet; Len: Integer);
var
  Bytes: TLfsBuffer absolute Packet;
  Data: AnsiString;
begin
  if (Bytes[1] = ISP_ISI) or (Bytes[1] = ISP_TINY) and (Bytes[3] = TINY_SST) then exit;
  SetString(Data, PAnsiChar(@Packet), Len);
  Note(rkSent, 0, Data);
end;

procedure TLfsUIRecordingWriter.RunEnded;
begin
  if Assigned(FOnEnds) then FOnEnds(Self);
end;

{ ... its file }

function TLfsUIRecordingWriter.Writes: boolean;
begin
  Result := Assigned(FFile);
end;

function TLfsUIRecordingWriter.Now: TLfsClockMoment;
begin
  Result := LfsClockMoment;
  Inc(Result.Ticks, FOffset);
  Dec(Result.Shift, FOffset div 100);
end;

class function TLfsUIRecordingWriter.Today: TDateTime;
begin
  Result := Int(LfsClockDate(LfsClockMoment));
end;

function TLfsUIRecordingWriter.Interval: Int64;
begin
  Result := Int64(FFlushMinutes) * SecsPerMin * LfsTicks;
end;

// Held against other writers first, then looked at
procedure TLfsUIRecordingWriter.OpenFile(const FileName: string);
var
  There: TLfsUIRecording;
begin
  if not FileExists(FileName) then TFileStream.Create(FileName, fmCreate).Free;
  FFile := TFileStream.Create(FileName, fmOpenReadWrite or fmShareDenyWrite);
  if FFile.Size = 0 then exit;
  There := TLfsUIRecording.Create(FileName);
  try
    There.ReadHead;
    FFile.Size := There.WholeSize;
  finally
    There.Free;
  end;
  FFile.Position := FFile.Size;
end;

// What it begins with is in the file at once: a program that ends too soon leaves one that can be read
procedure TLfsUIRecordingWriter.StartFile(const FileName: string);
begin
  StopFile;
  // It can be the same file
  Finish;
  if FWindow = 0 then FWindow := LfsNewWindow(WndProc);
  ForceDirectories(ExtractFilePath(FileName));
  try
    OpenFile(FileName);
    FFailed := false;
    FOffset := LfsClockMoment.Shift * 100;
    FDay := Trunc(Today);
    FillChar(FLast, SizeOf(FLast), 0);
    PutRecord(rkHead, 0, LfsToUtf8(Format('format=%s'#10'made=%s'#10'server=%s', [LfsUIRecordingFormat, FMade, Server])),
      Now);
    FState.Tell(PutState);
    FFlushed := FLast.Ticks;
    EndBlock;
    FFile.WriteBuffer(FPending.Memory^, FPending.Size);
    FPending.Clear;
  except
    FreeAndNil(FFile);
    FPending.Clear;
    FCount := 0;
    FCars.Clear;
    FTryAt := LfsClockMoment.Ticks + Interval;
    raise;
  end;
end;

procedure TLfsUIRecordingWriter.StopFile;
begin
  FTryAt := 0;
  if FFile = nil then exit;
  EndBlock;
  Flush(true);
end;

// The one before is done since long, but on a disk that hangs
procedure TLfsUIRecordingWriter.Flush(Last: boolean);
begin
  Finish;
  if FFile = nil then exit;
  FFlush := TFlush.Create(FFile, FPending, Last, FWindow);
  if Last then FFile := nil;
  FPending := TMemoryStream.Create;
  FFlushed := FLast.Ticks;
end;

procedure TLfsUIRecordingWriter.Finish;
var
  Done: TFlush;
  Text: string;
begin
  if FFlush = nil then exit;
  Done := TFlush(FFlush);
  Done.WaitFor;
  FFlush := nil;
  try
    if Done.FProblem = '' then
      begin
        if FFailed and Assigned(FOnProblem) then FOnProblem(Self, 'The recording is written again, nothing is lost', lkPlain);
        FFailed := false;
        exit;
      end;
    Text := 'The recording could not be written';
    if FFile = nil then
      Text := Text + ' to its end'
    else if Done.FData.Size + FPending.Size > MostPending then
      begin
        Text := Text + ' and ends here';
        FreeAndNil(FFile);
        FPending.Clear;
        FTryAt := LfsClockMoment.Ticks + Interval;
      end
    else
      begin
        // With what came meanwhile, for the next flush
        Done.FData.Position := Done.FData.Size;
        Done.FData.WriteBuffer(FPending.Memory^, FPending.Size);
        FPending.Free;
        FPending := Done.FData;
        Done.FData := nil;
        // Not again every minute
        if FFailed then exit;
        FFailed := true;
        Text := Text + '. It is kept in memory and tried again';
      end;
    if Assigned(FOnProblem) then FOnProblem(Self, Text + ': ' + Done.FProblem, lkError);
  finally
    Done.Free;
  end;
end;

procedure TLfsUIRecordingWriter.WndProc(var Message: TMessage);
begin
  if Message.Msg <> WM_FLUSHED then
    Message.Result := DefWindowProc(FWindow, Message.Msg, Message.WParam, Message.LParam)
  else if Message.LParam = LPARAM(FFlush) then
    Finish;
end;

{ ... its blocks }

procedure TLfsUIRecordingWriter.Put(const Data; Size: Integer);
begin
  LfsReserve(FBlock, FCount + Size, BlockSize);
  if Size > 0 then Move(Data, FBlock[FCount], Size);
  Inc(FCount, Size);
end;

procedure TLfsUIRecordingWriter.PutNumber(Value: Int64);
var
  Bytes: TLfsNumberBytes;
begin
  Put(Bytes, LfsNumberBytes(Value, Bytes));
end;

procedure TLfsUIRecordingWriter.PutRecord(Kind: TLfsUIRecordKind; Project: Integer; const Data: AnsiString;
  const Moment: TLfsClockMoment);
var
  WasSet: boolean;
  KindByte: Byte;
  Cars: Integer;
begin
  KindByte := Ord(Kind);
  Put(KindByte, 1);
  PutNumber(Project);
  WasSet := (Moment.Shift <> FLast.Shift) or (Moment.Zone <> FLast.Zone);
  PutNumber((Moment.Ticks - FLast.Ticks) * 2 + Ord(WasSet));
  if WasSet then
    begin
      Put(Moment.Shift, SizeOf(Moment.Shift));
      Put(Moment.Zone, SizeOf(Moment.Zone));
    end;
  FLast := Moment;
  PutNumber(Length(Data));
  Cars := CarsOf(Kind, Data);
  Put(PAnsiChar(Data)^, Length(Data) - Cars * CarSize);
  if Cars > 0 then FCars.Put(PAnsiChar(Data)[CarsHead], Cars);
end;

procedure TLfsUIRecordingWriter.PutState(Kind: TLfsUIRecordKind; Project: Integer; const Data: AnsiString);
begin
  PutRecord(Kind, Project, Data, FLast);
end;

// What was put becomes a block
procedure TLfsUIRecordingWriter.EndBlock;
var
  Zip: TCompressionStream;
  Head: TBlockHead;
  At: Integer;
begin
  FEnded := FLast.Ticks;
  if FCount = 0 then exit;
  Head.Size := FCount;
  Head.Cars := FCars.Count;
  At := FPending.Size;
  FPending.Position := At;
  FPending.WriteBuffer(Head, SizeOf(Head));
  Zip := TCompressionStream.Create(clDefault, FPending);
  try
    Zip.WriteBuffer(FBlock[0], FCount);
    FCars.Save(Zip);
  finally
    Zip.Free;
  end;
  Head.Zipped := FPending.Size - At - SizeOf(Head);
  FPending.Position := At;
  FPending.WriteBuffer(Head, SizeOf(Head));
  FCount := 0;
  FCars.Clear;
end;

procedure TLfsUIRecordingWriter.Note(Kind: TLfsUIRecordKind; Project: Integer; const Data: AnsiString);
var
  Needed: boolean;
begin
  if Assigned(FFile) then Needed := Trunc(Today) <> FDay
  else Needed := (FTryAt > 0) and (LfsClockMoment.Ticks >= FTryAt);
  if Needed and Assigned(FOnNeedFile) then FOnNeedFile(Self);
  FState.Take(Kind, Project, Data);
  if FFile = nil then exit;
  PutRecord(Kind, Project, Data, Now);
  if (FCount + FCars.Size < BlockSize) and (FLast.Ticks - FEnded < BlockTime) then exit;
  EndBlock;
  if FLast.Ticks - FFlushed >= Interval then Flush(false);
end;

{ TLfsUIRecording }

constructor TLfsUIRecording.Create(const FileName: string);
begin
  inherited Create;
  FCars := TLfsUICarColumns.Create;
  FFile := TFileStream.Create(FileName, fmOpenRead or fmShareDenyNone);
  FAt := 1;
end;

destructor TLfsUIRecording.Destroy;
begin
  FFile.Free;
  FCars.Free;
  inherited;
end;

// False at the end, also of a last block that is not written whole: it stays there, and can be asked again once more is
// written
function TLfsUIRecording.ReadBlock: boolean;
var
  Head: TBlockHead;
  Memory: TMemoryStream;
  Zip: TDecompressionStream;
  Cars: AnsiString;
  i: Integer;
begin
  FMark.Position := FFile.Position;
  FMark.Before := FLast;
  FAt := 1;
  Result := true;
  for i := 0 to High(FRead) do
    if (FRead[i].Block <> '') and (FRead[i].Position = FMark.Position) then
      begin
        FBlock := FRead[i].Block;
        FCars.Load(FRead[i].Cars);
        FFile.Position := FRead[i].Behind;
        exit;
      end;
  FBlock := '';
  Result := FFile.Read(Head, SizeOf(Head)) = SizeOf(Head);
  if not Result then
    begin
      FFile.Position := FMark.Position;
      exit;
    end;
  if (Head.Size = 0) or (Head.Size > BlockMost) or (Head.Zipped > BlockMost) or
    (Head.Cars > BlockMost div CarSize) then LfsUIRecordingDamaged;
  Result := FFile.Position + Int64(Head.Zipped) <= FFile.Size;
  if not Result then
    begin
      FFile.Position := FMark.Position;
      exit;
    end;
  Memory := TMemoryStream.Create;
  try
    Memory.CopyFrom(FFile, Head.Zipped);
    Memory.Position := 0;
    Zip := TDecompressionStream.Create(Memory);
    try
      SetLength(FBlock, Head.Size + Head.Cars * CarSize);
      Zip.ReadBuffer(FBlock[1], Length(FBlock));
      Cars := Copy(FBlock, Head.Size + 1, MaxInt);
      SetLength(FBlock, Head.Size);
    finally
      Zip.Free;
    end;
  finally
    Memory.Free;
  end;
  FRead[FOldest].Position := FMark.Position;
  FRead[FOldest].Behind := FFile.Position;
  FRead[FOldest].Block := FBlock;
  FRead[FOldest].Cars := Cars;
  FOldest := (FOldest + 1) mod Length(FRead);
  FCars.Load(Cars);
end;

function TLfsUIRecording.WholeSize: Int64;
var
  Head: TBlockHead;
  Next: Int64;
begin
  Result := 0;
  repeat
    FFile.Position := Result;
    if FFile.Read(Head, SizeOf(Head)) < SizeOf(Head) then exit;
    Next := Result + SizeOf(Head) + Int64(Head.Zipped);
    if (Head.Size = 0) or (Head.Zipped > BlockMost) or (Next > FFile.Size) then exit;
    Result := Next;
  until false;
end;

procedure TLfsUIRecording.Get(var Data; Size: Integer);
begin
  if (Size < 0) or (Size > Length(FBlock) - FAt + 1) then LfsUIRecordingDamaged;
  if Size > 0 then Move(FBlock[FAt], Data, Size);
  Inc(FAt, Size);
end;

function TLfsUIRecording.GetNumber: Int64;
var
  Part: Byte;
  Shift: Integer;
begin
  Result := 0;
  Shift := 0;
  repeat
    Get(Part, 1);
    Result := Result or (Int64(Part and $7F) shl Shift);
    Inc(Shift, 7);
  until (Part and $80 = 0) or (Shift > 63);
end;

procedure TLfsUIRecording.ReturnTo(const Mark: TLfsUIRecordingMark);
begin
  FFile.Position := Mark.Position;
  FLast := Mark.Before;
  FBlock := '';
  FAt := 1;
end;

function TLfsUIRecording.Next: TLfsUIRecord;
var
  Kind: Byte;
  Number: Int64;
  First, Cars: Integer;
begin
  Result := nil;
  if (FAt > Length(FBlock)) and not ReadBlock then exit;
  Result := TLfsUIRecord.Create;
  try
    Get(Kind, 1);
    if Kind > Byte(High(TLfsUIRecordKind)) then LfsUIRecordingDamaged;
    Result.Kind := TLfsUIRecordKind(Kind);
    Number := GetNumber;
    if (Number < 0) or (Number >= MostProjects) then LfsUIRecordingDamaged;
    Result.Project := Number;
    Number := GetNumber;
    if Result.Kind = rkHead then
      begin
        // Never back: Windows' time can have been set back between two recordings
        FLast.Ticks := Max(FLast.Ticks, Number shr 1);
        FLast.Shift := 0;
        FLast.Zone := 0;
      end
    else
      FLast.Ticks := FLast.Ticks + Number shr 1;
    if Number and 1 <> 0 then
      begin
        Get(FLast.Shift, SizeOf(FLast.Shift));
        Get(FLast.Zone, SizeOf(FLast.Zone));
      end;
    Result.Moment := FLast;
    Number := GetNumber;
    if (Number < 0) or (Number > Length(FBlock) + FCars.Size) then LfsUIRecordingDamaged;
    SetLength(Result.Data, Number);
    First := Min(Number, CarsHead);
    Get(PAnsiChar(Result.Data)^, First);
    Cars := CarsOf(Result.Kind, Result.Data);
    if Cars > 0 then
      FCars.Get(PAnsiChar(Result.Data)[First], Cars)
    else
      Get(PAnsiChar(Result.Data)[First], Number - First);
  except
    FreeAndNil(Result);
    raise;
  end;
end;

function TLfsUIRecording.ReadHead: TLfsUIRecordingHead;
var
  Head: TLfsUIRecord;
  Lines: TStringList;
begin
  Head := Next;
  Lines := TStringList.Create;
  try
    if (Head = nil) or (Head.Kind <> rkHead) then LfsUIRecordingDamaged;
    Lines.Text := Head.PlainText;
    Result.Made := Lines.Values['made'];
    if Lines.Values['format'] <> LfsUIRecordingFormat then
      raise Exception.CreateFmt('The recording was made by another version (%s), which can play it', [Result.Made]);
    Result.Server := Lines.Values['server'];
  finally
    Lines.Free;
    Head.Free;
  end;
end;

end.