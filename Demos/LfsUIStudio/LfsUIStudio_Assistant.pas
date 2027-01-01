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

unit LfsUIStudio_Assistant;

// Tools > AI assistant, File > New project with AI: an AI coding assistant (Claude Code, Codex...) started on the open
// project, or without one, in a console window of its own. The ones known are found by their programs, in PATH and
// where their installers put them. One is started by a command line with placeholders: a known one's or the user's own
// (Options). It begins in the project's folder with the program's folder first in its PATH, and is told where AGENTS.md
// is, which has the rest. What it may touch is up to the assistant: the command lines give it the
// two folders, no more. It works with the studio, whose functions are tools it can call (TStudioTools), and ends with it.

interface

uses
  Windows, SysUtils, Classes, LfsUIStudio_Tools;

const
  OwnAssistant = 'Own command'; // the choice of a command line of the user's

// The names of the assistants installed, in the order they are preferred in
procedure FindAssistants(Names: TStrings);
// The names of all that are known: 'Claude Code, Codex'
function KnownAssistants: string;
// The known assistant Name can be told to work without asking its user first
function HasAutoMode(const Name: string): boolean;
// The command line of the known assistant Name, for a new session or to Continue the last one of the folder; '' for
// another name. Auto: it works without asking, when it has such a mode
function AssistantCommand(const Name: string; Auto: boolean; Continue: boolean = false): string;
// The assistant Choice stands for: OwnAssistant when there is an OwnCommand, else the one installed of this name, or the
// first one installed; '' without any
function ChosenAssistant(const Choice, OwnCommand: string): string;
// The program Command starts, when it is not found; '' also when Command does not tell it: several commands, one of
// cmd.exe's own, a variable or a placeholder in its name
function MissingProgram(const Command: string): string;
// Command, its placeholders filled in, started in the folder of Tools, on their project or to make a new one. There is
// one at a time: the window of the one before is closed, with all that runs in it
procedure StartAssistant(const Command: string; Tools: TStudioTools);
// Whether the one started is still at it: its window may stay after it has ended
function AssistantRuns: boolean;
// Its window brought to the front
procedure ShowAssistant;
// An LFS that is started for it does not take the front, and the mouse with it: for some seconds the window that was
// there gets it back, until the user goes to LFS
procedure KeepLfsBehind;

implementation

uses
  Math, TlHelp32, Forms, LfsTypes, LfsClock, LfsConfig, LfsUI_Common;

type
  TAssistant = record
    Name: string;
    Exe: string; // without its extension
    Command: string; // with the studio's tools; StartMark, ModeMark: where one of the parts below goes
    Start: string; // a new session, with the instruction
    Continue: string; // or the last one of the folder
    Modes: array[boolean] of string; // it asks its user, or (true) works without; none: it has no choice of them
  end;

