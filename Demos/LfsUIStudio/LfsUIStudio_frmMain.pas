unit LfsUIStudio_frmMain;

// LfsUI Studio: a project (TLfsUIProject, LfsUIProject1), its script edited and debugged in this window, its screens
// in the designer (LfsUIStudio_frmDesigner) in the same place (View > Screen designer switches: ShowDesigner), and run
// in LFS while they are edited (Run in LFS: the project's screens, the screen edited shown, the script run by
// LfsUIProjectRunner1, a TLfsUIProjectRunner on LfsUIProject1, its functions called by the names in the actions).
// - The document is a project (.lfsproj): Open and Save take projects only; a layout (.lfsui) opens as a new
//   project; screens come and go in the designer. Values sets the project's values (the placeholders' values in the
//   run, saved with the project), Settings what the user of the project chose for the constants its script marks, kept
//   beside it: LfsUI Runner's dialog.
// - The script editor (edCode): what is typed is the project's script at once (the project modified); a new
//   project's script holds every event with a line it logs (LfsUIScriptTemplate). Without a project the editor and
//   its debug panes are hidden, the start page in their place (LfsUIStudio_StartPage: a new project, open one, the
//   recent projects). Apply loads it again in the run; Find, Find next, folding, Format (as Prettier does,
//   LfsJsFormat). Before the project is closed, another opened or the studio exits, the script is checked:
//   with errors its changes are discarded (back to the text the project was loaded with, offered only when it
//   changed since), the errors ignored, or nothing done.
// - Check compiles both and has the linter look at the whole project (LfsUILint); a double click on what it
//   finds, in the messages, goes to the line or to the element (GotoFinding). A button's function is gone to, or made,
//   from its handler in the designer (OpenHandler). The linter also looks by itself, soon after a change (CheckTimer,
//   Options): it marks the lines in the editors and tells how many in the status bar, nothing else.
// - A name renamed (Rename, a screen's in the inspector, a value's in Values) is renamed in what uses it: the actions
//   and texts of the elements, the script and the test (RenameUses).
// - The file: a save keeps the one there was as .bak; changes not saved are kept for a studio that ends without a word
//   (FRecovery) and offered at the next start (RecoverLost); a file another program changed is asked about when the
//   studio is activated again (WMCheckDisk) and before it is written over (Save).
// - The project's test, saved with it, has an editor of its own (edTest) in the script editor's place. The tool bar over
//   them has the button that switches (actViewTest, ShowTest) and the commands on their text, which are not in the main menu, and the list of its functions (cbNavigator). The
//   editing commands, Find, Format, Check, the breakpoints and the watches are for the one shown (Editor). It knows the
//   functions of the files the test includes (TestSignatures).
// - Run (F9) runs and debugs the one shown: the script in LFS, the test without LFS, in LfsEmulator1
//   (LfsUIProjectTest1). Its editor is the one shown until it ends (MayShow).
//   Run test runs the test without its debugger and leaves what is shown, the designer too. Only one of them runs at a
//   time; Stop (Ctrl+F2) ends any.
// - The debuggers (the runner's for the script, the test component's for the test) stop at the breakpoints
//   (a click in the editor's margin, F5) that are on, their conditions true, at a 'debugger' statement, an error with
//   Options' Pause on errors, or on Pause. A pause (DebuggerPause) brings the window up, marks the
//   line, names it in the caption and fills the panes beside the editor, one above the other: the call stack (a
//   click shows another frame), the watches (evaluated at each pause; added, edited and removed through their menu,
//   Ins, Enter, Del), the breakpoints (all of them, always: a box switches one on or off, Enter goes to its line,
//   F2 sets its condition, Del removes it; their menu too) and the variables of the frame shown. The mouse resting
//   on a name shows its value. While paused F9 is Continue; Step over (F8), Step into (F7), Step out (Shift+F8).
// - Breakpoints and watches are the project's, saved with it. What belongs to the script and to the test, from the
//   editor to the debugger, is a TCode for each (FCodes): what is done to either takes one.
// - The run's whole log is the list under the editor (lbMessages), its last line in the status bar; the status bar
//   also shows the script's own last event (the runner's OnScriptLog) or what Check found, and a double click on
//   it, when it names a line ('(line N)'), goes to the line. While the designer is shown its Status is there.
// - The AI assistant's commands start one on the project's file, in a console window of its own (LfsUIStudio_Assistant).
// - The window's place, the editor's font and completion, the panes' sizes, Pause on errors, the recent files (as many
//   as Options keeps) and the project open at exit (opened at the next start unless Options says not) are kept in the
//   settings.

interface

uses
  Windows, Messages, SysUtils, Classes, Graphics, Controls, Forms, {$IFDEF UNICODE} UITypes, {$ENDIF} Dialogs,
  IniFiles, StdCtrls, ExtCtrls, Menus, ComCtrls, ActnList, ImgList, ToolWin, Math, Contnrs, InSim, LfsTypes, LfsClock,
  LfsInSim, LfsUI, LfsUILayout, LfsUILetters, LfsUIProject, LfsSocket, LfsRace, LfsUIProjectRunner, LfsSqlite, LfsOutGauge,
  LfsOutSim, LfsJs, LfsJsDebugger,
  LfsEmulator, LfsUIProjectTest, LfsUIScriptEdit, LfsJsFormat, LfsDialogs, LfsUIStudio_Common,
  LfsUIStudio_StartPage, LfsUIStudio_Navigator, LfsUILint, LfsUIStudio_Recovery, LfsUIStudio_Tools,
  LfsUIStudio_Update,
  FlatLook_Ui;

const
  // To the main window itself
  WM_RECOVER = WM_APP + 1; // it is shown: an insim=<file> that is not there, the projects a studio lost
  WM_CHECKDISK = WM_APP + 2; // the program was activated
  WM_RENAMED = WM_APP + 3; // a screen was renamed in the inspector

type
  // A form of the studio's besides the main one (the designer, the race map): it has settings of its own (in the
  // section of its name) and is told when a project opens or closes
  TfrmPart = class(TForm)
  protected
    procedure DoCreate; override;
    // Its settings, read as it is created (before OnCreate)
    procedure ReadSettings(Ini: TCustomIniFile); virtual; abstract;
  public
    procedure SaveSettings(Ini: TCustomIniFile); virtual; abstract;
    procedure ProjectChanged(Open: boolean); virtual; abstract;
  end;

  // A window beside the main one (the race map): owned by the main window, so it stays above it, is minimized with it
  // and has no taskbar button. Its bounds and whether it is open are kept in the settings. It shows only with a
  // project: without one it is hidden, and shown again when a project opens if it was open before (as the last project
  // was closed, or at the studio's last exit). Closing it hides it.
  TfrmSide = class(TfrmPart)
  private
    FShowWithProject: boolean; // shown when a project opens: it was open
  protected
    procedure CreateParams(var Params: TCreateParams); override;
    procedure ReadSettings(Ini: TCustomIniFile); override;
  public
    procedure SaveSettings(Ini: TCustomIniFile); override;
    // Shown, restored when minimized, in front
    procedure ShowInFront;
    procedure ProjectChanged(Open: boolean); override;
  end;

  // The debug panes' lists (the form's TListView fields are of this class): a key goes to OnKeyDown before any
  // shortcut, and one OnKeyDown handles (Key set to 0) goes no further. Without it Del, Ins and Enter would be
  // the form's shortcuts (Delphi 7 gives a key to the first action that has it, enabled or not) and never reach
  // the list.
  TListView = class(ComCtrls.TListView)
  private
    procedure CNKeyDown(var Message: TWMKeyDown); message CN_KEYDOWN;
  end;

  // The script or the test
  TCode = record
    Name: string; // as the messages name it
    Edit: TLfsUIScriptEdit;
    Text: TStrings; // the project's, as are the Marks: its breakpoints and watches
    Marks: TLfsUIDebugMarks;
    Debugger: TLfsJsDebugger;
  end;
  PCode = ^TCode;

  TfrmMain = class(TForm)
    MainMenu1: TMainMenu;
    mnuFile: TMenuItem;
    mnuNew: TMenuItem;
    mnuOpen: TMenuItem;
    N1: TMenuItem;
    mnuSave: TMenuItem;
    mnuSaveAs: TMenuItem;
    mnuClose: TMenuItem;
    mnuRecent: TMenuItem;
    N10: TMenuItem;
    mnuClearRecent: TMenuItem;
    N6: TMenuItem;
    mnuExit: TMenuItem;
    mnuEdit: TMenuItem;
    mnuUndo: TMenuItem;
    mnuRedo: TMenuItem;
    N3: TMenuItem;
    mnuProject: TMenuItem;
    mnuRun: TMenuItem;
    mnuTest: TMenuItem;
    mnuDesigner: TMenuItem;
    mnuValues: TMenuItem;
    mnuSettings: TMenuItem;
    mnuCheck: TMenuItem;
    mnuApply: TMenuItem;
    mnuDebug: TMenuItem;
    mnuStepOver: TMenuItem;
    mnuStepInto: TMenuItem;
    mnuStepOut: TMenuItem;
    mnuPause: TMenuItem;
    mnuStop: TMenuItem;
    mnuView: TMenuItem;
    mnuRaceMap: TMenuItem;
    mnuTools: TMenuItem;
    pnlAssistant: TPanel;
    mnuAssistant: TMenuItem;
    mnuNewWithAssistant: TMenuItem;
    N18: TMenuItem;
    mnuOptions: TMenuItem;
    mnuHelp: TMenuItem;
    mnuReadme: TMenuItem;
    mnuManual: TMenuItem;
    mnuJsApi: TMenuItem;
    mnuUpdate: TMenuItem;
    mnuAbout: TMenuItem;
    ActionList1: TActionList;
    actNew: TAction;
    actOpen: TAction;
    actSave: TAction;
    actSaveAs: TAction;
    actClose: TAction;
    actExit: TAction;
    actClearRecent: TAction;
    actRun: TAction;
    actTest: TAction;
    actDesigner: TAction;
    actViewTest: TAction;
    actValues: TAction;
    actSettings: TAction;
    actRaceMap: TAction;
    actCaptureLetters: TAction;
    actOptions: TAction;
    actAssistant: TAction;
    actNewWithAssistant: TAction;
    actHelp: TAction;
    actManual: TAction;
    actJsApiHelp: TAction;
    actUpdate: TAction;
    actAbout: TAction;
    actCheck: TAction;
    actApply: TAction;
    actStepOver: TAction;
    actStepInto: TAction;
    actStepOut: TAction;
    actPause: TAction;
    actStop: TAction;
    actToggleBreakpoint: TAction;
    actAddWatch: TAction;
    actEditWatch: TAction;
    actRemoveWatch: TAction;
    actRemoveAllWatches: TAction;
    actGotoBreakpoint: TAction;
    actBreakpointEnabled: TAction;
    actBreakpointCondition: TAction;
    actRemoveBreakpoint: TAction;
    actRemoveAllBreakpoints: TAction;
    actCopyMessage: TAction;
    actClearMessages: TAction;
    actUndo: TAction;
    actRedo: TAction;
    actCut: TAction;
    actCopy: TAction;
    actPaste: TAction;
    actDelete: TAction;
    actSelectAll: TAction;
    actFind: TAction;
    actFindNext: TAction;
    actReplace: TAction;
    actGotoLine: TAction;
    actComment: TAction;
    actRename: TAction;
    actInsertEvent: TAction;
    actCollapseAll: TAction;
    actExpandAll: TAction;
    actFormat: TAction;
    actZoomIn: TAction;
    actZoomOut: TAction;
    actZoomReset: TAction;
    ImageList1: TImageList;
    ImageListDisabled: TImageList;
    ToolBar1: TToolBar;
    tbNew: TToolButton;
    tbOpen: TToolButton;
    tbSave: TToolButton;
    tbSep1: TToolButton;
    tbRun: TToolButton;
    tbTest: TToolButton;
    tbDesigner: TToolButton;
    tbSep2: TToolButton;
    tbSep3: TToolButton;
    tbUndo: TToolButton;
    tbRedo: TToolButton;
    tbSep4: TToolButton;
    tbStepOver: TToolButton;
    tbStepInto: TToolButton;
    tbStepOut: TToolButton;
    tbPause: TToolButton;
    tbStop: TToolButton;
    tbCheck: TToolButton;
    tbApply: TToolButton;
    StatusBar1: TStatusBar;
    Panel1: TPanel;
    splMessages: TSplitter;
    lbMessages: TListBox;
    pnlNoProject: TPanel;
    pnlScript: TPanel;
    splDebug: TSplitter;
    pnlEditors: TPanel;
    edCode: TLfsUIScriptEdit;
    edTest: TLfsUIScriptEdit;
    pnlDebug: TPanel;
    lstStack: TListBox;
    splStack: TSplitter;
    lvWatches: TListView;
    splWatches: TSplitter;
    lvBreakpoints: TListView;
    splBreakpoints: TSplitter;
    lvVariables: TListView;
    pmRecent: TPopupMenu;
    N20: TMenuItem;
    miClearRecent: TMenuItem;
    pmEditor: TPopupMenu;
    miUndo: TMenuItem;
    miRedo: TMenuItem;
    N12: TMenuItem;
    miCut: TMenuItem;
    miCopy: TMenuItem;
    miPaste: TMenuItem;
    miDelete: TMenuItem;
    N13: TMenuItem;
    miSelectAll: TMenuItem;
    N22: TMenuItem;
    miRename: TMenuItem;
    miComment: TMenuItem;
    miGotoLine: TMenuItem;
    N23: TMenuItem;
    miToggleBreakpoint: TMenuItem;
    pmWatches: TPopupMenu;
    miAddWatch: TMenuItem;
    miEditWatch: TMenuItem;
    miRemoveWatch: TMenuItem;
    N8: TMenuItem;
    miRemoveAllWatches: TMenuItem;
    pmMessages: TPopupMenu;
    miCopyMessage: TMenuItem;
    miClearMessages: TMenuItem;
    pmBreakpoints: TPopupMenu;
    miGotoBreakpoint: TMenuItem;
    miBreakpointEnabled: TMenuItem;
    miBreakpointCondition: TMenuItem;
    miRemoveBreakpoint: TMenuItem;
    N9: TMenuItem;
    miRemoveAllBreakpoints: TMenuItem;
    OpenDialog1: TOpenDialog;
    SaveDialog1: TSaveDialog;
    dlgLetters: TSaveDialog;
    FindDialog1: TFindDialog;
    ReplaceDialog1: TReplaceDialog;
    LfsUIProject1: TLfsUIProject;
    LfsUIProjectRunner1: TLfsUIProjectRunner;
    LfsDatabase1: TLfsDatabase;
    LfsOutGauge1: TLfsOutGauge;
    LfsOutSim1: TLfsOutSim;
    LfsInSim1: TLfsInSim;
    LfsUI1: TLfsUI;
    LfsRace1: TLfsRace;
    LfsEmulator1: TLfsEmulator;
    LfsUIProjectTest1: TLfsUIProjectTest;
    N11: TMenuItem;
    ToolButton2: TToolButton;
    N15: TMenuItem;
    N16: TMenuItem;
    CutCtrlX1: TMenuItem;
    CopyCtrlC1: TMenuItem;
    PasteCtrlV1: TMenuItem;
    DeleteDel1: TMenuItem;
    ToolButton1: TToolButton;
    ToolButton3: TToolButton;
    N5: TMenuItem;
    ToolButton4: TToolButton;
    pnlTakeOver: TPanel;
    Bevel1: TBevel;
    N19: TMenuItem;
    ToolButton8: TToolButton;
    ToolButton6: TToolButton;
    ToolButton10: TToolButton;
    N21: TMenuItem;
    ToolBar2: TToolBar;
    tbFormat: TToolButton;
    tbExpandAll: TToolButton;
    tbCollapseAll: TToolButton;
    tbFindNext: TToolButton;
    tbFind: TToolButton;
    ToolButton9: TToolButton;
    ToolButton11: TToolButton;
    cbNavigator: TComboBox;
    ToolButton12: TToolButton;
    tbViewTest: TToolButton;
    tbSep5: TToolButton;
    tbComment: TToolButton;
    tbRename: TToolButton;
    tbInsertEvent: TToolButton;
    tbReplace: TToolButton;
    tbGotoLine: TToolButton;
    ToolButton13: TToolButton;
    ToolButton5: TToolButton;
    tbZoomIn: TToolButton;
    tbZoomOut: TToolButton;
    tbZoomReset: TToolButton;
    tbSep6: TToolButton;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure ActionList1Execute(Action: TBasicAction; var Handled: Boolean);
    procedure ActionList1Update(Action: TBasicAction; var Handled: Boolean);
    procedure actNewExecute(Sender: TObject);
    procedure actOpenExecute(Sender: TObject);
    procedure actSaveExecute(Sender: TObject);
    procedure actSaveAsExecute(Sender: TObject);
    procedure actCloseExecute(Sender: TObject);
    procedure actExitExecute(Sender: TObject);
    procedure actClearRecentExecute(Sender: TObject);
    procedure actRunExecute(Sender: TObject);
    procedure actTestExecute(Sender: TObject);
    procedure actStopExecute(Sender: TObject);
    procedure actDesignerExecute(Sender: TObject);
    procedure actViewTestExecute(Sender: TObject);
    procedure ToolBar2Resize(Sender: TObject);
    procedure actValuesExecute(Sender: TObject);
    procedure actSettingsExecute(Sender: TObject);
    procedure actRaceMapExecute(Sender: TObject);
    procedure actCaptureLettersExecute(Sender: TObject);
    procedure actAssistantExecute(Sender: TObject);
    procedure actOptionsExecute(Sender: TObject);
    procedure actReadmeExecute(Sender: TObject);
    procedure actManualExecute(Sender: TObject);
    procedure actJsApiExecute(Sender: TObject);
    procedure actUpdateExecute(Sender: TObject);
    procedure actAboutExecute(Sender: TObject);
    procedure actCheckExecute(Sender: TObject);
    procedure actApplyExecute(Sender: TObject);
    procedure actDebugExecute(Sender: TObject);
    procedure actPauseExecute(Sender: TObject);
    procedure actToggleBreakpointExecute(Sender: TObject);
    procedure actAddWatchExecute(Sender: TObject);
    procedure actEditWatchExecute(Sender: TObject);
    procedure actRemoveWatchExecute(Sender: TObject);
    procedure actRemoveAllWatchesExecute(Sender: TObject);
    procedure actGotoBreakpointExecute(Sender: TObject);
    procedure actBreakpointEnabledExecute(Sender: TObject);
    procedure actBreakpointConditionExecute(Sender: TObject);
    procedure actRemoveBreakpointExecute(Sender: TObject);
    procedure actRemoveAllBreakpointsExecute(Sender: TObject);
    procedure actCopyMessageExecute(Sender: TObject);
    procedure actClearMessagesExecute(Sender: TObject);
    procedure actEditCommandExecute(Sender: TObject);
    procedure actFindExecute(Sender: TObject);
    procedure actFindNextExecute(Sender: TObject);
    procedure ReplaceDialog1Replace(Sender: TObject);
    procedure actGotoLineExecute(Sender: TObject);
    procedure actCommentExecute(Sender: TObject);
    procedure actRenameExecute(Sender: TObject);
    procedure actInsertEventExecute(Sender: TObject);
    procedure actFoldAllExecute(Sender: TObject);
    procedure actFormatExecute(Sender: TObject);
    procedure actZoomExecute(Sender: TObject);
    procedure FindDialog1Find(Sender: TObject);
    procedure lbMessagesDblClick(Sender: TObject);
    procedure StatusBar1Resize(Sender: TObject);
    procedure edScriptChange(Sender: TObject);
    procedure edScriptBreakpointsChange(Sender: TObject);
    procedure edScriptMembers(Sender: TObject; const Expression: string; Members: TStrings);
    procedure edScriptEvaluate(Sender: TObject; const Expression: string; var Value: string);
    procedure lstStackClick(Sender: TObject);
    procedure lvWatchesKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure lvBreakpointsChange(Sender: TObject; Item: TListItem; Change: TItemChange);
    procedure lvBreakpointsKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure lvBreakpointsClick(Sender: TObject);
    procedure LfsInSim1Error(Sender: TObject; const ErrorMessage: string);
    procedure LfsUIProject1SessionStart(Sender: TObject; Session: TLfsUISession);
    procedure LfsUIProjectRunner1Log(Sender: TObject; const Text: string; Kind: TLfsLogKind);
    procedure LfsUIProjectRunner1ScriptLog(Sender: TObject; const Text: string; Kind: TLfsLogKind);
    procedure LfsUIProjectRunner1Change(Sender: TObject);
    procedure pnlTakeOverClick(Sender: TObject);
    function TakeOver: boolean;
    function MayLeave: boolean;
    procedure OpenByUser(const FileName: string);
  private
    FMRU: TStringList;
    FLfsPort: Integer; // of the LFS started here (StartLfs)
    // The assistants' sessions, the latest first: name|project, or name|folder for one on none of the folder it began in
    FSessions: TStringList;
    // The assistant started last, the folder it began in, its tools (nil: none yet)
    FStarted: record
      Name, Folder: string;
      Tools: TStudioTools;
    end;
    FConfigError: string; // why the file of insim=<file> is not used, told once the window is there
    FReopen: string; // the project open when the studio was last closed, opened at start
    FOpenLast: boolean; // FReopen opened at start (Options)
    FRecentCount: Integer; // the recent projects kept (Options)
    FAssistant: string; // the AI assistant chosen, '' the first one installed (Options)
    FAssistantCommand: string; // the command line of OwnAssistant (Options)
    FTools: TObjectList; // of the assistants started (TStudioTools), one for each project
    FHolder: TStudioTools; // of the assistant connected, for which the project is read only for the user; nil for none
    FFormat: TLfsJsFormatOptions; // Format's options but its width, the editor's RightMargin (Options)
    FChanged: boolean; // the screens, the values or the script changed since the document was saved
    FLink: TLfsUILayoutLink; // to the layout edited (LfsUIProject1's), for its changes and its selection
    FLettersFolder: string; // where the letters were last written
    FCloseAsked: boolean; // the window closed during a test: it closes when that has ended
    FPausedAt: string; // while the script is paused: where and why, for the caption
    FStartPage: TStartPage; // on pnlNoProject: what to open while no project is
    FUpdater: TUpdater;
    FTestShown: boolean; // the test's editor is in its place, not the script's (ShowTest)
    // The script editor
    FCodes: array[boolean] of TCode; // the script (false) and the test (true)
    FLoading: boolean; // an editor filled from the project, not typed in
    FMessage: string; // the status bar's script message
    FOpened: string; // the script as the project was loaded with it: what Discard goes back to
    FFrame: Integer; // the frame the panes show while paused (0: the one stopped in)
    FShowingBreakpoints: boolean; // the breakpoints list filled: its check boxes changed by the program
    FChecked: string; // the project's content (CheckedContent) as Check saw it last, or as it was opened
    FFindings: TObjectList; // what Check found (TLfsUIFinding): a message's Tag is its place here, from 1
    FMarked: string; // the content the editors' marks are of
    FProblems: string; // how many there are, for the status bar; '' for none
    FAutoCheck: boolean;
    FCheckTimer: TLfsTimer; // on from a change until the linter has looked at it
    FSearch: TFindDialog; // the dialog a search was made with last
    FTestSignatures, FTestHelp: Integer; // how many edTest has without those of included files
    FRenamedFrom, FRenamedTo: string; // for WM_RENAMED
    FRecovery: TRecovery;
    FRecoveryTimer: TLfsTimer; // on from a change until the changes are kept
    FRecoveryFailed: boolean; // told already that they cannot be
    FDiskBytes: AnsiString; // the project's file as it was read or written here
    procedure AppException(Sender: TObject; E: Exception);
    procedure AppActivate(Sender: TObject);
    procedure OpenAtStart;
    procedure Recover(const Lost, FileName: string);
    function RecoverLost: boolean;
    procedure ContentChanged;
    procedure SetAutoCheck(Value: boolean);
    procedure CheckTimer(Sender: TObject);
    procedure Lint(Findings: TObjectList);
    procedure ClearMarks;
    function RenameUses(Kind: TLfsUIReference; const Name, NewName: string; Count: boolean = false): Integer;
    procedure AddToScript(const Code: string);
    function RenameTarget(out Kind: TLfsUIReference; out Found: TLfsUIScreen; out TopLevel: boolean): string;
    function CodeNameProblem(const Name: string): string;
    function Indent: string;
    procedure OpenSearch(Dialog: TFindDialog);
    procedure RecoveryTimer(Sender: TObject);
    procedure NoteDisk;
    function ChangedOnDisk: boolean;
    procedure ReopenFile;
    procedure CheckFile(const FileName: string);
    function ReadChangedFile(Asked: boolean): boolean;
    function ToolsOfProject: TStudioTools;
    procedure NoteSession(Tools: TStudioTools);
    function IsLastSession(const Session: string): boolean;
    procedure SetHolder(Value: TStudioTools);
    procedure GiveToAssistant;
    procedure GiveToUser(const Why: string);
    procedure AssistantConnection(Sender: TObject);
    function AssistantBlocked: string;
    procedure TestSignatures(Sender: TObject);
    function ChangesProject(Action: TBasicAction): boolean;
    procedure AssistantTool(Sender: TObject; const Tool: string; Args: TStrings; var Answer: string);
    function ToolState: string;
    function ToolScreen(Tools: TStudioTools; const Name: string; Alone: boolean): string;
    function ToolText(Args: TStrings): string;
    function ToolMessages(First: Integer; Passed: boolean = true): string;
    procedure SetRecentCount(Value: Integer);
    procedure SetFormatOptions(const Value: TLfsJsFormatOptions);
    function FormatScript(const Source: string; out Formatted, Error: string): boolean;
    procedure ShowEdited(Session: TLfsUISession);
    function RunSession: TLfsUISession;
    procedure SetChanged;
    function LfsReady: boolean;
    function StartLfs(Asked: boolean): boolean;
    function Connect(Asked: boolean = false): boolean;
    procedure ProjectLoaded;
    procedure LogText(const Text: string; Kind: TLfsLogKind = lkPlain; Tag: Word = 0);
    procedure ClearMessages;
    procedure LettersCaptured(Sender: TObject; const Error: string; var Accept: boolean);
    function Modified: boolean;
    function ConfirmScript: boolean;
    function ConfirmSave: boolean;
    function DialogFile: string;
    function Save(AsNew: boolean): boolean;
    function ProjectOpen: boolean;
    procedure CloseProject;
    procedure NewProject;
    procedure ReadProject(const FileName, OfFile: string; IsLayout: boolean = false);
    procedure OpenFile(const FileName: string);
    procedure DocumentLoaded;
    function DisplayName: string;
    procedure UpdateCaption;
    procedure UpdateStatus;
    procedure LayoutChange(Sender: TObject);
    procedure LoadSettings;
    procedure SaveSettings;
    procedure AddToMRU(const FileName: string);
    procedure RemoveFromMRU(const FileName: string);
    procedure UpdateMRUMenu;
    procedure OpenRecent(Index: Integer);
    procedure MakeStartPage;
    procedure StartPageOpen(Sender: TObject; const FileName: string);
    procedure StartPageExamples(Sender: TObject);
    procedure MRUClick(Sender: TObject);
    procedure WMDropFiles(var Msg: TWMDropFiles); message WM_DROPFILES;
    procedure WMRecover(var Msg: TMessage); message WM_RECOVER;
    procedure WMCheckDisk(var Msg: TMessage); message WM_CHECKDISK;
    procedure WMRenamed(var Msg: TMessage); message WM_RENAMED;
    // The script editor and the debugger
    procedure LoadCodes;
    procedure ClearHistory;
    procedure ScriptMessage(const Text: string);
    procedure GotoCodeLine(Code: PCode; Row: Integer);
    procedure GotoFinding(Finding: TLfsUIFinding);
    procedure FocusOn(Control: TWinControl);
    function DesignerShown: boolean;
    procedure ShowDesigner(Value: boolean);
    function OfScript(Action: TBasicAction): boolean;
    function IsEditCommand(Action: TBasicAction): boolean;
    function DesignersOwn(Action: TBasicAction): TAction;
    function Paused: boolean;
    function GetPauseOnErrors: boolean;
    procedure SetPauseOnErrors(Value: boolean);
    function MayShow(Test: boolean): boolean;
    function Shown: PCode;
    function Editor: TLfsUIScriptEdit;
    function CodeOf(Edit: TObject): PCode;
    procedure ShowTest(Value: boolean);
    procedure RunTest(Debug: boolean);
    function CheckText(Code: PCode; Show: boolean = true): string;
    function CheckedContent: string;
    function Compiles(Code: PCode; Show: boolean = true): boolean;
    procedure ShowTextError(const Text: string; Code: PCode; Show: boolean = true);
    procedure DebuggerPause(Sender: TObject; Reason: TLfsJsPauseReason; Line: Integer; const Text: string);
    procedure ShowFrame(Frame: Integer);
    procedure ShowStack;
    procedure ShowVariables;
    procedure ShowWatches;
    procedure WatchesChanged;
    procedure LoadCode(Code: PCode);
    procedure LoadBreakpoints(Code: PCode);
    procedure KeepBreakpoints(Code: PCode);
    procedure SendBreakpoints(Code: PCode);
    procedure ShowBreakpoints;
    function SelectedBreakpoint: Integer;
    function Evaluate(const Expression: string; out Value: string): boolean;
  protected
    procedure CreateWnd; override;
  public
    function IsShortCut(var Message: TWMKey): Boolean; override;
    // A message with its time at the end of the messages, in the colour of its Kind, and in the status bar
    procedure Log(const Fmt: string; const Args: array of const; Kind: TLfsLogKind = lkPlain);
    // The lines of the script and the test that name a button by the number ID, listed in the messages
    procedure ListIDUses(ID: Integer);
    // The screen edited (the project's Edited: the designer's views show its layout); in a run it is the screen shown
    procedure SelectScreen(Screen: TLfsUIScreen);
    // The status bar's script message, or the designer's Status while that is shown
    procedure UpdateMessage(Sender: TObject = nil);
    // The screens or their properties changed: the document is modified, the designer shows them again
    procedure ScreensChanged;
    // A screen has another name: what uses the old one is offered to follow
    procedure ScreenRenamed(Sender: TObject; const OldName, NewName: string);
    // The functions of the script an element's handler can call, those named as its functions are (Suffix) first
    procedure GetHandlers(const Suffix: string; Items: TStrings);
    // The script at its function Name, made at its end with Params when there is none. IsNew: a function of its own, its
    // name another one when the script has it
    procedure OpenHandler(var Name: string; const Params: string; IsNew: boolean);
    // Options: the project open at exit opened at the next start; the recent projects kept (fewer: the oldest go)
    property OpenLastProject: boolean read FOpenLast write FOpenLast;
    property RecentCount: Integer read FRecentCount write SetRecentCount;
    // Options: the AI assistant, by its name or OwnAssistant ('': the first one installed); OwnAssistant's command line
    property Assistant: string read FAssistant write FAssistant;
    property OwnAssistantCommand: string read FAssistantCommand write FAssistantCommand;
    // Options: the linter looks at the project by itself while it is edited
    property AutoCheck: boolean read FAutoCheck write SetAutoCheck;
    // Options: an error stops the script or the test that is debugged
    property PauseOnErrors: boolean read GetPauseOnErrors write SetPauseOnErrors;
    // Options: its Look
    property StartPage: TStartPage read FStartPage;
    // Options: its Daily
    property Updater: TUpdater read FUpdater;
    // Format's options (PrintWidth not used: the editor's RightMargin is the width); the editor indents as they say
    property FormatOptions: TLfsJsFormatOptions read FFormat write SetFormatOptions;
  end;

