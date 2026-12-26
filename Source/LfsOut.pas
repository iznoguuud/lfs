unit LfsOut;

{$INCLUDE .\LfsDefines.inc}

interface

uses
  Windows, Classes, Sysutils, WinSock, LfsTypes, LfsSocket, LfsConfig, LfsInSim;

type
  // Takes a packet of a TLfsOut: Data is a TLfsOutGauge's OutGaugePack, a TLfsOutSim's TLfsOutSimData
  TLfsOutEvent = procedure(Sender: TObject; const Data) of object;

  // OutSim and OutGauge: LFS sends their packets (UDP) to the IP and port of its cfg.txt, and
  // these receive them on LocalAddress and Port.
  TLfsOut = class(TLfsSocket)
  private
    FInSim: TLfsInSim;
    FFollowed: boolean; // the InSim of Follow has the LFS running on this computer
    FFollowers: array of TLfsOutEvent;
    procedure SetInSim(const Value: TLfsInSim);
    procedure ReadAddress(Reader: TReader);
    procedure SkipVersion(Reader: TReader);
  protected
    procedure Activate; override;
    procedure Deactivate; override;
    procedure DefineProperties(Filer: TFiler); override;
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    // The port LFS sends Name (OutSim, OutGauge) to, from its cfg.txt (Mode, IP, Port); a warning
    // when LFS has it off, and when it sends it to another computer; LFS not running: the
    // properties as they are
    function UseOutConfig(const Config: TLfsConfig; const Name: string; Mode: Integer;
      const IP: string; Port: Integer): boolean;
    // A packet for the followers, ahead of the component's own events
    procedure TellFollowers(const Data);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    // The InSim it goes with is that of the LFS running on this computer: the port is that of its cfg.txt, else Port
    function FromLfs: boolean; override;
    // An object that takes the packets too (TLfsUIProjectRunner), Event a method of it; the component's events stay the
    // program's. The first one activates it for the LFS that Other is set for: FromLfs as that one, and from an LFS on
    // this computer only this computer's packets (no question of the firewall's). As the last one leaves it is off
    procedure Follow(Event: TLfsOutEvent; Other: TLfsInSim);
    procedure Unfollow(Follower: TObject);
  published
    // The InSim it goes with (in its Outs): activated and deactivated with it
    property InSim: TLfsInSim read FInSim write SetInSim;
    // The interface of this computer it receives on (not where LFS runs): 0.0.0.0, the default,
    // every one, so the packets come from an LFS here or on another computer; 127.0.0.1 this
    // computer only (no firewall prompt); an address of one network card, that card only
    property LocalAddress: string read FAddress write FAddress;
    property Active;
  end;

implementation

{ TLfsOut }

constructor TLfsOut.Create(AOwner: TComponent);
begin
  inherited;
  FProtocol := spUdp;
  FAddress := '0.0.0.0';
end;

destructor TLfsOut.Destroy;
begin
  InSim := nil;
  inherited;
end;

function OutsOf(Server: TComponent): TList;
begin
  Result := TLfsInSim(Server).Outs;
end;

procedure TLfsOut.SetInSim(const Value: TLfsInSim);
begin
  LfsRelink(Self, TComponent(FInSim), Value, OutsOf);
end;

procedure TLfsOut.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if (Operation = opRemove) and (AComponent = FInSim) then FInSim := nil;
end;

procedure TLfsOut.TellFollowers(const Data);
var
  i: Integer;
begin
  // One can leave as it is told
  i := 0;
  while i < Length(FFollowers) do
    begin
      FFollowers[i](Self, Data);
      Inc(i);
    end;
end;

procedure TLfsOut.Unfollow(Follower: TObject);
var
  i, Count: Integer;
begin
  Count := 0;
  for i := 0 to High(FFollowers) do
    if TMethod(FFollowers[i]).Data <> Pointer(Follower) then
      begin
        FFollowers[Count] := FFollowers[i];
        Inc(Count);
      end;
  if Count = Length(FFollowers) then exit;
  SetLength(FFollowers, Count);
  if Count = 0 then Active := false;
end;

procedure TLfsOut.Follow(Event: TLfsOutEvent; Other: TLfsInSim);
var
  First: boolean;
begin
  First := Length(FFollowers) = 0;
  SetLength(FFollowers, Length(FFollowers) + 1);
  FFollowers[High(FFollowers)] := Event;
  if Active and not First then exit;
  Active := false;
  FFollowed := Other.FromLfs;
  if LfsIsLocalAddress(Other.Address) then LocalAddress := '127.0.0.1' else LocalAddress := '0.0.0.0';
  Active := true;
end;

function TLfsOut.FromLfs: boolean;
begin
  Result := FFollowed or Assigned(FInSim) and FInSim.FromLfs;
end;

procedure TLfsOut.Activate;
begin
  if csDesigning in ComponentState then exit;
  if not OpenConnection(true) then
    begin
      Error(Format('[ERROR] Cannot bind %s:%d', [FAddress, FPort]));
      FActive := false;
    end;
end;

function TLfsOut.UseOutConfig(const Config: TLfsConfig; const Name: string; Mode: Integer;
  const IP: string; Port: Integer): boolean;
begin
  Result := true;
  if Config.Folder = '' then exit;
  if Mode = 0 then
    Error(Format('[WARNING] %s is off in LFS (cfg.txt: %s Mode 0)', [Name, Name]))
  else if (IP <> '') and not LfsIsLocalAddress(IP) then
    Error(Format('[WARNING] LFS sends %s to %s, not to this computer (cfg.txt: %s IP)', [Name, IP, Name]));
  if Port > 0 then
    FPort := Port;
end;

procedure TLfsOut.Deactivate;
begin
  CloseSocket;
end;

// Form files written when the local address was published as Address, and Version (which UDP
// does not use) was published too: read, Version passed over; written no more
procedure TLfsOut.DefineProperties(Filer: TFiler);
begin
  inherited;
  Filer.DefineProperty('Address', ReadAddress, nil, false);
  Filer.DefineProperty('Version', SkipVersion, nil, false);
end;

procedure TLfsOut.ReadAddress(Reader: TReader);
begin
  FAddress := Reader.ReadString;
end;

procedure TLfsOut.SkipVersion(Reader: TReader);
begin
  Reader.ReadInteger;
end;
end.