const
  StartMark = '{start}';
  ModeMark = '{mode}';
  Assistants: array[0..4] of TAssistant = (
    // The start first: the options after it take any number of values
    (Name: 'Claude Code'; Exe: 'claude';
      Command: 'claude {start} --restricted --permission-mode {mode} ' +
        '--tools "Read,Edit,Write,Glob,Grep,PowerShell,AskUserQuestion" ' +
        '--allowedTools "mcp__lfsui" --mcp-config "{tools}" --strict-mcp-config --add-dir "{app}"';
      Start: '"{prompt}"'; Continue: '--continue'; Modes: ('manual', 'auto')),
    // Asked for approval, Codex runs a command outside its sandbox: never, so that the sandbox holds.
    // --add-dir is refused for a session continued, the setting is not
    (Name: 'Codex'; Exe: 'codex';
      Command: 'codex {start} --sandbox workspace-write --ask-for-approval never ' +
        '-c "sandbox_workspace_write.writable_roots=[''{app}'']" ' +
        '-c "mcp_servers.lfsui.command=''{app}\LfsUIStudio.exe''" ' +
        '-c "mcp_servers.lfsui.args=[''mcp={pipe}'']" -c "mcp_servers.lfsui.default_tools_approval_mode=''approve''"';
      Start: '"{prompt}"'; Continue: 'resume --last'),
    // It takes servers from the user's settings only: the studio's is entered there once, with the pipe as a variable.
    // The other settings are this session's: commands in its sandbox, asked about outside it, whatever the user's own
    // mode (an agentMode of '' asks, without one it would be auto). Not on a server of its own, which would outlive
    // the studio
    (Name: 'Antigravity'; Exe: 'agy';
      Command: 'set "LFSUI_PIPE={pipe}"&findstr /c:LFSUI_PIPE "%USERPROFILE%\.gemini\config\mcp_config.json" ' +
        '>nul 2>nul||agy mcp add lfsui LfsUIStudio.exe "mcp=${LFSUI_PIPE}"&' +
        'agy --no-server --sandbox --add-dir "{app}" --settings "{\"agentMode\":\"{mode}\",' +
        '\"toolPermission\":\"request-review\",\"enableTerminalSandbox\":true,' +
        '\"permissions\":{\"allow\":[\"mcp(lfsui/*)\"]}}" {start}';
      Start: '--prompt-interactive "{prompt}"'; Continue: '--continue'; Modes: ('', 'auto')),
    // Its --continue takes a session of any folder when this one has none
    (Name: 'GitHub Copilot'; Exe: 'copilot';
      Command: 'copilot --add-dir="{app}" --additional-mcp-config="@{tools}" --allow-tool="lfsui" {start}';
      Start: '--interactive="{prompt}"'; Continue: '--continue'),
    // By itself it changes files in the whole git repository of the project without asking. --auto approves what is
    // asked, everywhere
    (Name: 'OpenCode'; Exe: 'opencode';
      Command: 'set OPENCODE_PERMISSION={"edit":"ask","bash":"ask"}&' +
        'set OPENCODE_CONFIG_CONTENT={"mcp":{"lfsui":{"type":"local","command":["LfsUIStudio.exe",' +
        '"mcp={pipe}"]}}}&opencode {start}{mode}';
      Start: '--prompt "{prompt}"'; Continue: '--continue'; Modes: ('', ' --auto')));

  // What a program's name can end with, npm's among them
  Extensions: array[0..2] of string = ('.exe', '.cmd', '.bat');
  // Where the installers put them, for a PATH that has not got them (yet)
  InstallFolders: array[0..3, 0..1] of string = (('USERPROFILE', '\.local\bin'), ('APPDATA', '\npm'),
    ('LOCALAPPDATA', '\agy\bin'), ('LOCALAPPDATA', '\Microsoft\WinGet\Links'));
  // VS Code's own folder of PATH, with a launcher named copilot whether Copilot is installed or not
  LauncherFolder = '\copilot-shim';

  // One line, no double quotes (it is in a pair of them), no character cmd.exe or a .cmd changes (% ^ &). {prompt} is
  // ProjectPrompt or NewProjectPrompt, then the others in their order
  ProjectPrompt =
    'You help with the LfsUI project {project} in the current folder, which is open in LfsUI Studio. ';
  NewProjectPrompt =
    'You help to make a new LfsUI project. Projects are for drivers in Live for Speed, a racing simulator: if the ' +
    'user has no idea yet, suggest things that are useful or fun while driving, racing or hosting. Read first which ' +
    'ones there are, in {app}\' + LfsProjectsFolder + 'README.md and in the current folder: suggest and make nothing ' +
    'similar to them, unless the user wants it all the same. The current folder is where projects are kept: the new ' +
    'one is a file there with a name of its own, which you open in LfsUI Studio, which has no project open, with ' +
    'the tool open_project as soon as its first version is written, however small. From then on work on it there, where ' +
    'the user watches it grow. ';
  // How to work with the studio's tools is in AGENTS.md, and in their descriptions (LfsUIStudio_Tools); that the
  // JavaScript API, LfsJsApi.md, is to be read too is at its top
  GuidePrompt = 'Read {app}\AGENTS.md, the guide to such projects, whole before you change anything. ';
  ReadyPrompt = 'Do not start yet: say in one sentence that you are ready and ask what to do.';

  PathName = 'PATH';
  // Set, cmd.exe does not look for a program in the current folder: a claude.cmd that came with a project is not run
  NoCurrentFolder = 'NoDefaultCurrentDirectoryInExePath';

function AppFolder: string;
begin
  Result := ExcludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0)));
end;

// This program's folder, those of PATH but LauncherFolder, then the installers'
function SearchFolders: string;
var
  Folders: TStringList;
  i: Integer;
