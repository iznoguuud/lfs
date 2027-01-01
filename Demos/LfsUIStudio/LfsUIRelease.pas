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

unit LfsUIRelease;

// What the programs take from GitHub, and the latest release of LfsUI there against this program's own version: LfsUI
// Studio and LfsUI Runner offer it (LfsUIStudio_Update), LfsUI Runner Console tells it in its log, so nothing of a
// window is here. And what one program keeps in its settings and another one reads, and the folder of new projects

interface

uses
  Windows, SysUtils, Classes, Variants, IniFiles, LfsTypes, LfsJs, LfsWeb;

const
  LfsUIReleasePage = 'https://github.com/iznoguuud/lfs/releases/latest';

type
  TLfsUIRelease = class
  private
    FWeb: TLfsWeb;
    FProblem, FVersion, FSetupUrl, FSetupHash: string;
    FSetupSize: Integer;
    FOnAnswer: TNotifyEvent;
    procedure WebAnswer(Sender: TObject; const Name: string; Status: Integer; const Text: WideString);
  public
    constructor Create;
    destructor Destroy; override;
    // Asks GitHub, OnAnswer comes some time later, on the main thread
    procedure Look;
    // The answer: why there is none, else ''
    property Problem: string read FProblem;
    // ... the version of a newer release, '' when the program's own is no older, and its setup
    property Version: string read FVersion;
    property SetupUrl: string read FSetupUrl;
    property SetupSize: Integer read FSetupSize; // bytes
    property SetupHash: string read FSetupHash; // its SHA-256 in small hexadecimal digits, '' when GitHub tells none
    property OnAnswer: TNotifyEvent read FOnAnswer write FOnAnswer;
  end;

// A value of the program's version info (ProductName, FileVersion ...), in its first language; '' when it has none
function VersionValue(const Name: string): string;
// The program's version
function OwnVersion: string;
// Whether version A (1.4.0.0; 1.4 is the same) comes after B; '' is before all
function NewerVersion(const A, B: string): boolean;
// What is wrong with an answer of GitHub's (TLfsWebAnswer), '' for one that is fine
function GitHubProblem(Status: Integer; const Text: WideString): string;
// The SHA-256 of Bytes in small hexadecimal digits; '' when Windows cannot tell it
function Sha256(const Bytes: AnsiString): string;

// The folder a new project is offered and the hub's are put into, with its delimiter: LfsProjectsFolder, or, where the
// user cannot write there (Program Files), a folder of Documents, made when it is not there
function NewProjectFolder: string;

// The settings a program keeps in <Name>.ini beside it; without a name its own
function SettingsFile(const Name: string = ''): TIniFile;
// A setting of all the programs, a text or a number, in a file of its own (lfsui.ini); written as it is set
function SharedSetting(const Key, Default: string): string; overload;
function SharedSetting(const Key: string; Default: Integer): Integer; overload;
procedure SetSharedSetting(const Key, Value: string); overload;
procedure SetSharedSetting(const Key: string; Value: Integer); overload;

// The list of projects (.lfsgroup) a Runner, LfsUIRunner or LfsUIRunnerCon, begins with on a server: the group its window
// had there last (KeepGroupFile), '' when that was closed; where none was kept its OwnGroupFile, '' when that is not there
function GroupFileOf(const Runner, Server: string): string;
// ... <Runner>.<Server>.lfsgroup beside the program: what the console ran last there
function OwnGroupFile(const Runner, Server: string): string;
procedure KeepGroupFile(const Runner, Server, FileName: string);

// Whether newer releases are looked for at all, one choice for all three programs, kept as it is set
function LooksForReleases: boolean;
procedure SetLooksForReleases(Value: boolean);
// The day GitHub answered a window last (a TDateTime's), which asks once a day
function ReleaseDay: Integer;
procedure SetReleaseDay(Value: Integer);

// The folder chosen in LfsUI Runner for its recordings and its console's, where LfsUI Player looks for them; '' when none
// is (LfsUIRecordingsIn)
function RecordingsFolder: string;
procedure SetRecordingsFolder(const Value: string);

implementation

uses
  ShlObj, LfsUIProject;

const
  // In <Runner>.ini, [Server <name>]: its group
  GroupSection = 'Server ';
  GroupKey = 'Group';
  SharedFile = 'lfsui';
  SharedSection = 'LfsUI';
  LookKey = 'CheckForUpdates';
  DayKey = 'UpdatesChecked';
  RecordingsKey = 'Recordings';
  LatestRelease = 'https://api.github.com/repos/iznoguuud/lfs/releases/latest';
  // release(text): of GitHub's answer the version, the address of the setup, its size and its SHA-256, a line each
  ReleaseScript =
    'function release(text) {'#10 +
    '  const found = JSON.parse(text), version = found.tag_name.slice(1);'#10 +
    '  const setup = found.assets.find((asset) => asset.name.endsWith("-setup.exe"));'#10 +
    '  const [, hash = ""] = /^sha256:([0-9a-f]{64})$/i.exec(setup.digest) ?? [];'#10 +
    '  return [version, setup.browser_download_url, setup.size, `sha256 ${hash.toLowerCase()}`].join("\n");'#10 +
    '}';

