{**********************************************************}
{                                                          }
{     LfsUI Studio                                         }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the GNU General Public License,       }
{     version 3 or later: see LICENSE.txt                  }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsUIRunner_frmMain;

// LfsUI Runner: a window on the data module it shares with LfsUI Runner Console (LfsUIRunner_dmMain, made before this
// form), which runs the projects with their scripts and logs the run. Here the projects are a list, each with a box
// that switches it on or off, also while the others run, and how many settings it has; below it the log (the latest
// line at the end, an error's red; its popup menu copies one and clears it), the race map beside them, how many run and
// the log's last line in the status bar. Add puts projects, or those of a list (.lfsgroup), into the list, Remove takes
// one out, Hub installs one others share (LfsUIStudio_frmHub) and adds it, Move HUDs puts its overlays elsewhere, Open
// in LfsUI Studio opens it there. The list is a group, a file (.lfsgroup) that is made new, opened (Reopen: one of the last) and saved as a document: nothing
// is written without Save, and changes are asked about before another group, another server or the end. Run
// connects and runs those that are on, once the list is in a group, and ends the run when pressed again; Record records it for LfsUI Player;
// Reload (F5) reads them again while they run; Host mode reaches every player of the server this LFS hosts (kept in server.ini); Server chooses one of the
// servers server.ini names, each with its own list, and its menu edits them; Server admin switches the project that
// looks after it; Debug log logs every event of the run, Log console what LFS writes on its screen, the chat too; Tools > Options has
// the folder of the recordings (LfsUIRunner_frmOptions), Tools > Theme the theme of all the programs. A newer release is offered at start (LfsUIStudio_Update).
// The list is the group the server had last, or the command line's; autoconnect=1 there runs it at start, in a group or not
// (LfsUIRunner.exe [project [move=0,8]] ... [insim=file] [server=name] [admin=0|1] [debug=0|1]
// [autoconnect=1] [record=0|1] [flush=1] [days=3]).

interface

uses
  Windows, Messages, SysUtils, Classes, Graphics, Controls, Forms, Dialogs, StdCtrls, ExtCtrls, ActnList, ComCtrls,
  ToolWin, ImgList, Menus, LfsTypes, LfsUIProject, LfsUIProjectRunner, LfsRaceMap, LfsLogView, LfsDialogs,
  LfsUI_Common, LfsUIRunner_dmMain, LfsUISettings, LfsUIStudio_Settings, LfsUIStudio_frmHub, LfsUIStudio_frmInsimEdit,
  LfsUIStudio_Update, LfsUIRelease, LfsUIStudio_frmAbout, LfsCanvas,
  LfsControls, LfsSplitPanel, ThemeUi;

