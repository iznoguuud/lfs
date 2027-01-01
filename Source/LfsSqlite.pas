{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsSqlite;

{$INCLUDE .\LfsDefines.inc}

// TLfsDatabase: an SQLite database in a file, through LfsSqlite.dll beside the program (built by
// External\Sqlite\build.ps1 from LfsSqlite.c and SQLite, Win32 and Win64), loaded when a database first opens: a
// form or a package with one loads without it.
// - FileName: the file, made when there is none (its folder must exist); a name without a folder is
//   beside the program; ':memory:' a database in memory. Active opens and closes it; a call on a
//   closed database opens it first. Closing it rolls back a transaction left open.
// - Exec, Query, QueryValue, QueryJson run SQL, its statements one after the other, with Values
//   bound to its parameters (?) in order across the statements, as many values as parameters (Null
//   binds NULL, a boolean 0 / 1, a whole number or an Int64 an integer, a fraction a real, a byte
//   array a blob, anything else its text). Exec gives the rows inserted, updated or deleted;
//   Query the rows (TLfsRows, the caller frees it); QueryValue the first row's first value (Null
//   for no row); QueryJson the rows as JSON text in UTF-8 (an array of objects, a column's name and
//   value each; a blob as its bytes in hex). An error raises ELfsDatabase, the statements before
//   the failing one done (BEGIN ... COMMIT for all or none: BeginTransaction, Commit, Rollback).
// - Rows' values: Null, an Integer (an Int64 beyond it), a Double, a string, a byte array (a blob).
// - Options of a call: doLfsText, the SQL and the strings both ways are LFS text (a script's, as
//   TLfsJs has them; else the program's strings; a value or an SQL that is a WideString goes exactly);
//   doRestricted, the SQL reaches no other file
//   (ATTACH, and VACUUM INTO, of a temporary database only: a script's SQL). Extensions never load,
//   the defensive mode is on and the schema is not trusted (no functions with side effects run from
//   views or triggers).
// - The database runs in WAL mode with synchronous NORMAL (a commit is no disk flush; a power cut
//   may lose the last commits, never the file's consistency; readers and the writer do not block
//   each other); a text of one statement stays prepared for its next run (32 of them). Another
//   program writing the file is waited for up to 2 seconds.

interface

uses
  Windows, SysUtils, Classes, Variants, LfsTypes, LfsClock, LfsCInterop;

const
  LfsSqliteDll = 'LfsSqlite.dll';

type
  ELfsDatabase = class(Exception);

  TLfsDatabaseOption = (doLfsText, doRestricted);
  TLfsDatabaseOptions = set of TLfsDatabaseOption;

  // The rows of a query: the columns (Fields, in the order first seen: statements of one SQL text
  // may give other columns; a column a row has not is Null there) and each row's values
  TLfsRows = class
  private
    FFields: TStringList;
    FRows: array of array of Variant;
    FCount: Integer;
    function GetValue(Row, Field: Integer): Variant;
    function GetItem(Row: Integer; const Field: string): Variant;
    function AddRow: Integer;
  public
    constructor Create;
    destructor Destroy; override;
    // The index of the column Name (case insensitive), -1 for none
    function FieldIndex(const Name: string): Integer;
    property Fields: TStringList read FFields;
    property Count: Integer read FCount;
    property Values[Row, Field: Integer]: Variant read GetValue;
    // Rows[i]['name']: Null for a column there is not
    property Items[Row: Integer; const Field: string]: Variant read GetItem; default;
  end;

  TLfsDatabase = class(TComponent)
  private
    FDb: Pointer;
    FFileName: string;
    FActive: boolean;
    FStreamedActive: boolean;
    procedure SetActive(const Value: boolean);
    procedure SetFileName(const Value: string);
    function Run(const SQL: TLfsUtf8; const Values: array of Variant; Options: TLfsDatabaseOptions;
      Rows: TLfsRows; Json: boolean): Integer;
  protected
    procedure Loaded; override;
  public
    destructor Destroy; override;
    procedure Open;
    procedure Close;
    // FileName as opened: beside the program when it names no folder
    function FullFileName: string;
    function Exec(const SQL: string; const Values: array of Variant;
      Options: TLfsDatabaseOptions = []): Integer; overload;
    function Exec(const SQL: WideString; const Values: array of Variant;
      Options: TLfsDatabaseOptions = []): Integer; overload;
    function Query(const SQL: string; const Values: array of Variant; Options: TLfsDatabaseOptions = []): TLfsRows;
    function QueryValue(const SQL: string; const Values: array of Variant; Options: TLfsDatabaseOptions = []): Variant;
    // '[{"name":"Bob","cash":120}, ...]', UTF-8
    function QueryJson(const SQL: WideString; const Values: array of Variant;
      Options: TLfsDatabaseOptions = []): TLfsUtf8;
    procedure BeginTransaction;
    procedure Commit;
    procedure Rollback;
    // A transaction is open (BEGIN without its COMMIT or ROLLBACK yet)
    function InTransaction: boolean;
    // The rowid of the last row inserted (0 for none)
    function LastInsertId: Int64;
  published
    property FileName: string read FFileName write SetFileName;
    // Opened (the file made when there is none); at design time only kept, the file not opened
    property Active: boolean read FActive write SetActive default false;
  end;

implementation

type
  TLfsCValueArray = array[0..MaxInt div SizeOf(TLfsCValue) - 1] of TLfsCValue;
  PLfsCValueArray = ^TLfsCValueArray;
  TPAnsiCharArray = array[0..MaxInt div SizeOf(PAnsiChar) - 1] of PAnsiChar;
  PPAnsiCharArray = ^TPAnsiCharArray;
  TLfsDbRowFunc = function(User: Pointer; Count: Integer; Names: PPAnsiCharArray; Values: PLfsCValueArray;
    Columns: Integer): Integer; cdecl;

var
  Lib: HMODULE;
  lfs_db_clock: procedure(Clock: Pointer); cdecl;
  lfs_db_open: function(FileName: PAnsiChar): Pointer; cdecl;
  lfs_db_close: procedure(Db: Pointer); cdecl;
  lfs_db_error: function(Db: Pointer): PAnsiChar; cdecl;
  lfs_db_restrict: procedure(Db: Pointer; Restricted: Integer); cdecl;
  lfs_db_run: function(Db: Pointer; SQL: PAnsiChar; Length, Argc: Integer; Argv: PLfsCValue;
    Rows: Integer): Integer; cdecl;
  lfs_db_each: function(Db: Pointer; SQL: PAnsiChar; Length, Argc: Integer; Argv: PLfsCValue;
    F: TLfsDbRowFunc; User: Pointer): Integer; cdecl;
  lfs_db_rows: function(Db: Pointer; var Length: Integer): PAnsiChar; cdecl;
  lfs_db_changes: function(Db: Pointer): Integer; cdecl;
  lfs_db_last_id: function(Db: Pointer): Int64; cdecl;
  lfs_db_in_transaction: function(Db: Pointer): Integer; cdecl;

// The time of SQL's 'now'
function ClockTime: Double; cdecl;
begin
  Result := LfsClockTime;
end;

// The DLL, loaded once and kept for the life of the process
procedure LoadLib;
begin
  if Lib <> 0 then exit;
  LfsDllBind(Lib, LfsSqliteDll, 'databases open with it beside the program', ELfsDatabase,
    ['lfs_db_clock', 'lfs_db_open', 'lfs_db_close', 'lfs_db_error', 'lfs_db_restrict', 'lfs_db_run', 'lfs_db_each',
    'lfs_db_rows', 'lfs_db_changes', 'lfs_db_last_id', 'lfs_db_in_transaction'],
    [@@lfs_db_clock, @@lfs_db_open, @@lfs_db_close, @@lfs_db_error, @@lfs_db_restrict, @@lfs_db_run, @@lfs_db_each,
    @@lfs_db_rows, @@lfs_db_changes, @@lfs_db_last_id, @@lfs_db_in_transaction]);
  lfs_db_clock(@ClockTime);
end;

{ TLfsRows }

constructor TLfsRows.Create;
begin
  inherited;
  FFields := TStringList.Create;
end;

destructor TLfsRows.Destroy;
begin
  FFields.Free;
  inherited;
end;

function TLfsRows.FieldIndex(const Name: string): Integer;
begin
  Result := FFields.IndexOf(Name);
end;

function TLfsRows.GetValue(Row, Field: Integer): Variant;
begin
  if (Row < 0) or (Row >= FCount) then raise ELfsDatabase.CreateFmt('No row %d of %d', [Row, FCount]);
  if (Field < 0) or (Field >= Length(FRows[Row])) then Result := Null else Result := FRows[Row][Field];
end;

function TLfsRows.GetItem(Row: Integer; const Field: string): Variant;
begin
  Result := GetValue(Row, FieldIndex(Field));
end;

// A new row, every value Null; its index
function TLfsRows.AddRow: Integer;
var
  i: Integer;
begin
  if FCount = Length(FRows) then SetLength(FRows, 16 + 2 * FCount);
  Result := FCount;
  Inc(FCount);
  SetLength(FRows[Result], FFields.Count);
  for i := 0 to FFields.Count - 1 do
    FRows[Result][i] := Null;
end;

type
  // A query's rows as they come: where they go, each column's field, the error that stopped them
  TRowsBuild = record
    Rows: TLfsRows;
    Convert: TLfsCConverts;
    Map: array of Integer;
    Error: string;
  end;
  PRowsBuild = ^TRowsBuild;

// A row from the DLL into the rows; an exception kept to raise after (none goes through the DLL)
function RowCall(User: Pointer; Count: Integer; Names: PPAnsiCharArray; Values: PLfsCValueArray;
  Columns: Integer): Integer; cdecl;
var
  B: PRowsBuild;
  Row, i, Field: Integer;
  Name: string;
begin
  B := User;
  try
    if Columns <> 0 then
      begin
        SetLength(B.Map, Count);
        for i := 0 to Count - 1 do
          begin
            Name := LfsDllText(Names[i]);
            Field := B.Rows.FieldIndex(Name);
            if Field < 0 then Field := B.Rows.FFields.Add(Name);
            B.Map[i] := Field;
          end;
      end;
    Row := B.Rows.AddRow;
    for i := 0 to Count - 1 do
      B.Rows.FRows[Row][B.Map[i]] := LfsFromCValue(Values[i], B.Convert);
    Result := 1;
  except
    on E: Exception do
      begin
        B.Error := E.Message;
        Result := 0;
      end;
  end;
end;

{ TLfsDatabase }

destructor TLfsDatabase.Destroy;
begin
  Close;
  inherited;
end;

procedure TLfsDatabase.Loaded;
begin
  inherited;
  if FStreamedActive then SetActive(true);
end;

procedure TLfsDatabase.SetActive(const Value: boolean);
begin
  if csReading in ComponentState then
    FStreamedActive := Value
  else if csDesigning in ComponentState then
    FActive := Value
  else if Value then
    Open
  else
    Close;
end;

procedure TLfsDatabase.SetFileName(const Value: string);
begin
  if Value = FFileName then exit;
  if Assigned(FDb) then Close;
  FFileName := Value;
end;

function TLfsDatabase.FullFileName: string;
begin
  Result := FFileName;
  if (Result <> '') and (Result <> ':memory:') and (ExtractFilePath(Result) = '') then
    Result := ExtractFilePath(ParamStr(0)) + Result;
end;

procedure TLfsDatabase.Open;
var
  Error: string;
begin
  if Assigned(FDb) then exit;
  if FFileName = '' then raise ELfsDatabase.CreateFmt('%s has no FileName', [Name]);
  LoadLib;
  FDb := lfs_db_open(PAnsiChar(LfsToUtf8(FullFileName)));
  if FDb = nil then raise ELfsDatabase.Create('Out of memory for a database');
  Error := LfsDllText(lfs_db_error(FDb));
  if Error <> '' then
    begin
      lfs_db_close(FDb);
      FDb := nil;
      raise ELfsDatabase.CreateFmt('%s cannot be opened: %s', [FullFileName, Error]);
    end;
  FActive := true;
end;

procedure TLfsDatabase.Close;
begin
  FActive := false;
  if FDb = nil then exit;
  lfs_db_close(FDb);
  FDb := nil;
end;

// SQL as UTF-8
function SqlUtf8(const SQL: string; Options: TLfsDatabaseOptions): TLfsUtf8;
begin
  if doLfsText in Options then Result := LfsTextToUtf8(SQL) else Result := LfsToUtf8(SQL);
end;

// SQL run with Values; the rows changed. Rows: its rows added there; else Json: its rows kept as
// JSON for lfs_db_rows
function TLfsDatabase.Run(const SQL: TLfsUtf8; const Values: array of Variant; Options: TLfsDatabaseOptions;
  Rows: TLfsRows; Json: boolean): Integer;
var
  Args: array of TLfsCValue;
  Texts: array of TLfsUtf8;
  Argv: PLfsCValue;
  Build: TRowsBuild;
  Saved: Cardinal;
  i, Ok: Integer;
begin
  Open;
  Build.Convert := [lcExact];
  if doLfsText in Options then Include(Build.Convert, lcLfsText);
  SetLength(Args, Length(Values));
  SetLength(Texts, Length(Values));
  for i := 0 to High(Values) do
    LfsToCValue(Values[i], Args[i], Texts[i], Build.Convert);
  Argv := nil;
  if Length(Args) > 0 then Argv := @Args[0];
  Build.Rows := Rows;
  Build.Error := '';
  Saved := LfsMaskFloats;
  try
    lfs_db_restrict(FDb, Ord(doRestricted in Options));
    if Assigned(Rows) then
      Ok := lfs_db_each(FDb, PAnsiChar(SQL), Length(SQL), Length(Args), Argv, RowCall, @Build)
    else
      Ok := lfs_db_run(FDb, PAnsiChar(SQL), Length(SQL), Length(Args), Argv, Ord(Json));
    Result := lfs_db_changes(FDb);
    lfs_db_restrict(FDb, 0);
  finally
    LfsSetFloatState(Saved);
  end;
  if Build.Error <> '' then raise ELfsDatabase.Create(Build.Error);
  if Ok = 0 then raise ELfsDatabase.Create(LfsDllText(lfs_db_error(FDb)));
end;

function TLfsDatabase.Exec(const SQL: string; const Values: array of Variant; Options: TLfsDatabaseOptions): Integer;
begin
  Result := Run(SqlUtf8(SQL, Options), Values, Options, nil, false);
end;

function TLfsDatabase.Exec(const SQL: WideString; const Values: array of Variant;
  Options: TLfsDatabaseOptions): Integer;
begin
  Result := Run(LfsWideToUtf8(SQL), Values, Options, nil, false);
end;

function TLfsDatabase.Query(const SQL: string; const Values: array of Variant; Options: TLfsDatabaseOptions): TLfsRows;
begin
  Result := TLfsRows.Create;
  try
    Run(SqlUtf8(SQL, Options), Values, Options, Result, false);
  except
    Result.Free;
    raise;
  end;
end;

function TLfsDatabase.QueryValue(const SQL: string; const Values: array of Variant; Options: TLfsDatabaseOptions): Variant;
var
  Rows: TLfsRows;
begin
  Rows := Query(SQL, Values, Options);
  try
    if Rows.Count > 0 then Result := Rows.Values[0, 0] else Result := Null;
  finally
    Rows.Free;
  end;
end;

function TLfsDatabase.QueryJson(const SQL: WideString; const Values: array of Variant;
  Options: TLfsDatabaseOptions): TLfsUtf8;
var
  P: PAnsiChar;
  Len: Integer;
begin
  Run(LfsWideToUtf8(SQL), Values, Options, nil, true);
  P := lfs_db_rows(FDb, Len);
  SetString(Result, P, Len);
end;

procedure TLfsDatabase.BeginTransaction;
begin
  Exec('BEGIN', []);
end;

procedure TLfsDatabase.Commit;
begin
  Exec('COMMIT', []);
end;

procedure TLfsDatabase.Rollback;
begin
  Exec('ROLLBACK', []);
end;

function TLfsDatabase.InTransaction: boolean;
begin
  Result := Assigned(FDb) and (lfs_db_in_transaction(FDb) <> 0);
end;

function TLfsDatabase.LastInsertId: Int64;
begin
  if Assigned(FDb) then Result := lfs_db_last_id(FDb) else Result := 0;
end;

end.