var
  frmMain: TfrmMain;

implementation

uses
  ShellAPI, LfsUISettings, LfsUIStudio_frmAbout, LfsUIStudio_frmValues, LfsUIStudio_Settings, LfsUIStudio_frmOptions, LfsUIStudio_frmDesigner,
  LfsUIStudio_frmRaceMap, LfsUIStudio_Events, LfsUIStudio_Assistant, LfsUIDesigner,
  LfsConfig, LfsGdiP, LfsUIDraw;

{$R *.DFM}

const
  DefaultRecentCount = 10;
  DefaultRightMargin = 120; // the script editor's line, and the width Format wraps at
  FormatSection = 'Format'; // LfsUIStudio.ini: Format's options, named as Prettier's
  LayoutExt = '.lfsui'; // a layout file, which opens as a new project
  BackupExt = '.bak'; // added to a project's file: the one before the last save
  RecoveryInterval = 10000; // ms from a change until it is kept for a recovery
  CheckDelay = 1000; // ms without a change before the linter looks
  ProblemCounts = 'Errors: %d, warnings: %d';
  RenamedText = '%s is %s now, in %d places';
  // The calls whose strings name a screen and a value (TLfsUIScriptEdit.RenameLiterals)
  ScreenCalls: array[0..2] of string = ('show/1', 'hide/1', 'showing/1');
  ValueCalls: array[0..3] of string = ('getValue/1', 'setValue/1', 'getGlobal/0', 'setGlobal/0');
  FirstScreenName = 'Main'; // the screen of a project loaded without one (a layout opened), named as a new one's
  Scopes: array[TLfsJsVariableKind] of string = ('argument', 'local', 'closure', 'global');
  NotCompiled = 'the %s does not compile';
  AssistantChanged = 'The AI assistant changed the project';
  // What an assistant is told, that the user has taken the project over from
  UserTookOver = 'The user has taken the project over: change nothing until they tell you to go on, then call ' +
    'resume_work first.';
  // The status bar's panels
  PanelRun = 0;
  PanelScript = 1;
  PanelLog = 2;

// The settings file next to the program (<program>.ini)
function SettingsFile: TIniFile;
begin
  Result := TIniFile.Create(ChangeFileExt(Application.ExeName, '.ini'));
end;

// Text at the head of List, there once; no more than Max lines
procedure PutFirst(List: TStrings; const Text: string; Max: Integer);
var
  i: Integer;
begin
  i := List.IndexOf(Text);
  if i >= 0 then List.Delete(i);
  List.Insert(0, Text);
  while List.Count > Max do
    List.Delete(List.Count - 1);
end;

// A list of a section of Ini: its Count, and its lines as Key0, Key1...
procedure ReadList(Ini: TIniFile; const Section, Key: string; List: TStrings);
var
  i: Integer;
begin
  List.Clear;
  for i := 0 to Ini.ReadInteger(Section, 'Count', 0) - 1 do
    List.Add(Ini.ReadString(Section, Key + IntToStr(i), ''));
end;

procedure WriteList(Ini: TIniFile; const Section, Key: string; List: TStrings);
var
  i: Integer;
begin
  Ini.EraseSection(Section);
  Ini.WriteInteger(Section, 'Count', List.Count);
  for i := 0 to List.Count - 1 do
    Ini.WriteString(Section, Key + IntToStr(i), List[i]);
end;

// A line of a log with its time
function Stamped(const Text: string): string;
begin
  Result := FormatDateTime('hh:nn:ss  ', Now) + Text;
end;

// A window where it was left (the section of its name): its normal bounds (workspace coordinates, as
// GetWindowPlacement gives them) set while it is still hidden, and maximized when it was. As designed the first time
// and when the bounds are on no monitor any more.
procedure ReadPlacement(Ini: TCustomIniFile; Form: TForm);
var
  Placement: TWindowPlacement;
  R: TRect;
begin
  with Form do
    begin
      R := Bounds(Ini.ReadInteger(Name, 'Left', Left), Ini.ReadInteger(Name, 'Top', Top),
        Ini.ReadInteger(Name, 'Width', Width), Ini.ReadInteger(Name, 'Height', Height));
      if not Ini.SectionExists(Name) or (Screen.MonitorFromRect(R, mdNull) = nil) then exit;
      Position := poDesigned;
      FillChar(Placement, SizeOf(Placement), 0);
      Placement.length := SizeOf(Placement);
      Placement.showCmd := SW_HIDE;
      Placement.rcNormalPosition := R;
      SetWindowPlacement(Handle, @Placement);
      // Both states set: the form file's WindowState is only the default for a first start
      if Ini.ReadInteger(Name, 'ShowCmd', SW_SHOWNORMAL) = SW_SHOWMAXIMIZED then
        WindowState := wsMaximized
      else
        WindowState := wsNormal;
    end;
end;

// The normal bounds, and maximized or normal: a window closed minimized opens as it was before it was minimized
procedure WritePlacement(Ini: TCustomIniFile; Form: TForm);
var
  Placement: TWindowPlacement;
begin
  Placement.length := SizeOf(Placement);
  if not GetWindowPlacement(Form.Handle, @Placement) then exit;
  with Placement.rcNormalPosition do
    begin
      Ini.WriteInteger(Form.Name, 'Left', Left);
      Ini.WriteInteger(Form.Name, 'Top', Top);
      Ini.WriteInteger(Form.Name, 'Width', Right - Left);
      Ini.WriteInteger(Form.Name, 'Height', Bottom - Top);
    end;
  if (Placement.showCmd = SW_SHOWMAXIMIZED) or (Placement.showCmd = SW_SHOWMINIMIZED) and
    (Placement.flags and WPF_RESTORETOMAXIMIZED <> 0) then
    Ini.WriteInteger(Form.Name, 'ShowCmd', SW_SHOWMAXIMIZED)
  else
    Ini.WriteInteger(Form.Name, 'ShowCmd', SW_SHOWNORMAL);
end;

// A font as the settings keep it in Section: <Key>Name, <Key>Size, <Key>Style, <Key>Charset; what is not kept stays
// as it is
procedure ReadFont(Ini: TCustomIniFile; const Section, Key: string; Font: TFont);
begin
  Font.Name := Ini.ReadString(Section, Key + 'Name', Font.Name);
  Font.Size := Ini.ReadInteger(Section, Key + 'Size', Font.Size);
  Font.Style := TFontStyles(Byte(Ini.ReadInteger(Section, Key + 'Style', Byte(Font.Style))));
  Font.Charset := Ini.ReadInteger(Section, Key + 'Charset', Font.Charset);
end;

procedure WriteFont(Ini: TCustomIniFile; const Section, Key: string; Font: TFont);
begin
  Ini.WriteString(Section, Key + 'Name', Font.Name);
  Ini.WriteInteger(Section, Key + 'Size', Font.Size);
  Ini.WriteInteger(Section, Key + 'Style', Byte(Font.Style));
  Ini.WriteInteger(Section, Key + 'Charset', Font.Charset);
end;

{ TfrmPart }

// The settings read once the form's components are there, before its OnCreate
procedure TfrmPart.DoCreate;
var
  Ini: TIniFile;
begin
  Ini := SettingsFile;
  try
    ReadSettings(Ini);
  finally
    Ini.Free;
  end;
  inherited;
end;

{ TfrmSide }

// Owned by the main window: above it, minimized and restored with it, no taskbar button
procedure TfrmSide.CreateParams(var Params: TCreateParams);
begin
  inherited;
  if Assigned(Application.MainForm) then Params.WndParent := Application.MainForm.Handle;
end;


procedure TfrmSide.ReadSettings(Ini: TCustomIniFile);
begin
  ReadPlacement(Ini, Self);
  FShowWithProject := Ini.ReadBool(Name, 'Visible', false);
end;

// Open: shown, or hidden for want of a project
procedure TfrmSide.SaveSettings(Ini: TCustomIniFile);
begin
  WritePlacement(Ini, Self);
  Ini.WriteBool(Name, 'Visible', Visible or FShowWithProject);
end;

procedure TfrmSide.ShowInFront;
begin
  Show;
  if IsIconic(Handle) then ShowWindow(Handle, SW_RESTORE);
  BringToFront;
end;

procedure TfrmSide.ProjectChanged(Open: boolean);
begin
  if Open then
    begin
      if FShowWithProject then Show;
      FShowWithProject := false;
    end
  else if Visible then
    begin
      FShowWithProject := true;
      Hide;
    end;
end;

// The line a message names, 0 for none: its last '(line N)' (a syntax or a run-time error's, as
// LfsJs gives them; the text before it may hold such words too)
function MessageLine(const Text: string): Integer;
var
  i: Integer;
  Rest: string;