type
  TfrmMain = class(TForm)
    ToolBar1: TToolBar;
    tbOpen: TToolButton;
    tbSave: TToolButton;
    ToolButton9: TToolButton;
    tbAdd: TToolButton;
    tbHub: TToolButton;
    tbReload: TToolButton;
    tbRemove: TToolButton;
    tbMove: TToolButton;
    tbSettings: TToolButton;
    tbSep1: TToolButton;
    tbRun: TToolButton;
    tbRecord: TToolButton;
    tbServer: TToolButton;
    tbHost: TToolButton;
    tbWatch: TToolButton;
    tbAdmin: TToolButton;
    tbSep2: TToolButton;
    tbDebugLog: TToolButton;
    tbLogConsole: TToolButton;
    StatusBar1: TStatusBar;
    ActionList1: TActionList;
    actNew: TAction;
    actOpen: TAction;
    actSave: TAction;
    actSaveAs: TAction;
    actClearRecent: TAction;
    actAdd: TAction;
    actHub: TAction;
    actReload: TAction;
    actRemove: TAction;
    actMove: TAction;
    actSettings: TAction;
    actRun: TAction;
    actRecord: TAction;
    actServer: TAction;
    actEditServers: TAction;
    actHost: TAction;
    actWatch: TAction;
    actAdmin: TAction;
    actDebugLog: TAction;
    actLogConsole: TAction;
    actCopyMessage: TAction;
    actClearMessages: TAction;
    actRecordings: TAction;
    actOptions: TAction;
    actReadme: TAction;
    actExit: TAction;
    OpenDialog1: TOpenDialog;
    dlgOpenGroup: TOpenDialog;
    dlgSaveGroup: TSaveDialog;
    pmRecent: TPopupMenu;
    N12: TMenuItem;
    miClearRecent: TMenuItem;
    pmMessages: TPopupMenu;
    miCopyMessage: TMenuItem;
    miClearMessages: TMenuItem;
    N4: TMenuItem;
    miRecordings: TMenuItem;
    pmServers: TPopupMenu;
    N3: TMenuItem;
    miEditServers: TMenuItem;
    pmProjects: TPopupMenu;
    miAdd: TMenuItem;
    miHub: TMenuItem;
    miRemove: TMenuItem;
    miMove: TMenuItem;
    miSettings: TMenuItem;
    pnlLeft: TLfsSplitPanel;
    lvProjects: TListView;
    Panel1: TLfsSplitPanel;
    pnlProjects: TLfsSplitPanel;
    pnlLog: TLfsSplitPanel;
    pnlMap: TLfsSplitPanel;
    LfsRaceMap1: TLfsRaceMap;
    LfsLogView1: TLfsLogView;
    ImageList1: TImageList;
    ImageListDisabled: TImageList;
    ToolButton1: TToolButton;
    N1: TMenuItem;
    actAbout: TAction;
    ToolButton6: TToolButton;
    ToolButton7: TToolButton;
    ToolButton8: TToolButton;
    MainMenu1: TMainMenu;
    File1: TMenuItem;
    mnuNew: TMenuItem;
    mnuOpen: TMenuItem;
    mnuRecent: TMenuItem;
    N13: TMenuItem;
    mnuClearRecent: TMenuItem;
    mnuSave: TMenuItem;
    mnuSaveAs: TMenuItem;
    N14: TMenuItem;
    Add1: TMenuItem;
    mnuHub: TMenuItem;
    N5: TMenuItem;
    mnuExit: TMenuItem;
    mnuProject: TMenuItem;
    mnuSettings: TMenuItem;
    mnuMove: TMenuItem;
    N6: TMenuItem;
    mnuReload: TMenuItem;
    N7: TMenuItem;
    mnuRemove: TMenuItem;
    mnuRun: TMenuItem;
    mnuRunLfs: TMenuItem;
    N8: TMenuItem;
    mnuRecord: TMenuItem;
    mnuRecordings: TMenuItem;
    N9: TMenuItem;
    mnuHost: TMenuItem;
    mnuWatch: TMenuItem;
    mnuAdmin: TMenuItem;
    mnuEditServers: TMenuItem;
    mnuView: TMenuItem;
    mnuDebugLog: TMenuItem;
    mnuLogConsole: TMenuItem;
    N10: TMenuItem;
    mnuClear: TMenuItem;
    mnuTools: TMenuItem;
    mnuOptions: TMenuItem;
    N20: TMenuItem;
    mnuTheme: TMenuItem;
    mnuHelp: TMenuItem;
    mnuReadme: TMenuItem;
    N11: TMenuItem;
    mnuAbout: TMenuItem;
    ToolButton10: TToolButton;
    N15: TMenuItem;
    N16: TMenuItem;
    N17: TMenuItem;
    ToolButton11: TToolButton;
    N19: TMenuItem;
    actLapper: TAction;
    mnuLapper: TMenuItem;
    actStudio: TAction;
    tbStudio: TToolButton;
    mnuStudio: TMenuItem;
    miStudio: TMenuItem;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure actNewExecute(Sender: TObject);
    procedure actOpenExecute(Sender: TObject);
    procedure actSaveExecute(Sender: TObject);
    procedure actSaveAsExecute(Sender: TObject);
    procedure actLapperExecute(Sender: TObject);
    procedure actClearRecentExecute(Sender: TObject);
    procedure actAddExecute(Sender: TObject);
    procedure actHubExecute(Sender: TObject);
    procedure actReloadExecute(Sender: TObject);
    procedure actRemoveExecute(Sender: TObject);
    procedure actMoveExecute(Sender: TObject);
    procedure actSettingsExecute(Sender: TObject);
    procedure actStudioExecute(Sender: TObject);
    procedure lvProjectsChange(Sender: TObject; Item: TListItem; Change: TItemChange);
    procedure lvProjectsMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure actRunExecute(Sender: TObject);
    procedure actHostExecute(Sender: TObject);
    procedure actWatchExecute(Sender: TObject);
    procedure actAdminExecute(Sender: TObject);
    procedure ActionList1Update(Action: TBasicAction; var Handled: Boolean);
    procedure actDebugLogExecute(Sender: TObject);
    procedure actLogConsoleExecute(Sender: TObject);
    procedure actCopyMessageExecute(Sender: TObject);
    procedure actClearMessagesExecute(Sender: TObject);
    procedure actRecordExecute(Sender: TObject);
    procedure actRecordingsExecute(Sender: TObject);
    procedure actOptionsExecute(Sender: TObject);
    procedure actReadmeExecute(Sender: TObject);
    procedure actAboutExecute(Sender: TObject);
    procedure actExitExecute(Sender: TObject);
  private
    FShowing: boolean; // the list is brought up to date: a box that changes is no click
    FLayout: TWindowLayout;
    FRecent: TRecentFiles;
    FServerMenu: TServerMenu;
    function Selected: TLfsUIProject;
    function SelectedRun: TLfsUIProjectRun;
    procedure AddProject(const FileName: string);
    procedure ShowGroup;
    procedure OpenGroup(const FileName: string);
    function SaveGroup(AsNew: boolean): boolean;
    function MayLeave: boolean;
    procedure MoveProject(From, Place: Integer);
    procedure AddLine(Sender: TObject; const Text: string; Kind: TLfsLogKind);
    procedure ShowProjects(Sender: TObject);
    procedure ChooseServer(const Name: string);
    procedure SwitchKey(const Key, What: string; Value: boolean; const WhenOff, WhenOn: string);
    procedure SwitchHost(Value: boolean);
    procedure ApplyTheme(const Theme: string; Options: TThemeOptions; RequiresRestart: Boolean);
  end;

