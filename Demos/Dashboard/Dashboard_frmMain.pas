{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit Dashboard_frmMain;

{$INCLUDE ..\..\Source\LfsDefines.inc}

interface

uses
  Windows, Messages, SysUtils, Variants, Classes, Graphics, Controls, Forms,
  ExtCtrls, ComCtrls, ImgList, ActnList, StdCtrls, commctrl, Math, Dialogs,
  InSim, LfsGame, LfsOutSim, LfsRace, LfsRaceMap, LfsTypes,
  LfsCanvas, LfsSocket, LfsControls, LfsLogView, LfsSplitPanel;

type
  TLogType = (ltChat, ltConsole, ltDebug);

const
  LogTypeText: array[ltChat..ltDebug] of string = ('chat', 'console', 'debug');

type
  TfrmMain = class(TForm)
    ActionList1: TActionList;
    actConnect: TAction;
    actDisconnect: TAction;
    actFitToWindow: TAction;
    actGauges: TAction;
    pnlHeader: TPanel;
    btnConnect: TButton;
    btnDisconnect: TButton;
    btnFitToWindow: TButton;
    chkGauges: TCheckBox;
    cbCarStyle: TComboBox;
    LfsGame1: TLfsGame;
    StatusBar1: TStatusBar;
    actConsole: TAction;
    LfsRace1: TLfsRace;
    Shape3: TShape;
    Panel1: TLfsSplitPanel;
    Panel2: TLfsSplitPanel;
    pnlPlayers: TLfsSplitPanel;
    pnlLog: TLfsSplitPanel;
    pnlMap: TLfsSplitPanel;
    lvPlayers: TListView;
    LfsRaceMap1: TLfsRaceMap;
    Bevel1: TBevel;
    Memo1: TLfsLogView;

    // Event handler declarations
    procedure FormCreate(Sender: TObject);
    procedure ActionList1Update(Action: TBasicAction; var Handled: Boolean);
    procedure actConnectExecute(Sender: TObject);
    procedure actDisconnectExecute(Sender: TObject);
    procedure actFitToWindowExecute(Sender: TObject);
    procedure actGaugesExecute(Sender: TObject);
    procedure lvPlayersCustomDrawItem(Sender: TCustomListView; item: TListItem; State: TCustomDrawState; var DefaultDraw: Boolean);
    procedure lvPlayersCompare(Sender: TObject; Item1, Item2: TListItem; Data: Integer; var Compare: Integer);
    procedure lvPlayersColumnClick(Sender: TObject; Column: TListColumn);
    procedure LfsError(Sender: TObject; const ErrorMessage: string);
    procedure LfsGame1Connect(Sender: TObject; VER: IS_VER);
    procedure LfsGame1Disconnect(Sender: TObject);
    procedure LfsGame1Packet(Sender: TObject; const PacketType: Byte; const Packet);
    procedure LfsRace1Update(Sender: TObject);
    procedure Memo1DblClick(Sender: TObject);
    procedure LfsRace1PlayerAdd(Sender: TObject; Player: PLfsDriver);
    procedure LfsRace1PlayerRemove(Sender: TObject; Player: PLfsDriver);
    procedure LfsGame1Console(Sender: TObject; const Text: string; const Chat: Boolean);
    procedure lvPlayersDblClick(Sender: TObject);
    procedure LfsRace1ViewerChange(Sender: TObject; Player: PLfsDriver);
    procedure LfsGame1Gauges(Sender: TObject; const Gauges: OutGaugePack);
    procedure LfsGame1Physics(Sender: TObject; const Physics: TLfsOutSimData);
  private
    { Private declarations }
    procedure Log(Text: string; LogType: TLogType = ltDebug); overload;
    procedure Log(Fmt: string; const Args: array of const; LogType: TLogType = ltDebug); overload;
    procedure ResetValues;
  protected
    procedure WMShowWindow(var Message: TWMShowWindow); message WM_SHOWWINDOW;
  public
    { Public declarations }
  end;

var
  frmMain: TfrmMain;
  SortColumn: Integer = 0; // Current sort column for player list: name
  SortOrderAsc: Boolean = true; // Sort order flag

implementation

uses
  LfsDialogs, DemoCommon, Dashboard_frmGauges;

{$R *.dfm}

{ TfrmMain }

procedure TfrmMain.FormCreate(Sender: TObject);
begin
  Caption := Application.Title;
  LinkCarStyles(cbCarStyle, [LfsRaceMap1]);

  lvPlayers.DoubleBuffered := true;
  ShowSortArrow(lvPlayers, SortColumn, SortOrderAsc);
  //Memo1.DoubleBuffered := true;

  frmGauges := TfrmGauges.Create(Self); // Hidden until Gauges is checked
  frmGauges.Link(LfsRace1);

  Memo1.Clear;
  ResetValues; // Reset form values to default state

  lvPlayersColumnClick(lvPlayers, lvPlayers.Columns[0]); // Initialize sort column and arrows for player list
end;

// Hidden and shown again as the application minimizes and restores: the windows this form owns
// (the Gauges window) follow. Windows hides and shows only the windows owned by the minimized
// window, the application's, not the windows those own in turn.
procedure TfrmMain.WMShowWindow(var Message: TWMShowWindow);
begin
  inherited;
  case Message.Status of
    SW_PARENTCLOSING: ShowOwnedPopups(Handle, false);
    SW_PARENTOPENING: ShowOwnedPopups(Handle, true);
  end;
end;

procedure TfrmMain.Log(Text: string; LogType: TLogType);
const
  Kinds: array[TLogType] of TLfsLogKind = (lkMessage, lkMessage, lkPlain); // LFS's own messages have colour codes
begin
  Memo1.Add('[' + LogTypeText[LogType] + '] ' + Text, Kinds[LogType]); // Log message to output form
  // Update status bar for system and debug messages, without the colour codes
  if LogType in [ltConsole, ltDebug] then StatusBar1.SimpleText := Memo1.Texts[Memo1.Items.Count - 1];
end;

procedure TfrmMain.Log(Fmt: string; const Args: array of const; LogType: TLogType);
begin
  Log(Format(Fmt, Args), LogType); // Format the message and log it
end;

procedure TfrmMain.ResetValues;
begin
  LfsRaceMap1.Rotate(true); // Reset race map rotation to default position
end;

procedure TfrmMain.ActionList1Update(Action: TBasicAction; var Handled: Boolean);
begin
  actConnect.Enabled := not LfsGame1.Active;
  actDisconnect.Enabled := LfsGame1.Active;
  actFitToWindow.Enabled := LfsGame1.Active and LfsRaceMap1.CanFitToWindow;
  actGauges.Checked := frmGauges.Visible;
end;

// The Gauges window, which has no title bar to close it: shown while checked
procedure TfrmMain.actGaugesExecute(Sender: TObject);
begin
  frmGauges.Visible := actGauges.Checked;
end;

// With the settings of the running LFS (no Address), its OutGauge and OutSim too: the game has events for them
procedure TfrmMain.actConnectExecute(Sender: TObject);
begin
  LfsGame1.Active := true;
end;

procedure TfrmMain.actDisconnectExecute(Sender: TObject);
begin
  LfsGame1.Active := false;
end;

procedure TfrmMain.actFitToWindowExecute(Sender: TObject);
begin
  LfsRaceMap1.FitToWindow;
end;

procedure TfrmMain.Memo1DblClick(Sender: TObject);
begin
  Memo1.Clear; // Clear the log
end;

procedure TfrmMain.LfsError(Sender: TObject; const ErrorMessage: string);
begin
  Log(ErrorMessage); // Log the error message to the console
end;

procedure TfrmMain.LfsGame1Connect(Sender: TObject; VER: IS_VER);
begin
  // Log connection details to InSim console
  LfsGame1.Commands.Message(Format('InSim connected [%s %s - InSim %d]', [VER.Product, VER.Version, VER.InSimVer]));
  Log('InSim Connected.'); // Log connection status
  ShowConnected(LfsRaceMap1, true);
end;

procedure TfrmMain.LfsGame1Console(Sender: TObject; const Text: string;
  const Chat: Boolean);
begin
  // Log console message, differentiating between chat and system messages
  Log(LfsFromText(Text), TLogType(iif(Chat, byte(ltChat), byte(ltConsole))));
end;

procedure TfrmMain.LfsGame1Disconnect(Sender: TObject);
begin
  ResetValues; // Reset form values to default state
  frmGauges.ResetValues; // OutSim and OutGauge stopped with the game
  Log('InSim Disconnected.'); // Log disconnection status
  ShowConnected(LfsRaceMap1, false);
end;

procedure TfrmMain.LfsGame1Gauges(Sender: TObject; const Gauges: OutGaugePack);
begin
  frmGauges.ShowOutGauge(Gauges);
end;

procedure TfrmMain.LfsGame1Physics(Sender: TObject; const Physics: TLfsOutSimData);
begin
  frmGauges.ShowOutSim(Physics);
end;

procedure TfrmMain.LfsGame1Packet(Sender: TObject; const PacketType: Byte; const Packet);
begin
  if (PacketType in []) then // Add specific packet types if needed
    Log(Format('Packet: %d = "%s"', [PacketType, ISP_DESC[PacketType]])); // Log packet information
end;

procedure TfrmMain.lvPlayersCustomDrawItem(Sender: TCustomListView; item: TListItem; State: TCustomDrawState; var DefaultDraw: Boolean);
var
  Player: PLfsDriver;
begin
  if not PlainRow(State) then exit;

  Player := PLfsDriver(item.Data);

  // Highlight the currently viewed player
  if (LfsRace1.ViewPLID = Player.PLID) then
    MarkViewedRow(Sender.Canvas)
  else if LfsSpeed(Player.Info.Speed) = 0 then
    begin
      // Sender.Canvas.Brush.Color := clWindow; // Set background color for stationary player
      Sender.Canvas.Font.Color := clRed; // Set text color for stationary player
    end
  else
    DefaultDraw := true;
end;

procedure TfrmMain.lvPlayersCompare(Sender: TObject; Item1, Item2: TListItem; Data: Integer; var Compare: Integer);
var
  column: TListColumn;
  text1, text2: string;
begin
  // No exceptions here: the list is sorted on every update, and under the debugger each
  // exception stops the program. An empty or non-numeric cell sorts first.
  Compare := 0;
  if (SortColumn = 0) then
    Compare := CompareText(Item1.Caption, Item2.Caption) // Sort by player name
  else if (Item1.SubItems.Count >= SortColumn) and (Item2.SubItems.Count >= SortColumn) then
    begin
      column := TListView(Sender).Columns[SortColumn];

      text1 := Item1.SubItems[SortColumn - 1];
      text2 := Item2.SubItems[SortColumn - 1];

      if column.Tag = 1 then
        Compare := CompareText(text1, text2) // Sort text columns
      else
        Compare := CompareValue(StrToIntDef(text1, Low(Integer)), StrToIntDef(text2, Low(Integer))); // Sort numeric columns
    end;
  if not SortOrderAsc then Compare := Compare * -1; // Reverse order if descending
end;

procedure TfrmMain.lvPlayersColumnClick(Sender: TObject; Column: TListColumn);
begin
  SortByColumn(TListView(Sender), Column.Index, SortColumn, SortOrderAsc);
end;

procedure TfrmMain.LfsRace1PlayerAdd(Sender: TObject; Player: PLfsDriver);
var
  listitem: TListItem;
begin
  listitem := AddListItem(lvPlayers); // A row with an empty cell for each column
  Player.Data := listitem; // Associate the list item with the player
  listitem.Data := Player; // Associate the player with the list item
end;

procedure TfrmMain.LfsRace1PlayerRemove(Sender: TObject; Player: PLfsDriver);
begin
  if Player.Data = nil then exit;

  TListItem(Player.Data).delete; // Remove the list item
  Player.Data := nil; // Clear the player's associated data
end;

procedure TfrmMain.LfsRace1Update(Sender: TObject);
var
  Slot: Integer;
  listitem: TListItem;
  ViewPlayer, Player: PLfsDriver;
  relative_position: TLfsRacePosition;
  relative_direction: TLfsRaceDirections;
  Dir: TLfsRaceDirection;
  race: TLfsRace;
begin
  Race := TLfsRace(Sender); // Get the race object from the sender
  ViewPlayer := Race.Player(Race.ViewPLID); // Get the currently viewed player

  SendMessage(lvPlayers.Handle, WM_SETREDRAW, 0, 0); // Disable redrawing for performance

  Slot := 0;
  while Race.NextReady(Slot, Player) do // Every player in the race
    begin
      // Calculate player position relative to ViewPLID
      if (Race.ViewPLID = 0) or (Player.PLID = Race.ViewPLID) then
        begin
          relative_position.Distance := 0; // Set distance to 0 if it's the viewed player or no specific view
          relative_position.Radar := []; // Clear radar information
        end
      else
        relative_position := Race.RelativePosition(ViewPlayer.Info, Player.Info); // Calculate position relative to viewed player
      relative_direction := [];
      if Race.Direction(relative_position.Radar, Dir) then
        Include(relative_direction, Dir);

      listitem := TListItem(Player.Data); // Get the list item associated with the player

      // Update list item columns with player data
      SetCell(listitem, -1, LfsColorless(LfsStr(Player.PName))); // Player name without color codes
      SetCell(listitem, 0, IntToStr(Player.PLID));
      if Player.Connection <> nil then
        begin
          SetCell(listitem, 1, LfsStr(Player.Connection.UName));
          SetCell(listitem, 2, IntToStr(Player.UCID));
        end
      else
        begin
          SetCell(listitem, 1, '');
          SetCell(listitem, 2, '');
        end;
      SetCell(listitem, 3, IntToStr(Player.Info.Position)); // Race position
      SetCell(listitem, 4, IntToStr(Player.Info.Lap));
      SetCell(listitem, 5, IntToStr(LfsUnitL(Player.Info.X)));
      SetCell(listitem, 6, IntToStr(LfsUnitL(Player.Info.Y)));
      SetCell(listitem, 7, IntToStr(LfsUnitL(Player.Info.Z)));
      SetCell(listitem, 8, IntToStr(LfsSpeed(Player.Info.Speed)));
      SetCell(listitem, 9, Race.DirectionsToStr(Race.Directions(Player))); // Directions of the cars around the player
      SetCell(listitem, 10, Format('%.*d %s', [4, LfsUnitL(relative_position.Distance), Race.DirectionsToStr(relative_direction)])); // Distance and direction from the viewed player
    end;

  SendMessage(lvPlayers.Handle, WM_SETREDRAW, 1, 0); // Re-enable redrawing
  lvPlayers.AlphaSort; // Sort the list view
end;

procedure TfrmMain.lvPlayersDblClick(Sender: TObject);
var
  Player: PLfsDriver;
begin
  if Assigned(lvPlayers.Selected) then // Check if a player is selected
    begin
      Player := PLfsDriver(lvPlayers.Selected.Data); // Get the selected player data
      LfsGame1.Commands.ViewCar(Player.PLID); // Send SCC packet to change view to selected player
    end;
end;

procedure TfrmMain.LfsRace1ViewerChange(Sender: TObject;
  Player: PLfsDriver);
var
  listitem: TListItem;
begin
  if lvPlayers.Items.Count = 0 then exit; // Exit if player list is empty

  listitem := TListItem(LfsRace1.Player(Player.PLID).Data);

  // Scroll to the viewed player in the list if it's sorted by name
  if Assigned(listitem) and (SortColumn = 0) then
    ListViewScrollTo(lvPlayers, listitem);
end;

end.

