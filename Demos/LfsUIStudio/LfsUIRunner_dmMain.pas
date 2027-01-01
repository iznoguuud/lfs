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

unit LfsUIRunner_dmMain;

// What runs the projects made in LfsUI Studio with their scripts, shared by LfsUI Runner, a window, and LfsUI Runner
// Console, a console program: LfsUIProjectRunner1, one or several at once over one connection. The run's log goes
// to OnLine, else to the console, an error's line red, a passed test's total green: with the debug log every event of
// the run, without it the scripts' own lines and the program's; LFS's messages with either (LogConsole). The projects are
// the command line's, else in the window
// the group (.lfsgroup) opened or saved last for the server, in the console those of the last time.
//   LfsUIRunnerCon.exe [project [move=0,8]] ... [insim=file] [server=name] [admin=0|1] [debug=0|1] [ids=120-239]
//   LfsUIRunnerCon.exe /? (the help)
// Both can also run the tests of projects (RunTest: LfsUIProjectTester1 in LfsGameEmulator1), the console for
//   LfsUIRunnerCon.exe <project> ... test=1
// and for a tool, a script like a test in a file of its own, run on a project (<project>.<what>.js). The console checks
// projects without running them too (CheckProjects: LfsUILint):
//   LfsUIRunnerCon.exe <project> ... check=1
// LfsGameRecorder1 records each connection to LFS while RecordRuns is on (record=1, the key S, the window's Record) into
// the file of the day in .recordings\<server>, or in the folder
// chosen in the window's Options (RecordIn), every flush=1 minutes; LfsUI Player shows it. Those of the last days=3 are kept
// It runs for one of the servers server.ini names ([Server <name>]), each with its connection: the file beside the program,
// or that of insim=<file>.
// LfsUIRunnerCon.<name>.lfsgroup keeps the projects the console ran on each, written as it ends; the window writes a
// group only when it is told to (SaveGroup). The projects' data are apart for each server too; <program>.ini has the
// debug log, whether LFS's messages are logged, the window's Record and its group of each server.

interface

uses
  Windows, SysUtils, Classes, Contnrs, IniFiles, Math, InSim, LfsTypes, LfsGame, LfsRace, LfsUIProject,
  LfsUIProjectRunner, LfsGameEmulator, LfsUIProjectTester, LfsUILint, LfsClock,
  LfsUIRelease, LfsUIHub, LfsUIAlert, LfsWeb, LfsUIRecording, LfsGameRecorder, LfsUIConsole, LfsOutSim, LfsUI,
  LfsUISessions, LfsUILayout, LfsUISettings;

