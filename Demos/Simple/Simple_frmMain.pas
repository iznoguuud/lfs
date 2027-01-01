{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit Simple_frmMain;

{$INCLUDE ..\..\Source\LfsDefines.inc}

interface

uses
  Windows, Messages, SysUtils, Variants, Classes, Graphics, Forms,
  Dialogs, StdCtrls, ComCtrls, ExtCtrls, ActnList, Controls,
  InSim, LfsTypes, LfsSocket, LfsGame, LfsRace, LfsRaceMap,
  LfsRadar, LfsCanvas, LfsOutSim, LfsControls, LfsSplitPanel;

type
  TfrmMain = class(TForm)
    LfsRace1: TLfsRace;
    LfsGame1: TLfsGame;
    StatusBar1: TStatusBar;
    ActionList1: TActionList;
    actDisconnect: TAction;
    actConnect: TAction;
    Panel1: TPanel;
    actFitToWindow: TAction;
    Button2: TButton;
    btnConnect: TButton;
    btnDisconnect: TButton;
    cbCarStyle: TComboBox;
    LfsSplitPanel1: TLfsSplitPanel;
    LfsSplitPanel2: TLfsSplitPanel;
    LfsSplitPanel3: TLfsSplitPanel;
    LfsSplitPanel4: TLfsSplitPanel;
    LfsSplitPanel5: TLfsSplitPanel;
    LfsRaceMap1: TLfsRaceMap;
    LfsRadar1: TLfsRadar;
    LfsRadar2: TLfsRadar;
    Bevel1: TBevel;
    procedure FormCreate(Sender: TObject);
    procedure LfsRace1Update(Sender: TObject);
    procedure LfsGame1Error(Sender: TObject; const ErrorMessage: string);
    procedure LfsGame1Console(Sender: TObject; const Text: string; const Chat: Boolean);
    procedure LfsGame1Packet(Sender: TObject; const PacketType: Byte; const packet);
    procedure LfsGame1Connect(Sender: TObject; VER: IS_VER);
    procedure LfsGame1Disconnect(Sender: TObject);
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
  LfsGame1.Active := true;
end;

procedure TfrmMain.actDisconnectExecute(Sender: TObject);
begin
  LfsGame1.Active := false;
end;

procedure TfrmMain.ActionList1Update(Action: TBasicAction; var Handled: Boolean);
begin
  actConnect.Enabled := not LfsGame1.Active;
  actDisconnect.Enabled := LfsGame1.Active;
  actFitToWindow.Enabled := LfsGame1.Active and LfsRaceMap1.CanFitToWindow;

end;

procedure TfrmMain.LfsGame1Connect(Sender: TObject; VER: IS_VER);
begin
  LfsRaceMap1.Caption := 'CONNECTED';
  Log('Connected');
end;

procedure TfrmMain.LfsGame1Error(Sender: TObject; const ErrorMessage: string);
begin
  Log(ErrorMessage);
end;

procedure TfrmMain.LfsGame1Console(Sender: TObject; const Text: string; const Chat: Boolean);
begin
  Log(LfsColorLess(Text));
end;

procedure TfrmMain.LfsGame1Packet(Sender: TObject; const PacketType: Byte; const packet);
begin
  case PacketType of
    ISP_NPL:
      Log(LfsColorless(LfsStr(IS_NPL(Packet).PName)) + ' joined!');
  end;
end;

procedure TfrmMain.LfsGame1Disconnect(Sender: TObject);
begin
  LfsRaceMap1.Caption := 'DISCONNECTED';
  Log('Disconnected');
end;

procedure TfrmMain.LfsRace1Update(Sender: TObject);
var
  i: byte;
  Player: PLfsDriver;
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

