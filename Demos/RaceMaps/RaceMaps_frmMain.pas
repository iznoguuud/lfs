unit RaceMaps_frmMain;

{$INCLUDE ..\..\Source\LfsDefines.inc}

interface

uses
  Windows, Messages, SysUtils, Variants, Classes, Graphics, Forms,
  Dialogs, StdCtrls, ComCtrls, ExtCtrls, ActnList, Controls, Types,
  InSim, LfsTypes, LfsSocket, LfsInSim, LfsRace, LfsRaceMap, Menus,
  LfsCanvas;

type
  TfrmMain = class(TForm)
    LfsRace1: TLfsRace;
    LfsInSim1: TLfsInSim;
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
    LfsRaceMap1: TLfsRaceMap;
    LfsRaceMap2: TLfsRaceMap;
    LfsRaceMap3: TLfsRaceMap;
    btnFitToWindow: TButton;
    actFitToWindow: TAction;
    PopupMenu1: TPopupMenu;
    N131231: TMenuItem;
    procedure FormCreate(Sender: TObject);
    procedure LfsInSim1Error(Sender: TObject; const ErrorMessage: string);
    procedure LfsInSim1Connect(Sender: TObject; VER: IS_VER);
    procedure LfsInSim1Disconnect(Sender: TObject);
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
  actCreateRandomPoints.Enabled := actConnect.Enabled;
  actFitToWindow.Enabled := LfsInSim1.Active and LfsRaceMap1.CanFitToWindow;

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

procedure TfrmMain.LfsInSim1Connect(Sender: TObject; VER: IS_VER);
var
  i: integer;
begin
  for i := 0 to ControlCount - 1 do
    if (Controls[i] is TLfsRaceMap) then
      TLfsRaceMap(Controls[i]).Caption := 'CONNECTED';
end;

procedure TfrmMain.LfsInSim1Error(Sender: TObject; const ErrorMessage: string);
begin
  Log(ErrorMessage);
end;

procedure TfrmMain.LfsInSim1Disconnect(Sender: TObject);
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

procedure TfrmMain.FormResize(Sender: TObject);
var
  i, c: integer;
begin
  c := 0;
  for i := 0 to ControlCount - 1 do
    if (Controls[i] is TLfsRaceMap) and Controls[i].Visible then inc(c);

  for i := 0 to ControlCount - 1 do
    if (Controls[i] is TLfsRaceMap) and Controls[i].Visible then
      TLfsRaceMap(Controls[i]).Width := ClientWidth div c;
end;

end.

