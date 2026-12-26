unit LfsUIRunner_frmMain;

// LfsUI Runner: a window on the data module it shares with LfsUI Runner Console (LfsUIRunner_dmMain, made before this
// form), which runs the projects with their scripts and logs the run. Here the projects are a list, each with a box
// that switches it on or off, also while the others run, and how many settings it has; below it the log (the latest
// line at the end, an error's red; its popup menu copies one and clears it), the race map beside them, how many run and
// the log's last line in the status bar; its tool bar in the flat look (FlatLook_Ui). Add puts projects, or those of a
// list (.lfsrun), into it, Remove takes one out, Move HUDs puts its overlays elsewhere. Run connects and runs those
// that are on, and ends the run when pressed again; Reload (F5) reads them again while they run; Host mode reaches
// every player of the server this LFS hosts (kept in insim.ini); Server chooses one of the servers insim.ini
// names, each with its own list; Server admin switches the project that looks after it;
// Debug log logs every event of the run. The list is that of the last time, or the command line's; autoconnect=1 there
// runs it at start (LfsUIRunner.exe [project [move=0,8]] ... [insim=file] [server=name] [admin=0|1] [debug=0|1]
// [autoconnect=1]).

interface

uses
  Windows, Messages, SysUtils, Classes, Graphics, Controls, Forms, Dialogs, StdCtrls, ExtCtrls, ActnList, ComCtrls,
  ToolWin, ImgList, Menus, LfsTypes, LfsUIProject, LfsUIMultiProjectRunner, LfsRaceMap, LfsDialogs, LfsUIStudio_Common,
  LfsUIRunner_dmMain, LfsUISettings, LfsUIStudio_Settings, LfsUIStudio_frmAbout, FlatLook_Ui;