var
  frmMain: TfrmMain;

implementation

uses
  LfsUIRunner_frmOptions, LfsUIRunner_frmLapper;

{$R *.dfm}

const
  // The status bar's panels
  PanelProjects = 0;
  PanelLog = 1;

procedure TfrmMain.FormCreate(Sender: TObject);
begin
  FLayout := TWindowLayout.Create(Self, ['MapWidth', 'ProjectsHeight'], [pnlMap, pnlProjects]);
  FLayout.Read;
  ReadThemedMessages(Self, true);
  ThemeUi_FillMenu(mnuTheme, ApplyTheme, [toTinted, toMessageDialogs]);
end;

// A choice in Tools > Theme; the runner starts again with the parameters it had
procedure TfrmMain.ApplyTheme(const Theme: string; Options: TThemeOptions; RequiresRestart: Boolean);
begin
  KeepTheme(Theme, Options);
  if not RequiresRestart then exit;
  with dmMain.LfsUIProjectRunner1 do
    if WantsRestart(iif(Connected or Waiting, 'the projects in LFS', '')) then
      ThemeUi_SetTheme(ChosenTheme, Options, false);
end;

// The data module's log and the projects' changes come here; those of the command line or of the last time, run with
// autoconnect=1 on the command line
procedure TfrmMain.FormShow(Sender: TObject);
var
  Read: boolean;
begin
  MakeRowsMovable(lvProjects, MoveProject);
  dmMain.OnLine := AddLine;
  FRecent := TRecentFiles.Create(Self, mnuRecent, pmRecent, OpenGroup);
  FRecent.Keep;
  Read := dmMain.ReadSettings;
  if Read then dmMain.TellServer;
  dmMain.LfsUIProjectRunner1.OnChange := ShowProjects;
  dmMain.LfsGameRecorder1.OnChange := ShowProjects;
  actDebugLog.Checked := dmMain.DebugLog;
  actLogConsole.Checked := dmMain.LogConsole;
  actRecord.Checked := dmMain.RecordRuns;
  dmMain.LfsGame1.ReadConfigFile;
  FServerMenu := TServerMenu.Create(tbServer, actEditServers, dmMain.LfsGame1, ChooseServer);
  ShowGroup;
  if Read and (LfsParamValue('autoconnect') = '1') then dmMain.Connect;
  TUpdater.Create(Self).CheckDaily;
  dmMain.LookForNewer;
