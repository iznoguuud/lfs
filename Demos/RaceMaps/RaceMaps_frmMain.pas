{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit RaceMaps_frmMain;

{$INCLUDE ..\..\Source\LfsDefines.inc}

interface

uses
  Windows, Messages, SysUtils, Variants, Classes, Graphics, Forms,
  Dialogs, StdCtrls, ComCtrls, ExtCtrls, ActnList, Controls, Types,
  InSim, LfsTypes, LfsSocket, LfsGame, LfsRace, LfsRaceMap, Menus,
  LfsCanvas, LfsOutSim, LfsControls;

type
  TfrmMain = class(TForm)
    LfsRace1: TLfsRace;
    LfsGame1: TLfsGame;
    ActionList1: TActionList;
    actDisconnect: TAction;
    actConnect: TAction;
    Panel1: TPanel;
    btnConnect: TButton;
    btnDisconnect: TButton;
    cbCarStyle: TComboBox;
    btnRandomPoints: TButton;
    actCreateRandomPoints: TAction;
    StatusBar1: TStatusBar;
    btnFitToWindow: TButton;
    actFitToWindow: TAction;
    PopupMenu1: TPopupMenu;
    N131231: TMenuItem;
    Bevel1: TBevel;
    Panel2: TPanel;
    LfsRaceMap1: TLfsRaceMap;
    LfsRaceMap2: TLfsRaceMap;
    LfsRaceMap3: TLfsRaceMap;
    Bevel2: TBevel;
    Bevel3: TBevel;
    procedure FormCreate(Sender: TObject);
    procedure LfsGame1Error(Sender: TObject; const ErrorMessage: string);
    procedure LfsGame1Connect(Sender: TObject; VER: IS_VER);
    procedure LfsGame1Disconnect(Sender: TObject);
    procedure actConnectExecute(Sender: TObject);
    procedure actDisconnectExecute(Sender: TObject);
    procedure ActionList1Update(Action: TBasicAction; var Handled: Boolean);
    procedure LfsRaceMapCustomDraw(Map: TLfsRaceMap; Car: TLfsRaceMapLocalCanvas; const MapPoint: TLfsRaceMapPoint);
    procedure actCreateRandomPointsExecute(Sender: TObject);
    procedure FormResize(Sender: TObject);
    procedure actFitToWindowExecute(Sender: TObject);

    procedure Log(Text: string);
  private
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
  LinkCarStyles(cbCarStyle, [LfsRaceMap1, LfsRaceMap2, LfsRaceMap3]);
  FormResize(Self); // forces a panel's recalculation
end;

procedure TfrmMain.Log(Text: string);
begin
  StatusBar1.SimpleText := Text;
end;

procedure TfrmMain.actCreateRandomPointsExecute(Sender: TObject);
var
  i: integer;
begin
  LfsRaceMap1.CreateRandomPoints(20);

  for i := 0 to ControlCount - 1 do
    if (Controls[i] is TLfsRaceMap) and (Controls[i] <> LfsRaceMap1) then
      TLfsRaceMap(Controls[i]).Assign(LfsRaceMap1);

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
  actCreateRandomPoints.Enabled := actConnect.Enabled;
  actFitToWindow.Enabled := LfsGame1.Active and LfsRaceMap1.CanFitToWindow;

end;

// Fits every map of the form to its window
procedure TfrmMain.actFitToWindowExecute(Sender: TObject);
var
  i: integer;
begin
  for i := 0 to ControlCount - 1 do
    if Controls[i] is TLfsRaceMap then
      TLfsRaceMap(Controls[i]).FitToWindow;
end;

procedure TfrmMain.LfsGame1Connect(Sender: TObject; VER: IS_VER);
var
  i: integer;
begin
  for i := 0 to ControlCount - 1 do
    if (Controls[i] is TLfsRaceMap) then
      TLfsRaceMap(Controls[i]).Caption := 'CONNECTED';
end;

procedure TfrmMain.LfsGame1Error(Sender: TObject; const ErrorMessage: string);
begin
  Log(ErrorMessage);
end;

procedure TfrmMain.LfsGame1Disconnect(Sender: TObject);
var
  i: integer;
begin
  for i := 0 to ControlCount - 1 do
    if (Controls[i] is TLfsRaceMap) then
      TLfsRaceMap(Controls[i]).Caption := 'DISCONNECTED';
end;

// The Custom car style: a disc twice the point radius in the state colour, its speed in the
// middle and a dot on its rim where the car heads; drawn about the car (Car places it, balls
// standing on the map when tilted), the outline a pixel wide, half of it outside the radius
procedure TfrmMain.LfsRaceMapCustomDraw(Map: TLfsRaceMap; Car: TLfsRaceMapLocalCanvas; const MapPoint: TLfsRaceMapPoint);
var
  Radius: Single;

  // At the height of the ball's middle
  procedure Dot;
  var
    DotRadius: Single;
  begin
    DotRadius := Round(Radius / 3) + 0.5;
    Car.SolidCircle(LfsPoint(Radius, 0), DotRadius, 0, Map.PointLineColor, clNone, Radius - DotRadius);
  end;

begin
  Radius := Map.PointRadius * 2;
  if Car.AheadToEye < 0 then Dot;
  Car.SolidCircle(LfsPoint(0, 0), Radius - 0.5, 1, Map.GetStateColor(MapPoint.State), Map.PointLineColor);
  if MapPoint.Speed > 0 then
    Car.Text(IntToStr(MapPoint.Speed), LfsPoint(0, 0), Map.PointFont, dtaCenter, Radius);
  if Car.AheadToEye >= 0 then Dot;
end;

// The visible maps share the panel's width inside its border and beside the bars between
// them; the alClient one takes what the division leaves
procedure TfrmMain.FormResize(Sender: TObject);
var
  i, Count, Space: integer;
  Control: TControl;
begin
  Count := 0;
  Space := Panel2.ClientWidth - 2 * Panel2.BorderWidth;
  for i := 0 to Panel2.ControlCount - 1 do
  begin
    Control := Panel2.Controls[i];
    if Control.Visible then
      if Control is TLfsRaceMap then
        inc(Count)
      else if Control.Align in [alLeft, alRight] then
        dec(Space, Control.Width);
  end;
  if Count = 0 then Exit;

  for i := 0 to Panel2.ControlCount - 1 do
  begin
    Control := Panel2.Controls[i];
    if (Control is TLfsRaceMap) and Control.Visible and (Control.Align <> alClient) then
      Control.Width := Space div Count;
  end;
end;

end.

