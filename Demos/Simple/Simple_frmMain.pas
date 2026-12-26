unit Simple_frmMain;

{$INCLUDE ..\..\Source\LfsDefines.inc}

interface

uses
  Windows, Messages, SysUtils, Variants, Classes, Graphics, Forms,
  Dialogs, StdCtrls, ComCtrls, ExtCtrls, ActnList, Controls,
  InSim, LfsTypes, LfsSocket, LfsInSim, LfsRace, LfsRaceMap,
  LfsRadar;

type
  TfrmMain = class(TForm)
    LfsRace1: TLfsRace;
    LfsInSim1: TLfsInSim;
    StatusBar1: TStatusBar;
    ActionList1: TActionList;
    actDisconnect: TAction;
    actConnect: TAction;
    Panel1: TPanel;
    actFitToWindow: TAction;
    LfsRaceMap1: TLfsRaceMap;
    LfsRadar1: TLfsRadar;
    Button2: TButton;
    btnConnect: TButton;
    btnDisconnect: TButton;
    cbCarStyle: TComboBox;
    procedure FormCreate(Sender: TObject);
    procedure LfsRace1Update(Sender: TObject);
    procedure LfsInSim1Error(Sender: TObject; const ErrorMessage: string);
    procedure LfsInSim1Console(Sender: TObject; const Text: string; const Chat: Boolean);
    procedure LfsInSim1Packet(Sender: TObject; const PacketType: Byte; const packet);
    procedure LfsInSim1Connect(Sender: TObject; VER: IS_VER);
    procedure LfsInSim1Disconnect(Sender: TObject);
    procedure actConnectExecute(Sender: TObject);
    procedure actDisconnectExecute(Sender: TObject);
    procedure ActionList1Update(Action: TBasicAction; var Handled: Boolean);
    procedure actFitToWindowExecute(Sender: TObject);
  private
    procedure Log(Text: string);
  end;

var
  frmMain: TfrmMain;

implementation

uses
  DemoCommon;

{$R *.dfm}

procedure TfrmMain.FormCreate(Sender: TObject);
begin
  Caption := Application.Title;
  LinkCarStyles(cbCarStyle, [LfsRaceMap1]);
end;

procedure TfrmMain.Log(Text: string);
begin
  StatusBar1.SimpleText := Text;
end;

procedure TfrmMain.actFitToWindowExecute(Sender: TObject);
begin
  LfsRaceMap1.FitToWindow;
end;

procedure TfrmMain.actConnectExecute(Sender: TObject);
begin
  LfsInSim1.Active := true;
end;

procedure TfrmMain.actDisconnectExecute(Sender: TObject);
begin
  LfsInSim1.Active := false;
end;

procedure TfrmMain.ActionList1Update(Action: TBasicAction; var Handled: Boolean);
begin
  actConnect.Enabled := not LfsInSim1.Active;
  actDisconnect.Enabled := LfsInSim1.Active;
  actFitToWindow.Enabled := LfsInSim1.Active and LfsRaceMap1.CanFitToWindow;

end;

procedure TfrmMain.LfsInSim1Connect(Sender: TObject; VER: IS_VER);
begin
  LfsRaceMap1.Caption := 'CONNECTED';
  Log('Connected');
end;

procedure TfrmMain.LfsInSim1Error(Sender: TObject; const ErrorMessage: string);
begin
  Log(ErrorMessage);
end;

procedure TfrmMain.LfsInSim1Console(Sender: TObject; const Text: string; const Chat: Boolean);
begin
  Log(LfsColorLess(Text));
end;

procedure TfrmMain.LfsInSim1Packet(Sender: TObject; const PacketType: Byte; const packet);
begin
  case PacketType of
    ISP_NPL:
      Log(LfsColorless(LfsStr(IS_NPL(Packet).PName)) + ' joined!');
  end;
end;

procedure TfrmMain.LfsInSim1Disconnect(Sender: TObject);
begin
  LfsRaceMap1.Caption := 'DISCONNECTED';
  Log('Disconnected');
end;

procedure TfrmMain.LfsRace1Update(Sender: TObject);
var
  i: byte;
  Player: PLfsPlayer;
begin
  for i := 1 to LfsRace1.PlayerSlots do
    begin
      Player := LfsRace1.Player(i);
      if Player.State = psReady then
        begin
          // Player is ready, but no action is taken in this implementation
        end;
    end;
end;

end.