type
  TForm1 = class(TForm)
    ToolBar1: TToolBar;
    tbAdd: TToolButton;
    tbReload: TToolButton;
    tbRemove: TToolButton;
    tbMove: TToolButton;
    tbSettings: TToolButton;
    tbSep1: TToolButton;
    tbRun: TToolButton;
    tbServer: TToolButton;
    tbHost: TToolButton;
    tbAdmin: TToolButton;
    tbSep2: TToolButton;
    tbDebugLog: TToolButton;
    StatusBar1: TStatusBar;
    ActionList1: TActionList;
    actAdd: TAction;
    actReload: TAction;
    actRemove: TAction;
    actMove: TAction;
    actSettings: TAction;
    actRun: TAction;
    actServer: TAction;
    actHost: TAction;
    actAdmin: TAction;
    actDebugLog: TAction;
    actCopyMessage: TAction;
    actClearMessages: TAction;
    actReadme: TAction;
    actExit: TAction;
    OpenDialog1: TOpenDialog;
    pmMessages: TPopupMenu;
    miCopyMessage: TMenuItem;
    miClearMessages: TMenuItem;
    pmServers: TPopupMenu;
    pmProjects: TPopupMenu;
    miAdd: TMenuItem;
    miRemove: TMenuItem;
    miMove: TMenuItem;
    miSettings: TMenuItem;
    pnlLeft: TPanel;
    lvProjects: TListView;
    Splitter2: TSplitter;
    Panel1: TPanel;
    LfsRaceMap1: TLfsRaceMap;
    Splitter1: TSplitter;
    Memo1: TListBox;
    ImageList1: TImageList;
    ImageListDisabled: TImageList;
    ToolButton1: TToolButton;
    ToolButton2: TToolButton;
    ToolButton3: TToolButton;
    ToolButton4: TToolButton;
    N1: TMenuItem;
    tbAbout: TToolButton;
    actAbout: TAction;
    ToolButton5: TToolButton;
    ToolButton6: TToolButton;
    ToolButton7: TToolButton;
    procedure FormDestroy(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure actAddExecute(Sender: TObject);
    procedure actReloadExecute(Sender: TObject);
    procedure actRemoveExecute(Sender: TObject);
    procedure actMoveExecute(Sender: TObject);
    procedure actSettingsExecute(Sender: TObject);
    procedure lvProjectsChange(Sender: TObject; Item: TListItem; Change: TItemChange);
    procedure lvProjectsMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure lvProjectsMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure lvProjectsMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure actRunExecute(Sender: TObject);
    procedure actServerExecute(Sender: TObject);
    procedure pmServersPopup(Sender: TObject);
    procedure actHostExecute(Sender: TObject);
    procedure actAdminExecute(Sender: TObject);
    procedure ActionList1Update(Action: TBasicAction; var Handled: Boolean);
    procedure actDebugLogExecute(Sender: TObject);
    procedure actCopyMessageExecute(Sender: TObject);
    procedure actClearMessagesExecute(Sender: TObject);
    procedure actReadmeExecute(Sender: TObject);
    procedure actAboutExecute(Sender: TObject);
    procedure actExitExecute(Sender: TObject);
  private
    FShowing: boolean; // the list is brought up to date: a box that changes is no click
    FDragging: boolean; // the mouse went down on the selected project's row, not on its box
    function Selected: TLfsUIProjectRun;
    function SettingsCell(Run: TLfsUIProjectRun): string;
    procedure AddProject(const FileName: string);
    procedure AddLine(Sender: TObject; const Text: string; Kind: TLfsLogKind);
    procedure ShowProjects(Sender: TObject);
    procedure ServerClick(Sender: TObject);
    procedure ShowServer;
    procedure SwitchHost(Value: boolean);
  end;

var
  Form1: TForm1;

implementation

{$R *.dfm}

const
  // The status bar's panels
  PanelProjects = 0;
  PanelLog = 1;

// The data module's log and the projects' changes come here; those of the command line or of the last time, run with
// autoconnect=1 on the command line
procedure TForm1.FormShow(Sender: TObject);
var
  Read: boolean;
begin
  MakeLogList(Memo1);
  dmMain.OnLine := AddLine;
  Read := dmMain.ReadSettings;
  if Read then dmMain.TellServer;
  dmMain.LfsUIMultiProjectRunner1.OnChange := ShowProjects;
  actDebugLog.Checked := dmMain.DebugLog;
  dmMain.LfsInSim1.ReadConfigFile;
  ShowServer;
  ShowProjects(nil);
  if Read and (LfsParamValue('autoconnect') = '1') then dmMain.LfsUIMultiProjectRunner1.Connect;
end;

// The data module outlives the form (it was made first): its log and changes no longer come here
procedure TForm1.FormDestroy(Sender: TObject);
begin
  dmMain.OnLine := nil;
  dmMain.LfsUIMultiProjectRunner1.OnChange := nil;
end;

// A line of the log, at its end, in the colour of its Kind, and in the status bar; past MaxLogLines the oldest go
// (a run of days would otherwise keep every line)
procedure TForm1.AddLine(Sender: TObject; const Text: string; Kind: TLfsLogKind);
const
  MaxLogLines = 5000;
begin
  AddLogLine(Memo1, Text, Kind, MaxLogLines);
  StatusBar1.Panels[PanelLog].Text := Text;
end;

// How many settings the project has, and how many were changed; '' for none
function TForm1.SettingsCell(Run: TLfsUIProjectRun): string;
begin
  Result := '';
  if Run.SettingCount > 0 then Result := IntToStr(Run.SettingCount);
  if Run.ChosenCount > 0 then Result := Format('%s, %d changed', [Result, Run.ChosenCount]);
end;

// The list, how many projects run, and the caption, which names the project when there is one, and the server
procedure TForm1.ShowProjects(Sender: TObject);
var
  Document: string;
  Item: TListItem;
  Run: TLfsUIProjectRun;
  i: Integer;
begin
  FShowing := true;
  with dmMain.LfsUIMultiProjectRunner1 do
    try
      CutRows(lvProjects, Projects.Count);
      for i := 0 to Projects.Count - 1 do
        begin
          Run := Projects[i];
          Item := SetRow(lvProjects, i, [Run.Title, Run.State, SettingsCell(Run), Run.OverlayMove,
            ExtractFilePath(Run.FullName)]);
          if Item.Checked <> Run.Enabled then Item.Checked := Run.Enabled;
        end;
      if Projects.Count = 0 then
        StatusBar1.Panels[PanelProjects].Text := 'No projects: Add one made in LfsUI Studio'
      else
        StatusBar1.Panels[PanelProjects].Text := Format('Projects: %d, running: %d',
          [Projects.Count, Projects.Running]);
      Document := InSim.Server;
      if Projects.Count = 1 then Document := Projects[0].Title + ' - ' + Document;
      SetProgramCaption(Self, Document);
    finally
      FShowing := false;
    end;
end;

// The project of the row selected, nil for none
function TForm1.Selected: TLfsUIProjectRun;
begin
  if lvProjects.Selected = nil then
    Result := nil
  else
    Result := dmMain.LfsUIMultiProjectRunner1.Projects[lvProjects.Selected.Index];
end;

// A row's box clicked (or Space): its project on or off, that of Server admin by its action
procedure TForm1.lvProjectsChange(Sender: TObject; Item: TListItem; Change: TItemChange);
var
  Run: TLfsUIProjectRun;
begin
  if FShowing or (Change <> ctState) then exit;
  Run := dmMain.LfsUIMultiProjectRunner1.Projects[Item.Index];
  if Item.Checked = Run.Enabled then exit;
  if Run = dmMain.ServerAdminRun then actAdmin.Execute else Run.Enabled := Item.Checked;
end;

// A double click: the settings of the row's project; on its box the two clicks only switch it. The list view has selected
// the row already
procedure TForm1.lvProjectsMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  FDragging := false;
  if (Button <> mbLeft) or (htOnStateIcon in lvProjects.GetHitTestInfoAt(X, Y)) then exit;
  if ssDouble in Shift then
    actSettings.Execute
  else
    FDragging := Assigned(lvProjects.Selected) and (lvProjects.GetItemAt(X, Y) = lvProjects.Selected);
end;

// The selected project dragged: it takes the place of the row under the mouse at once, and the row beyond comes into view.
// The button let go outside the list is seen as the mouse comes back
procedure TForm1.lvProjectsMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
var
  Item: TListItem;
  Place, Beyond: Integer;
begin
  FDragging := FDragging and (ssLeft in Shift) and Assigned(lvProjects.Selected);
  if FDragging then lvProjects.Cursor := crDrag else lvProjects.Cursor := crDefault;
  if not FDragging then exit;
  Item := lvProjects.GetItemAt(X, Y);
  if (Item = nil) or Item.Selected then exit;
  Place := Item.Index;
  if Place > lvProjects.Selected.Index then Beyond := Place + 1 else Beyond := Place - 1;
  Selected.Index := Place;
  Item.Selected := true;
  Item.Focused := true;
  if (Beyond >= 0) and (Beyond < lvProjects.Items.Count) then lvProjects.Items[Beyond].MakeVisible(false);
end;

procedure TForm1.lvProjectsMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  lvProjectsMouseMove(Sender, Shift, X, Y);
end;

// A project, or those of a list; one that is there already, or none at all, is told
procedure TForm1.AddProject(const FileName: string);
begin
  with dmMain, LfsUIMultiProjectRunner1 do
    if SameText(ExtractFileExt(FileName), LfsUIProjectListExt) then
      AddList(FileName)
    else if Projects.Find(FileName) <> nil then
      AddLog(FileName + ' is in the list already')
    else if not TLfsUIProject.IsProjectFile(FileName) then
      AddLog(FileName + ' is no project of LfsUI Studio', lkError)
    else
      TLfsUIProjectRun(Projects.Add).FileName := FileName;
end;

// The dialog opens in the projects' folder beside the program, in the program's own when there is none
procedure TForm1.actAddExecute(Sender: TObject);
var
  Folder: string;
  i: Integer;
begin
  Folder := LfsProgramFile(LfsProjectsFolder);
  if not DirectoryExists(Folder) then Folder := '';
  LfsDialogFolder(OpenDialog1, Folder);
  if not OpenDialog1.Execute then exit;
  for i := 0 to OpenDialog1.Files.Count - 1 do
    AddProject(OpenDialog1.Files[i]);
end;

procedure TForm1.actRemoveExecute(Sender: TObject);
begin
  Selected.Free;
end;

procedure TForm1.actMoveExecute(Sender: TObject);
var
  Run: TLfsUIProjectRun;
  Value: string;
begin
  Run := Selected;
  Value := Run.OverlayMove;
  if not LfsInputText(Format('HUDs of %s so far to the right and down, as 0,8', [Run.Title]), Value) then exit;
  try
    Run.OverlayMove := Trim(Value);
  except
    on E: Exception do Ask(E.Message, mtError, [mbOK]);
  end;
end;

// The settings the project's script has, kept beside it; it is read again with them, also while it runs
procedure TForm1.actSettingsExecute(Sender: TObject);
var
  Run: TLfsUIProjectRun;
  Settings: TLfsUISettings;
begin
  Run := Selected;
  Settings := nil;
  try
    try
      Settings := Run.Settings;
      if EditSettings(Run.Title, Settings) then Run.Reload;
    except
      on E: Exception do Ask(E.Message, mtError, [mbOK]);
    end;
  finally
    Settings.Free;
  end;
end;

procedure TForm1.actReloadExecute(Sender: TObject);
begin
  dmMain.Reload;
end;

// Connects and runs the projects that are on, as soon as there is an LFS, or ends the run
procedure TForm1.actRunExecute(Sender: TObject);
begin
  with dmMain.LfsUIMultiProjectRunner1 do
    if Connected or Waiting then Disconnect else Connect;
end;

// The button has the server's name
procedure TForm1.ShowServer;
begin
  actServer.Caption := MenuText(dmMain.LfsInSim1.Server);
end;

// The button opens its menu, as the arrow beside it does
procedure TForm1.actServerExecute(Sender: TObject);
begin
  tbServer.CheckMenuDropdown;
end;

// The servers as insim.ini has them now, the one chosen marked, each item's name its Hint
procedure TForm1.pmServersPopup(Sender: TObject);
var
  Names: TStringList;
  Item: TMenuItem;
  i: Integer;
begin
  Names := TStringList.Create;
  try
    dmMain.LfsInSim1.GetServers(Names);
    pmServers.Items.Clear;
    for i := 0 to Names.Count - 1 do
      begin
        Item := TMenuItem.Create(pmServers);
        Item.Caption := MenuText(Names[i]);
        Item.Hint := Names[i];
        Item.RadioItem := true;
        Item.Checked := SameText(Names[i], dmMain.LfsInSim1.Server);
        Item.OnClick := ServerClick;
        pmServers.Items.Add(Item);
      end;
  finally
    Names.Free;
  end;
end;

procedure TForm1.ServerClick(Sender: TObject);
begin
  if (Sender as TMenuItem).Checked then exit;
  try
    dmMain.ChooseServer((Sender as TMenuItem).Hint);
  except
    on E: Exception do Ask(E.Message, mtError, [mbOK]);
  end;
  ShowServer;
  ShowProjects(nil);
end;

// Host mode for the next run, in the file LfsUI Studio reads too
procedure TForm1.SwitchHost(Value: boolean);
const
  States: array[boolean] of string = ('off: only this computer''s player is reached',
    'on: every player of the server is reached, when this LFS hosts it');
begin
  with dmMain, LfsInSim1 do
    try
      WriteConfigKey('Host', BoolToStr(Value, true));
      Host := Value;
      AddLog('Host mode ' + States[Host]);
    except
      on E: Exception do AddLog(Format('Host mode could not be kept in %s: %s', [ConfigFileName, E.Message]), lkError);
    end;
end;

// AutoCheck has switched it already. Without host mode Server admin does nothing: it goes off with it
procedure TForm1.actHostExecute(Sender: TObject);
begin
  SwitchHost(actHost.Checked);
  if not dmMain.LfsInSim1.Host then dmMain.ServerAdmin := false;
end;

// AutoCheck has switched it already. It does nothing without host mode, which comes with it: LFS is told of that only as
// the connection begins, so a run begins again
procedure TForm1.actAdminExecute(Sender: TObject);
var
  Again: boolean;
begin
  with dmMain, LfsUIMultiProjectRunner1 do
    begin
      Again := actAdmin.Checked and not LfsInSim1.Host and (Connected or Waiting);
      if Again then Disconnect;
      if actAdmin.Checked and not LfsInSim1.Host then SwitchHost(true);
      ServerAdmin := actAdmin.Checked;
      if Again then Connect;
    end;
end;

procedure TForm1.ActionList1Update(Action: TBasicAction; var Handled: Boolean);
begin
  with dmMain.LfsUIMultiProjectRunner1 do
    begin
      actReload.Enabled := Projects.Count > 0;
      actRun.Enabled := Projects.Count > 0;
      actRun.Checked := Connected or Waiting;
      actHost.Enabled := not actRun.Checked;
      actServer.Enabled := actHost.Enabled;
    end;
  actHost.Checked := dmMain.LfsInSim1.Host;
  actAdmin.Checked := dmMain.ServerAdmin;
  actRemove.Enabled := Assigned(lvProjects.Selected);
  actMove.Enabled := actRemove.Enabled;
  actSettings.Enabled := actRemove.Enabled and (Selected.SettingCount > 0);
  actCopyMessage.Enabled := Memo1.ItemIndex >= 0;
  actClearMessages.Enabled := Memo1.Items.Count > 0;
end;

// AutoCheck has switched it already
procedure TForm1.actDebugLogExecute(Sender: TObject);
begin
  dmMain.DebugLog := actDebugLog.Checked;
end;

// The popup menu of the log
procedure TForm1.actCopyMessageExecute(Sender: TObject);
begin
  CopyLogLine(Memo1);
end;

procedure TForm1.actClearMessagesExecute(Sender: TObject);
begin
  Memo1.Clear;
end;

procedure TForm1.actReadmeExecute(Sender: TObject);
begin
  OpenHelp;
end;

procedure TForm1.actAboutExecute(Sender: TObject);
begin
  frmAbout.ShowModal;
end;

procedure TForm1.actExitExecute(Sender: TObject);
begin
  Close;
end;

end.