type
  TdmMain = class(TDataModule)
    LfsGame1: TLfsGame;
    LfsRace1: TLfsRace;
    LfsUIProject1: TLfsUIProject;
    LfsUIProjectGroup1: TLfsUIProjectGroup;
    LfsUIProjectRunner1: TLfsUIProjectRunner;
    LfsGameEmulator1: TLfsGameEmulator;
    LfsUIProjectTester1: TLfsUIProjectTester;
    LfsGameRecorder1: TLfsGameRecorder;
    procedure DataModuleDestroy(Sender: TObject);
    procedure LfsGame1Error(Sender: TObject; const ErrorMessage: String);
    procedure LfsGame1Connect(Sender: TObject; VER: IS_VER);
    procedure LfsUIProjectRunner1Log(Sender: TObject; const Text: string; Kind: TLfsLogKind);
    procedure LfsUIProjectRunner1ScriptLog(Sender: TObject; const Text: string; Kind: TLfsLogKind);
    procedure LfsUIProjectTester1Line(Sender: TObject; const Text: string; Kind: TLfsLogKind);
    procedure LfsGameRecorder1Log(Sender: TObject; const Text: string; Kind: TLfsLogKind);
  private
    FDebugLog: boolean;
    FRecordRuns: boolean;
    FKeepSettings: boolean; // at the end, for the next start: not after the help or a test
    FGroupFile: string;
    FGroupText: string; // the list as it was read or written last
    FKeepServer: boolean; // ... and the server: the window's, chosen in it
    FOnLine: TLfsLogEvent;
    FRelease: TLfsUIRelease; // nil when newer ones are not looked for, and in a window, which offers them itself
    FHub: TLfsUIHub; // nil when newer versions of the projects are not looked for
    FToldNewer: TStringList; // the lines that told of a newer one, each once
    FAlerts: TLfsUIAlerts; // nil before the first run: nobody is told of a test's errors
    FToldProblem: string; // why the last one was not sent, as the log has it
    FAway: boolean; // it was told that LFS is not there
    procedure LookAgain(Sender: TObject);
    procedure TellNewer(const Line: string);
    procedure TellRelease(Sender: TObject);
    procedure TellProjects(Sender: TObject);
    procedure NamedProjects(Lines: TStrings);
    function RunnerName: string;
    procedure ReadGroup(const FileName: string);
    procedure TakeGroup(const FileName: string);
    procedure KeepServer;
    procedure SetDebugLog(Value: boolean);
    function GetLogConsole: boolean;
    procedure SetLogConsole(Value: boolean);
    procedure SetRecordRuns(Value: boolean);
    function OwnGroup: string;
    function Example(const Name: string): TLfsUIProject;
    procedure AddExample(const Name: string; Off: boolean = false);
    function GetServerAdmin: boolean;
    procedure SetServerAdmin(Value: boolean);
    procedure RunLog(const Text: string; Kind: TLfsLogKind);
    procedure AlertAnswered(Sender: TObject);
    procedure TestLogLine(Sender: TObject; const Text: string; Kind: TLfsLogKind);
  public
    // A line of the log with its time, to OnLine, else to the console
    procedure AddLog(const Text: string; Kind: TLfsLogKind = lkPlain);
    // The projects of the command line (parameters without =, each with the move=0,8 behind it; a list of them,
    // .lfsgroup), else the server's group (GroupFileOf), into LfsUIProjectGroup1, with admin=0|1 ServerAdmin; the debug
    // log, LFS's messages and the recording from debug=0|1, console=0|1 and record=0|1 on the command line, else as
    // kept; the servers of
    // insim=<file>, else of server.ini; the server of server=<name>, else in a window without projects on the command line
    // the one chosen last, else the first; the button IDs of ids=120-239. False for a file, a server or IDs that are wrong, logged. The command line changes
    // nothing of what a window keeps
    function ReadSettings: boolean;
    // The projects of a group in the place of those in the list, '' for none (a new group); the list written to one.
    // A server has the one it had last at the next start; the command line's is not kept. SaveGroup: an exception for a
    // file that cannot be written
    procedure OpenGroup(const FileName: string);
    procedure SaveGroup(const FileName: string);
    // The group's file; '' for projects that are in none
    property GroupFile: string read FGroupFile;
    // Its name; '' for none, and for the file named after the server (OwnGroupFile)
    function GroupName: string;
    // The projects are those of a file
    function InGroup: boolean;
    // Example projects by their names into the list and the group's file, a new one for a server without a group: Names on,
    // SwitchedOff off, unless they are there already
    procedure AddExamples(const Names, SwitchedOff: array of string);
    // The list is another one than it was read or saved: projects, their order, on or off, their HUDs' place
    function GroupChanged: boolean;
    // The name of the server to the log
    procedure TellServer;
    // Another server of server.ini, with its own group; what was changed in the one before and not saved is lost. An
    // exception for one that is not there
    procedure ChooseServer(const Name: string);
    // The tests of the projects in the list run in the LFS Emulator, or TestFile, a script like one, on the project of
    // ProjectFile; the result to the log; the number of checks that failed, 1 when none ran
    function RunTest(const TestFile: string = ''; const ProjectFile: string = ''): Integer;
    // The static checks of the projects in the list, each a file or a mask: a line for each finding and each project
    // without an error, then the total; the number of errors
    function CheckProjects: Integer;

    // The projects read and connected; false when nothing runs (the help written, a test or the checks run), the exit
    // code set
    function Start: boolean;
    // What is newer is told in the log, now and each day the program runs: the projects of the list the LfsUI Hub has a
    // newer version of, for the console a release of LfsUI too. Not with updates=0, nor when it is switched off
    procedure LookForNewer;
    // The projects that are on run, as soon as there is an LFS
    procedure Connect;
    // The projects and their scripts read again, also while they run (the R key): the sessions keep their values and
    // are shown the AutoShow screens again
    procedure Reload;
    // The projects, each with its number and what it does, to the log (the L key)
    procedure ListProjects;
    // The project so far in the list (from 0) switched on or off (the keys 1 to 9)
    procedure Switch(Index: Integer);
    // A line typed at the console, as if it had been typed in LFS; why not to the log
    procedure TypeLine(const Text: WideString);
    // The project that looks after a server (AdminProject) is among the projects and on. Set, it is added when it is not
    // there; off, it stays in the list
    property ServerAdmin: boolean read GetServerAdmin write SetServerAdmin;
    // That project in the list, nil when it is not there
    function ServerAdminProject: TLfsUIProject;
    // Every event of the run logged, or only the script's lines and the program's (the D key), kept for the next
    // start; a change logged
    property DebugLog: boolean read FDebugLog write SetDebugLog;
    // What LFS writes on its screen logged, the chat too, with the debug log or without it (the C key), kept for the next
    // start; a change logged
    property LogConsole: boolean read GetLogConsole write SetLogConsole;
    // What is run is recorded, from now on and at each connection after, or no more (the S key); a window keeps it for
    // the next start; a change logged
    property RecordRuns: boolean read FRecordRuns write SetRecordRuns;
    // The recordings go into this folder, '' for the one beside the program, kept for all the programs (RecordingsFolder);
    // one that runs goes on in a file there
    procedure RecordIn(const Folder: string);
    // The log's lines, with their time; without it they go to the console (WriteLine)
    property OnLine: TLfsLogEvent read FOnLine write FOnLine;
  end;