begin
  Folders := TStringList.Create;
  try
    Folders.Text := AppFolder + #13#10 +
      StringReplace(SysUtils.GetEnvironmentVariable(PathName), ';', #13#10, [rfReplaceAll]);
    for i := Low(InstallFolders) to High(InstallFolders) do
      Folders.Add(SysUtils.GetEnvironmentVariable(InstallFolders[i, 0]) + InstallFolders[i, 1]);
    Result := '';
    for i := 0 to Folders.Count - 1 do
      if (Folders[i] <> '') and (Pos(LauncherFolder, LowerCase(Folders[i])) = 0) then
        Result := Result + Folders[i] + ';';
  finally
    Folders.Free;
  end;
end;

// Exe, with its extension or without, is in one of Folders, or there when it has a folder of its own
function Installed(const Exe, Folders: string): boolean;
var
  Found: array[0..MAX_PATH] of Char;
  Name: PChar;
  i: Integer;
begin
  Result := false;
  for i := Low(Extensions) to High(Extensions) do
    Result := Result or
      (SearchPath(PChar(Folders), PChar(Exe), PChar(Extensions[i]), Length(Found), Found, Name) > 0);
end;

procedure FindAssistants(Names: TStrings);
var
  Folders: string;
  i: Integer;
begin
  Folders := SearchFolders;
  for i := Low(Assistants) to High(Assistants) do
    if Installed(Assistants[i].Exe, Folders) then Names.Add(Assistants[i].Name);
end;

function KnownAssistants: string;
var
  i: Integer;
begin
  Result := Assistants[0].Name;
  for i := 1 to High(Assistants) do
    Result := Result + ', ' + Assistants[i].Name;
end;

function HasAutoMode(const Name: string): boolean;
begin
  Result := AssistantCommand(Name, true) <> AssistantCommand(Name, false);
end;

function AssistantCommand(const Name: string; Auto, Continue: boolean): string;
var
  i: Integer;
  Part: string;
begin
  Result := '';
  for i := Low(Assistants) to High(Assistants) do
    if Assistants[i].Name = Name then
      begin
        if Continue then Part := Assistants[i].Continue else Part := Assistants[i].Start;
        Result := StringReplace(Assistants[i].Command, StartMark, Part, []);
        Result := StringReplace(Result, ModeMark, Assistants[i].Modes[Auto], []);
      end;
end;

function ChosenAssistant(const Choice, OwnCommand: string): string;
var
  Names: TStringList;
begin
  Result := Choice;
  if (Choice = OwnAssistant) and (OwnCommand <> '') then exit;
  Names := TStringList.Create;
  try
    FindAssistants(Names);
    // As it is written here, whatever the letters' case in the settings
    if Names.Count = 0 then Result := '' else Result := Names[Max(0, Names.IndexOf(Choice))];
  finally
    Names.Free;
  end;
end;

function MissingProgram(const Command: string): string;
const
  // Of cmd.exe's own commands those that start a program
  Starters: array[0..3] of string = ('start', 'call', 'if', 'for');
var
  Line, Ending: string;
  i: Integer;
begin
  Result := '';
  if LastDelimiter('&|', Command) > 0 then exit;
  Line := TrimLeft(Command);
  if Copy(Line, 1, 1) = '"' then Ending := '"' else Ending := ' ';
  if Ending = '"' then Delete(Line, 1, 1);
  Line := Copy(Line, 1, Pos(Ending, Line + Ending) - 1);
  if LastDelimiter('%{', Line) > 0 then exit;
  for i := Low(Starters) to High(Starters) do
    if SameText(Line, Starters[i]) then exit;
  if not Installed(Line, SearchFolders) then Result := Line;
end;

type
  // JOBOBJECT_EXTENDED_LIMIT_INFORMATION (THandle: as wide as a pointer)
  {$A8}
  TJobLimits = record
    ProcessTime, JobTime: Int64;
    LimitFlags: DWORD;
    MinWorkingSet, MaxWorkingSet: THandle;
    ActiveProcesses: DWORD;
    Affinity: THandle;
    PriorityClass, SchedulingClass: DWORD;
    IoCounters: array[0..5] of Int64;
    ProcessMemory, JobMemory, PeakProcessMemory, PeakJobMemory: THandle;
  end;

const
  ExtendedLimits = 9; // JobObjectExtendedLimitInformation
  KillOnJobClose = $2000; // JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE

function CreateJob(Security: Pointer; Name: PChar): THandle; stdcall;
  external kernel32 name {$IFDEF UNICODE} 'CreateJobObjectW' {$ELSE} 'CreateJobObjectA' {$ENDIF};
function SetJobInformation(Job: THandle; Kind: DWORD; Info: Pointer; Size: DWORD): BOOL; stdcall;
  external kernel32 name 'SetInformationJobObject';
function AssignToJob(Job, Process: THandle): BOOL; stdcall; external kernel32 name 'AssignProcessToJobObject';
function AttachConsole(ProcessId: DWORD): BOOL; stdcall; external kernel32 name 'AttachConsole';
function GetConsoleWindow: HWND; stdcall; external kernel32 name 'GetConsoleWindow';

var
  // Of the assistant started last: its job, which Windows closes as this program ends, and the program of its console
  Job: THandle;
  Console: TProcessInformation;

// Process and all it starts end with this program, however that ends, or with the job (EndAssistant)
procedure EndWithStudio(Process: THandle);
var
  Limits: TJobLimits;
begin
  Job := CreateJob(nil, nil);
  FillChar(Limits, SizeOf(Limits), 0);
  Limits.LimitFlags := KillOnJobClose;
  SetJobInformation(Job, ExtendedLimits, @Limits, SizeOf(Limits));
  AssignToJob(Job, Process);
end;

procedure EndAssistant;
const
  EndTime = 3000; // ms, at most
begin
  if Console.hProcess = 0 then exit;
  CloseHandle(Job);
  WaitForSingleObject(Console.hProcess, EndTime);
  CloseHandle(Console.hProcess);
  Console.hProcess := 0;
end;

// It runs in the console's cmd.exe; conhost.exe is the console itself
function AssistantRuns: boolean;
var
  Snapshot: THandle;
  Entry: TProcessEntry32;
begin
  Result := false;
  if (Console.hProcess = 0) or (WaitForSingleObject(Console.hProcess, 0) <> WAIT_TIMEOUT) then exit;
  Snapshot := CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if Snapshot = INVALID_HANDLE_VALUE then exit;
  try
    Entry.dwSize := SizeOf(Entry);
    if Process32First(Snapshot, Entry) then
      repeat
        Result := (Entry.th32ParentProcessID = Console.dwProcessId) and not SameText(Entry.szExeFile, 'conhost.exe');
      until Result or not Process32Next(Snapshot, Entry);
  finally
    CloseHandle(Snapshot);
  end;
end;

// Asked of the console, whichever terminal shows it: that one's window owns the console's
procedure ShowAssistant;
const
  GA_ROOTOWNER = 3;
var
  Window: HWND;
begin
  if not AttachConsole(Console.dwProcessId) then exit;
  Window := GetAncestor(GetConsoleWindow, GA_ROOTOWNER);
  FreeConsole;
  if IsIconic(Window) then ShowWindow(Window, SW_RESTORE);
  SetForegroundWindow(Window);
end;

function GetShellWindow: HWND; stdcall; external user32 name 'GetShellWindow';

type
  TLfsBehind = class
  private
    FTimer: TLfsTimer;
    FFront: HWND; // the window that is to have the front
    FLeft: Integer; // ticks
    FWent: Integer; // ... in which LFS coming to the front is the user's doing
    FTimes: Integer; // that it may still be put behind: who brings it back again wants it there
    procedure Tick(Sender: TObject);
  public
    constructor Create;
    destructor Destroy; override;
  end;

var
  Behind: TLfsBehind;

const
  BehindTick = 50; // ms
  BehindTicks = 400;
  WentTicks = 10;

constructor TLfsBehind.Create;
begin
  inherited;
  FTimer := LfsNewTimer(nil, Tick, BehindTick);
  FTimer.RealTime := true;
end;

destructor TLfsBehind.Destroy;
begin
  FTimer.Free;
  inherited;
end;

procedure TLfsBehind.Tick(Sender: TObject);
const
  GA_ROOT = 2;
var
  Front, Lfs, Under: HWND;
  Thread: DWORD;
  Point: TPoint;
  Name: array[0..63] of Char;

  // Now, or since the last tick
  function Pressed(Key: Integer): boolean;
  begin
    Result := GetAsyncKeyState(Key) <> 0;
  end;

begin
  Dec(FLeft);
  Dec(FWent);
  FTimer.Enabled := FLeft > 0;
  Front := GetForegroundWindow;
  Lfs := LfsWindow;
  // Alt+Tab, a click into LFS or on the task bar
  if Pressed(VK_MENU) then FWent := WentTicks;
  if Pressed(VK_LBUTTON) and GetCursorPos(Point) then
    begin
      Under := GetAncestor(WindowFromPoint(Point), GA_ROOT);
      if (GetClassName(Under, Name, Length(Name)) > 0) and ((Under = Lfs) or (Pos('Shell_', Name) = 1)) then
        FWent := WentTicks;
    end;
  if Front = 0 then exit;
  if Front <> Lfs then
    FFront := Front
  else if (FWent > 0) or (FTimes = 0) then
    FTimer.Enabled := false
  else
    begin
      Dec(FTimes);
      // The box that told to wait is gone once LFS is there
      if not IsWindow(FFront) then FFront := Application.MainForm.Handle;
      // Windows lets only the program in front give that away
      Thread := GetWindowThreadProcessId(Lfs, nil);
      AttachThreadInput(GetCurrentThreadId, Thread, true);
      SetForegroundWindow(FFront);
      // It does not take it: the desktop does, and the mouse is free
      if GetForegroundWindow = Lfs then SetForegroundWindow(GetShellWindow);
      AttachThreadInput(GetCurrentThreadId, Thread, false);
    end;
end;

procedure KeepLfsBehind;
begin
  if Behind = nil then Behind := TLfsBehind.Create;
  Behind.FFront := GetForegroundWindow;
  Behind.FLeft := BehindTicks;
  Behind.FWent := 0;
  Behind.FTimes := 3;
  Behind.FTimer.Enabled := true;
end;

// The program is given to cmd.exe, which runs an .exe and a .cmd alike and stays open after it: an error can be read
procedure StartAssistant(const Command: string; Tools: TStudioTools);
var
  Line, Instruction, Folder, OldPath, OldNoCurrentFolder: string;
  Startup: TStartupInfo;

  procedure Fill(const Placeholder, Value: string);
  begin
    Line := StringReplace(Line, '{' + Placeholder + '}', Value, [rfReplaceAll, rfIgnoreCase]);
  end;

  // Value '': the variable is not there
  procedure SetVariable(const Name, Value: string);
  begin
    if Value = '' then
      SetEnvironmentVariable(PChar(Name), nil)
    else
      SetEnvironmentVariable(PChar(Name), PChar(Value));
  end;

begin
  EndAssistant;
  Folder := ExcludeTrailingPathDelimiter(Tools.Folder);
  Line := Command;
  Tools.Rules := StringReplace(GuidePrompt, '{app}', AppFolder, [rfReplaceAll]);
  Tools.Open;
  if Tools.ProjectFile <> '' then Instruction := ProjectPrompt else Instruction := NewProjectPrompt;
  Fill('prompt', Instruction + Tools.Rules + ReadyPrompt);
  Fill('app', AppFolder);
  Fill('folder', Folder);
  Fill('project', ExtractFileName(Tools.ProjectFile));
  Fill('tools', Tools.ConfigFile);
  Fill('pipe', Tools.Pipe);
  Line := Format('"%s" /s /k "%s"', [SysUtils.GetEnvironmentVariable('ComSpec'), Line]);
  UniqueString(Line);

  FillChar(Startup, SizeOf(Startup), 0);
  Startup.cb := SizeOf(Startup);
  OldPath := SysUtils.GetEnvironmentVariable(PathName);
  OldNoCurrentFolder := SysUtils.GetEnvironmentVariable(NoCurrentFolder);
  // The new process gets the studio's environment as it is while it is made
  SetVariable(PathName, SearchFolders);
  SetVariable(NoCurrentFolder, '1');
  try
    if not CreateProcess(nil, PChar(Line), nil, nil, false, CREATE_NEW_CONSOLE or CREATE_SUSPENDED, nil,
      PChar(Folder + PathDelim), Startup, Console) then RaiseLastOSError;
  finally
    SetVariable(PathName, OldPath);
    SetVariable(NoCurrentFolder, OldNoCurrentFolder);
  end;
  // Before it can start anything
  EndWithStudio(Console.hProcess);
  ResumeThread(Console.hThread);
  CloseHandle(Console.hThread);
end;

initialization

finalization
  Behind.Free;

end.
