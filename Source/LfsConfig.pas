{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsConfig;

{$INCLUDE .\LfsDefines.inc}

// The settings of the LFS running on this computer: its folder, the InSim port it opened
// (/insim on its command line or in data\script\autoexec.lfs) and the OutSim and OutGauge
// settings of its cfg.txt. A TLfsGame without an Address takes its connection from here. An LFS that
// does not run is found by its registration in Windows and started.

interface

uses
  Windows, Messages, SysUtils, Classes, TlHelp32, ActiveX, ComObj, Variants, Registry, ShellAPI;

type
  // What LFS sends a program: InSim's packets, and over UDP OutGauge's and OutSim's, the viewed car's dashboard and physics
  TLfsInputKind = (ikInSim, ikGauge, ikSim);
  TLfsOutKind = ikGauge..ikSim;

  TLfsConfig = record
    Folder: string; // of LFS.exe, with a trailing backslash; '' when LFS is not running
    InSimPort: Integer; // 0: LFS opened no InSim port
    Outs: array[TLfsOutKind] of record
      Mode: Integer; // 0: off
      IP: string; // where LFS sends it
      Port: Integer;
    end;
    OutSimOpts: Word; // "OutSim Opts", hexadecimal in cfg.txt
  end;

const
  LfsOutNames: array[TLfsOutKind] of string = ('OutGauge', 'OutSim'); // in cfg.txt

// Folder of the first running LFS.exe, with a trailing backslash; '' without one
function LfsRunningFolder: string;
// The settings of the running LFS; false (Folder '') when LFS is not running
function LfsReadConfig(var Config: TLfsConfig): boolean;

// The LFS.exe installed, as Windows opens LFS's links and replays with it; '' without one
function LfsInstalledExe: string;
// Starts ExeName, an LFS.exe, with an InSim port open: that of its autoexec.lfs, else Port. The port, 0 when it does not
// start. LFS opens it some seconds later (LfsPortOpen)
function LfsStart(const ExeName: string; Port: Integer): Integer;
// Whether a program of this computer listens on a TCP port, without connecting to it
function LfsPortOpen(Port: Integer): boolean;
// The window of the LFS running on this computer, 0 without one
function LfsWindow: HWND;
// The LFS of the window Wnd closed as by its close box: true once it has ended, which is waited for so many ms
function LfsClose(Wnd: HWND; Ms: Integer = 8000): boolean;

implementation

uses
  LfsTypes;

// QueryFullProcessImageName (Vista and later) reads the path of a 64-bit LFS from a 32-bit
// program too, which Module32First cannot
function LfsRunningFolder: string;
type
  TQueryFullProcessImageName = function(Process: THandle; Flags: DWORD; Name: PChar; var Size: DWORD): BOOL; stdcall;
const
  PROCESS_QUERY_LIMITED_INFORMATION = $1000;
  {$IFDEF UNICODE}
  QueryName = 'QueryFullProcessImageNameW';
  {$ELSE}
  QueryName = 'QueryFullProcessImageNameA';
  {$ENDIF}
var
  Query: TQueryFullProcessImageName;
  Snapshot, Process: THandle;
  Entry: TProcessEntry32;
  Name: array[0..MAX_PATH] of Char;
  Size: DWORD;
begin
  Result := '';
  @Query := GetProcAddress(GetModuleHandle(kernel32), QueryName);
  if not Assigned(Query) then exit;
  Snapshot := CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if Snapshot = INVALID_HANDLE_VALUE then exit;
  try
    Entry.dwSize := SizeOf(Entry);
    if Process32First(Snapshot, Entry) then
      repeat
        if SameText(ExtractFileName(Entry.szExeFile), 'LFS.exe') then
          begin
            Process := OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, false, Entry.th32ProcessID);
            if Process <> 0 then
              try
                Size := Length(Name);
                if Query(Process, 0, Name, Size) then
                  Result := ExtractFilePath(Name);
              finally
                CloseHandle(Process);
              end;
          end;
      until (Result <> '') or not Process32Next(Snapshot, Entry);
  finally
    CloseHandle(Snapshot);
  end;
