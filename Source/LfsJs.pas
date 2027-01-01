{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsJs;

{$INCLUDE .\LfsDefines.inc}

// JavaScript (quickjs-ng) through LfsJs.dll, the C shim built by External\Js\build.ps1 (Win32 and Win64),
// which must be beside the program. The DLL is loaded when the first engine is made, so a
// package using this unit loads without it.
// - TLfsJs: an engine. Run runs code at global level (its functions and variables stay),
//   Compile only compiles it, Has tells whether a global function exists, Call calls one by
//   name. They return false with Error as 'message (line N)'. Run with HostCode runs code of the program's own,
//   functions it gives the script written in JavaScript: the debugger goes past it, and an error in it has the line
//   of the script that called it. RunFile runs a file's code so, errors in it naming the file and its line too:
//   'message (file line M) (line N)'. An error in an async function, or any promise rejected that nothing handles, is
//   in Error though they return true: the call itself has ended well.
// - AddFunction makes a global function of the script that raises OnHost with its Id and
//   arguments; an exception in OnHost is thrown in the script as an Error with its message.
// - Values: Null (undefined, null), Boolean, numbers (an Integer when whole, else a Double) and
//   strings, which are LFS text: the script gets them in Unicode (LfsTextToWide: code page
//   switches decoded, colours kept) and gives them back encoded in LFS's code pages
//   (LfsWideToText), whatever the process code page. Arrays and plain objects of the script come
//   to the host as their JSON text (a string); LfsJsJson gives the script the value of JSON text
//   (OnHost's Value, a Call's argument). In LFS text ^S and the like switch the code page, so a
//   text that is not for LFS goes exactly in UTF-16: to a script as a WideString, from it as HostText
//   (an argument of OnHost) and CallText (a Call's result). A call longer than TimeLimit ms is stopped with
//   an error (the host's code in OnHost does not count).
// - Floating point exceptions are masked while the script runs (C code expects them so: 1 / 0
//   is Infinity) and the program's own setting is back during OnHost, OnPause and after each
//   call.
// - Debugging (StartDebugging): the script stops at a breakpoint's line (SetBreakpoints), at a
//   'debugger' statement, at an error thrown (PauseOnErrors), at the end of a step, or at its
//   next line after RequestPause. OnPause then runs, the script waiting for its Command; meanwhile
//   FrameCount / FrameName / FrameLine give the call stack (0 the frame stopped in), GetVariables a
//   frame's, GetGlobals the script's own globals, Evaluate an expression in a frame (its variables
//   readable by name). A call while paused fails ('paused in the debugger').
// Scripts' databases are LfsSqlite's (TLfsDatabase: QueryJson's rows go to a script as LfsJsJson).

interface

uses
  Windows, SysUtils, Classes, Variants, Math, LfsTypes, LfsCInterop, LfsClock;

const
  LfsJsDll = 'LfsJs.dll';

type
  ELfsJs = class(Exception);

  TLfsJsHostEvent = procedure(Sender: TObject; Id: Integer; const Args: array of Variant;
    var Value: Variant) of object;

  // Why the script stopped in the debugger
  TLfsJsPauseReason = (prBreakpoint, prStep, prDebugger, prError, prRequest);
  // What it does then
  TLfsJsCommand = (jcContinue, jcStepInto, jcStepOver, jcStepOut, jcStop);
  // Stopped at Line for Reason (Text: an error's); Command: what next (jcContinue unless set)
  TLfsJsPauseEvent = procedure(Sender: TObject; Reason: TLfsJsPauseReason; Line: Integer;
    const Text: string; var Command: TLfsJsCommand) of object;
  // The kind of a variable (GetVariables, GetGlobals: the Objects of the list)
  TLfsJsVariableKind = (vkArgument, vkLocal, vkClosure, vkGlobal);

const
  // A pause's reason as the debugger names it
  LfsJsPauseReasons: array[TLfsJsPauseReason] of string = ('breakpoint', 'step', 'debugger statement',
    'error', 'pause');

type
  TLfsJsValues = array of Variant;

  TLfsJs = class
  private
    FEngine: Pointer;
    FError: string;
    FFloatState: Cardinal; // the program's floating point setting, during a call
    FHostText: TLfsUtf8; // the text of OnHost's value, until the DLL takes it
    FHostArgs: Pointer; // the arguments of the OnHost running, FHostArgCount of them
    FHostArgCount: Integer;
    FCallText: WideString;
    FOnHost: TLfsJsHostEvent;
    FDebugging: boolean;
    FPaused: boolean;
    FPauseOnErrors: boolean;
    FOnPause: TLfsJsPauseEvent;
    function Done(Ok: Integer): boolean;
    // Source given to ljs_run, or as the code of the file FileName to ljs_run_file
    function SourceCall(const Source: string; How: Integer; const FileName: string = ''): boolean;
    function FrameInfo(Frame: Integer; out Line: Integer): string;
    procedure EnterScript;
    procedure LeaveScript;
    procedure SetPauseOnErrors(const Value: boolean);
  public
    // MemoryLimit in bytes (0: none), TimeLimit in ms per call (0: none)
    constructor Create(MemoryLimit: Cardinal = 64 shl 20; TimeLimit: Cardinal = 1000);
    destructor Destroy; override;
    procedure AddFunction(const Name: string; Id, ArgCount: Integer);
    function Run(const Source: string; HostCode: boolean = false): boolean;
    function RunFile(const Source, FileName: string): boolean;
    // Code of the program's own run, and a function of it called: an exception that names What when it cannot be
    procedure Load(const Source, What: string);
    function Invoke(const Name: string; const Args: array of Variant; const What: string): Variant;
    // The script's Date and performance.now() go by LfsClock from now on, for a time that is not Windows' (LfsClockSimulated).
    // Its Math.random() begins from the time and Seed, the same again at the same time
    procedure UseClock(Seed: Integer = 0);
    function Compile(const Source: string): boolean;
    function Has(const Name: string): boolean;
    // Value: the function's result (Null for none or after an error)
    function Call(const Name: string; const Args: array of Variant; out Value: Variant): boolean;
    property Error: string read FError;
    // The last Call's Value as text, exactly as the script has it
    property CallText: WideString read FCallText;
    // In OnHost: argument Arg (from 0) as text, exactly as the script has it; '' for none
    function HostText(Arg: Integer): WideString;
    // ... as JSON, for a value another script is to get (LfsJsJson); 'null' for none
    function HostJson(Arg: Integer): TLfsUtf8;
    property OnHost: TLfsJsHostEvent read FOnHost write FOnHost;
    // The debugger (the globals there are now, JavaScript's and the host's, are not the script's)
    procedure StartDebugging;
    procedure StopDebugging;
    // The lines (1 based) the script stops at
    procedure SetBreakpoints(const Lines: array of Integer);
    // The script stops at its next line
    procedure RequestPause;
    // While paused: the call stack (0: the frame stopped in), a frame's function ('' for the
    // script's main code) and line (0 for a host function and the program's own code)
    function FrameCount: Integer;
    function FrameName(Frame: Integer): string;
    function FrameLine(Frame: Integer): Integer;
    // While paused: 'name=value' lines, the kind in Objects (TLfsJsVariableKind)
    procedure GetVariables(Frame: Integer; Items: TStrings);
    procedure GetGlobals(Items: TStrings);
    // While paused: Expression in Frame (-1: at global level); false with the error in Value
    function Evaluate(Frame: Integer; const Expression: string; out Value: string): boolean;
    // While paused: the property names of Expression's value in Frame (-1: at global level), its
    // own and its prototypes' (not Object.prototype's); false when it does not evaluate
    function GetMembers(Frame: Integer; const Expression: string; Items: TStrings): boolean;
    property Debugging: boolean read FDebugging;
    property Paused: boolean read FPaused;
    property PauseOnErrors: boolean read FPauseOnErrors write SetPauseOnErrors;
    property OnPause: TLfsJsPauseEvent read FOnPause write FOnPause;
  end;

// A value for a script (OnHost's Value, a Call's argument): what the JSON text writes (Utf8: UTF-8)
function LfsJsJson(const Utf8: TLfsUtf8): Variant;
// LFS text as a JSON string, quotes and all, for LfsJsJson; an array of LFS texts
function LfsJsQuoted(const Text: string): TLfsUtf8;
// The same of a text as a script has it, not LFS's
function LfsJsQuotedWide(const Wide: WideString): TLfsUtf8;
function LfsJsQuotedList(const Texts: array of string): TLfsUtf8;
// A number as JSON, whatever Windows' decimal separator; null for one that is none
function LfsJsNumber(const Value: Double): string;
// The fields of an object, as OnHost gets one of the script ('{"steer":0.1,"gear":2}'): their names added to Names,
// their values the result (Null, Boolean, Double, string; an array or object in it as its JSON text), in their order
function LfsJsFields(const Json: string; Names: TStrings): TLfsJsValues;
// The fields of an object by Fields, any case, in that order: Null for one it has not, and for all when Json is no
// object. Another one is an exception of Caller's that names Known, '' for Fields
function LfsJsOptions(const Json: Variant; const Fields: array of string; const Caller: string;
  const Known: string = ''): TLfsJsValues;
// The value of a JSON text, as one of LfsJsFields
function LfsJsValue(const Json: string): Variant;
// The items of an array, each as its JSON text, added to Items; false for a Json that is none
function LfsJsItems(const Json: string; Items: TStrings): boolean;
// The bytes of a JSON array of numbers from 0 to 255; false when it is no array. An exception of Caller's for any other
// number
function LfsJsBytes(const Json, Caller: string; out Bytes: AnsiString): boolean;

const
  LfsJsBools: array[boolean] of string = ('false', 'true'); // as JSON

implementation

const
  MaxArgs = 16; // as the DLL takes
  ClockId = -1; // the host function of UseClock
  // What ljs_run does with the source
  RunScript = 0;
  RunHostCode = 1;
  CompileOnly = 2;

type
  TLfsCValues = array[0..MaxArgs - 1] of TLfsCValue;
  PLfsCValues = ^TLfsCValues;

  TLjsHostFunc = function(User: Pointer; Id, Argc: Integer; Argv: PLfsCValues;
    var Answer: TLfsCValue): Integer; cdecl;
  TLjsPauseFunc = function(User: Pointer; Reason, Line: Integer; Text: PAnsiChar): Integer; cdecl;
  TLjsVarFunc = procedure(User: Pointer; Kind: Integer; Name, Value: PAnsiChar); cdecl;

var
  Lib: HMODULE;
  ljs_create: function(MemoryLimit, TimeLimit: Cardinal; Host: TLjsHostFunc; User: Pointer): Pointer; cdecl;
  ljs_destroy: procedure(Engine: Pointer); cdecl;
  ljs_error: function(Engine: Pointer): PAnsiChar; cdecl;
  ljs_add_function: function(Engine: Pointer; Name: PAnsiChar; Id, Argc: Integer): Integer; cdecl;
  ljs_run: function(Engine: Pointer; Source: PAnsiChar; Length, How: Integer): Integer; cdecl;
  ljs_run_file: function(Engine: Pointer; Source: PAnsiChar; Length: Integer; Name: PAnsiChar): Integer; cdecl;
  ljs_has: function(Engine: Pointer; Name: PAnsiChar): Integer; cdecl;
  ljs_call: function(Engine: Pointer; Name: PAnsiChar; Argc: Integer; Argv: PLfsCValues;
    var Value: TLfsCValue): Integer; cdecl;
  ljs_debug_start: procedure(Engine: Pointer; Pause: TLjsPauseFunc); cdecl;
  ljs_debug_stop: procedure(Engine: Pointer); cdecl;
  ljs_debug_breakpoints: procedure(Engine: Pointer; Lines: PInteger; Count: Integer); cdecl;
  ljs_debug_pause_on_errors: procedure(Engine: Pointer; OnErrors: Integer); cdecl;
  ljs_debug_request_pause: procedure(Engine: Pointer); cdecl;
  ljs_debug_frame_count: function(Engine: Pointer): Integer; cdecl;
  ljs_debug_frame: function(Engine: Pointer; Frame: Integer; var Line: Integer): PAnsiChar; cdecl;
  ljs_debug_variables: function(Engine: Pointer; Frame: Integer; F: TLjsVarFunc; User: Pointer): Integer; cdecl;
  ljs_debug_globals: function(Engine: Pointer; F: TLjsVarFunc; User: Pointer): Integer; cdecl;
  ljs_debug_members: function(Engine: Pointer; Frame: Integer; Expression: PAnsiChar; F: TLjsVarFunc;
    User: Pointer): Integer; cdecl;
  ljs_debug_eval: function(Engine: Pointer; Frame: Integer; Expression: PAnsiChar;
    var Value: PAnsiChar): Integer; cdecl;

// The DLL, loaded once and kept for the life of the process (engines may live until its end)
procedure LoadLib;
begin
  LfsDllBind(Lib, LfsJsDll, 'JavaScript runs with it beside the program', ELfsJs,
    ['ljs_create', 'ljs_destroy', 'ljs_error', 'ljs_add_function', 'ljs_run', 'ljs_has',
    'ljs_call', 'ljs_debug_start', 'ljs_debug_stop', 'ljs_debug_breakpoints', 'ljs_debug_pause_on_errors',
    'ljs_debug_request_pause', 'ljs_debug_frame_count', 'ljs_debug_frame', 'ljs_debug_variables',
    'ljs_debug_globals', 'ljs_debug_eval', 'ljs_debug_members', 'ljs_run_file'],
    [@@ljs_create, @@ljs_destroy, @@ljs_error, @@ljs_add_function, @@ljs_run, @@ljs_has,
    @@ljs_call, @@ljs_debug_start, @@ljs_debug_stop, @@ljs_debug_breakpoints, @@ljs_debug_pause_on_errors,
    @@ljs_debug_request_pause, @@ljs_debug_frame_count, @@ljs_debug_frame, @@ljs_debug_variables,
    @@ljs_debug_globals, @@ljs_debug_eval, @@ljs_debug_members, @@ljs_run_file]);
end;

type
  // LfsJsJson's value: JSON text in a Variant (varUnknown), which ToCValue gives as JSON
  ILfsJsJson = interface
    ['{6E0C3E59-2A61-4C8B-9D47-0F7B1E5A93C2}']
    function Utf8: TLfsUtf8;
  end;

  TLfsJsJson = class(TInterfacedObject, ILfsJsJson)
  private
    FUtf8: TLfsUtf8;
  public
    function Utf8: TLfsUtf8;
  end;

function TLfsJsJson.Utf8: TLfsUtf8;
begin
  Result := FUtf8;
end;

function LfsJsJson(const Utf8: TLfsUtf8): Variant;
var
  J: TLfsJsJson;
begin
  J := TLfsJsJson.Create;
  J.FUtf8 := Utf8;
  Result := ILfsJsJson(J) as IUnknown;
end;

// Quoted in UTF-16, with room for every character escaped
function LfsJsQuoted(const Text: string): TLfsUtf8;
begin
  Result := LfsJsQuotedWide(LfsTextToWide(Text));
end;

function LfsJsQuotedWide(const Wide: WideString): TLfsUtf8;
var
  Quoted, Part: WideString;
  i, n: Integer;
begin
  SetLength(Quoted, 6 * Length(Wide) + 2);
  Quoted[1] := '"';
  n := 1;
  for i := 1 to Length(Wide) do
    begin
      case Wide[i] of
        '"', '\': Part := WideString('\') + Wide[i];
        #0..#31: Part := Format('\u%.4x', [Ord(Wide[i])]);
      else
        Part := Wide[i];
      end;
      Move(Part[1], Quoted[n + 1], Length(Part) * SizeOf(WideChar));
      Inc(n, Length(Part));
    end;
  Quoted[n + 1] := '"';
  SetLength(Quoted, n + 1);
  Result := LfsWideToUtf8(Quoted);
end;

function LfsJsQuotedList(const Texts: array of string): TLfsUtf8;
var
  i: Integer;
begin
  Result := '[';
  for i := 0 to High(Texts) do
    begin
      if i > 0 then Result := Result + ',';
      Result := Result + LfsJsQuoted(Texts[i]);
    end;
  Result := Result + ']';
end;

function LfsJsNumber(const Value: Double): string;
begin
  if IsNan(Value) or IsInfinite(Value) then Result := 'null' else Str(Value: 0: 5, Result);
end;

// Behind the value at At: a text, a number, an array or object with all that is in it
function ValueEnd(const Json: string; At: Integer): Integer;
var
  Depth: Integer;
  InText: boolean;
begin
  Result := At;
  Depth := 0;
  InText := false;
  while Result <= Length(Json) do
    begin
      if InText then
        case Json[Result] of
          '\': Inc(Result);
          '"': InText := false;
        end
      else
        case Json[Result] of
          '"': InText := true;
          '[', '{': Inc(Depth);
          ']', '}': Dec(Depth);
          ',': if Depth = 0 then exit;
        end;
      if Depth < 0 then exit;
      Inc(Result);
    end;
end;

function LfsJsItems(const Json: string; Items: TStrings): boolean;
var
  At, Stop: Integer;
begin
  Result := Copy(Json, 1, 1) = '[';
  if not Result or (Json = '[]') then exit;
  At := 2;
  repeat
    Stop := ValueEnd(Json, At);
    Items.Add(Copy(Json, At, Stop - At));
    At := Stop + 1;
  until (Stop > Length(Json)) or (Json[Stop] <> ',');
end;

function LfsJsBytes(const Json, Caller: string; out Bytes: AnsiString): boolean;
var
  Items: TStringList;
  i, Value: Integer;
begin
  Bytes := '';
  Items := TStringList.Create;
  try
    Result := LfsJsItems(Json, Items);
    SetLength(Bytes, Items.Count);
    for i := 0 to Items.Count - 1 do
      begin
        Value := StrToIntDef(Items[i], -1);
        if (Value < 0) or (Value > 255) then
          raise ELfsJs.CreateFmt('%s: byte %d is %s, not 0 to 255', [Caller, i, Items[i]]);
        Bytes[i + 1] := AnsiChar(Value);
      end;
  finally
    Items.Free;
  end;
end;

function LfsJsOptions(const Json: Variant; const Fields: array of string; const Caller, Known: string): TLfsJsValues;
var
  Names: TStringList;
  Values: TLfsJsValues;
  i, Field: Integer;
begin
  SetLength(Result, Length(Fields));
  for i := 0 to High(Result) do
    Result[i] := Null;
  if Copy(VarToStr(Json), 1, 1) <> '{' then exit;
  Names := TStringList.Create;
  try
    Values := LfsJsFields(Json, Names);
    for i := 0 to Names.Count - 1 do
      begin
        Field := LfsNameIndex(Names[i], Fields);
        if Field < 0 then
          raise ELfsJs.CreateFmt('%s: "%s" is none of %s',
            [Caller, Names[i], iif(Known = '', LfsNameList(Fields), Known)]);
        Result[Field] := Values[i];
      end;
  finally
    Names.Free;
  end;
end;

function LfsJsFields(const Json: string; Names: TStrings): TLfsJsValues;
var
  At: Integer;

  // The text up to one of Ends, At behind it
  function Take(const Ends: string): string;
  begin
    Result := '';
    while (At <= Length(Json)) and (Pos(Json[At], Ends) = 0) do
      begin
        if (Json[At] = '\') and (Ends = '"') then
          begin
            Inc(At);
            if Copy(Json, At, 1) = 'n' then Result := Result + #10 else Result := Result + Copy(Json, At, 1);
          end
        else
          Result := Result + Json[At];
        Inc(At);
      end;
    Inc(At);
  end;

  function Value: Variant;
  var
    Text: string;
    Number: Double;
    Code, Stop: Integer;
  begin
    if Copy(Json, At, 1) = '"' then
      begin
        Inc(At);
        Result := Take('"');
        Take(',}');
        exit;
      end;
    if (Copy(Json, At, 1) = '[') or (Copy(Json, At, 1) = '{') then
      begin
        Stop := ValueEnd(Json, At);
        Result := Copy(Json, At, Stop - At);
        At := Stop + 1;
        exit;
      end;
    Text := Take(',}');
    Result := Null;
    if Text = 'null' then exit;
    if (Text = 'true') or (Text = 'false') then
      begin
        Result := Text = 'true';
        exit;
      end;
    Val(Text, Number, Code);
    if Code <> 0 then raise ELfsJs.CreateFmt('"%s" is no number, text or true and false', [Text]);
    Result := Number;
  end;

begin
  Result := nil;
  At := 2;
  while Copy(Json, At, 1) = '"' do
    begin
      Inc(At);
      Names.Add(Take('"'));
      Take(':');
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Value;
    end;
end;

function LfsJsValue(const Json: string): Variant;
var
  Names: TStringList;
begin
  Names := TStringList.Create;
  try
    Result := LfsJsFields('{"value":' + Json + '}', Names)[0];
  finally
    Names.Free;
  end;
end;

// A value for the script; a string's UTF-8 kept in Text while the DLL reads it
procedure ToCValue(const V: Variant; var L: TLfsCValue; var Text: TLfsUtf8);
var
  Json: ILfsJsJson;
begin
  if (VarType(V) = varUnknown) and Supports(IUnknown(TVarData(V).VUnknown), ILfsJsJson, Json) then
    begin
      FillChar(L, SizeOf(L), 0);
      Text := Json.Utf8;
      if Text = '' then Text := 'null';
      LfsCSetText(L, LfsCJson, Text);
    end
  else
    LfsToCValue(V, L, Text, [lcLfsText]);
end;

function FromCValue(const L: TLfsCValue): Variant;
begin
  Result := LfsFromCValue(L, [lcLfsText, lcWholeNumbers]);
end;

// A value's text as the script has it
function ExactText(const L: TLfsCValue): WideString;
begin
  if L.Kind in [LfsCString, LfsCJson] then
    Result := LfsUtf8ToWide(L.Text, L.Length)
  else
    Result := LfsToWide(VarToStr(FromCValue(L)));
end;

// A host function of the script: OnHost with the program's floating point setting, its
// exceptions passed back as the message to throw (no Delphi exception goes through the DLL)
function HostCall(User: Pointer; Id, Argc: Integer; Argv: PLfsCValues; var Answer: TLfsCValue): Integer; cdecl;
var
  Engine: TLfsJs;
  Args: array of Variant;
  Value: Variant;
  Before: Pointer;
  i, CountBefore: Integer;
begin
  Engine := TLfsJs(User);
  Before := Engine.FHostArgs;
  CountBefore := Engine.FHostArgCount;
  // Converted while masked: NaN and Infinity compare without an exception
  SetLength(Args, Argc);
  for i := 0 to Argc - 1 do
    Args[i] := FromCValue(Argv[i]);
  LfsSetFloatState(Engine.FFloatState);
  Engine.FHostArgs := Argv;
  Engine.FHostArgCount := Argc;
  try
    try
      Value := Null;
      if Id = ClockId then
        Value := LfsClockTime
      else if Assigned(Engine.FOnHost) then
        Engine.FOnHost(Engine, Id, Args, Value);
      ToCValue(Value, Answer, Engine.FHostText);
      Result := 0;
    except
      on E: Exception do
        begin
          ToCValue(E.Message, Answer, Engine.FHostText);
          Result := 1;
        end;
    end;
  finally
    Engine.FHostArgs := Before;
    Engine.FHostArgCount := CountBefore;
    LfsSetFloatState(LfsMaskedFloatState(Engine.FFloatState));
  end;
end;

// The debugger stopped: OnPause with the program's floating point setting, its command back to
// the DLL (an exception in OnPause: stop the script)
function PauseCall(User: Pointer; Reason, Line: Integer; Text: PAnsiChar): Integer; cdecl;
var
  Engine: TLfsJs;
  Command: TLfsJsCommand;
  Message: string;
begin
  Engine := TLfsJs(User);
  Message := LfsDllText(Text);
  Command := jcContinue;
  LfsSetFloatState(Engine.FFloatState);
  Engine.FPaused := true;
  try
    try
      if Assigned(Engine.FOnPause) then
        Engine.FOnPause(Engine, TLfsJsPauseReason(Reason), Line, Message, Command);
    except
      Command := jcStop;
    end;
  finally
    Engine.FPaused := false;
    LfsSetFloatState(LfsMaskedFloatState(Engine.FFloatState));
  end;
  Result := Ord(Command);
end;

// A variable for a list: 'name=value', its kind in Objects
procedure VariableCall(User: Pointer; Kind: Integer; Name, Value: PAnsiChar); cdecl;
begin
  TStrings(User).AddObject(LfsDllText(Name) + '=' + LfsDllText(Value), TObject(Kind));
end;

// A member's name for a list
procedure MemberCall(User: Pointer; Kind: Integer; Name, Value: PAnsiChar); cdecl;
begin
  TStrings(User).Add(LfsDllText(Name));
end;

{ TLfsJs }

constructor TLfsJs.Create(MemoryLimit: Cardinal; TimeLimit: Cardinal);
begin
  inherited Create;
  LoadLib;
  FEngine := ljs_create(MemoryLimit, TimeLimit, HostCall, Self);
  if FEngine = nil then raise ELfsJs.Create('The JavaScript engine could not be made');
end;

destructor TLfsJs.Destroy;
begin
  if Assigned(FEngine) then
    begin
      EnterScript;
      try
        ljs_destroy(FEngine);
      finally
        LeaveScript;
      end;
    end;
  inherited;
end;

procedure TLfsJs.EnterScript;
begin
  FFloatState := LfsMaskFloats;
end;

procedure TLfsJs.LeaveScript;
begin
  LfsSetFloatState(FFloatState);
end;

function TLfsJs.Done(Ok: Integer): boolean;
begin
  Result := Ok <> 0;
  FError := LfsDllText(ljs_error(FEngine));
end;

procedure TLfsJs.AddFunction(const Name: string; Id, ArgCount: Integer);
begin
  EnterScript;
  try
    if ljs_add_function(FEngine, PAnsiChar(LfsToUtf8(Name)), Id, ArgCount) = 0 then
      raise ELfsJs.CreateFmt('The script could not be given the function %s', [Name]);
  finally
    LeaveScript;
  end;
end;

// Math.random is sfc32, a small generator that passes the usual tests; both parts of a double's 53 bits are its
procedure TLfsJs.UseClock(Seed: Integer);
const
  Name = '__clock'; // global only until the code has it
begin
  AddFunction(Name, ClockId, 0);
  if not Run(
    '(() => {'#10 +
    '  const time = globalThis.' + Name + ';'#10 +
    '  delete globalThis.' + Name + ';'#10 +
    '  const Windows = Date;'#10 +
    '  const Clock = new Proxy(Windows, {'#10 +
    '    apply: () => String(new Clock()),'#10 +
    '    construct: (target, args, made) =>'#10 +
    '      Reflect.construct(target, args.length ? args : [time()], made === Clock ? target : made),'#10 +
    '  });'#10 +
    '  Windows.now = () => time();'#10 +
    '  Windows.prototype.constructor = Clock;'#10 +
    '  globalThis.Date = Clock;'#10 +
    '  const start = time();'#10 +
    '  globalThis.performance = Object.create(performance, { now: { value: () => time() - start } });'#10 +
    '  let a = start | 0, b = (start / 2 ** 32) | 0, c = ' + IntToStr(Seed) + ', count = 1;'#10 +
    '  const next = () => {'#10 +
    '    const sum = (((a + b) | 0) + count) | 0;'#10 +
    '    count = (count + 1) | 0;'#10 +
    '    a = b ^ (b >>> 9);'#10 +
    '    b = (c + (c << 3)) | 0;'#10 +
    '    c = (((c << 21) | (c >>> 11)) + sum) | 0;'#10 +
    '    return sum >>> 0;'#10 +
    '  };'#10 +
    '  for (let i = 0; i < 15; i++) next();'#10 +
    '  Math.random = () => ((next() >>> 5) * 2 ** 26 + (next() >>> 6)) / 2 ** 53;'#10 +
    '})();', true) then raise ELfsJs.Create(Error);
end;

function TLfsJs.SourceCall(const Source: string; How: Integer; const FileName: string): boolean;
var
  Text: TLfsUtf8;
begin
  Text := LfsToUtf8(Source);
  EnterScript;
  try
    if FileName = '' then
      Result := Done(ljs_run(FEngine, PAnsiChar(Text), Length(Text), How))
    else
      Result := Done(ljs_run_file(FEngine, PAnsiChar(Text), Length(Text), PAnsiChar(LfsToUtf8(FileName))));
  finally
    LeaveScript;
  end;
end;

function TLfsJs.Run(const Source: string; HostCode: boolean): boolean;
const
  How: array[boolean] of Integer = (RunScript, RunHostCode);
begin
  Result := SourceCall(Source, How[HostCode]);
end;

function TLfsJs.RunFile(const Source, FileName: string): boolean;
begin
  Result := SourceCall(Source, RunHostCode, FileName);
end;

procedure TLfsJs.Load(const Source, What: string);
begin
  if not Run(Source) then raise ELfsJs.CreateFmt('%s cannot be loaded: %s', [What, FError]);
end;

function TLfsJs.Invoke(const Name: string; const Args: array of Variant; const What: string): Variant;
begin
  if not Call(Name, Args, Result) then raise ELfsJs.CreateFmt('%s failed: %s', [What, FError]);
end;

function TLfsJs.Compile(const Source: string): boolean;
begin
  Result := SourceCall(Source, CompileOnly);
end;

function TLfsJs.Has(const Name: string): boolean;
begin
  EnterScript;
  try
    Result := ljs_has(FEngine, PAnsiChar(LfsToUtf8(Name))) <> 0;
  finally
    LeaveScript;
  end;
end;

function TLfsJs.Call(const Name: string; const Args: array of Variant; out Value: Variant): boolean;
var
  Values: TLfsCValues;
  Texts: array[0..MaxArgs - 1] of TLfsUtf8;
  Answer: TLfsCValue;
  i, n: Integer;
begin
  n := Length(Args);
  if n > MaxArgs then raise ELfsJs.CreateFmt('%s: at most %d arguments', [Name, MaxArgs]);
  for i := 0 to n - 1 do
    ToCValue(Args[i], Values[i], Texts[i]);
  EnterScript;
  try
    Result := Done(ljs_call(FEngine, PAnsiChar(LfsToUtf8(Name)), n, @Values, Answer));
    // Converted while masked: NaN and Infinity compare without an exception
    if Result then Value := FromCValue(Answer) else Value := Null;
    if Result then FCallText := ExactText(Answer) else FCallText := '';
  finally
    LeaveScript;
  end;
end;

function TLfsJs.HostText(Arg: Integer): WideString;
begin
  if (Arg >= 0) and (Arg < FHostArgCount) then
    Result := ExactText(PLfsCValues(FHostArgs)[Arg])
  else
    Result := '';
end;

// An object's and an array's is what the DLL gave; a number has every digit, as Str writes it
function TLfsJs.HostJson(Arg: Integer): TLfsUtf8;
var
  Value: Variant;
  Text: string;
begin
  Result := 'null';
  if (Arg < 0) or (Arg >= FHostArgCount) then exit;
  case PLfsCValues(FHostArgs)[Arg].Kind of
    LfsCJson: Result := LfsWideToUtf8(HostText(Arg));
    LfsCString: Result := LfsJsQuotedWide(HostText(Arg));
  else
    Value := FromCValue(PLfsCValues(FHostArgs)[Arg]);
    if VarIsNull(Value) or VarIsEmpty(Value) then exit;
    if VarType(Value) = varBoolean then
      Text := LfsJsBools[boolean(Value)]
    else if IsNan(Double(Value)) or IsInfinite(Double(Value)) then
      exit
    else
      Str(Double(Value): 26, Text);
    Result := TLfsUtf8(Trim(Text));
  end;
end;

{ Debugging }

procedure TLfsJs.StartDebugging;
begin
  EnterScript;
  try
    ljs_debug_start(FEngine, PauseCall);
    ljs_debug_pause_on_errors(FEngine, Ord(FPauseOnErrors));
  finally
    LeaveScript;
  end;
  FDebugging := true;
end;

procedure TLfsJs.StopDebugging;
begin
  ljs_debug_stop(FEngine);
  FDebugging := false;
end;

procedure TLfsJs.SetBreakpoints(const Lines: array of Integer);
begin
  if Length(Lines) = 0 then
    ljs_debug_breakpoints(FEngine, nil, 0)
  else
    ljs_debug_breakpoints(FEngine, @Lines[0], Length(Lines));
end;

procedure TLfsJs.SetPauseOnErrors(const Value: boolean);
begin
  FPauseOnErrors := Value;
  ljs_debug_pause_on_errors(FEngine, Ord(Value));
end;

procedure TLfsJs.RequestPause;
begin
  ljs_debug_request_pause(FEngine);
end;

function TLfsJs.FrameCount: Integer;
begin
  Result := ljs_debug_frame_count(FEngine);
end;

// A frame's function and line
function TLfsJs.FrameInfo(Frame: Integer; out Line: Integer): string;
begin
  EnterScript;
  try
    Result := LfsDllText(ljs_debug_frame(FEngine, Frame, Line));
  finally
    LeaveScript;
  end;
end;

function TLfsJs.FrameName(Frame: Integer): string;
var
  Line: Integer;
begin
  Result := FrameInfo(Frame, Line);
end;

function TLfsJs.FrameLine(Frame: Integer): Integer;
begin
  FrameInfo(Frame, Result);
end;

procedure TLfsJs.GetVariables(Frame: Integer; Items: TStrings);
begin
  Items.Clear;
  EnterScript;
  try
    ljs_debug_variables(FEngine, Frame, VariableCall, Items);
  finally
    LeaveScript;
  end;
end;

procedure TLfsJs.GetGlobals(Items: TStrings);
begin
  Items.Clear;
  EnterScript;
  try
    ljs_debug_globals(FEngine, VariableCall, Items);
  finally
    LeaveScript;
  end;
end;

function TLfsJs.Evaluate(Frame: Integer; const Expression: string; out Value: string): boolean;
var
  Text: PAnsiChar;
begin
  EnterScript;
  try
    Result := ljs_debug_eval(FEngine, Frame, PAnsiChar(LfsToUtf8(Expression)), Text) <> 0;
    Value := LfsDllText(Text);
  finally
    LeaveScript;
  end;
end;

function TLfsJs.GetMembers(Frame: Integer; const Expression: string; Items: TStrings): boolean;
begin
  Items.Clear;
  EnterScript;
  try
    Result := ljs_debug_members(FEngine, Frame, PAnsiChar(LfsToUtf8(Expression)), MemberCall, Items) <> 0;
  finally
    LeaveScript;
  end;
end;

end.