begin
  Result := 0;
  for i := Length(Text) - 5 downto 1 do
    if Copy(Text, i, 6) = '(line ' then
      begin
        Rest := Copy(Text, i + 6, MaxInt);
        Result := StrToIntDef(Copy(Rest, 1, Pos(')', Rest) - 1), 0);
        exit;
      end;
end;

{ TListView }

// CN_KEYDOWN comes before the shortcuts are looked for; Result 1: handled, the key not dispatched further
procedure TListView.CNKeyDown(var Message: TWMKeyDown);
var
  Key: Word;
begin
  if Assigned(OnKeyDown) then
    begin
      Key := Message.CharCode;
      OnKeyDown(Self, Key, KeyDataToShiftState(Message.KeyData));
      if Key = 0 then
        begin
          Message.Result := 1;
          exit;
        end;
    end;
  inherited;
end;

{ Form }

procedure TfrmMain.FormCreate(Sender: TObject);

  procedure SetCode(var Code: TCode; const CodeName: string; Edit: TLfsUIScriptEdit; Text: TStrings;
    Marks: TLfsUIDebugMarks; Debugger: TLfsJsDebugger);
  begin
    Code.Name := CodeName;
    Code.Edit := Edit;
    Code.Text := Text;
    Code.Marks := Marks;
    Code.Debugger := Debugger;
    Debugger.OnPause := DebuggerPause;
  end;

begin
  SetCode(FCodes[false], 'script', edCode, LfsUIProject1.Script, LfsUIProject1.ScriptMarks,
    LfsUIProjectRunner1.Debugger);
  SetCode(FCodes[true], 'test', edTest, LfsUIProject1.Test, LfsUIProject1.TestMarks, LfsUIProjectTest1.Debugger);
  LfsUIProjectRunner1.Debugger.Enabled := true;
  LfsUIProjectTest1.OnChange := LfsUIProjectRunner1Change;
  MakeLogList(lbMessages);
  Application.OnException := AppException;
  Application.OnActivate := AppActivate;
  FFindings := TObjectList.Create;
  FRecovery := TRecovery.Create(LfsUIProject1);
  FRecoveryTimer := LfsNewTimer(Self, RecoveryTimer, RecoveryInterval);
  FCheckTimer := LfsNewTimer(Self, CheckTimer, CheckDelay);
  FUpdater := TUpdater.Create(Self);
  FSearch := FindDialog1;
  FMRU := TStringList.Create;
  FSessions := TStringList.Create;
  FLink := TLfsUILayoutLink.Create(Self);
  FLink.OnChange := LayoutChange;
  FLink.OnSelectionChange := UpdateMessage;
  FLink.Source := LfsUIProject1;
  // The functions a script can call, coloured as the runner names them; their signatures and the
  // events' for completion and call tips
  LfsUIScriptNames(edCode.Names);
  LfsUIScriptSignatures(edCode.Signatures);
  // A test can call the script's functions too
  edTest.Names := edCode.Names;
  LfsUITestFunctions(edTest.Names, true);
  edTest.Signatures := edCode.Signatures;
  LfsUITestFunctions(edTest.Signatures);
  LfsUIScriptHelp(edCode.Help);
  LfsUIScriptHelp(edTest.Help);
  LfsUITestHelp(edTest.Help);
  FTestSignatures := edTest.Signatures.Count;
  FTestHelp := edTest.Help.Count;
  edTest.OnSignatures := TestSignatures;
  MakeStartPage;
	lstStack.DoubleBuffered := true;
  lbMessages.DoubleBuffered := true;
  cbNavigator.Editor := edCode;
	LoadSettings;
  UpdateMRUMenu;
  CloseProject;
end;

// The page on pnlNoProject: the actions, the help, the examples that are there; the recent projects come by UpdateMRUMenu
procedure TfrmMain.MakeStartPage;
const
  // Of ImageList1: the actions' images for a dark ground
  AssistantOnDark = 55;
  NewOnDark = 56;
  OpenOnDark = 57;
  ProjectExt = '.lfsproj';
  StartExamples: array[0..3, 0..1] of string = (
    ('sample', 'The place to start'),
    ('laptimes', 'Records and boards for a server'),
    ('spotter', 'Gaps, and cars alongside'),
    ('dash', 'A dashboard drawn over LFS'));
var
  Examples: TStringList;
  Example: string;
  i: Integer;
begin
  FStartPage := TStartPage.Create(Self);
  FStartPage.Parent := pnlNoProject;
  FStartPage.Align := alClient;
  FStartPage.Images := ImageList1;
  FStartPage.Title := 'Studio';
  FStartPage.Subtitle := 'Build in-game apps for Live for Speed';
  FStartPage.AddAction(actNewWithAssistant, 'New project with AI', 'Describe your idea: the assistant builds it and tests it',
    AssistantOnDark, AssistantOnDark);
  FStartPage.AddAction(actNew, 'New project', 'A small one that works: two menus, a HUD and a test', actNew.ImageIndex,
    NewOnDark);
  FStartPage.AddAction(actOpen, 'Open project', 'One of yours, or drop it on this window', actOpen.ImageIndex,
    OpenOnDark);
  FStartPage.AddLink(actHelp, 'Overview');
  FStartPage.AddLink(actManual, 'Manual');
  FStartPage.AddLink(actJsApiHelp, 'Script API');
  Examples := TStringList.Create;
  try
    LfsFindFiles(LfsProgramFile(LfsProjectsFolder + '*' + ProjectExt), Examples);
    FStartPage.ExamplesCaption := Format('All %d examples', [Examples.Count]);
  finally
    Examples.Free;
  end;
  for i := 0 to High(StartExamples) do
    begin
      Example := LfsProgramFile(LfsProjectsFolder + StartExamples[i, 0] + ProjectExt);
      if FileExists(Example) then FStartPage.AddExample(Example, StartExamples[i, 1]);
    end;
  FStartPage.OnExamples := StartPageExamples;
  FStartPage.OnOpen := StartPageOpen;
end;

// Files dropped on the window come as WM_DROPFILES (again for each window handle made)
procedure TfrmMain.CreateWnd;
begin
  inherited;
  DragAcceptFiles(Handle, true);
end;

// A project or a layout dropped on the window is opened (the first of several files); OpenFile
// refuses others
procedure TfrmMain.WMDropFiles(var Msg: TWMDropFiles);
var
  FileName: array[0..MAX_PATH] of Char;
begin
  try
    if DragQueryFile(Msg.Drop, 0, FileName, SizeOf(FileName) div SizeOf(Char)) = 0 then exit;
  finally
    DragFinish(Msg.Drop);
  end;
  Application.BringToFront;
  OpenByUser(FileName);
end;

procedure TfrmMain.FormDestroy(Sender: TObject);
begin
  Application.OnException := nil;
  Application.OnActivate := nil;
  FHolder := nil;
  FreeAndNil(FTools);
  LfsUIProjectRunner1.Disconnect;
  FreeAndNil(FRecovery);
  FFindings.Free;
  FMRU.Free;
  FSessions.Free;
end;

procedure TfrmMain.FormShow(Sender: TObject);
var
  Lost: TStringList;
begin
  frmRaceMap.Attach(LfsRace1);
  ProjectLoaded;
  Lost := TStringList.Create;
  try
    FindLostProjects(Lost);
    // Asked about over the window, which is not there yet
    if (Lost.Count > 0) or (FConfigError <> '') then PostMessage(Handle, WM_RECOVER, 0, 0) else OpenAtStart;
  finally
    Lost.Free;
  end;
  if edCode.CanFocus then ActiveControl := edCode;
  FUpdater.CheckDaily;
end;

// The project of the command line, else the one open when the studio was last closed (Options)
procedure TfrmMain.OpenAtStart;
var
  Project: string;
  i: Integer;
begin
  Project := '';
  for i := ParamCount downto 1 do
    if not LfsIsParam(ParamStr(i), 'insim') then Project := ParamStr(i);
  if Project <> '' then
    OpenFile(Project)
  else if FOpenLast and TLfsUIProject.IsProjectFile(FReopen) then
    OpenFile(FReopen);
end;

// Settings saved while the window is still there. A test that runs is stopped first, and closes the window at its end
// (RunTest): the project is its own until then
procedure TfrmMain.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  FCloseAsked := LfsUIProjectTest1.Running;
  CanClose := ConfirmSave;
  if CanClose then SaveSettings;
end;

procedure TfrmMain.AppException(Sender: TObject; E: Exception);
begin
  LogText(E.Message, lkError);
end;

// No messages: another project, or none (the status bar's last log line too, and its script message but why the
// editor has no Scintilla, when it has none)
procedure TfrmMain.ClearMessages;
begin
  lbMessages.Clear;
  FFindings.Clear;
  StatusBar1.Panels[PanelLog].Text := '';
  ScriptMessage(TLfsUIScriptEdit.LoadError);
end;

// A message with its time at the end of the messages and in the status bar's last panel
procedure TfrmMain.Log(const Fmt: string; const Args: array of const; Kind: TLfsLogKind);
begin
  LogText(Format(Fmt, Args), Kind);
end;

// The line in the colour of its Kind (a log's list, MakeLogList); Tag: the finding it tells (FFindings, from 1)
procedure TfrmMain.LogText(const Text: string; Kind: TLfsLogKind; Tag: Word);
var
  Line: string;
begin
  Line := Stamped(Text);
  AddLogLine(lbMessages, Line, Kind, 0, Tag);
  StatusBar1.Panels[PanelLog].Text := Line;
end;

// Line has the number ID in it, on its own, and something of a button
function NamesButton(const Line: string; ID: Integer): boolean;
const
  Words: array[0..4] of string = ('button', 'click', 'typein', 'tablerows', '_id');
  InName = ['0'..'9', 'A'..'Z', 'a'..'z', '_', '.'];
var
  Number: string;
  i, After: Integer;
begin
  Result := false;
  for i := 0 to High(Words) do
    Result := Result or (Pos(Words[i], LowerCase(Line)) > 0);
  if not Result then exit;
  Number := IntToStr(ID);
  for i := 1 to Length(Line) - Length(Number) + 1 do
    begin
      After := i + Length(Number);
      Result := (Copy(Line, i, Length(Number)) = Number) and ((i = 1) or not LfsCharIn(Line[i - 1], InName)) and
        ((After > Length(Line)) or not LfsCharIn(Line[After], InName));
      if Result then exit;
    end;
  Result := false;
end;

procedure TfrmMain.ListIDUses(ID: Integer);
var
  OfTest: boolean;
  Finding: TLfsUIFinding;
  i: Integer;
begin
  for OfTest := false to true do
    with FCodes[OfTest] do
      for i := 0 to Text.Count - 1 do
        if NamesButton(Text[i], ID) then
          begin
            Finding := TLfsUIFinding.Create;
            Finding.InCode := true;
            Finding.InTest := OfTest;
            Finding.Line := i + 1;
            Finding.Element := -1;
            Finding.Text := Format('The %s names the ID %d, which button is meant? (line %d)', [Name, ID, i + 1]);
            FFindings.Add(Finding);
            LogText(Finding.Text, lkPlain, FFindings.Count);
          end;
end;

{ The screen edited }

// The views follow the layout themselves; the caption shows it modified, a run sends what changed
procedure TfrmMain.LayoutChange(Sender: TObject);
begin
  UpdateCaption;
  UpdateMessage;
  ContentChanged;
  if LfsUIProject1.Active then LfsUIProject1.Update;
end;

// The screen edited on a session of the run (none: nothing): shown while the designer is, else closed there (an
// AutoShow screen stays, as the run shows it anyway); an error only logged
procedure TfrmMain.ShowEdited(Session: TLfsUISession);
var
  Edited: TLfsUIScreen;
begin
  Edited := LfsUIProject1.Edited;
  // A test's run shows what the project shows
  if (Session = nil) or (Edited = nil) or LfsUIProjectTest1.Running then exit;
  try
    if DesignerShown then
      Session.Show(Edited)
    else if not Edited.AutoShow then
      Session.Hide(Edited);
  except
    on E: Exception do LogText(E.Message, lkError);
  end;
end;

// This computer's session in a run, nil without one
function TfrmMain.RunSession: TLfsUISession;
begin
  Result := nil;
  if LfsUIProject1.Active then Result := LfsUIProject1.Find(0);
end;

procedure TfrmMain.SelectScreen(Screen: TLfsUIScreen);
begin
  LfsUIProject1.Edited := Screen;
  if Assigned(frmDesigner) then frmDesigner.ScreenSelected;
  ShowEdited(RunSession);
end;

// What runs, the script in LFS or the test: the status bar and the debug panes, disabled while the test runs without its
// debugger. The focus in a pane disabled goes to the editor
procedure TfrmMain.UpdateStatus;
var
  Text: string;
  Testing, Value: boolean;
  i: Integer;
begin
  Testing := LfsUIProjectTest1.Running;
  if Testing then
    Text := 'Running the test'
  else if LfsInSim1.Active then
    Text := 'Running in LFS'
  else
    Text := FProblems;
  StatusBar1.Panels[PanelRun].Text := Text;
  Value := not Testing or LfsUIProjectTest1.Debugger.Enabled;
  if pnlDebug.Enabled = Value then exit;
  if Assigned(ActiveControl) and (ActiveControl.Parent = pnlDebug) then FocusOn(Editor);
  pnlDebug.Enabled := Value;
  // Each one too: only a control disabled itself looks so
  for i := 0 to pnlDebug.ControlCount - 1 do
    pnlDebug.Controls[i].Enabled := Value;
end;

{ The designer }

// The designer is shown, not the editor and its debug panes
function TfrmMain.DesignerShown: boolean;
begin
  Result := Assigned(frmDesigner) and frmDesigner.Visible;
end;

// The designer in the place of the editor and its debug panes, or those again; the focus goes along. In a run the
// screen edited is shown in LFS, or closed there
procedure TfrmMain.ShowDesigner(Value: boolean);
begin
  if Value = DesignerShown then exit;
  // It searches the editor
  if Value then FSearch.CloseDialog;
  frmDesigner.Visible := Value;
  pnlScript.Visible := not Value;
  if Value then FocusOn(frmDesigner.LfsUIDesigner1) else FocusOn(Editor);
  UpdateMessage;
  ShowEdited(RunSession);
end;

// The designer's keys come first while the focus is in it
function TfrmMain.IsShortCut(var Message: TWMKey): Boolean;
begin
  Result := DesignerShown and IsChild(frmDesigner.Handle, GetFocus) and frmDesigner.IsShortCut(Message) or
    inherited IsShortCut(Message);
end;

{ Screens }

// The project changed (its screens, values or script): the caption marks it modified
procedure TfrmMain.SetChanged;
begin
  FChanged := true;
  UpdateCaption;
  ContentChanged;
end;

procedure TfrmMain.ScreensChanged;
begin
  if Assigned(frmDesigner) then frmDesigner.ScreensChanged;
  SetChanged;
end;

{ Values }

// The project's values, with the placeholders the screens use to add rows for
procedure TfrmMain.actValuesExecute(Sender: TObject);
var
  Names, Renamed: TStringList;
  i: Integer;
begin
  Names := TStringList.Create;
  Renamed := TStringList.Create;
  try
    LfsUIProject1.GetPlaceholders(Names);
    if not EditValues(LfsUIProject1.Values, Names, Renamed) then exit;
    for i := 0 to Renamed.Count - 1 do
      Log(RenamedText, [Renamed.Names[i], Renamed.ValueFromIndex[i],
        RenameUses(urValue, Renamed.Names[i], Renamed.ValueFromIndex[i])]);
  finally
    Renamed.Free;
    Names.Free;
  end;
  SetChanged;
end;

// F12: the project's screens in the designer, or its code and test again
procedure TfrmMain.actDesignerExecute(Sender: TObject);
begin
  ShowDesigner(not DesignerShown);
end;

// The navigator takes what the buttons leave of the bar; a bar has no Align for it. The bar does not wrap (Wrapable): the
// VCL would put the navigator before the buttons
procedure TfrmMain.ToolBar2Resize(Sender: TObject);
const
  MinWidth = 120;
begin
  cbNavigator.Width := Max(MinWidth, ToolBar2.ClientWidth - cbNavigator.Left - 2);
end;

// The test in the script's place, or the script again
procedure TfrmMain.actViewTestExecute(Sender: TObject);
begin
  ShowTest(not FTestShown);
  FocusOn(Editor);
end;

// The race in LFS on a map, in its window
procedure TfrmMain.actRaceMapExecute(Sender: TObject);
begin
  frmRaceMap.ShowInFront;
end;

// The project changed: the editor shows its script (without a project the start page takes the place of the editor and
// its panes, or of the designer), and the other forms are told (they are created after this one, which closes the
// project as it is created)
procedure TfrmMain.ProjectLoaded;
var
  i: Integer;
begin
  LoadCodes;
  pnlNoProject.Visible := not ProjectOpen;
  if not ProjectOpen then ShowDesigner(false);
  pnlScript.Visible := ProjectOpen and not DesignerShown;
  // The messages are a project's: none beside the start page
  if not ProjectOpen then
    begin
      splMessages.Visible := false;
      lbMessages.Visible := false;
    end
  else if not lbMessages.Visible then
    begin
      lbMessages.Visible := true;
      // Above the list again: a bottom aligned control shown goes where its Top puts it
      splMessages.Top := lbMessages.Top - splMessages.Height;
      splMessages.Visible := true;
    end;
  ShowTest(false);
  if ProjectOpen then FocusOn(edCode);
  for i := 0 to Screen.FormCount - 1 do
    if Screen.Forms[i] is TfrmPart then TfrmPart(Screen.Forms[i]).ProjectChanged(ProjectOpen);
end;

// A recent project or an example of the start page
procedure TfrmMain.StartPageOpen(Sender: TObject; const FileName: string);
begin
  OpenByUser(FileName);
end;

// The list of the examples, with what each does
procedure TfrmMain.StartPageExamples(Sender: TObject);
begin
  OpenHelp('_projects/README');
end;

{ Files }

// The project's name: its file's, 'Untitled' for one without a file
function TfrmMain.DisplayName: string;
begin
  if LfsUIProject1.FileName = '' then
    Result := 'Untitled'
  else
    Result := LfsFileTitle(LfsUIProject1.FileName);
end;

// Changed screens, values or script, or a changed layout of any screen
function TfrmMain.Modified: boolean;
var
  i: Integer;
begin
  Result := FChanged;
  for i := 0 to LfsUIProject1.Screens.Count - 1 do
    if Result then exit else Result := LfsUIProject1.Screens[i].Source.Modified;
end;

// The caption names the project, modified or not, and where the script is paused
procedure TfrmMain.UpdateCaption;
const
  ModifiedMarks: array[boolean] of string = ('', '*');
var
  Text: string;
begin
  Text := '';
  if ProjectOpen then
    begin
      Text := DisplayName + ModifiedMarks[Modified];
      if FPausedAt <> '' then Text := Text + ' - ' + FPausedAt;
    end;
  SetProgramCaption(Self, Text);
end;

// The script checked before the project goes (closed, another opened, the studio exiting), as Check does (opened
// with errors too): with errors its changes discarded (back to the text the project was loaded with; offered only
// when it changed since), the errors ignored, or nothing done (false)
function TfrmMain.ConfirmScript: boolean;
var
  Error: string;
  Answer: Integer;
begin
  Result := true;
  if not ProjectOpen then exit;
  Error := CheckText(@FCodes[false]);
  if Error = '' then exit;
  Error := 'The script has errors:' + #13#10#13#10 + Error;
  // Discard only when there is something to go back to
  if LfsUIProject1.Script.Text <> FOpened then
    Answer := Ask(Error, mtWarning, [mbYes, mbNo, mbCancel], ['&Discard changes', '&Ignore', '&Continue editing'])
  else
    Answer := Ask(Error, mtWarning, [mbNo, mbCancel], ['&Ignore', '&Continue editing']);
  case Answer of
    mrYes:
      begin
        LfsUIProject1.Script.Text := FOpened;
        LoadCode(@FCodes[false]);
        SetChanged;
        edCode.ErrorLine := 0;
        ScriptMessage('The changes were discarded');
      end;
    mrNo: ;
  else
    Result := false;
  end;