end;

// The WMI query of LfsCommandLine. A routine of its own: the variants of the late bound calls
// (with the compiler's temporaries) are released when it returns, before COM is uninitialised.
function QueryLfsCommandLine: string;
var
  Locator, Services, Processes, Process: OleVariant;
  Enum: IEnumVariant;
  Fetched: LongWord;
begin
  Result := '';
  Locator := CreateOleObject('WbemScripting.SWbemLocator');
  Services := Locator.ConnectServer('.', 'root\CIMV2');
  Processes := Services.ExecQuery('SELECT CommandLine FROM Win32_Process WHERE Name = ''LFS.exe''');
  Enum := IUnknown(Processes._NewEnum) as IEnumVariant;
  if (Enum.Next(1, Process, Fetched) = S_OK) and not VarIsNull(Process.CommandLine) then
    Result := Process.CommandLine;
end;

// Command line of the running LFS.exe through WMI (another process's command line, of any
// bitness); '' when it cannot be read
function LfsCommandLine: string;
var
  Init: HResult;
begin
  Init := CoInitialize(nil);
  try
    try
      Result := QueryLfsCommandLine;
    except
      Result := '';
    end;
  finally
    if Succeeded(Init) then
      CoUninitialize;
  end;
end;

// The port after /insim in Text ("/insim=29999" on the command line, "/insim 29999" in a
// script), 0 without one
function InSimPortIn(const Text: string): Integer;
var
  i, Start: Integer;
begin
  Result := 0;
  i := Pos('/insim', LowerCase(Text));
  if i = 0 then exit;
  Inc(i, Length('/insim'));
  while (i <= Length(Text)) and ((Text[i] = '=') or (Text[i] = ' ')) do
    Inc(i);
  Start := i;
  while (i <= Length(Text)) and LfsIsDigit(Text[i]) do
    Inc(i);
  Result := StrToIntDef(Copy(Text, Start, i - Start), 0);
end;

// The value after "Name " on its line of cfg.txt, Default without one
function CfgValue(Lines: TStrings; const Name, Default: string): string;
var
  i: Integer;
begin
  for i := 0 to Lines.Count - 1 do
    if SameText(Copy(Lines[i], 1, Length(Name) + 1), Name + ' ') then
      begin
        Result := Trim(Copy(Lines[i], Length(Name) + 2, MaxInt));
        exit;
      end;
  Result := Default;
end;

// Lines of a text file, none when it cannot be read
procedure ReadLines(Lines: TStrings; const FileName: string);
begin
  Lines.Clear;
  if FileExists(FileName) then
    try
      Lines.LoadFromFile(FileName);
    except
      on EStreamError do Lines.Clear;
    end;
end;

// The port of LFS's startup script, 0 without one
function AutoexecPort(const Folder: string): Integer;
var
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  try
    ReadLines(Lines, Folder + 'data\script\autoexec.lfs');
    Result := InSimPortIn(Lines.Text);
  finally
    Lines.Free;
  end;
end;

function LfsReadConfig(var Config: TLfsConfig): boolean;
var
  Lines: TStringList;
  Kind: TLfsOutKind;
begin
  Config.Folder := LfsRunningFolder;
  Result := Config.Folder <> '';
  Config.InSimPort := 0;
  for Kind := Low(Kind) to High(Kind) do
    begin
      Config.Outs[Kind].Mode := 0;
      Config.Outs[Kind].IP := '';
      Config.Outs[Kind].Port := 0;
    end;
  Config.OutSimOpts := 0;
  if not Result then exit;
  Lines := TStringList.Create;
  try
    Config.InSimPort := InSimPortIn(LfsCommandLine);
    if Config.InSimPort = 0 then Config.InSimPort := AutoexecPort(Config.Folder);
    ReadLines(Lines, Config.Folder + 'cfg.txt');
    for Kind := Low(Kind) to High(Kind) do
      begin
        Config.Outs[Kind].Mode := StrToIntDef(CfgValue(Lines, LfsOutNames[Kind] + ' Mode', '0'), 0);
        Config.Outs[Kind].IP := CfgValue(Lines, LfsOutNames[Kind] + ' IP', '');
        Config.Outs[Kind].Port := StrToIntDef(CfgValue(Lines, LfsOutNames[Kind] + ' Port', '0'), 0);
      end;
    Config.OutSimOpts := StrToIntDef('$' + CfgValue(Lines, 'OutSim Opts', '0'), 0);
  finally
    Lines.Free;
  end;
