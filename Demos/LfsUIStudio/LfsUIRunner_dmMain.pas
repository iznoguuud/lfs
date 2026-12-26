unit LfsUIRunner_dmMain;

// What runs the projects made in LfsUI Studio with their scripts, shared by LfsUI Runner, a window, and LfsUI Runner
// Console, a console program: LfsUIMultiProjectRunner1, one or several at once over one connection. The run's log goes
// to OnLine, else to the console, an error's line red, a passed test's total green: with the debug log every event of
// the run, without it the scripts' own lines and the program's. The projects are the command line's, else those of the
// last time.
//   LfsUIRunnerCon.exe [project [move=0,8]] ... [insim=file] [server=name] [admin=0|1] [debug=0|1] [ids=120-239]
//   LfsUIRunnerCon.exe /? (the help)
// Both can also run a project's test (RunTest: LfsUIProjectTest1 in LfsEmulator1, on LfsUIProject1), the console for
//   LfsUIRunnerCon.exe <project> test=1
// and for a tool, a script like a test in a file of its own, run on a project (<project>.<what>.js). The console checks
// projects without running them too (CheckProjects: LfsUILint):
//   LfsUIRunnerCon.exe <project> ... check=1
// It runs for one of the servers insim.ini names ([Server <name>]), each with its connection: the file beside the program,
// or that of insim=<file>.
// <program>.<name>.lfsrun keeps the projects of each, whose data are apart too; <program>.ini the debug log.

interface

uses
  Windows, SysUtils, Classes, Contnrs, IniFiles, InSim, LfsTypes, LfsInSim, LfsRace, LfsSqlite, LfsOutGauge, LfsOutSim,
  LfsUI, LfsUIProject, LfsUIProjectRunner, LfsUIMultiProjectRunner, LfsEmulator, LfsUIProjectTest, LfsUILint;

type
  TdmMain = class(TDataModule)
    LfsInSim1: TLfsInSim;
    LfsRace1: TLfsRace;
    LfsDatabase1: TLfsDatabase;
    LfsOutGauge1: TLfsOutGauge;
    LfsOutSim1: TLfsOutSim;
    LfsUI1: TLfsUI;
    LfsUIProject1: TLfsUIProject;
    LfsUIProjectRunner1: TLfsUIProjectRunner;
    LfsUIMultiProjectRunner1: TLfsUIMultiProjectRunner;
    LfsEmulator1: TLfsEmulator;
    LfsUIProjectTest1: TLfsUIProjectTest;
    procedure DataModuleDestroy(Sender: TObject);
    procedure LfsInSim1Error(Sender: TObject; const ErrorMessage: String);
    procedure LfsUIProjectRunner1Log(Sender: TObject; const Text: string; Kind: TLfsLogKind);
    procedure LfsUIProjectRunner1ScriptLog(Sender: TObject; const Text: string; Kind: TLfsLogKind);
    procedure LfsUIProjectTest1Line(Sender: TObject; const Text: string; Kind: TLfsLogKind);
  private
    FDebugLog: boolean;
    FKeepSettings: boolean; // at the end, for the next start: not after the help or a test
    FKeepProjects: boolean; // ... the projects too
    FKeepServer: boolean; // ... and the server: the window's, chosen in it
    FOnLine: TLfsLogEvent;
    procedure NamedProjects(Lines: TStrings);
    function ProjectsFile: string;
    procedure ReadProjectsKept;
    function SettingsFile: TIniFile;
    procedure KeepServer;
    procedure SetDebugLog(Value: boolean);
    function GetServerAdmin: boolean;
    procedure SetServerAdmin(Value: boolean);
    procedure TestLogLine(Sender: TObject; const Text: string; Kind: TLfsLogKind);
  public
    // A line of the log with its time, to OnLine, else to the console
    procedure AddLog(const Text: string; Kind: TLfsLogKind = lkPlain);
    // The projects of the command line (parameters without =, each with the move=0,8 behind it; a list of them,
    // .lfsrun), else those of the last time, into LfsUIMultiProjectRunner1, with admin=0|1 ServerAdmin; the debug log
    // from debug=0|1 on the command line, else as kept; the servers of insim=<file>, else of insim.ini; the server of
    // server=<name>, else in a window that keeps its list the one chosen last, else the first; the button IDs of
    // ids=120-239. False for a file, a server or IDs that are wrong, logged. A window's own list stays when the command
    // line names others
    function ReadSettings: boolean;
    // The name of the server to the log
    procedure TellServer;
    // Another server of insim.ini, with its own list of projects; an exception for one that is not there
    procedure ChooseServer(const Name: string);
    // The project read (again) and its test run in the LFS Emulator, or TestFile, a script like one, on it; the result
    // to the log; the number of checks that failed, 1 when it did not run
    function RunTest(const ProjectFile: string; const TestFile: string = ''): Integer;
    // The static checks of the projects in the list, each a file or a mask: a line for each finding and each project
    // without an error, then the total; the number of errors
    function CheckProjects: Integer;
    // The projects read and connected; false when nothing runs (the help written, a test or the checks run), the exit
    // code set
    function Start: boolean;
    // The projects and their scripts read again, also while they run (the R key): the sessions keep their values and
    // are shown the AutoShow screens again
    procedure Reload;
    // The projects, each with its number and what it does, to the log (the L key)
    procedure ListProjects;
    // The project so far in the list (from 0) switched on or off (the keys 1 to 9)
    procedure Switch(Index: Integer);
    // The project that looks after a server (AdminProject) is among the projects and on. Set, it is added when it is not
    // there; off, it stays in the list
    property ServerAdmin: boolean read GetServerAdmin write SetServerAdmin;
    // That project in the list, nil when it is not there
    function ServerAdminRun: TLfsUIProjectRun;
    // Every event of the run logged, or only the script's lines and the program's (the D key), kept for the next
    // start; a change logged
    property DebugLog: boolean read FDebugLog write SetDebugLog;
    // The log's lines, with their time; without it they go to the console (WriteLine)
    property OnLine: TLfsLogEvent read FOnLine write FOnLine;
  end;