end;

// The script checked, then a modified project saved, left unsaved, or nothing done (false)
function TfrmMain.ConfirmSave: boolean;
begin
  Result := false;
  // The project is a test's while it runs: that ends first
  if LfsUIProjectTest1.Running then
    begin
      LfsUIProjectTest1.Stop;
      exit;
    end;
  if not ConfirmScript then exit;
  Result := not Modified;
  if Result then exit;
  case Ask(Format('Save the changes to %s?', [DisplayName]), mtConfirmation, [mbYes, mbNo, mbCancel]) of
    mrYes: Result := Save(false);
    mrNo: Result := true;
  end;
end;

// The settings the script in the editor marks, with the values chosen here or in LfsUI Runner, beside the project's file.
// A run in LFS loads the script again with them
procedure TfrmMain.actSettingsExecute(Sender: TObject);
var
  Settings: TLfsUISettings;
begin
  Settings := TLfsUISettings.Create(LfsUIProject1.Script.Text);
  try
    Settings.Load(LfsUISettingsFile(LfsUIDataFolder(LfsUIProject1.FileName, LfsInSim1.DataName)));
    if EditSettings(LfsFileTitle(LfsUIProject1.FileName), Settings) and LfsUIProjectRunner1.Connected then
      actApplyExecute(nil);
  finally
    Settings.Free;
  end;
end;

// The document after New, Open or Close: its first screen edited (none without a project), unchanged, no messages; a
// run in LFS loads its script again
procedure TfrmMain.DocumentLoaded;
begin
  // Another project: the assistant's no more
  if Assigned(FHolder) and not SameText(LfsUIProject1.FileName, FHolder.ProjectFile) then SetHolder(nil);
  ClearMessages;
  FChanged := false;
  FRecovery.Forget;
  NoteDisk;
  FChecked := CheckedContent;
  ClearMarks;
  if ProjectOpen then SelectScreen(LfsUIProject1.Screens[0]) else SelectScreen(nil);
  ProjectLoaded;
  LfsUIProjectRunner1.Reload;
  UpdateCaption;
  // Those without a tool button too, which the idle update leaves out
  RefreshActions(ActionList1);
  GiveToAssistant;
end;

// A project is open: it has a screen at least (none after Close)
function TfrmMain.ProjectOpen: boolean;
begin
  Result := Assigned(LfsUIProject1) and (LfsUIProject1.Screens.Count > 0);
end;

// No project: nothing to edit or run, no file (the views and the caption see the screens as they are while they go)
procedure TfrmMain.CloseProject;
begin
  LfsUIProjectRunner1.Disconnect;
  LfsUIProject1.Clear;
  DocumentLoaded;
  UpdateStatus;
end;

// The new project template (LfsUIProjectTemplate: a demo Main menu, the script every event with a demo log line),
// its script formatted as Format would (as written when Prettier cannot be loaded, the error logged)
procedure TfrmMain.NewProject;
var
  Formatted, Error: string;
begin
  LfsUIProject1.Clear;
  LfsUIProject1.LoadFromXML(LfsUIProjectTemplate);
  if FormatScript(LfsUIProject1.Script.Text, Formatted, Error) then
    LfsUIProject1.Script.Text := Formatted
  else
    Log('Format: %s', [Error], lkError);
  DocumentLoaded;
end;

// The project of FileName, which is then the one of OfFile, or a layout as a new project; none is open when it cannot be
// read
procedure TfrmMain.ReadProject(const FileName, OfFile: string; IsLayout: boolean);
begin
  LfsUIProject1.Clear;
  try
    if IsLayout then
      LfsUIProject1.Screens.AddLayoutFile(FileName)
    else
      LfsUIProject1.LoadCopy(FileName, OfFile);
    if LfsUIProject1.Screens.Count = 0 then LfsUIProject1.Screens.AddNamed(FirstScreenName);
  except
    CloseProject;
    raise;
  end;
  DocumentLoaded;
end;

// A project; a layout (.lfsui) opens as a new project, untitled, with the layout as its screen
// (as the designer's Import screens adds it); any other file is refused, the project open staying as it is
procedure TfrmMain.OpenFile(const FileName: string);

  // Not opened: gone from the recent files too
  procedure Refuse(const Fmt: string);
  begin
    RemoveFromMRU(FileName);
    raise ELfsUIProject.CreateFmt(Fmt, [FileName]);
  end;

var
  IsLayout: boolean;
begin
  if not FileExists(FileName) then Refuse('%s does not exist');
  IsLayout := SameText(ExtractFileExt(FileName), LayoutExt);
  if not IsLayout and not TLfsUIProject.IsProjectFile(FileName) then
    Refuse('%s is neither an LfsUI project nor a layout');
  ReadProject(FileName, ExpandFileName(FileName), IsLayout);
  if IsLayout then
    Log('Opened %s as a new project', [FileName])
  else
    begin
      AddToMRU(LfsUIProject1.FileName);
      Log('Opened %s: %d screens', [FileName, LfsUIProject1.Screens.Count]);
    end;
end;

{ The changes not saved, and those of other programs }

// The project changed: soon it is kept for a recovery, and looked at once there is no change for a moment
procedure TfrmMain.ContentChanged;
begin
  FRecoveryTimer.Enabled := true;
  FCheckTimer.Enabled := false;
  FCheckTimer.Enabled := FAutoCheck;
end;

// Not while a test runs: it may have put its settings into the script
procedure TfrmMain.RecoveryTimer(Sender: TObject);
begin
  if LfsUIProjectTest1.Running then exit;
  FRecoveryTimer.Enabled := false;
  if not (ProjectOpen and Modified) then
    begin
      FRecovery.Forget;
      exit;
    end;
  try
    FRecovery.Keep;
    FRecoveryFailed := false;
  except
    on E: Exception do
      begin
        if not FRecoveryFailed then Log('The changes cannot be kept for a recovery: %s', [E.Message], lkError);
        FRecoveryFailed := true;
      end;
  end;
end;

procedure TfrmMain.WMRecover(var Msg: TMessage);
begin
  if FConfigError <> '' then
    Ask(Format('%s. The servers of %s are used.', [FConfigError, LfsInSim1.ConfigFileName]), mtWarning, [mbOK]);
  if not RecoverLost then OpenAtStart;
end;

// What a studio had not saved of the project of FileName ('': it has none), its copy Lost: open, changed and not saved,
// and kept by this studio
procedure TfrmMain.Recover(const Lost, FileName: string);
begin
  ReadProject(Lost, FileName);
  SetChanged;
  // Changes nothing has checked yet
  FChecked := '';
  if FileName <> '' then AddToMRU(FileName);
  Log('Recovered the changes to %s: save the project to keep them', [DisplayName]);
  FRecovery.Keep;
  DeleteLostProject(Lost);
end;

// What studios that did not end well had not saved, the newest first: recovered (true), deleted, or left for another
// start
function TfrmMain.RecoverLost: boolean;
var
  Lost: TStringList;
  i: Integer;
  FileName, Name: string;
begin
  Result := false;
  Lost := TStringList.Create;
  try
    FindLostProjects(Lost);
    for i := Lost.Count - 1 downto 0 do
      begin
        if not TLfsUIProject.IsProjectFile(Lost[i]) then
          begin
            DeleteLostProject(Lost[i]);
            continue;
          end;
        FileName := LostProjectFile(Lost[i]);
        if FileName = '' then Name := 'a project that has no file yet' else Name := FileName;
        case Ask(Format('%s ended before the changes to %s were saved. Recover them, as they were at %s?', [ProgramName,
          Name, LostProjectTime(Lost[i])]), mtWarning, [mbYes, mbNo, mbCancel], ['&Recover', '&Delete them', '&Later']) of
          mrYes:
            begin
              Recover(Lost[i], FileName);
              Result := true;
              exit;
            end;
          mrNo: DeleteLostProject(Lost[i]);
        end;
      end;
  finally
    Lost.Free;
  end;
end;

// The file as it is now is the one read or written here
procedure TfrmMain.NoteDisk;
begin
  if LfsUIProject1.FileName = '' then FDiskBytes := '' else FDiskBytes := LfsFileBytes(LfsUIProject1.FileName);
end;

// Another program wrote the project's file since (not one that was removed, nor while it is being written)
function TfrmMain.ChangedOnDisk: boolean;
begin
  Result := false;
  if (LfsUIProject1.FileName = '') or not FileExists(LfsUIProject1.FileName) then exit;
  try
    Result := LfsFileBytes(LfsUIProject1.FileName) <> FDiskBytes;
  except
    on EStreamError do ;
  end;
end;

// Asked once the activation is over
procedure TfrmMain.AppActivate(Sender: TObject);
begin
  PostMessage(Handle, WM_CHECKDISK, 0, 0);
end;

// Back in the studio, with the project's file changed meanwhile: read again, or the project here kept, which is then a
// changed one. Not over a dialog (the window is disabled), nor for a file that is no project now: at the next time. An
// assistant at work on the project changes it all the time: read without a question while nothing here would be lost
procedure TfrmMain.WMCheckDisk(var Msg: TMessage);
var
  Assisted: boolean;
begin
  if not IsWindowEnabled(Handle) or not ProjectOpen or LfsUIProjectTest1.Running or not ChangedOnDisk or
    not TLfsUIProject.IsProjectFile(LfsUIProject1.FileName) then exit;
  Assisted := (ToolsOfProject <> nil) and not Modified;
  if Assisted then
    try
      CheckFile(LfsUIProject1.FileName);
    except
      // Half done: the assistant goes on
      exit;
    end;
  if ReadChangedFile(Assisted) and Assisted then Log(AssistantChanged, []);
end;

// FileName read apart: with a file that cannot be read the studio would have no project any more
procedure TfrmMain.CheckFile(const FileName: string);
var
  Trial: TLfsUIProject;
begin
  Trial := TLfsUIProject.Create(nil);
  try
    Trial.LoadFromFile(FileName);
  finally
    Trial.Free;
  end;
end;

// The project's file, changed by another program, read again; unless Asked already the user is asked, who can keep the
// project here (false)
function TfrmMain.ReadChangedFile(Asked: boolean): boolean;
var
  Text: string;
begin
  Text := Format('%s was changed by another program. Read it again?', [LfsUIProject1.FileName]);
  if Modified then Text := Text + #13#10#13#10 + 'The changes made here since the last save would be lost.';
  Result := Asked or
    (Ask(Text, mtConfirmation, [mbYes, mbCancel], ['&Read it again', '&Keep the one here'], Ord(Modified)) = mrYes);
  if Result then
    ReopenFile
  else
    begin
      NoteDisk;
      SetChanged;
    end;
end;

// The project's file read again, the same screen, editor and line shown
procedure TfrmMain.ReopenFile;
var
  FileName, ScreenName: string;
  Edited: TLfsUIScreen;
  WasTest: boolean;
  Row: Integer;
begin
  FileName := LfsUIProject1.FileName;
  ScreenName := LfsUIProject1.Edited.Name;
  WasTest := FTestShown;
  Row := Editor.CaretLine;
  OpenFile(FileName);
  Edited := LfsUIProject1.Screens.Find(ScreenName);
  if Assigned(Edited) then SelectScreen(Edited);
  ShowTest(WasTest);
  Editor.GotoLine(Min(Row, Editor.LineCount));
end;

// What the dialogs of project files open beside: the project's file, else NewProjectFolder
function TfrmMain.DialogFile: string;
begin
  Result := LfsUIProject1.FileName;
  if Result = '' then Result := NewProjectFolder;
end;

// To its file, or to one the user chooses (AsNew, or an untitled document); the file there was is kept beside it
function TfrmMain.Save(AsNew: boolean): boolean;
var
  FileName: string;
begin
  FileName := LfsUIProject1.FileName;
  if AsNew or (FileName = '') then
    begin
      LfsDialogFolder(SaveDialog1, DialogFile, ExtractFileName(FileName));

      Result := SaveDialog1.Execute;
      if not Result then exit;
      FileName := SaveDialog1.FileName;
    end
  else if ChangedOnDisk then
    begin
      Result := Ask(Format('%s was changed by another program since it was read here. Write over it?' + #13#10#13#10 +
        'That version is kept as %s.', [FileName, ExtractFileName(FileName) + BackupExt]), mtWarning, [mbYes, mbCancel],
        ['&Write over it', '&Cancel'], 1) = mrYes;
      if not Result then exit;
    end;
  LfsUIProject1.SaveToFile(FileName, FileName + BackupExt);
  FChanged := false;
  FRecovery.Forget;
  NoteDisk;
  ClearHistory;
  UpdateCaption;
  AddToMRU(LfsUIProject1.FileName);
  Log('Saved %s', [FileName]);
  Result := true;
end;

{ Actions }

// An action on the script or the test, which are shown for it. Not the run in LFS and its end, as the designer's screen
// is shown there, nor Run test, and not the editing commands, which are the designer's while it is shown (DesignersOwn)
function TfrmMain.OfScript(Action: TBasicAction): boolean;
begin
  Result := (Action = actFind) or (Action = actFindNext) or (Action = actFormat) or (Action = actCollapseAll) or
    (Action = actExpandAll) or (Action = actApply) or (Action = actToggleBreakpoint) or
    (Action = actReplace) or (Action = actGotoLine) or (Action = actComment) or (Action = actRename) or
    (Action = actInsertEvent) or (Action = actZoomIn) or (Action = actZoomOut) or (Action = actZoomReset) or
    (Action = actPause) or (Action = actStepOver) or (Action = actStepInto) or (Action = actStepOut) or
    (Action = actRun) and (Paused or FTestShown);
end;

// Undo ... Select all, on what is shown: an editor or the designer. The action's Tag is its TLfsUIEditCommand
function TfrmMain.IsEditCommand(Action: TBasicAction): boolean;
begin
  Result := (Action = actUndo) or (Action = actRedo) or (Action = actCut) or (Action = actCopy) or
    (Action = actPaste) or (Action = actDelete) or (Action = actSelectAll);
end;

// The designer's action that an editing command stands for while the designer is shown (nil: the action is the studio's)
function TfrmMain.DesignersOwn(Action: TBasicAction): TAction;
begin
  Result := nil;
  if DesignerShown and IsEditCommand(Action) then
    case TLfsUIEditCommand(Action.Tag) of
      ecUndo: Result := frmDesigner.actUndo;
      ecRedo: Result := frmDesigner.actRedo;
      ecCut: Result := frmDesigner.actCut;
      ecCopy: Result := frmDesigner.actCopy;
      ecPaste: Result := frmDesigner.actPaste;
      ecDelete: Result := frmDesigner.actDelete;
      ecSelectAll: Result := frmDesigner.actSelectAll;
    end;
end;

// Before any action is executed: the script in the designer's place for its own, the designer's instead of an editing
// command
procedure TfrmMain.ActionList1Execute(Action: TBasicAction; var Handled: Boolean);
var
  Own: TAction;
begin
  if OfScript(Action) then ShowDesigner(false);
  Own := DesignersOwn(Action);
  Handled := Assigned(Own);
  if Handled then Own.Execute;
end;

// Each action as it is updated (one at a time: its Enabled set once per pass)
procedure TfrmMain.ActionList1Update(Action: TBasicAction; var Handled: Boolean);
const
  // actRun by FTestShown, and while paused
  RunCaptions: array[boolean] of string = ('&Run in LFS', '&Debug test');
  RunImages: array[boolean] of Integer = (16, 22); // by Paused
var
  Open, CodeShown, Dragging, IsPaused, Testing, Idle, HasTest, Value: boolean;
  Own: TAction;
begin
  Handled := true;
  // The form is still being built
  if edCode = nil then exit;
  Open := ProjectOpen;
  CodeShown := Open and not DesignerShown;
  Dragging := DesignerShown and frmDesigner.LfsUIDesigner1.Dragging;
  Own := DesignersOwn(Action);
  IsPaused := Paused;
  Testing := LfsUIProjectTest1.Running;
  Idle := not Testing and not LfsInSim1.Active;
  HasTest := LfsUIProject1.Test.Count > 0;
  // Not while a test runs: it may have put its settings into the script
  if Action = actSave then
    Value := Open and not Testing and (Modified or (LfsUIProject1.FileName = ''))
  // Off while one runs, but for a pause, which it continues
  else if Action = actRun then
    begin
      Value := Open and (IsPaused or Idle and (HasTest or not FTestShown));
      if IsPaused then actRun.Caption := '&Continue' else actRun.Caption := RunCaptions[FTestShown];
      actRun.ImageIndex := RunImages[IsPaused];
    end
  else if Action = actTest then
    Value := Open and Idle and HasTest and not Dragging
  else if Action = actStop then
    Value := not Idle
  // The letters are captured through the run's connection, not while a drag changes the layout
  else if Action = actCaptureLetters then
    Value := not LfsLetters.Capturing and not Dragging
  // Something to check: the project changed since the last check, or since it was opened
  else if Action = actCheck then
    Value := Open and not Testing and (CheckedContent <> FChecked)
  // Something to load in the run: the script changed since the run loaded it
  else if Action = actApply then
    Value := Open and LfsUIProjectRunner1.Connected and not Testing and LfsUIProjectRunner1.ScriptChanged
  else if (Action = actStepOver) or (Action = actStepInto) or (Action = actStepOut) then
    Value := IsPaused
  else if (Action = actNew) or (Action = actNewWithAssistant) or (Action = actOpen) or (Action = actOptions) then
    Value := not Testing
  // An assistant's sessions are on a project: without one actNewWithAssistant is the way
  else if (Action = actClose) or (Action = actValues) or (Action = actSaveAs) or (Action = actAssistant) then
    Value := Open and not Testing
  // They are kept beside the project's file
  else if Action = actSettings then
    Value := Open and not Testing and (LfsUIProject1.FileName <> '')
  else if Action = actPause then
    Value := Shown.Debugger.Enabled and Assigned(Shown.Debugger.Engine) and not IsPaused
  else if (Action = actEditWatch) or (Action = actRemoveWatch) then
    Value := Assigned(lvWatches.Selected)
  else if Action = actRemoveAllWatches then
    Value := lvWatches.Items.Count > 0
  else if (Action = actGotoBreakpoint) or (Action = actBreakpointCondition) or (Action = actRemoveBreakpoint) then
    Value := SelectedBreakpoint > 0
  else if Action = actBreakpointEnabled then
    begin
      Value := SelectedBreakpoint > 0;
      actBreakpointEnabled.Checked := Value and Editor.BreakpointEnabled(SelectedBreakpoint);
    end
  else if Action = actRemoveAllBreakpoints then
    Value := lvBreakpoints.Items.Count > 0
  else if Action = actCopyMessage then
    Value := lbMessages.ItemIndex >= 0
  else if Action = actClearMessages then
    Value := lbMessages.Items.Count > 0
  else if Assigned(Own) then
    begin
      Own.Update;
      Value := Own.Enabled;
    end
  else if IsEditCommand(Action) then
    Value := CodeShown and Editor.CanEditCommand(TLfsUIEditCommand(Action.Tag))
  else if (Action = actFormat) or (Action = actReplace) or (Action = actComment) or (Action = actRename) then
    Value := Open and not Editor.ReadOnly and (Shown.Text.Count > 0)
  else if Action = actZoomIn then
    Value := Open and Editor.CanZoomIn
  else if Action = actZoomOut then
    Value := Open and Editor.CanZoomOut
  else if Action = actZoomReset then
    Value := Open and (Editor.Zoom <> 0)
  // Into the script, which cannot be shown while the test is debugged
  else if Action = actInsertEvent then
    Value := Open and MayShow(false)
  else if Action = actViewTest then
    begin
      actViewTest.Checked := FTestShown;
      Value := Open and MayShow(not FTestShown);
    end
  else if Action = actClearRecent then
    Value := FMRU.Count > 0
  // The project's own: without one New, Open, the recent files, Exit, Options, the help and the letters
  else if (Action = actDesigner) or (Action = actRaceMap) or OfScript(Action) then
    begin
      Value := Open;
      if Action = actDesigner then actDesigner.Checked := DesignerShown;
    end
  else
    Value := true;
  if LfsUIProject1.ReadOnly and ChangesProject(Action) then Value := false;
  // The recent files open projects too
  if Action = actOpen then
    begin
      mnuRecent.Enabled := FMRU.Count > 0;
      pmRecent.AutoPopup := mnuRecent.Enabled;
    end;
  // The designer is not hidden while the mouse drags in it
  if Dragging and ((Action = actDesigner) or OfScript(Action)) then Value := false;
  (Action as TAction).Enabled := Value;
