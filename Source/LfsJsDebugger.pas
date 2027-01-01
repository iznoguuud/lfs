{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsJsDebugger;

{$INCLUDE .\LfsDefines.inc}

// TLfsJsDebugger: debugs the script of an engine (Engine, a TLfsJs) for a program with windows. What it is set to
// (Enabled, the breakpoints, PauseOnErrors) stays while the engines come and go: a script loaded again is debugged as
// the one before. TLfsUIProjectRun has one for the project's script, TLfsUIProjectTester one for the test's.
// - Enabled, the script stops at a breakpoint, at a 'debugger' statement, at an error (PauseOnErrors), at the end of a
//   step or at its next line (RequestPause). It is then Paused: OnPause tells the program, whose messages go on until
//   Resume says what is next; Engine gives the call stack, the variables and evaluations meanwhile.
// - A breakpoint with a condition stops only when the condition is true in the function stopped in; one that fails
//   stops, and says why.
// - Not Enabled, nothing stops the script.

interface

uses
  SysUtils, Classes, Forms, LfsTypes, LfsJs;

type
  // The script stopped at Line for Reason (Text: an error's); Resume goes on
  TLfsJsDebuggerPauseEvent = procedure(Sender: TObject; Reason: TLfsJsPauseReason; Line: Integer;
    const Text: string) of object;

  TLfsJsDebugger = class
  private
    FEngine: TLfsJs;
    FEnabled: boolean;
    FBreakpoints: array of Integer;
    FConditions: array of string; // FBreakpoints[i]'s condition ('' for none)
    FPauseOnErrors: boolean;
    FPaused: boolean;
    FCommand: Integer; // while paused: -1 until Resume
    FOnPause: TLfsJsDebuggerPauseEvent;
    FOnChange: TNotifyEvent;
    FOnLog: TLfsLogEvent;
    procedure SetEngine(const Value: TLfsJs);
    procedure SetEnabled(const Value: boolean);
    procedure SetPauseOnErrors(const Value: boolean);
    procedure Apply;
    procedure Changed;
    function ConditionMet(Line: Integer; out Failure: string): boolean;
    procedure EnginePause(Sender: TObject; Reason: TLfsJsPauseReason; Line: Integer; const Text: string;
      var Command: TLfsJsCommand);
  public
    // OnLog: a pause in words (lkError: one on an error, or a condition that failed); OnChange: paused (ahead of
    // OnPause), or going on
    constructor Create(OnLog: TLfsLogEvent; OnChange: TNotifyEvent);
    // The lines the script stops at (from 1) and the condition of each, '' for none
    procedure SetBreakpoints(const Lines: array of Integer; const Conditions: array of string);
    // The script stops at its next line
    procedure RequestPause;
    // Paused: the script goes on as Command says
    procedure Resume(Command: TLfsJsCommand);
    // The engine that runs the script; nil for none
    property Engine: TLfsJs read FEngine write SetEngine;
    property Enabled: boolean read FEnabled write SetEnabled;
    property PauseOnErrors: boolean read FPauseOnErrors write SetPauseOnErrors;
    property Paused: boolean read FPaused;
    // Without it a script never stays paused
    property OnPause: TLfsJsDebuggerPauseEvent read FOnPause write FOnPause;
  end;

implementation

constructor TLfsJsDebugger.Create(OnLog: TLfsLogEvent; OnChange: TNotifyEvent);
begin
  inherited Create;
  FOnLog := OnLog;
  FOnChange := OnChange;
end;

procedure TLfsJsDebugger.SetEngine(const Value: TLfsJs);
begin
  FEngine := Value;
  Apply;
end;

procedure TLfsJsDebugger.SetEnabled(const Value: boolean);
begin
  FEnabled := Value;
  Apply;
end;

// The engine debugged as this is set
procedure TLfsJsDebugger.Apply;
begin
  if FEngine = nil then exit;
  if not FEnabled then
    begin
      FEngine.StopDebugging;
      exit;
    end;
  FEngine.OnPause := EnginePause;
  FEngine.PauseOnErrors := FPauseOnErrors;
  FEngine.SetBreakpoints(FBreakpoints);
  if not FEngine.Debugging then FEngine.StartDebugging;
end;

procedure TLfsJsDebugger.SetPauseOnErrors(const Value: boolean);
begin
  FPauseOnErrors := Value;
  if Assigned(FEngine) then FEngine.PauseOnErrors := Value;
end;

procedure TLfsJsDebugger.SetBreakpoints(const Lines: array of Integer; const Conditions: array of string);
var
  i: Integer;
begin
  SetLength(FBreakpoints, Length(Lines));
  SetLength(FConditions, Length(Lines));
  for i := 0 to High(Lines) do
    begin
      FBreakpoints[i] := Lines[i];
      FConditions[i] := Trim(Conditions[i]);
    end;
  if Assigned(FEngine) then FEngine.SetBreakpoints(FBreakpoints);
end;

procedure TLfsJsDebugger.RequestPause;
begin
  if Assigned(FEngine) then FEngine.RequestPause;
end;

procedure TLfsJsDebugger.Resume(Command: TLfsJsCommand);
begin
  if FPaused then FCommand := Ord(Command);
end;

procedure TLfsJsDebugger.Changed;
begin
  FOnChange(Self);
end;

// A stop at a breakpoint of Line goes ahead: no condition, its condition true in the frame stopped in, or its
// condition failing (Failure says why)
function TLfsJsDebugger.ConditionMet(Line: Integer; out Failure: string): boolean;
var
  i: Integer;
  Value: string;
begin
  Result := true;
  Failure := '';
  for i := 0 to High(FBreakpoints) do
    if (FBreakpoints[i] = Line) and (FConditions[i] <> '') then
      begin
        if not FEngine.Evaluate(0, '!!(' + FConditions[i] + ')', Value) then
          Failure := Format('the condition %s failed: %s', [FConditions[i], Value])
        else
          Result := Value = 'true';
        exit;
      end;
end;

// OnPause, then the program's messages go on (it stays usable, LFS's packets come) until Resume gives the command; the
// program ending stops the script
procedure TLfsJsDebugger.EnginePause(Sender: TObject; Reason: TLfsJsPauseReason; Line: Integer; const Text: string;
  var Command: TLfsJsCommand);
var
  Message, Failure: string;
  Kind: TLfsLogKind;
begin
  Failure := '';
  // A breakpoint whose condition is false: gone past, as if it were not there
  if not Assigned(FOnPause) or (Reason = prBreakpoint) and not ConditionMet(Line, Failure) then exit;
  FPaused := true;
  FCommand := -1;
  Message := Format('Paused at line %d (%s)', [Line, LfsJsPauseReasons[Reason]]);
  if Text <> '' then Message := Message + ': ' + Text;
  if Failure <> '' then Message := Message + ': ' + Failure;
  if (Reason = prError) or (Failure <> '') then Kind := lkError else Kind := lkPlain;
  FOnLog(Self, Message, Kind);
  try
    Changed;
    FOnPause(Self, Reason, Line, Text);
    while (FCommand < 0) and not Application.Terminated do
      Application.HandleMessage;
  finally
    if FCommand < 0 then FCommand := Ord(jcStop);
    Command := TLfsJsCommand(FCommand);
    FPaused := false;
  end;
  Changed;
end;

end.
