{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsGameRecorder;

{$INCLUDE .\LfsDefines.inc}

// TLfsGameRecorder: records what LFS sends to this program, for TLfsGamePlayer to show it again without LFS
// (LfsUIRecording). Linked to a Runner, the runs of a TLfsUIProjectRunner with what its projects do, or to a Game alone it
// follows that from then on, so that a recording can begin at any time (Start) and end (Stop). With AutoRecord each
// connection to LFS is one, from its beginning to its end. There is a file for each day: all of a day go into it, one
// behind the other, also those of a program started again. KeepDays has the oldest deleted.

interface

uses
  Windows, SysUtils, Classes, InSim, LfsTypes, LfsGame, LfsUIProjectRunner, LfsUIRecording;

type
  TLfsGameRecorder = class(TComponent)
  private
    FGame: TLfsBaseGame;
    FRunner: TLfsUIProjectRunner;
    FFolder: string;
    FAutoRecord: boolean;
    FDaily: boolean; // the one that runs is by Start
    FKeepDays: Integer;
    FFailed: boolean; // no file could be made: told already
    FWriter: TLfsUIRecordingWriter;
    FOnChange: TNotifyEvent;
    FOnLog: TLfsLogEvent;
    procedure NeedGame;
    function GetMade: string;
    function GetFlushMinutes: Integer;
    procedure SetFlushMinutes(const Value: Integer);
    procedure SetMade(const Value: string);
    procedure SetGame(const Value: TLfsBaseGame);
    procedure SetRunner(const Value: TLfsUIProjectRunner);
    procedure SetAutoRecord(const Value: boolean);
    procedure Log(Sender: TObject; const Text: string; Kind: TLfsLogKind);
    procedure Ends(Sender: TObject);
    procedure NeedFile(Sender: TObject);
    procedure DropOld(const Folder: string);
    procedure Changed;
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    // This program and its version, for the recordings to tell
    property Made: string read GetMade write SetMade;
    // A recording begins now, in the file of today in Folder, which it gives, and goes on in that of the next day. An
    // exception when it cannot be made
    function Start: string;
    // ... in this file, behind what is in it
    procedure StartIn(const FileName: string);
    // It ends here; what is recorded goes on
    procedure Stop;
    function Recording: boolean;
    // Waits until all of one that was stopped is in its file: a thread writes it
    procedure Finish;
    // Folder, whole and with a backslash at its end
    function RecordingsFolder: string;
  published
    // What is recorded, no TLfsGamePlayer; a Runner has a game of its own
    property Game: TLfsBaseGame read FGame write SetGame;
    property Runner: TLfsUIProjectRunner read FRunner write SetRunner;
    // Where the recordings go, in a folder of the server (TLfsBaseGame.DataName) there; from the program's folder.
    // Empty: .recordings beside it
    property Folder: string read FFolder write FFolder;
    // Each connection is recorded, without Start; set while there is one, from then on. Taken back it ends what is
    // recorded. The file, or why there is none, is told by OnLog
    property AutoRecord: boolean read FAutoRecord write SetAutoRecord default false;
    // As one of today begins (Start) only the last so many days that have a recording are kept in the server's folder; 0:
    // all. Only files with a name Start gives are deleted, each told by OnLog
    property KeepDays: Integer read FKeepDays write FKeepDays default 0;
    // It collects in memory and is written to the disk so often, and as it ends; a program that is ended from outside
    // loses what was not written yet
    property FlushMinutes: Integer read GetFlushMinutes write SetFlushMinutes default LfsUIFlushMinutes;
    // One began or ended
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
    // Where one goes (AutoRecord), and why one could not be written
    property OnLog: TLfsLogEvent read FOnLog write FOnLog;
  end;

implementation

constructor TLfsGameRecorder.Create(AOwner: TComponent);
begin
  inherited;
  FWriter := TLfsUIRecordingWriter.Create;
  FWriter.OnProblem := Log;
  FWriter.OnEnds := Ends;
  FWriter.OnNeedFile := NeedFile;
end;

destructor TLfsGameRecorder.Destroy;
begin
  FOnChange := nil;
  Runner := nil;
  Game := nil;
  FreeAndNil(FWriter);
  inherited;
end;

procedure TLfsGameRecorder.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if Operation <> opRemove then exit;
  if (AComponent <> FGame) and (AComponent <> FRunner) then exit;
  Stop;
  FWriter.Follow(nil);
  if AComponent = FGame then FGame := nil else FRunner := nil;
end;

function TLfsGameRecorder.GetMade: string;
begin
  Result := FWriter.Made;
end;

procedure TLfsGameRecorder.SetMade(const Value: string);
begin
  FWriter.Made := Value;
end;

function TLfsGameRecorder.GetFlushMinutes: Integer;
begin
  Result := FWriter.FlushMinutes;
end;

procedure TLfsGameRecorder.SetFlushMinutes(const Value: Integer);
begin
  if Value < 1 then raise Exception.Create('FlushMinutes is 1 at least');
  FWriter.FlushMinutes := Value;
end;

// In the IDE nothing is followed: a form's games are none that run
procedure TLfsGameRecorder.SetGame(const Value: TLfsBaseGame);
begin
  if Value = FGame then exit;
  if Assigned(Value) then Value.NeedLive(Self);
  Stop;
  LfsRelink(Self, TComponent(FGame), Value);
  if (FRunner = nil) and not (csDesigning in ComponentState) then FWriter.Follow(FGame);
end;

procedure TLfsGameRecorder.SetRunner(const Value: TLfsUIProjectRunner);
begin
  if Value = FRunner then exit;
  Stop;
  if Assigned(FRunner) and (FRunner.Tap = FWriter) then FRunner.Tap := nil;
  LfsRelink(Self, TComponent(FRunner), Value);
  if csDesigning in ComponentState then exit;
  if Assigned(FRunner) then FRunner.Tap := FWriter else FWriter.Follow(FGame);
end;

procedure TLfsGameRecorder.SetAutoRecord(const Value: boolean);
begin
  if Value = FAutoRecord then exit;
  FAutoRecord := Value;
  if not Value then
    Stop
  else if FWriter.Connected and not Recording then
    NeedFile(Self);
end;

function TLfsGameRecorder.Recording: boolean;
begin
  Result := FWriter.Writes;
end;

function TLfsGameRecorder.RecordingsFolder: string;
begin
  Result := LfsUIRecordingsIn(FFolder);
end;

procedure TLfsGameRecorder.Changed;
begin
  if Assigned(FOnChange) then FOnChange(Self);
end;

procedure TLfsGameRecorder.Log(Sender: TObject; const Text: string; Kind: TLfsLogKind);
begin
  if Assigned(FOnLog) then FOnLog(Self, Text, Kind);
  Changed;
end;

// The day a file's name begins with, '' for a name Start does not give
function DayOf(const FileName: string): string;
var
  Name, Behind: string;
  Day: TDateTime;
begin
  Result := '';
  if not SameText(ExtractFileExt(FileName), LfsUIRecordingExt) then exit;
  Name := LfsFileTitle(FileName);
  if not TryEncodeDate(StrToIntDef(Copy(Name, 1, 4), 0), StrToIntDef(Copy(Name, 6, 2), 0), StrToIntDef(Copy(Name, 9, 2), 0),
    Day) or (FormatDateTime('yyyy-mm-dd', Day) <> Copy(Name, 1, 10)) then exit;
  Behind := Copy(Name, 11, MaxInt);
  if (Behind <> '') and (Behind <> Format(' (%d)', [StrToIntDef(Copy(Behind, 3, Length(Behind) - 3), 0)])) then exit;
  Result := Copy(Name, 1, 10);
end;

// By the days there are, not by the calendar: a clock that is wrong would take all of them. One that is open elsewhere
// stays until the next time
procedure TLfsGameRecorder.DropOld(const Folder: string);
var
  Files, Days: TStringList;
  i: Integer;
begin
  if FKeepDays <= 0 then exit;
  Files := TStringList.Create;
  Days := TStringList.Create;
  try
    Days.Sorted := true;
    Days.Duplicates := dupIgnore;
    LfsFindFiles(Folder + '*' + LfsUIRecordingExt, Files);
    for i := Files.Count - 1 downto 0 do
      if DayOf(Files[i]) = '' then Files.Delete(i) else Days.Add(DayOf(Files[i]));
    for i := 0 to Files.Count - 1 do
      if (Days.IndexOf(DayOf(Files[i])) < Days.Count - FKeepDays) and DeleteFile(Files[i]) then
        Log(Self, Format('Deleted, as the last %d days are kept: %s', [FKeepDays, Files[i]]), lkPlain);
  finally
    Days.Free;
    Files.Free;
  end;
end;

// Whatever is wrong with the disk, the run goes on. It is tried again and again, but told once
procedure TLfsGameRecorder.NeedFile(Sender: TObject);
var
  WasDaily: boolean;
begin
  WasDaily := FDaily;
  if not (FAutoRecord or FDaily) then exit;
  try
    Log(Self, 'Recorded in ' + Start, lkPlain);
    FFailed := false;
  except
    on E: Exception do
      begin
        FDaily := WasDaily;
        if not FFailed then Log(Self, 'Not recorded, tried again: ' + E.Message, lkError);
        FFailed := true;
      end;
  end;
end;

procedure TLfsGameRecorder.Ends(Sender: TObject);
begin
  Stop;
end;

procedure TLfsGameRecorder.NeedGame;
begin
  if (FGame = nil) and ((FRunner = nil) or (FRunner.Game = nil)) then
    raise Exception.CreateFmt('%s has nothing to record: no Game', [Name]);
end;

// Another program can record the same server: this one takes the next name
function TLfsGameRecorder.Start: string;
const
  Most = 9;
var
  Name: string;
  Count: Integer;
begin
  NeedGame;
  Name := RecordingsFolder;
  if FWriter.Server <> '' then Name := Name + FWriter.Server + PathDelim;
  Name := Name + FormatDateTime('yyyy-mm-dd', FWriter.Today);
  Result := Name + LfsUIRecordingExt;
  Count := 1;
  repeat
    try
      StartIn(Result);
      FDaily := true;
      DropOld(ExtractFilePath(Result));
      exit;
    except
      if (Count = Most) or not FileExists(Result) then raise;
    end;
    Inc(Count);
    Result := Format('%s (%d)%s', [Name, Count, LfsUIRecordingExt]);
  until false;
end;

procedure TLfsGameRecorder.StartIn(const FileName: string);
begin
  NeedGame;
  FDaily := false;
  FWriter.StartFile(FileName);
  Changed;
end;

procedure TLfsGameRecorder.Stop;
var
  WasOn: boolean;
begin
  WasOn := Recording;
  FDaily := false;
  FFailed := false;
  FWriter.StopFile;
  if WasOn then Changed;
end;

procedure TLfsGameRecorder.Finish;
begin
  FWriter.Finish;
end;

end.