end;

procedure TfrmMain.actNewExecute(Sender: TObject);
begin
  if MayLeave then NewProject;
end;

procedure TfrmMain.actOpenExecute(Sender: TObject);
begin
  if not ConfirmSave then exit;
  LfsDialogFolder(OpenDialog1, DialogFile);
  if OpenDialog1.Execute and TakeOver then OpenFile(OpenDialog1.FileName);
end;

procedure TfrmMain.actSaveExecute(Sender: TObject);
begin
  Save(false);
end;

procedure TfrmMain.actSaveAsExecute(Sender: TObject);
begin
  Save(true);
end;

procedure TfrmMain.actCloseExecute(Sender: TObject);
begin
  if MayLeave then CloseProject;
end;

procedure TfrmMain.actExitExecute(Sender: TObject);
begin
  Close;
end;

procedure TfrmMain.actReadmeExecute(Sender: TObject);
begin
  OpenHelp('Overview');
end;

procedure TfrmMain.actManualExecute(Sender: TObject);
begin
  OpenHelp;
end;

procedure TfrmMain.actJsApiExecute(Sender: TObject);
begin
  OpenHelp('LfsJsApi');
end;

procedure TfrmMain.actUpdateExecute(Sender: TObject);
begin
  FUpdater.Check(true);
end;

procedure TfrmMain.actAboutExecute(Sender: TObject);
begin
  frmAbout.ShowModal;
end;

{ Runs }

// F9: what is paused goes on; else the one shown, debugged: the test, or the project's screens in LFS
// (LfsUIProject1 on LfsUI1, run by LfsUIProjectRunner1 with the script: the AutoShow ones and the screen edited, which
// follows the selection; every change is sent)
procedure TfrmMain.actRunExecute(Sender: TObject);
begin
  if Paused then
    Shown.Debugger.Resume(jcContinue)
  else if FTestShown then
    RunTest(true)
  else if Compiles(@FCodes[false]) then
    Connect;
end;

// The test that runs ended, or the run in LFS, its script paused or not: it unloads, LFS is disconnected
procedure TfrmMain.actStopExecute(Sender: TObject);
begin
  if LfsUIProjectTest1.Running then LfsUIProjectTest1.Stop else LfsUIProjectRunner1.Disconnect;
end;

// The test without its debugger
procedure TfrmMain.actTestExecute(Sender: TObject);
begin
  RunTest(false);
end;

// The project and its test as they are now, unsaved changes too. An error in the code is gone to when it is debugged; else
// what is shown stays, and the messages and the line's mark tell of it
procedure TfrmMain.RunTest(Debug: boolean);
begin
  ClearMessages;
  if not (Compiles(@FCodes[false], Debug) and Compiles(@FCodes[true], Debug)) then exit;
  if Debug then ShowTest(true);
  FCloseAsked := false;
  LfsUIProjectTest1.Debugger.Enabled := Debug;
  LfsUIProjectTest1.RunProject;
  if FCloseAsked then
    Close
  else if LfsUIProjectTest1.TestError <> '' then ShowTextError(LfsUIProjectTest1.TestError, @FCodes[true], Debug);
end;

function TfrmMain.LfsReady: boolean;
begin
  Result := LfsPortOpen(FLfsPort);
end;

// The LFS of this computer started when it is the one to connect to and does not run, unless the user, Asked already or
// asked here, does not want it; true when there is an LFS to connect to, or none that can be started
function TfrmMain.StartLfs(Asked: boolean): boolean;
var
  ExeName: string;
begin
  ExeName := LfsInSim1.LfsToStart;
  Result := ExeName = '';
  if Result then exit;
  if not Asked and (Ask('LFS is not running. Start it?', mtConfirmation, [mbYes, mbCancel],
    ['&Start LFS', 'Cancel']) <> mrYes) then exit;
  FLfsPort := LfsStart(ExeName, LFS_INSIM_PORT);
  if FLfsPort = 0 then
    Log('%s does not start', [ExeName], lkError)
  else
    begin
      Log('Starting %s', [ExeName]);
      Result := WaitUntil('LFS is starting. The studio connects to it as soon as it is ready.', LfsReady);
      if not Result then Log('Not connected: you did not wait for LFS', []);
    end;
end;

// Connected to LFS (LfsInSim1 as set on the form: the LFS running on this computer, started first when it does not)
function TfrmMain.Connect(Asked: boolean): boolean;
begin
  Result := StartLfs(Asked);
  if not Result then exit;
  ShowTest(false);
  Screen.Cursor := crHourGlass;
  try
    Result := LfsUIProjectRunner1.Connect;
  finally
    Screen.Cursor := crDefault;
  end;
end;

// The project is read only for the user, for the assistant of Value, or not (nil); a bar says so, without a project too,
// for an assistant that makes one
procedure TfrmMain.SetHolder(Value: TStudioTools);
var
  Locked, Test: boolean;
begin
  FHolder := Value;
  Locked := Assigned(Value);
  if Locked then frmDesigner.LfsUIDesigner1.Tool := dtSelect;
  LfsUIProject1.ReadOnly := Locked;
  for Test := false to true do
    FCodes[Test].Edit.ReadOnly := Locked;
  pnlAssistant.Visible := Locked;
  RefreshActions(ActionList1);
end;

// Why the assistant has to wait, '' when it has not
function TfrmMain.AssistantBlocked: string;
begin
  if LfsUIProjectTest1.Running then Result := 'A test runs in the studio: wait, or call stop'
  else if not IsWindowEnabled(Handle) then
    Result := 'The studio shows a dialog: ask the user to answer it, then try again'
  else if Paused then Result := 'The script is paused in the debugger: ask the user, or call stop'
  else if DesignerShown and frmDesigner.LfsUIDesigner1.Dragging then
    Result := 'The user moves something in the designer: try again'
  else Result := '';
end;

// The project made read only for the user when an assistant with the studio's tools is connected for it, unless the
// user has taken it over: saved first, as the file is what the assistant changes. At once when it connects or its
// project is opened, else with its next call. The studio without a project likewise, for one that makes a new one
procedure TfrmMain.GiveToAssistant;
const
  Texts: array[boolean] of string = ('The AI assistant is connected, to make a new project',
    'The AI assistant is connected: the project is read only for you');
var
  Tools: TStudioTools;
begin
  Tools := ToolsOfProject;
  if (Tools = nil) or (Tools = FHolder) or not Tools.Connected or Tools.TakenOver or
    ProjectOpen and (LfsUIProject1.FileName = '') or (AssistantBlocked <> '') then exit;
  if ProjectOpen and Modified and not Save(false) then exit;
  SetHolder(Tools);
  Log(Texts[ProjectOpen], []);
  PostMessage(Handle, WM_CHECKDISK, 0, 0);
end;

// The user can edit again; the assistant's last change is shown
procedure TfrmMain.GiveToUser(const Why: string);
begin
  if FHolder = nil then exit;
  SetHolder(nil);
  Log(Why, []);
  PostMessage(Handle, WM_CHECKDISK, 0, 0);
end;

procedure TfrmMain.AssistantConnection(Sender: TObject);
const
  Gone: array[boolean] of string = ('The AI assistant is gone', 'The AI assistant is gone: you can edit the project');
begin
  if TStudioTools(Sender).Connected then
    GiveToAssistant
  else if Sender = FHolder then
    GiveToUser(Gone[ProjectOpen]);
end;

// Not for the user while an assistant has the project. The script editor's own commands are off by its
// ReadOnly, the designer's by the project's
function TfrmMain.ChangesProject(Action: TBasicAction): boolean;
begin
  Result := (Action = actValues) or (Action = actInsertEvent) or (Action = actSaveAs) or
    (Action = actToggleBreakpoint) or (Action = actBreakpointEnabled) or (Action = actBreakpointCondition) or
    (Action = actRemoveBreakpoint) or (Action = actRemoveAllBreakpoints) or
    (Action = actAddWatch) or (Action = actEditWatch) or (Action = actRemoveWatch) or (Action = actRemoveAllWatches);
end;

// The tools of the assistant started on the project that is open, or without one while none is, nil for none; those of
// one that is connected first. One started without a project works on the first that is open, unless the user has taken
// over: that one is theirs
function TfrmMain.ToolsOfProject: TStudioTools;
var
  i: Integer;
begin
  Result := nil;
  if Assigned(FTools) then
    for i := 0 to FTools.Count - 1 do
      with TStudioTools(FTools[i]) do
        begin
          if (ProjectFile = '') and not TakenOver then ProjectFile := LfsUIProject1.FileName;
          if SameText(ProjectFile, LfsUIProject1.FileName) and ((Result = nil) or not Result.Connected) then
            Result := TStudioTools(FTools[i]);
        end;
end;

// The session of the assistant started last is on the project of its Tools from now on. It can be continued where it
// began only: not for a project of another folder
procedure TfrmMain.NoteSession(Tools: TStudioTools);
const
  MaxSessions = 100;
var
  FileName: string;
begin
  if (Tools <> FStarted.Tools) or (FStarted.Name = OwnAssistant) then exit;
  FileName := Tools.ProjectFile;
  if not SameText(ExtractFilePath(FileName), FStarted.Folder) then FileName := FStarted.Folder;
  PutFirst(FSessions, FStarted.Name + '|' + FileName, MaxSessions);
end;

// Session (name|project) is the one that assistant would continue in the project's folder: its last one there. The
// projects of a folder share it, so that it may be on another
function TfrmMain.IsLastSession(const Session: string): boolean;
var
  i: Integer;
begin
  i := 0;
  while (i < FSessions.Count) and not SameText(ExtractFilePath(FSessions[i]), ExtractFilePath(Session)) do
    Inc(i);
  Result := (i < FSessions.Count) and SameText(FSessions[i], Session);
end;

// The assistant's last session (actAssistant) when it is on this project, or a new one, whose
// assistant has the tools of this studio. On the project's file, which has to be as the project is here, or without a
// project, to make one: actNewWithAssistant closes the one that is open. What the assistant changes in it is shown when
// it calls reload_project (AssistantTool), or the studio is activated again (WMCheckDisk)
procedure TfrmMain.actAssistantExecute(Sender: TObject);
const
  Started: array[boolean] of string = ('AI assistant started in %s',
    'AI assistant started in %s, with its last session there');
  // By whether it is to be resumed
  StillOpen: array[boolean] of string = ('The AI assistant is still open. Close it and start a new session?',
    'The AI assistant is still open for another project. Close it and start it for this one?');
var
  Chosen, Command, Missing: string;
  Tools: TStudioTools;
  Last: boolean;