var
  dmMain: TdmMain;

implementation

{$R *.dfm}

const
  AdminProject = 'admin';
  // In <program>.ini: the server chosen in the window (TLfsGame.KeptServerKey)
  ServerSection = 'Server';
  ServerKey = 'Name';
  KeptDays = 3; // of recordings, without days=

// At the choice already: a program that is ended from outside keeps it too
procedure TdmMain.KeepServer;
var
  Ini: TIniFile;
begin
  if not FKeepServer then exit;
  Ini := SettingsFile;
  try
    Ini.WriteString(ServerSection, LfsGame1.KeptServerKey(ServerKey), LfsGame1.Server);
  finally
    Ini.Free;
  end;
end;

procedure TdmMain.AddLog(const Text: string; Kind: TLfsLogKind);
var
  Line: string;
begin
  Line := FormatDateTime('hh:nn:ss  ', Now) + Text;
  if Assigned(FOnLine) then FOnLine(Self, Line, Kind) else WriteLine(LfsToWide(Line), Kind);
end;

// An example project's file, from the program's folder
function ExampleFile(const Name: string): string;
begin
  Result := LfsProjectsFolder + Name + LfsUIProjectExt;
end;

// The help screen: what the program does, its command line, the files it reads and how it ends
procedure WriteHelp;
var
  Exe, Ini, List: WideString;
begin
  Exe := ExtractFileName(ParamStr(0));
  Ini := ChangeFileExt(Exe, '.ini');
  List := ChangeFileExt(Exe, '.<server>' + LfsUIProjectListExt);
  WriteLine('LfsUI Runner Console: runs projects made in LfsUI Studio (.lfsproj) with their scripts next to Live for Speed.');
  WriteLine('');
  WriteLine('Usage: ' + Exe + ' [project [move=0,8]] ... [insim=file] [server=name] [admin=0|1] [debug=0|1] [ids=120-239]');
  WriteLine('           [console=0|1] [record=1] [flush=1] [days=3] [updates=0]');
  WriteLine('       ' + Exe + ' <group>.lfsgroup [insim=file] [server=name] [admin=0|1] [debug=0|1]');
  WriteLine('       ' + Exe + ' <project> ... test=1 [debug=1]');
  WriteLine('       ' + Exe + ' <project or mask> ... check=1');
  WriteLine('       ' + Exe + ' <tool>.js [project=...] [debug=1]');

  WriteLine('       ' + Exe + ' /?');
  WriteLine('');
  WriteLine('  project   the projects to run; without one, those run last (' + List + ')');
  WriteLine('            Several run at once, over one connection to LFS: their buttons do not overwrite each other');
  WriteLine('  .lfsgroup a group of projects to run at once, saved in LfsUI Runner or by hand: a line for each, with');
  WriteLine('            its path from the file''s folder (tow.lfsproj move=0,8); run=0 behind one: off; # begins a comment');
  WriteLine('  insim=    another file than the server.ini beside the program, for the servers and their connections:');
  WriteLine('            "insim=C:\My servers\server.ini" for one with a space');
  WriteLine('  server=   the server of this name, a section [Server name] in server.ini, else the first one there: its');
  WriteLine('            connection, its own projects run last, its own data. One program for each server;');
  WriteLine('            "server=My server" for a name with a space');
  WriteLine('  admin=1   look after the server too: votes, idle drivers, the chat, tracks in turn, /i admin in LFS');
  WriteLine('            (' + ExampleFile(AdminProject) + ', which needs host mode); admin=0: no longer');
  WriteLine('  debug=1   log every event of the run: sessions, screens, clicks, commands (the default)');
  WriteLine('  debug=0   log only the script''s own lines and the program''s');
  WriteLine('  console=0 leave out what LFS writes on its screen, the chat too; console=1 logs it (the default)');
  WriteLine('  ids=0-119 the button IDs to use, for several runners at once: ids=0-119 for one, ids=120-239 for');
  WriteLine('            another. Without it their projects overwrite each other''s buttons');
  WriteLine('  move=0,8  the HUDs of the project before it so far to the right and down, as another one lies there');
  WriteLine('            (the designer''s units, a line of a HUD is 4 high; below 0: to the left, up)');
  WriteLine('  record=1  record what happens in LFS and what the projects do, from the start on; without it nothing is, until');
  WriteLine('            the key S. There is a file for each day, ' + LfsUIRecordingsFolder + '<server>\2026-12-28.lfsrec; LfsUI Player');
  WriteLine('            (LfsUIPlayer.exe) shows it. The chat and the players'' names are in it, the admin password and IP');
  WriteLine('            addresses are not. Another folder: Recordings=D:\Recordings in [LfsUI] of lfsui.ini beside the program');
  WriteLine('  flush=1   minutes between two writes of the recording: it collects in memory and is added to the file every');
  WriteLine('            minute and at its end. A program that is closed by force loses what was not written yet');
  WriteLine('  days=3    keep the recordings of the last 3 days that have one for this server, which is so without it too, and');
  WriteLine('            delete those before; days=0 keeps all. A file you gave another name is never deleted');
  WriteLine('  updates=0 do not look for newer versions of LfsUI and of the projects, which the log tells: at the start, then');
  WriteLine('         once a day');
  WriteLine('  test=1    run the projects'' tests, one after the other, in the LFS Emulator: PASS or FAIL for each check,');
  WriteLine('            the exit code how many failed; debug=1 shows the run''s log too');
  WriteLine('  check=1   check the projects (*.lfsproj: all of a folder) without running them: their XML, button IDs,');
  WriteLine('            what buttons and texts name, their script. The exit code is how many errors there are');
  WriteLine('  tool.js   run this script, written like a test, on the project of its name (mine.report.js: on');
  WriteLine('            mine.lfsproj) or on the one of project=');

  WriteLine('  other name=value parameters are the test''s or the tool''s own');
  WriteLine('  /?        this help (also -?, -h, --help)');
  WriteLine('');
  WriteLine('Keys while it runs:');
  WriteLine('  R         reload the project and its script, each of several (after saving them in LfsUI Studio)');
  WriteLine('  L         list the projects, each with its number and what it does');
  WriteLine('  1 to 9    switch the project of this number on or off; the others go on');
  WriteLine('  D         switch the debug log on or off');
  WriteLine('  C         log what LFS writes on its screen, the chat too, or not');
  WriteLine('  S         start or stop the recording');
  WriteLine('  /, !, T   type a line as in LFS, Enter sends it: /i rules (a command of a project), /restart (one of');
  WriteLine('            LFS), or with T a line of the chat. On a server you type as the host. What is answered comes');
  WriteLine('            in the log. Esc leaves the line, Up and Down bring those typed before');
  WriteLine('  Q         quit (as Ctrl+C): disconnect and end');
  WriteLine('');
  WriteLine('It connects at once to the LFS on this computer, on the InSim port LFS opened (/insim=29999 in LFS),');
  WriteLine('unless server.ini beside the program says otherwise. Without an LFS, or when it is gone, it tries again until');
  WriteLine('it is there. In LFS /i run lists the projects, /i run tow, /i run tow off and /i run tow reload switch one');
  WriteLine('(on a server: the host and admins), /i run settings opens a menu with the settings of all of them, /i run');
  WriteLine('move moves with the mouse what they draw over LFS. With');
  WriteLine('Host=True in server.ini every player of the server this LFS hosts sees the projects'' screens, not only');
  WriteLine('this computer''s. With WatchOnly=True nothing the projects do reaches LFS: the log has it as Not sent.');
  WriteLine('The log goes to the console, errors in red, a passed test''s total in green; sent to a file (> run.log)');
  WriteLine('it is written in UTF-8.');
  WriteLine(List + ' keeps the projects run last on a server, ' + Ini);
  WriteLine('what the log has. A project''s settings, changed in LfsUI Runner, in LFS or by hand, are in settings.ini in');
  WriteLine('<project>.data\<server> beside it:');
  WriteLine('a line NAME=value for each constant its script marks with "// setting:" or "// secret:".');