// A line of the output. In a console in UTF-16 (WriteConsoleW shows it whatever the console's code page is), in
// the colour of its Kind; redirected to a file or pipe in UTF-8, written at once (nothing buffered: a test reads the
// file while the program runs)
procedure WriteLine(const Text: WideString; Kind: TLfsLogKind = lkPlain);

var
  dmMain: TdmMain;

implementation

{$R *.dfm}

const
  AdminProject = '.projects\admin.lfsproj'; // from the program's folder
  // In <program>.ini: the server chosen in the window (TLfsInSim.KeptServerKey)
  ServerSection = 'Server';
  ServerKey = 'Name';

procedure WriteLine(const Text: WideString; Kind: TLfsLogKind);
const
  Colors: array[TLfsLogKind] of Word = (0, FOREGROUND_RED, FOREGROUND_GREEN);
var
  Output: THandle;
  Mode, Written: DWORD;
  Info: TConsoleScreenBufferInfo;
  Line: WideString;
  Bytes: UTF8String;
begin
  Output := GetStdHandle(STD_OUTPUT_HANDLE);
  Line := Text + #13#10;
  if GetConsoleMode(Output, Mode) then
    begin
      if (Kind <> lkPlain) and GetConsoleScreenBufferInfo(Output, Info) then
        begin
          SetConsoleTextAttribute(Output, (Info.wAttributes and $FFF0) or Colors[Kind] or FOREGROUND_INTENSITY);
          WriteConsoleW(Output, PWideChar(Line), Length(Line), Written, nil);
          SetConsoleTextAttribute(Output, Info.wAttributes);
        end
      else
        WriteConsoleW(Output, PWideChar(Line), Length(Line), Written, nil);
    end
  else
    begin
      Bytes := UTF8Encode(Line);
      WriteFile(Output, PAnsiChar(Bytes)^, Length(Bytes), Written, nil);
    end;
end;

// The settings file next to the program (<program>.ini)
function TdmMain.SettingsFile: TIniFile;
begin
  Result := TIniFile.Create(ChangeFileExt(ParamStr(0), '.ini'));
end;

// At the choice already: a program that is ended from outside keeps it too
procedure TdmMain.KeepServer;
var
  Ini: TIniFile;
