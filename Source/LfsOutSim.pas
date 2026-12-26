unit LfsOutSim;

{$INCLUDE .\LfsDefines.inc}

interface

uses
  Windows, Classes, Sysutils, WinSock, InSim, LfsTypes, LfsConfig, LfsOut;

type
  // One OutSim update, from either packet format. Opts holds the OSO_ bits of the
  // blocks that were in the packet; the other fields are zero.
  TLfsOutSimData = record
    Opts: Word;
    ID: Integer;
    Time: Cardinal;
    Main: OutSimMain;
    Inputs: OutSimInputs;
    Drive: OutSimDrive;
    Distance: OutSimDistance;
    Wheels: array[0..3] of OutSimWheel;
    Extra1: OutSimExtra1;
  end;

  TLfsOutSimPacketEvent = procedure(Sender: TObject; const packet: OutSimPack) of object;
  TLfsOutSimDataEvent = procedure(Sender: TObject; const Data: TLfsOutSimData) of object;

  // Opts must equal "OutSim Opts" in LFS cfg.txt (hexadecimal there):
  // 0 = the OutSimPack packet, otherwise the OSO_ blocks of docs\OutSimPack.txt
  TLfsOutSim = class(TLfsOut)
  protected
    procedure ProcessPacket(const packet); override;
  private
    FOpts: Word;
    FSizeReported: boolean;
    FOnPacket: TLfsOutSimPacketEvent;
    FOnPacket2: TLfsOutSimDataEvent;
    function Decode(const packet; var Data: TLfsOutSimData): Integer;
  protected
    function ApplyLfsConfig(const Config: TLfsConfig): boolean; override;
  public
    constructor Create(AOwner: TComponent); override;
  published
    property Opts: Word read FOpts write FOpts default 0;
    // OutSimPack: Time, the main block and ID (also built from the blocks when Opts <> 0)
    property OnPacket: TLfsOutSimPacketEvent read FOnPacket write FOnPacket;
    // Every block of the packet, in either format
    property OnPacket2: TLfsOutSimDataEvent read FOnPacket2 write FOnPacket2;
  end;

// The packet LFS sends for Data with OutSim Opts OSO_ALL
function LfsOutSimPacket(const Data: TLfsOutSimData): AnsiString;

const
  OSO_ALL = $1FF; // every block

implementation

const
  Header2: array[0..3] of AnsiChar = 'LFST';

function LfsOutSimPacket(const Data: TLfsOutSimData): AnsiString;

  procedure Add(const Field; Size: Integer);
  var
    Bytes: AnsiString;
  begin
    SetString(Bytes, PAnsiChar(@Field), Size);
    Result := Result + Bytes;
  end;

begin
  Result := '';
  Add(Header2, SizeOf(Header2));
  Add(Data.ID, SizeOf(Data.ID));
  Add(Data.Time, SizeOf(Data.Time));
  Add(Data.Main, SizeOf(Data.Main));
  Add(Data.Inputs, SizeOf(Data.Inputs));
  Add(Data.Drive, SizeOf(Data.Drive));
  Add(Data.Distance, SizeOf(Data.Distance));
  Add(Data.Wheels, SizeOf(Data.Wheels));
  Add(Data.Extra1, SizeOf(Data.Extra1));
end;

{ TLfsOutSim }

constructor TLfsOutSim.Create(AOwner: TComponent);
begin
  inherited;
  FPort := 30000;
end;

// The port and the packet format (OutSim Opts) of LFS
function TLfsOutSim.ApplyLfsConfig(const Config: TLfsConfig): boolean;
begin
  Result := UseOutConfig(Config, 'OutSim', Config.OutSimMode, Config.OutSimIP, Config.OutSimPort);
  if Config.Folder <> '' then
    FOpts := Config.OutSimOpts;
end;

// Copies the blocks that Opts selects into Data and returns the packet size that
// Opts implies; blocks beyond the received packet are left zero
function TLfsOutSim.Decode(const packet; var Data: TLfsOutSimData): Integer;
var
  Offset: Integer;
  Header: packed array[0..3] of AnsiChar;

  function Has(Bit: Word): boolean;
  begin
    Result := (Data.Opts and Bit) <> 0;
  end;

  // Next block of the packet, when present
  procedure Take(Bit: Word; var Field; Size: Integer);
  begin
    if not Has(Bit) then exit;
    if Offset + Size <= FPacketSize then
      Move(TLfsBuffer(packet)[Offset], Field, Size);
    Inc(Offset, Size);
  end;

begin
  FillChar(Data, SizeOf(Data), 0);
  Header := #0#0#0#0;
  Offset := 0;
  if FOpts = 0 then
    begin
      // OutSimPack: Time, main block, then ID only when "OutSim ID" is not zero
      Data.Opts := OSO_TIME or OSO_MAIN;
      if FPacketSize >= SizeOf(OutSimPack) then
        Data.Opts := Data.Opts or OSO_ID;
      Take(OSO_TIME, Data.Time, SizeOf(Data.Time));
      Take(OSO_MAIN, Data.Main, SizeOf(Data.Main));
      Take(OSO_ID, Data.ID, SizeOf(Data.ID));
    end
  else
    begin
      Data.Opts := FOpts;
      Take(OSO_HEADER, Header, SizeOf(Header));
      Take(OSO_ID, Data.ID, SizeOf(Data.ID));
      Take(OSO_TIME, Data.Time, SizeOf(Data.Time));
      Take(OSO_MAIN, Data.Main, SizeOf(Data.Main));
      Take(OSO_INPUTS, Data.Inputs, SizeOf(Data.Inputs));
      Take(OSO_DRIVE, Data.Drive, SizeOf(Data.Drive));
      Take(OSO_DISTANCE, Data.Distance, SizeOf(Data.Distance));
      Take(OSO_WHEELS, Data.Wheels, SizeOf(Data.Wheels));
      Take(OSO_EXTRA_1, Data.Extra1, SizeOf(Data.Extra1));
    end;
  Result := Offset;
  if Has(OSO_HEADER) and (Header <> Header2) then
    Result := -1; // not an OutSim2 packet
end;

procedure TLfsOutSim.ProcessPacket(const packet);
var
  Data: TLfsOutSimData;
  Expected: Integer;
  Pack: OutSimPack;
begin
  Expected := Decode(packet, Data);
  if Expected <> FPacketSize then
    begin
      // Reported once until packets match again
      if not FSizeReported then
        Error(Format('OutSim packet of %d bytes does not match Opts %x (%d bytes): set Opts to "OutSim Opts" in LFS cfg.txt',
          [FPacketSize, FOpts, Expected]));
      FSizeReported := true;
      exit;
    end;
  FSizeReported := false;
  TellFollowers(Data);
  if Assigned(FOnPacket2) then
    FOnPacket2(self, Data);
  if Assigned(FOnPacket) and ((Data.Opts and OSO_MAIN) <> 0) then
    begin
      Pack.Time := Data.Time;
      Move(Data.Main, Pack.AngVel, SizeOf(OutSimMain)); // same layout as AngVel..Pos
      Pack.ID := Data.ID;
      FOnPacket(self, Pack);
    end;
end;

end.