begin
  Chosen := ChosenAssistant(FAssistant, FAssistantCommand);
  if Chosen = '' then
    begin
      if Ask(Format('No AI assistant was found on this computer. Install one of these and sign in to it once: %s.' +
        #13#10#13#10'For another one enter its command in Tools > Options, AI assistant.', [KnownAssistants]),
        mtInformation, [mbYes, mbCancel], ['&How to install one', 'Close']) = mrYes then OpenHelp('', 'ai-assistant');
      exit;
    end;
  // One at a time: the same session would be open twice, or two would change the project
  if AssistantRuns then
    if (Sender = actAssistant) and SameText(FStarted.Tools.ProjectFile, LfsUIProject1.FileName) then
      begin
        ShowAssistant;
        exit;
      end
    else if Ask(StillOpen[Sender = actAssistant] + #13#10#13#10'What it is doing now is broken off.', mtConfirmation,
      [mbYes, mbCancel], ['&Close it', 'Cancel'], 1) <> mrYes then exit;
  if Chosen = OwnAssistant then
    begin
      Missing := MissingProgram(FAssistantCommand);
      if (Missing <> '') and (Ask(Format('The program of your own command, %s, was not found. Start it all the same?',
        [Missing]), mtConfirmation, [mbYes, mbCancel], ['&Start it', 'Cancel'], 1) <> mrYes) then exit;
    end
  else if (FAssistant <> '') and not SameText(Chosen, FAssistant) then
    begin
      if Ask(Format('%s, chosen in Options, was not found on this computer. Start %s instead?', [FAssistant, Chosen]),
        mtConfirmation, [mbYes, mbCancel], ['&Start ' + Chosen, 'Cancel']) <> mrYes then exit;
      FAssistant := Chosen;
    end;
  if Sender = actNewWithAssistant then
    begin
      if not ConfirmSave then exit;
      CloseProject;
    end
  else if ProjectOpen and (Modified or (LfsUIProject1.FileName = '')) and not Save(false) then exit;
  if FTools = nil then FTools := TObjectList.Create;
  Tools := ToolsOfProject;
  if Tools = nil then
    begin
      Tools := TStudioTools.Create(LfsUIProject1.FileName, AssistantTool);
      Tools.OnConnection := AssistantConnection;
      FTools.Add(Tools);
    end;
  // Asked to continue where there is no session, some end with an error, others begin without the instruction. How to
  // continue is not known of the user's own command
  Last := (Sender = actAssistant) and IsLastSession(Chosen + '|' + Tools.ProjectFile);
  if Chosen = OwnAssistant then
    Command := FAssistantCommand
  else
    Command := AssistantCommand(Chosen, Last);
  StartAssistant(Command, Tools);
  FStarted.Name := Chosen;
  FStarted.Folder := Tools.Folder;
  FStarted.Tools := Tools;
  NoteSession(Tools);
  Log(Started[Last], [Tools.Folder]);
end;

// A tool an assistant calls (LfsUIStudio_Tools describes them to it), for the project it was started on. Each does
// what the command of the same name does here; an exception tells the assistant why not (Refuse). While a dialog is
// open or a test runs only what changes nothing can be asked, and the test stopped
procedure TfrmMain.AssistantTool(Sender: TObject; const Tool: string; Args: TStrings; var Answer: string);
const
  // By whether LFS has to be started first
  Questions: array[boolean] of string = ('The AI assistant wants to run %s in LFS.',
    'The AI assistant wants to run %s in LFS, which is not running.');
  RunCaptions: array[boolean] of string = ('&Run it', '&Start LFS and run it');
  NotOpen = 'The studio has not %s open now: open_project opens it';
  Resumed: array[boolean] of string = ('The studio waits for your new project: open_project shows it',
    'The file is as the studio has it, and the project is read only for the user again');
var
  Tools: TStudioTools;
  FileName, Error: string;
  First: Integer;
  Test, NoLfs: boolean;

  procedure Refuse(const Why: string);
  begin
    raise ELfsUIProject.Create(Why);
  end;

  // The studio has another project open than the assistant's, or none
  function Elsewhere: boolean;
  begin
    Result := not SameText(LfsUIProject1.FileName, Tools.ProjectFile);
  end;

begin
  Tools := TStudioTools(Sender);
  GiveToAssistant;
  if Tools.TakenOver and (Tool <> 'resume_work') and ((Tool = 'open_project') or Elsewhere) then
    begin
      Tools.Notice := ''; // the same
      Refuse(UserTookOver);
    end;
  if Tool = 'open_project' then
  else if (Tools.ProjectFile = '') and not ProjectOpen then
    begin
      if Tool = 'project' then
        Answer := Format('No project is open in the studio. New ones belong in %s: open_project shows one there, ' +
          'then go on with it in the studio', [Tools.Folder])
      else if Tool <> 'resume_work' then
        Refuse('No project is open: open_project opens one');
    end
  else if Elsewhere and (Tool <> 'resume_work') then
    Refuse(Format(NotOpen, [Tools.ProjectFile]))
  else if Tool = 'project' then Answer := ToolState
  else if Tool = 'read_project' then Answer := ToolText(Args)
  else if Tool = 'show_screen' then
    Answer := ToolScreen(Tools, Args.Values['screen'], StrToBoolDef(Args.Values['alone'], false))
  else if Tool = 'messages' then
    Answer := ToolMessages(Max(0, lbMessages.Items.Count - StrToIntDef(Args.Values['count'], 50)))
  else if Tool = 'stop' then
    begin
      if not LfsUIProjectTest1.Running and not LfsInSim1.Active then Refuse('Nothing runs');
      actStopExecute(nil);
      Answer := 'Stopped';
    end;
  if Answer <> '' then exit;

  if AssistantBlocked <> '' then Refuse(AssistantBlocked);

  if Tool = 'resume_work' then
    begin
      Tools.TakenOver := false;
      GiveToAssistant;
      if Elsewhere then
        Answer := Format(NotOpen, [Tools.ProjectFile])
      else if FHolder <> Tools then
        Refuse('The user did not let the project be saved: ask what to do')
      else
        Answer := Resumed[ProjectOpen];
    end
  else if Tool = 'save_project' then
    begin
      if not Save(false) then Refuse('The user did not let it be saved');
      Tools.ProjectFile := LfsUIProject1.FileName;
      Answer := 'Saved ' + LfsUIProject1.FileName;
    end
  else if Tool = 'reload_project' then
    begin
      if not ChangedOnDisk then
        begin
          Answer := 'The file is as the studio has read or saved it: nothing to do';
          exit;
        end;
      CheckFile(LfsUIProject1.FileName);
      if not ReadChangedFile(not Modified) then
        Refuse('The user keeps the project as it is in the studio, with changes of their own: ask what to do');
      Log(AssistantChanged, []);
      Answer := 'The studio shows the project as you changed it';
      for Test := false to true do
        begin
          Error := Trim(LfsUIScriptCheck(FCodes[Test].Edit.Text));
          if Error <> '' then Answer := Answer + Format('. But ' + NotCompiled + ': %s', [FCodes[Test].Name, Error]);
        end;
    end
  else if Tool = 'check' then
    begin
      First := lbMessages.Items.Count;
      actCheckExecute(nil);
      // The messages are cleared first, but not those of a run
      if not LfsInSim1.Active then First := 0;
      Answer := ToolMessages(First);
    end
  else if LfsInSim1.Active then
    Refuse('A project runs in LFS: call stop first')
  else if Tool = 'open_project' then
    begin
      FileName := Args.Values['file'];
      if ExtractFileDrive(FileName) = '' then FileName := Tools.Folder + FileName;
      FileName := ExpandFileName(FileName);
      if ProjectOpen and SameText(FileName, LfsUIProject1.FileName) then
        Refuse('It is open already: reload_project shows what changed in it');
      if not TLfsUIProject.IsProjectFile(FileName) then
        Refuse(Format('%s is no LfsUI project', [FileName]));
      CheckFile(FileName);
      if ProjectOpen and not ConfirmSave then Refuse('The user keeps the project that is open');
      OpenFile(FileName);
      Tools.ProjectFile := LfsUIProject1.FileName;
      NoteSession(Tools);
      GiveToAssistant;
      Answer := ToolState;
    end
  else if Tool = 'run_test' then
    begin
      if LfsUIProject1.Test.Count = 0 then Refuse('The project has no test');
      RunTest(false);
      Answer := ToolMessages(0, false);
    end
  else if Tool = 'run_in_lfs' then
    begin
      Application.BringToFront;
      NoLfs := LfsInSim1.LfsToStart <> '';
      if Ask(Format(Questions[NoLfs], [DisplayName]), mtConfirmation, [mbYes, mbCancel],
        [RunCaptions[NoLfs], '&Do not run it'], 1) <> mrYes then Refuse('The user does not want it run now');
      ClearMessages;
      if not (Compiles(@FCodes[false]) and Connect(NoLfs)) then
        Refuse('It does not run in LFS:'#13#10 + ToolMessages(0));
      Answer := 'Connected to LFS, the script loads: messages tells what it does';
    end;
end;

// A picture of the screen Name ('': the one edited) for the assistant, over the overlays shown at start unless Alone,
// the project's values in the texts; what is in it
function TfrmMain.ToolScreen(Tools: TStudioTools; const Name: string; Alone: boolean): string;
const
  PictureSize: TPoint = (X: 1280; Y: 720);
var
  Values: TStringList;
  Elements, Buttons: TList;
  Bitmap: TBitmap;
  Png: TMemoryStream;
  Shown, Other: TLfsUIScreen;
  Others: string;
  i: Integer;

  procedure Add(Source: TLfsUILayout);
  var
    Button: TLfsButton;
    j: Integer;
  begin
    Elements.Clear;
    Source.GetElements(Elements);
    for j := 0 to Elements.Count - 1 do
      begin
        Button := TLfsButton.Create(false);
        Buttons.Add(Button);
        Button.Assign(Elements[j]);
        Button.Text := LfsExpandPlaceholders(Button.Text, Values, nil);
      end;
  end;

begin
  if Name = '' then Shown := LfsUIProject1.Edited else Shown := LfsUIProject1.Screens.Find(Name);
  if Shown = nil then raise ELfsUIProject.CreateFmt('There is no screen %s', [Name]);
  Others := '';
  Values := TStringList.Create;
  Elements := TList.Create;
  Buttons := TObjectList.Create;
  Bitmap := TBitmap.Create;
  Png := TMemoryStream.Create;
  try
    // After the project's own, which come first
    Values.Assign(LfsUIProject1.Values);
    Values.Add(LfsUIUserPlaceholder + '=username');
    Values.Add(LfsUIPlayerPlaceholder + '=Player Name');
    for i := 0 to LfsUIProject1.Screens.Count - 1 do
      begin
        Other := LfsUIProject1.Screens[i];
        if Alone or (Other = Shown) or not Other.AutoShow then continue;
        Add(Other.Source);
        Others := Others + ', ' + Other.Name;
      end;
    Add(Shown.Source);
    Bitmap.PixelFormat := pf24bit;
    Bitmap.Width := PictureSize.X;
    Bitmap.Height := PictureSize.Y;
    LfsDrawButtons(Bitmap, ar16x9, Buttons);
    if not LfsGPSavePng(Bitmap, Png) then raise ELfsUIProject.Create('The picture cannot be made');
    Tools.GivePicture(Png);
  finally
    Png.Free;
    Bitmap.Free;
    Buttons.Free;
    Elements.Free;
    Values.Free;
  end;
  Result := 'The screen ' + Shown.Name;
  if Others <> '' then Result := Result + ', with ' + Copy(Others, 3, MaxInt);
  Result := Result + '. A unit of the layout is 3.2 pixels wide and 1.8 high here. A {name} left in a text has no value ' +
    'in the project: the script gives it. check tells which texts do not fit';
end;

// What the assistant is told of the project and of what the user looks at
function TfrmMain.ToolState: string;
const
  Answers: array[boolean] of string = ('no', 'yes');
  Longest = 2000; // characters of the text selected
var
  Selected, FileName: string;
begin
  FileName := LfsUIProject1.FileName;
  if FileName = '' then FileName := 'none yet, save_project asks the user for one';
  Result := Format('File: %s'#10'Changes not saved: %s'#10'File changed since the studio read it: %s'#10 +
    'Read only for the user: %s'#10,
    [FileName, Answers[Modified], Answers[ChangedOnDisk], Answers[Assigned(FHolder)]]);
  if LfsUIProjectTest1.Running then Result := Result + 'Runs: the test'#10
  else if LfsInSim1.Active then Result := Result + 'Runs: in LFS'#10
  else Result := Result + 'Runs: nothing'#10;
  if FPausedAt <> '' then Result := Result + 'Debugger: ' + FPausedAt + #10;
  if DesignerShown then
    begin
      Result := Result + 'The user looks at: the screen designer, screen ' + LfsUIProject1.Edited.Name;
      if FLink.Layout.SelectedCount > 0 then
        Result := Result + ', selected (in LFS''s units, half of the file''s): ' + FLink.Layout.SelectionSummary;
      exit;
    end;
  Result := Result + Format('The user looks at: the %s, line %d', [Shown.Name, Editor.CaretLine]);
  Selected := LfsFromWide(Copy(LfsToWide(Editor.SelText), 1, Longest));
  if Selected <> '' then Result := Result + ', selected:'#10 + Selected;
end;

// The lines from Args' "from" up to its "to" of a part of the project as it is here, with their numbers
function TfrmMain.ToolText(Args: TStrings): string;
const
  MaxLines = 1500; // at a time
var
  Lines: TStringList;
  Part: string;
  i, First, Last: Integer;
begin
  Part := Args.Values['part'];
  Lines := TStringList.Create;
  try
    if Part = 'xml' then Lines.Text := LfsFromWide(LfsUIProject1.AsXML)
    else Lines.Assign(FCodes[Part = 'test'].Text);
    First := Max(1, StrToIntDef(Args.Values['from'], 1));
    Last := Min(Min(Lines.Count, StrToIntDef(Args.Values['to'], MaxInt)), First + MaxLines - 1);
    Result := Format('Lines %d to %d of %d'#10, [First, Last, Lines.Count]);
    for i := First to Last do
      Result := Result + Format('%d'#9'%s'#10, [i, Lines[i - 1]]);
  finally
    Lines.Free;
  end;
end;

// The messages from First (0 based) on; without the checks of a test that passed unless Passed
function TfrmMain.ToolMessages(First: Integer; Passed: boolean): string;
var
  i: Integer;
begin
  Result := '';
  for i := First to lbMessages.Items.Count - 1 do
    if Passed or (Pos('  PASS  ', lbMessages.Items[i]) = 0) then Result := Result + lbMessages.Items[i] + #10;
  if Result = '' then Result := 'No messages';
end;

procedure TfrmMain.actOptionsExecute(Sender: TObject);
begin
  EditOptions;
end;

// LFS's letters captured from the LFS of this computer through LfsUI1 (LettersCaptured keeps them)
procedure TfrmMain.actCaptureLettersExecute(Sender: TObject);
begin
  if not Connect then exit;
  Log('Capturing the letters of LFS: keep LFS in front, in the car or spectating', []);
  LfsLetters.OnCaptured := LettersCaptured;
  LfsLetters.Capture(LfsUI1);
end;

// The letters captured are drawn (in the designer, when it is shown), then kept when written as LfsLetters.dat and
// LfsLetters.res (the resource that LfsUILetters links into the programs built afterwards); else the letters
// there were come back
procedure TfrmMain.LettersCaptured(Sender: TObject; const Error: string; var Accept: boolean);
var
  DatFile, ResFile: string;
begin
  if Error <> '' then
    begin
      Log('No letters captured: %s', [Error], lkError);
      exit;
    end;
  if DesignerShown then frmDesigner.LfsUIDesigner1.Repaint;
  if FLettersFolder <> '' then dlgLetters.InitialDir := FLettersFolder;
  Accept := dlgLetters.Execute;
  if not Accept then
    begin
      Log('Letters captured, not kept', []);
      exit;
    end;
  DatFile := dlgLetters.FileName;
  ResFile := ChangeFileExt(DatFile, '.res');
  try
    LfsLetters.SaveToFile(DatFile);
    LfsLetters.SaveToResFile(ResFile);
  except
    on E: Exception do
      begin
        Accept := false;
        Log('The letters were not written: %s', [E.Message], lkError);
        exit;
      end;
  end;
  FLettersFolder := ExtractFileDir(DatFile);
  Log('Letters written to %s and %s', [DatFile, ExtractFileName(ResFile)]);
end;

// The run's events and a test's own lines (its checks), in the messages
procedure TfrmMain.LfsUIProjectRunner1Log(Sender: TObject; const Text: string; Kind: TLfsLogKind);
begin
  LogText(Text, Kind);
end;

// The script's own events (its log() lines, loading it, its errors, the pauses), in the status bar too. An error's
// line is marked, a pause at it or not, unless the script was changed since it was loaded
procedure TfrmMain.LfsUIProjectRunner1ScriptLog(Sender: TObject; const Text: string; Kind: TLfsLogKind);
begin
  ScriptMessage(Stamped(Text));
  if (Kind = lkError) and not Paused and (MessageLine(Text) > 0) and not LfsUIProjectRunner1.ScriptChanged then
    edCode.ErrorLine := MessageLine(Text);
end;

// The run in LFS or a test: connected or not, begun or ended, paused or going on. Not paused, the pause's marks gone
// and the panes empty
procedure TfrmMain.LfsUIProjectRunner1Change(Sender: TObject);
begin
  UpdateStatus;
  // The program is not idle in a test, when the actions are updated; at its end those without a tool button
  RefreshActions(ActionList1);
  if Assigned(frmRaceMap) then frmRaceMap.RunChanged(LfsUIProjectRunner1.Connected);
  if Paused then exit;
  Editor.ExecLine := 0;
  if FPausedAt <> '' then
    begin
      Editor.ErrorLine := 0;
      FPausedAt := '';
      UpdateCaption;
    end;
  ShowStack;
  ShowVariables;
  ShowWatches;
end;

procedure TfrmMain.LfsInSim1Error(Sender: TObject; const ErrorMessage: string);
begin
  LogText(ErrorMessage, lkError);
end;

// This computer's screen: the AutoShow ones, with the screen edited while the designer is shown
procedure TfrmMain.LfsUIProject1SessionStart(Sender: TObject; Session: TLfsUISession);
begin
  ShowEdited(Session);
end;

{ The script editor, and the test's }

// Whether the test's editor, or the script's, can be shown: the one of what is debugged stays until that ends
function TfrmMain.MayShow(Test: boolean): boolean;
begin
  if Test then
    Result := LfsUIProjectTest1.Running or not LfsInSim1.Active
  else
    Result := not (LfsUIProjectTest1.Running and LfsUIProjectTest1.Debugger.Enabled);
end;

// The one shown, the script or the test, and its editor
function TfrmMain.Shown: PCode;
begin
  Result := @FCodes[FTestShown];
end;

function TfrmMain.Editor: TLfsUIScriptEdit;
begin
  Result := Shown.Edit;
end;

// The one an editor edits
function TfrmMain.CodeOf(Edit: TObject): PCode;
begin
  Result := @FCodes[Edit = edTest];
end;

// The test's editor in the script's place, or the script's again (when it may be: MayShow), with its breakpoints and
// watches in the panes; the zoom goes along, and the focus when the other had it
procedure TfrmMain.ShowTest(Value: boolean);
var
  Other: TLfsUIScriptEdit;
begin
  if (Value = FTestShown) or not MayShow(Value) then exit;
  Other := Editor;
  FTestShown := Value;
  Editor.Visible := true;
  Editor.Zoom := Other.Zoom;
  if Other.Focused then FocusOn(Editor);
  Other.Visible := false;
  cbNavigator.Editor := Editor;
  ShowBreakpoints;
  ShowWatches;
end;

// Nothing to undo, the texts unmodified (a project saved or loaded)
procedure TfrmMain.ClearHistory;
var
  Test: boolean;
begin
  for Test := false to true do
    with FCodes[Test].Edit do
      begin
        ClearUndo;
        Modified := false;
      end;
end;

// The project's script and test, after the project changed (none without a project)
procedure TfrmMain.LoadCodes;
var
  Test: boolean;
begin
  for Test := false to true do
    LoadCode(@FCodes[Test]);
  cbNavigator.ListNow;
  ShowWatches;
  FOpened := LfsUIProject1.Script.Text;
  ClearHistory;
end;

// Typed in: the project's script, or its test, changed
procedure TfrmMain.edScriptChange(Sender: TObject);
var
  Edit: TLfsUIScriptEdit;
begin
  if FLoading then exit;
  Edit := Sender as TLfsUIScriptEdit;
  CodeOf(Edit).Text.Text := Edit.Text;
  SetChanged;
  if Edit = Editor then cbNavigator.ListSoon;
  // An error Check marked goes with the next change (a pause's stays while paused)
  if not Paused then Edit.ErrorLine := 0;
  // Nothing looks again by itself: the marks would stay whatever is typed
  if not FAutoCheck then ClearMarks;
  // The breakpoints' lines and code as the text is now
  KeepBreakpoints(CodeOf(Edit));
end;

// After a dot while paused: the members of the value in the frame shown (else the editor's own)
procedure TfrmMain.edScriptMembers(Sender: TObject; const Expression: string; Members: TStrings);
begin
  if Paused then Shown.Debugger.Engine.GetMembers(FFrame, Expression, Members);
end;

// The functions of the files the test includes, and of those they include, are known to its editor, as the files are now
procedure TfrmMain.TestSignatures(Sender: TObject);
const
  IncludeCall = 'include(';
var
  Files: TStringList;

  procedure Cut(Items: TStrings; Count: Integer);
  begin
    while Items.Count > Count do Items.Delete(Items.Count - 1);
  end;

  // Source has a line for each: include("recording.js");
  procedure AddIncluded(const Source: string);
  var
    Lines, Functions: TStringList;
    Text, Name, FileName: string;
    i, j: Integer;
  begin
    Lines := TStringList.Create;
    Functions := TStringList.Create;
    try
      Lines.Text := Source;
      for i := 0 to Lines.Count - 1 do
        begin
          Text := Trim(Lines[i]);
          if Copy(Text, 1, Length(IncludeCall)) <> IncludeCall then continue;
          Text := Trim(Copy(Text, Length(IncludeCall) + 1, MaxInt));
          Name := Copy(Text, 2, Pos(Copy(Text, 1, 1), Copy(Text, 2, MaxInt)) - 1);
          FileName := LfsUITestInclude(ExtractFilePath(LfsUIProject1.FileName), Name);
          if (Name = '') or (Files.IndexOf(FileName) >= 0) or not FileExists(FileName) then continue;
          Files.Add(FileName);
          Text := LfsFromWide(LfsFileText(FileName));
          Functions.Clear;
          LfsUIScriptFunctions(Text, Functions);
          for j := 0 to Functions.Count - 1 do
            edTest.Help.Add(Copy(Functions[j], 1, Pos('(', Functions[j]) - 1) + '=In ' + Name);
          edTest.Signatures.AddStrings(Functions);
          AddIncluded(Text);
        end;
    finally
      Functions.Free;
      Lines.Free;
    end;
  end;

begin
  Cut(edTest.Signatures, FTestSignatures);
  Cut(edTest.Help, FTestHelp);
  Files := TStringList.Create;
  try
    AddIncluded(edTest.Text);
  finally
    Files.Free;
  end;
end;

// The mouse resting on a name while paused: its value in the frame shown (none for an error: a name not seen there)
procedure TfrmMain.edScriptEvaluate(Sender: TObject; const Expression: string; var Value: string);
var
  Text: string;
begin
  if Evaluate(Expression, Text) then Value := Text;
end;

// The script message and the last log line share what the first panel leaves (the last panel takes the rest by itself)
procedure TfrmMain.StatusBar1Resize(Sender: TObject);
begin
  with StatusBar1 do
    Panels[PanelScript].Width := Max(ClientWidth - Panels[PanelRun].Width, 0) div 2;
end;

// The status bar's script message
procedure TfrmMain.ScriptMessage(const Text: string);
begin
  FMessage := Text;
  UpdateMessage;
end;

procedure TfrmMain.UpdateMessage(Sender: TObject);
var
  Text: string;
begin
  if DesignerShown then Text := frmDesigner.Status else Text := FMessage;
  StatusBar1.Panels[PanelScript].Text := Text;
end;

// The focus to Control, when it can take it (shown and enabled)
procedure TfrmMain.FocusOn(Control: TWinControl);
begin
  if Control.CanFocus then Control.SetFocus;
end;

// A line of the script or the test in its editor (Row 0: none; nor while the other one runs, which keeps its editor)
procedure TfrmMain.GotoCodeLine(Code: PCode; Row: Integer);
begin
  if Row < 1 then exit;
  ShowTest(Code = @FCodes[true]);
  if (Code <> Shown) or (Row > Editor.LineCount) then exit;
  ShowDesigner(false);
  Editor.GotoLine(Row);
  FocusOn(Editor);
end;

// Where a finding of Check is, or the line an error in the messages names. The errors of a run are the script's;
// the test's are that its code ended early and that it does not compile
procedure TfrmMain.lbMessagesDblClick(Sender: TObject);
var
  Text: string;
  OfTest: boolean;
begin
  if lbMessages.ItemIndex < 0 then exit;
  if LogLineTag(lbMessages, lbMessages.ItemIndex) > 0 then
    begin
      GotoFinding(FFindings[LogLineTag(lbMessages, lbMessages.ItemIndex) - 1] as TLfsUIFinding);
      exit;
    end;
  if LogLineKind(lbMessages, lbMessages.ItemIndex) <> lkError then exit;
  Text := lbMessages.Items[lbMessages.ItemIndex];
  OfTest := (Pos(LfsUITestEndsCheck, Text) > 0) or (Pos(Format(NotCompiled, [FCodes[true].Name]), Text) > 0);
  GotoCodeLine(@FCodes[OfTest], MessageLine(Text));
end;

// The popup menu of the messages
procedure TfrmMain.actCopyMessageExecute(Sender: TObject);
begin
  CopyLogLine(lbMessages);
end;

procedure TfrmMain.actClearMessagesExecute(Sender: TObject);
begin
  lbMessages.Clear;
end;

// The editor's commands (Undo ... Select all), each action's Tag its TLfsUIEditCommand. Their keys stay the
// editor's own, shown after a tab in the captions: as the actions' shortcuts they would take those keys from the
// input dialogs too
procedure TfrmMain.actEditCommandExecute(Sender: TObject);
begin
  Editor.EditCommand(TLfsUIEditCommand((Sender as TAction).Tag));
  FocusOn(Editor);
end;

// The script's functions folded to their first lines (Ctrl+Shift+-), or every fold opened (Ctrl+Shift++)
procedure TfrmMain.actFoldAllExecute(Sender: TObject);
begin
  Editor.FoldAll(Sender = actExpandAll);
  FocusOn(Editor);
end;

// The editor's text a point larger or smaller (the action's Tag 1, -1), or at its font's own size (0)
procedure TfrmMain.actZoomExecute(Sender: TObject);
var
  Step: Integer;
begin
  Step := (Sender as TAction).Tag;
  if Step = 0 then Editor.Zoom := 0 else Editor.Zoom := Editor.Zoom + Step;
  FocusOn(Editor);
end;

// Source formatted by Prettier with the Options' settings, wrapped at the right margin (Prettier's 80 without one)
function TfrmMain.FormatScript(const Source: string; out Formatted, Error: string): boolean;
var
  Options: TLfsJsFormatOptions;
begin
  Screen.Cursor := crHourGlass;
  try
    Options := FFormat;
    if edCode.RightMargin > 0 then Options.PrintWidth := edCode.RightMargin;
    Result := LfsFormatJs(Source, Options, Formatted, Error);
  finally
    Screen.Cursor := crDefault;
  end;
end;

// Ctrl+Alt+L: the script or the test, the one shown, formatted (FormatScript), one step to undo (none when it is
// formatted already); one that does not parse is left as it is, the error shown as Check's
procedure TfrmMain.actFormatExecute(Sender: TObject);
var
  Formatted, Error: string;
begin
  if not FormatScript(Editor.Text, Formatted, Error) then
    ShowTextError('Format: ' + Error, Shown)
  else if Formatted = Editor.Text then
    ScriptMessage(Format('The %s is formatted already.', [Shown.Name]))
  else
    begin
      Editor.ReplaceText(Formatted);
      ScriptMessage(Format('The %s is formatted.', [Shown.Name]));
    end;
  FocusOn(Editor);
end;

// Ctrl+F, Ctrl+H: the Find dialog or the Replace dialog
procedure TfrmMain.actFindExecute(Sender: TObject);
begin
  if Sender = actReplace then OpenSearch(ReplaceDialog1) else OpenSearch(FindDialog1);
end;

// Dialog in the place of the other one, with the selected text when it is one line, else with what was searched last.
// It is owned by this window: by itself the VCL takes the first form of the thread, which may be a hidden side window,
// and closing the dialog then activates another program
procedure TfrmMain.OpenSearch(Dialog: TFindDialog);
var
  Selected: string;
begin
  if Dialog <> FSearch then
    begin
      FSearch.CloseDialog;
      Dialog.FindText := FSearch.FindText;
      FSearch := Dialog;
    end;
  Selected := Editor.SelText;
  if (Selected <> '') and (Pos(#10, Selected) = 0) and (Pos(#13, Selected) = 0) then Dialog.FindText := Selected;
{$IFDEF UNICODE}
  Dialog.Execute(Handle);
{$ELSE}
  // The dialog's owner is the VCL's helper window, whose owner is the form
  if Dialog.Execute then SetWindowLong(GetWindow(Dialog.Handle, GW_OWNER), GWL_HWNDPARENT, Longint(Handle));
{$ENDIF}
end;

// F3: the text searched last again, as its dialog set it (the dialog when nothing was searched yet)
procedure TfrmMain.actFindNextExecute(Sender: TObject);
begin
  if FSearch.FindText = '' then actFind.Execute else FindDialog1Find(nil);
end;

// The dialog's text from the selection on, round past the end once; the status bar says when there is none
procedure TfrmMain.FindDialog1Find(Sender: TObject);
begin
  with FSearch do
    if not Editor.FindText(FindText, frMatchCase in Options, frWholeWord in Options, frDown in Options) then
      ScriptMessage(Format('"%s" was not found', [FindText]));
end;

// Replace: the text found, when it is what is selected, then the next one looked for; or all of them, one step to undo
procedure TfrmMain.ReplaceDialog1Replace(Sender: TObject);
var
  IsFound: boolean;
begin
  with ReplaceDialog1 do
    begin
      if frReplaceAll in Options then
        begin
          ScriptMessage(Format('"%s" was replaced %d times', [FindText, Editor.ReplaceAll(FindText, ReplaceText,
            frMatchCase in Options, frWholeWord in Options)]));
          exit;
        end;
      if frMatchCase in Options then IsFound := Editor.SelText = FindText
      else IsFound := AnsiSameText(Editor.SelText, FindText);
      if IsFound then Editor.ReplaceSelText(ReplaceText);
      FindDialog1Find(nil);
    end;
end;

procedure TfrmMain.actGotoLineExecute(Sender: TObject);
var
  Line: string;
begin
  Line := IntToStr(Editor.CaretLine);
  if LfsInputText(Format('Go to line (1 to %d)', [Editor.LineCount]), Line) then
    GotoCodeLine(Shown, Min(StrToIntDef(Trim(Line), 0), Editor.LineCount));
end;

// Ctrl+/: the selected lines commented, or code again
procedure TfrmMain.actCommentExecute(Sender: TObject);
begin
  Editor.ToggleComment;
end;

{ Renaming }

// What names Name, a screen, a value or a function of the script, made to name NewName, or (Count) only counted: the
// elements, and in the script and the test the strings of the calls that take one. How many places
function TfrmMain.RenameUses(Kind: TLfsUIReference; const Name, NewName: string; Count: boolean): Integer;
var
  Test: boolean;
begin
  Result := LfsUIProject1.RenameReferences(Kind, Name, NewName, Count);
  for Test := false to true do
    case Kind of
      urScreen: Inc(Result, FCodes[Test].Edit.RenameLiterals(ScreenCalls, Name, NewName, Count));
      urValue: Inc(Result, FCodes[Test].Edit.RenameLiterals(ValueCalls, Name, NewName, Count));
    end;
end;

// Asked once the inspector is done with it: it may be in the middle of a click elsewhere
procedure TfrmMain.ScreenRenamed(Sender: TObject; const OldName, NewName: string);
begin
  FRenamedFrom := OldName;
  FRenamedTo := NewName;
  PostMessage(Handle, WM_RENAMED, 0, 0);
end;

procedure TfrmMain.WMRenamed(var Msg: TMessage);
var
  Places: Integer;
begin
  if LfsUIProjectTest1.Running then exit;
  Places := RenameUses(urScreen, FRenamedFrom, FRenamedTo, true);
  if (Places > 0) and (Ask(Format('%s is still named in %d places, by buttons or in the script and the test. Change ' +
    'them to %s?', [FRenamedFrom, Places, FRenamedTo]), mtConfirmation, [mbYes, mbNo]) = mrYes) then
    Log(RenamedText, [FRenamedFrom, FRenamedTo, RenameUses(urScreen, FRenamedFrom, FRenamedTo)]);
end;

// What the caret is on: a string that names a screen (Found) or a value in a call, or a name the code declares
// (TopLevel: at its top level); '' for nothing
function TfrmMain.RenameTarget(out Kind: TLfsUIReference; out Found: TLfsUIScreen; out TopLevel: boolean): string;
begin
  TopLevel := false;
  Found := nil;
  Kind := urScreen;
  Result := Editor.LiteralAtCaret(ScreenCalls);
  if Result <> '' then Found := LfsUIProject1.Screens.Find(Result);
  if Assigned(Found) then exit;
  Kind := urValue;
  Result := Editor.LiteralAtCaret(ValueCalls);
  if Result <> '' then exit;
  Kind := urFunction;
  Result := Editor.NameAtCaret(TopLevel);
end;

// Why nothing in the code shown can have the name Name, '' when it can
function TfrmMain.CodeNameProblem(const Name: string): string;
var
  Names: TStringList;
begin
  Result := '';
  Names := TStringList.Create;
  try
    Names.CaseSensitive := true;
    Editor.GetDeclarations(Names);
    if not IsValidIdent(Name) then Result := Format('%s is no name for code.', [Name])
    else if Names.IndexOf(Name) >= 0 then Result := Format('The %s has a %s already.', [Shown.Name, Name]);
  finally
    Names.Free;
  end;
end;

// Shift+F6: what the caret is on renamed wherever it is meant
procedure TfrmMain.actRenameExecute(Sender: TObject);
var
  Kind: TLfsUIReference;
  Name, NewName, Problem: string;
  TopLevel: boolean;
  Found: TLfsUIScreen;
  Places: Integer;
begin
  Name := RenameTarget(Kind, Found, TopLevel);
  if Name = '' then
    begin
      ScriptMessage('Rename: put the caret on a name the code declares, or on a screen''s or a value''s in a call');
      exit;
    end;
  if not AskNewName(Name, NewName) then exit;
  Problem := '';
  case Kind of
    urScreen:
      try
        LfsUIProject1.Screens.CheckSettings(Found, NewName, Found.Command);
        Found.Name := NewName;
      except
        on E: ELfsUIProject do Problem := E.Message;
      end;
    urValue: if not RenameValue(LfsUIProject1.Values, Name, NewName) then exit;
    urFunction: Problem := CodeNameProblem(NewName);
  end;
  if Problem <> '' then
    begin
      Ask(Problem, mtWarning, [mbOK]);
      exit;
    end;
  if Kind <> urFunction then
    begin
      Places := RenameUses(Kind, Name, NewName);
      ScreensChanged;
    end
  else
    begin
      Places := Editor.RenameName(NewName);
      // The buttons call the script's functions, not the test's
      if TopLevel and not FTestShown then Inc(Places, RenameUses(Kind, Name, NewName));
    end;
  ScriptMessage(Format(RenamedText, [Name, NewName, Places]));
  FocusOn(Editor);
end;

// The script or the test compiled: what is wrong in the status bar ('The script compiles.' when nothing), its line
// marked and, with Show, gone to; the error, '' when it compiles
function TfrmMain.CheckText(Code: PCode; Show: boolean): string;
begin
  Result := Trim(LfsUIScriptCheck(Code.Edit.Text));
  if Result = '' then
    begin
      ScriptMessage(Format('The %s compiles.', [Code.Name]));
      if not Paused then Code.Edit.ErrorLine := 0;
      exit;
    end;
  ShowTextError(Result, Code, Show);
end;

// Whether the script or the test can run; if not, why is in the messages too (CheckText)
function TfrmMain.Compiles(Code: PCode; Show: boolean): boolean;
var
  Error: string;
begin
  Error := CheckText(Code, Show);
  Result := Error = '';
  if not Result then Log('Not run: ' + NotCompiled + ': %s', [Code.Name, Error], lkError);
end;

// An error found in the script or the test (Check's, Format's, one a test ended with) in the status bar, its line
// marked and, with Show, gone to (not while paused: the pause's line stays)
procedure TfrmMain.ShowTextError(const Text: string; Code: PCode; Show: boolean);
begin
  ScriptMessage(Text);
  if Paused then exit;
  if Show then ShowTest(Code = @FCodes[true]);
  Code.Edit.ErrorLine := MessageLine(Text);
  if Show then GotoCodeLine(Code, MessageLine(Text));
end;


// What Check looks at, as one text to compare: the script, the test, the values and the screens. Not the breakpoints and
// watches, nor which screen is edited
function TfrmMain.CheckedContent: string;
var
  i: Integer;
begin
  Result := LfsUIProject1.Script.Text + #0 + LfsUIProject1.Test.Text + #0 + LfsUIProject1.Values.Text;
  for i := 0 to LfsUIProject1.Screens.Count - 1 do
    with LfsUIProject1.Screens[i] do
      Result := Result + Format(#0'%s'#0'%s'#0'%d %d'#0, [Name, Command, Ord(Kind), Ord(AutoShow)]) + Source.Xml;
end;

// The whole project as it is now, saved or not. The script and the test compiled, the one shown first: a syntax error's
// line is shown, else what is shown stays, the designer too. Then what the linter finds in the messages, errors in red,
// and the total. The messages of a run stay
procedure TfrmMain.actCheckExecute(Sender: TObject);
var
  i, First: Integer;
  Finding: TLfsUIFinding;
begin
  if not LfsInSim1.Active then ClearMessages;
  if (CheckText(Shown) = '') and (FCodes[not FTestShown].Text.Count > 0) and
    (CheckText(@FCodes[not FTestShown]) = '') then ScriptMessage('The script and the test compile.');
  First := FFindings.Count;
  Screen.Cursor := crHourGlass;
  try
    Lint(FFindings);
  finally
    Screen.Cursor := crDefault;
  end;
  FChecked := CheckedContent;
  for i := First to FFindings.Count - 1 do
    begin
      Finding := FFindings[i] as TLfsUIFinding;
      if Finding.IsError then LogText(Finding.Text, lkError, i + 1)
      else LogText('Warning: ' + Finding.Text, lkPlain, i + 1);
    end;
  if FFindings.Count = First then
    LogText('No errors and no warnings in the project', lkPassed)
  else
    LogText(FProblems + '. A double click on one goes to it');
end;

// What the linter finds in the project as it is now added to Findings: its lines marked in the editors, the counts for
// the status bar
procedure TfrmMain.Lint(Findings: TObjectList);
var
  i, First, Errors: Integer;
begin
  First := Findings.Count;
  LfsUILintProject(LfsUIProject1.AsXML, Findings);
  ClearMarks;
  FMarked := CheckedContent;
  Errors := 0;
  for i := First to Findings.Count - 1 do
    with Findings[i] as TLfsUIFinding do
      begin
        if IsError then Inc(Errors);
        if InCode then FCodes[InTest].Edit.AddProblem(Line, IsError, Text);
      end;
  if Findings.Count > First then FProblems := Format(ProblemCounts, [Errors, Findings.Count - First - Errors]);
  UpdateStatus;
end;

procedure TfrmMain.ClearMarks;
var
  Test: boolean;
begin
  FMarked := '';
  FProblems := '';
  for Test := false to true do
    FCodes[Test].Edit.ClearProblems;
  UpdateStatus;
end;

procedure TfrmMain.SetAutoCheck(Value: boolean);
begin
  FAutoCheck := Value;
  FCheckTimer.Enabled := Value;
  if not Value then ClearMarks;
end;

// No change for a moment: the linter looks, when the project is another than it marked last. Not in a test, which may
// have put its settings into the script, nor while the mouse drags in the designer: a moment later. Without the linter
// nothing is marked; Check tells why
procedure TfrmMain.CheckTimer(Sender: TObject);
var
  Findings: TObjectList;
begin
  if LfsUIProjectTest1.Running or DesignerShown and frmDesigner.LfsUIDesigner1.Dragging then exit;
  FCheckTimer.Enabled := false;
  if not ProjectOpen or (CheckedContent = FMarked) then exit;
  Findings := TObjectList.Create;
  try
    try
      Lint(Findings);
    except
      on Exception do ClearMarks;
    end;
  finally
    Findings.Free;
  end;
end;

// The line of the script or the test, or the screen in the designer with its element selected (without one its
// settings are in the inspector). What was renamed or removed since is not gone to
procedure TfrmMain.GotoFinding(Finding: TLfsUIFinding);
var
  Found: TLfsUIScreen;
  Element: TLfsUIElement;
begin
  if Finding.InCode then
    begin
      GotoCodeLine(@FCodes[Finding.InTest], Finding.Line);
      exit;
    end;
  Found := LfsUIProject1.Screens.Find(Finding.Screen);
  if Found = nil then exit;
  ShowDesigner(true);
  SelectScreen(Found);
  Element := Found.Source.Find(Finding.Element);
  if Assigned(Element) then Found.Source.Select(Element) else Found.Source.ClearSelection;
end;

{ A button's function }

// Not the events, nor a function with the name of one the script can call: no button is meant to call those
procedure TfrmMain.GetHandlers(const Suffix: string; Items: TStrings);
var
  Functions: TStringList;
  Pass: boolean;
  i: Integer;
begin
  Functions := TStringList.Create;
  try
    edCode.GetDeclarations(Functions, true);
    for Pass := true downto false do
      for i := 0 to Functions.Count - 1 do
        if ((Copy(Functions[i], Length(Functions[i]) - Length(Suffix) + 1, MaxInt) = Suffix) = Pass) and
          (edCode.SignatureIndex(Functions[i]) < 0) then Items.Add(Functions[i]);
  finally
    Functions.Free;
  end;
end;

// A name declared as another thing (a const) is gone to too: a function of that name beside it would not compile
procedure TfrmMain.OpenHandler(var Name: string; const Params: string; IsNew: boolean);
var
  Names: TStringList;
  Base: string;
  n: Integer;
begin
  if not edCode.Available or not IsValidIdent(Name) then exit;
  Names := TStringList.Create;
  try
    Names.CaseSensitive := true;
    edCode.GetDeclarations(Names);
    Base := Name;
    n := 1;
    while IsNew and (Names.IndexOf(Name) >= 0) do
      begin
        Inc(n);
        Name := Base + IntToStr(n);
      end;
    n := Names.IndexOf(Name);
    if n >= 0 then
      begin
        GotoCodeLine(@FCodes[false], Integer(Names.Objects[n]));
        exit;
      end;
  finally
    Names.Free;
  end;
  if LfsUIProject1.ReadOnly then exit;
  AddToScript('function ' + Name + '(' + Params + ') {'#13#10 + Indent + #13#10'}'#13#10);
end;

// A level of indent as the editors write it
function TfrmMain.Indent: string;
begin
  if edCode.UseTabs then Result := #9 else Result := StringOfChar(' ', edCode.TabWidth);
end;

// Code, a function, put at the script's end, the caret on its first line inside (which is an empty one, indented)
procedure TfrmMain.AddToScript(const Code: string);
const
  NL = #13#10;
var
  Text: string;
begin
  // An empty line ahead, whether the text ends with its last line's end or not
  Text := edCode.Text;
  if (Text <> '') and (Text[Length(Text)] <> #10) then Text := NL + NL else Text := NL;
  edCode.AppendText(Text + Code);
  // The lines below the function's first one
  GotoCodeLine(@FCodes[false], edCode.LineCount - LfsLineBreaks(Copy(Code, Pos('{' + NL, Code) + 3, MaxInt)));
  edCode.SelStart := edCode.SelStart + Length(Indent);
end;

{ Insert event }

// The events the script does not have yet, one of them put at its end
procedure TfrmMain.actInsertEventExecute(Sender: TObject);
var
  Names, There: TStringList;
  Name: string;
  i: Integer;
begin
  Names := TStringList.Create;
  There := TStringList.Create;
  try
    There.CaseSensitive := true;
    LfsUIScriptEvents(Names);
    edCode.GetDeclarations(There);
    for i := Names.Count - 1 downto 0 do
      if There.IndexOf(Names[i]) >= 0 then Names.Delete(i);
    if Names.Count = 0 then
      ScriptMessage('The script has every event')
    else if ChooseEvent(Names, edCode.Help, Name) then
      AddToScript(LfsUIEventCode(Name, Indent));
  finally
    There.Free;
    Names.Free;
  end;
end;

// The script loaded again in the run (on while running in LFS, after a change), the AutoShow
// screens shown again. One that does not compile leaves the script that runs
procedure TfrmMain.actApplyExecute(Sender: TObject);
begin
  if Compiles(@FCodes[false]) then LfsUIProjectRunner1.Reload;
end;

{ Breakpoints }

// Code's text and breakpoints from the project into its editor, without a word back
procedure TfrmMain.LoadCode(Code: PCode);
begin
  FLoading := true;
  try
    Code.Edit.Text := Code.Text.Text;
    // Breakpoints are Scintilla's markers: the editor's window made first (without a window the editor only keeps
    // the text)
    Code.Edit.HandleNeeded;
  finally
    FLoading := false;
  end;
  LoadBreakpoints(Code);
end;

// The breakpoints of the project's marks into the editor, the list and the debugger
procedure TfrmMain.LoadBreakpoints(Code: PCode);
var
  i: Integer;
begin
  FLoading := true;
  try
    Code.Edit.ClearBreakpoints;
    for i := 0 to Code.Marks.BreakpointCount - 1 do
      with Code.Marks.Breakpoints[i] do
        Code.Edit.SetBreakpoint(Line, Enabled, Condition);
  finally
    FLoading := false;
  end;
  KeepBreakpoints(Code);
  SendBreakpoints(Code);
end;

// The breakpoints of the editor as they are now (they move with the text) into the project's marks, and the list when
// it shows them
procedure TfrmMain.KeepBreakpoints(Code: PCode);
var
  Lines: TList;
  i, Line: Integer;
begin
  // An editor without Scintilla has none: the project keeps its own
  if not Code.Edit.Available then exit;
  Lines := TList.Create;
  try
    Code.Edit.GetBreakpoints(Lines);
    Code.Marks.ClearBreakpoints;
    for i := 0 to Lines.Count - 1 do
      begin
        Line := Integer(Lines[i]);
        Code.Marks.AddBreakpoint(Line, Code.Edit.BreakpointEnabled(Line), Code.Edit.BreakpointCondition[Line]);
      end;
  finally
    Lines.Free;
  end;
  if Code = Shown then ShowBreakpoints;
end;

// The breakpoints that are on, with their conditions, to the debugger
procedure TfrmMain.SendBreakpoints(Code: PCode);
var
  Lines: array of Integer;
  Conditions: array of string;
  i, n: Integer;
begin
  n := 0;
  for i := 0 to Code.Marks.BreakpointCount - 1 do
    if Code.Marks.Breakpoints[i].Enabled then
      begin
        SetLength(Lines, n + 1);
        SetLength(Conditions, n + 1);
        Lines[n] := Code.Marks.Breakpoints[i].Line;
        Conditions[n] := Code.Marks.Breakpoints[i].Condition;
        Inc(n);
      end;
  Code.Debugger.SetBreakpoints(Lines, Conditions);
end;

// A breakpoint set or removed, on or off, its condition changed: the project changed
procedure TfrmMain.edScriptBreakpointsChange(Sender: TObject);
begin
  if FLoading then exit;
  // A click in the margin sets one all the same
  if LfsUIProject1.ReadOnly then
    begin
      LoadBreakpoints(CodeOf(Sender));
      exit;
    end;
  KeepBreakpoints(CodeOf(Sender));
  SendBreakpoints(CodeOf(Sender));
  SetChanged;
end;

// The breakpoints of the editor shown: a row a breakpoint, its box checked when it is on, its line, the line's code and
// its condition; the selected line kept selected
procedure TfrmMain.ShowBreakpoints;
var
  i, SelectedLine: Integer;
  Item: TListItem;
begin
  SelectedLine := SelectedBreakpoint;
  FShowingBreakpoints := true;
  try
    CutRows(lvBreakpoints, Shown.Marks.BreakpointCount);
    for i := 0 to Shown.Marks.BreakpointCount - 1 do
      with Shown.Marks.Breakpoints[i] do
        begin
          Item := SetRow(lvBreakpoints, i, [IntToStr(Line), Trim(Editor.Lines[Line - 1]), Condition]);
          Item.Data := Pointer(Line);
          if Item.Checked <> Enabled then Item.Checked := Enabled;
          if (Line = SelectedLine) and not Item.Selected then Item.Selected := true;
        end;
  finally
    FShowingBreakpoints := false;
  end;
end;

// The selected breakpoint's line (0: none)
function TfrmMain.SelectedBreakpoint: Integer;
begin
  if Assigned(lvBreakpoints.Selected) then Result := Integer(lvBreakpoints.Selected.Data) else Result := 0;
end;

// A row's box clicked (or Space): its breakpoint on or off
procedure TfrmMain.lvBreakpointsChange(Sender: TObject; Item: TListItem; Change: TItemChange);
begin
  if FShowingBreakpoints or (Change <> ctState) or (Item.Data = nil) then exit;
  Editor.SetBreakpointEnabled(Integer(Item.Data), Item.Checked);
end;

// The list's keys: Enter goes to the line, F2 the condition, Del removes
procedure TfrmMain.lvBreakpointsKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if SelectedBreakpoint = 0 then exit;
  case Key of
    VK_RETURN: actGotoBreakpoint.Execute;
    VK_F2: actBreakpointCondition.Execute;
    VK_DELETE: actRemoveBreakpoint.Execute;
  else
    exit;
  end;
  Key := 0;
end;

// A click on a row: its line shown in the editor, the focus kept in the list
procedure TfrmMain.lvBreakpointsClick(Sender: TObject);
begin
  Editor.GotoLine(SelectedBreakpoint);
end;

// Enter: the editor at the row's line, with the focus
procedure TfrmMain.actGotoBreakpointExecute(Sender: TObject);
begin
  lvBreakpointsClick(nil);
  FocusOn(Editor);
end;

procedure TfrmMain.actBreakpointEnabledExecute(Sender: TObject);
begin
  Editor.SetBreakpointEnabled(SelectedBreakpoint, not Editor.BreakpointEnabled(SelectedBreakpoint));
end;

// F2 or a double click: the condition, an expression in the function stopped in ('': none, the breakpoint always
// stops)
procedure TfrmMain.actBreakpointConditionExecute(Sender: TObject);
var
  Line: Integer;
  Condition: string;
begin
  Line := SelectedBreakpoint;
  if Line = 0 then exit;
  Condition := Editor.BreakpointCondition[Line];
  if LfsInputText(Format('Breakpoint condition (line %d)', [Line]), Condition) then
    Editor.BreakpointCondition[Line] := Condition;
end;

procedure TfrmMain.actRemoveBreakpointExecute(Sender: TObject);
begin
  Editor.ToggleBreakpoint(SelectedBreakpoint);
end;

procedure TfrmMain.actRemoveAllBreakpointsExecute(Sender: TObject);
begin
  Editor.ClearBreakpoints;
end;

// F5: a breakpoint on the caret's line, or none
procedure TfrmMain.actToggleBreakpointExecute(Sender: TObject);
begin
  Editor.ToggleBreakpoint(Editor.CaretLine);
end;

{ The debugger }

// Paused, the script or the test, whose editor is the one shown (MayShow has no other while it runs): the window up,
// the line marked (an error's too) and named in the caption, the panes of the frame stopped in
procedure TfrmMain.DebuggerPause(Sender: TObject; Reason: TLfsJsPauseReason; Line: Integer; const Text: string);
begin
  if IsIconic(Application.Handle) then Application.Restore;
  SetForegroundWindow(Handle);
  ShowDesigner(false);
  Editor.ExecLine := Line;
  if Reason = prError then Editor.ErrorLine := Line else Editor.ErrorLine := 0;
  FPausedAt := Format('paused at line %d (%s)', [Line, LfsJsPauseReasons[Reason]]);
  UpdateCaption;
  ShowStack;
  ShowFrame(0);
end;

function TfrmMain.Paused: boolean;
begin
  Result := Shown.Debugger.Paused;
end;

function TfrmMain.GetPauseOnErrors: boolean;
begin
  Result := FCodes[false].Debugger.PauseOnErrors;
end;

procedure TfrmMain.SetPauseOnErrors(Value: boolean);
var
  Test: boolean;
begin
  for Test := false to true do
    FCodes[Test].Debugger.PauseOnErrors := Value;
end;

// Step over (F8), Step into (F7), Step out (Shift+F8): Delphi's keys, as Continue's (F9, actRun) and Stop's (Ctrl+F2)
procedure TfrmMain.actDebugExecute(Sender: TObject);
begin
  if Sender = actStepOver then Shown.Debugger.Resume(jcStepOver)
  else if Sender = actStepInto then Shown.Debugger.Resume(jcStepInto)
  else if Sender = actStepOut then Shown.Debugger.Resume(jcStepOut);
end;

procedure TfrmMain.actPauseExecute(Sender: TObject);
begin
  Shown.Debugger.RequestPause;
  ScriptMessage(Format('The %s stops at its next line', [Shown.Name]));
end;

// The call stack: the function and line of each frame ('(main)' for the script's own code, '(host)' for a function of
// the program, which has no line)
procedure TfrmMain.ShowStack;
var
  i, Line: Integer;
  Name: string;
begin
  lstStack.Clear;
  if not Paused then exit;
  with Shown.Debugger.Engine do
    for i := 0 to FrameCount - 1 do
      begin
        Name := FrameName(i);
        Line := FrameLine(i);
        if Line = 0 then
          lstStack.Items.Add(Trim(Name + ' (host)'))
        else
          begin
            if Name = '' then Name := '(main)';
            lstStack.Items.Add(Format('%s (line %d)', [Name, Line]));
          end;
      end;
end;

// The panes for Frame: its line in view, its variables, the watches evaluated in it
procedure TfrmMain.ShowFrame(Frame: Integer);
begin
  FFrame := Frame;
  if Frame < lstStack.Items.Count then lstStack.ItemIndex := Frame;
  Editor.GotoLine(Shown.Debugger.Engine.FrameLine(Frame));
  ShowVariables;
  ShowWatches;
end;

procedure TfrmMain.lstStackClick(Sender: TObject);
begin
  if Paused and (lstStack.ItemIndex >= 0) then ShowFrame(lstStack.ItemIndex);
end;

// The frame's arguments, locals and closures, then the script's globals
procedure TfrmMain.ShowVariables;
var
  Items: TStringList;
  Count: Integer;

  procedure AddAll;
  var
    i: Integer;
  begin
    for i := 0 to Items.Count - 1 do
      SetRow(lvVariables, Count + i, [Items.Names[i], Items.ValueFromIndex[i],
        Scopes[TLfsJsVariableKind(Items.Objects[i])]]);
    Inc(Count, Items.Count);
  end;

begin
  Count := 0;
  lvVariables.Items.BeginUpdate;
  Items := TStringList.Create;
  try
    if Paused then
      begin
        Shown.Debugger.Engine.GetVariables(FFrame, Items);
        AddAll;
        Shown.Debugger.Engine.GetGlobals(Items);
        AddAll;
      end;
    CutRows(lvVariables, Count);
  finally
    Items.Free;
    lvVariables.Items.EndUpdate;
  end;
end;

// Expression in the frame shown; false with the error (or why not) in Value
function TfrmMain.Evaluate(const Expression: string; out Value: string): boolean;
begin
  Result := false;
  if not Paused then
    Value := Format('(the %s is not paused)', [Shown.Name])
  else
    Result := Shown.Debugger.Engine.Evaluate(FFrame, Expression, Value);
end;

{ Watches }

// The watches of the editor shown, each with its value, or why it has none
procedure TfrmMain.ShowWatches;
var
  i: Integer;
  Value: string;
begin
  CutRows(lvWatches, Shown.Marks.Watches.Count);
  for i := 0 to Shown.Marks.Watches.Count - 1 do
    begin
      Evaluate(Shown.Marks.Watches[i], Value);
      SetRow(lvWatches, i, [Shown.Marks.Watches[i], Value]);
    end;
end;

procedure TfrmMain.WatchesChanged;
begin
  ShowWatches;
  SetChanged;
end;

// Ins: a watch of an expression asked for (none for an empty one), selected
procedure TfrmMain.actAddWatchExecute(Sender: TObject);
var
  Expression: string;
begin
  Expression := '';
  if not LfsInputText('Add watch', Expression) or (Trim(Expression) = '') then exit;
  Shown.Marks.Watches.Add(Trim(Expression));
  WatchesChanged;
  lvWatches.Items[lvWatches.Items.Count - 1].Selected := true;
end;

// Enter or a double click: the selected watch's expression changed (emptied: removed)
procedure TfrmMain.actEditWatchExecute(Sender: TObject);
var
  Expression: string;
begin
  if lvWatches.Selected = nil then exit;
  Expression := lvWatches.Selected.Caption;
  if not LfsInputText('Edit watch', Expression) then exit;
  if Trim(Expression) = '' then
    actRemoveWatch.Execute
  else
    begin
      Shown.Marks.Watches[lvWatches.Selected.Index] := Trim(Expression);
      WatchesChanged;
    end;
end;

// The list's keys: Ins adds, Enter and F2 edit, Del removes
procedure TfrmMain.lvWatchesKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  case Key of
    VK_INSERT: actAddWatch.Execute;
    VK_RETURN, VK_F2: if actEditWatch.Enabled then actEditWatch.Execute;
    VK_DELETE: if actRemoveWatch.Enabled then actRemoveWatch.Execute;
  else
    exit;
  end;
  Key := 0;
end;

procedure TfrmMain.actRemoveWatchExecute(Sender: TObject);
begin
  Shown.Marks.Watches.Delete(lvWatches.Selected.Index);
  WatchesChanged;
end;

procedure TfrmMain.actRemoveAllWatchesExecute(Sender: TObject);
begin
  Shown.Marks.Watches.Clear;
  WatchesChanged;
end;

{ Settings }

procedure TfrmMain.LoadSettings;
var
  Ini: TIniFile;
  Options: TLfsJsFormatOptions;
begin
  Ini := SettingsFile;
  try
    ReadPlacement(Ini, Self);
    FLettersFolder := Ini.ReadString(Name, 'LettersFolder', '');
    FReopen := Ini.ReadString(Name, 'Project', '');
    pnlDebug.Width := Ini.ReadInteger(Name, 'DebugWidth', pnlDebug.Width);
    lstStack.Height := Ini.ReadInteger(Name, 'StackHeight', lstStack.Height);
    lvWatches.Height := Ini.ReadInteger(Name, 'WatchesHeight', lvWatches.Height);
    lvBreakpoints.Height := Ini.ReadInteger(Name, 'BreakpointsHeight', lvBreakpoints.Height);
    lbMessages.Height := Ini.ReadInteger(Name, 'MessagesHeight', lbMessages.Height);
    PauseOnErrors := Ini.ReadBool(Name, 'PauseOnErrors', false);
    AutoCheck := Ini.ReadBool(Name, 'AutoCheck', true);
    cbNavigator.SortByName := Ini.ReadBool(Name, 'NavigatorByName', false);
    ReadFont(Ini, Name, 'EditorFont', edCode.Font);
    edCode.CompletionChars := Ini.ReadInteger(Name, 'CompletionChars', edCode.CompletionChars);
    edCode.RightMargin := Ini.ReadInteger(Name, 'RightMargin', DefaultRightMargin);
    Options := LfsJsFormatDefaults;
    with Options do
      begin
        TabWidth := Ini.ReadInteger(FormatSection, 'TabWidth', TabWidth);
        UseTabs := Ini.ReadBool(FormatSection, 'UseTabs', UseTabs);
        Semi := Ini.ReadBool(FormatSection, 'Semi', Semi);
        SingleQuote := Ini.ReadBool(FormatSection, 'SingleQuote', SingleQuote);
        TrailingComma := Ini.ReadString(FormatSection, 'TrailingComma', TrailingComma);
        BracketSpacing := Ini.ReadBool(FormatSection, 'BracketSpacing', BracketSpacing);
        ArrowParens := Ini.ReadString(FormatSection, 'ArrowParens', ArrowParens);
        QuoteProps := Ini.ReadString(FormatSection, 'QuoteProps', QuoteProps);
      end;
    FormatOptions := Options;
    FOpenLast := Ini.ReadBool(Name, 'OpenLastProject', true);
    FUpdater.Daily := Ini.ReadBool(Name, 'CheckForUpdates', true);
    FUpdater.Day := Ini.ReadInteger(Name, 'UpdatesChecked', 0);
    FStartPage.Look := TStartPageLook(EnsureRange(Ini.ReadInteger(Name, 'StartPage', 0), 0, Ord(High(TStartPageLook))));
    FAssistant := Ini.ReadString(Name, 'Assistant', '');
    FAssistantCommand := Ini.ReadString(Name, 'AssistantCommand', '');
    // Which server; how it is reached is in insim.ini, or in the file of insim=<file>
    try
      LfsInSim1.UseConfigFile(LfsParamValue('insim'));
    except
      on E: Exception do FConfigError := E.Message;
    end;
    LfsInSim1.RestoreServer(Ini.ReadString(Name, LfsInSim1.KeptServerKey('Server'), ''));
    ReadList(Ini, 'MRU', 'File', FMRU);
    ReadList(Ini, 'Assistants', 'Session', FSessions);
    RecentCount := Ini.ReadInteger(Name, 'RecentProjects', DefaultRecentCount);
  finally
    Ini.Free;
  end;
end;

procedure TfrmMain.SaveSettings;
var
  Ini: TIniFile;
  i: Integer;
begin
  Ini := SettingsFile;
  try
    WritePlacement(Ini, Self);
    for i := 0 to Screen.FormCount - 1 do
      if Screen.Forms[i] is TfrmPart then TfrmPart(Screen.Forms[i]).SaveSettings(Ini);
    Ini.WriteString(Name, 'LettersFolder', FLettersFolder);
    Ini.WriteString(Name, 'Project', LfsUIProject1.FileName);
    Ini.WriteInteger(Name, 'DebugWidth', pnlDebug.Width);
    Ini.WriteInteger(Name, 'StackHeight', lstStack.Height);
    Ini.WriteInteger(Name, 'WatchesHeight', lvWatches.Height);
    Ini.WriteInteger(Name, 'BreakpointsHeight', lvBreakpoints.Height);
    Ini.WriteInteger(Name, 'MessagesHeight', lbMessages.Height);
    Ini.WriteBool(Name, 'PauseOnErrors', PauseOnErrors);
    Ini.WriteBool(Name, 'AutoCheck', FAutoCheck);
    Ini.WriteBool(Name, 'NavigatorByName', cbNavigator.SortByName);
    WriteFont(Ini, Name, 'EditorFont', edCode.Font);
    Ini.WriteInteger(Name, 'CompletionChars', edCode.CompletionChars);
    Ini.WriteInteger(Name, 'RightMargin', edCode.RightMargin);
    with FFormat do
      begin
        Ini.WriteInteger(FormatSection, 'TabWidth', TabWidth);
        Ini.WriteBool(FormatSection, 'UseTabs', UseTabs);
        Ini.WriteBool(FormatSection, 'Semi', Semi);
        Ini.WriteBool(FormatSection, 'SingleQuote', SingleQuote);
        Ini.WriteString(FormatSection, 'TrailingComma', TrailingComma);
        Ini.WriteBool(FormatSection, 'BracketSpacing', BracketSpacing);
        Ini.WriteString(FormatSection, 'ArrowParens', ArrowParens);
        Ini.WriteString(FormatSection, 'QuoteProps', QuoteProps);
      end;
    Ini.WriteBool(Name, 'OpenLastProject', FOpenLast);
    Ini.WriteBool(Name, 'CheckForUpdates', FUpdater.Daily);
    Ini.WriteInteger(Name, 'UpdatesChecked', FUpdater.Day);
    Ini.WriteInteger(Name, 'StartPage', Ord(FStartPage.Look));
    Ini.WriteString(Name, LfsInSim1.KeptServerKey('Server'), LfsInSim1.Server);
    Ini.WriteString(Name, 'Assistant', FAssistant);
    // In quotes: reading a value takes a pair around it away, which may be the command's own
    Ini.WriteString(Name, 'AssistantCommand', '"' + FAssistantCommand + '"');
    Ini.WriteInteger(Name, 'RecentProjects', FRecentCount);
    WriteList(Ini, 'MRU', 'File', FMRU);
    WriteList(Ini, 'Assistants', 'Session', FSessions);
  finally
    Ini.Free;
  end;
end;

{ Recent files }

procedure TfrmMain.AddToMRU(const FileName: string);
begin
  PutFirst(FMRU, FileName, FRecentCount);
  RecentCount := FRecentCount;
end;

// The recent files trimmed to Value (none below 0), the menu and the start page as they are then
procedure TfrmMain.SetFormatOptions(const Value: TLfsJsFormatOptions);
begin
  FFormat := Value;
  edCode.TabWidth := FFormat.TabWidth;
  edCode.UseTabs := FFormat.UseTabs;
  // Set last of the editor's settings (LoadSettings, Options): the test's editor takes them all from the script's
  edTest.Font := edCode.Font;
  edTest.CompletionChars := edCode.CompletionChars;
  edTest.RightMargin := edCode.RightMargin;
  edTest.TabWidth := edCode.TabWidth;
  edTest.UseTabs := edCode.UseTabs;
end;

procedure TfrmMain.SetRecentCount(Value: Integer);
begin
  FRecentCount := Max(0, Value);
  while FMRU.Count > FRecentCount do
    FMRU.Delete(FMRU.Count - 1);
  UpdateMRUMenu;
end;

procedure TfrmMain.RemoveFromMRU(const FileName: string);
var
  i: Integer;
begin
  i := FMRU.IndexOf(FileName);
  if i < 0 then exit;
  FMRU.Delete(i);
  UpdateMRUMenu;
end;

// The recent files in File > Reopen, on the arrow of the tool bar's Open and on the start page; the first two are off
// without any (actOpen's update)
procedure TfrmMain.UpdateMRUMenu;

  // Above Line, the separator before Clear recents (the items made before freed: Delete would only take them out of the
  // menu)
  procedure Fill(Menu, Line: TMenuItem);
  var
    i: Integer;
    Item: TMenuItem;
  begin
    while Menu.IndexOf(Line) > 0 do
      Menu.Items[0].Free;
    for i := 0 to FMRU.Count - 1 do
      begin
        Item := TMenuItem.Create(Self);
        Item.Caption := Format('&%d %s', [(i + 1) mod 10, MenuText(FMRU[i])]);
        Item.Tag := i;
        Item.OnClick := MRUClick;
        Menu.Insert(i, Item);
      end;
  end;

begin
  Fill(mnuRecent, N10);
  Fill(pmRecent.Items, N20);
  FStartPage.SetRecent(FMRU);
end;

// Opened after the questions of the project open
procedure TfrmMain.OpenByUser(const FileName: string);
begin
  if MayLeave then OpenFile(FileName);
end;

procedure TfrmMain.OpenRecent(Index: Integer);
begin
  if Index < FMRU.Count then OpenByUser(FMRU[Index]);
end;

procedure TfrmMain.MRUClick(Sender: TObject);
begin
  OpenRecent((Sender as TMenuItem).Tag);
end;

// The recent projects forgotten: the menu's and the start page's
procedure TfrmMain.actClearRecentExecute(Sender: TObject);
begin
  FMRU.Clear;
  UpdateMRUMenu;
end;

// The project is the user's, or becomes it: an assistant that has it, or makes a new one, is told so when they agree
function TfrmMain.TakeOver: boolean;
begin
  Result := (FHolder = nil) or (Ask('Take over from the AI assistant?'#13#10#13#10 +
    'It is told to change nothing until you tell it to go on.', mtConfirmation, [mbYes, mbCancel],
    ['&Take over', 'Cancel']) = mrYes);
  // It may have gone meanwhile
  if not Result or (FHolder = nil) then exit;
  FHolder.TakenOver := true;
  FHolder.Notice := UserTookOver;
  GiveToUser('You have taken over from the AI assistant');
end;

// The user goes to another project, or to none: what is not saved asked about, and an assistant taken over from
function TfrmMain.MayLeave: boolean;
begin
  Result := ConfirmSave and TakeOver;
end;

procedure TfrmMain.pnlTakeOverClick(Sender: TObject);
begin
  TakeOver;
end;

end.