begin
  if not FKeepServer then exit;
  Ini := SettingsFile;
  try
    Ini.WriteString(ServerSection, LfsInSim1.KeptServerKey(ServerKey), LfsInSim1.Server);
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
  WriteLine('       ' + Exe + ' <list>.lfsrun [insim=file] [server=name] [admin=0|1] [debug=0|1]');
  WriteLine('       ' + Exe + ' <project> test=1 [debug=1]');
  WriteLine('       ' + Exe + ' <project or mask> ... check=1');
  WriteLine('       ' + Exe + ' <tool>.js [project=...] [debug=1]');
  WriteLine('       ' + Exe + ' /?');
  WriteLine('');
  WriteLine('  project   the projects to run; without one, those run last (' + List + ')');
  WriteLine('            Several run at once, over one connection to LFS: their buttons do not overwrite each other');
  WriteLine('  .lfsrun   a list of projects to run at once: a text file, a line for each (tow.lfsproj move=0,8), with');
  WriteLine('            its path from the list''s folder; run=0 behind one: not this time; # begins a comment');
  WriteLine('  insim=    another file than the insim.ini beside the program, for the servers and their connections:');
  WriteLine('            "insim=C:\My servers\insim.ini" for one with a space');
  WriteLine('  server=   the server of this name, a section [Server name] in insim.ini, else the first one there: its');
  WriteLine('            connection, its own projects run last, its own data. One program for each server;');
  WriteLine('            "server=My server" for a name with a space');
  WriteLine('  admin=1   look after the server too: votes, idle drivers, the chat, tracks in turn, /i admin in LFS');
  WriteLine('            (' + AdminProject + ', which needs host mode); admin=0: no longer');
  WriteLine('  debug=1   log every event of the run: sessions, screens, clicks, commands (the default)');
  WriteLine('  debug=0   log only the script''s own lines and the program''s');
  WriteLine('  ids=0-119 the button IDs to use, for several runners at once: ids=0-119 for one, ids=120-239 for');
  WriteLine('            another. Without it their projects overwrite each other''s buttons');
  WriteLine('  move=0,8  the HUDs of the project before it so far to the right and down, as another one lies there');
  WriteLine('            (the designer''s units, a line of a HUD is 4 high; below 0: to the left, up)');
  WriteLine('  test=1    run the project''s test in the LFS Emulator: PASS or FAIL for each check, the exit code how');
  WriteLine('            many failed; debug=1 shows the run''s log too');
  WriteLine('  check=1   check the projects (*.lfsproj: all of a folder) without running them: their XML, button IDs,');
  WriteLine('            what buttons and texts name, their script. The exit code is how many errors there are');
  WriteLine('  tool.js   run this script, written like a test, on the project of its name (recorder.replay.js: on');
  WriteLine('            recorder.lfsproj) or on the one of project=');
  WriteLine('  other name=value parameters are the test''s or the tool''s own');
  WriteLine('  /?        this help (also -?, -h, --help)');
  WriteLine('');
  WriteLine('Keys while it runs:');
  WriteLine('  R         reload the project and its script, each of several (after saving them in LfsUI Studio)');
  WriteLine('  L         list the projects, each with its number and what it does');
  WriteLine('  1 to 9    switch the project of this number on or off; the others go on');
  WriteLine('  D         switch the debug log on or off');
  WriteLine('  Q         quit (as Ctrl+C): disconnect and end');
  WriteLine('');
  WriteLine('It connects at once to the LFS on this computer, on the InSim port LFS opened (/insim=29999 in LFS),');
  WriteLine('unless insim.ini beside the program says otherwise. Without an LFS, or when it is gone, it tries again until');
  WriteLine('it is there. In LFS /i run lists the projects, /i run tow, /i run tow off and /i run tow reload switch one');
  WriteLine('(on a server: the host and admins), /i run move moves with the mouse what they draw over LFS. With');
  WriteLine('Host=True in insim.ini every player of the server this LFS hosts sees the projects'' screens, not only');
  WriteLine('this computer''s.');
  WriteLine('The log goes to the console, errors in red, a passed test''s total in green; sent to a file (> run.log)');
  WriteLine('it is written in UTF-8.');
  WriteLine(List + ' keeps the projects run last on a server, ' + Ini);
  WriteLine('the debug setting. A project''s settings, changed in LfsUI Runner or by hand, are in settings.ini in');
  WriteLine('<project>.data\<server> beside it:');
  WriteLine('a line NAME=value for each constant its script marks with "// setting:".');
end;

// A parameter asking for the help screen
function IsHelpParam(const Param: string): boolean;
begin
  Result := (Param = '/?') or (Param = '-?') or SameText(Param, '-h') or SameText(Param, '/h') or
    SameText(Param, '--help') or SameText(Param, '/help');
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

function TdmMain.ProjectsFile: string;
begin
  Result := ChangeFileExt(ParamStr(0), '.' + LfsInSim1.DataName + LfsUIProjectListExt);