end;

procedure TdmMain.NamedProjects(Lines: TStrings);
var
  i: Integer;
begin
  for i := 1 to ParamCount do
    if (Pos('=', ParamStr(i)) = 0) and (ParamStr(i) <> '') then
      Lines.Add(ParamStr(i))
    else if (Lines.Count > 0) and LfsIsParam(ParamStr(i), 'move') then
      Lines[Lines.Count - 1] := Lines[Lines.Count - 1] + ' ' + ParamStr(i);
end;

function TdmMain.RunnerName: string;
begin
  Result := LfsFileTitle(ParamStr(0));
end;

// '': none, an empty list
procedure TdmMain.ReadGroup(const FileName: string);
begin
  LfsUIProjectGroup1.Clear;
  if FileName <> '' then LfsUIProjectGroup1.AddList(FileName);
  FGroupFile := FileName;
  FGroupText := LfsUIProjectGroup1.ListText;
  TellProjects(nil);
end;

procedure TdmMain.TakeGroup(const FileName: string);
begin
  if SameText(FileName, FGroupFile) then exit;
  FGroupFile := FileName;
  KeepGroupFile(RunnerName, LfsGame1.DataName, FileName);
end;

procedure TdmMain.OpenGroup(const FileName: string);
begin
  AddLog(iif(FileName = '', 'New group', 'Group: ' + FileName));
  TakeGroup(FileName);
  ReadGroup(FileName);
end;

procedure TdmMain.SaveGroup(const FileName: string);
begin
  LfsUIProjectGroup1.SaveList(FileName);
  AddLog('Group saved: ' + FileName);
  FGroupText := LfsUIProjectGroup1.ListText;
  TakeGroup(FileName);
end;