end;

// The data module outlives the form (it was made first): its log and changes no longer come here
procedure TfrmMain.FormDestroy(Sender: TObject);
begin
  dmMain.OnLine := nil;
  dmMain.LfsUIProjectRunner1.OnChange := nil;
  dmMain.LfsGameRecorder1.OnChange := nil;
end;

// A line of the log, and in the status bar
procedure TfrmMain.AddLine(Sender: TObject; const Text: string; Kind: TLfsLogKind);
begin
  LfsLogView1.Add(Text, Kind);
  StatusBar1.Panels[PanelLog].Text := LfsLogView1.Texts[LfsLogView1.Items.Count - 1];
end;


// The list, how many projects run, and the caption: the group, unless it has no name of its own (GroupName) or the
// server's, and the server; a * for changes that are not saved, and Watch only
procedure TfrmMain.ShowProjects(Sender: TObject);
var
  Document: string;
  Item: TListItem;
  Run: TLfsUIProjectRun;
  i: Integer;
begin
  FShowing := true;
  with dmMain.LfsUIProjectRunner1 do
    try
      CutRows(lvProjects, RunCount);
      for i := 0 to RunCount - 1 do
        begin
          Run := Runs[i];
          Item := SetRow(lvProjects, i, [Run.Project.Title, Run.State, Run.SettingsText, Run.Project.OverlayMove,
            ExtractFilePath(Run.Project.FullName)]);
          if Item.Checked <> Run.Project.Enabled then Item.Checked := Run.Project.Enabled;
        end;
      if RunCount = 0 then
        StatusBar1.Panels[PanelProjects].Text := 'No projects: Add one made in LfsUI Studio'
      else
        StatusBar1.Panels[PanelProjects].Text := Format('Projects: %d, running: %d%s%s',
          [RunCount, RunningCount, iif(dmMain.LfsGameRecorder1.Recording, ', recording', ''),
          iif(dmMain.LfsGame1.WatchOnly, ', watch only', '')]);
      Document := dmMain.GroupName;
      if SameText(Document, dmMain.LfsGame1.Server) then Document := '';
      if Document <> '' then Document := Document + ModifiedMarks[dmMain.GroupChanged] + ' - ' + dmMain.LfsGame1.Server
      else Document := dmMain.LfsGame1.Server + ModifiedMarks[dmMain.GroupChanged];
      SetProgramCaption(Self, Document + iif(dmMain.LfsGame1.WatchOnly, ' (watch only)', ''));
    finally
      FShowing := false;
    end;
end;

// The project of the row selected, nil for none
function TfrmMain.Selected: TLfsUIProject;
begin
  if lvProjects.Selected = nil then
    Result := nil
  else
    Result := dmMain.LfsUIProjectGroup1[lvProjects.Selected.Index];
end;

function TfrmMain.SelectedRun: TLfsUIProjectRun;
begin
  Result := dmMain.LfsUIProjectRunner1.RunFor(Selected);
end;

// A row's box clicked (or Space): its project on or off, that of Server admin by its action
procedure TfrmMain.lvProjectsChange(Sender: TObject; Item: TListItem; Change: TItemChange);
var
  Project: TLfsUIProject;
begin
  if FShowing or (Change <> ctState) then exit;
  Project := dmMain.LfsUIProjectGroup1[Item.Index];
  if Item.Checked = Project.Enabled then exit;
  if Project = dmMain.ServerAdminProject then actAdmin.Execute else Project.Enabled := Item.Checked;
end;

// A double click: the settings of the row's project; on its box the two clicks only switch it. The list view has selected
// the row already
procedure TfrmMain.lvProjectsMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  if (Button = mbLeft) and (ssDouble in Shift) and not (htOnStateIcon in lvProjects.GetHitTestInfoAt(X, Y)) then
    actSettings.Execute;
