{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsUIScriptData;

{$INCLUDE .\LfsDefines.inc}

// What a script keeps in the project's data folder: its files (saveData), and its database data.db.

interface

uses
  Windows, SysUtils, Classes, LfsTypes, LfsUI, LfsJs, LfsSqlite, LfsUIScriptRun;

type
  TLfsUIScriptData = class(TLfsUIScriptPart)
  private
    FDatabase: TLfsDatabase;
    // data.db, opened
    function Database: TLfsDatabase;
    function FileOf(const Name: string; Make: boolean = false): string;
  public
    constructor Create(Run: TLfsUIScriptRun);
    destructor Destroy; override;
    procedure Save(const Name: string; const Text: TLfsUtf8);
    function Load(const Name: string): WideString;
    // Of data.db: the rows; how many were changed
    function Query(const SQL: WideString; const Values: array of Variant): Variant;
    function Exec(const SQL: WideString; const Values: array of Variant): Integer;
    function QueryFile(const FileName: string; const SQL: WideString; const Values: array of Variant): Variant;
    // The script is gone: data.db is closed, so that its file is whole and free for others
    procedure Unloaded;
    // data.db closed until the script asks for it again
    procedure Close;
    // The files of the data folder copied into Folder, data.db as it is now, also while another program has it open
    procedure CopyTo(const Folder: string);
  end;

implementation

const
  DatabaseFile = 'data.db';

{ TLfsUIScriptData }

constructor TLfsUIScriptData.Create(Run: TLfsUIScriptRun);
begin
  inherited;
  FDatabase := TLfsDatabase.Create(nil);
end;

destructor TLfsUIScriptData.Destroy;
begin
  FDatabase.Free;
  inherited;
end;

procedure TLfsUIScriptData.Close;
begin
  FDatabase.Close;
end;

// A transaction the script left open is rolled back
procedure TLfsUIScriptData.Unloaded;
begin
  if FDatabase.InTransaction then
    try
      FDatabase.Rollback;
      FRun.Log('A transaction the script left open was rolled back', true);
    except
      on E: Exception do
        FRun.Log('A transaction the script left open could not be rolled back: ' + E.Message, true, lkError);
    end;
  Close;
end;

procedure TLfsUIScriptData.CopyTo(const Folder: string);
var
  Files: TStringList;
  Source: TLfsDatabase;
  Own: string;
  i: Integer;
begin
  Own := FRun.DataFolder;
  Files := TStringList.Create;
  try
    LfsFindFiles(Own + '*', Files);
    for i := 0 to Files.Count - 1 do
      // The database, and what SQLite keeps beside it while it is open (data.db-wal)
      if not SameText(Copy(ExtractFileName(Files[i]), 1, Length(DatabaseFile)), DatabaseFile) then
        if not CopyFile(PChar(Files[i]), PChar(Folder + ExtractFileName(Files[i])), false) then RaiseLastOSError;
  finally
    Files.Free;
  end;
  if not FileExists(Own + DatabaseFile) then exit;
  Source := TLfsDatabase.Create(nil);
  try
    Source.FileName := Own + DatabaseFile;
    Source.Exec('VACUUM INTO ?', [Folder + DatabaseFile]);
  finally
    Source.Free;
  end;
end;

function TLfsUIScriptData.Query(const SQL: WideString; const Values: array of Variant): Variant;
begin
  Result := LfsJsJson(Database.QueryJson(SQL, Values, [doRestricted]));
end;

function TLfsUIScriptData.Exec(const SQL: WideString; const Values: array of Variant): Integer;
begin
  Result := Database.Exec(SQL, Values, [doRestricted]);
end;

function TLfsUIScriptData.Load(const Name: string): WideString;
begin
  Result := LfsFileText(FileOf(Name));
end;

// The file of saveData / loadData's Name: <Name>.json in FRun.DataFolder (Make: made)
function TLfsUIScriptData.FileOf(const Name: string; Make: boolean): string;
var
  i: Integer;
begin
  if (Name = '') or (Length(Name) > 64) then raise ELfsUI.Create('A data name has 1 to 64 letters');
  for i := 1 to Length(Name) do
    if not LfsCharIn(Name[i], ['A'..'Z', 'a'..'z', '0'..'9', '_', '-']) then
      raise ELfsUI.CreateFmt('A data name has letters, digits, _ and - only, not ''%s''', [Name]);
  Result := FRun.DataFolder(Make) + Name + '.json';
end;

function TLfsUIScriptData.Database: TLfsDatabase;
begin
  Result := FDatabase;
  Result.FileName := FRun.DataFolder(true) + DatabaseFile;
  if not Result.Active then
    begin
      Result.Open;
      FRun.Log('Database ' + Result.FullFileName + ' opened');
    end;
end;

// The rows of an SQLite file in the data folder, beside the project's own database: on a connection of its own, which
// attaches that file alone and writes nothing
function TLfsUIScriptData.QueryFile(const FileName: string; const SQL: WideString;
  const Values: array of Variant): Variant;
var
  Path: string;
  Other: TLfsDatabase;
begin
  LfsUINeedPlainName(FileName, 'dbQueryFile');
  Path := '';
  if FRun.HasDataFolder then Path := LfsFileInEither(FRun.DataFolder, FRun.GivenFolder, FileName);
  Result := LfsJsJson('null');
  if not FileExists(Path) then exit;
  Other := TLfsDatabase.Create(nil);
  try
    Other.FileName := ':memory:';
    Other.Exec('ATTACH ? AS file', [Path]);
    Other.Exec('PRAGMA query_only = ON', []);
    Result := LfsJsJson(Other.QueryJson(SQL, Values, [doRestricted]));
  finally
    Other.Free;
  end;
end;

// The script's text exactly as it holds it, in UTF-8; a program that ends while it writes keeps the last one
procedure TLfsUIScriptData.Save(const Name: string; const Text: TLfsUtf8);
begin
  LfsWriteFile(FileOf(Name, true), Text);
end;

end.
