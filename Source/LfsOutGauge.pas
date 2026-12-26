unit LfsOutGauge;

{$INCLUDE .\LfsDefines.inc}

interface

uses
  Windows, Classes, Sysutils, WinSock, InSim, LfsConfig, LfsOut;

type
  TLfsOutGaugePacketEvent = procedure(Sender: TObject; const packet: OutGaugePack) of object;

  TLfsOutGauge = class(TLfsOut)
  protected
    procedure ProcessPacket(const packet); override;
  private
    FOnPacket: TLfsOutGaugePacketEvent;
  protected
    function ApplyLfsConfig(const Config: TLfsConfig): boolean; override;
  public
    constructor Create(AOwner: TComponent); override;
  published
    property OnPacket: TLfsOutGaugePacketEvent read FOnPacket write FOnPacket;
  end;

implementation

{ TLfsOutGauge }

constructor TLfsOutGauge.Create(AOwner: TComponent);
begin
  inherited;
  FPort := 30001;
end;

function TLfsOutGauge.ApplyLfsConfig(const Config: TLfsConfig): boolean;
begin
  Result := UseOutConfig(Config, 'OutGauge', Config.OutGaugeMode, Config.OutGaugeIP, Config.OutGaugePort);
end;

procedure TLfsOutGauge.ProcessPacket(const packet);
begin
  TellFollowers(packet);
  if Assigned(FOnPacket) then
    FOnPacket(self, OutGaugePack(packet));
end;
end.