// The file named after the server
function TdmMain.OwnGroup: string;
begin
  Result := OwnGroupFile(RunnerName, LfsGame1.DataName);
end;

function TdmMain.GroupName: string;
begin
  Result := '';
  if not SameText(FGroupFile, OwnGroup) then Result := LfsFileTitle(FGroupFile);
end;

function TdmMain.InGroup: boolean;
begin
  Result := (FGroupFile <> '') and FileExists(FGroupFile);
end;

// An example project in the list, nil when it is not there
function TdmMain.Example(const Name: string): TLfsUIProject;
begin
  Result := LfsUIProjectGroup1.Find(ExpandFileName(LfsProgramFile(ExampleFile(Name))));
end;

// Off: only a new one is
procedure TdmMain.AddExample(const Name: string; Off: boolean);
var
  Project: TLfsUIProject;
begin
  Project := Example(Name);
  if Project = nil then
    LfsUIProjectGroup1.AddLine(ExampleFile(Name)).Enabled := not Off
  else if not Off then
    Project.Enabled := true;
end;

procedure TdmMain.AddExamples(const Names, SwitchedOff: array of string);
var
  i: Integer;
begin
  for i := 0 to High(Names) do
    AddExample(Names[i]);
  for i := 0 to High(SwitchedOff) do
    AddExample(SwitchedOff[i], true);
  SaveGroup(iif(FGroupFile = '', OwnGroup, FGroupFile));
end;

function TdmMain.GroupChanged: boolean;
begin
  Result := LfsUIProjectGroup1.ListText <> FGroupText;
end;

procedure TdmMain.TellServer;
begin
  AddLog('Server: ' + LfsGame1.Server);
end;

// What was not to be kept, as the command line named it or was wrong, is over with the choice
procedure TdmMain.ChooseServer(const Name: string);
begin
  LfsUIProjectRunner1.Disconnect;
  LfsGame1.Server := Name;
  TellServer;
  FKeepSettings := true;
  FKeepServer := true;
  ReadGroup(GroupFileOf(RunnerName, LfsGame1.DataName));
  LfsGame1.ReadConfigFile;
  KeepServer;
end;

function TdmMain.ReadSettings: boolean;
var
  Ini: TIniFile;
  Lines: TStringList;
  Server: string;
  i: Integer;

  // Name=0|1 of the command line, else Key as kept, else First
  function KeptSwitch(const Name, Key: string; First: boolean): boolean;
  begin
    if LfsParamValue(Name) = '' then Result := Ini.ReadBool('Log', Key, First) else Result := LfsParamValue(Name) = '1';
  end;

begin
  Result := true;
  LfsGameRecorder1.Folder := RecordingsFolder;
  LfsGameRecorder1.Made := 'LfsUI ' + OwnVersion;
  // What is no number keeps all: never less than somebody meant
  LfsGameRecorder1.KeepDays := iif(LfsParamValue('days') = '', KeptDays, Max(StrToIntDef(LfsParamValue('days'), 0), 0));
  LfsGameRecorder1.FlushMinutes := Max(StrToIntDef(LfsParamValue('flush'), LfsUIFlushMinutes), 1);
  Server := LfsParamValue('server');
  Lines := TStringList.Create;
  try
    NamedProjects(Lines);
    FKeepServer := not IsConsole and (Server = '') and (Lines.Count = 0);
    Ini := SettingsFile;
    try
      FDebugLog := KeptSwitch('debug', 'Debug', true);
      LfsUIProjectRunner1.LogMessages := KeptSwitch('console', 'Console', true);
      FRecordRuns := KeptSwitch('record', 'Record', false);
      try
        LfsGame1.UseConfigFile(LfsParamValue('insim'));
        if FKeepServer then Server := Ini.ReadString(ServerSection, LfsGame1.KeptServerKey(ServerKey), '');
        if LfsParamValue('server') = '' then LfsGame1.RestoreServer(Server) else LfsGame1.Server := Server;
      except
        on E: Exception do
          begin
            // Never another server than the one named
            AddLog(E.Message, lkError);
            Result := false;
            exit;
          end;
      end;
    finally
      Ini.Free;
    end;
    FKeepSettings := true;
    if Lines.Count = 0 then
      ReadGroup(GroupFileOf(RunnerName, LfsGame1.DataName))
    else if (Lines.Count = 1) and TLfsUIProjectGroup.IsList(Lines[0]) then
      ReadGroup(ExpandFileName(Lines[0]))
    else
      for i := 0 to Lines.Count - 1 do
        if TLfsUIProjectGroup.IsList(Lines[i]) then
          LfsUIProjectGroup1.AddList(Lines[i])
        else
          LfsUIProjectGroup1.AddLine(Lines[i], IncludeTrailingPathDelimiter(GetCurrentDir));
  finally
    Lines.Free;
  end;
  if LfsParamValue('admin') <> '' then ServerAdmin := LfsParamValue('admin') = '1';
  // Projects the command line names, in no group: nothing was changed yet
  if FGroupFile = '' then FGroupText := LfsUIProjectGroup1.ListText;
  try
    LfsGame1.ButtonIDs := LfsParamValue('ids');
  except
    on E: Exception do
      begin
        AddLog(E.Message, lkError);
        Result := false;
      end;
  end;