end;

// A row dragged; the rows follow by ShowProjects
procedure TfrmMain.MoveProject(From, Place: Integer);
begin
  dmMain.LfsUIProjectGroup1[From].Index := Place;
end;

// A project, or those of a list; one that is there already, or none at all, is told
procedure TfrmMain.AddProject(const FileName: string);
begin
  with dmMain, LfsUIProjectGroup1 do
    if IsList(FileName) then
      AddList(FileName)
    else if Find(FileName) <> nil then
      AddLog(FileName + ' is in the list already')
    else if not TLfsUIProject.IsProjectFile(FileName) then
      AddLog(FileName + ' is no project of LfsUI Studio', lkError)
    else
      Add(FileName);
end;

// The dialog opens in the projects' folder beside the program, in the program's own when there is none
procedure TfrmMain.actAddExecute(Sender: TObject);
var
  Folder: string;
  i: Integer;
begin
  Folder := LfsProgramFile(LfsProjectsFolder);
  if not DirectoryExists(Folder) then Folder := '';
  LfsDialogFolder(OpenDialog1, Folder);
  if not LfsExecute(OpenDialog1) then exit;
  for i := 0 to OpenDialog1.Files.Count - 1 do
    AddProject(OpenDialog1.Files[i]);
end;

// One of the hub's that is here goes into the list; one just updated is read again by Reload
procedure TfrmMain.actHubExecute(Sender: TObject);
var
  FileName: string;
begin
  if ShowHub('Add to list', FileName) then AddProject(FileName);
end;

// The server and its group as they are now, the group among the last ones too
procedure TfrmMain.ShowGroup;
begin
  FServerMenu.ShowServer;
  if dmMain.InGroup then FRecent.Add(dmMain.GroupFile);
  ShowProjects(nil);
end;

// In the place of the one there is, after its question
procedure TfrmMain.OpenGroup(const FileName: string);
begin
  if (FileName <> '') and not FileExists(FileName) then
    begin
      FRecent.Remove(FileName);
      Ask(Format('%s does not exist.', [FileName]), mtError, [mbOK]);
      exit;
    end;
  if not MayLeave then exit;
  dmMain.OpenGroup(FileName);
  ShowGroup;
end;

// To its file, or to one the user chooses (AsNew, or projects in no group): one without a name is offered the server's
function TfrmMain.SaveGroup(AsNew: boolean): boolean;
var
  FileName: string;
begin
  FileName := dmMain.GroupFile;
  Result := (FileName <> '') and not AsNew;
  if not Result then
    begin
      if dmMain.GroupName = '' then
        LfsDialogFolder(dlgSaveGroup, NewProjectFolder, dmMain.LfsGame1.Server)
      else
        LfsDialogFolder(dlgSaveGroup, FileName, dmMain.GroupName);
      Result := LfsExecute(dlgSaveGroup);
      if not Result then exit;
      FileName := dlgSaveGroup.FileName;
    end;
  try
    dmMain.SaveGroup(FileName);
  except
    on E: Exception do
      begin
        Ask(E.Message, mtError, [mbOK]);
        Result := false;
      end;
  end;
  ShowGroup;
end;

// The list is about to go: changes saved, or not wanted
function TfrmMain.MayLeave: boolean;
begin
  Result := not dmMain.GroupChanged or
    MayDrop(iif(dmMain.GroupName = '', 'the projects of ' + dmMain.LfsGame1.Server, dmMain.GroupName), SaveGroup);
end;

procedure TfrmMain.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  CanClose := MayLeave;
  if CanClose then FLayout.Write;
end;

procedure TfrmMain.actNewExecute(Sender: TObject);
begin
  OpenGroup('');
end;

procedure TfrmMain.actOpenExecute(Sender: TObject);
begin
  LfsDialogFolder(dlgOpenGroup, iif(dmMain.GroupName = '', NewProjectFolder, dmMain.GroupFile));
  if LfsExecute(dlgOpenGroup) then OpenGroup(dlgOpenGroup.FileName);
end;

procedure TfrmMain.actSaveExecute(Sender: TObject);
begin
  SaveGroup(false);
end;