end;

function LfsInstalledExe: string;
const
  // LFS writes both: the links lfs://..., the replays
  Keys: array[0..1] of string = ('lfs', 'Live for Speed - SPR');
  Exe = 'LFS.exe';
var
  Registry: TRegistry;
  i, Last: Integer;
begin
  Result := '';
  Registry := TRegistry.Create;
  try
    Registry.RootKey := HKEY_CLASSES_ROOT;
    for i := Low(Keys) to High(Keys) do
      if (Result = '') and Registry.OpenKeyReadOnly('\' + Keys[i] + '\shell\open\command') then
        begin
          // "C:\LFS\LFS.exe" %1, with the quotes or without
          Result := StringReplace(Registry.ReadString(''), '"', '', [rfReplaceAll]);
          Last := Pos('\' + LowerCase(Exe), LowerCase(Result));
          if Last > 0 then Result := Copy(Result, 1, Last) + Exe;
          if (Last = 0) or not FileExists(Result) then Result := '';
        end;
  finally
    Registry.Free;
  end;
end;

function LfsWindow: HWND;
begin
  Result := FindWindow('LFS', nil);
end;

function LfsClose(Wnd: HWND; Ms: Integer): boolean;
var
  Id: DWORD;
  Process: THandle;
begin
  GetWindowThreadProcessId(Wnd, @Id);
  Process := OpenProcess(SYNCHRONIZE, false, Id);
  Result := Process <> 0;
  if not Result then exit;
  PostMessage(Wnd, WM_CLOSE, 0, 0);
  Result := WaitForSingleObject(Process, Ms) = WAIT_OBJECT_0;
  CloseHandle(Process);
end;

function LfsStart(const ExeName: string; Port: Integer): Integer;
var
  Folder: string;
begin
  Folder := ExtractFilePath(ExeName);
  Result := AutoexecPort(Folder);
  if Result = 0 then Result := Port;
  if ShellExecute(0, 'open', PChar(ExeName), PChar('/insim=' + IntToStr(Result)), PChar(Folder), SW_SHOWNORMAL) <= 32 then
    Result := 0;
end;

type
  // MIB_TCPROW, the ports in the network's byte order
  TTcpRow = record
    State, LocalAddress, LocalPort, RemoteAddress, RemotePort: DWORD;
  end;
  PTcpRow = ^TTcpRow;

function GetTcpTable(Table: Pointer; var Size: DWORD; Order: BOOL): DWORD; stdcall; external 'iphlpapi.dll';

function LfsPortOpen(Port: Integer): boolean;
const
  Listening = 2; // MIB_TCP_STATE_LISTEN
var
  Table: array of DWORD; // the count, the rows
  Row: PTcpRow;
  Size: DWORD;
  i: Integer;
begin
  Result := false;
  Size := 0;
  GetTcpTable(nil, Size, false);
  // More than asked for: a connection made meanwhile takes room
  Inc(Size, 64 * SizeOf(TTcpRow));
  SetLength(Table, Size div SizeOf(DWORD) + 1);
  if GetTcpTable(@Table[0], Size, false) <> NO_ERROR then exit;
  Row := @Table[1];
  for i := 1 to Table[0] do
    begin
      Result := Result or
        ((Row^.State = Listening) and (Swap(Word(Row^.LocalPort)) = Port));
      Inc(Row);
    end;
end;

end.