end;

function TdmMain.RunTest(const TestFile, ProjectFile: string): Integer;
var
  Test: TLfsUITestFile;
begin
  Result := 1;
  Test := TLfsUITestFile.CreateFor(TestFile, LfsUIProject1);
  try
    try
      if TestFile = '' then
        LfsUIProjectTester1.Testable := LfsUIProjectGroup1
      else
        begin
          if not FileExists(ProjectFile) then raise Exception.Create('Project not found: ' + ProjectFile);
          LfsUIProject1.LoadFromFile(ProjectFile);
          LfsUIProjectTester1.Testable := Test;
        end;
      LfsUIProjectTester1.Run;
      Result := LfsUIProjectTester1.Failed;
    except
      on E: Exception do AddLog(E.Message, lkError);
    end;
  finally
    Test.Free;
  end;
end;

function TdmMain.CheckProjects: Integer;
const
  Levels: array[boolean] of string = ('warning', 'error');
var
  Files: TStringList;
  Findings: TObjectList;
  Finding: TLfsUIFinding;
  Good, Before, i, j: Integer;
  Name, Line: string;

  procedure Fail(const Text: string);
  begin
    Inc(Result);
    WriteLine(LfsToWide('FAIL  ' + Text), lkError);
  end;

begin
  Good := 0;
  Result := 0;
  Files := TStringList.Create;
  Findings := TObjectList.Create;
  try
    for i := 0 to LfsUIProjectGroup1.ProjectCount - 1 do
      begin
        j := Files.Count;
        LfsFindFiles(LfsUIProjectGroup1[i].FullName, Files);
        if Files.Count = j then Fail('there is no project ' + LfsUIProjectGroup1[i].FullName);
      end;
    for i := 0 to Files.Count - 1 do
      begin
        Findings.Clear;
        Before := Result;
        Name := ExtractFileName(Files[i]);
        try
          LfsUILintProject(LfsFileText(Files[i]), Findings);
        except
          on E: Exception do Fail(Name + ': ' + E.Message);
        end;
        for j := 0 to Findings.Count - 1 do
          begin
            Finding := Findings[j] as TLfsUIFinding;
            Line := Format('%s(%d): %s %s: %s', [Name, Finding.FileLine, Levels[Finding.IsError], Finding.Kind,
              Finding.Text]);
            if Finding.IsError then Fail(Line) else WriteLine(LfsToWide(Line));
          end;
        if Result > Before then continue;
        Inc(Good);
        WriteLine(LfsToWide('PASS  ' + Name + ' has no error'));
      end;
  finally
    Findings.Free;
    Files.Free;
  end;
  WriteLine(Format('%d passed, %d failed', [Good, Result]), LfsLogTotals[Result = 0]);
end;

// The console's log of a test's run: with the debug log all of it, else only its errors
procedure TdmMain.TestLogLine(Sender: TObject; const Text: string; Kind: TLfsLogKind);
begin
  if (Kind = lkError) or FDebugLog then WriteLine(LfsToWide(Text), Kind);
end;

// The test's own lines: the console's without a time, as a test's result is read by programs too
procedure TdmMain.LfsUIProjectTester1Line(Sender: TObject; const Text: string; Kind: TLfsLogKind);
begin
  if IsConsole then WriteLine(LfsToWide(Text), Kind) else AddLog(Text, Kind);
end;

// The help asked for, the projects checked (check=1), the project's test (test=1) or a tool (a .js) run, else the
// projects of the command line or those run last read and connected. False with nothing left to run: the help asked for
// (exit code 0), the checks (their errors), a test (the checks that failed), a wrong server or IDs, or no project to run
// (the help after the reason when none is named), exit code 1
function TdmMain.Start: boolean;
var
  FileName, Project: string;
  IsTool: boolean;
begin
  Result := false;
  if AsksHelp then
    begin
      WriteHelp;
      exit;
    end;
  ExitCode := 1; // until the projects run
  Result := ReadSettings;
  if not Result then FKeepSettings := false;
  if Result and (LfsUIProjectGroup1.ProjectCount = 0) then
    begin
      FKeepSettings := false;
      Result := false;
      WriteLine('No project to run.', lkError);
      WriteLine('');
      WriteHelp;
    end;
  if not Result then exit;
  if LfsParamValue('check') = '1' then
    begin
      Result := false;
      FKeepSettings := false;
      ExitCode := CheckProjects;
      exit;
    end;
  FileName := LfsUIProjectGroup1[LfsUIProjectGroup1.ProjectCount - 1].FullName;
  IsTool := SameText(ExtractFileExt(FileName), '.js');
  if IsTool or (LfsParamValue('test') = '1') then
    begin
      Result := false;
      FKeepSettings := false;
      FOnLine := TestLogLine;
      FDebugLog := LfsParamValue('debug') = '1';
      Project := LfsParamValue('project');
      if IsTool then
        begin
          if Project = '' then Project := TLfsUITestFile.ProjectFile(FileName);
          ExitCode := RunTest(FileName, Project);
        end
      else
        ExitCode := RunTest;
      exit;
    end;
  TellServer;
  Result := LfsUIProjectRunner1.ReadProjects;
  FKeepSettings := Result;
  if not Result then exit;
  Connect;
  ExitCode := 0;
  LookForNewer;