function VersionValue(const Name: string): string;
type
  TTranslation = packed record
    Language, CodePage: Word;
  end;
var
  Size, Handle, Length: DWORD;
  Info: Pointer;
  Translation: ^TTranslation;
  Value: PChar;
begin
  Result := '';
  Size := GetFileVersionInfoSize(PChar(ParamStr(0)), Handle);
  if Size = 0 then exit;
  GetMem(Info, Size);
  try
    if not GetFileVersionInfo(PChar(ParamStr(0)), 0, Size, Info) or
      not VerQueryValue(Info, '\VarFileInfo\Translation', Pointer(Translation), Length) or
      (Length < SizeOf(TTranslation)) then exit;
    if VerQueryValue(Info, PChar(Format('\StringFileInfo\%.4x%.4x\%s',
      [Translation.Language, Translation.CodePage, Name])), Pointer(Value), Length) then
      Result := Trim(Value);
  finally
    FreeMem(Info);
  end;
end;

function OwnVersion: string;
begin
  Result := VersionValue('FileVersion');
end;

function NewerVersion(const A, B: string): boolean;

  // The number before the first point of Rest, which loses it; 0 for none
  function Next(var Rest: string): Integer;
  var
    i: Integer;
  begin
    i := Pos('.', Rest + '.');
    Result := StrToIntDef(Copy(Rest, 1, i - 1), 0);
    Delete(Rest, 1, i);
  end;

var
  RestA, RestB: string;
  PartA, PartB: Integer;
begin
  Result := false;
  RestA := A;
  RestB := B;
  while (RestA <> '') or (RestB <> '') do
    begin
      PartA := Next(RestA);
      PartB := Next(RestB);
      Result := PartA > PartB;
      if PartA <> PartB then exit;
    end;
end;

function GitHubProblem(Status: Integer; const Text: WideString): string;
begin
  if Status = 0 then Result := LfsFromWide(Text)
  else if Status <> 200 then Result := Format('GitHub answered with status %d', [Status])
  else Result := '';
end;

// Of Windows' wincrypt.h
function CryptAcquireContext(out Provider: Pointer; Container, Name: PChar; Kind, Flags: DWORD): BOOL; stdcall;
  external 'advapi32.dll' name {$IFDEF UNICODE} 'CryptAcquireContextW' {$ELSE} 'CryptAcquireContextA' {$ENDIF};
function CryptCreateHash(Provider: Pointer; Algorithm: DWORD; Key: Pointer; Flags: DWORD; out Hash: Pointer): BOOL;
  stdcall; external 'advapi32.dll';
function CryptHashData(Hash, Data: Pointer; Size, Flags: DWORD): BOOL; stdcall; external 'advapi32.dll';
function CryptGetHashParam(Hash: Pointer; Param: DWORD; Data: Pointer; var Size: DWORD; Flags: DWORD): BOOL; stdcall;
  external 'advapi32.dll';
function CryptDestroyHash(Hash: Pointer): BOOL; stdcall; external 'advapi32.dll';
function CryptReleaseContext(Provider: Pointer; Flags: DWORD): BOOL; stdcall; external 'advapi32.dll';

function Sha256(const Bytes: AnsiString): string;
const
  PROV_RSA_AES = 24;
  CRYPT_VERIFYCONTEXT = $F0000000; // no keys of the user's
  CALG_SHA_256 = $800C;
  HP_HASHVAL = 2;
var
  Provider, Hash: Pointer;
  Digest: array[0..31] of Byte;
  Size: DWORD;
  i: Integer;
begin
  Result := '';
  if not CryptAcquireContext(Provider, nil, nil, PROV_RSA_AES, CRYPT_VERIFYCONTEXT) then exit;
  try
    if not CryptCreateHash(Provider, CALG_SHA_256, nil, 0, Hash) then exit;
    try
      Size := SizeOf(Digest);
      if CryptHashData(Hash, PAnsiChar(Bytes), Length(Bytes), 0) and
        CryptGetHashParam(Hash, HP_HASHVAL, @Digest, Size, 0) then
        for i := 0 to High(Digest) do
          Result := Result + LowerCase(IntToHex(Digest[i], 2));
    finally
      CryptDestroyHash(Hash);
    end;
  finally
    CryptReleaseContext(Provider, 0);
  end;
end;

function CanWriteTo(const Folder: string): boolean;
var
  FileName: array[0..MAX_PATH] of Char;