end;

procedure TdmMain.ReadProjectsKept;
begin
  if FileExists(ProjectsFile) then LfsUIMultiProjectRunner1.AddList(ProjectsFile);
end;

procedure TdmMain.TellServer;
begin
  AddLog('Server: ' + LfsInSim1.Server);
end;

// What was not to be kept, as the command line named it or was wrong, is over with the choice
procedure TdmMain.ChooseServer(const Name: string);
begin
  LfsUIMultiProjectRunner1.Disconnect;
  if FKeepProjects then LfsUIMultiProjectRunner1.SaveList(ProjectsFile);
  LfsInSim1.Server := Name;
  TellServer;
  LfsUIMultiProjectRunner1.Projects.Clear;
  FKeepSettings := true;
  FKeepProjects := true;
  FKeepServer := true;
  ReadProjectsKept;
  LfsInSim1.ReadConfigFile;
  KeepServer;
end;

function TdmMain.ReadSettings: boolean;
var
  Ini: TIniFile;
  Lines: TStringList;
  DebugValue, Server: string;
  i: Integer;
begin
  Result := true;
  DebugValue := LfsParamValue('debug');
  Server := LfsParamValue('server');
  Lines := TStringList.Create;
  try
    NamedProjects(Lines);
    FKeepServer := not IsConsole and (Server = '') and (Lines.Count = 0);
    Ini := SettingsFile;
    try
      if DebugValue = '' then
        FDebugLog := Ini.ReadBool('Log', 'Debug', true)
      else
        FDebugLog := DebugValue = '1';
      try
        LfsInSim1.UseConfigFile(LfsParamValue('insim'));
        if FKeepServer then Server := Ini.ReadString(ServerSection, LfsInSim1.KeptServerKey(ServerKey), '');
        if LfsParamValue('server') = '' then LfsInSim1.RestoreServer(Server) else LfsInSim1.Server := Server;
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
    FKeepProjects := IsConsole or (Lines.Count = 0);
    if Lines.Count = 0 then ReadProjectsKept;
    for i := 0 to Lines.Count - 1 do
      if SameText(ExtractFileExt(Lines[i]), LfsUIProjectListExt) then
        LfsUIMultiProjectRunner1.AddList(Lines[i])
      else
        LfsUIMultiProjectRunner1.AddLine(Lines[i], IncludeTrailingPathDelimiter(GetCurrentDir));
  finally
    Lines.Free;
  end;
  if LfsParamValue('admin') <> '' then ServerAdmin := LfsParamValue('admin') = '1';
  try
    LfsInSim1.ButtonIDs := LfsParamValue('ids');
  except
    on E: Exception do
      begin
        AddLog(E.Message, lkError);
        Result := false;
      end;
  end;
end;

// LfsUIProject1 goes on the InSim for a test only: beside the projects that run it would be one more
function TdmMain.RunTest(const ProjectFile, TestFile: string): Integer;
begin
  Result := 1;
  LfsUIProject1.LfsUI := LfsUI1;
  if not LfsUIProjectRunner1.OpenProject(ProjectFile) then exit;
  try
    if TestFile = '' then LfsUIProjectTest1.RunProject else LfsUIProjectTest1.RunFile(TestFile);
    Result := LfsUIProjectTest1.Failed;
  except
    on E: Exception do AddLog(E.Message, lkError);
  end;
end;

function TdmMain.CheckProjects: Integer;
const
  Levels: array[boolean] of string = ('warning', 'error');
  Totals: array[boolean] of TLfsLogKind = (lkError, lkPassed);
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
    with LfsUIMultiProjectRunner1 do
      for i := 0 to Projects.Count - 1 do
        begin
          j := Files.Count;
          LfsFindFiles(Projects[i].FullName, Files);
          if Files.Count = j then Fail('there is no project ' + Projects[i].FullName);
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
  WriteLine(Format('%d passed, %d failed', [Good, Result]), Totals[Result = 0]);
end;

// The console's log of a test's run: with the debug log all of it, else only its errors
procedure TdmMain.TestLogLine(Sender: TObject; const Text: string; Kind: TLfsLogKind);
begin
  if (Kind = lkError) or FDebugLog then WriteLine(LfsToWide(Text), Kind);
end;

// The test's own lines: the console's without a time, as a test's result is read by programs too
procedure TdmMain.LfsUIProjectTest1Line(Sender: TObject; const Text: string; Kind: TLfsLogKind);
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
  i: Integer;