end;

// No answer is no error of the run
procedure TdmMain.LookForNewer;
var
  Daily: TLfsTimer;
begin
  if (LfsParamValue('updates') = '0') or not LooksForReleases then exit;
  FToldNewer := TStringList.Create;
  if IsConsole then
    begin
      FRelease := TLfsUIRelease.Create;
      FRelease.OnAnswer := TellRelease;
    end;
  FHub := TLfsUIHub.Create(NewProjectFolder);
  FHub.OnAnswer := TellProjects;
  LookAgain(nil);
  Daily := TLfsTimer.Create(Self);
  Daily.OnTimer := LookAgain;
  Daily.Interval := MSecsPerDay;
  Daily.Enabled := true;
end;

procedure TdmMain.LookAgain(Sender: TObject);
begin
  if FRelease <> nil then FRelease.Look;
  FHub.Look;
end;

procedure TdmMain.TellNewer(const Line: string);
begin
  if FToldNewer.IndexOf(Line) >= 0 then exit;
  FToldNewer.Add(Line);
  AddLog(Line);
end;

procedure TdmMain.TellRelease(Sender: TObject);
begin
  if FRelease.Version <> '' then
    TellNewer(Format('LfsUI %s is available, you have %s: %s', [FRelease.Version, OwnVersion, LfsUIReleasePage]));
end;

// Those of the list that are where the hub puts them; another file of the same name is somebody's own
procedure TdmMain.TellProjects(Sender: TObject);
var
  Project: TLfsUIHubProject;
  Listed: TLfsUIProject;
  How: string;
  i: Integer;
begin
  if FHub = nil then exit;
  for i := 0 to FHub.Count - 1 do
    begin
      Project := FHub[i];
      Listed := LfsUIProjectGroup1.Find(Project.FileName);
      // By what is read of it already, first: the comparison reads the file
      if (Listed = nil) or not NewerVersion(Project['version'], Listed.About.Values['version']) or
        (Project.State <> hsOlder) then continue;
      if Project.Suits then
        How := iif(IsConsole, 'LfsUI Runner''s ', '') + 'Project > LfsUI Hub updates it'
      else
        How := Format('it needs LfsUI %s', [Project['needs']]);
      TellNewer(Format('%s %s is in the LfsUI Hub, you have %s: %s', [Project['name'], Project['version'],
        iif(Project.Here = '', 'an older one', Project.Here), How]));
    end;
end;

// A line of what runs. Its errors go to the server's AlertAddress too, not those of what somebody does at the program
procedure TdmMain.RunLog(const Text: string; Kind: TLfsLogKind);
begin
  AddLog(Text, Kind);
  if (Kind <> lkError) or (FAlerts = nil) then exit;
  FAlerts.Address := iif(LfsUIAlertProblem(LfsGame1.AlertAddress) = '', LfsGame1.AlertAddress, '');
  FAlerts.From := Format('LfsUI Runner, %s:', [LfsGame1.Server]);
  FAlerts.Tell(Text);
  if not LfsUIProjectRunner1.Connected then FAway := true;
end;

// What was told is over: it is told anew when it comes again
procedure TdmMain.LfsGame1Connect(Sender: TObject; VER: IS_VER);
begin
  if not FAway or (FAlerts = nil) then exit;
  FAway := false;
  FAlerts.Forget;
  FAlerts.Tell('Connected to LFS');
end;

// Not by RunLog: an alert that is not sent is no news for the same address
procedure TdmMain.AlertAnswered(Sender: TObject);
begin
  if FAlerts.Problem = FToldProblem then exit;
  FToldProblem := FAlerts.Problem;
  AddLog(Format('Errors told at %s: ', [LfsWebHost(LfsToWide(FAlerts.Address))]) + iif(FToldProblem = '', 'sent', FToldProblem));
end;

// Recorded from here on, not before: a test runs by the same runner
procedure TdmMain.Connect;
begin
  FAway := false;
  if FAlerts = nil then
    begin
      FAlerts := TLfsUIAlerts.Create;
      FAlerts.OnAnswer := AlertAnswered;
    end;
  LfsGameRecorder1.AutoRecord := FRecordRuns;
  LfsUIProjectRunner1.Connect;
  if LfsUIAlertProblem(LfsGame1.AlertAddress) <> '' then
    AddLog('AlertAddress of server.ini: ' + LfsUIAlertProblem(LfsGame1.AlertAddress), lkError);
