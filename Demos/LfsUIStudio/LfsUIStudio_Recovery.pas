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

unit LfsUIStudio_Recovery;

// The changes not saved yet, kept beside the user's settings (a folder of %LOCALAPPDATA%) while there are any, for a
// studio that ends without a word: the next one offers them.
// - TRecovery keeps the project of the studio running: a copy of it (<id>.lfsproj) and the name of the file it is of
//   and when it was made (<id>.ini). They go when the changes are saved or given up, so what is left is a studio's that
//   did not end well.
// - Several studios can run: each holds a mutex named after its copy, and a copy whose mutex is there is not offered.

interface

uses
  Windows, SysUtils, Classes, IniFiles, LfsTypes, LfsUIProject;

type
  TRecovery = class
  private
    FProject: TLfsUIProject;
    FCopy: string; // the file of the copy
    FMutex: THandle;
    FKept: boolean;
  public
    constructor Create(Project: TLfsUIProject);
    destructor Destroy; override;
    // The project as it is now kept, in the place of what was; nothing kept
    procedure Keep;
    procedure Forget;
  end;

// The copies of studios that are gone, as files (the newest last)
procedure FindLostProjects(Copies: TStrings);
// The file the project of a copy is of, '' for one never saved; when the copy was made ('yyyy-mm-dd hh:nn:ss')
function LostProjectFile(const Copy: string): string;
function LostProjectTime(const Copy: string): string;
// A copy and its name removed
procedure DeleteLostProject(const Copy: string);

implementation

const
  Folder = 'LfsUI Studio\Recovery\';
  CopyExt = '.lfsproj';
  Section = 'Recovery';
  FileKey = 'File';
  TimeKey = 'Time';

function RecoveryFolder: string;
begin
  Result := IncludeTrailingPathDelimiter(GetEnvironmentVariable('LOCALAPPDATA')) + Folder;
end;

// The mutex a studio holds while it runs, named after its copy
function MutexName(const Copy: string): string;
begin
  Result := 'LfsUIStudio.Recovery.' + LfsFileTitle(Copy);
end;

function IniName(const Copy: string): string;
begin
  Result := ChangeFileExt(Copy, '.ini');
end;

// A line of the ini of a copy
function ReadIni(const Copy, Key: string): string;
begin
  with TIniFile.Create(IniName(Copy)) do
    try
      Result := ReadString(Section, Key, '');
    finally
      Free;
    end;
end;

function LostProjectFile(const Copy: string): string;
begin
  Result := ReadIni(Copy, FileKey);
end;

function LostProjectTime(const Copy: string): string;
begin
  Result := ReadIni(Copy, TimeKey);
end;

// By the values, the times
function OlderFirst(List: TStringList; Index1, Index2: Integer): Integer;
begin
  Result := CompareStr(List.ValueFromIndex[Index1], List.ValueFromIndex[Index2]);
end;

procedure FindLostProjects(Copies: TStrings);
var
  Mutex: THandle;
  Files, Found: TStringList;
  i: Integer;
begin
  Files := TStringList.Create;
  Found := TStringList.Create;
  try
    LfsFindFiles(RecoveryFolder + '*' + CopyExt, Files);
    for i := 0 to Files.Count - 1 do
      begin
        Mutex := OpenMutex(SYNCHRONIZE, false, PChar(MutexName(ExtractFileName(Files[i]))));
        if Mutex = 0 then
          Found.Values[Files[i]] := LostProjectTime(Files[i]) + ' '
        else
          CloseHandle(Mutex);
      end;
    Found.CustomSort(OlderFirst);
    for i := 0 to Found.Count - 1 do
      Copies.Add(Found.Names[i]);
  finally
    Found.Free;
    Files.Free;
  end;
end;

procedure DeleteLostProject(const Copy: string);
begin
  SysUtils.DeleteFile(Copy);
  SysUtils.DeleteFile(IniName(Copy));
end;

{ TRecovery }

constructor TRecovery.Create(Project: TLfsUIProject);
begin
  inherited Create;
  FProject := Project;
  FCopy := Format('%s%d-%d%s', [RecoveryFolder, GetCurrentProcessId, GetTickCount, CopyExt]);
  FMutex := CreateMutex(nil, false, PChar(MutexName(FCopy)));
end;

destructor TRecovery.Destroy;
begin
  Forget;
  CloseHandle(FMutex);
  inherited;
end;

// The name first: a copy without it would be offered as a project never saved
procedure TRecovery.Keep;
begin
  ForceDirectories(RecoveryFolder);
  FKept := true;
  with TIniFile.Create(IniName(FCopy)) do
    try
      WriteString(Section, FileKey, FProject.FileName);
      WriteString(Section, TimeKey, FormatDateTime('yyyy-mm-dd hh:nn:ss', Now));
    finally
      Free;
    end;
  FProject.SaveCopy(FCopy);
end;

procedure TRecovery.Forget;
begin
  if FKept then DeleteLostProject(FCopy);
  FKept := false;
end;

end.