procedure TfrmMain.actSaveAsExecute(Sender: TObject);
begin
  SaveGroup(true);
end;

// Another server is chosen with it, with its own group
procedure TfrmMain.actLapperExecute(Sender: TObject);
begin
  if MayLeave and ImportLapper then ShowGroup;
end;

procedure TfrmMain.actClearRecentExecute(Sender: TObject);
begin
  FRecent.Clear;
end;

procedure TfrmMain.actRemoveExecute(Sender: TObject);
begin
  Selected.Free;
end;

procedure TfrmMain.actMoveExecute(Sender: TObject);
var
  Project: TLfsUIProject;
  Value: string;
begin
  Project := Selected;
  Value := Project.OverlayMove;
  if not LfsInputText(Format('HUDs of %s so far to the right and down, as 0,8', [Project.Title]), Value) then exit;
  try
    Project.OverlayMove := Trim(Value);
  except
    on E: Exception do Ask(E.Message, mtError, [mbOK]);
  end;
end;

// The settings the project's script has, kept beside it; it is read again with them, also while it runs
procedure TfrmMain.actSettingsExecute(Sender: TObject);
var
  Run: TLfsUIProjectRun;
  Settings: TLfsUISettings;
begin
  Run := SelectedRun;
  Settings := nil;
  try
    try
      Settings := Run.Settings;
      if EditSettings(Run.Project.Title, Settings) then Run.Reload;
    except
      on E: Exception do Ask(E.Message, mtError, [mbOK]);
    end;
  finally
    Settings.Free;
  end;
end;

// The selected project in the studio, with the servers of this runner; what is saved there runs here after Reload
procedure TfrmMain.actStudioExecute(Sender: TObject);
begin
  StartProgram('LfsUIStudio.exe', InSimParameter + '"' + Selected.FullName + '"');
end;

procedure TfrmMain.actReloadExecute(Sender: TObject);
begin
  dmMain.Reload;
end;

// Connects and runs the projects that are on, as soon as there is an LFS, or ends the run. Projects in no group run once
// they are saved as one; changes to a group need no saving
procedure TfrmMain.actRunExecute(Sender: TObject);
begin
  with dmMain.LfsUIProjectRunner1 do
    if Connected or Waiting then
      Disconnect
    else if dmMain.InGroup or (Ask('These projects are in no group yet. Save them as one to run them in LFS.',
      mtConfirmation, [mbYes, mbCancel], ['&Save and run', 'Cancel']) = mrYes) and SaveGroup(false) then
      dmMain.Connect;
end;

// Another server, with its own group. When the one before was renamed or taken out there is no staying with it: the
// question comes until it is answered
procedure TfrmMain.ChooseServer(const Name: string);
var
  Servers: TStringList;
begin
  Servers := TStringList.Create;
  try
    dmMain.LfsGame1.GetServers(Servers);
    while not MayLeave do
      if Servers.IndexOf(dmMain.LfsGame1.Server) >= 0 then exit;
  finally
    Servers.Free;
  end;
  try
    dmMain.ChooseServer(Name);
  finally
    ShowGroup;
  end;
end;

// A switch of the server for the next run, in the file LfsUI Studio reads too
procedure TfrmMain.SwitchKey(const Key, What: string; Value: boolean; const WhenOff, WhenOn: string);
begin
  with dmMain, LfsGame1 do
    try
      WriteConfigKey(Key, BoolToStr(Value, true));
      ReadConfigFile;
      AddLog(What + iif(Value, ' on: ' + WhenOn, ' off: ' + WhenOff));
    except
      on E: Exception do AddLog(Format('%s could not be kept in %s: %s', [What, ConfigFileName, E.Message]), lkError);
    end;
  ShowProjects(nil);
end;

procedure TfrmMain.SwitchHost(Value: boolean);
begin
  SwitchKey('Host', 'Host mode', Value, 'only this computer''s player is reached',
    'every player of the server is reached, when this LFS hosts it');
end;

// AutoCheck has switched it already
procedure TfrmMain.actWatchExecute(Sender: TObject);
begin
  SwitchKey('WatchOnly', 'Watch only', actWatch.Checked, 'what the projects do is done in LFS',
    'nothing the projects do reaches LFS, the log has it as Not sent');