end;

procedure TdmMain.Reload;
begin
  LfsUIProjectRunner1.Reload;
end;

procedure TdmMain.ListProjects;
var
  i: Integer;
begin
  for i := 0 to LfsUIProjectRunner1.RunCount - 1 do
    AddLog(LfsUIProjectRunner1.Runs[i].Line);
end;

procedure TdmMain.Switch(Index: Integer);
begin
  if Index >= LfsUIProjectGroup1.ProjectCount then exit;
  LfsUIProjectGroup1[Index].Enabled := not LfsUIProjectGroup1[Index].Enabled;
  AddLog(LfsUIProjectRunner1.Runs[Index].Line);
end;

procedure TdmMain.TypeLine(const Text: WideString);
begin
  AddLog('> ' + LfsFromWide(Text));
  try
    LfsUIProjectRunner1.TypeLine(LfsWideToText(Text));
  except
    on E: Exception do AddLog(E.Message, lkError);
  end;
end;

function TdmMain.ServerAdminProject: TLfsUIProject;
begin
  Result := Example(AdminProject);
end;

function TdmMain.GetServerAdmin: boolean;
var
  Project: TLfsUIProject;
begin
  Project := ServerAdminProject;
  Result := Assigned(Project) and Project.Enabled;
end;

procedure TdmMain.SetServerAdmin(Value: boolean);
begin
  if Value then AddExample(AdminProject)
  else if ServerAdmin then ServerAdminProject.Enabled := false;
end;

procedure TdmMain.SetDebugLog(Value: boolean);
const
  States: array[boolean] of string = ('off: the script''s lines and the program''s', 'on: every event of the run');
begin
  if Value = FDebugLog then exit;
  FDebugLog := Value;
  AddLog('Debug log ' + States[FDebugLog]);
end;

function TdmMain.GetLogConsole: boolean;
begin
  Result := LfsUIProjectRunner1.LogMessages;
end;

procedure TdmMain.SetLogConsole(Value: boolean);
const
  States: array[boolean] of string = ('off', 'on: what LFS writes on its screen, the chat too');
begin
  if Value = LogConsole then exit;
  LfsUIProjectRunner1.LogMessages := Value;
  AddLog('Log console ' + States[Value]);
end;

// The recorder tells the file itself, behind this
procedure TdmMain.SetRecordRuns(Value: boolean);
const
  States: array[boolean] of string = ('off', 'on: what happens in LFS and what the projects do');
begin
  if Value = FRecordRuns then exit;
  FRecordRuns := Value;
  AddLog('Recording ' + States[Value]);
  LfsGameRecorder1.AutoRecord := Value;
end;

procedure TdmMain.RecordIn(const Folder: string);
begin
  SetRecordingsFolder(Folder);
  if Folder = LfsGameRecorder1.Folder then exit;
  LfsGameRecorder1.Folder := Folder;
  AddLog('Recordings folder: ' + LfsGameRecorder1.RecordingsFolder);
  if not LfsGameRecorder1.Recording then exit;
  LfsGameRecorder1.AutoRecord := false;
  LfsGameRecorder1.AutoRecord := true;
end;

// The help, a test or projects that could not be read leave the settings as they were. The console, which has no command
// to save its list, keeps it as it ends
procedure TdmMain.DataModuleDestroy(Sender: TObject);
var
  Ini: TIniFile;
begin
  FRelease.Free;
  FreeAndNil(FHub);
  FToldNewer.Free;
  FreeAndNil(FAlerts);
  LfsUIProjectRunner1.Disconnect;
  if not FKeepSettings then exit;
  if IsConsole then LfsUIProjectGroup1.SaveList(OwnGroup);
  Ini := SettingsFile;
  try
    Ini.WriteBool('Log', 'Debug', FDebugLog);
    Ini.WriteBool('Log', 'Console', LogConsole);
    // A console records only when it is told to at each start
    if not IsConsole then Ini.WriteBool('Log', 'Record', FRecordRuns);
  finally
    Ini.Free;
  end;
  KeepServer;
end;

// Every event of the run, with the debug log (the script's lines among them)
procedure TdmMain.LfsUIProjectRunner1Log(Sender: TObject; const Text: string; Kind: TLfsLogKind);
begin
  if FDebugLog then RunLog(Text, Kind);
end;

// The script's own lines (its log() lines, loading it, its errors): without the debug log the only lines of the
// run (with it they came with OnLog, ahead of this)
procedure TdmMain.LfsUIProjectRunner1ScriptLog(Sender: TObject; const Text: string; Kind: TLfsLogKind);
begin
  if not FDebugLog then RunLog(Text, Kind);
end;

procedure TdmMain.LfsGameRecorder1Log(Sender: TObject; const Text: string; Kind: TLfsLogKind);
begin
  RunLog(Text, Kind);
end;

procedure TdmMain.LfsGame1Error(Sender: TObject; const ErrorMessage: String);
begin
  RunLog(ErrorMessage, lkError);
end;

end.
