{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit Race3D_frmMain;

{$INCLUDE ..\..\Source\LfsDefines.inc}

interface

uses
  Windows, Messages, SysUtils, Classes, Graphics, Forms, Controls, StdCtrls, ComCtrls,
  ExtCtrls, ActnList, InSim, LfsTypes, LfsSocket, LfsGame, LfsRace, LfsRace3D,
  LfsRace3DRender, LfsOutSim, LfsControls;

type
  // Four 3D views of one race: chase, TV, helicopter and orbit cameras. Every view follows the
  // car viewed in LFS; a click on a car in any view makes LFS view it, so all follow it.
  TfrmMain = class(TForm)
    LfsGame1: TLfsGame;
    LfsRace1: TLfsRace;
    ActionList1: TActionList;
    actConnect: TAction;
    actDisconnect: TAction;
    actResetCameras: TAction;
    Panel1: TPanel;
    btnConnect: TButton;
    btnDisconnect: TButton;
    btnResetCameras: TButton;
    cbNames: TCheckBox;
    cbSmooth: TCheckBox;
    cbEngine: TComboBox;
    pnlViews: TPanel;
    Race3DChase: TLfsRace3D;
    Race3DTrackside: TLfsRace3D;
    Race3DHelicopter: TLfsRace3D;
    Race3DOrbit: TLfsRace3D;
    StatusBar1: TStatusBar;
    procedure FormCreate(Sender: TObject);
    procedure actConnectExecute(Sender: TObject);
    procedure actDisconnectExecute(Sender: TObject);
    procedure actResetCamerasExecute(Sender: TObject);
    procedure ActionList1Update(Action: TBasicAction; var Handled: Boolean);
    procedure cbNamesClick(Sender: TObject);
    procedure cbSmoothClick(Sender: TObject);
    procedure cbEngineChange(Sender: TObject);
    procedure pnlViewsResize(Sender: TObject);
    procedure LfsGame1Connect(Sender: TObject; VER: IS_VER);
    procedure LfsGame1Disconnect(Sender: TObject);
    procedure LfsGame1Error(Sender: TObject; const ErrorMessage: string);
    procedure Race3DCarClick(Sender: TObject; Player: PLfsDriver);
  private
    function ViewCount: Integer;
    function View(Index: Integer): TLfsRace3D;
    procedure Log(const Text: string);
  end;

var
  frmMain: TfrmMain;

implementation

{$R *.dfm}

procedure TfrmMain.FormCreate(Sender: TObject);
var
  Engine: TLfsRace3DEngine;
begin
  Caption := Application.Title;
  for Engine := Low(TLfsRace3DEngine) to High(TLfsRace3DEngine) do
    cbEngine.Items.Add(LfsRace3DEngineNames[Engine]);
  cbEngine.ItemIndex := Ord(Race3DChase.Engine);
  pnlViewsResize(pnlViews);
  // Connected once the form is loaded: the race has asked the game for car positions (MCI)
  // actConnect.Execute;
end;

procedure TfrmMain.Log(const Text: string);
begin
  StatusBar1.SimpleText := Text;
end;

function TfrmMain.ViewCount: Integer;
begin
  Result := pnlViews.ControlCount;
end;

function TfrmMain.View(Index: Integer): TLfsRace3D;
begin
  Result := pnlViews.Controls[Index] as TLfsRace3D;
end;

// Two by two, a pixel of the panel between them
procedure TfrmMain.pnlViewsResize(Sender: TObject);
var
  i, W, H, X, Y: Integer;
begin
  W := pnlViews.ClientWidth div 2;
  H := pnlViews.ClientHeight div 2;
  for i := 0 to ViewCount - 1 do
    begin
      X := (i mod 2) * (W + 1);
      Y := (i div 2) * (H + 1);
      View(i).SetBounds(X, Y, iif(i mod 2 = 0, W, pnlViews.ClientWidth - X), iif(i div 2 = 0, H, pnlViews.ClientHeight - Y));
    end;
end;

procedure TfrmMain.actConnectExecute(Sender: TObject);
begin
  LfsGame1.Active := true;
end;

procedure TfrmMain.actDisconnectExecute(Sender: TObject);
begin
  LfsGame1.Active := false;
end;

procedure TfrmMain.actResetCamerasExecute(Sender: TObject);
var
  i: Integer;
begin
  for i := 0 to ViewCount - 1 do
    View(i).ResetCamera;
end;

procedure TfrmMain.ActionList1Update(Action: TBasicAction; var Handled: Boolean);
begin
  actConnect.Enabled := not LfsGame1.Active;
  actDisconnect.Enabled := LfsGame1.Active;
end;

procedure TfrmMain.cbNamesClick(Sender: TObject);
var
  i: Integer;
begin
  for i := 0 to ViewCount - 1 do
    View(i).ShowNames := cbNames.Checked;
end;

// Smooth: 60 frames a second, the cars moved on between the race's updates; otherwise a frame
// with every update
procedure TfrmMain.cbSmoothClick(Sender: TObject);
var
  i: Integer;
begin
  for i := 0 to ViewCount - 1 do
    View(i).FrameRate := iif(cbSmooth.Checked, 60, 0);
end;

// Every view drawn by the engine chosen
procedure TfrmMain.cbEngineChange(Sender: TObject);
var
  i: Integer;
begin
  for i := 0 to ViewCount - 1 do
    View(i).Engine := TLfsRace3DEngine(cbEngine.ItemIndex);
end;

procedure TfrmMain.LfsGame1Connect(Sender: TObject; VER: IS_VER);
begin
  Log('Connected to LFS ' + LfsStr(VER.Version) + ' ' + LfsStr(VER.Product));
end;

procedure TfrmMain.LfsGame1Disconnect(Sender: TObject);
begin
  Log('Disconnected');
end;

procedure TfrmMain.LfsGame1Error(Sender: TObject; const ErrorMessage: string);
begin
  Log(ErrorMessage);
end;

procedure TfrmMain.Race3DCarClick(Sender: TObject; Player: PLfsDriver);
begin
  if not LfsGame1.Active then exit;
  LfsGame1.Commands.ViewCar(Player.PLID);
  Log('Viewing ' + LfsColorless(LfsStr(Player.PName)));
end;

end.