begin
  Result := false;
  for i := 1 to ParamCount do
    if IsHelpParam(ParamStr(i)) then
      begin
        WriteHelp;
        exit;
      end;
  ExitCode := 1; // until the projects run
  Result := ReadSettings;
  if not Result then FKeepSettings := false;
  if Result and (LfsUIMultiProjectRunner1.Projects.Count = 0) then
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
  FileName := LfsUIMultiProjectRunner1.Projects[LfsUIMultiProjectRunner1.Projects.Count - 1].FileName;
  IsTool := SameText(ExtractFileExt(FileName), '.js');
  if IsTool or (LfsParamValue('test') = '1') then
    begin
      Result := false;
      FKeepSettings := false;
      FOnLine := TestLogLine;
      FDebugLog := LfsParamValue('debug') = '1';
      if IsTool then
        begin
          Project := LfsParamValue('project');
          if Project = '' then Project := TLfsUIProjectTest.ProjectFile(FileName);
          ExitCode := RunTest(Project, FileName);
        end
      else
        ExitCode := RunTest(FileName);
      exit;
    end;
  TellServer;
  Result := LfsUIMultiProjectRunner1.ReadProjects;
  FKeepSettings := Result;
  if not Result then exit;
  LfsUIMultiProjectRunner1.Connect;
  ExitCode := 0;
end;

procedure TdmMain.Reload;
begin
  LfsUIMultiProjectRunner1.Reload;
end;

procedure TdmMain.ListProjects;
var
  i: Integer;
begin
  with LfsUIMultiProjectRunner1 do
    for i := 0 to Projects.Count - 1 do
      AddLog(Projects[i].Line);
end;

procedure TdmMain.Switch(Index: Integer);
begin
  with LfsUIMultiProjectRunner1 do
    if Index < Projects.Count then
      begin
        Projects[Index].Enabled := not Projects[Index].Enabled;
        AddLog(Projects[Index].Line);
      end;
end;

function TdmMain.ServerAdminRun: TLfsUIProjectRun;
begin
  Result := LfsUIMultiProjectRunner1.Projects.Find(ExpandFileName(LfsProgramFile(AdminProject)));
end;

function TdmMain.GetServerAdmin: boolean;
var
  Run: TLfsUIProjectRun;
begin
  Run := ServerAdminRun;
  Result := Assigned(Run) and Run.Enabled;
end;

procedure TdmMain.SetServerAdmin(Value: boolean);
var
  Run: TLfsUIProjectRun;
begin
  Run := ServerAdminRun;
  if Value and (Run = nil) then Run := LfsUIMultiProjectRunner1.AddLine(AdminProject);
  if Assigned(Run) then Run.Enabled := Value;
end;

procedure TdmMain.SetDebugLog(Value: boolean);
const
  States: array[boolean] of string = ('off: the script''s lines and the program''s', 'on: every event of the run');
begin
  if Value = FDebugLog then exit;
  FDebugLog := Value;
  AddLog('Debug log ' + States[FDebugLog]);
end;

// The help, a test or projects that could not be read leave the settings as they were
procedure TdmMain.DataModuleDestroy(Sender: TObject);
var
  Ini: TIniFile;
begin
  LfsUIMultiProjectRunner1.Disconnect;
  if not FKeepSettings then exit;
  if FKeepProjects then LfsUIMultiProjectRunner1.SaveList(ProjectsFile);
  Ini := SettingsFile;
  try
    Ini.WriteBool('Log', 'Debug', FDebugLog);
  finally
    Ini.Free;
  end;
  KeepServer;
end;

// Every event of the run, with the debug log (the script's lines among them)
procedure TdmMain.LfsUIProjectRunner1Log(Sender: TObject; const Text: string; Kind: TLfsLogKind);
begin
  if FDebugLog then AddLog(Text, Kind);
end;

// The script's own lines (its log() lines, loading it, its errors): without the debug log the only lines of the
// run (with it they came with OnLog, ahead of this)
procedure TdmMain.LfsUIProjectRunner1ScriptLog(Sender: TObject; const Text: string; Kind: TLfsLogKind);
begin
  if not FDebugLog then AddLog(Text, Kind);
end;

procedure TdmMain.LfsInSim1Error(Sender: TObject; const ErrorMessage: String);
begin
  AddLog(ErrorMessage, lkError);
end;

end.