end;

// AutoCheck has switched it already. Without host mode Server admin does nothing: it goes off with it
procedure TfrmMain.actHostExecute(Sender: TObject);
begin
  SwitchHost(actHost.Checked);
  if not dmMain.LfsGame1.Host then dmMain.ServerAdmin := false;
end;

// AutoCheck has switched it already. It does nothing without host mode, which comes with it: LFS is told of that only as
// the connection begins, so a run begins again
procedure TfrmMain.actAdminExecute(Sender: TObject);
var
  Again: boolean;
begin
  with dmMain, LfsUIProjectRunner1 do
    begin
      Again := actAdmin.Checked and not LfsGame1.Host and (Connected or Waiting);
      if Again then Disconnect;
      if actAdmin.Checked and not LfsGame1.Host then SwitchHost(true);
      ServerAdmin := actAdmin.Checked;
      if Again then dmMain.Connect;
    end;
end;

procedure TfrmMain.ActionList1Update(Action: TBasicAction; var Handled: Boolean);
begin
  with dmMain.LfsUIProjectRunner1 do
    begin
      actReload.Enabled := RunCount > 0;
      actRun.Enabled := RunCount > 0;
      actRun.Checked := Connected or Waiting;
      actHost.Enabled := not actRun.Checked;
      actWatch.Enabled := actHost.Enabled;
      // The settings of the server would be read anew at once, also of the one that runs
      actServer.Enabled := actHost.Enabled;
      actEditServers.Enabled := actHost.Enabled;
      actLapper.Enabled := actHost.Enabled;
      actSave.Enabled := dmMain.GroupChanged or (RunCount > 0) and not dmMain.InGroup;
      actSaveAs.Enabled := RunCount > 0;
      actNew.Enabled := actSaveAs.Enabled or (dmMain.GroupFile <> '');
    end;
  actClearRecent.Enabled := FRecent.Files.Count > 0;
  actHost.Checked := dmMain.LfsGame1.Host;
  actWatch.Checked := dmMain.LfsGame1.WatchOnly;
  actAdmin.Checked := dmMain.ServerAdmin;
  actRemove.Enabled := Assigned(lvProjects.Selected);
  actMove.Enabled := actRemove.Enabled;
  actStudio.Enabled := actRemove.Enabled;
  actSettings.Enabled := actRemove.Enabled and (SelectedRun.SettingCount > 0);
  actCopyMessage.Enabled := LfsLogView1.ItemIndex >= 0;
  actClearMessages.Enabled := LfsLogView1.Items.Count > 0;
  actRecordings.Enabled := DirectoryExists(dmMain.LfsGameRecorder1.RecordingsFolder);
end;

// AutoCheck has switched it already
procedure TfrmMain.actDebugLogExecute(Sender: TObject);
begin
  dmMain.DebugLog := actDebugLog.Checked;
end;

// AutoCheck has switched it already
procedure TfrmMain.actLogConsoleExecute(Sender: TObject);
begin
  dmMain.LogConsole := actLogConsole.Checked;
end;

// AutoCheck has switched it already
procedure TfrmMain.actRecordExecute(Sender: TObject);
begin
  dmMain.RecordRuns := actRecord.Checked;
end;

// The popup menu of the log
procedure TfrmMain.actCopyMessageExecute(Sender: TObject);
begin
  LfsLogView1.CopyLine;
end;

procedure TfrmMain.actClearMessagesExecute(Sender: TObject);
begin
  LfsLogView1.Clear;
end;

procedure TfrmMain.actRecordingsExecute(Sender: TObject);
begin
  OpenLink(dmMain.LfsGameRecorder1.RecordingsFolder);
end;

procedure TfrmMain.actOptionsExecute(Sender: TObject);
begin
  EditOptions;
end;

procedure TfrmMain.actReadmeExecute(Sender: TObject);
begin
  OpenHelp;
end;

procedure TfrmMain.actAboutExecute(Sender: TObject);
begin
  frmAbout.ShowModal;
end;

procedure TfrmMain.actExitExecute(Sender: TObject);
begin
  Close;
end;

end.
