{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit Steward_frmMain;

{$INCLUDE ..\..\Source\LfsDefines.inc}

interface

uses
  Windows, Messages, SysUtils, Classes, Graphics, Controls, Forms, Dialogs, StdCtrls,
  ComCtrls, ExtCtrls, ActnList, Math, InSim, LfsTypes, LfsSocket, LfsGame, LfsRace,
  LfsRaceMap, LfsCanvas, LfsUI, LfsSqlite, Steward_Model, LfsOutSim,
  LfsControls, LfsSplitPanel;

type
  TfrmMain = class(TForm)
    LfsGame1: TLfsGame;
    LfsRace1: TLfsRace;
    LfsUI1: TLfsUI;
    ActionList1: TActionList;
    actConnect: TAction;
    actDisconnect: TAction;
    actFitToWindow: TAction;
    btnFitToWindow: TButton;
    actSaveReport: TAction;
    actReset: TAction;
    pnlTop: TPanel;
    btnConnect: TButton;
    btnDisconnect: TButton;
    btnSaveReport: TButton;
    btnReset: TButton;
    chkHud: TCheckBox;
    cbCarStyle: TComboBox;
    StatusBar1: TStatusBar;
    tmrRefresh: TTimer;
    SaveDialog1: TSaveDialog;
    Bevel1: TBevel;
    Panel1: TLfsSplitPanel;
    pnlRight: TLfsSplitPanel;
    pnlDrivers: TLfsSplitPanel;
    pnlIncidents: TLfsSplitPanel;
    pnlMap: TLfsSplitPanel;
    lvDrivers: TListView;
    lvIncidents: TListView;
    LfsRaceMap1: TLfsRaceMap;
    LfsDatabase1: TLfsDatabase;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure ActionList1Update(Action: TBasicAction; var Handled: Boolean);
    procedure actConnectExecute(Sender: TObject);
    procedure actDisconnectExecute(Sender: TObject);
    procedure actFitToWindowExecute(Sender: TObject);
    procedure chkHudClick(Sender: TObject);
    procedure actSaveReportExecute(Sender: TObject);
    procedure actResetExecute(Sender: TObject);
    procedure LfsGame1Connect(Sender: TObject; VER: IS_VER);
    procedure LfsGame1Disconnect(Sender: TObject);
    procedure LfsGame1Error(Sender: TObject; const ErrorMessage: string);
    procedure LfsGame1Packet(Sender: TObject; const PacketType: Byte; const packet);
    procedure LfsRace1Update(Sender: TObject);
    procedure LfsRace1PlayerAdd(Sender: TObject; Player: PLfsDriver);
    procedure LfsRace1PlayerRemove(Sender: TObject; Player: PLfsDriver);
    procedure LfsRaceMap1PaintWorld(Map: TLfsRaceMap; MapCanvas: TLfsCanvas);
    procedure LfsRaceMap1BuildWorld(Map: TLfsRaceMap);
    procedure LfsRaceMap1ObjectAt(Map: TLfsRaceMap; const Point: TLfsPoint; var Found: boolean;
      var Hint: string; var Area: TRect);
    procedure LfsRaceMap1MouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure lvDriversCustomDrawItem(Sender: TCustomListView; Item: TListItem; State: TCustomDrawState; var DefaultDraw: Boolean);
    procedure lvDriversDblClick(Sender: TObject);
    procedure lvDriversColumnClick(Sender: TObject; Column: TListColumn);
    procedure lvDriversCompare(Sender: TObject; Item1, Item2: TListItem; Data: Integer; var Compare: Integer);
    procedure LfsRace1ViewerChange(Sender: TObject; Player: PLfsDriver);
    procedure lvIncidentsCustomDrawItem(Sender: TCustomListView; Item: TListItem; State: TCustomDrawState; var DefaultDraw: Boolean);
    procedure lvIncidentsSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure lvIncidentsDblClick(Sender: TObject);
    procedure tmrRefreshTimer(Sender: TObject);
  private
    FSteward: TSteward;
    FSelected: TStewardIncident;
    FSortColumn: Integer; // of the driver list: a TDriverColumn
    FSortAscending: boolean;
    procedure Log(const Text: string);
    procedure ViewDriver(Driver: TStewardDriver);
    function Reaches(PLID: byte): boolean;
    function Reachable(Driver: TStewardDriver): boolean;
    function ScreenOf(UCID: byte): byte;
    procedure ResetHuds;
    procedure DeleteHuds(UCID: byte);
    procedure AddIncidentItem(Incident: TStewardIncident);
    procedure IncidentAdded(Incident: TStewardIncident);
    procedure NotifyDriver(Incident: TStewardIncident; Driver, Other: TStewardDriver; Points: Single);
    procedure TellDriver(Driver: TStewardDriver; const Text: string);
    procedure SendHud(Driver: TStewardDriver);
    procedure SendAllHuds;
    procedure UpdateCautions;
    procedure RefreshDrivers;
    procedure ClearSession;
    procedure SelectIncident(Incident: TStewardIncident);
    function IncidentAt(X, Y: Integer): TStewardIncident;
  end;

var
  frmMain: TfrmMain;

implementation

uses
  LfsDialogs, DemoCommon;

{$R *.dfm}

const
  // In-game buttons of the steward on every human driver's screen
  HudStatusID = 200;
  HudCautionID = 201;
  IncidentRadius = 4; // pixels
  SelectedRadius = 9;
  PickRadius = 8; // pixels from an incident a click selects it
  HotspotOpacity = 0.2; // of a hotspot's fill: the road and the cars show through
  LicenceColors: array[TLicence] of TColor = (clWindowText,$00008000, $00B06000, $000070D0, $000000C0);

// Colour of an incident by its points: grey (logged only), gold, orange, red
function IncidentColor(Incident: TStewardIncident): TColor;
begin
  if Incident.Points = 0 then
    Result := clGray
  else if Incident.Points <= 1 then
    Result := $0000A8E0
  else if Incident.Points <= 2 then
    Result := $000060F0
  else
    Result := $000000D0;
end;

procedure TfrmMain.FormCreate(Sender: TObject);
var
  i: Integer;
begin
  Caption := Application.Title;
  LinkCarStyles(cbCarStyle, [LfsRaceMap1]);
  FSteward := TSteward.Create(LfsRace1, LfsDatabase1);
  // Most points first
  FSortColumn := Ord(dcName);
  FSortAscending := true;
  ShowSortArrow(lvDrivers, FSortColumn, FSortAscending);
  // The records of the runs before; without them (no LfsSqlite.dll, a file that cannot be
  // written) the steward keeps this run's in memory only
  try
    FSteward.Load;
    for i := 0 to FSteward.IncidentCount - 1 do
      AddIncidentItem(FSteward.Incidents[i]);
    RefreshDrivers;
    Log(Format('%d drivers and %d incidents kept in %s', [FSteward.DriverCount, FSteward.IncidentCount,
      LfsDatabase1.FullFileName]));
  except
    on E: Exception do
      begin
        FSteward.Database := nil;
        Log('Records not kept: ' + E.Message);
      end;
  end;
end;

procedure TfrmMain.FormDestroy(Sender: TObject);
begin
  LfsGame1.Active := false;
  FreeAndNil(FSteward);
end;

procedure TfrmMain.Log(const Text: string);
begin
  StatusBar1.SimpleText := Text;
end;

// The steward talks to the human drivers: as host or in single player to all of them, as a
// guest of another host only to the driver of this computer
function TfrmMain.Reaches(PLID: byte): boolean;
begin
  Result := not FSteward.IsAI(PLID) and (not FSteward.Guest or FSteward.IsLocal(PLID));
end;

function TfrmMain.Reachable(Driver: TStewardDriver): boolean;
begin
  Result := Assigned(Driver) and (Driver.PLID > 0) and Reaches(Driver.PLID);
end;

// Where buttons for a connection go: a guest's game shows them on this computer only
function TfrmMain.ScreenOf(UCID: byte): byte;
begin
  if FSteward.Guest then
    Result := 0
  else
    Result := UCID;
end;

{ Connection }

procedure TfrmMain.ActionList1Update(Action: TBasicAction; var Handled: Boolean);
begin
  if FSteward = nil then exit;
  actConnect.Enabled := not LfsGame1.Active;
  actDisconnect.Enabled := LfsGame1.Active;
  actFitToWindow.Enabled := LfsGame1.Active and LfsRaceMap1.CanFitToWindow;
  actSaveReport.Enabled := FSteward.IncidentCount + FSteward.DriverCount > 0;
  actReset.Enabled := actSaveReport.Enabled;
end;

procedure TfrmMain.actConnectExecute(Sender: TObject);
begin
  LfsGame1.Active := true;
end;

procedure TfrmMain.actDisconnectExecute(Sender: TObject);
begin
  LfsGame1.Active := false;
end;

procedure TfrmMain.LfsGame1Connect(Sender: TObject; VER: IS_VER);
begin
  ShowConnected(LfsRaceMap1, true);
  Log('Connected: the steward is watching');
  // Host or guest: the reply (IS_ISM) decides whom the steward can reach
  LfsGame1.Commands.Tiny(TINY_ISM, 1);
end;

procedure TfrmMain.LfsGame1Disconnect(Sender: TObject);
begin
  ShowConnected(LfsRaceMap1, false);
  // The drivers and incidents stay (kept across runs); their cars are gone
  FSteward.SaveDrivers;
  RefreshDrivers;
  Log('Disconnected');
end;

procedure TfrmMain.LfsGame1Error(Sender: TObject; const ErrorMessage: string);
begin
  Log(ErrorMessage);
end;

{ Incidents }

procedure TfrmMain.LfsGame1Packet(Sender: TObject; const PacketType: Byte; const packet);
var
  Incident: TStewardIncident;
  WasGuest: boolean;
begin
  if FSteward = nil then exit;
  WasGuest := FSteward.Guest;
  Incident := FSteward.ProcessPacket(packet);
  if Assigned(Incident) then
    IncidentAdded(Incident);
  if (PacketType = ISP_ISM) or (FSteward.Guest <> WasGuest) then
    begin
      if FSteward.Guest then
        Log('Guest of ' + LfsColorless(FSteward.HostName) + ': messages and in-game status for your own car only')
      else
        Log('Host or single player: messages and in-game status for every human driver');
      // The buttons go to other screens now
      ResetHuds;
    end;
end;

// A row for an incident, at the top: the latest first
procedure TfrmMain.AddIncidentItem(Incident: TStewardIncident);
var
  Item: TListItem;
begin
  Item := lvIncidents.Items.Insert(0);
  Item.Caption := FormatTime(Incident.Time);
  Item.Data := Incident;
  Item.SubItems.Add(Incident.Track);
  Item.SubItems.Add(IntToStr(Incident.Lap));
  Item.SubItems.Add(KindNames[Incident.Kind]);
  Item.SubItems.Add(Incident.Drivers);
  Item.SubItems.Add(Format('%.1f', [Incident.Speed]));
  Item.SubItems.Add(Incident.PointsText);
  Item.SubItems.Add(Incident.Verdict);
end;

procedure TfrmMain.IncidentAdded(Incident: TStewardIncident);
begin
  AddIncidentItem(Incident);
  NotifyDriver(Incident, Incident.A, Incident.B, Incident.PointsA);
  if Assigned(Incident.B) then
    NotifyDriver(Incident, Incident.B, Incident.A, Incident.PointsB);
  Log(Incident.Summary);
  RefreshDrivers;
  LfsRaceMap1.Invalidate;
end;

// Private message to a driver about an incident with points, the warnings it brings and
// the new status on the driver's screen
procedure TfrmMain.NotifyDriver(Incident: TStewardIncident; Driver, Other: TStewardDriver; Points: Single);
var
  Text: string;
begin
  if Incident.Points = 0 then exit;
  if Assigned(Other) then
    Text := Format('contact with %s^7 at %.1f m/s', [Other.PName, Incident.Speed])
  else
    Text := Format('%s at %.1f m/s', [KindNames[Incident.Kind], Incident.Speed]);
  if Points > 0 then
    Text := Text + Format(': ^1+%s pts^7, total %s', [FormatPoints(Points), FormatPoints(Driver.Points)])
  else
    Text := Text + ': ^2not your fault';
  TellDriver(Driver, Text);
  case FSteward.NewWarning(Driver) of
    1: TellDriver(Driver, Format('^1WARNING^7: %s incident points - drive clean!', [FormatPoints(Driver.Points)]));
    2: TellDriver(Driver, Format('^1FINAL WARNING^7: %s incident points', [FormatPoints(Driver.Points)]));
  end;
  SendHud(Driver);
end;

// A private message (IS_MTC, hosts only), as a guest a message on this computer (IS_MSL)
procedure TfrmMain.TellDriver(Driver: TStewardDriver; const Text: string);
begin
  if not Reachable(Driver) then exit;
  if FSteward.Guest then
    LfsGame1.Commands.Message('^3Steward^7: ' + Text)
  else
    LfsGame1.Commands.Tell(Driver.PLID, '^3Steward^7: ' + Text, SND_SILENT, true);
end;

{ In-game status }

// Licence and points on the driver's screen, sent when they changed
procedure TfrmMain.SendHud(Driver: TStewardDriver);
var
  Text: string;
  Licence: TLicence;
begin
  if not chkHud.Checked or not Reachable(Driver) then exit;
  Licence := Driver.Licence;
  Text := Format('^7Steward  %sLicence %s  ^7%s pts', [LicenceLfsColors[Licence], LicenceNames[Licence], FormatPoints(Driver.Points)]);
  if Text = Driver.HudText then exit;
  Driver.HudText := Text;
  LfsUI1.SendBTN(LfsUI1.CreateButton(true, HudStatusID, 70, 1, 60, 5, ISB_DARK, Text), ScreenOf(Driver.UCID));
end;

// The status of every driver the steward reaches on the track, created when needed
procedure TfrmMain.SendAllHuds;
var
  Slot: Integer;
  Player: PLfsDriver;
begin
  Slot := 0;
  while LfsRace1.NextReady(Slot, Player) do
    if Reaches(Player.PLID) then
      SendHud(FSteward.DriverOf(Player.PLID));
end;

// CAUTION on the screen of the drivers heading for a hotspot, while they do
procedure TfrmMain.UpdateCautions;
var
  i: Integer;
  Driver: TStewardDriver;
  Ahead: boolean;
begin
  if not chkHud.Checked then exit;
  for i := 0 to FSteward.DriverCount - 1 do
    begin
      Driver := FSteward.Drivers[i];
      if not Reachable(Driver) then continue;
      Ahead := FSteward.HotspotAhead(LfsRace1.Player(Driver.PLID));
      if Ahead = Driver.InCaution then continue;
      Driver.InCaution := Ahead;
      if Ahead then
        LfsUI1.SendBTN(LfsUI1.CreateButton(true, HudCautionID, 75, 7, 50, 7, ISB_DARK, '^3CAUTION ^7incident zone ahead'), ScreenOf(Driver.UCID))
      else
        LfsUI1.SendBFN(BFN_DEL_BTN, HudCautionID, 0, ScreenOf(Driver.UCID));
    end;
end;

procedure TfrmMain.chkHudClick(Sender: TObject);
begin
  // Also run by the check box while the form loads
  if FSteward = nil then exit;
  ResetHuds;
end;

// The in-game status sent again to every driver while the HUD is on; off, it goes from
// every screen
procedure TfrmMain.ResetHuds;
var
  i: Integer;
begin
  for i := 0 to FSteward.DriverCount - 1 do
    FSteward.Drivers[i].ResetHud;
  if chkHud.Checked then
    SendAllHuds
  else if LfsGame1.Active then
    DeleteHuds(255);
end;

// Status and caution off the screen of a connection (255: all)
procedure TfrmMain.DeleteHuds(UCID: byte);
begin
  LfsUI1.SendBFN(BFN_DEL_BTN, HudStatusID, HudCautionID, ScreenOf(UCID));
end;

{ Race }

procedure TfrmMain.LfsRace1Update(Sender: TObject);
begin
  if FSteward = nil then exit;
  FSteward.Drive;
  UpdateCautions;
  // On every update, as the Dashboard's player list: SetCell writes only what changed
  RefreshDrivers;
end;

procedure TfrmMain.LfsRace1PlayerAdd(Sender: TObject; Player: PLfsDriver);
begin
  if Reaches(Player.PLID) then
    SendHud(FSteward.DriverOf(Player.PLID));
end;

procedure TfrmMain.LfsRace1PlayerRemove(Sender: TObject; Player: PLfsDriver);
begin
  // AI cars share the connection of the host, whose buttons stay
  if chkHud.Checked and Reaches(Player.PLID) then
    DeleteHuds(Player.UCID);
end;

procedure TfrmMain.tmrRefreshTimer(Sender: TObject);
var
  i: Integer;
begin
  // The licence changes with the distance driven too
  for i := 0 to FSteward.DriverCount - 1 do
    SendHud(FSteward.Drivers[i]);
end;

// A row per driver, holding the driver (so a selection stays with its driver), in the order of
// the sort column
procedure TfrmMain.RefreshDrivers;
var
  i: Integer;
  Item: TListItem;
  Driver: TStewardDriver;
begin
  lvDrivers.Items.BeginUpdate;
  try
    for i := 0 to FSteward.DriverCount - 1 do
      begin
        Driver := FSteward.Drivers[i];
        Item := lvDrivers.FindData(0, Driver, true, false);
        if Item = nil then
          begin
            Item := AddListItem(lvDrivers);
            Item.Data := Driver;
          end;
        SetCell(Item, -1, Driver.Name);
        if Driver.PLID > 0 then
          begin
            SetCell(Item, 0, IntToStr(Driver.PLID));
            SetCell(Item, 2, IntToStr(Driver.UCID));
          end
        else
          begin
            SetCell(Item, 0, '');
            SetCell(Item, 2, '');
          end;
        SetCell(Item, 1, Driver.UName);
        SetCell(Item, 3, LicenceNames[Driver.Licence]);
        SetCell(Item, 4, Format('%.1f', [Driver.Km]));
        SetCell(Item, 5, IntToStr(Driver.Incidents));
        SetCell(Item, 6, FormatPoints(Driver.Points));
        SetCell(Item, 7, Driver.FormatRate('%.1f'));
      end;
    lvDrivers.AlphaSort;
  finally
    lvDrivers.Items.EndUpdate;
  end;
end;

procedure TfrmMain.lvDriversColumnClick(Sender: TObject; Column: TListColumn);
begin
  SortByColumn(lvDrivers, Column.Index, FSortColumn, FSortAscending);
end;

// The columns are TDriverColumn's, in its order
procedure TfrmMain.lvDriversCompare(Sender: TObject; Item1, Item2: TListItem; Data: Integer; var Compare: Integer);
begin
  Compare := CompareDrivers(TStewardDriver(Item1.Data), TStewardDriver(Item2.Data), TDriverColumn(FSortColumn), FSortAscending);
end;

procedure TfrmMain.lvDriversCustomDrawItem(Sender: TCustomListView; Item: TListItem; State: TCustomDrawState; var DefaultDraw: Boolean);
var
  Driver: TStewardDriver;
begin
  Driver := TStewardDriver(Item.Data);
  if Driver = nil then exit;
  if PlainRow(State) and (Driver.PLID > 0) and (Driver.PLID = LfsRace1.ViewPLID) then
    MarkViewedRow(Sender.Canvas)
  else if Driver.PLID = 0 then
    Sender.Canvas.Font.Color := clGrayText
  else
    Sender.Canvas.Font.Color := LicenceColors[Driver.Licence];
end;

procedure TfrmMain.lvIncidentsCustomDrawItem(Sender: TCustomListView; Item: TListItem; State: TCustomDrawState; var DefaultDraw: Boolean);
begin
  if Assigned(Item.Data) then
    Sender.Canvas.Font.Color := IncidentColor(TStewardIncident(Item.Data));
end;

{ Report }

procedure TfrmMain.actSaveReportExecute(Sender: TObject);
begin
  SaveDialog1.FileName := Format('Steward %s %s.csv', [FSteward.Track, FormatDateTime('yyyy-mm-dd hhnn', Now)]);
  if not LfsExecute(SaveDialog1) then exit;
  if FSteward.SaveReport(SaveDialog1.FileName) then
    Log('Report saved: ' + SaveDialog1.FileName)
  else
    ShowError(Handle, 'Cannot write ' + SaveDialog1.FileName);
end;

procedure TfrmMain.actResetExecute(Sender: TObject);
begin
  if MessageBox(Handle, 'Forget all incidents and driver points, those kept from earlier runs too?', PChar(Caption),
    MB_ICONQUESTION or MB_YESNO) <> IDYES then exit;
  ClearSession;
  SendAllHuds;
  Log('New session');
end;

// Forgets the incidents, the drivers and their points, in the lists, on the map and in the database
procedure TfrmMain.ClearSession;
begin
  if FSteward = nil then exit;
  FSelected := nil;
  lvIncidents.Items.Clear;
  lvDrivers.Items.Clear; // their drivers go
  FSteward.Clear;
  RefreshDrivers;
  LfsRaceMap1.Invalidate;
end;

{ Map }

procedure TfrmMain.actFitToWindowExecute(Sender: TObject);
begin
  LfsRaceMap1.FitToWindow;
end;

// Hotspots as red rings filled translucent in their colour, with their number of incidents, the incidents of the track as dots
// (contacts) and squares (alone) in the colour of their points, balls and cubes on a tilted map,
// the selected one ringed
procedure TfrmMain.LfsRaceMap1PaintWorld(Map: TLfsRaceMap; MapCanvas: TLfsCanvas);
var
  i: Integer;
  R: Single;
  RingColor: TColor;
  Incident: TStewardIncident;
  Place: TLfsRaceMapLocalCanvas;
begin
  if FSteward = nil then exit;
  R := Max(HotspotRadius * Map.Zoom, 3 * IncidentRadius);
  RingColor := LfsBlendColor(Map.BackgroundColor, clRed, 0.7);
  for i := 0 to High(FSteward.Hotspots) do
    begin
      Place := Map.LocalCanvas(FSteward.Hotspots[i].Pos, FSteward.Hotspots[i].Z, 0, true);
      Place.FillCircle(LfsPoint(0, 0), R, RingColor, HotspotOpacity);
      Place.StrokeCircle(LfsPoint(0, 0), R, 2, RingColor);
      Place.TextAbove(IntToStr(FSteward.Hotspots[i].Count), Map.PointFont);
    end;
  // Outlined a pixel wide, half of it outside the shape
  for i := 0 to FSteward.IncidentCount - 1 do
    begin
      Incident := FSteward.Incidents[i];
      if Incident.Track <> FSteward.Track then continue;
      Place := Map.LocalCanvas(Incident.Pos, Incident.Z);
      if Incident.Kind = ikContact then
        Place.SolidCircle(LfsPoint(0, 0), IncidentRadius - 0.5, 1, IncidentColor(Incident), Map.PointLineColor)
      else
        Place.SolidBox(LfsPoint(0, 0), IncidentRadius - 0.5, 1, IncidentColor(Incident), Map.PointLineColor);
    end;
  if Assigned(FSelected) and (FSelected.Track = FSteward.Track) then
    Map.LocalCanvas(FSelected.Pos, FSelected.Z).StrokeCircle(LfsPoint(0, 0), SelectedRadius, 2, Map.PointLineColor);
end;

// The incidents of the current track are in the map's world, as the cars are: none is off the map
procedure TfrmMain.LfsRaceMap1BuildWorld(Map: TLfsRaceMap);
var
  i: Integer;
begin
  if FSteward = nil then exit;
  for i := 0 to FSteward.IncidentCount - 1 do
    if FSteward.Incidents[i].Track = FSteward.Track then
      Map.ExtendWorldTo(FSteward.Incidents[i].Pos);
end;

// An incident under the cursor: the hand and its summary as the hint, while the cursor stays
// within PickRadius of it; its click is LfsRaceMap1MouseUp's
procedure TfrmMain.LfsRaceMap1ObjectAt(Map: TLfsRaceMap; const Point: TLfsPoint; var Found: boolean;
  var Hint: string; var Area: TRect);
var
  Incident: TStewardIncident;
begin
  if FSteward = nil then exit;
  Incident := IncidentAt(Round(Point.X), Round(Point.Y));
  Found := Assigned(Incident);
  if not Found then exit;
  Hint := Incident.Summary;
  Area := Map.ScreenArea(Incident.Pos, Incident.Z, PickRadius);
end;

// The incident of the current track nearest to a point of the map, within PickRadius
function TfrmMain.IncidentAt(X, Y: Integer): TStewardIncident;
var
  i: Integer;
  d, Best: Single;
begin
  Result := nil;
  Best := PickRadius;
  for i := 0 to FSteward.IncidentCount - 1 do
    begin
      if FSteward.Incidents[i].Track <> FSteward.Track then continue;
      d := LfsRaceMap1.ScreenDistance(FSteward.Incidents[i].Pos, FSteward.Incidents[i].Z, LfsPoint(X, Y));
      if d <= Best then
        begin
          Best := d;
          Result := FSteward.Incidents[i];
        end;
    end;
end;

// A click on an incident selects it in the list; a click on a car is the map's (it shows the car in LFS)
procedure TfrmMain.LfsRaceMap1MouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  Incident: TStewardIncident;
begin
  if (Button <> mbLeft) or LfsRaceMap1.IsPanning or Assigned(LfsRaceMap1.PointFromScreenPoint(LfsPoint(X, Y))) then exit;
  Incident := IncidentAt(X, Y);
  if Assigned(Incident) then
    SelectIncident(Incident);
end;

procedure TfrmMain.SelectIncident(Incident: TStewardIncident);
begin
  SelectListItem(lvIncidents, Incident);
end;

// The row of the car viewed in LFS is marked (lvDriversCustomDrawItem); a click on a car on
// the map views it (MouseActions)
procedure TfrmMain.LfsRace1ViewerChange(Sender: TObject; Player: PLfsDriver);
begin
  if FSteward = nil then exit;
  // DriverOf links the driver to the player now viewed: lvDriversCustomDrawItem compares their PLIDs
  ListViewScrollTo(lvDrivers, lvDrivers.FindData(0, FSteward.DriverOf(Player.PLID), true, false));
  lvDrivers.Invalidate;
end;

procedure TfrmMain.lvDriversDblClick(Sender: TObject);
begin
  if Assigned(lvDrivers.Selected) then
    ViewDriver(TStewardDriver(lvDrivers.Selected.Data));
end;

// The driver's car in LFS, when it is on the track
procedure TfrmMain.ViewDriver(Driver: TStewardDriver);
begin
  if Driver = nil then exit;
  if Driver.PLID > 0 then
    LfsGame1.Commands.ViewCar(Driver.PLID)
  else
    Log(Driver.Name + ' is not on the track');
end;

procedure TfrmMain.lvIncidentsSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  if Selected then
    FSelected := TStewardIncident(Item.Data)
  else
    FSelected := nil;
  LfsRaceMap1.Invalidate;
end;

// Shows the car to blame (or the first) in LFS, while it is on the track
procedure TfrmMain.lvIncidentsDblClick(Sender: TObject);
var
  Driver: TStewardDriver;
begin
  if FSelected = nil then exit;
  Driver := FSelected.A;
  if Assigned(FSelected.B) and (FSelected.PointsB > FSelected.PointsA) then
    Driver := FSelected.B;
  ViewDriver(Driver);
end;

end.