begin
  Result := GetTempFileName(PChar(Folder), 'lfs', 0, FileName) <> 0;
  if Result then DeleteFile(FileName);
end;

function NewProjectFolder: string;
const
  OfDocuments = 'LfsUI Projects\';
var
  Documents: array[0..MAX_PATH] of Char;
begin
  Result := LfsProgramFile(LfsProjectsFolder);
  if CanWriteTo(Result) then exit;
  if SHGetSpecialFolderPath(0, Documents, CSIDL_PERSONAL, false) then
    begin
      Result := IncludeTrailingPathDelimiter(Documents) + OfDocuments;
      if SysUtils.ForceDirectories(Result) then exit; // FileCtrl's is deprecated
    end;
  Result := ExtractFilePath(ParamStr(0));
end;

function SettingsFile(const Name: string): TIniFile;
begin
  Result := TIniFile.Create(LfsProgramFile(iif(Name = '', LfsFileTitle(ParamStr(0)), Name) + '.ini'));
end;

function SharedSetting(const Key, Default: string): string;
begin
  with SettingsFile(SharedFile) do
    try
      Result := ReadString(SharedSection, Key, Default);
    finally
      Free;
    end;
end;

function SharedSetting(const Key: string; Default: Integer): Integer;
begin
  Result := StrToIntDef(SharedSetting(Key, ''), Default);
end;

procedure SetSharedSetting(const Key, Value: string);
begin
  with SettingsFile(SharedFile) do
    try
      WriteString(SharedSection, Key, Value);
    finally
      Free;
    end;
end;

procedure SetSharedSetting(const Key: string; Value: Integer);
begin
  SetSharedSetting(Key, IntToStr(Value));
end;

function LooksForReleases: boolean;
begin
  Result := SharedSetting(LookKey, 1) <> 0;
end;

procedure SetLooksForReleases(Value: boolean);
begin
  if Value <> LooksForReleases then SetSharedSetting(LookKey, Ord(Value));
end;

function OwnGroupFile(const Runner, Server: string): string;
begin
  Result := LfsProgramFile(Format('%s.%s%s', [Runner, Server, LfsUIProjectListExt]));
end;

function GroupFileOf(const Runner, Server: string): string;
var
  Ini: TIniFile;
begin
  Result := OwnGroupFile(Runner, Server);
  if not FileExists(Result) then Result := '';
  Ini := SettingsFile(Runner);
  try
    Result := Ini.ReadString(GroupSection + Server, GroupKey, Result);
  finally
    Ini.Free;
  end;
end;

procedure KeepGroupFile(const Runner, Server, FileName: string);
var
  Ini: TIniFile;
begin
  Ini := SettingsFile(Runner);
  try
    Ini.WriteString(GroupSection + Server, GroupKey, FileName);
  finally
    Ini.Free;
  end;
end;

function ReleaseDay: Integer;
begin
  Result := SharedSetting(DayKey, 0);
end;

procedure SetReleaseDay(Value: Integer);
begin
  SetSharedSetting(DayKey, Value);
end;

function RecordingsFolder: string;
begin
  Result := Trim(SharedSetting(RecordingsKey, ''));
end;

procedure SetRecordingsFolder(const Value: string);
begin
  if Value <> RecordingsFolder then SetSharedSetting(RecordingsKey, Value);
end;

{ TLfsUIRelease }

constructor TLfsUIRelease.Create;
begin
  inherited;
  FWeb := TLfsWeb.Create;
  FWeb.OnAnswer := WebAnswer;
end;

destructor TLfsUIRelease.Destroy;
begin
  FWeb.Free;
  inherited;
end;

procedure TLfsUIRelease.Look;
begin
  FWeb.Forget;
  FWeb.Send('', LatestRelease, 'GET', '', '');
end;

procedure TLfsUIRelease.WebAnswer(Sender: TObject; const Name: string; Status: Integer; const Text: WideString);
var
  Engine: TLfsJs;
  Release: Variant;
  Lines: TStringList;
begin
  FVersion := '';
  Release := '';
  FProblem := GitHubProblem(Status, Text);
  if FProblem = '' then
    begin
      Engine := TLfsJs.Create;
      try
        if not Engine.Run(ReleaseScript) or not Engine.Call('release', [Text], Release) then
          FProblem := Engine.Error;
      finally
        Engine.Free;
      end;
    end;
  if (FProblem = '') and (Release <> '') then
    begin
      Lines := TStringList.Create;
      try
        Lines.Text := Release;
        if NewerVersion(Lines[0], OwnVersion) then FVersion := Lines[0];
        FSetupUrl := Lines[1];
        FSetupSize := StrToInt(Lines[2]);
        FSetupHash := Copy(Lines[3], Length('sha256 ') + 1, MaxInt);
      finally
        Lines.Free;
      end;
    end;
  if Assigned(FOnAnswer) then FOnAnswer(Self);
end;

end.